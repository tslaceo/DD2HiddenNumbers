-- A recording pair of native draw lists for the tests of the ui files: what they draw when the game draws the mod
-- (ui/gfx.lua's fake).
--
--   local ui = require("stubs/ui").install()        -- the windows, buttons and the cursor stay imgui's
--   local rec = require("stubs/native").install()   -- after the ui file's modules are the ones the test uses
--   ... draw ...
--   rec.calls                 every call on the two lists, in order: { fn = "gauge", layer = "window" | "back", ... },
--                             the arguments under the names of the contract (see CALLS) and by position (r[1]...); a
--                             text's narrow is 1 when none was given. A mark that is only asked for (of no colour), or
--                             that cannot be had, is not among them
--   rec.calls_of(fn[, layer]) -> { call }   the ones of one kind (of one list)
--   rec.texts() -> { string } every text drawn, in order (add_text, text and number)
--   rec.find_text(s) -> call | nil   the first text drawn that is `s`
--   rec.clear()               forgets the calls
--   rec.width = function(s, px, style) -> number   another text width than half the font size a character; style:
--                             the one the text was measured in
--   rec.icons[name] = false   dl:icon answers false for that name (else as native/skin.lua has a sign for it or not)
--   rec.marks[name] = false   the same for dl:mark, which answers nil then
--   rec.dials = false         dl:dial answers false: the game cannot draw an item's picture so
--   rec.rings = n             dl:ring answers false from the n-th + 1 of a frame on (0: the game can draw none)
--   rec.friezes = false       dl:frieze answers false: the strip behind a heading is not to be had
--   rec.remove()              ends it: imgui draws again
--
-- Points come as { x, y } tables that the callers fill anew for each call, so their numbers are taken when the call is
-- made: x, y for one point, x0, y0, x1, y1 for two, points = { { x, y } * 4 } for four. A text has px (the current
-- font size when none was given) and style ("menu" for add_text). A method that the contract does not have raises, and
-- so does a call without a number where one is needed.
local M = {}

local function num(v, what)
    if type(v) ~= "number" or v ~= v then error(what .. ": expected a number, got " .. tostring(v), 4) end
    return v
end

local function xy(p, what)
    if type(p) ~= "table" then error(what .. ": expected a { x, y } point, got " .. tostring(p), 4) end
    return num(p.x or p[1], what .. " x"), num(p.y or p[2], what .. " y")
end

local function int(v, what)
    if math.type(v) ~= "integer" then error(what .. ": expected an ImU32, got " .. tostring(v), 4) end
    return v
end

local function str(v, what)
    if type(v) ~= "string" then error(what .. ": expected a string, got " .. tostring(v), 4) end
    return v
end

local function maybe(v, what)
    if v ~= nil then num(v, what) end
    return v
end

local STYLES = { scene = true, menu = true }

local function box(r, x0, y0, x1, y1)
    r.x0, r.y0, r.x1, r.y1 = num(x0, "x0"), num(y0, "y0"), num(x1, "x1"), num(y1, "y1")
end

local function corners_of(r, p, q)
    r.x0, r.y0 = xy(p, "p")
    r.x1, r.y1 = xy(q, "q")
end

local function quad(r, a, b, c, d, color)
    r.points = {}
    for i, p in ipairs({ a, b, c, d }) do
        local x, y = xy(p, "point " .. i)
        r.points[i] = { x = x, y = y }
    end
    if #r.points ~= 4 then error("four points expected", 4) end
    r.color = int(color, "color")
end

local function text(r, rec, x, y, color, s, px, style, alpha)
    r.x, r.y, r.color, r.text = num(x, "x"), num(y, "y"), int(color, "color"), str(s, "text")
    r.px = maybe(px, "px") or rec.px()
    r.style, r.alpha = style, maybe(alpha, "alpha")
    if style ~= nil and not STYLES[style] then error("no text style " .. tostring(style), 4) end
end

-- name -> function(record, rec, arguments...) that takes the arguments under their names.
local CALLS = {
    -- ImDrawList's own
    add_text = function(r, rec, p, color, s)
        r.x, r.y = xy(p, "p")
        r.color, r.text, r.px, r.style = int(color, "color"), str(s, "text"), rec.px(), "menu"
    end,
    add_rect_filled = function(r, _, p, q, color, rounding, flags)
        corners_of(r, p, q)
        r.color, r.rounding, r.flags = int(color, "color"), rounding, flags
    end,
    add_rect = function(r, _, p, q, color, rounding, flags, thickness)
        corners_of(r, p, q)
        r.color, r.rounding, r.flags, r.thickness = int(color, "color"), rounding, flags, thickness
    end,
    add_rect_filled_multi_color = function(r, _, p, q, ul, ur, br, bl)
        corners_of(r, p, q)
        r.ul, r.ur, r.br, r.bl = int(ul, "ul"), int(ur, "ur"), int(br, "br"), int(bl, "bl")
    end,
    add_quad_filled = function(r, _, a, b, c, d, color) quad(r, a, b, c, d, color) end,
    add_quad = function(r, _, a, b, c, d, color, thickness)
        quad(r, a, b, c, d, color)
        r.thickness = thickness
    end,
    add_line = function(r, _, p, q, color, thickness)
        corners_of(r, p, q)
        r.color, r.thickness = int(color, "color"), thickness
    end,
    -- native only
    text = function(r, rec, x, y, color, s, px, style, alpha, rest, narrow)
        text(r, rec, x, y, color, s, px, style, alpha)
        r.rest, r.narrow = maybe(rest, "rest"), maybe(narrow, "narrow") or 1
        if not (r.narrow > 0 and r.narrow <= 1) then error("not a share of the letters' width: " .. r.narrow, 3) end
    end,
    number = function(r, rec, x, y, color, s, px, style, alpha, tie)
        text(r, rec, x, y, color, s, px, style, alpha)
        r.tie = tie
    end,
    key = function(r, _, tag, cx, cy, px, alpha)
        r.tag, r.x, r.y, r.px = str(tag, "tag"), num(cx, "cx"), num(cy, "cy"), num(px, "px")
        r.alpha = maybe(alpha, "alpha")
    end,
    back = function(r, _, x0, y0, x1, y1, alpha, color)
        box(r, x0, y0, x1, y1)
        r.alpha, r.color = maybe(alpha, "alpha"), color and int(color, "color")
    end,
    leather = function(r, _, x0, y0, x1, y1, alpha)
        box(r, x0, y0, x1, y1)
        r.alpha = maybe(alpha, "alpha")
    end,
    rule = function(r, _, x0, x1, y, h, alpha)
        r.x0, r.x1, r.y = num(x0, "x0"), num(x1, "x1"), num(y, "y")
        r.h, r.alpha = maybe(h, "h"), maybe(alpha, "alpha")
    end,
    line = function(r, _, x0, x1, y, alpha)
        r.x0, r.x1, r.y, r.alpha = num(x0, "x0"), num(x1, "x1"), num(y, "y"), maybe(alpha, "alpha")
    end,
    seam = function(r, _, art, x0, y0, x1, y1, alpha)
        box(r, x0, y0, x1, y1)
        r.art, r.alpha = str(art, "art"), maybe(alpha, "alpha")
        local donor = require("DD2DamageMeter/native/skin").DONORS[art]
        if donor == nil or donor.kind ~= "Material" then error("no line of the game's: " .. art, 3) end
        if (x0 == x1) == (y0 == y1) or x1 < x0 or y1 < y0 then error("a line goes right or down", 3) end
    end,
    select = function(r, _, x0, y0, x1, y1, alpha)
        box(r, x0, y0, x1, y1)
        r.alpha = maybe(alpha, "alpha")
    end,
    strip = function(r, _, x0, y0, x1, y1, alpha)
        box(r, x0, y0, x1, y1)
        r.alpha = maybe(alpha, "alpha")
    end,
    picture = function(r, _, name, cx, cy, w, h, color, alpha, turn)
        r.name, r.cx, r.cy, r.w, r.h = str(name, "name"), num(cx, "cx"), num(cy, "cy"), num(w, "w"), num(h, "h")
        r.color, r.alpha, r.turn = int(color, "color"), maybe(alpha, "alpha"), maybe(turn, "turn")
        if require("DD2DamageMeter/native/skin").PICTURES[name] == nil then error("no picture " .. name, 3) end
    end,
    screen_line = function(r, _, kind, x0, x1, y, alpha)
        r.kind, r.x0, r.x1, r.y = str(kind, "kind"), num(x0, "x0"), num(x1, "x1"), num(y, "y")
        r.alpha = maybe(alpha, "alpha")
        if kind ~= "row" and kind ~= "top" and kind ~= "track" then error("no line " .. kind, 3) end
    end,
    upright = function(r, _, x, y0, y1, alpha)
        r.x, r.y0, r.y1, r.alpha = num(x, "x"), num(y0, "y0"), num(y1, "y1"), maybe(alpha, "alpha")
    end,
    glow = function(r, _, x0, y0, x1, y1, alpha)
        box(r, x0, y0, x1, y1)
        r.alpha = maybe(alpha, "alpha")
    end,
    frieze = function(r, rec, x0, y0, x1, y1, alpha)
        box(r, x0, y0, x1, y1)
        r.alpha, r.drawn = maybe(alpha, "alpha"), rec.friezes ~= false
        return r.drawn
    end,
    plate = function(r, _, x0, y0, x1, y1, alpha)
        box(r, x0, y0, x1, y1)
        r.alpha = maybe(alpha, "alpha")
    end,
    badge = function(r, _, number, x, y, size, alpha)
        r.number, r.x, r.y, r.size = number, num(x, "x"), num(y, "y"), num(size, "size")
        r.alpha = maybe(alpha, "alpha")
        r.drawn = require("DD2DamageMeter/native/skin").badge(number)
        return r.drawn
    end,
    crest = function(r, _, job, x, y, size, alpha)
        r.job, r.x, r.y, r.size = job, num(x, "x"), num(y, "y"), num(size, "size")
        r.alpha = maybe(alpha, "alpha")
    end,
    mark = function(r, rec, name, x, y, h, color, alpha)
        local M = require("DD2DamageMeter/native/skin").MARKS[str(name, "name")]
        if M == nil then error("no mark " .. name, 3) end
        r.name, r.x, r.y, r.h = name, num(x, "x"), num(y, "y"), num(h, "h")
        r.color, r.alpha = int(color, "color"), maybe(alpha, "alpha")
        r.w = r.h * M.w / M.h
        r.unseen = rec.marks[name] == false or r.color >> 24 == 0
        if rec.marks[name] == false then return nil end
        return r.w
    end,
    dial = function(r, rec, item, cx, cy, size, gone, alpha)
        r.item, r.cx, r.cy, r.size = int(item, "item"), num(cx, "cx"), num(cy, "cy"), num(size, "size")
        r.gone, r.alpha = int(gone, "gone"), maybe(alpha, "alpha")
        r.drawn = rec.dials ~= false
        return r.drawn
    end,
    ring = function(r, rec, cx, cy, size, gone, alpha, dark)
        r.cx, r.cy, r.size, r.gone = num(cx, "cx"), num(cy, "cy"), num(size, "size"), int(gone, "gone")
        r.alpha, r.dark = maybe(alpha, "alpha"), dark == true
        r.drawn = #rec.calls_of("ring") < (rec.rings or math.huge)
        return r.drawn
    end,
    gauge = function(r, _, x, y, w, h, share, color, alpha, bright)
        r.x, r.y, r.w, r.h = num(x, "x"), num(y, "y"), num(w, "w"), num(h, "h")
        r.share, r.color, r.alpha = num(share, "share"), int(color, "color"), maybe(alpha, "alpha")
        r.bright = maybe(bright, "bright")
    end,
    icon = function(r, rec, name, x, y, size, color, alpha)
        r.name, r.x, r.y, r.size = name, num(x, "x"), num(y, "y"), num(size, "size")
        r.color, r.alpha = int(color, "color"), maybe(alpha, "alpha")
        r.drawn = rec.icons[name] ~= false and require("DD2DamageMeter/native/skin").icon(name) ~= nil
        return r.drawn
    end,
}

local function list(rec, layer)
    local dl = { native = true }
    for fn, take in pairs(CALLS) do
        dl[fn] = function(self, ...)
            if self ~= dl then error(fn .. ": called without its list (dl:" .. fn .. ")", 2) end
            local r = table.pack(...)
            r.fn, r.layer = fn, layer
            local answer = take(r, rec, ...)
            if not r.unseen then rec.calls[#rec.calls + 1] = r end
            return answer
        end
    end
    return setmetatable(dl, {
        __index = function(_, name) error("the native list has no " .. tostring(name), 2) end,
        __newindex = function(_, name) error("the native list takes no " .. tostring(name), 2) end,
    })
end

function M.install()
    local Gfx = require("DD2DamageMeter/ui/gfx")
    local rec = { calls = {}, icons = {}, marks = {}, px = Gfx.px }
    rec.window, rec.back = list(rec, "window"), list(rec, "back")

    function rec.calls_of(fn, layer)
        local out = {}
        for _, c in ipairs(rec.calls) do
            if c.fn == fn and (layer == nil or c.layer == layer) then out[#out + 1] = c end
        end
        return out
    end

    function rec.texts()
        local out = {}
        for _, c in ipairs(rec.calls) do
            if c.text ~= nil then out[#out + 1] = c.text end
        end
        return out
    end

    function rec.find_text(s)
        for _, c in ipairs(rec.calls) do
            if c.text == s then return c end
        end
        return nil
    end

    function rec.clear() rec.calls = {} end
    function rec.remove() Gfx.fake(nil) end

    Gfx.fake(rec)
    return rec
end

return M
