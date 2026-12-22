package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local Canvas = require("DD2DamageMeter/native/canvas")
local Skin = require("DD2DamageMeter/native/skin")

local WHITE, RED = 0xFFFFFFFF, 0xFF0000FF
local K = Skin.FONT_K

-- A host that keeps what is made and written: el.p[name] = { a, b }, host.log = { { el, name, a, b } }.
local function new_host()
    local host = { made = {}, log = {}, generation = 1, limit = 1500, lacks = {} }
    function host:room() return self.limit - #self.made end
    function host:has(_, art) return art == nil or not self.lacks[art] end
    function host:full() self.was_full = true end
    function host:add(kind, art, parent)
        assert(self:has(kind, art), "made without its art")
        local el = { kind = kind, art = art, parent = parent, p = { Visible = { true } }, n = #self.made + 1 }
        self.made[el.n] = el
        return el
    end
    function host:set(el, name, a, b)
        assert(a == a and b == b, "not a number for " .. name)
        el.p[name] = { a, b }
        self.log[#self.log + 1] = { el, name, a, b }
    end
    return host
end

local host, canvas, px

local function world(h)
    px = 20
    host = new_host()
    canvas = Canvas.new({ px = function() return px end, width = function(s) return (utf8.len(s) or #s) * 0.5 end })
    canvas:begin(h or 1440)
end

-- One frame: draw(window list, back list) taken down, handed over and shown.
local function frame(draw, h)
    canvas:begin(h or canvas.h)
    draw(canvas.window, canvas.back)
    canvas:publish()
    host.log = {}
    return canvas:apply(host)
end

-- The elements seen, by kind (of the screen itself: no parts), in the order of their priorities.
local function seen(kind)
    local out = {}
    for _, el in ipairs(host.made) do
        if el.parent == nil and el.p.Visible[1] and (kind == nil or el.kind == kind) then out[#out + 1] = el end
    end
    table.sort(out, function(a, b) return a.p.Priority[1] < b.p.Priority[1] end)
    return out
end

local function at(el, x, y, w, h, what)
    what = what or "box"
    near(el.p.Position[1], x, 1e-9, what .. " x"); near(el.p.Position[2], y, 1e-9, what .. " y")
    if w then near(el.p.Size[1], w, 1e-9, what .. " w"); near(el.p.Size[2], h, 1e-9, what .. " h") end
end

local function parts(el)
    local out = {}
    for _, p in ipairs(host.made) do
        if p.parent == el then out[#out + 1] = p end
    end
    return out
end

test("nothing is written while a frame is taken down, and nothing shown before it is handed over", function()
    world()
    canvas.window:add_rect_filled({ 1, 2 }, { 3, 4 }, WHITE)
    eq(#host.made, 0, "nothing made")
    eq(canvas:has_frame(), false, "no frame")
    canvas:apply(host)
    eq(#host.made, 0, "still nothing")
    canvas:publish()
    eq(canvas:has_frame(), true, "a frame")
    eq(canvas:apply(host), true, "shown whole")
    eq(#host.made, 1, "one element")
end)

test("the points are taken at once: the callers fill the same tables anew", function()
    world()
    local P, Q = { 0, 0 }, { 0, 0 }
    frame(function(dl)
        P[1], P[2], Q[1], Q[2] = 10, 20, 40, 30
        dl:add_rect_filled(P, Q, WHITE, 0, 0)
        P[1], P[2], Q[1], Q[2] = 50, 60, 51, 61
        dl:add_rect_filled({ x = 100, y = 5 }, { x = 110, y = 15 }, RED)
    end)
    local r = seen("Rect")
    at(r[1], 10, 20, 30, 10); at(r[2], 100, 5, 10, 10)
    eq(r[1].p.Color[1], WHITE, "colour"); eq(r[2].p.Color[1], RED, "colour")
end)

test("rectangles sit on whole pixels, a thin one is a pixel, an empty or clear one is none", function()
    world()
    frame(function(dl)
        dl:add_rect_filled({ 10.4, 20.6 }, { 30.4, 20.9 }, WHITE)
        dl:add_rect_filled({ 10, 10 }, { 10, 20 }, WHITE)
        dl:add_rect_filled({ 10, 10 }, { 5, 20 }, WHITE)
        dl:add_rect_filled({ 10, 10 }, { 20, 20 }, 0x00FFFFFF)
    end)
    eq(#seen(), 1, "one")
    at(seen()[1], 10, 21, 20, 1)
end)

test("an unchanged frame writes nothing; a change writes only what differs", function()
    world()
    local x, s = 100, "Guts"
    local function draw(dl, back)
        back:back(0, 0, 400, 200, 1)
        dl:text(x, 40, WHITE, s, 20, "hud")
        dl:gauge(10, 80, 300, 6, 0.5, RED, 1)
        dl:crest(3, 5, 5, 40, 1)
    end
    frame(draw)
    local made = #host.made
    frame(draw)
    eq(#host.log, 0, "nothing written"); eq(#host.made, made, "nothing made")
    x = 101
    frame(draw)
    eq(#host.log, 1, "one setter"); eq(host.log[1][2], "Position", "the place")
    s = "Buts"
    frame(draw)
    eq(#host.log, 1, "one setter"); eq(host.log[1][2], "Message", "the text: its box has room")
    host.log = {}
    canvas:apply(host)
    eq(#host.log, 0, "a frame shown whole is not looked at again")
end)

test("a text: its font size, its place for the same digits' middle, room around it, its style once", function()
    world()
    frame(function(dl) dl:text(100, 50, 0x80FFFFFF, "12345678", 30, "number", 0.5) end)
    local t = seen("Text")[1]
    near(t.p.FontSize[1], 30 * K, 1e-9, "size")
    at(t, 100, math.floor(50 + 30 * (0.485 - 0.822 * K) + 0.5))
    eq(t.p.Color[1], 0x40FFFFFF, "its alpha halved")
    eq(t.p.Region[1] >= 8 * 0.5 * 30 * K + 2 * 30, true, "room for it: " .. t.p.Region[1])
    eq(t.p.Region[2] >= 1.6 * 30 * K, true, "and its height")
    eq(t.p.Style[1], "number", "style"); eq(t.p.Style[2], 1440, "for this display")
    frame(function(dl) dl:text(100, 50, WHITE, "9", 30, "number") end)
    eq(t.p.Style[1], "number", "the same element"); eq(t.p.Message[1], "9", "its new text")
    for _, w in ipairs(host.log) do eq(w[2] ~= "Style", true, "the style is not written again") end
    -- on another display it is
    frame(function(dl) dl:text(100, 50, WHITE, "9", 30, "number") end, 1080)
    eq(#host.log, 1, "one"); eq(host.log[1][2], "Style", "the style"); eq(t.p.Style[2], 1080, "for the new height")
end)

test("add_text draws in the menu's style at the current size, and each style has its own elements", function()
    world()
    px = 24
    frame(function(dl)
        dl:add_text({ 5, 6 }, WHITE, "menu")
        dl:text(1, 2, WHITE, "hud", nil, "hud")
        dl:text(1, 2, WHITE, "plain")
        dl:text(1, 2, WHITE, "")
        dl:text(1, 2, 0x00FFFFFF, "clear")
    end)
    local t = seen("Text")
    eq(#t, 3, "three texts")
    eq(t[1].p.Style[1], "menu", "add_text"); near(t[1].p.FontSize[1], 24 * K, 1e-9, "the current size")
    eq(t[2].p.Style[1], "hud", "hud"); eq(t[3].p.Style[1], "menu", "the default")
end)

test("a wrong call raises and leaves no half a command behind", function()
    world()
    local dl = canvas.window
    eq(pcall(dl.text, dl, 1, 2, WHITE, nil), false, "no text")
    eq(pcall(dl.text, dl, 1, 2, WHITE, "a", 20, "bold"), false, "no such style")
    eq(pcall(dl.text, dl, 0 / 0, 2, WHITE, "a"), false, "no number")
    eq(pcall(dl.add_rect_filled, dl, { 1 / 0, 1 }, { 1 / 0, 4 }, WHITE), true, "an empty one is none")
    eq(pcall(dl.add_rect_filled, dl, { 1, 1 }, { 1 / 0, 4 }, WHITE), false, "no end")
    eq(pcall(dl.add_rect_filled, dl, { 1, 1 }, { 3, 4 }, nil), false, "no colour")
    eq(pcall(dl.gauge, dl, 1, 1, 0 / 0, 4, 1, WHITE), true, "no width: no bar")
    eq(pcall(dl.gauge, dl, 1, 0 / 0, 9, 4, 1, WHITE), false, "no place")
    eq(pcall(dl.crest, dl, 1, 1, 1, nil), false, "no size")
    eq(dl.buf.n, 0, "nothing taken down")
end)

test("the order of the calls is the order of drawing, the background list under the window list", function()
    world()
    frame(function(dl, back)
        dl:add_rect_filled({ 0, 0 }, { 1, 1 }, WHITE)
        dl:text(0, 0, WHITE, "a", 20, "hud")
        back:text(0, 0, WHITE, "b", 20, "hud")
        dl:add_rect_filled({ 0, 0 }, { 2, 2 }, WHITE)
        back:add_rect_filled({ 0, 0 }, { 3, 3 }, WHITE)
        dl:gauge(0, 0, 100, 5, 1, RED, 1)
    end)
    local list = seen()
    local got = {}
    for i, el in ipairs(list) do got[i] = el.p.Message and el.p.Message[1] or el.p.Size and el.p.Size[1] or el.kind end
    eq(table.concat(got, " "), "b 3 1 a 2 Panel", "order")
end)

test("the priorities rise with the calls through any changes, within 16 bits, and one more piece moves few", function()
    world()
    math.randomseed(7)
    local function draw(ids)
        return function(dl, back)
            for i, id in ipairs(ids) do
                local list = i <= #ids // 3 and back or dl
                if id % 3 == 0 then
                    list:text(id, 0, WHITE, "t" .. id, 20, id % 2 == 0 and "hud" or "menu")
                elseif id % 3 == 1 then
                    list:add_rect_filled({ id, 0 }, { id + 5, 5 }, WHITE)
                else
                    list:crest(id % 10 + 1, id, 0, 20)
                end
            end
        end
    end
    local ids = {}
    for i = 1, 90 do ids[i] = i end
    for _ = 1, 400 do
        for _ = 1, math.random(3) do
            if #ids > 20 and math.random() < 0.5 then
                table.remove(ids, math.random(#ids))
            else
                table.insert(ids, math.random(#ids + 1), math.random(1000))
            end
        end
        while not frame(draw(ids)) do end
        local list = seen()
        eq(#list, #ids, "as many as drawn")
        for i, el in ipairs(list) do
            eq(el.p.Position[1], ids[i], "the " .. i .. "th in order")
            eq(i == 1 or el.p.Priority[1] > list[i - 1].p.Priority[1], true, "no two alike")
        end
        eq(list[#list].p.Priority[1] <= 65535, true, "16 bits")
    end
    -- a rectangle added in front of a hundred of the same kind
    world()
    local n = 100
    local function many(first)
        return function(dl)
            if first then dl:text(0, 0, WHITE, "new", 20, "hud") end
            for i = 1, n do dl:add_rect_filled({ i, 0 }, { i + 5, 5 }, WHITE) end
        end
    end
    while not frame(many(false)) do end
    frame(many(true))
    local moved = 0
    for _, w in ipairs(host.log) do
        if w[2] == "Priority" then moved = moved + 1 end
    end
    eq(moved <= 2, true, "priorities written: " .. moved)
end)

test("what is left over is hidden, not destroyed, and comes back", function()
    world()
    local n = 5
    local function draw(dl)
        for i = 1, n do dl:add_rect_filled({ i, 0 }, { i + 5, 5 }, WHITE) end
    end
    frame(draw)
    n = 2
    frame(draw)
    eq(#seen(), 2, "two seen"); eq(#host.made, 5, "five there"); eq(#host.log, 3, "three hidden, nothing else")
    frame(draw)
    eq(#host.log, 0, "hidden once")
    n = 4
    frame(draw)
    eq(#seen(), 4, "four seen"); eq(#host.made, 5, "none made")
    frame(function() end)
    eq(#seen(), 0, "an empty frame hides all")
end)

test("at most sixty elements a call: a big frame is completed by the next ones", function()
    world()
    local function draw(dl)
        for i = 1, 150 do dl:add_rect_filled({ i, 0 }, { i + 5, 5 }, WHITE) end
    end
    eq(frame(draw), false, "not whole yet")
    eq(#host.made, 60, "sixty")
    eq(canvas:apply(host), false, "nor now"); eq(#host.made, 120, "sixty more")
    eq(canvas:apply(host), true, "whole"); eq(#host.made, 150, "all")
    eq(#seen(), 150, "all seen")
    -- pieces of many parts are made whole or not at all
    world()
    local function bars(dl)
        for i = 1, 6 do dl:gauge(0, i * 20, 100, 5, 1, RED, 1) end
    end
    frame(bars)
    eq(#host.made <= 60, true, "made: " .. #host.made)
    local first = #host.made
    canvas:apply(host)
    eq(#seen("Panel"), 6, "six bars after two calls"); eq(#host.made > first, true, "completed")
end)

test("a full host takes no more, and the frame counts as shown", function()
    world()
    host.limit = 40
    local function draw(dl)
        for i = 1, 50 do dl:add_rect_filled({ i, 0 }, { i + 5, 5 }, WHITE) end
        dl:gauge(0, 0, 100, 5, 1, RED, 1)
    end
    frame(function(dl) dl:add_rect_filled({ 0, 0 }, { 5, 5 }, WHITE) end)
    eq(host.was_full, nil, "nothing told while there is room")
    eq(frame(draw), true, "whole as far as it goes")
    eq(#host.made, 40, "forty")
    eq(host.was_full, true, "and the host is told")
end)

test("what is drawn between two frames goes neither into the one handed over nor into the next", function()
    world()
    canvas:begin(1440)
    canvas.window:add_rect_filled({ 1, 0 }, { 5, 5 }, WHITE)
    canvas.back:add_rect_filled({ 2, 0 }, { 5, 5 }, WHITE)
    canvas:publish()
    canvas.window:add_rect_filled({ 3, 0 }, { 5, 5 }, WHITE)
    canvas.back:add_rect_filled({ 4, 0 }, { 5, 5 }, WHITE)
    canvas:apply(host)
    eq(#seen(), 2, "the frame's own two")
    frame(function(dl) dl:add_rect_filled({ 5, 0 }, { 9, 5 }, WHITE) end)
    eq(#seen(), 1, "one"); eq(seen()[1].p.Position[1], 5, "the next frame's")
end)

test("what one list leaves over serves the other, and neither moves the other's elements", function()
    world()
    local function draw(n_back, n_window)
        return function(dl, back)
            for i = 1, n_back do back:add_rect_filled({ i, 0 }, { i + 5, 5 }, WHITE) end
            for i = 1, n_window do dl:add_rect_filled({ 100 + i, 0 }, { 105 + i, 5 }, WHITE) end
        end
    end
    local function check(n_back, n_window)
        local list = seen()
        eq(#list, n_back + n_window, "seen")
        for i, el in ipairs(list) do
            eq(el.p.Position[1], i <= n_back and i or 100 + i - n_back, "the " .. i .. "th in order")
            eq(i == 1 or el.p.Priority[1] > list[i - 1].p.Priority[1], true, "no two alike")
            eq(el.p.Priority[1] < 32000, i <= n_back, "in its layer")
        end
    end
    frame(draw(30, 0)); check(30, 0)
    frame(draw(0, 30)); check(0, 30)
    eq(#host.made, 30, "none made for the other list")
    frame(draw(10, 25)); check(10, 25)
    eq(#host.made, 35, "only what both need together")
    frame(draw(9, 25)); check(9, 25)
    eq(#host.log, 1, "one hidden, and the window's elements stay as they are")
    math.randomseed(11)
    local top = 35
    for _ = 1, 300 do
        local a, b = math.random(0, 25), math.random(0, 25)
        top = math.max(top, a + b)
        while not frame(draw(a, b)) do end
        check(a, b)
    end
    eq(#host.made <= top, true, "never more than the fullest frame had: " .. #host.made .. " of " .. top)
end)

test("a host that lost its elements gets all of them anew, with every property", function()
    world()
    local function draw(dl) dl:text(1, 2, WHITE, "a", 20, "hud") end
    frame(draw)
    host.made, host.generation = {}, 2
    host.log = {}
    eq(canvas:apply(host), true, "the last frame is shown again without a new one")
    eq(#host.made, 1, "made anew"); eq(seen("Text")[1].p.Message[1], "a", "with its text")
    canvas:clear()
    eq(canvas:has_frame(), false, "no frame any more")
    canvas:forget()
    canvas:apply(host)
    eq(#host.made, 1, "nothing shown without a frame")
end)

test("an outline is four thin rectangles inside its edges", function()
    world()
    frame(function(dl) dl:add_rect({ 10, 10 }, { 110, 60 }, WHITE, 3, 0, 2) end)
    local r = seen("Rect")
    eq(#r, 4, "four")
    at(r[1], 10, 10, 100, 2, "top"); at(r[2], 10, 58, 100, 2, "bottom")
    at(r[3], 10, 12, 2, 46, "left"); at(r[4], 108, 12, 2, 46, "right")
    frame(function(dl) dl:add_rect({ 0, 0 }, { 2, 2 }, WHITE) end)
    eq(#seen("Rect"), 1, "a tiny one is filled")
end)

test("gradients: left to right or top to bottom, a plain one is a rectangle", function()
    world()
    frame(function(dl)
        dl:add_rect_filled_multi_color({ 0, 0 }, { 10, 4 }, RED, 0x000000FF, 0x000000FF, RED)
        dl:add_rect_filled_multi_color({ 0, 0 }, { 10, 4 }, RED, RED, 0x000000FF, 0x000000FF)
        dl:add_rect_filled_multi_color({ 0, 0 }, { 10, 4 }, RED, RED, RED, RED)
    end)
    local r = seen("Rect")
    eq(r[1].p.Across[1], RED, "left"); eq(r[1].p.Across[2], 0x000000FF, "right")
    eq(r[2].p.Down[1], RED, "top"); eq(r[2].p.Down[2], 0x000000FF, "bottom")
    eq(r[3].p.Color[1], RED, "one colour")
end)

test("diamonds are squares turned about their middle, a hollow one has a dark one over it", function()
    world()
    frame(function(dl)
        dl:add_quad_filled({ 50, 40 }, { 60, 50 }, { 50, 60 }, { 40, 50 }, RED)
        dl:add_quad({ 50, 40 }, { 60, 50 }, { 50, 60 }, { 40, 50 }, RED, 2)
    end)
    local r = seen("Rect")
    eq(#r, 3, "three")
    local side = 20 * math.sqrt(0.5)
    at(r[1], 50, 50, side, side); eq(r[1].p.Rotation[1], 45, "turned"); eq(r[1].p.ControlPoint[1], 5, "by its middle")
    near(r[2].p.Size[1], side + 2, 1e-9, "the outline's outer edge"); eq(r[2].p.Color[1], RED, "in its colour")
    near(r[3].p.Size[1], side - 2, 1e-9, "its inside"); eq(r[3].p.Color[1], Skin.HOLLOW, "dark")
end)

test("lines: straight ones are rectangles about their middle, others are turned", function()
    world()
    frame(function(dl)
        dl:add_line({ 10, 20 }, { 60, 20 }, WHITE, 2)
        dl:add_line({ 30, 90 }, { 30, 40 }, WHITE, 1)
        dl:add_line({ 0, 0 }, { 30, 40 }, WHITE, 2)
    end)
    local r = seen("Rect")
    at(r[1], 10, 19, 50, 2, "across"); at(r[2], 30, 40, 1, 50, "down")
    at(r[3], 15, 20, 50, 2, "slanting"); near(r[3].p.Rotation[1], math.deg(math.atan(40, 30)), 1e-9, "its slope")
end)

test("the soft backing: nine pieces that meet, reaching half their border outside", function()
    world()
    frame(function(_, back) back:back(100, 200, 1000, 800, 0.5) end)
    local p = seen("Panel")[1]
    at(p, 55, 155)
    near(p.p.Fade[1], 0.5, 0.01, "faded as a whole")
    local n = parts(p)
    eq(#n, 9, "nine")
    for i, el in ipairs(n) do
        eq(el.art, "soft", "sheet"); eq(el.p.Pattern[2], Skin.NINE.soft[i], "pattern " .. i)
        eq(el.p.Color[1], 0xA611110F, "tint")
    end
    at(n[1], 0, 0, 90, 90, "top left"); at(n[2], 90, 0, 810, 90, "top"); at(n[3], 900, 0, 90, 90, "top right")
    at(n[4], 0, 90, 90, 510, "left"); at(n[5], 90, 90, 810, 510, "middle"); at(n[9], 900, 600, 90, 90, "bottom right")
    -- moving it writes the panel alone
    frame(function(_, back) back:back(110, 200, 1010, 800, 0.5) end)
    eq(#host.log, 1, "one setter")
    -- a small one: the border is a third of its side
    frame(function(_, back) back:back(100, 100, 160, 130, 1) end)
    at(n[1], 0, 0, 10, 10, "small")
    frame(function(_, back) back:back(100, 100, 100, 130, 1) end)
    eq(#seen(), 0, "none without a width")
end)

test("leather over its soft edge, vines in two corners, the rule and the line, by the display's height", function()
    world(720)
    frame(function(dl)
        dl:leather(100, 100, 900, 600)
        dl:corners(100, 100, 900, 600)
        dl:rule(100, 900, 150, 8, 0.5)
        dl:line(100, 900, 200)
    end)
    local panel, pics, line = seen("Panel")[1], seen("Texture"), seen("Rect")[1]
    at(panel, 75, 75, nil, nil, "edge"); eq(parts(panel)[1].p.Color[1], 0xE60A0806, "dark")
    local leather = seen("Copy")[1]
    at(leather, 100, 100, 800, 500, "leather"); eq(leather.art, "leather", "the donor's look")
    eq(leather.p.Priority[1] > panel.p.Priority[1], true, "over its edge")
    at(pics[1], 97, 97, 115, 115, "top left"); eq(pics[1].p.Pattern[2], 4, "its vine")
    at(pics[2], 788, 488, 115, 115, "bottom right"); eq(pics[2].p.Pattern[2], 5, "its vine")
    at(pics[3], 100, 146, 800, 8, "rule"); eq(pics[3].p.Pattern[2], 12, "pattern")
    eq(pics[3].p.Color[1], 0x80FFFFFF, "a")
    at(line, 100, 200, 800, 1, "line"); eq(line.p.Color[1], 0xFF2C3A4A, "bronze")
end)

test("without the leather's look its dark edge still stands behind the text", function()
    world()
    host.lacks.leather, host.lacks.job = true, true
    eq(frame(function(dl)
        dl:leather(100, 100, 900, 600)
        dl:crest(1, 0, 0, 20)
        dl:text(1, 2, WHITE, "a", 20, "menu")
    end), true, "shown whole")
    eq(#seen("Panel"), 1, "the edge"); eq(#seen("Copy"), 0, "no leather"); eq(#seen("Text"), 1, "the text")
end)

test("crests by vocation, the question mark for any other", function()
    world()
    frame(function(dl)
        for i, job in ipairs({ 1, 10, 0, 11, "x" }) do dl:crest(job, i, 0, 50, 1) end
        dl:crest(nil, 6, 0, 50, 1)
        dl:crest(3.0, 7, 0, 50, 1)
    end)
    local got = {}
    for i, el in ipairs(seen("Texture")) do got[i] = el.p.Pattern[2] end
    eq(table.concat(got, " "), "0 9 10 10 10 10 2", "patterns")
end)

test("signs: true and a picture for a name the skin has, false for one it has not", function()
    world()
    local answers = {}
    frame(function(dl)
        for i, name in ipairs({ "Fire", "Light", "Faint", "Slash", "Magic", "nothing" }) do
            answers[i] = tostring(dl:icon(name, i, 0, 50, 0xFF8ADB9F, 1))
        end
        answers[7] = tostring(dl:icon(nil, 7, 0, 50, WHITE))
    end)
    eq(table.concat(answers, " "), "true true true false false false false", "answers")
    local s = seen("Texture")
    eq(#s, 3, "three"); eq(s[1].p.Pattern[2], 22, "fire"); eq(s[1].p.Color[1], 0xFF8ADB9F, "tinted")
    eq(s[2].p.Pattern[1], 1, "light: another sequence"); eq(s[2].p.Pattern[2], 3, "its pattern")
    eq(s[3].art, "status", "a")
    host.lacks.status = true
    frame(function(dl) dl:icon("Fire", 0, 0, 50, WHITE) end)
    frame(function(dl) answers[1] = dl:icon("Fire", 0, 0, 50, WHITE) end)
    eq(answers[1], false, "a game without that sheet: the caller writes the word")
end)

-- A gauge's parts by what they are.
local function gauge_parts(p)
    local g = {}
    for _, el in ipairs(parts(p)) do
        if el.kind == "Copy" then
            g[el.art] = el
        elseif el.kind == "Panel" then
            g.grey = el
        elseif el.kind == "Rect" then
            g.tint = el
        else
            g[el.p.Pattern[2] == 30 and "tick" or "light"] = el
        end
    end
    for _, el in ipairs(parts(g.grey)) do g[el.kind == "Rect" and "mask" or "lights"] = el end
    for _, el in ipairs(parts(g.lights)) do
        if el.kind == "Rect" then g.core = el elseif g.sparks then g.sparks2 = el else g.sparks = el end
    end
    return g
end

test("the bar is the boss's bar in another colour: every part by the unit", function()
    world()
    frame(function(dl) dl:gauge(100, 50, 400, 11, 0.5, 0xFF4080FF, 1) end) -- u = 2; r 255, g 128, b 64
    local p = seen("Panel")[1]
    at(p, 100, 53)                                     -- the middle of a plain bar 11 px high: 55.5, of 6 px: 53 + 3
    local g = gauge_parts(p)
    at(g.base, -4, -4, 408, 14, "base"); eq(g.base.p.Color[1], 0xCC2C2C2C, "base")
    eq(g.base.p.Priority[1], 0, "lowest")
    at(g.tick, 398, -3, 4, 12, "tick"); eq(g.tick.p.Priority[1], 1, "over the base")
    at(g.glow, -6, 3 - 24, 212, 48, "glow"); eq(g.glow.p.Priority[1], 20, "glow")
    eq(g.glow.p.Color[1], 0xE63A73E6, "the largest channel at 0.9")
    eq(g.grey.p.Saturation[1], 0.0, "grey"); eq(math.type(g.grey.p.Saturation[1]), "float", "a float")
    eq(g.grey.p.Priority[1], 50, "grey")
    at(g.mask, 0, 0, 200, 6, "mask"); eq(g.mask.p.MaskType[1], 2, "the mask"); eq(g.lights.p.Priority[1], 40, "lights")
    at(g.sparks, -620, -107, 2400, 400, "sparks"); eq(g.sparks.p.MaskType[1], 0, "the mask cuts them by the panel")
    at(g.core, 0, 2, 200, 2, "core"); eq(g.core.p.BlendType[1], 1, "adds"); eq(g.core.p.Color[1], 0x59FFFFFF, "core")
    at(g.tint, 0, 0, 200, 6, "tint"); eq(g.tint.p.Color[1], 0x804080FF, "tint"); eq(g.tint.p.Priority[1], 60, "tint")
    at(g.light, 110, 0, 90, 6, "light at the end of the fill"); eq(g.light.p.Priority[1], 100, "on top")
    for _, name in ipairs({ "base", "tick", "glow", "tint", "light" }) do eq(g[name].p.MaskType[1], 1, name) end
    eq(g.sparks2, nil, "one row of sparks is enough")
    near(p.p.Fade[1], 1, 1e-9, "seen")
end)

test("a bar's share: nothing filled leaves the base, a little is never less than four units, more is all", function()
    world()
    local share, w = 0, 400
    local function draw(dl) dl:gauge(100, 50, w, 11, share, RED, 1) end
    frame(draw)
    local g = gauge_parts(seen("Panel")[1])
    for _, name in ipairs({ "glow", "grey", "tint", "light" }) do eq(g[name].p.Visible[1], false, name .. " hidden") end
    eq(g.base.p.Visible[1], true, "the base stays")
    share = 0.001
    frame(draw)
    eq(g.mask.p.Size[1], 8, "four units"); eq(g.light.p.Size[1], 8, "its light no longer")
    eq(g.tint.p.Visible[1], true, "seen")
    share = 7
    frame(draw)
    eq(g.mask.p.Size[1], 400, "no more than the bar")
    share = 0 / 0
    frame(draw)
    eq(g.grey.p.Visible[1], false, "no number: nothing filled")
    share, w = 1, 5
    frame(draw)
    eq(g.mask.p.Size[1], 5, "a bar shorter than four units")
    share, w = 1, 2000
    frame(draw)
    g = gauge_parts(seen("Panel")[1])
    at(g.sparks2, 890 * 2, -107, 2400, 400, "a long bar has sparks to its end")
    w = 100
    frame(draw)
    eq(g.sparks2.p.Visible[1], false, "a short one again has not")
end)

test("a thin bar keeps the smallest unit, and its alpha fades all of it", function()
    world()
    frame(function(dl) dl:gauge(0, 100, 50, 3, 1, 0x80FFFFFF, 0.5) end)
    local p = seen("Panel")[1]
    near(gauge_parts(p).mask.p.Size[2], 3 * 0.8, 1e-9, "0.8 px a unit")
    near(p.p.Fade[1], 0.25, 0.01, "the colour's alpha and the piece's")
    frame(function(dl) dl:gauge(0, 100, 50, 3, 1, WHITE, 0) end)
    eq(#seen(), 0, "clear: none")
end)

test("a darker bar of the same colour: its fill and its glow by its brightness, full when none is given", function()
    world()
    local bright
    local function draw(dl) dl:gauge(100, 50, 400, 11, 0.5, 0xFF4080FF, 1, bright) end
    frame(draw)
    local g = gauge_parts(seen("Panel")[1])
    eq(g.tint.p.Color[1], 0x804080FF, "as bright as it goes"); eq(g.glow.p.Color[1], 0xE63A73E6, "the glow")
    bright = 0.7
    frame(draw)
    eq(g.tint.p.Color[1], 0x802D5AB3, "0.7 of it"); eq(g.glow.p.Color[1], 0xE62851A1, "the glow too")
    frame(draw)
    eq(#host.log, 0, "written once")
    bright = 1
    frame(draw)
    eq(g.tint.p.Color[1], 0x804080FF, "back"); eq(g.glow.p.Color[1], 0xE63A73E6, "the glow")
end)

test("a bar made without its frames gets them when they come", function()
    world()
    host.lacks.base, host.lacks.glow = true, true
    local function draw(dl) dl:gauge(100, 50, 400, 11, 0.5, RED, 1) end
    frame(draw)
    local p = seen("Panel")[1]
    eq(gauge_parts(p).base, nil, "no base")
    host.lacks = {}
    frame(draw)
    local g = gauge_parts(p)
    at(g.base, -4, -4, 408, 14, "base"); at(g.glow, -6, -21, 212, 48, "glow")
    frame(draw)
    eq(#host.log, 0, "and then nothing more")
end)

test("a bar made before its pictures gets them when they come", function()
    world()
    host.lacks.hud = true
    local function draw(dl) dl:gauge(100, 50, 2000, 11, 0.5, RED, 1) end
    frame(draw)
    local p = seen("Panel")[1]
    eq(gauge_parts(p).tick, nil, "no end mark"); eq(gauge_parts(p).sparks, nil, "no sparks")
    frame(draw)
    eq(#host.log, 0, "nothing is written while they are missing")
    host.lacks = {}
    frame(draw)
    local g = gauge_parts(p)
    at(g.tick, 1998, -3, 4, 12, "tick"); at(g.sparks, -620, -107, 2400, 400, "sparks")
    at(g.sparks2, 890 * 2, -107, 2400, 400, "the second sparks"); at(g.light, 910, 0, 90, 6, "light")
    eq(g.tick.p.Priority[1], 1, "over the base"); eq(g.light.p.Priority[1], 100, "on top")
    frame(draw)
    eq(#host.log, 0, "and then nothing more")
    -- a full host gives a late part no more room than any other
    world()
    host.lacks.hud, host.lacks.base = true, true
    frame(draw)
    host.lacks, host.limit = {}, #host.made
    frame(draw)
    eq(#host.made, host.limit, "none made")
end)

test("a text's width is that of the font size it is drawn at", function()
    world()
    near(canvas:text_width("abcd", 10), 4 * 0.5 * 10 * K, 1e-9, "width")
end)

T.finish()
