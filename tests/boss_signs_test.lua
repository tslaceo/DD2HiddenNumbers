package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local ui = require("stubs/ui").install()
local Native = require("stubs/native")
local i18n = require("DD2DamageMeter/i18n")
local Settings = require("DD2DamageMeter/settings")
local Journal = require("DD2DamageMeter/journal")
local Skin = require("DD2DamageMeter/native/skin")
local EnemyPlate = require("DD2DamageMeter/ui/enemy_plate")
local BuildupBars = require("DD2DamageMeter/ui/buildup_bars")
local BossSigns = require("DD2DamageMeter/ui/boss_signs")

-- The boss bar as game/gauges.lua gives it on a 16:9 display. At 2560 × 1440, the mock's height, it lies from 752 to
-- 1786.67 with its middle at 146; its light, whose base reaches 2 units further out, from LEFT to RIGHT: the mock's
-- 1030 px.
local BAR = { x = 564, y = 109.5, width = 776 }
local MOCK = { x = 2560, y = 1440 }
local LEFT, RIGHT = 752 + 8 / 3, 752 + 776 * 4 / 3 - 8 / 3

local GREEN, RED, WORDS = 0xFF8ADB9F, 0xFF7C86E8, 0xB3F0FBFF

local FIRE_SPOT, FIRE, ICE = { jt = "Fire", mult = 2, spot = true }, { jt = "Fire", mult = 1.5 },
    { jt = "Ice", mult = 1.4 }
local SLASH, THUNDER = { jt = "Slash", mult = 0.4 }, { jt = "Thunder", mult = 0.3 }
local FAINT = { id = 3, name = "Faint", share = 0.82 }

local function signs(weak, resist, status)
    return { weak = weak or {}, resist = resist or {}, status = status }
end

local function fresh(over, display)
    ui.reset()
    ui.display = display or MOCK
    BossSigns.reset()
    i18n.set("ru")
    local saved = over or {}
    return Settings.load({ read = function() return saved end, write = function(t) saved = t end })
end

-- fn(rec) while the game draws the mod; imgui draws again after it, also after an error.
local function natively(fn)
    local rec = Native.install()
    local ok, err = pcall(fn, rec)
    rec.remove()
    if not ok then error(err, 0) end
end

local function text_width(s, px) return utf8.len(s) * px * 0.5 end

