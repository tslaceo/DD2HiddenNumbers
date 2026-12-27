-- The meter window: draws the display models (view.lua) over the game's picture and reports what the player did with
-- it. No game logic and no texts of its own: every string comes from the models or from i18n. The game draws it
-- (ui/gfx.lua), each text once, in its own font, in the white and the soft shade of its pawns' speech, but no more
-- opaque than SceneText.OPACITY, the blocks' titles and the enemies' diamonds too; the bars, the crests and the lines
-- are whole; there is no window background. A header with a larger title and the game's ornamental rule under it;
-- blocks, each with a title in a colour of its own (TITLES) and its total at the right; a row for each character, the
-- name on the left, the numbers on the right, the game's bar under them. An unseen window of imgui's lies over it, by
-- which the mouse is read: the rows are buttons, and it can be dragged, while the REFramework menu is open.
-- A party member's row starts with the crest of their vocation, as high as the row, and its bar has the vocation's
-- colour (a second or third member of the same vocation a lighter or darker shade of it), in the damage to the party
-- the enemies'; allies and Other have colours of their own, no crest, and keep to the same line. With `halo` there is
-- the game's own soft dark backdrop behind it all, as dark as `opacity`.
--
-- A block of the live window or the summary is drawn when its model has it and its switch in the settings is on
-- (live_damage, live_taken, live_heal, summary_enemies, summary_damage, summary_heal, summary_armor); the rows of the
-- allies and of Other follow show_allies / live_other in the live window and summary_allies / summary_other in the
-- summary.
-- Every number has a column of its own. Those that change do not move: their digits have cells of one width, and the
-- totals, the rates and the percents, the titles' too, stand in three columns that all the blocks of the view share, a
-- block without such a number leaving its place empty. Each is as wide as its widest number in this fight, the rates'
-- with room for four digits from the start; one whose numbers have been narrower for SHRINK_AFTER s becomes as wide as
-- they were in that time. The rate and the percent are shown anew at most every SLOW_EVERY s, the total and the bar at
-- once. The summary's enemies and the armor are lines of a name and two facts (fact_line), the armor's in the columns
-- of the totals and the percents. Where a line has no room for all of it the name is cut.
--
-- The window stands at window_x, window_y once the player has put it there (Settings: `placed`); until then at the
-- right of the picture, by its size and that of the meter alone, whatever comes and goes in a fight (HOME), and it
-- follows both. When the size of the game's picture (Gfx.display) gets known or changes and part of the window would be
-- out of it there, it is put where all of it is seen (as far as it fits); the settings keep the place, and in a picture
-- that is large enough the window is back there. Where the player drags or sets it, it stays, but not over the left or
-- the upper edge, and with black beside the picture over none: then the place at the edge is its place. While he moves
-- it by the keys (state.at, main/move_meter.lua) it stands there and nowhere else, and the mouse can take it anywhere:
-- it has no buttons then. After that it is where the settings say, or, when they say what they said, where it stood; a
-- mouse that still holds it then has no hold on it until the button was up.
-- A character's details can be wider and higher than the meter: where a part of them would be out of the picture they
-- are drawn as far to the left and up as it takes, and after them the meter is where it stood.
-- Its sizes follow the display (full_size): on one smaller than 1920 x 1080 all of it is smaller, by a fifth at most. On
-- a display lower than FULL_H a size above 100 % is no larger than all of the window has room for (scale_of).
--
-- Overlay.draw(state, settings) -> actions, err
--   state   = { mode = "live"|"summary"|"hidden", live, fight, summary, details, history_index, history_count,
--             notice, at, any_height }  (fight: any value that tells the fight of `live` from the one before;
--             history_index 1 = the newest fight; notice: nil or a text drawn as one dim line under the view, e.g. the
--             self-check's missing game methods; at: nil or { x, y }, the window's place in place of the settings';
--             any_height: it is as large as the settings say also where the display is too low for it)
--   actions = { select_actor = key|nil, history = -1|0|1, hide = boolean, back = boolean,
--               moved = { x = number, y = number }|nil }
--             history is the change of history_index (-1 towards the newest); back asks to leave the
--             details; moved is reported once, when a drag of the window ends.
--   err     = nil, or the message of an error caught while drawing. draw never raises:
--             whatever it had started (window, colour) is ended again, and the
--             actions gathered up to the failure are returned.
-- Overlay.place(settings) -> x, y: where the window of a fight stands, or will as soon as it is drawn; not where
-- state.at has it, or a character's details that had no room there.
-- Overlay.inside(x, y, left, right, down) -> x, y: the place nearest to (x, y) where all of the window is in the
-- picture, as far as it fits; what is seen of it reaches `left` to the left of its place, `right` to the right and
-- `down` below.
-- Overlay.mouse() -> down, dragged: whether the mouse's button is down now (it counts only while the REFramework menu
-- is open), and whether a drag of the window is not told yet (actions.moved, in the frame it is let go).
-- Overlay.extent() -> left, right, down, x, y | nil: how far what was drawn last reaches from the window's place to
-- each side (left: 0 or more), and that place, also while the mouse has the window; nil before anything was drawn.
-- Overlay.measure(state, settings) -> left, right, down | nil, nil, nil, err: the same of what draw would draw for this
-- `state` now: laid out by the same code, in an unseen window of its own, and nothing of it drawn. What is drawn knows
-- nothing of it, nor does one measured after it in the same frame. On a low display a large one takes a few calls to
-- come to its size, as the window takes a few frames. nil where there is nothing to draw, or with the message of an
-- error. Never raises.
-- Overlay.WIDTH: the width of the window's content at meter_size 1 on a display of 1920 x 1080 (imgui's padding comes
-- on each side; the details of a character can be wider).
-- Overlay.COLORS = { vocation = { colour by app.Character.JobEnum }, unknown, ally, other, enemy, enemy_label }   ImU32
-- Overlay.shade(color, rank), Overlay.brightness(rank): the shade of a vocation's colour for the rank-th party member
-- of it, and how bright his bar is.
local i18n = require("DD2DamageMeter/i18n")
local Gfx = require("DD2DamageMeter/ui/gfx")
local SceneText = require("DD2DamageMeter/ui/scene_text")
local Skin = require("DD2DamageMeter/native/skin")
local imgui = Gfx.imgui
local GAUGE, BACKDROP = Skin.GAUGE, Skin.BACKDROP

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

