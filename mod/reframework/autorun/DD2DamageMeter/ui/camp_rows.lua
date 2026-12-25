-- A camp meal's numbers in the rows of the game's own window of effects at the campfire: as large as the game's words
-- there and in their grey, at the right end of each row, as far from its right upright as the game's words are from the
-- left one. No line, backing or frame: the game's are there. No setting of the mod changes them. No game access, no
-- texts of its own.
--
--   CampRows.draw(bg, rows, anchor, dw, dh)
--     bg: the background list; rows: CampModel.rows' (camp_model.lua); anchor = { x, y }: the window's top left in GUI
--       space (1920 x 1080); dw, dh: the display's size in px. A size goes by the display's height, a place across is
--       stretched with the display, so everything is measured from the window's left end.
--     A row's words that would come nearer than APART to the text at its left give way to the number alone, and so they
--     do when the game's text there is not known; where the number alone would come as near, the row is left out.
local EnemyBars = require("DD2DamageMeter/ui/enemy_bars")
local SceneText = require("DD2DamageMeter/ui/scene_text")
local Skin = require("DD2DamageMeter/native/skin")

local CampRows = {}

-- In GUI units from the window's top left: where the game's words begin and ours end (its uprights are at 16 and 502),
-- and the middles of its five rows.
local GUI_H = 1080
local LEFT, RIGHT = 26, 492
local MIDDLES = { 70, 118, 166, 214, 262 }
local SIZE = 24                -- the font size of the game's words
local COLOR = 0x66B6D6EC       -- and their colour
local APART = 12

function CampRows.draw(bg, rows, anchor, dw, dh)
    local u = dh / GUI_H
    local px = SIZE * u / Skin.FONT_K
    local x, y = EnemyBars.to_screen(anchor.x, anchor.y, dw, dh)
    local left, right = x + LEFT * u, x + RIGHT * u
    local function width(s) return (SceneText.size(s, px, "menu")) end
    local function text(at_x, middle, s)
        SceneText.draw(bg, at_x, middle - SceneText.MIDDLE * px, s, COLOR, px, nil, "menu")
    end
    for _, r in ipairs(rows) do
        local middle = y + MIDDLES[r.at] * u
        local taken = r.name and width(r.name) or r.game and width(r.game)
        local function fits(s) return taken ~= nil and left + taken + APART * u <= right - width(s) end
        local value = r.value
        if r.bare and not fits(value) then value = r.bare end
        if taken == nil or fits(value) then
            if r.name then text(left, middle, r.name) end
            text(right - width(value), middle, value)
        end
    end
end

return CampRows
