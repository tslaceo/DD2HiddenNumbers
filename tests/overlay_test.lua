package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local ui = require("stubs/ui").install()
local i18n = require("DD2DamageMeter/i18n")
local Settings = require("DD2DamageMeter/settings")
local View = require("DD2DamageMeter/view")
local Overlay = require("DD2DamageMeter/ui/overlay")
local SceneText = require("DD2DamageMeter/ui/scene_text")
local Gfx = require("DD2DamageMeter/ui/gfx")
local GAUGE = require("DD2DamageMeter/native/skin").GAUGE
local Bounds = require("window_bounds")
local rec = require("stubs/native").install() -- the game's lists: a letter is half its font size wide

local C = Overlay.COLORS
local WARM, DIMMER = 0x99F3FBFF, 0x99F0FBFF -- as they are drawn, 60 % opaque

-- A colour of its own as the meter draws a text in it.
local function drawn(color) return color & 0xFFFFFF | 0x99000000 end

-- ImGuiWindowFlags (ImGui 1.92.0), as the overlay passes them.
local NO_TITLE_BAR, NO_MOVE, NO_BACKGROUND, NO_MOUSE_INPUTS, NO_FOCUS_ON_APPEARING, NO_NAV = 1, 4, 128, 512, 4096, 196608
local NO_BRING_TO_FRONT_ON_FOCUS = 8192
local COND_ALWAYS = 1
local FULL_HD = { 1920, 1080 }

-- app.Character.JobEnum
local FIGHTER, MAGE, WARRIOR, TRICKSTER = 1, 3, 5, 9

local function make_settings(over)
    local saved = require("every_part")(over)
    return Settings.load({ read = function() return saved end, write = function(t) saved = t end })
end

-- Models in the shape view.lua produces (live/summary/details), strings already formatted. Guts is a warrior,
-- Torinald a fighter, Casca and Yves both mages (Casca first in the party, so Yves has the second shade).
local function live_model()
    return {
        header = { title = "Chimera", hp_text = "31 200 / 80 000", time = "5:18" },
        damage = {
            title = "Damage Dealt", total = "130 642", per_sec = "410/s",
            rows = {
                { key = "ch000000_00", name = "Guts", kind = "player", order = 0, job = WARRIOR, shade = 1, value = "52 898", fill = 1, per_sec = "166/s", share = "40%" },
                { key = "ch111007_00", name = "Torinald", kind = "pawn", order = 2, job = FIGHTER, shade = 1, value = "44 176", fill = 0.84, per_sec = "139/s", share = "34%" },
                { key = "ch100000_00", name = "Casca", kind = "pawn", order = 1, job = MAGE, shade = 1, value = "24 963", fill = 0.47, per_sec = "78/s", share = "19%" },
                { key = "ch111002_00", name = "Yves", kind = "pawn", order = 3, job = MAGE, shade = 2, value = "8 604", fill = 0.16, per_sec = "27/s", share = "7%" },
                { key = "ch300659_00", name = "Guard", kind = "ally", value = "908", fill = 0.02, per_sec = "3/s" },
            },
        },
        taken = {
            title = "Damage Taken", total = "6 844", per_sec = "21/s",
            rows = {
                { key = "ch000000_00", name = "Guts", kind = "player", order = 0, job = WARRIOR, shade = 1, value = "3 817", fill = 1, per_sec = "12/s", share = "56%" },
                { key = "ch100000_00", name = "Casca", kind = "pawn", order = 1, job = MAGE, shade = 1, value = "3 027", fill = 0.79, per_sec = "10/s", share = "44%" },
            },
        },
        heal = {
            title = "Healing", total = "8 243", per_sec = "26/s",
            rows = {
                { key = "ch111002_00", name = "Yves", kind = "pawn", order = 3, job = MAGE, shade = 2, value = "7 012", fill = 1, per_sec = "22/s", share = "85%" },
            },
        },
    }
end

local function summary_model()
    return {
        title = "Victory", time = "5:18",
        enemies = {
            { name = "Chimera", hp = "80 000", status = "killed", killed = true },
            { name = "Goblin", times = "×3", hp = "3 700", status = "2 of 3", killed = false },
        },
        damage = {
            title = "Damage Dealt", total = "103 428",
            rows = {
                { key = "ch000000_00", name = "Guts", kind = "player", order = 0, job = WARRIOR, shade = 1, value = "44 463", fill = 1, share = "43%" },
                { key = "ch111007_00", name = "Torinald", kind = "pawn", order = 2, job = FIGHTER, shade = 1, value = "31 494", fill = 0.71, share = "30%" },
                { key = "ch100000_00", name = "Casca", kind = "pawn", order = 1, job = MAGE, shade = 1, value = "21 235", fill = 0.48, share = "21%" },
            },
        },
        allies = {
            title = "Allies",
            rows = { { key = "ch300659_00", name = "Guard", kind = "ally", value = "908", fill = 0.02 } },
        },
        heal = {
            title = "Healing", total = "8 243",
            rows = { { key = "ch111002_00", name = "Yves", kind = "pawn", order = 3, job = MAGE, shade = 2, value = "7 012", fill = 1, share = "85%" } },
        },
        armor = { { label = "Party", value = "≈ 68 640", share = "88%" } },
    }
end

local function details_model()
    return {
        key = "ch111002_00", name = "Yves", kind = "pawn", order = 3, job = MAGE, shade = 2,
        rows = {
            { label = "Standard Attacks", hits = "45", total = "9 100", max = "310", share = "17%", perfect = "" },
            { label = "Wild Fury", hits = "11", total = "43 798", max = "5 100", share = "83%", perfect = "7" },
        },
        extra = { { label = "Full Damage (with Overkill)", value = "55 000" } },
    }
end

-- Everything anew; the meter's place is 40, 300.
local function fresh()
    ui.reset()
    rec.width = nil
    Gfx.fake(rec)
    Overlay.reset()
    i18n.set("en")
    local s = make_settings()
    s:set("window_x", 40); s:set("window_y", 300)
    return s
end

-- Draws one frame and returns the actions and the error.
local function draw(state, settings)
    ui.clear_calls()
    rec.clear()
    return Overlay.draw(state, settings)
end

-- The same of a frame that has to go well: a drawing error fails the test, the stacks must balance.
local function show(state, s)
    local actions, err = draw(state, s)
    if err then error("draw failed: " .. err, 2) end
    eq(ui.balanced(), true, "stacks balanced")
    return actions
end

local texts = rec.texts

local function index_of(list, text)
    for i, t in ipairs(list) do
        if t == text then return i end
    end
    return nil
end

local function has_text(s)
    return index_of(texts(), s) ~= nil
end

local function count_text(s)
    local n = 0
    for _, t in ipairs(texts()) do
        if t == s then n = n + 1 end
    end
    return n
end

-- The n-th call that drew `text`.
local function text_call(text, nth)
    local seen = 0
    for _, c in ipairs(rec.calls) do
        if c.text == text then
            seen = seen + 1
            if seen == (nth or 1) then return c end
        end
    end
    error("text not drawn: " .. text, 2)
end

local function right_of(c) return c.x + utf8.len(c.text) * c.px / 2 end
local function middle_of(c) return c.y + 0.485 * c.px end
local function foot_of(c) return c.y + 0.9 * c.px end -- its letters' lower line

