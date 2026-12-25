-- The settings window, laid out and moving as the game's own Options: its pages at the left with the rows of the chosen
-- one beside them; a confirm goes into the rows, the columns slide left and the help of the chosen row comes in at the
-- right; back does the same the other way. Drawn from the model of settings_view.lua, which also says where the choice
-- goes; no game logic and no texts of its own.
-- One window for every page, W x H units (ui/journal_pen.lua: Pen.place) at the setting's scale, in the middle of the
-- display, its top TOP_SHARE of the display's height from the top; at most WIDEST of a 16:9 display's width, so that the
-- meter, which shows every change at once, is seen beside it. It lies over the meter where the two meet (Kit.panel's
-- `over`) and is drawn after it; SettingsUI.introduce puts it over the meter for the mouse too.
-- A row: its name, its value, a thin line under it; the arrows at the value of the chosen one, which is white. In the
-- table of the meter's sections the strip lies on the chosen cell.
-- The movement goes by the time that has passed, whatever the frames: the columns slide evenly for SLIDE s, the strip
-- under what is chosen flies there from where it is for FLY s, the pages fade out before they reach the window's edge.
-- The mouse works while the REFramework menu is open (the buttons exist only then): a page, a row, its arrows, a cell,
-- every key's sign at the bottom, which does what its key does. Without the menu the window is only a picture and
-- follows its keys (SettingsUI.KEYS), which the gamepad's buttons stand for too (main/pad_keys.lua).
--
-- SettingsUI.draw(state, settings) -> actions, err
--   state   = { model = SettingsView.build(...), page, row, col = SettingsView.place(...), inside = whether the choice is
--             in the rows, waiting = the setting that waits for a key | nil, sure = the row that asks for a second
--             confirm | nil, from_journal = whether back leads to the journal, sign = function(vk) -> tag | nil, name
--             (what the signs of the keys are now), pad = whether they are the gamepad's, key_sign = the same as sign
--             for the keys that are values, motion = a table of the window's own for as long as it is open: where the
--             columns and the strip are; an empty one (or nil) puts them at their places at once }
--   actions = as SettingsView.act takes them: { page = index|nil, row = key|nil, col = 1|2|nil (what was clicked),
--             select_step = -1|0|1, step = -1|0|1, activate = boolean, back = boolean }
--   err     = nil, or the message of an error caught while drawing. draw never raises: whatever it had started
--             (window, font sizes, colour) is ended again, and the actions gathered up to the failure are returned.
-- SettingsUI.introduce()   before the meter is drawn: imgui keeps the two in the order it got to know them
--   (Kit.introduce). Does something only the first time
-- Button ids: "##dd2dm_spage:<page id>"; "##dd2dm_srow:<key>" (a switch and a key row are confirmed too; the cell of a
-- table's row by its switch's key; the row's own is over its name and only chooses it), "##dd2dm_sprev:<key>" /
-- "##dd2dm_snext:<key>" (the arrows of a choice or a number), and of the hints "##dd2dm_sup", "##dd2dm_sdown",
-- "##dd2dm_sleft", "##dd2dm_sright", "##dd2dm_senter", "##dd2dm_sback", "##dd2dm_sclose" (back from the pages).
-- SettingsUI.place(settings, missing) -> x, y, w, h, u, scale   where the window goes (Pen.place)
-- SettingsUI.KEYS = { [vk] = { action field, value } }; SettingsUI.key_actions(pressed: table<vk, true>) -> actions
--   (the same fields; two keys of one field add up, at most 1 either way)
-- SettingsUI.missing() -> { name }: the imgui calls found missing (get_display_size, set_next_window_size), in order;
--   SettingsUI.reset() forgets them and what was measured.
local i18n = require("DD2DamageMeter/i18n")
local Gfx = require("DD2DamageMeter/ui/gfx")
local Kit = require("DD2DamageMeter/ui/kit")
local Pen = require("DD2DamageMeter/ui/journal_pen")
local SceneText = require("DD2DamageMeter/ui/scene_text")

local SettingsUI = {}

local NAME = "DD2DamageMeter settings"      -- the window's for imgui
local W, H, LEFT, RIGHT = 1240, 830, 74, 1166
local TOP_SHARE, WIDEST = 250 / 1440, 2 / 3
local VINES = 230 / W                       -- their size as a share of the window's width
SettingsUI.W, SettingsUI.H = W, H

local C = Pen.COLORS
local TITLE, DIM = 0xFF8EA7B9, 0xFF56616A
local faded = SceneText.faded

local TITLE_Y, TITLE_PX, PAGE_Y, PAGE_GAP = 40, 30, 48.5, 22 -- the title, the page's name right of it
-- The two columns: the pages, and the rows SHIFT right of them until they take their place.
local TOP, ROW = 104, 48
local PAGES_W, SHIFT = 290, 320
local ROWS_W = RIGHT - LEFT - SHIFT
local STRIP_OUT, STRIP_LEFT = 10, 24        -- how far the strip reaches past the words; its left end at least
local LINE_W = 1.5
local PAGE_PX, NAME_PX, KEY_PX, ARROW_PX, HEAD_PX = 22, 20, 22, 17, 17
-- The texts of a row by its middle.
local PAGE_UP, NAME_UP, ARROW_UP, HEAD_UP = 12.5, 11.5, 9.5, 26
local NAME_X, ROOM_GAP = 8, 10
-- A value's middle from the rows' right end, its arrows' from there. The table: its second column's middle from the
-- rows' right end, the first one left of it; their names stand clear of the page's, which is over the rows' left half.
local VALUE_X, ARROW_X = 178, 162
local CELL_X, COLUMN = 108, 190
local ARROW_HALF, CELL_HALF = 18, COLUMN / 2
-- The help: its place right of the rows, its lines.
local HELP_X, HELP_Y, HELP_LINE = 40, 11, 28
local HELP_W = RIGHT - LEFT - ROWS_W - HELP_X
local HINT_Y = H - 54

local SLIDE, FLY, FRAME = 11 / 60, 6 / 60, 1 / 60 -- seconds
local HELP_FROM = 0.8                       -- of the slide's way: from there the help comes in

local DASH = "—"                            -- a table's cell without a switch
-- imgui's font has no solid ones.
local ARROWS = { native = { "◀", "▶" }, imgui = { "‹", "›" } }

local ENTER, BACK, ESC, LEFT_KEY, UP_KEY, RIGHT_KEY, DOWN_KEY = 0x0D, 0x08, 0x1B, 0x25, 0x26, 0x27, 0x28
SettingsUI.KEYS = {
    [UP_KEY] = { "select_step", -1 }, [DOWN_KEY] = { "select_step", 1 },
    [LEFT_KEY] = { "step", -1 }, [RIGHT_KEY] = { "step", 1 },
    [ENTER] = { "activate", true }, [BACK] = { "back", true },
}

-- What the hints' buttons do: as their keys.
local ID = "##dd2dm_s"
local HINTS = {
    [ID .. "up"] = SettingsUI.KEYS[UP_KEY], [ID .. "down"] = SettingsUI.KEYS[DOWN_KEY],
    [ID .. "left"] = SettingsUI.KEYS[LEFT_KEY], [ID .. "right"] = SettingsUI.KEYS[RIGHT_KEY],
    [ID .. "enter"] = SettingsUI.KEYS[ENTER], [ID .. "back"] = SettingsUI.KEYS[BACK],
    [ID .. "close"] = SettingsUI.KEYS[BACK],
}

local function new_actions()
    return { page = nil, row = nil, col = nil, select_step = 0, step = 0, activate = false, back = false }
end

local function put(a, what)
    if what[2] == true then
        a[what[1]] = true
    else
        a[what[1]] = math.max(-1, math.min(1, a[what[1]] + what[2]))
    end
end

function SettingsUI.key_actions(pressed)
    local a = new_actions()
    for vk, down in pairs(pressed or {}) do
        local key = SettingsUI.KEYS[vk]
        if key and down then put(a, key) end
    end
    return a
end

local missing   -- the imgui calls found missing (not tried again until reset)
local epoch     -- the drawing's (Gfx.epoch) that they and the help's lines belong to
local wrapped   -- the help in lines: { text, u, lines }, again only for another text or size

function SettingsUI.reset()
    missing, epoch, wrapped = {}, Gfx.epoch(), nil
    Kit.reset()
end
SettingsUI.reset()

local introduced = false
function SettingsUI.introduce()
    if introduced then return end
    introduced = true
    Kit.introduce(NAME)
end

function SettingsUI.missing()
    local list = {}
    for name in pairs(missing) do list[#list + 1] = name end
    table.sort(list)
    return list
end

-- Movement ------------------------------------------------------------------------------------------

-- How far the columns are on their way from the pages (0) to the rows (1).
local function slide(m, inside, now)
    local goal, way = inside and 1 or 0, math.max(0, now - (m.at or now)) / SLIDE
    if m.p == nil then m.p = goal end
    if goal > m.p then m.p = math.min(goal, m.p + way) else m.p = math.max(goal, m.p - way) end
    m.at = now
    return m.p
end

local PLACE = { "x0", "y0", "x1", "alpha" }

-- Where the strip is now: `to` is where it belongs, `what` it lies on; on something else than a frame ago it sets off
-- from where it is, also when that belongs to a column that moves.
local function fly(m, what, to, now)
    local s = m.strip
    if s == nil then
        s = { what = what, since = -math.huge, from = to }
        m.strip = s
    elseif s.what ~= what then
        s.what, s.since, s.from = what, now, { x0 = s.x0, y0 = s.y0, x1 = s.x1, alpha = s.alpha }
    elseif now < s.since then -- a clock that went back: from where it is, anew
        s.since, s.from = now, { x0 = s.x0, y0 = s.y0, x1 = s.x1, alpha = s.alpha }
    end
    local k = math.max(0, math.min(1, (now - s.since + FRAME) / FLY))
    for _, f in ipairs(PLACE) do s[f] = k < 1 and s.from[f] + (to[f] - s.from[f]) * k or to[f] end
    return s
end

-- Drawing -------------------------------------------------------------------------------------------
-- p: the pen; a: the actions; V: this frame's { p, keys (the pen of the keys that are values), state, a, t (how thick a
-- line is), pages_x, rows_x, right (the rows' right end), pages_alpha }.

local function line(V, x0, x1, y, alpha)
    V.p:rect(x0, y, x1, y + V.t, faded(C.line, alpha))
end

local function centred(p, x, y, s, px, color, w)
    s = p:fit(s, w, px)
    p:text(x - p:width(s, px) / 2, y, s, px, color)
end

local function draw_pages(V)
    local p, x, alpha = V.p, V.pages_x, V.pages_alpha
    if alpha <= 0 then return end
    line(V, x, x + PAGES_W, TOP, alpha)
    for i, page in ipairs(V.state.model.pages) do
        local y = TOP + (i - 1) * ROW
        if not V.state.inside and p:button(ID .. "page:" .. page.id, math.max(STRIP_LEFT, x - STRIP_OUT), y,
                x + PAGES_W + STRIP_OUT, y + ROW) then
            V.a.page = i
        end
        local color = i == V.state.page and C.white or C.name
        p:text(x + NAME_X, y + ROW / 2 - PAGE_UP, page.name, PAGE_PX, faded(color, alpha), PAGES_W - 2 * NAME_X)
        line(V, x, x + PAGES_W, y + ROW, alpha)
    end
end

-- A row's click: it is chosen, and what else came with it.
local function click(a, key, field, value)
    a.row = key
    if field then a[field] = value end
end

-- The two switches of a table's row; the chosen cell of the chosen row is white.
local function draw_cells(V, row, y, on)
    local p, a = V.p, V.a
    for c = 1, 2 do
        local cell, x = row.cells[c], V.right - CELL_X - (2 - c) * COLUMN
        if cell and p:button(ID .. "row:" .. cell.key, x - CELL_HALF, y, x + CELL_HALF, y + ROW) then
            click(a, row.key, "activate", true)
            a.col = c
        end
        local color = not cell and DIM or on and c == V.state.col and C.white or C.name
        centred(p, x, y + ROW / 2 - NAME_UP, cell and cell.value or DASH, NAME_PX, color, 2 * CELL_HALF - ROOM_GAP)
    end
    local name_end = V.right - CELL_X - COLUMN - CELL_HALF
    if p:button(ID .. "row:" .. row.key, V.rows_x - STRIP_OUT, y, name_end, y + ROW) then click(a, row.key) end
    return name_end
end

-- The value of any other row in the middle of its place, and the arrows of the chosen one; the row that waits for a
-- key says so. -> where the row's name has to end
local function draw_value(V, row, y, on, color)
    local p, a = V.p, V.a
    local x, middle, end_x = V.right - VALUE_X, y + ROW / 2, V.right + STRIP_OUT
    local steps = row.kind == "choice" or row.kind == "number"
    local arrows = on and row.kind ~= "key" and row.kind ~= "action"
    local button_end = end_x
    if arrows and steps then
        button_end = x - ARROW_X - ARROW_HALF
        if p:button(ID .. "prev:" .. row.key, button_end, y, x - ARROW_X + ARROW_HALF, y + ROW) then
            click(a, row.key, "step", -1)
        end
        if p:button(ID .. "next:" .. row.key, x + ARROW_X - ARROW_HALF, y, end_x, y + ROW) then
            click(a, row.key, "step", 1)
        end
    end
    if p:button(ID .. "row:" .. row.key, V.rows_x - STRIP_OUT, y, button_end, y + ROW) then
        click(a, row.key, "activate", not steps)
    end
    if V.state.waiting == row.key then
        return p:right(V.right - NAME_X, middle - NAME_UP, i18n.t(V.state.pad and "press_a_key_pad" or "press_a_key"),
            NAME_PX, C.gold)
    end
    if V.state.sure == row.key then
        return p:right(V.right - NAME_X, middle - NAME_UP, i18n.t("reset_sure"), NAME_PX, C.gold)
    end
    if row.kind == "key" then
        V.keys:sign(row.vk, x, middle, KEY_PX, 2 * (ARROW_X - ARROW_HALF))
    else
        centred(p, x, middle - NAME_UP, row.value, NAME_PX, color, 2 * (ARROW_X - ROOM_GAP))
    end
    if arrows then
        local signs = ARROWS[p.k.native and "native" or "imgui"]
        centred(p, x - ARROW_X, middle - ARROW_UP, signs[1], ARROW_PX, C.hint, 2 * ARROW_HALF)
        centred(p, x + ARROW_X, middle - ARROW_UP, signs[2], ARROW_PX, C.hint, 2 * ARROW_HALF)
    end
    return x - ARROW_X - ARROW_HALF
end

local function draw_rows(V)
    local p, page = V.p, V.state.model.pages[V.state.page]
    if page.columns then
        for c, name in ipairs(page.columns) do
            centred(p, V.right - CELL_X - (2 - c) * COLUMN, TOP - HEAD_UP, name, HEAD_PX, C.sand, 2 * CELL_HALF)
        end
    end
    line(V, V.rows_x, V.right, TOP)
    for i, row in ipairs(page.rows) do
        local y, on = TOP + (i - 1) * ROW, row.key == V.state.row
        local color, x = on and C.white or C.name, V.rows_x + NAME_X
        local name_end = row.cells and draw_cells(V, row, y, on) or draw_value(V, row, y, on, color)
        p:text(x, y + ROW / 2 - NAME_UP, row.label, NAME_PX, color, name_end - ROOM_GAP - x)
        line(V, V.rows_x, V.right, y + ROW)
    end
end

-- The strip under what is chosen: a page, a row, or a cell of the table.
local function draw_strip(V, now)
    local state, p = V.state, V.p
    local page = state.model.pages[state.page]
    local what, x0, x1, n, alpha
    if state.inside then
        what, x0, x1, n, alpha = page.id .. "." .. state.row, V.rows_x - STRIP_OUT, V.right + STRIP_OUT, 1, 1
        for i, row in ipairs(page.rows) do
            if row.key == state.row then n = i end
        end
        if state.col then
            local x = V.right - CELL_X - (2 - state.col) * COLUMN
            what, x0, x1 = what .. "." .. state.col, x - CELL_HALF, x + CELL_HALF
        end
    else
        what, n, alpha = page.id, state.page, V.pages_alpha
        x0, x1 = math.max(STRIP_LEFT, V.pages_x - STRIP_OUT), V.pages_x + PAGES_W + STRIP_OUT
    end
    local s = fly(V.motion, what, { x0 = x0, y0 = TOP + (n - 1) * ROW, x1 = x1, alpha = alpha }, now)
    if s.alpha > 0 then p:strip(s.x0, s.y0 + V.t, s.x1, s.y0 + ROW, s.alpha) end
end

-- `text` in lines at most HELP_W wide, broken at its spaces; a no-break space holds two words together and is drawn as
-- any other.
local function wrap(p, text)
    if wrapped and wrapped.text == text and wrapped.u == p.u then return wrapped.lines end
    local lines, last = {}, nil
    for word in text:gmatch("[^ ]+") do
        word = word:gsub("\u{A0}", " ")
        local more = last and last .. " " .. word or word
        if last and p:width(more, NAME_PX) > HELP_W then
            lines[#lines + 1], last = last, word
        else
            last = more
        end
    end
    lines[#lines + 1] = last
    wrapped = { text = text, u = p.u, lines = lines }
    return lines
end

local function draw_help(V, chosen)
    local alpha = (V.motion.p - HELP_FROM) / (1 - HELP_FROM)
    if alpha <= 0 then return end
    for i, s in ipairs(wrap(V.p, chosen.help)) do
        V.p:text(V.right + HELP_X, TOP + HELP_Y + (i - 1) * HELP_LINE, s, NAME_PX, faded(C.sand, alpha))
    end
end

-- What the keys do where the choice is now.
local function draw_hints(V, chosen, close_key)
    local state = V.state
    local list
    local select = { i18n.t("jselect"), { ID .. "up", UP_KEY }, { ID .. "down", DOWN_KEY } }
    local sides = { { ID .. "left", LEFT_KEY }, { ID .. "right", RIGHT_KEY } }
    if state.waiting then
        list = { { i18n.t("hint_cancel"), { ID .. "back", ESC } } }
    elseif not state.inside then
        list = { state.from_journal and { i18n.t("hint_back"), { ID .. "close", BACK } }
            or { i18n.t("jclose"), { ID .. "close", close_key } },
            { i18n.t("hint_confirm"), { ID .. "enter", ENTER } }, select }
    else
        list = { { i18n.t("hint_back"), { ID .. "back", BACK } } }
        if chosen.kind == "key" then
            list[2] = { i18n.t("hint_assign"), { ID .. "enter", ENTER } }
        elseif chosen.kind == "action" then
            list[2] = { i18n.t("hint_confirm"), { ID .. "enter", ENTER } }
        elseif chosen.cells then
            list[2] = { i18n.t("hint_change"), { ID .. "enter", ENTER } }
            if chosen.cells[1] and chosen.cells[2] then list[3] = { i18n.t("hint_column"), sides[1], sides[2] } end
        else
            list[2] = { i18n.t("hint_change"), sides[1], sides[2] }
            if chosen.kind == "number" and chosen.on ~= nil then
                list[3] = { i18n.t(chosen.on and "hint_turn_off" or "hint_turn_on"), { ID .. "enter", ENTER } }
            end
        end
        list[#list + 1] = select
    end
    local id = V.p:hints(RIGHT, HINT_Y, list)
    if id then put(V.a, HINTS[id]) end
end

local function fill(k, state, a, u, settings)
    local now, motion = Gfx.clock(), state.motion or {}
    local way = slide(motion, state.inside, now)
    local p = Pen.new(k, u, state.sign, missing)
    local rows_x = LEFT + SHIFT * (1 - way)
    local V = {
        p = p, keys = Pen.new(k, u, state.key_sign or state.sign, missing), state = state, a = a, motion = motion,
        t = math.max(1, Kit.round(LINE_W * u)) / u,
        pages_x = LEFT - SHIFT * way, rows_x = rows_x, right = rows_x + ROWS_W,
        pages_alpha = math.max(0, 1 - way * SHIFT / LEFT),
    }
    local page = state.model.pages[state.page]
    local chosen = page.rows[1]
    for _, row in ipairs(page.rows) do
        if row.key == state.row then chosen = row end
    end
    draw_strip(V, now)
    local x = p:text(LEFT, TITLE_Y, state.model.title, TITLE_PX, TITLE)
    if way > 0.5 then p:text(x + PAGE_GAP, PAGE_Y, page.name, PAGE_PX, faded(C.sand, 2 * way - 1)) end
    draw_pages(V)
    draw_rows(V)
    draw_help(V, chosen)
    draw_hints(V, chosen, settings.values.settings_key)
end

function SettingsUI.place(settings, missed)
    return Pen.place(settings.values, missed, W, H, TOP_SHARE, WIDEST)
end

function SettingsUI.draw(state, settings)
    local actions = new_actions()
    if epoch ~= Gfx.epoch() then missing, epoch, wrapped = {}, Gfx.epoch(), nil end
    local u
    local err = Kit.panel({
        name = NAME, missing = missing, actions = actions, vine = VINES, over = true,
        place = function()
            local x, y, w, h, scale
            x, y, w, h, u, scale = SettingsUI.place(settings, missing)
            return x, y, w, h, scale
        end,
        fill = function(k) fill(k, state, actions, u, settings) end,
    })
    return actions, err
end

return SettingsUI
