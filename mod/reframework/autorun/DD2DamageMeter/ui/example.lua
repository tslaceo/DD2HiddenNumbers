-- The live example beside the settings (ui/screen_settings.lua): what the chosen row is about, drawn by the very files
-- that draw it in a fight, with the numbers of example_fight.lua, in its real size and at once with the row's value.
-- The parts of the game it stands by (a health bar, the lines of a meal's window) are imitated. No game access.
--
--   Example.of(settings, key, col) -> kind, focus | nil     which example the row `key` of the settings has (col: the
--                       chosen column of the meter's sections); nil: none. focus: what of it is to be seen
--   Example.on_leather(kind) -> boolean    its rows are for the leather of the game's menus: they need no hole in the
--                       page, as all the others do, which stand over a fight
--   Example.draw(kind, settings, box, focus) -> err     draws it into box = { x0, y0, x1, y1 } (pixels of the picture),
--                       on the window's list, and nothing outside of it; edge: nothing past this x either, while the
--                       box is still on its way in. A part that is switched off draws nothing. Never raises: err = nil
--                       or the message of an error, and then nothing of it is there
--   Example.KINDS       { [kind] = true }
--
-- The game's GUI cannot cut a text. So the files draw into lists that only take their calls down (borrowed: the one
-- place that knows how they get their lists), then all of it is moved to its place in the box, and what does not fit is
-- left out: a row that would cross the upper or the lower edge with all that is in it, bars and backings are cut. A
-- meter higher than the box is moved up as far as the block in focus asks for. What is wider than the box, as a meter
-- made very large by hand or the card of a thing on a display of 4:3, is drawn as large as fits. What was laid out is
-- kept, and drawn again as it lies, until a setting, the box, the display, the language, the width of a letter or
-- SceneText.OPACITY or .HIT_OPACITY is another.
local AilmentTimeUI = require("DD2DamageMeter/ui/ailment_time")
local BossSigns = require("DD2DamageMeter/ui/boss_signs")
local BuildupBars = require("DD2DamageMeter/ui/buildup_bars")
local DamageNumbers = require("DD2DamageMeter/damage_numbers")
local DamageNumbersUI = require("DD2DamageMeter/ui/damage_numbers")
local EnemyBars = require("DD2DamageMeter/ui/enemy_bars")
local ExampleFight = require("DD2DamageMeter/example_fight")
local HiddenStatsUI = require("DD2DamageMeter/ui/hidden_stats")
local MealTimeUI = require("DD2DamageMeter/ui/meal_time")
local Overlay = require("DD2DamageMeter/ui/overlay")
local PlayerNumbers = require("DD2DamageMeter/ui/player_numbers")
local SceneText = require("DD2DamageMeter/ui/scene_text")
local SignsModel = require("DD2DamageMeter/signs_model")
local SkillCard = require("DD2DamageMeter/ui/skill_card")
local Gfx = require("DD2DamageMeter/ui/gfx")
local Skin = require("DD2DamageMeter/native/skin")
local i18n = require("DD2DamageMeter/i18n")

local Example = {}

local GUI_W, GUI_H = 1920, 1080
local PAD_X, PAD_Y = 6, 10                 -- from the box's edges, in units (the display's height / GUI_H)
local NOW = 0                              -- the examples' clock: long before any the game draws them by

-- Which example a row has -----------------------------------------------------------------------------

local OF = {
    backdrop = "meter", meter_size = "meter", bar_size = "meter", move_meter = "meter", summary_autohide = "summary",
    hit_numbers = "hits", damage_numbers_size = "hits", boss_hp_numbers = "boss_bar", enemy_hp_numbers = "enemy_bar",
    player_numbers = "player_bars", enemy_hp_size = "all_bars",
    signs_status = "signs", enemy_plate_size = "signs",
    hidden_augments = "augment", hidden_skills = "skill", hidden_rings = "ring", hidden_gear = "gear",
    hidden_food = "food", hidden_camp = "camp", meal_time = "meal", ailment_time = "ailment",
}

function Example.of(settings, key, col)
    local v = settings.values
    if key:find("^section_") then return col == 2 and "summary" or "meter", key end
    if key == "when_shown" then
        return not v.meter_in_fight and v.summary_after_fight and "summary" or "meter"
    end
    if key == "signs_weak" or key == "signs_resist" then return "signs", key end
    return OF[key]
end

-- What the files draw, taken down ---------------------------------------------------------------------

local floor, max, min = math.floor, math.max, math.min

local function in_px(units) return units * select(2, Gfx.display()) / GUI_H end

-- A list's calls: what each covers (c.x0 .. c.y1), `across` and `down`: it can be cut that way, and how it is drawn
-- again, moved by dx, dy; one that can be cut takes the place that is left of it, and the box.
local CALLS = {}

local FONT_K = Skin.FONT_K
local GLYPH_MIDDLE, GLYPH_UP, GLYPH_DOWN = 0.485, 0.47 * FONT_K, 0.55 * FONT_K -- of a text, × its px

local function text_box(c, x, y, w, px)
    c.x0, c.x1 = x, x + w
    c.y0, c.y1 = y + (GLYPH_MIDDLE - GLYPH_UP) * px, y + (GLYPH_MIDDLE + GLYPH_DOWN) * px
    c.letters = true
end

local function square(c, x, y, size) c.x0, c.y0, c.x1, c.y1 = x, y, x + size, y + size end

