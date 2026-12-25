-- What is drawn over the paused world with the meter while the player moves it (main/move_meter.lua): one line that
-- says what the keys do, as the hints of the mod's screen and as large, on a soft dark backing; and where the game does
-- not show its HUD under the pause, dim frames where its map, the player's bars, its hints of what the buttons do and
-- its lines of what he picked up are, for the meter to be put clear of them. No game logic; the words come from i18n.
--
--   MoveHints.draw(state) -> err    never raises: nil, or the message of an error caught
--     state = { sign = function(vk) -> tag | nil, name (what the signs of the keys are now), meter = nil or { x0, y0,
--               x1, y1 }, where the meter is, in pixels of the picture, frames = 0..1, how much of the frames is to
--               be seen (nil: none) }
-- The line stands over the bars, in the middle; while the meter is there, in the first free one of its other places. The
-- game's HUD is in the middle 16:9 of the picture and so are the frames.
local i18n = require("DD2DamageMeter/i18n")
local Gfx = require("DD2DamageMeter/ui/gfx")
local SceneText = require("DD2DamageMeter/ui/scene_text")
local Screen = require("DD2DamageMeter/ui/screen")

local imgui = Gfx.imgui

local MoveHints = {}

local W, H = 1920, 1080                      -- the units all below is in, those of the game's HUD
local HIGH, SIDE = 38, 26                    -- the line's backing, and the room left and right of its words
local DARK = 0.8
local APART = 12                             -- from the meter, at least
local EDGE = 36                              -- from the picture's sides
local LOW, HIGHER = 916, 150                 -- where its middle goes: over the bars and their numbers; under the place
                                             -- of a boss's bar
local TOP, BOTTOM = 34, 1046                 -- and, beside a meter as high as the picture, at its very edges
-- The map, the player's two bars at their longest, what the buttons do, and what he picked up, as the game has them. The
-- buttons have names of skills on both sides: at the right there is room for the longest one, a Russian one; at the
-- left the frame begins beside the bars' one, which the longest names go past. What he picked up is three lines, each
-- with its picture at the right end.
local FRAMES = { { 100, 695, 375, 930 }, { 570, 1000, 1350, 1036 }, { 1355, 845, 1851, 1015 },
    { 1455, 525, 1810, 670 } }
local FRAME, INSIDE, THICK = 0x66F3FBFF, 0x40000000, 1.5

local function hints()
    return { { i18n.t("hint_move"), "left", "right", "up", "down" }, { i18n.t("hint_done"), "enter" },
        { i18n.t("hint_cancel"), "back" } }
end

local function clear_of(meter, x0, y0, x1, y1, far)
    return meter == nil or x1 + far <= meter[1] or x0 - far >= meter[3] or y1 + far <= meter[2] or y0 - far >= meter[4]
end

-- The first of the places that the meter leaves free, else the first one -> the line's right end and its middle.
local function place(meter, w, k, pw, ph)
    local side, half = SIDE * k, HIGH * k / 2
    local top = (ph - H * k) / 2
    local middle, first = (pw + w) / 2, nil
    for _, p in ipairs({ { middle, LOW }, { middle, HIGHER }, { pw - (EDGE + SIDE) * k, HIGHER },
        { (EDGE + SIDE) * k + w, HIGHER }, { middle, TOP }, { middle, BOTTOM } }) do
        local right, y = p[1], top + p[2] * k
        first = first or { right, y }
        if clear_of(meter, right - w - side, y - half, right + side, y + half, APART * k) then return right, y end
    end
    return first[1], first[2]
end

local function draw_frames(share)
    local w, h = Gfx.display()
    if w == nil or share <= 0 then return end
    local k = math.min(w / W, h / H)
    local x, y, list = (w - W * k) / 2, (h - H * k) / 2, imgui.get_background_draw_list()
    for _, f in ipairs(FRAMES) do
        local from, to = { x + f[1] * k, y + f[2] * k }, { x + f[3] * k, y + f[4] * k }
        list:add_rect_filled(from, to, SceneText.faded(INSIDE, share))
        list:add_rect(from, to, SceneText.faded(FRAME, share), 0, 0, math.max(1, THICK * k))
    end
end

local function draw(state)
    draw_frames(state.frames or 0)
    Screen.hint_line(hints(), state.sign, function(w, k, pw, ph)
        local right, middle = place(state.meter, w, k, pw, ph)
        local side, half = SIDE * k, HIGH * k / 2
        imgui.get_background_draw_list():back(right - w - side, middle - half, right + side, middle + half, DARK)
        return right, middle
    end)
end

function MoveHints.draw(state)
    local ok, err = pcall(draw, state)
    return (not ok) and tostring(err) or nil
end

return MoveHints