-- The line of the window that is at height y (the header's buttons are items too, narrower ones).
local function item_at(y)
    local widest
    for _, it in ipairs(ui.items) do
        if it.y <= y and y < it.y + it.h and (not widest or it.w > widest.w) then widest = it end
    end
    return widest or error("no line at " .. y, 2)
end

-- The bar under the n-th text `text`; nil where there is none.
local function bar_of(text, nth)
    local it = item_at(middle_of(text_call(text, nth)))
    for _, g in ipairs(rec.calls_of("gauge")) do
        local middle = g.y + g.h / 2
        if it.y <= middle and middle < it.y + it.h then return g end
    end
end

local function brightness(col)
    return (col & 0xFF) + ((col >> 8) & 0xFF) + ((col >> 16) & 0xFF)
end

test("hidden draws nothing", function()
    local s = fresh()
    local a = draw({ mode = "hidden", live = live_model(), summary = summary_model(), details = details_model(),
        history_index = 1, history_count = 1 }, s)
    eq(#ui.calls + #rec.calls, 0, "no call at all")
    eq(a.select_actor, nil, "select_actor")
    eq(a.history, 0, "history")
    eq(a.hide, false, "hide")
    eq(a.back, false, "back")
    eq(a.moved, nil, "moved")

    -- nothing to show yet: a mode without its model draws nothing either
    draw({ mode = "live", history_index = 1, history_count = 0 }, s)
    eq(#ui.calls + #rec.calls, 0, "live without a model")
    draw({ mode = "summary", live = live_model(), history_index = 1, history_count = 0 }, s)
    eq(#ui.calls + #rec.calls, 0, "summary without a model")
end)

test("the live window: its texts, each once, in three blocks of rows with a bar", function()
    local s = fresh()
    show({ mode = "live", live = live_model(), history_index = 1, history_count = 0 }, s)
    eq(#ui.calls_of("begin_window"), 1, "one window")
    eq(#ui.calls_of("end_window"), 1, "closed once")
    eq(table.concat(texts(), "|"), table.concat({ "5:18", "Chimera", "31 200 / 80 000",
        "Damage Dealt", "130 642", "410/s", "Guts", "52 898", "166/s", "40%", "Torinald", "44 176",
        "139/s", "34%", "Casca", "24 963", "78/s", "19%", "Yves", "8 604", "27/s", "7%", "Guard", "908", "3/s",
        "Damage Taken", "6 844", "21/s", "Guts", "3 817", "12/s", "56%", "Casca", "3 027", "10/s", "44%",
        "Healing", "8 243", "26/s", "Yves", "7 012", "22/s", "85%" }, "|"),
        "in order: no dots between the numbers, no share of an ally's")
    for _, c in ipairs(rec.calls) do
        if c.text then
            eq(c.layer, "window", "on the window's list: " .. c.text)
            eq(c.style, "scene", "the style: " .. c.text)
            eq(c.fn, c.text:find("^%d") and "number" or "text", "a number's digits in cells: " .. c.text)
        end
    end
    -- every row has a bar: the party, the ally, whoever was hurt, the healers
    for _, t in ipairs({ "Guts", "Torinald", "Casca", "Yves", "Guard" }) do
        eq(bar_of(t) ~= nil, true, "a bar for " .. t)
    end
    for _, t in ipairs({ "Guts", "Casca", "Yves" }) do eq(bar_of(t, 2) ~= bar_of(t), true, "another one: " .. t) end
    -- rows do not overlap
    local rows = ui.items
    for i = 2, #rows do
        eq(rows[i].y >= rows[i - 1].y + rows[i - 1].h, true, "item " .. i .. " below item " .. (i - 1))
    end
end)

test("imgui paints nothing: its window is there for the mouse alone", function()
    local s = fresh()
    s:set("halo", true)
    for _, menu in ipairs({ false, true }) do
        ui.drawing_ui = menu
        for _, state in ipairs({ { mode = "live", live = live_model() }, { mode = "live", details = details_model() },
            { mode = "summary", summary = summary_model(), history_index = 2, history_count = 3 } }) do
            show(state, s)
            for _, c in ipairs(ui.calls) do eq(c.fn:find("^add_"), nil, "drawn by imgui: " .. c.fn) end
        end
    end
    eq(#ui.calls_of("push_style_color"), 1, "one colour pushed")
    eq(ui.calls_of("push_style_color")[1][1], 5, "the border colour (ImGuiCol_Border)...")
    eq(ui.calls_of("push_style_color")[1][2] >> 24, 0, "...made transparent")
end)

test("the sizes and the colours of the texts: the title larger, the numbers a little smaller, HP and time in the "
    .. "dimmer white",
    function()
    local s = fresh()
    show({ mode = "live", live = live_model() }, s)
    local name, numbers = text_call("Guts"), text_call("52 898")
    eq(numbers.px < name.px, true, "the numbers a little smaller")
    near(foot_of(name), foot_of(numbers), 1e-6, "on one line")
    local title, hp, time = text_call("Chimera"), text_call("31 200 / 80 000"), text_call("5:18")
    eq(title.px > name.px and hp.px < name.px, true, "the title larger, the HP smaller")
    eq(title.color, WARM, "the title warm white"); eq(hp.color, DIMMER, "the HP in the dimmer")
    eq(time.color, DIMMER, "the time too"); near(foot_of(title), foot_of(hp), 1e-6, "on one line")
    eq(name.color, WARM, "a name"); eq(numbers.color, WARM, "its numbers")
    eq(text_call("Guts", 2).color, WARM, "who was hurt"); eq(text_call("3 817").color, WARM, "his number")
end)

test("bars are filled by row.fill", function()
    local s = fresh()
    show({ mode = "live", live = live_model(), history_index = 1, history_count = 0 }, s)
    for name, fill in pairs({ Guts = 1, Torinald = 0.84, Casca = 0.47, Guard = 0.02 }) do
        eq(bar_of(name).share, fill, name)
        eq(bar_of(name).w, bar_of("Guts").w, "as wide as the others: " .. name)
    end
    eq(bar_of("Casca", 2).share, 0.79, "what she took"); eq(bar_of("Casca", 2).w, bar_of("Guts").w, "as wide")
    -- a missing or silly fill never breaks the bar
    local odd = live_model()
    odd.damage.rows[1].fill = 7
    odd.damage.rows[2].fill = nil
    odd.damage.rows[3].fill = -1
    odd.damage.rows[5].fill = 0.001
    show({ mode = "live", live = odd, history_index = 1, history_count = 0 }, s)
    eq(bar_of("Guts").share, 1, "at most full")
    eq(bar_of("Torinald").share, 0, "no fill: its track alone"); eq(bar_of("Casca").share, 0, "negative too")
    eq(bar_of("Guard").share, 0.001, "a tiny one as it is")
end)

test("party bars take the colour of the vocation, a second of the same vocation a shade", function()
    local s = fresh()
    show({ mode = "live", live = live_model(), history_index = 1, history_count = 0 }, s)
    local mage = C.vocation[MAGE]
    eq(bar_of("Guts").color, C.vocation[WARRIOR], "the player, a warrior")
    eq(bar_of("Torinald").color, C.vocation[FIGHTER], "a fighter")
    eq(bar_of("Casca").color, mage, "the first mage of the party")
    local yves = bar_of("Yves").color
    eq(yves, Overlay.shade(mage, 2), "the second mage: the second shade")
    eq(yves ~= mage, true, "told apart from Casca")
    eq(brightness(yves) > brightness(mage), true, "a lighter shade")
    eq(bar_of("Yves", 2).color, yves, "the same colour in the healing block")
    -- the other kinds
    eq(bar_of("Guard").color, C.ally, "an ally")

    -- the shade is the model's (view.lua ranks the whole party of the fight): the window does not rank the rows
    -- it shows, so a character keeps its colour when another one joins the list or the rows change places
    local gone = live_model()
    table.remove(gone.damage.rows, 3) -- Casca has no row (yet)
    gone.damage.rows[1], gone.damage.rows[3] = gone.damage.rows[3], gone.damage.rows[1]
    show({ mode = "live", live = gone, history_index = 1, history_count = 0 }, s)
    eq(bar_of("Yves").color, yves, "Yves keeps the second shade")
    local third = live_model()
    third.damage.rows[4].shade = 3
    show({ mode = "live", live = third, history_index = 1, history_count = 0 }, s)
    eq(bar_of("Yves").color, Overlay.shade(mage, 3), "a third: darker")
    eq(brightness(bar_of("Yves").color) < brightness(mage), true, "darker than the first")
    local none = live_model()
    none.damage.rows[4].shade = nil
    show({ mode = "live", live = none, history_index = 1, history_count = 0 }, s)
    eq(bar_of("Yves").color, mage, "no shade: the vocation's colour")

    -- a vocation that could not be read is grey, shaded the same way
    local unknown = live_model()
    unknown.damage.rows[2].job = nil
    unknown.damage.rows[1].job = 0
    unknown.damage.rows[3].job, unknown.damage.rows[3].shade = 11, 2
    show({ mode = "live", live = unknown, history_index = 1, history_count = 0 }, s)
    eq(bar_of("Guts").color, C.unknown, "JobEnum 0: unknown")
    eq(bar_of("Torinald").color, C.unknown, "nil: unknown")
    eq(bar_of("Casca").color, Overlay.shade(C.unknown, 2), "a value outside the enum: unknown, with its shade")

    -- the summary colours the same way
    show({ mode = "summary", summary = summary_model(), history_index = 1, history_count = 1 }, s)
    eq(bar_of("Torinald").color, C.vocation[FIGHTER], "summary: by vocation")
    eq(bar_of("Yves").color, Overlay.shade(mage, 2), "summary: the healer is the second mage")
    eq(bar_of("Guard").color, C.ally, "summary: the ally")
end)

test("how bright the game's bar of the n-th member of a vocation is: less for the darker shade alone", function()
    eq(Overlay.brightness(1), 1, "the first"); eq(Overlay.brightness(2), 1, "the second's shade is paler already")
    near(Overlay.brightness(3), 0.7, 1e-9, "the third, as its shade"); eq(Overlay.brightness(4), 1, "a fourth")
    eq(Overlay.brightness(nil), 1, "no rank")
end)

test("the shades of a colour", function()
    local mage = C.vocation[MAGE]
    eq(Overlay.shade(mage, 1), mage, "the first keeps the colour")
    eq(Overlay.shade(mage, nil), mage, "no rank: the colour")
    eq(Overlay.shade(mage, 2) >> 24, mage >> 24, "alpha kept")
    eq(brightness(Overlay.shade(mage, 2)) > brightness(mage), true, "second lighter")
    eq(brightness(Overlay.shade(mage, 3)) < brightness(mage), true, "third darker")
    eq(Overlay.shade(mage, 4) ~= Overlay.shade(mage, 2), true, "a fourth has its own")
    -- every vocation colour is distinct, and none is a kind's colour
    local seen = {}
    for job = 1, 10 do
        local col = C.vocation[job]
        eq(type(col), "number", "colour of vocation " .. job)
        eq(seen[col], nil, "vocation " .. job .. " has its own colour")
        seen[col] = true
    end
    for _, kind in ipairs({ "unknown", "ally", "other", "enemy" }) do eq(seen[C[kind]], nil, kind .. " is no vocation colour") end
    -- the vocation colours' values (0xAABBGGRR)
    eq(C.vocation[1], 0xFF544BB8, "Fighter #B84B54")
    eq(C.vocation[10], 0xFF658E99, "Warfarer #998E65")
    eq(C.unknown, 0xFF80858A, "unknown #8A8580")
    eq(C.ally, 0xFF70818C, "allies #8C8170")
    eq(C.other, 0xFF70757A, "Other #7A7570")
    eq(C.enemy, 0xFF7F368F, "enemies #8F367F")
    eq(C.enemy_label, 0xFFDCB4E6, "their titles and diamonds #E6B4DC")
end)

test("no input flags while the REFramework menu is closed", function()
    local s = fresh()
    ui.drawing_ui = false
    ui.press("damage:ch000000_00")
    local a = draw({ mode = "live", live = live_model(), history_index = 1, history_count = 0 }, s)
    local flags = ui.calls_of("begin_window")[1][3]
    eq(flags & NO_MOUSE_INPUTS, NO_MOUSE_INPUTS, "mouse passes through")
    eq(flags & NO_NAV, NO_NAV, "no navigation focus")
    eq(flags & NO_FOCUS_ON_APPEARING, NO_FOCUS_ON_APPEARING, "does not take focus")
    eq(flags & NO_TITLE_BAR, NO_TITLE_BAR, "no title bar")
    eq(flags & NO_BACKGROUND, NO_BACKGROUND, "imgui draws no background nor border: the overlay paints its own")
    eq(flags & NO_BRING_TO_FRONT_ON_FOCUS, NO_BRING_TO_FRONT_ON_FOCUS, "stays behind the REFramework windows")
    eq(#ui.calls_of("invisible_button"), 0, "no clickable rows")
    eq(#ui.calls_of("button"), 0, "no buttons")
    eq(a.select_actor, nil, "a click cannot select anything")
    eq(a.hide, false, "nor hide")

    -- the same window with the menu open takes input and can be dragged
    ui.drawing_ui = true
    draw({ mode = "live", live = live_model(), history_index = 1, history_count = 0 }, s)
    flags = ui.calls_of("begin_window")[1][3]
    eq(flags & NO_MOUSE_INPUTS, 0, "mouse input on")
    eq(flags & NO_NAV, 0, "navigation on")
    eq(flags & NO_MOVE, 0, "movable")
    eq(flags & NO_TITLE_BAR, NO_TITLE_BAR, "still no title bar")
    eq(flags & NO_FOCUS_ON_APPEARING, NO_FOCUS_ON_APPEARING, "still does not steal focus when it appears")
    eq(flags & NO_BRING_TO_FRONT_ON_FOCUS, NO_BRING_TO_FRONT_ON_FOCUS, "still behind the REFramework windows")
    eq(#ui.calls_of("invisible_button") > 0, true, "rows are clickable now")
end)

test("click on a name returns select_actor when the menu is open", function()
    local s = fresh()
    ui.drawing_ui = true
    local state = { mode = "live", live = live_model(), history_index = 1, history_count = 0 }

    local a = draw(state, s)
    eq(a.select_actor, nil, "no click, no selection")

    ui.press("damage:ch111007_00")
    a = draw(state, s)
    eq(a.select_actor, "ch111007_00", "damage row")
    eq(a.hide, false, "only a selection")
    eq(a.history, 0, "history untouched")

    ui.press("heal:ch111002_00")
    a = draw(state, s)
    eq(a.select_actor, "ch111002_00", "heal row")

    ui.press("damage:ch300659_00")
    a = draw(state, s)
    eq(a.select_actor, "ch300659_00", "ally row")

    -- the same actor in two blocks never shares a button id
    local ids = {}
    for _, b in ipairs(ui.calls_of("invisible_button")) do
        eq(ids[b.id], nil, "unique id " .. b.id)
        ids[b.id] = true
    end

    ui.press("taken:ch100000_00")
    a = draw(state, s)
    eq(a.select_actor, "ch100000_00", "whoever was hurt")

    -- the button is the whole row: the name, the numbers and the bar under them
    local b = ui.find("invisible_button", "damage:ch000000_00")
    local name, bar = text_call("Guts"), bar_of("Guts")
    eq(b.x <= name.x and name.y >= b.y and name.y < b.y + b.h, true, "the name is on the button")
    eq(bar.y + bar.h <= b.y + b.h + 1e-9 and bar.x + bar.w <= b.x + b.w + 1e-9, true, "and the bar")

    -- the summary rows work the same way
    ui.press("damage:ch000000_00")
    a = draw({ mode = "summary", summary = summary_model(), history_index = 1, history_count = 1 }, s)
    eq(a.select_actor, "ch000000_00", "summary damage row")
    ui.press("heal:ch111002_00")
    a = draw({ mode = "summary", summary = summary_model(), history_index = 1, history_count = 1 }, s)
    eq(a.select_actor, "ch111002_00", "summary heal row")
    ui.press("allies:ch300659_00")
    a = draw({ mode = "summary", summary = summary_model(), history_index = 1, history_count = 1 }, s)
    eq(a.select_actor, "ch300659_00", "summary ally row")
end)

test("history buttons return -1/1", function()
    local s = fresh()
    ui.drawing_ui = true
    local state = { mode = "summary", summary = summary_model(), history_index = 2, history_count = 3 }

    eq(draw(state, s).history, 0, "no click, no paging")
    eq(has_text("Fight 2 of 3"), true, "which fight it is, in the journal's words")

    ui.press("history_prev")
    eq(draw(state, s).history, -1, "‹")
    ui.press("history_next")
    eq(draw(state, s).history, 1, "›")

    -- the ends have nothing to page to
    state.history_index = 1
    draw(state, s)
    eq(ui.find("invisible_button", "history_prev"), nil, "no ‹ at the first entry")
    eq(has_text("‹"), true, "a dim ‹ instead")
    eq(ui.find("invisible_button", "history_next") ~= nil, true, "› is there")
    state.history_index = 3
    draw(state, s)
    eq(ui.find("invisible_button", "history_next"), nil, "no › at the last entry")
    eq(ui.find("invisible_button", "history_prev") ~= nil, true, "‹ is there")

    -- a single fight: nothing to page, nothing to count
    state.history_index, state.history_count = 1, 1
    draw(state, s)
    eq(ui.find("invisible_button", "history_prev"), nil, "no ‹ with one fight")
    eq(ui.find("invisible_button", "history_next"), nil, "no › with one fight")
    eq(has_text("Fight 1 of 1"), false, "no counter with one fight")

    -- the live window has no history at all
    draw({ mode = "live", live = live_model(), history_index = 2, history_count = 3 }, s)
    eq(ui.find("invisible_button", "history_prev"), nil, "no ‹ in the live window")

    -- menu closed: the position is shown, the buttons are not
    ui.drawing_ui = false
    state.history_index, state.history_count = 2, 3
    ui.press("history_prev")
    eq(draw(state, s).history, 0, "no paging without the menu")
    eq(has_text("Fight 2 of 3"), true, "the counter stays")
    eq(#ui.calls_of("invisible_button"), 0, "no buttons")
end)

test("the x button hides, the back button leaves the details", function()
    local s = fresh()
    ui.drawing_ui = true
    ui.press("hide")
    eq(draw({ mode = "live", live = live_model(), history_index = 1, history_count = 0 }, s).hide, true, "hide in live")
    eq(has_text("×"), true, "the × is drawn")
    ui.press("hide")
    eq(draw({ mode = "summary", summary = summary_model(), history_index = 1, history_count = 1 }, s).hide, true, "hide in summary")
    ui.press("hide")
    eq(draw({ mode = "live", live = live_model(), details = details_model(), history_index = 1, history_count = 0 }, s).hide,
        true, "hide in details")

    ui.press("back")
    local a = draw({ mode = "live", live = live_model(), details = details_model(), history_index = 1, history_count = 0 }, s)
    eq(a.back, true, "back from the details")
    eq(a.hide, false, "back is not hide")
    draw({ mode = "live", live = live_model(), history_index = 1, history_count = 0 }, s)
    eq(ui.find("invisible_button", "back"), nil, "no back button without details")

    -- the header's only button without fights to page through: the window is dragged by it, and by the blocks' titles
    local header = item_at(middle_of(text_call("Chimera")))
    for _, b in ipairs(ui.calls_of("invisible_button")) do
        eq(b.id == "hide" or b.y >= header.y + header.h, true, "nothing in the header is a button but ×: " .. b.id)
        for _, title in ipairs({ "Damage Dealt", "Damage Taken", "Healing" }) do
            local y = middle_of(text_call(title))
            eq(y < b.y or y >= b.y + b.h, true, title .. ": no button: " .. b.id)
        end
    end

    ui.drawing_ui = false
    ui.press("hide")
    eq(draw({ mode = "live", live = live_model(), history_index = 1, history_count = 0 }, s).hide, false, "no x without the menu")
end)

test("details replace the bars", function()
    local s = fresh()
    ui.drawing_ui = true
    local a = draw({ mode = "live", live = live_model(), details = details_model(), history_index = 1, history_count = 0 }, s)
    eq(a.select_actor, nil, "nothing selected")
    eq(has_text("Yves"), true, "character name")
    eq(has_text("Damage Dealt"), false, "the live blocks are gone")
    eq(has_text("Healing"), false, "all of them")
    -- column headings come from the language file
    for _, key in ipairs({ "details_hits", "details_total", "details_max", "details_perfect" }) do
        eq(has_text(i18n.t(key)), true, "heading " .. key)
    end
    for _, t in ipairs({ "Standard Attacks", "45", "9 100", "310", "17%", "Wild Fury", "11", "43 798", "5 100", "83%",
        "7", "Full Damage (with Overkill)", "55 000" }) do
        eq(has_text(t), true, "cell " .. t)
    end
    -- table cells line up: the "Total" heading is above the totals
    local head = text_call(i18n.t("details_total"))
    local cell = text_call("9 100")
    near(right_of(head), right_of(cell), 1e-6, "right-aligned column")
    eq(ui.balanced(), true, "balanced")

    -- a row with a missing cell is drawn without it
    local gap = details_model()
    gap.rows[1].perfect = nil
    gap.rows[1].max = nil
    draw({ mode = "live", live = live_model(), details = gap, history_index = 1, history_count = 0 }, s)
    eq(has_text("Standard Attacks"), true, "row with missing cells")
    eq(ui.balanced(), true, "balanced")

    -- a table with wide numbers makes the window wider instead of overflowing it
    local wide = details_model()
    wide.rows[2].total = "123 456 789 012"
    wide.rows[2].max = "987 654 321"
    wide.rows[2].hits = "1 234 567"
    draw({ mode = "live", live = live_model(), details = wide, history_index = 1, history_count = 0 }, s)
    local right_edge = -math.huge
    for _, it in ipairs(ui.items) do right_edge = math.max(right_edge, it.x + it.w) end
    for _, c in ipairs(rec.calls) do
        if c.text then eq(right_of(c) <= right_edge + 1e-6, true, "inside the window: " .. c.text) end
    end
    -- the label never runs into the first number
    eq(right_of(text_call("Wild Fury")) <= text_call("1 234 567").x, true, "label left of the numbers")

    -- no perfect hits anywhere: no column for them
    local m = details_model()
    m.rows[2].perfect = ""
    draw({ mode = "summary", summary = summary_model(), details = m, history_index = 1, history_count = 1 }, s)
    eq(has_text(i18n.t("details_perfect")), false, "perfect column left out")
    eq(has_text("Wild Fury"), true, "details also open from the summary")
    eq(has_text("Damage Dealt"), false, "the summary blocks are gone")

    -- details of an older model (no kind, no job): no crest, no error
    local old = details_model()
    old.key, old.kind, old.order, old.job = nil, nil, nil, nil
    local _, err = draw({ mode = "live", live = live_model(), details = old, history_index = 1, history_count = 0 }, s)
    eq(err, nil, "no error")
    eq(#rec.calls_of("crest"), 0, "no crest")

    -- hidden stays hidden even with details
    draw({ mode = "hidden", details = details_model(), history_index = 1, history_count = 0 }, s)
    eq(#ui.calls + #rec.calls, 0, "hidden")
end)

test("a notice is one dim line at the bottom of every view", function()
    local s = fresh()
    local notice = "Game update? 2 game methods not found"
    for _, state in ipairs({
        { mode = "live", live = live_model() },
        { mode = "summary", summary = summary_model(), history_index = 1, history_count = 1 },
        { mode = "live", live = live_model(), details = details_model() },
    }) do
        draw(state, s)
        eq(has_text(notice), false, "no notice without one: " .. state.mode)
        state.notice = notice
        draw(state, s)
        local list = texts()
        eq(list[#list], notice, "the last line: " .. state.mode)
        eq(index_of(list, notice), #list, "drawn once")
        eq(ui.balanced(), true, "balanced")
    end
    draw({ mode = "live", live = live_model(), notice = notice }, s)
    eq(text_call(notice).color, DIMMER, "the dim text colour")
    -- hidden stays hidden
    draw({ mode = "hidden", live = live_model(), notice = notice }, s)
    eq(#ui.calls + #rec.calls, 0, "notice or not")
end)

test("summary draws the summary blocks", function()
    local s = fresh()
    draw({ mode = "summary", summary = summary_model(), history_index = 1, history_count = 1 }, s)
    eq(ui.balanced(), true, "balanced")
    local list = texts()
    local dealt, healed = "Damage Dealt", "Healing"
    for _, t in ipairs({ "Victory", "5:18", "Chimera", "80 000", "killed", "Goblin ×3", "3 700", "2 of 3",
        dealt, "Guts", "44 463", "43%", "Allies", "Guard", "908", healed, "7 012", "85%",
        "Party", "≈ 68 640", "88%" }) do
        eq(index_of(list, t) ~= nil, true, "summary shows " .. t)
    end
    eq(index_of(list, "103 428"), index_of(list, dealt) + 1, "the total after its title")
    eq(index_of(list, "8 243"), index_of(list, healed) + 1, "the healing total after its title")
    -- section names come from i18n
    for _, key in ipairs({ "enemies", "armor" }) do
        eq(has_text(i18n.t(key)), true, "section " .. key)
    end
    -- the order of the sections
    local order = { i18n.t("enemies"), dealt, "Allies", healed, i18n.t("armor") }
    local last = 0
    for _, t in ipairs(order) do
        local at = index_of(list, t)
        eq(at > last, true, t .. " comes after the previous section")
        last = at
    end
    -- no bars for enemies and armor
    eq(bar_of("Guts") ~= nil, true, "damage rows are bars")
    eq(bar_of("Goblin ×3"), nil, "enemy rows are plain text")
    eq(bar_of("Party"), nil, "armor rows are plain text")

    -- empty blocks are not drawn
    local m = summary_model()
    m.heal.rows = {}
    m.allies.rows = {}
    m.armor = {}
    m.enemies = {}
    draw({ mode = "summary", summary = m, history_index = 1, history_count = 1 }, s)
    for _, t in ipairs({ healed, "Allies", i18n.t("armor"), i18n.t("enemies") }) do
        eq(has_text(t), false, "empty block " .. t .. " left out")
    end
    eq(has_text(dealt), true, "the damage block stays")
end)

test("allies follow show_allies in the fight window and summary_allies in the summary", function()
    local s = fresh()
    draw({ mode = "live", live = live_model(), history_index = 1, history_count = 0 }, s)
    eq(has_text("Guard"), true, "ally row shown by default")
    draw({ mode = "summary", summary = summary_model(), history_index = 1, history_count = 1 }, s)
    eq(has_text("Allies"), true, "ally block shown by default")

    s:set("show_allies", false)
    draw({ mode = "live", live = live_model(), history_index = 1, history_count = 0 }, s)
    eq(has_text("Guard"), false, "ally row hidden")
    eq(has_text("Guts"), true, "party rows stay")
    draw({ mode = "summary", summary = summary_model(), history_index = 1, history_count = 1 }, s)
    eq(has_text("Allies"), true, "the summary has a switch of its own: the block stays")
    eq(has_text("Guard"), true, "and its rows")

    s:set("show_allies", true)
    s:set("summary_allies", false)
    draw({ mode = "live", live = live_model(), history_index = 1, history_count = 0 }, s)
    eq(has_text("Guard"), true, "the fight window does not follow the summary's switch")
    draw({ mode = "summary", summary = summary_model(), history_index = 1, history_count = 1 }, s)
    eq(has_text("Allies"), false, "ally block hidden")
    eq(has_text("Guard"), false, "and its rows")
    eq(has_text("Guts"), true, "the party stays")
end)

local function other_row(value, fill, per_sec)
    return { key = "other", name = "Other", kind = "other", value = value, fill = fill, per_sec = per_sec }
end

test("Other rows are grey, stay when show_allies is off and follow live_other", function()
    local s = fresh()
    local live = live_model()
    table.insert(live.damage.rows, other_row("200", 0.5, "1/s"))
    table.insert(live.heal.rows, other_row("50", 0.25, "0/s"))
    local state = { mode = "live", live = live, history_index = 1, history_count = 0 }

    draw(state, s)
    eq(count_text("Other"), 2, "a damage row and a heal row")
    local d, h = bar_of("Other", 1), bar_of("Other", 2)
    eq(d.color, C.other, "the damage row is grey"); eq(h.color, C.other, "the heal row is grey too")
    eq(C.other ~= C.ally, true, "a grey of its own, not the allies'")
    eq(d.share, 0.5, "its fill"); eq(h.share, 0.25, "and its")
    eq(has_text("200") and has_text("1/s"), true, "its numbers"); eq(has_text("50") and has_text("0/s"), true, "and its")
    eq(index_of(texts(), "Other") > index_of(texts(), "Guard"), true, "after the ally row")

    -- the setting hides allies only
    s:set("show_allies", false)
    draw(state, s)
    eq(has_text("Guard"), false, "the ally is hidden")
    eq(count_text("Other"), 2, "both Other rows stay")
    eq(bar_of("Other", 1).color, C.other, "still grey")
    eq(has_text("Guts"), true, "party rows stay")

    -- live_other hides the Other rows, in the damage block and the healing block alike, and nothing else
    s:set("show_allies", true)
    s:set("live_other", false)
    draw(state, s)
    eq(count_text("Other"), 0, "no Other row")
    eq(has_text("Guard"), true, "the ally stays"); eq(has_text("Guts"), true, "so do the party rows")
    eq(has_text("Yves"), true, "and the healer")
    eq(has_text("Healing"), true, "the healing block keeps its title")
    s:set("show_allies", false)
    draw(state, s)
    eq(has_text("Guard"), false, "allies off as well"); eq(has_text("Guts"), true, "the party stays")

    -- the summary's switch does not hide the fight window's Other rows
    s:set("live_other", true)
    s:set("summary_other", false)
    draw(state, s)
    eq(count_text("Other"), 2, "summary_other is the summary's")
end)

test("the summary's Other rows: with the allies, alone, and without party damage", function()
    local s = fresh()
    local m = summary_model()
    table.insert(m.allies.rows, other_row("200", 0.25))
    table.insert(m.heal.rows, other_row("50", 0.1))
    local state = { mode = "summary", summary = m, history_index = 1, history_count = 1 }

    draw(state, s)
    eq(count_text("Other"), 2, "a damage row and a heal row")
    local list = texts()
    eq(index_of(list, "Allies") < index_of(list, "Guard") and index_of(list, "Guard") < index_of(list, "Other"), true,
        "Other follows the allies rows")
    eq(index_of(list, "Other") < index_of(list, "Healing"), true, "and comes before the healing block")
    eq(bar_of("Other", 1).color, C.other, "grey"); eq(bar_of("Other", 2).color, C.other, "the heal row is grey too")
    eq(has_text("200"), true, "value without a share")

    -- allies off: the ally rows and their block go, Other stays under the damage block
    s:set("summary_allies", false)
    draw(state, s)
    list = texts()
    eq(has_text("Guard"), false, "ally hidden"); eq(has_text("Allies"), false, "ally block hidden")
    eq(count_text("Other"), 2, "both Other rows stay")
    eq(index_of(list, "Damage Dealt") < index_of(list, "Other") and index_of(list, "Other") < index_of(list, "Healing"),
        true, "Other sits between the damage and healing blocks")
    eq(bar_of("Other", 1).color, C.other, "still grey")
    s:set("show_allies", false)
    draw(state, s)
    eq(has_text("Allies"), false, "the fight window's switch is not the summary's"); eq(count_text("Other"), 2, "Other stays")
    s:set("show_allies", true)

    -- summary_other takes the Other rows away, in the allies block and in the healing block
    s:set("summary_allies", true)
    s:set("summary_other", false)
    draw(state, s)
    eq(count_text("Other"), 0, "no Other row"); eq(has_text("Guard"), true, "the ally stays")
    eq(has_text("Allies"), true, "with its heading"); eq(has_text("Yves"), true, "and the healer stays")
    s:set("summary_allies", false)
    draw(state, s)
    eq(has_text("Allies"), false, "nothing of the block is left"); eq(has_text("Guard"), false, "no ally")
    eq(has_text("Damage Dealt"), true, "the party's damage stays"); eq(has_text("Guts"), true, "party")
    s:set("summary_other", true)
    s:set("summary_allies", false)

    -- Other is all the damage there is: it gets the damage heading
    m = summary_model()
    m.damage.rows, m.damage.total = {}, "0"
    m.allies.rows = { other_row("200", 1) }
    draw({ mode = "summary", summary = m, history_index = 1, history_count = 1 }, s)
    eq(has_text("Damage Dealt"), true, "heading without a total"); eq(has_text("Allies"), false, "no allies heading")
    eq(count_text("Other"), 1, "the row")
    eq(index_of(texts(), "Damage Dealt") < index_of(texts(), "Other"), true, "under the heading")
    -- allies shown and no party damage: the Allies heading, as before
    s:set("summary_allies", true)
    m.allies.rows = { { key = "ch300659_00", name = "Guard", kind = "ally", value = "908", fill = 1 }, other_row("200", 0.2) }
    draw({ mode = "summary", summary = m, history_index = 1, history_count = 1 }, s)
    eq(has_text("Allies"), true, "Allies heading"); eq(has_text("Damage Dealt"), false, "no empty damage block")
    -- nothing to show at all: no heading
    s:set("summary_allies", false)
    m.allies.rows = { { key = "ch300659_00", name = "Guard", kind = "ally", value = "908", fill = 1 } }
    draw({ mode = "summary", summary = m, history_index = 1, history_count = 1 }, s)
    eq(has_text("Allies"), false, "only a hidden ally: no heading")
    eq(has_text("Damage Dealt"), false, "and no damage heading")
end)

test("an Other row is not a button: it has no details", function()
    local s = fresh()
    ui.drawing_ui = true
    local live = live_model()
    table.insert(live.damage.rows, other_row("200", 0.5, "1/s"))
    table.insert(live.heal.rows, other_row("50", 0.25, "0/s"))
    ui.press("damage:other"); ui.press("heal:other")
    local a = draw({ mode = "live", live = live, history_index = 1, history_count = 0 }, s)
    eq(a.select_actor, nil, "nothing selected")
    for _, b in ipairs(ui.calls_of("invisible_button")) do
        eq(b.id ~= "damage:other" and b.id ~= "heal:other", true, "no button " .. tostring(b.id))
    end
    eq(count_text("Other"), 2, "the rows are drawn all the same")
    -- real rows keep their buttons
    ui.press("damage:ch300659_00")
    a = draw({ mode = "live", live = live, history_index = 1, history_count = 0 }, s)
    eq(a.select_actor, "ch300659_00", "an ally row still opens its details")
end)

test("switched-off live blocks are not drawn", function()
    local s = fresh()
    local state = { mode = "live", live = live_model(), history_index = 1, history_count = 0 }
    draw(state, s)
    eq(has_text("Damage Taken"), true, "all three blocks to begin with")

    s:set("live_taken", false)
    draw(state, s)
    eq(has_text("Damage Taken"), false, "no «Damage Taken» title")
    eq(has_text("3 817"), false, "and no rows"); eq(count_text("Guts"), 1, "his damage row stays")
    eq(has_text("Damage Dealt"), true, "damage stays")
    eq(has_text("Healing"), true, "healing stays")
    eq(has_text("Chimera"), true, "the header stays")
    eq(ui.balanced(), true, "balanced")

    s:set("live_taken", true)
    s:set("live_damage", false)
    draw(state, s)
    eq(has_text("Damage Dealt"), false, "no damage title")
    eq(has_text("52 898"), false, "no damage rows"); eq(has_text("Guard"), false, "nor allies")
    eq(has_text("3 817"), true, "taken stays"); eq(count_text("Yves"), 1, "the healer stays")

    s:set("live_damage", true)
    s:set("live_heal", false)
    draw(state, s)
    eq(has_text("Healing"), false, "no healing title")
    eq(count_text("Yves"), 1, "only the damage row of Yves is left"); eq(has_text("Guts"), true, "damage stays")

    -- all off: the header alone
    s:set("live_damage", false); s:set("live_taken", false)
    draw(state, s)
    eq(#ui.calls_of("begin_window"), 1, "the window is still drawn")
    eq(#texts(), 3, "the header's title, HP and time are all that is left")
    eq(has_text("Chimera") and has_text("31 200 / 80 000") and has_text("5:18"), true, "the header")

    -- a block the model does not have is not drawn, and is no error, whatever the setting says
    s:set("live_damage", true); s:set("live_taken", true); s:set("live_heal", true)
    local m = live_model()
    m.taken, m.heal = nil, nil
    local _, err = draw({ mode = "live", live = m, history_index = 1, history_count = 0 }, s)
    eq(err, nil, "no error")
    eq(has_text("Damage Taken"), false, "no taken block in the model")
    eq(has_text("Healing"), false, "no healing block in the model")
    eq(has_text("Guts"), true, "damage is drawn")
    m.damage = nil
    _, err = draw({ mode = "live", live = m, history_index = 1, history_count = 0 }, s)
    eq(err, nil, "a model with the header only draws"); eq(has_text("Chimera"), true, "the header")
end)

test("a new install: the blocks that are on, one right under the other, the first where the first one always is",
    function()
    local function at(text) return text_call(text).y end
    for _, w in ipairs({ { { mode = "live", live = live_model() }, "Damage Dealt", { "Damage Taken" },
                { "Damage Dealt", "Healing" } },
            { { mode = "summary", summary = summary_model(), history_index = 1, history_count = 1 }, "Enemies",
                { "Enemies", "Falls and Environment" }, { "Damage Dealt", "Healing", i18n.t("armor") } } }) do
        local all = fresh()
        show(w[1], all)
        local first, title = at(w[2]), rec.texts()[1]
        local _, _, high = Overlay.extent()
        local step = at("Healing") - at("Damage Dealt")
        local new = fresh()
        new:reset(1)
        new:set("window_x", 40); new:set("window_y", 300)
        show(w[1], new)
        eq(rec.texts()[1], title, "the header"); near(at(w[4][1]), first, 1e-6, "the first block right under it")
        for _, text in ipairs(w[3]) do eq(has_text(text), false, text .. ": off") end
        local last = first
        for i = 2, #w[4] do
            eq(at(w[4][i]) > last, true, w[4][i] .. ": under the one before"); last = at(w[4][i])
        end
        eq(at("Healing") - at("Damage Dealt") <= step, true, "no gap where a block is not")
        local _, _, low = Overlay.extent()
        eq(low < high, true, "lower than with all of them")
    end
end)

test("switched-off summary blocks are not drawn", function()
    local s = fresh()
    local state = { mode = "summary", summary = summary_model(), history_index = 1, history_count = 1 }
    local dealt, healed = "Damage Dealt", "Healing"

    s:set("summary_enemies", false)
    draw(state, s)
    eq(has_text(i18n.t("enemies")), false, "no enemies title"); eq(has_text("Goblin ×3"), false, "no enemy rows")
    eq(has_text(dealt) and has_text(healed) and has_text(i18n.t("armor")), true, "the other blocks stay")
    eq(has_text("Victory"), true, "the header stays")

    s:set("summary_enemies", true)
    s:set("summary_damage", false)
    draw(state, s)
    eq(has_text(dealt), false, "no damage title"); eq(has_text("Guts"), false, "no party rows")
    eq(has_text("Allies"), true, "the allies block has a switch of its own"); eq(has_text("Guard"), true, "so has its row")
    eq(has_text(healed), true, "healing stays")

    s:set("summary_damage", true)
    s:set("summary_heal", false)
    draw(state, s)
    eq(has_text(healed), false, "no healing title"); eq(has_text("Yves"), false, "no healer")
    eq(has_text(dealt), true, "damage stays")

    s:set("summary_heal", true)
    s:set("summary_armor", false)
    draw(state, s)
    eq(has_text(i18n.t("armor")), false, "no armor title")
    eq(has_text("Party"), false, "no armor row")
    eq(has_text(healed), true, "healing stays")

    -- everything off: the header alone
    for _, key in ipairs({ "summary_enemies", "summary_damage", "summary_heal", "summary_allies" }) do s:set(key, false) end
    draw(state, s)
    eq(#texts(), 2, "the title and the time are all that is left")
    eq(has_text("Victory") and has_text("5:18"), true, "the header")
    eq(ui.balanced(), true, "balanced")

    -- a block the model does not have is not drawn, whatever the setting says
    for _, key in ipairs({ "summary_enemies", "summary_damage", "summary_heal", "summary_allies", "summary_armor" }) do
        s:set(key, true)
    end
    local m = summary_model()
    m.enemies, m.heal, m.armor, m.allies = nil, nil, nil, nil
    local _, err = draw({ mode = "summary", summary = m, history_index = 1, history_count = 1 }, s)
    eq(err, nil, "no error")
    eq(has_text(dealt), true, "damage is drawn"); eq(has_text(healed), false, "no healing in the model")
    eq(has_text(i18n.t("enemies")) or has_text("Allies") or has_text(i18n.t("armor")), false, "nor the others")
    m.damage = nil
    _, err = draw({ mode = "summary", summary = m, history_index = 1, history_count = 1 }, s)
    eq(err, nil, "a model with the title only draws"); eq(has_text("Victory"), true, "the title")

    -- the damage block off and Other the only grey row: it still has a heading
    s:set("summary_allies", false)
    m = summary_model()
    m.damage = nil
    m.allies.rows = { other_row("200", 0.5) }
    draw({ mode = "summary", summary = m, history_index = 1, history_count = 1 }, s)
    eq(has_text("Allies"), false, "no allies heading"); eq(count_text("Other"), 1, "the Other row")
    eq(has_text("Damage Dealt"), true, "under the damage heading")
    eq(index_of(texts(), "Damage Dealt") < index_of(texts(), "Other"), true, "above it")
end)

test("no damage types in the summary", function()
    local s = fresh()
    local m = summary_model()
    -- a v1 model still carrying its types draws without them
    m.types = { { label = "Slash", share = "78%", fill = 1 }, { label = "Magic", share = "12%", fill = 0.15 } }
    local _, err = draw({ mode = "summary", summary = m, history_index = 1, history_count = 1 }, s)
    eq(err, nil, "no error")
    eq(has_text("Damage types"), false, "no «Damage types» title")
    eq(has_text("Slash") or has_text("Magic") or has_text("78%"), false, "no type rows")
    eq(has_text("Healing"), true, "the rest of the summary is there")
    i18n.set("ru")
    draw({ mode = "summary", summary = m, history_index = 1, history_count = 1 }, s)
    eq(has_text("Типы урона"), false, "nor in Russian")
    i18n.set("en")
end)

test("the details table: cells are numbers, its headings are not", function()
    local s = fresh()
    show({ mode = "live", live = live_model(), details = details_model(), history_index = 1, history_count = 0 }, s)
    for _, key in ipairs({ "details_hits", "details_total", "details_max", "details_perfect" }) do
        eq(text_call(i18n.t(key)).fn, "text", "heading " .. key)
    end
    eq(text_call("%").fn, "text", "the % heading"); eq(text_call("Wild Fury").fn, "text", "a skill's name")
    eq(text_call("9 100").fn, "number", "a cell"); eq(text_call("55 000").fn, "number", "an extra line's")
end)

test("the backdrop, when on, is the game's soft one behind all of the texts, as dark as the opacity says", function()
    local s = fresh()
    show({ mode = "live", live = live_model() }, s)
    eq(#rec.calls_of("back"), 0, "off by default")
    s:set("halo", true)
    local wide = details_model()
    wide.rows[2].total = "123 456 789 012"
    for _, opacity in ipairs({ 0.78, 0.4, 0.2 }) do
        s:set("opacity", opacity)
        for _, state in ipairs({ { mode = "live", live = live_model(), notice = "Game update?" },
            { mode = "summary", summary = summary_model(), history_index = 1, history_count = 1 },
            { mode = "live", live = live_model(), details = wide } }) do
            show(state, s)
            local back = rec.calls_of("back")
            eq(#back > 0, true, "there")
            for _, b in ipairs(back) do
                eq(b.layer, "back", "under the window"); eq(b.alpha, opacity, "as dark")
                eq(b.x0 == back[1].x0 and b.y0 == back[1].y0 and b.x1 == back[1].x1 and b.y1 == back[1].y1, true,
                    "one over the other")
            end
            for _, c in ipairs(rec.calls) do
                if c.text then
                    eq(c.x > back[1].x0 and right_of(c) < back[1].x1 and c.y > back[1].y0
                        and c.y + c.px < back[1].y1, true, "behind " .. c.text)
                end
            end
        end
    end
    s:set("halo", false)
    show({ mode = "live", live = live_model() }, s)
    eq(#rec.calls_of("back"), 0, "off again")
end)

-- What is left of a ground of middle brightness behind the middle of it, where the game's picture lets nothing through.
-- The game mixes colours in linear light.
test("the backdrop is nearly black at 100 %, and at any other mark its share of that", function()
    local function linear(v) return ((v / 255 + 0.055) / 1.055) ^ 2.4 end
    local function seen(l) return (1.055 * l ^ (1 / 2.4) - 0.055) * 255 end
    local s = fresh()
    s:set("halo", true)
    for tenth = 1, 10 do
        s:set("opacity", tenth / 10)
        show({ mode = "live", live = live_model() }, s)
        local light = linear(128)
        for _, b in ipairs(rec.calls_of("back")) do
            eq(b.color & 0xFFFFFF, 0x11110F, "the colour of every backing")
            local a = (b.color >> 24) / 255 * b.alpha
            light = light * (1 - a) + linear(0x11) * a
        end
        near((128 - seen(light)) / (128 - 0x11), 0.9 * tenth / 10, 0.012, tenth .. "0 %")
    end
end)

-- What the live window draws at 100 % on a display of 1920 x 1080 with its place at 40, 300 (its content starts 8 px
-- further): the larger meter in numbers, so that nothing changes its size unseen.
test("the size of the meter at 100 %: its letters, bars, gaps and width", function()
    local s = fresh()
    s:set("halo", true)
    show({ mode = "live", live = live_model(), notice = "Game update?" }, s)
    for text, px in pairs({ Guts = 14.5833, ["52 898"] = 13.4167, ["166/s"] = 13.4167, ["40%"] = 13.4167,
        Chimera = 16.6667, ["31 200 / 80 000"] = 12.8333, ["5:18"] = 14, ["Damage Dealt"] = 14.5833,
        ["130 642"] = 14.5833 }) do
        near(text_call(text).px, px, 1e-3, "the letters of " .. text)
    end
    for text, at in pairs({ Chimera = { 48, 312.1667 }, ["Damage Dealt"] = { 48, 358.5521 },
        Guts = { 89.0926, 391.6771 }, Torinald = { 89.0926, 435.3021 }, ["Damage Taken"] = { 48, 615.4271 },
        Healing = { 48, 741.4271 } }) do
        near(text_call(text).x, at[1], 1e-3, "where it begins: " .. text)
        near(text_call(text).y, at[2], 1e-3, "how high: " .. text)
    end
    near(text_call("Guts", 2).x, 89.0926, 1e-3, "who was hurt"); near(text_call("Guts", 2).y, 648.5521, 1e-3, "how high")
    near(right_of(text_call("40%")), 473, 1e-3, "the content is 425 px wide"); eq(Overlay.WIDTH, 425, "as it says")
    local rule, crest, gauge = rec.calls_of("rule")[1], rec.calls_of("crest")[1], bar_of("Guts")
    near(rule.x0, 35.5, 1e-3, "the rule"); near(rule.x1, 485.5, 1e-3, "its end")
    near(rule.h, 10.375, 1e-3, "its height")
    near(crest.size, 39.625, 1e-3, "the crest"); near(crest.x, 43.5972, 1e-3, "where it stands")
    near(gauge.x, 89.0926, 1e-3, "the bar"); near(gauge.w, 383.9074, 1e-3, "its width")
    near(gauge.h / GAUGE.HEIGHT * GAUGE.base.h, 9.375, 1e-3, "its thickness")
    local back = rec.calls_of("back")[1]
    near(back.x0, 35.5, 1e-3, "the backdrop"); near(back.y0, 295.5, 1e-3, "its top")
    near(back.x1, 485.5, 1e-3, "its right end"); near(back.y1, 848.0833, 1e-3, "its lower end")
end)

test("on a display smaller than 1920 x 1080 the meter is smaller, by a fifth at most: all of it, whatever it shows",
    function()
    -- the display and how large 100 % is there against 1920 x 1080
    local DISPLAYS = { { 1920, 1080, 1 }, { 1600, 900, 900 / 1080 }, { 1680, 1050, 1680 / 1920 }, { 1440, 900, 0.8 },
        { 1366, 768, 0.8 }, { 1280, 800, 0.8 }, { 1280, 720, 0.8 }, { 1024, 768, 0.8 }, { 1920, 800, 0.8 },
        { 1920, 1200, 1 }, { 2560, 1440, 4 / 3 }, { 3440, 1440, 4 / 3 }, { 3840, 2160, 2 } }
    local STATES = { live = { mode = "live", live = live_model() },
        summary = { mode = "summary", summary = summary_model() },
        details = { mode = "summary", summary = summary_model(), details = details_model() } }
    -- every px the frame drew, but for the places: they have imgui's gaps in them, which no size changes
    local function sizes(state, d, size)
        local s = fresh()
        ui.display = { x = d[1], y = d[2] }
        s:set("meter_size", size)
        show(state, s)
        local out = {}
        for i, c in ipairs(rec.calls) do
            out[i] = { c.fn .. " " .. tostring(c.text), c.px or c.size or c.h or 0, c.x1 and c.x1 - c.x0 or c.w or 0 }
        end
        local left, right = Overlay.extent()
        local _, measured = Overlay.measure(state, s)
        near(measured, right, 1e-9, "measured as it is drawn")
        return out, left + right
    end
    for name, state in pairs(STATES) do
        for _, size in ipairs({ 0.6, 1 }) do
            local usual, wide = sizes(state, FULL_HD, size)
            for _, d in ipairs(DISPLAYS) do
                local where = string.format("%s x%g on %dx%d: ", name, size, d[1], d[2])
                local here, across = sizes(state, d, size)
                eq(#here, #usual, where .. "all of it is there")
                for i, c in ipairs(here) do
                    eq(c[1], usual[i][1], where .. i)
                    -- a small meter's bars are as thin as a bar can be, and its rows are by them
                    if size == 1 or not (c[1]:find("^crest") or c[1]:find("^gauge")) then
                        near(c[2], d[3] * usual[i][2], 1e-6, where .. "how high: " .. c[1])
                        near(c[3], d[3] * usual[i][3], 1e-6, where .. "how wide: " .. c[1])
                    end
                end
                if d[3] < 1 then eq(across < wide, true, where .. "the window too") end
            end
        end
    end
end)

test("on a small display a size above 100 % is what it is there, as far as there is room for all of the meter", function()
    local s = fresh()
    ui.display = { x = 1280, y = 720 }
    local state = { mode = "live", live = live_model() }
    for i = 2, #state.live.damage.rows do state.live.damage.rows[i] = nil end
    state.live.taken, state.live.heal = nil, nil
    show(state, s)
    local px = text_call("Guts").px
    near(px, 0.8 * 14.5833, 1e-3, "100 %")
    for _, size in ipairs({ 1.2, 1.5, 2 }) do
        s:set("meter_size", size)
        for _ = 1, 3 do show(state, s) end
        near(text_call("Guts").px, size * px, 1e-9, "a low meter as large as it is asked: " .. size)
    end
end)

test("the size comes from the settings", function()
    local s = fresh()
    local state = { mode = "live", live = live_model(), history_index = 1, history_count = 0 }
    show(state, s)
    local px, bar = text_call("Guts").px, bar_of("Guts")
    s:set("meter_size", 2)
    show(state, s)
    near(text_call("Guts").px, 2 * px, 1e-9, "the letters double")
    near(bar_of("Guts").w, 2 * bar.w, 1e-6, "bars are twice as wide")
end)

test("a large meter is no higher than a low display, but never smaller than at 100 %", function()
    local s = fresh()
    s:set("window_y", 20)
    local views = { { mode = "live", live = live_model() }, { mode = "summary", summary = summary_model() } }
    local function drawn(state, display, size, frames)
        ui.display = display
        s.values.meter_size = size
        for _ = 1, frames do show(state, s) end
        return rec.calls_of("text")[1].px, select(3, Overlay.extent())
    end
    local low, high = { x = 1280, y = 720 }, { x = 1920, y = 1080 }
    for _, state in ipairs(views) do
        local mode = state.mode
        local function model(rows)
            local m = mode == "live" and live_model() or summary_model()
            for i = 1, rows do
                m.damage.rows[i] = { key = "a" .. i, name = "Casca", kind = "pawn", value = "9", fill = 1 }
            end
            return { mode = mode, [mode] = m }
        end
        local usual = 0.8 * drawn(model(8), high, 1, 2) -- 100 % there
        near(drawn(model(8), low, 1, 2), usual, 1e-9, mode .. ": at 100 %")
        local asked = 1.5 * usual
        local _, asked_down = drawn(model(8), high, 1.2, 2)
        eq(asked_down > 720, true, mode .. ": it would be higher than the display: " .. asked_down)
        local px, now = drawn(model(8), low, 1.5, 6)
        eq(px > usual and px < asked, true, mode .. ": larger than at 100 %, but not that large")
        eq(now <= 680 and now > 660, true, mode .. ": all the display has room for: " .. now)
        for _ = 1, 5 do eq(drawn(model(8), low, 1.5, 1), px, mode .. ": and it stays as large") end
        near(drawn(model(18), low, 1.5, 6), usual, 1e-9, mode .. ": higher than the display at 100 % too: not smaller")
        near(drawn(model(1), low, 1.2, 6), usual * 1.2, 1e-9, mode .. ": a low one is as large as it is asked")
        -- the example beside the settings is as large as it is asked, and leaves the window's height alone
        local example = model(18)
        example.any_height = true
        near(drawn(example, low, 1.5, 3), asked, 1e-9, mode .. ": any height")
        near(drawn(model(1), low, 1.2, 1), usual * 1.2, 1e-9, mode .. ": the window is as it was")
    end
end)

test("the window position comes from the settings and is not forced every frame", function()
    local s = fresh()
    local state = { mode = "live", live = live_model(), history_index = 1, history_count = 0 }
    draw(state, s)
    local set = ui.calls_of("set_next_window_pos")
    eq(#set, 1, "position set on the first frame")
    eq(set[1].x, 40, "window_x")
    eq(set[1].y, 300, "window_y")
    eq(set[1].cond, COND_ALWAYS, "applied now")
    -- set before the window starts
    local before
    for i, c in ipairs(ui.calls) do
        if c.fn == "set_next_window_pos" then before = i end
        if c.fn == "begin_window" then eq(before ~= nil and before < i, true, "set before begin_window") end
    end

    draw(state, s)
    eq(#ui.calls_of("set_next_window_pos"), 0, "later frames leave the window where it is")

    s:set("window_x", 120)
    draw(state, s)
    set = ui.calls_of("set_next_window_pos")
    eq(#set, 1, "a changed setting moves the window")
    eq(set[1].x, 120, "new x")
    eq(set[1].y, 300, "same y")
    draw(state, s)
    eq(#ui.calls_of("set_next_window_pos"), 0, "and then it rests")
end)

test("moved is reported once, when a drag ends", function()
    local s = fresh()
    ui.drawing_ui = true
    local state = { mode = "live", live = live_model(), history_index = 1, history_count = 0 }
    eq(draw(state, s).moved, nil, "first frame")

    -- the player grabs the window and drags it: nothing is reported while the button is down
    ui.mouse_down = true
    ui.window_pos = { x = 70, y = 320 }
    eq(draw(state, s).moved, nil, "dragging")
    ui.window_pos = { x = 90.4, y = 330.6 }
    eq(draw(state, s).moved, nil, "still dragging")
    eq(#ui.calls_of("set_next_window_pos"), 0, "the window is not pulled back during the drag")

    -- released: one report, whole pixels
    ui.mouse_down = false
    local a = draw(state, s)
    eq(type(a.moved), "table", "drag ended")
    eq(a.moved.x, 90, "x")
    eq(a.moved.y, 331, "y")

    -- the caller stores it right away; the window then stays where it is
    s:set("window_x", a.moved.x)
    s:set("window_y", a.moved.y)
    eq(draw(state, s).moved, nil, "reported once")
    eq(#ui.calls_of("set_next_window_pos"), 0, "no snap after the settings follow the drag")
    eq(draw(state, s).moved, nil, "and never again")
end)

test("a drag over the left or the upper edge snaps back to it", function()
    local s = fresh()
    ui.drawing_ui = true
    local state = { mode = "live", live = live_model(), history_index = 1, history_count = 0 }
    draw(state, s)
    ui.mouse_down = true
    ui.window_pos = { x = -50, y = 320 }
    draw(state, s)
    ui.mouse_down = false
    local a = draw(state, s)
    eq(a.moved.x, 0, "reported at the edge")
    s:set("window_x", a.moved.x)
    s:set("window_y", a.moved.y)
    draw(state, s)
    local set = ui.calls_of("set_next_window_pos")
    eq(#set, 1, "the window is put there")
    eq(set[1].x, 0, "x at the edge")
    eq(set[1].y, 320, "y as dragged")
    draw(state, s)
    eq(#ui.calls_of("set_next_window_pos"), 0, "once")
end)

test("a drag the settings do not follow snaps back", function()
    local s = fresh()
    ui.drawing_ui = true
    local state = { mode = "live", live = live_model(), history_index = 1, history_count = 0 }
    draw(state, s)
    ui.mouse_down = true
    ui.window_pos = { x = 500, y = 320 }
    draw(state, s)
    ui.mouse_down = false
    eq(draw(state, s).moved.x, 500, "reported as dragged")
    draw(state, s)
    local set = ui.calls_of("set_next_window_pos")
    eq(#set, 1, "the window is put where the settings say")
    eq(set[1].x .. " " .. set[1].y, "40 300", "as before the drag")
end)

test("a click without a move, or a move without the menu, is not a drag", function()
    local s = fresh()
    ui.drawing_ui = true
    local state = { mode = "live", live = live_model(), history_index = 1, history_count = 0 }
    draw(state, s)
    ui.mouse_down = true
    eq(draw(state, s).moved, nil, "button down, window still")
    ui.mouse_down = false
    eq(draw(state, s).moved, nil, "button up, window still")

    -- the game window is pushed around while the menu is closed
    ui.drawing_ui = false
    ui.mouse_down = true
    ui.window_pos = { x = 10, y = 10 }
    eq(draw(state, s).moved, nil, "no drag without the menu")
    ui.mouse_down = false
    eq(draw(state, s).moved, nil, "and none after")
end)

test("a saved place that is off the display: the window goes where all of it is seen, the setting stays", function()
    local function bottom()
        local y = 0
        for _, it in ipairs(ui.items) do y = math.max(y, it.y + it.h) end
        return y
    end
    local s = fresh()
    ui.display = { x = 1920, y = 1080 }
    s:set("window_x", 2800); s:set("window_y", 700)
    local state = { mode = "live", live = live_model(), history_index = 1, history_count = 0 }
    draw(state, s)
    eq(draw(state, s).moved, nil, "no drag of the player's")
    local set = ui.calls_of("set_next_window_pos")
    eq(#set, 1, "put anew once its size is known")
    local x, y = ui.window_pos.x, ui.window_pos.y
    eq(x + 425 + 16 <= 1920 and x > 1920 - 425 - 60, true, "at the right edge: " .. x)
    eq(bottom() <= 1080 - 8 and bottom() > 1080 - 40, true, "at the lower one: " .. bottom())
    eq(math.type(x) == "integer" and math.type(y) == "integer", true, "whole pixels")
    for _ = 1, 5 do
        eq(draw(state, s).moved, nil, "nothing to save")
        eq(#ui.calls_of("set_next_window_pos"), 0, "then it rests")
    end
    eq(s.values.window_x, 2800, "the saved place stays")

    -- a display as large as the one it was saved on: back to the saved place
    ui.display = { x = 3440, y = 1440 }
    draw(state, s); draw(state, s); draw(state, s)
    eq(ui.window_pos.x, 2800, "back on the wide display"); eq(ui.window_pos.y, 700, "y too")
    -- a window higher than the display: from its upper edge on
    local high = live_model()
    for i = 1, 60 do
        high.damage.rows[i] = { key = "a" .. i, name = "Guard", kind = "ally", value = "9", fill = 1 }
    end
    ui.display = { x = 1920, y = 1080 }
    for _ = 1, 3 do draw({ mode = "live", live = high, history_index = 1, history_count = 0 }, s) end
    eq(ui.window_pos.y, 0, "as far as it fits")

    -- a minimized game has no size: nothing moves
    ui.display = { x = 0, y = 0 }
    for _ = 1, 3 do
        draw(state, s)
        eq(#ui.calls_of("set_next_window_pos"), 0, "no size, no move")
    end
    ui.display = { x = 1920, y = 1080 }
    draw(state, s); draw(state, s)

    -- a place chosen now is the player's, wherever it is
    s:set("window_x", 1800)
    for _ = 1, 3 do draw(state, s) end
    eq(ui.window_pos.x, 1800, "as the settings say")
    -- one that fits is left alone, on a start and on another display
    Overlay.reset()
    s:set("window_x", 100); s:set("window_y", 200)
    for _ = 1, 3 do draw(state, s) end
    ui.display = { x = 2560, y = 1440 }
    for _ = 1, 3 do draw(state, s) end
    eq(ui.window_pos.x, 100, "left alone"); eq(ui.window_pos.y, 200, "y too")
end)

test("a place given with the state is the window's while it is given; then it is back where it stood", function()
    local function where() return ui.window_pos.x .. " " .. ui.window_pos.y end
    local s = fresh()
    ui.display, ui.drawing_ui = { x = 1920, y = 1080 }, true
    eq(Overlay.extent(), nil, "no size before it was drawn")
    s:set("window_x", 2900); s:set("window_y", 300)
    local state = { mode = "live", live = live_model(), history_index = 1, history_count = 0 }
    eq(table.concat({ Overlay.place(s) }, " "), "2900 300", "where it will be")
    for _ = 1, 3 do draw(state, s) end
    local home = where()
    eq(home ~= "2900 300", true, "put where all of it is seen")
    eq(table.concat({ Overlay.place(s) }, " "), home, "it is there")
    local left, right, down = Overlay.extent()
    eq(left >= 0 and left < 40 and right >= 425 and right < 505 and down > 60, true, "its size")
    eq(ui.find("invisible_button", "hide") ~= nil, true, "a button")

    state.at = { x = 500, y = 600 }
    eq(draw(state, s).moved, nil, "no drag")
    eq(where(), "500 600", "at once")
    for _ = 1, 3 do draw(state, s); eq(where(), "500 600", "it stays") end
    eq(ui.find("invisible_button", "hide"), nil, "no button to press by a drag")
    eq(table.concat({ Overlay.place(s) }, " "), home, "its own place is the same")
    -- dragged meanwhile: the drag is told, the place is the caller's to give
    ui.mouse_down = true
    draw(state, s)
    ui.window_pos = { x = 700, y = 200 }
    draw(state, s)
    ui.mouse_down = false
    local moved = draw(state, s).moved
    eq(moved.x .. " " .. moved.y, "700 200", "told")
    state.at = moved
    draw(state, s)
    eq(#ui.calls_of("set_next_window_pos"), 0, "no jump")
    -- another display does not move it
    ui.display = { x = 1280, y = 720 }
    for _ = 1, 3 do draw(state, s) end
    eq(where(), "700 200", "where it was given")
    ui.display = { x = 1920, y = 1080 }

    state.at = nil
    for _ = 1, 3 do draw(state, s) end
    eq(where(), home, "back")
    state.at = { x = 10, y = 20 }
    draw(state, s)
    s:set("window_x", 11); s:set("window_y", 21)
    state.at = nil
    draw(state, s)
    eq(where(), "11 21", "where new settings say")
    ui.drawing_ui = false
end)

-- What a frame drew and where, and what it asked of imgui, as one text.
local function whole_frame()
    local out = {}
    for _, list in ipairs({ rec.calls, ui.calls }) do
        for _, c in ipairs(list) do
            out[#out + 1] = table.concat({ c.fn, tostring(c.text or c.id), tostring(c.x or c.x0), tostring(c.y or c.y0),
                tostring(c.color), tostring(c.px or c.w) }, " ")
        end
    end
    return table.concat(out, "\n")
end

test("a meter measured is as large as once it is drawn: at any size, on any display, with any switches", function()
    local states = { { mode = "live", live = live_model() }, { mode = "summary", summary = summary_model() },
        { mode = "live", live = live_model(), notice = "Game update?" },
        { mode = "summary", summary = summary_model(), details = details_model() } }
    local n = 0
    for _, d in ipairs({ { 1280, 720 }, { 1920, 1080 }, { 3440, 1440 }, { 3840, 2160 } }) do
        for _, size in ipairs({ 0.5, 1, 1.5 }) do
            for _, set in ipairs({ {}, { bar_size = 1.5, halo = true }, { bar_size = 0.5, live_taken = false,
                    summary_enemies = false, summary_allies = false } }) do
                for i, state in ipairs(states) do
                    local where = string.format("%dx%d x%g, state %d", d[1], d[2], size, i)
                    local s = fresh()
                    ui.display = { x = d[1], y = d[2] }
                    s.values.meter_size = size
                    for k, v in pairs(set) do s.values[k] = v end
                    local left, right, down, err
                    for _ = 1, 8 do                -- on a low display it settles as the window does
                        rec.clear()
                        ui.clear_calls()
                        left, right, down, err = Overlay.measure(state, s)
                        eq(err, nil, where); eq(#rec.calls, 0, where .. ": nothing is drawn")
                        eq(ui.balanced(), true, where)
                    end
                    eq(Overlay.extent(), nil, where .. ": it is not the meter's size")
                    for _ = 1, 8 do show(state, s) end
                    local a, b, c = Overlay.extent()
                    near(left, a, 1e-6, where .. ": left"); near(right, b, 1e-6, where .. ": right")
                    near(down, c, 1e-6, where .. ": down")
                    n = n + 1
                end
            end
        end
    end
    eq(n, 144)
    local s = fresh()
    eq(Overlay.measure({ mode = "hidden", live = live_model() }, s), nil, "nothing to be drawn has no size")
    eq(Overlay.measure({ mode = "summary" }, s), nil)
end)

test("what is measured does not depend on what was measured before it in the same frame, itself or another, or "
    .. "one that raised", function()
    local broken = live_model()
    broken.taken.rows[1].name = {}                 -- it raises half way down
    local live, summary, error_in = { mode = "live", live = live_model() },
        { mode = "summary", summary = summary_model() }, { mode = "live", live = broken }
    for _, open in ipairs({ false, true }) do
        local s = fresh()
        ui.drawing_ui = open
        local function size(state)
            local left, right, down, err = Overlay.measure(state, s)
            return string.format("%s %s %s %s", left, right, down, err)
        end
        local function alone(state)
            ui.clear_calls()
            return size(state)
        end
        local of_live, of_summary = alone(live), alone(summary)
        eq(of_live ~= of_summary, true, "two sizes")
        ui.clear_calls()
        eq(size(live), of_live); eq(size(summary), of_summary, "after another one")
        eq(size(summary), of_summary, "after itself"); eq(size(live), of_live, "after them all")
        eq(size(error_in):find("nil nil nil", 1, true), 1, "it raises")
        eq(size(live), of_live, "after one that raised"); eq(size(summary), of_summary)
        eq(ui.balanced(), true)
        ui.drawing_ui = false
    end
end)

test("the meter that is there knows nothing of another one that is measured", function()
    local function frames(measuring)
        local s, out = fresh(), {}
        ui.display, ui.drawing_ui, s.values.meter_size = { x = 1280, y = 720 }, true, 1.5
        local t = 0
        local clock = Gfx.clock
        Gfx.clock = function() return t end
        for i = 1, 40 do
            t = i * 0.05
            local m = live_model()
            m.damage.per_sec, m.damage.rows[1].value = i .. "/s", tostring(1000 * (41 - i)) -- it grows narrower
            if measuring then
                Overlay.measure({ mode = "summary", summary = summary_model() }, s)
                Overlay.measure({ mode = "live", live = live_model(), fight = "another" }, s)
            end
            show({ mode = "live", live = m, fight = 1 }, s)
            out[i] = whole_frame()
        end
        Gfx.clock, ui.drawing_ui = clock, false
        return out
    end
    local alone, beside = frames(false), frames(true)
    for i = 1, 40 do eq(beside[i], alone[i], "frame " .. i) end
end)

test("an error as a meter is measured is told, and its window is closed", function()
    local s = fresh()
    local broken = live_model()
    broken.damage.rows[1].name = {}
    local left, _, _, err = Overlay.measure({ mode = "live", live = broken }, s)
    eq(left, nil); eq(type(err), "string"); eq(ui.balanced(), true, "closed")
    show({ mode = "live", live = live_model() }, s)
    eq(has_text("Chimera"), true, "the meter goes on")
end)

test("the window is not put anywhere while the player drags it, and where he leaves it is its place", function()
    local s = fresh()
    ui.drawing_ui = true
    local state = { mode = "live", live = live_model(), history_index = 1, history_count = 0 }
    draw(state, s)
    draw(state, s)
    ui.mouse_down = true
    ui.window_pos = { x = 1700, y = 320 }
    draw(state, s)
    ui.display = { x = 1280, y = 720 }
    for _ = 1, 5 do
        draw(state, s)
        eq(#ui.calls_of("set_next_window_pos"), 0, "the display changed: still the player's")
    end
    ui.window_pos = { x = 1100, y = 330 }
    draw(state, s)
    ui.mouse_down = false
    local moved = draw(state, s).moved
    eq(moved.x, 1100, "reported")
    s:set("window_x", moved.x); s:set("window_y", moved.y)
    for _ = 1, 3 do draw(state, s) end
    eq(ui.window_pos.x, 1100, "left where he put it")
    -- a window that was put inside is dragged from there
    ui.display = { x = 800, y = 600 }
    for _ = 1, 3 do draw(state, s) end
    local x = ui.window_pos.x
    eq(x < 1100, true, "put inside"); eq(s.values.window_x, 1100, "the setting stays")
    ui.mouse_down = true
    ui.window_pos = { x = x - 50, y = 330 }
    draw(state, s)
    ui.mouse_down = false
    eq(draw(state, s).moved.x, x - 50, "reported from there")
end)

test("a drag ending when the menu closes is still reported", function()
    local s = fresh()
    ui.drawing_ui = true
    local state = { mode = "live", live = live_model(), history_index = 1, history_count = 0 }
    draw(state, s)
    ui.mouse_down = true
    ui.window_pos = { x = 200, y = 210 }
    draw(state, s)
    ui.drawing_ui = false
    ui.mouse_down = false
    local a = draw(state, s)
    eq(type(a.moved), "table", "reported")
    eq(a.moved.x, 200, "x")
end)

test("long names are cut to fit their bar", function()
    local s = fresh()
    local m = live_model()
    local long = string.rep("Immensely Long Name ", 8)
    m.damage.rows[1].name = long
    m.taken.rows[1].name = "Hurt " .. long
    draw({ mode = "live", live = m, history_index = 1, history_count = 0 }, s)
    -- the drawn text that starts with `prefix`
    local function drawn_with(prefix)
        for _, t in ipairs(texts()) do
            if t:sub(1, #prefix) == prefix then return t end
        end
    end
    for _, case in ipairs({
        { prefix = "Immensely", numbers = "52 898" },
        { prefix = "Hurt Imm", numbers = "3 817" },
    }) do
        local drawn = drawn_with(case.prefix)
        eq(drawn ~= nil, true, case.prefix .. ": drawn, shortened")
        eq(#drawn < #long, true, case.prefix .. ": shorter than the full text")
        eq(drawn:sub(-2), "..", case.prefix .. ": marked as cut")
        eq(right_of(text_call(drawn)) <= text_call(case.numbers).x, true, case.prefix .. ": ends before the numbers start")
    end
    eq(ui.balanced(), true, "balanced")

    -- Cyrillic is cut on character boundaries
    local ru = live_model()
    ru.damage.rows[1].name = string.rep("Очень длинное имя ", 8)
    draw({ mode = "live", live = ru, history_index = 1, history_count = 0 }, s)
    for _, t in ipairs(texts()) do
        eq(utf8.len(t) ~= nil, true, "valid UTF-8: " .. t)
    end
end)

test("section names follow the interface language", function()
    local s = fresh()
    i18n.set("ru")
    draw({ mode = "summary", summary = summary_model(), details = nil, history_index = 1, history_count = 1 }, s)
    for _, key in ipairs({ "enemies", "armor" }) do
        eq(has_text(i18n.t(key)), true, "ru " .. key)
    end
    eq(has_text("Enemies"), false, "no English heading left")
    draw({ mode = "live", live = live_model(), details = details_model(), history_index = 1, history_count = 0 }, s)
    eq(has_text(i18n.t("details_hits")), true, "ru details heading")
    eq(has_text("Hits"), false, "no English column heading left")
    i18n.set("en")
end)

-- Overlay.draw must not raise, whatever fails: returns the actions and the error text, and leaves no window begun and
-- no colour pushed.
local function safe_draw(state, settings)
    local ok, actions, err = pcall(draw, state, settings)
    eq(ok, true, "no error escaped: " .. tostring(actions))
    eq(type(actions), "table", "actions come back anyway")
    eq(actions.history, 0, "neutral actions")
    eq(actions.hide, false, "neutral actions")
    eq(ui.balanced(), true, "the stacks are balanced")
    return actions, err
end

test("a broken model never raises and the window is still closed", function()
    local s = fresh()
    local m = live_model()
    m.damage.rows = 5 -- not a list
    local _, err = safe_draw({ mode = "live", live = m, history_index = 1, history_count = 0 }, s)
    eq(type(err), "string", "the error comes back as a string")
    eq(#ui.calls_of("begin_window"), 1, "the window had been started")
    eq(#ui.calls_of("end_window"), 1, "and was ended")
    local title = live_model()
    title.header.title = {}
    _, err = safe_draw({ mode = "live", live = title, history_index = 1, history_count = 0 }, s)
    eq(type(err), "string", "a title that is not a text")

    -- a broken details model, a broken summary, a state that is not a table
    local d = details_model()
    d.rows = false
    _, err = safe_draw({ mode = "summary", summary = summary_model(), details = d, history_index = 1, history_count = 1 }, s)
    eq(type(err), "string", "broken details")
    local sm = summary_model()
    sm.armor = 5 -- not a list
    _, err = safe_draw({ mode = "summary", summary = sm, history_index = 1, history_count = 1 }, s)
    eq(type(err), "string", "broken summary")
    _, err = safe_draw(nil, s)
    eq(type(err), "string", "no state")
    _, err = safe_draw({ mode = "live", live = live_model() }, nil)
    eq(type(err), "string", "no settings")

    -- a healthy frame has no error and the next frame works after a broken one
    _, err = safe_draw({ mode = "live", live = live_model(), history_index = 1, history_count = 0 }, s)
    eq(err, nil, "no error")
    eq(has_text("Guts"), true, "drawn")
    _, err = safe_draw({ mode = "hidden" }, s)
    eq(err, nil, "hidden is not an error")
end)

test("a failure before, in or after the window start never raises", function()
    local state = { mode = "live", live = live_model(), history_index = 1, history_count = 0 }

    -- settings that raise when read: nothing was started
    local bad = { values = setmetatable({}, { __index = function() error("values exploded") end }) }
    local _, err = safe_draw(state, bad)
    eq(err:find("values exploded", 1, true) ~= nil, true, "message kept")
    eq(#ui.calls_of("begin_window"), 0, "no window was started")

    -- the size is missing: fails after begin_window
    local no_size = fresh()
    no_size.values.meter_size = nil
    _, err = safe_draw(state, no_size)
    eq(type(err), "string", "no size")
    eq(#ui.calls_of("end_window"), 1, "window ended")

    -- the drag tracking fails right after begin_window
    local fresh_settings = fresh()
    local get_pos = imgui.get_window_pos
    imgui.get_window_pos = function() error("no window pos") end
    _, err = safe_draw(state, fresh_settings)
    imgui.get_window_pos = get_pos
    eq(err:find("no window pos", 1, true) ~= nil, true, "drag tracking failure reported")
    eq(#ui.calls_of("end_window"), 1, "window ended")

    -- the list it draws on fails: the window is still ended
    local rule = rec.window.rule
    rec.window.rule = function() error("no rule") end
    _, err = safe_draw(state, fresh())
    rec.window.rule = rule
    eq(err:find("no rule", 1, true) ~= nil, true, "a drawing failure reported")
    eq(#ui.calls_of("end_window"), 1, "window ended")

    -- the window cannot be started: the colour already pushed is popped, no end_window
    local begin = imgui.begin_window
    imgui.begin_window = function() error("no window") end
    _, err = safe_draw(state, fresh())
    imgui.begin_window = begin
    eq(err:find("no window", 1, true) ~= nil, true, "begin failure reported")
    eq(#ui.calls_of("end_window"), 0, "nothing to end")
    eq(#ui.calls_of("pop_style_color"), 1, "colour popped")

    -- the menu state query fails before anything is started
    local is_drawing = reframework.is_drawing_ui
    reframework.is_drawing_ui = function() error("no menu state") end
    _, err = safe_draw(state, fresh())
    reframework.is_drawing_ui = is_drawing
    eq(err:find("no menu state", 1, true) ~= nil, true, "menu query failure reported")

    -- the background layer fails (the backdrop is drawn last): reported, all unwound
    local halo = fresh()
    halo:set("halo", true)
    local back = rec.back.back
    rec.back.back = function() error("no background layer") end
    _, err = safe_draw(state, halo)
    rec.back.back = back
    eq(err:find("no background layer", 1, true) ~= nil, true, "background failure reported")
    eq(has_text("Guts"), true, "the text was drawn before")

    -- a click recorded before the failure is not lost
    local clicking = fresh()
    ui.drawing_ui = true
    ui.press("damage:ch000000_00")
    local m = live_model()
    m.taken.title = {} -- no text: fails after the damage block
    local actions
    actions, err = safe_draw({ mode = "live", live = m, history_index = 1, history_count = 0 }, clicking)
    eq(type(err), "string", "failure after the damage block")
    eq(actions.select_actor, "ch000000_00", "the click made before the failure is kept")
end)

-- What is drawn ----------------------------------------------------------------------------------------

local LIVE = { mode = "live", live = live_model() }

test("the blocks' titles differ at a glance: the damage, the healing, the damage to the party; no bar's colour"
    .. " but the Trickster's", function()
    local DAMAGE, HEAL, PARTY = 0xFF6A89E8, 0xFF9AD986, 0xFFDCB4E6       -- E8896A, 86D99A, E6B4DC
    local function apart(a, b)
        local d = 0
        for shift = 0, 16, 8 do d = d + math.abs(((a >> shift) & 0xFF) - ((b >> shift) & 0xFF)) end
        return d
    end
    local s = fresh()
    show(LIVE, s)
    eq(rec.find_text("Damage Dealt").color, drawn(DAMAGE), "damage to enemies")
    eq(rec.find_text("Healing").color, drawn(HEAL), "healing")
    eq(rec.find_text("Damage Taken").color, drawn(PARTY), "damage to the party")
    local sum = summary_model()
    show({ mode = "summary", summary = sum, history_index = 1, history_count = 1 }, s)
    eq(rec.find_text(sum.damage.title).color, drawn(DAMAGE), "the summary's damage")
    eq(rec.find_text(sum.heal.title).color, drawn(HEAL), "its healing")
    eq(rec.find_text(i18n.t("enemies")).color, drawn(PARTY), "its enemies")
    eq(apart(DAMAGE, HEAL) > 150 and apart(DAMAGE, PARTY) > 100 and apart(HEAL, PARTY) > 100, true, "far apart")
    local bright = GAUGE.glow.bright
    for job = 1, 10 do                                                   -- as bright as the bar makes them
        local own, top, lit = C.vocation[job], 0, 0
        for shift = 0, 16, 8 do top = math.max(top, (own >> shift) & 0xFF) end
        for shift = 0, 16, 8 do lit = lit | ((((own >> shift) & 0xFF) * bright * 255 // top) // 1 | 0) << shift end
        -- the Trickster's purple is nearly the enemies': his bar never stands in their block
        if job ~= TRICKSTER then
            eq(apart(PARTY, lit) > 70, true, "no vocation's bar: " .. job .. ": " .. apart(PARTY, lit))
        end
    end
end)

test("a row is the crest, the name, the numbers and the game's bar in the row's colour", function()
    local s = fresh()
    show(LIVE, s)
    -- the rule under the header, wider than the rows; no flat rectangles at all
    local rule = rec.calls_of("rule")
    eq(#rule, 1, "one rule")
    local row = item_at(rec.find_text("Guts").y)
    eq(rule[1].x0 < row.x and rule[1].x1 > row.x + row.w, true, "past the rows on both sides")
    eq(rule[1].y > rec.find_text("Chimera").y and rule[1].y < rec.find_text("Damage Dealt").y, true, "there")
    eq(#rec.calls_of("add_rect_filled") + #rec.calls_of("add_rect_filled_multi_color"), 0, "no band, no mark")
    -- crests: the party's four in the damage block, those of the two who were hurt, the healer's
    local crests, jobs = rec.calls_of("crest"), {}
    for i, c in ipairs(crests) do jobs[i] = c.job end
    eq(table.concat(jobs, " "), table.concat({ WARRIOR, FIGHTER, MAGE, MAGE, WARRIOR, MAGE, MAGE }, " "),
        "the vocations' crests")
    eq(crests[1].y, row.y, "from the row's top"); near(crests[1].size, row.h, 1e-6, "as high as the row")
    -- bars: one a row, under the name, their dark base from the name's edge to the row's
    local gauges = rec.calls_of("gauge")
    eq(#gauges, 5 + 2 + 1, "a bar a row")
    local name = rec.find_text("Guts")
    for i, g in ipairs(gauges) do
        local it, base = item_at(g.y), g.h / GAUGE.HEIGHT * GAUGE.base.h
        near(g.x, name.x, 1e-6, "aligned, a crest or not: " .. i)
        near(g.x + g.w, it.x + it.w, 1e-6, "to the row's end")
        local middle = g.y + g.h / 2
        eq(middle - base / 2 >= it.y and middle + base / 2 <= it.y + it.h, true, "inside the row")
    end
    eq(gauges[1].share, 1, "the first by damage full"); eq(gauges[2].share, 0.84, "the next by its share")
    eq(gauges[1].color, C.vocation[WARRIOR], "in the vocation's colour")
    eq(gauges[4].color, Overlay.shade(C.vocation[MAGE], 2), "the second mage's shade")
    eq(gauges[5].color, C.ally, "an ally's")
    eq(gauges[6].color, C.enemy, "damage to the party: the enemies' purple")
    eq(rec.find_text("Guard").x, name.x, "a name without a crest keeps to the line")
    eq(text_call("Guts", 2).x, name.x, "who was hurt too")
    for _, c in ipairs(rec.calls) do
        if c.text then
            eq(c.x >= row.x - 1e-6 and right_of(c) <= row.x + row.w + 1e-6, true,
                "inside the rows' width: " .. c.text)
        end
    end
end)

test("each text is drawn once: no two that are alike stand in one place", function()
    local s = fresh()
    for _, state in ipairs({ LIVE, { mode = "summary", summary = summary_model(), history_index = 2,
        history_count = 3 }, { mode = "live", live = live_model(), details = details_model() } }) do
        show(state, s)
        local at = {}
        for _, c in ipairs(rec.calls) do
            for _, other in ipairs(c.text and at[c.text] or {}) do
                eq(math.abs(c.x - other.x) + math.abs(c.y - other.y) > c.px / 2, true, "twice: " .. c.text)
            end
            if c.text then
                at[c.text] = at[c.text] or {}
                table.insert(at[c.text], c)
            end
        end
    end
end)

-- The widths of the game's digits (em), so that a number is as wide as it is there.
local DIGITS = { ["0"] = 0.598, ["1"] = 0.504, ["2"] = 0.551, ["3"] = 0.520, ["4"] = 0.497, ["5"] = 0.581,
    ["6"] = 0.589, ["7"] = 0.600, ["8"] = 0.552, ["9"] = 0.573, [" "] = 0.25, ["/"] = 0.35 }

local function game_width(s, px, _)
    local w = 0
    for ch in s:gmatch(utf8.charpattern) do w = w + (DIGITS[ch] or 0.55) end
    return w * px
end

-- fn(settings, clock) with the game's widths and a clock of the test's: clock.t.
local function timed(fn)
    local s = fresh()
    rec.width = game_width
    Gfx.fake(rec)
    local clock, real = { t = 100 }, Gfx.clock
    Gfx.clock = function() return clock.t end
    local ok, err = pcall(fn, s, clock)
    Gfx.clock = real
    if not ok then error(err, 0) end
end

local function rows_model(...)
    local m = live_model()
    m.damage.rows = {}
    for i, r in ipairs({ ... }) do
        m.damage.rows[i] = { key = "ch" .. i, name = "Name " .. i, kind = "pawn", order = i, job = MAGE, shade = i,
            value = r[1], per_sec = r[2], share = r[3], fill = 1 / i }
    end
    m.taken, m.heal = nil, nil
    return m
end

-- The right edge of a number, by its cells.
local function edge(text)
    local c = rec.find_text(text)
    if c == nil then error("not drawn: " .. text, 2) end
    local signs, n = text:gsub("%d", "")
    return c.x + game_width(signs, c.px) + n * 0.6 * c.px
end

test("the total, the rate and the percent stand in three columns", function()
    timed(function(s)
        show({ mode = "live", live = rows_model({ "152 898", "1 166/s", "60%" },
            { "44 171", "139/s", "34%" }, { "7", "4/s", "6%" }, { "908", "3/s" }) }, s)
        local totals, rates, shares = edge("152 898"), edge("1 166/s"), edge("60%")
        for _, t in ipairs({ "44 171", "7", "908" }) do near(edge(t), totals, 1e-6, "a total: " .. t) end
        for _, t in ipairs({ "139/s", "4/s", "3/s" }) do near(edge(t), rates, 1e-6, "a rate: " .. t) end
        for _, t in ipairs({ "34%", "6%" }) do near(edge(t), shares, 1e-6, "a percent: " .. t) end
        local row = item_at(rec.find_text("Name 1").y)
        near(shares, row.x + row.w, 1e-6, "the last one to the row's end")
        local gap = rec.find_text("60%").x - rates
        eq(gap > game_width(" ", rec.find_text("152 898").px) * 1.5, true, "wider apart than the parts of one number")
        eq(rec.find_text("1 166/s").x - totals >= gap, true, "nor do the others come nearer")
        for _, t in ipairs(rec.texts()) do eq(t:find("·", 1, true), nil, "no dot: " .. t) end
    end)
end)

test("widths learned late, as at a session's first crit, move no column and renew no rate", function()
    timed(function(s, clock)
        local function play(...)
            show({ mode = "live", fight = 1, live = rows_model(...) }, s)
        end
        play({ "52 898", "112 454/s", "40%" })
        clock.t = clock.t + 1
        play({ "52 898", "410/s", "40%" })
        local x = rec.find_text("52 898").x
        local width = game_width
        for i = 1, 3 do
            Gfx.fake(rec) -- the epoch grows
            clock.t = clock.t + 0.016
            play({ "52 898", "41" .. i .. "/s", "40%" })
            eq(rec.find_text("52 898").x, x, "the total where it was, " .. i)
            eq(rec.find_text("410/s") ~= nil, true, "the rate shown until its half second is over")
        end
        -- wider texts widen a column at once all the same
        rec.width = function(...) return 1.5 * width(...) end
        Gfx.fake(rec)
        play({ "52 898", "112 454/s", "40%" })
        clock.t = clock.t + 1
        play({ "52 898", "112 454/s", "40%" })
        eq(rec.find_text("52 898").x < x, true, "another face, wider: more room")
        Overlay.reset()
        rec.width = width
        play({ "52 898", "410/s", "40%" })
        eq(rec.find_text("52 898").x > x, true, "a reset forgets them")
    end)
end)

test("15 px at 100 % between two columns: the names get the rest", function()
    timed(function(s)
        for _, size in ipairs({ 1, 2 }) do
            s:set("meter_size", size)
            show({ mode = "live", fight = size, live = rows_model({ "52 898", "1 166/s", "40%" }) }, s)
            near(rec.find_text("40%").x - edge("1 166/s"), 15 * size, 1e-6, "the percent after the rate")
        end
    end)
end)

test("a block's title has its total and its rate in the columns of its rows", function()
    timed(function(s)
        -- the title's are the widest
        local m = live_model()
        m.taken.rows[1].value, m.taken.rows[2].value = "3 817", "27"
        show({ mode = "live", live = m }, s)
        near(edge("130 642"), edge("52 898"), 1e-6, "the total over the totals")
        near(edge("410/s"), edge("166/s"), 1e-6, "the rate over the rates")
        near(edge("8 243"), edge("7 012"), 1e-6, "the healing")
        near(edge("26/s"), edge("22/s"), 1e-6, "its rate")
        near(edge("6 844"), edge("27"), 1e-6, "the damage to the party")
        near(edge("21/s"), edge("12/s"), 1e-6, "its rate")
        eq(rec.find_text("130 642").px > rec.find_text("52 898").px, true, "as large as the title")
        -- a row's are the widest
        m = rows_model({ "1 152 898", "11 166/s", "60%" })
        m.damage.total, m.damage.per_sec = "9", "9/s"
        show({ mode = "live", fight = 2, live = m }, s)
        near(edge("9"), edge("1 152 898"), 1e-6, "the total")
        near(edge("9/s"), edge("11 166/s"), 1e-6, "the rate")
        -- a title alone keeps to the window's edge
        m.damage.rows = {}
        show({ mode = "live", fight = 3, live = m }, s)
        local line = item_at(rec.find_text("9/s").y)
        near(edge("9/s"), line.x + line.w, 1e-6, "no rows")
        -- and the summary's
        local sum = summary_model()
        show({ mode = "summary", summary = sum, history_index = 1, history_count = 1 }, s)
        near(edge(sum.damage.total), edge(sum.damage.rows[1].value), 1e-6, "the summary's total")
    end)
end)

test("the blocks of the live window have one set of columns, whatever each has numbers for and how long they are",
    function()
    timed(function(s)
        -- a healing block without rows, so without a percent, under the damage
        local m = rows_model({ "3 163", "121/s", "96%" }, { "132", "5/s", "4%" })
        m.damage.total, m.damage.per_sec = "3 295", "126/s"
        m.heal = { title = "Healing", total = "0", per_sec = "0/s", rows = {} }
        show({ mode = "live", live = m }, s)
        near(edge("0"), edge("3 295"), 1e-6, "its total under the total")
        near(edge("0/s"), edge("126/s"), 1e-6, "its rate under the rate")
        local row = item_at(rec.find_text("Name 1").y)
        near(edge("96%"), row.x + row.w, 1e-6, "the percent to the row's end")
        local y = rec.find_text("0/s").y
        for _, c in ipairs(rec.calls_of("number")) do
            eq(c.y ~= y or c.x <= rec.find_text("0/s").x, true, "its place in the healing is empty: " .. c.text)
        end
        -- totals and rates of other lengths in each block, the longest in another one for each column
        m = live_model()
        m.damage.total, m.damage.per_sec = "130 642", "410/s"
        m.taken.total, m.taken.per_sec, m.taken.rows[2].share = "6 844", "21/s", "100%"
        m.heal.total, m.heal.per_sec, m.heal.rows[1].per_sec = "8 243", "112 026/s", "2/s"
        show({ mode = "live", fight = 2, live = m }, s)
        for _, t in ipairs({ "52 898", "908", "6 844", "3 817", "8 243", "7 012" }) do
            near(edge(t), edge("130 642"), 1e-6, "a total: " .. t)
        end
        for _, t in ipairs({ "166/s", "3/s", "21/s", "12/s", "112 026/s", "2/s" }) do
            near(edge(t), edge("410/s"), 1e-6, "a rate: " .. t)
        end
        for _, t in ipairs({ "7%", "56%", "100%", "85%" }) do near(edge(t), edge("40%"), 1e-6, "a percent: " .. t) end
        near(rec.find_text("112 026/s").x - edge("130 642"), 15, 1e-6, "as near as the widest lets them")
        near(rec.find_text("100%").x - edge("410/s"), 15, 1e-6, "the percent too")
        -- a block that is switched off has no part in them
        s.values.live_heal = false
        show({ mode = "live", fight = 3, live = m }, s)
        eq(rec.find_text("112 026/s"), nil, "off")
        near(edge("410/s") - edge("130 642") - 15, game_width("/s", rec.find_text("410/s").px)
            + game_width(" ", rec.find_text("410/s").px) + 4 * 0.6 * rec.find_text("410/s").px, 1, "four digits' room")
    end)
end)

test("a block that comes or goes for a moment moves no column of the others, but a wider number widens it at once",
    function()
    timed(function(s, clock)
        local function play(heal)
            clock.t = clock.t + 1
            local m = rows_model({ "52 898", "166/s", "40%" }, { "908", "3/s" })
            m.heal = heal
            show({ mode = "live", fight = 1, live = m }, s)
            return rec.find_text("52 898").x, rec.find_text("166/s").x
        end
        local function healing(total, share)
            return { title = "Healing", total = total, per_sec = "1/s",
                rows = share and { { key = "h", name = "Healer", kind = "pawn", job = MAGE, value = total,
                    per_sec = "1/s", share = share, fill = 1 } } or {} }
        end
        local x, rx = play()
        for i, heal in ipairs({ healing("0"), false, healing("55"), healing("55", "99%"), false, healing("0") }) do
            local x1, rx1 = play(heal or nil)
            eq(x1, x, "the total, " .. i); eq(rx1, rx, "the rate, " .. i)
        end
        local x2, rx2 = play(healing("55", "100%"))
        eq(x2 < x and rx2 < rx, true, "a longer percent: room for it at once, in the damage too")
        near(x - x2, rx - rx2, 1e-6, "all of them by as much")
        for i = 1, 9 do eq(play(), x2, "gone, the room stays: second " .. i) end
        eq(play(), x, "for ten seconds, then it is as it was, in one step")
        for i = 1, 12 do eq(play(healing("0")), x, "nor again: second " .. i) end
    end)
end)

test("the summary's tables have one set of columns: the damage, the allies, the healing, the armor", function()
    timed(function(s)
        local function summary(change)
            local m = summary_model()
            m.damage.total, m.heal.total = "103 428", "8 243"
            m.armor[2] = { label = "Enemies", value = "≈ 7", share = "5%" }
            if change then change(m) end
            show({ mode = "summary", summary = m, history_index = 1, history_count = 1 }, s)
        end
        local function in_columns(what, totals, shares)
            for _, t in ipairs(totals) do near(edge(t), edge(totals[1]), 1e-6, what .. ", a total: " .. t) end
            for _, t in ipairs(shares) do near(edge(t), edge(shares[1]), 1e-6, what .. ", a percent: " .. t) end
            local widest = math.huge
            for _, t in ipairs(shares) do widest = math.min(widest, rec.find_text(t).x) end
            near(widest - edge(totals[1]), 15, 1e-6, what .. ": as near as the widest percent lets them")
        end
        summary()
        in_columns("all", { "103 428", "44 463", "908", "8 243", "7 012", "≈ 68 640", "≈ 7" },
            { "43%", "21%", "85%", "88%", "5%" })
        summary(function(m) m.heal.rows[1].share, m.heal.total = "100%", "1 256 073" end)
        in_columns("the healing's the longest", { "103 428", "44 463", "908", "1 256 073", "7 012", "≈ 68 640" },
            { "43%", "100%", "88%", "5%" })
        summary(function(m) m.damage = nil end)
        in_columns("no damage", { "908", "8 243", "7 012", "≈ 68 640" }, { "85%", "88%" })
        summary(function(m) m.damage, m.heal = nil, nil end)
        in_columns("the allies and the armor", { "908", "≈ 68 640", "≈ 7" }, { "88%", "5%" })
        summary(function(m) m.allies, m.heal, m.armor = nil, nil, nil end)
        in_columns("the damage alone", { "103 428", "44 463" }, { "43%", "21%" })
    end)
end)

test("each number is measured as it is drawn: in its style, at its size", function()
    -- a face whose glyphs are a little wider over the scene, and the more so the smaller they are
    local function width(s, px, style) return utf8.len(s) * (0.5 * px + (style == "menu" and 0.1 or 0.7)) end
    local function right(text)
        local c = rec.find_text(text)
        return c.x + width(text, c.px, c.style)
    end
    local s = fresh()
    rec.width = width
    Gfx.fake(rec)
    local m = live_model()
    show({ mode = "live", live = m }, s)
    local row = item_at(rec.find_text("Guts").y)
    for _, t in ipairs({ "40%", "34%", "7%", "85%", "56%", "44%" }) do
        near(right(t), row.x + row.w, 1e-6, "to the edge: " .. t)
    end
    for _, t in ipairs({ "44 176", "908", "130 642" }) do
        near(right(t), right("52 898"), 1e-6, "one column: " .. t)
    end
    show({ mode = "live", live = m, details = details_model() }, s)
    near(right("43 798"), right(i18n.t("details_total")), 1e-6, "the details")
end)

test("numbers that change do not move the ones beside them, nor themselves", function()
    timed(function(s, clock)
        local function play(...)
            clock.t = clock.t + 1
            show({ mode = "live", fight = 1, live = rows_model(...) }, s)
        end
        play({ "52 898", "166/s", "40%" }, { "44 176", "139/s", "34%" })
        local total, rate = rec.find_text("52 898"), rec.find_text("166/s")
        local x, rx = total.x, rate.x
        play({ "52 911", "171/s", "41%" }, { "44 176", "139/s", "33%" })
        eq(rec.find_text("52 911").x, x, "the total: other digits, the same place")
        eq(rec.find_text("171/s").x, rx, "the rate too")
        play({ "53 000", "99/s", "41%" }, { "44 176", "99/s", "33%" })
        eq(rec.find_text("53 000").x, x, "a rate with a digit less moves nothing: the column stays as wide")
        near(edge("99/s"), rx + game_width("/s", rate.px) + 3 * 0.6 * rate.px, 1e-6, "it only starts later")
        play({ "53 000", "1 171/s", "41%" }, { "44 176", "139/s", "33%" })
        eq(rec.find_text("53 000").x, x, "nor one of four digits: there is room for it from the start")
        play({ "53 000", "11 171/s", "41%" }, { "44 176", "139/s", "33%" })
        eq(rec.find_text("53 000").x < x, true, "one that no longer fits widens it")
        local wide = rec.find_text("53 000").x
        play({ "53 000", "99/s", "41%" }, { "44 176", "99/s", "33%" })
        eq(rec.find_text("53 000").x, wide, "and it stays as wide")
        -- a look at a character's details is no new fight
        show({ mode = "live", fight = 1, live = rows_model({ "53 000", "99/s", "41%" }),
            details = details_model() }, s)
        play({ "53 000", "99/s", "41%" }, { "44 176", "99/s", "33%" })
        eq(rec.find_text("53 000").x, wide, "nor are the details")
        clock.t = clock.t + 1
        show({ mode = "live", fight = 2, live = rows_model({ "53 000", "99/s", "41%" }) }, s)
        eq(rec.find_text("53 000").x, x, "another fight starts with its own widths")
        -- the title's two and the header's
        for _, t in ipairs({ { "130 642", "410/s", "31 200 / 80 000", "5:18" }, { "130 711", "444/s", "31 177 / 80 000",
                "5:19" } }) do
            local m = rows_model({ "1", "1/s", "1%" })
            m.damage.total, m.damage.per_sec, m.header.hp_text, m.header.time = t[1], t[2], t[3], t[4]
            clock.t = clock.t + 1
            show({ mode = "live", fight = 2, live = m }, s)
            local xs = {}
            for i, text in ipairs(t) do xs[i] = rec.find_text(text).x end
            t.xs = xs
            if t[4] == "5:19" then x = xs else rx = xs end
        end
        for i = 1, 4 do eq(x[i], rx[i], "the block's total and rate, the HP and the time: " .. i) end
    end)
end)

test("a column whose numbers have been narrower for ten seconds shrinks, in one step", function()
    timed(function(s, clock)
        local function play(...)
            clock.t = clock.t + 1
            show({ mode = "live", fight = 1, live = rows_model(...) }, s)
            return rec.find_text((...)[1]).x
        end
        local first = play({ "14 513", "14 503/s", "100%" })     -- an opening blow
        for i = 1, 5 do eq(play({ "14 600", (10 - i) .. " 100/s", "52%" }), first, "second " .. i) end
        for i = 1, 4 do eq(play({ "14 600", 900 - i .. "/s", "51%" }), first, "second " .. 5 + i) end
        local after = play({ "14 600", "801/s", "50%" })
        eq(after > first, true, "narrower since ten seconds: the names have more room")
        for i = 1, 15 do eq(play({ "14 600", 700 - i .. "/s", "9%" }) >= after, true, "nor back") end
        -- numbers that are as wide now and then keep it
        local x = play({ "14 600", "11 000/s", "9%" })
        for i = 1, 40 do eq(play({ "14 600", i % 7 == 0 and "12 000/s" or "99/s", "9%" }), x, "in between: " .. i) end
        -- a clock that goes back (another game session's) shrinks nothing at once
        clock.t = 1
        eq(play({ "14 600", "99/s", "9%" }), x, "the clock back")
    end)
end)

test("a rate has room for four digits from the first one on, a block without rates none", function()
    timed(function(s, clock)
        local m = rows_model({ "10", "1/s", "40%" })
        m.damage.total, m.damage.per_sec = "10", "1/s"
        show({ mode = "live", fight = 1, live = m }, s)
        local title = rec.calls_of("number")
        local x = {}
        for i, c in ipairs(title) do x[i] = c.x end
        m = rows_model({ "10", "9 999/s", "40%" })
        m.damage.total, m.damage.per_sec = "10", "9 999/s"
        clock.t = clock.t + 1
        show({ mode = "live", fight = 1, live = m }, s)
        for i, c in ipairs(rec.calls_of("number")) do
            if not c.text:find("/s", 1, true) then eq(c.x, x[i], "nothing moved: " .. c.text) end
        end
        show({ mode = "summary", summary = summary_model() }, s)
        near(rec.find_text("43%").x - edge("44 463"), 15, 1e-6, "no room kept where there are no rates")
    end)
end)

test("settings without the bars' size (kept by an older load) draw them as large as ever", function()
    local s = fresh()
    show(LIVE, s)
    local h = rec.calls_of("gauge")[1].h
    s.values.bar_size = nil
    show(LIVE, s)
    eq(rec.calls_of("gauge")[1].h, h, "as at 100 %")
end)

test("the total and the bar at once, the rate and the percent at most twice a second", function()
    timed(function(s, clock)
        local function play(total, rate, share, fill)
            local m = rows_model({ total, rate, share })
            m.damage.rows[1].fill, m.damage.per_sec, m.damage.total = fill, rate:gsub("/", "0/"), "9 " .. total
            show({ mode = "live", fight = 1, live = m }, s)
            eq(rec.find_text(total) ~= nil and rec.find_text("9 " .. total) ~= nil, true,
                "the totals at once: " .. total)
            eq(rec.calls_of("gauge")[1].share, fill, "the bar at once")
        end
        local function shows(rate, share, what)
            eq(rec.find_text(rate .. "/s") ~= nil and rec.find_text(share) ~= nil, true, what)
            eq(rec.find_text(rate .. "0/s") ~= nil, true, what .. ": the block's rate with them")
        end
        play("100", "10/s", "50%", 0.5)
        shows("10", "50%", "the first ones at once")
        local changes, last = 0, "10"
        for i = 1, 100 do                             -- 5 s, a new model at every frame of 20 a second
            clock.t = clock.t + 0.05
            play(tostring(100 + i), (10 + i) .. "/s", (i % 90 + 1) .. "%", i / 100)
            if not rec.find_text(last .. "/s") then
                changes, last = changes + 1, tostring(10 + i)
                shows(last, (i % 90 + 1) .. "%", "both anew together")
            end
        end
        eq(changes >= 9 and changes <= 10, true, "in five seconds: " .. changes)
        -- a row that comes new has its own at once, and a summary is never late
        local m = rows_model({ "1", "11/s", "1%" }, { "2", "22/s", "2%" })
        show({ mode = "live", fight = 1, live = m }, s)
        eq(rec.find_text("22/s") ~= nil, true, "a new row's")
        for i = 1, 3 do
            local sum = summary_model()
            sum.damage.rows[1].share = (40 + i) .. "%"
            show({ mode = "summary", summary = sum, history_index = 1, history_count = 1 }, s)
            eq(rec.find_text((40 + i) .. "%") ~= nil, true, "the summary's")
        end
    end)
end)

test("a full meter and ten enemies' numbers stay far under the elements that the game's screen may have",
    function()
    local s = fresh()
    local canvas = require("DD2DamageMeter/native/canvas").new({ px = Gfx.px, epoch = function() return 0 end,
        stretch = function() return 1 end, width = function(text) return game_width(text, 1) end })
    local host = { generation = 1, made = 0 }
    function host:room() return 1500 - self.made end
    function host:has() return true end
    function host:set() end
    function host:add()
        self.made = self.made + 1
        return {}
    end
    Gfx.fake({ window = canvas.window, back = canvas.back, width = game_width })
    local rows = {}
    for i = 1, 6 do rows[i] = { "152 898", "1 166/s", "40%" } end
    local bars = {}
    for i = 1, 10 do bars[i] = { x = 960, y = 50 * i, hp = 12340, full = 18000 } end
    local EnemyBars = require("DD2DamageMeter/ui/enemy_bars")
    local function play(with_bars)
        canvas:begin(1440)
        local _, err = draw({ mode = "live", live = rows_model(table.unpack(rows)) }, s)
        eq(err, nil, "the meter")
        if with_bars then eq(EnemyBars.draw(bars, s), nil, "the enemies'") end
        canvas:publish()
        for _ = 1, 10 do canvas:apply(host) end       -- sixty new ones a tick at most
        return host.made
    end
    local meter = play(false)
    local all = play(true)
    eq(meter > 6 * 5 and meter <= 120, true, "the meter: " .. meter)
    eq(all <= 140, true, "with the enemies: " .. all)
end)

-- fn(alpha) with the texts over the scene `opacity` opaque; alpha: a whole colour's then, of 255.
local function at_opacity(opacity, fn)
    local usual = SceneText.OPACITY
    SceneText.OPACITY = opacity
    local ok, err = pcall(fn, math.floor(255 * opacity + 0.5))
    SceneText.OPACITY = usual
    if not ok then error(err, 0) end
end

test("every text of the meter and the enemies' diamonds are 60 % opaque, as the game's control hints; the bars, the "
    .. "crests, the lines and the backdrop are not touched", function()
    local label, hud = C.enemy_label, T.str(SceneText.HUD)
    local s = fresh()
    s.values.halo, s.values.opacity = true, 0.78
    ui.drawing_ui = true                                                 -- the header's buttons too
    local counted = {}
    for _, state in ipairs({ { mode = "live", live = live_model() }, { mode = "live", details = details_model() },
        { mode = "summary", summary = summary_model(), history_index = 1, history_count = 3 } }) do
        state.notice = "Game update?"
        show(state, s)
        for _, c in ipairs(rec.calls) do
            local what = c.fn .. " " .. (c.text or "")
            counted[c.fn] = (counted[c.fn] or 0) + 1
            if c.text or c.fn:find("^add_quad") then
                eq(c.color >> 24, 0x99, what); eq(c.alpha, nil, what .. ": by its colour alone")
            elseif c.fn == "back" then
                eq(c.alpha, 0.78, "as dark as the setting says")
            else
                eq((c.color or 0xFF000000) >> 24, 0xFF, what); eq(c.alpha, nil, what .. ": whole")
            end
        end
    end
    for _, fn in ipairs({ "text", "number", "add_quad", "add_quad_filled", "gauge", "crest", "rule", "line",
        "back" }) do
        eq((counted[fn] or 0) > 0, true, "looked at: " .. fn)
    end
    eq(C.enemy_label, label, "the journal's colour is as it was")
    eq(T.str(SceneText.HUD), hud, "and so are everybody's")
end)

test("another value of the constant holds from the next draw; what is fainter by itself is not made stronger",
    function()
    local s = fresh()
    for _, opacity in ipairs({ 1, 0.85, 0.65, 0.3, 0.6 }) do
        at_opacity(opacity, function(alpha)
            local function is(text, own)
                eq(rec.find_text(text).color >> 24, math.min(own, alpha), text .. " at " .. opacity)
            end
            show(LIVE, s)
            for _, t in ipairs({ "Guts", "52 898", "166/s", "40%", "130 642", "Chimera", "3 817", "12/s",
                "Damage Dealt", "Damage Taken", "Healing" }) do is(t, 0xFF) end
            is("5:18", 0xB3); is("31 200 / 80 000", 0x99)
            show({ mode = "summary", summary = summary_model(), history_index = 1, history_count = 1 }, s)
            for _, t in ipairs({ "Goblin ×3", "killed", "Allies", i18n.t("armor") }) do is(t, 0xFF) end
            is("80 000", 0xB3)
            eq(rec.calls_of("add_quad")[1].color >> 24, alpha, "a diamond as its name")
            eq(rec.calls_of("add_quad_filled")[1].color >> 24, alpha, "the other too")
            show({ mode = "live", details = details_model() }, s)
            is(i18n.t("details_total"), 0x99); is("43 798", 0xFF)
        end)
    end
end)

test("while the picture fades the texts are that much of their 60 %", function()
    local s = fresh()
    local canvas = require("DD2DamageMeter/native/canvas").new({ px = Gfx.px, epoch = function() return 0 end,
        stretch = function() return 1 end, width = function(text) return game_width(text, 1) end })
    local host, made = { generation = 1 }, {}
    function host:room() return 1500 - #made end
    function host:has() return true end
    function host:set(el, name, value) el.is[name] = value end
    function host:add(kind)
        made[#made + 1] = { kind = kind, is = {} }
        return made[#made]
    end
    Gfx.fake({ window = canvas.window, back = canvas.back, width = game_width })
    canvas:begin(1440)
    canvas:fade(0.5)
    local _, err = draw(LIVE, s)
    eq(err, nil, "the meter")
    canvas:fade(1)
    canvas:publish()
    for _ = 1, 10 do canvas:apply(host) end
    local texts_made = 0
    for _, el in ipairs(made) do
        if el.kind == "Text" then
            texts_made = texts_made + 1
            eq(el.is.Color >> 24, 0x4D, "half of 60 %: " .. el.is.Message)
        end
    end
    eq(texts_made > 20, true, "all of them: " .. texts_made)
end)

test("the bar of a third member of a vocation is the darker one, as his shade", function()
    local s = fresh()
    local model = live_model()
    model.damage.rows[4].shade = 3
    show({ mode = "live", live = model }, s)
    for i, g in ipairs(rec.calls_of("gauge")) do
        near(g.bright or 1, i == 4 and 0.7 or 1, 1e-9, "the bar of row " .. i)
    end
end)

test("the bar follows its own size, the meter's and the display's; the row and its crest follow it", function()
    local s = fresh()
    local function shown(meter, size)
        s.values.meter_size, s.values.bar_size = meter, size
        show(LIVE, s)
        local g = rec.calls_of("gauge")[1]
        return g.h / GAUGE.HEIGHT * GAUGE.base.h, item_at(g.y), g, rec.calls_of("crest")[1].size
    end
    local base, row, _, crest = shown(1, 1)
    near(base, 9.375, 1e-6, "9.375 px at 100 %"); near(row.h, 39.625, 1e-6, "in a row of 39.625")
    near((shown(1.2, 1)), 1.2 * base, 1e-6, "with the meter")
    local thick, it, g, larger = shown(1, 2)
    near(thick, 2 * base, 1e-6, "twice as thick at 200 %")
    eq(larger > crest, true, "a higher row, a larger crest")
    eq(g.y + g.h / 2 + thick / 2 <= it.y + it.h, true, "still inside it")
    near((shown(0.6, 0.5)), GAUGE.MIN_U * GAUGE.base.h, 1e-9, "never thinner than the bar can be")
    for _, d in ipairs({ { 3440, 1440, 12.5 }, { 3840, 2160, 18.75 }, { 2560, 1440, 12.5 } }) do
        ui.display = { x = d[1], y = d[2] }
        near((shown(1, 1)), d[3], 1e-6, "on " .. d[1] .. "x" .. d[2])
    end
    ui.display = { x = 1280, y = 720 }
    near((shown(1, 1)), 0.8 * 9.375, 1e-6, "on a smaller display with the meter")
end)

test("the buttons are the rows drawn; under the mouse the menus' selection light, as large as the button",
    function()
    local s = fresh()
    ui.drawing_ui = true
    show(LIVE, s)
    eq(#rec.calls_of("select"), 0, "nothing lit without the mouse")
    local buttons, crests = {}, rec.calls_of("crest")
    for _, b in ipairs(ui.calls_of("invisible_button")) do buttons[b.id] = b end
    for i, key in ipairs({ "ch000000_00", "ch111007_00", "ch100000_00", "ch111002_00" }) do
        local b = buttons["damage:" .. key]
        eq(crests[i].y, b.y, "the crest from the button's top")
        near(crests[i].size, b.h, 1e-6, "to its bottom")
    end
    for _, id in ipairs({ "damage:ch111007_00", "hide" }) do
        ui.hovered = { [id] = true }
        show(LIVE, s)
        local lit, b = rec.calls_of("select"), nil
        eq(#lit, 1, "one light: " .. id)
        for _, call in ipairs(ui.calls_of("invisible_button")) do if call.id == id then b = call end end
        near(lit[1].x0, b.x, 1e-6, "x0"); near(lit[1].x1, b.x + b.w, 1e-6, "x1")
        near(lit[1].y0, b.y, 1e-6, "y0"); near(lit[1].y1, b.y + b.h, 1e-6, "y1")
    end
    ui.hovered = {}
    ui.press("damage:ch111007_00")
    eq(show(LIVE, s).select_actor, "ch111007_00", "a click on a row")
    ui.press("hide")
    eq(show(LIVE, s).hide, true, "and on the ×")
end)

test("the summary: diamonds without an edge, hollow once killed; the armor lines", function()
    local s = fresh()
    show({ mode = "summary", summary = summary_model(), history_index = 2, history_count = 3 }, s)
    local full, hollow = rec.calls_of("add_quad_filled"), rec.calls_of("add_quad")
    eq(#full, 1, "the living one's"); eq(#hollow, 1, "the killed one's")
    local killed = rec.find_text("Chimera")
    eq(rec.find_text("80 000").color, DIMMER, "the HP dimmer")
    eq(rec.find_text("killed").color, WARM, "its end as light as the names")
    eq(hollow[1].points[2].x < killed.x, true, "before the name")
    near(hollow[1].points[2].y, middle_of(killed), 1, "level with it")
    eq(rec.find_text("5:18").color, WARM, "the time too")
    eq(rec.find_text("Fight 2 of 3").color, DIMMER, "which fight it is, quieter")
    eq(rec.find_text("Allies").color, 0x99B6D6EC, "the grey blocks' titles in the labels' beige")
    eq(rec.find_text("≈ 68 640").color, WARM, "the armor's number")
    eq(rec.find_text("88%").color, WARM, "and share")
    eq(rec.find_text("Party").color, DIMMER, "its label dimmer")
    for _, t in ipairs(rec.texts()) do
        local n = 0
        for _, other in ipairs(rec.texts()) do if other == t then n = n + 1 end end
        eq(n, 1, "drawn once: " .. t)
    end
end)

test("the enemies' names are as light as the party's; their titles, diamonds and bars have the enemies' colour",
    function()
    local s = fresh()
    local m = live_model()
    m.taken.rows[2].shade = 3 -- whose own bar would be darker
    show({ mode = "live", live = m }, s)
    local party = rec.find_text("Guts").color
    eq(party, WARM, "the party's ink")
    for _, name in ipairs({ "Guts", "Casca" }) do
        eq(text_call(name, 2).color, party, "who was hurt: " .. name)
        eq(bar_of(name, 2).color, C.enemy, "not his vocation's colour: " .. name)
        eq(bar_of(name, 2).bright, nil, "nor its shade: " .. name)
    end
    eq(rec.find_text("Damage Taken").color, drawn(C.enemy_label), "the block's title")
    show({ mode = "summary", summary = summary_model(), history_index = 2, history_count = 3 }, s)
    eq(rec.find_text("Chimera").color, party, "a killed one")
    eq(rec.find_text("Goblin ×3").color, party, "a living one")
    eq(rec.find_text(i18n.t("enemies")).color, drawn(C.enemy_label), "the list's title")
    eq(rec.calls_of("add_quad")[1].color, drawn(C.enemy_label), "the killed one's diamond")
    eq(rec.calls_of("add_quad_filled")[1].color, drawn(C.enemy_label), "the living one's")
end)

test("the details: the crest by the name, the headings over a bronze line, the columns aligned", function()
    local s = fresh()
    show({ mode = "live", live = live_model(), details = details_model() }, s)
    local crest, name = rec.calls_of("crest"), rec.find_text("Yves")
    eq(#crest, 1, "one crest"); eq(crest[1].job, MAGE, "the vocation's")
    eq(crest[1].x + crest[1].size <= name.x, true, "before the name")
    local head, cell = rec.find_text(i18n.t("details_total")), rec.find_text("43 798")
    near(right_of(head), right_of(cell), 1e-6, "right-aligned")
    eq(head.px < cell.px, true, "a smaller heading")
    eq(head.color, 0x99B6D6EC, "in the labels' faint beige"); eq(cell.color, WARM, "a number")
    eq(rec.find_text("Wild Fury").color, WARM, "a skill's name")
    local line = rec.calls_of("line")[1]
    eq(line.y > head.y and line.y < rec.find_text("Standard Attacks").y, true, "a line under the headings")
    eq(#rec.calls_of("add_rect_filled"), 0, "no bands")
    local other = details_model()
    other.kind, other.job = "ally", nil
    show({ mode = "live", live = live_model(), details = other }, s)
    eq(#rec.calls_of("crest"), 0, "no crest for an ally")
end)

test("a party member without a vocation has the unknown crest; empty blocks, 0 and huge values raise nothing",
    function()
    local s = fresh()
    local m = live_model()
    m.damage.rows[1].job = nil
    m.damage.rows[2].fill, m.damage.rows[3].fill, m.damage.rows[4].fill = nil, 0, 1e300
    m.damage.rows[4].name = string.rep("Очень длинное имя ", 40)
    m.damage.rows[4].value = "999 999 999 999 999"
    m.taken.rows, m.heal.rows = {}, {}
    m.header.hp_text, m.header.time = nil, nil
    show({ mode = "live", live = m, notice = "Game update?" }, s)
    eq(#rec.calls_of("crest"), 4, "a crest for each of the party who has a row")
    eq(rec.calls_of("crest")[1].job, nil, "unknown")
    local g = rec.calls_of("gauge")
    eq(g[1].color, C.unknown, "its grey bar"); eq(g[2].share, 0, "no fill")
    eq(g[4].share, 1, "at most full")
    eq(rec.find_text("Game update?").color, DIMMER, "the notice")
    show({ mode = "live", live = { header = { title = "" } } }, s)
    local empty = { title = "x", enemies = {}, damage = { title = "", rows = {} } }
    show({ mode = "summary", summary = empty }, s)
    show({ mode = "live", live = m, details = { name = "?", rows = {}, extra = {} } }, s)
    for _, size in ipairs({ 0.5, 2 }) do
        s.values.meter_size = size
        show(LIVE, s)
    end
    show({ mode = "hidden", live = m }, s)
    eq(#rec.calls, 0, "hidden: nothing")
end)

test("the widths measured are dropped when the epoch grows", function()
    local s = fresh()
    local state = { mode = "live", live = live_model(), details = details_model() }
    show(state, s)
    near(right_of(text_call("43 798")), right_of(text_call(i18n.t("details_total"))), 1e-6, "aligned")
    rec.width = function(text, px) return utf8.len(text) * px end
    Gfx.fake(rec) -- the epoch grows, as when a glyph was learned late
    show(state, s)
    local cell, head = text_call("43 798"), text_call(i18n.t("details_total"))
    near(cell.x + 6 * cell.px, head.x + utf8.len(head.text) * head.px, 1e-6, "the columns by the new widths")
end)

test("a row has the room that the bar takes by the skin's numbers", function()
    local s = fresh()
    for _, size in ipairs({ 0.5, 1, 3 }) do
        for _, meter in ipairs({ 0.5, 1, 1.8 }) do
            s.values.bar_size, s.values.meter_size = size, meter
            show(LIVE, s)
            local g, name = rec.calls_of("gauge")[1], rec.find_text("Guts")
            local row, u = item_at(g.y), g.h / GAUGE.HEIGHT
            eq(u >= GAUGE.MIN_U - 1e-9, true, "never thinner than the bar can be")
            -- the dark base as the canvas places it: about the middle of g.h
            local top = g.y + g.h / 2 - GAUGE.base.h * u / 2
            near(top, row.y + 25 * meter, 1e-6, "from under the name")
            near(top + GAUGE.base.h * u, row.y + row.h - 5.25 * meter, 1e-6, "to the row's lower edge")
            near(g.x, name.x, 1e-6, "from the name's left edge")
            near(g.x + g.w, row.x + row.w, 1e-6, "to the row's end")
        end
    end
    s.values.bar_size, s.values.meter_size = 0.5, 0.6
    show(LIVE, s)
    near(rec.calls_of("gauge")[1].h, GAUGE.MIN_U * GAUGE.HEIGHT, 1e-9, "the thinnest is the skin's thinnest")
end)

-- The summary's lines -----------------------------------------------------------------------------------

-- The longest of the game's own names of enemies.
local LONGEST = {
    en = { "Sovran Skeleton", "Norgan Giant", "Will-o'-Wisp", "Stout Undead" },
    ru = { "Норганский великан", "Кровавый минотавр", "Блуждающий огонь", "Ядовитая гарпия" },
}

-- A line of the summary as view.lua makes it: `n` enemies named `name` (nil: of any kind), `killed` of them, of `lo` to
-- `hi` full HP; left: the HP a living one has left.
local function foes(name, n, killed, lo, hi, left)
    local names = { enemy = function(_, base) return base end }
    return View.enemies_row({ n = n, killed = killed, lo = lo, hi = hi, left = left,
        first = name and { actor = { kind = "enemy", base_id = name } } or nil },
        { names = names, i18n = i18n })
end

-- A summary with the longest of everything a fight has.
local function full_summary(lang)
    local t, m, who = i18n.t, summary_model(), LONGEST[lang]
    m.title, m.time = t("fight_over"), "125:48"
    m.enemies = { foes(who[1], 1, 1, 240000, 240000), foes(who[2], 2, 1, 130000, 240000),
        foes(who[3], 23, 20, 8000, 8000), foes(who[4], 12, 0, 15000, 22400), foes(nil, 16, 15, 11000, 56000) }
    m.damage.title, m.heal.title, m.allies.title = t("setting_section_damage"), t("setting_section_heal"), t("allies")
    m.damage.total, m.damage.rows[1].value = "1 706 259", "1 256 073"
    m.allies.rows[2] = other_row("1 000", 0.1)
    m.armor = { { label = t("absorbed_enemies"), value = "≈ 1 580 037", share = "42%" },
        { label = t("absorbed_party"), value = "≈ 189 266", share = "95%" } }
    return m
end

-- fn(lines, lang, k) in both languages and at three sizes; k: what the sizes are drawn times.
-- lines(state[, menu]) draws a frame (menu: REFramework's menu is open) with letters about as wide as they are and
-- returns its texts, { text, x0, x1, row, color } (row: the line of the window it is in); `at(texts, s)` finds one.
local function in_each_language(fn)
    local function run(lang, k)
        local s = fresh()
        i18n.set(lang)
        s:set("meter_size", k)
        rec.width = Bounds.width
        Gfx.fake(rec)
        local function lines(state, menu)
            ui.drawing_ui = menu == true
            show(state, s)
            local list = {}
            for _, c in ipairs(rec.calls) do
                if c.text then
                    local w = c.fn == "number" and Gfx.number_width(c.text, c.px) or Bounds.width(c.text, c.px)
                    list[#list + 1] = { text = c.text, x0 = c.x, x1 = c.x + w, color = c.color, px = c.px,
                        foot = foot_of(c), row = item_at(middle_of(c)) }
                end
            end
            return list
        end
        local ok, err = pcall(fn, lines, lang, k)
        if not ok then error(string.format("%s x%s: %s", lang, k, err), 0) end
    end
    for _, lang in ipairs({ "en", "ru" }) do
        for _, k in ipairs({ 0.5, 1, 2 }) do run(lang, k) end
    end
    fresh()
end

local function at(list, text, or_text)
    for _, t in ipairs(list) do if t.text == text or t.text == or_text then return t end end
    error("not drawn: " .. text, 2)
end

-- Every text is inside of the window, none over another of its line.
local function none_over_another(list)
    for i, a in ipairs(list) do
        eq(a.x0 >= a.row.x - 0.01 and a.x1 <= a.row.x + a.row.w + 0.01, true, "in the window: " .. a.text)
        for j = i + 1, #list do
            local b = list[j]
            eq(a.row ~= b.row or a.x1 <= b.x0 + 0.01 or b.x1 <= a.x0 + 0.01, true, a.text .. " / " .. b.text)
        end
    end
end

-- The text that starts with `prefix` is drawn, cut and ended with its mark.
local function is_cut(list, prefix)
    for _, t in ipairs(list) do
        if t.text:sub(1, #prefix) == prefix then return eq(t.text:sub(-2), "..", "cut: " .. t.text) end
    end
    error("not drawn: " .. prefix, 2)
end

test("the texts of a line stand on one lower line, whatever their sizes, in every view", function()
    in_each_language(function(lines, lang)
        local live, two = { mode = "live", live = live_model(), history_index = 1, history_count = 0 }, 0
        local BUTTONS = { ["‹"] = true, ["›"] = true, ["×"] = true } -- a sign alone in its button
        for _, state in ipairs({ live, { mode = "live", live = live.live, details = details_model() },
            { mode = "summary", summary = full_summary(lang), history_index = 28, history_count = 32 } }) do
            for _, menu in ipairs({ false, true }) do
                local on = {}
                for _, t in ipairs(lines(state, menu)) do
                    if not BUTTONS[t.text] then
                        local first = on[t.row] or t
                        on[t.row] = first
                        near(t.foot, first.foot, 1e-6, first.text .. " / " .. t.text)
                        if math.abs(t.px - first.px) > 0.01 then two = two + 1 end
                    end
                end
            end
        end
        eq(two > 50, true, "of two sizes: " .. two)
    end)
end)

test("the summary at the usual width: nothing cut, nothing over another, no dots", function()
    in_each_language(function(lines, lang)
        for _, menu in ipairs({ false, true }) do
            local m = full_summary(lang)
            local list = lines({ mode = "summary", summary = m, history_index = 28, history_count = 32 }, menu)
            for _, a in ipairs(list) do
                eq(a.text:find("…", 1, true) or a.text:find("%.%.$"), nil, "whole: " .. a.text)
                eq(a.text:find("·", 1, true), nil, "each fact apart: " .. a.text)
            end
            none_over_another(list)
            -- what the lines say, whole
            for _, e in ipairs(m.enemies) do
                at(list, e.times and e.name .. " " .. e.times or e.name)
                at(list, e.hp); at(list, e.status)
            end
            at(list, i18n.t("jfight_of", 28, 32)); at(list, "125:48")
        end
    end)
end)

test("the summary's enemies: the numbers of their HP alone, whole beside the longest names", function()
    in_each_language(function(lines, lang)
        for _, name in ipairs(LONGEST[lang]) do
            for _, hp in ipairs({ { 3700, 900 }, { 75000, 21982 }, { 288000, 273575 }, { 1200000, 1100200 } }) do
                local m = summary_model()
                local one = foes(name, 1, 0, hp[1], hp[1], hp[2])
                m.enemies = { one, foes("Goblin", 3, 2, 3700, 3700) }
                local list = lines({ mode = "summary", summary = m, history_index = 1, history_count = 1 })
                none_over_another(list)
                at(list, name)
                at(list, i18n.num(hp[1])); at(list, i18n.t("jalive_left", i18n.num(hp[2])))
            end
        end
    end)
end)

test("the summary: an ally's long name is cut before its number, also one wider than all of the party's", function()
    in_each_language(function(lines, lang)
        for _, party in ipairs({ true, false }) do -- with the party's block, whose columns the allies share, and alone
            local m = full_summary(lang)
            m.damage.total, m.damage.rows = "908", { m.damage.rows[1] }
            m.damage.rows[1].value = "908"
            if not party then m.damage = nil end
            m.allies.rows[1].name, m.allies.rows[1].value = "Captain of the Vermund Palace Guard", "12 345 678"
            local list = lines({ mode = "summary", summary = m, history_index = 1, history_count = 1 })
            none_over_another(list)
            is_cut(list, "Captain"); at(list, "12 345 678")
        end
    end)
end)

test("the summary: a block's title that is too long is cut before its total", function()
    in_each_language(function(lines, lang)
        local m = full_summary(lang)
        m.damage.title = "Dealt by the Arisen and all of the pawns together"
        m.heal.title = "Healed by the Arisen and all of the pawns together"
        m.damage.total, m.heal.total = "12 345 678", "10 456 789"
        local list = lines({ mode = "summary", summary = m, history_index = 1, history_count = 1 })
        none_over_another(list)
        is_cut(list, "Dealt"); at(list, "12 345 678")
        is_cut(list, "Healed"); at(list, "10 456 789")
    end)
end)

test("the sections' names are whole beside totals of millions, with a column of rates and without", function()
    in_each_language(function(lines)
        for _, n in ipairs({ { "1 320 230", "4 126" }, { "12 345 678", "38 580" } }) do
            local live, summary = live_model(), summary_model()
            for _, id in ipairs({ "damage", "taken", "heal" }) do
                local name = i18n.t("setting_section_" .. id)
                live[id].title, live[id].total, live[id].per_sec = name, n[1], n[2] .. i18n.t("per_sec")
                if summary[id] then summary[id].title, summary[id].total = name, n[1] end
            end
            local list = lines({ mode = "live", live = live })
            none_over_another(list)
            for _, id in ipairs({ "damage", "taken", "heal" }) do at(list, live[id].title) end
            list = lines({ mode = "summary", summary = summary, history_index = 1, history_count = 1 })
            none_over_another(list)
            for _, id in ipairs({ "damage", "heal" }) do at(list, summary[id].title) end
        end
    end)
end)

test("the summary's lines stand in columns: the HP, what became of them, the numbers of the armor", function()
    in_each_language(function(lines, lang, k)
        local m = full_summary(lang)
        local list = lines({ mode = "summary", summary = m, history_index = 1, history_count = 1 })
        local function hp_of(e) return at(list, e.hp).x1 end
        local hp, status = hp_of(m.enemies[1]), at(list, m.enemies[1].status).x1
        for _, e in ipairs(m.enemies) do
            near(hp_of(e), hp, 1e-6, "the HP: " .. e.hp)
            near(at(list, e.status).x1, status, 1e-6, "at the right: " .. e.status)
            eq(at(list, e.status).x0 - hp >= 15 * k - 1e-6, true, "apart: " .. e.status)
        end
        near(at(list, m.armor[1].value).x1, at(list, m.armor[2].value).x1, 1e-6, "the armor's numbers")
        near(at(list, "42%").x1, at(list, "95%").x1, 1e-6, "their shares")
        near(at(list, "95%").x1, status, 1e-6, "which end where the enemies' lines do")
        -- the party's totals, the block's own over them, the allies' under them
        local totals = at(list, "1 256 073").x1
        for _, t in ipairs({ "1 706 259", "908", "1 000" }) do near(at(list, t).x1, totals, 1e-6, "a total: " .. t) end
    end)
end)

test("the summary's title: the time right after it, which fight it is at the right", function()
    in_each_language(function(lines, lang, k)
        local m = summary_model()
        m.title, m.time = i18n.t("victory"), "6:40"
        local list = lines({ mode = "summary", summary = m, history_index = 1, history_count = 28 })
        local title, time = at(list, lang == "ru" and "Победа" or "Victory"), at(list, "6:40")
        local which = at(list, lang == "ru" and "Бой 1 из 28" or "Fight 1 of 28")
        eq(time.x0 > title.x1 and time.x0 - title.x1 < 17.5 * k, true, "after the title")
        eq(which.x0 > time.x1, true, "then the fight"); eq(which.row, title.row, "in the same line")
        eq(which.x1 >= which.row.x + which.row.w - 15 * k, true, "at the right")
        eq(brightness(which.color) < brightness(time.color), true, "quieter than the time")
    end)
end)

test("no room for a name: it is cut, its count and the HP stay", function()
    in_each_language(function(lines, lang)
        local function pair_of(name)
            local m = summary_model()
            m.enemies = { foes(name, 23, 20, 15000, 224000), foes(LONGEST[lang][4], 1, 1, 80000, 80000) }
            return lines({ mode = "summary", summary = m, history_index = 1, history_count = 1 })
        end
        local upto = i18n.t("jupto", "224 000")
        -- letter by letter: whole, then cut
        local seen, was_cut = {}, false
        for n = 8, 40 do
            local name = ("Harpy of the Ancient Battlegrounds of Bakbattahl"):sub(1, n)
            local list = pair_of(name)
            none_over_another(list)
            local whole = pcall(at, list, name .. " ×23")
            eq(whole and was_cut, false, "in this order: " .. name)
            for _, t in ipairs({ upto, "80 000", i18n.t("killed"), i18n.t("jof", 20, 23) }) do at(list, t) end -- whole
            if not whole then
                local kept
                for _, t in ipairs(list) do if t.text:sub(1, 6) == name:sub(1, 6) then kept = t.text end end
                eq(kept:sub(-#" ×23"), " ×23", "the count stays: " .. kept)
            end
            seen[whole], was_cut = true, not whole
        end
        eq(seen[true] and seen[false], true, "both were seen")
    end)
end)

test("the details' lines under the skills: the number and its share in columns", function()
    in_each_language(function(lines)
        local d = details_model()
        d.extra = { { label = i18n.t("details_full_damage"), value = "55 000" },
            { label = i18n.t("details_enemies_saved"), value = "≈ 18 694", share = "50%" },
            { label = i18n.t("details_armor_saved"), value = "≈ 1 032", share = "8%" } }
        local list = lines({ mode = "live", live = live_model(), details = d })
        for _, t in ipairs({ "≈ 18 694", "≈ 1 032" }) do near(at(list, t).x1, at(list, "55 000").x1, 1e-6, t) end
        near(at(list, "8%").x1, at(list, "50%").x1, 1e-6, "the shares")
        for _, t in ipairs(list) do eq(t.text:find("·", 1, true), nil, "no dot: " .. t.text) end
    end)
end)

T.finish()