CALLS.text = {
    take = function(c, x, y, _, s, px, style, _, rest, narrow)
        c.s, c[5] = s, px or Gfx.px()
        text_box(c, x, y, Gfx.text_width(s, c[5], style, rest, narrow), c[5])
    end,
    put = function(dl, c, dx, dy) dl:text(c[1] + dx, c[2] + dy, c[3], c[4], c[5], c[6], c[7], c[8], c[9]) end,
}
CALLS.number = {
    take = function(c, x, y, _, s, px, style)
        c.s, c[5] = s, px or Gfx.px()
        text_box(c, x, y, Gfx.number_width(s, c[5], style), c[5])
    end,
    -- without the bar it goes with in the world
    put = function(dl, c, dx, dy) dl:number(c[1] + dx, c[2] + dy, c[3], c[4], c[5], c[6], c[7]) end,
}
CALLS.add_text = {
    take = function(c, p, _, s)
        c.s, c.px = s, Gfx.px()
        c.x, c.y = p.x or p[1], p.y or p[2]
        text_box(c, c.x, c.y, Gfx.text_width(s, c.px, "menu"), c.px)
    end,
    put = function(dl, c, dx, dy) dl:text(c.x + dx, c.y + dy, c[2], c.s, c.px, "menu") end,
}
CALLS.key = {
    take = function(c, _, cx, cy, px)
        local half = 0.65 * px * FONT_K
        square(c, cx - half, cy - half, 2 * half)
    end,
    put = function(dl, c, dx, dy) dl:key(c[1], c[2] + dx, c[3] + dy, c[4], c[5]) end,
}
CALLS.crest = {
    take = function(c, _, x, y, size) square(c, x, y, size) end,
    put = function(dl, c, dx, dy) dl:crest(c[1], c[2] + dx, c[3] + dy, c[4], c[5]) end,
}
CALLS.badge = {
    take = function(c, number, x, y, size)
        square(c, x, y, size)
        return Skin.badge(number) and true or false
    end,
    put = function(dl, c, dx, dy) dl:badge(c[1], c[2] + dx, c[3] + dy, c[4], c[5]) end,
}
CALLS.icon = {
    take = function(c, name, x, y, size) -- one of no colour is only asked for (record)
        square(c, x, y, size)
        return Skin.icon(name) ~= nil
    end,
    put = function(dl, c, dx, dy) dl:icon(c[1], c[2] + dx, c[3] + dy, c[4], c[5], c[6]) end,
}
CALLS.mark = {
    take = function(c, _, x, y, h) c.x0, c.y0, c.x1, c.y1 = x, y, x + c.w, y + h end, -- c.w: record
    -- the game may have drawn it when it was laid out and cannot now: a diamond in its place, never a number without
    put = function(dl, c, dx, dy)
        if dl:mark(c[1], c[2] + dx, c[3] + dy, c[4], c[5], c[6]) then return end
        SceneText.diamond(dl, (c.x0 + c.x1) / 2 + dx, (c.y0 + c.y1) / 2 + dy, 0.3 * c[4], c[5])
    end,
}
-- there: whether the game has it, asked of the real list with one that is not seen.
CALLS.dial = {
    take = function(c, _, cx, cy, size) square(c, cx - size / 2, cy - size / 2, size) end,
    there = function(dl, c) return dl:dial(c[1], c[2], c[3], c[4], c[5], 0) end,
    put = function(dl, c, dx, dy) dl:dial(c[1], c[2] + dx, c[3] + dy, c[4], c[5], c[6]) end,
}
CALLS.ring = {
    take = function(c, cx, cy, size) square(c, cx - size / 2, cy - size / 2, size) end,
    there = function(dl, c) return dl:ring(c[1], c[2], c[3], c[4], 0, c[6]) end,
    put = function(dl, c, dx, dy) dl:ring(c[1] + dx, c[2] + dy, c[3], c[4], c[5], c[6]) end,
}
CALLS.gauge = {
    across = true,
    -- loose: one of the game's own, which may go on past the box
    take = function(c, x, y, w, h, _, _, _, _, loose)
        c.loose = loose
        local base = Skin.GAUGE.base.h * max(Skin.GAUGE.MIN_U, h / Skin.GAUGE.HEIGHT)
        c.x0, c.x1, c.y0, c.y1 = x, x + w, y + (h - base) / 2, y + (h + base) / 2
    end,
    -- A bar that is cut keeps its coloured end where it is. But a loose one looks whole in the box, with its numbers
    -- beside it: it has its share of the length the box leaves of it.
    put = function(dl, c, dx, dy, x0, _, x1, _, box)
        local from, long = c[1] + dx, c[3]
        if c.loose then from, long = max(from, box.x0), min(from + long, box.x1) - max(from, box.x0) end
        local filled = from + long * c[5]
        dl:gauge(x0, c[2] + dy, x1 - x0, c[4], max(0, min(1, (filled - x0) / (x1 - x0))), c[6], c[7], c[8])
    end,
}

-- A line across, y its middle or its top; `h` of one without a height of its own, in units.
local function ornament(name, h, middle)
    CALLS[name] = {
        across = true,
        take = function(c, x0, x1, y, own)
            local high = middle and own or in_px(h)
            c.x0, c.x1, c.y0, c.y1 = x0, x1, middle and y - high / 2 or y, middle and y + high / 2 or y + high
        end,
        put = function(dl, c, _, dy, x0, _, x1) dl[name](dl, x0, x1, c[3] + dy, c[4], c[5]) end,
    }
end
ornament("rule", Skin.RULE.h, true)
ornament("line", Skin.LINE.h, false)

