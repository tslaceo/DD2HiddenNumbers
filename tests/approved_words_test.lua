-- The panel says of every augment, ring, weapon, piece of armour, food and potion what approved_words.lua has, row by row
-- and to the letter, in both languages: the game's numbers for each thing (hidden_fixture.lua) with the model and the
-- words of the mod.
package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq = T.test, T.eq
local I18n = require("DD2DamageMeter/i18n")
local Data = require("DD2DamageMeter/hidden_stats_data")
local Model = require("DD2DamageMeter/hidden_stats_model")
local Fixture = require("hidden_fixture")
local Words = require("approved_words")

-- The character the cards were read with, without the thing under the cursor.
local READER = { who = "player", health = 1791.5,
    base = { who = "player", strength = 355.7, magic = 240, phys_defence = 300, magic_defence = 290 },
    total = { phys = 1170, magic = 935, phys_base = 300, magic_base = 290, phys_factor = 1, magic_factor = 1,
        attack = 785, magic_attack = 652, equipped = false } }

-- READER with what the card of `words` had of its own then: the time of the food, the wins with the ring.
local function reader(words, lang)
    local shown = {}
    for key, value in pairs(READER) do shown[key] = value end
    shown.clock = words.hours and { hours = words.hours } or nil
    shown.won = words.won and words.won[lang] or nil
    return shown
end

-- Rows as lines of text, "label | value" or a sentence alone.
local function lines(rows)
    local out = {}
    for i, row in ipairs(rows or {}) do out[i] = table.concat(row, " | ") end
    return table.concat(out, "\n")
end

local function said(panel)
    local rows = {}
    for i, row in ipairs(panel and panel.rows or {}) do
        rows[i] = row.text and { row.text } or { row.name, row.value }
    end
    return lines(rows)
end

local COUNTS = { ring = 90, gear = 68, food = 115 }

test("there are approved words for every augment and every item with an entry, and for no other", function()
    local augments = 0
    for job = 1, 12 do
        for slot = 0, 9 do
            local id = string.format("Job%02d_%02d", job, slot)
            local has = Data.augment(id) ~= nil
            eq(has, Words[id] ~= nil and Words[id].kind == "augment", id)
            if has then augments = augments + 1 end
        end
    end
    eq(augments, 52, "augments")
    local found = { ring = 0, gear = 0, food = 0 }
    for id = 0, 12000 do
        for kind in pairs(COUNTS) do
            local has = Data[kind](id) ~= nil
            eq(has, Words[id] ~= nil and Words[id].kind == kind, kind .. " " .. id)
            if has then found[kind] = found[kind] + 1 end
        end
    end
    for kind, count in pairs(COUNTS) do eq(found[kind], count, kind) end
end)

for _, lang in ipairs({ "en", "ru" }) do
    test("everything says exactly what was approved: " .. lang, function()
        local wrong = {}
        for id, words in pairs(Words) do
            local item = Fixture.of(id)
            eq(item and item.name, words.name, "the fixture's " .. id)
            I18n.set(lang)
            local panel = Model.panel(Data[words.kind](id), item.raw(), reader(words, lang))
            I18n.set("ru")
            local got, want = said(panel), lines(words[lang])
            if got ~= want then
                wrong[#wrong + 1] = words.name .. " (" .. id .. "):\n" .. want .. "\n-- got:\n" .. got
            end
        end
        eq(table.concat(wrong, "\n"), "", "the things with other rows")
    end)
end

T.finish()
