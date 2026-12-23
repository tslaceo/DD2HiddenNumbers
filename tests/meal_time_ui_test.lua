package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local ui = require("stubs/ui").install()
local Native = require("stubs/native")
local Bounds = require("window_bounds")
local i18n = require("DD2DamageMeter/i18n")
local Settings = require("DD2DamageMeter/settings")
local PlayerNumbers = require("DD2DamageMeter/ui/player_numbers")
local MealTimeUI = require("DD2DamageMeter/ui/meal_time")

local BEIGE = 0xFFB2DBEA
local BAR_TOP = 1010
local VITALS = { hp = 3030.84, hp_max = 3030.84, hp_full = 3100, sp = 1202, sp_max = 1300, sp_full = 1300 }
local DISPLAYS = { { 1280, 720 }, { 1600, 900 }, { 1920, 1080 }, { 2560, 1440 }, { 3440, 1440 }, { 3840, 2160 },
    { 5120, 1440 } }

-- The HUD on a dw x dh display: its places across are squeezed by the display's width, its sizes are not.
local function squeeze(dw, dh) return (1920 / 1080) / (dw / dh) end
local function hud(dw, dh)
    return { hp = { x = 960 - 390 * squeeze(dw, dh), y = BAR_TOP, width = 780, height = 7 },
        sp = { x = 960 - 390 * squeeze(dw, dh), y = 1026.6, width = 780, height = 6 }, alpha = 1 }
end
-- Where the last of `n` signs is, 24 of the HUD's units apart.
local function last_sign(n, dw, dh)
    return { x = 960 + (n - 1) / 2 * 24 * squeeze(dw, dh), y = 996 }
end

local function meal(left, whole, picture)
    whole = whole or 1440
    return { left = left, gone = 1 - left / whole, picture = picture == nil and 38 or picture or nil }
end

local rec -- the native lists' calls while the game draws

-- One frame: o = { look = "native" | "imgui", d = { w, h }, n = signs, values (settings), numbers (the player's are
-- drawn too), alpha, no_dials, lang }. Gives the dial, the meal's text, the HP numbers' text (each nil without one).
local function draw(m, o)
    o = o or {}
    if rec then rec.remove() end
    rec = nil
    ui.reset()
    i18n.set(o.lang or "ru")
    local d = o.d or { 1920, 1080 }
    ui.display = { x = d[1], y = d[2] }
    PlayerNumbers.reset(); MealTimeUI.reset()
    if o.look ~= "imgui" then
        rec = Native.install()
        rec.width = Bounds.width
        if o.no_dials then rec.dials = false end
    end
    local saved = o.values or {}
    local s = Settings.load({ read = function() return saved end, write = function() end })
    s.values.scale_by_display = true
    local bars = o.bars or hud(d[1], d[2])
    bars.alpha = o.alpha or bars.alpha
    local box = nil
    local sign = o.sign
    if sign == nil then sign = last_sign(o.n or 5, d[1], d[2]) end
    if o.numbers then
        eq(PlayerNumbers.draw(bars, VITALS, s, sign), nil, "the HP numbers")
        box = PlayerNumbers.box()
    end
    local before = rec and #rec.calls or #ui.calls_of("add_text")
    local err = MealTimeUI.draw(m, sign, bars, box, s)
    if err then error("draw failed: " .. err, 2) end
    eq(ui.balanced(), true, "stacks balanced")
    local dial, text, extra = nil, nil, 0
    for i, c in ipairs(rec and rec.calls or ui.calls_of("add_text")) do
        if i > before then
            if c.fn == "dial" and c.drawn then dial = c end
            if c.text and (rec or c.col & 0xFFFFFF == BEIGE & 0xFFFFFF) then text, extra = c, extra + 1 end
        end
    end
    eq(extra <= 1, true, "one text at most")
    return dial, text, box, before
end

local function show(value, extra)
    local v = { meal_time = value }
    for k, x in pairs(extra or {}) do v[k] = x end
    return v
end

test("the number: whole minutes, rounded up, and the seconds in the last one", function()
    for _, case in ipairs({ { 1440, "24 мин", "24 min" }, { 1439.5, "24 мин", "24 min" }, { 1080, "18 мин", "18 min" },
        { 720, "12 мин", "12 min" }, { 61, "2 мин", "2 min" }, { 60.0, "1 мин", "1 min" }, { 59.5, "1 мин", "1 min" },
        { 59, "0:59", "0:59" }, { 42, "0:42", "0:42" }, { 41.2, "0:42", "0:42" }, { 0.2, "0:01", "0:01" },
        { 1728, "29 мин", "29 min" } }) do
        i18n.set("ru")
        eq(MealTimeUI.text(case[1]), case[2], case[1] .. " s")
        i18n.set("en")
        eq(MealTimeUI.text(case[1]), case[3], case[1] .. " s in English")
    end
end)

