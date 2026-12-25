package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq = T.test, T.eq
local I18n = require("DD2DamageMeter/i18n")
local Wrap = require("DD2DamageMeter/ui/wrap")

local function width(s) return utf8.len(s) * 7 end -- 7 px a character

local function joined(text, room, em) return table.concat(Wrap.lines(text, room, em or 0, width), "|") end

test("as many words on a line as fit, every one, in order", function()
    local text = "Низший дракон, Каратель, Разоритель Священного сада, Разоритель Агамена, Губитель Вермунда, "
        .. "Губитель островного лагеря и ещё 3"
    for _, room in ipairs({ 150, 300, 450, 2000 }) do
        for _, em in ipairs({ 0, 14 }) do
            local lines = Wrap.lines(text, room, em, width)
            eq(#lines > 1, width(text) > room, "broken only when wider than the room")
            for i, line in ipairs(lines) do
                local avail = i == 1 and room or room - em
                eq(width(line) <= avail, true, "fits: " .. line)
                local after = lines[i + 1] and lines[i + 1]:match("^%S+")
                eq(after == nil or width(line .. " " .. after) > avail, true, "full: " .. line)
            end
            eq(table.concat(lines, " "), text, "the whole text")
        end
    end
    eq(#Wrap.lines("  ", 100, 0, width), 0, "nothing of spaces")
end)

test("a number grouped as I18n.num writes it («2 000») is never broken at its group's space", function()
    I18n.set("ru")
    eq(I18n.num(2000), "2 000", "it groups with a space")
    local head = "сила приёма × "
    eq(joined(head .. "2 000", (utf8.len(head) + 3) * 7), "сила приёма ×|2 000", "whole on the next line")
    eq(joined("вес 12 1234", 8 * 7), "вес 12|1234", "«1234» is no group: the line breaks before it")
    eq(joined("вес 12 345", 8 * 7), "вес|12 345", "«12 345» is one number")
    eq(joined("предел 150", 8 * 7), "предел|150", "three digits after a word, not a digit: free to break")
end)

test("a word wider than a line is broken between characters, never inside a multi-byte one", function()
    for _, word in ipairs({ string.rep("ж", 100), string.rep("≈", 150), string.rep("aж≈", 40) }) do
        local lines = Wrap.lines(word, 440, 14, width)
        eq(#lines >= 2, true, "broken")
        for i, line in ipairs(lines) do
            eq(utf8.len(line) ~= nil, true, "each piece valid UTF-8")
            eq(width(line) <= (i == 1 and 440 or 426), true, "each piece fits")
        end
        eq(table.concat(lines), word, "the pieces are the word")
        eq(utf8.len(lines[1]), 440 // 7, "the first as long as fits")
    end
    eq(joined("Слово " .. string.rep("ж", 70), 440), "Слово|" .. string.rep("ж", 62) .. "|" .. string.rep("ж", 8),
        "a long word starts its own line, then breaks")
end)

T.finish()
