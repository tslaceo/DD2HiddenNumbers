-- Where in the game's window its picture lies. For nearly everybody the picture is all of the window. In borderless
-- mode the window is as large as the desktop, and at a resolution of another shape the game puts its picture in the
-- middle of it, with black at the sides or above and below.
-- Who works in what: the game stretches its GUI over the picture; imgui draws and has the mouse in the window's pixels;
-- draw.world_to_screen gives the share of the picture a point is at times the window's size, black or not (the game's
-- worldPos2ScreenPos is told nothing else). ui/gfx.lua turns the last two into places in the picture, and nobody else
-- needs to know of the window.
--
--   Picture.look(w, h) -> P | nil   asks the game now; w x h: the window's size as imgui has it. nil: the picture is
--        all of the window, or it cannot be told where it is. Else P = { x, y, w, h: the picture in the window, whole
--        pixels; across, down: what a projected point is to be multiplied by to be in the picture's pixels }, the same
--        table as long as it says the same. Without a main view (a load) the answer stays what it was, unless the
--        window has another size. Never raises, and keeps nothing of the game's
--   Picture.trouble() -> why | nil   what was wrong with the rectangle the last time there was a view: not there, not
--        four numbers, empty, or not in the window
local Safe = require("DD2DamageMeter/game/safe")

local Picture = {}

local NEAR = 1             -- px: so far from the window's edge is at it

local last, for_w, for_h   -- the last answer, and the window it was for
local trouble

local function finite(v)
    return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
end

local function round(v)
    return math.floor(v + 0.5)
end

local function edges(rect) return rect.l, rect.t, rect.r, rect.b end
local function sides(size) return size.w, size.h end

local function refuse(why, ...)
    error(string.format(why .. ": %.1f %.1f %.1f %.1f in %.0f x %.0f", ...), 0)
end

-- The picture's edges as the game gives them, in the pixels of a window of ww x wh; raises with what is wrong.
local function rectangle(view, ww, wh)
    local rect = Safe.call(view, "get_PresentRect")
    if rect == nil then error("it gives none", 0) end
    local ok, l, t, r, b = pcall(edges, rect)
    if not (ok and finite(l) and finite(t) and finite(r) and finite(b)) then error("not four numbers", 0) end
    if r - l < 1 or b - t < 1 then refuse("empty", l, t, r, b, ww, wh) end
    if l < -NEAR or t < -NEAR or r > ww + NEAR or b > wh + NEAR then
        refuse("not in the window", l, t, r, b, ww, wh)
    end
    return l, t, r, b
end

-- The answer as numbers: nothing when the picture is all of the window.
local function place(view, w, h)
    -- the window as the view has it: imgui's, but for a frame in which only one of the two knows of a change
    local ok, ww, wh = pcall(sides, Safe.call(view, "get_WindowSize"))
    if not (ok and finite(ww) and finite(wh) and ww > 0 and wh > 0) then ww, wh = w, h end
    local l, t, r, b = rectangle(view, ww, wh)
    if l <= NEAR and t <= NEAR and r >= ww - NEAR and b >= wh - NEAR then return nil end
    local kx, ky = w / ww, h / wh
    local x, y = round(math.max(0, l) * kx), round(math.max(0, t) * ky)
    local pw, ph = round(math.min(ww, r) * kx) - x, round(math.min(wh, b) * ky) - y
    return x, y, pw, ph, pw / ww, ph / wh
end

function Picture.look(w, h)
    local view = Safe.native("via.SceneManager", "get_MainView")
    if view == nil then
        if w ~= for_w or h ~= for_h then last = nil end
        for_w, for_h = w, h
        return last
    end
    for_w, for_h = w, h
    local ok, x, y, pw, ph, across, down = pcall(place, view, w, h)
    trouble = not ok and tostring(x) or nil
    if not ok or x == nil then
        last = nil
    elseif last == nil or last.x ~= x or last.y ~= y or last.w ~= pw or last.h ~= ph or last.across ~= across
            or last.down ~= down then
        last = { x = x, y = y, w = pw, h = ph, across = across, down = down }
    end
    return last
end

function Picture.trouble()
    return trouble
end

return Picture