-- What the row shows, from the left: { what, x0, x1, y0, y1, call }, `what` a sign's name in <>, a text, or "=" for the
-- status's gauge. The signs only asked for (a colour of no alpha: nothing is seen) are left out.
local function seen_native(rec)
    local out = {}
    for _, c in ipairs(rec.calls) do
        if c.fn == "icon" then
            if c.color >> 24 ~= 0 then
                eq(c.drawn, true, "a sign the skin does not have was drawn: " .. c.name)
                out[#out + 1] = { "<" .. c.name .. ">", c.x, c.x + c.size, c.y, c.y + c.size, c }
            end
        elseif c.fn == "text" then
            out[#out + 1] = { c.text, c.x, c.x + text_width(c.text, c.px), c.y, c.y + c.px, c }
        elseif c.fn == "gauge" then
            out[#out + 1] = { "=", c.x, c.x + c.w, c.y, c.y + c.h, c }
        else
            error("unexpected call: " .. c.fn)
        end
    end
    table.sort(out, function(a, b) return a[2] < b[2] end)
    return out
end

-- The same of imgui's: each text once (its copy over the shadow and the outline), the gauge's track.
local function seen_imgui()
    local out, st = {}, require("DD2DamageMeter/ui/scene_text").COLORS
    for _, c in ipairs(ui.calls) do
        if c.fn == "add_text" and c.col ~= st.shadow and c.col ~= st.outline then
            out[#out + 1] = { c.text, c.x, c.x + utf8.len(c.text) * ui.char_w * c.px / 14, c.y, c.y + c.px, c }
        elseif c.fn == "add_rect_filled" and c.col == BuildupBars.COLORS.track then
            out[#out + 1] = { "=", c.x0, c.x1, c.y0, c.y1, c }
        end
    end
    table.sort(out, function(a, b) return a[2] < b[2] end)
    return out
end

local function told(seen)
    local out = {}
    for _, s in ipairs(seen) do out[#out + 1] = s[1]:match("^%s*(.-)%s*$") end
    return table.concat(out, " ")
end

local function draw(what, bar, s)
    ui.clear_calls()
    local err = BossSigns.draw(what, bar, s)
    if err then error("draw failed: " .. err, 2) end
    eq(ui.balanced(), true, "stacks balanced")
end

-- as the game draws it ---------------------------------------------------------------------------------------

test("native: the mock's row at the mock's size, to the pixel", function()
    local s = fresh()
    natively(function(rec)
        draw(signs({ { jt = "Thunder", mult = 2, spot = true } }, { { jt = "Fire", mult = 0.5 } }, FAINT), BAR, s)
        local seen = seen_native(rec)
        eq(told(seen), "<Thunder> в слабое место <Fire> не берёт <Faint> =", "from the left")
        for _, c in ipairs(rec.calls) do eq(c.layer, "back", "on the background list") end
        local thunder, spot, fire, wasted, faint, gauge = seen[1][6], seen[2][6], seen[3][6], seen[4][6], seen[5][6],
            seen[6][6]
        -- show_light.lua: bx - 6, y - 25, 50 px; bx + 50; x1 + 34; x1 + 90; bx + bw - 288; bx + bw - 226, 226 px
        near(thunder.x, LEFT - 6, 0.01, "its empty edge outside the bar's end"); near(thunder.y, 187, 0.01, "top")
        near(thunder.size, 50, 1e-9, "50 px"); eq(thunder.color, GREEN, "green")
        near(spot.x, LEFT + 50, 0.01, "the words"); near(spot.px * Skin.FONT_K, 26, 1e-9, "26 px in the game's font")
        near(spot.y + 0.485 * spot.px, 212, 0.01, "on the signs' middle")
        eq(spot.color, WORDS, "dimmer than white"); eq(spot.style, "hud", "the HUD's style")
        near(fire.x, seen[2][3] + 34, 0.01, "the next sign after the words"); eq(fire.color, RED, "red")
        near(wasted.x, seen[2][3] + 90, 0.01, "its words"); eq(wasted.color, WORDS, "as the others")
        near(faint.x, RIGHT - 288, 0.01, "the status's sign"); near(faint.y, 187, 0.01, "level with the others")
        near(gauge.x, RIGHT - 226, 0.01, "its gauge"); near(gauge.w, 226, 1e-9, "226 px")
        near(gauge.y + gauge.h / 2, 212, 0.01, "on the same middle")
        near(gauge.h / Skin.GAUGE.HEIGHT, 4 / 3, 1e-9, "u")
        eq(gauge.share, 0.82, "its share"); eq(gauge.color, BuildupBars.color_of("Faint"), "in the status's colour")
        eq(#ui.calls_of("add_text") + #ui.calls_of("add_rect_filled"), 0, "nothing from imgui")
    end)
end)

test("native: under the segment marks, at each size and height", function()
    for _, display in ipairs({ { x = 1920, y = 1080 }, MOCK, { x = 3840, y = 2160 }, { x = 3440, y = 1440 } }) do
        for _, size in ipairs({ 0.5, 1, 3 }) do
            local s = fresh({ enemy_plate_size = size }, display)
            natively(function(rec)
                draw(signs({ FIRE }, nil, FAINT), BAR, s)
                local seen, k = seen_native(rec), display.y / 1440
                near(seen[1][5] - seen[1][4], 50 * k * size, 1e-6, "the sign grows with the height and the setting")
                local marks = (109.5 + BuildupBars.MARKS_BELOW) * display.y / 1080
                near(seen[1][4], marks + 17 * k, 1e-6, "its top as far under the marks as in the mock")
            end)
        end
    end
end)

test("native: the row does not grow with the meter's scale", function()
    local function first(scale)
        local size
        local s = fresh({ scale = scale })
        natively(function(rec)
            draw(signs({ FIRE }), BAR, s)
            size = seen_native(rec)[1][6].size
        end)
        return size
    end
    eq(first(2), first(1), "sized by the display's height and its own setting alone")
end)

test("native: «в слабое место» only after what is weak there; signs of one meaning share the words", function()
    local s = fresh()
    natively(function(rec)
        local function row(weak, resist)
            rec.clear()
            draw(signs(weak, resist), BAR, s)
            return told(seen_native(rec))
        end
        eq(row({ FIRE }), "<Fire>", "the whole body: the sign alone")
        eq(row({ FIRE, ICE }), "<Fire> <Ice>", "two")
        local ice_spot = { jt = "Ice", mult = 1.4, spot = true }
        eq(row({ FIRE_SPOT, ice_spot }), "<Fire> <Ice> в слабое место", "both there: the words once")
        eq(row({ FIRE_SPOT, ICE }), "<Fire> в слабое место <Ice>", "the second one anywhere: after the words")
        eq(row({ FIRE, ice_spot }), "<Fire> <Ice> в слабое место", "the second one there")
        local seen = seen_native(rec)
        near(seen[2][2] - seen[1][3], 34, 0.01, "stands apart from the first: the words are not that one's")
        eq(row({ FIRE, ICE }), "<Fire> <Ice>", "of one meaning")
        seen = seen_native(rec)
        near(seen[2][2] - seen[1][3], 0, 0.01, "side by side")
        eq(row({}, { THUNDER, { jt = "Light", mult = 0.5 } }), "<Thunder> <Light> не берёт", "two wasted: once too")
        near(seen_native(rec)[1][2], LEFT - 6, 0.01, "nothing weak: they begin the row")
    end)
end)

test("native: the word stands where the skin or the game has no sign, in the sign's colour", function()
    local s = fresh()
    natively(function(rec)
        draw(signs({ { jt = "Blow", mult = 1.5 }, FIRE }, { SLASH, { jt = "Magic", mult = 0.5 } },
            { id = 13, name = "Electric", share = 0.5 }), BAR, s)
        local seen = seen_native(rec)
        eq(told(seen), "Дробящий <Fire> Режущий · Магия не берёт Электричество =", "words and a sign")
        eq(seen[1][6].color, GREEN, "a weakness is green"); eq(seen[3][6].color, RED, "a resistance red")
        near(seen[1][2], LEFT, 0.01, "a word has no empty edge")
        near(seen[1][6].px * Skin.FONT_K, 26, 1e-9, "as large as the words")
        near(seen[7][3], RIGHT - 226 - 12, 0.01, "the status's word up to its gauge")
        -- the sheet of signs was not found in the game: every sign is a word
        rec.icons.Fire, rec.icons.Faint = false, false
        rec.clear()
        draw(signs({ FIRE }, nil, FAINT), BAR, s)
        eq(told(seen_native(rec)), "Огонь Обморок =", "words alone")
    end)
end)

test("native: what the canvas is only asked for leaves nothing on it", function()
    local canvas = require("DD2DamageMeter/native/canvas").new({ px = function() return 16 end,
        epoch = function() return 0 end, width = function(c) return utf8.len(c) * 0.5 end })
    canvas:begin(1440)
    eq(canvas.back:icon("Fire", 0, 0, 50, 0), true, "it has the sign")
    eq(canvas.back:icon("Slash", 0, 0, 50, 0), false, "it does not")
    eq(canvas.back.buf.n, 0, "nothing taken down")
    canvas.back:icon("Faint", 0, 0, 50, GREEN)
    eq(canvas.back.buf.n, 1, "a sign with a colour is")
    canvas.back:icon("Fire", 0, 0, 50, GREEN)
    eq(canvas.back.buf.n, 3, "an element's and its corner")
end)

test("each status by its sign or word, in its colour; an unclear one marked, an unnamed one by its number", function()
    local s = fresh()
    natively(function(rec)
        for _, st in ipairs(Journal.STATUSES) do
            rec.clear()
            draw(signs(nil, nil, { id = 1, name = st.name, share = 0.5 }), BAR, s)
            local seen = seen_native(rec)
            eq(#seen, 2, st.name .. ": its sign or word, and its gauge")
            local word = Journal.mark_unclear(st.name, i18n.t("status_" .. st.name))
            eq(seen[1][1], Skin.icon(st.name) and "<" .. st.name .. ">" or word, st.name)
            eq(seen[2][6].color, BuildupBars.color_of(st.name), st.name .. ": the gauge's colour")
        end
        rec.clear()
        draw(signs(nil, nil, { id = 42, share = 0.5 }), BAR, s)
        eq(told(seen_native(rec)), "42 =", "the game has no name for it")
    end)
end)

-- as imgui draws it ------------------------------------------------------------------------------------------

test("imgui: words in place of the signs, in the look of the numbers over the scene, a thin bar", function()
    local s = fresh()
    draw(signs({ FIRE_SPOT }, { THUNDER }, FAINT), BAR, s)
    local seen = seen_imgui()
    eq(told(seen), "Огонь в слабое место Молния не берёт Обморок =", "from the left")
    local C = EnemyPlate.COLORS
    eq(seen[1][6].col, C.weak, "the plate's green"); eq(seen[3][6].col, C.resist, "its red")
    eq(seen[2][6].col, BuildupBars.COLORS.text, "the words in the numbers' beige")
    eq(seen[5][6].col, BuildupBars.color_of("Faint"), "the status in its colour")
    for _, c in ipairs(ui.calls) do
        if c.fn == "add_text" or c.fn == "add_rect_filled" then eq(c.layer, "background", "on the background list") end
    end
    eq(#ui.calls_of("add_text"), 5 * 10, "each text with its shadow and outline")
    near(seen[1][6].px, 26, 1e-9, "26 px")
    near((seen[1][4] + seen[1][5]) / 2, 212, 1, "on the same middle as the signs")
    near((seen[6][4] + seen[6][5]) / 2, 212, 1, "the bar too")
    local fill
    for _, c in ipairs(ui.calls_of("add_rect_filled")) do
        if c.col == BuildupBars.color_of("Faint") then fill = c end
    end
    eq(fill.x0, seen[6][2], "filled from its left"); near(fill.x1 - fill.x0, 226 * 0.82, 1, "by its share")
    -- a status that has just begun or is just over: the track alone
    draw(signs(nil, nil, { id = 3, name = "Faint", share = 0 }), BAR, s)
    eq(#ui.calls_of("add_rect_filled"), 1, "no fill at 0")
end)

test("imgui: two wasted types share the words, a dot between them", function()
    local s = fresh()
    draw(signs(nil, { SLASH, THUNDER }), BAR, s)
    eq(told(seen_imgui()), "Режущий · Молния не берёт", "as one list")
    i18n.set("en")
    draw(signs({ FIRE_SPOT }, { SLASH }), BAR, s)
    eq(told(seen_imgui()), "Fire on the weak spot Slash resisted", "English")
    i18n.set("ru")
end)

-- the room ---------------------------------------------------------------------------------------------------

local WORD_WEAK, WORD_WASTED = "в слабое место", "не берёт"

-- What of the row is there: the words, the second signs, resist, weak.
local function parts(seen)
    local n = { weak = 0, resist = 0, words = 0 }
    for _, s in ipairs(seen) do
        local c = s[6]
        local color = c.color or c.col
        if s[1] == WORD_WEAK or s[1] == WORD_WASTED then n.words = n.words + 1
        elseif s[1] ~= " · " and (color == GREEN or color == EnemyPlate.COLORS.weak) then n.weak = n.weak + 1
        elseif s[1] ~= " · " and (color == RED or color == EnemyPlate.COLORS.resist) then n.resist = n.resist + 1 end
    end
    return string.format("%d weak, %d resist, %d words", n.weak, n.resist, n.words)
end

test("too narrow: the words go first, then the second signs, then resist, then the rest; the status stays", function()
    local ORDER = { "2 weak, 2 resist, 2 words", "2 weak, 2 resist, 0 words", "1 weak, 1 resist, 0 words",
        "1 weak, 0 resist, 0 words", "0 weak, 0 resist, 0 words" }
    local what = signs({ FIRE_SPOT, { jt = "Ice", mult = 1.5, spot = true } },
        { THUNDER, { jt = "Light", mult = 0.5 } }, FAINT)
    local function narrowing(name, get)
        local met, last = {}, nil
        for width = 1400, 150, -1 do
            local seen = get({ x = 564, y = 109.5, width = width })
            eq(seen[#seen][1], "=", name .. ": the status stays at " .. width)
            local now = parts(seen)
            if now ~= last then met[#met + 1], last = now, now end
        end
        eq(table.concat(met, " / "), table.concat(ORDER, " / "), name)
    end
    local s = fresh()
    natively(function(rec)
        narrowing("native", function(bar)
            rec.clear()
            draw(what, bar, s)
            return seen_native(rec)
        end)
    end)
    s = fresh()
    narrowing("imgui", function(bar)
        draw(what, bar, s)
        return seen_imgui()
    end)
end)

test("nothing overlaps and nothing leaves the bar's ends: every size, display, language and long word", function()
    local WEAK = { {}, { FIRE }, { { jt = "Blow", mult = 2, spot = true }, { jt = "Slash", mult = 1.5, spot = true } },
        { { jt = "Shoot", mult = 2 }, FIRE_SPOT } }
    local RESIST = { {}, { SLASH, { jt = "Magic", mult = 0.5 } }, { THUNDER } }
    local STATUS = { false, FAINT, { id = 14, name = "WetElectric", share = 0.3, active = true, remain = 5 },
        { id = 7, name = "VirulentPoison", share = 1 } }
    local checked = 0
    local function check(seen, k, left, right, slack, what)
        for i, s in ipairs(seen) do
            local edge = s[1]:sub(1, 1) == "<" and 6 * k or 0 -- a sign's picture has an empty edge
            eq(s[2] >= left - edge - slack, true, what .. ": left of the bar: " .. s[1])
            eq(s[3] <= right + slack, true, what .. ": right of the bar: " .. s[1])
            local after = seen[i + 1]
            if after then eq(s[3] <= after[2] + slack, true, what .. ": " .. s[1] .. " over " .. after[1]) end
            checked = checked + 1
        end
    end
    for _, display in ipairs({ { x = 1920, y = 1080 }, MOCK, { x = 3840, y = 2160 }, { x = 3440, y = 1440 },
        { x = 2560, y = 1080 } }) do
        local unit = display.y / 1080
        -- where the game has the bar on that display: 665.3 in its GUI space at 3440 × 1440, as read there
        local left = display.x / 2 - 396 * unit
        local bar = { x = left * 1920 / display.x, y = 109.5, width = 776 }
        local right = left + 776 * unit
        for size = 0.5, 3, 0.1 do
            for _, lang in ipairs({ "ru", "en" }) do
                for _, w in ipairs(WEAK) do
                    for _, r in ipairs(RESIST) do
                        for _, st in ipairs(STATUS) do
                            local what = string.format("%dx%d %.1f %s", display.x, display.y, size, lang)
                            local row, k = signs(w, r, st or nil), unit * 0.75 * size
                            local s = { values = { enemy_plate_size = size, scale = 1.8 } }
                            fresh(nil, display)
                            i18n.set(lang)
                            draw(row, bar, s)
                            check(seen_imgui(), k, left, right, 1, what .. " imgui") -- its texts stand on whole pixels
                            natively(function(rec)
                                draw(row, bar, s)
                                check(seen_native(rec), k, left, right, 1e-6, what .. " native")
                            end)
                        end
                    end
                end
            end
        end
    end
    eq(checked > 10000, true, "pieces checked: " .. checked)
    i18n.set("ru")
end)

test("the largest size keeps the first weakness beside the status, in both looks", function()
    local what = signs({ FIRE_SPOT, ICE }, { THUNDER }, { id = 14, name = "WetElectric", share = 0.3 })
    local s = fresh({ enemy_plate_size = 3 })
    draw(what, BAR, s)
    local seen = seen_imgui()
    eq(seen[1][1], "Огонь", "imgui: the weakness")
    eq(seen[#seen - 1][1]:find("^Эл.*…$") ~= nil, true, "the status's long word cut: " .. seen[#seen - 1][1])
    natively(function(rec)
        draw(what, BAR, s)
        eq(seen_native(rec)[1][1], "<Fire>", "native: the weakness")
    end)
    -- alone, the status's word has the whole bar
    draw(signs(nil, nil, { id = 14, name = "WetElectric", share = 0.3 }), BAR, fresh())
    eq(told(seen_imgui()), "Электричество (мокрый) =", "whole at the size of the mock")
end)

-- the module --------------------------------------------------------------------------------------------------

test("nothing to say or no bar: not an imgui call", function()
    local s = fresh()
    for _, w in ipairs({ false, signs() }) do
        draw(w or nil, BAR, s)
        eq(#ui.calls, 0, "nothing to say")
    end
    draw(signs({ FIRE }), nil, s)
    eq(#ui.calls, 0, "no bar")
end)

test("a bar whose place cannot be read: where the game has it", function()
    local s = fresh()
    natively(function(rec)
        draw(signs({ FIRE }, nil, FAINT), {}, s)
        local seen = seen_native(rec)
        near(seen[1][2], 752 + 8 / 3 - 6, 0.01, "from its left end"); eq(#seen, 3, "drawn")
        near(seen[3][3], 1280 + 380 * 4 / 3 - 8 / 3, 0.01, "to its right end")
    end)
end)

test("an error is returned, not raised, and the font is popped", function()
    local s = fresh()
    imgui.push_font_size(20)
    local background = imgui.get_background_draw_list
    imgui.get_background_draw_list = function()
        return setmetatable({}, { __index = function() error("the list is gone") end })
    end
    local err = BossSigns.draw(signs({ FIRE }), BAR, s)
    imgui.get_background_draw_list = background
    eq(type(err), "string", "the message"); eq(err:find("the list is gone", 1, true) ~= nil, true, "of the error")
    eq(#ui.fonts, 1, "its own font popped, not another's")
    imgui.pop_font_size()
    for _, odd in ipairs({ 5, "x", { weak = 3, resist = {}, status = 7 }, { weak = { {} }, resist = { 5 } } }) do
        local e = BossSigns.draw(odd, BAR, s)
        eq(e == nil or type(e) == "string", true, "never raises")
        eq(ui.balanced(), true, "balanced")
    end
    for _, bar in ipairs({ { x = 1e9, y = -1e9, width = 0 }, { x = 0, y = 0, width = -5 },
                           { x = 0, y = 0, width = 3 } }) do
        eq(BossSigns.draw(signs({ FIRE }, { SLASH }, FAINT), bar, s), nil, "an odd bar")
    end
    eq(type(BossSigns.draw(signs({ FIRE }), BAR, nil)), "string", "no settings: an error, not a crash")
end)

test("an imgui call found missing is named, and tried again when the look changes", function()
    local s = fresh()
    local get = imgui.get_display_size
    imgui.get_display_size = nil
    draw(signs({ FIRE }), BAR, s)
    eq(T.str(BossSigns.missing()), "get_display_size", "named")
    imgui.get_display_size = get
    draw(signs({ FIRE }), BAR, s)
    eq(#ui.calls_of("add_text"), 0, "not tried again at once")
    natively(function(rec)
        draw(signs({ FIRE }), BAR, s)
        eq(told(seen_native(rec)), "<Fire>", "native: drawn")
    end)
    BossSigns.reset()
    eq(#BossSigns.missing(), 0, "forgotten by a reset")
end)

i18n.set("en")
T.finish()
