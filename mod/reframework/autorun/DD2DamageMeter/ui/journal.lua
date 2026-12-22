-- The journal's window: the row of tabs, the fight's line with the switch between the fights, the current tab's page
-- (ui/journal_tabs.lua) and the hints of the keys, drawn from the models of journal.lua and journal_tabs.lua as one of
-- the game's own menus. No game logic and no texts of its own.
-- One window for every tab, Pen.W x Pen.H units (ui/journal_pen.lua) at the setting's scale, as large as what fits a
-- 16:9 display put into this one less EDGE at each side, in the middle, its top TOP_SHARE of the display's height from
-- the top (less where it is too high for that). It never changes its size with what it shows.
-- The mouse works while the REFramework menu is open (the buttons exist only then): the tabs, the rows of a list and
-- every key's sign, which does what its key does. Without the menu the window is only a picture and the journal follows
-- its keys (JournalUI.KEYS), which the game receives too.
--
-- JournalUI.draw(state, settings) -> actions, err
--   state   = { tab, header = Journal.header(...), body = the tab's model | nil (nothing under the fight's line),
--             sign = function(vk) -> tag | nil, name (a key's sign in the game and its name in letters) }
--   actions = { tab = id|nil, tab_step = -1|0|1, history = -1|0|1, select = integer|nil, select_step = -1|0|1,
--               close = boolean }
--   err     = nil, or the message of an error caught while drawing. draw never raises: whatever it had started
--             (window, font sizes, colour) is ended again, and the actions gathered up to the failure are returned.
-- Button ids: "jtab:<tab id>" (tab), "jtab_prev"/"jtab_next" (tab_step -1/+1), "jhist_prev"/"jhist_next" (history
-- -1/+1), "jrow:<index>" (select), "jsel_prev"/"jsel_next" (select_step -1/+1), "jclose" (close).
-- JournalUI.KEYS = { [vk] = { action field, step } }; JournalUI.key_actions(pressed: table<vk, true>) -> actions
--   (two keys of one field add up, at most 1 either way)
-- JournalUI.missing() -> { name }: the imgui calls found missing (get_display_size, set_next_window_size,
--   add_quad_filled), in order; JournalUI.reset() forgets them and what was measured.
local i18n = require("DD2DamageMeter/i18n")
local Gfx = require("DD2DamageMeter/ui/gfx")
local Journal = require("DD2DamageMeter/journal")
local Kit = require("DD2DamageMeter/ui/kit")
local Pen = require("DD2DamageMeter/ui/journal_pen")
local Tabs = require("DD2DamageMeter/ui/journal_tabs")

local JournalUI = {}

local C = Pen.COLORS
local W, L, R = Pen.W, Pen.LEFT, Pen.RIGHT

local WIDTH = 80 * Kit.FONT_SIZE            -- the window's in pixels at the scale 1
local UNIT = WIDTH / W
local BASE_W, BASE_H, EDGE = 1920, 1080, 16
local MOST = math.min((BASE_W - 2 * EDGE) / W, (BASE_H - 2 * EDGE) / Pen.H) -- the units of the largest window there
local TOP_SHARE = 0.075
local VINES = 0.138                         -- their size as a share of the window's width: clear of the row of tabs

local LEFT_KEY, UP_KEY, RIGHT_KEY, DOWN_KEY, NEWER_KEY, OLDER_KEY = 0x25, 0x26, 0x27, 0x28, 0x21, 0x22
JournalUI.KEYS = {
    [LEFT_KEY] = { "tab_step", -1 }, [RIGHT_KEY] = { "tab_step", 1 },
    [NEWER_KEY] = { "history", -1 }, [OLDER_KEY] = { "history", 1 },      -- PgUp / PgDn: a newer / an older fight
    [UP_KEY] = { "select_step", -1 }, [DOWN_KEY] = { "select_step", 1 },
}

-- The tabs with a list to choose in.
local LISTS = { enemies = true, skills = true }

-- The row of tabs: its two lines, the cell of a key at each end.
local TABS_Y0, TABS_Y1, CELL, TAB_PX = 40, 90, 50, 22
local LINE_W, POST_OUT = 1.5, 4             -- how thick the lines are; how far the outer uprights reach past them
-- The fight's line.
local FIGHT_Y, FIGHT_PX, NAMES_PX = 114, 24, 20
-- The hints at the bottom right: a word, before it its keys.
local HINT_Y, HINT_PX, SIGN_PX = 926, 19, 20
local SIGN_GAP, SIGN_APART, HINT_APART = 10, 3, 22
local SIGN_HALF = 15                        -- how far a sign reaches up and down, and its button

local function new_actions()
    return { tab = nil, tab_step = 0, history = 0, select = nil, select_step = 0, close = false }
end

function JournalUI.key_actions(pressed)
    local a = new_actions()
    for vk, down in pairs(pressed or {}) do
        local key = JournalUI.KEYS[vk]
        if key and down then a[key[1]] = math.max(-1, math.min(1, a[key[1]] + key[2])) end
    end
    return a
end

local missing   -- the imgui calls found missing (not tried again until reset)
local epoch     -- the drawing's (Gfx.epoch) that they belong to

function JournalUI.reset()
    missing, epoch = {}, Gfx.epoch()
    Kit.reset()
end
JournalUI.reset()

function JournalUI.missing()
    local list = {}
    for name in pairs(missing) do list[#list + 1] = name end
    table.sort(list)
    return list
end

-- The window's place and size on the display, and the pixels a unit takes.
local function geometry(values)
    local f = Gfx.factor()
    local dw, dh = Kit.display_size(missing)
    if not dw then dw, dh = BASE_W * f, BASE_H * f end
    local u = math.min(Gfx.scale(values) * UNIT, f * MOST)
    local w, h = Kit.round(W * u), Kit.round(Pen.H * u)
    return Kit.round((dw - w) / 2), Kit.round(math.min(dh * TOP_SHARE, (dh - h) / 2)), w, h, u
end

-- The names in the middle of equal parts between two lines, a key's sign in a cell of its own at each end.
local function tab_row(p, current, actions)
    local y0, y1 = TABS_Y0, TABS_Y1
    local middle = (y0 + y1) / 2
    local t = math.max(1, Kit.round(LINE_W * p.u)) / p.u
    p:rect(L, y0, R, y0 + t, C.line)
    p:rect(L, y1, R, y1 + t, C.line)
    p:rect(L, y0 - POST_OUT, L + t, y1 + t + POST_OUT, C.line)
    p:rect(R - t, y0 - POST_OUT, R, y1 + t + POST_OUT, C.line)
    local tabs = Journal.TABS
    local part = (R - L - 2 * CELL) / #tabs
    for i = 0, #tabs do
        local x = L + CELL + i * part
        p:rect(x, y0 + t, x + t, y1, C.line)
    end
    if p:button("jtab_prev", L, y0, L + CELL, y1) then actions.tab_step = -1 end
    if p:button("jtab_next", R - CELL, y0, R, y1) then actions.tab_step = 1 end
    p:sign(LEFT_KEY, L + CELL / 2, middle, TAB_PX, CELL - 4)
    p:sign(RIGHT_KEY, R - CELL / 2, middle, TAB_PX, CELL - 4)
    for i, id in ipairs(tabs) do
        local x = L + CELL + (i - 1) * part
        if p:button("jtab:" .. id, x, y0, x + part, y1) then actions.tab = id end
        local name = p:fit(i18n.t("jtab_" .. id), part - 20, TAB_PX)
        p:text(x + (part - p:width(name, TAB_PX)) / 2, middle - Pen.TEXT_MIDDLE * TAB_PX, name, TAB_PX,
            id == current and C.tab_on or C.tab)
    end
end

-- A key's sign with its right end at x, its middle at y, a button; returns where it starts, and whether it was clicked.
local function sign_button(p, id, vk, x, y)
    local w = p:sign_width(vk, SIGN_PX)
    local clicked = p:button(id, x - w, y - SIGN_HALF, x, y + SIGN_HALF)
    p:sign(vk, x - w / 2, y, SIGN_PX)
    return x - w, clicked
end

-- The fight's outcome, time and enemies; at the right end the switch between the fights, when there are several.
local function fight_line(p, h, actions)
    local right = R
    if h.fight then
        local y, clicked = FIGHT_Y + 13, nil
        right, clicked = sign_button(p, "jhist_next", OLDER_KEY, right, y)
        if clicked then actions.history = 1 end
        right = p:right(right - SIGN_GAP, FIGHT_Y + 3, h.fight, NAMES_PX, C.sand)
        right, clicked = sign_button(p, "jhist_prev", NEWER_KEY, right - SIGN_GAP, y)
        if clicked then actions.history = -1 end
    end
    local x = p:text(L, FIGHT_Y, h.outcome or "", FIGHT_PX, C.white, right - L)
    if h.time then x = p:text(x + 16, FIGHT_Y, h.time, FIGHT_PX, C.sand) end
    if not h.names then return end
    x = x + 34
    local room = right - 34 - x
    for i, names in ipairs(h.names) do
        if i == #h.names or p:width(names, NAMES_PX) <= room then
            p:text(x, FIGHT_Y + 3, names, NAMES_PX, C.sand, room)
            return
        end
    end
end

-- What the keys at the bottom do: from the right, a word and before it the signs of its keys.
local function hints(p, tab, close_key, actions)
    local y = HINT_Y + Pen.TEXT_MIDDLE * HINT_PX
    local close, select = i18n.t("jclose"), i18n.t("jselect")
    local at = R - p:width(close, HINT_PX)
    local w = p:sign_width(close_key, SIGN_PX)
    local x = at - SIGN_GAP - w
    -- the word is as good as its key's sign for the mouse
    if p:button("jclose", x, y - SIGN_HALF, R, y + SIGN_HALF) then actions.close = true end
    p:sign(close_key, x + w / 2, y, SIGN_PX)
    p:text(at, HINT_Y, close, HINT_PX, C.hint)
    if not LISTS[tab] then return end
    x = p:right(x - HINT_APART, HINT_Y, select, HINT_PX, C.hint) - SIGN_GAP
    local down, up
    x, down = sign_button(p, "jsel_next", DOWN_KEY, x, y)
    x, up = sign_button(p, "jsel_prev", UP_KEY, x - SIGN_APART, y)
    if down then actions.select_step = 1 elseif up then actions.select_step = -1 end
end

-- A key without a sign and without a name given: its number, so that the place is not empty.
local function plain_sign(vk)
    return nil, string.format("0x%02X", vk)
end

local function fill(k, state, actions, settings, u, h)
    local p = Pen.new(k, u, state.sign or plain_sign, missing)
    tab_row(p, state.tab, actions)
    fight_line(p, state.header or {}, actions)
    local page = Tabs[state.tab]
    if page and state.body then page(p, state.body) end
    hints(p, state.tab, settings.values.journal_key, actions)
    return h
end

function JournalUI.draw(state, settings)
    local actions = new_actions()
    if epoch ~= Gfx.epoch() then missing, epoch = {}, Gfx.epoch() end
    local u, height
    local err = Kit.panel({
        name = "DD2DamageMeter journal", missing = missing, actions = actions, vine = VINES,
        place = function()
            local x, y, w, h
            x, y, w, h, u = geometry(settings.values)
            height = h
            return x, y, w, h, u / UNIT
        end,
        fill = function(k) return fill(k, state, actions, settings, u, height) end,
    })
    return actions, err
end

return JournalUI
