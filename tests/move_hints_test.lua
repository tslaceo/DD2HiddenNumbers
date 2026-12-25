package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

-- What is drawn with the meter while the player moves it (ui/move_hints.lua): the line of the keys, the frame of the
-- largest meter and the dim frames of the game's HUD.
local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local ui = require("stubs/ui").install()
local Native = require("stubs/native")
local Bounds = require("window_bounds")
local i18n = require("DD2DamageMeter/i18n")
local Gfx = require("DD2DamageMeter/ui/gfx")
local MoveHints = require("DD2DamageMeter/ui/move_hints")

local KEYBOARD = { [0x25] = "ARROW_L", [0x26] = "ARROW_U", [0x27] = "ARROW_R", [0x28] = "ARROW_D", [0x46] = "F",
    [0x08] = "BTN_BackCancel" }
local NAMES = { [0x25] = "Left", [0x26] = "Up", [0x27] = "Right", [0x28] = "Down", [0x46] = "F",
    [0x08] = "Backspace" }
local GAMEPAD = { [0x25] = "POV_L", [0x26] = "POV_U", [0x27] = "POV_R", [0x28] = "POV_D", [0x46] = "R_D",
    [0x08] = "R_R" }
local DISPLAYS = { { 1920, 1080 }, { 1280, 720 }, { 1280, 800 }, { 2560, 1440 }, { 3440, 1440 }, { 3840, 2160 } }

