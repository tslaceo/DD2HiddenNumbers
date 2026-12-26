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
--   Skin.raster(style, px, h) -> integer    the size the glyphs of a text of the font size `px` are made at on a
--                                       display `h` px high
--   Skin.shade(style, px) -> k          how many times as large as in Skin.STYLES the shadow of such a text is
--   Skin.mark_edge(h) -> px             how wide the dark edge of a mark h px high is
--   Skin.badge(number) -> boolean       whether the sheet of the pawns' badges has a picture of this one
local Skin = {}

-- The empty screen the mod's elements hang on, and the name of every GameObject the mod makes (by it the next start
-- finds what a script reset left behind).
Skin.SCREEN = "Gui/ui01/Common/Dummy.gui"
Skin.OBJECT_NAME = "HiddenNumbers.gui"
Skin.OUTPUT = 5    -- the render output of the game's own menus
-- Over the game's HUD, its menus and its talk, once its view is in the GUI's buffer as theirs are (host.lua); under its
-- questions and messages, its mouse pointer and those of its fades that lie over the talk too. No screen of the game's
-- is in this one, where the order of two would not be certain.
Skin.SEGMENT = 53

-- A text asked at `px` is drawn at FontSize px * FONT_K (the game's face is small for its size); its top is
-- px * TEXT_TOP above the asked one, so that the digits' middle stays where imgui had it. A glyph whose width is not
-- known yet counts for UNKNOWN_EM of the font size.
Skin.FONT_K = 1.2
Skin.TEXT_TOP = 0.822 * 1.2 - 0.485
Skin.UNKNOWN_EM = 0.5

-- The glyphs measured at the start: ranges of code points, and single ones. Any other is measured the first time a
-- text has it.
Skin.GLYPH_RANGES = { { 32, 126 }, { 0x400, 0x45F } }
Skin.GLYPHS = "õäöüšžÕÄÖÜŠŽ·×≈≤≥→◆‹›…–—?°²“”„«»"

-- Text styles. "scene" is every text straight over the scene, with the shade of the game's pawns' speech, to the
-- number: a soft one and no rim; "menu" is a text on the menus' leather, without a shade. `size`: the font size the
-- shadow's blur and distance belong to: a text of another size has them larger or smaller as it is itself, or the shade
-- of a small line would grey the line above it. `raster`: the game makes a text's glyphs at one size and scales them to
-- the font size; it is so many times the size the text has at 1080, twice, as for the game's menus and its control
-- hints. The speech has it once, but it is a large text: small numbers made at once their size are enlarged on every
-- display higher than 1080 and blurred by it. At another one (it is 64 unless told) the letters' edges are harder.
-- `step`: the game keeps the glyphs of every size they were made at, so there are few such sizes, one every `step`.
-- `most`: the largest of them; the game's menus go no higher, its title of 42 is made at 64 too and is softer for it.
Skin.STYLES = {
    scene = {
        raster = 2, step = 4, size = 28,
        shadow = { blur = 8, strength = 5.0, rotation = 45.0, distance = 0.0, color = 0xA8000000 },
    },
    menu = { raster = 2, step = 4, most = 64 },
}
local RASTER_MIN = 8

function Skin.raster(style, px, h)
    local s = Skin.STYLES[style]
    local made = math.max(RASTER_MIN, math.floor(px * s.raster * 1080 / h / s.step + 0.5) * s.step)
    return math.min(made, s.most or made)
end

function Skin.shade(style, px)
    return px / (Skin.STYLES[style].size or px)
end

-- Picture sheets (UVSequence, .uvs), and a picture alone in its file (.tex): name -> path. PAGE_SHEETS: the ones only
-- the mod's full screen has pictures of, loaded when that is first asked for.
Skin.SHEETS = {
    job = "Gui/ui01/Common/job/UVS_job_01.uvs",
    line = "Gui/ui01/Common/line/Decoration/UVS_line_04.uvs",
    soft = "Gui/ui01/ui0135/ui013501/UVS_ui010101_01.uvs",
    select = "Gui/ui01/ui0131/ui013103/UVS_ui013103_01.uvs",
    hud = "Gui/ui02/Common/UVS_ui02_Common_01.uvs",
    status = "Gui/ui01/Common/statuseffect/UVS_statuseffect_01.uvs",
    badge = "Gui/ui01/Common/pawnbadge/UVS_paenbadge.uvs",
    item = "Gui/ui01/Common/item/c00/UVS_ui01c00.uvs",
    disc = "Gui/ui01/Common/statuseffect/UVS_statuseffect_03.uvs", -- what the signs over the player's health lie on
    ring = "Gui/ui01/ui0104/UVS_ui010401_02.uvs", -- a ragged ring, orange, of the game's loading screen
    -- of the System screen: the ornament of its header, the slider, the arrows beside a value, the dark band under its
    -- hints; and the strip behind the Status screen's headings, of the same file as the ornamental line
    header = "Gui/ui01/ui0137/ui013701/TEX_ui010801.uvs",
    slider = "Gui/ui06/ui0608/ui060804_00.uvs",
    arrows = "Gui/ui01/ui0131/ui013104/UVS_ui013104_02.uvs",
    foot = "Gui/ui01/ui0135/ui013502/UVS_ui011601.uvs",
    frieze = "Gui/ui01/Common/line/Decoration/UVS_line_04.uvs",
    -- a scene of a fight that the System screen shows beside its own options: a cyclops' leg and a warrior before it
    still = "Gui/ui99/ui060804_Option/TEX_ui060804_OptionThumb_023_00_IM.tex",
}
Skin.PAGE_SHEETS = { header = true, slider = true, arrows = true, foot = true, frieze = true, still = true }

-- The single pictures of list:picture: name -> { sheet, pattern, plain = how much of its width a plain strip has that
-- stands in for it }. The arrow looks to the left.
Skin.PICTURES = {
    knob = { sheet = "slider", pattern = 0, plain = 0.4 }, tick = { sheet = "slider", pattern = 1, plain = 0.5 },
    arrow = { sheet = "arrows", pattern = 1 },
}

-- The nine patterns of a frame that stretches: top left, top, top right, left, middle, right, bottom left, bottom,
-- bottom right.
Skin.NINE = {
    soft = { 0, 3, 1, 4, 8, 6, 2, 5, 7 },
    select = { 0, 3, 6, 1, 4, 7, 2, 5, 8 },
}

Skin.BACK = { color = 0xA611110F, border = 67.5 }                  -- the soft dark backing; border at 1080
-- The meter's backdrop: so many of these, one over the other, in this colour × the setting. The game mixes colours in
-- linear light, where two layers look about as dark as the alpha of one of them says: at 100 % a ground of middle
-- brightness is nine tenths of the way to the colour, at any other mark its share of that, and the edge fades evenly. A
-- single one as dark would have a hard rim.
Skin.BACKDROP = { color = 0xD411110F, layers = 2 }
Skin.LEATHER = { edge = 37.5, border = 60, color = 0xE60A0806 }    -- its soft dark edge: how far out, at 1080
Skin.SELECT = { border = 18 }                                      -- at 1080
Skin.STRIP = { color = 0xFF6A726E, alpha = 0.5 }  -- the same as the game has it under a chosen row: dim grey
Skin.RULE = { pattern = 12, h = 11.25 }                            -- the ornamental line; height at 1080
-- An item's picture whose time runs out (Canvas's `dial`). Under it the soft dark disc that the game has under its own
-- signs, as large as the picture's square (what is drawn of the picture fills 0.55 to 0.64 of it). The pictures are
-- dark at this size: a copy of each adds so much of its light to it, and less to the grey one.
Skin.DIAL = { disc = { pattern = 0, color = 0x99121212 }, light = 0.7, grey_light = 0.275 }
-- The ring about a sign whose time runs out (Canvas's `ring`). seen: how much of its picture's width it fills; white:
-- without the picture's own colour, which is orange; left, gone: how strong it is where time is left and where it is
-- gone. A picture without its colour is darker: a copy adds the share `light` of its light to what is left. dark: what
-- is laid over the sign where the time is gone, by the ring's size: it ends under the ring.
Skin.RING = {
    pattern = 0, seen = 95 / 128, white = true, left = 0.7, gone = 0.12, light = 0.35,
    dark = { size = 21 / 22, color = 0xE0121212 },
}
Skin.LINE = { color = 0xFF2C3A4A, h = 1.5 }                        -- the thin bronze line; height at 1080
Skin.HOLLOW = 0xE611110F                                           -- the inside of a diamond drawn as an outline

-- The game's own sign of a key: a text whose tag the game reads. x, y: where the middle of the sign is from the
-- text's corner, w: how wide it is, in font sizes (measured in the game).
Skin.KEY = { color = 0xFFBEC4C7, message = "<ICON KEY_%s>", x = 0.845, y = 0.78, w = 1.3 }

-- The game's signs of a gamepad's buttons, by their whole tags: the four at the right, the two pairs above the sticks,
-- the D-pad one way and both ways. PAD_PAIR[a][b]: the one sign for a D-pad's two ways side by side.
Skin.PAD = {}
for tag in ("R_U R_D R_L R_R LT_T RT_T LT_B RT_B POV_U POV_D POV_L POV_R POV_UD POV_LR"):gmatch("%S+") do
    Skin.PAD[tag] = true
end
Skin.PAD["BTN_BackCancel"] = true   -- not one button: the game's sign of whatever goes back, on a pad or without one
Skin.PAD_PAIR = {
    POV_U = { POV_D = "POV_UD" }, POV_D = { POV_U = "POV_UD" },
    POV_L = { POV_R = "POV_LR" }, POV_R = { POV_L = "POV_LR" },
}

-- The crest of a vocation is pattern JobEnum - 1; UNKNOWN is the "?".
Skin.CREST = { first = 1, last = 10, unknown = 10 }

-- The badges a pawn wears for having fought an enemy: pattern = the badge's number. The sheet has a place for every one
-- of the 50 numbers, and a picture in these alone.
local PICTURED = {}
for _, range in ipairs({ { 20, 34 }, { 40, 40 }, { 42, 46 }, { 48, 50 } }) do
    for n = range[1], range[2] do PICTURED[n] = true end
end

function Skin.badge(number)
    return PICTURED[number or 0] == true
end

-- The signs (tintable) of the sheet "status": { sequence, pattern }.
local SIGNS = {
    -- damage types
    Fire = { 0, 22 }, Ice = { 0, 23 }, Thunder = { 0, 24 }, Light = { 1, 3 },
    -- statuses
    FireSpread = { 0, 0 }, OilSpread = { 0, 1 }, Frostbite = { 0, 2 }, Freeze = { 0, 3 }, Faint = { 0, 4 },
    Poison = { 0, 5 }, VirulentPoison = { 0, 5 }, Sleep = { 0, 6 }, Silence = { 0, 7 }, Stone = { 0, 8 },
    Wet = { 0, 10 },
    -- a weapon with fire on it, as the game has it over the player's bar: all white
    EnchantFire = { 0, 22 },
}

-- The four elements' signs are a sword with the element in the top left corner (CORNER: how much of the picture's width
-- and height that is, the same in all four), which has this colour whatever the sword's is. Fire is orange: a red one
-- cannot be told from a red sword.
Skin.CORNER = { w = 0.45, h = 0.5 }
local TINTS = { Fire = 0xFF288CFF, Ice = 0xFFFFC878, Thunder = 0xFF46DCFF, Light = 0xFFB4F0FF }

