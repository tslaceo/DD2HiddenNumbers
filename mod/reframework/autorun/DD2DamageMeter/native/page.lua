-- The page: what the mod's full screen holds still under what it draws, made of the looks and pictures of the
-- game's System screen (Skin.PAGE): the leather with its veins, sheets with a torn left edge, the ornament and the
-- lines of the header, the dark band behind the hints. And the cover, black over all of the mod's. It is built once and
-- then only moved and faded: each number is written when it differs from the last one. The canvas (native/canvas.lua)
-- takes down what is asked for and hands it over where the GUI may be written.
--
-- The hole in the leather does not show the world but a still of the game's (Skin.PAGE.still), which lies under it.
-- Where that cannot be had there is no hole: the leather is whole, and what the hole is for stands on it.
--
--   Page.new() -> page
--   page:apply(host, spec)      spec: as canvas:page is told, all its fields there; nil: nothing is seen
--   page:prepare(host) -> ready      makes what is not there yet, unseen where nothing is; ready: each part is there,
--                               or given up (host:page_coming). A part the game does not have or refuses is left out,
--                               but for the leather, which leaves a plain dark ground
--   page:cover(host, a)         0..1
--   page:drop_looks()           what the looks were taken from is gone (host.page_epoch): their elements are to be
--                               made anew
--
-- Its elements lie under the canvas' lists (below the priority Page.UNDER), but for two: the header is between them, at
-- Page.BETWEEN, for the game has the lines, and the ornament over those, over the letters of its title; the cover is at
-- Page.OVER.
local Skin = require("DD2DamageMeter/native/skin")
local Write = require("DD2DamageMeter/native/write")

local Page = { UNDER = 8, BETWEEN = 4096, OVER = 8191 }
Page.__index = Page

local GROUND, FOOT = 1, 2              -- the panels' order, the header's aside
local BEHIND = 0                       -- under both, what is seen through the hole
local HOLE, PLAIN, LEATHER, VEINS, SHEETS = 0, 1, 2, 3, 4  -- on the ground's panel; the sheets from there on
local PLAIN_FOOT = 3                   -- on the foot's panel the plain band's three, then the picture's halves
local CUT, WHOLE, MASK = 0, 1, 2       -- MaskType: cut by the panel's mask, not cut, the mask
local INSIDE_OUT = 2                   -- MaskMode: what is under the mask is not seen
local BLACK, WHITE = 0xFF000000, 0xFFFFFFFF
local PAST = 2                         -- px the cover reaches past the picture's edges

local box, paint, see, round = Write.box, Write.paint, Write.see, Write.round
local max = math.max

function Page.new()
    return setmetatable({ looks = {}, sheets = {}, lines = {}, ornament = {}, behind = {}, halves = {} }, Page)
end

local function panel(host, order)
    local el = host:add("Panel")
    Write.order(host, el, order)
    see(host, el, false)
    return el
end

local function rect(host, on, order, color)
    local el = host:add("Rect", nil, on)
    Write.order(host, el, order)
    if color then paint(host, el, color) end
    return el
end

-- A rect or a panel that the page can be seen without, `name` its art; nil when the game refused one (host:add).
local function piece(host, kind, name, on, order)
    local el = host:has(kind, name) and host:add(kind, name, on) or nil
    if el ~= nil then Write.order(host, el, order) end
    return el
end

-- What is there of a piece or a look: nil when it was refused.
local function there(el)
    if el == nil or el.refused then return nil end
    return el
end

-- list[key]: the element with a look (or a picture) of the page's on that panel, made when it can be; nil when it
-- cannot, or was refused. Another one is made when the host has the art of a refused one again.
local function part(host, list, key, kind, art, on, order)
    local el = list[key]
    if there(el) == nil and host:has(kind, art) then
        el = host:add(kind, art, on)
        list[key] = el
        if el ~= nil then Write.order(host, el, order) end
    end
    return there(el)
end

function Page:drop_looks()
    self.looks, self.sheets, self.lines = {}, {}, {}
    self.awake = false
end

-- The n-th sheet, on the ground: the hole is cut out of it too.
local function sheet(self, host, n)
    return part(host, self.sheets, n, "Copy", "sheet", self.ground, SHEETS + n)
end

-- The still, nil when it is not to be had: on a dark ground, for as long as the game has nothing to draw of it yet, and
-- that on a panel of its own. The three have one name: with one refused no other is made.
local function still(self, host)
    if self.behind.panel ~= nil and self.behind.panel.refused then self.behind = {} end
    local B = self.behind
    local panel = part(host, B, "panel", "Panel", "still", nil, BEHIND)
    if panel == nil then return nil end
    if panel.seen == nil then see(host, panel, false) end
    local dark, picture = part(host, B, "dark", "Rect", "still", panel, 0),
        part(host, B, "picture", "Texture", "still", panel, 1)
    if dark ~= nil then paint(host, dark, Skin.PAGE.ground.plain) end
    if picture ~= nil then paint(host, picture, Skin.PAGE.still.color) end
    return there(picture)
