-- Where the calls of the mod's drawing end on the picture: the native lists do not clip.
--   Bounds.width(s, px) -> number   the width of a text about as wide as the game's face has it (estimated a letter at
--                                   a time, checked on names and numbers of a screenshot), in fractions of a pixel as
--                                   the game's are; for rec.width
--   Bounds.cuts(Kit) -> list, stop   notes every text the kit cuts to fit until stop() is called: { text, shown, miss }
--                                   (miss: by how many pixels the whole one was too wide)
--   Bounds.box(call) -> x0, y0, x1, y1   what a call of stubs/native.lua covers (a text: its glyphs with descenders; a
--                                   bar: its dark base, without its glow; an item's picture without its empty edge)
--   Bounds.seen(call) -> boolean    false for an icon of no colour: such a one is only asked for
local Bounds = {}

local WIDE = { ["ж"] = 0.85, ["ш"] = 0.9, ["щ"] = 0.9, ["ю"] = 0.85, ["м"] = 0.72, ["ы"] = 0.78, ["ф"] = 0.7,
    ["Ж"] = 1.05, ["Ш"] = 1.05, ["Щ"] = 1.05, ["М"] = 0.92, ["—"] = 1, ["→"] = 1, ["…"] = 1, ["·"] = 0.28,
    m = 0.9, w = 0.85, M = 1.02, W = 1.13, i = 0.32, l = 0.32, I = 0.32, ["%"] = 0.9 }

local function advance(cp)
    local c = utf8.char(cp)
    if WIDE[c] then return WIDE[c] end
    if cp == 32 or c:match("^[%.,:;'|!]$") then return 0.28 end
    if c:match("^[%(%)%-/]$") then return 0.35 end
    if c:match("^[a-z]$") then return 0.565 end
    if c:match("^[A-Z]$") then return 0.79 end
    if cp >= 0x410 and cp <= 0x42F then return 0.74 end
    return 0.56
end

local FONT_K = 1.2 -- the font size of a text asked at 1 px

function Bounds.width(s, px)
    local w = 0
    for _, cp in utf8.codes(s) do w = w + advance(cp) end
    return w * px * FONT_K
end

function Bounds.cuts(Kit)
    local K = getmetatable(Kit.new({ x = 0, y = 0, w = 1, h = 1 })).__index
    local fit, list = K.fit, {}
    K.fit = function(self, s, w, px, mark)
        local shown = fit(self, s, w, px, mark)
        if s ~= nil and shown ~= s then
            list[#list + 1] = { text = s, shown = shown, miss = self:width(s, px) - w }
        end
        return shown
    end
    return list, function() K.fit = fit end
end

function Bounds.box(c, width)
    if c.fn == "text" or c.fn == "add_text" then
        local middle, size = c.y + c.px * 0.485, c.px * FONT_K
        local w = (width or Bounds.width)(c.text, c.px) * (c.narrow or 1)
        return c.x, middle - 0.47 * size, c.x + w, middle + 0.55 * size
    elseif c.fn == "gauge" then
        local u, middle = math.max(0.8, c.h / 6.1875), c.y + c.h / 2
        return c.x, middle - 4 * u, c.x + c.w, middle + 4 * u
    elseif c.fn == "crest" or c.fn == "icon" or c.fn == "badge" then
        return c.x, c.y, c.x + c.size, c.y + c.size
    elseif c.fn == "mark" then
        return c.x, c.y, c.x + c.w, c.y + c.h
    elseif c.fn == "dial" then              -- its rim: the picture is inside, the disc fades out around it
        local half = require("DD2DamageMeter/native/skin").DIAL.rim.size / 2 * c.size
        return c.cx - half, c.cy - half, c.cx + half, c.cy + half
    elseif c.fn == "key" then
        local half = 0.65 * c.px * FONT_K
        return c.x - half, c.y - half, c.x + half, c.y + half
    elseif c.fn == "rule" then
        return c.x0, c.y - c.h / 2, c.x1, c.y + c.h / 2
    elseif c.fn == "line" then
        return c.x0, c.y, c.x1, c.y + 2
    elseif c.points then
        local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
        for _, p in ipairs(c.points) do
            x0, y0, x1, y1 = math.min(x0, p.x), math.min(y0, p.y), math.max(x1, p.x), math.max(y1, p.y)
        end
        return x0, y0, x1, y1
    end
    return c.x0, c.y0, c.x1, c.y1
end

function Bounds.seen(c)
    return not (c.fn == "icon" and c.color >> 24 == 0)
end

return Bounds
