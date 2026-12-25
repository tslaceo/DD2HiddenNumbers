-- The pen of the mod's screen: what its pages are made of, texts, section titles, bars, crests, badges, the signs of
-- keys, and the list at the left of a page. The journal's pages draw with it (ui/screen_journal.lua,
-- ui/journal_tabs.lua), the rest of the screen its signs. No game logic and no texts of its own.
-- A place or a size is in units from the pen's own corner: on the screen a unit is one of the game's menus', 1920 x 1080
-- of them on the picture; a page can have larger ones. px is a font size in units, the game's divided by Skin.FONT_K
-- (Pen.font). So a page is laid out once and is the same on every display; only the widths of the texts are measured.
-- Draws through a kit (ui/kit.lua).
--
--   Pen.new(k, u, sign) -> p     k: the kit of the field; u: pixels a unit; sign(vk) -> tag|nil, name: the sign in the
--                                game (game/key_signs.lua) of a key, or of the gamepad's button that does what the key
--                                does, and its name in letters (nil: a key's number)
--   p:on_screen(o) -> p          a pen for one part of it, drawn as the game's menus: their dimmer white, their lines
--                                under the rows, their light under what is chosen. o = { x, y (where its corner is, in
--                                this pen's units), k (how many of those a unit of its own is, default 1),
--                                w (its width in its own units: its pages reach from 0 to that), list_w (its list's),
--                                hits, light, kept }. hits: the table each of its buttons is added to for the mouse, as
--                                { id, x0, y0, x1, y1 } in pixels of the picture. light(x0, y0, x1, y1): draws the light
--                                under what is chosen, in pixels too (nil: it stands still, as bright as the game's
--                                gets). kept: where its list was, as Pen.top has it. All of the below but the texts and
--                                the signs is for such a pen alone
--   p.x0, p.x1, p.list_w         its pages' sides and its list's width
--   Pen.font(size) -> px         the font size to ask for to have the one the game's menus say
--   p:width(s, px[, narrow]) -> units;  p:fit(s, w, px[, narrow]) -> s, cut with "…" to be at most w wide; narrow, here
--                                and below: how much of their width the letters have (default 1)
--   p:narrow(s, px, w) -> narrow, whole    how narrow the letters of s are to be for it to have room in w, no less than
--                                SceneText.fitted makes them, and whether it has: else it is still to be cut
--   p:text(x, y, s, px, color[, w[, narrow]]) -> where it ends    at most w wide (nil: as it is)
--   p:right(x, y, s, px, color[, w[, narrow]]) -> where it starts    the same with its right end at x
--   p:number(x, y, s, px, color, w) -> where it starts    a number, or the heading over some, with its right end at x:
--                                never cut; its letters are narrower when w is not room enough, and past the least
--                                width they may have it is smaller too, on the same lower line
--   p:middle(x, y, s, px, color, w)    a text at most w wide with its middle, both ways, at x, y
--   p:counted(x, y, name, times, px, color, w[, times_color[, narrow]]) -> where it ends    "name ×4" at most w wide:
--                                the name gives way, how many stays; times nil: the name alone
--   p:melting(x, y, s, px, color, edge, soft)    a text that goes under a sheet whose edge is at `edge`: over the last
--                                `soft` units before it the letters get fainter, one that would cross it is not there
--   p:rule(x0, x1, y)            the line under a row or a title; p:upright(x, y0, y1) the one down a column's left
--   p:scroll(x, y0, y1, from, share)    the scroll bar, its middle at x: `from` (0..1) of what there is is above what
--                                is seen, `share` of it is seen
--   p:rect(x0, y0, x1, y1, color);  p:diamond(x, y, size), white, its corner at x, y
--   p:has_icon(name) -> boolean    whether the game has a sign of this damage type;  p:icon(name, x, y, size, color)
--                                draws it
--   p:frieze(x0, x1, y, px, line_y)    the game's patterned strip behind a heading over all of x0 to x1, a little
--                                longer; px: the size of its words, y: their middle. Drawn before them. Without the
--                                game's picture a line under them, at line_y
--   p:title(x0, x1, y, s, color, note)    a section's title on such a strip, note at the right; Pen.TITLE_PX and
--                                Pen.NOTE_PX: their sizes
--   p:crest(who, x, y, size), p:badge(number, x, y, size, alpha) -> whether there is such a picture; who = { kind,
--                                job, shade }: nobody of the party has none; alpha: 1 by default
--   p:share(x, y, w, who, share, h)     the bar of a member's colour, h: thinner or thicker than usual (1)
--   p:bar(x, y, w, color, share, h)     the same in a colour. y: its top, Pen.BAR_H x h under which it ends
--   p:thread(x, y0, y1, who)     a thin upright line of his colour
--   p:sign(vk, cx, cy, px, room)       a key's sign, its middle at cx, cy, by words of the size px; room: how wide its
--                                name may be, narrower to fit it;  p:sign_width(vk, px) -> how wide it is
--   p:button(id, x0, y0, x1, y1)       a place for the mouse
--   p:strip(x0, y0, x1, y1)      the light under what is chosen; it reaches a little past the row given, as the game's
--   p:list(rows, sel, y)         the list at the left, from y down: rows = { { name, times|nil, under, note|nil,
--                                who|nil } }, a line under each, the light under the chosen one, the ids "sel:<index>".
--                                With more than Pen.LIST_ROWS rows it goes along with the choice (Pen.top) and has a
--                                scroll bar
--   Pen.top(kept, on, n, shown) -> top    the first row to be seen of a list of n, `shown` of them at a time, `on` the
--                                chosen one. kept: a table that the caller keeps as long as it is the same list; the
--                                list stands where it was then and goes along only as far as the choice would leave it,
--                                so that a row the mouse is on stays under it. A new one, or nil: the choice is in the
--                                middle but at the ends
--   Pen.share_lines(needs, lines) -> { n }    `lines` lines shared among those who need needs[i] of them, one each in
--                                turn, the first first
--   Pen.TEXT_MIDDLE              a text's middle from its top, in font sizes
--   Pen.on_line(px, small)       SceneText.on_line: how much lower the top of a text of the size `small` is than that
--                                of the one of px in whose line it stands
--   Pen.COLORS                   the colours of the pages
local Skin = require("DD2DamageMeter/native/skin")
local Kit = require("DD2DamageMeter/ui/kit")
local Overlay = require("DD2DamageMeter/ui/overlay")
local SceneText = require("DD2DamageMeter/ui/scene_text")

local Pen = {}
Pen.__index = Pen

Pen.LIST_ROWS = 10

function Pen.font(size)
    return size / Skin.FONT_K
end

-- As the game's menus have them (ImU32, 0xAABBGGRR).
local C = {
    white = 0xFFF3FBFF, sand = 0xFFA0BED2, quiet = 0xFF8DA6B8, dim = 0xFF7E93A3,
    gold = 0xFF6EB4DC, green = 0xFF9AC8AA, bad = 0xFF7C86E8, good = 0xFF8ADB9F,
    lilac = Overlay.COLORS.enemy_label,   -- the enemies' and what the party took: the meter's own for them
    heal = 0xFF78C88C, rest = 0xFF8A8F96,
    name = 0xFF969C9F,                    -- in a list, not chosen
    line = 0xFF33465A,
    tab_on = 0xFFBFC8CA, tab = 0xFF5F6E78, tab_off = 0xFF343D43,
}
Pen.COLORS = C

-- The same as a page of the screen has them: the game's menus have their white and their beige far from opaque, and the
-- game blends in linear light, so that a little alpha is a lot to see. What is not here stays.
local INK = {
    [C.white] = 0x99F3FBFF, [C.name] = 0x59F3FBFF, [C.sand] = 0x65B6D6EC, [C.quiet] = 0x65B6D6EC,
    [C.dim] = 0x40B6D6EC, [C.tab_on] = 0x99F3FBFF, [C.tab] = 0x1CF3FBFF, [C.tab_off] = 0x0AF3FBFF,
    [C.gold] = 0xFF5CB2DE, [C.green] = 0xFF8CC8A8, [C.good] = 0xFF6EC878, [C.bad] = 0xFF5462DE,
}

local CUT = "…"
local BAR_H = 8.25                        -- the height a bar is asked with, about whose middle it is drawn
Pen.BAR_H = BAR_H
local GAME_BAR = 6.1875                   -- how thick the game's is, in its menus' units
local TITLE_PX, NOTE_PX = 20, 18          -- a section's title and the note at its end,
Pen.TITLE_PX, Pen.NOTE_PX = TITLE_PX, NOTE_PX
local RULE_Y = 33                         -- and the plain line under them
local FRIEZE_OUT = 6                      -- how far a heading's strip reaches past its words
local THREAD_W, THREAD_ALPHA = 3, 0xC0
local SIGN_W = Skin.KEY.w * Skin.FONT_K   -- a key's sign by words of the size 1
local LETTERS = 0.8                       -- a key's name against the words beside it
local LETTER_COLOR = 0xFFBEC4C7
local GAP = 14
local TEXT_MIDDLE = 0.485                 -- a text's middle from its top, in font sizes
Pen.TEXT_MIDDLE = TEXT_MIDDLE
local on_line = SceneText.on_line
Pen.on_line = on_line

-- The list: a row's height; the names (the note at the right stands on their lower line) and the line under them by
-- their middles, the line under the row, the sides. A member's crest is before his name, no picture of an enemy (the
-- chosen one's card has it); the names start at the left side where no row has a crest.
local ROW, SCROLL_X = 74, 22
local LIST = { name = 22, under = 17, note = 18.5, name_y = 24, under_y = 52, line = 71.5, x = 6, end_x = 12,
               crest = 46, crest_x = 4, crest_room = 62 }

-- How far the light reaches past a row (left and up and down; right, where it fades out), in the game's units, and its
-- share at its brightest; the scroll bar, three thin lines on lines, the part that is seen brighter and with a cap at
-- each end: { from its middle, to there, colour }.
local LIGHT_OUT, LIGHT_RIGHT, LIGHT = 4, 22, 0x40 / 255
local TRACK = { { -3.6, -2.1, 0x0BF3FBFF }, { -0.9, 0.9, 0x10F3FBFF }, { 2.1, 3.3, 0x0FF3FBFF } }
local THUMB = { { -4.2, -2.4, 0x28F3FBFF }, { -0.9, 0.9, 0x32F3FBFF }, { 2.4, 4.2, 0x1CF3FBFF } }
local CAP_W, CAP_H, CAP = 6, 1.5, 0x20F3FBFF

local PARTY = { player = true, pawn = true }
local GREY = 0x28                         -- a colour is a grey one when its channels are closer than this

-- A key without a sign and without a name given: its number, so that the place is not empty.
local function plain_sign(vk)
    return nil, string.format("0x%02X", vk)
end

function Pen.new(k, u, sign)
    return setmetatable({ k = k, u = u, asked = sign or plain_sign, dx = 0, dy = 0 }, Pen)
end

function Pen:on_screen(o)
    local u = self.u
    return setmetatable({ k = self.k, u = u * (o.k or 1), asked = self.asked, dx = self.dx + o.x * u,
        dy = self.dy + o.y * u, x0 = 0, x1 = o.w, list_w = o.list_w, inks = INK, hits = o.hits or {}, light = o.light,
        kept = o.kept, game_u = self.game_u or u }, Pen)
end

-- A place in pixels of the picture.
local function at(self, x, y)
    local k, u = self.k, self.u
    return k.x + self.dx + x * u, k.y + self.dy + y * u
end

local function ink(self, color)
    return self.inks and self.inks[color] or color
end

-- Texts ---------------------------------------------------------------------------------------------

function Pen:width(s, px, narrow)
    return self.k:width(s, px * self.u) / self.u * (narrow or 1)
end

function Pen:fit(s, w, px, narrow)
    return self.k:fit(s, math.max(0, w) / (narrow or 1) * self.u, px * self.u, CUT)
end

function Pen:narrow(s, px, w)
    local size, narrow = SceneText.fitted(px, self:width(s, px), w)
    return narrow, size == px
end

local function put(self, x, y, s, px, color, narrow)
    x, y = at(self, x, y)
    self.k:text(x, y, ink(self, color), s, px * self.u, narrow)
end

function Pen:text(x, y, s, px, color, w, narrow)
    if w ~= nil then s = self:fit(s, w, px, narrow) end
    if s == nil or s == "" then return x end
    put(self, x, y, s, px, color, narrow)
    return x + self:width(s, px, narrow)
end

function Pen:right(x, y, s, px, color, w, narrow)
    if w ~= nil then s = self:fit(s, w, px, narrow) end
    if s == nil or s == "" then return x end
    local from = x - self:width(s, px, narrow)
    put(self, from, y, s, px, color, narrow)
    return from
end

function Pen:number(x, y, s, px, color, w)
    local size, narrow = SceneText.fitted(px, self:width(s, px), w)
    return self:right(x, y + on_line(px, size), s, size, color, nil, narrow)
end

function Pen:middle(x, y, s, px, color, w)
    s = self:fit(s, w, px)
    self:text(x - self:width(s, px) / 2, y - TEXT_MIDDLE * px, s, px, color)
end

function Pen:counted(x, y, name, times, px, color, w, times_color, narrow)
    if times == nil then return self:text(x, y, name, px, color, w, narrow) end
    local space = self:width(" ", px, narrow)
    local ends = self:text(x, y, name, px, color, w - space - self:width(times, px, narrow), narrow)
    return self:text(ends + space, y, times, px, times_color or color, nil, narrow)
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

function Pen:frieze(x0, x1, y, px, line_y)
    local half = px * Skin.FONT_K         -- it is twice as high as the font size, as in the game
    local px0, py0 = at(self, x0 - FRIEZE_OUT, y - half)
    local px1, py1 = at(self, x1 + FRIEZE_OUT, y + half)
    if not self.k.dl:frieze(px0, py0, px1, py1, 1) then self:rule(x0, x1, line_y) end
end

function Pen:title(x0, x1, y, s, color, note)
    self:frieze(x0, x1, y + TEXT_MIDDLE * TITLE_PX, TITLE_PX, y + RULE_Y)
    local right = note and self:right(x1, y + on_line(TITLE_PX, NOTE_PX), note, NOTE_PX, C.sand) or x1
    self:text(x0, y, s, TITLE_PX, color, right - GAP - x0)
end

function Pen:diamond(x, y, size)
    local cx, cy = at(self, x + size / 2, y + size / 2)
    SceneText.diamond(self.k.dl, cx, cy, size / 2 * self.u, ink(self, C.white))
end

-- Asked with a colour of no alpha the list draws nothing and only answers.
function Pen:has_icon(name)
    return self.k.dl:icon(name, 0, 0, 1, 0) == true
end

function Pen:icon(name, x, y, size, color)
    x, y = at(self, x, y)
    self.k.dl:icon(name, x, y, size * self.u, ink(self, color))
end

-- Whose it is ---------------------------------------------------------------------------------------

function Pen:crest(who, x, y, size)
    if who == nil or not PARTY[who.kind] then return false end
    x, y = at(self, x, y)
    self.k.dl:crest(who.job, x, y, size * self.u)
    return true
end

function Pen:badge(number, x, y, size, alpha)
    if number == nil then return false end
    x, y = at(self, x, y)
    return self.k.dl:badge(number, x, y, size * self.u, alpha) == true
end

function Pen:bar(x, y, w, color, share, h, bright)
    h = h or 1
    x, y = at(self, x, y + BAR_H * h / 2)
    -- of the game's thickness in every part of the screen
    local thick = GAME_BAR * h * self.game_u
    self.k:bar(x, y - thick / 2, w * self.u, thick, color, share, nil, bright)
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
    local color = glowing(Kit.actor_color(who.kind, who.job, who.shade), Kit.bar_bright(who.kind, who.shade))
    self:rect(x, y0, x + THREAD_W, y1, (color & 0xFFFFFF) | (THREAD_ALPHA << 24))
end

-- Keys and the mouse --------------------------------------------------------------------------------

function Pen:sign_width(vk, px)
    local tag, name = self.asked(vk)
    if tag then return SIGN_W * px end
    return self:width(name, LETTERS * px)
end

function Pen:sign(vk, cx, cy, px, room)
    local tag, name = self.asked(vk)
    if tag then
        cx, cy = at(self, cx, cy)
        self.k.dl:key(tag, cx, cy, px * self.u)
        return
    end
    local size, narrow = LETTERS * px, 1
    if room then size, narrow = SceneText.fitted(size, self:width(name, size), room) end
    self:text(cx - self:width(name, size, narrow) / 2, cy - TEXT_MIDDLE * size, name, size, LETTER_COLOR, nil, narrow)
end

function Pen:button(id, x0, y0, x1, y1)
    x0, y0 = at(self, x0, y0)
    x1, y1 = at(self, x1, y1)
    self.hits[#self.hits + 1] = { id, x0, y0, x1, y1 }
end

function Pen:strip(x0, y0, x1, y1)
    local g = self.game_u
    x0, y0 = at(self, x0, y0)
    x1, y1 = at(self, x1, y1)
    x0, y0, x1, y1 = x0 - LIGHT_OUT * g, y0 - LIGHT_OUT * g, x1 + LIGHT_RIGHT * g, y1 + LIGHT_OUT * g
    if self.light then self.light(x0, y0, x1, y1) else self.k.dl:glow(x0, y0, x1, y1, LIGHT) end
end

-- The list ------------------------------------------------------------------------------------------

function Pen.top(kept, on, n, shown)
    local top = kept and kept.top or on - shown // 2
    top = math.max(on - shown + 1, math.min(on, top))
    top = math.max(1, math.min(n - shown + 1, top))
    if kept then kept.top = top end
    return top
end

function Pen:list(rows, sel, y)
    local z, n, shown = LIST, #rows, Pen.LIST_ROWS
    local top = Pen.top(self.kept, sel, n, shown)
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
        local name_y, name_room = ry + z.name_y - TEXT_MIDDLE * z.name, right
        if r.note then
            local note_y = name_y + on_line(z.name, z.note)
            name_room = self:right(right, note_y, r.note, z.note, on and C.white or C.sand) - GAP
        end
        self:counted(name_x, name_y, r.name, r.times, z.name, on and C.white or C.name, name_room - name_x)
        self:text(name_x, ry + z.under_y - TEXT_MIDDLE * z.under, r.under, z.under, C.sand, right - name_x)
        self:rule(x0, x1, ry + z.line)
    end
    if n > shown then self:scroll(x1 + SCROLL_X, y, y + shown * ROW, (top - 1) / n, shown / n) end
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
