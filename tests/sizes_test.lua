-- Which size of the settings each thing the mod draws goes by: its own and no other one, in all its px; and that
-- none has smaller letters at a larger size.
package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local ui = require("stubs/ui").install()
rawset(_G, "draw", { world_to_screen = function(p) return { x = p.x, y = p.y } end })
local i18n = require("DD2DamageMeter/i18n")
local BossSigns = require("DD2DamageMeter/ui/boss_signs")
local BuildupBars = require("DD2DamageMeter/ui/buildup_bars")
local DamageNumbers = require("DD2DamageMeter/damage_numbers")
local DamageNumbersUI = require("DD2DamageMeter/ui/damage_numbers")
local EnemyBars = require("DD2DamageMeter/ui/enemy_bars")
local EnemyPlate = require("DD2DamageMeter/ui/enemy_plate")
local ExampleFight = require("DD2DamageMeter/example_fight")
local Gfx = require("DD2DamageMeter/ui/gfx")
local HiddenStatsUI = require("DD2DamageMeter/ui/hidden_stats")
local MealTimeUI = require("DD2DamageMeter/ui/meal_time")
local Overlay = require("DD2DamageMeter/ui/overlay")
local PlayerNumbers = require("DD2DamageMeter/ui/player_numbers")
local Settings = require("DD2DamageMeter/settings")
local SettingsView = require("DD2DamageMeter/settings_view")
local Bounds = require("window_bounds")
local rec = require("stubs/native").install()
rec.width = Bounds.width

local BOSS = { x = 564, y = 109.5, width = 776, hp = 273575, full = 288000 }
local HUD = { hp = { x = 570, y = 1010, width = 780, height = 7 },
    sp = { x = 570, y = 1026.6, width = 780, height = 6 } }

local function meter(state) return function(s) return select(2, Overlay.draw(state, s)) end end

-- { what, its size (false: none), how it is drawn, whether another size goes on top }
local THINGS = {
    { "the meter", "meter_size",
        meter({ mode = "live", live = ExampleFight.model({}, nil, { i18n = i18n }), fight = 1 }), "bar_size" },
    { "the summary", "meter_size",
        meter({ mode = "summary", summary = ExampleFight.summary({}, nil, { i18n = i18n }) }), "bar_size" },
    { "the damage numbers", "damage_numbers_size", function(s)
        local list = DamageNumbers.new()
        for i, hit in ipairs(ExampleFight.hits()) do
            hit.point, hit.t = { x = 700 + 40 * i, y = 500 }, -hit.age
            list.items[i] = hit
        end
        return DamageNumbersUI.draw(list, s, 0)
    end },
    { "the health over heads", "enemy_hp_size", function(s)
        return EnemyBars.draw({ { x = 700, y = 420, hp = 12340, full = 18000 } }, s)
    end },
    { "the boss's health", "enemy_hp_size", function(s) return EnemyBars.draw_boss(BOSS, s) end },
    { "the player's numbers", "enemy_hp_size", function(s) return PlayerNumbers.draw(HUD, ExampleFight.VITALS, s) end },
    { "the number of the meal's timer", "enemy_hp_size", function(s)
        s.values.meal_time = "number"
        return MealTimeUI.draw({ left = 1080, gone = 0.3, picture = 1009 }, { x = 640, y = 996 }, HUD, nil, s)
    end },
    { "the row of signs", "enemy_plate_size", function(s)
        return BossSigns.draw({ place = { kind = "head", times = 1.5 }, weak = { "Light" }, resist = { "Thunder" } },
            BOSS, s)
    end },
    { "the enemy table", "enemy_plate_size", function(s)
        return EnemyPlate.draw(ExampleFight.plate(i18n), s, nil, 0)
    end },
    { "the buildup", "enemy_plate_size", function(s) return BuildupBars.draw(BOSS, ExampleFight.buildup(0), s, 0) end },
    { "the hidden stats", false, function(s)
        return HiddenStatsUI.draw({ rows = { { name = "Damage", value = "+50%" } } },
            { x = 1212, y = 423, width = 470 }, s)
    end },
}