test("the grey part of the picture is the time gone, in whole degrees", function()
    for _, case in ipairs({ { 1440, 0 }, { 1437, 0 }, { 1435.9, 1 }, { 1080, 90 }, { 720, 180 }, { 360, 270 },
        { 61, 344 }, { 60, 345 }, { 42, 349 }, { 0.5, 359 } }) do
        local dial = draw(meal(case[1]))
        eq(dial.gone, case[2], case[1] .. " s left")
        eq(dial.item, 38, "the meat's picture"); eq(dial.layer, "back", "under every window")
    end
end)

test("the four choices: a picture, a number, both, nothing; the last minute has its seconds beside the picture",
    function()
    local WANT = { picture = { true, nil, "0:42" }, number = { false, "18 мин", "0:42" },
        both = { true, "18 мин", "0:42" }, off = { false, nil, nil } }
    for choice, want in pairs(WANT) do
        local dial, text = draw(meal(1080), { values = show(choice) })
        eq(dial ~= nil, want[1], choice .. ": the picture"); eq(text and text.text, want[2], choice .. ": the number")
        dial, text = draw(meal(42), { values = show(choice) })
        eq(dial ~= nil, want[1], choice .. ", 42 s: the picture"); eq(text and text.text, want[3], choice .. ", 42 s")
    end
    local dial, text = draw(meal(1080))
    eq(dial ~= nil and text == nil, true, "the picture by default")
end)

test("where the game's picture cannot be had the number stands for it: no sheet, none for this meat, the old look",
    function()
    for what, o in pairs({ ["no sheet"] = { no_dials = true }, ["the old look"] = { look = "imgui" },
        ["no picture of the meat"] = { none = true } }) do
        for _, choice in ipairs({ "picture", "number", "both" }) do
            o.values = show(choice)
            local dial, text = draw(meal(1080, 1440, not o.none and 38), o)
            eq(dial, nil, what .. ", " .. choice .. ": no picture"); eq(text.text, "18 мин", what .. ", " .. choice)
        end
        o.values = show("off")
        local dial, text = draw(meal(1080), o)
        eq(dial == nil and text == nil, true, what .. ", off: nothing")
    end
    -- asked for in vain it stands where a chosen number does
    local _, chosen = draw(meal(1080), { values = show("number") })
    local _, instead = draw(meal(1080), { no_dials = true })
    eq(instead.x, chosen.x, "its place"); eq(instead.y, chosen.y, "and its line")
end)

test("a step and a half right of the last sign, on its line, as large as the signs, on every display", function()
    for _, d in ipairs(DISPLAYS) do
        local unit, what = d[2] / 1080, d[1] .. "x" .. d[2]
        for _, n in ipairs({ 1, 5, 7, 15 }) do -- the HP numbers leave room for a row of 7
            local dial, text = draw(meal(1080), { d = d, n = n, values = show("both"), numbers = n < 15 })
            local sign_x = d[1] / 2 + (n - 1) / 2 * 24 * unit
            near(dial.cx, sign_x + 36 * unit, 0.01, what .. ", " .. n .. " signs: its middle")
            near(dial.cy, 996 * unit, 0.01, what .. ": on their line")
            near(dial.size, 48 * unit, 1e-6, what .. ": size")
            near(dial.bottom, BAR_TOP * unit, 1e-6, what .. ": its dark spot ends at the bar")
            local x0, _, x1, y1 = Bounds.box(dial)
            eq(x0 > sign_x + 13 * unit, true, what .. ": clear of the sign")
            eq(y1 <= BAR_TOP * unit, true, "and the bar")
            eq(text.x > x1, true, what .. ": then its number")
            near(text.y + 0.485 * text.px, 996 * unit, 1, what .. ": on the same line")
        end
    end
end)

test("the number looks as the HP numbers do: their size, their style, their colour, their fade", function()
    for _, look in ipairs({ "native", "imgui" }) do
        for _, v in ipairs({ {}, { scale = 1.5, enemy_hp_size = 1.4 } }) do
            local _, text, _, before = draw(meal(1080), { look = look, values = show("number", v), numbers = true,
                alpha = 0.5 })
            local hp = rec and rec.calls[1] or ui.calls_of("add_text")[1]
            eq(before > 0, true, "the HP numbers first")
            eq(text.px, hp.px, look .. ": the size")
            if rec then
                eq(text.fn, hp.fn, "the same call"); eq(text.style, hp.style, "style")
                eq(text.color, hp.color, "colour")
                eq(text.alpha, 0.3, "as dense, faded with the HUD"); eq(hp.alpha, text.alpha, "alike")
            else
                eq(text.col, 0x80B2DBEA, "the colour, faded with the HUD")
            end
        end
    end
    local dial = draw(meal(1080), { alpha = 0.5 })
    eq(dial.alpha, 0.5, "the picture too")
end)

test("beside a long row of signs, where the HP numbers get smaller, the number does too", function()
    local _, text, box = draw(meal(1080), { n = 5, values = show("number"), numbers = true })
    near(text.px, 15, 1e-9, "a short row: 18 px in the game's font"); eq(box.px, text.px, "both")
    _, text, box = draw(meal(1080), { n = 20, values = show("number"), numbers = true })
    eq(text.px < 14, true, "a long one: smaller"); eq(box.px, text.px, "both")
end)

