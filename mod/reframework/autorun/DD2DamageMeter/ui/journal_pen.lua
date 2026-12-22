-- The pen of the journal's window (ui/journal.lua, ui/journal_tabs.lua): what its pages are made of, texts, section
-- titles, bars, crests, badges, key signs, the list at the left and its chosen row, placed in the window's own units.
-- No game logic and no texts of its own.
-- A unit is a pixel of the design (a window Pen.W x Pen.H units on a 1440 px high display) times what the window is
-- drawn at; every place and size below is in units from the window's top left corner, and px is a font size in units.
-- So a page is laid out once and is the same on every display; only the widths of the texts are measured.
-- Draws through a kit (ui/kit.lua) in both looks. What the old one (imgui) has no pictures for keeps its place, empty:
-- there a member's name has his colour, a key's sign is its name in letters.
--
--   Pen.new(k, u, sign, missing) -> p    k: the kit of the window; u: pixels a unit; sign(vk) -> tag|nil, name: a key's
--                                sign in the game (game/key_signs.lua) and its name in letters; missing: as Kit.try's
--   p:width(s, px) -> units;  p:fit(s, w, px) -> s, cut with "…" to be at most w wide
--   p:text(x, y, s, px, color[, w]) -> where it ends    at most w wide (nil: as it is)
--   p:right(x, y, s, px, color[, w]) -> where it starts    the same with its right end at x
--   p:number(x, y, s, px, color, w) -> where it starts    a number with its right end at x: never cut, smaller when w
--                                is not room enough
--   p:rect(x0, y0, x1, y1, color);  p:diamond(x, y, size), white, its corner at x, y
--   p:has_icon(name) -> boolean    whether the game draws a sign of this damage type here;  p:icon(name, x, y, size,
--                                color) draws it
--   p:title(x0, x1, y, s, color, note)    a section's title over a vine, note at the right
--   p:name_color(who, plain) -> color   a member's name: `plain` (white) beside his crest, his colour where there is
--                                none; who = { kind, job, shade }, nil or nobody of the party: `plain`
--   p:crest(who, x, y, size);  p:badge(number, x, y, size) -> whether there is such a picture
--   p:share(x, y, w, who, share, h)     the bar of a member's colour, h: thinner or thicker than usual (1)
--   p:bar(x, y, w, color, share, h)     the same in a colour
--   p:thread(x, y0, y1, who)     a thin upright line of his colour
--   p:sign(vk, cx, cy, px, room)       a key's sign, its middle at cx, cy, by words of the size px; room: how wide its
--                                name may be, smaller to fit it;  p:sign_width(vk, px) -> how wide it is
--   p:button(id, x0, y0, x1, y1) -> whether it was clicked
--   p:list(rows, sel, y)         the list at the left, from y down, the chosen row on its strip: rows = { { name,
--                                times|nil, under, note|nil, badge|nil | who|nil } }; what is chosen by a click goes to
--                                the kit's actions (select). With more than Pen.LIST_ROWS rows it goes along with the
--                                choice, which is in the middle but at the ends, and has a scroll bar
--   Pen.share_lines(needs, lines) -> { n }    `lines` lines shared among those who need needs[i] of them, one each in
--                                turn, the first first
--   Pen.TEXT_MIDDLE              a text's middle from its top, in font sizes
--   Pen.COLORS                   the colours of the pages
local Skin = require("DD2DamageMeter/native/skin")
local Kit = require("DD2DamageMeter/ui/kit")

local Pen = {}
Pen.__index = Pen

Pen.W, Pen.H = 1568, 980
Pen.LEFT, Pen.RIGHT = 78, 1490     -- the pages' sides
Pen.LIST_ROWS = 10

-- As the game's menus have them (ImU32, 0xAABBGGRR).
local C = {
    white = 0xFFF3FBFF, sand = 0xFFA0BED2, quiet = 0xFF8DA6B8, dim = 0xFF7E93A3,
    gold = 0xFF6EB4DC, lilac = 0xFFDCAAC8, green = 0xFF9AC8AA, bad = 0xFF7C86E8, good = 0xFF8ADB9F,
    heal = 0xFF78C88C, rest = 0xFF8A8F96,
    name = 0xFF969C9F,                    -- in a list, not chosen
    hint = 0xFFBEC4C7, line = 0xFF33465A, thumb = 0xFF6A726E,
    tab_on = 0xFFBFC8CA, tab = 0xFF5F6E78,
}
Pen.COLORS = C

local CUT = "…"
local BAR_H = 8.25                        -- the height a bar is asked with: as thick as the game's own
local VINE_Y, VINE_H = 36, 20             -- under a section's title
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

local PARTY = { player = true, pawn = true }
local GREY = 0x28                         -- a colour is a grey one when its channels are closer than this