-- The marks before the damage numbers (Canvas's `mark`), signs of the same sheet. A picture is CELL points wide and
-- high; x, y, w, h: what of it is seen, the rest is its empty edge. There is no single sword but those with an element,
-- so one of these is shown without its corner: hole: how far that goes from the picture's left top, to a point where
-- neither the element nor the sword is. Of the four it is the star of Light that is clear of the sword.
Skin.CELL = 96
Skin.MARKS = {
    sword = { seq = 1, pat = 3, x = 16, y = 18, w = 67, h = 66, hole = { 44.5, 48 } },
    swords = { seq = 0, pat = 12, x = 6, y = 12, w = 83, h = 72 },
}
local MARK_EDGE = 1 / 30

-- How far the dark copy under a mark h px high goes past it, to the left and up: whole pixels, at least one. The hole
-- of the sword takes a notch out of a wider edge.
function Skin.mark_edge(h) return math.max(1, math.floor(h * MARK_EDGE + 0.5)) end

function Skin.icon(name)
    local sign = name ~= nil and SIGNS[name] or nil
    if sign == nil then return nil end
    return sign[1], sign[2], TINTS[name]
end

-- Elements whose look only the game's own screens have: the screen, the element's type and name (`parent`: how its
-- parent's name starts). The look is copied into an element of the mod's. A wrong path is not told as one: REFramework
-- makes a resource of a file that does not exist too, and the screen of it is never ready. page: a look of the mod's
-- full screen (native/page.lua); its screens are opened when that is first shown (native/host.lua), so none of them
-- lends another look.
local SYSTEM = "Gui/ui06/ui0608/ui060804.gui"
local DIALOG = "Gui/ui01/ui0135/ui013501/ui010101.gui"
Skin.DONORS = {
    leather = { path = "Gui/ui03/ui0301/ui030102.gui", kind = "Texture", name = "tex_", parent = "PNL_Bg" },
    base = { path = "Gui/ui02/ui0205/ui020501.gui", kind = "Scale9Grid", name = "s9g_Base" },
    glow = { path = "Gui/ui02/ui0226/ui022601.gui", kind = "Scale9Grid", name = "s9g_Line" },
    -- the lines between the rows of the item screens' description and of the guild's table of augments
    items_line = { path = "Gui/ui06/ui0603/ui060301_00.gui", kind = "Material", name = "mat_Line00" },
    guild_line = { path = "Gui/ui04/ui0401/ui040101_00.gui", kind = "Material", name = "mat_Line000" },
    -- the full screen's leather, the veins in it and a sheet with a torn left edge
    ground = { page = true, path = SYSTEM, kind = "Texture", name = "tex_", parent = "PNL_Bg_01" },
    veins = { page = true, path = SYSTEM, kind = "Material", name = "mat_fireline", parent = "mat" },
    sheet = { page = true, path = SYSTEM, kind = "Material", name = "mat_bg", parent = "PNL_Bg_00" },
    -- the lines under a row, over the first row, along a slider and down a list
    row = { page = true, path = SYSTEM, kind = "Material", name = "mat_UnderLine", parent = "PNL_BorderLine" },
    top = { page = true, path = SYSTEM, kind = "Material", name = "mat_Line00", parent = "FSL_OptionList" },
    track = { page = true, path = SYSTEM, kind = "TextureSet", name = "texset_line", parent = "PNL_BG" },
    upright = { page = true, path = SYSTEM, kind = "Material", name = "mat_Line00_v" },
    -- the light under the chosen row; the soft shape a dialog's leather is cut by, and that leather
    cursor = { page = true, path = "Gui/ui01/ui0131/ui013103/ui01310301.gui", kind = "Scale9Grid",
        name = "s9g_cursor", parent = "PNL_02" },
    plate = { page = true, path = DIALOG, kind = "Scale9Grid", name = "s9g_DialogBg", parent = "PNL_BgControl" },
    plate_skin = { page = true, path = DIALOG, kind = "Texture", name = "tex_", parent = "PNL_Bg_04" },
}
-- the six lines of the header: head0 .. head5
for i = 0, 5 do
    Skin.DONORS["head" .. i] = { page = true, path = SYSTEM, kind = "Material", name = "mat_line_0" .. i,
        parent = "PNL_Header" }
end

-- Such a line, at 1080: h: how high the game's is; seen: how much of the length it is drawn at is to be seen, by its
-- screen: the rest fades out at its end, a share of the length and not a piece of one size. strip: how thick a plain one
-- of the same colour is where the game's cannot be had.
Skin.SEAM = { h = 3, seen = { items_line = 0.957, guild_line = 0.957 }, strip = 2, color = 0xFF2D3A4B }

-- The bar: the one by a pawn's name in the game, in any colour. In units u, the game's pixels at 1080 (h / HEIGHT,
-- at least MIN_U px): asked for HEIGHT px × the display's height / 1080 it is as thick as the game's. `glow`: the
-- colour, a line as high as the bar whose edges fade out past it; `line`: white, along the fill's middle; `light` ends
-- the fill. Where nothing is filled the dark base is alone. bright: how bright the caller's colour is made in them (the
-- pawn's own bar comes out as in the game); past 1 it gets paler. Without the game's look `glow` is a plain strip as
-- high as the base, `plain` its alpha: the colour is then the one the look has beside the line.
Skin.GAUGE = {
    HEIGHT = 6.1875, MIN_U = 0.8, MIN_FILL = 4,
    base = { h = 8, color = 0xE61B1B1B },
    glow = { h = 24, bright = 0.9, alpha = 0x4D, plain = 0x88 },
    line = { h = 2, color = 0x40FFFFFF },
    light = { pattern = 28, w = 18, h = 4, bright = 1.4, alpha = 0x4D },
    mark = { pattern = 30, w = 2, color = 0xCCFFFFFF },                      -- one at each end, as high as the base
}

-- The mod's full screen, in the units of the game's System screen: a field of W x H in the middle of the picture. The
-- places are the ones the game has them at.
Skin.PAGE = {
    W = 1920, H = 1080,
    -- the leather and the veins, as large as this about the field's middle, larger where the picture is; plain: the
    -- colour of a plain ground where there is no leather
    ground = { w = 2560, h = 1080, plain = 0xFF111216 },
    -- the veins' strength against the donor's: at the same one a copy comes out brighter than the game's own
    -- (measured); still: the donor's strength while it does not tell it
    veins = { share = 0.7, still = 0.225 },
    sheet = { w = 476, color = 0x33FFFFFF },
    ornament = { color = 0x80FFFFFF,
        { pattern = 7, x = 75, y = -2, w = 432, h = 149 }, { pattern = 8, x = 50, y = 143, w = 80, h = 360 } },
    -- y: a line's top. wide: it keeps its distance from the picture's edges where the picture is wider than the field.
    -- turn: it stands, going up from x, y, for the game turns it by so many degrees about its left end
    lines = { color = 0x33FFFFFF, h = 3,
        { art = "head0", x = 88, y = 28, w = 789, wide = true },
        { art = "head1", x = 88, y = 67, w = 1193, wide = true },
        { art = "head2", x = 88, y = 102, w = 1560, wide = true },
        { art = "head3", x = 88, y = 131, w = 342 },
        { art = "head4", x = 94, y = 131, w = 133, turn = -90.0 },
        { art = "head5", x = 196, y = 131, w = 135, turn = -90.0 } },
    -- the elements made while all is black, so that no page of it has to wait for its own: by the canvas' kinds, as
    -- many as the fullest one has: of the journal (a fight of eight members with twenty enemies, the list beside it,
    -- the title and the hints) or of the settings (a table beside its rows' values and the example), also on the way
    -- from one column to the next
    stock = { text_menu = 330, cells_menu = 12, text_scene = 20, cells_scene = 30, rect = 30, row = 27, slider = 36,
        job = 22, gauge = 20, across = 68, badge = 16, status = 8, items_line = 8, corner = 4, turned = 4, top = 3,
        upright = 2, arrows = 2, down = 4, track = 3, frieze = 3, cursor = 1, plate = 1, line = 1, disc = 1, ring = 2,
        grey = 1, wedge = 1, holed = 2, mark = 2 },
    -- the still behind the examples, darker than the game has it, so that they are read on it: h: its rows of points,
    -- seen: those above the black ones at its lower edge, up to the middle of the last, or some of the black would show
    still = { h = 444, seen = 440.5, color = 0xFF808080 },
    -- the dark band behind the hints, across the picture: the game's is a black frame that stretches, of which only the
    -- middles of its upper and lower edges are seen. Each of them has a half of it, y to y; color: how much of the
    -- black. plain: without that picture it comes from y0 to y1 and goes from y2 to y3, as softly
    foot = { color = 0xA6FFFFFF, { pattern = 1, 963, 1003.5 }, { pattern = 7, 1003.5, 1044 },
        plain = { color = 0xA6000000, y0 = 967, y1 = 986, y2 = 1023, y3 = 1039 } },
}

-- What the lists draw with the page's looks, in the same units; their lines are as high as SEAM's and as plain where
-- the game's are not to be had. The line along a slider: from, seen: where in the game's picture it begins and how long
-- it is; plain: how high a plain one is.
Skin.TRACK = { from = 4, seen = 276, color = 0x26F3FBFF, plain = 1 }
-- The strip behind a heading: its picture, w x h, is repeated along it, as high as the strip is; line_out: how much
-- farther than the strip the lines along its edges go at each end.
Skin.FRIEZE = { pattern = 2, w = 267, h = 48, color = 0x6428323C, line_out = 3 }
-- The second column's lines in the game, w long, one over each place of a row and one under the last. x: where each
-- begins, from the column's left side; y0, y1: the line down that side.
Skin.COLUMN = { w = 364, x = { -6, -8, -7, -6, -8, -10, -6, -8, -4, -8, -8, -8, -8 }, y0 = 158, y1 = 990 }
-- The light under the chosen row: its share at its brightest in the game, where STRIP is as bright as it goes.
Skin.CURSOR = { full = 0x40 / 255 }
-- A dialog's plate: the colour of the shape that cuts the leather (its alpha is what is let through), how large the
-- leather is and where from the plate's corner.
Skin.PLATE = { mask = 0xF5141412, side = 2048, x = -209, y = -310 }

return Skin
