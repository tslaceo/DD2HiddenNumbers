package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local ui = require("stubs/ui").install()
local i18n = require("DD2DamageMeter/i18n")
local Settings = require("DD2DamageMeter/settings")
local Bounds = require("window_bounds")
local EnemyBars = require("DD2DamageMeter/ui/enemy_bars")
local PlayerNumbers = require("DD2DamageMeter/ui/player_numbers")
local Gfx = require("DD2DamageMeter/ui/gfx")
local rec = require("stubs/native").install() -- the game's lists; a letter is half its font size wide

-- The bars as gauges.player gives them, where the probe saw their full-length backgrounds: the HP bar's left
-- end and top, 780 × 7; the stamina bar's, 780 × 6.
local function hud()
    return { hp = { x = 669.8, y = 1010, width = 780, height = 7 },
             sp = { x = 669.8, y = 1026.6, width = 780, height = 6 } }
end

-- The numbers as game/player_vitals.lua gives them: after a few hits, the cut max, stamina while sprinting;
-- `over`'s values instead, its `none` (a name) unread.
local function vitals(over)
    local v = { hp = 3030.84, hp_max = 3030.84, hp_full = 3100, sp = 1202, sp_max = 1300, sp_full = 1300 }
    for k, x in pairs(over or {}) do v[k] = x end
    local none = v.none
    v.none = nil
    if none then v[none] = nil end
    return v
end

local function fresh(over)
    ui.reset()
    rec.width = nil
    Gfx.fake(rec)
    i18n.set("ru")
    local saved = over or {}
    return Settings.load({ read = function() return saved end, write = function(t) saved = t end })
end

-- One frame; a drawing error fails the test. The texts it drew: rec.calls.
local function draw(bars, v, s)
    rec.clear()
    local err = PlayerNumbers.draw(bars, v, s)
    if err then error("draw failed: " .. err, 2) end
end

local function joined() return table.concat(rec.texts(), "|") end

-- Where a text ends at the right.
local function right_of(c) return c.x + utf8.len(c.text) * c.px / 2 end

test("the text: now / the cut max, and the full max in brackets while the two differ once rounded", function()
    i18n.set("ru")
    local text = PlayerNumbers.text
    eq(text(3030.84, 3030.84, 3100), "3 031 / 3 031 (3 100)", "after a few hits: the max cut")
    eq(text(3100, 3100, 3100), "3 100 / 3 100", "at the full max: no brackets")
    eq(text(1202, 1300, 1300), "1 202 / 1 300", "the stamina")
    eq(text(-120, 1300, 1300), "-120 / 1 300", "a stamina below 0, with its sign")
    eq(text(-120.4, 1300, 1300), "-120 / 1 300", "rounded as i18n.num does")
    eq(text(3099.6, 3099.6, 3100), "3 100 / 3 100", "maxima equal once rounded (3 099.6 and 3 100): no brackets")
    eq(text(3099.4, 3099.4, 3100), "3 099 / 3 099 (3 100)", "3 099.4 and 3 100 differ")
    eq(text(0, 310, 3100), "0 / 310 (3 100)", "down to its least, 10 %")
    -- a value that is not a finite number: no text
    for _, bad in ipairs({ { nil, 1, 1 }, { 1, nil, 1 }, { 1, 1, nil }, { "1", 1, 1 }, { 0 / 0, 1, 1 },
                           { 1, math.huge, 1 }, { 1, 1, -math.huge } }) do
        eq(text(bad[1], bad[2], bad[3]), nil, "no text for " .. tostring(bad[1]) .. ", " .. tostring(bad[2]) .. ", "
            .. tostring(bad[3]))
    end
    i18n.set("en")
    eq(text(3030.84, 3030.84, 3100), "3 031 / 3 031 (3 100)", "the same in English")
end)

test("without the full max, when only the max is asked for: whatever is lost of either", function()
    local s = fresh({ player_numbers = "current_max" })
    ui.display = { x = 1920, y = 1080 }
    draw(hud(), vitals(), s)
    eq(joined(), "3 031 / 3 031|1 202 / 1 300", "no brackets")
    local hp = rec.calls[1]
    near(right_of(hp), 669.8 + 780, 0.5, "still at the bar's right end")
    near(PlayerNumbers.box().x0, hp.x, 1e-9, "the box is the text's")
    draw(hud(), vitals({ sp_max = 1250 }), s)
    eq(joined(), "3 031 / 3 031|1 202 / 1 250", "nor the stamina's")
    s:set("player_numbers", "current_max_full")
    draw(hud(), vitals({ sp_max = 1250 }), s)
    eq(joined(), "3 031 / 3 031 (3 100)|1 202 / 1 250 (1 300)", "asked for: both have them")
end)

