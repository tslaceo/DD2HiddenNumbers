package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local ui = require("stubs/ui").install()
local i18n = require("DD2DamageMeter/i18n")
local Settings = require("DD2DamageMeter/settings")
local Kit = require("DD2DamageMeter/ui/kit")
local DamageNumbers = require("DD2DamageMeter/damage_numbers")
local UI = require("DD2DamageMeter/ui/damage_numbers")
local SceneText = require("DD2DamageMeter/ui/scene_text")
local Gfx = require("DD2DamageMeter/ui/gfx")
local rec = require("stubs/native").install() -- the game's lists; a letter is half its font size wide

local WHITE = 0xCCF3FBFF -- the texts' over the scene, 80 % opaque as nothing else there

-- A colour as it is at a hit.
local function drawn(color) return color & 0xFFFFFF | 0xCC000000 end

-- REFramework's draw.world_to_screen: by default a world point's x and y are its place on the screen.
local project
local function on_screen(p) return { x = p.x, y = p.y } end
rawset(_G, "draw", { world_to_screen = function(p) return project(p) end })

local function make_settings(over)
    local saved = over or {}
    return Settings.load({ read = function() return saved end, write = function(t) saved = t end })
end

-- The marks drawn, from the left: { name ("diamond": the plain one), x, w, middle, h, color }.
local function marks()
    local out = {}
    for _, c in ipairs(rec.calls) do
        if c.fn == "mark" then
            out[#out + 1] = { name = c.name, x = c.x, w = c.w, middle = c.y + c.h / 2, h = c.h, color = c.color }
        elseif c.fn == "add_quad_filled" then
            local p = c.points
            near(p[1].x, p[3].x, 1e-9, "top and bottom on one line"); near(p[2].y, p[4].y, 1e-9, "left and right")
            out[#out + 1] = { name = "diamond", x = p[4].x, w = p[2].x - p[4].x, middle = p[2].y, h = p[3].y - p[1].y,
                color = c.color }
        end
    end
    return out
end

local function names(list)
    local out = {}
    for i, m in ipairs(list) do out[i] = m.name end
    return table.concat(out, " ")
end

-- What the game can draw: both marks, neither (an old game, no sheet), only the one that needs no mask.
local CAN = { all = {}, none = { sword = false, swords = false }, no_masks = { sword = false } }

local function fresh(over)
    rec.marks = {}
    ui.reset()
    i18n.set("ru")
    project = on_screen
    return make_settings(over)
end

local function actor(key, kind, job)
    return { key = key, name = key, kind = kind, job = job }
end

local GUTS = actor("ch000000_00", "player", 10)
local CASCA = actor("ch100000_00", "pawn", 5)
local ALLY = actor("ch111003_00", "ally")
local GOB = actor("a10", "enemy")
local OGRE = actor("a12", "enemy")

local function at(x, y) return { x = x, y = y, z = 7 } end

local function hit(attacker, victim, o)
    local h = { t = 0, attacker = attacker, victim = victim, skill = { attack = "atk" }, final = 100, hp0 = 1000,
        hp1 = 900, point = at(800, 500), weak_damage = false, target_bonus = 0 }
    for k, v in pairs(o or {}) do h[k] = v end
    return h
end

-- One frame; a drawing error fails the test.
local function draw(list, s, t)
    rec.clear()
    local err = UI.draw(list, s, t)
    if err then error("draw failed: " .. err, 2) end
end

test("the size: 18 px × damage_numbers_size × the display's, on a small one as many as on 1920 × 1080", function()
    for _, case in ipairs({ { 1, 1920, 1080, 18 }, { 3, 1920, 1080, 54 }, { 1, 3840, 2160, 36 },
            { 1, 1280, 720, 18 }, { 1.5, 1280, 800, 27 } }) do
        local s = fresh()
        ui.display = { x = case[2], y = case[3] }
        s:set("damage_numbers_size", case[1])
        local list = DamageNumbers.new()
        list:add(hit(CASCA, GOB), 50, 0, 1)
        draw(list, s, 0.5)
        near(rec.calls_of("text")[1].px, case[4], 1e-9, table.concat(case, " "))
    end
end)

test("the colour: a party member's vocation in their shade, an ally's, everything else grey", function()
    local s = fresh()
    local list = DamageNumbers.new()
    list:add(hit(actor("ch000000_00", "player", 5), GOB, { point = at(100, 100) }), 10, 0, 1)
    list:add(hit(CASCA, GOB, { point = at(300, 100) }), 20, 0, 2)
    list:add(hit(ALLY, GOB, { point = at(500, 100) }), 30, 0)
    list:add(hit(nil, GOB, { point = at(700, 100), status = "FireSpread", skill = { status = "FireSpread" } }), 40, 0)
    list:add(hit(OGRE, GOB, { point = at(900, 100) }), 50, 0)
    draw(list, s, 0)
    local function color_of(text) return rec.find_text(text).color end
    local first = drawn(UI.ink({ kind = "player", job = 5, shade = 1 }))
    eq(color_of("10"), first, "the player's number in the first shade")
    eq(color_of("20"), drawn(UI.ink({ kind = "pawn", job = 5, shade = 2 })), "the pawn's in the second")
    eq(color_of("20") ~= first, true, "two Warriors: two shades")
    eq(color_of("30"), drawn(UI.ink({ kind = "ally" })), "an ally's in the allies' colour")
    eq(color_of("40"), drawn(UI.ink({ kind = "other" })), "nobody's burn tick in the grey of the others")
    eq(color_of("50"), color_of("40"), "an enemy's blow on an enemy too")
end)

test("off the display a number is not drawn, and comes back on it, where its point is now", function()
    local s = fresh()
    local list = DamageNumbers.new()
    local n = list:add(hit(CASCA, GOB), 99, 0, 1)
    project = function() return nil end
    draw(list, s, 0.1)
    eq(#rec.calls, 0, "behind the camera (nil): nothing drawn")
    for _, p in ipairs({ at(-1, 500), at(1921, 500), at(800, -1), at(800, 1081), at(14759, -765), at(0 / 0, 5) }) do
        project = function() return { x = p.x, y = p.y } end
        draw(list, s, 0.1)
        eq(#rec.calls, 0, "off the display at " .. tostring(p.x) .. ", " .. tostring(p.y))
    end
    project = on_screen
    draw(list, s, 0.2)
    eq(#rec.calls, 1, "back on it")
    local c = rec.calls[1]
    project = function(p) return { x = p.x + 100, y = p.y - 50 } end
    draw(list, s, 0.3)
    eq(rec.calls[1].x, c.x + 100, "the camera turned: with its point"); eq(rec.calls[1].y, c.y - 50, "up too")
    eq(n.point.x, 800, "its point never changed")
end)

test("a crit is 1.4 × bigger and pops from 1.35 × to its size within 0.25 s, from when it became one", function()
    eq(UI.pop(0), 1.35, "pop at 0"); eq(UI.pop(0.3), 1, "none after 0.25 s"); eq(UI.pop(-1), 1.35, "nor before")
    near(UI.pop(0.125), 1 + 0.35 * 0.25, 1e-9, "settling")
    local s = fresh()
    local list = DamageNumbers.new()
    list:add(hit(CASCA, GOB, { target_bonus = 0.5 }), 3800, 0, 1)
    for t, k in pairs({ [0] = 1.35, [0.25] = 1, [0.7] = 1 }) do
        draw(list, s, t)
        near(rec.find_text("3 800").px, 18 * 1.4 * k, 1e-9, "at " .. t)
    end
    list:clear()
    local n = list:add(hit(GUTS, GOB), 1300, 0, 1)
    list:add(hit(GUTS, GOB, { target_bonus = 0.5 }), 1610, 0.2)
    eq(n.crit_t, 0.2, "a crit since 0.2 s")
    draw(list, s, 0.2)
    near(rec.find_text("2 910").px, 18 * 1.4 * 1.35, 1e-9, "the sum, popping since then")
end)

-- A number `text` with those of its hits' properties, as it is at rest or at `t`. -> its call, its marks
local function shown(s, amount, o, t, text)
    local list = DamageNumbers.new()
    list:add(hit(CASCA, GOB, { weak_damage = o.weak, target_bonus = o.crit and 0.5 or 0 }), amount, 0, 1)
    draw(list, s, t or 0.3)
    return rec.find_text(text), marks()
end

test("a weak point: one white sword before the number, larger than its letters, both centred on the point", function()
    local s = fresh()
    local c, m = shown(s, 2710, { weak = true }, 0, "2 710")
    eq(c.px, 18, "not bigger"); eq(names(m), "sword", "one mark"); eq(m[1].color, WHITE, "white, 80 % opaque")
    near(m[1].h, 1.25 * 18, 1e-9, "its height"); near(m[1].middle, c.y + 0.485 * 18, 1e-6, "level with the digits")
    near(c.x - m[1].x - m[1].w, 0.165 * 18, 0.51, "what is seen of it stands as near as the diamond did")
    near((m[1].x + c.x + 5 * c.px / 2) / 2, 800, 1, "centred together")
end)

test("the enemy's state: two crossed swords in gold; with a weak point too the white one comes first", function()
    local s = fresh()
    local c, m = shown(s, 1213, { crit = true }, 0.3, "1 213")
    local px = 18 * 1.4
    near(c.px, px, 1e-9, "larger"); eq(names(m), "swords", "one mark"); eq(m[1].color, drawn(UI.GOLD), "gold")
    near(m[1].h, 0.95 * px, 1e-9, "its height"); near(m[1].middle, c.y + 0.485 * px, 1e-6, "level with the digits")
    near(c.x - m[1].x - m[1].w, 0.165 * px, 0.51, "as near")
    for _, t in ipairs({ 0, 0.1, 0.3, 1.3 }) do       -- popping, at rest, fading
        local n, both = shown(s, 985, { crit = true, weak = true }, t, "985")
        eq(names(both), "sword swords", "both, in this order, at " .. t)
        near(both[1].h, 1.25 * n.px, 1e-9, "the sword as large as its number"); near(both[2].h, 0.95 * n.px, 1e-9, "")
        near(both[2].x - both[1].x - both[1].w, 0.165 * n.px, 1e-6, "between them the same gap")
        near(n.x - both[2].x - both[2].w, 0.165 * n.px, 0.51, "and before the number")
        near((both[1].x + n.x + 3 * n.px / 2) / 2, 800, 1, "all of it on the point")
        near(both[1].middle, both[2].middle, 1e-9, "level")
        eq(both[1].color & 0xFFFFFF, WHITE & 0xFFFFFF, "white")
        eq(both[2].color & 0xFFFFFF, UI.GOLD & 0xFFFFFF, "gold")
        near(both[1].color >> 24, 204 * n.alpha, 0.5, "80 % opaque, and fading with it")
        eq(both[2].color >> 24, both[1].color >> 24, "both alike")
    end
end)

test("a mark the game cannot draw is a diamond of its colour, never nothing", function()
    for can, want in pairs({ none = { "diamond", "diamond", "diamond diamond" },
            no_masks = { "diamond", "swords", "diamond swords" }, all = { "sword", "swords", "sword swords" } }) do
        for style in pairs({ rise = 1, plates = 1 }) do
            local s = fresh({ damage_numbers_style = style })
            rec.marks = CAN[can]
            for i, o in ipairs({ { weak = true }, { crit = true }, { weak = true, crit = true } }) do
                local c, m = shown(s, 985, o, 0.3, "985")
                eq(names(m), want[i], can .. " " .. style)
                local colors = { o.weak and WHITE or nil, o.crit and drawn(UI.GOLD) or nil }
                if not o.weak then colors = { drawn(UI.GOLD) } end
                for j, mark in ipairs(m) do
                    eq(mark.color, colors[j], can .. ": its colour")
                    near(mark.middle, c.y + 0.485 * c.px, 1e-6, "level with the digits")
                    if mark.name == "diamond" then
                        near(mark.w, 2 * 0.336 * c.px, 1e-6, "as large as its number asks for")
                        near(mark.h, mark.w, 1e-6, "as high as wide")
                    end
                    local next_x = m[j + 1] and m[j + 1].x or c.x
                    near(next_x - mark.x - mark.w, 0.165 * c.px, 0.51, "the gap after it")
                end
                near((m[1].x + c.x + 3 * c.px / 2) / 2, 800, 1, "centred together")
            end
        end
    end
end)

test("numbers one over the other keep clear of each other's marks and of their dark edges", function()
    local Skin = require("DD2DamageMeter/native/skin")
    for _, size in ipairs({ 0.5, 1, 1.75, 3 }) do
        for style in pairs({ rise = 1, plates = 1 }) do
            local s = fresh({ damage_numbers_style = style, damage_numbers_size = size })
            local list = DamageNumbers.new()
            for i, who in ipairs({ GUTS, CASCA, ALLY, OGRE, actor("a", "pawn", 3), actor("b", "pawn", 4) }) do
                list:add(hit(who, GOB, { weak_damage = i ~= 2, target_bonus = i % 3 == 0 and 0.5 or 0 }), 100 + i, 0, 1)
            end
            draw(list, s, 0.4)
            local m, boxes = marks(), {}
            eq(#m, 5 + 2, "every mark")
            for _, one in ipairs(m) do             -- with its dark edge
                local edge = Skin.mark_edge(one.h)
                boxes[#boxes + 1] = { one.x - edge, one.middle - one.h / 2 - edge, one.x + one.w,
                    one.middle + one.h / 2, one.name }
            end
            for _, c in ipairs(rec.calls_of("text")) do
                boxes[#boxes + 1] = { c.x, c.y, c.x + 3 * c.px / 2, c.y + c.px, c.text }
            end
            for i, a in ipairs(boxes) do
                for j = i + 1, #boxes do
                    local b = boxes[j]
                    eq(a[1] < b[3] and b[1] < a[3] and a[2] < b[4] and b[2] < a[4], false,
                        style .. " " .. size .. ": " .. a[5] .. " over " .. b[5])
                end
            end
        end
    end
end)

test("a DoT tick: 0.8 × smaller, no pop, no mark", function()
    local s = fresh()
    local list = DamageNumbers.new()
    list:add(hit(nil, GOB, { status = "FireSpread", skill = { status = "FireSpread" }, target_bonus = 0.5 }), 41, 0)
    draw(list, s, 0)
    near(rec.find_text("41").px, 18 * 0.8, 1e-9, "at once"); eq(#rec.calls, 1, "the number alone")
end)

test("an amount that shows as 0 waits for a hit to join it", function()
    local s = fresh()
    local list = DamageNumbers.new()
    list:add(hit(CASCA, GOB), 0.3, 0, 1)
    draw(list, s, 0)
    eq(#rec.calls, 0, "0.3 HP: nothing drawn")
    list:add(hit(CASCA, GOB), 0.3, 0.1, 1)
    draw(list, s, 0.1)
    eq(table.concat(rec.texts()), "1", "0.6 HP: «1»")
end)

test("the places beside a taken one: up, down, left, right, the diagonals, two up, two down, else the point", function()
    local place = UI.place
    local box = { 100, 100, 140, 120 } -- 40 × 20
    eq(select("#", place(box, {}, 2)), 2, "an offset")
    local dx, dy = place(box, {}, 2)
    eq(dx, 0, "nothing in the way: the point"); eq(dy, 0, "")
    local want = { { 0, -22 }, { 0, 22 }, { -42, 0 }, { 42, 0 }, { -42, -22 }, { 42, -22 }, { -42, 22 }, { 42, 22 },
        { 0, -44 }, { 0, 44 } }
    local taken = { { 100, 100, 140, 120 } }
    for i, w in ipairs(want) do
        dx, dy = place(box, taken, 2)
        eq(dx .. "," .. dy, w[1] .. "," .. w[2], "spot " .. i)
        taken[#taken + 1] = { box[1] + dx, box[2] + dy, box[3] + dx, box[4] + dy }
    end
    dx, dy = place(box, taken, 2)
    eq(dx .. "," .. dy, "0,0", "no free spot: the point")
    -- touching is no overlap; taken.n limits the list
    dx, dy = place(box, { { 140, 100, 180, 120 } }, 2)
    eq(dx .. "," .. dy, "0,0", "side by side is free")
    dx, dy = place(box, { { 100, 100, 140, 120 }, n = 0 }, 2)
    eq(dx .. "," .. dy, "0,0", "none of them counts")
    -- in a frame: a second number over the first goes one box up, the third down; the offsets stay
    local s = fresh()
    local list = DamageNumbers.new()
    list:add(hit(GUTS, GOB), 100, 0, 1)
    list:add(hit(CASCA, GOB), 200, 0.05, 1)
    list:add(hit(ALLY, GOB), 300, 0.1)
    draw(list, s, 0.1)
    local a, b, c = rec.find_text("100"), rec.find_text("200"), rec.find_text("300")
    near(a.y + 9, 500, 1, "the first on the point")
    eq(b.y, a.y - 24, "the second a box (18 + 2 × 2 px) and 2 px up"); eq(c.y, a.y + 24, "the third down")
    eq(b.x, a.x, "right above it")
    project = function(p) return { x = p.x + 50, y = p.y + 30 } end
    draw(list, s, 0.2)
    eq(rec.find_text("100").y - a.y, 30, "the point moved"); eq(rec.find_text("200").y - b.y, 30, "the moved one too")
    eq(rec.find_text("200").x - b.x, 50, "")
end)

test("a projection that raises costs its number; draw never raises", function()
    local s = fresh()
    local list = DamageNumbers.new()
    list:add(hit(GUTS, GOB, { point = at(100, 100) }), 10, 0, 1)
    list:add(hit(CASCA, GOB, { point = at(300, 100) }), 20, 0, 1)
    project = function(p)
        if p.x == 100 then error("world_to_screen broke") end
        return { x = p.x, y = p.y }
    end
    rec.clear()
    local err = UI.draw(list, s, 0)
    eq(type(err), "string", "the error comes back")
    eq(err:find("world_to_screen broke", 1, true) ~= nil, true, "its message")
    eq(table.concat(rec.texts(), "|"), "20", "that number is not drawn, the other one is")
    project = function() return { x = "a", y = 1 } end
    draw(list, s, 0)
    eq(#rec.calls, 0, "a projection that is not numbers: nothing")
    project = on_screen
    eq(type(UI.draw(nil, s, 0)), "string", "no list"); eq(type(UI.draw(list, nil, 0)), "string", "no settings")
    eq(type(UI.draw(5, s, 0)), "string", "a list that is not one")
    ui.display = nil
    draw(list, s, 0)
    eq(#rec.calls, 0, "a display of no known size: nothing")
end)

local function channels(c) return c & 0xFF, (c >> 8) & 0xFF, (c >> 16) & 0xFF end

test("a number's colour is the vocation's, lifted to read over the scene; a darker shade stays darker",
    function()
    -- the colours chosen in the game: a Warfarer's, a Warrior's, a Sorcerer's, a Mage's
    for job, want in pairs({ [10] = { 0xF2, 0xDD, 0xA0 }, [5] = { 0xEF, 0x6F, 0x6F }, [6] = { 0x8C, 0x9C, 0xF5 },
        [3] = { 0x74, 0xCD, 0xEE } }) do
        local r, g, b = channels(UI.ink({ kind = "player", job = job }))
        near(r, want[1], 15, job .. ": red"); near(g, want[2], 15, job .. ": green")
        near(b, want[3], 15, job .. ": blue")
    end
    local function sum(c)
        local x, y, z = channels(c)
        return x + y + z
    end
    for job = 1, 10 do
        local one, two, three = UI.ink({ kind = "pawn", job = job, shade = 1 }), UI.ink({ kind = "pawn", job = job,
            shade = 2 }), UI.ink({ kind = "pawn", job = job, shade = 3 })
        eq(sum(two) > sum(one) and sum(one) > sum(three), true, "lighter, own, darker: " .. job)
        eq(one >> 24, 255, "opaque")
        eq(sum(one) > sum(Kit.actor_color("pawn", job, 1)), true, "brighter than the meter's colour")
        eq(math.max(channels(one)) >= 238, true, "bright: " .. job)
    end
    for _, kind in ipairs({ "ally", "other" }) do
        local ink = UI.ink({ kind = kind })
        eq(sum(ink) > sum(Kit.actor_color(kind)), true, kind .. ": its grey lifted")
        local r, g, b = channels(ink)
        eq(math.max(r, g, b) - math.min(r, g, b) < 40, true, "still a grey")
    end
    local n = { kind = "ally" }
    local ink = UI.ink(n)
    n.kind = "other"
    eq(UI.ink(n), ink, "worked out once a number")
    eq(math.type(UI.ink({ kind = "player" })), "integer", "no vocation: a colour all the same")
end)

-- What the two styles differ in: the colour of the number, a line under it.
local STYLES = { rise = { lines = 0 }, plates = { lines = 1 } }
local function color_in(style, n) return style == "plates" and WHITE or drawn(UI.ink(n)) end

test("a number stands where the hit landed for 1.5 s and fades at the end, in both styles alike", function()
    for style, want in pairs(STYLES) do
        local s = fresh({ damage_numbers_style = style })
        local list = DamageNumbers.new()
        list:add(hit(CASCA, GOB), 1234, 0, 1)
        draw(list, s, 0)
        eq(#rec.calls, 1 + want.lines, style .. ": the number, and nothing behind it")
        local c = rec.calls_of("text")[1]
        eq(c.style, "scene", "style"); eq(c.layer, "back", "on the background list"); eq(c.text, "1 234", "text")
        eq(c.px, 18, style .. ": the size asked"); eq(c.alpha, 1, "not faded")
        eq(c.color, color_in(style, list.items[1]), style .. ": its colour")
        near(c.x + 5 * 9 / 2, 800, 1, "centred on the point"); near(c.y + 9, 500, 1, "in the middle")
        for _, t in ipairs({ 0.3, 0.8, 1.3 }) do
            draw(list, s, t)
            local later = rec.calls_of("text")[1]
            eq(later.x, c.x, style .. ": it stands at " .. t); eq(later.y, c.y, "and does not rise")
            near(later.alpha, t == 1.3 and 0.5 or 1, 1e-9, "faded only at the end")
            eq(later.color, c.color, "the fading is the alpha's")
        end
        draw(list, s, 1.51)
        eq(#list.items, 0, style .. ": over")
    end
    eq(UI.LIFE, 1.5, "as it says")
end)

test("a number over another moves away and keeps its place, in both styles", function()
    for style in pairs(STYLES) do
        local s = fresh({ damage_numbers_style = style })
        local list = DamageNumbers.new()
        list:add(hit(GUTS, GOB), 100, 0, 1)
        list.items[1].crit, list.items[1].crit_t = true, 0
        list:add(hit(CASCA, GOB), 200, 0.05, 1)
        draw(list, s, 0.05)
        local a, b = rec.find_text("100"), rec.find_text("200")
        local x, y = b.x, b.y
        draw(list, s, 0.4)
        a, b = rec.find_text("100"), rec.find_text("200")
        eq(b.y + b.px <= a.y, true, style .. ": one number up")
        eq(b.x, x, "the same place while the crit under it popped"); eq(b.y, y, "")
        -- the older one is gone: it stays
        draw(list, s, 1.52)
        eq(rec.find_text("100"), nil, "gone"); eq(rec.find_text("200").y, y, style .. ": it stays there")
    end
end)

test("a crit that pops does it about its middle, its glyphs and widths those of the size it comes to rest at",
    function()
    local s = fresh()
    local measured, real = nil, Gfx.text_width
    Gfx.text_width = function(text, px, style, rest)
        measured = rest
        return real(text, px, style, rest)
    end
    local ok, err = pcall(function()
        local list = DamageNumbers.new()
        list:add(hit(CASCA, GOB), 100, 0, 1)
        list.items[1].crit = true
        for _, t in ipairs({ 0, 0.05, 0.1, 0.24, 0.5 }) do
            draw(list, s, t)
            local c, d = rec.calls_of("text")[1], marks()[1]
            eq(c.px > 18 * 1.4, t < 0.25, "larger while it pops, at " .. t)
            near(c.rest, 18 * 1.4, 1e-9, "its resting size, at " .. t); near(measured, 18 * 1.4, 1e-9, "measured")
            near((d.x + c.x + 3 * c.px / 2) / 2, 800, 1, "the mark and it on the point, at " .. t)
            near(d.h, 0.95 * c.px, 1e-9, "the mark pops with it, at " .. t)
            near(c.y + c.px / 2, 500, 1, "its middle there too")
        end
    end)
    Gfx.text_width = real
    if not ok then error(err, 0) end
end)

test("plates: the number white, under it a line of the attacker's colour, as large as the text", function()
    local s = fresh({ damage_numbers_style = "plates" })
    for _, size in ipairs({ 1, 2 }) do
        s.values.damage_numbers_size = size
        local list = DamageNumbers.new()
        list:add(hit(CASCA, GOB), 1234, 0, 1)
        draw(list, s, 1.3)
        eq(#rec.calls, 2, "the line, the number")
        local line, t = rec.calls_of("add_rect_filled")[1], rec.calls_of("text")[1]
        eq(t.color, WHITE, "white"); near(t.px, 18 * size, 1e-9, "its size")
        eq(line.color & 0xFFFFFF, UI.ink(list.items[1]) & 0xFFFFFF, "the line in the attacker's colour")
        near(line.color >> 24, 204 * t.alpha, 0.5, "80 % opaque and fading with it")
        -- 5 px under a text of the game's font size 38, 46 px under its box's top
        local k = t.px * 1.2 / 38
        near(line.y1 - line.y0, 5 * k, 0.5, "as thick")
        near(line.x0, t.x - 0.06 * t.px, 0.51, "a little longer on the left")
        near(line.x1, t.x + 5 * t.px / 2 + 0.06 * t.px, 1, "and on the right")
        local top = require("DD2DamageMeter/native/skin").TEXT_TOP
        near(line.y0, t.y - t.px * top + 46 * k, 1, "under the digits")
    end
    -- one over it does not touch the line
    s.values.damage_numbers_size = 1
    local list = DamageNumbers.new()
    list:add(hit(CASCA, GOB), 1234, 0, 1)
    list:add(hit(GUTS, GOB), 1234, 0, 1)
    draw(list, s, 0.1)
    local upper, lower = rec.calls_of("add_rect_filled")[2], rec.calls_of("text")[1]
    eq(upper.y1 <= lower.y, true, "the upper one's line over the lower one")
    -- the line goes from the first mark on, under all of them; farther before one that is seen from its left edge on
    local before = { sword = 0.06, swords = 0.12, diamond = 0.12 }
    for can in pairs(CAN) do
        for _, o in ipairs({ { true, 0 }, { true, 0.5 }, { false, 0.5 } }) do
            rec.marks = CAN[can]
            list:clear()
            list:add(hit(CASCA, GOB, { weak_damage = o[1], target_bonus = o[2] }), 100, 0, 1)
            draw(list, s, 0.3)
            local under, t = rec.calls_of("add_rect_filled")[1], rec.calls_of("text")[1]
            local first = marks()[1]
            near(under.x0, first.x - before[first.name] * t.px, 0.51, can .. ": from it on, " .. first.name)
            near(under.x1, t.x + 3 * t.px / 2 + 0.06 * t.px, 1, can .. ": to the number's end")
            eq(rec.calls[1], under, "what overlaps it lies over it")
        end
    end
    rec.marks = {}
    -- a tiny one has a line still
    s.values.damage_numbers_size = 0.25
    list:clear()
    list:add(hit(CASCA, GOB), 1234, 0, 1)
    draw(list, s, 0.1)
    local line = rec.calls_of("add_rect_filled")[1]
    eq(line.y1 - line.y0, 1, "never less than a pixel")
end)

test("plates: no mark and no digit reaches past the line's ends, at any size", function()
    local s = fresh({ damage_numbers_style = "plates" })
    rec.width = function(text, px) return #text * 0.61 * 1.2 * px end -- the digits of the game's font
    local ok, err = pcall(function()
        for _, display in ipairs({ { 1280, 720 }, { 1920, 1080 }, { 2560, 1440 }, { 3840, 2160 } }) do
            ui.display = { x = display[1], y = display[2] }
            for size = 0.5, 3, 0.05 do
                s.values.damage_numbers_size = size
                for i, o in ipairs({ {}, { weak = true }, { crit = true }, { weak = true, crit = true } }) do
                    for _, t in ipairs(o.crit and { 0, 0.07, 0.3 } or { 0.3 }) do   -- a crit pops
                        local c, m = shown(s, 257, o, t, "257")
                        local line, what = rec.calls_of("add_rect_filled")[1], display[2] .. " " .. size .. " " .. i
                        -- a mark is drawn on whole pixels: up to half a one to the left of where it is asked for
                        eq(line.x0 <= (m[1] and m[1].x - 0.5 or c.x), true, what .. ": on the left")
                        eq(line.x1 >= c.x + rec.width("257", c.px), true, what .. ": on the right")
                    end
                end
            end
        end
    end)
    rec.width = nil
    if not ok then error(err, 0) end
end)

test("a crit is larger with its mark in gold, a weak hit has a white one, in both styles, whoever hit", function()
    for style, want in pairs(STYLES) do
        local s = fresh({ damage_numbers_style = style })
        -- an Archer's own colour is nearly the gold: his weak hits are no crits
        for _, who in ipairs({ GUTS, CASCA, ALLY, actor("archer", "pawn", 2) }) do
            local list = DamageNumbers.new()
            list:add(hit(who, GOB), 100, 0, 1)
            local n = list.items[1]
            local own, color = UI.ink(n), color_in(style, n)
            draw(list, s, 0.3)
            local plain = rec.calls_of("text")[1]
            eq(plain.color, color, style .. ": its number"); eq(#marks(), 0, "no mark")
            n.weak = true
            draw(list, s, 0.3)
            eq(marks()[1].color, WHITE, style .. ": a weak hit's mark")
            eq(rec.calls_of("text")[1].color, color, "the number as before")
            -- it becomes a crit, weak or not
            n.crit = true
            for _, weak in ipairs({ true, false }) do
                n.weak = weak
                draw(list, s, 0.3)
                local m, t = marks(), rec.calls_of("text")[1]
                local d = m[#m]
                near(t.px, plain.px * 1.4, 1e-9, style .. ": larger"); eq(t.color, color, "the number as before")
                eq(t.text, "100", style .. ": no «!»"); eq(d.color, drawn(UI.GOLD), "gold")
                eq(d.x + d.w < t.x, true, "before the number, not touching it")
                eq(names(m), weak and "sword swords" or "swords", "a weak one has both")
                eq(#rec.calls_of("add_rect_filled"), want.lines, "the line or none")
            end
            eq(UI.ink(n), own, "his colour stays")
        end
    end
    -- the gold fades with the number
    local s = fresh()
    local list = DamageNumbers.new()
    list:add(hit(CASCA, GOB), 100, 0, 1)
    list.items[1].crit = true
    draw(list, s, 1.3)
    near(marks()[1].color >> 24, 102, 0.5, "fading")
    near(rec.calls_of("text")[1].alpha, 0.5, 1e-9, "as the number does")
end)

test("the number, its marks and its line are as opaque as their own constant says, × the fade", function()
    local usual, others = SceneText.HIT_OPACITY, SceneText.OPACITY
    for _, opacity in ipairs({ 1, 0.8, 0.6, 0.3 }) do
        SceneText.HIT_OPACITY, SceneText.OPACITY = opacity, 0.1 -- that of the other texts is not theirs
        local ok, err = pcall(function()
            for style, want in pairs(STYLES) do
                local s, list = fresh({ damage_numbers_style = style }), DamageNumbers.new()
                list:add(hit(CASCA, GOB, { weak_damage = true, target_bonus = 0.5 }), 100, 0, 1)
                for t, fade in pairs({ [0.5] = 1, [1.3] = 0.5, [1.4] = 0.25 }) do
                    draw(list, s, t)
                    eq(#rec.calls, 3 + want.lines, "all of it")
                    for _, c in ipairs(rec.calls) do
                        near((c.color >> 24) * (c.alpha or 1), 255 * opacity * fade, 1,
                            style .. " " .. c.fn .. " at " .. opacity .. ", " .. t .. " s")
                    end
                end
            end
        end)
        SceneText.HIT_OPACITY, SceneText.OPACITY = usual, others
        if not ok then error(err, 0) end
    end
end)

test("nothing raises for no number, no vocation, none and huge amounts", function()
    for _, style in ipairs({ "rise", "plates" }) do
        local s = fresh({ damage_numbers_style = style, damage_numbers_size = 3 })
        local list = DamageNumbers.new()
        draw(list, s, 0)
        eq(#rec.calls, 0, "nothing for nothing")
        list:add(hit(actor("x", "player", nil), GOB), 1e15, 0)
        list:add(hit(actor("y", "pawn", 77), GOB), 0.1, 0, 9)
        list:add(hit(nil, OGRE), 1, 0)
        draw(list, s, 0.1)
        eq(#rec.calls_of("text"), 2, style .. ": the amount shown as 0 waits")
    end
end)

test("a mark that fails is an error for the caller", function()
    for _, style in ipairs({ "rise", "plates" }) do
        local s = fresh({ damage_numbers_style = style })
        local list = DamageNumbers.new()
        list:add(hit(CASCA, GOB, { weak_damage = true }), 100, 0, 1)
        local mark = rec.back.mark
        rec.back.mark = function() error("the element is gone") end
        local err, where = UI.draw(list, s, 0)
        rec.back.mark = mark
        eq(type(err) == "string" and err:find("the element is gone", 1, true) ~= nil, true, style .. ": the error")
        eq(where, nil, "a fault of the drawing")
    end
end)

test("draw tells where it failed: only a projection, or the drawing", function()
    local s = fresh()
    local list = DamageNumbers.new()
    list:add(hit(GUTS, GOB, { point = at(100, 100) }), 10, 0, 1)
    list:add(hit(CASCA, GOB, { point = at(300, 100) }), 20, 0, 1)
    local function broken(x)
        project = function(p)
            if p.x == x then error("world_to_screen broke") end
            return { x = p.x, y = p.y }
        end
    end
    local none, nowhere = UI.draw(list, s, 0)
    eq(none, nil, "no error"); eq(nowhere, nil, "and no place")
    -- the first number's projection, then the last one's
    for _, x in ipairs({ 100, 300 }) do
        broken(x)
        local err, where = UI.draw(list, s, 0)
        eq(err:find("world_to_screen broke", 1, true) ~= nil, true, "the projection's error")
        eq(where, "projection", "nothing but the projection")
    end
    -- one number's projection and the other one's drawing: the drawing counts
    local text = rec.back.text
    rec.back.text = function() error("draw list broke") end
    for _, x in ipairs({ 100, 0 }) do
        broken(x)
        local err, where = UI.draw(list, s, 0)
        eq(err:find("draw list broke", 1, true) ~= nil, true, "the drawing's error")
        eq(where, nil, "not only the projection")
    end
    rec.back.text = text
    eq(select(2, UI.draw(list, nil, 0)), nil, "no settings: no projection's fault")
end)

i18n.set("en")
T.finish()
