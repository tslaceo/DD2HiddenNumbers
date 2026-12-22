-- What the mod's native look is made of: the paths of the game's own pictures and screens (every one is read from the
-- player's game files, none comes with the mod), which pattern of a sheet is what, the text styles and the numbers of
-- the bar. Data only: native/host.lua loads these, native/canvas.lua places them.
--
-- Colours are ImU32 (0xAABBGGRR). Sizes marked "at 1080" are screen pixels on a 1080 px high display and grow with the
-- display's height. A number the game takes as a float is written as one (7.0): a whole
-- number would reach it as an integer's bits.
--
--   Skin.icon(name) -> seq, pat, tint | nil   the sign of a damage type (Ledger.TYPES) or a status
--                                       (Journal.STATUSES); tint: nil, or the colour of the element in its corner
--   Skin.raster(px, h) -> integer       the size the glyphs of a text of the font size `px` are made at on a display
--                                       `h` px high
--   Skin.shade(style, px, h) -> k       how many times as large as in Skin.STYLES the shadow and the glow of such a
--                                       text are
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

-- The game makes a text's glyphs at one size and scales them to the font size; its own texts have twice the size they
-- have at 1080, and at another one (it is 64 unless told) the letters' edges are harder. It keeps the glyphs of every
-- such size, so there are few: one every RASTER_STEP.
local RASTER_STEP, RASTER_MIN = 4, 8

function Skin.raster(px, h)
    return math.max(RASTER_MIN, math.floor(px * 2 * 1080 / h / RASTER_STEP + 0.5) * RASTER_STEP)
end

-- The glyphs measured at the start: ranges of code points, and single ones. Any other is measured the first time a
-- text has it.
Skin.GLYPH_RANGES = { { 32, 126 }, { 0x400, 0x45F } }
Skin.GLYPHS = "õäöüšžÕÄÖÜŠŽ·×≈→◆‹›…–—?°²“”„«»"

-- Text styles: nil for a style without a shadow or a glow. "hud" is the one of the game's own control hints, to the
-- number, "plate" the one of its XP popup; "number" is for the damage numbers with nothing behind them. `size`: the
-- font size the blurs and the distance belong to: a text of another size has them larger or smaller as it is itself, or
-- the shade of a small line would grey the line above it. Without a `size` they are for a text of any, at 1080.
Skin.STYLES = {
    hud = {
        size = 18,
        shadow = { blur = 20, strength = 8.0, rotation = 45.0, distance = 2.0, color = 0x8C000000 },
        glow = { blur = 2, strength = 1.0, color = 0x29E4FF31 },
    },
    menu = {},
    number = { glow = { blur = 12, strength = 8.0, color = 0xFF000000 } },
    plate = { size = 26, shadow = { blur = 15, strength = 5.0, rotation = 45.0, distance = 0.0, color = 0xDC000000 } },
}

function Skin.shade(style, px, h)
    local size = Skin.STYLES[style].size
    return size and px / size or h / 1080
end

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

Skin.BACK = { color = 0xA611110F, border = 67.5 }                  -- the soft dark backing; border at 1080
Skin.LEATHER = { edge = 37.5, border = 60, color = 0xE60A0806 }    -- its soft dark edge: how far out, at 1080
Skin.SELECT = { border = 18 }                                      -- at 1080
Skin.CORNERS = { size = 172.5, out = 4.5, top_left = 4, bottom_right = 5 } -- the vines: size, how far out, at 1080
Skin.RULE = { pattern = 12, h = 11.25 }                            -- the ornamental line; height at 1080
Skin.LINE = { color = 0xFF2C3A4A, h = 1.5 }                        -- the thin bronze line; height at 1080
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

-- The four elements' signs are a sword with the element in the top left corner (CORNER: how much of the picture's width
-- and height that is, the same in all four), which has this colour whatever the sword's is. Fire is orange: a red one
-- cannot be told from a red sword.
Skin.CORNER = { w = 0.45, h = 0.5 }
local TINTS = { Fire = 0xFF288CFF, Ice = 0xFFFFC878, Thunder = 0xFF46DCFF, Light = 0xFFB4F0FF }

function Skin.icon(name)
    local sign = name ~= nil and SIGNS[name] or nil
    if sign == nil then return nil end
    return sign[1], sign[2], TINTS[name]
end

-- Elements whose look only the game's own screens have: the screen, the element's type and name (`parent`: how its
-- parent's name starts). The look is copied into an element of the mod's.
Skin.DONORS = {
    leather = { path = "Gui/ui03/ui0301/ui030102.gui", kind = "Texture", name = "tex_", parent = "PNL_Bg" },
    base = { path = "Gui/ui02/ui0205/ui020501.gui", kind = "Scale9Grid", name = "s9g_Base" },
    glow = { path = "Gui/ui02/ui0226/ui022601.gui", kind = "Scale9Grid", name = "s9g_Line" },
}

-- The bar: the one by a pawn's name in the game, in any colour. In units u, the game's pixels at 1080 (h / HEIGHT,
-- at least MIN_U px): asked for HEIGHT px × the display's height / 1080 it is as thick as the game's. `glow`: the
-- colour, a line as high as the bar whose edges fade out past it; `light` ends the fill. bright: how bright the
-- caller's colour is made in them (the pawn's own bar comes out as in the game); past 1 it gets paler.
Skin.GAUGE = {
    HEIGHT = 6.1875, MIN_U = 0.8, MIN_FILL = 4,
    base = { h = 8, color = 0xE61B1B1B },
    glow = { h = 24, bright = 0.9, alpha = 0x4D },
    line = { h = 2, color = 0x40FFFFFF },
    light = { pattern = 28, w = 18, h = 4, bright = 1.4, alpha = 0x4D },
    mark = { pattern = 30, w = 2, color = 0xCCFFFFFF },                      -- one at each end, as high as the base
}

return Skin
