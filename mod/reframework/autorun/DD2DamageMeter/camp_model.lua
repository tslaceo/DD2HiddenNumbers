-- The numbers of a camp meal in the game's own rows of its window of effects: which row each one stands in and in what
-- words. The game shows a word and pluses («Сила +++++») in up to four rows, attack, defence, stamina, max health, one
-- for each number the usual meal has, and leaves the fifth empty. Pure Lua: no game access (game/camp_screen.lua
-- reads), no drawing (ui/camp_rows.lua draws).
--
--   CampModel.rows(meal) -> { Row, ... }   of game/camp_screen.lua's Meal, in the order of the window's rows; what of
--       it cannot be told (`set`, `seconds`) has no row
--     Row = { at, value, bare, game, name }
--       at: the window's row, 1..5
--       value: our words at its right end: "+15%"; what goes down is said in words, since the game's word at the left
--         sounds like a gain: "cost -15%", "loss gauge -15%"
--       bare: the number alone, for a row too short for the words; nil when the value is one already
--       game: the game's text at the left of this row, nil when it cannot be read
--       name: our text at its left, where the game has none: the length in the fifth row, and the word of a number only
--         an Orienteer gives, in the first row that is free
--   Texts are the current I18n.lang()'s; those of the game are in the game's language.
local I18n = require("DD2DamageMeter/i18n")
local HiddenStatsModel = require("DD2DamageMeter/hidden_stats_model")

local CampModel = {}

local LENGTH_AT = 5
-- the game's order; words: the text around a number that goes down
local ORDER = { { key = "attack" }, { key = "defence" }, { key = "stamina", words = "camp_use" },
    { key = "max_health", words = "camp_loss" } }

local function row_of(at, of, number)
    if of.words == nil then return { at = at, value = "+" .. I18n.dec(number) .. "%" } end
    local bare = "-" .. I18n.dec(number) .. "%"
    return { at = at, value = I18n.t(of.words, bare), bare = bare }
end

function CampModel.rows(meal)
    local rows, free, set, words = {}, 1, meal.set or {}, meal.words
    for _, of in ipairs(ORDER) do
        if meal.usual[of.key] ~= 0 then
            local number = set[of.key]
            if number ~= nil and number ~= 0 then
                local row = row_of(free, of, number)
                row.game = words[of.key]
                rows[#rows + 1] = row
            end
            free = free + 1
        end
    end
    for _, of in ipairs(ORDER) do
        local number = set[of.key]
        if meal.usual[of.key] == 0 and number ~= nil and number ~= 0 and words[of.key] and free < LENGTH_AT then
            local row = row_of(free, of, number)
            row.name = words[of.key]
            rows[#rows + 1] = row
            free = free + 1
        end
    end
    if meal.seconds then
        local length = HiddenStatsModel.length(meal.seconds)
        rows[#rows + 1] = { at = LENGTH_AT, name = I18n.t("camp_length"), value = length }
    end
    return rows
end

return CampModel