end

function Page:prepare(host)
    if self.ground == nil then
        self.ground = panel(host, GROUND)
        host:set(self.ground, "MaskMode", INSIDE_OUT)
        self.hole = piece(host, "Rect", "hole", self.ground, HOLE)
        if self.hole ~= nil then
            paint(host, self.hole, WHITE)
            host:set(self.hole, "MaskType", MASK)
            see(host, self.hole, false)
        end
        self.plain = rect(host, self.ground, PLAIN, Skin.PAGE.ground.plain)
        self.pulse = piece(host, "Panel", "pulse", self.ground, VEINS)      -- the veins': its strength is theirs
    end
    if self.head == nil then self.head = panel(host, Page.BETWEEN) end
    if self.foot == nil then
        local F = Skin.PAGE.foot.plain
        local clear = F.color & 0xFFFFFF
        self.foot = panel(host, FOOT)
        -- the plain band; its soft edges above and below can be missed
        self.band = { above = piece(host, "Rect", "band", self.foot, 1), middle = rect(host, self.foot, 2, F.color),
            below = piece(host, "Rect", "band", self.foot, 3) }
        if self.band.above ~= nil then host:set(self.band.above, "Down", clear, F.color) end
        if self.band.below ~= nil then host:set(self.band.below, "Down", F.color, clear) end
    end
    part(host, self.looks, "leather", "Copy", "ground", self.ground, LEATHER)
    if there(self.pulse) then part(host, self.looks, "veins", "Copy", "veins", self.pulse, 0) end
    sheet(self, host, 1)
    still(self, host)
    for i, o in ipairs(Skin.PAGE.ornament) do
        local el = part(host, self.ornament, i, "Texture", "header", self.head, #Skin.PAGE.lines + i)
        if el ~= nil then
            Write.pattern(host, el, 0, o.pattern)
            paint(host, el, Skin.PAGE.ornament.color)
        end
    end
    for i, l in ipairs(Skin.PAGE.lines) do
        local el = part(host, self.lines, i, "Copy", l.art, self.head, i)
        if el ~= nil then
            paint(host, el, Skin.PAGE.lines.color)
            if l.turn then Write.turn(host, el, l.turn) end
        end
    end
    for i, half in ipairs(Skin.PAGE.foot) do
        local el = part(host, self.halves, i, "Texture", "foot", self.foot, PLAIN_FOOT + i)
        if el ~= nil then
            Write.pattern(host, el, 0, half.pattern)
            paint(host, el, Skin.PAGE.foot.color)
        end
    end
    return not host:page_coming()
end

-- What lies on the ground is cut by the hole, or is whole.
local function cut(host, el, on)
    if el ~= nil then Write.once(host, el, "MaskType", on and CUT or WHOLE) end
end

-- As large as the game has it, or larger where the picture is, about the picture's middle.
local function spread(host, el, spec)
    local G = Skin.PAGE.ground
    local s = max(spec.k, spec.w / G.w, spec.h / G.h)
    box(host, el, (spec.w - G.w * s) / 2, (spec.h - G.h * s) / 2, G.w * s, G.h * s)
end

-- The still where the hole will be, from its left top; `right`: how far it goes there, also past the hole's edge.
-- False: there is none.
local function put_still(self, host, spec, x0, y0, x1, y1, right)
    local picture = still(self, host)
    if picture == nil then return false end
    local B, S = self.behind, Skin.PAGE.still
    Write.fade(host, B.panel, Write.share(spec.alpha))
    if there(B.dark) then box(host, B.dark, x0, y0, max(0, x1 - x0), max(0, y1 - y0)) end
    box(host, picture, x0, y0, max(0, right - x0), max(0, y1 - y0) * S.h / S.seen)
    if there(B.panel) then see(host, B.panel, true) end
    if there(picture) == nil or there(B.panel) == nil then return false end
    if there(B.dark) then host:found("still") end
    return true
end

local function put_ground(self, host, spec)
    local leather, hole = there(self.looks.leather), spec.hole
    local veins = there(self.pulse) and there(self.looks.veins)
    Write.fade(host, self.ground, Write.share(spec.alpha))
    local open = hole ~= nil and host:has("MaskMode") and there(self.hole) ~= nil
    if open then
        local x0, y0, x1, y1 = round(hole[1]), round(hole[2]), round(hole[3]), round(hole[4])
        box(host, self.hole, x0, y0, max(0, x1 - x0), max(0, y1 - y0))
        open = put_still(self, host, spec, x0, y0, x1, y1, round(hole[5] or hole[3]))
    end
    if self.hole ~= nil then see(host, self.hole, open) end
    open = open and there(self.hole) ~= nil          -- it may have been refused just now
    if not open and there(self.behind.panel) then see(host, self.behind.panel, false) end
    see(host, self.plain, leather == nil)
    if leather == nil then
        box(host, self.plain, 0, 0, spec.w, spec.h)
        -- with the mask refused this may be refused as well, and here it would be an error
        if host:has("Rect", "hole") then cut(host, self.plain, open) end
    else
        spread(host, leather, spec)
        cut(host, leather, open)
    end
    if veins ~= nil then
        local V = Skin.PAGE.veins
        spread(host, veins, spec)
        cut(host, veins, open)
        local a, b, c, strength = host:veins()
        if a ~= nil then
            Write.once(host, veins, "Float0", a)
            Write.once(host, veins, "Float1", b)
            Write.once(host, veins, "Float2", c)
        end
        Write.fade(host, self.pulse, (strength or V.still) * V.share)
    end
    local S, n = Skin.PAGE.sheet, #spec.sheets
    for i = 1, max(n, #self.sheets) do
        local told, el = spec.sheets[i], self.sheets[i]
        if told ~= nil then el = sheet(self, host, i) end
        local color = told and Write.faded(S.color, told.alpha) or 0
        if el ~= nil and not el.refused then
            see(host, el, color >> 24 > 0)
            if color >> 24 > 0 then
                box(host, el, told.x, 0, S.w * spec.k, spec.h)
                paint(host, el, color)
                cut(host, el, open)
            end
        end
    end
    see(host, self.ground, spec.alpha > 0)
end

local function put_head(self, host, spec)
    local k, x, y = spec.k, spec.x, spec.y
    local alpha = Write.share(spec.head * spec.alpha)
    Write.fade(host, self.head, alpha)
    for i, o in ipairs(Skin.PAGE.ornament) do
        local el = self.ornament[i]
        if el ~= nil then box(host, el, x + o.x * k, y + o.y * k, o.w * k, o.h * k) end
    end
    local L = Skin.PAGE.lines
    for i, l in ipairs(L) do
        local el, out = self.lines[i], l.wide and max(0, x) or 0
        if el ~= nil then box(host, el, x + l.x * k - out, y + l.y * k, l.w * k + 2 * out, L.h * k) end
    end
    see(host, self.head, alpha > 0)
end

-- The plain band, or none of it.
local function plain_foot(self, host, spec, on)
    local F, k, y = Skin.PAGE.foot.plain, spec.k, spec.y
    local y0, y1, y2, y3 = round(y + F.y0 * k), round(y + F.y1 * k), round(y + F.y2 * k), round(y + F.y3 * k)
    local function put(el, from, to)
        if there(el) == nil then return end
        if on then box(host, el, 0, from, spec.w, to - from) end
        see(host, el, on)
    end
    put(self.band.above, y0, y1)
    put(self.band.middle, y1, y2)
    put(self.band.below, y2, y3)
end

-- Both kinds lie on whole pixels: two pieces would show a line where they meet.
local function put_foot(self, host, spec)
    local halves, k, y = self.halves, spec.k, spec.y
    local alpha = Write.share(spec.foot * spec.alpha)
    Write.fade(host, self.foot, alpha)
    local function both() return there(halves[1]) ~= nil and there(halves[2]) ~= nil end
    if both() then
        for i, half in ipairs(Skin.PAGE.foot) do
            local y0, y1 = round(y + half[1] * k), round(y + half[2] * k)
            box(host, halves[i], 0, y0, spec.w, y1 - y0)
        end
    end
    local pictured = both()                          -- one may have been refused just now
    for i = 1, #Skin.PAGE.foot do
        if there(halves[i]) then see(host, halves[i], pictured) end
    end
    plain_foot(self, host, spec, not pictured)
    see(host, self.foot, alpha > 0)
end

function Page:apply(host, spec)
    if spec == nil then
        if self.ground == nil then return end
        if there(self.behind.panel) then see(host, self.behind.panel, false) end
        see(host, self.ground, false)
        see(host, self.head, false)
        see(host, self.foot, false)
        self.awake = false
        return
    end
    put_ground(self, host, spec)
    put_head(self, host, spec)
    put_foot(self, host, spec)
    -- the moment it comes to be seen the veins flare up, as when the game opens the screen
    local seen = spec.alpha > 0 and (self.dark or 0) < 1
    if seen and not self.awake then host:wake_veins() end
    self.awake = seen
end

function Page:cover(host, a)
    a = Write.share(a)
    self.dark = a
    local el = self.black
    if el == nil then
        if a == 0 then return end
        el = host:add("Rect")
        self.black = el
        Write.order(host, el, Page.OVER)
    end
    if a > 0 then
        box(host, el, -PAST, -PAST, host.w + 2 * PAST, host.h + 2 * PAST)
        paint(host, el, Write.faded(BLACK, a))
    end
    see(host, el, a > 0)
end

return Page
