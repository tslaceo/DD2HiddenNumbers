-- The hidden stats on the background draw list (under every window), by the game's own words and in its look: what the
-- hovered augment, ring, weapon or armour gives, in numbers, as one more section of the block the game describes it in
-- (ui/hidden_section.lua; the model: hidden_stats_model.lua, the place: game/hidden_screens.lua), and a camp meal's
-- numbers in the rows of the game's window of its effects (ui/camp_rows.lua). No setting changes their look. No game
-- access; the texts are the models'.
--
--   HiddenStatsUI.draw(panel, anchor) -> err
--     panel: HiddenStatsModel.panel's Panel, { rows = { { name, value } | { text } } }, drawn in its order; a row that
--       is neither, or whose words are blank, is skipped.
--     anchor: Hover.anchor (game/hidden_screens.lua), as HiddenSection.draw takes it; its x, y and width are finite
--       numbers and width is above 0, else nothing is drawn.
--   HiddenStatsUI.draw_camp(rows, anchor) -> err   rows, anchor: as CampRows.draw takes them. Nothing without rows or a
--     finite anchor
--   Both never raise, whatever they are given: err = nil or the message of the error caught.
local Gfx = require("DD2DamageMeter/ui/gfx")
local HiddenSection = require("DD2DamageMeter/ui/hidden_section")
local CampRows = require("DD2DamageMeter/ui/camp_rows")
local imgui = Gfx.imgui

local HiddenStatsUI = {}

local function finite(x)
    return type(x) == "number" and x == x and x ~= math.huge and x ~= -math.huge
end

local function words(s)
    return type(s) == "string" and s:find("%S") ~= nil
end

-- The Panel's rows that can be drawn; nil when none is left.
local function rows_of(panel)
    if type(panel) ~= "table" or type(panel.rows) ~= "table" then return nil end
    local out = {}
    for _, row in ipairs(panel.rows) do
        if type(row) == "table" and (words(row.text) or words(row.name) and words(row.value)) then
            out[#out + 1] = row
        end
    end
    return out[1] and out or nil
end

local function placed(anchor)
    return type(anchor) == "table" and finite(anchor.x) and finite(anchor.y)
end

local function draw_panel(panel, anchor)
    local rows, dw, dh = rows_of(panel), Gfx.display()
    if not (rows and dw and placed(anchor) and finite(anchor.width) and anchor.width > 0) then return end
    HiddenSection.draw(imgui.get_background_draw_list(), rows, anchor, dw, dh)
end

local function draw_camp(rows, anchor)
    local dw, dh = Gfx.display()
    if type(rows) ~= "table" or rows[1] == nil or not (dw and placed(anchor)) then return end
    CampRows.draw(imgui.get_background_draw_list(), rows, anchor, dw, dh)
end

local function guarded(fn, ...)
    local ok, err = pcall(fn, ...)
    return not ok and tostring(err) or nil
end

function HiddenStatsUI.draw(panel, anchor) return guarded(draw_panel, panel, anchor) end

function HiddenStatsUI.draw_camp(rows, anchor) return guarded(draw_camp, rows, anchor) end

return HiddenStatsUI
