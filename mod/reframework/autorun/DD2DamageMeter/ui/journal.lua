-- The journal window: a dark panel centred near the top of the screen with the tabs, the fight's line, the five
-- numbers, the current tab's body (paged) and a hint line, drawn with REFramework's imgui from the models of
-- journal.lua and view.lua (and journal_tabs.lua for the other tabs). No game logic and no texts of its own.
-- The window is WIDTH_EM base font sizes wide (at most the display minus EDGE_ROOM), centred; its top edge stays where
-- the largest window's would be (SHARE of the display's height, centred), so the tabs never move; its height is that
-- of what it held the frame before (one frame late), at least the header's and the hint's, at most the largest
-- window's, beyond which the body pages.
-- The mouse works while the REFramework menu is open (the buttons exist only then); without it the window is only a
-- picture and the journal follows its keys (JournalUI.KEYS), which the game receives too.
-- When the game draws the mod (ui/gfx.lua) the same models are laid out as one of its menus (the sizes NATIVE; "native"
-- below): the tabs over an ornamental line, the pager at the right end of the fight's line, the numbers between upright
-- lines, a character's row with his crest over his bar; the Summary tab has the healing too. Nothing clips there, so
-- the content stays inside the window by itself, and on a display too small for the scale the scale is what fits.
--
-- JournalUI.draw(state, settings) -> actions, err
--   state   = { tab, header = Journal.header(...), body = the tab's model|nil (nil: the header only), page, hint }
--             body: summary View.summary(snap, ctx), enemies Journal.enemies(snap, ctx, sel), the other tabs their
--             drawer's model (ui/journal_tabs.lua); a tab without a drawer says no_data
--   actions = { tab = id|nil, tab_step = -1|0|1, history = -1|0|1, select = integer|nil, select_step = -1|0|1,
--               page = -1|0|1, close = boolean, pages = integer (the pages the body took, at least 1) }
--   err     = nil, or the message of an error caught while drawing. draw never raises: whatever it had started
--             (window, font sizes, colour) is ended again, and the actions gathered up to the failure are returned.
-- Button ids: "jtab:<tab id>" (tab), "jhist_prev"/"jhist_next" (history -1/+1), "jclose" (close),
-- "jpage_prev"/"jpage_next" (page -1/+1), "jrow:<index>" (select).
-- JournalUI.KEYS = { [vk] = { action field, step } }; JournalUI.key_actions(pressed: table<vk, true>) -> actions
--   (the same fields without pages; two keys of one field add up, at most 1 either way)
-- JournalUI.missing() -> { name }: the imgui calls found missing (get_display_size, set_next_window_size, and the
--   kit's gradient), in order; JournalUI.reset() forgets them, what was measured and the window's height.
local i18n = require("DD2DamageMeter/i18n")
local Gfx = require("DD2DamageMeter/ui/gfx")
local Journal = require("DD2DamageMeter/journal")
local Kit = require("DD2DamageMeter/ui/kit")
local Tabs = require("DD2DamageMeter/ui/journal_tabs")

local JournalUI = {}

-- The window: WIDTH_EM times the base font size (Kit.FONT_SIZE) wide, 1 120 px at scale 1; the largest one SHARE of
-- the display's height; each at most the display minus EDGE_ROOM (px × Gfx.factor()). The display's size when it
-- cannot be read: FALLBACK_W x _H.
local WIDTH_EM = 80
local SHARE, EDGE_ROOM = 0.85, 32
local FALLBACK_W, FALLBACK_H = 1280, 720

-- Sizes in pixels at scale 1.
local LINE_PX, TITLE_PX, SMALL_PX, SUB_PX, VALUE_PX = 17, 16, 12, 13, 22
local BTN_W, GAP, PAGER_GAP = 24, 8, 12
local CARD_GAP, CARD_PAD, LABEL_LINE = 6, 8, 14
local PAGER_H, HINT_H = 22, 22
local LIST_PAGE_H, LIST_ROWS = 18, 6 -- the Enemies tab's list has LIST_ROWS rows a page, whichever row is selected
local LIST_PAD, MEMBER_INDENT, LIST_BAR_H = 6, 10, 3
local VALUE_W = 80
-- The sizes that the two looks have apart:
--   TAB_TOP, TAB_H     the tabs; RULE_H: what the native line under them takes
--   HEAD_H             the fight's line
--   CARD_TOP, VALUE_GAP, CARD_BOTTOM   a number card: its label's lines from the top, its value on the bottom
--   BODY_GAP, BODY_TOP above and under the line over the body
--   HINT_GAP, BOTTOM   above and under the hint
--   SKILL_INDENT       a skill row's text, further in than its fighter's
--   SPLIT, COLUMN_GAP  the Summary tab's columns (the gap also between the two blocks of the Enemies tab)
--   LIST_W, LIST_GAP, LIST_TITLE_H, LIST_ROW_H   the Enemies tab's list; HP_Y, BAR_Y: a row's HP text and its bar
--   CARD_TITLE_H, TWO_COLUMNS, INDIVIDUAL_W      its main column: the title, how wide it is for two blocks side by
--                      side, and how wide a kind's member is
local IMGUI = {
    TAB_TOP = 6, TAB_H = Kit.BUTTON_ROW_H, RULE_H = 0, HEAD_H = 32, CARD_TOP = 6, VALUE_GAP = 4, CARD_BOTTOM = 6,
    BODY_GAP = 8, BODY_TOP = 6, HINT_GAP = 0, BOTTOM = 4, SKILL_INDENT = 24, SPLIT = 0.56, COLUMN_GAP = 20,
    LIST_W = 130, LIST_GAP = 12, LIST_TITLE_H = 24, LIST_ROW_H = 40, HP_Y = 21, BAR_Y = 34, CARD_TITLE_H = 26,
    TWO_COLUMNS = 600, INDIVIDUAL_W = 280,
}
local NATIVE = {
    TAB_TOP = 31, TAB_H = Kit.NATIVE.BUTTON_ROW_H, RULE_H = 21, HEAD_H = 40, CARD_TOP = 2, VALUE_GAP = 8,
    CARD_BOTTOM = 4, BODY_GAP = 13, BODY_TOP = 6, HINT_GAP = 14, BOTTOM = 23, SKILL_INDENT = 43, SPLIT = 0.6,
    COLUMN_GAP = 50, LIST_W = 230, LIST_GAP = 28, LIST_TITLE_H = 30, LIST_ROW_H = 48, HP_Y = 22, BAR_Y = 39,
    CARD_TITLE_H = 30, TWO_COLUMNS = 740, INDIVIDUAL_W = 330,
}
local MARGIN = 10
-- native: the window's sides and the ornamental line's ends as shares of its width, the vines' size; the line's middle
-- and its height; the pager's font; the space before a number after an upright line
local N_MARGIN, N_RULE_MARGIN, N_VINES = 0.05, 0.036, 0.145
local N_RULE_Y, N_RULE_H, N_PAGER_PX, N_CARD_PAD = 12, 11, 13, 16
-- native: the largest window holds this at least, so that the header leaves room for a row; else the scale shrinks
local N_LEAST_W, N_LEAST_H = 700, 400
local SUMMARY_ROW_H = 28
-- native: a character's row of the Summary: the crest, where the texts and the bar start, their middles, the name's
-- font
local N_SUMMARY_H, N_CREST, N_LEAD, N_NAME_Y, N_BAR_Y, N_BAR_H, N_NAME_PX = 56, 42, 52, 20, 38.5, 5, 15
local N_LIST_ROW_H = 31 -- native: a row of the Summary's other lists

-- Columns as { share of the row's width, least px }. The least widths are for a row *_REF px wide times the scale
-- and shrink in proportion in a narrower one: the type rows (label, multiplier, word, damage; the bar takes the rest)
-- fit a column of the narrowest two-column main column, the who table's number columns (hits, damage, share,
-- average, max, multiplier) a row WHO_REF wide.
local TYPE_COLUMNS = { { 0.15, 72 }, { 0.075, 34 }, { 0.18, 64 }, { 0.12, 50 } }
local TYPE_REF = (IMGUI.TWO_COLUMNS - IMGUI.COLUMN_GAP) / 2
local WHO_COLUMNS = { { 0.06, 52 }, { 0.09, 72 }, { 0.06, 48 }, { 0.08, 66 }, { 0.08, 66 }, { 0.07, 52 } }
local WHO_REF = 700
local WHO_FIELDS = { "hits", "value", "share", "avg", "max", "mult" } -- of a model row, a column each

local C = Kit.COLORS
local EFF_COLOR = { effective = C.ok, resist = C.bad, invalid = C.bad }

JournalUI.KEYS = {
    [0x21] = { "tab_step", -1 }, [0x22] = { "tab_step", 1 },     -- PgUp / PgDn: tabs
    [0x24] = { "history", -1 }, [0x23] = { "history", 1 },      -- Home / End: newer / older fight
    [0x26] = { "select_step", -1 }, [0x28] = { "select_step", 1 }, -- Up / Down: selection
    [0x25] = { "page", -1 }, [0x27] = { "page", 1 },             -- Left / Right: pages
}

local function new_actions()
    return { tab = nil, tab_step = 0, history = 0, select = nil, select_step = 0, page = 0, close = false }
end

function JournalUI.key_actions(pressed)
    local a = new_actions()
    for vk, down in pairs(pressed or {}) do
        local key = JournalUI.KEYS[vk]
        if key and down then a[key[1]] = math.max(-1, math.min(1, a[key[1]] + key[2])) end
    end
    return a
end

-- imgui calls found missing (not tried again until reset), the pages each body took when last drawn (weak keys, so a
-- body that is gone takes its count with it) and the height the window's content took in the last frame.
local missing
local last_pages
local last_h
local epoch       -- the drawing's (Gfx.epoch) that `missing` belongs to
local Z = IMGUI   -- the sizes of the look this frame is drawn in

function JournalUI.reset()
    missing, epoch = {}, Gfx.epoch()
    last_pages = setmetatable({}, { __mode = "k" })
    last_h = nil
    Kit.reset()
end
JournalUI.reset()

function JournalUI.missing()
    local list = Kit.missing()
    for name in pairs(missing) do list[#list + 1] = name end
    table.sort(list)
    return list
end

local round = Kit.round

-- The height of a number card whose labels take `lines` lines, at scale 1.
local function card_h(lines)
    return Z.CARD_TOP + lines * LABEL_LINE + Z.VALUE_GAP + VALUE_PX + Z.CARD_BOTTOM
end

-- The least height of the window: the tabs, the fight's line, the numbers (labels of one line) and the hint.
local function least_h(s)
    return math.ceil((Z.TAB_TOP + Z.TAB_H + Z.RULE_H + Z.HEAD_H + card_h(1) + Z.BODY_GAP + Z.BODY_TOP + Z.HINT_GAP
        + HINT_H + Z.BOTTOM) * s + math.max(1, round(s)) + 1)
end

-- x, y, w, h of the window, the scale it is drawn at and the height of the largest one.
local function geometry(s)
    local dw, dh = Kit.display_size(missing)
    if not dw then dw, dh = FALLBACK_W, FALLBACK_H end
    local room = EDGE_ROOM * Gfx.factor()
    local max_h = math.max(1, math.min(round(dh * SHARE), round(dh - room)))
    if Z == NATIVE then s = math.min(s, max_h / N_LEAST_H, math.max(1, dw - room) / N_LEAST_W) end
    local w = math.max(1, math.min(round(WIDTH_EM * Kit.FONT_SIZE * s), round(dw - room)))
    local h = math.max(1, math.min(max_h, math.max(least_h(s), last_h or max_h)))
    return round((dw - w) / 2), round((dh - max_h) / 2), w, h, s, max_h
end

-- The non-empty parts joined: "73 800 · 99%".
local function join(...)
    local parts = {}
    for i = 1, select("#", ...) do
        local part = select(i, ...)
        if part and part ~= "" then parts[#parts + 1] = part end
    end
    return table.concat(parts, " · ")
end

-- `text` as spans in `color`, the last `who.name` in it in his colour (who = { name, kind, job, shade }); native:
-- after his crest.
local function with_name(k, text, who, color)
    local name = type(who) == "table" and who.name
    if type(name) ~= "string" or name == "" then return { { text, color } } end
    local at, from = nil, 1
    while true do
        local i, j = text:find(name, from, true)
        if not i then break end
        at, from = i, j + 1
    end
    if not at then return { { text, color } } end
    local after = at + #name
    local list = { { text:sub(1, at - 1), color }, { name, k:name_color(who.kind, who.job, who.shade) },
                   { text:sub(after), color } }
    local crest = k.native and Kit.crest_of(who.kind, who.job)
    if crest then table.insert(list, 2, { crest = crest }) end
    return list
end

-- The colour of a multiplier as shown: above ×1,0 good, below it bad, ×1,0 (or none) plain.
local function mult_color(r)
    local v = r.mult_value
    if type(v) == "number" then
        if v > 1 then return C.ok end
        if v < 1 then return C.bad end
    end
    return C.mid
end

-- The tab row: every tab, the current one on a lighter ground with a bronze edge; squeezed to fit when too wide.
local function tab_row(k, current, x, y, w)
    local titles, ids, on = {}, {}, nil
    for i, id in ipairs(Journal.TABS) do
        titles[i], ids[i] = i18n.t("jtab_" .. id), "jtab:" .. id
        if id == current then on = i end
    end
    local clicked = k:button_row(titles, ids, on, x, y, w)
    if clicked then k.actions.tab = Journal.TABS[clicked] end
end

-- ‹ fight › (the history) with its right end at `right`; returns where it starts.
local function history_native(k, fight, right, y, hh, btn)
    local px = N_PAGER_PX * k.scale
    -- the glyph boxes are wider than their glyphs: the last glyph is what ends at `right`
    local bx = right - (btn + k:width("›")) / 2
    if k:glyph("jhist_next", "›", bx, y, btn, hh) then k.actions.history = 1 end
    bx = bx - k:width(fight, px)
    k:text(bx, y + (hh - px) / 2, C.dim, fight, px)
    bx = bx - btn
    if k:glyph("jhist_prev", "‹", bx, y, btn, hh) then k.actions.history = -1 end
    return bx
end

-- The fight's line at the left, ‹ fight › (the history) PAGER_GAP after it (native: at the right end) and, with the
-- menu open, × (close) at the right edge.
local function header_line(k, h, x, y, w)
    local s = k.scale
    local hh, btn = Z.HEAD_H * s, BTN_W * s
    local right = x + w
    if k.interactive then
        right = right - btn
        if k:glyph("jclose", "×", right, y, btn, hh) then k.actions.close = true end
        right = right - GAP * s
    end
    local px = LINE_PX * s
    if k.native then
        if h.fight then right = history_native(k, h.fight, right, y, hh, btn) end
        k:text(x, y + (hh - px) / 2, C.text, k:fit(h.line, math.max(0, right - PAGER_GAP * s - x), px), px)
        return
    end
    -- the glyph boxes are wider than their glyphs: the gap is measured to the glyph
    local inset = h.fight and (btn - k:width("‹")) / 2 or 0
    local pager_w = h.fight and (PAGER_GAP * s - inset + 2 * btn + k:width(h.fight)) or 0
    local line = k:fit(h.line, math.max(0, right - x - pager_w), px)
    k:text(x, y + (hh - px) / 2, C.text, line, px)
    if h.fight then
        local bx = x + k:width(line, px) + PAGER_GAP * s - inset
        if k:glyph("jhist_prev", "‹", bx, y, btn, hh) then k.actions.history = -1 end
        bx = bx + btn
        k:text(bx, y + (hh - k.px) / 2, C.dim, h.fight)
        bx = bx + k:width(h.fight)
        if k:glyph("jhist_next", "›", bx, y, btn, hh) then k.actions.history = 1 end
    end
end

-- The number cards side by side: the label dim (up to two lines), the value large in its block's title colour, every
-- value on one line at the bottom of its card. native: no cards, an upright line between two numbers. Returns their
-- height.
local function number_cards(k, list, x, y, w)
    local n = #list
    if n == 0 then return 0 end
    local s = k.scale
    local gap = k.native and 0 or CARD_GAP * s
    local lpx, vpx = SMALL_PX * s, VALUE_PX * s
    local cw = (w - gap * (n - 1)) / n
    -- what a card's texts keep off its left end (the first native number starts where every other line does), and
    -- their width
    local function pad_of(i) return (k.native and (i > 1 and N_CARD_PAD or 0) or CARD_PAD) * s end
    local function text_w(i) return cw - pad_of(i) - CARD_PAD * s end
    local labels, lines = {}, 1
    for i, num in ipairs(list) do
        labels[i] = k:wrap2(num.label, text_w(i), lpx)
        lines = math.max(lines, #labels[i])
    end
    local ch = card_h(lines) * s
    for i, num in ipairs(list) do
        local cx = x + (i - 1) * (cw + gap)
        if not k.native then
            k:rect(cx, y, cx + cw, y + ch, C.card)
            k:rect(cx, y + ch - 1, cx + cw, y + ch, C.border)
        elseif i > 1 then
            k:rect(cx, y, cx + k.hair, y + ch, C.border)
        end
        local tx = cx + pad_of(i)
        for j, line in ipairs(labels[i]) do
            local ly = y + (Z.CARD_TOP + (j - 1) * LABEL_LINE) * s + (LABEL_LINE * s - lpx) / 2
            k:text(tx, ly, C.dim, line, lpx)
        end
        local colors = num.block and C.block[num.block]
        k:text(tx, y + ch - Z.CARD_BOTTOM * s - vpx, colors and colors.title or C.text,
            k:fit(num.value, text_w(i), vpx), vpx)
    end
    return ch
end

-- ‹ page p of n › at the right end of the line at (x, y), when there is more than one page.
local function pager(k, page, pages, x, y, w)
    if pages <= 1 then return end
    local s = k.scale
    local h, btn = PAGER_H * s, BTN_W * s
    local text = i18n.t("jpage", page, pages)
    local right = x + w - btn
    if k:glyph("jpage_next", "›", right, y, btn, h) then k.actions.page = 1 end
    right = right - k:width(text)
    k:text(right, y + (h - k.px) / 2, C.dim, text)
    if k:glyph("jpage_prev", "‹", right - btn, y, btn, h) then k.actions.page = -1 end
end

-- The hint at the left and where the mouse works at the right, both in C.mid (native: as a menu entry not chosen).
local function hint_line(k, hint, x, y, w)
    local s = k.scale
    local color = k.native and C.faint or C.mid
    local px = SMALL_PX * s
    local ty = y + (HINT_H * s - px) / 2
    local mouse = k:fit(i18n.t("journal_mouse"), w / 3, px)
    local mx = x + w - k:width(mouse, px)
    k:text(mx, ty, color, mouse, px)
    if type(hint) == "string" and hint ~= "" then
        k:text(x, ty, color, k:fit(hint, math.max(0, mx - GAP * s - x), px), px)
    end
end

-- Summary, native: a party member's crest, his name and vocation, "value · share" at the right, his bar under them.
local function fighter_row(k, row)
    local s = k.scale
    k:unit(N_SUMMARY_H * s, function(x, y, w)
        local size, px, small, gap = N_CREST * s, N_NAME_PX * s, SMALL_PX * s, GAP * s
        k:crest(row.kind, row.job, x + s, y + (N_SUMMARY_H * s - size) / 2, size)
        local lx, right, middle = x + N_LEAD * s, x + w, y + N_NAME_Y * s
        local numbers = join(row.value, row.share)
        local nx = right - k:width(numbers)
        k:text(nx, middle - k.px / 2, C.text, numbers)
        local name = k:fit(row.name, nx - gap - lx, px)
        k:text(lx, middle - px / 2, k:name_color(row.kind, row.job, row.shade), name, px)
        local job = Kit.crest_of(row.kind, row.job)
        if job then
            local jx = lx + k:width(name, px) + gap
            k:text(jx, middle - small / 2, C.dim, k:fit(i18n.t("job_" .. job), nx - gap - jx, small), small)
        end
        k:bar(lx, y + (N_BAR_Y - N_BAR_H / 2) * s, right - lx, N_BAR_H * s,
            Kit.actor_color(row.kind, row.job, row.shade), row.fill, nil, Kit.bar_bright(row.kind, row.shade))
    end)
end

-- Summary: a character's row filled to its share in its colour, the name (in its colour; grey rows dim) and
-- "value · share" at 16 px.
local function summary_row(k, row, grey)
    local s = k.scale
    if k.native then
        if not grey then return fighter_row(k, row) end
        local numbers = join(row.value, row.share)
        k:row({ { row.name, color = C.dim }, { numbers, w = k:width(numbers), align = "right", color = C.dim } },
            { h = N_LIST_ROW_H })
        return
    end
    k:unit(SUMMARY_ROW_H * s, function(x, y, w)
        local h, px, pad = SUMMARY_ROW_H * s, TITLE_PX * s, 8 * s
        k:filled(x, y, w, h, Kit.actor_color(row.kind, row.job, row.shade), row.fill)
        local numbers = join(row.value, row.share)
        local nw = k:width(numbers, px)
        local ty = y + (h - px) / 2
        local name_color = grey and C.dim or Kit.actor_text(row.kind, row.job, row.shade)
        k:text(x + pad, ty, name_color, k:fit(row.name, w - nw - 3 * pad, px), px)
        k:text(x + w - pad - nw, ty, grey and C.dim or C.text, numbers, px)
    end)
end

-- The width a list's value takes after its label: its own, at most half of the row; native: always its own, the label
-- gives way (but for what is said of a kind of enemy: enemy_line below).
local function value_w(k, value)
    return k.native and k:width(value) or math.min(k:width(value), k.w / 2)
end

-- Summary, native: an enemy's name and HP. What is said of a whole kind ("18 000 HP each · killed: 3 of 3") is a
-- sentence and loses its end before the name has less than a third of the row; one enemy's HP (e.plain) is numbers,
-- and a number is never cut: there the name gives way.
local function enemy_line(k, e)
    local name = { e.label, color = C.text, least = not e.plain and math.min(k:width(e.label), k.w / 3) or nil }
    k:row({ name, { e.hp_text, w = k:width(e.hp_text), gives = not e.plain, align = "right",
        color = e.killed and C.dim or C.text } }, { h = N_LIST_ROW_H })
end

-- Summary: the damage and its grey rows on the left (native: the healing under them), the enemies and the armor on the
-- right.
local function summary_tab(k, m)
    local s = k.scale
    local lw = math.floor(k.w * Z.SPLIT)
    local gap = Z.COLUMN_GAP * s
    local left = k:sub({ w = lw })
    local right = k:sub({ x = k.x + lw + gap, w = k.w - lw - gap })
    local grey = m.allies and m.allies.rows or {}
    if m.damage then
        left:band("damage", m.damage.title, m.damage.total)
        for _, row in ipairs(m.damage.rows) do summary_row(left, row, false) end
    elseif #grey > 0 then
        left:band("damage", i18n.t("dealt"))
    end
    for _, row in ipairs(grey) do summary_row(left, row, true) end
    if k.native and m.heal and #m.heal.rows > 0 then
        left:band("heal", m.heal.title, m.heal.total)
        for _, row in ipairs(m.heal.rows) do summary_row(left, row, row.kind == "other") end
    end
    local list_opts = k.native and { h = N_LIST_ROW_H } or nil
    if m.enemies and #m.enemies > 0 then
        right:band("enemies", i18n.t("enemies"))
        for _, e in ipairs(m.enemies) do
            if k.native then
                enemy_line(right, e)
            else
                right:row({ { e.label, color = e.killed and C.dim or C.enemy_label },
                    { e.hp_text, w = value_w(right, e.hp_text), align = "right", color = C.dim } })
            end
        end
    end
    if m.armor and #m.armor > 0 then
        right:band("other", i18n.t("armor"))
        for _, a in ipairs(m.armor) do
            right:row({ { a.label }, { a.value, w = value_w(right, a.value), align = "right" } }, list_opts)
        end
    end
    return math.max(left:pages(), right:pages()), math.max(left:used(), right:used())
end

-- Enemies: one row of the list, `h` high at (x, y): the name (dim once killed), the HP text under it («killed» at its
-- right) and a thin health bar; the selected row lighter with a purple mark; a kind's members indented.
local function enemy_row(k, row, i, selected, x, y, w, h)
    local s = k.scale
    local rh = h - 2 * s
    if k:button("jrow:" .. i, x, y, w, rh) then k.actions.select = i end
    if selected then k:selected(x, y, x + w, y + rh, C.enemy) end
    local pad, small = LIST_PAD * s, SMALL_PX * s
    local lx = x + pad + (row.member and MEMBER_INDENT * s or 0)
    local right = x + w - pad
    k:text(lx, y + 4 * s, row.killed and C.dim or k.native and C.text or C.enemy_label, k:fit(row.label, right - lx))
    local hp_right = right
    if row.killed then
        local killed = i18n.t("killed")
        local kw = k:width(killed, small)
        k:text(right - kw, y + Z.HP_Y * s, C.dim, killed, small)
        hp_right = right - kw - 4 * s
    end
    k:text(lx, y + Z.HP_Y * s, C.dim, k:fit(row.hp_text, hp_right - lx, small), small)
    k:bar(lx, y + Z.BAR_Y * s, right - lx, math.max(1, round(LIST_BAR_H * s)), C.enemy, row.fill)
end

-- Enemies: the list in (x, y, w, h), its title on every page and, when it pages, the page under its rows; the page
-- shown is the one that holds the selection.
local function enemy_list(k, list, sel, x, y, w, h)
    local s = k.scale
    local rows = list.rows
    local th, rh, ph = Z.LIST_TITLE_H * s, Z.LIST_ROW_H * s, LIST_PAGE_H * s
    local n = #rows
    -- the room for the rows; a height made for n whole rows can come out a rounding error short of the nth
    local room = h - th + 1e-6 * rh
    local per = math.max(1, math.floor(room / rh))
    if n > per then per = math.max(1, math.floor((room - ph) / rh)) end
    sel = math.max(1, math.min(math.tointeger(sel) or 1, n))
    local page = (sel - 1) // per
    local pages = math.max(1, (n + per - 1) // per)
    local pad, small = LIST_PAD * s, SMALL_PX * s
    k:text(x + pad, y + (th - k.px) / 2, C.enemy_label, k:fit(list.title, w - 2 * pad))
    for i = page * per + 1, math.min(n, (page + 1) * per) do
        enemy_row(k, rows[i], i, i == sel, x, y + th + (i - page * per - 1) * rh, w, rh)
    end
    if pages > 1 then
        local text = k:fit(i18n.t("jpage", page + 1, pages), w - 2 * pad, small)
        k:text(x + pad, y + th + per * rh + (ph - small) / 2, C.dim, text, small)
    end
end

-- The card's "What the game says": its tags and defence, or no_data. An immune list that only says no_data (the
-- statuses were not read) is that dim text, not a tag.
local function game_block(k, g)
    k:band("enemies", i18n.t("jgame_says"))
    if not g.data then
        k:row({ { i18n.t("no_data"), color = C.dim } })
        return
    end
    k:tags(i18n.t("jweak"), g.weak, "weak")
    k:tags(i18n.t("jresist"), g.resist, "resist")
    local immune, empty = g.immune, nil
    if #immune == 1 and immune[1] == i18n.t("no_data") then immune, empty = {}, immune[1] end
    k:tags(i18n.t("jimmune"), immune, "immune", empty)
    if g.defence then k:row({ { g.defence, color = C.dim } }) end
end

-- The widths of `columns` (TYPE_COLUMNS, WHO_COLUMNS) in a row as wide as the kit.
local function widths_of(k, columns, ref)
    local unit = math.min(k.scale, k.w / ref)
    local list = {}
    for i, col in ipairs(columns) do list[i] = math.max(col[1] * k.w, col[2] * unit) end
    return list
end

-- The card's "What hit it": per type its bar, the multiplier the game applied (above ×1,0 good, below it bad) and its
-- word in the scale's colour, the damage; then the head and body line. native: the columns as wide as their texts (the
-- game's face is a wide one), the bar takes the rest; without room for all that the bar goes, then the label is cut.
local function types_block(k, b)
    k:band("damage", b.title)
    if b.empty then k:row({ { b.empty, color = C.dim } }) end
    local w = k.native and { k:column_for(0, b.rows, "label"), k:column_for(0, b.rows, "mult"),
        k:column_for(0, b.rows, "eff_text"), k:column_for(0, b.rows, "value") } or widths_of(k, TYPE_COLUMNS, TYPE_REF)
    for _, r in ipairs(b.rows) do
        k:row({
            { r.label, w = w[1], gives = true },
            { bar = { C.block.damage.mark, r.fill } },
            { r.mult, w = w[2], align = "right", color = mult_color(r) },
            { r.eff_text or "", w = w[3], color = EFF_COLOR[r.eff] or C.mid },
            { r.value, w = w[4], align = "right" },
        })
    end
    if b.parts then k:row({ { b.parts, color = C.dim } }) end
end

-- A row of the who table: `first` (a cell) takes what is left, the numbers right-aligned in their columns (`widths`).
local function who_cells(widths, first, numbers, color, px)
    first.color, first.px = first.color or color, first.px or px
    local cells = { first }
    for i, w in ipairs(widths) do
        cells[i + 1] = { numbers[i], w = w, align = "right", color = color, px = px }
    end
    return cells
end

-- The card's "Who dealt what", across the body: a dim heading row; each dealer filled to its share in its colour,
-- its name in that colour (grey ones dim); its skills under it smaller and indented, the type dim, the multiplier in
-- its own column (above ×1,0 good, below it bad).
local function who_block(k, who, none)
    k:band("damage", who.title, who.total)
    if #who.rows == 0 then
        k:row({ { none, color = C.dim } })
        return
    end
    local t = i18n.t
    local heads = { t("details_hits"), t("jcol_damage"), t("jcol_share"), t("jcol_avg"), t("details_max"),
        t("jcol_mult") }
    local widths = widths_of(k, WHO_COLUMNS, WHO_REF)
    for i, field in ipairs(WHO_FIELDS) do widths[i] = k:column_for(widths[i], who.rows, field, heads[i]) end
    k:row(who_cells(widths, { t("jcol_skill") }, heads, C.dim))
    local s = k.scale
    local grey = false
    for _, r in ipairs(who.rows) do
        if r.kind == "who" then
            grey = r.grey == true
            local name = grey and C.dim or k:name_color(r.actor_kind, r.job, r.shade)
            local first = { parts = { { r.name, name }, { r.job_label and (" · " .. r.job_label), C.dim } } }
            local cells = who_cells(widths, first, { r.hits, r.value, r.share or "", "", "", "" },
                grey and C.dim or C.text)
            k:fighter(cells, r.actor_kind, r.job, r.shade, r.fill)
        else
            local px, color = SUB_PX * s, grey and C.dim or C.mid
            local first = { parts = { { r.name or r.label, color }, { r.type_text and (" · " .. r.type_text), C.dim } } }
            local cells = who_cells(widths, first, { r.hits, r.value, r.share or "", r.avg, r.max, r.mult }, color, px)
            cells[#cells].color = mult_color(r)
            k:row(cells, { indent = Z.SKILL_INDENT * s })
        end
    end
end

-- The card's "Whom it hit", across the body: each friend filled to his share in his colour, his name in it, the
-- types dim.
local function attacks_block(k, a, none)
    k:band("enemies", a.title, a.total)
    if #a.rows == 0 then
        k:row({ { none, color = C.dim } })
        return
    end
    for _, r in ipairs(a.rows) do
        k:fighter({ k:name_cell(r, true), { r.value, w = VALUE_W * k.scale, align = "right" } }, r.kind, r.job, r.shade,
            r.fill)
    end
end

-- The height `fill(kit)` takes `w` wide (nothing is drawn).
local function height_of(k, w, fill)
    local m = k:sub({ w = w, h = math.huge, page = 0 })
    fill(m)
    return m:height()
end

-- The card's title line: the title light purple, its sub dim at the right (who finished it in his colour), as wide as
-- its pieces laid out side by side.
local function card_title(k, c)
    local s = k.scale
    local tpx, small, pad = TITLE_PX * s, SMALL_PX * s, k.native and 0 or 8 * s
    local th = Z.CARD_TITLE_H * s
    k:unit(th, function(x, y, w)
        local sub = with_name(k, c.sub, c.killer, C.dim)
        local sw = math.min(k:spans_width(sub, small), w * 0.6)
        local title = k:fit(c.title, w - sw - math.max(3 * pad, GAP * s), tpx)
        k:text(x + pad, y + (th - tpx) / 2, C.enemy_label, title, tpx)
        k:spans(x + w - pad - sw, y + (th - small) / 2, sw, sub, small)
    end)
end

-- A kind's members, one line each ("0:18 · 8 000 HP · добил Alex", the killer in his colour), two side by side when
-- the column is wide enough.
local function individuals(k, list)
    if list == nil or #list == 0 then return end
    local s = k.scale
    local cols = k.w >= 2 * Z.INDIVIDUAL_W * s and 2 or 1
    local cw, rh, px, pad = k.w / cols, k.row_h, SUB_PX * s, 8 * s
    local left = k.native and 0 or pad
    for i = 1, #list, cols do
        k:unit(rh, function(x, y)
            for j = 0, cols - 1 do
                local d = list[i + j]
                if d then
                    k:spans(x + j * cw + left, y + (rh - px) / 2, cw - left - pad,
                        with_name(k, d.line or d.text, d.killer, C.dim), px)
                end
            end
        end)
    end
end

-- The main column of the Enemies tab: the card's title line, a kind's members, then the game's block and the types
-- (side by side when the column is wide enough; native: and the page holds the taller one, else they page by rows).
local function main_column(k, c)
    card_title(k, c)
    individuals(k, c.deaths)
    local gap = Z.COLUMN_GAP * k.scale
    local cw = (k.w - gap) / 2
    local function game(m) game_block(m, c.game) end
    local function types(m) types_block(m, c.types) end
    local together = k.w >= Z.TWO_COLUMNS * k.scale and math.max(height_of(k, cw, game), height_of(k, cw, types))
    if together and (not k.native or together <= k.h) then
        k:unit(together, function(x, y)
            game(k:sub({ x = x, y = y, w = cw, h = math.huge, page = 1 }))
            types(k:sub({ x = x + cw + gap, y = y, w = cw, h = math.huge, page = 1 }))
        end)
    else
        game(k)
        types(k)
    end
end

-- Enemies: at the top the list on the left (LIST_ROWS rows a page, and a line for its page when it has more; on page
-- 1) and the main column; under both, across the body, who dealt what and whom it hit (they page).
local function enemies_tab(k, m)
    local s = k.scale
    local lw = math.min(Z.LIST_W * s, k.w * 0.4)
    local gap = Z.LIST_GAP * s
    local mw = math.max(1, k.w - lw - gap)
    local c = m.card
    local n = #m.list.rows
    local list_h = math.min(k.h, (Z.LIST_TITLE_H + math.min(n, LIST_ROWS) * Z.LIST_ROW_H
        + (n > LIST_ROWS and LIST_PAGE_H or 0)) * s)
    if k.page == 1 then enemy_list(k, m.list, m.sel, k.x, k.y, lw, list_h) end
    local top_h = list_h
    if c then
        main_column(k:column({ x = k.x + lw + gap, w = mw }), c)
        top_h = k:pages() > 1 and k.h or math.max(list_h, k:height())
        if k:pages() == 1 and k:height() < list_h then k:unit(list_h - k:height()) end
    end
    if k.page == 1 then k:rect(k.x + lw + gap / 2, k.y, k.x + lw + gap / 2 + k.hair, k.y + top_h, C.border) end
    if c == nil then return 1, list_h end
    -- without the fight's detail every measured block says no_data, else an empty one says there were no hits (who
    -- dealt what: no damage, when there were hits)
    local none = c.types.empty == i18n.t("no_data") and c.types.empty or i18n.t("jno_hits")
    who_block(k, c.who, c.who.empty or none)
    attacks_block(k, c.attacks, none)
    return k:pages(), math.max(k:used(), k.page == 1 and list_h or 0)
end

local DRAWERS = { summary = summary_tab, enemies = enemies_tab }

-- The body of the current tab in the kit k; returns the pages it took and the height it used on k.page.
local function draw_body(k, state)
    local m = state.body
    if m == nil then return 1, 0 end
    local drawer = DRAWERS[state.tab] or Tabs[state.tab]
    if not drawer then
        k:row({ { i18n.t("no_data"), color = C.dim } })
        return k:pages(), k:used()
    end
    local pages, used = drawer(k, m)
    return pages or k:pages(), used or k:used()
end

-- The page to draw: state.page, at most the pages this body took when it was last drawn (a smaller window or a
-- larger scale can leave fewer).
local function page_of(state)
    local page = math.max(1, math.tointeger(state.page) or 1)
    local known = type(state.body) == "table" and last_pages[state.body]
    if known and page > known then page = known end
    return page
end

-- The journal in the window of the kit k (frame: a kit on the background list): the tabs, the bronze line, the
-- fight's line, the numbers, the body of the current tab (paged in the largest window's room, max_h high) and its
-- pager, the hint; notes the height all that took for the next frame's window, and returns it.
local function fill(k, frame, state, actions, max_h)
    local s = k.scale
    local wx, wy, ww = k.x, k.y, k.w
    local margin = k.native and N_MARGIN * ww or MARGIN * s
    local x, w = wx + margin, ww - 2 * margin
    local y = wy + Z.TAB_TOP * s
    tab_row(k, state.tab, x, y, w)
    y = y + Z.TAB_H * s
    if k.native then
        k:rule(wx + N_RULE_MARGIN * ww, wx + (1 - N_RULE_MARGIN) * ww, y + N_RULE_Y * s, N_RULE_H * s)
        y = y + Z.RULE_H * s
    else
        local line = math.max(1, round(s))
        frame:rect(wx + 1, y, wx + ww - 1, y + line, C.bronze)
        y = y + line
    end
    local h = state.header or {}
    header_line(k, h, x, y, w)
    y = y + Z.HEAD_H * s
    local ch = number_cards(k, h.numbers or {}, x, y, w)
    if ch > 0 then y = y + ch + Z.BODY_GAP * s end
    k:line(x, x + w, y)
    y = y + Z.BODY_TOP * s

    local foot = (Z.HINT_GAP + HINT_H + Z.BOTTOM) * s
    local room = math.max(1, wy + max_h - PAGER_H * s - foot - y)
    local page = page_of(state)
    local body = k:sub({ x = x, y = y, w = w, h = room, page = page })
    local pages, used = draw_body(body, state)
    pages = math.max(1, math.tointeger(pages) or 1)
    actions.pages = pages
    if type(state.body) == "table" then last_pages[state.body] = pages end
    -- a page before the last is as tall as the room, so its pager stays where it is
    if page < pages then used = room end
    y = y + math.max(0, math.min(room, tonumber(used) or room))
    if pages > 1 then
        pager(k, math.min(page, pages), pages, x, y, w)
        y = y + PAGER_H * s
    end
    -- a short body: the hint still at the bottom of the least window
    y = math.max(y, wy + least_h(s) - foot)
    hint_line(k, state.hint, x, y + Z.HINT_GAP * s, w)
    last_h = math.ceil(y + foot - wy)
    return last_h
end

function JournalUI.draw(state, settings)
    local actions = new_actions()
    actions.pages = 1
    Z = Gfx.native() and NATIVE or IMGUI
    if epoch ~= Gfx.epoch() then missing, epoch = {}, Gfx.epoch() end
    local max_h
    local err = Kit.panel({
        name = "DD2DamageMeter journal", missing = missing, actions = actions, vine = N_VINES,
        place = function()
            local x, y, w, h, scale
            x, y, w, h, scale, max_h = geometry(Gfx.scale(settings.values))
            return x, y, w, h, scale
        end,
        fill = function(k, frame) return fill(k, frame, state, actions, max_h) end,
    })
    return actions, err
end

return JournalUI