-- What of the meal's lies over what it must not: the bar below and the HP numbers (their digits).
local function clashes(dial, text, box, d)
    local bar, list = BAR_TOP * d[2] / 1080, {}
    local function check(what, x0, y0, x1, y1)
        if y1 > bar + 0.5 then list[#list + 1] = what .. " over the bar" end
        if box and x1 > box.x0 and x0 < box.x1 and y1 > box.y0 + 1 and y0 < box.y1 then
            list[#list + 1] = what .. " over the HP numbers"
        end
        if x0 < 0 or y0 < 0 or x1 > d[1] then list[#list + 1] = what .. " off the display" end
    end
    if dial then
        local x0, y0, x1, y1 = Bounds.box(dial)
        check("the picture", x0, y0, x1, y1)
        if dial.bottom > bar + 0.5 then list[#list + 1] = "the dark spot over the bar" end
    end
    if text then
        local w = rec and rec.width(text.text, text.px) or utf8.len(text.text) * ui.char_w * text.px / 14
        check("the number", text.x, text.y, text.x + w, text.y + text.px)
    end
    return table.concat(list, ", ")
end

test("it never lies over the bar or the HP numbers: up to 20 signs, on every display, at every size", function()
    local n, lifted = 0, 0
    for _, look in ipairs({ "native", "imgui" }) do
        for _, d in ipairs(DISPLAYS) do
            for _, signs in ipairs({ 1, 5, 16, 18, 20 }) do
                for _, choice in ipairs({ "picture", "number", "both" }) do
                    for _, left in ipairs({ 1080, 42 }) do
                        for _, size in ipairs({ { 0.5, 0.5 }, { 1, 1 }, { 1, 2 }, { 2, 1 }, { 2, 3 } }) do
                            local dial, text, box = draw(meal(left), { look = look, d = d, n = signs, numbers = true,
                                values = show(choice, { scale = size[1], enemy_hp_size = size[2] }) })
                            local where = string.format("%s %dx%d, %d signs, %s, %d s, %g x %g", look, d[1], d[2],
                                signs, choice, left, size[1], size[2])
                            eq(dial ~= nil or text ~= nil, true, where .. ": it is there")
                            local sign = d[1] / 2 + ((signs - 1) / 2 * 24 + 13) * d[2] / 1080
                            eq(look == "imgui" or box.x0 > sign, true, where .. ": the HP numbers clear of the signs")
                            eq(clashes(dial, text, box, d), "", where)
                            n = n + 1
                            if dial and dial.cy < 995 * d[2] / 1080 then lifted = lifted + 1 end
                        end
                    end
                end
            end
        end
    end
    eq(n, 2 * 7 * 5 * 3 * 2 * 5, "all of them"); eq(lifted > 0, true, "some go up for it")
    -- without the HP numbers there is nothing to give way to
    local dial = draw(meal(1080), { n = 20 })
    near(dial.cy, 996, 1e-9, "20 signs, no HP numbers: on the line")
    dial = draw(meal(1080), { n = 20, numbers = true })
    eq(dial.cy < 990, true, "with them: above them")
    for _, n in ipairs({ 5, 12 }) do
        dial = draw(meal(1080), { n = n, numbers = true })
        near(dial.cy, 996, 1e-9, n .. " signs: on the line")
    end
end)

test("nothing without a meal, without the signs' place, or at an alpha of 0; and no error whatever is given", function()
    local function nothing(what, m, o)
        local dial, text = draw(m, o)
        eq(dial == nil and text == nil, true, what)
    end
    nothing("no meal", nil)
    nothing("no signs", meal(1080), { sign = false })
    nothing("an alpha of 0", meal(1080), { alpha = 0 })
    -- an HP bar that could not be read leaves only the line of the signs
    local dial = draw(meal(1080), { bars = { alpha = 1 } })
    near(dial.cy, 996, 1e-9, "no HP bar: on the line"); eq(dial.bottom, nil, "nothing to end above")
    local s = Settings.load({ read = function() return {} end, write = function() end })
    eq(type(MealTimeUI.draw({ gone = 0.5, picture = 38 }, { x = 960, y = 996 }, { alpha = 1 }, nil, s)), "string",
        "what it cannot draw is told")
    eq(ui.balanced(), true, "stacks balanced")
end)

test("a call imgui lacks is told and not tried again", function()
    draw(meal(1080), { look = "imgui", values = show("number") })
    eq(#MealTimeUI.missing(), 0, "none missing")
    local real = imgui.get_background_draw_list
    imgui.get_background_draw_list = nil
    MealTimeUI.reset()
    local s = Settings.load({ read = function() return { renderer = "imgui" } end, write = function() end })
    eq(MealTimeUI.draw(meal(1080), { x = 960, y = 996 }, { alpha = 1 }, nil, s), nil, "no error")
    eq(MealTimeUI.missing()[1], "get_background_draw_list", "told")
    imgui.get_background_draw_list = real
end)

T.finish()
