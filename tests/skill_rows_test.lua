-- What the mod says of each skill of the game: the approved cards and prices (approved_skills.lua) to the letter, in both
-- languages, with the numbers of the game's version they were approved for; and what is left out when a number is missing.
package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq = T.test, T.eq
local I18n = require("DD2DamageMeter/i18n")
local Data = require("DD2DamageMeter/skill_rows_data")
local SkillRows = require("DD2DamageMeter/skill_rows")
local Skills = require("approved_skills")

local LANGS = { "en", "ru" }

-- The numbers the skill's lines are written with, all of the version the words were approved for. Anodyne's healing
-- hangs on who heals: 1000 magick and 1768 health.
local function numbers(kind, id, form)
    local raw = {}
    for _, need in ipairs(SkillRows.needs(kind, id, form)) do raw[need.key] = need.build end
    if kind == "action" then raw.heal = 132.1 end
    return raw
end

local function lines(rows)
    local out = {}
    for i, row in ipairs(rows) do out[i] = table.concat(row, " | ") end
    return table.concat(out, "\n")
end

local function said(card)
    local rows = {}
    for i, row in ipairs(card and card.rows or {}) do rows[i] = row.text and { row.text } or { row.name, row.value } end
    return lines(rows)
end

-- The price the approved table has for the form: the last one given goes for the forms after it.
local function price(prices, form)
    local text = prices[math.min(form, #prices)]
    return text or nil
end

for _, lang in ipairs(LANGS) do
    test("every approved card comes out to the letter: " .. lang, function()
        I18n.set(lang)
        for _, skill in ipairs(Skills.cards) do
            local card = SkillRows.card(skill.kind, skill.id, skill.form, numbers(skill.kind, skill.id, skill.form))
            eq(said(card), lines(skill[lang]), skill.name)
        end
        I18n.set("en")
    end)

    test("every weapon skill has its approved price in each form, and no other: " .. lang, function()
        I18n.set(lang)
        local seen = 0
        for id = 1, 120 do
            local skill = Skills.prices[id]
            for form = 1, 3 do
                local card = SkillRows.card("skill", id, form, numbers("skill", id, form))
                eq(card and card.cost, price(skill[lang], form), skill[1] .. " " .. form)
            end
            seen = seen + 1
        end
        eq(seen, 120)
        I18n.set("en")
    end)
end

test("only the skills with approved cards have rows", function()
    local with_rows = {}
    for _, skill in ipairs(Skills.cards) do with_rows[skill.kind .. skill.id .. "." .. skill.form] = true end
    for _, kind in ipairs({ "skill", "core", "action" }) do
        for id = 0, 400 do
            for form = 1, 3 do
                local card = SkillRows.card(kind, id, form, numbers(kind, id, form))
                -- a form the skill does not have is as its last one
                if card and #card.rows > 0 and not with_rows[kind .. id .. "." .. form] then
                    eq(with_rows[kind .. id .. "." .. (form - 1)] or with_rows[kind .. id .. "." .. (form - 2)], true,
                        kind .. id .. "." .. form)
                end
            end
        end
    end
end)

test("a skill the mod has nothing to say of has no card", function()
    eq(SkillRows.card("skill", 40, 1, {}), nil, "Ensnare")
    eq(SkillRows.card("skill", 60, 1, {}), nil, "Ladder Launch")
    eq(SkillRows.card("skill", 59, 2, {}), nil, "Inspirit")
    eq(SkillRows.card("skill", 59, 1, numbers("skill", 59, 1)).cost, "125 Stamina", "Revivify")
    eq(SkillRows.has("skill", 40), false)
    eq(SkillRows.has("skill", 59), true)
    eq(SkillRows.has("skill", 0), false)
    eq(SkillRows.has("skill", 121), false)
    eq(SkillRows.has("core", 20), true)
    eq(SkillRows.has("core", 21), false)
    eq(SkillRows.has("augment", 20), false)
    eq(SkillRows.has(nil, nil), false)
    eq(SkillRows.card(nil, nil, nil, nil), nil)
    eq(#SkillRows.needs("skill", 40, 1), 0)
    eq(#SkillRows.needs(nil, nil, nil), 0)
end)

test("a form that is not known is the first one", function()
    eq(SkillRows.card("skill", 5, nil, numbers("skill", 5, 1)).cost, "140 Stamina")
    eq(SkillRows.card("skill", 5, 0, numbers("skill", 5, 1)).cost, "140 Stamina")
end)

test("without a number its line is left out, never half of it", function()
    local raw = numbers("skill", 97, 1)
    raw["Job09Parameter._RageFregranceParam._Elements.0._Param._BuffParam._Time"] = nil
    eq(said(SkillRows.card("skill", 97, 1, raw)),
        "All Pawns' Damage Taken | -67%\nAll Pawns' Health | -10 per second")
    raw["Job09Parameter._RageFregranceParam._Elements.0._Param._SlipDamageInterval"] = nil
    eq(said(SkillRows.card("skill", 97, 1, raw)), "All Pawns' Damage Taken | -67%")
    eq(SkillRows.card("skill", 97, 1, raw).cost, "No Stamina Cost", "words alone need no number")
end)

test("without its second part a price is left out whole", function()
    local raw = numbers("skill", 10, 1)
    raw[1015] = nil
    eq(SkillRows.card("skill", 10, 1, raw), nil)
    raw = numbers("skill", 53, 1)
    raw[5142] = nil
    eq(SkillRows.card("skill", 53, 1, raw), nil, "a sum without one of its parts")
end)

test("a form that takes a part of the first one's stamina is counted from it, not written without that part", function()
    local RATE = "Job05Parameter.HeavyRunningThrustParam.StaminaConsumeRate"
    local raw = numbers("skill", 50, 2)
    raw[RATE] = 0.5
    eq(SkillRows.card("skill", 50, 2, raw).cost, "50 Stamina, then 30 per second", "another part in a new version")
    eq(SkillRows.card("skill", 50, 3, raw).cost, "50 Stamina, then 30 per second", "the third form too")
    eq(SkillRows.card("skill", 50, 1, raw).cost, "100 Stamina, then 60 per second", "the first one takes it whole")
    for _, bad in ipairs({ 0 / 0, 1 / 0, "0.65", { share = 0.65 }, false }) do
        raw[RATE] = bad or nil
        eq(SkillRows.card("skill", 50, 2, raw), nil, "without it: " .. tostring(bad))
    end
end)

test("the two ends of a range are one number when they are the same", function()
    for _, case in ipairs({
        { 4, 3, { [1009] = 140, [1024] = 40, [1028] = 40 }, "140 выносливости, потом 40", "140 Stamina, then 40" },
        { 4, 3, { [1009] = 140, [1024] = 40, [1028] = 45.5 }, "140 выносливости, потом 40–45,5",
            "140 Stamina, then 40 to 45.5" },
        { 79, 1, { [7212] = { share = 0.09 }, [7213] = { share = 0.09 } }, "9% выносливости за удар",
            "9% Stamina per swing" },
        { 84, 1, { [8505] = 100, [8008] = 100 }, "100 выносливости", "100 Stamina per stake" },
        { 84, 1, { [8505] = 100, [8008] = 100.001 }, "100 выносливости", "100 Stamina per stake" },
        -- no range: the two lashes are two numbers
        { 112, 1, { [6009] = 200, [6010] = 50, [6011] = 50 }, "200 выносливости, потом 50 и 50",
            "200 Stamina, then 50 and 50" },
    }) do
        local id, form, raw = case[1], case[2], case[3]
        I18n.set("ru")
        eq(SkillRows.card("skill", id, form, raw).cost, case[4], id .. " ru")
        I18n.set("en")
        eq(SkillRows.card("skill", id, form, raw).cost, case[5], id .. " en")
    end
    eq(SkillRows.card("skill", 84, 1, { [8505] = 100 }), nil, "an end that is missing: no price, not one of its halves")
end)

test("a price in shares is there only for shares", function()
    local LEAST = "-Stamina.6000.MinValue"
    eq(SkillRows.card("skill", 68, 1, { [6000] = { share = 0.8 }, [LEAST] = 650 }).cost, "80% Stamina, at least 650")
    eq(SkillRows.card("skill", 68, 1, { [6000] = { share = 0.8 }, [LEAST] = 80 }).cost, "80% Stamina, at least 80",
        "no range: the same number is said too")
    eq(SkillRows.card("skill", 68, 1, { [6000] = { share = 0.8 }, [LEAST] = 0 }).cost, "80% Stamina", "there is none")
    eq(SkillRows.card("skill", 68, 1, { [6000] = { share = 0.8 } }), nil, "without the least amount")
    eq(SkillRows.card("skill", 68, 1, { [6000] = 700, [LEAST] = 700 }), nil, "an amount now")
    eq(SkillRows.card("skill", 79, 1, { [7212] = 90, [7213] = 120 }), nil, "so is a swing's")
end)

test("nothing read: a card of words alone, or none", function()
    eq(SkillRows.card("skill", 1, 1, nil), nil)
    eq(SkillRows.card("skill", 49, 1, {}), nil)
    eq(SkillRows.card("skill", 23, 1, nil).cost, "All Stamina")
    eq(#SkillRows.card("skill", 23, 1, nil).rows, 0)
end)

test("a line about the lines around it is there only with one of them", function()
    local raw = numbers("skill", 56, 2)
    raw["Job05Parameter.WarCryParam.BuffParams.1._DefenceMultipleFactor"] = nil
    eq(said(SkillRows.card("skill", 56, 2, raw)),
        "Press again while shouting:\nKnockdown Power and Guard Breaking | +35%, 15 s")
    raw["Job05Parameter.WarCryParam.BuffParams.1._Time"] = nil
    eq(said(SkillRows.card("skill", 56, 2, raw)), "")
    eq(SkillRows.card("skill", 56, 2, raw).cost, "40 Stamina")
    raw = numbers("skill", 49, 1)
    raw["Job04Parameter._SnatchParam._Elements.0._Param._HightRerityTableAddPer"] = nil
    eq(said(SkillRows.card("skill", 49, 1, raw)),
        "Rare Item Chance per Steal, Larger Targets | +8%\nGoes back to 0% after a rare item")
    raw["Job04Parameter._SnatchParam._Elements.0._Param._HightRerityTableAddPer_LargeEM"] = nil
    eq(said(SkillRows.card("skill", 49, 1, raw)), "")
end)

test("a number that is none is missing", function()
    for _, bad in ipairs({ 0 / 0, 1 / 0, -1 / 0, "130", {}, false }) do
        eq(SkillRows.card("skill", 1, 1, { [1000] = bad }), nil, tostring(bad))
    end
end)

test("other numbers of a new version are written as they are", function()
    I18n.set("ru")
    eq(SkillRows.card("skill", 1, 1, { [1000] = 1250.5 }).cost, "1 250,5 выносливости")
    eq(SkillRows.card("skill", 1, 1, { [1000] = { share = 0.125 } }).cost, "12,5% выносливости", "a share now")
    eq(SkillRows.card("skill", 61, 1, { [5220] = 700 }).cost, "700 выносливости", "no share any more")
    I18n.set("en")
    local raw = numbers("skill", 103, 1)
    raw["Job01Parameter.AscertainParam.BuffParams.0._DefenceMultipleFactor"] = 125
    eq(said(SkillRows.card("skill", 103, 1, raw)), "Damage Taken | +25%\nStamina Cost per Deflect | 60")
    raw["Job01Parameter.AscertainParam.BuffParams.0._DefenceMultipleFactor"] = 100
    eq(said(SkillRows.card("skill", 103, 1, raw)), "Stamina Cost per Deflect | 60", "no change is no row")
end)

test("the numbers as the game keeps them, a Single's rounding with them, are shown as they are meant", function()
    local function single(x) return (string.unpack("f", string.pack("f", x))) end
    for _, lang in ipairs(LANGS) do
        I18n.set(lang)
        for _, skill in ipairs(Skills.cards) do
            local raw = numbers(skill.kind, skill.id, skill.form)
            for key, v in pairs(raw) do raw[key] = type(v) == "table" and { share = single(v.share) } or single(v) end
            eq(said(SkillRows.card(skill.kind, skill.id, skill.form, raw)), lines(skill[lang]), skill.name)
        end
        for id = 1, 120 do
            for form = 1, 3 do
                local raw = numbers("skill", id, form)
                for key, v in pairs(raw) do raw[key] = type(v) == "table" and { share = single(v.share) } or single(v) end
                local card = SkillRows.card("skill", id, form, raw)
                eq(card and card.cost, price(Skills.prices[id][lang], form), id .. " " .. form)
            end
        end
    end
    I18n.set("en")
end)

test("every line has its words in both languages and a place for each of its numbers", function()
    local count = 0
    for kind, skills in pairs(Data) do
        for id, skill in pairs(skills) do
            local all = {}
            for _, line in ipairs(skill.prices or {}) do all[#all + 1] = line or nil end
            for _, rows in ipairs(skill.rows or {}) do
                for _, row in ipairs(rows or {}) do all[#all + 1] = row end
            end
            for _, line in ipairs(all) do
                local where = kind .. " " .. id
                for _, lang in ipairs(LANGS) do
                    local text = line.value and line.value[lang] or line[lang]
                    eq(type(line[lang]) == "string" and type(text) == "string", true, where)
                    for i = 1, #line.nums do eq(text:find("{" .. i .. "}", 1, true) ~= nil, true, where) end
                    eq(text:find("{" .. #line.nums + 1 .. "}", 1, true), nil, where)
                end
                count = count + 1
            end
        end
    end
    eq(count > 150, true)
end)

T.finish()
