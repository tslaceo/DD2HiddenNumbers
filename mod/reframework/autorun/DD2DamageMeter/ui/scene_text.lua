-- Text straight over the scene, in the white and the soft shade of the pawns' speech, on leather without a shade. Drawn
-- by all that stands by the game's own bars, heads and screens; no game access, no texts of its own.
--
--   SceneText.OPACITY   how opaque a text over the scene is at most (0..1), the same for all of them but the numbers at
--     the hits: as the game's control hints, which also stand on the screen all the time. Read at each draw. What is on
--     the game's menus and on the mod's own screen does not go by it
--   SceneText.HIT_OPACITY   the same of the numbers at the hits (ui/damage_numbers.lua)
--   SceneText.seen(color, opacity) -> ImU32   the colour as it is over the scene: no more opaque than `opacity` (default
--     OPACITY), itself when it is fainter. For a text that is not drawn by the two below, and for what is to look like
--     the text beside it
--   SceneText.draw(dl, x, y, text, color, px, alpha, style, rest, narrow)   the text in `color`, its top left at (x, y),
--     on the draw list dl, px high; alpha (0..1, default 1) fades it; style: "scene" unless given, its colour then as
--     SceneText.seen has it, or "menu"; rest: the size one whose size is animated comes to rest at; narrow: how much of
--     their width its letters have (default 1)
--   SceneText.number(dl, x, y, text, px, alpha, tie)   a number by one of the game's bars, in SceneText.HUD.text as
--     SceneText.seen has it: its digits stay where they are when others change; tie: what Gfx.follow is to know it by,
--     for one that goes with its bar
--   SceneText.number_size(text, px) -> w, h   its size
--   SceneText.size(text, px, style, rest, narrow) -> w, h   the size of `text` drawn so
--   SceneText.fitted(px, long, room) -> px, narrow   how texts that are `long` wide at px in all are drawn to have room
--     in `room`: as the game does it, as high as the ones beside them, their letters narrower; but not below NARROWEST
--     of their width: longer ones are smaller as well
--   SceneText.hud_px(px) -> px   the font size to ask for a text that is to come out px high: the lists draw one FONT_K
--     × the size asked
--   SceneText.faded(color, alpha) -> ImU32   color with its own alpha × alpha (0..1)
--   SceneText.HUD = { text, dim, faint, label, heading }   ImU32, the game's own texts over the scene: the white of
--     its pawns' speech, then two steps dimmer; the beige of its labels, and that beige faint, for a table's headings:
--     the colours by themselves, before SceneText.seen
--   SceneText.MIDDLE   where the middle of the digits is in a text, × the size asked, from the y asked
--   SceneText.FOOT     where the lower line of the letters is, likewise
--   SceneText.on_line(px, small) -> how much lower a text of the size `small` is asked for than one of px, to stand on
--     the same lower line, as the game has texts of two sizes beside each other
--   SceneText.diamond(dl, cx, cy, r, color)   a filled diamond centred at (cx, cy), r from its centre to each corner
--   SceneText.diamond_r(px) -> px   that r for the small one beside a damage number of the font size px, where the game
--     cannot draw the number's mark (ui/damage_numbers.lua)
local Gfx = require("DD2DamageMeter/ui/gfx")

local SceneText = {}

SceneText.HUD = { text = 0xFFF3FBFF, dim = 0xB3F0FBFF, faint = 0x99F0FBFF, label = 0xFFB6D6EC, heading = 0x99B6D6EC }
SceneText.OPACITY = 0.6    -- the control hints' colour is 0x99F3FBFF
SceneText.HIT_OPACITY = 0.8 -- they are there for a moment, over the busiest part of the picture
SceneText.MIDDLE, SceneText.FOOT = 0.485, 0.9
local STYLE = "scene"      -- of a text unless it is given
local DIAMOND_R = 0.336    -- × the font size
local NARROWEST = 0.8
local FONT_K = 1.2         -- the lists' (native/skin.lua): a text asked at px has the game's font at px × this

function SceneText.faded(color, alpha)
    if alpha == nil or alpha >= 1 then return color end
    local a = math.floor(((color >> 24) & 0xFF) * math.max(0, alpha) + 0.5)
    return (color & 0x00FFFFFF) | (a << 24)
end

function SceneText.seen(color, opacity)
    local most = math.max(0, math.floor(255 * (opacity or SceneText.OPACITY) + 0.5))
    if (color >> 24) <= most then return color end
    return (color & 0x00FFFFFF) | (most << 24)
end

function SceneText.hud_px(px)
    return px / FONT_K
end

function SceneText.on_line(px, small)
    return (px - small) * SceneText.FOOT
end

function SceneText.size(text, px, style, rest, narrow)
    return Gfx.text_width(text, px, style or STYLE, rest, narrow), px
end

function SceneText.fitted(px, long, room)
    if long <= room then return px, 1 end
    local narrow = room / long
    if narrow >= NARROWEST then return px, narrow end
    return px * narrow / NARROWEST, NARROWEST
end

function SceneText.diamond_r(px)
    return DIAMOND_R * px
end

-- The corners handed to the draw list: filled anew for each call (the binding copies them).
local TOP, RIGHT, BOTTOM, LEFT = { 0, 0 }, { 0, 0 }, { 0, 0 }, { 0, 0 }

function SceneText.diamond(dl, cx, cy, r, color)
    TOP[1], TOP[2], RIGHT[1], RIGHT[2] = cx, cy - r, cx + r, cy
    BOTTOM[1], BOTTOM[2], LEFT[1], LEFT[2] = cx, cy + r, cx - r, cy
    dl:add_quad_filled(TOP, RIGHT, BOTTOM, LEFT, color)
end

function SceneText.draw(dl, x, y, text, color, px, alpha, style, rest, narrow)
    style = style or STYLE
    if style == STYLE then color = SceneText.seen(color) end
    dl:text(x, y, color, text, px, style, alpha, rest, narrow)
end

function SceneText.number(dl, x, y, text, px, alpha, tie)
    dl:number(x, y, SceneText.seen(SceneText.HUD.text), text, px, STYLE, alpha, tie)
end

function SceneText.number_size(text, px)
    return Gfx.number_width(text, px, STYLE), px
end

return SceneText