function Pen.new(k, u, sign, missing)
    return setmetatable({ k = k, u = u, asked = sign, missing = missing }, Pen)
end

-- Texts ---------------------------------------------------------------------------------------------

function Pen:width(s, px)
    return self.k:width(s, px * self.u) / self.u
end

function Pen:fit(s, w, px)
    return self.k:fit(s, math.max(0, w) * self.u, px * self.u, CUT)
end

local function put(self, x, y, s, px, color)
    local k, u = self.k, self.u
    k:text(k.x + x * u, k.y + y * u, color, s, px * u)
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

function Pen:rect(x0, y0, x1, y1, color)
    local k, u = self.k, self.u
    k:rect(k.x + x0 * u, k.y + y0 * u, k.x + x1 * u, k.y + y1 * u, color)
end

function Pen:title(x0, x1, y, s, color, note)
    local k, u = self.k, self.u
    local right = note and self:right(x1, y + 1, note, 18, C.sand) or x1
    self:text(x0, y, s, 20, color, right - GAP - x0)
    if k.native then
        k.dl:vine(k.x + (x0 - 2) * u, k.x + x1 * u, k.y + (y + VINE_Y) * u, VINE_H * u)
    else
        k:line(k.x + x0 * u, k.x + x1 * u, k.y + (y + VINE_Y) * u)
    end
end

function Pen:diamond(x, y, size)
    local k, u = self.k, self.u
    Kit.diamond(self.missing, k.dl, k.x + (x + size / 2) * u, k.y + (y + size / 2) * u, size / 2 * u, C.white)
end

-- Asked with a colour of no alpha the list draws nothing and only answers.
function Pen:has_icon(name)
    return self.k.native and self.k.dl:icon(name, 0, 0, 1, 0) == true
end

function Pen:icon(name, x, y, size, color)
    local k, u = self.k, self.u
    k.dl:icon(name, k.x + x * u, k.y + y * u, size * u, color)
end

-- Whose it is ---------------------------------------------------------------------------------------

function Pen:name_color(who, plain)
    if who == nil or not PARTY[who.kind] then return plain or C.white end
    if self.k.native then return plain or C.white end
    return Kit.actor_text(who.kind, who.job, who.shade)
end

function Pen:crest(who, x, y, size)
    local k, u = self.k, self.u
    if k.native and who ~= nil and PARTY[who.kind] then k.dl:crest(who.job, k.x + x * u, k.y + y * u, size * u) end
end

function Pen:badge(number, x, y, size)
    local k, u = self.k, self.u
    return k.native and number ~= nil and k.dl:badge(number, k.x + x * u, k.y + y * u, size * u) == true
end

function Pen:bar(x, y, w, color, share, h, bright)
    local k, u = self.k, self.u
    k:bar(k.x + x * u, k.y + y * u, w * u, BAR_H * (h or 1) * u, color, share, nil, bright)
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

function Pen:sign_width(vk, px)
    local tag, name = self.asked(vk)
    if self.k.native and tag then return SIGN_W * px end
    return self:width(name, LETTERS * px)
end

function Pen:sign(vk, cx, cy, px, room)
    local k, u = self.k, self.u
    local tag, name = self.asked(vk)
    if k.native and tag then
        k.dl:key(tag, k.x + cx * u, k.y + cy * u, px * u)
        return
    end
    local size = LETTERS * px
    local w = self:width(name, size)
    if room and w > room then size, w = size * room / w, room end
    self:text(cx - w / 2, cy - TEXT_MIDDLE * size, name, size, C.hint)
end

function Pen:button(id, x0, y0, x1, y1)
    local k, u = self.k, self.u
    return k:button(id, k.x + x0 * u, k.y + y0 * u, (x1 - x0) * u, (y1 - y0) * u)
end

-- The list ------------------------------------------------------------------------------------------

local function strip(self, x0, y0, x1, y1)
    local k, u = self.k, self.u
    x0, y0, x1, y1 = k.x + x0 * u, k.y + y0 * u, k.x + x1 * u, k.y + y1 * u
    if k.native then k.dl:strip(x0, y0, x1, y1) else k:selected(x0, y0, x1, y1, Kit.COLORS.bronze) end
end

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

function Pen:list(rows, sel, y)
    local n, shown = #rows, Pen.LIST_ROWS
    local top = math.max(1, math.min(sel - shown // 2, n - shown + 1))
    local x0, x1 = Pen.LEFT - STRIP_OUT, Pen.LEFT + LIST_W + STRIP_OUT
    for i = top, math.min(n, top + shown - 1) do
        local ry = y + (i - top) * ROW
        if i == sel then strip(self, x0, ry, x1, ry + STRIP) end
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