CALLS.seam = {
    across = true, down = true,
    take = function(c, _, x0, y0, x1, y1) c.x0, c.y0, c.x1, c.y1 = x0, y0, x1, y1 end,
    put = function(dl, c, _, _, x0, y0, x1, y1) dl:seam(c[1], x0, y0, x1, y1, c[6]) end,
}

for _, name in ipairs({ "leather", "select", "strip" }) do
    CALLS[name] = {
        across = true, down = true,
        take = function(c, x0, y0, x1, y1) c.x0, c.y0, c.x1, c.y1 = x0, y0, x1, y1 end,
        put = function(dl, c, _, _, x0, y0, x1, y1) dl[name](dl, x0, y0, x1, y1, c[5]) end,
    }
end
-- The meter's soft backdrop: its edge, `soft` wide, is half inside and half outside of what is asked (c.asked), and it
-- covers both. The game's picture of it cannot be cut: what the box leaves of it is put together of plain pieces, each
-- edge getting darker as the picture's does; where two edges meet, in STRIPS, or the steps between them would be seen.
local STRIPS = 8
local CORNER, OPPOSITE = { 0, 0 }, { 0, 0 }

local function shaded(color, k) return color & 0xFFFFFF | floor((color >> 24) * max(0, min(1, k)) + 0.5) << 24 end

