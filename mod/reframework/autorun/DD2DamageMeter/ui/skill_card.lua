-- What the game leaves out of a skill's card at the guild, on the background draw list (under every window), in the
-- card itself: the price at the right end of the line with the skill's name, on that name's lower line, and rows under
-- the hint of the keys, the last text of the card. In the letters and the grey of the guild's own rows, with its lines
-- over, between and under them; as wide as the game's line over that hint. No backing, no title; no setting changes the
-- look. No game access; the texts are the model's (skill_rows.lua).
--
--   SkillCard.draw(card, place) -> err
--     card: SkillRows.card's { cost, rows = { { name, value } | { text } } }; a price or a row without words is
--       skipped. A name stands at the left and its value at the right, a text by itself, each in one line: where a name
--       and its value have no room with a space between them, or a text has none, their letters are narrower
--       (SceneText.fitted). So are those of the price before it comes nearer than APART units to the skill's name;
--       where there is no room for it at all it is left out.
--     place: GuildSkills.current's Place (game/guild_skills.lua), in GUI space (1920 x 1080). A part of it that is nil
--       is where it was measured, on the canvas of 1920 x 1080 that the game centres on the display: of the hint three
--       lines, the most there is room for.
--     The rows begin right under the last line of the hint and end above what comes next (place.bottom): of those there
--       is no room for the last ones are left out.
--     Never raises: err = nil or the message of the error caught. Nothing without a card or a place.
--
--   SkillCard.NAME_FOOT   how far under its middle the skill's name has its lower line, in units
local EnemyBars = require("DD2DamageMeter/ui/enemy_bars")
local Gfx = require("DD2DamageMeter/ui/gfx")
local SceneText = require("DD2DamageMeter/ui/scene_text")
local Skin = require("DD2DamageMeter/native/skin")
local imgui = Gfx.imgui

local SkillCard = {}

local GUI_W, GUI_H = 1920, 1080
local ROW, SIZE = 28, 20               -- a row's height, and the font size of a row and of the price: the hint's
local HINT_LINE = 30                   -- a line of the hint
local APART = 20                       -- the least between the skill's name and the price
local LINE, COLOR = "guild_line", 0x59F3FBFF -- the guild's lines (Skin.DONORS), and its rows that are not chosen
-- The card as it was measured, in the canvas: the left end of its texts and the length of its line; the hint's top and
-- its lines; what comes next; the middle of the skill's name and the width the game keeps it in.
local CARD = { x = 1234, w = 520, y = 495, lines = 3, bottom = 631, name_x = 1234, name_y = 319, name_w = 470 }

SkillCard.NAME_FOOT = 9.8

local function words(s)
    return type(s) == "string" and s:find("%S") ~= nil
end

local function rows_of(card)
    local out = {}
    for _, row in ipairs(type(card.rows) == "table" and card.rows or {}) do
        if type(row) == "table" and (words(row.text) or words(row.name) and words(row.value)) then
            out[#out + 1] = row
        end
    end
    return out
end

local function draw(card, place)
    local dw, dh = Gfx.display()
    if type(card) ~= "table" or type(place) ~= "table" or dw == nil then return end
    local dl, u = imgui.get_background_draw_list(), dh / GUI_H
    local px = SIZE * u / Skin.FONT_K
    local function across(x, measured)
        if x == nil then return (dw - GUI_W * u) / 2 + measured * u end
        return (EnemyBars.to_screen(x, 0, dw, dh))
    end
    local function width(s, size, narrow) return (SceneText.size(s, size, "menu", nil, narrow)) end
    local function text(x, y, s, size, narrow) SceneText.draw(dl, x, y, s, COLOR, size, nil, "menu", nil, narrow) end

    local name, line = place.name or {}, place.line or {}
    local left, x0 = across(place.x, CARD.x), across(line.x, CARD.x)
    local right = x0 + (line.w or CARD.w) * Skin.SEAM.seen[LINE] * u

    if words(card.cost) then
        local from = across(name.x, CARD.name_x) + ((name.w or CARD.name_w) / 2 + APART) * u
        if from < right then
            local size, narrow = SceneText.fitted(px, width(card.cost, px), right - from)
            local foot = ((name.y or CARD.name_y) + SkillCard.NAME_FOOT) * u
            text(right - width(card.cost, size, narrow), foot - SceneText.FOOT * size, card.cost, size, narrow)
        end
    end

    local rows = rows_of(card)
    local top = (place.y or CARD.y) + (place.lines or CARD.lines) * HINT_LINE
    local n = math.min(#rows, math.floor(((place.bottom or CARD.bottom) - top) / ROW))
    if n < 1 then return end
    for i = 0, n do
        local y = (top + i * ROW) * u
        dl:seam(LINE, x0, y, right, y)
    end
    for i = 1, n do
        local r, middle = rows[i], (top + (i - 0.5) * ROW) * u
        if words(r.text) then
            local size, narrow = SceneText.fitted(px, width(r.text, px), right - left)
            text(left, middle - SceneText.MIDDLE * size, r.text, size, narrow)
        else
            local long = width(r.name, px) + width(r.value, px)
            local size, narrow = SceneText.fitted(px, long, right - left - width(" ", px))
            local y = middle - SceneText.MIDDLE * size
            text(left, y, r.name, size, narrow)
            text(right - width(r.value, size, narrow), y, r.value, size, narrow)
        end
    end
end

function SkillCard.draw(card, place)
    local ok, err = pcall(draw, card, place)
    return not ok and tostring(err) or nil
end

return SkillCard
