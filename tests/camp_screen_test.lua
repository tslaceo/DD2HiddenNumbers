package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local R = require("stubs/reframework")
local CampScreen = require("DD2DamageMeter/game/camp_screen")
local HiddenFood = require("DD2DamageMeter/game/hidden_food")
local HiddenStatsGame = require("DD2DamageMeter/game/hidden_stats")
local Tables = require("food_tables")

local STATIC = { static = true }
local IN, CHOOSING, CANCEL, QUESTION, OUT, CLOSED = 1, 2, 3, 4, 5, 6
local ORIENTEER = 8
local WORDS = { [0] = "Сила", "Защита", "Выносливость", "Восстановление" }

local w -- the current fake world, read live: flow, mode, id, row (the list's), pawns = { { skill, health (500; false:
        -- unread) } }, on (the player's augments), window = { x, y, visible }, words (kind -> word), asked (how often
        -- the party was asked), selected (how often the list was asked for its meat)
local s -- the screen as game/hidden_screens.lua keeps it

local function element(name, o)
    local el
    el = R.object("via.gui.Control", {}, {
        get_Name = function() return name end,
        get_Child = function() return o.child end,
        get_Next = function() return o.next end,
        get_GlobalPosition = function() return o.at and o.at.x and { x = o.at.x, y = o.at.y, z = 0 } end,
        get_ActualVisible = function() return o.at and o.at.visible end,
    })
    return el
end

local function live(obj, fields)
    setmetatable(obj.fields, { __index = function(_, k)
        local f = fields[k]
        return f and f()
    end })
    return obj
end