-- The pieces of one side: { from, to, k at from, k at to } between the ends a and b of the picture, inside of lo..hi.
local function edges(a, b, soft, lo, hi)
    local out = {}
    local function piece(from, to, k)
        from, to = floor(max(from, lo) + 0.5), floor(min(to, hi) + 0.5)
        if to > from then out[#out + 1] = { from, to, k(from), k(to) } end
    end
    piece(a, a + soft, function(v) return (v - a) / soft end)
    piece(a + soft, b - soft, function() return 1 end)
    piece(b - soft, b, function(v) return (b - v) / soft end)
    return out
end

local function cut_back(dl, x0, y0, x1, y1, soft, color, box)
    local function plain(ax0, ay0, ax1, ay1, from, to, down)
        CORNER[1], CORNER[2], OPPOSITE[1], OPPOSITE[2] = ax0, ay0, ax1, ay1
        from, to = shaded(color, from), shaded(color, to)
        if from == to then return dl:add_rect_filled(CORNER, OPPOSITE, from) end
        dl:add_rect_filled_multi_color(CORNER, OPPOSITE, from, down and from or to, to, down and to or from)
    end
    local across, downward = edges(x0, x1, soft, box[1], box[3]), edges(y0, y1, soft, box[2], box[4])
    for _, h in ipairs(downward) do
        for _, w in ipairs(across) do
            if w[3] == w[4] then
                plain(w[1], h[1], w[2], h[2], h[3], h[4], true)
            elseif h[3] == h[4] then
                plain(w[1], h[1], w[2], h[2], w[3], w[4])
            else
                local at = h[1]
                for i = 1, STRIPS do
                    local to = floor(h[1] + (h[2] - h[1]) * i / STRIPS + 0.5)
                    local k = h[3] + (h[4] - h[3]) * (i - 0.5) / STRIPS
                    if to > at then plain(w[1], at, w[2], to, w[3] * k, w[4] * k) end
                    at = to
                end
            end
        end
    end
end

CALLS.back = {
    across = true, down = true,
    take = function(c, x0, y0, x1, y1)
        local soft = min(in_px(Skin.BACK.border), (x1 - x0) / 3, (y1 - y0) / 3)
        c.soft, c.asked = soft, { x0, y0, x1, y1 }
        c.x0, c.y0, c.x1, c.y1 = x0 - soft / 2, y0 - soft / 2, x1 + soft / 2, y1 + soft / 2
    end,
    put = function(dl, c, dx, dy, x0, y0, x1, y1)
        local a = c.asked
        if x0 <= c.x0 + dx and x1 >= c.x1 + dx and y0 <= c.y0 + dy and y1 >= c.y1 + dy then
            return dl:back(a[1] + dx, a[2] + dy, a[3] + dx, a[4] + dy, c[5], c[6])
        end
        cut_back(dl, c.x0 + dx, c.y0 + dy, c.x1 + dx, c.y1 + dy, c.soft,
            shaded(c[6], c[5]), { x0, y0, x1, y1 })
    end,
}

-- ImDrawList's own rectangles: p and q are their corners, `n` arguments follow them.
for name, n in pairs({ add_rect_filled = 3, add_rect = 4, add_rect_filled_multi_color = 4 }) do
    local P, Q = { 0, 0 }, { 0, 0 }
    CALLS[name] = {
        across = true, down = true,
        take = function(c, p, q)
            c.x0, c.y0, c.x1, c.y1 = p.x or p[1], p.y or p[2], q.x or q[1], q.y or q[2]
        end,
        put = function(dl, c, _, _, x0, y0, x1, y1)
            P[1], P[2], Q[1], Q[2] = x0, y0, x1, y1
            dl[name](dl, P, Q, table.unpack(c, 3, 2 + n))
        end,
    }
end

-- Those by their points: `n` of them, then the rest.
for name, n in pairs({ add_quad_filled = 4, add_quad = 4, add_line = 2 }) do
    CALLS[name] = {
        take = function(c, ...)
            c.x0, c.y0, c.x1, c.y1 = math.huge, math.huge, -math.huge, -math.huge
            c.points = {}
            for i = 1, n do
                local p = select(i, ...)
                local x, y = p.x or p[1], p.y or p[2]
                c.points[i] = { x, y }
                c.x0, c.y0, c.x1, c.y1 = min(c.x0, x), min(c.y0, y), max(c.x1, x), max(c.y1, y)
            end
        end,
        put = function(dl, c, dx, dy)
            local points = {}
            for i, p in ipairs(c.points) do points[i] = { p[1] + dx, p[2] + dy } end
            points[n + 1], points[n + 2] = c[n + 1], c[n + 2]
            dl[name](dl, table.unpack(points, 1, n + 2))
        end,
    }
end

-- What the game does not have now it can have the next moment: a drawing with such a call left out is not kept.
local lacking = false

-- A list that takes the calls down in `calls`; `real`: the one they are drawn on in the end, which alone knows whether
-- the game has a picture.
local function record(calls, real)
    local list = { native = true }
    for name, call in pairs(CALLS) do
        list[name] = function(_, ...)
            if name == "icon" and select(5, ...) >> 24 == 0 then return real:icon(...) end
            local c = table.pack(...)
            c.name, c.across, c.down = name, call.across, call.down
            if name == "mark" then
                c.w = real:mark(c[1], 0, 0, c[4], 0)
                if c.w == nil then lacking = true end
                if c.w == nil or c[5] >> 24 == 0 then return c.w end
            end
            local answer = call.take(c, ...) or c.w
            if call.there then
                answer = call.there(real, c)
                if not answer then
                    lacking = true
                    return false
                end
            end
            calls[#calls + 1] = c
            return answer
        end
    end
    return setmetatable(list, { __index = function(_, name) error("the example takes no " .. tostring(name), 2) end })
end

-- The files draw while this runs: on lists of ours, the meter in a window that is none, from 0, 0 on, with nobody's
-- mouse in it; a point of the world is its place, the display as large as F says. -> the calls, in the order they lie
-- over each other
local SPACING = 4                          -- imgui's own between two rows of a window

local function borrowed(real, F, work)
    local imgui, draw = Gfx.imgui, Gfx.draw
    local under, over = {}, {}
    local back, window = record(under, real), record(over, real)
    local x, y = 0, 0
    local function nothing() end
    local function no() return false end
    local lent = {
        get_background_draw_list = function() return back end,
        get_window_draw_list = function() return window end,
        set_next_window_pos = nothing, begin_window = function() return true end, end_window = nothing,
        push_style_color = nothing, pop_style_color = nothing,
        get_window_pos = function() return { x = 0, y = 0 } end,
        get_cursor_screen_pos = function() return { x = x, y = y } end,
        set_cursor_screen_pos = function(p) x, y = p.x or p[1], p.y or p[2] end,
        item_size = function(_, to) x, y = 0, (to.y or to[2]) + SPACING end,
        invisible_button = function(_, size)
            x, y = 0, y + (size.y or size[2]) + SPACING
            return false
        end,
        is_item_hovered = no, is_mouse_down = no,
    }
    for name, fn in pairs(lent) do rawset(imgui, name, fn) end
    rawset(draw, "world_to_screen", function(point) return { x = point.x, y = point.y } end)
    local display = Gfx.display
    Gfx.display = function() return F.w, F.h end
    local ok, err = pcall(work, back)
    Gfx.display = display
    rawset(draw, "world_to_screen", nil)
    for name in pairs(lent) do rawset(imgui, name, nil) end
    if not ok then error(err, 0) end
    return table.move(over, 1, #over, #under + 1, under)
end

-- The rows of it --------------------------------------------------------------------------------------

-- The bands a drawing goes in: one begins with each row of texts and goes to the next one, with all that is there (a
-- crest, the bar under a name). band = { y0, y1 (what it covers), top (of its texts), letters = { [text] = true } };
-- each call gets its `band`, but for what can be cut down, unless it is as thin as a line under a word.
local function bands_of(calls, thin)
    local texts, bands = {}, {}
    for _, c in ipairs(calls) do
        if c.letters then texts[#texts + 1] = c end
    end
    table.sort(texts, function(a, b) return a.y0 + a.y1 < b.y0 + b.y1 end)
    local band, middle, half
    for _, c in ipairs(texts) do
        local at, high = (c.y0 + c.y1) / 2, (c.y1 - c.y0) / 2
        if band == nil or at - middle > min(half, high) then
            band, middle, half = { top = c.y0, y0 = c.y0, y1 = c.y1, letters = {} }, at, high
            bands[#bands + 1] = band
        end
        band.top, band.letters[c.s] = min(band.top, c.y0), true
    end
    local first = { y0 = math.huge, y1 = -math.huge, letters = {} }
    for _, c in ipairs(calls) do
        if not c.down or c.y1 - c.y0 <= thin and c.name ~= "seam" then
            local at, of = (c.y0 + c.y1) / 2, first
            for _, b in ipairs(bands) do
                if b.top <= at then of = b end
            end
            c.band, of.y0, of.y1 = of, min(of.y0, c.y0), max(of.y1, c.y1)
        end
    end
    if first.y1 > first.y0 then table.insert(bands, 1, first) end
    return bands
end

-- What of a drawing that is higher than `room` comes first in it, so that the block in focus is there: the drawing goes
-- up no farther than it has to, and by whole rows. focus = { from, before }: the texts it begins at and ends before.
local function lifted(bands, focus, room)
    local top, bottom = math.huge, -math.huge
    for _, b in ipairs(bands) do top, bottom = min(top, b.y0), max(bottom, b.y1) end
    local from, to
    for _, b in ipairs(bands) do
        if from == nil and b.letters[focus.from] then
            from = b
        elseif from ~= nil and to == nil and focus.before and b.letters[focus.before] then
            to = b
        end
    end
    if from == nil then return top end
    local ends = bottom
    if to ~= nil then
        ends = from.y1
        for _, b in ipairs(bands) do
            if b.y0 < to.y0 then ends = max(ends, b.y1) end
        end
    end
    for _, b in ipairs(bands) do
        if ends - b.y0 <= room or b == from then return b.y0 end
    end
    return from.y0
end

-- Placing ---------------------------------------------------------------------------------------------

-- What of a drawing has to be seen across: all but the game's own bars and the backing. When there is nothing else, the
-- bars.
local function width_of(calls, part)
    local x0, x1, bar0, bar1 = math.huge, -math.huge, math.huge, -math.huge
    for _, c in ipairs(calls) do
        if c.loose then
            bar0, bar1 = min(bar0, c.x0), max(bar1, c.x1)
        elseif c.name ~= "back" and c.name ~= "rule" then
            x0, x1 = min(x0, c.x0), max(x1, c.x1)
        end
    end
    if part.side == "bar" or x1 < x0 then return bar0, bar1, x1 < x0 or part.side == "bar" end
    return x0, x1, false
end

-- `settings` with the size of each thing × k.
local function smaller(settings, k)
    local v = settings.values
    return setmetatable({ values = setmetatable({ meter_size = v.meter_size * k,
        damage_numbers_size = v.damage_numbers_size * k, enemy_hp_size = v.enemy_hp_size * k,
        enemy_plate_size = v.enemy_plate_size * k }, { __index = v }) }, { __index = settings })
end

-- The measures of a display × k.
local function on_smaller(F, k)
    return { w = F.w * k, h = F.h * k, u = F.u * k, box_w = F.box_w, box_h = F.box_h }
end

-- Whole pixels, so that a moved drawing has its lines as sharp as they were.
local function round(v) return floor(v + 0.5) end

-- A part of an example, drawn and put into its room, the box within its edges: part = {
--   draw(settings, F, back) -> err    draws it; F: the frame's measures; back: the list under
--   under, over    the parts it stands under and over, put before it: its room is what they leave of the box. With both
--          it is not there when it is higher than that
--   side   "left" (default), "right", "middle" of the room; "bar": the game's own bar begins at the left; "drawn":
--          where it is drawn, 0 the box's left edge
--   high   "top" (default); "middle" of the box or "drawn", where it is drawn, 0 the box's upper edge: both as far as
--          it is in its room there
--   focus  for lifted }
-- laid adds top and bottom: from where to where it is, in pixels.
local TRIES = 4                            -- letters do not grow quite as the size does

-- -> { calls, dx, dy }: what is drawn and how far it is moved; nil when the part draws nothing. by_display: its sizes
-- go by the display alone, no setting changes them
local function laid(real, part, settings, F, box, by_display)
    local x0, x1 = box.x0 + PAD_X * F.u, box.x1 - PAD_X * F.u
    local y0, y1 = box.y0 + PAD_Y * F.u, box.y1 - PAD_Y * F.u
    if part.under and part.under.bottom then y0 = max(y0, part.under.bottom) end
    if part.over and part.over.top then y1 = min(y1, part.over.top) end
    local calls, left, right, loose
    for _ = 1, TRIES do
        calls = borrowed(real, F, function(back)
            local err = part.draw(settings, F, back)
            if err then error(err, 0) end
        end)
        if #calls == 0 then return nil end
        left, right, loose = width_of(calls, part)
        if loose or right - left <= x1 - x0 + 1 then break end
        local k = (x1 - x0) / (right - left)
        if by_display then F = on_smaller(F, k) else settings = smaller(settings, k) end
    end
    local bands = bands_of(calls, 6 * F.u)
    local dx, dy
    if part.side == "right" then
        dx = x1 - right
    elseif part.side == "middle" then
        dx = (x0 + x1 - left - right) / 2
    elseif part.side == "drawn" then
        dx = box.x0
    else
        dx = x0 - left
    end
    if part.high == "middle" or part.high == "drawn" then
        local top, bottom = math.huge, -math.huge
        for _, b in ipairs(bands) do top, bottom = min(top, b.y0), max(bottom, b.y1) end
        if part.under and part.over and bottom - top > y1 - y0 then return nil end
        dy = part.high == "drawn" and box.y0 or (box.y0 + box.y1 - top - bottom) / 2
        dy = max(y0 - top, min(dy, y1 - bottom))
    else
        local top = part.focus and lifted(bands, part.focus, y1 - y0) or math.huge
        if not part.focus then
            for _, c in ipairs(calls) do
                if c.name ~= "back" then top = min(top, c.y0) end
            end
        end
        dy = y0 - top
    end
    dx, dy = round(dx), round(dy)
    for _, b in ipairs(bands) do
        b.seen = b.y0 + dy >= box.y0 and b.y1 + dy <= box.y1
        part.top, part.bottom = min(part.top or math.huge, b.y0 + dy), max(part.bottom or -math.huge, b.y1 + dy)
    end
    return { calls = calls, dx = dx, dy = dy }
end

-- Draws the call c where it is in the box, or what is left of it there.
local function put(real, c, dx, dy, box)
    local x0, x1, y0, y1 = c.x0 + dx, c.x1 + dx, c.y0 + dy, c.y1 + dy
    local edge = min(box.x1, box.edge or box.x1)
    if c.across then
        x0, x1 = max(x0, box.x0), min(x1, edge)
        if x1 < x0 or x1 == x0 and c.x0 ~= c.x1 then return end
    elseif x0 < box.x0 or x1 > edge then
        return
    end
    if c.band ~= nil then
        if not c.band.seen then return end
    else
        y0, y1 = max(y0, box.y0), min(y1, box.y1)
        if y1 < y0 or y1 == y0 and c.y0 ~= c.y1 then return end
    end
    CALLS[c.name].put(real, c, dx, dy, x0, y0, x1, y1, box)
end

-- The examples ----------------------------------------------------------------------------------------

-- The colours of the game's own bars (ABGR; only the hue matters, dl:gauge makes it bright): an enemy's, the player's
-- health and stamina. Their lengths and heights in units.
local FOE, HEALTH, STAMINA = 0xFF843C97, 0xFF00FC97, 0xFF75BAE6
local BAR_H = Skin.GAUGE.HEIGHT / Skin.GAUGE.base.h   -- what dl:gauge is asked for, for a base 1 high
local BOSS_W, BOSS_H, SHORT_BOSS_W, OWN_W, OWN_H = 776, 7, 588, 780, 7

-- Where the game has its bars, in units: the boss's as far down in the box as on the screen, a share of the height; the
-- player's, the upper edges of his health and stamina, as far from the box's lower edge as from the screen's.
local function boss_y(F) return F.box_h / F.u * EnemyBars.BOSS_MIDDLE / GUI_H end
local HP_Y, SP_Y = 1010, 1026.6

-- One of the game's bars: from x, `middle` its middle; loose: it may go on past the edge of the box.
local function game_bar(list, F, x, middle, w, h, share, color, loose)
    list:gauge(x * F.u, (middle - h * BAR_H / 2) * F.u, w * F.u, h * BAR_H * F.u, share, color, nil, nil, loose)
end

local function share(b) return b.hp / b.full end

-- A place given in units from the picture's upper left corner, as the game has it.
local function place(F, x, y, width) return { x = x * F.u * GUI_W / F.w, y = y, width = width } end

local made, made_for = {}, nil             -- the models, by the language they are in

local function model(name, make)
    if made_for ~= i18n.lang() then made, made_for = {}, i18n.lang() end
    if made[name] == nil then made[name] = make() end
    return made[name]
end

local CTX, NOBODY = { i18n = i18n }, {}

local function name_of(rows, kind)
    for _, row in ipairs(rows) do
        if row.kind == kind then return row.name end
    end
end

-- What a meter has, from top to bottom: where each section begins and its switch.
local function live_sections(m)
    return { { "section_damage", m.damage.title, "live_damage" },
        { "section_allies", name_of(m.damage.rows, "ally"), "show_allies" },
        { "section_other", name_of(m.damage.rows, "other"), "live_other" },
        { "section_taken", m.taken.title, "live_taken" }, { "section_heal", m.heal.title, "live_heal" } }
end

local function summary_sections(m)
    return { { "section_enemies", i18n.t("enemies"), "summary_enemies" },
        { "section_damage", m.damage.title, "summary_damage" }, { "section_allies", m.allies.title, "summary_allies" },
        { "section_other", name_of(m.allies.rows, "other"), "summary_other" },
        { "section_heal", m.heal.title, "summary_heal" }, { "section_armor", i18n.t("armor"), "summary_armor" } }
end

-- The section `key` from its title to the next one's; of one that is off, the place it would be at.
local function focus_on(sections, key, v)
    local at, list = nil, {}
    for _, s in ipairs(sections) do
        if s[1] == key then at = #list + 1 end
        if v[s[3]] ~= false then list[#list + 1] = s[2] end
    end
    if at == nil or #list == 0 then return nil end
    at = min(at, #list)
    return { from = list[at], before = list[at + 1] }
end

local ORIGIN = { x = 0, y = 0 }

-- state: as Overlay.draw's; there is room for the upper part of a meter, so its height does not matter.
local function drawn_meter(state)
    state.at, state.any_height = ORIGIN, true
    return function(settings) return select(2, Overlay.draw(state, settings)) end
end

local EXAMPLES = {}

function EXAMPLES.meter(settings, focus)
    local m = model("live", function() return ExampleFight.model(NOBODY, nil, CTX) end)
    return { { draw = drawn_meter({ mode = "live", live = m, fight = "example" }),
        focus = focus_on(live_sections(m), focus, settings.values) } }
end

function EXAMPLES.summary(settings, focus)
    local m = model("summary", function() return ExampleFight.summary(NOBODY, nil, CTX) end)
    return { { draw = drawn_meter({ mode = "summary", summary = m }),
        focus = focus_on(summary_sections(m), focus, settings.values) } }
end

-- `settings` with the size `key` up to `most` times as large against the picture as 100 % on 1920 x 1080 is. On a
-- smaller display, where the picture is smaller but the letters are not, that is soon.
local function at_most(settings, F, key, most)
    local k = most * min(F.w / GUI_W, F.h / GUI_H) / (Gfx.factor() * settings.values[key])
    return k < 1 and smaller(settings, k) or settings
end

-- The numbers grow with their size, up to MOST times: larger ones have no places on the picture.
local MOST = 1.5

function EXAMPLES.hits(settings)
    if settings.values.damage_numbers == false then return {} end
    return { { side = "drawn", high = "drawn", draw = function(s, F)
        s = at_most(s, F, "damage_numbers_size", MOST)
        local list = DamageNumbers.new()
        for i, n in ipairs(ExampleFight.hits()) do
            n.point = { x = F.box_w * n.at[1], y = F.box_h * n.at[2] }
            n.t = NOW - n.age
            list.items[i] = n
        end
        return (DamageNumbersUI.draw(list, s, NOW))
    end } }
end

local function boss_bar()
    return { side = "right", high = "drawn", draw = function(s, F, back)
        local b, y = ExampleFight.BOSS, boss_y(F)
        game_bar(back, F, 0, y, BOSS_W, BOSS_H, share(b), FOE, true)
        local at = place(F, 0, y, BOSS_W)
        at.hp, at.full = b.hp, b.full
        return EnemyBars.draw_boss(at, s)
    end }
end

local function enemy_bar()
    return { side = "middle", high = "middle", draw = function(s, F, back)
        local e, half, y = ExampleFight.ENEMY, EnemyBars.BAR_HALF_WIDTH, 200
        local x = GUI_W / 4
        game_bar(back, F, x - half, y, 2 * half, OWN_H, share(e), FOE)
        local at = place(F, x, y)
        at.hp, at.full = e.hp, e.full
        return EnemyBars.draw({ at }, s)
    end }
end

-- The player's two bars, their left end at `x`. -> as gauges.player gives them, and how far they are from where they
-- are on the screen, in units
local function own(F, back, x)
    local v, up = ExampleFight.VITALS, F.box_h / F.u - GUI_H
    game_bar(back, F, x, HP_Y + up + OWN_H / 2, OWN_W, OWN_H, v.hp / v.hp_full, HEALTH, true)
    game_bar(back, F, x, SP_Y + up + OWN_H / 2, OWN_W, OWN_H - 1, v.sp / v.sp_full, STAMINA, true)
    local hp, sp = place(F, x, HP_Y + up, OWN_W), place(F, x, SP_Y + up, OWN_W)
    hp.height, sp.height = OWN_H, OWN_H - 1
    return { hp = hp, sp = sp, alpha = 1 }, up
end

local function player_bars()
    return { side = "right", high = "drawn", draw = function(s, F, back)
        local bars = own(F, back, 0)
        if s.values.player_numbers == "off" then return nil end
        return PlayerNumbers.draw(bars, ExampleFight.VITALS, s)
    end }
end

function EXAMPLES.boss_bar() return { boss_bar() } end
function EXAMPLES.enemy_bar() return { enemy_bar() } end
function EXAMPLES.player_bars() return { player_bars() } end
-- Each where it is alone; the enemy's gives way to the others when their numbers are large.
function EXAMPLES.all_bars()
    local boss, enemy, player = boss_bar(), enemy_bar(), player_bars()
    enemy.under, enemy.over = boss, player
    return { boss, player, enemy }
end

-- The boss's bar and what is under it. The bar is as long as there is room for, in the middle, or, `long`, as in a
-- fight: it goes on past the box then, and what is at its left end is seen as it is there.
local function under_the_bar(under, long)
    return { { high = "drawn", side = long and "bar" or "drawn", draw = function(s, F, back)
        local room, y = F.box_w / F.u, boss_y(F)
        local w = long and BOSS_W or min(SHORT_BOSS_W, room - 2 * PAD_X)
        local x = long and 0 or (room - w) / 2
        game_bar(back, F, x, y, w, BOSS_H, share(ExampleFight.BOSS), FOE, long)
        return under(place(F, x, y, w), s, F)
    end } }
end

-- The hints on a boss as the settings have them: the row of signs, which shortens itself to the bar, the statuses at
-- its end or under it. The row whole, with one status at its right end, fits on the shorter bar; the rows about
-- its signs alone have the bar of a fight, with none of them shortened away, and no statuses, which would be cut in
-- two. With the statuses under it all of it is up to MOST_HINTS times as large: so they are whole on that bar.
local MOST_HINTS = 2.3

function EXAMPLES.signs(_, focus)
    return under_the_bar(function(bar, s, F)
        local rows = focus == nil and ExampleFight.buildup(NOW) or nil
        if rows and s.values.signs_status == "all" then s = at_most(s, F, "enemy_plate_size", MOST_HINTS) end
        local signs = SignsModel.build(ExampleFight.BOSS_TABLE, rows, NOW, s)
        local err = BossSigns.draw(signs, bar, s)
        if err or s.values.signs_status ~= "all" then return err end
        return BuildupBars.draw(bar, rows, s, NOW, signs and BossSigns.bottom(bar, s))
    end, focus ~= nil)
end

-- The rows a thing's card gets, as wide as the card, and its lines.
local CARD_W, CARD_LINE = 507, "items_line"
for what, switch in pairs({ augment = "hidden_augments", ring = "hidden_rings", gear = "hidden_gear",
        food = "hidden_food" }) do
    EXAMPLES[what] = function(settings)
        if settings.values[switch] == false then return {} end
        return { { draw = function(s, F, back)
            local at = place(F, 0, 100)
            at.width, at.section = CARD_W, { x = at.x, y = at.y }
            back:seam(CARD_LINE, 0, at.y * F.u, CARD_W * F.u, at.y * F.u) -- the game's own, which they hang on
            return HiddenStatsUI.draw({ rows = model(what, function() return ExampleFight.hidden(what) end) }, at, s)
        end } }
    end
end

-- A skill's card at the guild, made short: its name, which the game has in the middle of a longer line, and right under
-- it the rows, as wide as the game's line there; in units.
local SKILL_W, NAME_SIZE, NAME_TO_ROWS, NAME_COLOR = 520, 24, 27, SceneText.HUD.heading

function EXAMPLES.skill(settings)
    if settings.values.hidden_skills == false then return {} end
    return { { draw = function(_, F, back)
        local skill = model("skill", function() return ExampleFight.skill(i18n.lang()) end)
        local y, px = 100, NAME_SIZE * F.u / FONT_K
        local wide = SceneText.size(skill.name, px, "menu")
        SceneText.draw(back, 0, (y + SkillCard.NAME_FOOT) * F.u - SceneText.FOOT * px, skill.name, NAME_COLOR, px, nil,
            "menu")
        local at, name = place(F, 0, y + NAME_TO_ROWS), place(F, wide / F.u / 2, y)
        name.w = wide / F.u
        at.lines, at.bottom, at.name, at.line = 0, GUI_H, name, { x = at.x, w = SKILL_W }
        return SkillCard.draw(skill, at)
    end } }
end

-- The window of a meal's effects: the lines around its five rows, where ui/camp_rows.lua counts from.
local CAMP_LEFT, CAMP_RIGHT, CAMP_TOP, CAMP_ROW, CAMP_ROWS = 16, 502, 46, 48, 5

function EXAMPLES.camp(settings)
    if settings.values.hidden_camp == false then return {} end
    return { { draw = function(_, F, back)
        local u, y = F.u, 100
        for i = 0, CAMP_ROWS do
            local at = (y + CAMP_TOP + i * CAMP_ROW) * u
            back:seam(CARD_LINE, CAMP_LEFT * u, at, CAMP_RIGHT * u, at)
        end
        for _, x in ipairs({ CAMP_LEFT, CAMP_RIGHT }) do
            back:seam(CARD_LINE, x * u, (y + CAMP_TOP) * u, x * u, (y + CAMP_TOP + CAMP_ROWS * CAMP_ROW) * u)
        end
        return HiddenStatsUI.draw_camp(model("camp", function() return ExampleFight.camp(i18n.lang()) end),
            place(F, 0, y))
    end } }
end

-- The first of the game's signs over the player's bars, from their left end and as they are on the screen; from one to
-- the next, and how large they are.
local FIRST_SIGN, SIGN_Y, SIGN_STEP, SIGN_SIZE, SIGN_COLOR = 235, 996, 24, 17.6, 0xFFFFFFFF

function EXAMPLES.meal()
    return { { side = "bar", high = "drawn", draw = function(s, F, back)
        local bars, up = own(F, back, 0)
        return MealTimeUI.draw(ExampleFight.MEAL, place(F, FIRST_SIGN, SIGN_Y + up), bars, nil, s)
    end } }
end

function EXAMPLES.ailment()
    return { { side = "bar", high = "drawn", draw = function(s, F, back)
        local bars, up = own(F, back, 0)
        local icons, times = {}, {}
        for i, one in ipairs(ExampleFight.AILMENTS) do
            local x, y = FIRST_SIGN + (i - 1) * SIGN_STEP, SIGN_Y + up
            back:icon(one.sign, (x - SIGN_SIZE / 2) * F.u, (y - SIGN_SIZE / 2) * F.u, SIGN_SIZE * F.u, SIGN_COLOR)
            icons[i], times[i] = place(F, x, y), one
            icons[i].condition = i
        end
        return AilmentTimeUI.draw(icons, times, bars, nil, s)
    end } }
end

Example.KINDS = {}
for kind in pairs(EXAMPLES) do Example.KINDS[kind] = true end

local ON_LEATHER = { augment = true, skill = true, ring = true, gear = true, food = true, camp = true }
function Example.on_leather(kind) return ON_LEATHER[kind] == true end

-- The last one laid out: its parts and what they were made of.
local kept

local function is_kept(kind, focus, w, h, box, values)
    if kept == nil or kept.kind ~= kind or kept.focus ~= focus or kept.w ~= w or kept.h ~= h
            or kept.epoch ~= Gfx.epoch() or kept.lang ~= i18n.lang() or kept.x0 ~= box.x0 or kept.y0 ~= box.y0
            or kept.x1 ~= box.x1 or kept.y1 ~= box.y1 or kept.opacity ~= SceneText.OPACITY
            or kept.hit_opacity ~= SceneText.HIT_OPACITY then return false end
    for k, v in pairs(values) do
        if kept.values[k] ~= v then return false end
    end
    for k in pairs(kept.values) do
        if values[k] == nil then return false end
    end
    return true
end

local function draw(kind, settings, box, focus)
    local w, h = Gfx.display()
    if w == nil then return end
    local real = Gfx.imgui.get_window_draw_list()
    local parts
    if is_kept(kind, focus, w, h, box, settings.values) then
        parts = kept.parts
    else
        local F = { w = w, h = h, u = h / GUI_H, box_w = box.x1 - box.x0, box_h = box.y1 - box.y0 }
        parts, kept, lacking = {}, nil, false
        for i, part in ipairs(EXAMPLES[kind](settings, focus)) do
            parts[i] = laid(real, part, settings, F, box, Example.on_leather(kind)) or false
        end
        if not lacking then
            kept = { parts = parts, kind = kind, focus = focus, w = w, h = h, epoch = Gfx.epoch(), lang = i18n.lang(),
                x0 = box.x0, y0 = box.y0, x1 = box.x1, y1 = box.y1, opacity = SceneText.OPACITY,
                hit_opacity = SceneText.HIT_OPACITY, values = {} }
            for k, v in pairs(settings.values) do kept.values[k] = v end
        end
    end
    -- only when every part of it is there
    for _, p in ipairs(parts) do
        if p then
            for _, c in ipairs(p.calls) do put(real, c, p.dx, p.dy, box) end
        end
    end
end

function Example.draw(kind, settings, box, focus)
    local ok, err = pcall(draw, kind, settings, box, focus)
    if ok then return nil end
    return tostring(err)
end

return Example
