package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local ui = require("stubs/ui").install()
local i18n = require("DD2DamageMeter/i18n")
local Settings = require("DD2DamageMeter/settings")
local EnemyBars = require("DD2DamageMeter/ui/enemy_bars")
local PlayerNumbers = require("DD2DamageMeter/ui/player_numbers")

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

local BEIGE, SHADOW, OUTLINE = 0xFFB2DBEA, 0xAB000000, 0xFF000000

local function fresh(over)
    ui.reset()
    PlayerNumbers.reset()
    i18n.set("ru")
    local saved = over or {}
    return Settings.load({ read = function() return saved end, write = function(t) saved = t end })
end

-- One frame; a drawing error fails the test, the stacks must balance.
local function draw(bars, v, s)
    ui.clear_calls()
    local err = PlayerNumbers.draw(bars, v, s)
    if err then error("draw failed: " .. err, 2) end
    eq(ui.balanced(), true, "stacks balanced")
end

-- The texts drawn in the text colour (not the shadow or outline copies), in order.
local function texts()
    local list = {}
    for _, c in ipairs(ui.calls_of("add_text")) do
        if c.col == BEIGE then list[#list + 1] = c end
    end
    return list
end

local function joined()
    local out = {}
    for _, c in ipairs(texts()) do out[#out + 1] = c.text end
    return table.concat(out, "|")
end

-- The width the stub gives `text` at `px`.
local function width(text, px)
    return utf8.len(text) * ui.char_w * px / 14
end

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

test("without the full max, when only the max is asked for: whatever is lost of either, in both looks", function()
    local s = fresh({ player_numbers = "current_max" })
    ui.display = { x = 1920, y = 1080 }
    draw(hud(), vitals(), s)
    eq(joined(), "3 031 / 3 031|1 202 / 1 300", "no brackets")
    local hp = texts()[1]
    near(hp.x + width(hp.text, hp.px), 669.8 + 780, 0.5, "still at the bar's right end")
    near(PlayerNumbers.box().x0, hp.x, 1e-9, "the box is the text's")
    draw(hud(), vitals({ sp_max = 1250 }), s)
    eq(joined(), "3 031 / 3 031|1 202 / 1 250", "nor the stamina's")
    s:set("player_numbers", "current_max_full")
    draw(hud(), vitals({ sp_max = 1250 }), s)
    eq(joined(), "3 031 / 3 031 (3 100)|1 202 / 1 250 (1 300)", "asked for: both have them")
end)

test("HP above its bar's right end, stamina below its bar's right end, on 1920 × 1080 and 2560 × 1440", function()
    for _, case in ipairs({ { 1920, 1080, 1, 1 }, { 2560, 1440, 1, 1 }, { 2560, 1440, 1.18, 1 },
                            { 1920, 1080, 1.5, 2 } }) do
        local dw, dh, scale, size = case[1], case[2], case[3], case[4]
        local what = dw .. " × " .. dh .. " at scale " .. scale .. ", size " .. size
        local s = fresh({ scale = scale, enemy_hp_size = size })
        ui.display = { x = dw, y = dh }
        local bars = hud()
        draw(bars, vitals(), s)
        local list = texts()
        eq(#list, 2, "two texts at " .. what)
        local hp, sp = list[1], list[2]
        eq(hp.text, "3 031 / 3 031 (3 100)", "the HP at " .. what)
        eq(sp.text, "1 202 / 1 300", "the stamina at " .. what)
        local px = 15 * scale * size
        near(hp.px, px, 1e-9, "the enemy numbers' 15 px × scale × enemy_hp_size at " .. what)
        near(sp.px, px, 1e-9, "the stamina's too at " .. what)
        -- a bar's left end lands at x × W / 1920, its top at y × H / 1080; its width and height × H / 1080
        local unit = dh / 1080
        local hp_right = bars.hp.x * dw / 1920 + bars.hp.width * unit
        local hp_top = bars.hp.y * unit
        near(hp.x + width(hp.text, px), hp_right, 0.5, "the HP text's right edge at its bar's right end at " .. what)
        near(hp.y + px, hp_top - 3 * scale, 0.5, "its bottom 3 px × scale above the bar's top at " .. what)
        local sp_right = bars.sp.x * dw / 1920 + bars.sp.width * unit
        local sp_bottom = (bars.sp.y + bars.sp.height) * unit
        near(sp.x + width(sp.text, px), sp_right, 0.5, "the stamina text's right edge at its bar's right end at "
            .. what)
        near(sp.y, sp_bottom + 3 * scale, 0.5, "its top 3 px × scale below the bar's bottom at " .. what)
        for _, c in ipairs(list) do
            eq(c.x, math.floor(c.x), "a whole pixel"); eq(c.y, math.floor(c.y), "a whole pixel")
            eq(c.layer, "background", "on the background list: under every window")
        end
    end
    -- on 2560 × 1440: the HP bar ends at about 1933 px (its 780 units are the 1040 px of a screenshot)
    local s = fresh()
    ui.display = { x = 2560, y = 1440 }
    draw(hud(), vitals(), s)
    local hp = texts()[1]
    eq(hp.px, 20, "15 px × 1440 / 1080: the size follows the display")
    near(hp.x + width(hp.text, 20), 669.8 * 2560 / 1920 + 1040, 0.5, "the right end at 893 + 1040 px")
    near(hp.y + 20, 1010 * 1440 / 1080 - 4, 0.5, "the bottom 4 px over the bar's top, 1343 px")
    -- the size read each frame: a longer HP bar (a higher max HP) moves the HP text, not the stamina's
    local bars = hud()
    bars.hp.width = 806
    local sp_x = texts()[2].x
    draw(bars, vitals(), s)
    near(texts()[1].x + width(texts()[1].text, 20), 669.8 * 2560 / 1920 + 806 * 1440 / 1080, 0.5, "the new end")
    eq(texts()[2].x, sp_x, "the stamina text stays")
end)

test("box: where the HP text was drawn, for what stands beside it; font_px: its size", function()
    local s = fresh({ scale = 1.18, enemy_hp_size = 1.5 })
    ui.display = { x = 2560, y = 1440 }
    eq(PlayerNumbers.box(), nil, "nothing drawn yet")
    draw(hud(), vitals(), s)
    local hp, b = texts()[1], PlayerNumbers.box()
    eq(b.x0, hp.x, "its left"); eq(b.y0, hp.y, "its top")
    near(b.x1, hp.x + width(hp.text, hp.px), 1e-6, "its right"); near(b.y1, hp.y + hp.px, 1e-6, "its bottom")
    eq(PlayerNumbers.font_px(s), hp.px, "the size")
    local bars = hud()
    bars.hp = nil
    draw(bars, vitals(), s)
    eq(#texts(), 1, "the stamina alone"); eq(PlayerNumbers.box(), nil, "no HP text: no box")
    draw(hud(), vitals(), s)
    eq(PlayerNumbers.box() ~= nil, true, "there again")
    PlayerNumbers.draw(nil, vitals(), s)
    eq(PlayerNumbers.box(), nil, "not kept from the frame before")
end)

test("in the enemy numbers' fixed look: beige over black outline copies over a black shadow, whatever the meter's look",
    function()
    local s = fresh()
    draw(hud(), vitals(), s)
    local calls = ui.calls_of("add_text")
    eq(#calls, 20, "for each text the shadow, eight outline copies, the text")
    for k = 0, 1 do
        local text = calls[k * 10 + 10]
        eq(text.col, BEIGE, "the text in the pawn names' beige")
        eq(text.col, EnemyBars.COLORS.text, "the enemy numbers' colour")
        local shadow = calls[k * 10 + 1]
        eq(shadow.col, SHADOW, "a black shadow"); eq(shadow.text, text.text, "the text again")
        eq(shadow.x - text.x, 2, "2 px right"); eq(shadow.y - text.y, 2, "2 px down")
        for i = 2, 9 do
            local c = calls[k * 10 + i]
            eq(c.col, OUTLINE, "black outline copies")
            eq(math.max(math.abs(c.x - text.x), math.abs(c.y - text.y)), 1, "one px off")
        end
    end
    eq(#ui.calls_of("add_rect_filled"), 0, "no backdrop, no plate")
    local function frame_of(over)
        draw(hud(), vitals(), fresh(over))
        local out = {}
        for _, c in ipairs(ui.calls_of("add_text")) do
            out[#out + 1] = string.format("%s,%s,%x,%s,%s", c.x, c.y, c.col, c.text, c.px)
        end
        return table.concat(out, "|") .. "|" .. #ui.calls_of("add_rect_filled")
    end
    local base = frame_of({})
    for _, over in ipairs({ { shadow = 0 }, { outline = false }, { halo = true, opacity = 1 },
                            { enemy_hp_numbers = "off", boss_hp_numbers = "off" } }) do
        eq(frame_of(over), base, "the same with another look of the meter or the enemy numbers off")
    end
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
    -- neither: not even an imgui call
    for _, case in ipairs({ { {}, vitals(), "no bars" }, { hud(), {}, "no numbers" },
                            { { hp = hud().hp }, vitals({ none = "hp" }), "the HP bar without its numbers" } }) do
        draw(case[1], case[2], s)
        eq(#ui.calls, 0, case[3] .. ": no imgui call")
    end
end)

test("faded in with the HUD: the bars' alpha on the text, its outline and its shadow; at 0 nothing at all", function()
    local s = fresh()
    -- the frame as drawn: each add_text's place, text, size and (unless no_col) colour
    local function frame_of(alpha, no_col)
        local bars = hud()
        bars.alpha = alpha
        draw(bars, vitals(), s)
        local out = {}
        for _, c in ipairs(ui.calls_of("add_text")) do
            out[#out + 1] = string.format("%s,%s,%s,%s", c.x, c.y, c.text, c.px)
                .. (no_col and "" or string.format(",%x", c.col))
        end
        return table.concat(out, "|")
    end
    local full = frame_of(nil)
    -- half way in: every colour at half its alpha, in the same places
    local bars = hud()
    bars.alpha = 0.5
    draw(bars, vitals(), s)
    local calls = ui.calls_of("add_text")
    eq(#calls, 20, "both texts, each with its shadow and outline copies")
    for k = 0, 1 do
        eq(calls[k * 10 + 10].col, 0x80B2DBEA, "the beige at half its alpha")
        eq(calls[k * 10 + 1].col, 0x56000000, "the shadow at half its 0xAB")
        for i = 2, 9 do eq(calls[k * 10 + i].col, 0x80000000, "the outline at half") end
    end
    eq(frame_of(0.5, true), frame_of(nil, true), "the same places, texts and sizes")
    -- the probe's 0.484949 on the black of a wake-up: 124 of 255
    frame_of(0.484949)
    eq(texts()[1] == nil, true, "not in the full beige")
    eq(ui.calls_of("add_text")[10].col, 0x7CB2DBEA, "the beige at 0x7C")
    -- 1, and an alpha that is not a number between 0 and 1: as without one
    for _, a in ipairs({ 1, 1.5, "0.5", 0 / 0, {} }) do
        eq(frame_of(a), full, "alpha " .. tostring(a) .. ": as drawn without one")
    end
    -- 0 or below: nothing, not even an imgui call
    for _, a in ipairs({ 0, -0.3 }) do
        frame_of(a)
        eq(#ui.calls, 0, "alpha " .. a .. ": no imgui call")
    end
end)

test("draw never raises and stays balanced; a missing imgui call is named, not tried again until reset", function()
    local s = fresh()
    local add_text = ui.draw_list.add_text
    ui.draw_list.add_text = function() error("draw list broke") end
    ui.clear_calls()
    local err = PlayerNumbers.draw(hud(), vitals(), s)
    eq(type(err), "string", "the error comes back")
    eq(ui.balanced(), true, "the font size popped again")
    ui.draw_list.add_text = add_text
    -- junk: nothing raises, nothing is drawn
    ui.clear_calls()
    for _, case in ipairs({ { nil, vitals(), s }, { 5, vitals(), s }, { hud(), nil, s }, { hud(), "x", s },
                            { { hp = 5, sp = "x" }, vitals(), s }, { { hp = { x = "a", y = 1, width = 2, height = 3 } },
                              vitals(), s } }) do
        eq(PlayerNumbers.draw(case[1], case[2], case[3]), nil, "junk: nothing, no error")
    end
    eq(type(PlayerNumbers.draw(hud(), vitals(), nil)), "string", "no settings")
    eq(type(PlayerNumbers.draw(hud(), vitals(), { values = { scale = "big", enemy_hp_size = 1 } })), "string",
        "a scale that is not a number")
    eq(ui.balanced(), true, "balanced")
    eq(#ui.calls_of("add_text"), 0, "nothing drawn")
    for _, name in ipairs({ "get_display_size", "get_background_draw_list" }) do
        local fn = imgui[name]
        imgui[name] = nil
        draw(hud(), vitals(), s)
        eq(#ui.calls_of("add_text"), 0, "no " .. name .. ": nothing")
        imgui[name] = fn
        draw(hud(), vitals(), s)
        eq(#texts(), 0, name .. " is not tried again")
        eq(table.concat(PlayerNumbers.missing(), ","), name, "and named")
        PlayerNumbers.reset()
        draw(hud(), vitals(), s)
        eq(#texts(), 2, "until reset")
    end
end)

-- When the game draws the mod ---------------------------------------------------------------------------

test("native: both numbers once, as all texts over the scene, by their bars, faded with the HUD", function()
    local s = fresh({ scale = 1.8 })
    local rec = require("stubs/native").install()
    local ok, err = pcall(function()
        local bars = hud()
        bars.alpha = 0.5
        ui.display = { x = 3440, y = 1440 }
        draw(bars, vitals(), s)
        eq(#rec.calls, 2, "a call a text")
        local hp, sp = rec.calls[1], rec.calls[2]
        eq(hp.text, "3 031 / 3 031 (3 100)", "the HP"); eq(sp.text, "1 202 / 1 300", "the stamina")
        for _, c in ipairs(rec.calls) do
            eq(c.fn, "number", "its digits in cells"); eq(c.style, "scene", "style")
            eq(c.layer, "back", "the background list")
            eq(c.color, 0xFFF3FBFF, "warm white"); eq(c.alpha, 0.5 * 0.6, "as dense as the hints, faded with the HUD")
            near(c.px * 1.2, 18 * 1.8, 1e-9, "18 px × the scale high in the game's font")
            local right = 669.8 * 3440 / 1920 + 780 * 1440 / 1080
            near(c.x + utf8.len(c.text) * c.px / 2, right, 0.5, "its right edge at the bar's right end")
        end
        near(hp.y + hp.px, 1010 * 1440 / 1080 - 0.4 * hp.px, 0.5, "above the HP bar")
        near(sp.y, (1026.6 + 6) * 1440 / 1080 + 0.4 * sp.px, 0.5, "under the stamina bar")
        eq(#ui.calls_of("add_text"), 0, "nothing from imgui")
        -- nothing to say, and numbers of any size
        rec.clear()
        for _, case in ipairs({ { nil, vitals() }, { hud(), nil }, { {}, vitals() }, { hud(), vitals({ none = "hp" }) },
            { hud(), { hp = 1e18, hp_max = 0, hp_full = -1e18, sp = 0, sp_max = 0, sp_full = 0 } } }) do
            eq(PlayerNumbers.draw(case[1], case[2], s), nil, "nothing raises")
        end
        eq(#rec.calls, 1 + 2, "the stamina alone, then both")
        eq(ui.balanced(), true, "balanced")
    end)
    rec.remove()
    if not ok then error(err, 0) end
end)

local DISPLAYS = { { 1280, 720 }, { 1280, 800 }, { 1600, 900 }, { 1920, 1080 }, { 1920, 1200 }, { 2560, 1440 },
    { 3440, 1440 }, { 3840, 2160 }, { 5120, 1440 } }

-- fn(rec) while the game draws the mod, its texts about as wide as in the game's font.
local function natively(fn)
    local rec = require("stubs/native").install()
    rec.width = require("window_bounds").width
    local ok, err = pcall(fn, rec)
    rec.remove()
    if not ok then error(err, 0) end
end

-- One native frame on the display d: the HP text's call and the stamina's.
local function native_frame(rec, d, over, v, sign, bars)
    local s = fresh(over)
    s.values.scale_by_display = true
    ui.display = { x = d[1], y = d[2] }
    rec.clear()
    eq(PlayerNumbers.draw(bars or hud(), v or vitals(), s, sign), nil, "no error")
    return rec.calls[1], rec.calls[2], s
end

test("native: at 100 % the size of the game's control hints and of the numbers over enemies, and their opacity",
    function()
    natively(function(rec)
        for _, d in ipairs(DISPLAYS) do
            local what, f = d[1] .. "x" .. d[2], math.min(d[1] / 1920, d[2] / 1080)
            for _, size in ipairs({ 0.5, 1, 1.5 }) do
                local hp, sp, s = native_frame(rec, d, { enemy_hp_size = size })
                near(hp.px * 1.2, 18 * size * f, 1e-9, what .. ": the HP at " .. size)
                near(sp.px, hp.px, 1e-9, what .. ": the stamina as large")
                eq(PlayerNumbers.font_px(s), hp.px, "font_px")
                eq(PlayerNumbers.box().px, hp.px, "and in the box")
                eq(hp.alpha, 0.6, "60 % opaque"); eq(sp.alpha, 0.6, "both")
                eq(EnemyBars.draw({ { x = 960, y = 540, hp = 5, full = 10 } }, s), nil, "no error")
                near(rec.calls[3].px, hp.px, 1e-9, what .. ": as over an enemy at " .. size)
            end
        end
    end)
end)

test("native: clear of the bars, of the subtitles over them and of the display's edge, at every size", function()
    -- of the recorded 3440 x 1440 frames, in GUI units: where the letters of the subtitles' last line end; of a text's
    -- px: how far over the asked top the brackets begin and how far under it they end
    local SUBTITLES, TOP, BOTTOM = 1301 / 1440 * 1080, 0.04, 1.22
    natively(function(rec)
        for _, d in ipairs(DISPLAYS) do
            local unit, bars, sizes = d[2] / 1080, hud(), {}
            for _, scale in ipairs({ 0.5, 1, 2 }) do
                for _, size in ipairs({ 0.5, 1, 1.5, 3 }) do
                    local what = string.format("%dx%d, %g x %g", d[1], d[2], scale, size)
                    local hp, sp = native_frame(rec, d, { scale = scale, enemy_hp_size = size })
                    eq(hp.y - TOP * hp.px > SUBTITLES * unit, true, what .. ": the HP under the subtitles")
                    eq(hp.y + BOTTOM * hp.px < bars.hp.y * unit, true, what .. ": and over its bar")
                    eq(sp.y - TOP * sp.px > (bars.sp.y + bars.sp.height) * unit, true, what .. ": the stamina under")
                    eq(sp.y + BOTTOM * sp.px < d[2], true, what .. ": and inside the display")
                    sizes[scale * size] = hp.px
                end
            end
            eq(sizes[3] > sizes[1.5] and sizes[1.5] > sizes[1], true, "the setting still makes them larger")
            eq(sizes[6], sizes[3], "until there is no more room")
        end
        -- at 100 % the HP stands on the line of the game's signs over the bar (y 996)
        local hp = native_frame(rec, { 3440, 1440 })
        near(hp.y + 0.485 * hp.px, 996 * 1440 / 1080, 1, "the digits' middle")
    end)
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

test("native: without the full max the texts are shorter and get smaller only beside a longer row of signs",
    function()
    natively(function(rec)
        local whole, smaller = PlayerNumbers.text(3100, 3100, 3100), 0
        for _, d in ipairs(DISPLAYS) do
            for _, width_of in ipairs({ 390, 480, 711 }) do
                for n = 0, 20 do
                    local bars, sign, room = row_of(n, width_of, d)
                    local hp, sp, s = native_frame(rec, d, { player_numbers = "current_max" }, nil, sign, bars)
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
end)

test("native: beside a long row of signs a little smaller, then without the brackets, then smaller, but to be read",
    function()
    natively(function(rec)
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
                            return native_frame(rec, d, { enemy_hp_size = size }, v, sign, bars)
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
            local hp = native_frame(rec, { 1920, 1080 }, nil, nil, sign)
            near(hp.px, 15, 1e-9, "no place of a sign: as without one")
            eq(hp.text:find("(", 1, true) ~= nil, true, "with the brackets")
        end
    end)
end)

test("imgui's look does not go by the signs: the same calls with a row as without one", function()
    local s = fresh()
    local function calls(sign)
        local out = {}
        ui.clear_calls()
        eq(PlayerNumbers.draw(hud(), vitals(), s, sign), nil, "no error")
        for _, c in ipairs(ui.calls) do
            out[#out + 1] = string.format("%s %s %s %s %s %s", c.fn, c.text, c.px, c.x, c.y, c.col)
        end
        return table.concat(out, "\n")
    end
    local without = calls(nil)
    eq(#texts(), 2, "both are there"); eq(calls({ x = 1400, y = 996 }), without, "beside a long row")
end)

test("a call found missing under one renderer is tried again under the other", function()
    local s = fresh()
    local get = imgui.get_display_size
    imgui.get_display_size = nil
    draw(hud(), vitals(), s)
    imgui.get_display_size = get
    local rec = require("stubs/native").install()
    local ok, err = pcall(function()
        draw(hud(), vitals(), s)
        eq(#rec.calls, 2, "native: drawn")
        eq(#PlayerNumbers.missing(), 0, "nothing missing")
    end)
    rec.remove()
    if not ok then error(err, 0) end
end)

i18n.set("en")
T.finish()
