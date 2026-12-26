package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local ui = require("stubs/ui").install()
local HUD = require("timer_fixture")
local i18n = require("DD2DamageMeter/i18n")
local Settings = require("DD2DamageMeter/settings")
local AilmentTimeUI = require("DD2DamageMeter/ui/ailment_time")
local MealTimeUI = require("DD2DamageMeter/ui/meal_time")
local PlayerNumbers = require("DD2DamageMeter/ui/player_numbers")
local SceneText = require("DD2DamageMeter/ui/scene_text")
local Gfx = require("DD2DamageMeter/ui/gfx")
local rec = require("stubs/native").install()
rec.width = HUD.width -- its texts as wide as in the game's font
Gfx.fake(rec)

local FHD = { 1920, 1080 }

local function time(left, whole)
    return { left = left, gone = 1 - left / (whole or math.max(left, 100)) }
end

-- One frame with as many signs as `lefts` has, the first sign's condition 11, the next one's 12...: lefts[i] is a time,
-- or false for a sign without one. o = { d = { w, h }, bar = how long the HP bar is, values (settings), alpha, lang,
-- rings = how many the game takes, meal: his meal, numbers: the player's HP numbers are drawn too }.
-- Gives the rings, the numbers over the signs (each with cx, the middle of its sign, in px), the texts before them.
local function draw(lefts, o)
    o = o or {}
    ui.reset()
    rec.clear()
    rec.rings = o.rings
    i18n.set(o.lang or "ru")
    local d = o.d or FHD
    ui.display = { x = d[1], y = d[2] }
    local saved = o.values or {}
    local s = Settings.load({ read = function() return saved end, write = function() end })
    local bars = HUD.hud(d, o.bar or HUD.LONG)
    bars.alpha = o.alpha or bars.alpha
    local icons, times = HUD.signs(#lefts, d), {}
    for i, icon in ipairs(icons) do
        icon.condition = 10 + i
        if lefts[i] then times[icon.condition] = type(lefts[i]) == "table" and lefts[i] or time(lefts[i]) end
    end
    if o.numbers then eq(PlayerNumbers.draw(bars, HUD.VITALS, s, icons[#icons]), nil, "the HP numbers") end
    local px = o.numbers and PlayerNumbers.px() or nil
    if o.meal then eq(MealTimeUI.draw(o.meal, icons[1], bars, px, s), nil, "the meal") end
    local before = #rec.calls
    local err = AilmentTimeUI.draw(icons, times, bars, px, s)
    if err then error("draw failed: " .. err, 2) end
    local rings, texts, earlier = {}, {}, {}
    for i, c in ipairs(rec.calls) do
        if i <= before then
            earlier[#earlier + 1] = c
        elseif c.fn == "ring" then
            if c.drawn then rings[#rings + 1] = c end
        else
            texts[#texts + 1] = c
        end
    end
    return rings, texts, earlier
end

local function words(texts)
    local out = {}
    for i, c in ipairs(texts) do out[i] = c.text end
    return table.concat(out, "|")
end

-- Where the middle of sign i of n is, in px.
local function middle(i, n, d) return d[1] / 2 + (i - (n + 1) / 2) * 24 * d[2] / 1080 end

test("the number: whole seconds, rounded up; from 100 on whole minutes, rounded up", function()
    for _, case in ipairs({ { 900, "15м", "15m" }, { 899.2, "15м", "15m" }, { 840, "14м", "14m" },
        { 181, "4м", "4m" }, { 120, "2м", "2m" }, { 100, "2м", "2m" }, { 99.1, "2м", "2m" }, { 99, "99", "99" },
        { 60, "60", "60" }, { 46.1, "47", "47" }, { 10, "10", "10" }, { 9.9, "10", "10" }, { 0.05, "1", "1" } }) do
        local _, texts = draw({ case[1] })
        eq(words(texts), case[2], case[1] .. " s")
        _, texts = draw({ case[1] }, { lang = "en" })
        eq(words(texts), case[3], case[1] .. " s in English")
    end
end)

test("the four choices: the ring with the dark, the time alone, both, nothing", function()
    for choice, want in pairs({ picture = { 1, "" }, number = { 0, "47" }, both = { 1, "47" }, off = { 0, "" } }) do
        local rings, texts = draw({ 47 }, { values = { ailment_time = choice } })
        eq(#rings, want[1], choice .. ": the ring"); eq(words(texts), want[2], choice .. ": the number")
        if rings[1] then eq(rings[1].dark, true, choice .. ": the sign goes dark") end
    end
    local rings, texts = draw({ 47 })
    eq(#rings, 1, "both by default"); eq(words(texts), "47", "both by default")
end)

test("the ring is faint as far as the time is gone, in whole degrees", function()
    for _, case in ipairs({ { 0, 0 }, { 0.0027, 0 }, { 0.25, 90 }, { 0.5, 180 }, { 0.999, 359 } }) do
        local rings = draw({ { left = 20, gone = case[1] } })
        eq(rings[1].gone, case[2], case[1] .. " gone"); eq(rings[1].layer, "back", "under every window")
    end
end)

test("about each sign that has a time, whichever they are; the others are left alone", function()
    for _, d in ipairs(HUD.DISPLAYS) do
        local unit, what = d[2] / 1080, d[1] .. "x" .. d[2]
        local rings, texts = draw({ 47, false, 900, false, 7 }, { d = d })
        eq(words(texts), "47|15м|7", what)
        for k, i in ipairs({ 1, 3, 5 }) do
            local cx = middle(i, 5, d)
            near(rings[k].cx, cx, 0.01, what .. ": the ring's middle"); near(rings[k].cy, 996 * unit, 0.01, "its line")
            near(rings[k].size, 22 * unit, 1e-6, what .. ": its size")
            eq(HUD.over(texts[k], cx, d), nil, what .. ": the number of sign " .. i)
        end
    end
    local rings, texts = draw({ false, false })
    eq(#rings + #texts, 0, "none with a time")
end)

test("five signs and the meal: no ring and no number meets another, the bar or the HP numbers, at every size",
    function()
    local LEFTS = { { 900, 900, 900, 900, 900 }, { 99, 88, 60, 47, 30 }, { 120, 99, 540, 7, 24 } }
    for _, d in ipairs(HUD.DISPLAYS) do
        for _, bar in ipairs({ HUD.LONG, HUD.SHORT }) do
            for _, size in ipairs({ 0.5, 1, 1.5, 3 }) do
                for k, lefts in ipairs(LEFTS) do
                    local what = string.format("%dx%d, a bar of %d, size %g, times %d", d[1], d[2], bar, size, k)
                    local rings, texts, earlier = draw(lefts, { d = d, bar = bar, numbers = true,
                        values = { enemy_hp_size = size }, meal = { left = 1080, gone = 0.25, picture = 38 } })
                    local hp, last
                    for _, c in ipairs(earlier) do
                        if c.fn == "ring" then table.insert(rings, 1, c) end
                        if c.text == "18м" then last = c elseif c.text and not hp then hp = c end
                    end
                    table.insert(texts, 1, last)
                    eq(#rings, 6, what); eq(#texts, 6, what)
                    for i = 1, 6 do
                        eq(HUD.over(texts[i], rings[i].cx, d), nil, what .. ": number " .. i)
                        eq(rings[i].cy + rings[i].size / 2 < 1010 * d[2] / 1080, true, what .. ": over the bar")
                        if i > 1 then
                            eq(rings[i].cx - rings[i - 1].cx > rings[i].size, true, what .. ": rings " .. i)
                            eq((HUD.digits(texts[i])) > select(3, HUD.digits(texts[i - 1])), true,
                                what .. ": numbers " .. texts[i - 1].text .. " and " .. texts[i].text)
                        end
                    end
                    eq(select(3, HUD.digits(texts[6])) < hp.x, true, what .. ": clear of the HP numbers")
                    eq(rings[6].cx + rings[6].size / 2 < hp.x, true, what .. ": the ring too")
                end
            end
        end
    end
end)

test("as the meal's number: its line, its size, its look, faded with the HUD", function()
    for _, left in ipairs({ 47, 900 }) do
        local rings, texts, earlier = draw({ left }, { alpha = 0.5, meal = { left = left, gone = 0.5, picture = 38 } })
        local own
        for _, c in ipairs(earlier) do
            if c.text then own = c end
        end
        for _, key in ipairs({ "y", "px", "color", "alpha", "style", "layer", "text", "narrow" }) do
            eq(texts[1][key], own[key], key .. " at " .. left)
        end
        eq(texts[1].color, 0x99F3FBFF, "warm white, 60 % opaque"); eq(texts[1].alpha, 0.5, "faded")
        eq(rings[1].alpha, 0.5, "the ring too")
    end
    local rings, texts = draw({ 47 }, { alpha = 0 })
    eq(#rings + #texts, 0, "an alpha of 0: nothing")
end)

test("all numbers are equally high and on one line, seconds and minutes, on every display, in both languages",
    function()
    -- 77 is the widest number of two digits
    local LEFTS = { 540, 1440, 4620, 77, 36, 9 }
    local WORDS = { ru = "18м|9м|24м|77м|77|36|9", en = "18m|9m|24m|77m|77|36|9" }
    for lang, want in pairs(WORDS) do
        local widest = HUD.width(want:match("77[^|]+"), 1)
        for _, d in ipairs(HUD.DISPLAYS) do
            local unit = d[2] / 1080
            for _, size in ipairs({ 0.5, 1, 1.5 }) do
                local what = string.format("%s, %dx%d, size %g", lang, d[1], d[2], size)
                local _, texts, earlier = draw(LEFTS, { d = d, lang = lang, numbers = true,
                    values = { enemy_hp_size = size }, meal = { left = 1080, gone = 0.25, picture = 38 } })
                local hp, meal
                for _, c in ipairs(earlier) do
                    if c.text then hp, meal = hp or c, c end
                end
                table.insert(texts, 1, meal)
                eq(words(texts), want, what)
                -- the HP numbers' size, 9.75 units of digits, the widest minutes in 23 units with 0.8 of their width
                local px = math.min(hp.px, 9.75 / 0.83 * unit, 23 * unit / 0.8 / widest)
                for _, c in ipairs(texts) do
                    near(c.px, px, 1e-9, what .. ": how high " .. c.text .. " is")
                    eq(c.y, texts[1].y, what .. ": the line of " .. c.text)
                    if c.fn == "text" then near(c.narrow, 0.9, 0.1 + 1e-9, what .. ": the letters of " .. c.text) end
                    local _, _, _, foot = HUD.digits(c)
                    eq(985 * unit - foot >= 1, true, what .. ": a whole pixel over the ring at least, " .. c.text)
                end
            end
        end
    end
end)

test("\"Health Number Size\" makes the numbers smaller, not larger", function()
    for _, left in ipairs({ 47, 900 }) do
        local px = {}
        for i, size in ipairs({ 0.5, 0.6, 1, 1.5, 3 }) do
            local _, texts = draw({ left }, { values = { enemy_hp_size = size }, numbers = true })
            px[i] = texts[1].px
        end
        near(px[1], 7.5, 1e-9, "as the HP numbers at 50 %"); near(px[2], 9, 1e-9, "and at 60 %")
        eq(px[3] > px[2], true, "larger at 100 %"); eq(px[4], px[3], "no more at 150 %")
        eq(px[5], px[3], "nor at 300 %")
    end
end)

test("three digits of minutes have no room at that size: they alone are smaller, on the same line", function()
    for _, lang in ipairs({ "en", "ru" }) do
        local _, texts = draw({ 47, 6000, 900 }, { lang = lang })
        eq(texts[2].text:match("%d+"), "100", lang)
        near(texts[3].px, texts[1].px, 1e-9, lang .. ": the others as ever")
        eq(texts[2].px < texts[1].px, true, lang .. ": smaller"); near(texts[2].narrow, 0.8, 1e-9, lang .. ": narrow")
        eq(HUD.over(texts[2], middle(2, 3, FHD), FHD), nil, lang)
    end
end)

test("the size is measured once, and again for another size, language, display or font", function()
    local size_of, measured = SceneText.number_size, 0
    SceneText.number_size = function(text, px)
        if text:find("00%a") or text == "00м" then measured = measured + 1 end
        return size_of(text, px)
    end
    local ok, err = pcall(function()
        local o = { d = { 2560, 1440 }, lang = "en", meal = { left = 1080, gone = 0.25, picture = 38 } }
        local function costs(n, what)
            measured = 0
            for _ = 1, 3 do draw({ 47, 900, 12 }, o) end
            eq(measured, n, what)
        end
        costs(1, "the first frames"); costs(0, "the next ones")
        o.lang = "ru"; costs(1, "another language")
        o.values = { enemy_hp_size = 0.5 }; costs(1, "another size")
        o.d = { 3840, 2160 }; costs(1, "another display")
        Gfx.fake(rec); costs(1, "widths learned"); costs(0, "and on")
    end)
    SceneText.number_size = size_of
    if not ok then error(err, 0) end
end)

test("nothing moves while the seconds change, and the last nine are no larger", function()
    local _, texts = draw({ 47 })
    local _, next_one = draw({ 46 })
    eq(texts[1].fn, "number", "each digit in its place")
    for _, key in ipairs({ "x", "y", "px" }) do eq(next_one[1][key], texts[1][key], key) end
    local _, last = draw({ 9 })
    eq(last[1].px, texts[1].px, "as large"); eq(last[1].y, texts[1].y, "on the same line")
end)

test("a ring that the game cannot draw, or has no room for: the number stands for it", function()
    for _, choice in ipairs({ "picture", "both", "number" }) do
        local rings, texts = draw({ 47, 900, 12 }, { rings = 0, values = { ailment_time = choice } })
        eq(#rings, 0, choice); eq(words(texts), "47|15м|12", choice .. ": in numbers")
    end
    local rings, texts = draw({ 47, 900, 12 }, { rings = 2, values = { ailment_time = "picture" } })
    eq(#rings, 2, "room for two"); eq(words(texts), "12", "the third in numbers")
end)

test("nothing without signs, times or the HUD, and never an error", function()
    ui.reset()
    ui.display = { x = 1920, y = 1080 }
    rec.clear()
    rec.rings = nil
    local s = Settings.load({ read = function() return {} end, write = function() end })
    local icons, times, bars = { { condition = 11, x = 960, y = 996 } }, { [11] = time(47) }, { alpha = 1 }
    eq(AilmentTimeUI.draw(nil, times, bars, nil, s), nil, "no signs")
    eq(AilmentTimeUI.draw(icons, nil, bars, nil, s), nil, "no times")
    eq(AilmentTimeUI.draw(icons, times, nil, nil, s), nil, "no HUD")
    eq(#rec.calls, 0, "nothing drawn")
    eq(type(AilmentTimeUI.draw(icons, { [11] = {} }, bars, nil, s)), "string", "what it cannot draw is told")
end)

T.finish()
