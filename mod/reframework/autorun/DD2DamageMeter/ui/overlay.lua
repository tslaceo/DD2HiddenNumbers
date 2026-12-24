-- The meter window: draws the display models (view.lua) with REFramework's imgui and reports
-- what the player did with it. No game logic and no texts of its own: every string comes from
-- the models or from i18n. The rows of the layout (the name on the left, the numbers on
-- the right, a bar for each character), in the colours of the game's own UI. There is no window
-- background, like the game's control hints: light warm text with a dark shadow straight over the
-- scene; a header with a larger title and a thin bronze line under it; each block on a dark band
-- that fades out to the right, with a mark and a title in the block's colour and the block's total
-- at the right; the rows a little indented, each with a thin bar on a dark track. With `halo` there
-- is a soft dark backdrop behind it all, as dark as `opacity`.
-- A party member's bar has the colour of their vocation (a second or third member of the same
-- vocation a lighter or darker shade of it); allies, Other and the damage to the party have
-- colours of their own.
--
-- A block of the live window or the summary is drawn when its model has it and its switch in the settings is on
-- (live_damage, live_taken, live_heal, summary_enemies, summary_damage, summary_heal, summary_armor); the rows of the
-- allies and of Other follow show_allies / live_other in the live window and summary_allies / summary_other in the
-- summary.
-- The summary has every fact in a column of its own, whoever draws: the numbers of a block as the live window has them
-- when the game draws; the enemies and the armor as lines of a name and two facts (fact_line). Where a line has no
-- room for all of it, first the HP of all of the block's enemies lose their unit, then the name is cut.
--
-- When the game draws the mod (ui/gfx.lua) the window, its rows and their buttons stay, and the look is the game's
-- own: its font, each text once (NATIVE has the sizes); under the header its ornamental rule; a block's title in a
-- colour of the block's (TITLES), without a band; a party member's row starts with the crest of their vocation, as high
-- as the row, and its bar is the one by a pawn's name in the vocation's colour; the other rows have no crest and keep
-- to the same line.
-- Numbers that change do not move: their digits have cells of one width, and a block's total, rate and percent, the
-- title's too, stand in three columns, each as wide as its widest number in this fight, the rate's with room for four
-- digits from the start; one whose numbers have been narrower for SHRINK_AFTER s becomes as wide as they were in that
-- time. The rate and the percent are shown anew at most every SLOW_EVERY s, the total and the bar at once. The backdrop
-- is the game's own soft dark one.
--
-- The window stands at window_x, window_y. When the room there is for it (Gfx.room) gets known or changes and part of
-- the window would be out of it there, it is put where all of it is seen (as far as it fits); the settings keep the
-- place, and in a room that is large enough the window is back there. So a place on the black beside the game's picture
-- (less than 0, or past the picture's end) waits while the game draws, which cannot draw there. Where the player drags
-- or sets it, it stays, but not over the left or the upper edge, and with black beside the picture over none: then the
-- place at the edge is its place. While he moves it by the keys (state.at, main/move_meter.lua) it stands there and
-- nowhere else, and the mouse can take it anywhere: it has no buttons then. After that it is where the settings say,
-- or, when they say what they said, where it stood; a mouse that still holds it then has no hold on it until the button
-- was up.
--
-- Overlay.draw(state, settings) -> actions, err
--   state   = { mode = "live"|"summary"|"hidden", live, fight, summary, details, history_index, history_count,
--             notice, at }  (fight: any value that tells the fight of `live` from the one before; history_index 1 =
--             the newest fight; notice: nil or a text drawn as one dim line under the view, e.g. the self-check's
--             missing game methods; at: nil or { x, y }, the window's place in place of the settings')
--   actions = { select_actor = key|nil, history = -1|0|1, hide = boolean, back = boolean,
--               moved = { x = number, y = number }|nil }
--             history is the change of history_index (-1 towards the newest); back asks to leave the
--             details; moved is reported once, when a drag of the window ends.
--   err     = nil, or the message of an error caught while drawing. draw never raises:
--             whatever it had started (window, font sizes, colour) is ended again, and the
--             actions gathered up to the failure are returned.
-- Overlay.place(settings) -> x, y: where the window stands, or will as soon as it is drawn; not where state.at has it.
-- Overlay.inside(x, y, left, right, down) -> x, y: the place nearest to (x, y) where all of the window is in the room
-- there is, as far as it fits; what is seen of it reaches `left` to the left of its place, `right` to the right and
-- `down` below.
-- Overlay.mouse() -> down, dragged: whether the mouse's button is down now (it counts only while the REFramework menu
-- is open), and whether a drag of the window is not told yet (actions.moved, in the frame it is let go).
-- Overlay.extent() -> left, right, down | nil: how far what was drawn last reaches from that place to each side (left:
-- 0 or more); nil before anything was.
-- Overlay.WIDTH: the width of the window's content at scale 1 (imgui's padding comes on each side; the details of a
-- character can be wider).
-- Overlay.OPACITY: how opaque the names and the numbers are when the game draws (0..1).
-- Overlay.missing() -> { name }: the draw-list calls found missing, in order, not tried again until Gfx.epoch() grows
-- or Overlay.reset().
local i18n = require("DD2DamageMeter/i18n")
local Gfx = require("DD2DamageMeter/ui/gfx")
local SceneText = require("DD2DamageMeter/ui/scene_text")
local GAUGE = require("DD2DamageMeter/native/skin").GAUGE
local imgui = Gfx.imgui

local Overlay = {}

-- ImGuiWindowFlags values of ImGui 1.92.0 (REFramework has no Lua enum for them).
local WIN_NO_TITLE_BAR = 1
local WIN_NO_RESIZE = 2
local WIN_NO_SCROLLBAR = 8
local WIN_NO_SCROLL_WITH_MOUSE = 16
local WIN_NO_COLLAPSE = 32
local WIN_ALWAYS_AUTO_RESIZE = 64
local WIN_NO_BACKGROUND = 128
local WIN_NO_SAVED_SETTINGS = 256
local WIN_NO_MOUSE_INPUTS = 512
local WIN_NO_FOCUS_ON_APPEARING = 4096
local WIN_NO_BRING_TO_FRONT_ON_FOCUS = 8192
local WIN_NO_NAV = 196608 -- NoNavInputs | NoNavFocus
local COND_ALWAYS = 1     -- ImGuiCond_Always
local COL_BORDER = 5      -- ImGuiCol_Border

-- imgui paints no background and no border: what is behind the text is the overlay's own.
local WINDOW_FLAGS = WIN_NO_TITLE_BAR | WIN_NO_RESIZE | WIN_NO_SCROLLBAR | WIN_NO_SCROLL_WITH_MOUSE
    | WIN_NO_COLLAPSE | WIN_ALWAYS_AUTO_RESIZE | WIN_NO_BACKGROUND | WIN_NO_SAVED_SETTINGS
    | WIN_NO_FOCUS_ON_APPEARING | WIN_NO_BRING_TO_FRONT_ON_FOCUS
-- With the REFramework menu closed the window is only a picture: the mouse and the keyboard
-- go straight to the game.
local CLICK_THROUGH_FLAGS = WIN_NO_MOUSE_INPUTS | WIN_NO_NAV

-- Sizes in pixels at scale 1.
local FONT_SIZE = 14
local WIDTH = 340
Overlay.WIDTH = WIDTH
Overlay.OPACITY = 1
local BUTTON_WIDTH = 20
local PADDING = 6           -- between a name and its numbers, at least
local MIN_LABEL_WIDTH = 170 -- skill name column of the details table
local HALO_MARGIN = 16      -- how far around the text the backdrop fades out
local HALO_LAYERS = 8
local HEADER_HEIGHT = 24
local TITLE_SIZE = 16       -- the header's title
local BAND_HEIGHT = 20
local BAND_SOLID = 0.65     -- the band is solid over this share of the width, then fades out
local MARK_WIDTH = 3
local INDENT = 8            -- rows and block titles start this far in
local ENEMY_INDENT = 20     -- a summary enemy's name, after its diamond
local DIAMOND = 3.5         -- half the width of an enemy's diamond
local GAP_FIRST, GAP = 2, 6 -- room above a band besides imgui's item spacing (4): 6 px under the header, 10 after a row
local FADE_STEPS = 4        -- the fade in steps, when the gradient call is missing

