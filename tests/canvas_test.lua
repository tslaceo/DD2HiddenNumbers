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
    function host:has(kind, art) return not self.lacks[kind] and (art == nil or not self.lacks[art]) end
    function host:full() self.was_full = true end
    function host:lend_page() self.lent = (self.lent or 0) + 1 end
    function host:add(kind, art, parent)
        assert(self:has(kind, art), "made without its art")
        if self.fails and self.fails(kind, art) then
            self.lacks[art or kind] = true    -- as the host: not there any more, till it is found again
            if kind == "Circle" or art == "item" or art == "ring" then self.lacks.Wedge = true end
            return nil
        end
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
local epoch = 0                    -- of the widths: a test that changes them raises it, as the host does

-- The n-th picture asked for from now on is not made: its sheet is gone.
local function fail_at(n)
    host.fails = function(kind)
        if kind ~= "Texture" then return false end
        n = n - 1
        return n == 0
    end
end

local function world(h)
    px = 20
    host = new_host()
    canvas = Canvas.new({ px = function() return px end, epoch = function() return epoch end,
        width = function(s) return (utf8.len(s) or #s) * 0.5 end, stretch = function(raster) return 1 end })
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
        dl:text(x, 40, WHITE, s, 20, "scene")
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
    frame(function(dl) dl:text(100, 50, 0x80FFFFFF, "12345678", 30, "scene", 0.5) end)
    local t = seen("Text")[1]
    near(t.p.FontSize[1], 30 * K, 1e-9, "size across"); near(t.p.FontSize[2], 30 * K, 1e-9, "and down")
    at(t, 100, math.floor(50 + 30 * (0.485 - 0.822 * K) + 0.5))
    eq(t.p.Color[1], 0x40FFFFFF, "its alpha halved")
    eq(t.p.Region[1] >= 8 * 0.5 * 30 * K + 2 * 30, true, "room for it: " .. t.p.Region[1])
    eq(t.p.Region[2] >= 1.6 * 30 * K, true, "and its height")
    eq(t.p.Style[1], "scene", "style"); near(t.p.Style[2], 30 * K / 28, 1e-9, "its shade as large as the text")
    frame(function(dl) dl:text(100, 50, WHITE, "9", 30, "scene") end)
    eq(t.p.Style[1], "scene", "the same element"); eq(t.p.Message[1], "9", "its new text")
    for _, w in ipairs(host.log) do eq(w[2] ~= "Style", true, "the style is not written again") end
    -- on another display only the glyphs are made at another size
    frame(function(dl) dl:text(100, 50, WHITE, "9", 30, "scene") end, 1080)
    eq(#host.log, 1, "one"); eq(host.log[1][2], "Raster", "the glyphs' size, by that height")
end)

test("a text's glyphs are made at twice its size at 1080, as those of the game's menus and control hints",
    function()
    world()
    local px, rest, style = 0, nil, "scene"
    local function draw(dl) dl:text(100, 50, WHITE, "12", px / K, style, 1, rest and rest / K) end
    local function raster(size, h, s)
        px, style = size, s or "scene"
        frame(draw, h)
        return seen("Text")[1].p.Raster[1]
    end
    -- a text of 28 at 1080, made at 56
    eq(raster(28, 1080), 56, "1080"); eq(raster(28 * 4 / 3, 1440), 56, "1440"); eq(raster(56, 2160), 56, "2160")
    frame(draw, 2160)
    eq(#host.log, 0, "not written again")
    eq(raster(57, 2160), 56, "a little larger: the same")
    for _, w in ipairs(host.log) do eq(w[2] ~= "Raster", true, "not written again for that") end
    -- the menus' texts: 18 at 1080, made at 36
    eq(raster(18, 1080, "menu"), 36, "leather, 1080"); eq(raster(24, 1440, "menu"), 36, "leather, 1440")
    eq(raster(80, 1440), 120, "a large one"); eq(raster(2, 1440), 8, "never below 8")
    -- no display draws a glyph larger than it was made: up to 2160 lines the game only ever makes it smaller
    for size = 8, 60, 0.25 do
        eq(raster(size * 4 / 3, 1440) >= size * 4 / 3 - 2, true, "1440, " .. size)
        eq(raster(size * 2, 2160) >= size * 2 - 2, true, "2160, " .. size)
    end
    -- few different ones, over the scene and on leather
    for _, s in ipairs({ "scene", "menu" }) do
        local sizes, n = {}, 0
        for size = 12, 60, 0.25 do
            local r = raster(size, 1440, s)
            eq(math.type(r), "integer", "a whole number")
            local want = 2 * 0.75 * size
            near(r, s == "menu" and math.min(64, want) or want, 2, s .. ": twice its size at 1080")
            if not sizes[r] then sizes[r], n = true, n + 1 end
        end
        eq(n <= 21, true, s .. ": few different ones: " .. n)
    end
    -- the game keeps them all: up to the largest a setting makes (a crit's 18 px × 1.4, both sizes at their most)
    local sizes, n = {}, 0
    for size = 1, 18 * 1.4 * 2 * 3 * K, 0.25 do
        local r = Skin.raster("scene", size, 1080)
        if not sizes[r] then sizes[r], n = true, n + 1 end
    end
    eq(n <= 90, true, "whatever the settings go through: " .. n)
    -- a size that is animated keeps the one of the size it comes to rest at
    rest = 28 * 4 / 3
    raster(50, 1440)
    for _, size in ipairs({ 48, 42, 39, 37.5 }) do eq(raster(size, 1440), 56, "on the way at " .. size) end
end)

test("on leather the glyphs are never made larger than at 64, as in the game's menus", function()
    world()
    -- the title of the mod's full screen, 42 units, on displays of every size and on one that is less wide
    for _, d in ipairs({ { 1280, 720 }, { 1920, 1080 }, { 2560, 1440 }, { 3440, 1440 }, { 3840, 2160 },
            { 1280, 800 } }) do
        local size = 42 * math.min(d[1] / 1920, d[2] / 1080)
        frame(function(dl) dl:text(100, 50, WHITE, "Hidden Numbers", size / K, "menu") end, d[2])
        eq(seen("Text")[1].p.Raster[1], 64, "the title, " .. d[1] .. "x" .. d[2])
    end
    for size, want in pairs({ [18] = 36, [20] = 40, [24] = 48, [28] = 56, [32] = 64, [33] = 64, [200] = 64 }) do
        eq(Skin.raster("menu", size, 1080), want, "a text of " .. size)
    end
    eq(Skin.raster("scene", 42, 1080), 84, "over the scene as before")
end)

test("a text is as wide as its glyphs come out at the size they are made at: over the scene, on leather, at rest",
    function()
    world()
    local STRETCH = { [36] = 1.02, [56] = 1.01 }
    canvas = Canvas.new({ px = function() return px end, epoch = function() return epoch end,
        width = function(s) return (utf8.len(s) or #s) * 0.5 end,
        stretch = function(raster) return STRETCH[raster] or error("no such size: " .. raster) end })
    canvas:begin(1440)
    local size = 24 / K
    near(canvas:text_width("12", size, "scene"), 24 * 1.02, 1e-9, "over the scene")
    near(canvas:text_width("12", size, "menu"), 24 * 1.02, 1e-9, "on leather")
    near(canvas:text_width("12", size), 24 * 1.02, 1e-9, "on leather unless told, as it is drawn")
    near(canvas:text_width("12", 40 / K, "scene", 28 * 4 / 3 / K), 40 * 1.01, 1e-9, "one that comes to rest at 28")
    near(canvas:number_width("1 2", size, "scene"), 36 * 1.02, 1e-9, "a number")
    near(canvas:number_width("1 2", size), 36 * 1.02, 1e-9, "a number on leather")
    near(canvas:number_width("<1", size, "scene"), 24 * 1.02, 1e-9, "one that is drawn as a text")
end)

test("a text with narrower letters: as high as ever, in its place, its glyphs made as those beside it", function()
    world()
    local narrow = 0.9
    local function draw(dl)
        dl:text(100, 50, WHITE, "12345678", 30, "menu", nil, nil, narrow)
        dl:text(100, 90, WHITE, "12345678", 30, "menu")
    end
    frame(draw)
    local t, beside = seen("Text")[1], seen("Text")[2]
    near(t.p.FontSize[1], 0.9 * 30 * K, 1e-9, "across"); near(t.p.FontSize[2], 30 * K, 1e-9, "down")
    eq(t.p.Raster[1], beside.p.Raster[1], "the glyphs' size")
    eq(t.p.Position[1], 100, "x"); eq(beside.p.Position[2] - t.p.Position[2], 40, "on its line")
    local whole = canvas:text_width("12345678", 30, "menu")
    near(canvas:text_width("12345678", 30, "menu", nil, 0.9), 0.9 * whole, 1e-9, "its width")
    frame(draw)
    eq(#host.log, 0, "not written again")
    narrow = 0.85
    frame(draw)
    eq(#host.log, 1, "one setter"); eq(host.log[1][2], "FontSize", "the font's size")
    -- its element serves one with letters as wide as ever
    narrow = nil
    frame(draw)
    near(t.p.FontSize[1], 30 * K, 1e-9, "as wide again")
end)

test("a number and a key's sign have letters as wide as high", function()
    world()
    frame(function(dl)
        dl:number(1, 2, WHITE, "12", 20, "menu")
        dl:key("F7", 50, 50, 20)
    end)
    eq(#seen("Text"), 2, "both")
    for _, t in ipairs(seen("Text")) do
        near(t.p.FontSize[1], 20 * K, 1e-9, "across"); near(t.p.FontSize[2], 20 * K, 1e-9, "down")
    end
end)

-- The canvas with a face whose signs differ in width.
local EM = { ["1"] = 0.4, ["7"] = 0.6, [" "] = 0.25, ["%"] = 0.8, ["/"] = 0.3 }
local asked = 0                    -- how many widths were
local function uneven()
    world()
    canvas = Canvas.new({ px = function() return px end, epoch = function() return epoch end, width = function(s)
        asked = asked + 1
        local w = 0
        for ch in s:gmatch(utf8.charpattern) do w = w + (EM[ch] or 0.5) end
        return w
    end, stretch = function(raster) return 1 end })
    canvas:begin(1440)
end

-- Where the signs of a number's text come out: { { sign, left edge, width } } and the width of all, in px, for a face
-- of the widths EM and the size k. "<SIZE n> </SIZE>" is a space of the size n.
local function laid_out(message, k)
    local out, x, at = {}, 0, 1
    while at <= #message do
        local n, stop = message:match("^<SIZE (%d+)> </SIZE>()", at)
        if n then
            x, at = x + tonumber(n) * EM[" "], stop
        else
            local ch = message:match("^" .. utf8.charpattern, at)
            local w = (EM[ch] or 0.5) * k
            out[#out + 1] = { ch, x, w }
            x, at = x + w, at + #ch
        end
    end
    return out, x
end

local function plain(message)
    return (message:gsub("<SIZE %d+> </SIZE>", ""))
end

test("a number is one text: small spaces make each digit as wide as the widest, other signs are as wide as they are",
    function()
    uneven()
    frame(function(dl) dl:number(100, 50, 0x80FFFFFF, "17 1%", 20, "scene", 0.5) end)
    local t, k = seen("Text"), 20 * K
    eq(#t, 1, "one element"); t = t[1]
    -- a 1 lacks 0.2 em of 24 px: 19 of the spaces that are 0.25 px wide
    eq(t.p.Message[1], "<SIZE 9> </SIZE>1<SIZE 10> </SIZE>7 <SIZE 9> </SIZE>1<SIZE 10> </SIZE>%", "its text")
    eq(t.p.Tags[1], true, "its tags are read"); eq(t.p.Style[1], "scene", "its style")
    eq(t.p.Color[1], 0x40FFFFFF, "its alpha"); near(t.p.FontSize[1], k, 1e-9, "its size")
    at(t, 100, math.floor(50 + 20 * (0.485 - 0.822 * K) + 0.5))
    local w = canvas:number_width("17 1%", 20)
    near(w, (3 * 0.6 + 0.25 + 0.8) * k, 1e-9, "its width: three cells, the space and the sign")
    local _, real = laid_out(t.p.Message[1], k)
    near(real, w, 0.5 * EM[" "], "as wide as it says")
    eq(t.p.Region[1] >= w + 2 * 20, true, "room for it, not for its tags: " .. t.p.Region[1])
    eq(t.p.Region[1] <= w + 2 * 20 + 64, true, "and no more")
    local dl = canvas.window
    eq(pcall(dl.number, dl, 1, 2, WHITE, nil), false, "no text"); eq(dl.buf.n, 0, "nothing taken down")
end)

test("the digits of numbers of one shape stand under each other, whatever they are, at any size", function()
    uneven()
    for _, px in ipairs({ 9.3, 12, 14, 20, 31.5 }) do
        local first, k = nil, px * K
        for _, s in ipairs({ "94 844 / 288 000 · 1 210 · 50%", "11 111 / 111 111 · 1 111 · 11%",
            "77 777 / 777 777 · 7 777 · 77%", "17 171 / 717 171 · 7 171 · 17%" }) do
            frame(function(dl) dl:number(0, 50, WHITE, s, px, "scene") end)
            local message = seen("Text")[1].p.Message[1]
            eq(plain(message), s, "its signs")
            local signs, w = laid_out(message, k)
            near(w, canvas:number_width(s, px), 0.5 * EM[" "], "the width of " .. s .. " at " .. px)
            first = first or signs
            for i, sign in ipairs(signs) do
                near(sign[2] + sign[3] / 2, first[i][2] + first[i][3] / 2, 2 * EM[" "],
                    "the middle of sign " .. i .. " of " .. s .. " at " .. px)
            end
        end
    end
end)

test("a number that changes is one message, and nothing moves", function()
    uneven()
    local s = "12 340 / 18 000 · 69%"
    local function draw(dl) dl:number(100, 50, WHITE, s, 20, "scene") end
    frame(draw)
    local made, w = #host.made, canvas:number_width(s, 20)
    for _, now in ipairs({ "12 347 / 18 000 · 69%", "11 111 / 18 000 · 61%" }) do
        s = now
        frame(draw)
        eq(#host.log, 1, "one property"); eq(host.log[1][2], "Message", "its text")
        eq(plain(host.log[1][3]), s, "the new one")
        eq(canvas:number_width(s, 20), w, "as wide as before")
    end
    eq(#host.made, made, "none made")
    frame(draw)
    eq(#host.log, 0, "nothing for the same number")
end)

test("a number with a tie goes where it is told after the frame is shown, and nothing else does", function()
    world()
    local function draw(x)
        return function(_, back)
            back:number(x, 50, WHITE, "12", 20, "scene", nil, "a")
            back:number(x, 90, WHITE, "34", 20, "scene")
            back:number(x, 130, WHITE, "56", nil, "scene", nil, "b")
        end
    end
    local function by_text(s)
        for _, el in ipairs(seen("Text")) do
            if el.p.Message[1] == s then return el.p.Position end
        end
    end
    local to = { a = { 107.6, 61.4 }, b = { 300, 200 } }
    local asked = 0
    local function place(tie)
        asked = asked + 1
        if to[tie] then return to[tie][1], to[tie][2] end
    end
    eq(canvas:tied(), false, "no frame")
    canvas:follow(host, place)
    canvas:begin(1440)
    draw(100)(canvas.window, canvas.back)
    eq(canvas:tied(), false, "not handed over")
    canvas:publish()
    eq(canvas:tied(), true, "handed over")
    canvas:follow(host, place)
    eq(asked, 0, "nothing of it is there yet")
    canvas:apply(host)
    local still = by_text("34")
    host.log = {}
    canvas:follow(host, place)
    eq(asked, 2, "asked for the two")
    eq(#host.log, 2, "their places alone are written"); eq(host.log[1][2] .. host.log[2][2], "PositionPosition", "a")
    eq(by_text("34"), still, "the one without stays")
    canvas:follow(host, place)
    eq(#host.log, 2, "there already: nothing written")
    -- the same as a frame drawn there
    local a, b = by_text("12"), by_text("56")
    frame(function(_, back)
        back:number(107.6, 61.4, WHITE, "12", 20, "scene")
        back:number(300, 200, WHITE, "56", 20, "scene")
    end)
    eq(canvas:tied(), false, "none in this frame")
    eq(T.str(by_text("12")) .. T.str(by_text("56")), T.str(a) .. T.str(b), "to the pixel")
    canvas:follow(host, place)
    eq(asked, 4, "nothing asked")
    -- one that is told nothing stays where the frame has it
    to.a = nil
    frame(draw(400))
    canvas:follow(host, place)
    eq(by_text("12")[1], 400, "stays"); eq(by_text("56")[1], 300, "goes")
    -- a frame handed over and not shown yet: the elements are still the last one's
    asked = 0
    for _ = 1, 2 do
        canvas:begin(1440)
        draw(500)(canvas.window, canvas.back)
        canvas:publish()
        canvas:follow(host, place)
    end
    eq(asked, 0, "nothing asked")
end)

test("a number with a tie whose element is not made, or is gone with its screen, is not touched", function()
    world()
    host.limit = 1
    local asked = 0
    local function place()
        asked = asked + 1
        return 1, 1
    end
    local function draw(_, back)
        back:number(100, 50, WHITE, "12", 20, "scene", nil, 1)
        back:number(100, 90, WHITE, "34", 20, "scene", nil, 2)
        back:number(100, 90, 0x00FFFFFF, "56", 20, "scene", nil, 3)
    end
    frame(draw)
    canvas:follow(host, place)
    eq(asked, 1, "no room for the second, and nothing is to be seen of the third")
    host.generation, host.log = 2, {}
    canvas:follow(host, place)
    eq(#host.log, 0, "another screen: the elements are not touched"); eq(asked, 1, "nor is anything asked")
end)

test("the tags of a number are never read in another text, and a \"<\" of its own is a letter", function()
    uneven()
    local name = "<COLOR ff0000>Guts"
    local function names(dl) for i = 1, 3 do dl:text(1, i, WHITE, name, 20, "scene") end end
    local function numbers(dl) for i = 1, 3 do dl:number(1, i, WHITE, "11", 20, "scene") end end
    for _, draw in ipairs({ names, numbers, names, function(dl) numbers(dl); names(dl) end, numbers }) do
        frame(draw)
        for _, el in ipairs(seen("Text")) do
            local tags = el.p.Tags ~= nil and el.p.Tags[1]
            eq(tags, el.p.Message[1] ~= name, "tags of " .. el.p.Message[1])
        end
    end
    -- a number with a "<" of its own is drawn as any text is
    frame(function(dl) dl:number(1, 2, WHITE, "<1%", 20, "scene") end)
    local t = seen("Text")
    eq(#t, 1, "one"); eq(t[1].p.Message[1], "<1%", "as it is"); eq(t[1].p.Tags, nil, "without tags")
    eq(canvas:number_width("<1%", 20), canvas:text_width("<1%", 20), "its width is that text's")
end)

test("a number that does not change is made once: no width is asked for it again, nothing is left behind", function()
    uneven()
    local texts = {}
    for i = 1, 30 do texts[i] = ("%d 844 / 288 000 · %d%%"):format(90 + i, i) end
    local function draw(dl)
        for i = 1, 30 do
            dl:number(10, 10 * i, WHITE, texts[i], 18, "scene")
            dl:number(400, 10 * i, WHITE, texts[i], 14, "scene") -- the same at another size
            canvas:number_width(texts[i], 18)
        end
    end
    for _ = 1, 3 do frame(draw) end
    local first = seen("Text")[1].p.Message[1]
    local before = asked
    collectgarbage(); collectgarbage("stop")
    local kb = collectgarbage("count")
    for _ = 1, 50 do canvas:begin(1440); draw(canvas.window); canvas:publish() end
    kb = collectgarbage("count") - kb
    collectgarbage("restart")
    eq(asked, before, "no width asked"); eq(kb < 1, true, "nothing made: " .. kb .. " KB in 50 frames")
    frame(draw)
    eq(#host.log, 0, "nor written"); eq(seen("Text")[1].p.Message[1], first, "the same text")
end)

test("the numbers kept are not kept for ever: many that change, at many sizes, take no more room", function()
    uneven()
    local function many(from)
        for f = from, from + 40 do
            frame(function(dl)
                for i = 1, 200 do dl:number(1, i, WHITE, tostring(f * 1000 + i), 20 + (f % 7) / 10, "scene") end
            end)
        end
    end
    many(1)
    collectgarbage(); collectgarbage()
    local kb = collectgarbage("count")
    for i = 1, 5 do many(i * 100) end
    collectgarbage(); collectgarbage()
    eq(collectgarbage("count") - kb < 400, true, "KB more: " .. collectgarbage("count") - kb)
end)

test("another face: the small spaces are made anew by its widths", function()
    uneven()
    local function draw(dl) dl:number(100, 50, WHITE, "11", 20, "scene") end
    frame(draw)
    local before = seen("Text")[1].p.Message[1]
    local one, space = EM["1"], EM[" "]
    EM["1"], epoch = 0.5, epoch + 1
    frame(draw)
    local after = seen("Text")[1].p.Message[1]
    eq(after ~= before, true, "a wider 1 lacks less")
    near(select(2, laid_out(after, 20 * K)), 1.2 * 20 * K, 0.13, "as wide")
    EM[" "], epoch = 0.5, epoch + 1
    frame(draw)
    eq(seen("Text")[1].p.Message[1] ~= after, true, "a wider space: fewer of them")
    near(select(2, laid_out(seen("Text")[1].p.Message[1], 20 * K)), 1.2 * 20 * K, 0.25, "as wide")
    -- as long as no width is known all of them are the same guess
    EM[" "], epoch = 0, epoch + 1
    frame(draw)
    eq(seen("Text")[1].p.Message[1], "11", "a face whose space has no width: the plain digits")
    EM["1"], EM[" "] = one, space
end)

test("a text's shade is as large as the text, on any display, and of the size it comes to rest at", function()
    world()
    local px, rest = 0, nil
    local function draw(dl) dl:text(100, 50, WHITE, "12", px / K, "scene", 1, rest and rest / K) end
    local function shade(size, h)
        px = size
        frame(draw, h)
        return seen("Text")[1].p.Style
    end
    for _, c in ipairs({ { 28, 1080, 1 }, { 28, 1440, 1 }, { 14, 1080, 0.5 }, { 42, 2160, 1.5 } }) do
        local p = shade(c[1], c[2])
        eq(p[1], "scene", "style"); near(p[2], c[3], 1e-9, "the speech's shade at " .. c[1] .. " px")
    end
    frame(draw, 2160)
    eq(#host.log, 0, "not written again")
    rest = 28
    shade(40, 1440)
    for _, size in ipairs({ 36, 33, 30, 28 }) do
        near(shade(size, 1440)[2], 1, 1e-9, "on the way at " .. size)
        for _, w in ipairs(host.log) do eq(w[2] ~= "Style", true, "not written again on the way") end
    end
    -- a number's is the same
    frame(function(dl) dl:number(1, 2, WHITE, "7", 14 / K, "scene") end, 1080)
    near(seen("Text")[1].p.Style[2], 0.5, 1e-9, "a number's")
end)

test("add_text draws in the menu's style at the current size, and each style has its own elements", function()
    world()
    px = 24
    frame(function(dl)
        dl:add_text({ 5, 6 }, WHITE, "menu")
        dl:text(1, 2, WHITE, "scene", nil, "scene")
        dl:text(1, 2, WHITE, "plain")
        dl:text(1, 2, WHITE, "")
        dl:text(1, 2, 0x00FFFFFF, "clear")
    end)
    local t = seen("Text")
    eq(#t, 3, "three texts")
    eq(t[1].p.Style[1], "menu", "add_text"); near(t[1].p.FontSize[1], 24 * K, 1e-9, "the current size")
    eq(t[2].p.Style[1], "scene", "scene"); eq(t[3].p.Style[1], "menu", "the default")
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
        dl:text(0, 0, WHITE, "a", 20, "scene")
        back:text(0, 0, WHITE, "b", 20, "scene")
        dl:add_rect_filled({ 0, 0 }, { 2, 2 }, WHITE)
        back:add_rect_filled({ 0, 0 }, { 3, 3 }, WHITE)
        dl:gauge(0, 0, 100, 5, 1, RED, 1)
    end)
    local list = seen()
    local got = {}
    for i, el in ipairs(list) do got[i] = el.p.Message and el.p.Message[1] or el.p.Size and el.p.Size[1] or el.kind end
    eq(table.concat(got, " "), "b 3 1 a 2 Panel", "order")
end)

test("the priorities rise with the calls through any changes, and one more piece moves few", function()
    world()
    math.randomseed(7)
    local function draw(ids)
        return function(dl, back)
            for i, id in ipairs(ids) do
                local list = i <= #ids // 3 and back or dl
                if id % 3 == 0 then
                    list:text(id, 0, WHITE, "t" .. id, 20, id % 2 == 0 and "scene" or "menu")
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
        eq(list[#list].p.Priority[1] <= 8191, true, "as many as the game tells apart")
    end
    -- a rectangle added in front of a hundred of the same kind
    world()
    local n = 100
    local function many(first)
        return function(dl)
            if first then dl:text(0, 0, WHITE, "new", 20, "scene") end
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

-- The game lays our elements over each other by their priority modulo 8192: all of them have to be below that, those of
-- the background list (the first n_back) below those of the window list.
local function check_order(what, n_back)
    local list, last = seen(), -1
    for i, el in ipairs(list) do
        local n = el.p.Priority[1]
        local lo, hi = 0, 4095
        if i > n_back then lo, hi = 4096, 8191 end
        if math.type(n) ~= "integer" or n < lo or n > hi then
            error(string.format("%s: the %dth of %d, %d back, has the priority %s", what, i, #list, n_back, n), 2)
        end
        if n <= last then error(what .. ": two alike or falling at " .. i, 2) end
        last = n
    end
    return list, last
end

-- A stage of two lists of pieces (rectangles, texts and crests mixed; each knows its own x): piece() makes one, show
-- draws them all, looks at the order of what is seen and gives the priorities written in the last call.
local function stage()
    local st, next_id = { back = {}, window = {} }, 0
    local function draw_list(list, pieces)
        for _, p in ipairs(pieces) do
            if p.kind == 1 then
                list:add_rect_filled({ p.id, 0 }, { p.id + 5, 5 }, WHITE)
            elseif p.kind == 2 then
                list:text(p.id, 0, WHITE, "t", 20, "scene")
            else
                list:crest(1, p.id, 0, 20)
            end
        end
    end
    local function draw(dl, back)
        draw_list(back, st.back)
        draw_list(dl, st.window)
    end
    function st.piece()
        next_id = next_id + 1
        return { id = next_id, kind = math.random(3) }
    end
    function st.show(what)
        while not frame(draw) do end
        local n = #st.back
        local list = check_order(what, n)
        eq(#list, n + #st.window, what .. ": all of them")
        for i, el in ipairs(list) do
            local p = i <= n and st.back[i] or st.window[i - n]
            if el.p.Position[1] ~= p.id then error(what .. ": another one is the " .. i .. "th") end
        end
    end
    return st
end

test("the priorities are below 8192, the back list's below the window's: long lists, many pieces put in between",
    function()
    math.randomseed(11)
    -- as many as the host makes at most (1500): in both lists, nearly all in the one, nearly all in the other
    for _, n in ipairs({ { 750, 750 }, { 20, 1480 }, { 1480, 20 } }) do
        world()
        host.limit = 5000      -- the kinds change by chance, and what is left over of one is kept
        local st = stage()
        for i = 1, n[1] do st.back[i] = st.piece() end
        for i = 1, n[2] do st.window[i] = st.piece() end
        local what = n[1] .. " and " .. n[2]
        st.show(what)
        -- pieces put in at one place again and again, at the front and all over; as many taken away
        for round = 1, 150 do
            for _, name in ipairs({ "back", "window" }) do
                local pieces, before = st[name], #st[name]
                for _ = 1, 5 do table.insert(pieces, math.min(500, #pieces // 2) + 1, st.piece()) end
                table.insert(pieces, 1, st.piece())
                for _ = 1, 3 do table.insert(pieces, math.random(#pieces + 1), st.piece()) end
                while #pieces > before do table.remove(pieces, math.random(#pieces)) end
            end
            st.show(what .. ", round " .. round)
        end
    end
end)

test("the priorities are below 8192 when a list has gone through all of its own and starts anew", function()
    world()
    local n, front = 600, false
    local function draw_list(list)
        if front then list:text(0, 0, WHITE, "t", 20, "scene") end
        for i = 1, n do list:add_rect_filled({ i, 0 }, { i + 5, 5 }, WHITE) end
        if not front then list:text(0, 0, WHITE, "t", 20, "scene") end
    end
    -- the text now before all the others, now after them: each time they climb over it
    local highest, anew = 0, 0
    for round = 1, 24 do
        while not frame(function(dl, back)
            draw_list(back)
            draw_list(dl)
        end) do end
        local list, last = check_order("round " .. round, n + 1)
        eq(#list, 2 * (n + 1), "all of them")
        eq(list[front and 1 or n + 1].kind, "Text", "the text in its place")
        if last < highest then anew = anew + 1 end
        highest, front = last, not front
    end
    eq(anew > 0, true, "it did start anew")
end)

test("more pieces than a list has priorities for: the last ones are left out, and the host is told", function()
    world()
    host.limit = 100000
    local function draw(dl, back)
        for i = 1, 4200 do back:add_rect_filled({ i, 0 }, { i + 5, 5 }, WHITE) end
        for i = 1, 30 do dl:add_rect_filled({ 10000 + i, 0 }, { 10005 + i, 5 }, WHITE) end
    end
    while not frame(draw) do end
    local list = seen()
    local n = #list - 30
    check_order("too many", n)
    eq(n >= 1500 and n <= 4096, true, "no fewer than the host makes in all: " .. n)
    for i = 1, n do eq(list[i].p.Position[1], i, "the first ones") end
    eq(list[#list].p.Position[1], 10030, "the window's are all there"); eq(host.was_full, true, "told")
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
        for i = 1, 12 do dl:gauge(0, i * 20, 100, 5, 1, RED, 1) end
    end
    frame(bars)
    eq(#host.made <= 60, true, "made: " .. #host.made)
    local first = #host.made
    canvas:apply(host)
    eq(#seen("Panel"), 12, "twelve bars after two calls"); eq(#host.made > first, true, "completed")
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
            eq(el.p.Priority[1] < 4096, i <= n_back, "in its layer")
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
    local function draw(dl) dl:text(1, 2, WHITE, "a", 20, "scene") end
    frame(draw)
    host.made, host.generation = {}, 2
    host.log = {}
    eq(canvas:apply(host), true, "the last frame is shown again without a new one")
    eq(#host.made, 1, "made anew"); eq(seen("Text")[1].p.Message[1], "a", "with its text")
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
    frame(function(_, back) back:back(110, 200, 1010, 800, 0.5, 0xD4030201) end)
    eq(seen("Panel")[1], p, "the same one"); near(p.p.Fade[1], 0.5, 0.01, "as faint")
    for i, el in ipairs(n) do eq(el.p.Color[1], 0xD4030201, "a colour of its own: " .. i) end
    -- a small one: the border is a third of its side
    frame(function(_, back) back:back(100, 100, 160, 130, 1) end)
    at(n[1], 0, 0, 10, 10, "small")
    frame(function(_, back) back:back(100, 100, 100, 130, 1) end)
    eq(#seen(), 0, "none without a width")
end)

test("leather over its soft edge, the rule and the line, by the display's height", function()
    world(720)
    frame(function(dl)
        dl:leather(100, 100, 900, 600)
        dl:rule(100, 900, 150, 8, 0.5)
        dl:line(100, 900, 200)
    end)
    local panel, pics, line = seen("Panel")[1], seen("Texture"), seen("Rect")[1]
    at(panel, 75, 75, nil, nil, "edge"); eq(parts(panel)[1].p.Color[1], 0xE60A0806, "dark")
    local leather = seen("Copy")[1]
    at(leather, 100, 100, 800, 500, "leather"); eq(leather.art, "leather", "the donor's look")
    eq(leather.p.Priority[1] > panel.p.Priority[1], true, "over its edge")
    at(pics[1], 100, 146, 800, 8, "rule"); eq(pics[1].art, "line", "its sheet")
    eq(pics[1].p.Pattern[2], 12, "pattern"); eq(pics[1].p.Color[1], 0x80FFFFFF, "a")
    at(line, 100, 200, 800, 1, "line"); eq(line.p.Color[1], 0xFF2C3A4A, "bronze")
end)

-- A line as it is drawn: its beginning, its size and how it is turned.
local function seam_at(el, x, y, w, h, turn, what)
    at(el, x, y, w, h, what)
    eq(el.p.ControlPoint[1], 4, what .. ": from the middle of its left end"); eq(el.p.Rotation[1], turn, what)
    eq(el.p.MaskType[1], 1, what .. ": cut by nothing")
end

-- How much of the length it is drawn at a line of the game's is to be seen: the rest of it fades out at its end.
local SEEN = 0.957

test("the game's own lines: right or down, each to be seen to where it is asked to end", function()
    world(1440)
    local function draw(dl)
        dl:seam("items_line", 100.5, 200.25, 700.5, 200.25)
        dl:seam("items_line", 100, 200, 100, 260, 0.5)
        dl:seam("guild_line", 100, 300, 700, 300)
    end
    frame(draw)
    local k = 1440 / 1080
    local lines = seen("Copy")
    eq(#lines, 3, "three"); eq(#seen("Rect"), 0, "and no plain ones")
    eq(lines[1].art .. " " .. lines[2].art .. " " .. lines[3].art, "items_line items_line guild_line", "each screen's")
    seam_at(lines[1], 100.5, 200.25, 600 / SEEN, 3 * k, 0, "across")
    seam_at(lines[2], 100, 200, 60 / SEEN, 3 * k, 90, "down")
    eq(lines[1].p.Color[1], 0xFFFFFFFF, "as it is"); eq(lines[2].p.Color[1], 0x80FFFFFF, "faded")
    frame(draw)
    eq(#host.log, 0, "nothing more to write")
    frame(function(dl) dl:seam("items_line", 100, 200, 100, 200) dl:seam("items_line", 100, 200, 100, 260, 0) end)
    eq(#seen(), 0, "none without a length or a strength")
    eq(pcall(function() canvas.window:seam("leather", 1, 2, 3, 2) end), false, "no line of the game's")
end)

test("a line of the game's ends where it is asked to, short or long, on a display of any height", function()
    for _, h in ipairs({ 720, 1080, 1440, 2160 }) do
        for art in pairs(Skin.SEAM.seen) do
            for _, length in ipairs({ 30, 49.5, 194.5, 527, 1054 }) do
                world(h)
                frame(function(dl)
                    dl:seam(art, 100, 300, 100 + length, 300)
                    dl:seam(art, 100, 300, 100, 300 + length)
                end)
                for i, el in ipairs(seen("Copy")) do
                    local what = table.concat({ h, art, length, i == 1 and "across" or "down" }, " ")
                    near(el.p.Size[1] * SEEN, length, 1e-6, what); near(el.p.Size[2], 3 * h / 1080, 1e-9, what)
                end
            end
        end
    end
end)

test("without the game's lines plain strips in their colour, whole pixels, two at least", function()
    for _, c in ipairs({ { 720, 2 }, { 1080, 2 }, { 1440, 3 }, { 2160, 4 } }) do
        local h, thick = c[1], c[2]
        world(h)
        host.lacks.items_line = true
        local function draw(dl)
            dl:seam("items_line", 100.4, 200, 700.4, 200)
            dl:seam("items_line", 100, 200, 100, 260, 0.5)
            dl:seam("guild_line", 100, 300, 700, 300)
        end
        frame(draw)
        frame(draw)
        local r = seen("Rect")
        eq(#r, 2, h .. ": two strips"); eq(#seen("Copy"), 1, h .. ": the other screen's is there")
        at(r[1], 100, math.floor(200 - thick / 2 + 0.5), 600, thick, h .. " across")
        at(r[2], math.floor(100 - thick / 2 + 0.5), 200, thick, 60, h .. " down")
        eq(r[1].p.Color[1], 0xFF2D3A4B, "the colour of the game's"); eq(r[2].p.Color[1], 0x802D3A4B, "faded")
        host.lacks = {}
        frame(draw)
        frame(draw)
        eq(#seen("Rect"), 0, h .. ": the game's again, once they are there"); eq(#seen("Copy"), 3, h .. ": all")
    end
end)

test("a line of the game's that cannot be made after all is a plain strip in the very next frame", function()
    world(1440)
    host.fails = function(_, art) return art == "items_line" end
    local function draw(dl)
        dl:seam("items_line", 100, 200, 700, 200)
        dl:seam("guild_line", 100, 300, 700, 300)
    end
    eq(frame(draw), true, "shown whole without it")
    eq(#seen("Copy"), 1, "the other screen's is there"); eq(#seen("Rect"), 0, "it was to be the game's")
    frame(draw)
    eq(#seen("Rect"), 1, "a strip"); eq(#seen("Copy"), 1, "the other screen's is left alone")
end)

test("the strip of a chosen row: the light on what is selected, in dim grey", function()
    world()
    frame(function(dl)
        dl:select(100, 100, 400, 168)
        dl:strip(100, 200, 400, 268)
        dl:strip(100, 300, 400, 368, 0.5)
        dl:strip(100, 400, 100, 468)
    end)
    local p = seen("Panel")
    eq(#p, 3, "an empty one is none")
    local function color(panel) return parts(panel)[5].p.Color[1] end
    eq(color(p[1]), 0xFFFFFFFF, "the light"); eq(color(p[2]), 0xFF6A726E, "grey")
    near(p[2].p.Fade[1], 0.5, 0.005, "half clear"); near(p[3].p.Fade[1], 0.25, 0.005, "faded")
    for i, y in ipairs({ 100, 200, 300 }) do eq(p[i].p.Position[2], y, "its top") end
end)

test("a key's sign: the game's tag, read, its middle where asked", function()
    world(1440)
    frame(function(dl)
        dl:key("PAGE_U", 500, 300, 20)
        dl:key("F7", 600, 300, 20, 0.5)
        dl:number(700, 300, WHITE, "17", 20)
        dl:text(800, 300, WHITE, "<ICON KEY_F7>", 20)
    end)
    local t = seen("Text")
    eq(t[1].p.Message[1], "<ICON KEY_PAGE_U>", "the tag")
    eq(t[2].p.Message[1], "<ICON KEY_F7>", "its digit is left alone")
    eq(t[1].p.Tags[1], true, "read"); eq(t[4].p.Tags, nil, "not in a text")
    local size = 20 * K
    near(t[1].p.FontSize[1], size, 1e-9, "as large as the words beside it")
    near(t[1].p.Position[1] + 0.845 * size, 500, 0.51, "its middle")
    near(t[1].p.Position[2] + 0.78 * size, 300, 0.51, "height")
    eq(t[1].p.Color[1], Skin.KEY.color, "its colour")
    eq(t[2].p.Color[1] >> 24, 0x80, "faded")
    for _, bad in ipairs({ "", "F7>", "a b", 7 }) do
        eq(pcall(function() canvas.window:key(bad, 0, 0, 20) end), false, "no tag: " .. tostring(bad))
    end
end)

test("an enemy's badge: true and its picture for a number the sheet has one of, false for the others", function()
    world()
    local answers = {}
    frame(function(dl)
        for i, n in ipairs({ 21, 50, 19, 41, 0 }) do answers[i] = tostring(dl:badge(n, i, 0, 64, 0.5)) end
        answers[6] = tostring(dl:badge(nil, 6, 0, 64))
    end)
    eq(table.concat(answers, " "), "true true false false false false", "the answers")
    local pics = seen("Texture")
    eq(#pics, 2, "two"); eq(pics[1].art, "badge", "the sheet")
    eq(pics[1].p.Pattern[2], 21, "a"); eq(pics[2].p.Pattern[2], 50, "b")
    at(pics[1], 1, 0, 64, 64); eq(pics[1].p.Color[1], 0x80FFFFFF, "faded")
    world()
    host.lacks.badge = true
    eq(frame(function(dl) dl:badge(21, 1, 0, 64) dl:crest(1, 0, 0, 50) end), true, "shown whole without the sheet")
    eq(#seen("Texture"), 1, "the crest alone")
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

local WEAK, RESIST = 0xFF8ADB9F, 0xFF7C86E8
local ELEMENTS = { { "Fire", 0, 22, 0xFF288CFF }, { "Ice", 0, 23, 0xFFFFC878 }, { "Thunder", 0, 24, 0xFF46DCFF },
    { "Light", 1, 3, 0xFFB4F0FF } }

-- The two on a coloured corner's panel: the mask and the copy of the sign.
local function corner_parts(panel)
    local p = parts(panel)
    eq(#p, 2, "a mask and a copy")
    if p[1].kind == "Rect" then return p[1], p[2] end
    return p[2], p[1]
end

test("an element's sign has two colours: the caller's, and over it in the corner the element's own", function()
    world()
    for _, ink in ipairs({ WEAK, RESIST }) do
        for h, size in pairs({ [1080] = 38, [1440] = 50 }) do    -- a boss's sign: 37.5 on a display 1080 px high
            frame(function(dl)
                for i, e in ipairs(ELEMENTS) do dl:icon(e[1], 100 * i, 7, 37.5 * h / 1080, ink) end
            end, h)
            local signs, corners = seen("Texture"), seen("Panel")
            eq(#signs, 4, "four signs"); eq(#corners, 4, "four corners")
            for i, e in ipairs(ELEMENTS) do
                local sign, corner = signs[i], corners[i]
                eq(sign.p.Color[1], ink, e[1] .. ": the sword says what it means"); at(sign, 100 * i, 7, size, size)
                eq(corner.p.Priority[1] > sign.p.Priority[1], true, "over it")
                eq(i == 4 or corner.p.Priority[1] < signs[i + 1].p.Priority[1], true, "under the next one")
                at(corner, 100 * i, 7)
                local mask, copy = corner_parts(corner)
                eq(mask.p.MaskType[1], 2, "the mask"); at(mask, 0, 0, 0.45 * size, 0.5 * size, "the corner")
                eq(copy.art, "status", "a copy"); eq(copy.p.MaskType[1], 0, "cut by it"); at(copy, 0, 0, size, size)
                eq(copy.p.Pattern[1], e[2], e[1] .. ": of the same picture"); eq(copy.p.Pattern[2], e[3], "pattern")
                eq(copy.p.Color[1], e[4], e[1] .. ": in its own colour")
                eq(mask.p.Priority[1] > copy.p.Priority[1], true, "the mask before what it cuts")
            end
        end
    end
    local function row(dl) for i, e in ipairs(ELEMENTS) do dl:icon(e[1], 100 * i, 7, 50, RESIST) end end
    frame(row, 1440)
    frame(row)
    eq(#host.log, 0, "nothing is written again")
    frame(function(dl) dl:icon("Fire", 0, 0, 50, 0x80FFFFFF & WEAK, 0.5) end)
    eq(seen("Texture")[1].p.Color[1] >> 24, 0x40, "faded")
    local _, copy = corner_parts(seen("Panel")[1])
    eq(copy.p.Color[1], 0x40288CFF, "and its corner as much")
    frame(function(dl) eq(dl:icon("Fire", 0, 0, 50, 0), true, "asked only") end)
    eq(#seen(), 0, "nothing is drawn")
end)

test("a sign that is no element's has one colour, also where an element's was", function()
    world()
    local name = "Fire"
    local function draw(dl) dl:icon(name, 5, 6, 40, WEAK) end
    frame(draw)
    eq(#host.made, 4, "an element's sign: its picture, a panel, a mask and a copy")
    name = "Faint"
    frame(draw)
    eq(#seen("Texture"), 1, "a status"); eq(seen("Texture")[1].p.Pattern[2], 4, "its picture")
    eq(#seen("Panel"), 0, "no coloured corner")
    name = "Ice"
    frame(draw)
    local _, copy = corner_parts(seen("Panel")[1])
    eq(copy.p.Pattern[2], 23, "another element: its picture"); eq(copy.p.Color[1], 0xFFFFC878, "its colour")
    eq(#host.made, 4, "all of them were there")
    frame(function() end)
    eq(#seen(), 0, "hidden together")
end)

test("a sign whose corner cannot be made has one colour, and the row goes on", function()
    local function row(dl)
        for i, name in ipairs({ "Fire", "Faint", "Ice" }) do eq(dl:icon(name, 50 * i, 6, 40, WEAK), true, name) end
        dl:text(1, 2, WHITE, "after", 20, "scene")
    end
    world()
    host.lacks.Mask = true
    eq(frame(row), true, "a game without masks: whole all the same")
    eq(#seen("Texture"), 3, "the signs"); eq(#seen("Panel"), 0, "no corners"); eq(#seen("Text"), 1, "what is after")

    world()
    host.limit = 6
    frame(row)
    eq(#seen("Texture"), 3, "no room for the second corner: the signs"); eq(host.was_full, true, "it is told")

    -- the sheet goes between the sign and the copy for its corner, and comes back
    world()
    fail_at(2)
    frame(row)
    eq(seen("Texture")[1].p.Color[1], WEAK, "the first sign")
    for _, panel in ipairs(seen("Panel")) do eq(#parts(panel), 0, "no mask without what it cuts") end
    host.fails, host.lacks = nil, {}
    frame(row)
    eq(#seen("Texture"), 3, "the signs"); eq(#seen("Panel"), 2, "the elements' corners")
    for i, color in ipairs({ 0xFF288CFF, 0xFFFFC878 }) do
        local mask, copy = corner_parts(seen("Panel")[i])
        eq(copy.p.Color[1], color, "in its colour"); at(mask, 0, 0, 18, 20, "the corner")
        at(copy, 0, 0, 40, 40)
    end
end)

-- What a mark has on its panel: the mask (a single sword's), the dark copy, the sign and the copy that adds its light.
local function mark_parts(panel)
    local mask, dark, sign, light
    for _, p in ipairs(parts(panel)) do
        if p.kind == "Rect" then mask = p
        elseif p.p.Blend then light = p
        elseif p.p.Color[1] & 0xFFFFFF == 0 then dark = p
        else sign = p end
    end
    return mask, dark, sign, light
end

local GOLD = 0xCC4CB8E6
local SWORD, SWORDS = Skin.MARKS.sword, Skin.MARKS.swords

-- Where the point px, py of a sign's picture is on the screen, `el` the picture on `panel`; nil: on the panel itself.
local function point_of(panel, el, px, py)
    local x, y = el.p.Position[1], el.p.Position[2]
    if panel then x, y = x + panel.p.Position[1], y + panel.p.Position[2] end
    return x + px / 96 * el.p.Size[1], y + py / 96 * el.p.Size[2]
end

test("the dark edge of a mark is about a pixel wide at 1080p, whole pixels, and wider with it", function()
    for _, w in ipairs({ { 5, 1 }, { 17.1, 1 }, { 22.5, 1 }, { 42, 1 }, { 46, 2 }, { 63, 2 }, { 94.5, 3 } }) do
        local edge = Skin.mark_edge(w[1])
        eq(edge, w[2], "of one " .. w[1] .. " high"); eq(math.type(edge), "integer", "whole")
    end
end)

-- The mark `name` asked h high at x, y in GOLD, alone on a panel: how wide it is said to be, that what is seen of the
-- sign is there, a dark copy left of it and above it by its edge under it, its light over it. -> panel, mask, dark, sign
local function one_mark(name, x, y, h)
    world()
    local M, wide = Skin.MARKS[name], nil
    eq(frame(function(dl) wide = dl:mark(name, x, y, h, GOLD) end), true, "whole at once")
    near(wide, h * M.w / M.h, 1e-9, "as wide as it is seen")
    local panel, edge = seen()[1], Skin.mark_edge(h)
    eq(#seen(), 1, "one"); eq(panel.kind, "Panel", "a panel")
    local mask, dark, sign, light = mark_parts(panel)
    eq(dark.p.Priority[1] < sign.p.Priority[1] and sign.p.Priority[1] < light.p.Priority[1], true, "in this order")
    for _, el in ipairs({ dark, sign, light }) do
        eq(el.art, "status", "the sheet")
        eq(el.p.Pattern[1], M.seq, "sequence"); eq(el.p.Pattern[2], M.pat, "pattern")
        eq(el.p.Color[1], el == dark and GOLD & 0xFF000000 or GOLD, "in the colour asked, the dark one as solid")
        eq(el.p.Blend and el.p.Blend[1], el == light and 1 or nil, "only the last adds")
        eq(el.p.Position[1] >= 0 and el.p.Position[2] >= 0, true, "from the panel's corner on")
        local by = el == dark and edge or 0
        local x0, y0 = point_of(panel, el, M.x, M.y)
        local x1, y1 = point_of(panel, el, M.x + M.w, M.y + M.h)
        near(x0, x - by, 0.51, "left at " .. h); near(y0, y - by, 0.51, "top"); near(x1, x + wide - by, 0.51, "right")
        near(y1, y + h - by, 0.51, "bottom")
    end
    near(dark.p.Position[1], sign.p.Position[1] - edge, 1e-9, "by whole pixels, however it is rounded")
    near(dark.p.Position[2], sign.p.Position[2] - edge, 1e-9, "")
    for _, v in ipairs(panel.p.Position) do eq(v, math.floor(v), "on whole pixels") end
    return panel, mask, dark, sign
end

-- Numbers that look like chance and are the same each time.
local function chance()
    local rng = 7
    return function(from, to)
        rng = (rng * 16807) % 2147483647
        return from + (to - from) * rng / 2147483647
    end
end

test("a mark of two swords: where it was asked, over a dark copy, under its light", function()
    local some = chance()
    for i = 1, 200 do
        local panel, mask = one_mark("swords", some(-50, 3000), some(-50, 1500), i < 10 and 17.1 or some(6, 200))
        eq(mask, nil, "nothing is cut"); eq(panel.p.MaskMode, nil, ""); eq(#host.made, 4, "elements in all")
    end
end)

test("a mark of one sword: a sign of the game's without its corner, cut out on whole pixels at every size and place",
    function()
    local hx, hy = SWORD.hole[1], SWORD.hole[2]
    local some = chance()
    for i = 1, 400 do
        local h = i < 10 and 22.5 or some(6, 200)
        local panel, mask, dark, sign = one_mark("sword", some(-50, 3000), some(-50, 1500), h)
        eq(#host.made, 5, "elements in all"); eq(panel.p.MaskMode[1], 2, "the panel's mask is a hole")
        eq(mask.p.MaskType[1], 2, "the mask"); eq(mask.p.Priority[1] < dark.p.Priority[1], true, "before the others")
        eq(mask.p.Position[1], 0, "from the panel's corner"); eq(mask.p.Position[2], 0, "")
        for _, v in ipairs(mask.p.Size) do eq(v, math.floor(v), "on whole pixels") end
        for _, el in ipairs(parts(panel)) do
            if el ~= mask then eq(el.p.MaskType[1], 0, "cut by it") end
        end
        -- the empty point between the element and the sword is the hole's corner
        local at_x, at_y = point_of(nil, sign, hx, hy)
        near(at_x, mask.p.Size[1], 1e-6, "the hole ends right of the element")
        near(at_y, mask.p.Size[2], 1e-6, "and under it")
        -- of the dark copy the element, which ends at 43, 46, goes farther into the hole: nothing of it is seen
        at_x, at_y = point_of(nil, dark, 43, 46)
        eq(at_x < mask.p.Size[1] and at_y < mask.p.Size[2], true, "its element ends inside of the hole")
    end
end)

test("a mark that moves writes its place alone, one that stands nothing; it fades with its colour", function()
    world()
    local x, color, alpha = 100, WHITE, nil
    local function draw(dl)
        dl:mark("sword", x, 40, 22.5, color, alpha)
        dl:mark("swords", 200, 40, 17.1, color, alpha)
        dl:text(230, 40, WHITE, "970", 18, "scene")
    end
    frame(draw)
    local made = #host.made
    frame(draw)
    eq(#host.log, 0, "nothing written")
    x = 133
    frame(draw)
    eq(#host.log, 1, "one setter"); eq(host.log[1][2], "Position", "the panel's place")
    alpha = 0.5
    frame(draw)
    local order = seen()
    eq(#order, 3, "two marks and the number")
    eq(order[1].kind .. order[2].kind .. order[3].kind, "PanelPanelText", "in their order")
    for i = 1, 2 do
        local _, dark, sign, light = mark_parts(order[i])
        eq(sign.p.Color[1] >> 24, 0x80, "faded"); eq(light.p.Color[1] >> 24, 0x80, "its light too")
        eq(dark.p.Color[1], 0x80000000, "and the dark copy")
    end
    local _, _, sign, light = mark_parts(order[1])
    eq(#host.made, made, "nothing made again")
    -- a whole window that fades
    canvas:begin(1440)
    canvas:fade(0.5)
    alpha = nil
    draw(canvas.window)
    canvas:publish()
    canvas:apply(host)
    eq(sign.p.Color[1] >> 24, 0x80, "with the window"); eq(light.p.Color[1] >> 24, 0x80, "")
end)

test("a mark of no colour is only asked for; a name the skin does not have is an error", function()
    world()
    frame(function(dl)
        near(dl:mark("sword", 0, 0, 66, 0x00FFFFFF), 67, 1e-9, "it can be had, and so wide it would be")
        near(dl:mark("swords", 0, 0, 72, 0), 83, 1e-9, "the other")
        near(dl:mark("swords", 0, 0, 72, WHITE, 0), 83, 1e-9, "faded out")
        eq(pcall(dl.mark, dl, "axe", 0, 0, 10, WHITE), false, "no such mark")
        eq(pcall(dl.mark, dl, "sword", 0 / 0, 0, 10, WHITE), false, "no place")
        eq(pcall(dl.mark, dl, "swords", 0, 0, 0 / 0, WHITE), false, "no size")
    end)
    eq(#host.made, 0, "nothing is drawn")
end)

test("where the game cannot draw a mark it says so, and the caller draws another", function()
    -- what is lacking, and which mark is still to be had without it
    for lacking, there in pairs({ status = {}, Mask = { swords = true }, MaskMode = { swords = true } }) do
        world()
        host.lacks[lacking] = true
        frame(function() end)                  -- it is known from the first frame shown on
        local before = #host.made
        frame(function(dl)
            for _, name in ipairs({ "sword", "swords" }) do
                eq(dl:mark(name, 0, 0, 20, 0) ~= nil, there[name] == true, lacking .. ": asked for " .. name)
                eq(dl:mark(name, 0, 0, 20, WHITE) ~= nil, there[name] == true, lacking .. ": " .. name)
            end
        end)
        eq(#host.made - before, there.swords and 4 or 0, lacking .. ": what is made")
        host.lacks = {}
        frame(function() end)
        frame(function(dl) eq(dl:mark("sword", 0, 0, 20, WHITE) ~= nil, true, lacking .. ": it is there again") end)
        eq(#seen("Panel"), 1, "and seen"); eq(mark_parts(seen("Panel")[1]) ~= nil, true, "with its hole")
    end
end)

test("a hole the game refuses leaves no element's corner behind", function()
    world()
    local set = host.set
    function host:set(el, name, ...)
        if name == "MaskMode" then self.lacks.MaskMode = true return end -- as the host: not written any more
        set(self, el, name, ...)
    end
    local function draw(dl) return dl:mark("sword", 10, 10, 20, WHITE) end
    frame(draw)
    eq(#seen("Texture"), 0, "nothing of the picture")
    for _, el in ipairs(host.made) do eq(el.art, nil, "nor on a panel") end
    frame(function(dl) eq(draw(dl), nil, "and it is told") end)
end)

test("a mark whose copies cannot be made is drawn without them, and has them later", function()
    for name, first in pairs({ sword = 5, swords = 4 }) do
        world()
        local add, asked = host.add, 0
        function host:add(kind, art, parent)
            asked = asked + (art and 1 or 0)
            if art and asked > 1 then return nil end
            return add(self, kind, art, parent)
        end
        local function draw(dl) dl:mark(name, 10, 10, 20, GOLD) end
        frame(draw)
        local _, dark, sign, light = mark_parts(seen("Panel")[1])
        eq(sign ~= nil, true, name .. ": the sign"); eq(dark == nil and light == nil, true, name .. ": alone")
        host.add = add
        frame(draw)
        eq(#host.made, first, name .. ": all of it")
        _, dark, sign, light = mark_parts(seen("Panel")[1])
        eq(dark.p.Priority[1] < sign.p.Priority[1] and sign.p.Priority[1] < light.p.Priority[1], true, "in its order")
    end
end)

test("marks take no elements when few are left: the numbers beside them need theirs", function()
    world()
    local n, numbers = 0, 0
    local function draw(dl)
        n = 0
        for i = 1, numbers do
            local name = i % 3 == 0 and "swords" or "sword"
            if dl:mark(name, 10 * i, 10, 20, WHITE) then
                n = n + 1
            else
                dl:add_quad_filled({ 5, 0 }, { 10, 5 }, { 5, 10 }, { 0, 5 }, WHITE)
            end
            dl:text(10 * i, 40, WHITE, tostring(i), 18, "scene")
        end
    end
    host.limit = 200
    for i = 1, 40 do                       -- as many as there can be, one more each frame
        numbers = i
        eq(frame(draw), true, "whole with " .. i)
        eq(#seen("Text"), i, "every number is there")
        for _, panel in ipairs(seen("Panel")) do eq(#parts(panel) >= 3, true, "a mark with all its copies") end
        eq(#seen("Panel") + #seen("Rect"), i, "each with a mark: " .. i)
    end
    eq(n > 10 and n < 40, true, "not all have a sword: " .. n); eq(host.was_full, nil, "there was always room")
    local kept = n
    for _ = 1, 5 do frame(draw) end
    eq(n, kept, "the same ones go on having them")
    -- a sword whose elements are there is drawn although no more can be made
    frame(function() end)
    frame(function(dl) eq(dl:mark("sword", 0, 0, 20, WHITE) ~= nil, true, "its own elements serve it") end)
end)

-- What a dial has on its panels: its picture, a copy that adds its light and, on the one in colours, the mask.
local function dial_parts(panel)
    local pic, mask, light
    for _, p in ipairs(parts(panel)) do
        if p.kind == "Circle" then mask = p elseif p.p.Blend then light = p else pic = p end
    end
    return pic, mask, light
end
-- What lies under them on the screen itself: the dark disc.
local function dial_ground()
    for _, el in ipairs(seen("Texture")) do
        if el.art == "disc" then return el end
    end
    return nil
end

test("an item's picture that greys: a grey one, over it one in its colours that a part of a circle cuts", function()
    world()
    frame(function(dl) eq(dl:dial(1009, 700, 500, 64, 90), true, "drawn") end)
    local panels = seen("Panel")
    eq(#panels, 2, "the grey one, the coloured one")
    local grey, bright = panels[1], panels[2]
    at(grey, 668, 468); at(bright, 668, 468)
    local under = dial_parts(grey)
    eq(grey.p.Saturation[1], 0, "grey"); eq(bright.p.Saturation, nil, "in its colours")
    eq(under.p.MaskType, nil, "the grey one is whole"); at(under, 0, 0, 64, 64, "the grey picture")
    local pic, mask = dial_parts(bright)
    eq(pic.art, "item", "of the items' sheet"); at(pic, 0, 0, 64, 64, "the picture")
    eq(under.p.ItemIcon[1], 1009, "the item's picture"); eq(pic.p.ItemIcon[1], 1009, "the same")
    eq(pic.p.MaskType[1], 0, "cut by"); eq(mask.p.MaskType[1], 2, "the mask")
    eq(pic.p.Priority[1], 40, "small priorities inside of a panel"); eq(mask.p.Priority[1], 50, "the mask's")
    eq(mask.p.ControlPoint[1], 5, "by its middle"); at(mask, 32, 32, 96, 96, "past the corners of the picture")
    eq(mask.p.Arc[1], 90, "the coloured part begins where the time is"); eq(mask.p.Arc[2], 360, "and ends at twelve")
end)

test("under an item's picture the disc of the game's own signs", function()
    world()
    frame(function(dl) dl:dial(1009, 700, 500, 56, 90) end)
    local disc = dial_ground()
    local grey, bright = table.unpack(seen("Panel"))
    eq(Skin.SHEETS.disc, "Gui/ui01/Common/statuseffect/UVS_statuseffect_03.uvs", "the sheet of the game's")
    eq(disc.p.Pattern[1] .. ":" .. disc.p.Pattern[2], "0:0", "its picture"); eq(disc.p.Color[1], 0x99121212, "dark")
    at(disc, 672, 472, 56, 56, "as large as the picture's square")
    eq(disc.p.Priority[1] < grey.p.Priority[1] and grey.p.Priority[1] < bright.p.Priority[1], true,
        "the disc, then the picture")
    eq(#seen("Circle"), 0, "no line about it: that is the ring's")
    -- without the disc's sheet the rest is there
    world()
    host.lacks.disc = true
    frame(function(dl) eq(dl:dial(1009, 700, 500, 56, 90), true, "drawn") end)
    eq(dial_ground(), nil, "no disc"); eq(#seen("Panel"), 2, "the picture")
end)

test("an item's picture is lighter than its sheet has it: a copy over it adds its light, less on the grey one",
    function()
    world()
    frame(function(dl) dl:dial(38, 700, 500, 64, 90) end)
    local grey, bright = table.unpack(seen("Panel"))
    for what, x in pairs({ grey = { grey, 0x46FFFFFF }, coloured = { bright, 0xB3FFFFFF } }) do
        local pic, _, light = dial_parts(x[1])
        eq(light.p.Blend[1], 1, what .. ": added"); eq(light.p.ItemIcon[1], 38, what .. ": the same picture")
        at(light, 0, 0, 64, 64, what .. ": at its place"); eq(light.p.Color[1], x[2], what .. ": so much of it")
        eq(pic.p.Color[1], 0xFFFFFFFF, what .. ": under it the picture itself")
        eq(light.p.Priority[1] > pic.p.Priority[1] and light.p.Priority[1] < 50, true, what .. ": over it, cut as it")
    end
    local _, _, light = dial_parts(bright)
    eq(light.p.MaskType[1], 0, "the coloured one's is cut by the mask too")
    eq(select(3, dial_parts(grey)).p.MaskType, nil, "the grey one's is whole")
    -- no room for it: the picture alone
    world()
    host.limit = 4
    frame(function(dl) dl:dial(38, 700, 500, 64, 360) end)
    eq(#host.made <= 4, true, "no more than there is room for")
end)

test("a dial writes only what differs; nothing gone is not grey, all gone is only grey", function()
    world()
    local item, gone = 38, 0
    local function draw(dl) dl:dial(item, 700, 500, 64, gone) end
    frame(draw)
    eq(#seen("Panel"), 1, "the picture in its colours")
    frame(draw)
    eq(#host.log, 0, "nothing is written again")
    gone = 1
    frame(draw)
    eq(#seen("Panel"), 2, "a degree: the grey one too")
    frame(draw)
    eq(#host.log, 0, "nothing is written again")
    gone = 2
    frame(draw)
    eq(#host.log, 1, "one write"); eq(host.log[1][2], "Arc", "the mask's")
    item = 36
    frame(draw)
    eq(#host.log, 4, "another meat: one write a picture")
    for _, w in ipairs(host.log) do eq(w[2], "ItemIcon", "the picture"); eq(w[3], 36, "its number") end
    gone = 360
    frame(draw)
    eq(#seen("Panel"), 1, "the grey one")
    frame(function(dl) dl:dial(item, 700, 500, 64, 90, 0.5) end)
    local grey, bright = table.unpack(seen("Panel"))
    eq(dial_ground().p.Color[1], 0x4D121212, "faded: the disc")
    eq(dial_parts(grey).p.Color[1], 0x80FFFFFF, "the grey one"); eq(dial_parts(bright).p.Color[1], 0x80FFFFFF, "both")
    eq(select(3, dial_parts(bright)).p.Color[1], 0x5AFFFFFF, "and the light on it")
    frame(function() end)
    eq(#seen(), 0, "gone")
end)

test("a dial as small as the game's signs: whole pixels and one middle for all of it",
    function()
    for _, h in ipairs({ 720, 1080, 1440, 2160 }) do
        world(h)
        local size, cx, cy = 28 * h / 1080, 640.3 * h / 1080, 996 * h / 1080
        local side = math.floor(size + 0.5)
        frame(function(dl) eq(dl:dial(38, cx, cy, size, 137), true, "drawn") end)
        local grey, bright = table.unpack(seen("Panel"))
        local pic, mask, light = dial_parts(bright)
        local disc = dial_ground()
        at(dial_parts(grey), 0, 0, side, side, h .. ": the grey one"); at(pic, 0, 0, side, side, h .. ": the other")
        at(light, 0, 0, side, side, h .. ": its light")
        for i, middle in ipairs({ cx, cy }) do
            eq(math.type(bright.p.Position[i]), "integer", h .. ": on whole pixels")
            eq(grey.p.Position[i], bright.p.Position[i], h .. ": one over the other")
            near(bright.p.Position[i] + side / 2, middle, 0.75, h .. ": its middle")
            eq(disc.p.Position[i], bright.p.Position[i], h .. ": the disc under it")
            eq(disc.p.Size[i], side, h .. ": as large")
            eq(mask.p.Position[i], side / 2, h .. ": what greys turns about it")
            eq(mask.p.Size[i] >= side * math.sqrt(2), true, h .. ": and reaches the corners")
        end
        eq(mask.p.Arc[1], 137, h .. ": degree by degree")
    end
end)

test("a dial that the game cannot draw is refused and nothing is drawn; one refused half way hides nothing else",
    function()
    world()
    local answer
    local function draw(dl)
        answer = dl:dial(38, 700, 500, 64, 90)
        dl:text(1, 2, WHITE, "after", 20, "scene")
    end
    host.lacks.Wedge = true
    frame(draw); frame(draw)
    eq(answer, false, "refused"); eq(#seen("Panel"), 0, "nothing"); eq(#seen("Text"), 1, "what is after")
    eq(#seen("Texture") + #seen("Circle"), 0, "nor what is under it")
    host.lacks = {}
    frame(draw); frame(draw)
    eq(answer, true, "there again"); eq(#seen("Panel"), 2, "all of it")
    -- the sheet or the circle goes just when it is wanted
    for _, gone in ipairs({ "Texture", "Circle" }) do
        world()
        host.fails = function(kind, art) return kind == gone and (art == "item" or art == nil) end
        frame(draw)
        eq(#seen("Text"), 1, gone .. ": what is after")
        local coloured = seen("Panel")[2]
        eq(coloured == nil or #parts(coloured) < 2, true, gone .. ": no whole picture in its colours over the grey one")
    end
    world()
    eq(pcall(canvas.window.dial, canvas.window, "38", 1, 2, 3, 4), false, "a number is needed")
    eq(pcall(canvas.window.dial, canvas.window, 38, 0 / 0, 2, 3, 4), false, "and a place")
end)

-- What a timer's ring has on its panel, by the priorities: the dark over the sign, the whole ring faint, what is left
-- of it bright, the copy that adds its light, the mask that cuts these two.
local function ring_parts(panel)
    local r, names = {}, { [10] = "dark", [20] = "gone", [40] = "left", [41] = "light", [50] = "mask" }
    for _, p in ipairs(parts(panel)) do r[names[p.p.Priority[1]]] = p end
    return r
end

test("a timer's ring: all of it faint, over that what is left of it bright, cut by a part of a circle", function()
    world()
    frame(function(dl) eq(dl:ring(700, 500, 44, 90), true, "drawn") end)
    local panel = seen("Panel")[1]
    local r = ring_parts(panel)
    local side = math.floor(44 * 128 / 95 + 0.5)
    eq(#seen(), 1, "one panel"); eq(#parts(panel), 4, "four on it"); eq(panel.p.Saturation[1], 0, "white, not orange")
    eq(Skin.SHEETS.ring, "Gui/ui01/ui0104/UVS_ui010401_02.uvs", "the sheet of the game's")
    for _, name in ipairs({ "gone", "left", "light" }) do
        eq(r[name].art, "ring", name .. ": of its sheet"); at(r[name], 0, 0, side, side, name)
        eq(table.concat(r[name].p.Pattern, ":"), "0:0", name .. ": its picture")
    end
    near(panel.p.Position[1] + side / 2, 700, 0.5, "about the middle"); near(panel.p.Position[2] + side / 2, 500, 0.5)
    eq(r.gone.p.MaskType[1], 1, "the faint one is whole"); eq(r.left.p.MaskType[1], 0, "the bright one is cut by")
    eq(r.light.p.MaskType[1], 0, "with its light"); eq(r.mask.p.MaskType[1], 2, "the mask")
    eq(r.light.p.Blend[1], 1, "whose light is added"); eq(r.left.p.Blend, nil, "to it")
    eq(r.mask.p.ControlPoint[1], 5, "by its middle"); at(r.mask, side / 2, side / 2, side * 1.5, side * 1.5, "past it")
    eq(table.concat(r.mask.p.Arc, " "), "90 360", "from where the time is to twelve")
    eq(r.left.p.Color[1], 0xB3FFFFFF, "0.7 of it"); eq(r.gone.p.Color[1], 0x1FFFFFFF, "faint")
    eq(r.light.p.Color[1], 0x59FFFFFF, "so much more light")
end)

test("the sign in a timer's ring goes dark where the time is gone, no farther than the ring", function()
    world()
    local dark = true
    local function draw(dl) dl:ring(700, 500, 44, 90, nil, dark) end
    frame(draw)
    local panel = seen("Panel")[1]
    local r = ring_parts(panel)
    eq(#parts(panel), 5, "one more"); eq(r.dark.kind, "Circle", "a part of a circle")
    eq(table.concat(r.dark.p.Arc, " "), "0 90", "from twelve to where the time is")
    eq(r.dark.p.MaskType[1], 1, "the ring's mask does not cut it"); eq(r.dark.p.Color[1], 0xE0121212, "dark")
    local middle = r.mask.p.Position[1]
    local across = 2 * middle * 95 / 128 * 21 / 22
    near(across, 42, 0.5, "a little smaller than the ring"); at(r.dark, middle, middle, across, across, "the dark")
    dark = nil
    frame(draw)
    eq(r.dark.p.Visible[1], false, "not over a picture that greys of itself"); eq(#parts(panel), 5, "kept")
    dark = true
    frame(draw)
    eq(r.dark.p.Visible[1], true, "there again"); eq(#host.log, 1, "one write")
end)

test("a timer's ring writes only what differs; nothing gone is not dark, all gone is only faint", function()
    world()
    local gone, alpha = 0, 1
    local function draw(dl) dl:ring(700, 500, 44, gone, alpha, true) end
    frame(draw)
    local r = ring_parts(seen("Panel")[1])
    eq(r.dark, nil, "nothing gone"); eq(table.concat(r.mask.p.Arc, " "), "0 360", "all of it bright")
    frame(draw)
    eq(#host.log, 0, "nothing is written again")
    gone = 1
    frame(draw)
    r = ring_parts(seen("Panel")[1])
    eq(r.dark ~= nil, true, "a degree")
    gone = 2
    frame(draw)
    eq(#host.log, 2, "two writes")
    for _, w in ipairs(host.log) do eq(w[2], "Arc", "the dark's and the mask's") end
    gone = 360
    frame(draw)
    for _, name in ipairs({ "left", "light" }) do eq(r[name].p.Visible[1], false, name .. ": nothing left") end
    eq(table.concat(r.dark.p.Arc, " "), "0 360", "all dark")
    gone, alpha = 90, 0.5
    frame(draw)
    eq(r.left.p.Visible[1], true, "there again")
    eq(r.left.p.Color[1], 0x5AFFFFFF, "faded: what is left"); eq(r.gone.p.Color[1], 0x0FFFFFFF, "what is gone")
    eq(r.dark.p.Color[1], 0x70121212, "the dark"); eq(r.light.p.Color[1], 0x2DFFFFFF, "the light")
    alpha = 0
    frame(function(dl) eq(dl:ring(700, 500, 44, 90, 0, true), true, "it could be drawn") end)
    eq(#seen(), 0, "gone")
end)

test("a timer's ring in the picture's own colour is a matter of one constant", function()
    local was = Skin.RING.white
    Skin.RING.white = false
    world()
    frame(function(dl) dl:ring(700, 500, 44, 90) end)
    Skin.RING.white = was
    local panel = seen("Panel")[1]
    eq(panel.p.Saturation, nil, "its colour is left to it"); eq(ring_parts(panel).light, nil, "it is light enough")
end)

test("a timer's ring that the game cannot draw is refused, one that there is no room for too", function()
    world()
    local answers
    local function draw(dl, back)
        answers = {}
        for i = 1, 5 do answers[i] = tostring((i % 2 == 0 and dl or back):ring(100 * i, 500, 44, 90, 1, true)) end
        dl:text(1, 2, WHITE, "after", 20, "scene")
    end
    local function told() return table.concat(answers, " ") end
    host.lacks.Wedge = true
    frame(draw); frame(draw)
    eq(told(), "false false false false false", "refused"); eq(#seen("Panel"), 0, "nothing")
    eq(#seen("Text"), 1, "what is after")
    host.lacks = {}
    frame(draw); frame(draw)
    eq(told(), "true true true true true", "there again"); eq(#seen("Panel"), 5, "all of them")
    -- a panel and five on it each
    world()
    host.limit = 2 * 6 + 5
    frame(draw); frame(draw)
    eq(told(), "true true false false false", "there is room for two, on both lists together")
    eq(#seen("Panel"), 2, "two"); eq(#seen("Text"), 1, "what is after")
    for _, panel in ipairs(seen("Panel")) do eq(#parts(panel), 5, "each of them whole") end
    -- the sheet or the circle goes just when it is wanted
    for _, gone in ipairs({ "Texture", "Circle" }) do
        world()
        host.fails = function(kind) return kind == gone end
        frame(draw)
        eq(#seen("Text"), 1, gone .. ": what is after")
        for _, panel in ipairs(seen("Panel")) do
            local r = ring_parts(panel)
            eq(r.left == nil or r.mask ~= nil, true, gone .. ": no whole bright ring")
        end
        frame(draw)
        eq(told(), "false false false false false", gone .. ": refused the next time")
    end
    world()
    eq(pcall(canvas.window.ring, canvas.window, 0 / 0, 2, 3, 4), false, "a place is needed")
end)

test("a timer's ring as small as the game's signs: whole pixels, a sign's distance apart", function()
    for _, h in ipairs({ 720, 768, 1080, 1440, 2160 }) do
        world(h)
        local unit = h / 1080
        local cx, cy = 640.3 * unit, 996 * unit
        frame(function(dl)
            dl:ring(cx, cy, 22 * unit, 137, 1, true)
            dl:ring(cx + 24 * unit, cy, 22 * unit, 137, 1, true)
        end)
        local first, second = table.unpack(seen("Panel"))
        local side = ring_parts(first).gone.p.Size[1]
        near(side * 95 / 128, 22 * unit, 0.75, h .. ": as large as asked")
        for i, middle in ipairs({ cx, cy }) do
            eq(math.type(first.p.Position[i]), "integer", h .. ": on whole pixels")
            near(first.p.Position[i] + side / 2, middle, 0.75, h .. ": about the middle")
        end
        eq(second.p.Position[1] - first.p.Position[1] > side * 95 / 128, true, h .. ": two do not meet")
    end
end)

-- A gauge's parts by what they are: marks = the marks at its ends, from the left; plain_base, plain_glow = the strips
-- in the places of the two looks.
local function gauge_parts(p)
    local g = { marks = {} }
    for _, el in ipairs(parts(p)) do
        if el.kind == "Copy" then
            g[el.art] = el
        elseif el.kind == "Rect" then
            g[({ [0] = "plain_base", [10] = "plain_glow", [20] = "line" })[el.p.Priority[1]]] = el
        elseif el.p.Pattern[2] == 30 then
            g.marks[#g.marks + 1] = el
        else
            g.light = el
        end
    end
    table.sort(g.marks, function(a, b) return a.p.Position[1] < b.p.Position[1] end)
    return g
end

local H = 2 * Skin.GAUGE.HEIGHT -- a bar whose unit is 2 px

test("the bar is the one by a pawn's name in another colour: every part by the unit", function()
    world()
    frame(function(dl) dl:gauge(100, 50, 400, H, 0.5, 0xFF4080FF, 1) end) -- r 255, g 128, b 64
    local p = seen("Panel")[1]
    at(p, 100, math.floor(50 + H / 2 - 8 + 0.5))       -- the middle of a plain bar H px high
    local g = gauge_parts(p)
    at(g.base, 0, 0, 400, 16, "base"); eq(g.base.p.Color[1], 0xE61B1B1B, "dark")
    at(g.glow, 0, -16, 200, 48, "the colour, to the end of the fill")
    eq(g.glow.p.Color[1], 0x4D3A73E6, "the largest channel at 0.9, as see-through as the game's")
    at(g.line, 0, 6, 200, 4, "the white line, as far as the fill"); eq(g.line.p.Color[1], 0x40FFFFFF, "faint")
    eq(#g.marks, 2, "a mark at each end")
    at(g.marks[1], 0, 0, 4, 16, "left"); at(g.marks[2], 396, 0, 4, 16, "right")
    eq(g.marks[1].p.Color[1], 0xCCFFFFFF, "white"); eq(g.marks[2].p.Color[1], 0xCCFFFFFF, "both")
    at(g.light, 164, 4, 36, 8, "the light at the end of the fill"); eq(g.light.p.Pattern[2], 28, "its picture")
    eq(g.light.p.Color[1], 0x4D5AB3FF, "in the bar's colour, paler")
    local last = -1
    for i, el in ipairs({ g.base, g.glow, g.line, g.light, g.marks[1], g.marks[2] }) do
        eq(el.p.Priority[1] > last, true, "one over the other: " .. i)
        last = el.p.Priority[1]
        eq(el.p.MaskType[1], 1, "cut by nothing: " .. i)
    end
    eq(#parts(p), 6, "and nothing else: no sparks, no white core")
    near(p.p.Fade[1], 1, 1e-9, "seen")
end)

test("a pawn's own colour gives the pawn's own bar", function()
    world()
    frame(function(dl) dl:gauge(0, 50, 400, H, 0.5, 0xFF30E7A2, 1) end)
    local g = gauge_parts(seen("Panel")[1])
    local function close(color, r, gr, b, what)
        near(color & 0xFF, r, 8, what .. " r"); near((color >> 8) & 0xFF, gr, 8, what .. " g")
        near((color >> 16) & 0xFF, b, 8, what .. " b"); eq(color >> 24, 0x4D, what .. " alpha")
    end
    close(g.glow.p.Color[1], 0xA2, 0xE7, 0x30, "the colour")
    close(g.light.p.Color[1], 0xF7, 0xFF, 0x4D, "the light")
end)

test("a bar's share: nothing filled leaves the base, a little is never less than four units, more is all", function()
    world()
    local share, w = 0, 400
    local function draw(dl) dl:gauge(100, 50, w, H, share, RED, 1) end
    frame(draw)
    local g = gauge_parts(seen("Panel")[1])
    eq(g.glow.p.Visible[1], false, "no colour"); eq(g.light.p.Visible[1], false, "no light")
    eq(g.line.p.Visible[1], false, "and no line: the dark base alone")
    for _, el in ipairs({ g.base, g.marks[1], g.marks[2] }) do eq(el.p.Visible[1], true, "the rest stays") end
    share = 0.001
    frame(draw)
    eq(g.glow.p.Size[1], 8, "four units"); eq(g.light.p.Size[1], 8, "its light no longer")
    eq(g.line.p.Size[1], 8, "nor its line"); eq(g.line.p.Visible[1], true, "seen")
    eq(g.glow.p.Visible[1], true, "seen")
    share = 7
    frame(draw)
    eq(g.glow.p.Size[1], 400, "no more than the bar")
    share = 0 / 0
    frame(draw)
    eq(g.glow.p.Visible[1], false, "no number: nothing filled")
    share, w = 1, 5
    frame(draw)
    eq(g.glow.p.Size[1], 5, "a bar shorter than four units"); at(g.marks[2], 1, 0, 4, 16, "its right mark")
end)

test("a thin bar keeps the smallest unit, and its alpha fades all of it", function()
    world()
    frame(function(dl) dl:gauge(0, 100, 50, 3, 1, 0x80FFFFFF, 0.5) end)
    local p = seen("Panel")[1]
    near(gauge_parts(p).base.p.Size[2], 8 * 0.8, 1e-9, "0.8 px a unit")
    near(p.p.Fade[1], 0.25, 0.01, "the colour's alpha and the piece's")
    frame(function(dl) dl:gauge(0, 100, 50, 3, 1, WHITE, 0) end)
    eq(#seen(), 0, "clear: none")
end)

test("a darker bar of the same colour: its colour and its light by its brightness, full when none is given", function()
    world()
    local bright
    local function draw(dl) dl:gauge(100, 50, 400, H, 0.5, 0xFF4080FF, 1, bright) end
    frame(draw)
    local g = gauge_parts(seen("Panel")[1])
    eq(g.glow.p.Color[1], 0x4D3A73E6, "as bright as it goes"); eq(g.light.p.Color[1], 0x4D5AB3FF, "the light")
    bright = 0.7
    frame(draw)
    eq(g.glow.p.Color[1], 0x4D2851A1, "0.7 of it"); eq(g.light.p.Color[1], 0x4D3F7DFA, "the light too")
    frame(draw)
    eq(#host.log, 0, "written once")
    bright = 1
    frame(draw)
    eq(g.glow.p.Color[1], 0x4D3A73E6, "back")
end)

test("a bar made without its frames gets them when they come", function()
    world()
    host.lacks.base, host.lacks.glow = true, true
    local function draw(dl) dl:gauge(100, 50, 400, H, 0.5, RED, 1) end
    frame(draw)
    local p = seen("Panel")[1]
    eq(gauge_parts(p).base, nil, "no base")
    host.lacks = {}
    frame(draw)
    local g = gauge_parts(p)
    at(g.base, 0, 0, 400, 16, "base"); at(g.glow, 0, -16, 200, 48, "glow")
    frame(draw)
    eq(#host.log, 0, "and then nothing more")
end)

test("a bar without its frames has its colour all the same: plain strips in their places, until they come", function()
    for _, art in ipairs({ "base", "glow" }) do
        world()
        host.lacks[art] = true
        local share, color = 0.5, 0xFF4080FF
        local function draw(dl) dl:gauge(100, 50, 400, H, share, color, 1) end
        frame(draw)
        local p = seen("Panel")[1]
        local g = gauge_parts(p)
        local strip, other = g["plain_" .. art], art == "base" and "glow" or "base"
        eq(#parts(p), 6, art .. ": as many parts as ever"); eq(g["plain_" .. other], nil, art .. ": one strip")
        eq(g[other] ~= nil, true, art .. ": the other look is there")
        eq(strip.p.Visible[1], true, art .. ": seen"); eq(strip.p.MaskType[1], 1, art .. ": cut by nothing")
        if art == "base" then
            at(strip, 0, 0, 400, 16, "as the base"); eq(strip.p.Color[1], 0xE61B1B1B, "as dark")
        else
            at(strip, 0, 0, 200, 16, "as high as the base, as far as the fill")
            eq(strip.p.Color[1], 0x883A73E6, "in the bar's colour, as the look has it beside the line")
            share, color = 0.25, RED
            frame(draw)
            at(strip, 0, 0, 100, 16, "less"); eq(strip.p.Color[1], 0x880000E6, "another colour")
            share = 0
            frame(draw)
            eq(strip.p.Visible[1], false, "nothing filled: the dark base alone")
            share = 0.5
        end
        frame(draw)
        frame(draw)
        eq(#host.log, 0, art .. ": nothing is written while the look is missing")
        host.lacks = {}
        frame(draw)
        g = gauge_parts(p)
        eq(strip.p.Visible[1], false, art .. ": the strip is gone"); eq(g[art].p.Visible[1], true, art .. ": the look")
        if art == "base" then at(g.base, 0, 0, 400, 16, "base") else at(g.glow, 0, -16, 200, 48, "glow") end
        share = 0.75
        frame(draw)
        eq(strip.p.Visible[1], false, art .. ": and stays away"); eq(#parts(p), 7, art .. ": nothing made twice")
        frame(draw)
        eq(#host.log, 0, art .. ": and then nothing more")
    end
end)

test("a bar made before its pictures gets them when they come", function()
    world()
    host.lacks.hud = true
    local function draw(dl) dl:gauge(100, 50, 2000, H, 0.5, RED, 1) end
    frame(draw)
    local p = seen("Panel")[1]
    eq(#gauge_parts(p).marks, 0, "no marks"); eq(gauge_parts(p).light, nil, "no light")
    frame(draw)
    eq(#host.log, 0, "nothing is written while they are missing")
    host.lacks = {}
    frame(draw)
    local g = gauge_parts(p)
    at(g.marks[1], 0, 0, 4, 16, "left"); at(g.marks[2], 1996, 0, 4, 16, "right"); at(g.light, 964, 4, 36, 8, "light")
    eq(g.light.p.Priority[1] > g.line.p.Priority[1], true, "over the line")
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

test("pictures whose sheet is gone in the middle of it are left out, and come when it is there again", function()
    local function draw(dl, back)
        back:back(100, 200, 1000, 800, 1)
        dl:crest(3, 5, 5, 40, 1)
        dl:gauge(100, 50, 400, 11, 0.5, RED, 1)
        dl:text(1, 2, WHITE, "a", 20, "scene")
    end
    world()
    frame(draw)
    local all = #host.made
    for n = 1, 13 do              -- nine pieces of the backing, the crest, the three of the bar
        world()
        fail_at(n)
        eq(frame(draw), true, n .. ": shown as far as it goes")
        eq(#seen("Text"), 1, n .. ": the rest is there")
        host.lacks = {}
        frame(draw)
        eq(#host.made, all, n .. ": all made, none twice")
        local soft = parts(seen("Panel")[1])
        eq(#soft, 9, n .. ": the backing is whole")
        table.sort(soft, function(a, b) return a.p.Pattern[2] < b.p.Pattern[2] end)
        for i, el in ipairs(soft) do
            eq(el.p.Pattern[2], i - 1, n .. ": each pattern once"); eq(el.p.Color[1], 0xA611110F, n .. ": its tint")
            eq(el.p.Size ~= nil and el.p.Position ~= nil, true, n .. ": its place")
        end
        frame(draw)
        eq(#host.log, 0, n .. ": and then nothing more")
    end
end)

test("a frame drawn faint: every piece has its share of what it was, what comes after it all of its own", function()
    local STRONG = 0xCCFFFFFF
    -- every call of a list, on both lists
    local function draw(dl, back)
        back:back(100, 200, 1000, 800, 1); back:leather(100, 200, 1000, 800, 1)
        back:rule(1, 200, 5, 4, 1)
        dl:line(1, 200, 5, 1); dl:seam("items_line", 1, 5, 200, 5, 1)
        dl:select(1, 2, 30, 40, 1); dl:strip(1, 2, 30, 40, 1)
        dl:text(1, 2, STRONG, "a", 20, "scene"); dl:number(1, 2, STRONG, "12", 20, "scene")
        dl:key("F7", 40, 10, 20, 1); dl:crest(3, 5, 5, 40, 1); dl:gauge(100, 50, 400, 11, 0.5, STRONG, 1)
        dl:dial(38, 400, 400, 64, 90, 0.8)
        dl:add_rect_filled({ 1, 2 }, { 30, 40 }, STRONG); dl:add_rect({ 1, 2 }, { 30, 40 }, STRONG, 0, 0, 1)
        dl:add_rect_filled_multi_color({ 1, 2 }, { 30, 40 }, STRONG, 0, 0, STRONG)
        dl:add_line({ 1, 2 }, { 30, 40 }, STRONG, 2)
        dl:add_quad_filled({ 5, 0 }, { 10, 5 }, { 5, 10 }, { 0, 5 }, STRONG)
    end
    -- the strength of each thing made: of the colours it was given and of the panels it is in
    local function strengths()
        local list = {}
        for i, el in ipairs(host.made) do
            local share, parent = 1, el.parent
            while parent do
                share = share * (parent.p.Fade and parent.p.Fade[1] or 1)
                parent = parent.parent
            end
            for _, name in ipairs({ "Color", "Across", "Down" }) do
                for j, v in ipairs(el.p[name] or {}) do
                    list[#list + 1] = { i, name .. j, (v >> 24) * share }
                end
            end
        end
        table.sort(list, function(x, y) return x[1] < y[1] or x[1] == y[1] and x[2] < y[2] end)
        return list
    end
    world()
    frame(draw)
    local whole = strengths()
    world()
    frame(function(dl, back)
        canvas:fade(0.5)
        draw(dl, back)
        canvas:fade(1)
    end)
    local weak = strengths()
    eq(#weak, #whole, "the same things"); eq(#whole > 30, true, "all kinds of them: " .. #whole)
    for i, v in ipairs(whole) do near(weak[i][3], v[3] * 0.5, 1.5, "thing " .. v[1] .. " " .. v[2]) end
    -- what is drawn before and after it is whole
    world()
    local function dot(dl) dl:add_rect_filled({ 1, 2 }, { 30, 40 }, STRONG) end
    local function dots()
        local list = {}
        for _, v in ipairs(strengths()) do list[#list + 1] = v[3] end
        return table.concat(list, " ")
    end
    frame(function(dl)
        dot(dl)
        canvas:fade(0.5)
        dot(dl)
        canvas:fade(1)
        dot(dl)
    end)
    eq(dots(), "204 102 204", "the middle one")
    -- never ended (the drawing raised): to the end of this frame, not longer
    world()
    frame(function(dl)
        canvas:fade(0.5)
        dot(dl)
    end)
    eq(dots(), "102", "faint")
    frame(dot)
    eq(dots(), "204", "the next frame is whole")
end)

test("a sign of the pad is what the game makes of its tag, a key's its own", function()
    world()
    canvas = Canvas.new({ px = function() return px end, epoch = function() return epoch end,
        width = function(s) return (utf8.len(s) or #s) * 0.5 end, stretch = function() return 1 end,
        button = function(tag) return tag == "BTN_BackCancel" and "<BTN BackCancel>" or "<ICON " .. tag .. "_PS>" end })
    frame(function(dl)
        dl:key("LT_T", 10, 10, 20)
        dl:key("F7", 40, 10, 20)
        dl:key("BTN_BackCancel", 70, 10, 20)
    end, 1440)
    local list = {}
    for _, el in ipairs(seen("Text")) do list[#list + 1] = tostring(el.p.Message[1]) end
    table.sort(list)
    eq(table.concat(list, " "), "<BTN BackCancel> <ICON KEY_F7> <ICON LT_T_PS>", "the tags")
end)

test("the host is told which text is a key's sign, also on an element that was another text before", function()
    world()
    local function told()
        local el = seen("Text")[1]
        return tostring(el.p.Message[1]) .. " " .. tostring(el.p.Message[2])
    end
    frame(function(dl) dl:number(10, 10, WHITE, "17", 20) end)
    eq(told(), "17 nil", "a number")
    frame(function(dl) dl:key("F7", 10, 10, 20) end)
    eq(told(), "<ICON KEY_F7> true", "a sign")
    for _ = 1, 3 do frame(function(dl) dl:number(10, 10, WHITE, "18", 20) end) end
    eq(told(), "18 nil", "a number again")
end)

test("a rect whose colour changes along it: left out alone where the game refuses that", function()
    world()
    host.lacks.across = true
    frame(function(dl)
        dl:add_rect_filled_multi_color({ 0, 0 }, { 100, 10 }, 0xFF0000FF, 0x000000FF, 0x000000FF, 0xFF0000FF)
        dl:add_rect_filled_multi_color({ 0, 20 }, { 100, 30 }, 0xFF0000FF, 0xFF0000FF, 0x000000FF, 0x000000FF)
        dl:add_rect_filled({ 0, 40 }, { 100, 50 }, WHITE)
    end)
    local r = seen("Rect")
    eq(#r, 2, "without it"); eq(r[1].art, "down", "the other way is there"); eq(r[2].art, nil, "and a plain one")
end)

test("a text's width is that of the font size it is drawn at", function()
    world()
    near(canvas:text_width("abcd", 10), 4 * 0.5 * 10 * K, 1e-9, "width")
end)

-- The full screen's pieces --------------------------------------------------------------------------

test("a picture of the full screen's: its middle where asked, whole pixels, turned", function()
    world(1080)
    frame(function(dl)
        dl:picture("knob", 952.4, 190, 20, 30, WHITE)
        dl:picture("tick", 700, 190, 2, 30, WHITE, 0.5)
        dl:picture("arrow", 640, 190, 36, 36, 0x99F3FBFF, 1)
        dl:picture("arrow", 1264, 190, 36, 36, 0x99F3FBFF, 1, 180)
        dl:picture("knob", 0, 0, 0, 30, WHITE)
        dl:picture("knob", 0, 0, 20, 30, 0x00FFFFFF)
    end)
    local list = seen("Texture")
    eq(#list, 4, "nothing of the empty and the clear one"); eq(host.lent, 1, "the sheets are asked for")
    local knob, tick, left, right = list[1], list[2], list[3], list[4]
    eq(knob.art, "slider", "the slider's sheet"); eq(knob.p.Pattern[2], 0, "its picture")
    eq(knob.p.ControlPoint[1], 5, "by its middle"); at(knob, 952, 190, 20, 30, "the knob")
    eq(tick.p.Pattern[2], 1, "the mark"); eq(tick.p.Color[1], 0x80FFFFFF, "half")
    eq(left.art, "arrows", "the arrows' sheet"); eq(left.p.Rotation[1], 0, "to the left")
    eq(right.p.Rotation[1], 180, "to the right"); at(right, 1264, 190, 36, 36, "turned about its middle")
    eq(pcall(frame, function(dl) dl:picture("cross", 1, 1, 2, 2, WHITE) end), false, "no such picture")
end)

test("without its sheet the knob and the marks are plain strips, and an arrow is left out", function()
    world(1080)
    host.lacks.slider, host.lacks.arrows = true, true
    local function draw(dl)
        dl:picture("knob", 952, 190, 20, 30, WHITE)
        dl:picture("tick", 700, 190, 2, 30, WHITE)
        dl:picture("arrow", 640, 190, 36, 36, WHITE)
    end
    frame(draw)
    frame(draw)
    local list = seen()
    eq(#list, 2, "two"); eq(list[1].kind, "Rect", "plain")
    at(list[1], 948, 175, 8, 30, "the knob, narrower"); at(list[2], 700, 175, 1, 30, "a mark")
end)

test("the lines of the full screen: from end to end, as high as the game's by the unit", function()
    world(1440)
    frame(function(dl)
        dl:screen_line("row", 294.5, 1585.25, 285.5, 0.5)
        dl:screen_line("top", 294.5, 1585.25, 221)
        dl:upright(150, 210, 1319)
        dl:screen_line("row", 300, 300, 1)
        dl:upright(150, 210, 100)
        dl:screen_line("row", 300, 400, 1, 0)
    end)
    local list = seen("Copy")
    eq(#list, 3, "nothing of an empty and a clear one")
    eq(list[1].art .. list[2].art .. list[3].art, "rowtopupright", "each its own look")
    at(list[1], 294.5, 285.5, 1290.75, 4, "under a row"); eq(list[1].p.Color[1], 0x80FFFFFF, "half")
    eq(list[1].p.ControlPoint[1], 4, "by its middle"); eq(list[1].p.Rotation[1], 0, "to the right")
    at(list[2], 294.5, 221, 1290.75, 4, "over the first"); eq(list[2].p.Color[1], WHITE, "as the game's")
    at(list[3], 150, 210, 1109, 4, "down the side"); eq(list[3].p.Rotation[1], 90, "down")
    eq(pcall(frame, function(dl) dl:screen_line("side", 1, 9, 2) end), false, "no such line")
    -- a picture that is higher than the field: the unit is the page's
    world(800)
    canvas:page({ k = 2 / 3, x = 0, y = 40, w = 1280, h = 800 })
    canvas:page(nil)
    frame(function(dl) dl:screen_line("row", 100, 200, 50) end)
    near(seen("Copy")[1].p.Size[2], 2, 1e-9, "two thirds of three")
end)

test("the strip behind a heading: its pattern again and again, as it is drawn, and a line along each edge", function()
    world(1440)
    local got
    local function draw(alpha)
        return function(dl) got = dl:frieze(100.4, 200, 900.2, 263.7, alpha) end
    end
    frame(draw(0.5))
    eq(got, true, "there is one"); eq(host.lent, 1, "its sheet is asked for")
    local list = seen()
    eq(#list, 3, "the strip and two lines")
    local strip = list[1]
    eq(strip.art, "frieze", "the strip is under its lines"); at(strip, 100, 200, 800, 64, "on whole pixels")
    eq(strip.p.Pattern[1] .. " " .. strip.p.Pattern[2], "0 2", "its picture")
    near(strip.p.Tiling[1] / strip.p.Tiling[2], 267 / 48, 1e-9, "one of them has the picture's shape")
    eq(strip.p.Tiling[2], 64, "and the strip's height"); eq(strip.p.Color[1], 0x3228323C, "half of the game's colour")
    for i, y in ipairs({ 200, 264 }) do
        local line = list[i + 1]
        eq(line.art, "row", "a line of the menus'"); at(line, 96, y, 808, 4, "a little longer than the strip")
        eq(line.p.Color[1], 0x80FFFFFF, "half")
    end
    frame(draw(0.5))
    eq(#host.log, 0, "the same one writes nothing")
    frame(draw(1))
    eq(#host.log, 3, "a fade writes the colours")
    frame(function(dl)
        eq(dl:frieze(100, 200, 100, 264), true, "an empty one")
        eq(dl:frieze(100, 200, 900, 264, 0), true, "a clear one")
    end)
    eq(#seen(), 0, "nothing of them")
end)

test("without its picture, or where the game repeats none, there is no strip, and who asked is told", function()
    for _, lost in ipairs({ "frieze", "Tiling" }) do
        world(1440)
        host.lacks[lost] = true
        local got
        local function draw(dl) got = dl:frieze(100, 200, 900, 264) end
        frame(draw)
        for _, el in ipairs(seen()) do eq(el.art, "row", lost .. ": never one drawn out") end
        frame(draw)
        eq(got, false, lost .. ": told"); eq(#seen(), 0, lost .. ": nothing, its lines neither")
    end
    -- one that the game refuses goes in the next frame, and its lines with it
    world(1440)
    local got
    local function draw(dl) got = dl:frieze(100, 200, 900, 264) end
    frame(draw)
    local strip = seen("Texture")[1]
    strip.refused, strip.p.Visible = true, { false }
    host.lacks.frieze = true
    frame(draw)
    frame(draw)
    eq(got, false, "told"); eq(#seen(), 0, "nothing")
end)

test("the line along a slider is its picture stretched to where it is to be seen", function()
    world(1440)
    frame(function(dl) dl:screen_line("track", 1086, 1454, 253, 0.5) end)
    local panel = seen("Panel")[1]
    local line = parts(panel)[1]
    local across = 368 / 276
    eq(line.art, "track", "its look"); eq(line.p.Size, nil, "it has no size of its own")
    near(panel.p.Scale[1], across, 1e-9, "stretched"); near(panel.p.Scale[2], 4 / 3, 1e-9, "as high as the unit")
    near(panel.p.Position[1] + 4 * across, 1086, 1e-9, "its first pixel"); eq(panel.p.Position[2], 253, "its middle")
    eq(line.p.ControlPoint[1], 4, "by the middle"); eq(line.p.Color[1], 0x13F3FBFF, "half of the game's")
    for _, lost in ipairs({ "track", "Scale" }) do
        world(1440)
        host.lacks[lost] = true
        local function draw(dl) dl:screen_line("track", 1086, 1454, 253) end
        frame(draw)
        frame(draw)
        local list = seen()
        eq(#list, 1, "without " .. lost); eq(list[1].kind, "Rect", "a plain one")
        at(list[1], 1086, 253, 368, 1, "in its place"); eq(list[1].p.Color[1], 0x26F3FBFF, "of its colour")
    end
end)

test("the light under the chosen row: the game's, its edges as wide as at 1080", function()
    world(1440)
    frame(function(dl) dl:glow(666.6, 216, 1162.6, 312, 0.25) end)
    local panel = seen("Panel")[1]
    local grid = parts(panel)[1]
    eq(grid.art, "cursor", "its look"); at(panel, 667, 216, nil, nil, "there")
    near(panel.p.Scale[1], 4 / 3, 1e-9, "the panel is stretched"); near(panel.p.Scale[2], 4 / 3, 1e-9, "evenly")
    at(grid, 0, 0, 372, 72, "and the light has the size at 1080"); eq(grid.p.Color[1], 0x40FFFFFF, "its strength")
    frame(function(dl) dl:glow(666.6, 216, 1162.6, 312, 0.125) end)
    eq(#host.log, 1, "a breath writes one number"); eq(grid.p.Color[1], 0x20FFFFFF, "its strength")
    -- a game that does not stretch
    world(1440)
    host.lacks.Scale = true
    frame(function(dl) dl:glow(666, 216, 1162, 312, 0.25) end)
    at(parts(seen("Panel")[1])[1], 0, 0, 496, 96, "as large all the same")
    -- without the look: the strip that lists have elsewhere, as strong at its strongest
    world(1440)
    host.lacks.cursor = true
    for _, alpha in ipairs({ 0.125, 0.25098, 0.25098 }) do
        frame(function(dl) dl:glow(666, 216, 1162, 312, alpha) end)
    end
    local strip = seen("Panel")
    eq(#strip, 1, "one"); near(strip[1].p.Fade[1], Skin.STRIP.alpha, 0.003, "its strength")
    eq(parts(strip[1])[1].art, "select", "the lists' own")
end)

test("a dialog's plate: its leather cut by the game's soft shape, which does not fade with it", function()
    world(1440)
    local function draw(alpha) return function(dl) dl:plate(626, 413, 2814, 1027, alpha) end end
    frame(draw(0.5))
    local panel = seen("Panel")[1]
    local mask, skin = parts(panel)[1], parts(panel)[2]
    eq(mask.art .. " " .. skin.art, "plate plate_skin", "the shape and the leather")
    eq(mask.p.MaskType[1], 2, "a mask"); eq(skin.p.MaskType[1], 0, "cut by it")
    at(panel, 626, 413, nil, nil, "there"); at(mask, 0, 0, 1641, 460.5, "as large at 1080")
    at(skin, -209, -310, 2048, 2048, "the leather lies as in the game")
    eq(mask.p.Color[1], 0xF5141412, "the shape is whole"); eq(skin.p.Color[1], 0x80FFFFFF, "the leather fades")
    frame(draw(0.75))
    eq(#host.log, 1, "a fade writes one number")
    frame(function(dl) dl:plate(0, 0, 3440, 1027) end)
    eq(skin.p.Size[1] - 209 >= 2580, true, "a wide one is all leather")
    for _, lost in ipairs({ "plate", "plate_skin" }) do
        world(1440)
        host.lacks[lost] = true
        frame(draw(1))
        for _, el in ipairs(host.made) do eq(el.art ~= "plate_skin", true, "no leather without its shape") end
        frame(draw(1))
        eq(#seen("Copy"), 1, "without " .. lost); eq(seen("Copy")[1].art, "leather", "the windows' leather")
    end
end)

test("the full screen's pieces fade with the rest, and one that is refused is a plain one in the next frame", function()
    world(1080)
    local function draw(dl)
        dl:screen_line("row", 1, 100, 10)
        dl:screen_line("track", 1, 277, 30)
        dl:glow(1, 40, 200, 90, 0.25)
        dl:plate(1, 100, 900, 500)
        dl:picture("knob", 50, 50, 20, 30, WHITE)
    end
    frame(function(dl)
        canvas:fade(0.5)
        draw(dl)
    end)
    local alpha = {}
    for _, el in ipairs(host.made) do
        if el.p.Color then alpha[el.art] = el.p.Color[1] >> 24 end
    end
    eq(alpha.row, 0x80, "a line"); eq(alpha.track, 0x13, "the slider's"); eq(alpha.cursor, 0x20, "the light")
    eq(alpha.plate_skin, 0x80, "the plate"); eq(alpha.plate, 0xF5, "but not its shape")
    eq(alpha.slider, 0x80, "a knob")
    for _, el in ipairs(host.made) do
        if el.art == "row" then el.refused, el.p.Visible = true, { false } end
    end
    host.lacks.row = true
    frame(draw)
    frame(draw)
    local rects = seen("Rect")
    eq(#rects, 1, "the plain line"); at(rects[1], 1, 9, 99, 2, "in its place")
end)

test("a frame without the full screen's pieces asks for none of its looks", function()
    world()
    frame(function(dl, back)
        dl:leather(0, 0, 500, 500)
        dl:strip(0, 0, 500, 50)
        back:text(5, 5, WHITE, "12", 20, "scene")
    end)
    eq(host.lent, nil, "none")
    frame(function(dl) dl:upright(1, 2, 300) end)
    frame(function() end)
    eq(host.lent, 1, "one frame, one ask")
end)

T.finish()
