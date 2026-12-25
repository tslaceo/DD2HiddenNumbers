-- What the mod's full screen holds still (native/page.lua), as the canvas is told it and shows it: with a host that
-- only keeps what is written, and once with the real one on the engine's fake.
package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local Canvas = require("DD2DamageMeter/native/canvas")
local Skin = require("DD2DamageMeter/native/skin")

local P, WHITE = Skin.PAGE, 0xFFFFFFFF

-- A host that keeps what is made and written: el.p[name] = { a, b }, host.log = { { el, name, a, b } }.
local function new_host(w, h)
    local host = { made = {}, log = {}, generation = 1, page_epoch = 0, lacks = {}, w = w, h = h, lent = 0, woken = 0,
        coming = false, pulse = { 0.25, 0.5, 0.75, 0.2 } }
    function host:room() return 1500 - #self.made end
    function host:has(kind, art) return not self.lacks[kind] and (art == nil or not self.lacks[art]) end
    function host:full() error("no room") end
    function host:add(kind, art, parent)
        assert(self:has(kind, art), "made without its art")
        local el = { kind = kind, art = art, parent = parent, p = { Visible = { true } }, n = #self.made + 1 }
        self.made[el.n] = el
        return el
    end
    function host:set(el, name, a, b)
        assert(a == a and b == b, "not a number for " .. name)
        assert(not el.gone, "an element of a look that is gone is written")
        el.p[name] = { a, b }
        self.log[#self.log + 1] = { el, name, a, b }
    end
    function host:lend_page() self.lent = self.lent + 1 end
    function host:page_coming() return self.coming end
    function host:veins()
        if self.pulse == nil then return nil end
        return table.unpack(self.pulse)
    end
    function host:wake_veins() self.woken = self.woken + 1 end
    function host:found(art) self.whole = art end
    return host
end

local host, canvas

local function new_canvas()
    return Canvas.new({ px = function() return 20 end, width = function(s) return #s * 0.5 end,
        stretch = function() return 1 end, epoch = function() return 0 end })
end

local function world(w, h)
    host, canvas = new_host(w or 1920, h or 1080), new_canvas()
end

-- What the full screen tells on a picture of that size, with `more` in place of some of it.
local function spec(more, w, h)
    w, h = w or 1920, h or 1080
    local k = math.min(w / P.W, h / P.H)
    local s = { k = k, x = (w - P.W * k) / 2, y = (h - P.H * k) / 2, w = w, h = h, head = 1, foot = 1, alpha = 1,
        sheets = { { x = 184 * k, alpha = 1 } } }
    for name, v in pairs(more or {}) do s[name] = v end
    return s
end

-- What the real host does with a piece the game refused.
local function refuse(el)
    el.refused, el.p.Visible = true, { false }
    host.lacks[el.art] = true
end

-- One frame with that page and cover and what `draw` draws; the writes it took are in host.log.
local function frame(page, cover, draw)
    canvas:begin(host.h)
    canvas:page(page)
    if cover then canvas:cover(cover) end
    if draw then draw(canvas.window, canvas.back) end
    canvas:publish()
    host.log = {}
    return canvas:apply(host)
end

-- Whether an element is to be seen: it and what it is on.
local function is_seen(el)
    while el ~= nil do
        if el.gone or not el.p.Visible[1] or (el.p.Fade and el.p.Fade[1] == 0) then return false end
        el = el.parent
    end
    return true
end

local function seen(kind, art)
    local out = {}
    for _, el in ipairs(host.made) do
        -- the rects of the page have names of their own
        if el.kind == kind and (el.art == art or kind == "Rect" and art == nil) and is_seen(el) then
            out[#out + 1] = el
        end
    end
    return out
end

local function copy(art) return seen("Copy", art)[1] end

-- The black over all, seen or not.
local function black()
    for _, el in ipairs(host.made) do
        if el.kind == "Rect" and el.parent == nil and el.p.Priority[1] == 8191 then return el end
    end
    return nil
end

local function at(el, x, y, w, h, what)
    near(el.p.Position[1], x, 1e-6, what .. " x"); near(el.p.Position[2], y, 1e-6, what .. " y")
    near(el.p.Size[1], w, 1e-6, what .. " w"); near(el.p.Size[2], h, 1e-6, what .. " h")
end

local function written()
    local out = {}
    for i, w in ipairs(host.log) do out[i] = w[2] end
    return table.concat(out, " ")
end

test("without a page nothing is made and no look is asked for", function()
    world()
    frame(nil)
    eq(#host.made, 0, "elements"); eq(host.lent, 0, "looks")
    eq(canvas:page_ready(), false, "nor is one ready")
end)

test("the page is the game's System screen, unit for unit", function()
    world()
    frame(spec())
    at(copy("ground"), -320, 0, 2560, 1080, "the leather")
    at(copy("veins"), -320, 0, 2560, 1080, "the veins")
    at(copy("sheet"), 184, 0, 476, 1080, "the sheet")
    eq(copy("sheet").p.Color[1], 0x33FFFFFF, "its strength")
    at(copy("head0"), 88, 28, 789, 3, "the first line"); at(copy("head3"), 88, 131, 342, 3, "the one by the title")
    eq(copy("head2").p.Color[1], 0x33FFFFFF, "their strength")
    local ornament = seen("Texture", "header")
    eq(#ornament, 2, "the ornament")
    at(ornament[1], 75, -2, 432, 149, "across"); at(ornament[2], 50, 143, 80, 360, "down")
    eq(ornament[1].p.Pattern[2], 7, "its picture"); eq(ornament[2].p.Color[1], 0x80FFFFFF, "its strength")
    for i = 0, 5 do
        for _, stroke in ipairs(ornament) do
            eq(copy("head" .. i).p.Priority[1] < stroke.p.Priority[1], true, "over the lines, as in the game")
        end
    end
    eq(#seen("Rect"), 0, "nothing plain")
    local band = seen("Texture", "foot")
    eq(#band, 2, "the band behind the hints: its upper half and its lower one")
    at(band[1], 0, 963, 1920, 41, "comes"); at(band[2], 0, 1004, 1920, 40, "goes")
    eq(band[1].p.Pattern[2], 1, "the upper edge of its picture"); eq(band[2].p.Pattern[2], 7, "the lower one")
    eq(band[1].p.Color[1], 0xA6FFFFFF, "its strength"); eq(band[2].p.Color[1], 0xA6FFFFFF, "the same")
end)

-- The other four lie: a turn of a quarter to the left about its left end takes such a line straight up from there.
test("two of the header's lines stand upright, as the game turns them", function()
    world(2560, 1440)
    frame(spec(nil, 2560, 1440))
    for i = 0, 3 do eq(copy("head" .. i).p.Rotation, nil, "head" .. i .. " lies as it is") end
    for art, l in pairs({ head4 = { 94, 133 }, head5 = { 196, 135 } }) do
        local el = copy(art)
        near(el.p.Rotation[1], -90, 0, art); eq(math.type(el.p.Rotation[1]), "float", art .. ": as the game takes it")
        at(el, l[1] * 4 / 3, 131 * 4 / 3, l[2] * 4 / 3, 4, art)
    end
end)

test("without its picture the band is a plain one, as dark and as soft; the picture takes its place when it comes",
    function()
    world()
    host.lacks.foot = true
    frame(spec())
    local band = seen("Rect", "band")
    eq(#band, 2, "it comes and goes softly"); eq(#seen("Rect"), 3, "and is there between")
    local middle = seen("Rect")[2]
    at(band[1], 0, 967, 1920, 19, "comes"); at(middle, 0, 986, 1920, 37, "there")
    at(band[2], 0, 1023, 1920, 16, "goes")
    eq(middle.p.Color[1], 0xA6000000, "black, as much of it as in the game")
    eq(band[1].p.Down[1], 0, "from nothing"); eq(band[1].p.Down[2], middle.p.Color[1], "to its colour")
    eq(band[2].p.Down[1], middle.p.Color[1], "from it"); eq(band[2].p.Down[2], 0, "and to nothing")
    host.lacks.foot = nil
    frame(spec())
    eq(#seen("Rect"), 0, "never both"); eq(#seen("Texture", "foot"), 2, "the picture's two halves")
    -- one half refused: the plain one again, alone
    for _, el in ipairs(host.made) do
        if el.art == "foot" then el.refused, el.p.Visible = true, { false } break end
    end
    host.lacks.foot = true
    frame(spec())
    eq(#seen("Texture", "foot"), 0, "no half of it"); eq(#seen("Rect"), 3, "the plain one")
end)

test("the leather, the veins, the long lines and the band reach the edges of a picture of any shape", function()
    for _, size in ipairs({ { 1280, 720 }, { 1920, 1080 }, { 2560, 1440 }, { 3440, 1440 }, { 2560, 1080 },
            { 3840, 2160 }, { 1280, 800 }, { 5120, 1440 }, { 1024, 768 } }) do
        local w, h = size[1], size[2]
        local what = w .. "x" .. h
        world(w, h)
        frame(spec(nil, w, h))
        for _, art in ipairs({ "ground", "veins" }) do
            local p = copy(art).p
            eq(p.Position[1] <= 0.001 and p.Position[2] <= 0.001, true, what .. ": from the corner")
            eq(p.Position[1] + p.Size[1] >= w - 0.001, true, what .. ": to the right edge")
            eq(p.Position[2] + p.Size[2] >= h - 0.001, true, what .. ": and the lower one")
            near(p.Size[1] / p.Size[2], 2560 / 1080, 1e-9, what .. ": not out of shape")
        end
        local k = math.min(w / 1920, h / 1080)
        local long = copy("head2").p
        near(long.Position[1], 88 * k, 1e-6, what .. ": a long line as far from the edge")
        near(long.Position[1] + long.Size[1], w - (1920 - 1648) * k, 1e-6, what .. ": at both ends")
        near(copy("head3").p.Position[1], (w - 1920 * k) / 2 + 88 * k, 1e-6, what .. ": a short one stays by the title")
        eq(copy("sheet").p.Size[2], h, what .. ": a sheet is as high as the picture")
        for _, plain in ipairs({ false, true }) do
            if plain then
                for _, el in ipairs(seen("Texture", "foot")) do el.refused, el.p.Visible = true, { false } end
                host.lacks.foot = true
                frame(spec(nil, w, h))
            end
            local band = plain and seen("Rect") or seen("Texture", "foot")
            eq(#band, plain and 3 or 2, what .. ": the band")
            for i, piece in ipairs(band) do
                eq(piece.p.Position[1], 0, what .. ": from edge"); eq(piece.p.Size[1], w, what .. ": to edge")
                local y, next_one = piece.p.Position[2] + piece.p.Size[2], band[i + 1]
                eq(y % 1, 0, what .. ": on whole pixels")
                if next_one then eq(y, next_one.p.Position[2], what .. ": no line in the band") end
            end
        end
        frame(nil, 1)
        local p = black().p
        eq(p.Position[1] < 0 and p.Position[1] + p.Size[1] > w and p.Position[2] < 0
            and p.Position[2] + p.Size[2] > h, true, what .. ": the cover")
    end
end)

test("a page told twice the same writes only how the veins are now", function()
    world()
    local told = spec({ hole = { 1196, 304, 1824, 658 } })
    frame(told)
    eq(frame(told), true, "whole")
    eq(#host.log, 0, "nothing where they stand: " .. written())
    host.pulse = { 0.3, 0.6, 0.8, 0.1 }
    frame(told)
    eq(written(), "Float0 Float1 Float2 Fade", "the three numbers and their strength")
    local veins = copy("veins")
    eq(veins.p.Float0[1], 0.3, "0"); eq(veins.p.Float1[1], 0.6, "1"); eq(veins.p.Float2[1], 0.8, "2")
    near(veins.parent.p.Fade[1], 0.07, 1e-9, "seven tenths of the game's")
    host.log = {}
    canvas:apply(host)
    eq(#host.log, 0, "nor in a tick without a new frame")
    host.pulse = { 0.4, 0.6, 0.8, 0.1 }
    canvas:apply(host)
    eq(written(), "Float0", "but for the veins")
    host.pulse = nil
    frame(told)
    eq(written(), "Fade", "not to be had: they stand still"); near(veins.parent.p.Fade[1], 0.1575, 1e-9, "as at rest")
end)

test("what changes is written alone", function()
    world()
    frame(spec())
    frame(spec({ sheets = { { x = 300, alpha = 1 } } }))
    eq(written(), "Position", "a sheet that moves"); eq(copy("sheet").p.Position[1], 300, "there")
    frame(spec({ sheets = { { x = 300, alpha = 0.5 } } }))
    eq(written(), "Color", "one that fades"); eq(copy("sheet").p.Color[1], 0x1AFFFFFF, "half")
    frame(spec({ sheets = { { x = 300, alpha = 0.5 } }, head = 0.5 }))
    eq(written(), "Fade", "the header")
    frame(spec({ sheets = { { x = 300, alpha = 0.5 } }, head = 0.5, foot = 0 }))
    eq(#seen("Rect"), 0, "no band")
    frame(spec({ sheets = { { x = 300, alpha = 0.5 }, { x = 700, alpha = 1 } } }))
    eq(#seen("Copy", "sheet"), 2, "two sheets")
    frame(spec({ sheets = {} }))
    eq(#seen("Copy", "sheet"), 0, "none")
    frame(spec({ alpha = 0.5 }))
    near(copy("ground").parent.p.Fade[1], 0.5, 0.01, "all of it")
    near(copy("head1").parent.p.Fade[1], 0.5, 0.01, "each part")
end)

test("the numbers are taken at once, and a wrong page raises and is none", function()
    world()
    local told = spec({ hole = { 1, 2, 30, 40 } })
    canvas:begin(1080)
    canvas:page(told)
    told.x, told.sheets[1].x, told.hole[1] = 77, 77, 7
    canvas:publish()
    canvas:apply(host)
    eq(copy("sheet").p.Position[1], 184, "the sheet"); eq(copy("head3").p.Position[1], 88, "the header")
    for what, bad in pairs({ ["no unit"] = { k = 0 }, ["no number"] = { x = 0 / 0 }, ["no place"] = { sheets = { {} } },
            ["half a hole"] = { hole = { 1, 2 } }, ["no share"] = { alpha = "all" } }) do
        canvas:begin(1080)
        eq(pcall(canvas.page, canvas, spec(bad)), false, what .. ": raises")
        canvas:publish()
        canvas:apply(host)
        eq(copy("ground"), nil, what .. ": no page")
    end
end)

test("the hole is cut out of the leather, the veins and the sheets", function()
    world()
    frame(spec())
    local ground = copy("ground").parent
    eq(#seen("Rect"), 0, "no mask without a hole")
    for _, art in ipairs({ "ground", "veins", "sheet" }) do eq(copy(art).p.MaskType[1], 1, art .. ": whole") end
    frame(spec({ hole = { 1196.2, 304, 1824, 658 } }))
    eq(ground.p.MaskMode[1], 2, "inside out")
    local mask
    for _, el in ipairs(seen("Rect")) do
        if el.p.MaskType then mask = el end
    end
    eq(mask.parent, ground, "on the leather's panel"); eq(mask.p.MaskType[1], 2, "a mask")
    at(mask, 1196, 304, 628, 354, "the hole")
    for _, art in ipairs({ "ground", "veins", "sheet" }) do eq(copy(art).p.MaskType[1], 0, art .. ": cut") end
    eq(copy("veins").parent.parent, ground, "the veins are on it too")
    frame(spec({ hole = { 1196, 300, 1824, 654 } }))
    eq(written(), "Position Position Position", "one that moves, with the picture in it and the dark under that")
    at(mask, 1196, 300, 628, 354, "the hole there")
    frame(spec())
    eq(mask.p.Visible[1], false, "gone"); eq(copy("ground").p.MaskType[1], 1, "whole again")
    -- a game that cannot
    world()
    host.lacks.MaskMode = true
    frame(spec({ hole = { 1196, 304, 1824, 658 } }))
    eq(#seen("Rect"), 0, "no mask"); eq(copy("ground").p.MaskType[1], 1, "the leather is whole")
end)

-- The picture in the hole, its dark ground and the panel they are on, whether seen or not.
local function behind()
    local panel, dark, picture
    for _, el in ipairs(host.made) do
        if el.art == "still" then
            if el.kind == "Panel" then panel = el elseif el.kind == "Rect" then dark = el else picture = el end
        end
    end
    return panel, dark, picture
end

test("a picture fills the hole to the point, under the leather, and nothing else is seen there", function()
    for _, size in ipairs({ { 1280, 720 }, { 1920, 1080 }, { 2560, 1440 }, { 3440, 1440 }, { 3840, 2160 } }) do
        local w, h = size[1], size[2]
        local what = w .. "x" .. h
        world(w, h)
        local k, x = math.min(w / 1920, h / 1080), 0
        x = (w - 1920 * k) / 2
        for _, down in ipairs({ 0, 36 }) do
            frame(spec({ hole = { x + 1196 * k, (304 + down) * k, x + 1824 * k, (658 + down) * k } }, w, h))
            local panel, dark, picture = behind()
            eq(#seen("Texture", "still"), 1, what .. ": seen"); eq(picture.parent, panel, "on a panel of its own")
            eq(panel.parent, nil, "on the screen"); eq(dark.parent, panel, "with its dark ground")
            eq(panel.p.Priority[1] < copy("ground").parent.p.Priority[1], true, "under the leather")
            eq(dark.p.Priority[1] < picture.p.Priority[1], true, "that under it")
            eq(dark.p.Color[1] >> 24, 0xFF, "whole")
            local mask = seen("Rect", "hole")[1].p
            local x0, y0, wide, high = mask.Position[1], mask.Position[2], mask.Size[1], mask.Size[2]
            at(dark, x0, y0, wide, high, what .. ": the dark ground")
            at(picture, x0, y0, wide, high * 444 / 440.5, what .. ": its black rows are under the leather")
            near(wide / high, 784 / 441, 0.006, what .. ": not out of shape")
        end
        eq(select(3, behind()).p.Color[1], 0xFF808080, "half as bright")
    end
end)

test("the picture keeps its size where the hole is cut at the edge, fades with the page, goes with the hole", function()
    world()
    frame(spec({ hole = { 1700, 304, 1905, 658, 2328 }, alpha = 0.5 }))
    local panel, dark, picture = behind()
    at(picture, 1700, 304, 628, 354 * 444 / 440.5, "all of it"); at(dark, 1700, 304, 205, 354, "as wide as the hole")
    near(panel.p.Fade[1], 0.5, 0.01, "as the leather")
    frame(spec())
    eq(is_seen(picture), false, "no hole, no picture")
    frame(spec({ hole = { 1196, 304, 1824, 658 } }))
    eq(is_seen(picture), true, "again"); eq(select(3, behind()), picture, "the same one")
    frame(nil)
    eq(is_seen(picture), false, "nor without a page")
end)

test("no picture, no hole: the leather is whole, and the hole is there when the picture is", function()
    local told = spec({ hole = { 1196, 304, 1824, 658 } })
    local function whole(what)
        eq(#seen("Texture", "still"), 0, what .. ": no picture"); eq(#seen("Rect", "hole"), 0, what .. ": no hole")
        for _, art in ipairs({ "ground", "veins", "sheet" }) do
            eq(copy(art).p.MaskType[1], 1, what .. ": " .. art .. " is whole")
        end
        eq(is_seen(select(2, behind())), false, what .. ": nor its dark ground")
    end
    world()
    host.lacks.Texture = true                              -- the file is not there yet
    frame(told)
    whole("not there")
    host.lacks.Texture = nil
    frame(told)
    eq(#seen("Texture", "still"), 1, "one that comes later"); eq(copy("ground").p.MaskType[1], 0, "with its hole")
    -- refused in the very frame that shows it, whichever of its three is
    for _, kind in ipairs({ "Panel", "Rect", "Texture" }) do
        for _, name in ipairs({ "Position", "Fade", "Color", "Visible" }) do
            world()
            frame(spec())
            local set, hit = host.set, false
            function host:set(el, prop, a, b)
                if el.art == "still" and el.kind == kind and prop == name and a ~= false then
                    hit = true
                    return refuse(el)
                end
                return set(self, el, prop, a, b)
            end
            frame(told)
            local what = kind .. "'s " .. name
            eq(host.whole, not hit and "still" or nil, what .. ": taken whole, or not")
            if hit then
                eq(#seen("Rect", "hole") == 0 or #seen("Texture", "still") == 1, true, what .. ": no hole to the world")
                if #seen("Rect", "hole") == 0 then whole(what) end
            end
            local made = #host.made
            frame(told)
            eq(#host.made, made, what .. ": not tried again by itself")
            -- the host lets it be tried again when the full screen is opened next
            host.set, host.lacks.still = set, nil
            frame(told)
            eq(#seen("Texture", "still"), 1, what .. ": tried again"); eq(copy("ground").p.MaskType[1], 0, "the hole")
            eq(host.whole, "still", what .. ": and the host is told")
        end
    end
end)

test("no page leaves nothing of it to be seen, told or not told", function()
    for _, how in ipairs({ "nil", "not told" }) do
        world()
        frame(spec({ hole = { 1, 2, 30, 40 } }), 0.5)
        if how == "nil" then
            frame(nil, 0)
        else
            canvas:begin(1080)
            canvas:publish()
            canvas:apply(host)
        end
        for _, el in ipairs(host.made) do eq(is_seen(el), false, how .. ": " .. el.kind .. " " .. tostring(el.art)) end
        host.log = {}
        frame(nil)
        eq(#host.log, 0, how .. ": and it costs nothing more")
        frame(spec())
        eq(#seen("Texture", "foot") == 2 and copy("ground") ~= nil, true, how .. ": it comes back")
    end
end)

test("what is told between two frames counts for the next one", function()
    world()
    canvas:page(spec())
    canvas:cover(0.5)
    canvas:begin(1080)
    canvas:publish()
    canvas:apply(host)
    eq(copy("ground") ~= nil, true, "the page"); eq(black().p.Color[1], 0x80000000, "the cover")
    frame(nil)
    eq(copy("ground"), nil, "and for no other")
end)

test("the page lies under both lists, but its header between them, and the cover over all", function()
    world()
    for _, n in ipairs({ 1, 40, 3000 }) do
        host.room = function() return 5000 end
        for _ = 1, 100 do
            if frame(spec(), 0.5, function(window, back)
                for i = 1, n do
                    back:add_rect_filled({ i, 1 }, { i + 1, 9 }, WHITE)
                    window:add_rect_filled({ i, 20 }, { i + 1, 29 }, WHITE)
                end
            end) then break end
            host.full = function() end
        end
        local top, low, high = nil, math.huge, 0
        local header, back_high, window_low = seen("Texture", "header")[1].parent, 0, math.huge
        eq(copy("head0").parent, header, "the lines are with the ornament")
        for _, el in ipairs(host.made) do
            if el.parent == nil and el.p.Visible[1] then
                local order = el.p.Priority[1]
                if el.kind == "Panel" then
                    eq(el == header or order < 8, true, "the page: " .. order)
                elseif el.p.Color[1] == 0x80000000 then
                    top = order
                else
                    low, high = math.min(low, order), math.max(high, order)
                    if el.p.Position[2] == 1 then
                        back_high = math.max(back_high, order)
                    else
                        window_low = math.min(window_low, order)
                    end
                end
            end
        end
        eq(low > 8, true, n .. ": the lists are over the page: " .. low)
        local between = header.p.Priority[1]
        eq(back_high < between and between < window_low, true, n .. ": the header is over " .. back_high
            .. " and under " .. window_low .. ": " .. between)
        eq(top, 8191, "the cover is as high as the game tells apart"); eq(high < top, true, n .. ": over all: " .. high)
    end
end)

test("the cover: black, as strong as told, without a look of the game's", function()
    world(3440, 1440)
    frame(nil, 0)
    eq(#host.made, 0, "none for nothing")
    frame(nil, 0.25)
    eq(#host.made, 1, "one rectangle"); eq(host.lent, 0, "nothing lent")
    eq(host.made[1].p.Color[1], 0x40000000, "a quarter")
    frame(nil, 1)
    eq(written(), "Color", "one number"); eq(host.made[1].p.Color[1], 0xFF000000, "all")
    frame(nil, 7)
    eq(#host.log, 0, "no more than all")
    frame(nil, 0)
    eq(is_seen(host.made[1]), false, "gone")
end)

-- What is seen of the page: art (or kind) -> how many.
local function inventory()
    local out = {}
    for _, el in ipairs(host.made) do
        if el.kind ~= "Panel" and is_seen(el) then
            local name = el.art or el.kind
            out[name] = (out[name] or 0) + 1
        end
    end
    return out
end

test("a look the game does not have leaves out its own part, and the page is ready all the same", function()
    world()
    frame(spec())
    local all = inventory()
    local arts = { header = "Texture" }
    for art, donor in pairs(Skin.DONORS) do arts[art] = donor.page and "Copy" or nil end
    for art in pairs(arts) do
        world()
        host.lacks[art] = true
        frame(spec())
        eq(canvas:page_ready(), true, art .. ": ready")
        local got = inventory()
        for name, n in pairs(all) do
            local want = name == art and 0 or n
            if name == "Rect" and art == "ground" then want = n + 1 end     -- the plain ground
            eq(got[name] or 0, want, "without " .. art .. ": " .. name)
        end
    end
    world(2560, 1080)
    host.lacks.ground = true
    frame(spec({ hole = { 1, 2, 30, 40 } }, 2560, 1080))
    local plain = seen("Rect")[2]
    at(plain, 0, 0, 2560, 1080, "the plain ground"); eq(plain.p.Color[1] >> 24, 0xFF, "dark and whole")
    eq(plain.p.MaskType[1], 0, "with the hole")
    host.lacks.ground = nil
    frame(spec({}, 2560, 1080))
    eq(copy("ground") ~= nil, true, "one that comes later joins"); eq(plain.p.Visible[1], false, "in its place")
end)

test("a look that is refused while it is written leaves its place", function()
    world()
    frame(spec())
    local leather = copy("ground")
    leather.refused, leather.p.Visible = true, { false }       -- as the host does
    host.lacks.ground = true
    frame(spec())
    eq(#seen("Rect"), 1, "the plain ground"); eq(copy("ground"), nil, "no leather")
end)

test("a piece that is refused, as it is made or later, leaves its place, and the rest of the page is whole", function()
    local told = spec({ hole = { 100, 200, 300, 400 } })
    for _, art in ipairs({ "hole", "pulse", "band", "header", "foot" }) do
        for _, when in ipairs({ "never there", "refused as it is made", "refused later" }) do
            world()
            if art == "band" then host.lacks.foot = true end    -- the plain one's edges, asked for in its place
            if when == "never there" then host.lacks[art] = true end
            if when == "refused as it is made" then
                local add = host.add
                function host:add(kind, name, parent)
                    local el = add(self, kind, name, parent)
                    if name == art then refuse(el) end
                    return el
                end
            end
            frame(told)
            if when == "refused later" then
                for _, el in ipairs(host.made) do
                    if el.art == art then refuse(el) end
                end
            end
            frame(told)
            frame(spec({ hole = { 101, 200, 300, 400 } }))
            local what = art .. ", " .. when
            for _, el in ipairs(host.made) do
                eq(el.kind == "Copy" and el.parent == nil, false, what .. ": no look on the screen itself")
            end
            eq(copy("ground") ~= nil, true, what .. ": the leather")
            eq(copy("sheet") ~= nil, true, what .. ": the sheet")
            eq(copy("ground").p.MaskType[1], art == "hole" and 1 or 0, what .. ": whole without the hole")
            eq(copy("veins") ~= nil, art ~= "pulse", what .. ": the veins")
            local plain = art == "foot" or art == "band"
            eq(#seen("Texture", "foot"), plain and 0 or 2, what .. ": the band behind the hints")
            eq(#seen("Rect", "band"), art == "foot" and 2 or 0, what .. ": the soft edges of a plain one")
            eq(#seen("Texture", "header") > 0, art ~= "header", what .. ": the ornament")
        end
    end
end)

test("a hole refused as it is to be seen: the leather is whole in that same frame", function()
    world()
    frame(spec())
    local set = host.set
    function host:set(el, name, a, b)
        if el.art == "hole" and name == "Visible" and a then return refuse(el) end
        return set(self, el, name, a, b)
    end
    frame(spec({ hole = { 100, 200, 300, 400 } }))
    eq(copy("ground").p.MaskType[1], 1, "not cut by what is not there")
end)

test("the plain ground is not told to be whole where the game does not know masks", function()
    world()
    host.lacks.ground, host.lacks.hole = true, true
    frame(spec({ hole = { 100, 200, 300, 400 } }))
    frame(spec())
    local plain
    for _, el in ipairs(seen("Rect")) do
        if el.p.Color and el.p.Color[1] == P.ground.plain then plain = el end
    end
    eq(plain ~= nil, true, "there"); eq(plain.p.MaskType, nil, "not written")
end)

test("the page is ready when nothing is to be waited for, and is made ready before it is told", function()
    world()
    host.coming = true
    eq(canvas:page_ready(), false, "not yet")
    canvas:apply(host)
    eq(host.lent, 1, "asking has the looks lent"); eq(canvas:page_ready(), false, "waited for")
    for _, el in ipairs(host.made) do eq(is_seen(el), false, "unseen: " .. el.kind) end
    host.coming = false
    canvas:apply(host)
    eq(canvas:page_ready(), true, "there")
    local made = #host.made
    frame(spec())
    eq(#host.made, made, "all of it was made"); eq(canvas:page_ready(), true, "ready")
    host.coming = true
    frame(spec())
    eq(canvas:page_ready(), false, "a look that has to come again")
    frame(nil)
    host.lent = 0
    for _ = 1, 3 do frame(nil) end
    eq(host.lent, 0, "nothing is lent any more once nobody asks")
end)

test("the veins flare up when the page comes to be seen, each time", function()
    world()
    frame(spec(), 1)
    eq(host.woken, 0, "not in the dark")
    frame(spec(), 0.9)
    frame(spec(), 0.5)
    frame(spec(), 0)
    eq(host.woken, 1, "once")
    frame(nil)
    frame(spec({ alpha = 0 }))
    eq(host.woken, 1, "not unseen")
    frame(spec())
    eq(host.woken, 2, "the next time")
end)

test("looks whose object the game destroyed are made anew on the panels that are there", function()
    world()
    local function lines(window) window:screen_line("row", 100, 200, 50); window:glow(1, 2, 300, 40, 0.25) end
    frame(spec(), nil, lines)
    local before, panels = #host.made, 0
    for _, el in ipairs(host.made) do
        if el.kind == "Copy" then el.gone = true elseif el.kind == "Panel" then panels = panels + 1 end
    end
    host.page_epoch = host.page_epoch + 1
    frame(spec(), nil, lines)
    local copies = 0
    for i = before + 1, #host.made do
        eq(host.made[i].kind, "Copy", "only looks are made"); copies = copies + 1
    end
    eq(copies, 11, "all of them"); eq(host.woken, 2, "and the veins flare up")
    eq(copy("ground").parent, seen("Copy", "sheet")[1].parent, "on their panel")
    eq(#seen("Copy", "row"), 1, "the row's line"); eq(#seen("Copy", "cursor"), 1, "the light")
end)

test("a screen opened anew has the page anew, every number written", function()
    world()
    frame(spec(), 0.5)
    local want, before = inventory(), #host.made
    for _, el in ipairs(host.made) do el.gone = true end
    host.generation = 2
    frame(spec(), 0.5)
    eq(T.str(inventory()), T.str(want), "all of it")
    eq(#host.made, 2 * before, "made anew")
end)

-- As many list calls as the fullest page of the journal has with the list beside it, each word `y` px down.
local function crowd(y, words)
    return function(window)
        for i = 1, words or 270 do window:text(10 + i, y, WHITE, "word " .. i, 24) end
        for i = 1, 25 do window:add_rect_filled({ i * 9, y }, { i * 9 + 5, y + 9 }, WHITE) end
        for i = 1, 22 do window:screen_line("row", 10, 400, y + i) end
        for i = 1, 20 do window:gauge(10, y + i * 20, 300, 6, 0.5, 0xFF3366FF) end
        for i = 1, 22 do window:crest(i % 10, 10, y + i * 20, 20) end
    end
end

local function words()
    local out = {}
    for _, el in ipairs(host.made) do
        if el.kind == "Text" and is_seen(el) then out[#out + 1] = el end
    end
    return out
end

test("in the dark all that the fullest page needs is made, and only then the page is ready", function()
    world()
    local ticks, most = 0, 0
    repeat
        ticks = ticks + 1
        local before = #host.made
        frame(spec(), 1, function(window) window:text(5, 5, WHITE, "a", 24) end)
        most = math.max(most, #host.made - before)
        eq(ticks < 9, true, "it ends")
    until canvas:page_ready()
    eq(ticks <= 4, true, "in a few ticks: " .. ticks); eq(most <= 300, true, "none of them endless: " .. most)
    eq(#words(), 1, "what is only kept ready is not seen")
    local made = #host.made
    eq(frame(spec(), 0.5, crowd(300)), true, "the fullest page is whole in its first tick")
    eq(#words(), 270, "all its words"); eq(#host.made, made, "made of what was there")
    frame(spec(), 0, crowd(300, 100))
    frame(spec(), 0, crowd(300))
    eq(#host.made, made, "and so is any that comes after it")
end)

test("while the page is only asked for, the stock is made in the dark too", function()
    world()
    frame(nil, 1)
    local ticks = 0
    while not canvas:page_ready() do
        ticks = ticks + 1
        frame(nil, 1)
        eq(ticks < 9, true, "it ends")
    end
    local made = #host.made
    eq(made > 400, true, "made: " .. made)
    frame(spec(), 1, crowd(300))
    eq(canvas:page_ready(), true, "ready at once"); eq(#host.made, made, "all of it was there")
end)

test("a page that needs more than there is never comes by halves: the one before stays till all is made", function()
    world()
    frame(spec(), 0, function(window) window:text(5, 5, WHITE, "before", 24) end)
    frame(spec(), 0, function(window) window:text(5, 5, WHITE, "before", 24) end)
    local ticks, whole = 0, false
    repeat
        ticks = ticks + 1
        whole = frame(spec({ sheets = { { x = 300, alpha = 1 } } }), 0, crowd(300))
        if not whole then
            eq(#words(), 1, "tick " .. ticks .. ": the page before"); eq(words()[1].p.Message[1], "before", "its word")
            eq(copy("sheet").p.Position[1], 184, "its sheet"); eq(canvas:page_ready(), false, "not ready")
            eq(#host.log > 0, true, "something is made in each tick")
        end
        eq(ticks < 20, true, "it ends")
    until whole
    eq(ticks > 2, true, "it takes some: " .. ticks)
    eq(#words(), 270, "then all of it at once"); eq(copy("sheet").p.Position[1], 300, "with its sheet")
    -- the black does not wait for it
    frame(spec(), 0, crowd(300, 700))
    frame(spec(), 0.5, crowd(300, 700))
    eq(black().p.Color[1], 0x80000000, "the cover is at once as told")
end)

test("the first line on a page is the game's own when its look came before it", function()
    world()
    local function line(window) window:screen_line("row", 100, 200, 50) end
    host.lacks.row = true
    frame(spec(), 1, line)
    frame(spec(), 1, line)
    eq(#seen("Copy", "row"), 0, "a plain one, without its look")
    host.lacks.row = nil
    frame(spec(), 1)
    frame(spec(), 0, line)
    eq(#seen("Copy", "row"), 1, "then the game's, at once")
end)

test("a page is shown without what cannot be made, whatever that is", function()
    world()
    host.lacks.job, host.lacks.row = true, true
    for _ = 1, 20 do
        if frame(spec(), 0, crowd(300)) then break end
    end
    eq(#words(), 270, "without a sheet and a look")
    world()
    function host:room() return 200 - #self.made end
    function host:full() self.was_full = true end
    for _ = 1, 20 do
        if frame(spec(), 0, crowd(300)) then break end
    end
    eq(host.was_full, true, "told"); eq(host:room(), 0, "no room: as far as it goes")
    eq(#words() > 150, true, "in the order of the calls, the words first: " .. #words())
end)

test("the stock leaves the host room for everything else", function()
    world()
    local limit = 700
    function host:room() return limit - #self.made end
    for _ = 1, 9 do frame(spec(), 1) end
    eq(canvas:page_ready(), true, "ready"); eq(host:room() >= 390, true, "room left: " .. host:room())
end)

test("outside the full screen a big frame is completed by the next ones, as ever", function()
    world()
    eq(frame(nil, 0, crowd(300)), false, "not whole")
    eq(#words() > 40 and #words() < 270, true, "a part of it is there: " .. #words())
end)

-- The real host on the engine's fake, open and with nothing on it yet: the engine, and show(page, draw, n, dt), which
-- has `n` frames of that and gives how much the canvas wrote in them; watch() is called after each.
local function real_world(watch)
    local R = require("stubs/reframework")
    local Host = require("DD2DamageMeter/native/host")
    R.new()
    local E = require("stubs/gui_engine").install(R)
    local now = 0
    host = Host.new({ clock = function() return now end })
    host:display(3440, 1440)
    host:start()
    canvas = new_canvas()
    local function show(page, draw, n, dt)
        local writes = 0
        for _ = 1, n or 1 do
            now = now + (dt or 0.016)
            canvas:begin(1440)
            canvas:page(page)
            if draw then draw(canvas.window) end
            canvas:publish()
            E.late(host.step, host)
            local before = E.writes
            if host.state == "ready" then E.late(canvas.apply, canvas, host) end
            writes = writes + E.writes - before
            if watch then watch() end
        end
        return writes
    end
    show(nil, nil, 200)
    eq(host.state, "ready", "ready: " .. tostring(host.error))
    return E, show
end

-- Every piece that has a look of the full screen's.
local function draw_page_looks(window)
    window:screen_line("row", 300, 1500, 400)
    window:screen_line("top", 300, 1500, 300)
    window:screen_line("track", 1086, 1454, 350)
    window:upright(150, 210, 1300)
    window:glow(666, 216, 1162, 312, 0.25)
    window:plate(600, 400, 2800, 1000)
    window:picture("knob", 1200, 350, 27, 40, WHITE)
    window:picture("arrow", 1600, 350, 48, 48, WHITE, 1, 180)
end

-- Whether an element of the engine's is seen: it and all that it is on.
local function drawn(obj)
    while obj ~= nil do
        if obj.dead or obj.props.Visible == false or obj.props.ColorScale and obj.props.ColorScale.w == 0 then
            return false
        end
        obj = obj.parent
    end
    return true
end

-- Keeps every element the host makes with a donor's look: { { art, obj } }.
local function note_copies()
    local list, add = {}, host.add
    function host:add(kind, art, parent)
        local el = add(self, kind, art, parent)
        if kind == "Copy" and el ~= nil then list[#list + 1] = { art = art, obj = el.obj } end
        return el
    end
    return list
end

test("the leather and the veins are at full colour from the first frame they are seen in, however faint the game's are",
    function()
    local told = spec({}, 3440, 1440)
    for _, faint in ipairs({ 0x00FFFFFF, 0x80FFFFFF, WHITE }) do
        local copies, seen_once
        local function watch()
            for _, c in ipairs(copies or {}) do
                if (c.art == "ground" or c.art == "veins") and drawn(c.obj) then
                    seen_once[c.art] = true
                    eq(string.format("%s %08X", c.art, c.obj.props.Color), c.art .. " FFFFFFFF",
                        string.format("taken from one of the colour %08X", faint))
                end
            end
        end
        local E, show = real_world(watch)
        E.at_first.Color = faint
        copies, seen_once = note_copies(), {}
        show(told, nil, 20)
        eq(seen_once.ground and seen_once.veins, true, "both are seen")
        for _, c in ipairs(copies) do
            if c.art == "veins" then
                near(c.obj.parent.props.ColorScale.w, P.veins.share, 1e-6, "their strength is their panel's")
            end
        end
        -- the game's screen has come: nothing changes, nor is anything written
        for _, o in ipairs(E.elements) do
            if o.plain_name == "tex_" or o.plain_name == "mat_fireline" then o.props.Color = WHITE end
        end
        eq(show(told, nil, 5), 0, "nothing more to write")
        -- another object of the game's, as faint as the first was
        for _, go in ipairs(E.live(Skin.OBJECT_NAME)) do
            if go.gui.path == Skin.DONORS.ground.path then E.kill(go) end
        end
        seen_once = {}
        show(told, nil, 20)
        eq(seen_once.ground and seen_once.veins, true, "made anew and seen")
    end
end)

-- What a state of the game's screen can move and the mod has a number of its own for. A line of a slider is not turned
-- by the host.
local MOVED = { "Color", "Position", "Size", "Rotation", "ControlPoint", "Visible" }
local LEFT = { track = { Rotation = true } }

test("no element is ever seen with a colour, a place or a turn that came with the look of the game's", function()
    local copies, seen_arts, brought = nil, {}, {}
    local function watch()
        for _, c in ipairs(copies or {}) do
            if drawn(c.obj) then
                seen_arts[c.art] = true
                for _, prop in ipairs(MOVED) do
                    local what = c.art .. " " .. prop
                    if c.obj.brought[prop] and not brought[what] and not (LEFT[c.art] and LEFT[c.art][prop]) then
                        brought[#brought + 1], brought[what] = what, true
                    end
                end
            end
        end
    end
    local _, show = real_world(watch)
    copies = note_copies()
    local function draw(window)
        window:leather(100, 100, 900, 600)
        window:seam("items_line", 100, 200, 700, 200)
        window:seam("guild_line", 100, 200, 100, 260)
        for i, share in ipairs({ 0.5, 0, 1 }) do window:gauge(200, 200 + 20 * i, 300, 6, share, WHITE, 1) end
        draw_page_looks(window)
    end
    local function told(more) return spec(more, 3440, 1440) end
    show(nil, draw, 3)
    show(told(), draw, 20)
    local sheets = { { x = 300, alpha = 1 }, { x = 700, alpha = 0.5 } }
    show(told({ hole = { 1596, 405, 2432, 877 }, sheets = sheets }), draw, 3)
    show(nil, nil, 2)
    show(told({ alpha = 0.5 }), draw, 3)
    for art in pairs(Skin.DONORS) do eq(seen_arts[art], true, art .. " was seen") end
    eq(table.concat(brought, ", "), "", "as it was on the game's screen")
end)

test("on the real host: opened by the first page and used by every other, with minutes between", function()
    local E, show = real_world()
    local writes                           -- of the canvas, in the last show
    local screens = #E.live(Skin.OBJECT_NAME)
    local told, draw = spec({ hole = { 1596, 405, 2432, 877 } }, 3440, 1440), draw_page_looks
    local function shown()
        local out = {}
        for _, el in ipairs(E.elements) do
            local up = el
            while up ~= nil and up.props.Visible ~= false and not up.dead do up = up.parent end
            if up == nil and el.copied_from and not el.dead then
                out[el.copied_from.plain_name] = (out[el.copied_from.plain_name] or 0) + 1
            end
        end
        return out
    end
    local function row()
        for _, el in ipairs(E.elements) do
            if not el.dead and el.copied_from and el.copied_from.plain_name == "mat_UnderLine" then return el.props end
        end
    end
    local elements, copies
    for round = 1, 3 do
        show(told, draw, round == 1 and 20 or 2)
        eq(canvas:page_ready(), true, "ready within a third of a second")
        eq(#E.live(Skin.OBJECT_NAME), screens + 3, "three more objects")
        local names = shown()
        for _, name in ipairs({ "mat_fireline", "mat_bg", "mat_UnderLine", "mat_Line00", "mat_Line00_v", "texset_line",
                "s9g_cursor", "s9g_DialogBg", "mat_line_00", "mat_line_05" }) do
            eq(names[name], 1, round .. ": " .. name)
        end
        eq(names.tex_, 2, round .. ": both leathers")
        eq(row().Position.x, 300, round .. ": in its place"); eq(row().Size.w, 1200, round .. ": as long as asked")
        writes = show(told, draw, 10)
        eq(writes, 0, round .. ": nothing is written for nothing")
        elements, copies = elements or host.elements, copies or E.copies
        eq(host.elements, elements, round .. ": the elements serve again")
        eq(E.copies, copies, round .. ": as they were dressed")
        show(nil, nil, 1)
        writes = show(nil, nil, 130, 0.25)
        eq(writes, 0, round .. ": nothing is written while it is closed")
        eq(next(shown()), nil, round .. ": nothing of it is seen")
        eq(host.state, "ready", round .. ": " .. tostring(host.error))
    end
    -- a world left with the screen open: the game takes the objects, all of them or the page's alone
    show(told, draw, 20)
    for _, go in ipairs(E.live(Skin.OBJECT_NAME)) do
        if go.gui.path == Skin.DONORS.ground.path then E.kill(go) end
    end
    host:scene_changed()
    show(told, draw, 20)
    eq(shown().mat_fireline, 1, "the page's taken: there again")
    for _, go in ipairs(E.live(Skin.OBJECT_NAME)) do E.kill(go) end
    host:scene_changed()
    show(told, draw, 200)
    eq(host.state, "ready", "all taken: open again"); eq(shown().mat_fireline, 1, "with the page")
end)

T.finish()