test("HP above its bar's right end, stamina below its bar's right end, on every display and at every size", function()
    for _, case in ipairs({ { 1920, 1080, 1 }, { 2560, 1440, 1 }, { 2560, 1440, 1.18 }, { 3440, 1440, 1.5 },
                            { 1920, 1080, 0.5 } }) do
        local dw, dh, size = case[1], case[2], case[3]
        local what = dw .. " × " .. dh .. " at size " .. size
        local s = fresh()
        s:set("enemy_hp_size", size)
        ui.display = { x = dw, y = dh }
        local bars = hud()
        draw(bars, vitals(), s)
        eq(joined(), "3 031 / 3 031 (3 100)|1 202 / 1 300", "two texts at " .. what)
        local hp, sp = rec.calls[1], rec.calls[2]
        -- a bar's left end lands at x × W / 1920, its top at y × H / 1080; its width and height × H / 1080
        local unit = dh / 1080
        near(hp.px * 1.2, 18 * size * unit, 1e-9, "18 px of the game's font at " .. what)
        near(sp.px, hp.px, 1e-9, "the stamina's too")
        near(right_of(hp), bars.hp.x * dw / 1920 + bars.hp.width * unit, 0.5, "to the HP bar's right end at " .. what)
        near(hp.y + hp.px, bars.hp.y * unit - 0.4 * hp.px, 0.5, "0.4 of its size above the bar at " .. what)
        near(right_of(sp), bars.sp.x * dw / 1920 + bars.sp.width * unit, 0.5, "to the stamina bar's at " .. what)
        near(sp.y, (bars.sp.y + bars.sp.height) * unit + 0.4 * sp.px, 0.5, "as far under it at " .. what)
        for _, c in ipairs(rec.calls) do
            eq(c.x, math.floor(c.x), "a whole pixel"); eq(c.y, math.floor(c.y), "a whole pixel")
            eq(c.fn, "number", "its digits in cells"); eq(c.style, "scene", "style")
            eq(c.layer, "back", "under every window")
            eq(c.color, 0x99F3FBFF, "warm white, as dense as the hints"); eq(c.alpha, 1, "all of it")
        end
    end
    -- the size read each frame: a longer HP bar (a higher max HP) moves the HP text, not the stamina's
    local s, bars = fresh(), hud()
    draw(bars, vitals(), s)
    local sp_x = rec.calls[2].x
    bars.hp.width = 806
    draw(bars, vitals(), s)
    near(right_of(rec.calls[1]), 669.8 + 806, 0.5, "the new end")
    eq(rec.calls[2].x, sp_x, "the stamina text stays")
end)

