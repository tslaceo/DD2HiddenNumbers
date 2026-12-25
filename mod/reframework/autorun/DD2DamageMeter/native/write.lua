-- Writing the elements of the game's GUI: each of these runs a setter of the host (native/host.lua) only for what
-- differs from what it wrote last, which it keeps on the element. For the canvas (native/canvas.lua) and the page under
-- it (native/page.lua), which read the same fields: x, y, w, h, color, alpha, seen, order, seq, pat, turn.
--
--   Write.place(host, el, x, y), Write.resize(host, el, w, h), Write.box(host, el, x, y, w, h)
--   Write.paint(host, el, color)      ImU32 (0xAABBGGRR)
--   Write.fade(host, panel, alpha)    0..1, with all that is on it
--   Write.see(host, el, on), Write.order(host, el, n)
--   Write.pattern(host, el, seq, pat), Write.turn(host, el, degrees)
--   Write.once(host, el, name, a, b)  any other property of the host's
--   Write.round(v) -> whole number    raises for what is no finite number, before it gets to the game
--   Write.faded(color, alpha) -> color      `color` with its own alpha × alpha (nil: 1)
--   Write.share(alpha) -> alpha       0..1 in steps an eye does not see: a fade writes no more than it has to
local Write = {}

local floor, max, min = math.floor, math.max, math.min

function Write.round(v)
    local r = floor(v + 0.5)
    if math.type(r) ~= "integer" then error("not a finite number: " .. tostring(v), 3) end
    return r
end

function Write.faded(color, alpha)
    if alpha == nil or alpha >= 1 then return color & 0xFFFFFFFF end
    local a = floor(((color >> 24) & 0xFF) * max(0, alpha) + 0.5)
    return (color & 0xFFFFFF) | (a << 24)
end

function Write.share(alpha)
    if alpha == nil then return 1 end
    return floor(max(0, min(1, alpha)) * 255 + 0.5) / 255
end

local function place(host, el, x, y)
    if el.x ~= x or el.y ~= y then
        host:set(el, "Position", x, y)
        el.x, el.y = x, y                    -- after it: a write that raised in follow is made again by the next apply
    end
end

local function resize(host, el, w, h)
    if el.w ~= w or el.h ~= h then
        el.w, el.h = w, h
        host:set(el, "Size", w, h)
    end
end

Write.place, Write.resize = place, resize

function Write.box(host, el, x, y, w, h)
    place(host, el, x, y)
    resize(host, el, w, h)
end

function Write.paint(host, el, color)
    if el.color ~= color then
        el.color = color
        host:set(el, "Color", color)
    end
end

function Write.fade(host, el, alpha)
    if el.alpha ~= alpha then
        el.alpha = alpha
        host:set(el, "Fade", alpha)
    end
end

function Write.see(host, el, on)
    if el.seen ~= on then
        el.seen = on
        host:set(el, "Visible", on)
    end
end

function Write.order(host, el, n)
    if el.order ~= n then
        el.order = n
        host:set(el, "Priority", n)
    end
end

function Write.pattern(host, el, seq, pat)
    if el.seq ~= seq or el.pat ~= pat then
        el.seq, el.pat = seq, pat
        host:set(el, "Pattern", seq, pat)
    end
end

function Write.turn(host, el, degrees)
    if el.turn ~= degrees then
        el.turn = degrees
        host:set(el, "Rotation", degrees)
    end
end

function Write.once(host, el, name, a, b)
    local last = el.last
    if last == nil then
        last = {}
        el.last = last
    end
    local was = last[name]
    if was == nil then
        last[name] = { a, b }
    elseif was[1] ~= a or was[2] ~= b then
        was[1], was[2] = a, b
    else
        return
    end
    host:set(el, name, a, b)
end

return Write
