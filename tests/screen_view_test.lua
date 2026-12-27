-- The model of the mod's full screen (screen_view.lua): where the choice goes by the keys, the gamepad and the mouse,
-- what else is to be done, the questions before a reset, and the hints of the keys.
package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path
local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local Settings = require("DD2DamageMeter/settings")
local SettingsView = require("DD2DamageMeter/settings_view")
local ScreenView = require("DD2DamageMeter/screen_view")
local JournalTabs = require("DD2DamageMeter/journal_tabs")
local i18n = require("DD2DamageMeter/i18n")

local UP, DOWN, LEFT, RIGHT = { up = true }, { down = true }, { left = true }, { right = true }
local ENTER, BACK, NEWER, OLDER = { enter = true }, { back = true }, { newer = true }, { older = true }
local RESET, RESET_ALL = { reset = true }, { reset_all = true }

local function click(id) return { click = id } end
local function hover(id) return { hover = id } end

-- A screen and what it is told: o = { fights, session, rows = { [tab] = n }, saved, waiting }. The tabs are the
-- journal's own.
local function make(o)
    o = o or {}
    local saved = o.saved
    local ctx = { settings = Settings.load({ read = function() return saved end, write = function() end }), i18n = i18n,
        fights = o.fights or 0, waiting = o.waiting }
    ctx.session = o.session
    if o.session == nil then ctx.session = ctx.fights > 0 end
    local at = ScreenView.new()
    local rows = o.rows or { enemies = 5, skills = 4 }
    ctx.tabs = function(id) return JournalTabs.has(id, at.fight == 0) end
    ctx.rows = function(tab) return rows[tab] end
    return ctx, at
end

-- Where the choice is: "journal 2 fight 1", "journal 3 fight 1 enemies 2", "settings 3 general > debug".
local function where(ctx, at)
    local d = at.dialog and (" ? " .. at.dialog.id .. " " .. (at.dialog.yes and "yes" or "no")) or ""
    if at.depth == 1 then return at.root .. " 1" .. d end
    if at.root == "journal" then
        return ("journal %d fight %d"):format(at.depth, at.fight)
            .. (at.depth == 3 and (" %s %d"):format(at.tab, at.sel) or "") .. d
    end
    local page, key, col = SettingsView.place(ctx.settings, at.settings)
    local id = SettingsView.GROUPS[page].id
    eq(at.settings.inside, at.depth == 3, "the settings know whether the choice is among the rows")
    if at.depth == 2 then return "settings 2 " .. id .. d end
    return ("settings 3 %s > %s%s"):format(id, key, col and (" " .. col) or "") .. d
end

