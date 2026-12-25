package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

-- What the hidden stats draw and when they draw nothing (where and how: hidden_section_test.lua, camp_rows_test.lua).
local T = require("testlib")
local test, eq = T.test, T.eq
local ui = require("stubs/ui").install()
local HiddenStatsUI = require("DD2DamageMeter/ui/hidden_stats")
local rec = require("stubs/native").install()

-- The anchors as game/hidden_screens.lua gives them: a ring's and the guild's.
local ITEMS = { x = 1212, y = 423, width = 480, bottom = 974 }
local GUILD = { x = 967.4, y = 561, width = 523, up = true }

-- A Panel as HiddenStatsModel.panel gives it: of each argument a row, a line of words for a string, else { name,
-- value }.
local function panel(...)
    local rows = {}
    for i, r in ipairs({ ... }) do
        if type(r) == "string" then rows[i] = { text = r }
        else rows[i] = { name = r[1], value = r[2] } end
    end
    return { rows = rows }
end

local HEALTH, WEIGHT = { "Макс. здоровье", "+100" }, { "Предел веса", "+5 кг" }

local function draw(p, anchor)
    rec.clear()
    ui.clear_calls()
    local err = HiddenStatsUI.draw(p, anchor)
    if err then error("draw failed: " .. err, 2) end
end

test("the rows in the Panel's order, names, numbers and words, in the game's own block and under every window",
    function()
    ui.reset()
    for _, anchor in ipairs({ ITEMS, GUILD }) do
        draw(panel(HEALTH, "Барбатос", WEIGHT), anchor)
        eq(table.concat(rec.texts(), "|"), "Макс. здоровье|+100|Барбатос|Предел веса|+5 кг", "the rows")
        eq(#rec.calls_of("seam") > 0, true, "its lines")
        for _, c in ipairs(rec.calls) do
            eq(c.layer, "back", "under every window")
            eq(c.fn == "seam" or c.fn == "text", true, "lines and texts alone: " .. c.fn)
        end
        eq(#ui.calls, 0, "nothing of imgui's")
    end
end)

test("a nil panel or anchor, nothing to show or a display of no known size: nothing", function()
    ui.reset()
    local p = panel(HEALTH)
    for _, case in ipairs({
        { nil, ITEMS, "a nil panel" },
        { p, nil, "a nil anchor" },
        { panel(), ITEMS, "a panel without rows" },
        { {}, ITEMS, "a panel whose rows are missing" },
        { { rows = { 5, { name = "Сила" }, { value = "+30" }, { name = "Сила", value = 30 }, { text = " " },
            { name = " ", value = "+30" }, { name = "Сила", value = "" } } }, ITEMS, "rows that are none, or blank" },
        { "panel", ITEMS, "a panel that is not a table" },
        { p, "anchor", "an anchor that is not a table" },
        { p, { x = 1212, y = 423 }, "an anchor without a width" },
        { p, { x = 0 / 0, y = 423, width = 470 }, "an anchor with a NaN" },
        { p, { x = 1212, y = math.huge, width = 470 }, "an anchor off at infinity" },
        { p, { x = 1212, y = 423, width = 0 }, "an anchor 0 wide" },
    }) do
        draw(case[1], case[2])
        eq(#rec.calls + #ui.calls, 0, case[3])
    end
    -- the rows that are rows are drawn, the others skipped
    draw({ rows = { 5, { name = "Сила", value = "+30" }, { name = "Магия" } } }, ITEMS)
    eq(table.concat(rec.texts(), "|"), "Сила|+30", "the one good row")
    ui.display = nil
    draw(p, ITEMS)
    eq(#rec.calls, 0, "no size")
end)

test("neither raises: an error comes back, odd anchors draw", function()
    ui.reset()
    local camp = { { at = 1, value = "+15%", game = "Сила +++++" } }
    local text = rec.back.text
    rec.back.text = function() error("draw list broke") end
    local err, camp_err = HiddenStatsUI.draw(panel(HEALTH), ITEMS), HiddenStatsUI.draw_camp(camp, ITEMS)
    rec.back.text = text
    eq(type(err), "string", "the error comes back"); eq(type(camp_err), "string", "the camp's too")
    for _, anchor in ipairs({ { x = -1e9, y = 1e9, width = 5 }, { x = 1e9, y = -1e9, width = 1e9 } }) do
        draw(panel(HEALTH, string.rep("Губитель Вермунда, ", 8)), anchor)
        eq(#rec.calls_of("seam") > 0, true, "drawn all the same")
    end
end)

T.finish()
