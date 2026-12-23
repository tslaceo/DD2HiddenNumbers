-- The hidden stats of an augment or a ring when the game draws the mod (ui/gfx.lua): one more section of the block the
-- game itself draws, with its own lines, its letters and its rows; no backing and no title. On the item screens it
-- hangs under the last line of the item's description. At the guild it is a table of its own over the header of the
-- equipped augments, as far from it as the game's table under that header, which it mirrors: it grows upwards, and its
-- standing lines end a little past its last line. All sizes are the game's, in its GUI space (1920 x 1080): a size goes
-- by the display's height, a place across is stretched with the display, so everything is measured from the section's
-- left end. The meter's scale and the setting hidden_stats_size have no part in it. No game access, no texts of its
-- own.
--
--   HiddenSection.draw(bg, rows, anchor, dw, dh)
--     bg: the native background list; dw, dh: the display's size in px
--     rows: { { name, value } | { text } } (HiddenStatsModel.panel's, checked by the caller). A name stands at the left
--       and its value at the right, both in the greys of that screen's own rows. A name and its value too long for one
--       line are drawn smaller, so that APART units stay between them. A text is wrapped, smaller and all in the gold
--       of the game's descriptions.
--     anchor: Hover.anchor (game/hidden_screens.lua): `up` (true: the guild), `section` = { x, y } in GUI space, the
--       left end and the line the section hangs on or, at the guild, the one the header under it begins with; the
--       measured place when it is missing
local EnemyBars = require("DD2DamageMeter/ui/enemy_bars")
local SceneText = require("DD2DamageMeter/ui/scene_text")
local Skin = require("DD2DamageMeter/native/skin")
local Wrap = require("DD2DamageMeter/ui/wrap")

local HiddenSection = {}

local GUI_H = 1080
local BIG, SMALL = 24, 20      -- the font sizes of a row and of a text
local TEXT_LINE, AIR = 27, 11  -- a line of a text, and the room over the first and under the last
local PAD = 9                  -- between a standing line and the words
local APART = 20               -- the least between a name and its value
local GOLD = 0x66B6D6EC

-- By the screen: x, y where it is when it could not be read; w: how far the lines across are to be seen, as the game's
-- own beside them; left, right: the middles of the standing ones; row: a row's height; gap: from the last line to the
-- header; past: how far the standing lines are to be seen after the last one; longer, in its place: how much longer than
-- the rows they are drawn, the end of which fades out; line: whose lines they are (Skin.DONORS); name, value: the
-- colours of a row's two texts, as the elements of the game's rows have them (at the guild those of a row that is not
-- chosen).
local ITEMS = { x = 1193.7, y = 408, w = 507, left = 16, right = 502, row = 48, gap = 0, longer = 10,
    line = "items_line", name = 0x66F3FBFF, value = 0x59FFFFFF }
local GUILD = { x = 967.4, y = 567, w = 527, left = 4, right = 524, row = 45, gap = 15.5, past = 4.5,
    line = "guild_line", name = 0x59F3FBFF, value = 0x59F3FBFF }

local function text_height(lines)
    return lines * TEXT_LINE + 2 * AIR
end

function HiddenSection.draw(bg, rows, anchor, dw, dh)
    local up = anchor.up == true
    local B, at = up and GUILD or ITEMS, anchor.section
    local u = dh / GUI_H
    local x, y = EnemyBars.to_screen(at and at.x or B.x, at and at.y or B.y, dw, dh)
    local big, small = BIG * u / Skin.FONT_K, SMALL * u / Skin.FONT_K
    local left, right = x + (B.left + PAD) * u, x + (B.right - PAD) * u
    local function width(s, px) return (SceneText.size(s, px, "menu")) end
    -- how high each row is, and the lines of the texts
    local texts, heights, h = {}, {}, 0
    for i, r in ipairs(rows) do
        if r.text then
            texts[i] = Wrap.lines(r.text, right - left, 0, function(s) return width(s, small) end)
        end
        heights[i] = (texts[i] and text_height(#texts[i]) or B.row) * u
        h = h + heights[i]
    end
    local top = up and y - B.gap * u - h or y
    local tall = B.longer and (h + B.longer * u) * Skin.SEAM.seen[B.line] or h + B.past * u
    for _, across in ipairs({ B.left, B.right }) do
        bg:seam(B.line, x + across * u, top, x + across * u, top + tall)
    end
    -- the line the section hangs on is the game's own
    if up then bg:seam(B.line, x, top, x + B.w * u, top) end
    local function text(at_x, middle, s, color, px)
        SceneText.draw(bg, at_x, middle - SceneText.MIDDLE * px, s, color, px, nil, "menu")
    end
    local row_top = top
    for i, r in ipairs(rows) do
        if texts[i] then
            for k, s in ipairs(texts[i]) do
                text(left, row_top + (AIR + (k - 0.5) * TEXT_LINE) * u, s, GOLD, small)
            end
        else
            local px, long = big, width(r.name, big) + width(r.value, big)
            if long > right - left - APART * u then px = big * (right - left - APART * u) / long end
            local middle = row_top + heights[i] / 2
            text(left, middle, r.name, B.name, px)
            text(right - width(r.value, px), middle, r.value, B.value, px)
        end
        row_top = row_top + heights[i]
        bg:seam(B.line, x, row_top, x + B.w * u, row_top)
    end
end

return HiddenSection