-- o: lang, display, signs, meter, largest, frames. -> { box = { x0, y0, x1, y1 } of the line's backing, words = {
-- word = its call }, keys = { tag... } from the left, calls, frames = { rect... }, k, x, y: the field of 16:9 }
local function line(o)
    ui.reset()
    local w, h = table.unpack(o.display or { 1920, 1080 })
    ui.display = { x = w, y = h }
    i18n.set(o.lang or "en")
    local rec = Native.install()
    rec.width = Bounds.width
    local err = MoveHints.draw({ meter = o.meter, largest = o.largest, frames = o.frames,
        sign = function(vk) return (o.signs or KEYBOARD)[vk], NAMES[vk] end })
    eq(err, nil, "drawn")
    local k = math.min(w / 1920, h / 1080)
    local out = { words = {}, keys = {}, calls = {}, frames = {}, insides = {}, k = k, x = (w - 1920 * k) / 2,
        y = (h - 1080 * k) / 2 }
    for _, c in ipairs(rec.calls) do
        if c.fn == "back" then
            eq(out.box, nil, "one backing"); eq(c.color, nil, "the game's, not the meter's darker one")
            out.box = { c.x0, c.y0, c.x1, c.y1 }
        elseif c.layer == "back" then
            if c.fn == "add_rect" then out.frames[#out.frames + 1] = c else out.insides[#out.insides + 1] = c end
        else
            out.calls[#out.calls + 1] = c
            if c.text then out.words[c.text] = c end
            if c.tag then out.keys[#out.keys + 1] = c end
        end
    end
    table.sort(out.keys, function(a, b) return a.x < b.x end)
    for i, c in ipairs(out.keys) do out.keys[i] = c.tag end
    rec.remove()
    eq(#ui.calls, 0, "nothing of imgui's: no window, no button")
    return out
end

test("Move, Done and Cancel with their signs, in the middle over the bars, in both languages", function()
    for lang, words in pairs({ en = { "Move", "Done", "Cancel" }, ru = { "Двигать", "Готово", "Отмена" } }) do
        for _, d in ipairs(DISPLAYS) do
            local l, last = line({ lang = lang, display = d }), 0
            for _, word in ipairs(words) do
                eq(l.words[word] ~= nil and l.words[word].x > last, true, "from the left: " .. word)
                last = l.words[word].x
            end
            eq(table.concat(l.keys, " "), "ARROW_L ARROW_R ARROW_U ARROW_D F BTN_BackCancel")
            near((l.box[1] + l.box[3]) / 2, d[1] / 2, 1, "in the middle")
            eq(l.box[4] < l.y + 975 * l.k, true, "over the bars and their numbers")
            for _, c in ipairs(l.calls) do
                local x0, y0, x1, y1 = Bounds.box(c)
                eq(x0 >= l.box[1] and x1 <= l.box[3] and y0 >= l.box[2] and y1 <= l.box[4], true,
                    d[1] .. ": on its backing: " .. tostring(c.text or c.tag))
            end
            near(l.words[words[1]].px * 1.2 / l.k, 18, 0.01, "as large as the screen's hints")
        end
    end
end)

test("the gamepad's cross is one sign for each two ways", function()
    eq(table.concat(line({ signs = GAMEPAD }).keys, " "), "POV_LR POV_UD R_D R_R")
end)

-- Whether the line's backing is beside m = { x0, y0, x1, y1 }.
local function clear(l, m)
    return l.box[3] <= m[1] or l.box[1] >= m[3] or l.box[4] <= m[2] or l.box[2] >= m[4]
end

test("where the meter stands the line does not: it is at the top then, and back when the meter has gone", function()
    local free = line({}).box
    for _, m in ipairs({ { 700, 500, 1130, 1060 }, { 700, 0, 1130, 560 }, { 40, 20, 465, 560 }, { 0, 100, 1000, 1000 },
            { 900, 100, 1920, 1000 } }) do
        local l = line({ meter = m })
        eq(clear(l, m), true, "beside the meter at " .. m[1] .. ", " .. m[2])
        eq(l.box[1] >= 0 and l.box[3] <= 1920, true, "in the picture")
    end
    eq(line({ meter = { 40, 20, 465, 560 } }).box[2], free[2], "one that is not in the way does nothing")
    eq(line({ meter = { 0, 0, 1920, 1080 } }).box[2], free[2], "one that is everywhere neither")
end)

test("the line keeps clear of the largest meter too where one of its places does, else of the meter that is there",
    function()
    local meter = { 700, 200, 1130, 700 }
    eq(line({ meter = meter }).box[2], line({}).box[2], "the meter alone is not in its way")
    local largest = { 700, 200, 1130, 1000 }
    local l = line({ meter = meter, largest = largest })
    eq(clear(l, largest), true, "clear of all of it"); eq(l.box[1] >= 0 and l.box[3] <= 1920, true, "in the picture")
    -- one that leaves it no place
    largest = { 0, 0, 1920, 1080 }
    l = line({ meter = meter, largest = largest })
    eq(clear(l, meter), true, "at least of the meter"); eq(l.box[2], line({}).box[2], "in its usual place")
    meter = { 700, 500, 1130, 1060 }
    eq(clear(line({ meter = meter, largest = largest }), meter), true, "wherever that is")
end)

test("the frame of the largest meter looks as the others and does not go with them", function()
    for _, d in ipairs(DISPLAYS) do
        local w, h = d[1], d[2]
        local largest = { w * 0.5, h * 0.2, w * 0.7, h * 0.9 }
        local alone = line({ display = d, largest = largest })
        eq(#alone.frames, 1, "there without them"); eq(#alone.insides, 1)
        local all = line({ display = d, largest = largest, frames = 1 })
        eq(#all.frames, 5); eq(#all.insides, 5)
        local f, inside, map = alone.frames[1], alone.insides[1], line({ display = d, frames = 1 }).frames[1]
        near(f.x0, largest[1], 1e-6); near(f.y0, largest[2], 1e-6); near(f.x1, largest[3], 1e-6)
        near(f.y1, largest[4], 1e-6); near(inside.x0, f.x0, 1e-6); near(inside.y1, f.y1, 1e-6)
        eq(f.color, map.color, "the same line"); eq(f.thickness, map.thickness, "as thick")
        eq(inside.color, line({ display = d, frames = 1 }).insides[1].color, "the same inside")
        eq(line({ display = d, largest = largest, frames = 0.5 }).frames[5].color, f.color, "and it does not fade")
    end
end)

test("a largest meter that goes on under the picture has no lower line there, and nothing is drawn beyond", function()
    for _, d in ipairs(DISPLAYS) do
        local w, h = d[1], d[2]
        local l = line({ display = d, largest = { w * 0.5, h * 0.5, w * 0.7, h * 1.2 } })
        eq(#l.frames, 0, "not closed"); eq(#l.insides, 4, "its inside, its top and its two sides")
        local inside, reach = l.insides[1], 0
        near(inside.y0, h * 0.5, 1e-6); near(inside.y1, h, 1e-6, "to the picture's edge")
        for i, c in ipairs(l.insides) do
            eq(c.y1 <= h and c.y1 > c.y0 and c.x1 > c.x0, true, "in the picture")
            if i > 1 then
                eq(c.color, line({ display = d, largest = { 0, 0, 100, 100 } }).frames[1].color, "its colour")
                if c.y1 == h then reach = reach + 1 end
            end
        end
        eq(reach, 2, "both sides go down to the edge")
    end
end)

test("dim frames at the map, the bars, the buttons' hints and what was picked up, as the game has them: only when "
    .. "asked for", function()
    eq(#line({}).frames, 0); eq(#line({ frames = 0 }).frames, 0)
    for _, d in ipairs(DISPLAYS) do
        local l = line({ display = d, frames = 1 })
        eq(#l.frames, 4); eq(#l.insides, 4)
        local map, bars, hints, loot = l.frames[1], l.frames[2], l.frames[3], l.frames[4]
        near(map.x0, l.x + 100 * l.k, 0.01); near(map.y1, l.y + 930 * l.k, 0.01)
        near((bars.x0 + bars.x1) / 2, d[1] / 2, 0.01, "the bars are in the middle"); eq(bars.y1 < d[2], true)
        eq(l.box[4] <= bars.y0, true, "the line is over them")
        eq(hints.x0 >= bars.x1 + 3, true, "apart from the bars'")
        eq(hints.x1 < l.x + 1920 * l.k, true, "in the picture")
        -- the names in the game: the ones left of their buttons end at 1542, those right of them begin at 1611, with
        -- 240 for the longest, their rows are 28 high about 872 to 994; as far as it goes beside the bars' frame
        for _, p in ipairs({ { 1361, 858 }, { 1611 + 240, 858 }, { 1361, 1010 }, { 1611 + 240, 1010 } }) do
            local x, y = l.x + p[1] * l.k, l.y + p[2] * l.k
            eq(x >= hints.x0 and x <= hints.x1 + 0.01 and y >= hints.y0 and y <= hints.y1, true,
                d[1] .. ": the hints are in theirs")
        end
        -- what was picked up is three lines, their middles at 549, 598 and 646 and 28 high, the longest from 1475 on,
        -- their pictures up to 1800
        for _, p in ipairs({ { 1475, 549 - 14 }, { 1800, 549 - 14 }, { 1475, 646 + 14 }, { 1800, 646 + 14 } }) do
            local x, y = l.x + p[1] * l.k, l.y + p[2] * l.k
            eq(x >= loot.x0 and x <= loot.x1 and y >= loot.y0 and y <= loot.y1, true,
                d[1] .. ": what was picked up is in its frame")
        end
        eq(loot.y1 < hints.y0, true, "over the hints"); eq(loot.color, map.color, "the same look")
    end
    local half = line({ frames = 0.5 }).frames[1].color >> 24
    near(half, (line({ frames = 1 }).frames[1].color >> 24) / 2, 1, "as faint as they are asked for")
end)

test("an error is told, not raised; a minimized game has nothing to draw on", function()
    ui.reset()
    local rec = Native.install()
    local err = MoveHints.draw({ sign = function() error("no sign") end })
    eq(err:find("no sign", 1, true) ~= nil, true)
    ui.display = { x = 0, y = 0 }
    rec.clear()
    eq(MoveHints.draw({ sign = function(vk) return nil, NAMES[vk] end, frames = 1 }), nil); eq(#rec.calls, 0)
    rec.remove()
end)

T.finish()