local SIZES = {}
for _, row in ipairs(SettingsView.ROWS) do
    if row.key:find("_size$") then SIZES[#SIZES + 1] = row.key end
end

-- What is drawn, a line a call, and the px of its letters, with the sizes of `set` on a display dw x dh.
local function shown(thing, set, dw, dh)
    ui.reset()
    ui.display = { x = dw or 1920, y = dh or 1080 }
    Gfx.fake(rec)
    Overlay.reset(); EnemyPlate.reset()
    local s = Settings.load({ read = function() return set end, write = function() end })
    s.values.window_x, s.values.window_y = 40, 40
    rec.clear()
    eq(thing[3](s), nil, thing[1])
    local calls, letters = {}, {}
    for i, c in ipairs(rec.calls) do
        local parts = {}
        for key, v in pairs(c) do
            if type(v) == "number" or type(v) == "string" then parts[#parts + 1] = key .. "=" .. v end
        end
        table.sort(parts, function(a, b) return tostring(a) < tostring(b) end)
        calls[i] = table.concat(parts, " ")
        if c.text and c.px then letters[#letters + 1] = c.px end
    end
    eq(#letters > 0, true, thing[1] .. " has letters")
    return table.concat(calls, "\n"), letters
end

test("each thing goes by its own size, and by no other one's", function()
    eq(table.concat(SIZES, " "), "meter_size bar_size damage_numbers_size enemy_hp_size enemy_plate_size", "the sizes")
    for _, thing in ipairs(THINGS) do
        local as_new = shown(thing, {})
        for _, key in ipairs(SIZES) do
            for _, size in ipairs({ 0.8, 1.4 }) do
                eq(shown(thing, { [key] = size }) ~= as_new, key == thing[2] or key == thing[4],
                    thing[1] .. " by " .. key .. " " .. size)
            end
        end
    end
end)

test("a size is worth as much as the display's: 150 % at 1920 x 1080 is as 100 % at 2880 x 1620, in letters", function()
    for _, thing in ipairs(THINGS) do
        if thing[2] then
            local _, large = shown(thing, { [thing[2]] = 1.5 })
            local _, on_larger = shown(thing, { [thing[2]] = 1 }, 2880, 1620)
            eq(#large, #on_larger, thing[1])
            for i, px in ipairs(large) do near(px, on_larger[i], 1e-9, thing[1] .. " " .. i) end
        end
    end
end)

-- The bosses' names, short and long, as the game has them.
local NAMES = { ru = { "Огр", "Низший дракон", "Высший скелет-военачальник" },
    en = { "Ogre", "Lesser Dragon", "Skeleton Overlord" } }
local DISPLAYS = { { 1280, 720 }, { 1280, 800 }, { 1920, 800 }, { 1280, 1024 }, { 1920, 1080 }, { 2560, 1440 },
    { 3440, 1440 }, { 3840, 2160 } }

test("nothing has smaller letters at a larger size, whatever room it has: 50 to 200 %", function()
    local things = {}
    for _, thing in ipairs(THINGS) do
        if thing[2] then things[#things + 1] = thing end
    end
    for lang, names in pairs(NAMES) do
        for _, name in ipairs(names) do
            for _, bar in ipairs({ BOSS, false }) do
                things[#things + 1] = { "the enemy table, " .. name .. (bar and ", beside a boss's bar" or ""),
                    "enemy_plate_size", function(s)
                        i18n.set(lang)
                        local plate = ExampleFight.plate(i18n)
                        plate.boss.name = name
                        return EnemyPlate.draw(plate, s, bar or nil, 0)
                    end }
            end
        end
    end
    for _, thing in ipairs(things) do
        for _, d in ipairs(DISPLAYS) do
            local last, first = 0, nil
            for percent = 50, 200, 5 do
                local _, letters = shown(thing, { [thing[2]] = percent / 100 }, d[1], d[2])
                local px = math.max(table.unpack(letters))
                eq(px >= last, true, string.format("%s at %d %% on %dx%d: %.2f px after %.2f", thing[1], percent, d[1],
                    d[2], px, last))
                last, first = px, first or px
            end
            eq(last > first, true, thing[1] .. " grows")
        end
    end
    i18n.set("en")
end)

T.finish()
