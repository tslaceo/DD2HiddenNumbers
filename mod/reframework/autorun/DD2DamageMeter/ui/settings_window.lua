-- The settings window: a dark panel like the journal's beside the meter window, with the title, every shown setting
-- in its group under a heading (one row each: its label at the left, its value at the right, ‹ › around a choice or a
-- number; the table of the meter's sections as rows of two cells under its line of column names, a dim «—» where a
-- window has no such section), the selected row lighter (on a table row its selected cell lighter still, with a
-- bronze line under it), under a thin line the help of the selected row, and the hint lines at the bottom (both
-- wrapped to the window's width; the help as high as the longest help of any row). Drawn in the journal's window
-- (Kit.panel) with its kit, from the model of settings_view.lua; no texts of its own but the key prompt. The rows that
-- do not fit page, and the page drawn is the one that holds the selected row (the table's column names over it again
-- when it goes on over a page). The mouse works while the REFramework menu is open (the buttons exist only then);
-- without it the window is only a picture and follows its keys (SettingsUI.KEYS), which the game receives too.
-- It sits on the side of the meter with more room on the display, its top at the meter's, inside the display; when
-- the display size cannot be read, right of the meter at its top. Its width is the widest row's as the font measures
-- it, every row and value of the language shown counted, within SettingsUI.FIT_MIN..FIT_MAX × scale; measured inside
-- the window once per language and scale and taken from the next frame on (SettingsUI.WIDTH × scale until then, or
-- when measuring fails). The help's and the hint's lines are measured once per model, hint and width the same way.
-- When the game draws the mod (ui/gfx.lua) it is one of its menus (the sizes NATIVE): leather with small vines, an
-- ornamental line under the title, thin lines between the rows, the menu's light on the selected one. Another epoch of
-- the drawing (a glyph's width learned late) measures everything again; until then what was measured stays.
--
-- SettingsUI.draw(state, settings) -> actions, err
--   state   = { model = SettingsView.build(...), sel = the selected row's index, col = the selected cell of a table
--             row (1 | 2), waiting = the setting that waits for a key | nil }
--   actions = { select = row index | nil, col = 1|2|nil (the cell clicked), select_step = -1|0|1, step = -1|0|1,
--               group_step = -1|0|1, activate = boolean (Enter: a switch flips, a key row waits for a key),
--               close = boolean }
--   err     = nil, or the message of an error caught while drawing. draw never raises: whatever it had started
--             (window, font sizes, colour) is ended again, and the actions gathered up to the failure are returned.
-- Button ids: "##dd2dm_srow:<key>" (select; on a switch, a key row or a table cell activate too: a cell's key is
-- its switch's, a table row's own button is over its label and only selects), "##dd2dm_sprev:<key>" /
-- "##dd2dm_snext:<key>" (select and step -1 / +1), "##dd2dm_sclose" (close).
-- SettingsUI.KEYS = { [vk] = { action field, value } }; SettingsUI.key_actions(pressed: table<vk, true>) -> actions
--   (the same fields; two keys of one field add up, at most 1 either way)
-- SettingsUI.missing() -> { name }: the imgui calls found missing (get_display_size, set_next_window_size, and the
--   kit's gradient), in order; SettingsUI.reset() forgets them and what was measured.
local i18n = require("DD2DamageMeter/i18n")
local Gfx = require("DD2DamageMeter/ui/gfx")
local Kit = require("DD2DamageMeter/ui/kit")
local Overlay = require("DD2DamageMeter/ui/overlay")
local SettingsView = require("DD2DamageMeter/settings_view")

local SettingsUI = {}

-- Where it goes, in pixels: EDGE from the display's edges; without the display size, at most FALLBACK_H tall.
local EDGE, FALLBACK_H = 16, 720
local METER_PAD = 8      -- imgui's padding on each side of the meter's content

-- Sizes in pixels at scale 1.
local TITLE_PX, SMALL_PX = 16, 12
local GAP = 12                 -- between the meter and the window
local BODY_GAP, HELP_TOP, HELP_LINES, HELP_GAP = 8, 4, 2, 4 -- the help: under its thin line, two lines until measured
local BTN_W, ARROW_W, PAD = 24, 20, 8
local CELL_MARK = 2            -- the bronze line under a table's selected cell
-- The sizes that the two looks have apart:
--   WIDTH, FIT_MIN, FIT_MAX, MIN_W   the window's width is the widest row's (its label and widest value with the ‹ ›,
--                      the gaps and the margins) as the font measures them in the language shown, within
--                      FIT_MIN..FIT_MAX; WIDTH until it is measured or when measuring fails; MIN_W: the least it takes
--                      when neither side of the meter has its width
--   MARGIN, TOP, BOTTOM   the window's edges (native: past the vines, see edges)
--   HEAD_H             the title line; RULE_H: the native ornamental line under it; BODY_TOP: above the rows
--   ROW_H, BAND_H      a row, a group's heading; COLS_H, CELL_W: the table's line of column names, a cell
--   HINT_LINE          a line of the help and of the hint
local IMGUI = {
    WIDTH = 360, FIT_MIN = 320, FIT_MAX = 480, MIN_W = 300, MARGIN = 10, TOP = 6, BOTTOM = 6, HEAD_H = 32, RULE_H = 0,
    BODY_TOP = 6, ROW_H = Kit.ROW_H, BAND_H = Kit.BAND_H, COLS_H = 16, CELL_W = 64, HINT_LINE = 16,
}
local NATIVE = {
    WIDTH = 500, FIT_MIN = 420, FIT_MAX = 660, MIN_W = 400, TOP = 4, BOTTOM = 6, HEAD_H = 28, RULE_H = 14,
    BODY_TOP = 2, ROW_H = 22, BAND_H = Kit.NATIVE.BAND_H, COLS_H = 18, CELL_W = 80, HINT_LINE = 18,
}
-- native: the sides and the vines' size as shares of the window's width, the ornamental line's middle and height, how
-- strong the light on the row of a selected cell is
local N_MARGIN, N_VINES = 0.085, 0.24
local N_RULE_Y, N_RULE_H, N_PAIR_LIGHT = 6, 10, 0.45
SettingsUI.WIDTH, SettingsUI.FIT_MIN, SettingsUI.FIT_MAX = IMGUI.WIDTH, IMGUI.FIT_MIN, IMGUI.FIT_MAX
local DASH = "—" -- a table cell of a window without that section

local C = Kit.COLORS

SettingsUI.KEYS = {
    [0x26] = { "select_step", -1 }, [0x28] = { "select_step", 1 }, -- Up / Down: the selection
    [0x25] = { "step", -1 }, [0x27] = { "step", 1 },               -- Left / Right: the value
    [0x21] = { "group_step", -1 }, [0x22] = { "group_step", 1 },   -- PgUp / PgDn: the groups
    [0x0D] = { "activate", true },                                   -- Enter
}

local function new_actions()
    return { select = nil, col = nil, select_step = 0, step = 0, group_step = 0, activate = false, close = false }
end

function SettingsUI.key_actions(pressed)
    local a = new_actions()
    for vk, down in pairs(pressed or {}) do
        local key = SettingsUI.KEYS[vk]
        if key and down then
            if key[2] == true then
                a[key[1]] = true
            else
                a[key[1]] = math.max(-1, math.min(1, a[key[1]] + key[2]))
            end
        end
    end
    return a
end

local missing
local Z = IMGUI  -- the sizes of the look this frame is drawn in
local epoch      -- the drawing's (Gfx.epoch) that `missing` and what was measured belong to
-- What was measured of the texts, one frame late (the window's size is given before its texts can be measured):
-- `fitted` the width for the language and scale it was measured at (w nil: measuring failed); `help_fit` every shown
-- row's help wrapped to the body's width and the most lines one takes; `hint_fit` the hint's lines wrapped to it. Each
-- with the epoch it was measured in: of an earlier one it is measured again, and still used until then.
local fitted, help_fit, hint_fit

function SettingsUI.reset()
    missing, epoch = {}, Gfx.epoch()
    fitted, help_fit, hint_fit = nil, nil, nil
end
SettingsUI.reset()

-- The look of this frame. Another one forgets what was measured in the last; another epoch the calls found missing.
local function begin_look()
    local sizes = Gfx.native() and NATIVE or IMGUI
    if sizes ~= Z then
        Z = sizes
        fitted, help_fit, hint_fit = nil, nil, nil
    end
    if epoch ~= Gfx.epoch() then missing, epoch = {}, Gfx.epoch() end
end

function SettingsUI.missing()
    local list = Kit.missing()
    for name in pairs(missing) do list[#list + 1] = name end
    table.sort(list)
    return list
end

local round = Kit.round

-- The width the window takes at scale s: the measured one for the language shown and s, else WIDTH × s.
local function width_at(s)
    if fitted and fitted.w and fitted.lang == i18n.lang() and fitted.scale == s then return fitted.w end
    return Z.WIDTH * s
end

-- What the content keeps off the sides, the top and the bottom of a window w wide.
local function edges(w, s)
    if Z == IMGUI then return Z.MARGIN * s, Z.TOP * s, Z.BOTTOM * s end
    local vines = Kit.vines(N_VINES, w)
    return N_MARGIN * w, vines.top + Z.TOP * s, vines.bottom + Z.BOTTOM * s
end

-- x and w of the window and the display's height (nil when unknown): beside the meter on the side with more room.
local function place_x(v)
    local s = Gfx.scale(v)
    local mx = v.window_x
    local mw = Overlay.WIDTH * s + 2 * METER_PAD
    local gap, w = GAP * s, width_at(s)
    local dw, dh = Kit.display_size(missing)
    if not dw then return round(mx + mw + gap), round(w), nil end
    local right = dw - (mx + mw) - gap - EDGE
    local left = mx - gap - EDGE
    w = math.max(1, math.min(w, math.max(right, left, Z.MIN_W * s), dw - 2 * EDGE))
    local x = right >= left and mx + mw + gap or mx - gap - w
    x = math.max(EDGE, math.min(x, dw - EDGE - w))
    return round(x), round(w), dh
end

-- The hint's lines (one per "\n").
local function lines_of(text)
    local list = {}
    for line in (tostring(text) .. "\n"):gmatch("(.-)\n") do list[#list + 1] = line end
    return list
end

-- `text` in lines at most w wide at px, broken between words (a word wider than w alone, cut with "..").
local function wrap(k, text, w, px)
    local lines, line = {}, nil
    for word in text:gmatch("%S+") do
        local try = line and (line .. " " .. word) or word
        if line and k:width(try, px) > w then
            lines[#lines + 1] = line
            line = word
        else
            line = try
        end
    end
    lines[#lines + 1] = line
    for i, l in ipairs(lines) do lines[i] = k:fit(l, w, px) end
    return lines
end

-- What the title line takes with everything it can have: the title, the page, the ×.
local function title_width(k, title)
    local s = k.scale
    local page = 0
    for n = 1, 9 do page = math.max(page, k:width(i18n.t("jpage", n, n), SMALL_PX * s)) end
    return k:width(title, TITLE_PX * s) + page + (BTN_W + 2 * PAD) * s
end

-- The width the rows ask for at the kit's scale: the widest of each row's label and widest value (a choice or a
-- number between its ‹ ›, a switch, a key with its prompt too, a table row's two cells), the gaps and the margins;
-- within FIT_MIN..FIT_MAX × scale. Every row counts, shown or not, so that no setting changes the width. native: the
-- title line counts too, and the width is a whole number of pixels, rounded up: the widest row has to fit in it.
local function rows_width(k, title)
    local s = k.scale
    local pad, btn, cw = PAD * s, ARROW_W * s, Z.CELL_W * s
    local widest = 0
    for _, row in ipairs(SettingsView.texts(i18n)) do
        local value = 0
        for _, text in ipairs(row.values) do value = math.max(value, k:width(text)) end
        local need
        if row.kind == "pair" then
            need = 2 * cw + 2 * pad
        elseif row.kind == "choice" or row.kind == "number" then
            need = value + 2 * btn + 2 * pad
        else
            if row.kind == "key" then value = math.max(value, k:width(i18n.t("press_a_key"))) end
            need = value + 3 * pad
        end
        widest = math.max(widest, k:width(row.label) + need)
    end
    local w = widest + 2 * (Z.MARGIN or 0) * s
    if k.native then w = math.max(widest, title_width(k, title)) / (1 - 2 * N_MARGIN) end
    if w ~= w or w <= 0 or w == math.huge then return nil end
    if k.native then w = math.ceil(w) end
    return math.max(Z.FIT_MIN * s, math.min(Z.FIT_MAX * s, w))
end

-- Measures the width once for each language and scale (a failure counts as measured: WIDTH until either changes).
local function fit_width(k, title)
    local lang, s = i18n.lang(), k.scale
    if fitted and fitted.lang == lang and fitted.scale == s and fitted.epoch == epoch then return end
    local ok, w = pcall(rows_width, k, title)
    fitted = { lang = lang, scale = s, epoch = epoch, w = ok and w or nil }
end

-- The help of every shown row of model m wrapped to w at px, and the most lines one takes; again only for another
-- model, width or size.
local function fit_help(k, m, w, px)
    local old = help_fit
    if old and old.model == m and old.w == w and old.px == px and old.epoch == epoch then return old end
    local fit = { model = m, w = w, px = px, epoch = epoch, lines = {}, n = 1 }
    for _, g in ipairs(m.groups) do
        for _, row in ipairs(g.rows) do
            local lines = wrap(k, row.help, w, px)
            fit.lines[row.index] = lines
            fit.n = math.max(fit.n, #lines)
        end
    end
    help_fit = fit
    return fit
end

-- The hint's lines, each wrapped to w at px; again only for another hint, width or size.
local function fit_hint(k, text, w, px)
    local old = hint_fit
    if old and old.text == text and old.w == w and old.px == px and old.epoch == epoch then return old end
    local lines = {}
    for _, line in ipairs(lines_of(text)) do
        for _, part in ipairs(wrap(k, line, w, px)) do lines[#lines + 1] = part end
    end
    hint_fit = { text = text, w = w, px = px, epoch = epoch, lines = lines }
    return hint_fit
end

-- Where the texts of a row h high at y start: in its middle; native: in the middle of what its thin line leaves.
local function text_top(k, y, h)
    return y + (h - (k.native and k.edge or 0) - k.px) / 2
end

-- A table row's content: its label at the left, at the right its two cells (a switch's value, or a dim «—» where the
-- window has no such section); selected, the cell `col` lighter still with a bronze line under it. A click on a cell
-- selects it and flips its switch; on the label it only selects the row.
local function draw_pair(k, row, selected, col, x, y, w)
    local s = k.scale
    local h, pad, cw = Z.ROW_H * s, PAD * s, Z.CELL_W * s
    local a = k.actions
    local cells_x = x + w - 2 * cw
    local ty = text_top(k, y, h)
    col = col == 2 and 2 or 1
    if not row.cells[col] then col = 3 - col end
    if k:button("##dd2dm_srow:" .. row.key, x, y, math.max(1, cells_x - x), h) then a.select = row.index end
    for c = 1, 2 do
        local cell, cx = row.cells[c], cells_x + (c - 1) * cw
        local text, color = DASH, C.dim
        if cell then
            if selected and c == col then
                k:selected(cx, y, cx + cw, y + h)
                k:rect(cx, y + h - math.max(1, round(CELL_MARK * s)), cx + cw, y + h, C.bronze)
            end
            if k:button("##dd2dm_srow:" .. cell.key, cx, y, cw, h) then
                a.select, a.col, a.activate = row.index, c, true
            end
            text, color = cell.value, cell.on and C.ok or C.dim
        end
        k:text(cx + (cw - k:width(text)) / 2, ty, color, text)
    end
    k:text(x + pad, ty, C.text, k:fit(row.label, cells_x - x - 2 * pad))
end

-- The table's line of column names, over its cells.
local function columns_line(k, columns, x, y, w)
    local s = k.scale
    local cw, px = Z.CELL_W * s, SMALL_PX * s
    local cells_x = x + w - 2 * cw
    for c, name in ipairs(columns) do
        local text = k:fit(name, cw, px)
        k:text(cells_x + (c - 1) * cw + (cw - k:width(text, px)) / 2, y + (Z.COLS_H * s - px) / 2, C.dim, text, px)
    end
end

-- One row at (x, y), `w` wide: the selection's light and mark, the label at the left, the value at the right (the
-- key prompt while it waits; ‹ › around a choice or a number), and its buttons; a table row's cells (col: the
-- selected one).
local function draw_row(k, row, selected, col, waiting, x, y, w)
    local s = k.scale
    local h, pad = Z.ROW_H * s, PAD * s
    local a = k.actions
    if k.native then k:line(x + pad, x + w - pad, y + h - k.edge) end
    if selected then k:selected(x, y, x + w, y + h, C.bronze, row.kind == "pair" and N_PAIR_LIGHT or nil) end
    if row.kind == "pair" then return draw_pair(k, row, selected, col, x, y, w) end
    local value, color = row.value, C.text
    if waiting == row.key then
        value, color = i18n.t("press_a_key"), C.bronze
    elseif row.kind == "switch" then
        color = row.on and C.ok or C.dim
    end
    local ty = text_top(k, y, h)
    local vw = k:width(value)
    local right = x + w - pad
    if row.kind == "choice" or row.kind == "number" then
        local btn = ARROW_W * s
        local next_x = x + w - btn
        local value_x = next_x - vw
        local prev_x = value_x - btn
        if k:button("##dd2dm_srow:" .. row.key, x, y, math.max(1, prev_x - x), h) then a.select = row.index end
        if k:glyph("##dd2dm_sprev:" .. row.key, "‹", prev_x, y, btn, h) then a.select, a.step = row.index, -1 end
        if k:glyph("##dd2dm_snext:" .. row.key, "›", next_x, y, btn, h) then a.select, a.step = row.index, 1 end
        k:text(value_x, ty, color, value)
        right = prev_x
    else
        if k:button("##dd2dm_srow:" .. row.key, x, y, w, h) then a.select, a.activate = row.index, true end
        right = right - vw
        k:text(right, ty, color, value)
    end
    k:text(x + pad, ty, C.text, k:fit(row.label, right - x - 2 * pad))
end

-- The body: each group's heading (and a table's line of column names) together with its first row (so a heading
-- never ends a page alone), then its other rows; a table row that starts a page has the column names over it again.
-- Returns the page of the selected row, and that row.
local function lay_out(k, m, state)
    local s = k.scale
    local band_h, row_h, cols_h = Z.BAND_H * s, Z.ROW_H * s, Z.COLS_H * s
    local inset = k.native and PAD * s or 0 -- a heading over its rows' labels: the light of a row reaches past both
    local sel, col, waiting = state.sel, state.col, state.waiting
    local sel_page, sel_row
    for _, g in ipairs(m.groups) do
        local head_h = band_h + (g.columns and cols_h or 0)
        for j, row in ipairs(g.rows) do
            local first = j == 1
            local again = not first and g.columns and row.kind == "pair" and not k:fits(row_h)
            local h = first and head_h + row_h or again and cols_h + row_h or row_h
            local page = k:unit(h, function(x, y, w)
                if first then
                    local head = k:sub({ x = x + inset, y = y, w = w - 2 * inset, h = math.huge, page = 1 })
                    head:band("damage", g.heading)
                    y = y + band_h
                end
                if (first or again) and g.columns then
                    columns_line(k, g.columns, x, y, w)
                    y = y + cols_h
                end
                draw_row(k, row, row.index == sel, col, waiting, x, y, w)
            end)
            if row.index == sel then sel_page, sel_row = page, row end
        end
    end
    return sel_page, sel_row
end

-- The title at the left; at the right, with the menu open, × (close), and the page when there is more than one.
local function title_line(k, title, page, pages, x, y, w)
    local s = k.scale
    local hh, btn = Z.HEAD_H * s, BTN_W * s
    local right = x + w
    if k.interactive then
        right = right - btn
        if k:glyph("##dd2dm_sclose", "×", right, y, btn, hh) then k.actions.close = true end
        right = right - PAD * s
    end
    if pages > 1 then
        local small = SMALL_PX * s
        local text = i18n.t("jpage", page, pages)
        right = right - k:width(text, small)
        k:text(right, y + (hh - small) / 2, C.dim, text, small)
        right = right - PAD * s
    end
    local px = TITLE_PX * s
    k:text(x, y + (hh - px) / 2, C.text, k:fit(title, right - x, px), px)
end

-- Where the window goes and what fits in it: x, y, w, h, the lines the help and the hint take (as measured last, see
-- fill), the body's width and whether every row fits (else the body pages). The body is as tall as its rows, the
-- window at most what the display allows; the help is as high as the longest help of any row, so that the window
-- keeps its height whichever row is selected.
local function measure(state, v)
    local s = Gfx.scale(v)
    local m = state.model
    local L = { line = math.max(1, round(s)) }
    L.help_n = help_fit and help_fit.n or HELP_LINES
    L.hint_n = hint_fit and hint_fit.text == m.hint and #hint_fit.lines or #lines_of(m.hint)
    local dh
    L.x, L.w, dh = place_x(v)
    L.margin, L.top, L.bottom = edges(L.w, s)
    L.bw = L.w - 2 * L.margin
    local count = Kit.new({ x = 0, y = 0, w = L.bw, h = math.huge, scale = s, page = 0 })
    lay_out(count, m, state)
    local fixed = (Z.HEAD_H + Z.RULE_H + Z.BODY_TOP + BODY_GAP + HELP_TOP + L.help_n * Z.HINT_LINE + HELP_GAP
        + L.hint_n * Z.HINT_LINE) * s + L.top + L.bottom + 2 * L.line
    local content = fixed + count:height()
    local room = (dh or FALLBACK_H) - 2 * EDGE
    L.fits = content <= room
    L.h = L.fits and math.ceil(content) or math.max(1, math.floor(room))
    local y = v.window_y
    if dh then y = math.max(EDGE, math.min(y, dh - EDGE - L.h)) end
    L.y = round(y)
    return L
end

-- The window's content in the kit k (frame: a kit on the background list): the title line, the bronze line, the page
-- of the body that holds the selection, the thin line and the selected row's help, the hint (both wrapped to the
-- body's width). First what has to be measured, once: the width for the next frames, the help's and the hint's lines
-- (drawn now; their heights count from the next frame, until then at most the lines that L has room for are drawn).
local function fill(k, frame, state, L)
    local s = k.scale
    local m = state.model
    local hpx = SMALL_PX * s
    fit_width(k, m.title)
    local help = fit_help(k, m, L.bw, hpx)
    local hint = fit_hint(k, m.hint, L.bw, hpx)
    local x = k.x + L.margin
    local head_y = k.y + L.top
    local y = head_y + Z.HEAD_H * s
    if k.native then
        k:rule(x, x + L.bw, y + N_RULE_Y * s, N_RULE_H * s)
    else
        frame:rect(k.x + 1, y, k.x + k.w - 1, y + L.line, C.bronze)
    end
    y = y + Z.RULE_H * s + L.line + Z.BODY_TOP * s
    local hint_y = k.y + k.h - L.bottom - L.hint_n * Z.HINT_LINE * s
    local help_y = hint_y - (HELP_GAP + L.help_n * Z.HINT_LINE) * s
    local rule_y = help_y - HELP_TOP * s - L.line
    local body_h = L.fits and math.huge or math.max(1, rule_y - BODY_GAP * s - y)
    -- which page holds the selection, then that page
    local pass = k:sub({ x = x, y = y, w = L.bw, h = body_h, page = 0 })
    local page, row = lay_out(pass, m, state)
    title_line(k, m.title, page or 1, pass:pages(), x, head_y, L.bw)
    lay_out(k:sub({ x = x, y = y, w = L.bw, h = body_h, page = page or 1 }), m, state)

    if k.native then k:line(x, x + L.bw, rule_y) else frame:rect(x, rule_y, x + L.bw, rule_y + L.line, C.border) end
    local lines = row and help.lines[row.index] or {}
    for i = 1, math.min(#lines, L.help_n) do
        local ly = help_y + (i - 1) * Z.HINT_LINE * s
        k:text(x, ly + (Z.HINT_LINE * s - hpx) / 2, C.mid, lines[i], hpx)
    end
    for i = 1, math.min(#hint.lines, L.hint_n) do
        local ly = hint_y + (i - 1) * Z.HINT_LINE * s
        k:text(x, ly + (Z.HINT_LINE * s - hpx) / 2, k.native and C.faint or C.dim, hint.lines[i], hpx)
    end
end

function SettingsUI.draw(state, settings)
    local actions = new_actions()
    begin_look()
    local L
    local err = Kit.panel({
        name = "DD2DamageMeter settings", missing = missing, actions = actions, vine = N_VINES,
        place = function()
            L = measure(state, settings.values)
            return L.x, L.y, L.w, L.h, Gfx.scale(settings.values)
        end,
        fill = function(k, frame) fill(k, frame, state, L) end,
    })
    return actions, err
end

return SettingsUI
