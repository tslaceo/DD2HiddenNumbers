-- Text straight over the scene in one fixed look, the one of the pawns' names over their heads: the text over black
-- copies of it one step around it (the outline), over a translucent black copy a little down and to the right (the
-- shadow). The steps are those of 15 px text (shadow 2 px, outline 1 px) × (font size / 15), at least 1 px. Drawn
-- by the enemy HP numbers (ui/enemy_bars.lua) and the damage numbers (ui/damage_numbers.lua); no game access, no
-- texts of its own. When the game draws the mod (ui/gfx.lua) the text is drawn once, in the white and the soft shade
-- of the pawns' speech, on leather without a shade.
--
--   SceneText.draw(dl, x, y, text, color, px, alpha, style, rest)   the shadow, the outline copies and the text in
--     `color`, its top left at (x, y), on the draw list dl; px is the font size the caller pushed; alpha (0..1, default
--     1) fades the three alike. On a native list the one text, in `style` ("scene" unless given, or "menu"); rest: the
--     size one whose size is animated comes to rest at
--   SceneText.number(dl, x, y, text, color, px, alpha)   a number by one of the game's bars: as draw; on a native list
--     in SceneText.HUD.text, SceneText.NUMBERS_OPACITY opaque, and its digits stay where they are when others change
--   SceneText.number_size(text, px) -> w, h   its size
--   SceneText.size(text, px, style, rest) -> w, h   the size of `text` drawn so (px pushed by the caller); imgui's are
--     measured once per text and size (at most MAX_SIZES remembered, then measured afresh, as when Gfx.epoch() has
--     grown)
--   SceneText.reach(px) -> outline, shadow   how far the copies reach past the text at the font size px, in px: the
--     outline on every side, the shadow right and down (never less than the outline); 0 and 0 when the game draws
--   SceneText.hud_px(px) -> px   the font size to push for a text of px over the scene: px itself, and when the game
--     draws, the size its font comes out px high at (the native lists draw a text FONT_K × the size asked)
--   SceneText.faded(color, alpha) -> ImU32   color with its own alpha × alpha (0..1)
--   SceneText.COLORS = { shadow, outline }   ImU32
--   SceneText.HUD = { text, dim, faint, label, heading }   ImU32, the game's own texts over the scene: the white of
--     its pawns' speech, then two steps dimmer; the beige of its labels, and that beige faint, for a table's headings
--   SceneText.NUMBERS_OPACITY   how opaque the numbers by the bars are when the game draws: 1; its hints have 0.6
--   SceneText.MIDDLE   where the middle of the digits is in a native text, × the size asked, from the y asked
--   SceneText.diamond_r(px) -> px   half the height of the small diamond that stands for a weak part beside a text of
--     the font size px (Kit.diamond draws it): larger when the game draws, as its digits are
--   SceneText.reset()   forgets the sizes measured
local Gfx = require("DD2DamageMeter/ui/gfx")
local imgui = Gfx.imgui

local SceneText = {}

local BASE_PX = 15
local SHADOW_OFFSET, OUTLINE_OFFSET = 2, 1
local SHADOW_ALPHA = 171   -- 67 % of 255
local MAX_SIZES = 256

SceneText.COLORS = { shadow = SHADOW_ALPHA << 24, outline = 0xFF000000 }
local C = SceneText.COLORS
SceneText.HUD = { text = 0xFFF3FBFF, dim = 0xB3F0FBFF, faint = 0x99F0FBFF, label = 0xFFB6D6EC, heading = 0x99B6D6EC }
SceneText.NUMBERS_OPACITY = 1
SceneText.MIDDLE = 0.485
local STYLE = "scene"      -- of a native text unless it is given
local DIAMOND_R, NATIVE_DIAMOND_R = 0.28, 0.336 -- × the font size
local FONT_K = 1.2         -- the native lists' (ui/gfx.lua): a text asked at px has the game's font at px × this

-- The outline's eight directions.
local RING = { { -1, -1 }, { 0, -1 }, { 1, -1 }, { -1, 0 }, { 1, 0 }, { -1, 1 }, { 0, 1 }, { 1, 1 } }

local sizes, n_sizes -- px -> text -> { w, h }
local epoch          -- Gfx.epoch() as of these sizes

function SceneText.reset()
    sizes, n_sizes, epoch = {}, 0, Gfx.epoch()
end
SceneText.reset()

local function round(v)
    return math.floor(v + 0.5)
end

function SceneText.faded(color, alpha)
    if alpha == nil or alpha >= 1 then return color end
    local a = round(((color >> 24) & 0xFF) * math.max(0, alpha))
    return (color & 0x00FFFFFF) | (a << 24)
end

function SceneText.hud_px(px)
    return Gfx.native() and px / FONT_K or px
end

function SceneText.reach(px)
    if Gfx.native() then return 0, 0 end
    local f = px / BASE_PX
    return math.max(1, round(OUTLINE_OFFSET * f)), math.max(1, round(SHADOW_OFFSET * f))
end

function SceneText.size(text, px, style, rest)
    if Gfx.native() then return Gfx.text_width(text, px, style or STYLE, rest), px end
    if n_sizes >= MAX_SIZES or epoch ~= Gfx.epoch() then SceneText.reset() end
    local at = sizes[px]
    if at == nil then
        at = {}
        sizes[px] = at
    end
    local s = at[text]
    if s == nil then
        local d = imgui.calc_text_size(text)
        s = { d.x, d.y }
        at[text] = s
        n_sizes = n_sizes + 1
    end
    return s[1], s[2]
end

function SceneText.diamond_r(px)
    return (Gfx.native() and NATIVE_DIAMOND_R or DIAMOND_R) * px
end

local P = { 0, 0 } -- positions handed to the draw list: filled anew for each call (the binding copies them)

function SceneText.draw(dl, x, y, text, color, px, alpha, style, rest)
    if Gfx.native() then
        dl:text(x, y, color, text, px, style or STYLE, alpha, rest)
        return
    end
    local o, s = SceneText.reach(px)
    P[1], P[2] = x + s, y + s
    dl:add_text(P, SceneText.faded(C.shadow, alpha), text)
    local outline = SceneText.faded(C.outline, alpha)
    for _, d in ipairs(RING) do
        P[1], P[2] = x + d[1] * o, y + d[2] * o
        dl:add_text(P, outline, text)
    end
    P[1], P[2] = x, y
    dl:add_text(P, SceneText.faded(color, alpha), text)
end

function SceneText.number(dl, x, y, text, color, px, alpha)
    if not Gfx.native() then return SceneText.draw(dl, x, y, text, color, px, alpha) end
    dl:number(x, y, SceneText.HUD.text, text, px, STYLE, (alpha or 1) * SceneText.NUMBERS_OPACITY)
end

function SceneText.number_size(text, px)
    if not Gfx.native() then return SceneText.size(text, px) end
    return Gfx.number_width(text, px, STYLE), px
end

return SceneText