-- The same when the game draws, at scale 1.
local NATIVE = {
    -- text sizes against the rows' names
    TITLE = TITLE_SIZE / FONT_SIZE, SUB = 0.88, TIME = 0.96, NUMBERS = 0.92, HEADS = 0.84,
    HEADER = 20,                -- the header's height
    HEADER_GAP = 8,             -- between its title, HP and time
    RULE = 8.3, RULE_OUT = 10,  -- the ornamental rule's height, and how far it reaches past the rows on both sides
    FIRST = 11.4, ABOVE = 13.9, BELOW = 13.9, -- from a block title's middle up (the first block's, another's) and down
    NAME = 9.4,                 -- from a row's top down to the middle of its name
    BAR_TOP = 20, ROW_END = 4.2, -- from a row's top to its bar, and under the bar
    BAR = 7.5,                  -- the height of the bar's dark base, × the setting bar_size: about as an ally's bar
                                -- in the game (8)
    CREST_OUT = 1 / 9,          -- of the crest's size: the empty edge of its picture, left of the rows
    LEAD = 56 / 54,             -- of a row's height: where its name and bar start
    LIT = 0.6,                  -- the selection light under the mouse
    LINE = 20,                  -- a line of text without a bar
    ENEMY_INDENT = 13,
    HALO = 10,                  -- how far the backdrop goes past the rows
    STYLE = "scene",            -- how its texts are drawn (native/skin.lua)
}
local COLUMN_GAP = 12           -- between two columns of numbers, at scale 1: more than the spaces in a number
local SLOW_EVERY = 0.5          -- s: the same, how often a rate and a percent are shown anew
local SHRINK_AFTER = 10         -- s: the same, how long a column's numbers are narrower before it is
local SEPARATOR = " · "         -- imgui, the live window: between two numbers

-- ImU32 colours are 0xAABBGGRR; `abgr` takes the usual 0xRRGGBB and an alpha of 0..255.
local function abgr(rgb, alpha)
    alpha = math.max(0, math.min(255, math.floor(alpha + 0.5)))
    local r, g, b = (rgb >> 16) & 0xFF, (rgb >> 8) & 0xFF, rgb & 0xFF
    return (alpha << 24) | (b << 16) | (g << 8) | r
end

local function round(v)
    return math.floor(v + 0.5)
end

-- The game's palette: menu text, dimmer labels, bronze lines.
local TEXT_RGB, DIM_RGB, BRONZE_RGB = 0xECE4D4, 0xD2C4A8, 0xBE965F
local SHADOW_RGB = 0x050403 -- near-black: text shadows and outlines, the bar track and its edge
local HALO_RGB = 0x0E0B08   -- the backdrop and the bands
local PURPLE_RGB, LIGHT_PURPLE_RGB = 0x8D5CA6, 0xC9A9DA

local function opaque(list)
    local out = {}
    for i, rgb in ipairs(list) do out[i] = abgr(rgb, 255) end
    return out
end

Overlay.COLORS = {
    -- by app.Character.JobEnum: Fighter, Archer, Mage, Thief, Warrior, Sorcerer, Mystic Spearhand, Magick Archer,
    -- Trickster, Warfarer (a two-colour crest gives one colour)
    vocation = opaque({ 0xB84B54, 0xB88833, 0x448CA8, 0x6C9451, 0x802C30, 0x43599E, 0x994F3B, 0x547299, 0x945188,
        0x998E65 }),
    unknown = abgr(0x8A8580, 255), -- a party member whose vocation could not be read
    ally = abgr(0x8C8170, 255),
    other = abgr(0x7A7570, 255),   -- damage and healing nobody can be blamed for
    enemy = abgr(PURPLE_RGB, 255), -- the damage to the party: purple, like the game's enemy health bars
    text = abgr(TEXT_RGB, 255),
    dim = abgr(DIM_RGB, 255),
    bronze = abgr(BRONZE_RGB, 235),
    shadow = abgr(SHADOW_RGB, 255), -- the colour of every shadow and outline copy (their alpha varies)
    track = abgr(SHADOW_RGB, 110),  -- the dark track of a bar
    band = abgr(HALO_RGB, 150),              -- the band under a block's title, fading out to the right
    even_row = abgr(HALO_RGB, 50),           -- every second row of the details
    enemy_label = abgr(LIGHT_PURPLE_RGB, 255), -- who hit whom, and the summary's enemies
    -- each block's mark and title
    block = {
        damage = { mark = abgr(BRONZE_RGB, 255), title = abgr(0xD6B27A, 255) },
        enemies = { mark = abgr(PURPLE_RGB, 255), title = abgr(LIGHT_PURPLE_RGB, 255) },
        heal = { mark = abgr(0x7F9E6A, 255), title = abgr(0xB7CB9B, 255) },
        other = { mark = abgr(0x6E5A40, 255), title = abgr(DIM_RGB, 255) },
    },
}
local C = Overlay.COLORS
local TEXT, DIM = C.text, C.dim
local EDGE = abgr(SHADOW_RGB, 200)          -- the track's 1 px edge
local SHINE = abgr(0xFFFFFF, 46)            -- a faint light on the top edge of a thick bar
local HOVER = abgr(0x3D3C36, 150)           -- the warm grey of a selected row in the game's menus
local DIAMOND_EDGE = abgr(SHADOW_RGB, 230)

-- Text shadow: offset (in steps) and share of the shadow's strength of each near-black copy under a text.
local TAPS = {
    { 1, 1, 1.0 }, { 2, 2, 0.45 },
    { -1, 0, 0.5 }, { 1, 0, 0.5 }, { 0, -1, 0.5 }, { 0, 1, 0.6 },
    { -1, -1, 0.3 }, { 1, -1, 0.3 }, { -1, 1, 0.3 },
}
-- The outline of a number: the eight offsets one step around it, each as dark as OUTLINE_ALPHA.
local RING = { { -1, -1 }, { 0, -1 }, { 1, -1 }, { -1, 0 }, { 1, 0 }, { -1, 1 }, { 0, 1 }, { 1, 1 } }
local OUTLINE_ALPHA = 225

-- A colour for the n-th party member of one vocation (by party order): the colour itself, lighter, darker, lighter
-- still (positive: towards white, negative: towards black).
local SHADES = { 0, 0.3, -0.3, 0.5 }

