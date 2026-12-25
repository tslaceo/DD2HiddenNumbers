package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local ui = require("stubs/ui").install()
local Native = require("stubs/native")
local Bounds = require("window_bounds")
local i18n = require("DD2DamageMeter/i18n")
local Settings = require("DD2DamageMeter/settings")
local Skin = require("DD2DamageMeter/native/skin")
local PlayerNumbers = require("DD2DamageMeter/ui/player_numbers")
local MealTimeUI = require("DD2DamageMeter/ui/meal_time")

local BEIGE = 0xFFB2DBEA
local BAR_TOP = 1010
local VITALS = { hp = 3030.84, hp_max = 3030.84, hp_full = 3100, sp = 1202, sp_max = 1300, sp_full = 1300 }
local DISPLAYS = { { 1280, 720 }, { 1600, 900 }, { 1920, 1080 }, { 2560, 1440 }, { 3440, 1440 }, { 3840, 2160 },
    { 5120, 1440 } }

-- The HUD on a dw x dh display: its places across are squeezed by the display's width, its sizes are not. The bars, as
-- long as the player's health and stamina are large, and the row of signs have their middle in the display's.
local LONG, SHORT = 780, 150 -- on the short one large HP numbers reach past a single sign, in both looks
local function squeeze(dw, dh) return (1920 / 1080) / (dw / dh) end
local function hud(dw, dh, width)
    local x = 960 - width / 2 * squeeze(dw, dh)
    return { hp = { x = x, y = BAR_TOP, width = width, height = 7 },
        sp = { x = x, y = 1026.6, width = width, height = 6 }, alpha = 1 }
end
-- Where the first and the last of `n` signs are, 24 of the HUD's units apart.
local function signs(n, dw, dh)
    local reach = (n - 1) / 2 * 24 * squeeze(dw, dh)
    return { x = 960 - reach, y = 996 }, { x = 960 + reach, y = 996 }
end
local SIGN = 17.6 -- how large a sign is, in the HUD's units
-- The left edge of the first of `n` signs on the display d, in px.
local function signs_from(n, d)
    return d[1] / 2 - ((n - 1) / 2 * 24 + SIGN / 2) * d[2] / 1080
end

local function meal(left, whole, picture)
    whole = whole or 1440
    return { left = left, gone = 1 - left / whole, picture = picture == nil and 38 or picture or nil }
end

local rec -- the native lists' calls while the game draws

-- How wide a text is drawn.
local function width(text)
    return rec and rec.width(text.text, text.px) or utf8.len(text.text) * ui.char_w * text.px / 14
end