-- The numbers of the meals in place of the game's tables, the augment Job03_03 as the game has it.
local function meals()
    local kinds = { [27] = 0, [30] = 1, [41] = 2, [25] = 3, [28] = 4, [26] = 5, [29] = 6, [114] = 7, [729] = 8,
        [730] = 9, [731] = 10, [631] = 11 }
    local function set(list, kind)
        for _, row in ipairs(list) do
            if row.Type == kind then
                return { attack = row.AttackFactor, defence = row.DefenceFactor, stamina = row.StaminaFactor,
                    max_health = row.MaxHpDamageFactor, cold = row.ColdResistFactor }
            end
        end
    end
    HiddenFood.meal = function(id)
        w.read[#w.read + 1] = id
        return kinds[id] and { usual = set(Tables.BUFFS.CampParams, kinds[id]),
            orienteer = set(Tables.BUFFS.SpecialCampParams, kinds[id]), seconds = Tables.BUFFS.CampSec } or nil
    end
    HiddenStatsGame.augment = function(name) return name == "Job03_03" and w.longer or nil end
end

local function world(o)
    R.new({ containers = true })
    w = { flow = CHOOSING, mode = 0, id = 29, row = 0, pawns = { { 0 }, { 3 } }, on = {}, asked = 0, read = {},
        guids = {}, window = { x = 1000.2, y = 570, visible = true }, words = WORDS, longer = { v1 = 1.2 } }
    for k, v in pairs(o or {}) do w[k] = v end
    meals()
    local info = live(R.object("app.CampMeatInfo", {}), { Id = function() return w.id end })
    local ctrl = R.object("app.ui041901.ListCtrl", {}, {
        get_SelectedIndex = function() return w.row end,
        get_SelectedInfo = function()
            w.selected = (w.selected or 0) + 1
            return info
        end,
    })
    local comp = live(R.object("app.ui041901", {}, {
        getBuffMessage = function(_, kind, pluses)
            local guid = R.object("System.Guid", {})
            w.guids[guid] = w.words[kind] and w.words[kind] .. " " .. string.rep("+", pluses)
            w.texts = (w.texts or 0) + 1
            return guid
        end,
    }), { FlowNow = function() return w.flow end, CampMode = function() return w.mode end,
        ListCtrl = function() return ctrl end })
    R.method("via.gui.message", "get(System.Guid)", function(guid) return w.guids[guid] end, STATIC)
    R.singleton("app.PawnManager", R.object("app.PawnManager", {}, { get_PawnCharacterList = function()
        w.asked = w.asked + 1
        if w.pawns == nil then return nil end
        local list = {}
        for i, p in ipairs(w.pawns) do
            local context = R.object("app.PawnDataContext", { _SubSkill = p[1] })
            local human = R.object("app.Human", {}, { get_PawnDataContext = function() return context end })
            local hit = R.object("app.HitController", {}, { get_Hp = function()
                if p[2] == nil then return 500 end
                return p[2] or nil
            end })
            list[i] = R.object("app.Character", {}, { get_Human = function() return human end,
                get_Hit = function() return hit end })
        end
        return R.object("System.Collections.Generic.List`1<app.Character>", {}, {
            get_Count = function() return #list end, get_Item = function(_, i) return list[i + 1] end })
    end }))
    local window = element("PNL_BuffWin", { at = w.window })
    local card = element("PNL_ItemInfo", { at = { x = 1000.2, y = 314 }, next = window })
    local main = element("PNL_Main", { child = element("PNL_Control", { child = card }) })
    local view = R.object("via.gui.View", {}, { get_Child = function() return w.no_view == nil and main or nil end })
    s = { screen = "camp", comp = comp, els = {}, gui = R.object("via.gui.GUI", {}, {
        get_View = function() return view end }) }
end

local function hover(t) return CampScreen.hover(s, t or 0, function() return w.on end) end

local function numbers(set)
    return set and table.concat({ set.attack, set.defence, set.stamina, set.max_health }, "/") or "nil"
end

test("the meat under the cursor: its id, its numbers, its length, the game's words and where the window is", function()
    world()
    local h = hover()
    eq(h.kind, "camp", "kind"); eq(h.screen, "camp", "screen"); eq(h.id, 29, "id")
    eq(numbers(h.meal.usual), "15/15/15/15", "usual"); eq(numbers(h.meal.set), "15/15/15/15", "in force")
    eq(h.meal.seconds, 1440, "how long")
    eq(h.meal.words.attack, "Сила +++++", "the game's text")
    eq(h.meal.words.max_health, "Восстановление +++++", "of each")
    near(h.anchor.x, 1000.2, 1e-9, "x"); near(h.anchor.y, 570, 1e-9, "y")
    -- the pluses of every meal, as they were seen at the campfire
    for id, want in pairs({ [27] = "1100", [731] = "1100", [41] = "3330", [631] = "3330", [729] = "3330",
        [28] = "4440", [114] = "4440", [26] = "4444", [730] = "4444" }) do
        w.id = id
        local words, got = hover().meal.words, ""
        for _, key in ipairs({ "attack", "defence", "stamina", "max_health" }) do
            got = got .. select(2, words[key]:gsub("%+", ""))
        end
        eq(got, want, "pluses of " .. id)
    end
    w.id = 27
    eq(hover().meal.words.stamina, "Выносливость", "the word alone where the game shows no row")
end)

test("the window's place is read on every call; without the window, or while it is hidden, nothing", function()
    world()
    hover(0)
    w.window.x, w.window.y = 1100, 571
    near(hover(0.01).anchor.x, 1100, 1e-9, "where it is now")
    w.window.visible = false
    eq(hover(0.02), nil, "hidden")
    world({ no_view = true })
    eq(hover(0), nil, "not found")
    w.no_view = nil
    eq(hover(0.1), nil, "looked for again a little later")
    eq(hover(0.6) ~= nil, true, "found")
end)

test("choosing and on the cancel button; not while the screen comes, asks or goes, and not for the tent", function()
    world()
    w.flow = IN
    eq(hover(0), nil, "it comes")
    w.flow = CHOOSING
    eq(hover(0.1).id, 29, "choosing")
    -- on the cancel button the last meat stays, whatever the list says
    w.flow, w.id = CANCEL, 27
    local selected = w.selected
    eq(hover(0.2).id, 29, "the cancel button")
    eq(w.selected, selected, "the list is not read")
    for _, flow in ipairs({ QUESTION, OUT, CLOSED, 0 }) do
        w.flow = flow
        eq(hover(0.3), nil, "step " .. flow)
    end
    -- on the way to the button the list may be on no row before the step says so: it is not asked for its meat
    w.flow, w.id, w.row = CHOOSING, 29, 7
    eq(hover(0.31).id, 29, "a meat")
    w.id, w.row = 27, -1
    selected = w.selected
    eq(hover(0.32).id, 29, "row -1: the last meat stays"); eq(w.selected, selected, "the list is not asked")
    w.row = false
    eq(hover(0.33), nil, "the row unread"); eq(w.selected, selected, "nor then")
    w.row = 0
    -- «no» to the question
    w.flow = CHOOSING
    eq(hover(0.4).id, 27, "choosing again")
    w.mode = 1
    eq(hover(0.5), nil, "the tent")
    world()
    w.flow = CANCEL
    eq(hover(0), nil, "the cancel button before any meat")
    world({ row = -1 })
    eq(hover(0), nil, "row -1 before any meat"); eq(w.selected, nil, "the list is not asked")
    for _, id in ipairs({ 0, 31, -1 }) do
        world({ id = id })
        eq(hover(0), nil, "no meat: " .. id)
    end
end)

test("an Orienteer in the party: the stronger set, the game's words still the usual one's", function()
    world({ pawns = { { 0 }, { ORIENTEER } } })
    local h = hover()
    eq(numbers(h.meal.set), "20/20/20/20", "in force"); eq(numbers(h.meal.usual), "15/15/15/15", "usual")
    eq(h.meal.words.attack, "Сила +++++", "its pluses")
    w.id = 729
    h = hover()
    eq(numbers(h.meal.set), "10/10/10/10", "a number the game has no row for")
    eq(numbers(h.meal.usual), "5/5/5/0", "its rows")
    eq(h.meal.words.max_health, "Восстановление", "its word without pluses")
    world({ pawns = { { ORIENTEER, 0 }, { 0 } } })
    eq(numbers(hover().meal.set), "15/15/15/15", "a dead one does not cook")
    world({ pawns = { { nil, 0 }, { 0 } } })
    eq(numbers(hover().meal.set), "15/15/15/15", "nor does it matter what a dead one is")
    world({ pawns = { { ORIENTEER, false }, { 0 } } })
    eq(hover().meal.set, nil, "whether it lives is not known: no numbers")
    world({ pawns = { { ORIENTEER, 0.5 }, { 0, 0 } } })
    eq(numbers(hover().meal.set), "20/20/20/20", "a living one, though another is dead")
    world({ pawns = {} })
    eq(numbers(hover().meal.set), "15/15/15/15", "nobody with him")
    eq(#R.calls_of("isSubskillEquippedInParty"), 0, "the game's own question is not used")
end)

test("the party is asked once for each time the screen opens; while it cannot be read there are no numbers", function()
    world()
    for i = 0, 200 do hover(i / 60) end
    eq(w.asked, 1, "once")
    w.pawns[1][1] = ORIENTEER
    eq(numbers(hover(4).meal.set), "15/15/15/15", "not again")
    w.flow = IN
    hover(5)
    w.flow = CHOOSING
    eq(numbers(hover(5.1).meal.set), "20/20/20/20", "opened anew"); eq(w.asked, 2, "asked anew")
    -- unreadable: never guessed
    world({ pawns = { { 0 }, {} } })
    eq(hover(0).meal.set, nil, "one pawn unknown"); eq(hover(0).meal.seconds, 1440, "the length is known")
    hover(0.1)
    eq(w.asked, 1, "not every frame")
    w.pawns[2][1] = 0
    eq(numbers(hover(0.6).meal.set), "15/15/15/15", "tried again")
    world({ pawns = { {}, { ORIENTEER } } })
    eq(numbers(hover(0).meal.set), "20/20/20/20", "one known is enough")
end)

test("the player's augment of longer boons makes it longer; unread, no length", function()
    world({ on = { Job03_03 = true, Job01_00 = true } })
    near(hover().meal.seconds, 1728, 1e-6, "28 min 48 s")
    world({ on = { Job03_02 = true } })
    eq(hover().meal.seconds, 1440, "without it")
    world({ on = { Job03_03 = true }, longer = false })
    eq(hover(0).meal.seconds, nil, "by how much is not known")
    w.longer = { v1 = 1.2 }
    near(hover(0.6).meal.seconds, 1728, 1e-6, "read a little later")
    world({ on = false })
    w.on = nil
    eq(hover(0).meal.seconds, nil, "what is equipped is not known")
    eq(numbers(hover(0).meal.set), "15/15/15/15", "the rest is")
end)

test("a meat's meal is the same table while nothing changes, and its texts are asked once", function()
    world()
    local meal = hover(0).meal
    local texts = w.texts
    w.id = 28
    local other = hover(0.1).meal
    eq(other ~= meal, true, "another meat's")
    w.id = 29
    eq(hover(0.2).meal, meal, "the same"); eq(w.texts, texts * 2, "asked once a meat")
    -- texts that cannot be read
    world({ words = { [0] = "Сила" } })
    local words = hover().meal.words
    eq(words.attack, "Сила +++++", "read"); eq(words.defence, nil, "not read")
end)

test("the list of effects the game makes every frame is never touched, and nothing is set", function()
    world()
    local READS = { getBuffMessage = true, ["get(System.Guid)"] = true }
    for _, flow in ipairs({ IN, CHOOSING, CANCEL, QUESTION, OUT }) do
        w.flow = flow
        hover(flow)
    end
    for _, c in ipairs(R.calls) do
        eq(READS[c.sig] or c.sig:find("^get_") ~= nil, true, "a read: " .. c.sig)
    end
    local source = assert(io.open("mod/reframework/autorun/DD2DamageMeter/game/camp_screen.lua")):read("a")
    eq(source:gsub("%-%-[^\n]*", ""):find("Buff_?[lL]ist"), nil, "not in the code")
end)

T.finish()