-- imgui paints nothing of it: the window is there for the mouse alone.
local WINDOW_FLAGS = WIN_NO_TITLE_BAR | WIN_NO_RESIZE | WIN_NO_SCROLLBAR | WIN_NO_SCROLL_WITH_MOUSE
    | WIN_NO_COLLAPSE | WIN_ALWAYS_AUTO_RESIZE | WIN_NO_BACKGROUND | WIN_NO_SAVED_SETTINGS
    | WIN_NO_FOCUS_ON_APPEARING | WIN_NO_BRING_TO_FRONT_ON_FOCUS
-- With the REFramework menu closed the window is only a picture: the mouse and the keyboard
-- go straight to the game.
local CLICK_THROUGH_FLAGS = WIN_NO_MOUSE_INPUTS | WIN_NO_NAV

-- The meter is drawn this many times the sizes below, which are in px, × `meter_size` × what 100 % is on the display.
local LARGER = 1.25
local FULL_W, FULL_H = 1920, 1080 -- the display they are given for;
local SMALLEST = 0.8        -- 100 % on a smaller one, at least: there LARGER is undone, smaller texts could not be read;
local FREE = 40             -- on a lower one what a large meter leaves of it, over and under
-- Where a meter that no player has moved stands, on 1920 x 1080; on another display as much larger or smaller as the
-- game's HUD: its right end is `side` from the picture's, however large it is, so that a larger one grows to the left;
-- its top is at `top`, under the game's lines of experience, but higher where the largest meter, with a row for each of
-- four in every block of the summary, would end less than `under` over the picture's lower edge, and at least `over`
-- from the upper one. That meter is `high` px × its size (LARGER is in it) and `gaps` px that no size changes, imgui's
-- between its lines and around them; meter_place_test.lua holds them against ExampleFight.largest.
local HOME = { side = 20, top = 310, over = 20, under = 10, high = 663.25, gaps = 96 }
local PAD = 8               -- what imgui leaves free at a window's sides, until one was seen
local FONT_SIZE = 14        -- the rows' names
local WIDTH = 340
Overlay.WIDTH = LARGER * WIDTH
local STYLE = "scene"       -- how its texts are drawn (native/skin.lua)
-- The other texts' sizes against the rows' names.
local TITLE_K, SUB_K, TIME_K, NUMBERS_K, HEADS_K = 16 / FONT_SIZE, 0.88, 0.96, 0.92, 0.84
local BUTTON_WIDTH = 20
local PADDING = 6           -- between a name and its numbers, at least
local MIN_LABEL_WIDTH = 170 -- the details: the column of the skills' names,
local DETAIL_GAP = 10       -- and between two columns
local HEADER = 20           -- the header's height
local HEADER_GAP = 8        -- between its title, HP and time
local RULE, RULE_OUT = 8.3, 10 -- the ornamental rule's height, and how far it reaches past the rows on both sides
local FIRST, ABOVE, BELOW = 11.4, 13.9, 13.9 -- from a block title's middle up (the first block's, another's) and down
local NAME = 9.4            -- from a row's top down to the middle of its name
local BAR_TOP, ROW_END = 20, 4.2 -- from a row's top to its bar, and under the bar
local BAR = 7.5             -- the height of the bar's dark base, × the setting bar_size
local CREST_OUT = 1 / 9     -- of the crest's size: the empty edge of its picture, left of the rows
local LEAD = 56 / 54        -- of a row's height: where its name and bar start
local LINE = 20             -- a line of text without a bar
local ENEMY_INDENT = 13     -- a summary enemy's name, after its diamond
local DIAMOND = 3.5         -- half the width of that
local NOTICE_GAP = 6        -- over the notice
local HALO = 10             -- how far the backdrop goes past the rows
local COLUMN_GAP = 12       -- between two columns of numbers: more than the spaces in a number
local LIT = 0.6             -- the selection light under the mouse
local SLOW_EVERY = 0.5      -- s: how often a rate and a percent are shown anew
local SHRINK_AFTER = 10     -- s: how long a column's numbers are narrower before it is

-- ImU32 colours are 0xAABBGGRR; `abgr` takes the usual 0xRRGGBB and an alpha of 0..255.
local function abgr(rgb, alpha)
    alpha = math.max(0, math.min(255, math.floor(alpha + 0.5)))
    local r, g, b = (rgb >> 16) & 0xFF, (rgb >> 8) & 0xFF, rgb & 0xFF
    return (alpha << 24) | (b << 16) | (g << 8) | r
end

local function round(v)
    return math.floor(v + 0.5)
