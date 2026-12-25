-- The numbers of the skills' cards read from the game: with the game's own tables (skill_tables.lua) every card and every
-- price comes out as approved (approved_skills.lua), and what cannot be read is what it was in the game's build the
-- cards were approved for.
package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local R = require("stubs/reframework")
local I18n = require("DD2DamageMeter/i18n")
local HiddenScreens = require("DD2DamageMeter/game/hidden_screens")
local HiddenStatsGame = require("DD2DamageMeter/game/hidden_stats")
local SkillRows = require("DD2DamageMeter/skill_rows")
local SkillNumbers = require("DD2DamageMeter/game/skill_numbers")
local Keepers = require("stubs/keepers")
local Tables = require("skill_tables")
local Skills = require("approved_skills")

local RESOURCE = 560147732   -- the projectiles of the magicks

-- the game ------------------------------------------------------------------------------------------------------------

local function single(x) return (string.unpack("f", string.pack("f", x))) end

local function curve(points, times)
    return R.object("via.AnimationCurve", {}, { ["evaluate(System.Single)"] = function(_, x)
        assert(math.type(x) == "float", "a Single is asked for by a float")
        if x <= points[1][1] then return single(points[1][2] * times) end
        for i = 2, #points do
            local a, b = points[i - 1], points[i]
            if x <= b[1] then return single((a[2] + (b[2] - a[2]) * (x - a[1]) / (b[1] - a[1])) * times) end
        end
        return single(points[#points][2] * times)
    end })
end

-- One of the game's objects out of a plain table (skill_tables.lua), each number of it `times` as large.
local function object(v, times)
    if type(v) == "number" then return single(v * times) end
    if v.curve then return curve(v.curve, times) end
    local items, boxed = {}, false
    for i, item in ipairs(v.array or v.list or {}) do
        items[i] = object(item, times)
        if type(item) == "number" then
            local x = items[i]
            boxed, items[i] = true, R.object("System.Single", {}, { ToString = function() return tostring(x) end })
        end
    end
    if v.array then return R.array(items, boxed and "System.Single[]" or "app.Item[]") end
    if v.list then return R.list(items) end
    local fields = {}
    for name, field in pairs(v) do fields[name] = object(field, times) end
    return R.object("app.Param", fields)
end

-- A game of these tables; o: times (every number so many times as large), containers (R.new), without = { [part] = true }
-- of human, stamina, shells. Returns its parts.
local function game(o)
    o = o or {}
    local times, without = o.times or 1, o.without or {}
    R.new({ containers = o.containers })
    local jobs = {}
    for name, job in pairs(Tables.jobs) do jobs[name] = object(job, times) end
    local lists = {}
    for i, entries in ipairs(Tables.stamina) do
        local items = {}
        for k, e in ipairs(entries) do
            items[k] = R.object("app.HumanStaminaParameterAdditional",
                { ID = e[1], Type = e[2], Value = single(e[3] * times), Rate = single(e[4] * times),
                    MinValue = single((e[5] or 0) * times) })
        end
        lists[i] = R.object("app.HumanStaminaParameterAdditionalData",
            { Parameters = R.array(items, "app.HumanStaminaParameterAdditional[]") })
    end
    local stamina = R.object("app.HumanStaminaParameter",
        { ConsumeParameters = R.array(lists, "app.HumanStaminaParameterAdditionalData[]") })
    local params = {}
    for hash, shell in pairs(Tables.shells) do
        local one = object(shell, times)
        one.fields._ShellParamIdHash = hash
        params[#params + 1] = one
    end
    table.sort(params, function(a, b) return a.fields._ShellParamIdHash < b.fields._ShellParamIdHash end)
    local data = R.list({
        R.object("app.ShellParamDataInfo", { _ResourceIDHash = 7, _Data = R.object("app.ShellParamData", {}) }),
        R.object("app.ShellParamDataInfo", { _ResourceIDHash = RESOURCE,
            _Data = R.object("app.ShellParamData", { ShellParams = R.list(params) }) }),
    })
    local request = R.object("app.ShellRequest", { ["<DataListProp>k__BackingField"] =
        R.object("app.ShellParamDataList", { _ShellParamDataArray = data }) })
    local player = R.character({ chara_id = 1 })
    if not without.shells then player.fields["<ShellRequest>k__BackingField"] = request end
    local human = R.object("app.HumanParameter", {
        JobParam = R.object("app.JobParameter", jobs),
        StaminaParam = not without.stamina and stamina or nil,
        ActionParam = R.object("app.HumanActionParameter", { HealAmountParam = object(Tables.heal, times) }),
    })
    local manager = R.object("app.CharacterManager",
        { ["<HumanParam>k__BackingField"] = not without.human and human or nil },
        { get_ManualPlayer = function() return player end })
    R.singleton("app.CharacterManager", manager)
    return { human = human, jobs = jobs, stamina = stamina, lists = lists, player = player, request = request,
        manager = manager, params = params }
end

local now = 0
SkillNumbers.clock = function() return now end

local function fresh(o)
    now = 100
    SkillNumbers.reset()
    return game(o)
end

-- The healer: 1000 magick, 1768 health, and what the test changes. Asked of the mod's own readers.
local HEALER = 77
local healer
local function status()
    local function factors(v) return R.array({ false, false, false, false, R.object("System.Single", {},
        { ToString = function() return tostring(v) end }) }, "System.Single[]") end
    return R.object("app.PlayerAttackDefenceStatus", {
        ["<BasicMagicAttack>k__BackingField"] = healer.magick, ["<AdditionalMagicAttack>k__BackingField"] = 0.0,
        ["<RightWeaponMagicAttack>k__BackingField"] = healer.weapon, ["<LeftWeaponMagicAttack>k__BackingField"] = 0.0,
        ["<ArmorMagicAttack>k__BackingField"] = 0.0,
        ["<ElementAttackMultipleFactor>k__BackingField"] = factors(healer.light),
        ["<ElementAttackAddFactor>k__BackingField"] = factors(healer.added) })
end
local function heal(changes)
    healer = { magick = 400.0, weapon = 600.0, light = 1.0, added = 0.0, health = 1768.0, worn = {} }
    for key, v in pairs(changes or {}) do healer[key] = v end
end
HiddenScreens.calculator = function(id)
    if id ~= HEALER then return nil end
    return R.object("app.PlayerStatusCalculator", {}, { calcAttackDefenceWithEquipmentAndBuff = status })
end
HiddenScreens.max_health = function(id) return id == HEALER and healer.health or nil end
HiddenScreens.worn = function(id) return id == HEALER and healer.worn or nil end
HiddenStatsGame.augment = function(name) return name == "Job03_01" and { v1 = 20, v2 = 0 } or nil end

-- words ---------------------------------------------------------------------------------------------------------------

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

local function approved(what)
    for _, lang in ipairs({ "en", "ru" }) do
        I18n.set(lang)
        for _, skill in ipairs(Skills.cards) do
            local raw = SkillNumbers.read(skill.kind, skill.id, skill.form, HEALER)
            eq(said(SkillRows.card(skill.kind, skill.id, skill.form, raw)), lines(skill[lang]), what .. " " .. skill.name)
        end
        for id = 1, 120 do
            for form = 1, 3 do
                local prices = Skills.prices[id][lang]
                local card = SkillRows.card("skill", id, form, SkillNumbers.read("skill", id, form, HEALER))
                eq(card and card.cost, prices[math.min(form, #prices)] or nil, what .. " " .. id .. " " .. form)
            end
        end
    end
    I18n.set("en")
end

test("with the game's own tables every card and every price is the approved one", function()
    heal()
    fresh()
    approved("arrays")
    fresh({ containers = true })
    approved("containers")
end)

test("with nothing to read they are the same: the numbers of the build they were approved for", function()
    heal()
    fresh({ without = { human = true, shells = true } })
    approved("nothing")
    SkillNumbers.reset()
    R.new()
    approved("no game")
end)

test("every number is read from the game, not only the ones of a build", function()
    heal()
    fresh({ times = 2 })
    local read = 0
    for _, kind in ipairs({ "skill", "core", "action" }) do
        for id = 1, 400 do
            for form = 1, 3 do
                local raw = SkillNumbers.read(kind, id, form, HEALER)
                for _, need in ipairs(SkillRows.needs(kind, id, form)) do
                    local got, build = raw[need.key], need.build
                    if type(build) == "table" then got, build = got.share, build.share end
                    if build ~= nil then
                        near(got, build * 2, 1e-3 * build, tostring(need.key))
                        read = read + 1
                    end
                end
            end
        end
    end
    eq(read > 400, true, "numbers: " .. read)
end)

test("the least a share takes is read from its entry, 0 is none; the build's stands in for one not read", function()
    for _, case in ipairs({ { -650.0, 650 }, { 0.0 }, { -0.0 }, { 0 }, { 700.0, 700 }, { 0 / 0, 700 }, { -1 / 0, 700 },
        { "0", 700 }, { false, 700 } }) do
        local G = fresh()
        for _, e in ipairs(G.lists[6].fields.Parameters.items) do e.fields.MinValue = case[1] end
        for _, id in ipairs({ 68, 69 }) do
            local raw = SkillNumbers.read("skill", id, 1)
            for lang, least in pairs({ en = "80% Stamina, at least ", ru = "80% выносливости, не меньше " }) do
                I18n.set(lang)
                eq(SkillRows.card("skill", id, 1, raw).cost, case[2] and least .. case[2] or least:match("^[^,]+"),
                    id .. " " .. lang .. " " .. tostring(case[1]))
            end
            I18n.set("en")
        end
    end
end)

test("no least amount is an answer: it is not asked for again", function()
    local G = fresh()
    for _, e in ipairs(G.lists[6].fields.Parameters.items) do e.fields.MinValue = 0.0 end
    local raw = SkillNumbers.read("skill", 68, 1)
    local calls = #R.calls
    for _, e in ipairs(G.lists[6].fields.Parameters.items) do e.fields.MinValue = -650.0 end
    for _ = 1, 8 do
        now = now + 1.1
        eq(SkillNumbers.read("skill", 68, 1), raw, "the same table")
    end
    eq(#R.calls, calls, "nothing read")
    eq(SkillRows.card("skill", 68, 1, raw).cost, "80% Stamina")
end)

test("the numbers of a new version are in every kind of price", function()
    fresh({ times = 2 })
    for _, case in ipairs({ { 4, 3, "280 Stamina, then 180 to 80", "280 выносливости, потом 180–80" },
        { 16, 2, "60 Stamina per second, 160 per shot", "60 выносливости/с, выстрел 160" },
        { 21, 3, "48 Stamina per volley", "48 выносливости за залп" },
        { 27, 1, "Stamina Cost ×3.5", "Расход выносливости ×3,5" },
        { 38, 1, "200 Stamina, +100 per extra dash", "200 выносливости, потом по 100" },
        { 50, 2, "260 Stamina, then 156 per second", "260 выносливости, потом 156/с" },
        { 75, 2, "40 Stamina per blade", "40 выносливости за клинок" },
        { 79, 1, "18% Stamina per swing, last 24%", "18–24% выносливости за удар" },
        { 84, 1, "200 Stamina per stake, last 400", "200–400 выносливости" },
        { 102, 1, "240 Stamina, then 160", "240 выносливости, потом 160" },
        { 112, 2, "300 Stamina, then 140 and 60", "300 выносливости, потом 140 и 60" } }) do
        local id, form = case[1], case[2]
        for i, lang in ipairs({ "en", "ru" }) do
            I18n.set(lang)
            local card = SkillRows.card("skill", id, form, SkillNumbers.read("skill", id, form))
            eq(card.cost, case[2 + i], id .. " " .. lang)
        end
    end
    I18n.set("en")
end)

test("the first of two entries with one number is the one taken", function()
    local G = fresh()
    local items = G.lists[1].fields.Parameters.items
    items[#items + 1] = R.object("app.HumanStaminaParameterAdditional", { ID = 1000, Type = 0, Value = -7.0, Rate = 1.0 })
    eq(SkillNumbers.read("skill", 1, 1)[1000], 130)
end)

-- what cannot be --------------------------------------------------------------------------------------------------------

test("a number that cannot be is not taken: the build's stands in", function()
    for _, bad in ipairs({ 0.0, 5.0, -1 / 0, 0 / 0, "-130", false }) do
        local G = fresh()
        for _, e in ipairs(G.lists[1].fields.Parameters.items) do e.fields.Value = bad end
        eq(SkillRows.card("skill", 1, 1, SkillNumbers.read("skill", 1, 1)).cost, "130 Stamina", tostring(bad))
    end
    for _, bad in ipairs({ 0.0, -30.0, 1 / 0, 0 / 0, "30", false }) do
        local G = fresh()
        for _, buff in ipairs(G.jobs.Job01Parameter.fields.AscertainParam.fields.BuffParams.items) do
            buff.fields._DefenceMultipleFactor = bad
        end
        eq(said(SkillRows.card("skill", 103, 1, SkillNumbers.read("skill", 103, 1))),
            "Damage Taken | -70%\nStamina Cost per Deflect | 60", tostring(bad))
    end
    local G = fresh()
    G.jobs.Job01Parameter.fields.AscertainParam.fields.ConsumeStamina = 0.5
    eq(SkillRows.card("skill", 103, 1, SkillNumbers.read("skill", 103, 1)).cost, "30 Stamina per second",
        "one the game keeps below zero")
    G = fresh()
    G.params[1].fields._ShellAdditionalParameter = nil
    G.jobs.Job02Parameter.fields.FullBlastParam.fields.Damage = R.object("via.AnimationCurve")
    approved("a part gone")
end)

test("nothing raises, whatever the game answers", function()
    local G = fresh()
    G.human.poison, G.player.poison = true, true
    eq(SkillRows.card("skill", 1, 1, SkillNumbers.read("skill", 1, 1)).cost, "130 Stamina")
    fresh()
    sdk.get_managed_singleton = function() error("gone") end
    eq(SkillRows.card("skill", 1, 1, SkillNumbers.read("skill", 1, 1)).cost, "130 Stamina")
    eq(#SkillRows.card("skill", 64, 1, SkillNumbers.read("skill", 64, 1)).rows, 1)
    local worn = HiddenScreens.worn
    HiddenScreens.worn = function() error("no") end
    eq(SkillNumbers.read("action", 302, 1, HEALER).heal, nil)
    HiddenScreens.worn = worn
end)

test("a skill the mod has nothing to say of is nil", function()
    fresh()
    eq(SkillNumbers.read("skill", 40, 1), nil)
    eq(SkillNumbers.read("skill", 5000, 1), nil)
    eq(SkillNumbers.read("core", 1, 1), nil)
    eq(SkillNumbers.read("ring", 1, 1), nil)
    eq(SkillNumbers.read(nil, nil, nil, nil), nil)
    eq(type(SkillNumbers.read("skill", 23, 1)), "table", "one with words alone in its price")
end)

-- when ------------------------------------------------------------------------------------------------------------------

test("a skill is read once a world, and its table stays the same", function()
    local G = fresh()
    local raw = SkillNumbers.read("skill", 10, 1)
    near(raw[1015], 1, 1e-6)
    local calls = #R.calls
    now = now + 60
    for _ = 1, 5 do eq(SkillNumbers.read("skill", 10, 1), raw, "the same table") end
    eq(SkillNumbers.read("skill", 10, 2)[1020] ~= nil, true)
    eq(SkillNumbers.read("skill", 1, 1)[1000], 130)
    eq(#R.calls, calls, "the stamina table is read once for all of them")
    G.lists[1].fields.Parameters.items[3].fields.Value = -200.0
    eq(SkillNumbers.read("skill", 1, 1)[1000], 130)
    SkillNumbers.reset()
    eq(SkillNumbers.read("skill", 1, 1)[1000], 200, "a new world")
end)

test("what could not be read is asked for again, once a second and a few times", function()
    local G = fresh({ without = { human = true } })
    local raw = SkillNumbers.read("skill", 1, 1)
    eq(raw[1000], 130, "the build's")
    G.manager.fields["<HumanParam>k__BackingField"] = game({ times = 2 }).human
    R.singleton("app.CharacterManager", G.manager)
    now = now + 0.5
    eq(SkillNumbers.read("skill", 1, 1), raw, "not yet")
    now = now + 0.6
    local new = SkillNumbers.read("skill", 1, 1)
    eq(new[1000], 260)
    eq(raw[1000], 130, "the table given before is as it was")

    fresh({ without = { human = true } })
    raw = SkillNumbers.read("skill", 103, 1)
    for _ = 1, 40 do
        now = now + 1.1
        eq(SkillNumbers.read("skill", 103, 1), raw, "the same numbers, the same table")
    end
    G = game()
    now = now + 1.1
    local calls = #R.calls
    eq(SkillNumbers.read("skill", 103, 1), raw)
    eq(#R.calls, calls, "given up for this world")
end)

test("a clock that starts anew does not stop the asking", function()
    local G = fresh({ without = { human = true } })
    SkillNumbers.read("skill", 1, 1)
    G.manager.fields["<HumanParam>k__BackingField"] = game({ times = 2 }).human
    R.singleton("app.CharacterManager", G.manager)
    now = 5
    eq(SkillNumbers.read("skill", 1, 1)[1000], 260)
end)

-- whose -----------------------------------------------------------------------------------------------------------------

test("the healing is the one of the character shown", function()
    heal()
    fresh()
    local raw = SkillNumbers.read("action", 302, 1, HEALER)
    near(raw.heal, 132.111, 0.001)
    eq(SkillNumbers.read("action", 302, 1, HEALER), raw)
    healer.weapon = 1600.0
    now = now + 0.5
    eq(SkillNumbers.read("action", 302, 1, HEALER), raw, "looked at once a second")
    now = now + 0.6
    -- 0.135 × (1768 × (0.1 + 2000 × 0.0001) + 2000 × 0.5 + 125)
    near(SkillNumbers.read("action", 302, 1, HEALER).heal, 223.479, 0.001)
    for i = 1, 30 do
        now = now + 1.1
        healer.weapon = 1600.0 + i
        near(SkillNumbers.read("action", 302, 1, HEALER).heal, 0.135 * (1768 * (0.1 + (2000 + i) * 0.0001)
            + (2000 + i) * 0.5 + 125), 0.001, "for as long as it is shown")
    end
end)

test("the light of an enchantment and the healed one's augment are in it", function()
    heal({ light = 1.5, added = 100.0 })
    fresh()
    near(SkillNumbers.read("action", 302, 1, HEALER).heal, 0.135 * (1768 * 0.26 + 800 + 125), 0.001)
    heal({ worn = { Job03_01 = true } })
    fresh()
    near(SkillNumbers.read("action", 302, 1, HEALER).heal, 132.111 * 1.2, 0.001)
end)

test("a healer who cannot be read has no such row, never another's", function()
    heal()
    fresh()
    eq(SkillNumbers.read("action", 302, 1, HEALER).heal ~= nil, true)
    local raw = SkillNumbers.read("action", 302, 1, 5)
    eq(raw.heal, nil, "at once, though the other one was read just now")
    eq(said(SkillRows.card("action", 302, 1, raw)), "After Leaving the Sigil | lasts 4 s")
    eq(SkillNumbers.read("action", 302, 1, nil).heal, nil)
    eq(SkillNumbers.read("action", 302, 1, HEALER).heal ~= nil, true, "and at once when it is known who")
    heal({ magick = 0 / 0 })
    fresh()
    eq(SkillNumbers.read("action", 302, 1, HEALER).heal, nil)
    heal({ health = false })
    fresh()
    eq(SkillNumbers.read("action", 302, 1, HEALER).heal, nil)
end)

test("nothing of the game's is kept", function()
    heal()
    fresh()
    approved("all")
    local n, where = Keepers.new(R, { read = SkillNumbers.read, reset = SkillNumbers.reset }).held()
    eq(n, 0, table.concat(where, " "))
end)

T.finish()
