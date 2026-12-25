-- The pen of the full screen's journal (ui/screen_journal.lua, ui/journal_tabs.lua), of the journal's window
-- (ui/journal.lua) and of the settings window (ui/settings_window.lua): what their pages are made of, texts, section
-- titles, bars, crests, badges, key signs and the hints of the keys, the list at the left and the strip a chosen row
-- lies on, placed in the window's own units, and where such a window goes. No game logic and no texts of its own.
-- A unit is a pixel of the design (the journal is Pen.W x Pen.H units on a 1440 px high display) times what the window
-- is drawn at; every place and size below is in units from the window's top left corner, and px is a font size in
-- units. So a page is laid out once and is the same on every display; only the widths of the texts are measured.
-- On the full screen a unit is one of the game's menus', 1920 x 1080 of them on the picture, the corner that field's;
-- a font size there is the game's divided by Skin.FONT_K (Pen.font).
-- Draws through a kit (ui/kit.lua) in both looks. What the old one (imgui) has no pictures for keeps its place, empty:
-- there a member's name has his colour, a sign is the key's or the button's name in letters.
--
--   Pen.place(values, missing, w, h, top, share) -> x, y, w, h, u, scale    where a window of w x h units goes, in
--                                pixels, how many a unit takes and the scale of its kit: at the setting's scale, as
--                                large as what fits a 16:9 display put into this one less EDGE at each side, and at
--                                most `share` of that one's width (nil: no such limit); in the middle, its top `top` of
--                                the display's height from the top (less where it is too high for that)
--   Pen.new(k, u, sign, missing) -> p    k: the kit of the window; u: pixels a unit; sign(vk) -> tag|nil, name: the
--                                sign in the game (game/key_signs.lua) of a key, or of the gamepad's button that does
--                                what the key does, and its name in letters (nil: a key's number); missing: as
--                                Kit.try's
--   p:on_screen(o) -> p          a pen for a part of the full screen, drawn as the game's menus: their dimmer white,
--                                their lines under the rows and the titles, their light under what is chosen. o = { x,
--                                y (where its corner is, in this pen's units), k (how many of those a unit of its own
--                                is, default 1), w (its width in its own units: its pages reach from 0 to that), list_w
--                                (its list's), hits, light }. hits: the table each of its buttons is added to for the
--                                mouse, as { id, x0, y0, x1, y1 } in pixels of the picture; nothing is clicked in it.
--                                light(x0, y0, x1, y1): draws the light under what is chosen, in pixels too (nil: it
--                                stands still, as bright as the game's gets)
--   p.x0, p.x1, p.list_w         its pages' sides and its list's width; p.screen: whether it is one of on_screen's
--   Pen.font(size) -> px         the font size to ask for to have the one the game's menus say
--   p:width(s, px) -> units;  p:fit(s, w, px) -> s, cut with "…" to be at most w wide
--   p:text(x, y, s, px, color[, w]) -> where it ends    at most w wide (nil: as it is)
--   p:right(x, y, s, px, color[, w]) -> where it starts    the same with its right end at x
--   p:number(x, y, s, px, color, w) -> where it starts    a number with its right end at x: never cut, smaller when w
--                                is not room enough
--   p:middle(x, y, s, px, color, w)    a text at most w wide with its middle, both ways, at x, y
--   p:counted(x, y, name, times, px, color, w[, times_color]) -> where it ends    "name ×4" at most w wide: the name
--                                gives way, how many stays; times nil: the name alone
--   p:px_in(s, px, least, w) -> px    the size from px down to least that s fits w in; least when it fits in none
--   p:melting(x, y, s, px, color, edge, soft)    a text that goes under a sheet whose edge is at `edge`: over the last
--                                `soft` units before it the letters get fainter, one that would cross it is not there
--   p:rule(x0, x1, y)            the line under a row or a title; p:upright(x, y0, y1) the one down a column's left
--   p:scroll(x, y0, y1, from, share)    the scroll bar, its middle at x: `from` (0..1) of what there is is above what
--                                is seen, `share` of it is seen
--   p:rect(x0, y0, x1, y1, color);  p:diamond(x, y, size), white, its corner at x, y
--   p:has_icon(name) -> boolean    whether the game draws a sign of this damage type here;  p:icon(name, x, y, size,
--                                color) draws it
--   p:title(x0, x1, y, s, color, note)    a section's title over a vine, note at the right
--   p:name_color(who, plain) -> color   a member's name: `plain` (white) beside his crest, his colour where there is
--                                none; who = { kind, job, shade }, nil or nobody of the party: `plain`
--   p:crest(who, x, y, size), p:badge(number, x, y, size) -> whether there is such a picture
--   p:share(x, y, w, who, share, h)     the bar of a member's colour, h: thinner or thicker than usual (1)
--   p:bar(x, y, w, color, share, h)     the same in a colour. y: its top, Pen.BAR_H x h under which it ends
--   p:thread(x, y0, y1, who)     a thin upright line of his colour
--   p:sign(vk, cx, cy, px, room)       a key's sign, its middle at cx, cy, by words of the size px; room: how wide its
--                                name may be, smaller to fit it;  p:sign_width(vk, px) -> how wide it is
--   p:button(id, x0, y0, x1, y1) -> whether it was clicked
--   p:sign_button(id, vk, x, y) -> where it starts, whether it was clicked    a key's sign with its right end at x, its
--                                middle at y, by words of a hint's size
--   p:hints(x, y, list) -> id|nil    what the keys at the bottom do, the last one's right end at x, the words' top at
--                                y: list = { { word, { id, vk }[, { id, vk }...] } } from the right, a word and before
--                                it the signs of its keys, one or pairs; the id of the button clicked: a pair's signs
--                                are a button each, a single key's sign is one with its word. A pair that is two ways
--                                of the gamepad's cross is one sign, a half of it the button of each (the upper, the
--                                left: the first)
--   p:hints_width(list) -> units how wide they are
--   p:strip(x0, y0, x1, y1, alpha)    what is chosen lies on it; alpha: 0..1, default 1 (the full screen: none, and
--                                the light reaches a little past the row given, as the game's)
--   p:list(rows, sel, y)         the list at the left, from y down, the chosen row on its strip: rows = { { name,
--                                times|nil, under, note|nil, badge|nil | who|nil } }; what is chosen by a click goes to
--                                the kit's actions (select). With more than Pen.LIST_ROWS rows it goes along with the
--                                choice, which is in the middle but at the ends, and has a scroll bar. On the full
--                                screen: a line under each row, no badges, the ids "sel:<index>"
--   Pen.share_lines(needs, lines) -> { n }    `lines` lines shared among those who need needs[i] of them, one each in
--                                turn, the first first
--   Pen.TEXT_MIDDLE              a text's middle from its top, in font sizes
--   Pen.COLORS                   the colours of the pages
local Skin = require("DD2DamageMeter/native/skin")
local Gfx = require("DD2DamageMeter/ui/gfx")
local Kit = require("DD2DamageMeter/ui/kit")

local Pen = {}
Pen.__index = Pen

Pen.W, Pen.H = 1568, 980
Pen.LEFT, Pen.RIGHT = 78, 1490     -- the pages' sides
Pen.LIST_ROWS = 10

function Pen.font(size)
    return size / Skin.FONT_K
end

-- As the game's menus have them (ImU32, 0xAABBGGRR).
local C = {
    white = 0xFFF3FBFF, sand = 0xFFA0BED2, quiet = 0xFF8DA6B8, dim = 0xFF7E93A3,
    gold = 0xFF6EB4DC, lilac = 0xFFDCAAC8, green = 0xFF9AC8AA, bad = 0xFF7C86E8, good = 0xFF8ADB9F,
    heal = 0xFF78C88C, rest = 0xFF8A8F96,
    name = 0xFF969C9F,                    -- in a list, not chosen
    hint = 0xFFBEC4C7, line = 0xFF33465A, thumb = 0xFF6A726E,
    tab_on = 0xFFBFC8CA, tab = 0xFF5F6E78, tab_off = 0xFF343D43,
}
Pen.COLORS = C

-- The same on the full screen: the game's menus have their white and their beige far from opaque, and the game blends
-- in linear light, so that a little alpha is a lot to see. What is not here stays.
local INK = {
    [C.white] = 0x99F3FBFF, [C.name] = 0x59F3FBFF, [C.sand] = 0x65B6D6EC, [C.quiet] = 0x65B6D6EC,
    [C.dim] = 0x40B6D6EC, [C.tab_on] = 0x99F3FBFF, [C.tab] = 0x1CF3FBFF, [C.tab_off] = 0x0AF3FBFF,
    [C.gold] = 0xFF5CB2DE, [C.lilac] = 0xFFD6A0BA, [C.green] = 0xFF8CC8A8,
    [C.good] = 0xFF6EC878, [C.bad] = 0xFF5462DE,
}

local CUT = "…"
local BAR_H = 8.25                        -- the height a bar is asked with: as thick as the game's own
Pen.BAR_H = BAR_H
local GAME_BAR = 6.1875                   -- the same in the full screen's units
local VINE_Y, VINE_H = 36, 20             -- under a section's title
local RULE_Y = 33                         -- the full screen's line there
local THREAD_W, THREAD_ALPHA = 3, 0xC0
local SIGN_W = Skin.KEY.w * Skin.FONT_K   -- a key's sign by words of the size 1
local LETTERS = 0.8                       -- a key's name against the words beside it
local LEAST_NUMBER = 0.5                  -- how much smaller a number can get

-- The list: a row, its strip and what is on it, all with their middles at the strip's (MIDDLE from the row's top).
local ROW, STRIP, MIDDLE = 74, 72, 36
local LIST_W, STRIP_OUT = 330, 14
local BADGE, BADGE_X, CREST, CREST_X = 64, -4, 50, 4
local NAME_X, NAME_PX, UNDER_PX, NOTE_PX = 70, 20, 17, 17
local LINES = 26                          -- from the middle of the name to that of the line under it
local GAP = 14
local SCROLL_X, SCROLL_W = 22, 3          -- right of the list
local TEXT_MIDDLE = 0.485                 -- a text's middle from its top, in font sizes
Pen.TEXT_MIDDLE = TEXT_MIDDLE

-- The hints: a word, before it the signs of its keys.
local HINT_PX, SIGN_PX = 19, 20
local SIGN_GAP, SIGN_APART, HINT_APART = 10, 3, 22
local SIGN_HALF = 15                      -- how far a sign reaches up and down, and its button
Pen.SIGN_GAP = SIGN_GAP
Pen.HINT_MIDDLE = TEXT_MIDDLE * HINT_PX   -- the middle of a hint from the top of its words

local UNIT = 80 * Kit.FONT_SIZE / Pen.W   -- pixels a unit at the scale 1
local BASE_W, BASE_H, EDGE = 1920, 1080, 16

-- The full screen's: how far the light reaches past a row (left and up and down; right, where it fades out), in the
-- game's units, and its share at its brightest; the scroll bar, three thin lines on lines, the part that is seen
-- brighter and with a cap at each end: { from its middle, to there, colour }.
local LIGHT_OUT, LIGHT_RIGHT, LIGHT = 4, 22, 0x40 / 255
local TRACK = { { -3.6, -2.1, 0x0BF3FBFF }, { -0.9, 0.9, 0x10F3FBFF }, { 2.1, 3.3, 0x0FF3FBFF } }
local THUMB = { { -4.2, -2.4, 0x28F3FBFF }, { -0.9, 0.9, 0x32F3FBFF }, { 2.4, 4.2, 0x1CF3FBFF } }
local CAP_W, CAP_H, CAP = 6, 1.5, 0x20F3FBFF

local PARTY = { player = true, pawn = true }
local GREY = 0x28                         -- a colour is a grey one when its channels are closer than this

function Pen.place(values, missing, w, h, top, share)
    local f = Gfx.factor()
    local dw, dh = Kit.display_size(missing)
    if not dw then dw, dh = BASE_W * f, BASE_H * f end
    local most = math.min((BASE_W - 2 * EDGE) / w, (BASE_H - 2 * EDGE) / h, (share or 1) * BASE_W / w)
    local u = math.min(Gfx.scale(values) * UNIT, f * most)
    w, h = Kit.round(w * u), Kit.round(h * u)
    return Kit.round((dw - w) / 2), Kit.round(math.min(dh * top, (dh - h) / 2)), w, h, u, u / UNIT
end

-- A key without a sign and without a name given: its number, so that the place is not empty.
local function plain_sign(vk)
    return nil, string.format("0x%02X", vk)
end

function Pen.new(k, u, sign, missing)
    return setmetatable({ k = k, u = u, asked = sign or plain_sign, missing = missing, dx = 0, dy = 0,
        x0 = Pen.LEFT, x1 = Pen.RIGHT, list_w = LIST_W }, Pen)
end

function Pen:on_screen(o)
    local u = self.u
    return setmetatable({ k = self.k, u = u * (o.k or 1), asked = self.asked, missing = self.missing,
        dx = self.dx + o.x * u, dy = self.dy + o.y * u, x0 = 0, x1 = o.w, list_w = o.list_w or LIST_W,
        screen = true, hits = o.hits or {}, light = o.light, game_u = self.game_u or u }, Pen)
end

-- A place in pixels of the picture.
local function at(self, x, y)
    local k, u = self.k, self.u
    return k.x + self.dx + x * u, k.y + self.dy + y * u
end

local function ink(self, color)
    return self.screen and INK[color] or color
end

-- Texts ---------------------------------------------------------------------------------------------

function Pen:width(s, px)
    return self.k:width(s, px * self.u) / self.u
end

function Pen:fit(s, w, px)
    return self.k:fit(s, math.max(0, w) * self.u, px * self.u, CUT)
end

local function put(self, x, y, s, px, color)
    x, y = at(self, x, y)
    self.k:text(x, y, ink(self, color), s, px * self.u)
end

function Pen:text(x, y, s, px, color, w)
    if w ~= nil then s = self:fit(s, w, px) end
    if s == nil or s == "" then return x end
    put(self, x, y, s, px, color)
    return x + self:width(s, px)
end

function Pen:right(x, y, s, px, color, w)
    if w ~= nil then s = self:fit(s, w, px) end
    if s == nil or s == "" then return x end
    local from = x - self:width(s, px)
    put(self, from, y, s, px, color)
    return from
end

function Pen:number(x, y, s, px, color, w)
    local wide = self:width(s, px)
    if wide > w then
        local small = px * math.max(LEAST_NUMBER, w / wide)
        -- its middle stays where the other numbers of the row have theirs
        return self:right(x, y + (px - small) * TEXT_MIDDLE, s, small, color)
    end
    return self:right(x, y, s, px, color)
end

function Pen:middle(x, y, s, px, color, w)
    s = self:fit(s, w, px)
    self:text(x - self:width(s, px) / 2, y - TEXT_MIDDLE * px, s, px, color)
end

function Pen:counted(x, y, name, times, px, color, w, times_color)
    if times == nil then return self:text(x, y, name, px, color, w) end
    local space = self:width(" ", px)
    local ends = self:text(x, y, name, px, color, w - space - self:width(times, px))
    return self:text(ends + space, y, times, px, times_color or color)
end

function Pen:px_in(s, px, least, w)
    while px > least and self:width(s, px) > w do px = math.max(least, px - 1) end
    return px
end

-- `color` at `share` of its alpha.
local function fainter(color, share)
    return (color & 0xFFFFFF) | (math.floor((color >> 24) * math.max(0, math.min(1, share)) + 0.5) << 24)
end

function Pen:melting(x, y, s, px, color, edge, soft)
    color = ink(self, color)
    local whole, from = nil, x -- the letters before the soft part are one text
    for _, cp in utf8.codes(s) do
        local letter = utf8.char(cp)
        local ends = x + self:width(letter, px)
        if ends > edge then break end
        local share = (edge - (x + ends) / 2) / soft
        if share >= 1 then
            whole = (whole or "") .. letter
        elseif letter ~= " " then
            put(self, x, y, letter, px, fainter(color, share))
        end
        x = ends
    end
    if whole then put(self, from, y, whole, px, color) end
end

function Pen:rect(x0, y0, x1, y1, color)
    x0, y0 = at(self, x0, y0)
    x1, y1 = at(self, x1, y1)
    self.k:rect(x0, y0, x1, y1, ink(self, color))
end

function Pen:rule(x0, x1, y)
    local px0, py = at(self, x0, y)
    self.k.dl:screen_line("row", px0, at(self, x1, y), py, 1)
end

function Pen:upright(x, y0, y1)
    local px, py0 = at(self, x, y0)
    local _, py1 = at(self, x, y1)
    self.k.dl:upright(px, py0, py1, 1)
end

function Pen:scroll(x, y0, y1, from, share)
    -- its lines are as thick in every part of the screen
    local t = self.game_u / self.u
    local function lines(list, top, bottom)
        for _, l in ipairs(list) do self:rect(x + l[1] * t, top, x + l[2] * t, bottom, l[3]) end
    end
    local h = y1 - y0
    local top, bottom = y0 + h * from, y0 + h * math.min(1, from + share)
    lines(TRACK, y0, top)
    lines(THUMB, top, bottom)
    lines(TRACK, bottom, y1)
    self:rect(x - CAP_W * t, top, x + CAP_W * t, top + CAP_H * t, CAP)
    self:rect(x - CAP_W * t, bottom - CAP_H * t, x + CAP_W * t, bottom, CAP)
end

function Pen:title(x0, x1, y, s, color, note)
    local k, u = self.k, self.u
    local right = note and self:right(x1, y + 1, note, 18, C.sand) or x1
    self:text(x0, y, s, 20, color, right - GAP - x0)
    if self.screen then return self:rule(x0, x1, y + RULE_Y) end
    local px0, py = at(self, x0, y + VINE_Y)
    local px1 = at(self, x1, y)
    if k.native then k.dl:vine(px0 - 2 * u, px1, py, VINE_H * u) else k:line(px0, px1, py) end
end

function Pen:diamond(x, y, size)
    local cx, cy = at(self, x + size / 2, y + size / 2)
    Kit.diamond(self.missing, self.k.dl, cx, cy, size / 2 * self.u, ink(self, C.white))
end

-- Asked with a colour of no alpha the list draws nothing and only answers.
function Pen:has_icon(name)
    return self.k.native and self.k.dl:icon(name, 0, 0, 1, 0) == true
end

function Pen:icon(name, x, y, size, color)
    x, y = at(self, x, y)
    self.k.dl:icon(name, x, y, size * self.u, ink(self, color))
end

-- Whose it is ---------------------------------------------------------------------------------------

function Pen:name_color(who, plain)
    if who == nil or not PARTY[who.kind] then return plain or C.white end
    if self.k.native then return plain or C.white end
    return Kit.actor_text(who.kind, who.job, who.shade)
end

function Pen:crest(who, x, y, size)
    if not (self.k.native and who ~= nil and PARTY[who.kind]) then return false end
    x, y = at(self, x, y)
    self.k.dl:crest(who.job, x, y, size * self.u)
    return true
end

function Pen:badge(number, x, y, size)
    if not self.k.native or number == nil then return false end
    x, y = at(self, x, y)
    return self.k.dl:badge(number, x, y, size * self.u) == true
end

function Pen:bar(x, y, w, color, share, h, bright)
    local u, high = self.u, BAR_H * (h or 1)
    x, y = at(self, x, y)
    if self.screen then
        -- of the game's thickness in every part of the screen, about the same middle
        local thick = GAME_BAR * (h or 1) * self.game_u
        self.k:bar(x, y + high * u / 2 - thick / 2, w * u, thick, color, share, nil, bright)
    else
        self.k:bar(x, y, w * u, high * u, color, share, nil, bright)
    end
end

function Pen:share(x, y, w, who, share, h)
    self:bar(x, y, w, Kit.actor_color(who.kind, who.job, who.shade), share, h, Kit.bar_bright(who.kind, who.shade))
end

-- `color` with its largest channel at 230 × bright, without alpha: a vocation's colour is a dark one, a thin line of it
-- has to glow as the bars do. A grey stays as it is: lifted it would be white, the brightest of all.
local function glowing(color, bright)
    local r, g, b = color & 0xFF, (color >> 8) & 0xFF, (color >> 16) & 0xFF
    local top = math.max(r, g, b, 1)
    if top - math.min(r, g, b) < GREY then return color & 0xFFFFFF end
    local out = 0
    for shift = 0, 16, 8 do out = out | (math.floor(((color >> shift) & 0xFF) * 230 * bright / top + 0.5) << shift) end
    return out
end

function Pen:thread(x, y0, y1, who)
    local color = Kit.actor_color(who.kind, who.job, who.shade)
    if self.k.native then color = glowing(color, Kit.bar_bright(who.kind, who.shade)) end
    self:rect(x, y0, x + THREAD_W, y1, (color & 0xFFFFFF) | (THREAD_ALPHA << 24))
end

-- Keys and the mouse --------------------------------------------------------------------------------

local function width_of(self, tag, name, px)
    if self.k.native and tag then return SIGN_W * px end
    return self:width(name, LETTERS * px)
end

local function put_sign(self, tag, name, cx, cy, px, room)
    local k, u = self.k, self.u
    if k.native and tag then
        cx, cy = at(self, cx, cy)
        k.dl:key(tag, cx, cy, px * u)
        return
    end
    local size = LETTERS * px
    local w = self:width(name, size)
    if room and w > room then size, w = size * room / w, room end
    self:text(cx - w / 2, cy - TEXT_MIDDLE * size, name, size, C.hint)
end

function Pen:sign_width(vk, px)
    local tag, name = self.asked(vk)
    return width_of(self, tag, name, px)
end

function Pen:sign(vk, cx, cy, px, room)
    local tag, name = self.asked(vk)
    put_sign(self, tag, name, cx, cy, px, room)
end

function Pen:button(id, x0, y0, x1, y1)
    local px0, py0 = at(self, x0, y0)
    if self.screen then
        local px1, py1 = at(self, x1, y1)
        self.hits[#self.hits + 1] = { id, px0, py0, px1, py1 }
        return false
    end
    return self.k:button(id, px0, py0, (x1 - x0) * self.u, (y1 - y0) * self.u)
end

function Pen:sign_button(id, vk, x, y)
    local w = self:sign_width(vk, SIGN_PX)
    local clicked = self:button(id, x - w, y - SIGN_HALF, x, y + SIGN_HALF)
    self:sign(vk, x - w / 2, y, SIGN_PX)
    return x - w, clicked
end

-- The one sign of two ways of the gamepad's cross, and its name in letters; nil for any other two keys.
local function both_ways(self, first, second)
    local a, a_name = self.asked(first[2])
    local b, b_name = self.asked(second[2])
    local tag = Skin.PAD_PAIR[a] and Skin.PAD_PAIR[a][b]
    if tag == nil then return nil end
    return tag, a_name .. "/" .. b_name
end

-- Two keys of one hint, the second one's right end at x, their middle at y -> where they start, the id clicked.
local function pair(self, first, second, x, y)
    local tag, name = both_ways(self, first, second)
    if tag == nil then
        local at, one, two
        at, two = self:sign_button(second[1], second[2], x, y)
        at, one = self:sign_button(first[1], first[2], at - SIGN_APART, y)
        return at, one and first[1] or two and second[1] or nil
    end
    local w = width_of(self, tag, name, SIGN_PX)
    local x0, y0, y1, picked = x - w, y - SIGN_HALF, y + SIGN_HALF, nil
    if tag == "POV_UD" then
        if self:button(first[1], x0, y0, x, y) then picked = first[1] end
        if self:button(second[1], x0, y, x, y1) then picked = second[1] end
    else
        if self:button(first[1], x0, y0, x0 + w / 2, y1) then picked = first[1] end
        if self:button(second[1], x0 + w / 2, y0, x, y1) then picked = second[1] end
    end
    put_sign(self, tag, name, x0 + w / 2, y, SIGN_PX)
    return x0, picked
end

function Pen:hints(x, y, list)
    local middle, picked = y + TEXT_MIDDLE * HINT_PX, nil
    for _, hint in ipairs(list) do
        local word = hint[1]
        local at = x - self:width(word, HINT_PX)
        local from = at - SIGN_GAP
        if #hint == 2 then
            local id, vk = hint[2][1], hint[2][2]
            from = from - self:sign_width(vk, SIGN_PX)
            -- the word is as good as its key's sign for the mouse
            if self:button(id, from, middle - SIGN_HALF, x, middle + SIGN_HALF) then picked = id end
            self:sign(vk, (from + at - SIGN_GAP) / 2, middle, SIGN_PX)
        else
            for i = #hint - 1, 2, -2 do
                local start, id = pair(self, hint[i], hint[i + 1], from, middle)
                from, picked = i > 2 and start - SIGN_GAP or start, id or picked
            end
        end
        self:text(at, y, word, HINT_PX, C.hint)
        x = from - HINT_APART
    end
    return picked
end

function Pen:hints_width(list)
    local w = (#list - 1) * HINT_APART
    for _, hint in ipairs(list) do
        w = w + self:width(hint[1], HINT_PX)
        if #hint == 2 then w = w + SIGN_GAP + self:sign_width(hint[2][2], SIGN_PX) end
        for i = 2, #hint - 1, 2 do
            local tag, name = both_ways(self, hint[i], hint[i + 1])
            w = w + SIGN_GAP + (tag and width_of(self, tag, name, SIGN_PX)
                or self:sign_width(hint[i][2], SIGN_PX) + SIGN_APART + self:sign_width(hint[i + 1][2], SIGN_PX))
        end
    end
    return w
end

function Pen:strip(x0, y0, x1, y1, alpha)
    local k = self.k
    x0, y0 = at(self, x0, y0)
    x1, y1 = at(self, x1, y1)
    if self.screen then
        local g = self.game_u
        x0, y0, x1, y1 = x0 - LIGHT_OUT * g, y0 - LIGHT_OUT * g, x1 + LIGHT_RIGHT * g, y1 + LIGHT_OUT * g
        if self.light then self.light(x0, y0, x1, y1) else k.dl:glow(x0, y0, x1, y1, LIGHT) end
    elseif k.native then k.dl:strip(x0, y0, x1, y1, alpha)
    else k:selected(x0, y0, x1, y1, Kit.COLORS.bronze, alpha) end
end

-- The list ------------------------------------------------------------------------------------------

local function list_row(self, r, y, on)
    local x, middle = Pen.LEFT, y + MIDDLE
    if r.badge then
        self:badge(r.badge, x + BADGE_X, middle - BADGE / 2, BADGE)
    elseif r.who then
        self:crest(r.who, x + CREST_X, middle - CREST / 2, CREST)
    end
    local name_y = middle - LINES / 2 - TEXT_MIDDLE * NAME_PX
    local under_y = middle + LINES / 2 - TEXT_MIDDLE * UNDER_PX
    local quiet = on and C.white or C.sand
    local note_y = middle - LINES / 2 - TEXT_MIDDLE * NOTE_PX
    local right = r.note and self:right(x + LIST_W, note_y, r.note, NOTE_PX, quiet) - GAP or x + LIST_W
    local color = self:name_color(r.who, on and C.white or C.name)
    local times = r.times and " " .. r.times or ""
    local name_x = x + NAME_X
    local ends = self:text(name_x, name_y, r.name, NAME_PX, color, right - name_x - self:width(times, NAME_PX))
    if r.times then self:text(ends + self:width(" ", NAME_PX), name_y, r.times, NAME_PX, color) end
    self:text(name_x, under_y, r.under, UNDER_PX, quiet, x + LIST_W - name_x)
end

-- The full screen's: a line under each row, a member's crest before his name, no picture of an enemy (the chosen one's
-- card has it); the names start at the left side where no row has a crest.
local SCREEN = { name = 22, under = 17, note = 18.5, name_y = 24, under_y = 52, line = 71.5, x = 6, end_x = 12,
                 crest = 46, crest_x = 4, crest_room = 62 }

local function screen_list(self, rows, sel, y, top)
    local z, n, shown = SCREEN, #rows, Pen.LIST_ROWS
    local x0, x1, name_x = self.x0, self.x0 + self.list_w, self.x0 + z.x
    for _, r in ipairs(rows) do
        if r.who then name_x = x0 + z.crest_room break end
    end
    local right = x1 - z.end_x
    for i = top, math.min(n, top + shown - 1) do
        local r, ry, on = rows[i], y + (i - top) * ROW, i == sel
        if on then self:strip(x0, ry + 2, x1, ry + z.line - 3) end
        self:button("sel:" .. i, x0, ry, x1, ry + ROW)
        if r.who then self:crest(r.who, x0 + z.crest_x, ry + (z.name_y + z.under_y - z.crest) / 2, z.crest) end
        local name_room = right
        if r.note then
            local note_y = ry + z.name_y - TEXT_MIDDLE * z.note
            name_room = self:right(right, note_y, r.note, z.note, on and C.white or C.sand) - GAP
        end
        self:counted(name_x, ry + z.name_y - TEXT_MIDDLE * z.name, r.name, r.times, z.name, on and C.white or C.name,
            name_room - name_x)
        self:text(name_x, ry + z.under_y - TEXT_MIDDLE * z.under, r.under, z.under, C.sand, right - name_x)
        self:rule(x0, x1, ry + z.line)
    end
    if n > shown then self:scroll(x1 + SCROLL_X, y, y + shown * ROW, (top - 1) / n, shown / n) end
end

function Pen:list(rows, sel, y)
    local n, shown = #rows, Pen.LIST_ROWS
    local top = math.max(1, math.min(sel - shown // 2, n - shown + 1))
    local x0, x1 = Pen.LEFT - STRIP_OUT, Pen.LEFT + LIST_W + STRIP_OUT
    if self.screen then return screen_list(self, rows, sel, y, top) end
    for i = top, math.min(n, top + shown - 1) do
        local ry = y + (i - top) * ROW
        if i == sel then self:strip(x0, ry, x1, ry + STRIP) end
        if self:button("jrow:" .. i, x0, ry, x1, ry + STRIP) then self.k.actions.select = i end
        list_row(self, rows[i], ry, i == sel)
    end
    if n <= shown then return end
    local x, h = Pen.LEFT + LIST_W + SCROLL_X, shown * ROW - (ROW - STRIP)
    self:rect(x, y, x + SCROLL_W, y + h, C.line)
    self:rect(x, y + h * (top - 1) / n, x + SCROLL_W, y + h * (top - 1 + shown) / n, C.thumb)
end

function Pen.share_lines(needs, lines)
    local out, left = {}, math.max(0, lines)
    for i = 1, #needs do out[i] = 0 end
    while left > 0 do
        local given = false
        for i, need in ipairs(needs) do
            if left > 0 and out[i] < need then out[i], left, given = out[i] + 1, left - 1, true end
        end
        if not given then break end
    end
    return out
end

return Pen
