-- The page: what the mod's full screen holds still under everything it draws, made of the looks and pictures of the
-- game's System screen (Skin.PAGE): the leather with its veins, sheets with a torn left edge, the ornament and the
-- lines of the header, the dark band behind the hints. And the cover, black over all of the mod's. It is built once and
-- then only moved and faded: each number is written when it differs from the last one. The canvas (native/canvas.lua)
-- takes down what is asked for and hands it over where the GUI may be written.
--
--   Page.new() -> page
--   page:apply(host, spec)      spec: as canvas:page is told, all its fields there; nil: nothing is seen
--   page:prepare(host) -> ready      makes what is not there yet, unseen where nothing is; ready: each part is there,
--                               or given up (host:page_coming). A part the game does not have is left out, but for the
--                               leather, which leaves a plain dark ground
--   page:cover(host, a)         0..1
--   page:drop_looks()           what the looks were taken from is gone (host.page_epoch): their elements are to be
--                               made anew
--
-- Its elements lie under the canvas' lists, but for the cover: Page.UNDER and Page.OVER are the priorities it takes.
local Skin = require("DD2DamageMeter/native/skin")
local Write = require("DD2DamageMeter/native/write")

local Page = { UNDER = 8, OVER = 8191 }
Page.__index = Page

local GROUND, HEAD, FOOT = 1, 2, 3     -- the panels' order
local HOLE, PLAIN, LEATHER, VEINS, SHEETS = 0, 1, 2, 3, 4  -- on the ground's panel; the sheets from there on
local CUT, WHOLE, MASK = 0, 1, 2       -- MaskType: cut by the panel's mask, not cut, the mask
local INSIDE_OUT = 2                   -- MaskMode: what is under the mask is not seen
local BLACK, WHITE = 0xFF000000, 0xFFFFFFFF
local PAST = 2                         -- px the cover reaches past the picture's edges

local box, paint, see, round = Write.box, Write.paint, Write.see, Write.round
local max = math.max

function Page.new()
    return setmetatable({ looks = {}, sheets = {}, lines = {}, ornament = {} }, Page)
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

-- list[key]: the element with a look (or a picture) of the page's on that panel, made when it can be; nil when it
-- cannot, or was refused.
local function part(host, list, key, kind, art, on, order)
    local el = list[key]
    if el == nil and host:has(kind, art) then
        el = host:add(kind, art, on)
        list[key] = el
        if el ~= nil then Write.order(host, el, order) end
    end
    if el == nil or el.refused then return nil end
    return el
end

function Page:drop_looks()
    self.looks, self.sheets, self.lines = {}, {}, {}
    self.awake = false
end

-- The n-th sheet, on the ground: the hole is cut out of it too.
local function sheet(self, host, n)
    return part(host, self.sheets, n, "Copy", "sheet", self.ground, SHEETS + n)
end

function Page:prepare(host)
    if self.ground == nil then
        self.ground = panel(host, GROUND)
        host:set(self.ground, "MaskMode", INSIDE_OUT)
        self.hole = rect(host, self.ground, HOLE, WHITE)
        host:set(self.hole, "MaskType", MASK)
        see(host, self.hole, false)
        self.plain = rect(host, self.ground, PLAIN, Skin.PAGE.ground.plain)
        self.pulse = host:add("Panel", nil, self.ground)      -- the veins': its strength is theirs
        Write.order(host, self.pulse, VEINS)
    end
    if self.head == nil then self.head = panel(host, HEAD) end
    if self.foot == nil then
        local F = Skin.PAGE.foot
        local clear = F.color & 0xFFFFFF
        self.foot = panel(host, FOOT)
        self.band = { rect(host, self.foot, 1), rect(host, self.foot, 2, F.color), rect(host, self.foot, 3) }
        host:set(self.band[1], "Down", clear, F.color)
        host:set(self.band[3], "Down", F.color, clear)
    end
    part(host, self.looks, "leather", "Copy", "ground", self.ground, LEATHER)
    part(host, self.looks, "veins", "Copy", "veins", self.pulse, 0)
    sheet(self, host, 1)
    for i, o in ipairs(Skin.PAGE.ornament) do
        local el = part(host, self.ornament, i, "Texture", "header", self.head, i)
        if el ~= nil then
            Write.pattern(host, el, 0, o.pattern)
            paint(host, el, Skin.PAGE.ornament.color)
        end
    end
    for i, l in ipairs(Skin.PAGE.lines) do
        local el = part(host, self.lines, i, "Copy", l.art, self.head, #Skin.PAGE.ornament + i)
        if el ~= nil then paint(host, el, Skin.PAGE.lines.color) end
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

local function put_ground(self, host, spec)
    local leather, veins, hole = self.looks.leather, self.looks.veins, spec.hole
    if leather ~= nil and leather.refused then leather = nil end
    if veins ~= nil and veins.refused then veins = nil end
    Write.fade(host, self.ground, Write.share(spec.alpha))
    local open = hole ~= nil and host:has("MaskMode")
    if open then
        local x0, y0, x1, y1 = round(hole[1]), round(hole[2]), round(hole[3]), round(hole[4])
        box(host, self.hole, x0, y0, max(0, x1 - x0), max(0, y1 - y0))
    end
    see(host, self.hole, open)
    see(host, self.plain, leather == nil)
    if leather == nil then
        box(host, self.plain, 0, 0, spec.w, spec.h)
        cut(host, self.plain, open)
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

local function put_foot(self, host, spec)
    local F, k, y = Skin.PAGE.foot, spec.k, spec.y
    local alpha = Write.share(spec.foot * spec.alpha)
    Write.fade(host, self.foot, alpha)
    -- on whole pixels: two of them would show a line where they meet
    local y0, y1, y2, y3 = round(y + F.y0 * k), round(y + F.y1 * k), round(y + F.y2 * k), round(y + F.y3 * k)
    box(host, self.band[1], 0, y0, spec.w, y1 - y0)
    box(host, self.band[2], 0, y1, spec.w, y2 - y1)
    box(host, self.band[3], 0, y2, spec.w, y3 - y2)
    see(host, self.foot, alpha > 0)
end

function Page:apply(host, spec)
    if spec == nil then
        if self.ground == nil then return end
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