test("box: where the HP text was drawn, for what stands beside it; font_px: its size", function()
    local s = fresh({ enemy_hp_size = 1.4 })
    ui.display = { x = 2560, y = 1440 }
    PlayerNumbers.draw(nil, nil, s)
    eq(PlayerNumbers.box(), nil, "nothing drawn yet")
    draw(hud(), vitals(), s)
    local hp, b = rec.calls[1], PlayerNumbers.box()
    eq(b.x0, hp.x, "its left"); eq(b.y0, hp.y, "its top")
    near(b.x1, right_of(hp), 1e-6, "its right"); near(b.y1, hp.y + hp.px, 1e-6, "its bottom")
    eq(PlayerNumbers.font_px(s), hp.px, "the size")
    local bars = hud()
    bars.hp = nil
    draw(bars, vitals(), s)
    eq(#rec.calls, 1, "the stamina alone"); eq(PlayerNumbers.box(), nil, "no HP text: no box")
    draw(hud(), vitals(), s)
    eq(PlayerNumbers.box() ~= nil, true, "there again")
    PlayerNumbers.draw(nil, vitals(), s)
    eq(PlayerNumbers.box(), nil, "not kept from the frame before")
end)

test("a bar without its element or its numbers gets no text; nothing at all when neither has", function()
    local s = fresh()
    local bars = hud()
    bars.sp = nil
    draw(bars, vitals(), s)
    eq(joined(), "3 031 / 3 031 (3 100)", "no stamina bar: the HP alone")
    bars = hud()
    bars.hp = nil
    draw(bars, vitals(), s)
    eq(joined(), "1 202 / 1 300", "no HP bar: the stamina alone")
    draw(hud(), vitals({ none = "hp_full" }), s)
    eq(joined(), "1 202 / 1 300", "an HP value missing: the stamina alone")
    draw(hud(), vitals({ sp = "x" }), s)
    eq(joined(), "3 031 / 3 031 (3 100)", "a stamina value that is not a number: the HP alone")
    bars = hud()
    bars.hp.width = 0 / 0
    draw(bars, vitals(), s)
    eq(joined(), "1 202 / 1 300", "an HP bar whose width is not a number")
    -- neither: nothing
    for _, case in ipairs({ { {}, vitals(), "no bars" }, { hud(), {}, "no numbers" },
                            { { hp = hud().hp }, vitals({ none = "hp" }), "the HP bar without its numbers" } }) do
        draw(case[1], case[2], s)
        eq(#rec.calls + #ui.calls, 0, case[3])
    end
end)

test("faded in with the HUD, as far as its bars; at 0 nothing at all", function()
    local s = fresh()
    local function alphas(alpha)
        local bars = hud()
        bars.alpha = alpha
        draw(bars, vitals(), s)
        local out = {}
        for i, c in ipairs(rec.calls) do out[i] = c.alpha end
        return table.unpack(out)
    end
    for _, a in ipairs({ 0.5, 0.484949, 1 }) do
        local hp, sp = alphas(a)
        near(hp, a, 1e-9, "the HP at " .. a); near(sp, a, 1e-9, "the stamina")
        eq(rec.calls[1].color, 0x99F3FBFF, "the colour itself stays, 60 % opaque")
    end
    -- an alpha that is not a number between 0 and 1: as without one
    for _, a in ipairs({ 1.5, "0.5", 0 / 0, {} }) do eq(alphas(a), 1, "alpha " .. tostring(a)) end
    eq(alphas(nil), 1, "none")
    for _, a in ipairs({ 0, -0.3 }) do eq(alphas(a), nil, "alpha " .. a .. ": nothing") end
end)

test("draw never raises: an error comes back, junk draws nothing", function()
    local s = fresh()
    local number = rec.back.number
    rec.back.number = function() error("draw list broke") end
    local err = PlayerNumbers.draw(hud(), vitals(), s)
    rec.back.number = number
    eq(type(err), "string", "the error comes back")
    rec.clear()
    for _, case in ipairs({ { nil, vitals(), s }, { 5, vitals(), s }, { hud(), nil, s }, { hud(), "x", s },
                            { { hp = 5, sp = "x" }, vitals(), s }, { { hp = { x = "a", y = 1, width = 2, height = 3 } },
                              vitals(), s } }) do
        eq(PlayerNumbers.draw(case[1], case[2], case[3]), nil, "junk: nothing, no error")
    end
    eq(type(PlayerNumbers.draw(hud(), vitals(), nil)), "string", "no settings")
    eq(type(PlayerNumbers.draw(hud(), vitals(), { values = { enemy_hp_size = "big" } })), "string",
        "a size that is not a number")
    ui.display = nil
    eq(PlayerNumbers.draw(hud(), vitals(), s), nil, "a display of no known size")
    eq(#rec.calls, 0, "nothing drawn")
    ui.display = { x = 1920, y = 1080 }
    draw(hud(), { hp = 1e18, hp_max = 0, hp_full = -1e18, sp = 0, sp_max = 0, sp_full = 0 }, s)
    eq(#rec.calls, 2, "numbers of any size")
end)

local DISPLAYS = { { 1280, 720 }, { 1280, 800 }, { 1600, 900 }, { 1920, 1080 }, { 1920, 1200 }, { 2560, 1440 },
    { 3440, 1440 }, { 3840, 2160 }, { 5120, 1440 } }

-- One frame on the display d, the texts about as wide as in the game's font: the HP text's call and the stamina's.
local function frame(d, over, v, sign, bars)
    local s = fresh(over)
    rec.width = Bounds.width
    Gfx.fake(rec)
    ui.display = { x = d[1], y = d[2] }
    rec.clear()
    eq(PlayerNumbers.draw(bars or hud(), v or vitals(), s, sign), nil, "no error")
    return rec.calls[1], rec.calls[2], s
end

test("at 100 % the size of the game's control hints and of the numbers over enemies, and their opacity",
    function()
    for _, d in ipairs(DISPLAYS) do
        local what, f = d[1] .. "x" .. d[2], math.max(1, math.min(d[1] / 1920, d[2] / 1080))
        local most = 1.2 * 32 / 1.4 * d[2] / 1080 -- under the subtitles
        for _, size in ipairs({ 0.5, 1, 1.5 }) do
            local hp, sp, s = frame(d, { enemy_hp_size = size })
            near(hp.px * 1.2, math.min(most, 18 * size * f), 1e-9, what .. ": the HP at " .. size)
            near(sp.px, hp.px, 1e-9, what .. ": the stamina as large")
            eq(PlayerNumbers.font_px(s), hp.px, "font_px")
            eq(PlayerNumbers.box().px, hp.px, "and in the box")
            eq(hp.color, 0x99F3FBFF, "60 % opaque"); eq(sp.color, hp.color, "both")
            eq(EnemyBars.draw({ { x = 960, y = 540, hp = 5, full = 10 } }, s), nil, "no error")
            eq(rec.calls[3].color, hp.color, "over an enemy too")
            near(rec.calls[3].px * 1.2, 18 * size * f, 1e-9, what .. ": over an enemy at " .. size)
        end
        eq(18 * f < most, true, what .. ": as large as over an enemy at 100 %")
    end
end)

test("clear of the bars, of the subtitles over them and of the display's edge, at every size", function()
    -- of the recorded 3440 x 1440 frames, in GUI units: where the letters of the subtitles' last line end; of a text's
    -- px: how far over the asked top the brackets begin and how far under it they end
    local SUBTITLES, TOP, BOTTOM = 1301 / 1440 * 1080, 0.04, 1.22
    for _, d in ipairs(DISPLAYS) do
        local unit, bars, sizes = d[2] / 1080, hud(), {}
        for _, size in ipairs({ 0.5, 1, 1.5, 2, 3 }) do
            local what = string.format("%dx%d, %g", d[1], d[2], size)
            local hp, sp = frame(d, { enemy_hp_size = size })
            eq(hp.y - TOP * hp.px > SUBTITLES * unit, true, what .. ": the HP under the subtitles")
            eq(hp.y + BOTTOM * hp.px < bars.hp.y * unit, true, what .. ": and over its bar")
            eq(sp.y - TOP * sp.px > (bars.sp.y + bars.sp.height) * unit, true, what .. ": the stamina under")
            eq(sp.y + BOTTOM * sp.px < d[2], true, what .. ": and inside the display")
            sizes[size] = hp.px
        end
        eq(sizes[1.5] > sizes[1], true, "the setting still makes them larger")
        eq(sizes[2] > sizes[1.5], d[2] >= 1080, "but there is less room on a low display")
        eq(sizes[3], sizes[2], "until there is no more room")
    end
    -- at 100 % the HP stands on the line of the game's signs over the bar (y 996)
    local hp = frame({ 3440, 1440 })
    near(hp.y + 0.485 * hp.px, 996 * 1440 / 1080, 1, "the digits' middle")
end)

-- The bars `width` long and the last of `n` signs over them, on the display d: their middle is the display's, their
-- places across are squeezed by its width. room: from that sign's half and a little more to the bar's end, in px.
local function row_of(n, width, d)
    local squeeze, unit = (1920 / 1080) / (d[1] / d[2]), d[2] / 1080
    local bars = hud()
    for _, bar in pairs(bars) do bar.x, bar.width = 960 - width / 2 * squeeze, width end
    local sign = n > 0 and { x = 960 + (n - 1) * 12 * squeeze, y = 996 } or nil
    return bars, sign, n > 0 and (width / 2 - (n - 1) * 12 - 17) * unit or math.huge
end

test("without the full max the texts are shorter and get smaller only beside a longer row of signs",
    function()
    local whole, smaller = PlayerNumbers.text(3100, 3100, 3100), 0
    for _, d in ipairs(DISPLAYS) do
        for _, width_of in ipairs({ 390, 480, 711 }) do
            for n = 0, 20 do
                local bars, sign, room = row_of(n, width_of, d)
                local hp, sp, s = frame(d, { player_numbers = "current_max" }, nil, sign, bars)
                local px = PlayerNumbers.font_px(s)
                local what = string.format("%dx%d, a bar of %d, %d signs", d[1], d[2], width_of, n)
                eq(hp.text .. "|" .. sp.text, "3 031 / 3 031|1 202 / 1 300", what)
                local fits = px * math.min(1, room / rec.width(whole, px))
                near(hp.px, math.max(fits, px * 2 / 3), 0.01, what .. ": as large as there is room for")
                near(sp.px, hp.px, 1e-9, what .. ": both")
                if hp.px < px then smaller = smaller + 1 end
            end
        end
    end
    eq(smaller > 0, true, "some are smaller")
end)

test("beside a long row of signs a little smaller, then without the brackets, then smaller, but to be read",
    function()
    local cut = vitals({ sp_max = 1250 })
    local whole = PlayerNumbers.text(3100, 3100, 3100)
    local with_brackets = whole .. " (" .. i18n.num(3100) .. ")"
    local seen = { asked = 0, brackets = 0, bare = 0, smaller = 0, least = 0 }
    for _, d in ipairs(DISPLAYS) do
        for _, size in ipairs({ 1, 1.5 }) do
            for _, width_of in ipairs({ 390, 480, 711 }) do
                local asked
                for n = 0, 20 do
                    local what = string.format("%dx%d, %g, a bar of %d, %d signs", d[1], d[2], size, width_of, n)
                    local bars, sign, room = row_of(n, width_of, d)
                    local function look(v)
                        return frame(d, { enemy_hp_size = size }, v, sign, bars)
                    end
                    local hp, sp = look(cut)
                    local px, brackets = hp.px, hp.text:find("(", 1, true) ~= nil
                    asked = asked or px
                    eq(px >= asked * 2 / 3 - 1e-9 and px <= asked, true, what .. ": " .. px .. " of " .. asked)
                    eq(sp.px, px, what .. ": both as large")
                    eq(sp.text:find("(", 1, true) ~= nil, brackets, what .. ": brackets in both or in none")
                    eq(hp.text, PlayerNumbers.text(cut.hp, cut.hp_max, brackets and cut.hp_full or cut.hp_max),
                        what .. ": the numbers")
                    eq(PlayerNumbers.box().px, px, what .. ": told to what stands beside them")
                    -- what it goes by: the longest texts at this full max
                    local long, short = rec.width(with_brackets, px), rec.width(whole, px)
                    if brackets then
                        eq(px >= asked * 5 / 6 - 1e-9, true, what .. ": not much smaller with them")
                        if px < asked then near(long, room, 1e-6, what .. ": as large as there is room for") end
                    else
                        eq(rec.width(with_brackets, asked * 5 / 6) > room, true, what .. ": no room for them")
                        if px > asked * 2 / 3 + 1e-9 and px < asked then
                            near(short, room, 1e-6, what .. ": as large as there is room for")
                        end
                    end
                    if rec.width(whole, asked * 2 / 3) <= room then
                        eq(short <= room + 1e-6, true, what .. ": clear of the signs")
                        local free = d[1] / 2 + ((n - 1) * 12 + 17) * d[2] / 1080
                        eq(sign == nil or hp.x >= free - 0.51, true, what .. ": where it stands too")
                    else
                        near(px, asked * 2 / 3, 1e-9, what .. ": rather over a sign than too small to be read")
                    end
                    -- a hit changes neither: not the health, nor the max it cuts
                    for _, v in ipairs({ vitals({ hp = 3100, hp_max = 3100, sp = 1300 }),
                        vitals({ hp = 12, hp_max = 890, sp = -120, sp_max = 1250 }) }) do
                        local after, stamina = look(v)
                        eq(after.px, px, what .. ": the same size at " .. v.hp)
                        local hp_full, sp_full = v.hp_max, v.sp_max
                        if brackets then hp_full, sp_full = v.hp_full, v.sp_full end
                        eq(after.text, PlayerNumbers.text(v.hp, v.hp_max, hp_full), what)
                        eq(stamina.text, PlayerNumbers.text(v.sp, v.sp_max, sp_full), what)
                    end
                    local step = px == asked and (brackets and "asked" or "bare") or brackets and "brackets"
                        or px > asked * 2 / 3 + 1e-9 and "smaller" or "least"
                    seen[step] = seen[step] + 1
                end
            end
        end
    end
    for step, count in pairs(seen) do eq(count > 0, true, "seen: " .. step) end
    for _, sign in ipairs({ { x = 0 / 0, y = 996 }, { x = "a", y = 1 }, {}, { x = 5000, y = 0 / 0 } }) do
        local hp = frame({ 1920, 1080 }, nil, nil, sign)
        near(hp.px, 15, 1e-9, "no place of a sign: as without one")
        eq(hp.text:find("(", 1, true) ~= nil, true, "with the brackets")
    end
end)

i18n.set("en")
T.finish()
