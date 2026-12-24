-- Where in the game's window its picture lies. For nearly everybody the picture is all of the window. In borderless
-- mode the window is as large as the desktop, and at a resolution of another shape the game puts its picture in the
-- middle of it, with black at the sides or above and below.
-- Who works in what: the game stretches its GUI over the picture; imgui draws and has the mouse in the window's pixels;
-- draw.world_to_screen gives the share of the picture a point is at times the window's size, black or not (the game's
-- worldPos2ScreenPos is told nothing else). ui/gfx.lua turns the last two into places in the picture, and nobody else
-- needs to know of the window.
--
--   Picture.look(w, h, now) -> P | nil   asks the game; w x h: the window's size as imgui has it; now: the time in
--        seconds. nil: the picture is all of the window, or it cannot be told where it is. Else P = { x, y, w, h: the
--        picture in the window, whole pixels; across, down: what a projected point is to be multiplied by to be in the
--        picture's pixels }, the same table as long as it says the same. While the window keeps its size the answer
--        stays what it was without a main view (a load), and for KEEP s with a view that gives no rectangle or an
--        empty one. Never raises, and keeps nothing of the game's
--   Picture.trouble() -> why | nil, kept   what was wrong with the rectangle the last time there was a view: not
--        there, not four numbers, empty, not in the window or not in the middle of it. kept: the last one known is
--        still the answer, not the whole window
local Safe = require("DD2DamageMeter/game/safe")

local Picture = {}

local NEAR = 1             -- px: so far from the window's edge is at it
-- px: so much may what is left beside the picture differ from one side to the other, and from above to below: the game
-- puts it in the middle, and its size and each edge can be rounded by a pixel or two. A rectangle in other pixels than
-- the window's (those the game draws at, from the window's corner) is off by many times that.
local OFF_MIDDLE = 4
-- s: so long is a picture known before believed when the game gives no rectangle: long enough for some frames of a
-- load, too short for an old picture to stay after another resolution was chosen in the same window. A frame counts
-- for LONGEST_FRAME at most, so that one long one of a load is not all of it.
local KEEP, LONGEST_FRAME = 2, 0.1

local last, for_w, for_h   -- the last answer, and the window it was for
local trouble
local without, asked = 0, nil -- how long there has been no rectangle, and when that was looked at last

local function finite(v)
    return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
end

local function round(v)
    return math.floor(v + 0.5)
end

local function edges(rect) return rect.l, rect.t, rect.r, rect.b end
local function sides(size) return size.w, size.h end

local function told(why, l, t, r, b)
    return string.format("%s: %.1f %.1f %.1f %.1f", why, l, t, r, b)
end

-- The window's size as the view has it, in whose pixels the rectangle is: imgui's w x h, but for a frame in which only
-- one of the two knows of a change.
local function window(view, w, h)
    local ok, ww, wh = pcall(sides, Safe.call(view, "get_WindowSize"))
    if ok and finite(ww) and finite(wh) and ww > 0 and wh > 0 then return ww, wh end
    return w, h
end

-- The picture's edges as the game gives them; nil and why when it gives none.
local function rectangle(view)
    local rect = Safe.call(view, "get_PresentRect")
    if rect == nil then return nil, "it gives none" end
    local ok, l, t, r, b = pcall(edges, rect)
    if not (ok and finite(l) and finite(t) and finite(r) and finite(b)) then return nil, "not four numbers" end
    if r - l < 1 or b - t < 1 then return nil, told("empty", l, t, r, b) end
    return l, t, r, b
end

-- Why the picture cannot be there in a window of ww x wh; nil when it can.
local function misplaced(l, t, r, b, ww, wh)
    local why
    if l < -NEAR or t < -NEAR or r > ww + NEAR or b > wh + NEAR then
        why = "not in the window"
    elseif math.abs(l - (ww - r)) > OFF_MIDDLE or math.abs(t - (wh - b)) > OFF_MIDDLE then
        why = "not in the middle"
    end
    return why and string.format("%s in %.0f x %.0f", told(why, l, t, r, b), ww, wh)
end

-- Whether the picture known before is still believed, with no rectangle again.
local function believed(now)
    without = without + math.max(0, math.min(LONGEST_FRAME, now - (asked or now)))
    asked = now
    return without <= KEEP
end

function Picture.look(w, h, now)
    if w ~= for_w or h ~= for_h then last, for_w, for_h = nil, w, h end
    local view = Safe.native("via.SceneManager", "get_MainView")
    if view == nil then return last end
    local l, t, r, b = rectangle(view)
    if l == nil then
        trouble = t
        if last ~= nil and not believed(now) then last = nil end
        return last
    end
    without, asked = 0, nil
    local ww, wh = window(view, w, h)
    trouble = misplaced(l, t, r, b, ww, wh)
    if trouble ~= nil or l <= NEAR and t <= NEAR and r >= ww - NEAR and b >= wh - NEAR then
        last = nil
        return nil
    end
    local kx, ky = w / ww, h / wh
    local x, y = round(math.max(0, l) * kx), round(math.max(0, t) * ky)
    local pw, ph = round(math.min(ww, r) * kx) - x, round(math.min(wh, b) * ky) - y
    local across, down = pw / ww, ph / wh
    if last == nil or last.x ~= x or last.y ~= y or last.w ~= pw or last.h ~= ph or last.across ~= across
            or last.down ~= down then
        last = { x = x, y = y, w = pw, h = ph, across = across, down = down }
    end
    return last
end

function Picture.trouble()
    return trouble, trouble ~= nil and last ~= nil
end

return Picture