end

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
    enemy = abgr(0x8F367F, 255),   -- the damage to the party: the pinkish purple of the game's enemy health bars
    enemy_label = abgr(0xE6B4DC, 255), -- the same, light: the enemies' titles (the journal's too) and diamonds
}
local C = Overlay.COLORS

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

-- How bright (0..1) the bar of the n-th party member of one vocation is: the game's bar brings every colour to the same
-- brightness, and the darker shade would be the colour itself; a lighter one is paler there too.
function Overlay.brightness(rank)
    return 1 + math.min(0, SHADES[((math.tointeger(rank) or 1) - 1) % #SHADES + 1])
end

local PARTY = { player = true, pawn = true }

-- The bar of a character's row in `block`: its colour and how bright it is (nil: as any). Of a party member it is the
-- vocation's, in the shade the model gives it (`row.shade`, which member of that vocation it is in the fight).
local function row_color(block, row)
    if block == "taken" then return C.enemy end
    if PARTY[row.kind] then
        return Overlay.shade(C.vocation[row.job] or C.unknown, row.shade), Overlay.brightness(row.shade)
    end
    return row.kind == "ally" and C.ally or C.other
end

local HUD = SceneText.HUD
-- The blocks' titles: the damage and the healing apart at a glance, the damage to the party and the summary's enemies
-- in the enemies' light purple. The Trickster's purple has nearly the same hue: that bar is told apart by the block it
-- stands in.
local TITLES = { damage = abgr(0xE8896A, 255), heal = abgr(0x86D99A, 255), taken = C.enemy_label,
    enemies = C.enemy_label, other = HUD.label }

-- The texts' colours: the names' (the enemies' too) and the numbers', a dimmer one, a table's headings'.
local INK = { text = HUD.text, value = HUD.text, dim = HUD.dim, heading = HUD.heading }

-- What the controls of the header do.
local CLICK = {
    history_prev = function(a) a.history = -1 end,
    history_next = function(a) a.history = 1 end,
    hide = function(a) a.hide = true end,
    back = function(a) a.back = true end,
}
local HIDE = { id = "hide", glyph = "×" }
local BACK = { id = "back", glyph = "‹" }

-- Where the window is, for which place of the settings or by default (st.for_x, st.for_y), and whether a drag is under
-- way (place_window, follow_drag, keep_inside), how large what is in it is and where that was (Overlay.extent) and how
-- high each view was when it was drawn last (st.high) and when it was only measured (st.high_measured), in px by its
-- scale, and while the player moves it which place was asked for last (st.at) and where it stood before (st.stood), and
-- after that whether the mouse may still hold it (st.let_go); while a character's details had no room there, where it
-- stood before them (st.back);
-- what was measured of each model drawn (weak keys, so a model that is gone takes its widths with it) and Gfx.epoch()
-- as of that; what is kept of a view from one frame to the next (keep_view).
local st
local measured
local epoch
local kept

-- A glyph's width learned late: what was measured may be wrong now. The columns stay as wide as they are, or the
-- numbers would jump in the middle of a fight: one too narrow by the new widths grows at once, one too wide shrinks as
-- any does.
local function forget_epoch()
    measured = setmetatable({}, { __mode = "k" })
    epoch = Gfx.epoch()
end

function Overlay.reset()
    st = { x = nil, y = nil, dragging = false, look = false, high = {}, high_measured = {} }
    kept = {}
    forget_epoch()
end
Overlay.reset()

-- What is measured of a model at the font size `px`, once: the window draws one model for many frames. { rate = the
-- least width of a column of rates, cols, heads = the details' columns and their headings }, each once it is known.
local function measure_at(model, px)
    local sizes = measured[model]
    if not sizes then
        sizes = {}
        measured[model] = sizes
    end
    local memo = sizes[px]
    if not memo then
        memo = {}
        sizes[px] = memo
    end
    return memo
end

-- The width of `text` at `k` (1 by default) × the rows' size, as `put` draws it: its glyphs are not exactly as much
-- smaller as the size is.
local function text_width(c, text, k)
    return Gfx.text_width(text, c.px * (k or 1), STYLE)
end

-- The same of a number, as `put` draws one.
local function number_width(c, text, k)
    return Gfx.number_width(text, c.px * (k or 1), STYLE)
end

-- `text` at `k` (1 by default) × the rows' size, on the lower line of a text of that size at (x, y); a number's digits
-- in cells of one width. Every text of the meter goes through here, its colour as SceneText.seen has it. Nothing for an
-- empty or missing text.
local function put(c, x, y, color, text, number, k)
    if not text or text == "" then return end
    local px = c.px * (k or 1)
    color = SceneText.seen(color)
    y = y + SceneText.on_line(c.px, px)
    if number then return c.dl:number(x, y, color, text, px, STYLE) end
    c.dl:text(x, y, color, text, px, STYLE)
end

-- `text` cut on a character boundary and ended with ".." so that it is at most `max_w` wide. One drawn at k × the rows'
-- size is fitted with `max_w / k`: its width goes with its size.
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

-- Columns: the totals, the rates and the percents.

-- Before a frame of the live view or a summary, whose numbers are those `of` a fight or a model: another one's widths
-- are forgotten, and of the live view the rates and percents shown, SLOW_EVERY s after they were taken.
local function keep_view(c, of)
    local now = Gfx.clock()
    if kept.of ~= of or kept.px ~= c.px then
        kept = { of = of, px = c.px, slow = {}, taken_at = now }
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

local WIDEST = {} -- the widest number of each of the three columns: filled anew for each view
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

-- The widths of the three columns that `blocks`, all of the view that are on the screen, have in common, 0 for one that
-- nobody has a number for; a block = { id, rows, total, per_sec (its title's two, nil: none) }. A column grows with its
-- numbers at once. When they have all been narrower for SHRINK_AFTER s (cols.at: since when) it shrinks in one step, to
-- the widest they were in that time (cols.since): an opening blow's huge rate does not take the names' room for a whole
-- fight, and a block that comes or goes for a moment moves nothing.
local function columns(c, blocks)
    local cols, now = kept.cols, Gfx.clock()
    if not cols then
        cols = { 0, 0, 0, at = { now, now, now }, since = { 0, 0, 0 } }
        kept.cols = cols
    end
    WIDEST[1], WIDEST[2], WIDEST[3] = 0, 0, 0
    for _, b in ipairs(blocks) do
        HEAD.value, HEAD.per_sec = b.total, b.per_sec
        widen(c, b.id, HEAD, 1)
        for _, row in ipairs(b.rows) do widen(c, b.id, row, NUMBERS_K) end
    end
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

-- The row `row` of the model with its bar, in `block`: under the mouse the menus' selection light; the crest of a party
-- member; the name, at the right the row's numbers in the columns `cols`, a little smaller; under them the game's bar in
-- the row's colour. With an `id` and the REFramework menu open the row is a button (all of it, the bar too); returns
-- true when it was clicked.
local function bar(c, block, id, row, cols)
    local p = imgui.get_cursor_screen_pos()
    local x, y, h, dl = p.x, p.y, c.bar_row_h, c.dl
    local x1 = x + c.w
    local clicked, hovered = false, false
    if id and c.interactive then
        clicked = imgui.invisible_button(id, { c.w, h })
        hovered = imgui.is_item_hovered()
    else
        imgui.item_size({ x, y }, { x1, y + h })
    end
    local ty = y + NAME * c.scale - SceneText.MIDDLE * c.px
    if hovered then dl:select(x, y, x1, y + h, LIT) end
    if PARTY[row.kind] then dl:crest(row.job, x - c.crest_out, y, h) end
    put(c, x + c.lead, ty, c.ink.text, fit(c, row.name or "", c.w - columns_width(c, cols) - c.lead - c.pad))
    put_columns(c, x1, ty, cells_of(c, block, row), cols, c.ink.value, NUMBERS_K)
    local color, bright = row_color(block, row)
    -- its dark base, about the middle of the height asked, is what stands under the name
    dl:gauge(x + c.lead, y + BAR_TOP * c.scale + (c.base_h - c.gauge_h) / 2, math.max(0, c.w - c.lead), c.gauge_h,
        math.max(0, math.min(1, row.fill or 0)), color, nil, bright)
    c.bottom = y + h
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

-- The rows of characters of a block, in the columns `cols`. A click on a row selects that character; the Other row has
-- nobody behind it, so it is no button.
local function actor_bars(c, block, rows, cols)
    for _, row in ipairs(rows) do
        local id = row.key and row.kind ~= "other" and (block .. ":" .. row.key)
        if bar(c, block, id, row, cols) then c.actions.select_actor = row.key end
    end
end

-- The title over a block (`block`: a key of TITLES), in the block's colour, its total and its rate in the columns
-- `cols` (nil for a title without numbers).
local function section(c, block, title, total, per_sec, cols)
    local p = imgui.get_cursor_screen_pos()
    local above = (c.first_block and FIRST or ABOVE) * c.scale
    c.first_block = false
    local h = above + BELOW * c.scale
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

-- A dim line of its own, after a gap: the notice; "" for the gap alone.
local function plain_line(c, text)
    local p = imgui.get_cursor_screen_pos()
    local gap = NOTICE_GAP * c.scale
    local h = gap + c.px
    imgui.item_size({ p.x, p.y }, { p.x + c.w, p.y + h })
    put(c, p.x, p.y + gap, c.ink.dim, fit(c, text, c.w))
    c.bottom = p.y + h
end

-- A block of characters, `b` as `columns` takes it, with its `title`: that with its total and rate, the rows.
local function actor_block(c, b, cols)
    section(c, b.id, b.title, b.total, b.per_sec, cols)
    actor_bars(c, b.id, b.rows, cols)
end

-- How far from a line's right end the column before the last one ends: past the widest `field` of the rows, which is
-- the last one; 0 when none has it.
local function last_column(c, rows, field)
    local w = 0
    for _, row in ipairs(rows) do w = math.max(w, number_width(c, row[field] or "", NUMBERS_K)) end
    return w > 0 and w + COLUMN_GAP * c.scale or 0
end

-- A line without a bar: a name `lead` from the left with how many there are of it ("×23" | nil), which stays when the
-- name is cut, and two facts, each with its right end in its column. ink = the colours of the three. Returns where the
-- line begins and its middle's height.
local function fact_line(c, lead, name, times, first, second, last, ink)
    local p = imgui.get_cursor_screen_pos()
    imgui.item_size({ p.x, p.y }, { p.x + c.w, p.y + c.line_h })
    local ty, right = p.y + (c.line_h - c.px) / 2, p.x + c.w
    times = times and " " .. times or ""
    local first_x = c.w - last - number_width(c, first or "", NUMBERS_K)
    put(c, p.x + lead, ty, ink[1], fit(c, name, first_x - c.pad - lead - text_width(c, times)) .. times)
    put(c, p.x + first_x, ty, ink[2], first, true, NUMBERS_K)
    put(c, right - number_width(c, second or "", NUMBERS_K), ty, ink[3], second, true, NUMBERS_K)
    c.bottom = p.y + c.line_h
    return p.x, p.y + c.line_h / 2
end

-- The armor's lines, or the ones under a character's skills: the label in `color`, the number, the share. `last`: how
-- far from the right end the numbers end.
local function number_lines(c, rows, color, last)
    local ink = { color, c.ink.value, c.ink.value }
    for _, row in ipairs(rows) do fact_line(c, 0, row.label, nil, row.value, row.share, last, ink) end
end

-- Positions handed to the draw list: filled anew for each call (the binding copies them), never a new table.
local TOP, RIGHT, BOTTOM, LEFT = { 0, 0 }, { 0, 0 }, { 0, 0 }, { 0, 0 }

-- An enemy's diamond centred at (cx, cy), `r` from its centre to each corner, in the enemies' light purple, as opaque
-- as his name; only its outline once killed.
local function diamond(c, cx, cy, r, hollow)
    local color = SceneText.seen(C.enemy_label)
    if not hollow then return SceneText.diamond(c.dl, cx, cy, r, color) end
    TOP[1], TOP[2], RIGHT[1], RIGHT[2] = cx, cy - r, cx + r, cy
    BOTTOM[1], BOTTOM[2], LEFT[1], LEFT[2] = cx, cy + r, cx - r, cy
    c.dl:add_quad(TOP, RIGHT, BOTTOM, LEFT, color, math.max(1, round(c.px / 16)))
end

-- The summary's enemies: a diamond, the name, the full HP, dim, and what became of them.
local function enemy_lines(c, rows)
    local lead, last = ENEMY_INDENT * c.scale, last_column(c, rows, "status")
    local ink, r = { c.ink.text, c.ink.dim, c.ink.value }, DIAMOND * c.scale
    for _, e in ipairs(rows) do
        local x, middle = fact_line(c, lead, e.name, e.times, e.hp, e.status, last, ink)
        diamond(c, x + r, middle, r, e.killed == true)
    end
end

-- A square button of the header row at (x, y); a disabled one is only a dim glyph.
local function glyph_button(c, ctl, x, y)
    local gx = x + (c.btn_w - text_width(c, ctl.glyph)) / 2
    local gy = y + (c.header_h - c.px) / 2
    if ctl.enabled == false then
        put(c, gx, gy, c.ink.dim, ctl.glyph)
        return
    end
    imgui.set_cursor_screen_pos({ x, y })
    local clicked = imgui.invisible_button(ctl.id, { c.btn_w, c.header_h })
    if imgui.is_item_hovered() then c.dl:select(x, y, x + c.btn_w, y + c.header_h, LIT) end
    put(c, gx, gy, c.ink.text, ctl.glyph)
    if clicked then CLICK[ctl.id](c.actions) end
end

-- The game's ornamental rule under the header.
local function header_rule(c)
    local p = imgui.get_cursor_screen_pos()
    local h, out = RULE * c.scale, RULE_OUT * c.scale
    imgui.item_size({ p.x, p.y }, { p.x + c.w, p.y + h })
    c.dl:rule(p.x - out, p.x + c.w + out, p.y + h / 2, h)
    c.bottom = p.y + h
end

-- The header line: optional back button, the crest of the party member `o.member` whose details these are, a larger
-- title with an optional `sub` text, the time and the controls (buttons only while the REFramework menu is open) at the
-- right edge, all of them smaller than the rows' names, in the dimmer white; then the rule under it. `o.lasted`: the
-- time as the `sub` text, as light as the title.
local function header(c, o)
    local p = imgui.get_cursor_screen_pos()
    local x0, y0, x1 = p.x, p.y, p.x + c.w
    local hh, gap = c.header_h, HEADER_GAP * c.scale
    -- the title is in the middle of the header, the others on its lower line
    local title_px = TITLE_K * c.px
    local ty = y0 + (hh - title_px) / 2 + SceneText.on_line(title_px, c.px)
    local right = x1
    for i = #o.ctls, 1, -1 do
        local ctl = o.ctls[i]
        if ctl.text then
            right = right - number_width(c, ctl.text, TIME_K)
            put(c, right, ty, c.ink.dim, ctl.text, true, TIME_K)
            right = right - gap
        elseif c.interactive then
            right = right - c.btn_w
            glyph_button(c, ctl, right, y0)
        end
    end
    if o.time then
        right = right - number_width(c, o.time, TIME_K)
        put(c, right, ty, c.ink.dim, o.time, true, TIME_K)
        right = right - gap
    end
    local left = x0
    if o.lead and c.interactive then
        glyph_button(c, o.lead, x0, y0)
        left = x0 + c.btn_w
    end
    if o.member then
        c.dl:crest(o.member.job, left, y0, hh)
        left = left + hh + gap / 2
    end
    local title, sub, sub_k = o.title, o.sub or o.lasted, o.lasted and TIME_K or SUB_K
    local room = right - left
    local sub_w = sub and sub ~= "" and number_width(c, sub, sub_k) or nil
    local sub_x
    if sub_w and room - sub_w - gap >= room * 0.4 then
        title = fit(c, title, (room - sub_w - gap) / TITLE_K)
        sub_x = left + text_width(c, title, TITLE_K) + gap
    else
        title = fit(c, title, room / TITLE_K)
    end
    put(c, left, ty, c.ink.text, title, false, TITLE_K)
    if sub_x then put(c, sub_x, ty, o.lasted and c.ink.value or HUD.faint, sub, true, sub_k) end
    -- the buttons moved the cursor: put it back and take the row's space
    imgui.set_cursor_screen_pos({ x0, y0 })
    imgui.item_size({ x0, y0 }, { x1, y0 + hh })
    c.bottom = y0 + hh
    header_rule(c)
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

-- A block of the model `m` as `columns` and `actor_block` take it, with these of its rows.
local function block_of(id, m, rows)
    return { id = id, title = m.title, rows = rows, total = m.total, per_sec = m.per_sec }
end

-- A block is drawn when the model has it and its setting is on (the model leaves out a block that was off when it
-- was built; the setting also takes effect before the next build). `v` = the settings' values.
local function live_view(c, m, v)
    header(c, { title = m.header.title, sub = m.header.hp_text, time = m.header.time, ctls = { HIDE } })
    local blocks = {}
    if m.damage and on(v.live_damage) then
        blocks[1] = block_of("damage", m.damage, shown_rows(m.damage.rows, v.show_allies, v.live_other))
    end
    if m.taken and on(v.live_taken) then
        blocks[#blocks + 1] = block_of("taken", m.taken, m.taken.rows)
    end
    if m.heal and on(v.live_heal) then
        blocks[#blocks + 1] = block_of("heal", m.heal, shown_rows(m.heal.rows, true, v.live_other))
    end
    local cols = columns(c, blocks)
    for _, b in ipairs(blocks) do actor_block(c, b, cols) end
end

local function summary_view(c, m, v, state)
    local ctls = history_controls(state)
    ctls[#ctls + 1] = HIDE
    header(c, { title = m.title, lasted = m.time, ctls = ctls })
    if m.enemies and on(v.summary_enemies) and #m.enemies > 0 then
        section(c, "enemies", i18n.t("enemies"))
        enemy_lines(c, m.enemies)
    end
    local damage = m.damage and on(v.summary_damage) and #m.damage.rows > 0
        and block_of("damage", m.damage, m.damage.rows)
    -- the grey rows: the allies, then Other, each unless its switch is off. Without a visible ally the block has no
    -- "Allies" heading; Other then goes under the damage heading, which it gets itself when the party's block is not
    -- drawn.
    local grey = m.allies and shown_rows(m.allies.rows, v.summary_allies, v.summary_other) or {}
    local healed = m.heal and on(v.summary_heal) and shown_rows(m.heal.rows, true, v.summary_other) or {}
    local heal = #healed > 0 and block_of("heal", m.heal, healed)
    local armor = on(v.summary_armor) and m.armor or {}
    local blocks = { { id = "allies", rows = grey }, { id = "armor", rows = armor } }
    blocks[#blocks + 1] = damage or nil
    blocks[#blocks + 1] = heal or nil
    local cols = columns(c, blocks)
    if damage then actor_block(c, damage, cols) end
    if #grey > 0 then
        if grey[1].kind == "ally" then
            section(c, "other", m.allies.title)
        elseif not damage then
            section(c, "damage", m.damage and m.damage.title or i18n.t("setting_section_damage"))
        end
        actor_bars(c, "allies", grey, cols)
    end
    if heal then actor_block(c, heal, cols) end
    if #armor > 0 then
        section(c, "other", i18n.t("armor"))
        number_lines(c, armor, c.ink.dim, columns_width(c, cols) - cols[1])
    end
end

-- Columns of the skill table. A column nobody has anything for (perfect hits) is left out.
local function detail_columns(c, d)
    local heads = { i18n.t("details_hits"), i18n.t("details_total"), i18n.t("details_max"), "%",
        i18n.t("details_perfect") }
    local fields = { "hits", "total", "max", "share", "perfect" }
    local cols = {}
    for i, field in ipairs(fields) do
        local width, used = text_width(c, heads[i], HEADS_K), false
        for _, row in ipairs(d.rows) do
            local cell = row[field]
            if cell and cell ~= "" then
                used = true
                width = math.max(width, number_width(c, cell, NUMBERS_K))
            end
        end
        if used or field ~= "perfect" then cols[#cols + 1] = { head = heads[i], field = field, width = width } end
    end
    return cols
end

-- One row of the table: `cells[i]` right-aligned in column i, the label takes what is left; `heads`: the headings, over
-- the menu's thin bronze line.
local function table_row(c, cols, label, cells, heads)
    local p = imgui.get_cursor_screen_pos()
    imgui.item_size({ p.x, p.y }, { p.x + c.w, p.y + c.line_h })
    if heads then c.dl:line(p.x, p.x + c.w, p.y + c.line_h) end
    local ty = p.y + (c.line_h - c.px) / 2
    local right = p.x + c.w
    local k, width_of = heads and HEADS_K or NUMBERS_K, heads and text_width or number_width
    for i = #cols, 1, -1 do
        local cell = cells[i] or ""
        put(c, right - width_of(c, cell, k), ty, heads and c.ink.heading or c.ink.value, cell, not heads, k)
        right = right - cols[i].width - DETAIL_GAP * c.scale
    end
    put(c, p.x, ty, c.ink.text, fit(c, label, right - p.x))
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
    for _, col in ipairs(cols) do numeric = numeric + col.width + DETAIL_GAP * c.scale end
    c.w = math.max(c.w, MIN_LABEL_WIDTH * c.scale + numeric)
    header(c, { lead = BACK, title = d.name, ctls = { HIDE }, member = PARTY[d.kind] and d or nil })
    table_row(c, cols, "", heads, true)
    for _, row in ipairs(d.rows) do
        local cells = {}
        for j, col in ipairs(cols) do cells[j] = row[col.field] end
        table_row(c, cols, row.label, cells)
    end
    if #d.extra > 0 then plain_line(c, "") end -- a gap before the extra lines
    number_lines(c, d.extra, c.ink.text, last_column(c, d.extra, "share"))
end

-- With `halo`, behind the text, on the background list. Drawn last, when the size of the text is known. `origin` is
-- where the text began.
local function backdrop(c, v, origin)
    if not v.halo then return end
    local out, dl = HALO * c.scale, imgui.get_background_draw_list()
    for _ = 1, BACKDROP.layers do
        dl:back(origin.x - out, origin.y - out, origin.x + c.w + out, c.bottom + out, v.opacity, BACKDROP.color)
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

-- What 100 % is on this display, 1 on 1920 x 1080: as Gfx.factor has it, but on a smaller display the meter is smaller
-- too, or it would take the room of the boss's bar. The last one known while the display is not.
local function full_size()
    local w, h = Gfx.display()
    if w ~= nil then st.full_size = math.max(SMALLEST, math.min(w / FULL_W, h / FULL_H)) end
    return st.full_size or 1
end

-- How many times the sizes above `view` is drawn. The meter does not get as much smaller as a low display is, so a large
-- one could be higher than it: there it is only as large as it may be for the height it had last, by whole percents, or
-- it would be another size with every frame. It is never smaller than at 100 %.
local function scale_of(view, state, v, high)
    local usual = full_size()
    local scale = usual * v.meter_size
    local _, h = Gfx.display()
    if scale > usual and high ~= nil and h ~= nil and h < FULL_H and not state.any_height then
        scale = math.max(usual, math.min(scale, math.floor(100 * (h - FREE) / high) / 100))
    end
    return LARGER * scale
end

-- Where the window with `view` belongs: where the player has put it, else the place of HOME. Its right end is by the
-- size that the view is drawn at in this frame, its top by the one that is asked for: a fight changes neither.
local function home(settings, view, state)
    local v = settings.values
    if settings.placed then return v.window_x, v.window_y end
    local w, h = Gfx.display()
    if w == nil then return st.for_x or v.window_x, st.for_y or v.window_y end
    local k, scale, pad = math.min(w / FULL_W, h / FULL_H), scale_of(view, state, v, st.high[view]), st.pad or PAD
    local right = pad + WIDTH * scale + math.max(pad, RULE_OUT * scale)
    local high = HOME.high * full_size() * v.meter_size + HOME.gaps
    return math.floor(w - HOME.side * k - right),
        math.floor(math.max(HOME.over * k, math.min(HOME.top * k, h - HOME.under * k - high)))
end

-- The list of a view that is only measured: whatever is drawn on it is not.
local function nothing() end
local NOWHERE = setmetatable({}, { __index = function() return nothing end })

-- Returns the window's left, right and lower end: what is drawn and imgui's padding. nowhere: it is only measured.
local function draw_view(view, state, v, interactive, actions, wp, nowhere)
    local highs = nowhere and st.high_measured or st.high
    local scale = scale_of(view, state, v, highs[view])
    local px = SceneText.hud_px(FONT_SIZE * scale)
    local model = state[view]
    local origin = imgui.get_cursor_screen_pos()
    local base_h = math.max(GAUGE.MIN_U * GAUGE.base.h, BAR * scale * (v.bar_size or 1)) -- nil: an older load's
    local row_h = (BAR_TOP + ROW_END) * scale + base_h
    local c = {
        scale = scale, interactive = interactive, actions = actions,
        dl = nowhere and NOWHERE or imgui.get_window_draw_list(),
        memo = measure_at(model, px), px = px, ink = INK, live = view == "live", first_block = true,
        w = WIDTH * scale, pad = PADDING * scale, btn_w = BUTTON_WIDTH * scale, header_h = HEADER * scale,
        line_h = LINE * scale, bar_row_h = row_h, base_h = base_h, gauge_h = base_h / GAUGE.base.h * GAUGE.HEIGHT,
        lead = row_h * LEAD, crest_out = row_h * CREST_OUT, -- where a row's name and its crest start
        bottom = origin.y,
    }
    if view ~= "details" then keep_view(c, c.live and (state.fight or "live") or model) end

    if view == "details" then
        details_view(c, state.details)
    elseif view == "live" then
        live_view(c, state.live, v)
    else
        summary_view(c, state.summary, v, state)
    end
    if type(state.notice) == "string" and state.notice ~= "" then plain_line(c, state.notice) end
    if not nowhere then backdrop(c, v, origin) end
    st.pad = origin.x - wp.x
    local side, bottom = math.max(st.pad, RULE_OUT * scale), c.bottom + origin.y - wp.y
    if not state.any_height then highs[view] = (bottom - wp.y) / (scale / LARGER) end
    return origin.x - side, origin.x + c.w + side, bottom
end

-- Puts the window, before it begins, where it belongs (home_x, home_y) when that is another place than it was last put
-- or left at for it (first frame, a change of the settings or of the display, a drag the settings refused), or where
-- keep_inside wants it; with `at` there, whenever that is another place than the last time, and when it is no more, back
-- where it stood. `details`: { right, down }, how far a character's details reach from its place: they are put where
-- all of them is seen, and when they are gone, the window back where it stood.
local function place_window(home_x, home_y, at, details)
    local x, y = st.to_x, st.to_y
    st.to_x, st.to_y = nil, nil
    if st.back ~= nil and details == nil then x, y, st.back = st.back.x, st.back.y, nil end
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
    if at == nil and not st.dragging and (st.for_x ~= home_x or st.for_y ~= home_y) then
        st.for_x, st.for_y = home_x, home_y
        x, y, st.back = home_x, home_y, nil
    end
    if details ~= nil and not st.dragging then
        local now_x, now_y = x or st.x, y or st.y
        local from = st.back or { x = now_x, y = now_y }
        local to_x, to_y = Overlay.inside(from.x, from.y, 0, details[1], details[2])
        st.back = (to_x ~= from.x or to_y ~= from.y) and from or nil
        if to_x ~= now_x or to_y ~= now_y then x, y = to_x, to_y end
    end
    if x == nil then return end
    imgui.set_next_window_pos({ x, y }, COND_ALWAYS, { 0, 0 })
    st.x, st.y, st.dragging = x, y, false
end

function Overlay.inside(x, y, left, right, down)
    local w, h = Gfx.display()
    if w == nil then return x, y end
    return math.max(math.ceil(left), math.min(x, math.floor(w - right))), math.max(0, math.min(y, math.floor(h - down)))
end

-- The place it belongs at is looked at once when the size of the picture gets known and whenever it changes, as soon as
-- the window is drawn (`right`, `down`: its size) and no drag goes on: the next frame has it where all of it is in the
-- picture. Not while the player moves it or a character's details are there, but after that.
local function keep_inside(home_x, home_y, right, down, held, details)
    local w, h = Gfx.display()
    if w ~= nil and (w ~= st.display_w or h ~= st.display_h) then
        st.display_w, st.display_h, st.look = w, h, true
    end
    if not st.look or w == nil or held or st.dragging or st.at ~= nil or details ~= nil then return end
    st.look = false
    local x, y = Overlay.inside(home_x, home_y, 0, right, down)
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
            st.look, st.for_x, st.for_y, st.back = false, st.x, st.y, nil
        end
        actions.moved = { x = st.x, y = st.y }
    end
    return wp, held
end

-- A window of the meter's, without a border either; Begin reads that colour, so it can be popped right after it. Notes
-- in `started` what it has begun, for `ended`.
local function begin(started, name, interactive)
    imgui.push_style_color(COL_BORDER, 0)
    started.colour = true
    imgui.begin_window(name, nil, WINDOW_FLAGS | (interactive and 0 or CLICK_THROUGH_FLAGS))
    started.window = true
    imgui.pop_style_color(1)
    started.colour = false
end

-- Runs fn(started, ...) and ends what it began, also when it raised half way -> nil | the message of the error
local function ended(fn, ...)
    local started = {}
    local ok, err = pcall(fn, started, ...)
    -- innermost first; a failing end must not hide the first error
    if started.colour then pcall(imgui.pop_style_color, 1) end
    if started.top then pcall(imgui.set_cursor_screen_pos, { started.top.x, started.top.y }) end
    if started.window then pcall(imgui.end_window) end
    return (not ok) and tostring(err) or nil
end

-- How far a view that ends at `left`, `right`, `bottom` reaches from its window's place wp.
local function reach(wp, left, right, bottom)
    return math.max(0, wp.x - left), right - wp.x, bottom - wp.y
end

-- A frame of the window.
local function draw_window(started, state, settings, actions)
    local view = pick_view(state)
    if not view then return end
    local v = settings.values
    local interactive = reframework:is_drawing_ui()
    if epoch ~= Gfx.epoch() then forget_epoch() end

    local home_x, home_y = home(settings, view, state)
    local details = nil
    if view == "details" then
        local _, right, down = Overlay.measure(state, settings)
        details = right and { right, down }
    end
    place_window(home_x, home_y, state.at, details)
    begin(started, "DD2DamageMeter overlay", interactive)
    local wp, held = follow_drag(actions, interactive)
    st.left, st.right, st.down = reach(wp, draw_view(view, state, v, interactive and st.at == nil, actions, wp))
    st.seen_x, st.seen_y = wp.x, wp.y
    keep_inside(home_x, home_y, st.right, st.down, held, details)
end

-- `size`: takes how far it reaches. Several are measured in one frame, and imgui goes on with a window begun again in
-- the same frame where its cursor was left, not at its top: so that each begins at the top, the cursor is put back there
-- before the window is ended (started.top).
local function measure_window(started, state, settings, size)
    local view = pick_view(state)
    if not view then return end
    if epoch ~= Gfx.epoch() then forget_epoch() end
    imgui.set_next_window_pos({ 0, 0 }, COND_ALWAYS, { 0, 0 })
    begin(started, "DD2DamageMeter overlay, measured", false)
    started.top = imgui.get_cursor_screen_pos()
    local wp = imgui.get_window_pos()
    size[1], size[2], size[3] = reach(wp, draw_view(view, state, settings.values, false, {}, wp, true))
end

function Overlay.place(settings)
    local x, y = home(settings, "live", {})
    if st.for_x ~= x or st.for_y ~= y then return x, y end
    local at = st.stood or st.back or st
    return at.x, at.y
end

function Overlay.mouse()
    return reframework:is_drawing_ui() and imgui.is_mouse_down(0), st.dragging == true
end

function Overlay.extent()
    return st.left, st.right, st.down, st.seen_x, st.seen_y
end

function Overlay.measure(state, settings)
    local size, of_the_window = {}, kept
    kept = {}
    local err = ended(measure_window, state, settings, size)
    kept = of_the_window
    if err then return nil, nil, nil, err end
    return size[1], size[2], size[3]
end

function Overlay.draw(state, settings)
    local actions = { history = 0, hide = false, back = false }
    return actions, ended(draw_window, state, settings, actions)
end

return Overlay