function Overlay.shade(color, rank)
    local t = SHADES[((math.tointeger(rank) or 1) - 1) % #SHADES + 1]
    if t == 0 then return color end
    local out = color & 0xFF000000
    for shift = 0, 16, 8 do
        local v = (color >> shift) & 0xFF
        v = t > 0 and v + (255 - v) * t or v * (1 + t)
        out = out | (round(v) << shift)
    end
    return out
end

-- How bright (0..1) the bar of the n-th party member of one vocation is when the game draws it: that bar brings every
-- colour to the same brightness, and the darker shade would be the colour itself; a lighter one is paler there too.
function Overlay.brightness(rank)
    return 1 + math.min(0, SHADES[((math.tointeger(rank) or 1) - 1) % #SHADES + 1])
end

local PARTY = { player = true, pawn = true }

-- The bar colour of a character row (or of the details' character): a party member's vocation in the shade the
-- model gives it (`row.shade`, which member of that vocation it is in the fight).
local function row_color(row)
    if PARTY[row.kind] then
        return Overlay.shade(C.vocation[row.job] or C.unknown, row.shade)
    end
    if row.kind == "ally" then return C.ally end
    if row.kind == "other" then return C.other end
    return C.enemy
end

-- The texts' colours by what draws them: the main one, a dimmer one, the numbers', the enemies' names', a table's
-- headings'. The game's look has them as opaque as Overlay.OPACITY (native_look).
local INK = { text = TEXT, dim = DIM, value = TEXT, enemy = C.enemy_label, heading = DIM }
local HUD = SceneText.HUD
-- The blocks' titles in the game's look: the damage and the healing apart at a glance, the damage to the party and the
-- summary's enemies in the light purple of the enemies' names, which is no vocation's either.
local TITLES = { damage = abgr(0xE8896A, 255), heal = abgr(0x86D99A, 255), enemies = C.enemy_label, other = HUD.label }
local NATIVE_INK = { dim = HUD.dim, heading = HUD.heading }

-- What the controls of the header do.
local CLICK = {
    history_prev = function(a) a.history = -1 end,
    history_next = function(a) a.history = 1 end,
    hide = function(a) a.hide = true end,
    back = function(a) a.back = true end,
}
local HIDE = { id = "hide", glyph = "×" }
local BACK = { id = "back", glyph = "‹" }

-- Where the window is, for which place of the settings, and whether a drag is under way (place_window, follow_drag,
-- keep_inside), how large what is in it is (Overlay.extent), and while the player moves it which place was asked for
-- last (st.at) and where it stood before (st.stood), and after that whether the mouse may still hold it (st.let_go);
-- the shadow and outline copies of the last shadow strength; what
-- was measured of each model drawn (weak keys, so a model that is gone takes its widths with it); the draw-list calls
-- that failed; Gfx.epoch() as of these two; what the game's look keeps of a view from one frame to the next
-- (keep_view).
local st
local copies
local measured
local missing
local epoch
local kept

-- Another renderer, a glyph's width learned late: what was measured and what was missing may be wrong now. The columns
-- stay as wide as they are, or the numbers would jump in the middle of a fight: one too narrow by the new widths grows
-- at once, one too wide shrinks as any does.
local function forget_epoch()
    measured = setmetatable({}, { __mode = "k" })
    missing = {}
    epoch = Gfx.epoch()
end

function Overlay.reset()
    st = { x = nil, y = nil, dragging = false, look = false }
    copies, kept = {}, {}
    forget_epoch()
end
Overlay.reset()

-- The copies (offset x, offset y, colour) drawn under a text for a shadow strength and a step: `taps` the shadow's,
-- `outlined` those of a number with the outline on, the shadow and the outline in one copy per offset (as dark as
-- both together: 1 - (1 - shadow) * (1 - outline)). Kept while the strength and the step last.
local function copies_for(strength, step)
    if copies.strength ~= strength or copies.step ~= step then
        local shadow, outline, offsets = {}, {}, {}
        local function at(d)
            local key = d[1] .. "," .. d[2]
            if not shadow[key] then
                shadow[key], outline[key] = 0, 0
                offsets[#offsets + 1] = { d[1], d[2], key }
            end
            return key
        end
        for _, d in ipairs(TAPS) do shadow[at(d)] = math.min(1, strength * d[3]) end
        for _, d in ipairs(RING) do outline[at(d)] = OUTLINE_ALPHA / 255 end
        local taps, outlined = {}, {}
        for _, o in ipairs(offsets) do
            local x, y, s = o[1] * step, o[2] * step, shadow[o[3]]
            if 255 * s >= 1 then taps[#taps + 1] = { x, y, abgr(SHADOW_RGB, 255 * s) } end
            local a = 255 * (1 - (1 - s) * (1 - outline[o[3]]))
            if a >= 1 then outlined[#outlined + 1] = { x, y, abgr(SHADOW_RGB, a) } end
        end
        copies = { strength = strength, step = step, taps = taps, outlined = outlined }
    end
    return copies.taps, copies.outlined
end

-- What is measured of a model at the font size `px` (pushed when this is called): the widths of its texts, the line
-- height and the details' columns, measured once; the window draws one model for many frames. (The game's widths are
-- kept by the facade: ui/gfx.lua.)
local function measure_at(model, px)
    local sizes = measured[model]
    if not sizes then
        sizes = {}
        measured[model] = sizes
    end
    local m = sizes[px]
    if not m then
        m = { w = {}, text_h = imgui.calc_text_size("Ag").y }
        sizes[px] = m
    end
    return m
end

-- The width of `text` at the font size pushed now; when the game draws, at `k` (1 by default) × the rows' size, as
-- `put` draws it: its glyphs are not exactly as much smaller as the size is.
local function text_width(c, text, k)
    if c.native then return Gfx.text_width(text, c.px * (k or 1), NATIVE.STYLE) end
    local w = c.widths[text]
    if not w then
        w = imgui.calc_text_size(text).x
        c.widths[text] = w
    end
    return w
end

-- The same of a number, as `put` draws one.
local function number_width(c, text, k)
    if not c.native then return text_width(c, text) end
    return Gfx.number_width(text, c.px * (k or 1), NATIVE.STYLE)
end

-- Draws and measures at the font size `px` until pop_font (a pushed size is counted in c.started, so that a failure
-- pops it); returns the line height at that size.
local function push_font(c, px)
    imgui.push_font_size(px)
    c.started.fonts = c.started.fonts + 1
    local m = measure_at(c.model, px)
    c.base_widths, c.widths = c.widths, m.w
    return m.text_h
end

local function pop_font(c)
    c.widths = c.base_widths
    imgui.pop_font_size()
    c.started.fonts = c.started.fonts - 1
end

-- Positions handed to the draw lists: filled anew for each call (the binding copies them), never a new table.
local P, Q, R, S = { 0, 0 }, { 0, 0 }, { 0, 0 }, { 0, 0 }

local function rect_on(dl, x0, y0, x1, y1, color, rounding)
    P[1], P[2], Q[1], Q[2] = x0, y0, x1, y1
    dl:add_rect_filled(P, Q, color, rounding or 0, 0)
end

local function rect(c, x0, y0, x1, y1, color)
    if x1 > x0 and y1 > y0 then rect_on(c.dl, x0, y0, x1, y1, color) end
end

-- Draw-list calls the overlay can do without: the gradient rectangle and the quads (AddRectFilledMultiColor,
-- AddQuadFilled, AddQuad in REFramework's binding). Each is tried under pcall; one that fails is not tried again
-- until Gfx.epoch() grows or Overlay.reset, and the caller draws its stand-in of plain rectangles.
local function call_on(dl, name, ...)
    return dl[name](dl, ...)
end

local function try_call(name, dl, ...)
    if missing[name] then return false end
    if pcall(call_on, dl, name, ...) then return true end
    missing[name] = true
    return false
end

-- The names of the draw-list calls found missing and not tried again so far, in order (a copy).
function Overlay.missing()
    local list = {}
    for name in pairs(missing) do list[#list + 1] = name end
    table.sort(list)
    return list
end

-- Draw-list text at (x, y) over its shadow (for a `number` with the outline on, the copies of the shadow and the
-- outline together); nothing for an empty or missing text. When the game draws: the text alone, in the game's style,
-- `k` (1 by default) × the rows' size, level with a text of that size at y; a number's digits in cells of one width.
local function put(c, x, y, color, text, number, k)
    if not text or text == "" then return end
    local dl = c.dl
    if c.native then
        k = k or 1
        y = y + SceneText.MIDDLE * c.px * (1 - k)
        if number then return dl:number(x, y, color, text, c.px * k, NATIVE.STYLE) end
        return dl:text(x, y, color, text, c.px * k, NATIVE.STYLE)
    end
    for _, t in ipairs((number and c.outline) and c.outlined or c.taps) do
        P[1], P[2] = x + t[1], y + t[2]
        dl:add_text(P, t[3], text)
    end
    P[1], P[2] = x, y
    dl:add_text(P, color, text)
end

-- `text` cut on a character boundary and ended with ".." so that it is at most `max_w` wide. When the game draws, a
-- text drawn at k × the rows' size is fitted with `max_w / k`: its width goes with its size.
local function fit(c, text, max_w)
    if text == "" or text_width(c, text) <= max_w then return text end
    local n = utf8.len(text)
    if not n then return text end
    local function cut(keep) return text:sub(1, utf8.offset(text, keep + 1) - 1) .. ".." end
    local lo, hi = 0, n - 1
    while lo < hi do
        local mid = (lo + hi + 1) // 2
        if text_width(c, cut(mid)) <= max_w then lo = mid else hi = mid - 1 end
    end
    return cut(lo)
end

-- The non-empty parts joined: "52 898 · 166/s · 40%".
local function join(...)
    local parts = {}
    for i = 1, select("#", ...) do
        local part = select(i, ...)
        if part and part ~= "" then parts[#parts + 1] = part end
    end
    return table.concat(parts, SEPARATOR)
end

local function numbers_of(row)
    return join(row.value, row.per_sec, row.share)
end

-- Columns: a block's total, rate and percent (c.apart: when the game draws, and in the summary).

-- Before a frame of the live view or a summary, whose numbers are those `of` a fight or a model: another one's widths
-- are forgotten, and of the live view the rates and percents shown, SLOW_EVERY s after they were taken.
local function keep_view(c, of)
    local now = Gfx.clock()
    if kept.of ~= of or kept.px ~= c.px or kept.native ~= c.native then
        kept = { of = of, px = c.px, native = c.native, widths = {}, slow = {}, taken_at = now }
    elseif now - kept.taken_at >= SLOW_EVERY or now < kept.taken_at then
        kept.slow, kept.taken_at = {}, now
    end
end

local CELLS = {} -- the three texts of a row, "" for one it has not: filled anew for each

local function cells_of(c, id, row)
    local slow = row
    if c.live then
        local rows, key = kept.slow[id], row.key or row.kind or id
        if not rows then
            rows = {}
            kept.slow[id] = rows
        end
        slow = rows[key]
        if not slow then
            slow = { per_sec = row.per_sec, share = row.share }
            rows[key] = slow
        end
    end
    CELLS[1], CELLS[2], CELLS[3] = row.value or "", slow.per_sec or "", slow.share or ""
    return CELLS
end

local WIDEST = {} -- the widest number of each of the three columns: filled anew for each block
local RATE = 2

-- The width of a rate of four digits, the least a column of rates has: a rate gains and loses digits all the time, and
-- each would move the totals beside it.
local function rate_width(c)
    if c.memo.rate == nil then c.memo.rate = number_width(c, i18n.num(1000) .. i18n.t("per_sec")) end
    return c.memo.rate
end

local HEAD = { key = "title" } -- a block's title as a row of its numbers: filled anew for each

local function widen(c, id, row, k)
    for i, text in ipairs(cells_of(c, id, row)) do WIDEST[i] = math.max(WIDEST[i], number_width(c, text, k)) end
end

-- The widths of the columns of the rows of the block `id` and of its title's `total` and `per_sec`, 0 for one that
-- nobody has a number for; `more`: the rows of another block that stand in the same columns. A column grows with its
-- numbers at once. When they have all been narrower for SHRINK_AFTER s (cols.at: since when) it shrinks in one step, to
-- the widest they were in that time (cols.since): an opening blow's huge rate does not take the names' room for a whole
-- fight.
local function columns(c, id, rows, total, per_sec, more)
    local cols, now = kept.widths[id], Gfx.clock()
    if not cols then
        cols = { 0, 0, 0, at = { now, now, now }, since = { 0, 0, 0 } }
        kept.widths[id] = cols
    end
    WIDEST[1], WIDEST[2], WIDEST[3] = 0, 0, 0
    HEAD.value, HEAD.per_sec = total, per_sec
    widen(c, id, HEAD, 1)
    for _, row in ipairs(rows) do widen(c, id, row, NATIVE.NUMBERS) end
    for _, row in ipairs(more or {}) do widen(c, id, row, NATIVE.NUMBERS) end
    if WIDEST[RATE] > 0 then WIDEST[RATE] = math.max(WIDEST[RATE], rate_width(c)) end
    local at, since = cols.at, cols.since
    for i, w in ipairs(WIDEST) do
        since[i], at[i] = math.max(since[i], w), math.min(at[i], now)
        if w >= cols[i] or now - at[i] >= SHRINK_AFTER then cols[i], at[i], since[i] = since[i], now, 0 end
    end
    return cols
end

local function columns_width(c, cols)
    local w, n = 0, 0
    for _, col in ipairs(cols) do
        if col > 0 then w, n = w + col, n + 1 end
    end
    return w + math.max(0, n - 1) * COLUMN_GAP * c.scale
end

-- The numbers `cells`, each at the right of its column, the last column ending at `right`.
local function put_columns(c, right, y, cells, cols, color, k)
    local x = right - columns_width(c, cols)
    for i, w in ipairs(cols) do
        if w > 0 then
            x = x + w
            put(c, x - number_width(c, cells[i], k), y, color, cells[i], true, k)
            x = x + COLUMN_GAP * c.scale
        end
    end
end

-- A thin bar at (x, y), `w` wide: a dark track with a 1 px edge and its shadow, and the coloured part `share` (0..1) of
-- it, at least 2 px so that a tiny share shows.
local function thin_bar(c, x, y, w, color, share)
    local x1, t, s = x + w, c.bar_t, c.step
    if c.track_shadow then rect(c, x + s, y + s, x1 + s, y + t + s, c.track_shadow) end
    rect(c, x, y, x1, y + t, C.track)
    rect(c, x - 1, y - 1, x1 + 1, y, EDGE)
    rect(c, x - 1, y + t, x1 + 1, y + t + 1, EDGE)
    rect(c, x - 1, y, x, y + t, EDGE)
    rect(c, x1, y, x1 + 1, y + t, EDGE)
    if share > 0 then
        local fw = math.min(w, math.max(2, w * share))
        rect(c, x, y, x + fw, y + t, color)
        if t >= 3 then rect(c, x, y, x + fw, y + 1, SHINE) end
    end
end

-- The band from x0 to x1 fades out from `color` at its left to clear at its right; in steps of falling
-- alpha when the gradient call is missing.
local function fade(c, x0, y0, x1, y1, color)
    local clear = color & 0xFFFFFF
    P[1], P[2], Q[1], Q[2] = x0, y0, x1, y1
    if try_call("add_rect_filled_multi_color", c.dl, P, Q, color, clear, clear, color) then return end
    local alpha, step = color >> 24, (x1 - x0) / FADE_STEPS
    for i = 1, FADE_STEPS do
        rect(c, x0 + (i - 1) * step, y0, x0 + i * step, y1, (round(alpha * (FADE_STEPS - i + 0.5) / FADE_STEPS) << 24) | clear)
    end
end

-- The dark band a block starts on, as wide as the window: solid over most of it, then fading out to the
-- right, with a mark in the block's colour at its left (none for the details' headings).
local function band(c, x, y, mark)
    local h, xs = c.band_h, x + c.w * BAND_SOLID
    rect(c, x, y, xs, y + h, C.band)
    fade(c, xs, y, x + c.w, y + h, C.band)
    if mark then rect(c, x, y, x + c.mark_w, y + h, mark) end
end

-- A row with a bar as the game draws it, in the box (x, y) - (x1, y + h): under the mouse the menus' selection light;
-- the crest of a party `member` (a row of the model); the name, the numbers, a little smaller; under them the game's
-- bar in the row's colour. The numbers: `cells` in the columns `cols`.
local function native_bar(c, x, y, x1, h, hovered, color, share, left, cells, cols, label_color, member)
    local dl = c.dl
    local ty = y + NATIVE.NAME * c.scale - SceneText.MIDDLE * c.px
    if hovered then dl:select(x, y, x1, y + h, NATIVE.LIT) end
    if member then dl:crest(member.job, x - c.crest_out, y, h) end
    local rw = columns_width(c, cols)
    put(c, x + c.lead, ty, label_color or c.ink.text, fit(c, left, x1 - x - rw - c.lead - c.pad))
    put_columns(c, x1, ty, cells, cols, c.ink.value, NATIVE.NUMBERS)
    -- its dark base, about the middle of the height asked, is what stands under the name
    dl:gauge(x + c.lead, y + NATIVE.BAR_TOP * c.scale + (c.base_h - c.gauge_h) / 2, math.max(0, x1 - x - c.lead),
        c.gauge_h, share, color, nil, member and Overlay.brightness(member.shade))
end

-- One row with a bar: `left` (in `label_color`, light by default) and, right-aligned, the numbers `right`; the
-- coloured part is `fill` (0..1) of the bar. With an `id` and the REFramework menu open the row is a button (all
-- of it, the bar too); returns true when it was clicked. `member`: the row of a party member, whose crest the game's
-- look shows. With `cols`, the columns they stand in, `right` is the row's cells (cells_of).
local function bar(c, id, color, fill, left, right, label_color, member, cols)
    left, right = left or "", right or ""
    local p = imgui.get_cursor_screen_pos()
    local h = c.bar_row_h
    local x1 = p.x + c.w
    local clicked, hovered = false, false
    if id and c.interactive then
        clicked = imgui.invisible_button(id, { c.w, h })
        hovered = imgui.is_item_hovered()
    else
        imgui.item_size({ p.x, p.y }, { x1, p.y + h })
    end
    local share = math.max(0, math.min(1, fill or 0))
    if c.native then
        native_bar(c, p.x, p.y, x1, h, hovered, color, share, left, right, cols, label_color, member)
        c.bottom = p.y + h
        return clicked
    end
    if hovered then rect(c, p.x, p.y, x1, p.y + h, HOVER) end
    local rw = cols and columns_width(c, cols) or right ~= "" and text_width(c, right) or 0
    put(c, p.x + c.lead, p.y, label_color or TEXT, fit(c, left, c.w - rw - c.lead - c.pad))
    if cols then
        put_columns(c, x1, p.y, right, cols, TEXT, 1)
    else
        put(c, x1 - rw, p.y, TEXT, right, true)
    end
    local bx = p.x + c.lead
    thin_bar(c, bx, round(p.y + c.text_h + c.bar_gap), x1 - bx, color, share)
    c.bottom = p.y + h
    return clicked
end

-- Whether a setting leaves something on: every value but false does.
local function on(setting)
    return setting ~= false
end

-- The rows that the switches leave on screen: `allies` and `other` hide the ally rows and the Other rows.
local function shown_rows(rows, allies, other)
    local list = {}
    for _, row in ipairs(rows) do
        if (row.kind ~= "ally" or on(allies)) and (row.kind ~= "other" or on(other)) then list[#list + 1] = row end
    end
    return list
end

-- Rows of characters (damage, healing), in the columns `cols` when there are any. A click on a row selects that
-- character; the Other row has nobody behind it, so it is no button.
local function actor_bars(c, block, rows, cols)
    for _, row in ipairs(rows) do
        local id = row.key and row.kind ~= "other" and (block .. ":" .. row.key)
        local numbers = cols and cells_of(c, block, row) or numbers_of(row)
        if bar(c, id, row_color(row), row.fill, row.name, numbers, nil, PARTY[row.kind] and row or nil, cols) then
            c.actions.select_actor = row.key
        end
    end
end

-- A block's title as the game draws it: in the block's colour, its total and its rate in the columns `cols` of the
-- block's rows (nil for a title without numbers).
local function native_section(c, block, title, total, per_sec, cols)
    local p = imgui.get_cursor_screen_pos()
    local above = (c.first_band and NATIVE.FIRST or NATIVE.ABOVE) * c.scale
    c.first_band = false
    local h = above + NATIVE.BELOW * c.scale
    imgui.item_size({ p.x, p.y }, { p.x + c.w, p.y + h })
    local ty = p.y + above - SceneText.MIDDLE * c.px
    local rw = cols and columns_width(c, cols) or 0
    put(c, p.x, ty, TITLES[block], fit(c, title, c.w - rw - c.pad))
    if cols then
        HEAD.value, HEAD.per_sec = total, per_sec
        put_columns(c, p.x + c.w, ty, cells_of(c, block, HEAD), cols, c.ink.value, 1)
    end
    c.bottom = p.y + h
end

-- The title over a block (`block`: a key of C.block) with its `total` and `per_sec`, the rate after it: a band with the
-- block's mark, its title in the block's colour and the total at the right. `cols`: the columns of the block's rows,
-- where the numbers stand then (nil for a title without numbers, or with them joined).
local function section(c, block, title, total, per_sec, cols)
    if c.native then return native_section(c, block, title, total, per_sec, cols) end
    if per_sec and not cols then total = join(total, per_sec) end
    local rw = cols and columns_width(c, cols) or total and total ~= "" and text_width(c, total) or 0
    local p = imgui.get_cursor_screen_pos()
    local colors = C.block[block]
    local gap = (c.first_band and GAP_FIRST or GAP) * c.scale
    c.first_band = false
    local h, y = gap + c.band_h, p.y + gap
    imgui.item_size({ p.x, p.y }, { p.x + c.w, p.y + h })
    band(c, p.x, y, colors.mark)
    local ty = y + (c.band_h - c.text_h) / 2
    put(c, p.x + c.indent, ty, colors.title, fit(c, title, c.w - rw - c.indent - c.pad))
    if cols then
        HEAD.value, HEAD.per_sec = total, per_sec
        put_columns(c, p.x + c.w, ty, cells_of(c, block, HEAD), cols, TEXT, 1)
    else
        put(c, p.x + c.w - rw, ty, TEXT, total, true)
    end
    c.bottom = p.y + h
end

-- A dim line of its own, after a gap: the notice; "" for the gap alone.
local function plain_line(c, text)
    local p = imgui.get_cursor_screen_pos()
    local h = c.section_gap + c.text_h
    imgui.item_size({ p.x, p.y }, { p.x + c.w, p.y + h })
    put(c, p.x, p.y + c.section_gap, c.ink.dim, fit(c, text, c.w))
    c.bottom = p.y + h
end

-- A block of characters: the title with its total and rate, the rows. Returns its columns, which have room for the
-- numbers of the rows `more` too.
local function actor_block(c, block, title, rows, total, per_sec, more)
    local cols = c.apart and columns(c, block, rows, total, per_sec, more) or nil
    section(c, block, title, total, per_sec, cols)
    actor_bars(c, block, rows, cols)
    return cols
end

-- How far from a line's right end the column before the last one ends: past the widest `field` of the rows, which is
-- the last one; 0 when none has it.
local function last_column(c, rows, field)
    local w = 0
    for _, row in ipairs(rows) do w = math.max(w, number_width(c, row[field] or "", c.number_k)) end
    return w > 0 and w + COLUMN_GAP * c.scale or 0
end

-- The room of a line's name that starts `lead` from the left, before the fact `first`, whose column ends `last` before
-- the right end.
local function name_room(c, lead, first, last)
    return c.w - last - number_width(c, first or "", c.number_k) - c.pad - lead
end

-- A line without a bar: a name `lead` from the left with how many there are of it ("×23" | nil), which stays when the
-- name is cut, and two facts, each with its right end in its column. ink = the colours of the three. Returns where the
-- line begins and its middle's height.
local function fact_line(c, lead, name, times, first, second, last, ink)
    local p = imgui.get_cursor_screen_pos()
    imgui.item_size({ p.x, p.y }, { p.x + c.w, p.y + c.line_h })
    local ty, right = p.y + (c.line_h - c.text_h) / 2, p.x + c.w
    times = times and " " .. times or ""
    local room = name_room(c, lead, first, last) - text_width(c, times)
    put(c, p.x + lead, ty, ink[1], fit(c, name, room) .. times)
    put(c, right - last - number_width(c, first or "", c.number_k), ty, ink[2], first, true, c.number_k)
    put(c, right - number_width(c, second or "", c.number_k), ty, ink[3], second, true, c.number_k)
    c.bottom = p.y + c.line_h
    return p.x, p.y + c.line_h / 2
end

-- The armor's lines, or the ones under a character's skills: the label in `color`, the number, the share.
local function number_lines(c, rows, color)
    local last, ink = last_column(c, rows, "share"), { color, c.ink.value, c.ink.value }
    for _, row in ipairs(rows) do fact_line(c, c.text_lead, row.label, nil, row.value, row.share, last, ink) end
end

-- The four corners of a diamond centred at (cx, cy), `r` from its centre: top, right, bottom, left.
local function corners(cx, cy, r)
    P[1], P[2], Q[1], Q[2], R[1], R[2], S[1], S[2] = cx, cy - r, cx + r, cy, cx, cy + r, cx - r, cy
end

-- An enemy's diamond, purple on a dark edge; only its outline once killed. Squares when the quads are
-- missing. When the game draws: in the light purple of the names, without the edge.
local function diamond(c, cx, cy, r, hollow)
    local dl = c.dl
    if c.native then
        corners(cx, cy, r)
        if hollow then
            dl:add_quad(P, Q, R, S, C.enemy_label, c.step)
        else
            dl:add_quad_filled(P, Q, R, S, C.enemy_label)
        end
        return
    end
    if hollow then
        corners(cx, cy, r)
        if try_call("add_quad", dl, P, Q, R, S, DIAMOND_EDGE, 3) and try_call("add_quad", dl, P, Q, R, S, C.enemy, 1) then
            return
        end
    else
        corners(cx, cy, r + 1)
        if try_call("add_quad_filled", dl, P, Q, R, S, DIAMOND_EDGE) then
            corners(cx, cy, r)
            if try_call("add_quad_filled", dl, P, Q, R, S, C.enemy) then return end
        end
    end
    rect(c, cx - r - 1, cy - r - 1, cx + r + 1, cy + r + 1, DIAMOND_EDGE)
    rect(c, cx - r + 1, cy - r + 1, cx + r - 1, cy + r - 1, C.enemy)
    if hollow then rect(c, cx - r + 2, cy - r + 2, cx + r - 2, cy + r - 2, DIAMOND_EDGE) end
end

-- The summary's enemies: a diamond, the name in light purple, the full HP, dim, and what became of them. When a name has
-- no room beside its HP, the HP of all lose their unit, so that their digits stay in line; when that is not enough, the
-- HP a living one has left lose it too.
local ENEMY_FACTS = { { "hp", "status" }, { "hp_short", "status" }, { "hp_short", "status_short" } }

local function enemy_lines(c, rows)
    local last, hp, status
    for _, facts in ipairs(ENEMY_FACTS) do
        hp, status = facts[1], facts[2]
        last = last_column(c, rows, status)
        local whole = true
        for _, e in ipairs(rows) do
            local name = e.times and e.name .. " " .. e.times or e.name
            whole = whole and text_width(c, name) <= name_room(c, c.enemy_indent, e[hp], last)
        end
        if whole then break end
    end
    local ink, r = { c.ink.enemy, c.ink.dim, c.ink.value }, DIAMOND * c.scale
    for _, e in ipairs(rows) do
        local x, middle = fact_line(c, c.enemy_indent, e.name, e.times, e[hp], e[status], last, ink)
        diamond(c, x + c.indent + r, middle, r, e.killed == true)
    end
end

-- A square button of the header row at (x, y); a disabled one is only a dim glyph.
local function glyph_button(c, ctl, x, y)
    local gx = x + (c.btn_w - text_width(c, ctl.glyph)) / 2
    local gy = y + (c.header_h - c.text_h) / 2
    if ctl.enabled == false then
        put(c, gx, gy, c.ink.dim, ctl.glyph)
        return
    end
    imgui.set_cursor_screen_pos({ x, y })
    local clicked = imgui.invisible_button(ctl.id, { c.btn_w, c.header_h })
    if imgui.is_item_hovered() then
        if c.native then
            c.dl:select(x, y, x + c.btn_w, y + c.header_h, NATIVE.LIT)
        else
            rect(c, x, y, x + c.btn_w, y + c.header_h, HOVER)
        end
    end
    put(c, gx, gy, c.ink.text, ctl.glyph)
    if clicked then CLICK[ctl.id](c.actions) end
end

-- The line under the header: bronze, or the colour of the character whose details are shown; the game's ornamental
-- rule when the game draws.
local function header_line(c, color, t)
    local p = imgui.get_cursor_screen_pos()
    if c.native then
        local rh = NATIVE.RULE * c.scale
        imgui.item_size({ p.x, p.y }, { p.x + c.w, p.y + rh })
        c.dl:rule(p.x - c.rule_out, p.x + c.w + c.rule_out, p.y + rh / 2, rh)
        c.bottom = p.y + rh
        return
    end
    local h = t + c.line_gap
    imgui.item_size({ p.x, p.y }, { p.x + c.w, p.y + h })
    local y, s = round(p.y), c.step
    if c.line_shadow then rect(c, p.x + s, y + s, p.x + c.w + s, y + t + s, c.line_shadow) end
    rect(c, p.x, y, p.x + c.w, y + t, color)
    c.bottom = p.y + h
end

-- The header line: optional back button, a larger title with an optional dim `sub` text, the
-- time and the controls (buttons only while the REFramework menu is open) at the right edge; then the line under it
-- (`o.line`, `o.line_t`: its colour and thickness when not the bronze one). `o.lasted`: the time as the `sub` text, as
-- light as the title. When the game draws: the HP and the time smaller than the rows' names and, `lasted` apart, dimmer,
-- and before the title the crest of the party member `o.member` whose details these are.
local function header(c, o)
    local p = imgui.get_cursor_screen_pos()
    local x0, y0, x1 = p.x, p.y, p.x + c.w
    local hh = c.header_h
    local ty = y0 + (hh - c.text_h) / 2
    local right = x1
    for i = #o.ctls, 1, -1 do
        local ctl = o.ctls[i]
        if ctl.text then
            right = right - number_width(c, ctl.text, c.time_k)
            put(c, right, ty, c.ink.dim, ctl.text, true, c.time_k)
            right = right - c.gap
        elseif c.interactive then
            right = right - c.btn_w
            glyph_button(c, ctl, right, y0)
        end
    end
    if o.time then
        right = right - number_width(c, o.time, c.time_k)
        put(c, right, ty, c.native and c.ink.dim or TEXT, o.time, true, c.time_k)
        right = right - c.gap
    end
    local left = x0
    if o.lead and c.interactive then
        glyph_button(c, o.lead, x0, y0)
        left = x0 + c.btn_w
    end
    if c.native and o.member then
        c.dl:crest(o.member.job, left, y0, hh)
        left = left + hh + c.gap / 2
    end
    local title, sub, sub_k = o.title, o.sub or o.lasted, o.lasted and c.time_k or c.sub_k
    local sub_color = o.lasted and c.ink.value or c.native and HUD.faint or DIM
    local room = right - left
    local sub_w = sub and sub ~= "" and number_width(c, sub, sub_k) or nil
    local larger = c.title_px ~= c.px
    local tk = c.title_k
    local th = larger and push_font(c, c.title_px) or c.text_h
    local sub_x
    if sub_w and room - sub_w - c.gap >= room * 0.4 then
        title = fit(c, title, (room - sub_w - c.gap) / tk)
        sub_x = left + text_width(c, title, tk) + c.gap
    else
        title = fit(c, title, room / tk)
    end
    put(c, left, y0 + (hh - th) / 2, c.ink.text, title, false, tk)
    if larger then pop_font(c) end
    if sub_x then put(c, sub_x, ty, sub_color, sub, true, sub_k) end
    -- the buttons moved the cursor: put it back and take the row's space
    imgui.set_cursor_screen_pos({ x0, y0 })
    imgui.item_size({ x0, y0 }, { x1, y0 + hh })
    c.bottom = y0 + hh
    header_line(c, o.line or C.bronze, o.line_t or c.line_t)
end

-- Which of the kept fights this is, in the journal's words, between the buttons to the ones beside it; nothing for the
-- only one.
local function history_controls(state)
    local count = math.floor(state.history_count or 0)
    local index = math.floor(state.history_index or 1)
    if count < 2 then return {} end
    return {
        { id = "history_prev", glyph = "‹", enabled = index > 1 },
        { text = i18n.t("jfight_of", index, count) },
        { id = "history_next", glyph = "›", enabled = index < count },
    }
end

-- A block is drawn when the model has it and its setting is on (the model leaves out a block that was off when it
-- was built; the setting also takes effect before the next build). `v` = the settings' values.
local function live_view(c, m, v)
    header(c, { title = m.header.title, sub = m.header.hp_text, time = m.header.time, ctls = { HIDE } })
    if m.damage and on(v.live_damage) then
        actor_block(c, "damage", m.damage.title, shown_rows(m.damage.rows, v.show_allies, v.live_other),
            m.damage.total, m.damage.per_sec)
    end
    if m.taken and on(v.live_taken) then
        local cols = c.native and columns(c, "enemies", m.taken.rows, m.taken.total) or nil
        section(c, "enemies", m.taken.title, m.taken.total, nil, cols)
        for _, row in ipairs(m.taken.rows) do
            local value = cols and cells_of(c, "enemies", row) or row.value
            bar(c, nil, C.enemy, row.fill, row.label, value, c.ink.enemy, nil, cols)
        end
    end
    if m.heal and on(v.live_heal) then
        actor_block(c, "heal", m.heal.title, shown_rows(m.heal.rows, true, v.live_other), m.heal.total,
            m.heal.per_sec)
    end
end

local function summary_view(c, m, v, state)
    local ctls = history_controls(state)
    ctls[#ctls + 1] = HIDE
    header(c, { title = m.title, lasted = m.time, ctls = ctls })
    if m.enemies and on(v.summary_enemies) and #m.enemies > 0 then
        section(c, "enemies", i18n.t("enemies"))
        enemy_lines(c, m.enemies)
    end
    -- the grey rows: the allies, then Other, each unless its switch is off. Without a visible ally the block has no
    -- "Allies" heading; Other then goes under the damage heading, which it gets itself when the party's block is not
    -- drawn. Their numbers stand in the columns of the party's.
    local grey = m.allies and shown_rows(m.allies.rows, v.summary_allies, v.summary_other) or {}
    local damage = m.damage and on(v.summary_damage) and #m.damage.rows > 0
    local cols
    if damage then
        cols = actor_block(c, "damage", m.damage.title, m.damage.rows, m.damage.total, nil, grey)
    end
    if #grey > 0 then
        if grey[1].kind == "ally" then
            section(c, "other", m.allies.title)
        elseif not damage then
            section(c, "damage", m.damage and m.damage.title or i18n.t("dealt"))
        end
        actor_bars(c, "allies", grey, cols or columns(c, "allies", grey))
    end
    local heal = m.heal and on(v.summary_heal) and shown_rows(m.heal.rows, true, v.summary_other) or {}
    if #heal > 0 then
        actor_block(c, "heal", m.heal.title, heal, m.heal.total)
    end
    if m.armor and on(v.summary_armor) and #m.armor > 0 then
        section(c, "other", i18n.t("armor"))
        number_lines(c, m.armor, c.ink.dim)
    end
end

-- Columns of the skill table. A column nobody has anything for (perfect hits) is left out.
local function detail_columns(c, d)
    local heads = { i18n.t("details_hits"), i18n.t("details_total"), i18n.t("details_max"), "%", i18n.t("details_perfect") }
    local fields = { "hits", "total", "max", "share", "perfect" }
    local cols = {}
    for i, field in ipairs(fields) do
        local width, used = text_width(c, heads[i], c.head_k), false
        for _, row in ipairs(d.rows) do
            local cell = row[field]
            if cell and cell ~= "" then
                used = true
                width = math.max(width, number_width(c, cell, c.number_k))
            end
        end
        if used or field ~= "perfect" then cols[#cols + 1] = { head = heads[i], field = field, width = width } end
    end
    return cols
end

-- One row of the table: `cells[i]` right-aligned in column i (drawn as numbers when `numbers`), the label takes what
-- is left. `back`: drawn under the row first, "band" (the headings) or a colour; when the game draws, a thin
-- bronze line under the headings and nothing behind a row.
local function table_row(c, cols, label, cells, color, numbers, back)
    local p = imgui.get_cursor_screen_pos()
    imgui.item_size({ p.x, p.y }, { p.x + c.w, p.y + c.line_h })
    if c.native then
        if back == "band" then c.dl:line(p.x, p.x + c.w, p.y + c.line_h) end
    elseif back == "band" then
        band(c, p.x, p.y, nil)
    elseif back then
        rect(c, p.x, p.y, p.x + c.w, p.y + c.line_h, back)
    end
    local ty = p.y + (c.line_h - c.text_h) / 2
    local right = p.x + c.w
    local k = numbers and c.number_k or c.head_k
    for i = #cols, 1, -1 do
        local cell = cells[i] or ""
        put(c, right - (numbers and number_width or text_width)(c, cell, k), ty, color, cell, numbers, k)
        right = right - cols[i].width - c.col_gap
    end
    local lx = p.x + c.text_lead
    put(c, lx, ty, numbers and c.ink.text or color, fit(c, label, right - lx))
    c.bottom = p.y + c.line_h
end

local function details_view(c, d)
    -- the columns and their headings, once per model
    local cols, heads = c.memo.cols, c.memo.heads
    if not cols then
        cols, heads = detail_columns(c, d), {}
        for i, col in ipairs(cols) do heads[i] = col.head end
        c.memo.cols, c.memo.heads = cols, heads
    end
    local numeric = 0
    for _, col in ipairs(cols) do numeric = numeric + col.width + c.col_gap end
    c.w = math.max(c.w, MIN_LABEL_WIDTH * c.scale + numeric)
    -- the line under the name in the character's colour, as thick as a bar (the game's look has its rule there)
    local known = PARTY[d.kind] or d.kind == "ally" or d.kind == "other"
    header(c, { lead = BACK, title = d.name, ctls = { HIDE }, line = known and row_color(d) or nil,
        line_t = known and c.bar_t or nil, member = PARTY[d.kind] and d or nil })
    -- the headings on a band, every second row faintly banded
    table_row(c, cols, "", heads, c.ink.heading, false, "band")
    for i, row in ipairs(d.rows) do
        local cells = {}
        for j, col in ipairs(cols) do cells[j] = row[col.field] end
        table_row(c, cols, row.label, cells, c.ink.value, true, i % 2 == 0 and C.even_row or nil)
    end
    if #d.extra > 0 then plain_line(c, "") end -- a gap before the extra lines
    number_lines(c, d.extra, c.ink.text)
end

-- With `halo`, behind the text, on the background layer (under every window, not clipped to this one). Drawn last, when
-- the size of the text is known. `origin` is where the text began.
local function backdrop(c, v, origin)
    if not v.halo then return end
    local get = imgui.get_background_draw_list
    local bg = type(get) == "function" and get() or nil
    if bg == nil then return end
    local x0, y0, x1, y1 = origin.x, origin.y, origin.x + c.w, c.bottom
    if c.native then
        local m = NATIVE.HALO * c.scale
        bg:back(x0 - m, y0 - m, x1 + m, y1 + m, v.opacity)
        return
    end
    -- layers of one translucent near-black, each a little larger and rounder: as dark as the opacity in the middle,
    -- fading out over the margin
    local margin = HALO_MARGIN * c.scale
    local a = 1 - (1 - math.min(0.95, v.opacity)) ^ (1 / HALO_LAYERS)
    local color = abgr(HALO_RGB, math.max(1, a * 255))
    for i = 1, HALO_LAYERS do
        local e = margin * i / HALO_LAYERS
        rect_on(bg, x0 - e, y0 - e, x1 + e, y1 + e, color, e * 1.5 + 2 * c.scale)
    end
end

-- What the state asks for: "details", "live", "summary" or nil (nothing to draw).
local function pick_view(state)
    local mode = state.mode
    if mode ~= "live" and mode ~= "summary" then return nil end
    if state.details then return "details" end
    if mode == "live" and state.live then return "live" end
    if mode == "summary" and state.summary then return "summary" end
    return nil
end

-- What the look of the game changes in a view's measures `c`.
local function native_look(c, v)
    local s = c.scale
    local ink = NATIVE_INK
    ink.text = SceneText.faded(HUD.text, Overlay.OPACITY)
    ink.value, ink.enemy = ink.text, SceneText.faded(C.enemy_label, Overlay.OPACITY)
    c.ink = ink
    c.number_k, c.time_k, c.sub_k = NATIVE.NUMBERS, NATIVE.TIME, NATIVE.SUB
    c.title_k, c.head_k = NATIVE.TITLE, NATIVE.HEADS
    c.header_h, c.title_px, c.gap = NATIVE.HEADER * s, c.px, NATIVE.HEADER_GAP * s
    c.line_h, c.indent, c.enemy_indent, c.text_lead = NATIVE.LINE * s, 0, NATIVE.ENEMY_INDENT * s, 0
    c.rule_out = NATIVE.RULE_OUT * s
    c.base_h = math.max(GAUGE.MIN_U * GAUGE.base.h, NATIVE.BAR * s * (v.bar_size or 1)) -- nil: an older load's
    c.gauge_h = c.base_h / GAUGE.base.h * GAUGE.HEIGHT
    c.bar_row_h = (NATIVE.BAR_TOP + NATIVE.ROW_END) * s + c.base_h
    c.lead, c.crest_out = c.bar_row_h * NATIVE.LEAD, c.bar_row_h * NATIVE.CREST_OUT
end

-- Returns the window's left, right and lower end: what is drawn and imgui's padding.
local function draw_view(view, state, v, interactive, actions, wp, started)
    local scale = Gfx.scale(v)
    local px = SceneText.hud_px(FONT_SIZE * scale)
    local step = math.max(1, round(px / 16))
    local taps, outlined = copies_for(v.shadow, step)
    local model = state[view]
    local memo = measure_at(model, px)
    local origin = imgui.get_cursor_screen_pos()
    local c = {
        scale = scale, interactive = interactive, actions = actions, started = started,
        dl = imgui.get_window_draw_list(),
        model = model, memo = memo, widths = memo.w, px = px, text_h = memo.text_h,
        w = WIDTH * scale, pad = PADDING * scale, gap = 4 * scale,
        btn_w = BUTTON_WIDTH * scale, col_gap = 10 * scale, section_gap = 6 * scale,
        header_h = HEADER_HEIGHT * scale, title_px = TITLE_SIZE * scale, indent = INDENT * scale,
        lead = INDENT * scale,        -- where a row's text starts
        taps = taps, outlined = outlined, outline = v.outline, step = step,
        line_t = math.max(1, round(scale)), line_gap = round(3 * scale),
        bar_t = math.max(1, round(v.bar_px * scale)), bar_gap = math.max(1, round(2 * scale)),
        band_h = BAND_HEIGHT * scale, mark_w = math.max(1, round(MARK_WIDTH * scale)), first_band = true,
        bottom = origin.y, native = Gfx.native(), live = view == "live", ink = INK, enemy_indent = ENEMY_INDENT * scale,
        number_k = 1, time_k = 1, sub_k = 1, title_k = 1, head_k = 1, -- text sizes against the rows' (native_look)
    }
    c.apart = c.native or view == "summary" -- a block's numbers are in columns, not joined
    c.text_lead = c.lead
    c.line_h = c.text_h + 6 * scale
    c.bar_row_h = c.text_h + c.bar_gap + c.bar_t + 1 + round(3 * scale)
    local function shadow_color(k)
        local a = 255 * math.min(1, v.shadow * k)
        return a >= 1 and abgr(SHADOW_RGB, a) or nil
    end
    c.track_shadow, c.line_shadow = shadow_color(0.6), shadow_color(0.8)
    if c.native then native_look(c, v) end
    if c.apart and view ~= "details" then keep_view(c, c.live and (state.fight or "live") or model) end

    if view == "details" then
        details_view(c, state.details)
    elseif view == "live" then
        live_view(c, state.live, v)
    else
        summary_view(c, state.summary, v, state)
    end
    if type(state.notice) == "string" and state.notice ~= "" then plain_line(c, state.notice) end
    backdrop(c, v, origin)
    local side = math.max(origin.x - wp.x, c.rule_out or 0)
    return origin.x - side, origin.x + c.w + side, c.bottom + origin.y - wp.y
end

-- Puts the window, before it begins, where the settings say when they say another place than it was last put or left at
-- for them (first frame, a change in the menu, a drag the settings refused), or where keep_inside wants it; with `at`
-- there, whenever that is another place than the last time, and when it is no more, back where it stood.
local function place_window(v, at)
    local x, y = st.to_x, st.to_y
    st.to_x, st.to_y = nil, nil
    -- imgui keeps it where it is in the game's window: when the picture goes elsewhere in that, it is put anew
    local cx, cy = Gfx.corner()
    if cx ~= st.corner_x or cy ~= st.corner_y then
        st.corner_x, st.corner_y, st.at = cx, cy, nil
        x, y = x or st.x, y or st.y
    end
    if at ~= nil then
        st.stood = st.stood or { x = x or st.x, y = y or st.y }
        x, y = nil, nil
        if st.at == nil or st.at.x ~= at.x or st.at.y ~= at.y then
            st.at = { x = at.x, y = at.y }
            x, y = at.x, at.y
        end
    else
        if st.stood ~= nil then
            x, y, st.let_go = st.stood.x, st.stood.y, true
        elseif st.let_go then
            x, y = x or st.x, y or st.y -- imgui takes it along with the mouse until the button is up
        end
        st.at, st.stood = nil, nil
    end
    if at == nil and (st.for_x ~= v.window_x or st.for_y ~= v.window_y) then
        st.for_x, st.for_y = v.window_x, v.window_y
        x, y = v.window_x, v.window_y
    end
    if x == nil then return end
    imgui.set_next_window_pos({ x, y }, COND_ALWAYS, { 0, 0 })
    st.x, st.y, st.dragging = x, y, false
end

function Overlay.inside(x, y, left, right, down)
    local x0, y0, x1, y1 = Gfx.room()
    if x0 == nil then return x, y end
    return math.max(math.ceil(x0 + left), math.min(x, math.floor(x1 - right))),
        math.max(y0, math.min(y, math.floor(y1 - down)))
end

-- The settings' place is looked at once when the room gets known and whenever it changes, as soon as the window is
-- drawn (`w`, `h`: its size) and no drag goes on: the next frame has it where all of it is in the room. Not while the
-- player moves it, but after that.
local function keep_inside(v, w, h, held)
    local x0, y0, x1, y1 = Gfx.room()
    if x0 ~= nil and (x0 ~= st.x0 or y0 ~= st.y0 or x1 ~= st.x1 or y1 ~= st.y1) then
        st.x0, st.y0, st.x1, st.y1, st.look = x0, y0, x1, y1, true
    end
    if not st.look or x0 == nil or held or st.dragging or st.at ~= nil then return end
    st.look = false
    local x, y = Overlay.inside(v.window_x, v.window_y, 0, w, h)
    if x ~= st.x or y ~= st.y then st.to_x, st.to_y = x, y end
end

-- Follows the player's drag, reported once, when the button goes up; the place he leaves the window at is not looked at
-- (keep_inside), but for the left and the upper edge, and for all of them with black beside the picture. Returns the
-- window's position and whether the button is held.
local function follow_drag(actions, interactive)
    local wp = imgui.get_window_pos()
    local held = interactive and imgui.is_mouse_down(0)
    if st.let_go then
        st.let_go = held
    elseif held then
        if math.abs(wp.x - st.x) >= 1 or math.abs(wp.y - st.y) >= 1 then st.dragging = true end
    elseif st.dragging then
        st.dragging = false
        st.x, st.y = math.floor(wp.x + 0.5), math.floor(wp.y + 0.5)
        if st.at ~= nil then
            st.at.x, st.at.y = st.x, st.y
        else
            local x, y = math.max(0, st.x), math.max(0, st.y)
            if Gfx.corner() ~= nil and st.right ~= nil then
                x, y = Overlay.inside(st.x, st.y, st.left, st.right, st.down)
            end
            if x ~= st.x or y ~= st.y then st.x, st.y, st.to_x, st.to_y = x, y, x, y end
            st.look, st.for_x, st.for_y = false, st.x, st.y
        end
        actions.moved = { x = st.x, y = st.y }
    end
    return wp, held
end

-- The imgui part of a frame. Notes in `started` what it has begun (`fonts`: the font sizes pushed), so the caller
-- can end it again if anything raises half way.
local function draw_window(state, settings, actions, started)
    local view = pick_view(state)
    if not view then return end
    local v = settings.values
    local interactive = reframework:is_drawing_ui()
    if epoch ~= Gfx.epoch() then forget_epoch() end

    place_window(v, state.at)
    -- no border either; Begin reads the colour, so it can be popped right after it
    imgui.push_style_color(COL_BORDER, 0)
    started.colour = true
    imgui.begin_window("DD2DamageMeter overlay", nil, interactive and WINDOW_FLAGS or (WINDOW_FLAGS | CLICK_THROUGH_FLAGS))
    started.window = true
    imgui.pop_style_color(1)
    started.colour = false
    local wp, held = follow_drag(actions, interactive)
    imgui.push_font_size(SceneText.hud_px(FONT_SIZE * Gfx.scale(v)))
    started.fonts = 1
    local left, right, bottom = draw_view(view, state, v, interactive and st.at == nil, actions, wp, started)
    st.left, st.right, st.down = math.max(0, wp.x - left), right - wp.x, bottom - wp.y
    keep_inside(v, st.right, st.down, held)
end

function Overlay.place(settings)
    local v = settings.values
    if st.for_x ~= v.window_x or st.for_y ~= v.window_y then return v.window_x, v.window_y end
    local at = st.stood or st
    return at.x, at.y
end

function Overlay.mouse()
    return reframework:is_drawing_ui() and imgui.is_mouse_down(0), st.dragging == true
end

function Overlay.extent()
    return st.left, st.right, st.down
end

function Overlay.draw(state, settings)
    local actions = { history = 0, hide = false, back = false }
    local started = { fonts = 0 }
    local ok, err = pcall(draw_window, state, settings, actions, started)
    -- end what was begun, innermost first; a failing end must not hide the first error
    for _ = 1, started.fonts do pcall(imgui.pop_font_size) end
    if started.colour then pcall(imgui.pop_style_color, 1) end
    if started.window then pcall(imgui.end_window) end
    return actions, (not ok) and tostring(err) or nil
end

return Overlay