-- What was asked for: "sound", then each of the others.
local function asked(what)
    local out = { what.sound or "silent" }
    for _, s in ipairs(what.set or {}) do out[#out + 1] = s[1] .. "=" .. tostring(s[2]) end
    for _, field in ipairs({ "wait", "run", "reset_all", "start_over", "leave" }) do
        if what[field] ~= nil then out[#out + 1] = field .. (what[field] == true and "" or " " .. what[field]) end
    end
    for field in pairs(what) do
        eq(({ sound = 1, set = 1, wait = 1, run = 1, reset_all = 1, start_over = 1, leave = 1 })[field], 1, field)
    end
    return table.concat(out, " ")
end

-- The steps one after another: { what is done, where the choice is then, what was asked for }. What is to be
-- set is set.
local function walk(ctx, at, steps)
    for i, s in ipairs(steps) do
        local what = ScreenView.act(ctx, at, s[1])
        eq(where(ctx, at), s[2], "step " .. i .. ", where")
        eq(asked(what), s[3], "step " .. i .. ", what")
        for _, x in ipairs(what.set or {}) do eq(ctx.settings:set(x[1], x[2]), true, x[1] .. " is accepted") end
    end
end

local function hints(ctx, at)
    local out = {}
    for i, h in ipairs(ScreenView.hints(ctx, at)) do out[i] = table.concat(h, ":") end
    return table.concat(out, ", ")
end

test("a new screen: the first column, on the journal", function()
    local ctx, at = make({ fights = 3 })
    eq(where(ctx, at), "journal 1", "before it was opened"); eq(at.dialog, nil, "no question")
    ScreenView.open(at, "journal")
    eq(where(ctx, at), "journal 2 fight 1", "the journal's key: on the newest fight")
    at = ScreenView.new()
    ScreenView.open(at, "settings")
    eq(where(ctx, at), "settings 2 general", "the settings' key: on the first section")
end)

test("the whole way in and back, in the settings", function()
    local ctx, at = make({ fights = 3 })
    walk(ctx, at, {
        { UP, "journal 1", "stop" },
        { DOWN, "settings 1", "move" },
        { DOWN, "settings 1", "stop" },
        { ENTER, "settings 2 general", "enter" },
        { UP, "settings 2 general", "stop" },
        { DOWN, "settings 2 meter", "move" },
        { ENTER, "settings 3 meter > when_shown", "enter" },
        { UP, "settings 3 meter > when_shown", "stop" },
        { DOWN, "settings 3 meter > summary_autohide", "move" },
        { DOWN, "settings 3 meter > backdrop", "move" },
        { BACK, "settings 2 meter", "back" },
        { ENTER, "settings 3 meter > backdrop", "enter" },      -- the row is remembered
        { BACK, "settings 2 meter", "back" },
        { DOWN, "settings 2 sections", "move" },
        { BACK, "settings 1", "back" },
        { ENTER, "settings 2 sections", "enter" },              -- the section too
        { BACK, "settings 1", "back" },
        { UP, "journal 1", "move" },
        { BACK, "journal 1", "close leave" },
    })
    for _ = 1, 9 do ScreenView.act(ctx, at, DOWN) end
    ScreenView.act(ctx, at, ENTER)
    for _ = 1, 9 do ScreenView.act(ctx, at, DOWN) end
    walk(ctx, at, { { DOWN, "settings 2 keys", "stop" } })
end)

test("the whole way in and back, in the journal", function()
    local ctx, at = make({ fights = 3 })
    walk(ctx, at, {
        { ENTER, "journal 2 fight 1", "enter" },
        { DOWN, "journal 2 fight 2", "move" },
        { DOWN, "journal 2 fight 3", "move" },
        { DOWN, "journal 2 fight 3", "stop" },
        { ENTER, "journal 3 fight 3 enemies 1", "enter" },
        { UP, "journal 3 fight 3 enemies 1", "stop" },
        { DOWN, "journal 3 fight 3 enemies 2", "move" },
        { RIGHT, "journal 3 fight 3 skills 1", "move" },        -- each tab has a choice of its own
        { DOWN, "journal 3 fight 3 skills 2", "move" },
        { RIGHT, "journal 3 fight 3 defense 1", "move" },
        { RIGHT, "journal 3 fight 3 defense 1", "stop" },
        { DOWN, "journal 3 fight 3 defense 1", "silent" },      -- nothing to choose from
        { ENTER, "journal 3 fight 3 defense 1", "stop" },
        { LEFT, "journal 3 fight 3 skills 2", "move" },
        { LEFT, "journal 3 fight 3 enemies 2", "move" },
        { LEFT, "journal 3 fight 3 summary 1", "move" },
        { LEFT, "journal 3 fight 3 summary 1", "stop" },
        { ENTER, "journal 3 fight 3 summary 1", "stop" },       -- nothing deeper
        { BACK, "journal 2 fight 3", "back" },
        { UP, "journal 2 fight 2", "move" },
        { UP, "journal 2 fight 1", "move" },
        { UP, "journal 2 fight 0", "move" },                    -- the whole session is over the newest
        { UP, "journal 2 fight 0", "stop" },
        { LEFT, "journal 2 fight 0", "silent" },
        { BACK, "journal 1", "back" },
        { LEFT, "journal 1", "silent" },
        { BACK, "journal 1", "close leave" },
    })
end)

test("newer and older go from fight to fight, in the list and inside one", function()
    local ctx, at = make({ fights = 3 })
    walk(ctx, at, {
        { OLDER, "journal 1", "silent" },
        { ENTER, "journal 2 fight 1", "enter" },
        { OLDER, "journal 2 fight 2", "move" },
        { NEWER, "journal 2 fight 1", "move" },
        { ENTER, "journal 3 fight 1 enemies 1", "enter" },
        { DOWN, "journal 3 fight 1 enemies 2", "move" },
        { OLDER, "journal 3 fight 2 enemies 1", "move" },       -- another fight: its first row, the same tab
        { OLDER, "journal 3 fight 3 enemies 1", "move" },
        { OLDER, "journal 3 fight 3 enemies 1", "stop" },
        { NEWER, "journal 3 fight 2 enemies 1", "move" },
        { NEWER, "journal 3 fight 1 enemies 1", "move" },
        { NEWER, "journal 3 fight 0 summary 1", "move" },       -- the session has no such tab
        { NEWER, "journal 3 fight 0 summary 1", "stop" },
        { RIGHT, "journal 3 fight 0 skills 1", "move" },        -- past the one it does not have
        { LEFT, "journal 3 fight 0 summary 1", "move" },
        { OLDER, "journal 3 fight 1 summary 1", "move" },       -- the player chose this one himself
        { RIGHT, "journal 3 fight 1 enemies 1", "move" },
        { NEWER, "journal 3 fight 0 summary 1", "move" },
        { OLDER, "journal 3 fight 1 enemies 1", "move" },       -- and here only passed the session by
        { BACK, "journal 2 fight 1", "back" },
    })
    ctx, at = make({ fights = 3 })
    ScreenView.open(at, "settings")
    walk(ctx, at, { { OLDER, "settings 2 general", "silent" }, { ENTER, "settings 3 general > language", "enter" },
        { NEWER, "settings 3 general > language", "silent" } })
end)

test("the settings' rows: a value by the arrows, a switch, a key, the meter's place by a confirm", function()
    local ctx, at = make({ saved = { language = "ru" } })
    ScreenView.open(at, "settings")
    walk(ctx, at, {
        { LEFT, "settings 2 general", "silent" },               -- the sections have no value
        { RIGHT, "settings 2 general", "silent" },
        { ENTER, "settings 3 general > language", "enter" },
        { ENTER, "settings 3 general > language", "stop" },     -- a choice has no confirm
        { RIGHT, "settings 3 general > language", "move language=auto" },
        { DOWN, "settings 3 general > fight_journal", "move" },
        { DOWN, "settings 3 general > debug", "move" },
        { ENTER, "settings 3 general > debug", "enter debug=true" },
        { RIGHT, "settings 3 general > debug", "move debug=false" },
        { DOWN, "settings 3 general > debug", "stop" },
    })
    walk(ctx, at, { { click("page:general"), "settings 2 general", "back" },
        { ENTER, "settings 3 general > debug", "enter" }, { UP, "settings 3 general > fight_journal", "move" },
        { UP, "settings 3 general > language", "move" }, { UP, "settings 3 general > language", "stop" } })
    walk(ctx, at, { { click("page:meter"), "settings 2 meter", "back" },
        { click("row:meter_size"), "settings 3 meter > meter_size", "enter" },
        { RIGHT, "settings 3 meter > meter_size", "move meter_size=1.1" },
        { LEFT, "settings 3 meter > meter_size", "move meter_size=1.0" },
        { ENTER, "settings 3 meter > meter_size", "stop" } })   -- nor has a slider
    for _ = 1, 4 do ctx.settings:set("meter_size", SettingsView.step(ctx.settings, "meter_size", 1)) end
    walk(ctx, at, { { RIGHT, "settings 3 meter > meter_size", "move meter_size=1.5" },
        { RIGHT, "settings 3 meter > meter_size", "stop" },
        { BACK, "settings 2 meter", "back" }, { click("row:move_meter"), "settings 3 meter > move_meter", "enter" },
        { ENTER, "settings 3 meter > move_meter", "enter run move_meter" },
        { RIGHT, "settings 3 meter > move_meter", "stop" },
        { click("row:backdrop"), "settings 3 meter > backdrop", "move" },
        { ENTER, "settings 3 meter > backdrop", "enter halo=false" } })
    walk(ctx, at, { { click("page:keys"), "settings 2 keys", "back" },
        { ENTER, "settings 3 keys > toggle_key", "enter" },
        { ENTER, "settings 3 keys > toggle_key", "enter wait toggle_key" },
        { LEFT, "settings 3 keys > toggle_key", "stop" } })
    walk(ctx, at, { { click("page:sections"), "settings 2 sections", "back" },
        { ENTER, "settings 3 sections > section_enemies 2", "enter" },
        { DOWN, "settings 3 sections > section_damage 1", "move" },
        { ENTER, "settings 3 sections > section_damage 1", "enter live_damage=false" },
        { RIGHT, "settings 3 sections > section_damage 2", "move" },
        { ENTER, "settings 3 sections > section_damage 2", "enter summary_damage=false" },
        { RIGHT, "settings 3 sections > section_damage 2", "stop" } })
end)

test("the reset of what is chosen: of one row, of one cell; not in the list of the sections", function()
    local ctx, at = make({ saved = { meter_size = 1.3, language = "ru", live_damage = false, summary_damage = false,
        window_x = 900, window_y = 700, toggle_key = 0x41 } })
    ScreenView.open(at, "settings")
    walk(ctx, at, {
        { RESET, "settings 2 general", "silent" },
        { ENTER, "settings 3 general > language", "enter" },
        { RESET, "settings 3 general > language", "enter language=auto" },
        { RESET, "settings 3 general > language", "stop" },        -- it is so already
        { RESET_ALL, "settings 3 general > language", "silent" },  -- that is for the list of the sections
    })
    walk(ctx, at, { { click("page:meter"), "settings 2 meter", "back" },
        { click("row:meter_size"), "settings 3 meter > meter_size", "enter" },
        { RESET, "settings 3 meter > meter_size", "enter meter_size=1.0" },
        { BACK, "settings 2 meter", "back" }, { click("row:move_meter"), "settings 3 meter > move_meter", "enter" },
        { RESET, "settings 3 meter > move_meter", "enter window_x=nil window_y=nil" } })
    walk(ctx, at, { { click("page:sections"), "settings 2 sections", "back" },
        { click("cell:section_damage:2"), "settings 3 sections > section_damage 2", "enter" },
        { RESET, "settings 3 sections > section_damage 2", "enter summary_damage=true" } })
    eq(ctx.settings.placed, false, "the meter is where a new install has it")
    eq(ctx.settings.values.live_damage, false, "the other cell stays")
    walk(ctx, at, { { click("page:keys"), "settings 2 keys", "back" },
        { ENTER, "settings 3 keys > toggle_key", "enter" },
        { RESET, "settings 3 keys > toggle_key", "enter toggle_key=117" } })
    walk(ctx, at, { { click("page:meter"), "settings 2 meter", "back" },
        { ENTER, "settings 3 meter > move_meter", "enter" },
        { RESET, "settings 3 meter > move_meter", "stop" },        -- it was not moved since
        { click("page:keys"), "settings 2 keys", "back" } })
    -- nor anywhere in the first column
    walk(ctx, at, { { ENTER, "settings 3 keys > toggle_key", "enter" }, { BACK, "settings 2 keys", "back" },
        { BACK, "settings 1", "back" },
        { RESET, "settings 1", "silent" }, { RESET_ALL, "settings 1", "silent" } })
end)

test("all settings are reset only after a question, which starts on No", function()
    local ctx, at = make({ fights = 1 })
    ScreenView.open(at, "settings")
    walk(ctx, at, {
        { DOWN, "settings 2 meter", "move" },
        { RESET_ALL, "settings 2 meter ? reset no", "enter" },
        { ENTER, "settings 2 meter", "enter" },                 -- No
        { RESET_ALL, "settings 2 meter ? reset no", "enter" },
        { UP, "settings 2 meter ? reset yes", "move" },
        { UP, "settings 2 meter ? reset yes", "stop" },
        { DOWN, "settings 2 meter ? reset no", "move" },
        { DOWN, "settings 2 meter ? reset no", "stop" },
        { UP, "settings 2 meter ? reset yes", "move" },
        { BACK, "settings 2 meter", "back" },                   -- back is No, whatever is chosen
        { RESET_ALL, "settings 2 meter ? reset no", "enter" },  -- on No again
        { RESET_ALL, "settings 2 meter ? reset no", "silent" }, -- the key that asked does not answer
        { RESET, "settings 2 meter ? reset no", "silent" },
        { LEFT, "settings 2 meter ? reset no", "silent" },
        { OLDER, "settings 2 meter ? reset no", "silent" },
        { UP, "settings 2 meter ? reset yes", "move" },
        { ENTER, "settings 2 meter", "enter reset_all" },
        { RESET_ALL, "settings 2 meter ? reset no", "enter" },
        { hover("yes"), "settings 2 meter ? reset yes", "move" },
        { hover("yes"), "settings 2 meter ? reset yes", "silent" },
        { hover("page:keys"), "settings 2 meter ? reset yes", "silent" },
        { hover("no"), "settings 2 meter ? reset no", "move" },
        { click("page:keys"), "settings 2 meter ? reset no", "silent" },
        { { click = "page:keys", enter = true }, "settings 2 meter", "enter" }, -- the key alone counts: No
        { RESET_ALL, "settings 2 meter ? reset no", "enter" },
        { click("no"), "settings 2 meter", "enter" },
        { RESET_ALL, "settings 2 meter ? reset no", "enter" },
        { click("yes"), "settings 2 meter", "enter reset_all" },
        { click("yes"), "settings 2 meter", "silent" },         -- none is up
    })
end)

test("the session starts over only after a question, from its page and from its row", function()
    local ctx, at = make({ fights = 2 })
    walk(ctx, at, {
        { RESET, "journal 1", "silent" },
        { ENTER, "journal 2 fight 1", "enter" },
        { RESET, "journal 2 fight 1", "silent" },               -- a fight has no reset
        { NEWER, "journal 2 fight 0", "move" },
        { RESET, "journal 2 fight 0 ? start_over no", "enter" },
        { BACK, "journal 2 fight 0", "back" },
        { ENTER, "journal 3 fight 0 summary 1", "enter" },
        { RESET, "journal 3 fight 0 summary 1 ? start_over no", "enter" },
        { ENTER, "journal 3 fight 0 summary 1", "enter" },
        { RESET, "journal 3 fight 0 summary 1 ? start_over no", "enter" },
        { UP, "journal 3 fight 0 summary 1 ? start_over yes", "move" },
        { ENTER, "journal 2 fight 0", "enter start_over" },     -- the page goes with the session
    })
    ctx.session = false
    walk(ctx, at, { { {}, "journal 2 fight 1", "silent" } })
end)

test("opened anew: the settings where they were left, the journal on the newest fight, no question up", function()
    local ctx, at = make({ fights = 5 })
    ScreenView.open(at, "settings")
    for _, a in ipairs({ DOWN, ENTER, DOWN }) do ScreenView.act(ctx, at, a) end
    eq(where(ctx, at), "settings 3 meter > summary_autohide", "left here")
    ScreenView.open(at, "journal")
    eq(where(ctx, at), "journal 2 fight 1", "the other key changes to it")
    for _, a in ipairs({ DOWN, ENTER, RIGHT, DOWN }) do ScreenView.act(ctx, at, a) end
    eq(where(ctx, at), "journal 3 fight 2 skills 2", "in a fight")
    ScreenView.open(at, "settings")
    eq(where(ctx, at), "settings 3 meter > summary_autohide", "back where they were left")
    ScreenView.open(at, "journal")
    eq(where(ctx, at), "journal 2 fight 1", "the list again")
    ScreenView.act(ctx, at, ENTER)
    eq(where(ctx, at), "journal 3 fight 1 skills 1", "the tab is kept, the row is another fight's")
    -- with a question up
    ScreenView.open(at, "settings"); ScreenView.act(ctx, at, BACK); ScreenView.act(ctx, at, RESET_ALL)
    ScreenView.open(at, "journal")
    eq(where(ctx, at), "journal 2 fight 1", "it is gone")
    ScreenView.open(at, "settings")
    eq(where(ctx, at), "settings 2 meter", "left among the sections")
end)

test("a journal without a fight, or switched off, has nothing to go into", function()
    for _, o in ipairs({ { fights = 0 }, { fights = 7, saved = { journal = false } },
            { fights = 0 / 0, session = false } }) do
        local ctx, at = make(o)
        ScreenView.open(at, "journal")
        eq(hints(ctx, at), "Back:back", "only back")
        walk(ctx, at, { { ENTER, "journal 1", "stop" }, { OLDER, "journal 1", "silent" },
            { RESET, "journal 1", "silent" }, { click("fight:1"), "journal 1", "silent" },
            { click("tab:skills"), "journal 1", "silent" }, { click("root:journal"), "journal 1", "stop" },
            { DOWN, "settings 1", "move" },
            { ENTER, "settings 2 general", "enter" }, { BACK, "settings 1", "back" }, { UP, "journal 1", "move" },
            { BACK, "journal 1", "close leave" } })
    end
    -- the first fight comes
    local ctx, at = make({ fights = 0 })
    ScreenView.open(at, "journal"); ScreenView.act(ctx, at, {})
    ctx.fights, ctx.session = 1, true
    ScreenView.fight_kept(at, 1)
    walk(ctx, at, { { ENTER, "journal 2 fight 1", "enter" } })
    -- switched off while a fight is shown
    ctx.settings:set("journal", false)
    walk(ctx, at, { { {}, "journal 1", "silent" } })
end)

test("one fight; a hundred of them; without the whole session", function()
    local ctx, at = make({ fights = 1, session = false })
    ScreenView.open(at, "journal")
    walk(ctx, at, { { UP, "journal 2 fight 1", "stop" }, { DOWN, "journal 2 fight 1", "stop" },
        { ENTER, "journal 3 fight 1 enemies 1", "enter" }, { NEWER, "journal 3 fight 1 enemies 1", "stop" },
        { OLDER, "journal 3 fight 1 enemies 1", "stop" }, { RESET, "journal 3 fight 1 enemies 1", "silent" } })
    ctx, at = make({ fights = 100 })
    ScreenView.open(at, "journal")
    for n = 2, 100 do
        eq(ScreenView.act(ctx, at, DOWN).sound, "move", "to " .. n); eq(at.fight, n, "there")
    end
    walk(ctx, at, { { DOWN, "journal 2 fight 100", "stop" }, { click("fight:101"), "journal 2 fight 100", "silent" },
        { hover("fight:40"), "journal 2 fight 40", "move" } })
end)

test("a fight that ends while the journal is open: the choice stays with the one it was on", function()
    local ctx, at = make({ fights = 99 })
    -- a fight ended: the history has `n` now
    local function ended(n)
        ctx.fights = n
        ScreenView.fight_kept(at, n)
        ScreenView.act(ctx, at, {})
        return where(ctx, at)
    end
    ScreenView.open(at, "journal")
    eq(ended(100), "journal 2 fight 1", "on the newest it stays on the newest")
    ScreenView.act(ctx, at, OLDER); ScreenView.act(ctx, at, ENTER); ScreenView.act(ctx, at, DOWN)
    eq(where(ctx, at), "journal 3 fight 2 enemies 2", "inside the second")
    eq(ended(100), "journal 3 fight 3 enemies 2", "the same fight, one further down, on the same row")
    -- inside the newest: that one goes down too, the choice goes to the new one
    ScreenView.open(at, "journal"); ScreenView.act(ctx, at, ENTER); ScreenView.act(ctx, at, DOWN)
    eq(ended(100), "journal 3 fight 1 enemies 1", "another fight: its first row")
    -- the last of a full history falls out
    ScreenView.act(ctx, at, BACK)
    for _ = 1, 99 do ScreenView.act(ctx, at, DOWN) end
    eq(where(ctx, at), "journal 2 fight 100", "on the oldest")
    ScreenView.act(ctx, at, ENTER); ScreenView.act(ctx, at, DOWN)
    eq(ended(100), "journal 3 fight 100 enemies 1", "gone: the oldest there is")
    -- the whole session stays what it is
    for _ = 1, 101 do ScreenView.act(ctx, at, NEWER) end
    eq(ended(100), "journal 3 fight 0 summary 1", "the session")
    -- fewer than before (a history that was cleared), without a word
    ScreenView.open(at, "journal")
    for _ = 1, 50 do ScreenView.act(ctx, at, DOWN) end
    ctx.fights = 4
    walk(ctx, at, { { {}, "journal 2 fight 4", "silent" } })
end)

test("a list in a tab that is shorter, longer or not known yet", function()
    local rows = { enemies = 5 }
    local ctx, at = make({ fights = 2, rows = rows })
    ScreenView.open(at, "journal"); ScreenView.act(ctx, at, ENTER)
    for _ = 1, 4 do ScreenView.act(ctx, at, DOWN) end
    eq(where(ctx, at), "journal 3 fight 1 enemies 5", "on the last")
    rows.enemies = nil
    walk(ctx, at, { { {}, "journal 3 fight 1 enemies 5", "silent" },
        { DOWN, "journal 3 fight 1 enemies 5", "silent" } })
    rows.enemies = 3
    walk(ctx, at, { { {}, "journal 3 fight 1 enemies 3", "silent" }, { DOWN, "journal 3 fight 1 enemies 3", "stop" } })
    rows.enemies = 0
    walk(ctx, at, { { DOWN, "journal 3 fight 1 enemies 3", "silent" }, { click("sel:1"), "journal 3 fight 1 enemies 3",
        "silent" } })
end)

test("what the file says stays as it is: a number between two marks, past the last one, no number at all", function()
    -- the file's size of the meter; what the row says; Left and Right from it
    for _, x in ipairs({ { 1.05, "105%", "1.0", "1.1" }, { 3, "200%", "1.5", "" }, { "abc", "100%", "0.9", "1.1" },
            { 0 / 0, "100%", "0.9", "1.1" } }) do
        for i, key in ipairs({ LEFT, RIGHT }) do
            local ctx, at = make({ saved = { meter_size = x[1], renderer = "imgui" } })
            ScreenView.open(at, "settings"); ScreenView.act(ctx, at, click("page:meter"))
            ScreenView.act(ctx, at, click("row:meter_size"))
            i18n.set("en")
            eq(SettingsView.build(ctx.settings, i18n).pages[2].rows[4].value, x[2], tostring(x[1]))
            eq(ctx.settings.dirty, false, "looking at it changes nothing")
            local want = x[2 + i]
            eq(asked(ScreenView.act(ctx, at, key)), want == "" and "stop" or "move meter_size=" .. want, tostring(x[1]))
        end
    end
    -- a file of 1.0.2 goes through every row without a word
    local ctx, at = make({ fights = 1, saved = { bar_px = 4, shadow = 0.5, outline = false, scale = 1.43, window_x = 40,
        window_y = 300, hidden_stats = false, hidden_stats_size = 1.4, damage_numbers_style = "old" } })
    ctx.settings:follow_display(4 / 3)
    near(ctx.settings.values.meter_size, 1.1, 1e-12, "its size"); eq(ctx.settings.placed, false, "its place")
    ScreenView.open(at, "settings")
    local seen = 0
    for _ = 1, #SettingsView.GROUPS do
        ScreenView.act(ctx, at, ENTER)
        repeat
            seen = seen + 1
            for _, a in ipairs({ LEFT, RIGHT, ENTER, RESET }) do
                for _, x in ipairs(ScreenView.act(ctx, at, a).set or {}) do
                    eq(ctx.settings:set(x[1], x[2]), true, x[1])
                end
            end
        until ScreenView.act(ctx, at, DOWN).sound == "stop"
        ScreenView.act(ctx, at, BACK); ScreenView.act(ctx, at, DOWN)
    end
    eq(seen > 30, true, "all of the shown rows")
end)

test("the mouse: over a row of the current column it chooses, a press goes in, confirms or comes back", function()
    local ctx, at = make({ fights = 3 })
    walk(ctx, at, {
        { hover("root:settings"), "settings 1", "move" },
        { hover("root:settings"), "settings 1", "silent" },     -- there already
        { hover("page:keys"), "settings 1", "silent" },         -- the column beside is only looked at
        { click("page:meter"), "settings 2 meter", "enter" },
        { hover("page:general"), "settings 2 general", "move" },
        { hover("row:debug"), "settings 2 general", "silent" },
        { hover("root:journal"), "settings 2 general", "silent" },
        { click("page:general"), "settings 3 general > language", "enter" }, -- the chosen one: in
        { hover("row:debug"), "settings 3 general > debug", "move" },
        { click("row:debug"), "settings 3 general > debug", "enter debug=true" },
        { click("page:meter"), "settings 2 meter", "back" },
        { click("row:meter_size"), "settings 3 meter > meter_size", "enter" },
        { click("row:bar_size"), "settings 3 meter > bar_size", "move" }, -- a value is changed by its arrows
        { click("row:bar_size"), "settings 3 meter > bar_size", "silent" },
        { click("more"), "settings 3 meter > bar_size", "move bar_size=1.1" },
        { click("less"), "settings 3 meter > bar_size", "move bar_size=1.0" },
        { click("row:no_such"), "settings 3 meter > bar_size", "silent" },
        { click("page:sections"), "settings 2 sections", "back" }, -- the column before: back, onto it
        { click("cell:section_damage:2"), "settings 3 sections > section_damage 2", "enter" }, -- in, and no more
        { click("cell:section_damage:2"), "settings 3 sections > section_damage 2", "enter summary_damage=false" },
        { hover("cell:section_heal:1"), "settings 3 sections > section_heal 1", "move" },
        { hover("cell:section_taken:2"), "settings 3 sections > section_heal 1", "silent" }, -- no such cell
        { click("root:settings"), "settings 1", "back" },
        { click("root:journal"), "journal 2 fight 1", "enter" }, -- another of the same column: chosen and gone into
        { hover("fight:0"), "journal 2 fight 0", "move" },
        { click("fight:2"), "journal 3 fight 2 enemies 1", "enter" },
        { hover("tab:skills"), "journal 3 fight 2 enemies 1", "silent" }, -- a tab is opened by a press alone
        { click("tab:skills"), "journal 3 fight 2 skills 1", "move" },
        { click("tab:skills"), "journal 3 fight 2 skills 1", "silent" },
        { hover("sel:3"), "journal 3 fight 2 skills 3", "move" },
        { click("sel:3"), "journal 3 fight 2 skills 3", "silent" },
        { click("sel:2"), "journal 3 fight 2 skills 2", "move" },
        { click("sel:9"), "journal 3 fight 2 skills 2", "silent" },
        { click("more"), "journal 3 fight 2 skills 2", "silent" }, -- those are of a row of the settings
        { click("fight:3"), "journal 2 fight 3", "back" },
        { click("root:settings"), "settings 1", "back" },
    })
    for _, id in ipairs({ "", "x", "root:", "root:x", "page:x", "row:bar_size:1", "cell:bar_size:1",
            "cell:section_heal:3", "yes", "fight:1", 5, true }) do
        walk(ctx, at, { { click(id), "settings 1", "silent" }, { hover(id), "settings 1", "silent" } })
    end
    -- a row that has no effect now is not there
    ctx, at = make({ saved = { damage_numbers = false } })
    ScreenView.open(at, "settings")
    walk(ctx, at, { { click("row:damage_numbers_size"), "settings 2 general", "silent" },
        { click("row:hit_numbers"), "settings 3 numbers > hit_numbers", "enter" } })
end)

test("a tab clicked is the player's choice like one by the arrows: the fights beside the session open on it", function()
    for _, by in ipairs({ click("tab:skills"), RIGHT }) do
        local ctx, at = make({ fights = 3 })
        ScreenView.open(at, "journal")
        -- opened on a fight's enemies, which the session does not have
        walk(ctx, at, { { UP, "journal 2 fight 0", "move" }, { ENTER, "journal 3 fight 0 summary 1", "enter" } })
        walk(ctx, at, { { by, "journal 3 fight 0 skills 1", "move" }, { OLDER, "journal 3 fight 1 skills 1", "move" } })
    end
    -- a click on the tab that is open already chooses nothing: the tab the player had is still the fights'
    local ctx, at = make({ fights = 3 })
    ScreenView.open(at, "journal")
    walk(ctx, at, { { UP, "journal 2 fight 0", "move" }, { ENTER, "journal 3 fight 0 summary 1", "enter" },
        { click("tab:summary"), "journal 3 fight 0 summary 1", "silent" },
        { OLDER, "journal 3 fight 1 enemies 1", "move" } })
end)

test("the wheel goes up when it is turned away from the player", function()
    local ctx, at = make({ fights = 3 })
    ScreenView.open(at, "journal")
    walk(ctx, at, { { { wheel = -1 }, "journal 2 fight 2", "move" }, { { wheel = -3 }, "journal 2 fight 3", "move" },
        { { wheel = -1 }, "journal 2 fight 3", "stop" }, { { wheel = 1 }, "journal 2 fight 2", "move" },
        { { wheel = 0 }, "journal 2 fight 2", "silent" }, { { wheel = 0 / 0 }, "journal 2 fight 2", "silent" } })
    ScreenView.open(at, "settings"); ScreenView.act(ctx, at, RESET_ALL)
    walk(ctx, at, { { { wheel = 1 }, "settings 2 general ? reset yes", "move" },
        { { wheel = -1 }, "settings 2 general ? reset no", "move" } })
end)

test("one thing at a time: a confirm is of what was chosen before, two opposite keys are none", function()
    local ctx, at = make({ fights = 3 })
    ScreenView.open(at, "journal")
    walk(ctx, at, {
        { {}, "journal 2 fight 1", "silent" },
        { { up = true, down = true }, "journal 2 fight 1", "silent" },
        { { newer = true, older = true }, "journal 2 fight 1", "silent" },
        { { enter = true, down = true }, "journal 3 fight 1 enemies 1", "enter" },
        { { back = true, enter = true }, "journal 2 fight 1", "back" },
        { { click = "fight:2", enter = true }, "journal 3 fight 2 enemies 1", "enter" },
        { { left = true, right = true }, "journal 3 fight 2 enemies 1", "silent" },
        { { down = true, hover = "sel:4" }, "journal 3 fight 2 enemies 2", "move" },
    })
    ScreenView.open(at, "settings")
    walk(ctx, at, { { { reset_all = true, reset = true }, "settings 2 general ? reset no", "enter" } })
end)

test("while a row waits for its new key nothing else is done", function()
    local ctx, at = make({ fights = 3, waiting = true })
    ScreenView.open(at, "settings")
    for _, a in ipairs({ BACK, ENTER, DOWN, RESET_ALL, click("page:keys"), hover("page:keys") }) do
        walk(ctx, at, { { a, "settings 2 general", "silent" } })
    end
    eq(hints(ctx, at), "", "and nothing is offered")
end)

test("the hints of every place", function()
    local ctx, at = make({ fights = 3 })
    i18n.set("en")
    eq(hints(ctx, at), "Confirm:enter, Back:back", "the first column")
    ScreenView.open(at, "journal")
    eq(hints(ctx, at), "Details:enter, Back:back", "the list of the fights")
    ScreenView.act(ctx, at, ENTER)
    eq(hints(ctx, at), "Select:up:down, Back:back", "a list in a fight")
    ScreenView.act(ctx, at, LEFT)
    eq(hints(ctx, at), "Back:back", "a tab without one")
    ScreenView.act(ctx, at, NEWER)
    eq(hints(ctx, at), "Back:back, Start Over:reset", "the whole session")
    ScreenView.act(ctx, at, RIGHT)
    eq(hints(ctx, at), "Select:up:down, Back:back, Start Over:reset", "its list")
    ScreenView.act(ctx, at, BACK)
    eq(hints(ctx, at), "Details:enter, Back:back, Start Over:reset", "its row")
    ScreenView.act(ctx, at, RESET)
    eq(hints(ctx, at), "", "none with a question")
    ScreenView.open(at, "settings")
    eq(hints(ctx, at), "Confirm:enter, Back:back, Reset All:reset_all", "the sections")
    ScreenView.act(ctx, at, ENTER)
    eq(hints(ctx, at), "Back:back, Reset Selected:reset", "the rows")
    ScreenView.act(ctx, at, BACK); ScreenView.act(ctx, at, BACK)
    eq(hints(ctx, at), "Confirm:enter, Back:back", "the first column, on the settings")
    i18n.set("ru")
    eq(hints(ctx, at), "Подтвердить:enter, Назад:back", "in Russian")
    ScreenView.open(at, "settings")
    eq(hints(ctx, at), "Подтвердить:enter, Назад:back, Сбросить всё:reset_all", "the sections")
    ScreenView.act(ctx, at, ENTER)
    eq(hints(ctx, at), "Назад:back, Сбросить выбранное:reset", "the rows")
    ScreenView.open(at, "journal"); ScreenView.act(ctx, at, NEWER)
    eq(hints(ctx, at), "Подробнее:enter, Назад:back, Начать заново:reset", "the session's row")
    ScreenView.act(ctx, at, OLDER); ScreenView.act(ctx, at, ENTER)
    eq(hints(ctx, at), "Выбрать:up:down, Назад:back", "a fight")
    -- one row is no choice
    ctx, at = make({ fights = 1, rows = { enemies = 1 } })
    ScreenView.open(at, "journal"); ScreenView.act(ctx, at, ENTER)
    eq(hints(ctx, at), "Назад:back", "one enemy")
    i18n.set("en")
end)

test("a place that is no place: the nearest there is", function()
    local ctx, at = make({ fights = 3 })
    at.root, at.depth, at.fight, at.tab, at.sel = "x", 9, 77, "y", "z"
    ScreenView.act(ctx, at, {})
    eq(where(ctx, at), "journal 3 fight 3 summary 1", "the nearest")
    at.root, at.depth, at.settings = "settings", "x", nil
    eq(hints(ctx, at), "Confirm:enter, Back:back", "the first column")
    ScreenView.act(ctx, at, ENTER)
    eq(where(ctx, at), "settings 2 general", "the settings are there again")
end)

T.finish()
