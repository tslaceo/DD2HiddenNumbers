-- What the mod's native look is made of: the paths of the game's own pictures and screens (every one is read from the
-- player's game files, none comes with the mod), which pattern of a sheet is what, the text styles and the numbers of
-- the bar. Data only: native/host.lua loads these, native/canvas.lua places them.
--
-- Colours are ImU32 (0xAABBGGRR). Sizes marked "at 1440" are screen pixels on a 1440 px high display and grow with
-- the display's height; a text style's sizes are at 1080. A number the game takes as a float is written as one (7.0):
-- a whole number would reach it as an integer's bits.
--
--   Skin.icon(name) -> seq, pat | nil   the sign of a damage type (Ledger.TYPES) or a status (Journal.STATUSES)
local Skin = {}

-- The empty screen the mod's elements hang on, and the name of every GameObject the mod makes (by it the next start
-- finds what a script reset left behind).
Skin.SCREEN = "Gui/ui01/Common/Dummy.gui"
Skin.OBJECT_NAME = "HiddenNumbers.gui"
Skin.OUTPUT = 5    -- the render output of the game's own menus
Skin.SEGMENT = 60  -- over every menu of the game

-- A text asked at `px` is drawn at FontSize px * FONT_K (the game's face is small for its size); its top is
-- px * TEXT_TOP above the asked one, so that the digits' middle stays where imgui had it. A glyph whose width is not
-- known yet counts for UNKNOWN_EM of the font size.
Skin.FONT_K = 1.2
Skin.TEXT_TOP = 0.822 * 1.2 - 0.485
Skin.UNKNOWN_EM = 0.5

-- The glyphs measured at the start: ranges of code points, and single ones. Any other is measured the first time a
-- text has it.
Skin.GLYPH_RANGES = { { 32, 126 }, { 0x400, 0x45F } }
Skin.GLYPHS = "õäöüšžÕÄÖÜŠŽ·×≈→◆‹›…–—?°²“”„«»"

-- Text styles (at 1080): nil for a style without a shadow or a glow.
Skin.STYLES = {
    hud = {
        shadow = { blur = 10, strength = 7.0, rotation = 45.0, distance = 1.0, color = 0xB3000000 },
        glow = { blur = 20, strength = 7.0, color = 0x4D000000 },
    },
    menu = {},
    number = { glow = { blur = 12, strength = 8.0, color = 0xFF000000 } },
}

-- Picture sheets (UVSequence): name -> path.
Skin.SHEETS = {
    job = "Gui/ui01/Common/job/UVS_job_01.uvs",
    line = "Gui/ui01/Common/line/Decoration/UVS_line_04.uvs",
    soft = "Gui/ui01/ui0135/ui013501/UVS_ui010101_01.uvs",
    select = "Gui/ui01/ui0131/ui013103/UVS_ui013103_01.uvs",
    hud = "Gui/ui02/Common/UVS_ui02_Common_01.uvs",
    status = "Gui/ui01/Common/statuseffect/UVS_statuseffect_01.uvs",
}

-- The nine patterns of a frame that stretches: top left, top, top right, left, middle, right, bottom left, bottom,
-- bottom right.
Skin.NINE = {
    soft = { 0, 3, 1, 4, 8, 6, 2, 5, 7 },
    select = { 0, 3, 6, 1, 4, 7, 2, 5, 8 },
}

Skin.BACK = { color = 0xA611110F, border = 90 }                    -- the soft dark backing; border at 1440
Skin.LEATHER = { edge = 50, border = 80, color = 0xE60A0806 }      -- its soft dark edge: how far out, at 1440
Skin.SELECT = { border = 24 }                                      -- at 1440
Skin.CORNERS = { size = 230, out = 6, top_left = 4, bottom_right = 5 } -- the vines: size and how far out, at 1440
Skin.RULE = { pattern = 12, h = 15 }                               -- the ornamental line; height at 1440
Skin.LINE = { color = 0xFF2C3A4A, h = 2 }                          -- the thin bronze line; height at 1440
Skin.HOLLOW = 0xE611110F                                           -- the inside of a diamond drawn as an outline

-- The crest of a vocation is pattern JobEnum - 1; UNKNOWN is the "?".
Skin.CREST = { first = 1, last = 10, unknown = 10 }

-- The signs (tintable) of the sheet "status": { sequence, pattern }.
local SIGNS = {
    -- damage types
    Fire = { 0, 22 }, Ice = { 0, 23 }, Thunder = { 0, 24 }, Light = { 1, 3 },
    -- statuses
    FireSpread = { 0, 0 }, OilSpread = { 0, 1 }, Frostbite = { 0, 2 }, Freeze = { 0, 3 }, Faint = { 0, 4 },
    Poison = { 0, 5 }, VirulentPoison = { 0, 5 }, Sleep = { 0, 6 }, Silence = { 0, 7 }, Stone = { 0, 8 },
    Wet = { 0, 10 },
}

function Skin.icon(name)
    local sign = name ~= nil and SIGNS[name] or nil
    if sign == nil then return nil end
    return sign[1], sign[2]
end

-- Elements whose look only the game's own screens have: the screen, the element's type and name (`parent`: how its
-- parent's name starts). The look is copied into an element of the mod's.
Skin.DONORS = {
    leather = { path = "Gui/ui03/ui0301/ui030102.gui", kind = "Texture", name = "tex_", parent = "PNL_Bg" },
    base = { path = "Gui/ui02/ui0205/ui020501.gui", kind = "Scale9Grid", name = "s9g_Base" },
    glow = { path = "Gui/ui02/ui0226/ui022601.gui", kind = "Scale9Grid", name = "s9g_Line" },
}

-- The bar: the boss's bar of the game, recoloured. In units u (h / HEIGHT, at least MIN_U px); the fill is FILL high.
Skin.GAUGE = {
    HEIGHT = 5.5, MIN_U = 0.8, FILL = 3, MIN_FILL = 4,
    base = { out = 2, h = 7, color = 0xCC2C2C2C },
    tick = { pattern = 30, x = -1, y = -1.5, w = 2, h = 6, color = 0xB3FFFFFF },
    glow = { out = 3, h = 24, bright = 0.9, alpha = 0xE6 },
    sparks = { pattern = 0, x = -310, y = -53.5, w = 1200, h = 200, reach = 880 }, -- a second one past `reach`
    core = { y = 1, h = 1, color = 0x59FFFFFF },
    tint = { alpha = 0x80 },
    light = { pattern = 28, w = 45, color = 0xB0FFFFFF },
}

return Skin
