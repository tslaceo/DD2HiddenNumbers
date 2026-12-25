-- The help beside every row of the settings, the hints at the bottom of the mod's screen and its questions say what
-- approved_settings.lua has, to the letter, in both languages.
package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq = T.test, T.eq
local I18n = require("DD2DamageMeter/i18n")
local Settings = require("DD2DamageMeter/settings")
local SettingsView = require("DD2DamageMeter/settings_view")
local Words = require("approved_settings")
local TEXTS = { en = require("DD2DamageMeter/lang/en"), ru = require("DD2DamageMeter/lang/ru") }

local function load_settings(saved)
    return Settings.load({ read = function() return saved end, write = function() end })
end

-- The help of the row `key` with the settings `saved`, nil while it is not there.
local function help_of(key, saved, lang)
    I18n.set(lang)
    local pages = SettingsView.build(load_settings(saved), I18n).pages
    I18n.set("en")
    for _, page in ipairs(pages) do
        for _, row in ipairs(page.rows) do
            if row.key == key then return row.help end
        end
    end
    return nil
end

-- A no-break space keeps two words on one line: to the reader it is a space.
local function read(text) return (tostring(text):gsub("\u{A0}", " ")) end

test("there are approved words for the help of every row, and for no other", function()
    local approved, rows = {}, {}
    for _, words in ipairs(Words.help) do approved[words.row] = true end
    for _, row in ipairs(SettingsView.ROWS) do
        rows[row.key] = true
        eq(approved[row.key], true, row.key)
    end
    for key in pairs(approved) do eq(rows[key], true, key) end
end)

test("there are approved words for every value that the help of a row tells of", function()
    local approved = {}
    for _, words in ipairs(Words.help) do approved[words.row .. " " .. tostring(words.value)] = true end
    for row, count in pairs({ boss_hp_numbers = 6, enemy_hp_numbers = 6, player_numbers = 3 }) do
        local settings = load_settings({})
        local first, n = settings.values[row], 0
        repeat
            settings:set(row, SettingsView.step(settings, row, 1))
            local value = settings.values[row]
            eq(approved[row .. " " .. value], true, row .. " " .. value)
            n = n + 1
        until value == first or n > count
        eq(n, count, row .. ": its values")
    end
end)

for _, lang in ipairs({ "en", "ru" }) do
    test("the help of every row says exactly what was approved: " .. lang, function()
        for _, words in ipairs(Words.help) do
            local help = help_of(words.row, { [words.row] = words.value }, lang)
            eq(read(help), words[lang], words.row .. (words.value and " " .. words.value or ""))
        end
    end)

    test("the hints and the questions say exactly what was approved: " .. lang, function()
        for key, words in pairs(Words.texts) do eq(TEXTS[lang][key], words[lang], key) end
    end)
end

T.finish()