-- One frame: o = { look = "native" | "imgui", d = { w, h }, n = signs, bar = how long the HP bar is, values (settings),
-- numbers (the player's are drawn too), alpha, no_dials, lang }. Gives the dial, the meal's text, the HP numbers' text
-- (each nil without one).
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
    local bars = o.bars or hud(d[1], d[2], o.bar or LONG)
    bars.alpha = o.alpha or bars.alpha
    local box = nil
    local first, last = signs(o.n or 5, d[1], d[2])
    if o.no_signs then first, last = nil, nil end
    if o.numbers then
        eq(PlayerNumbers.draw(bars, VITALS, s, last), nil, "the HP numbers")
        box = PlayerNumbers.box()
    end
    local before = rec and #rec.calls or #ui.calls_of("add_text")
    local err = MealTimeUI.draw(m, first, bars, box, s)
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
    eq(dial ~= nil and text.text == "18 мин", true, "both by default")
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
    -- asked for in vain it is where a chosen number is
    local _, chosen = draw(meal(1080), { values = show("number") })
    local _, instead = draw(meal(1080), { no_dials = true })
    eq(instead.x, chosen.x, "its place"); eq(instead.y, chosen.y, "and its line")
end)

test("the first of the row of signs: a step left of the leftmost, on their line, as large as they, on every display",
    function()
    for _, d in ipairs(DISPLAYS) do
        local unit = d[2] / 1080
        for _, n in ipairs({ 1, 5, 12, 20 }) do
            local what = string.format("%dx%d, %d signs", d[1], d[2], n)
            local dial, text = draw(meal(1080), { d = d, n = n, values = show("both"), numbers = true })
            near(dial.cx, d[1] / 2 - ((n - 1) / 2 * 24 + 24) * unit, 0.01, what .. ": its middle")
            near(dial.cy, 996 * unit, 0.01, what .. ": on their line")
            near(dial.size, 28 * unit, 1e-6, what .. ": size")
            local x0, y0, x1, y1 = Bounds.box(dial)
            near(y1 - y0, SIGN * unit, unit, what .. ": as high as a sign")
            eq(x1 < signs_from(n, d) - 4 * unit, true, what .. ": clear of the sign")
            eq(dial.bottom, nil, what .. ": nothing to end above")
            eq(dial.cy + Skin.SPOT.reach * dial.size < BAR_TOP * unit, true, what .. ": its dark spot clear of the bar")
            near(text.x + width(text), dial.cx - (8.5 + 5) * unit, 0.51, what .. ": its number ends left of it")
            eq(text.x + width(text) < x0, true, what .. ": clear of it")
            near(text.y + 0.485 * text.px, 996 * unit, 1, what .. ": on the same line")
        end
    end
end)

test("a number alone ends where the picture would, however long it is; nothing but the picture is beside the signs",
    function()
    for _, look in ipairs({ "native", "imgui" }) do
        for _, d in ipairs(DISPLAYS) do
            local unit = d[2] / 1080
            for _, n in ipairs({ 1, 5, 12, 20 }) do
                for _, left in ipairs({ 1080, 540, 42 }) do
                    local what = string.format("%s %dx%d, %d signs, %d s", look, d[1], d[2], n, left)
                    local _, text = draw(meal(left), { look = look, d = d, n = n, values = show("number"),
                        numbers = true })
                    near(text.x + width(text), d[1] / 2 - ((n - 1) / 2 * 24 + 24 - 8.5) * unit, 0.51, what)
                    near(text.y + 0.485 * text.px, 996 * unit, 1, what .. ": on the signs' line")
                end
            end
        end
    end
    -- in the last minute the picture keeps its place and the seconds are left of it
    local dial = draw(meal(1080))
    local last, text = draw(meal(42))
    eq(last.cx, dial.cx, "the picture's place"); eq(last.cy, dial.cy, "its line")
    eq(text.x + width(text) < Bounds.box(last), true, "the seconds")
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
    _, text, box = draw(meal(1080), { n = 18, bar = 480, values = show("number"), numbers = true })
    near(text.px, 10, 1e-9, "no room at all: still to be read"); eq(box.px, text.px, "both")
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
        local low = math.min(dial.cy + Skin.SPOT.reach * dial.size, dial.bottom or math.huge)
        if low > bar + 0.5 then list[#list + 1] = "the dark spot over the bar" end
        if box and x1 > box.x0 and low > box.y0 then list[#list + 1] = "the dark spot over the HP numbers" end
    end
    if text then check("the number", text.x, text.y, text.x + width(text), text.y + text.px) end
    return table.concat(list, ", ")
end

test("never over the bar, the signs or the HP numbers: up to 20 signs, a long bar and a short, every display and size",
    function()
    local n, lifted = 0, { native = 0, imgui = 0 }
    for _, look in ipairs({ "native", "imgui" }) do
        for _, d in ipairs(DISPLAYS) do
            for _, row in ipairs({ { 1, LONG }, { 5, LONG }, { 12, LONG }, { 20, LONG }, { 1, SHORT }, { 5, SHORT },
                { 12, SHORT }, { 20, SHORT } }) do
                for _, choice in ipairs({ "picture", "number", "both" }) do
                    for _, left in ipairs({ 1080, 42 }) do
                        for _, size in ipairs({ { 0.5, 0.5 }, { 1, 1 }, { 1, 2 }, { 2, 1 }, { 2, 3 } }) do
                            local dial, text, box = draw(meal(left), { look = look, d = d, n = row[1], bar = row[2],
                                numbers = true, values = show(choice, { scale = size[1], enemy_hp_size = size[2] }) })
                            local where = string.format("%s %dx%d, %d signs, a bar of %d, %s, %d s, %g x %g", look,
                                d[1], d[2], row[1], row[2], choice, left, size[1], size[2])
                            eq(dial ~= nil or text ~= nil, true, where .. ": it is there")
                            eq(clashes(dial, text, box, d), "", where)
                            local ends = text and text.x + width(text)
                            if dial then _, _, ends = Bounds.box(dial) end
                            eq(ends < signs_from(row[1], d), true, where .. ": clear of the signs")
                            n = n + 1
                            local up = ends > box.x0
                            if up then lifted[look] = lifted[look] + 1 end
                            eq(up and look == "native" and row[2] == LONG, false, where .. ": on the signs' line")
                        end
                    end
                end
            end
        end
    end
    eq(n, 2 * 7 * 8 * 3 * 2 * 5, "all of them")
    eq(lifted.native > 0 and lifted.imgui > 0, true, "in both looks some go up for it")
end)

test("where the HP numbers reach as far to the left, picture and number go right above them", function()
    local large = { scale = 2, enemy_hp_size = 3 }
    local dial, text, box = draw(meal(1080), { n = 1, bar = SHORT, numbers = true, values = show("both", large) })
    near(dial.bottom, box.y0 - 4, 1e-9, "the dark spot ends over them")
    near(dial.cy, box.y0 - 4 - 8.5, 1e-9, "the picture too")
    near(text.y + text.px, box.y0 - 4, 1, "a number so large goes a little higher than the picture's line")
    eq(text.y + 0.485 * text.px <= dial.cy + 0.5, true, "never lower than it")
    -- without them there is nothing to give way to
    dial = draw(meal(1080), { n = 1, bar = SHORT, values = show("both", large) })
    near(dial.cy, 996, 1e-9, "no HP numbers: on the line"); eq(dial.bottom, nil, "nothing to end above")
    -- the old look
    _, text, box = draw(meal(1080), { look = "imgui", n = 5, numbers = true, values = show("number", large) })
    eq(box.x0 < text.x + width(text), true, "large ones reach it"); eq(text.y + text.px < box.y0, true, "it is above")
end)

test("a number too large for the signs' line goes up from the bar, the picture stays", function()
    for _, look in ipairs({ "native", "imgui" }) do
        local dial, text = draw(meal(1080), { look = look, n = 5,
            values = show("both", { scale = 2, enemy_hp_size = 3 }) })
        near(text.y + text.px, BAR_TOP - 3 * 2, 0.51, look .. ": the number's gap to the bar is the HP numbers'")
        if dial then near(dial.cy, 996, 1e-9, "the picture") end
    end
end)

test("nothing without a meal, without the signs' place, or at an alpha of 0; and no error whatever is given", function()
    local function nothing(what, m, o)
        local dial, text = draw(m, o)
        eq(dial == nil and text == nil, true, what)
    end
    nothing("no meal", nil)
    nothing("no signs", meal(1080), { no_signs = true })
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
