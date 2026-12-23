-- The journal's window: the row of tabs, the fight's line with the switch between the fights, the current tab's page
-- (ui/journal_tabs.lua) and the hints of the keys, drawn from the models of journal.lua and journal_tabs.lua as one of
-- the game's own menus. No game logic and no texts of its own.
-- One window for every tab, Pen.W x Pen.H units (ui/journal_pen.lua: Pen.place) at the setting's scale, in the middle,
-- its top TOP_SHARE of the display's height from the top. It never changes its size with what it shows.
-- The mouse works while the REFramework menu is open (the buttons exist only then): the tabs, the rows of a list and
-- every sign, which does what its key does. Without the menu the window is only a picture and the journal follows its
-- keys (JournalUI.KEYS), which the gamepad's buttons stand for too (main/pad_keys.lua).
--
-- JournalUI.draw(state, settings) -> actions, err
--   state   = { tab, header = Journal.header(...), body = the tab's model | nil (nothing under the fight's line),
--             sign = function(vk) -> tag | nil, name (as Pen.new takes it),
--             session = nil | { sure = boolean }: the page of the whole session and not a fight's: its summary is
--             JournalTabs.session's, there is no tab of the enemies, and with a body its hint offers to start over;
--             sure: that was pressed once, the hint asks for the second time }
--   actions = { tab = id|nil, tab_step = -1|0|1, history = -1|0|1, select = integer|nil, select_step = -1|0|1,
--               close = boolean, settings = boolean (open the settings), start_over = boolean }
--   err     = nil, or the message of an error caught while drawing. draw never raises: whatever it had started
--             (window, font sizes, colour) is ended again, and the actions gathered up to the failure are returned.
-- Button ids: "jtab:<tab id>" (tab), "jtab_prev"/"jtab_next" (tab_step -1/+1), "jhist_prev"/"jhist_next" (history
-- -1/+1), "jrow:<index>" (select), "jsel_prev"/"jsel_next" (select_step -1/+1), "jclose" (close), "jsettings"
-- (settings), "jstart_over" (start_over).
-- JournalUI.KEYS = { [vk] = { action field, step or true } }; JournalUI.key_actions(pressed: table<vk, true>) ->
--   actions (two keys of one field add up, at most 1 either way)
-- JournalUI.has_tab(id, session) -> boolean   whether the page of the session (true) or of a fight has this tab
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
local L, R = Pen.LEFT, Pen.RIGHT

local TOP_SHARE = 0.075
local VINES = 0.138                         -- their size as a share of the window's width: clear of the row of tabs

local LEFT_KEY, UP_KEY, RIGHT_KEY, DOWN_KEY, NEWER_KEY, OLDER_KEY = 0x25, 0x26, 0x27, 0x28, 0x21, 0x22
local START_OVER_KEY = 0x52                 -- R
JournalUI.KEYS = {
    [LEFT_KEY] = { "tab_step", -1 }, [RIGHT_KEY] = { "tab_step", 1 },
    [NEWER_KEY] = { "history", -1 }, [OLDER_KEY] = { "history", 1 },      -- PgUp / PgDn: a newer / an older fight
    [UP_KEY] = { "select_step", -1 }, [DOWN_KEY] = { "select_step", 1 },
    [START_OVER_KEY] = { "start_over", true },
}

-- The tabs with a list to choose in.
local LISTS = { enemies = true, skills = true }

function JournalUI.has_tab(id, session)
    return not (session and id == "enemies")
end

-- The row of tabs: its two lines, the cell of a key at each end.
local TABS_Y0, TABS_Y1, CELL, TAB_PX = 40, 90, 50, 22
local LINE_W, POST_OUT = 1.5, 4             -- how thick the lines are; how far the outer uprights reach past them
-- The fight's line.
local FIGHT_Y, FIGHT_PX, NAMES_PX = 114, 24, 20
local HINT_Y = 926                          -- the hints at the bottom right

local function new_actions()
    return { tab = nil, tab_step = 0, history = 0, select = nil, select_step = 0, close = false,
        settings = false, start_over = false }
end

function JournalUI.key_actions(pressed)
    local a = new_actions()
    for vk, down in pairs(pressed or {}) do
        local key = JournalUI.KEYS[vk]
        if key and down then
            a[key[1]] = key[2] == true or math.max(-1, math.min(1, a[key[1]] + key[2]))
        end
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

-- The names in the middle of equal parts between two lines, a key's sign in a cell of its own at each end. One the page
-- does not have is dim and no button.
local function tab_row(p, current, session, actions)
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
        local there = JournalUI.has_tab(id, session ~= nil)
        if there and p:button("jtab:" .. id, x, y0, x + part, y1) then actions.tab = id end
        local name = p:fit(i18n.t("jtab_" .. id), part - 20, TAB_PX)
        p:text(x + (part - p:width(name, TAB_PX)) / 2, middle - Pen.TEXT_MIDDLE * TAB_PX, name, TAB_PX,
            id == current and C.tab_on or there and C.tab or C.tab_off)
    end
end

-- The fight's outcome, time and enemies (the session's fights, their time and how many with a boss); at the right end
-- the switch between them, when there is a fight.
local function fight_line(p, h, actions)
    local right = R
    if h.fight then
        local y, clicked = FIGHT_Y + 13, nil
        right, clicked = p:sign_button("jhist_next", OLDER_KEY, right, y)
        if clicked then actions.history = 1 end
        right = p:right(right - Pen.SIGN_GAP, FIGHT_Y + 3, h.fight, NAMES_PX, C.sand)
        right, clicked = p:sign_button("jhist_prev", NEWER_KEY, right - Pen.SIGN_GAP, y)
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

-- What the keys at the bottom do.
local function hints(p, state, values, actions)
    local list = { { i18n.t("jclose"), { "jclose", values.journal_key } },
        { i18n.t("settings_title"), { "jsettings", values.settings_key } } }
    if LISTS[state.tab] then
        list[3] = { i18n.t("jselect"), { "jsel_prev", UP_KEY }, { "jsel_next", DOWN_KEY } }
    end
    local session = state.session
    if session and state.body then
        list[#list + 1] = { i18n.t(session.sure and "jsure" or "jstart_over"), { "jstart_over", START_OVER_KEY } }
    end
    local id = p:hints(R, HINT_Y, list)
    if id == "jclose" then actions.close = true elseif id == "jsettings" then actions.settings = true end
    if id == "jstart_over" then actions.start_over = true end
    if id == "jsel_next" then actions.select_step = 1 elseif id == "jsel_prev" then actions.select_step = -1 end
end

local function fill(k, state, actions, settings, u, h)
    local p = Pen.new(k, u, state.sign, missing)
    tab_row(p, state.tab, state.session, actions)
    fight_line(p, state.header or {}, actions)
    local page = Tabs[state.session and state.tab == "summary" and "session" or state.tab]
    if page and state.body then page(p, state.body) end
    hints(p, state, settings.values, actions)
    return h
end

function JournalUI.draw(state, settings)
    local actions = new_actions()
    if epoch ~= Gfx.epoch() then missing, epoch = {}, Gfx.epoch() end
    local u, height
    local err = Kit.panel({
        name = "DD2DamageMeter journal", missing = missing, actions = actions, vine = VINES,
        place = function()
            local x, y, w, h, scale
            x, y, w, h, u, scale = Pen.place(settings.values, missing, Pen.W, Pen.H, TOP_SHARE)
            height = h
            return x, y, w, h, scale
        end,
        fill = function(k) return fill(k, state, actions, settings, u, height) end,
    })
    return actions, err
end

return JournalUI
