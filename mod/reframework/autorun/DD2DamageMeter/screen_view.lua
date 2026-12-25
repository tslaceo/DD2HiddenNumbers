-- The model of the mod's full screen: where in it the choice is, what the player's keys, the gamepad and the mouse make
-- of that, what else is to be done then, and which keys do something there. Pure Lua: no game, no imgui, no drawing.
-- The texts come from i18n: `hint_<word>`; those of the questions, `dialog_<id>`, `dialog_yes`, `dialog_no`, are asked
-- for by who draws them.
--
-- The screen has three columns, one deeper than the other. depth 1: the fight journal and the settings (ROOTS); beside
-- the one the choice is on is seen what is in it. depth 2: the list of the fights, the whole session over it, or the
-- sections of the settings. depth 3: inside a fight, with its tabs, or among the rows of a section.
--
--   at = { root = "journal" | "settings", depth = 1 | 2 | 3,
--          settings = { page, inside, rows, col } as settings_view.lua has it; `inside` also says, while the journal is
--                     there, which of the settings' two depths the player left,
--          fight = 0 (the whole session) | 1.. (the newest first), tab = one of Journal.TABS, sel = the row chosen in
--                     that tab's list, 1..,
--          dialog = nil | { id = "reset" | "start_over", yes = boolean }: a question is up, which answer is chosen;
--          and what it was before, to come back to it: sels, sel_tab (the choice in each tab of this fight), back_tab
--          (the tab of a fight that the whole session does not have) }
--
--   ctx = { settings, i18n, fights = how many there are, session = whether the whole session is there (it has a fight),
--           tabs = function(id) -> boolean: whether the page chosen has this tab, rows = function(tab) -> n: how many
--           rows its list has (nil: it has no list, or that is not known yet); both are asked about the fight that
--           at.fight says when they are called; waiting = whether a row waits for its new key: nothing else is done and
--           offered then; factor = the display's (Gfx.factor), by which a row is reset, nil while it is not known }
--
--   ScreenView.new() -> at       a screen that was not opened yet
--   ScreenView.open(at, root)    it comes up on this one, or changes to it: the settings where the player left them,
--                                the journal always on the newest fight. No question is up
--   ScreenView.act(ctx, at, a) -> { set, wait, run, reset_all, start_over, leave, sound }
--       moves `at` and says what else is to be done, each field nil when it is not:
--         set = { { key, value } } settings of the file; wait = the setting that waits for a key; run = "move_meter";
--         reset_all, start_over = true (the player has said yes); leave = true: the screen is to go; sound = the game's
--         sound for it: "move" from row to row and from value to value, "enter" further in and every confirm, "back",
--         "close" with leave, "stop" where it goes no further. A key that has no meaning in this place does nothing
--       a = { up, down, left, right, enter, back, newer, older, reset, reset_all: booleans, two against each other are
--             none; hover = what the mouse was moved onto, click = what it was pressed on, by their ids below; wheel =
--             more than 0 away from the player: up }
--       One thing is done at a time, the first of: back, click, enter, reset_all, reset, newer and older, the wheel,
--       up and down, left and right, hover. So a confirm is always of what was chosen when it was pressed
--   ScreenView.hints(ctx, at) -> { { word, action[, action] } }   what the keys do here, from the left; action: a field
--                                of `a`, two of them for one word ("Select", up and down). None while a question is up
--   ScreenView.fight_kept(at, count)    a new fight has come to the front of the list, which has `count` now: the
--                                choice stays with the fight it was on, one further down (on the oldest left when that
--                                one fell out), or on the newest
--
-- `at` may be of an older load, and what it says may be gone (a fight, a row): act and hints first put it on what there
-- is, the nearest. Without a fight, or with the journal switched off, there is nothing to go into: the choice stays in
-- the first column.
--
-- The ids: "root:<root>", "page:<section>", "row:<key>", "cell:<row key>:<1|2>", "less" and "more" (the two arrows of
-- the chosen row), "fight:<0..>", "tab:<id>", "sel:<n>", "yes", "no". The mouse moved onto a row of the column the
-- choice is in chooses it. A press there is a confirm of it (a value is changed by its arrows alone); a press on
-- another column goes there, onto what was pressed, and does no more.
local Journal = require("DD2DamageMeter/journal")
local SettingsView = require("DD2DamageMeter/settings_view")

local ScreenView = {}

local ROOTS = { "journal", "settings" }
local TABS = Journal.TABS
local FIRST_TAB = "enemies"                 -- of a fight opened for the first time: the summary was beside the list

local ROWS = {}
for _, row in ipairs(SettingsView.ROWS) do ROWS[row.key] = row end

function ScreenView.new()
    return { root = "journal", depth = 1, settings = { inside = false, rows = {} }, fight = 1, tab = FIRST_TAB, sel = 1,
        sels = {} }
end

local function index_of(list, x)
    for i, v in ipairs(list) do
        if v == x then return i end
    end
    return nil
end

local function whole(x) return type(x) == "number" and math.tointeger(x) or nil end

-- What there is --------------------------------------------------------------------------------------

-- The first and the last place in the list of the fights; nil when there is nothing in it.
local function fights_of(ctx)
    if ctx.settings.values.journal == false then return nil end
    local first, last = ctx.session and 0 or 1, whole(ctx.fights) or 0
    if last < first then return nil end
    return first, last
end

local function has_tab(ctx, id) return index_of(TABS, id) ~= nil and not not ctx.tabs(id) end

-- The rows of the current tab's list, 0 without one.
local function rows_of(ctx, at) return math.max(0, whole(ctx.rows(at.tab)) or 0) end

local function to_fight(at, fight)
    if fight == at.fight then return end
    at.fight, at.sel, at.sels, at.sel_tab = fight, 1, {}, nil
end

-- The tab of the page chosen: the one the player was on, another while the page does not have it.
local function mend_tab(ctx, at)
    if at.back_tab ~= nil and has_tab(ctx, at.back_tab) then at.tab, at.back_tab = at.back_tab, nil end
    if not has_tab(ctx, at.tab) then
        for _, id in ipairs(TABS) do
            if has_tab(ctx, id) then
                at.back_tab, at.tab = index_of(TABS, at.tab) and at.tab or nil, id
                break
            end
        end
    end
    if at.sel_tab ~= at.tab then
        if at.sel_tab ~= nil then at.sels[at.sel_tab], at.sel = at.sel, at.sels[at.tab] end
        at.sel_tab = at.tab
    end
    at.sel = math.max(1, whole(at.sel) or 1)
    local n = rows_of(ctx, at)
    if n > 0 then at.sel = math.min(at.sel, n) end
end

local function mend(ctx, at)
    if index_of(ROOTS, at.root) == nil then at.root = ROOTS[1] end
    at.depth = math.max(1, math.min(3, whole(at.depth) or 1))
    if type(at.settings) ~= "table" then at.settings = {} end
    if type(at.sels) ~= "table" then at.sels = {} end
    local first, last = fights_of(ctx)
    if first then
        to_fight(at, math.max(first, math.min(last, whole(at.fight) or 1)))
        mend_tab(ctx, at)
    elseif at.root == "journal" then
        at.depth = 1
    end
    if at.root == "settings" then at.settings.inside = at.depth == 3 end
end

-- Where the choice is, to tell whether it moved.
local function spot(ctx, at)
    if at.root == "journal" then
        return table.concat({ at.root, at.depth, tostring(at.fight), tostring(at.tab), tostring(at.sel) }, " ")
    end
    local page, key, col = SettingsView.place(ctx.settings, at.settings)
    return table.concat({ at.root, at.depth, page, at.depth == 3 and key or "", at.depth == 3 and col or "" }, " ")
end

-- What is done --------------------------------------------------------------------------------------------

local function moved(ctx, at, was) return { sound = spot(ctx, at) ~= was and "move" or "stop" } end

-- To a newer (-1) or an older fight (1); the whole session is before the newest.
local function step_fight(ctx, at, dir)
    local first, last = fights_of(ctx)
    if first == nil then return nil end
    local was = spot(ctx, at)
    to_fight(at, math.max(first, math.min(last, at.fight + dir)))
    return moved(ctx, at, was)
end

local function vertical(ctx, at, dir)
    local was = spot(ctx, at)
    if at.depth == 1 then
        at.root = ROOTS[math.max(1, math.min(#ROOTS, index_of(ROOTS, at.root) + dir))]
    elseif at.root == "settings" then
        SettingsView.act(ctx.settings, at.settings, { select_step = dir })
    elseif at.depth == 2 then
        return step_fight(ctx, at, dir)
    else
        local n = rows_of(ctx, at)
        if n == 0 then return nil end
        at.sel = math.max(1, math.min(n, at.sel + dir))
    end
    return moved(ctx, at, was)
end

local function horizontal(ctx, at, dir)
    if at.depth ~= 3 then return nil end
    local was = spot(ctx, at)
    if at.root == "settings" then
        local what = SettingsView.act(ctx.settings, at.settings, { step = dir })
        if what then return { set = what.set, sound = "move" } end
        return moved(ctx, at, was)
    end
    local i = index_of(TABS, at.tab)
    repeat i = i + dir until TABS[i] == nil or has_tab(ctx, TABS[i])
    if TABS[i] ~= nil then at.tab, at.back_tab = TABS[i], nil end
    return moved(ctx, at, was)
end

local function enter(ctx, at)
    if at.depth < 3 then
        if at.root == "journal" and fights_of(ctx) == nil then return { sound = "stop" } end
        at.depth = at.depth + 1
        return { sound = "enter" }
    end
    local what = at.root == "settings" and SettingsView.act(ctx.settings, at.settings, { activate = true }) or nil
    if what == nil then return { sound = "stop" } end
    return { set = what.set, wait = what.wait, run = what.run, sound = "enter" }
end

local function go_back(at)
    if at.depth == 1 then return { leave = true, sound = "close" } end
    at.depth = at.depth - 1
    return { sound = "back" }
end

local function ask(at, id)
    at.dialog = { id = id, yes = false }
    return { sound = "enter" }
end

-- Of the row chosen, or of the whole session, which is asked about first.
local function reset(ctx, at)
    if at.root == "settings" then
        if at.depth ~= 3 then return nil end
        local _, key, col = SettingsView.place(ctx.settings, at.settings)
        local set = SettingsView.reset_row(ctx.settings, key, col, ctx.factor)
        if #set == 0 then return { sound = "stop" } end
        return { set = set, sound = "enter" }
    end
    if at.depth == 1 or at.fight ~= 0 then return nil end
    return ask(at, "start_over")
end

local function reset_all(at)
    if at.root ~= "settings" or at.depth ~= 2 then return nil end
    return ask(at, "reset")
end

-- The question: "Yes" stands over "No".
local function answer(at, yes)
    local id = at.dialog.id
    at.dialog = nil
    if not yes then return { sound = "enter" } end
    if id == "reset" then return { reset_all = true, sound = "enter" } end
    at.depth = 2                            -- the page of the session goes with it
    return { start_over = true, sound = "enter" }
end

-- The mouse -----------------------------------------------------------------------------------------------

-- What an id stands for: the column it is in, what chooses it, and what a press on it does there (nil: no more than
-- that). nil: nothing that is there.
local function target(ctx, at, id)
    local kind, what = tostring(id):match("^(%l+):(.+)$")
    if kind == "root" and index_of(ROOTS, what) then
        return 1, function() at.root = what end, enter
    end
    if at.root == "settings" then
        if kind == "page" then
            for _, g in ipairs(SettingsView.GROUPS) do
                if g.id == what then return 2, function() at.settings.page = what end, enter end
            end
            return nil
        end
        local key, col = what, nil
        if kind == "cell" then
            key, col = what:match("^(.+):([12])$")
            col = tonumber(col)
        end
        local row = (kind == "row" or kind == "cell") and ROWS[key] or nil
        if row == nil or not SettingsView.shown(ctx.settings, key) then return nil end
        if col and not (row.cells and row.cells[col]) then return nil end
        local confirms = col ~= nil or row.kind == "switch" or row.kind == "key" or row.kind == "action"
        return 3, function() SettingsView.act(ctx.settings, at.settings, { row = key, col = col }) end,
            confirms and enter or nil
    end
    local n = whole(tonumber(what))
    if kind == "fight" then
        local first, last = fights_of(ctx)
        if first == nil or n == nil or n < first or n > last then return nil end
        return 2, function() to_fight(at, n) end, enter
    end
    if at.depth ~= 3 then return nil end
    if kind == "tab" and has_tab(ctx, what) then
        return 3, function()
            if at.tab ~= what then at.tab, at.back_tab = what, nil end
        end
    end
    if kind == "sel" and n and n >= 1 and n <= rows_of(ctx, at) then return 3, function() at.sel = n end end
    return nil
end

local function click(ctx, at, id)
    if id == "less" or id == "more" then
        if at.root ~= "settings" then return nil end
        return horizontal(ctx, at, id == "less" and -1 or 1)
    end
    local depth, choose, press = target(ctx, at, id)
    if depth == nil then return nil end
    local from, was = at.depth, spot(ctx, at)
    at.depth = depth
    choose()
    if depth ~= from then return { sound = depth > from and "enter" or "back" } end
    if press then return press(ctx, at) end
    return spot(ctx, at) ~= was and { sound = "move" } or nil
end

local function hover(ctx, at, id)
    local depth, choose = target(ctx, at, id)
    if depth ~= at.depth or tostring(id):find("^tab:") then return nil end
    local was = spot(ctx, at)
    choose()
    return spot(ctx, at) ~= was and { sound = "move" } or nil
end

-- ---------------------------------------------------------------------------------------------------------

local function way(less, more) return (more and 1 or 0) - (less and 1 or 0) end

-- Down is 1. The wheel turned away from the player goes up.
local function up_or_down(a)
    local wheel = type(a.wheel) == "number" and a.wheel or 0
    if wheel ~= 0 and wheel == wheel then return wheel > 0 and -1 or 1 end
    return way(a.up, a.down)
end

local function act_dialog(at, a)
    local d = at.dialog
    if a.back then
        at.dialog = nil
        return { sound = "back" }
    end
    if a.click == "yes" or a.click == "no" then return answer(at, a.click == "yes") end
    if a.enter then return answer(at, d.yes == true) end
    local dir, yes = up_or_down(a), nil
    if dir ~= 0 then
        yes = dir < 0
    elseif a.hover == "yes" or a.hover == "no" then
        yes = a.hover == "yes"
        if yes == d.yes then return nil end
    else
        return nil
    end
    local same = yes == d.yes
    d.yes = yes
    return { sound = same and "stop" or "move" }
end

local function act_screen(ctx, at, a)
    if a.back then return go_back(at) end
    if a.click ~= nil then return click(ctx, at, a.click) end
    if a.enter then return enter(ctx, at) end
    if a.reset_all then return reset_all(at) end
    if a.reset then return reset(ctx, at) end
    local dir = way(a.newer, a.older)
    if dir ~= 0 then
        if at.root ~= "journal" or at.depth == 1 then return nil end
        return step_fight(ctx, at, dir)
    end
    dir = up_or_down(a)
    if dir ~= 0 then return vertical(ctx, at, dir) end
    dir = way(a.left, a.right)
    if dir ~= 0 then return horizontal(ctx, at, dir) end
    if a.hover ~= nil then return hover(ctx, at, a.hover) end
    return nil
end

function ScreenView.act(ctx, at, a)
    mend(ctx, at)
    if ctx.waiting then return {} end
    local what
    if at.dialog then what = act_dialog(at, a) else what = act_screen(ctx, at, a) end
    mend(ctx, at)
    return what or {}
end

function ScreenView.open(at, root)
    at.dialog, at.root = nil, root
    if root == "settings" then
        at.depth = type(at.settings) == "table" and at.settings.inside and 3 or 2
    else
        at.depth = 2
        to_fight(at, 1)
    end
end

function ScreenView.fight_kept(at, count)
    local fight = whole(at.fight) or 1
    if fight == 0 then return end
    local kept = fight > 1 and fight < count
    if not kept then at.sel, at.sels, at.sel_tab = 1, {}, nil end
    at.fight = fight > 1 and math.min(fight + 1, count) or 1
end

function ScreenView.hints(ctx, at)
    mend(ctx, at)
    if at.dialog or ctx.waiting then return {} end
    local function hint(word, ...) return { ctx.i18n.t("hint_" .. word), ... } end
    local back = hint("back", "back")
    if at.root == "settings" then
        if at.depth == 1 then return { hint("confirm", "enter"), back } end
        if at.depth == 2 then return { hint("confirm", "enter"), back, hint("reset_all", "reset_all") } end
        return { back, hint("reset_selected", "reset") }
    end
    if fights_of(ctx) == nil then return { back } end
    if at.depth == 1 then return { hint("confirm", "enter"), back } end
    local list = { back }
    if at.depth == 2 then
        table.insert(list, 1, hint("details", "enter"))
    elseif rows_of(ctx, at) > 1 then
        table.insert(list, 1, hint("select", "up", "down"))
    end
    if at.fight == 0 then list[#list + 1] = hint("start_over", "reset") end
    return list
end

return ScreenView
