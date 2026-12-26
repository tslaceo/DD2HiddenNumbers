package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local ui = require("stubs/ui").install()
local HUD = require("timer_fixture")
local i18n = require("DD2DamageMeter/i18n")
local Settings = require("DD2DamageMeter/settings")
local PlayerNumbers = require("DD2DamageMeter/ui/player_numbers")
local MealTimeUI = require("DD2DamageMeter/ui/meal_time")
local Gfx = require("DD2DamageMeter/ui/gfx")
local rec = require("stubs/native").install()
rec.width = HUD.width -- its texts as wide as in the game's font
Gfx.fake(rec)

local FHD = { 1920, 1080 }

local function meal(left, whole, picture)
    whole = whole or 1440
    return { left = left, gone = 1 - left / whole, picture = picture == nil and 38 or picture or nil }
end

-- One frame: o = { d = { w, h }, n = signs, bar = how long the HP bar is, values (settings), numbers (the player's are
-- drawn too), alpha, bars, no_signs, no_dials, no_rings, lang }. Gives the picture, the ring, the meal's text and the
-- HP numbers' text (each nil without one).
local function draw(m, o)
    o = o or {}
    ui.reset()
    rec.clear()
    rec.dials, rec.rings = not o.no_dials, o.no_rings and 0 or nil
    i18n.set(o.lang or "ru")
    local d = o.d or FHD
    ui.display = { x = d[1], y = d[2] }
    local saved = o.values or {}
    local s = Settings.load({ read = function() return saved end, write = function() end })
    local bars = o.bars or HUD.hud(d, o.bar or HUD.LONG)
    bars.alpha = o.alpha or bars.alpha
    local signs = o.no_signs and {} or HUD.signs(o.n or 5, d)
    if o.numbers then
        eq(PlayerNumbers.draw(bars, HUD.VITALS, s, signs[#signs]), nil, "the HP numbers")
    end
    local before = #rec.calls
    local err = MealTimeUI.draw(m, signs[1], bars, o.numbers and PlayerNumbers.px() or nil, s)
    if err then error("draw failed: " .. err, 2) end
    local dial, ring, text, extra = nil, nil, nil, 0
    for i, c in ipairs(rec.calls) do
        if i > before then
            if c.fn == "dial" and c.drawn then dial = c end
            if c.fn == "ring" and c.drawn then ring = c end
            if c.text then text, extra = c, extra + 1 end
        end
    end
    eq(extra <= 1, true, "one text at most")
    return dial, ring, text, before > 0 and rec.calls[1] or nil
end

local function show(value, extra)
    local v = { meal_time = value }
    for k, x in pairs(extra or {}) do v[k] = x end
    return v
end

test("the number: whole minutes, rounded up, and the seconds in the last one", function()
    for _, case in ipairs({ { 1440, "24м", "24m" }, { 1439.5, "24м", "24m" }, { 1080, "18м", "18m" },
        { 720, "12м", "12m" }, { 61, "2м", "2m" }, { 60.0, "1м", "1m" }, { 59.5, "1м", "1m" },
        { 59, "59", "59" }, { 42, "42", "42" }, { 41.2, "42", "42" }, { 0.2, "1", "1" }, { 1728, "29м", "29m" } }) do
        local _, _, text = draw(meal(case[1], 1728))
        eq(text.text, case[2], case[1] .. " s")
        _, _, text = draw(meal(case[1], 1728), { lang = "en" })
        eq(text.text, case[3], case[1] .. " s in English")
    end
end)

test("the grey part of the picture is the time gone, in whole degrees, and of the ring as much is faint", function()
    for _, case in ipairs({ { 1440, 0 }, { 1437, 0 }, { 1435.9, 1 }, { 1080, 90 }, { 720, 180 }, { 360, 270 },
        { 61, 344 }, { 60, 345 }, { 42, 349 }, { 0.5, 359 } }) do
        local dial, ring = draw(meal(case[1]))
        eq(dial.gone, case[2], case[1] .. " s left"); eq(ring.gone, case[2], case[1] .. " s left: the ring")
        eq(dial.item, 38, "the meat's picture"); eq(dial.layer, "back", "under every window")
        eq(ring.layer, "back", "the ring too"); eq(ring.dark, false, "the picture greys of itself")
    end
end)

test("the four choices: a picture with its ring, a number, both, nothing; the last minute has its seconds", function()
    local WANT = { picture = { true, nil, "42" }, number = { false, "18м", "42" }, both = { true, "18м", "42" },
        off = { false, nil, nil } }
    for choice, want in pairs(WANT) do
        local dial, ring, text = draw(meal(1080), { values = show(choice) })
        eq(dial ~= nil, want[1], choice .. ": the picture"); eq(ring ~= nil, want[1], choice .. ": the ring")
        eq(text and text.text, want[2], choice .. ": the number")
        dial, ring, text = draw(meal(42), { values = show(choice) })
        eq(dial ~= nil, want[1], choice .. ", 42 s: the picture")
        eq(ring ~= nil, want[1], choice .. ", 42 s: the ring")
        eq(text and text.text, want[3], choice .. ", 42 s")
    end
    local dial, ring, text = draw(meal(1080))
    eq(dial ~= nil and ring ~= nil and text.text == "18м", true, "both by default")
end)

test("where the game's picture cannot be had the number stands for it: no sheet, none for this meat", function()
    for what, o in pairs({ ["no sheet"] = { no_dials = true }, ["no picture of the meat"] = { none = true } }) do
        for _, choice in ipairs({ "picture", "number", "both" }) do
            o.values = show(choice)
            local dial, ring, text = draw(meal(1080, 1440, not o.none and 38), o)
            eq(dial, nil, what .. ", " .. choice .. ": no picture"); eq(ring, nil, what .. ": nor a ring about nothing")
            eq(text.text, "18м", what .. ", " .. choice)
        end
        o.values = show("off")
        local dial, _, text = draw(meal(1080), o)
        eq(dial == nil and text == nil, true, what .. ", off: nothing")
    end
    -- without the ring's sheet alone the picture is without a ring
    local dial, ring, text = draw(meal(1080), { no_rings = true, values = show("picture") })
    eq(dial ~= nil, true, "the picture"); eq(ring, nil, "no ring"); eq(text, nil, "it still tells the time")
end)

test("the first of the row of signs: a step left of the leftmost, on their line, its number over it, on every display",
    function()
    for _, d in ipairs(HUD.DISPLAYS) do
        local unit = d[2] / 1080
        for _, n in ipairs({ 1, 5, 12, 20 }) do
            local what = string.format("%dx%d, %d signs", d[1], d[2], n)
            local dial, ring, text = draw(meal(1080), { d = d, n = n, values = show("both"), numbers = true })
            near(dial.cx, d[1] / 2 - ((n - 1) / 2 * 24 + 24) * unit, 0.01, what .. ": its middle")
            near(dial.cy, 996 * unit, 0.01, what .. ": on their line")
            near(dial.size, 28 * unit, 1e-6, what .. ": size")
            eq(ring.cx, dial.cx, what .. ": the ring about it"); eq(ring.cy, dial.cy, what .. ": the ring's line")
            near(ring.size, 22 * unit, 1e-6, what .. ": the ring's size")
            eq(dial.cy + dial.size / 2 <= 1010 * unit + 1e-6, true, what .. ": its disc clear of the bar")
            eq(HUD.over(text, dial.cx, d), nil, what .. ": the number")
        end
    end
end)

test("a number alone is where it is over the picture, however long it is; the last minute moves nothing", function()
    for _, d in ipairs(HUD.DISPLAYS) do
        for _, left in ipairs({ 1080, 540, 42, 7 }) do
            local what = string.format("%dx%d, %d s", d[1], d[2], left)
            local dial, _, with = draw(meal(left), { d = d, values = show("both") })
            local _, _, alone = draw(meal(left), { d = d, values = show("number") })
            local _, _, instead = draw(meal(left), { d = d, values = show("picture"), no_dials = true })
            eq(HUD.over(alone, dial.cx, d), nil, what)
            for _, text in ipairs({ alone, instead }) do
                eq(text.x, with.x, what .. ": the same place"); eq(text.y, with.y, what .. ": and line")
                eq(text.px, with.px, what .. ": as large")
            end
        end
    end
    local dial = draw(meal(1080))
    local last = draw(meal(42))
    eq(last.cx, dial.cx, "the picture's place"); eq(last.cy, dial.cy, "its line")
end)

test("the number looks as the HP numbers do: their style, their colour, their fade; as large, as far as it has room",
    function()
    for _, left in ipairs({ 1080, 42 }) do
        local _, _, text, hp = draw(meal(left), { values = show("number", { enemy_hp_size = 0.6 }), numbers = true,
            alpha = 0.5 })
        near(text.px, hp.px, 1e-9, "the size"); eq(text.style or "scene", hp.style, "style")
        eq(text.color, 0x99F3FBFF, "60 % opaque"); eq(text.color, hp.color, "colour")
        eq(text.alpha, 0.5, "faded with the HUD"); eq(hp.alpha, text.alpha, "alike")
    end
    local dial, ring = draw(meal(1080), { alpha = 0.5 })
    eq(dial.alpha, 0.5, "the picture too"); eq(ring.alpha, 0.5, "and the ring")
    -- 14.1 px of the game's font at 100 % in Russian, 13.2 in English, whose letter is wider, however large the HP
    -- numbers are; the minutes as large as the seconds, only narrower
    for lang, px in pairs({ ru = 14.1, en = 13.2 }) do
        for _, size in ipairs({ 1, 1.5, 3 }) do
            local o = { lang = lang, values = show("number", { enemy_hp_size = size }), numbers = true }
            local what = lang .. ", " .. size
            local _, _, seconds = draw(meal(42), o)
            near(seconds.px * 1.2, px, 0.05, what .. ": the seconds")
            eq(seconds.fn, "number", "each digit in its place")
            local _, _, minutes = draw(meal(1080), o)
            near(minutes.px, seconds.px, 1e-9, what .. ": the minutes")
            near(minutes.narrow, 0.9, 0.1 + 1e-9, what .. ": no narrower than the game has it")
        end
    end
    local _, _, one = draw(meal(7))
    local _, _, two = draw(meal(42))
    eq(one.px, two.px, "the last nine seconds are no larger")
end)

test("beside a long row of signs, where the HP numbers get smaller, the number does too", function()
    local _, _, text, hp = draw(meal(42), { n = 18, bar = 480, values = show("number"), numbers = true })
    near(hp.px, 10, 1e-9, "no room at all: still to be read"); eq(text.px, hp.px, "both")
end)

test("never over the bar or the HP numbers: up to 20 signs, a long bar and a short, every display and size", function()
    local n = 0
    for _, d in ipairs(HUD.DISPLAYS) do
        for _, row in ipairs({ { 1, HUD.LONG }, { 5, HUD.LONG }, { 20, HUD.LONG }, { 1, HUD.SHORT }, { 5, HUD.SHORT },
            { 12, HUD.SHORT } }) do
            for _, left in ipairs({ 1080, 42 }) do
                for _, size in ipairs({ 0.5, 1, 1.5, 2, 3 }) do
                    local dial, ring, text, hp = draw(meal(left), { d = d, n = row[1], bar = row[2], numbers = true,
                        values = show("both", { enemy_hp_size = size }) })
                    local where = string.format("%dx%d, %d signs, a bar of %d, %d s, size %g", d[1], d[2], row[1],
                        row[2], left, size)
                    eq(HUD.over(text, dial.cx, d), nil, where)
                    eq(ring.cy + ring.size / 2 < 1010 * d[2] / 1080, true, where .. ": clear of the bar")
                    eq(math.max(ring.cx + ring.size / 2, (select(3, HUD.digits(text)))) < hp.x, true,
                        where .. ": clear of the HP numbers")
                    n = n + 1
                end
            end
        end
    end
    eq(n, 8 * 6 * 2 * 5, "all of them")
end)

test("nothing without a meal, without the signs' place, or at an alpha of 0; and no error whatever is given", function()
    local function nothing(what, m, o)
        local dial, ring, text = draw(m, o)
        eq(dial == nil and ring == nil and text == nil, true, what)
    end
    nothing("no meal", nil)
    nothing("no signs", meal(1080), { no_signs = true })
    nothing("an alpha of 0", meal(1080), { alpha = 0 })
    -- an HP bar that could not be read leaves only the line of the signs
    local dial = draw(meal(1080), { bars = { alpha = 1 } })
    near(dial.cy, 996, 1e-9, "no HP bar: on the line")
    local s = Settings.load({ read = function() return {} end, write = function() end })
    eq(MealTimeUI.draw(meal(1080), { x = 960, y = 996 }, nil, nil, s), nil, "no HUD: nothing")
    eq(type(MealTimeUI.draw({ gone = 0.5, picture = 38 }, { x = 960, y = 996 }, { alpha = 1 }, nil, s)), "string",
        "what it cannot draw is told")
end)

T.finish()
