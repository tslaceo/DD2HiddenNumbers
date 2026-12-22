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

local GREEN, RED, WHITE = 0xFF8ADB9F, 0xFF7C86E8, 0xFFF3FBFF

local HEAD, SPOT = { kind = "head", times = 1.5 }, { kind = "spot", times = 2.5 }
local FAINT = { id = 3, name = "Faint", share = 0.82 }

-- What signs_model.lua gives: the place, the elements that work and those that do not (names, or { names, weapon }),
-- the status.
local function signs(place, weak, resist, status)
    local w, r = weak or {}, resist or {}
    if type(w[1]) ~= "table" then w = { w } end
    if type(r[1]) ~= "table" then r = { r } end
    return { place = place or nil, weak = w[1] or {}, weak_weapon = w[2], resist = r[1] or {}, resist_weapon = r[2],
        status = status }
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

-- What the row shows, from the left: { what, x0, x1, y0, y1, call }, `what` a sign's name in <>, a text, "*" for the
-- diamond or "=" for the status's gauge. The signs only asked for (a colour of no alpha: nothing is seen) are left out.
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
        elseif c.fn == "add_quad_filled" then
            out[#out + 1] = { "*", c.points[4].x, c.points[2].x, c.points[1].y, c.points[3].y, c }
        else
            error("unexpected call: " .. c.fn)
        end
    end
    table.sort(out, function(a, b) return a[2] < b[2] end)
    return out
end

-- The same of imgui's: each text once (its copy over the shadow and the outline), the diamond over its outline, the
-- gauge's track.
local function seen_imgui()
    local out, st = {}, require("DD2DamageMeter/ui/scene_text").COLORS
    for _, c in ipairs(ui.calls) do
        if c.fn == "add_text" and c.col ~= st.shadow and c.col ~= st.outline then
            out[#out + 1] = { c.text, c.x, c.x + utf8.len(c.text) * ui.char_w * c.px / 14, c.y, c.y + c.px, c }
        elseif c.fn == "add_rect_filled" and c.col == BuildupBars.COLORS.track then
            out[#out + 1] = { "=", c.x0, c.x1, c.y0, c.y1, c }
        elseif c.fn == "add_quad_filled" and c.col ~= st.outline then
            out[#out + 1] = { "*", c.points[4].x, c.points[2].x, c.points[1].y, c.points[3].y, c }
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

test("native: the row at 1440p, to the pixel", function()
    local s = fresh()
    natively(function(rec)
        draw(signs(HEAD, { "Light" }, { "Thunder" }, FAINT), BAR, s)
        local seen = seen_native(rec)
        eq(told(seen), "* Голова ×1,5 <Light> <Thunder> <Faint> =", "from the left")
        for _, c in ipairs(rec.calls) do eq(c.layer, "back", "on the background list") end
        local place, light, thunder, faint, gauge = seen[2][6], seen[3][6], seen[4][6], seen[5][6], seen[6][6]
        -- the diamond: that of a damage number of this size, the middle of its height that of the text's
        near(seen[1][2], LEFT, 0.01, "the diamond begins at the bar's end"); eq(seen[1][6].color, WHITE, "white")
        near(seen[1][3] - seen[1][2], 2 * 0.336 * place.px, 0.01, "as large as before a damage number")
        near((seen[1][4] + seen[1][5]) / 2, 212, 0.01, "its middle")
        near(place.x, seen[1][3] + 11, 0.01, "the word after it"); eq(place.color, WHITE, "in the same white")
        near(place.px * Skin.FONT_K, 26, 1e-9, "26 px in the game's font"); eq(place.style, "scene", "style")
        near(place.y + 0.485 * place.px, 212, 0.01, "on the signs' middle")
        near(light.x, seen[2][3] + 34, 0.01, "the green sign after it"); near(light.y, 187, 0.01, "top")
        near(light.size, 50, 1e-9, "50 px"); eq(light.color, GREEN, "green")
        near(thunder.x, light.x + 50 + 20, 0.01, "the red one"); eq(thunder.color, RED, "red")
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
                draw(signs(nil, { "Fire" }, nil, FAINT), BAR, s)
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
            draw(signs(nil, { "Fire" }), BAR, s)
            size = seen_native(rec)[1][6].size
        end)
        return size
    end
    eq(first(2), first(1), "sized by the display's height and its own setting alone")
end)

test("the place's words and its number, in both languages", function()
    local s = fresh()
    natively(function(rec)
        local function said(place, lang)
            i18n.set(lang)
            rec.clear()
            draw(signs(place), BAR, s)
            return told(seen_native(rec))
        end
        eq(said(HEAD, "ru"), "* Голова ×1,5", "a head"); eq(said(HEAD, "en"), "* Head ×1.5", "a head")
        eq(said({ kind = "heart", times = 10 }, "ru"), "* Сердце ×10", "the heart, whole")
        eq(said({ kind = "heart", times = 10.0 }, "en"), "* Heart ×10", "the heart, whole")
        eq(said(SPOT, "ru"), "* Слабое место ×2,5", "any other")
        eq(said(SPOT, "en"), "* Weak spot ×2.5", "any other")
        eq(said({ kind = "spot", times = 2.0 }, "ru"), "* Слабое место ×2", "no «,0»")
        i18n.set("ru")
    end)
end)

test("native: the signs without words: green, then red; two of one colour side by side", function()
    local s = fresh()
    natively(function(rec)
        local function row(place, weak, resist)
            rec.clear()
            draw(signs(place, weak, resist), BAR, s)
            return told(seen_native(rec))
        end
        eq(row(nil, { "Thunder", "Light" }, { "Fire", "Ice" }), "<Thunder> <Light> <Fire> <Ice>", "all four")
        local seen = seen_native(rec)
        near(seen[1][2], LEFT - 6, 0.01, "no place: the first begins the row, its empty edge outside the bar's end")
        near(seen[2][2] - seen[1][3], 0, 0.01, "of one colour"); near(seen[4][2] - seen[3][3], 0, 0.01, "of the other")
        near(seen[3][2] - seen[2][3], 20, 0.01, "the red ones a little apart")
        eq(row(nil, nil, { "Fire" }), "<Fire>", "nothing good"); near(seen_native(rec)[1][2], LEFT - 6, 0.01, "there")
        eq(row(SPOT, nil, { "Fire" }), "* Слабое место ×2,5 <Fire>", "the place, then what is bad")
        seen = seen_native(rec)
        near(seen[3][2] - seen[2][3], 34, 0.01, "as far from the place as a green one")
    end)
end)

test("native: a weapon is a word: the good one before the green signs, the bad one after the red ones", function()
    local s = fresh()
    natively(function(rec)
        draw(signs(HEAD, { { "Thunder", "Light" }, "Blow" }, { { "Fire", "Ice" }, "Shoot" }), BAR, s)
        local seen = seen_native(rec)
        eq(told(seen), "* Голова ×1,5 Дробящий <Thunder> <Light> <Fire> <Ice> Стрелковый",
            "the Cyclops in a rage")
        eq(seen[3][6].color, GREEN, "green"); eq(seen[8][6].color, RED, "red")
        near(seen[3][6].px * Skin.FONT_K, 26, 1e-9, "as large as the other words")
        near(seen[3][2] - seen[2][3], 34, 0.01, "after the place")
        near(seen[4][2] - seen[3][3], 12, 0.01, "its signs close to it")
        near(seen[8][2] - seen[7][3], 12, 0.01, "close to its signs")
        rec.clear()
        draw(signs(nil, { {}, "Blow" }, { {}, "Shoot" }), BAR, s)
        seen = seen_native(rec)
        eq(told(seen), "Дробящий Стрелковый", "words alone")
        near(seen[1][2], LEFT, 0.01, "a word has no empty edge")
        near(seen[2][2] - seen[1][3], 34, 0.01, "two words of two colours apart")
        -- the sheet of signs was not found in the game: every sign is a word
        rec.icons.Fire, rec.icons.Faint = false, false
        rec.clear()
        draw(signs(nil, { "Fire", "Ice" }, nil, FAINT), BAR, s)
        eq(told(seen_native(rec)), "Огонь <Ice> Обморок =", "a word for the one not there")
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
            draw(signs(nil, nil, nil, { id = 1, name = st.name, share = 0.5 }), BAR, s)
            local seen = seen_native(rec)
            eq(#seen, 2, st.name .. ": its sign or word, and its gauge")
            local word = Journal.mark_unclear(st.name, i18n.t("status_" .. st.name))
            eq(seen[1][1], Skin.icon(st.name) and "<" .. st.name .. ">" or word, st.name)
            eq(seen[2][6].color, BuildupBars.color_of(st.name), st.name .. ": the gauge's colour")
        end
        rec.clear()
        draw(signs(nil, nil, nil, { id = 42, share = 0.5 }), BAR, s)
        eq(told(seen_native(rec)), "42 =", "the game has no name for it")
    end)
end)

-- as imgui draws it ------------------------------------------------------------------------------------------

test("imgui: words in place of the signs, in the look of the numbers over the scene, a thin bar", function()
    local s = fresh()
    draw(signs(HEAD, { "Fire" }, { "Thunder" }, FAINT), BAR, s)
    local seen = seen_imgui()
    eq(told(seen), "* Голова ×1,5 Огонь Молния Обморок =", "from the left")
    local C = EnemyPlate.COLORS
    eq(seen[1][6].col, BuildupBars.COLORS.text, "the diamond in the numbers' beige")
    eq(seen[2][6].col, BuildupBars.COLORS.text, "and the place's words")
    eq(seen[3][6].col, C.weak, "the plate's green"); eq(seen[4][6].col, C.resist, "its red")
    eq(seen[5][6].col, BuildupBars.color_of("Faint"), "the status in its colour")
    for _, c in ipairs(ui.calls) do
        if c.fn == "add_text" or c.fn == "add_rect_filled" then eq(c.layer, "background", "on the background list") end
    end
    eq(#ui.calls_of("add_text"), 4 * 10, "each text with its shadow and outline")
    eq(#ui.calls_of("add_quad_filled"), 2, "the diamond on a dark one")
    near(seen[2][6].px, 26, 1e-9, "26 px")
    near((seen[1][4] + seen[1][5]) / 2, 212, 1, "the diamond on the same middle as the signs")
    near((seen[2][4] + seen[2][5]) / 2, 212, 1, "the words too"); near((seen[6][4] + seen[6][5]) / 2, 212, 1, "the bar")
    local fill
    for _, c in ipairs(ui.calls_of("add_rect_filled")) do
        if c.col == BuildupBars.color_of("Faint") then fill = c end
    end
    eq(fill.x0, seen[6][2], "filled from its left"); near(fill.x1 - fill.x0, 226 * 0.82, 1, "by its share")
    -- a status that has just begun or is just over: the track alone
    draw(signs(nil, nil, nil, { id = 3, name = "Faint", share = 0 }), BAR, s)
    eq(#ui.calls_of("add_rect_filled"), 1, "no fill at 0")
end)

test("imgui: two words of one colour with a dot between them", function()
    local s = fresh()
    draw(signs(nil, { { "Fire", "Ice" }, "Blow" }, { { "Thunder" }, "Slash" }), BAR, s)
    eq(told(seen_imgui()), "Дробящий · Огонь · Лёд Молния · Режущий", "as two lists")
    i18n.set("en")
    draw(signs(HEAD, { "Fire" }, { { "Ice" }, "Slash" }), BAR, s)
    eq(told(seen_imgui()), "* Head ×1.5 Fire Ice · Slash", "English")
    i18n.set("ru")
end)

test("imgui without quads: the diamond is a square, the call named and not tried again", function()
    local s = fresh()
    local quad = ui.draw_list.add_quad_filled
    ui.draw_list.add_quad_filled = nil
    draw(signs(HEAD), BAR, s)
    ui.draw_list.add_quad_filled = quad
    eq(#ui.calls_of("add_rect_filled"), 2, "a square on a dark one")
    eq(T.str(BossSigns.missing()), "add_quad_filled", "named")
end)

-- the room ---------------------------------------------------------------------------------------------------

-- What of the row is there: "place 2+blow 2-shoot" (place: the word and the number, times: the number alone).
local function parts(seen)
    local place, n, green, red = "", { [GREEN] = 0, [RED] = 0 }, "", ""
    for _, s in ipairs(seen) do
        local c = s[6]
        local color = c.color or c.col
        if color == EnemyPlate.COLORS.weak then color = GREEN end
        if color == EnemyPlate.COLORS.resist then color = RED end
        if s[1] == "Слабое место ×2,5" then place = "place " elseif s[1] == "×2,5" then place = "times "
        elseif s[1] == "Дробящий" then green = "blow"
        elseif s[1] == "Стрелковый" then red = "shoot"
        elseif s[1] ~= " · " and n[color] then n[color] = n[color] + 1 end
    end
    return string.format("%s%d+%s %d-%s", place, n[GREEN], green, n[RED], red)
end

-- fn(name, get) for both looks, get(what, bar) -> what is seen of it.
local function in_both(fn)
    local s = fresh()
    natively(function(rec)
        fn("native", function(what, bar)
            rec.clear()
            draw(what, bar, s)
            return seen_native(rec)
        end)
    end)
    s = fresh()
    fn("imgui", function(what, bar)
        draw(what, bar, s)
        return seen_imgui()
    end)
end

local FULL = { SPOT, { { "Thunder", "Light" }, "Blow" }, { { "Fire", "Ice" }, "Shoot" } }

test("too narrow: the second signs go first, then the weapons, then the red, the green, the place last", function()
    local ORDER = { "place 2+blow 2-shoot", "place 1+blow 1-shoot", "place 1+ 1-", "place 1+ 0-", "place 0+ 0-",
        "times 0+ 0-", "0+ 0-" }
    in_both(function(name, get)
        local met, last = {}, nil
        for width = 1400, 150, -1 do
            local seen = get(signs(FULL[1], FULL[2], FULL[3], FAINT), { x = 564, y = 109.5, width = width })
            eq(seen[#seen][1], "=", name .. ": the status stays at " .. width)
            local now = parts(seen)
            if now ~= last then met[#met + 1], last = now, now end
        end
        eq(table.concat(met, " / "), table.concat(ORDER, " / "), name)
    end)
end)

test("the row is the same with a status, without one and with any other, whatever there is room for", function()
    local STATUSES = { FAINT, { id = 14, name = "WetElectric", share = 0.3 }, { id = 9, name = "Oil", share = 1 },
        { id = 42, share = 0.5 } }
    in_both(function(name, get)
        local cut = 0
        for width = 1400, 150, -7 do
            local bar = { x = 564, y = 109.5, width = width }
            local function row(status)
                local seen, out = get(signs(FULL[1], FULL[2], FULL[3], status), bar), {}
                for i = 1, #seen - (status and 1 or 0) do out[i] = seen[i][1] .. "@" .. seen[i][2] end
                if status and seen[#seen - 1] then
                    local word = seen[#seen - 1][1]
                    if word:find("…", 1, true) then cut = cut + 1 end
                    -- the status's own sign or word is there from a bar a sign and its gauge fit on
                    if width > 300 then out[#out] = nil end
                end
                return table.concat(out, " ")
            end
            if width > 300 then
                local alone = row(nil)
                for _, st in ipairs(STATUSES) do eq(row(st), alone, name .. " at " .. width .. ": " .. st.id) end
            end
        end
        eq(cut > 0, true, name .. ": a long status's word gives way instead")
    end)
end)

test("with the status switched off its room is the row's", function()
    local widths = {}
    for i, on in ipairs({ true, false }) do
        local s = fresh({ signs_status = on })
        natively(function(rec)
            for width = 1400, 150, -1 do
                rec.clear()
                draw(signs(FULL[1], FULL[2], FULL[3]), { x = 564, y = 109.5, width = width }, s)
                if parts(seen_native(rec)) ~= "place 2+blow 2-shoot" then
                    widths[i] = width
                    break
                end
            end
        end)
    end
    -- the gauge, the gap before it, a sign and the gap before that
    near(widths[1] - widths[2], 169.5 + 9 + 37.5 + 25.5, 1.01, "so much narrower a bar holds all of it")
end)

test("nothing overlaps and nothing leaves the bar's ends: every size, display, language and long word", function()
    local PLACE = { false, SPOT }
    local WEAK = { {}, { "Fire" }, { { "Ice", "Light" }, "Blow" } }
    local RESIST = { {}, { { "Thunder", "Fire" }, "Shoot" } }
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
                for n = 0, #PLACE * #WEAK * #RESIST * #STATUS - 1 do
                    local p, w = PLACE[n % 2 + 1], WEAK[n // 2 % 3 + 1]
                    local r, st = RESIST[n // 6 % 2 + 1], STATUS[n // 12 + 1]
                    local what = string.format("%dx%d %.1f %s", display.x, display.y, size, lang)
                    local row, k = signs(p, w, r, st or nil), unit * 0.75 * size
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
    eq(checked > 10000, true, "pieces checked: " .. checked)
    i18n.set("ru")
end)

test("the largest size keeps the place beside the status, by its number", function()
    local what = signs(SPOT, { "Fire", "Ice" }, { "Thunder" }, { id = 14, name = "WetElectric", share = 0.3 })
    local s = fresh({ enemy_plate_size = 3 })
    draw(what, BAR, s)
    local seen = seen_imgui()
    eq(seen[1][1] .. " " .. seen[2][1], "* ×2,5", "imgui: the diamond and the number")
    eq(seen[#seen - 1][1]:find("^Эл.*…$") ~= nil, true, "the status's long word cut: " .. seen[#seen - 1][1])
    natively(function(rec)
        draw(what, BAR, s)
        seen = seen_native(rec)
        eq(seen[1][1] .. " " .. seen[2][1], "* ×2,5", "native: the same")
    end)
    -- alone, the status's word has the whole bar
    draw(signs(nil, nil, nil, { id = 14, name = "WetElectric", share = 0.3 }), BAR, fresh())
    eq(told(seen_imgui()), "Электричество (мокрый) =", "whole at the size of 100 %")
end)

-- the module --------------------------------------------------------------------------------------------------

test("nothing to say or no bar: not an imgui call", function()
    local s = fresh()
    for _, w in ipairs({ false, signs() }) do
        draw(w or nil, BAR, s)
        eq(#ui.calls, 0, "nothing to say")
    end
    draw(signs(nil, { "Fire" }), nil, s)
    eq(#ui.calls, 0, "no bar")
end)

test("a bar whose place cannot be read: where the game has it", function()
    local s = fresh()
    natively(function(rec)
        draw(signs(nil, { "Fire" }, nil, FAINT), {}, s)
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
    local err = BossSigns.draw(signs(nil, { "Fire" }), BAR, s)
    imgui.get_background_draw_list = background
    eq(type(err), "string", "the message"); eq(err:find("the list is gone", 1, true) ~= nil, true, "of the error")
    eq(#ui.fonts, 1, "its own font popped, not another's")
    imgui.pop_font_size()
    for _, odd in ipairs({ 5, "x", { weak = 3, resist = {}, status = 7 }, { weak = { {} }, resist = { 5 } },
        { place = 4, weak = {}, resist = {} }, { place = {}, weak = {}, resist = {} } }) do
        local e = BossSigns.draw(odd, BAR, s)
        eq(e == nil or type(e) == "string", true, "never raises")
        eq(ui.balanced(), true, "balanced")
    end
    for _, bar in ipairs({ { x = 1e9, y = -1e9, width = 0 }, { x = 0, y = 0, width = -5 },
                           { x = 0, y = 0, width = 3 } }) do
        eq(BossSigns.draw(signs(HEAD, { "Fire" }, { {}, "Slash" }, FAINT), bar, s), nil, "an odd bar")
    end
    eq(type(BossSigns.draw(signs(nil, { "Fire" }), BAR, nil)), "string", "no settings: an error, not a crash")
end)

test("an imgui call found missing is named, and tried again when the look changes", function()
    local s = fresh()
    local get = imgui.get_display_size
    imgui.get_display_size = nil
    draw(signs(nil, { "Fire" }), BAR, s)
    eq(T.str(BossSigns.missing()), "get_display_size", "named")
    imgui.get_display_size = get
    draw(signs(nil, { "Fire" }), BAR, s)
    eq(#ui.calls_of("add_text"), 0, "not tried again at once")
    natively(function(rec)
        draw(signs(nil, { "Fire" }), BAR, s)
        eq(told(seen_native(rec)), "<Fire>", "native: drawn")
    end)
    BossSigns.reset()
    eq(#BossSigns.missing(), 0, "forgotten by a reset")
end)

i18n.set("en")
T.finish()
