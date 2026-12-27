-- The ogre fight of the journal tests, built through Fight: Guts (the player, an archer), Torinald (a pawn, a thief)
-- and Leo (an ally) against an ogre and two lizards, with the names lookup of its game texts.
--   Fixture.build() -> fight, snap   a fresh fight, finished at 255 ("win"), and its full snapshot
--   Fixture.snap                      the snapshot of a fight built at load, for tests that only read it
--   Fixture.build_chart() -> fight, snap   the chart's fight: Guts (6 100) and Torinald (9 900) on the ogre with seven
--                                     skills between them, normal attacks by both (finished at 100); Fixture.chart its
--                                     snapshot built at load
--   Fixture.skeletons() -> snap       three kinds that the game calls the same: an ogre and five skeletons of two
--                                     sizes, all but the last killed. Fixture.skeletons_ctx(told, badges|nil) the ctx
--                                     (Russian) in which `told` gives the names by the enemy's id, as F.SKELETONS has
--                                     them, and badges the medallions by the CharaID
--   Fixture.phases(o|nil) -> fight, snap   a won fight with a demon of two phases, two lizards killed and a wolf alive:
--                                     for the second phase another character (DEMON2) takes the place of the first
--                                     (DEMON), who is left alive with most of its health. o: unmarked = true: the boss
--                                     bar was seen for the second alone; again = true: the first is hit once more after
--                                     the second was; fled = true: the second is not killed; third = true: a character
--                                     more, DEMON0, a phase before them. FIRST_HIT: when the second was hit first
--   Fixture.crowd(people) -> snap     a fight as full as they come: 36 enemies of 14 kinds, `people` (4) party members,
--                                     an ally, falls, heals of every kind, long names and numbers of seven digits;
--                                     Fixture.crowd_ctx(lang) the ctx with its names, some kinds with a badge;
--                                     Fixture.is_crowd_name(s)   whether s is a name of somebody or something in it
--   Fixture.with_tables(snap) -> snap   that crowd with a table of the weaknesses for each kind: the first two (one
--                                     with a badge, one without) with as many rows, as long names and numbers as there
--                                     are
--   Fixture.crowd_session(people, bosses) -> total   the sum of a session of such fights (session.lua) with that many
--                                     party members (1 to 16) and kinds of bosses (0 to 14)
--   Fixture.ctx(lang) -> ctx          { names, i18n } with the language set (default "ru")
--   Fixture.hit(fight, t, attacker, victim, hp0, hp1, o)   one more hit (o: Hit fields such as skill, region, element)
--   Fixture.region(before, after, part) -> Hit.region
--   Fixture.GUTS, TORI, LEO, OGRE, LIZ1, LIZ2, WOLF, DEMON0, DEMON, DEMON2, NORMAL, OGRE_FOE
local i18n = require("DD2DamageMeter/i18n")
local Names = require("DD2DamageMeter/names")
local Fight = require("DD2DamageMeter/fight")
local Session = require("DD2DamageMeter/session")

local F = {}

F.GUTS = { key = "a1", name = "Guts", kind = "player", base_id = "ch000000_00", max_hp = 2000, job = 2 }
F.TORI = { key = "a2", name = "Torinald", kind = "pawn", base_id = "ch100000_00", max_hp = 2400, order = 1, job = 4 }
F.LEO = { key = "a3", name = "Leo", kind = "ally", base_id = "ch300000_00", max_hp = 1800 }
F.OGRE = { key = "a10", name = "ch230000_00", kind = "enemy", base_id = "ch230000_00", chara_id = 2300, max_hp = 75000 }
F.LIZ1 = { key = "a11", name = "ch221002_00", kind = "enemy", base_id = "ch221002_00", chara_id = 2210, max_hp = 7600 }
F.LIZ2 = { key = "a12", name = "ch221002_00", kind = "enemy", base_id = "ch221002_00", chara_id = 2210, max_hp = 7600 }
F.WOLF = { key = "a13", name = "ch221001_00", kind = "enemy", base_id = "ch221001_00", chara_id = 2211, max_hp = 1000 }
local function demon(key)
    return { key = key, name = "ch261001_00", kind = "enemy", base_id = "ch261001_00", chara_id = 2610, max_hp = 40000 }
end
F.DEMON0, F.DEMON, F.DEMON2 = demon("a32"), demon("a31"), demon("a30")

F.NORMAL = { attack = "N_連斬_1", normal = true }
F.OGRE_FOE = { chara_id = 2300, weak = 130, resist = 32, defence = 250, magic_defence = 180, enabled = 8395888 }

local ENEMIES = { ch230000_00 = "Огр", ch221002_00 = "Ящер", ch221001_00 = "Волк", ch261001_00 = "Демон" }
local SKILLS = { Job02_ThreefoldArrow = "Дождь стрел", Job03_Frigor = "Мороз", Job02_Explosive = "Взрывная стрела",
                 Job04_Cutthroat = "Перерезать горло", Job04_Pilfer = "Кража", Job04_Shadow = "Тень",
                 Job03_FullRecover = "Серебряный тоник" }
local ITEMS = { [38] = "Фруктовые пилюли" }
local MESSAGES = {
    ru = {
        ui080101_40 = "Недуг: отравление", ui080101_41 = "Недуг: быстродействующий яд", ui080101_42 = "Недуг: сон",
        ui080101_43 = "Недуг: обморок", ui080101_37 = "Недуг: обморожение", ui080101_38 = "Недуг: ледяные оковы",
        Status_1 = "Защита", Status_3 = "Маг. защита", job03_act_01 = "Исцеление",
    },
    en = {
        ui080101_40 = "Debilitation: Blighted", ui080101_41 = "Debilitation: Fulminant Poison",
        ui080101_42 = "Debilitation: Sleep", ui080101_43 = "Debilitation: Unconscious",
        ui080101_37 = "Debilitation: Frostbite", ui080101_38 = "Debilitation: Ice-Bound",
        Status_1 = "Defense", Status_3 = "Magick Defense", job03_act_01 = "Anodyne",
    },
}

local NAMES = Names.new({
    enemy = function(base_id) return ENEMIES[base_id] end,
    skill = function(ref) return ref and ref.id and SKILLS[ref.id] or nil end,
    item = function(id) return ITEMS[id] end,
    message = function(name, lang) return (MESSAGES[lang] or {})[name] end,
})

function F.ctx(lang)
    i18n.set(lang or "ru")
    return { names = NAMES, i18n = i18n }
end

function F.region(before, after, part)
    return { before = before, after = after, part = part }
end

function F.hit(f, t, attacker, victim, hp0, hp1, o)
    local h = { t = t, attacker = attacker, victim = victim, skill = {}, final = hp0 - hp1, hp0 = hp0, hp1 = hp1 }
    for k, v in pairs(o or {}) do h[k] = v end
    f:add_hit(h)
end

function F.build()
    local hit, region = F.hit, F.region
    local GUTS, TORI, LEO, OGRE, LIZ1, LIZ2 = F.GUTS, F.TORI, F.LEO, F.OGRE, F.LIZ1, F.LIZ2
    local f = Fight.new(0)
    hit(f, 0, TORI, OGRE, 75000, 74000,
        { skill = F.NORMAL, region = region({ Slash = 1000 }, { Slash = 1000 }, "body"), foe = F.OGRE_FOE })
    hit(f, 5, GUTS, OGRE, 74000, 73300, { skill = { id = "Job02_ThreefoldArrow" }, element = "Fire",
        region = region({ Shoot = 100, Enchant = 400 }, { Shoot = 100, Enchant = 600 }, "head") })
    hit(f, 6, LEO, OGRE, 73300, 72800,
        { skill = { attack = "N_斬り", normal = true }, region = region({ Slash = 500 }, { Slash = 500 }, "body") })
    for i = 0, 4 do
        hit(f, 10 + i, OGRE, GUTS, 2000 - 100 * i, 1900 - 100 * i, { types = { Blow = 100 } })
    end
    hit(f, 15, OGRE, GUTS, 1500, 1300, { element = "Fire", types = { Magic = 200 } })
    hit(f, 62, TORI, LIZ1, 7600, 0, { skill = F.NORMAL, region = region({ Slash = 7600 }, { Slash = 7600 }) })
    hit(f, 70, GUTS, LIZ2, 7600, 7200,
        { skill = { id = "Job03_Frigor" }, element = "Ice", region = region({ Magic = 1000 }, { Magic = 400 }) })
    f:add_heal({ t = 100, target = GUTS, amount = 230.9, effective = 230.9, source = { kind = "item", item_id = 38 } })
    f:add_heal({ t = 200, target = GUTS, amount = 15, effective = 15, source = { kind = "other" } })
    hit(f, 252, TORI, OGRE, 72800, 0,
        { skill = F.NORMAL, region = region({ Slash = 72800 }, { Slash = 72800 }, "body") })
    f:finish(255, "win")
    return f, f:snapshot(255, true)
end

F.FIRST_HIT = 21

function F.phases(o)
    o = o or {}
    local hit, GUTS, TORI, LEO, D1, D2 = F.hit, F.GUTS, F.TORI, F.LEO, F.DEMON, F.DEMON2
    local f, frigor = Fight.new(0), { skill = { id = "Job03_Frigor" } }
    if o.third then
        hit(f, 0.5, TORI, F.DEMON0, 40000, 38000, { skill = F.NORMAL })
        hit(f, 0.6, F.DEMON0, GUTS, 2000, 1995, { types = { Blow = 5 } })
        f:note_boss(F.DEMON0.key, 40000)
    end
    hit(f, 1, TORI, D1, 40000, 37000, { skill = F.NORMAL })
    if not o.unmarked then f:note_boss(D1.key, 40000) end
    hit(f, 2, GUTS, D1, 37000, 36000, frigor)
    hit(f, 3, LEO, D1, 36000, 35600, { skill = F.NORMAL })
    hit(f, 4, nil, D1, 35600, 35500, { status = "Poison", skill = { status = "Poison" } })
    hit(f, 5, D1, GUTS, 2000, 1900, { types = { Blow = 100 } })
    hit(f, 6, D1, TORI, 2400, 2340, { types = { Slash = 60 } })
    hit(f, 10, GUTS, F.LIZ1, 7600, 0, { skill = F.NORMAL })
    hit(f, 11, TORI, F.LIZ2, 7600, 0, { skill = F.NORMAL })
    hit(f, 12, GUTS, F.WOLF, 1000, 900, { skill = F.NORMAL })
    hit(f, 20, D2, GUTS, 1900, 1870, { types = { Blow = 30 } })
    hit(f, F.FIRST_HIT, TORI, D2, 40000, 10000, { skill = F.NORMAL })
    f:note_boss(D2.key, 40000)
    hit(f, 22, GUTS, D2, 10000, 4000, frigor)
    if o.again then hit(f, 23, GUTS, D1, 35500, 35000, frigor) end
    hit(f, 24, LEO, D2, 4000, 3500, { skill = F.NORMAL })
    if not o.fled then hit(f, 50, TORI, D2, 3500, 0, { skill = F.NORMAL }) end
    f:finish(55, "win")
    return f, f:snapshot(55, true)
end

-- By the party's sums: normal attacks 5 000 (Torinald 4 000, Guts 1 000), Перерезать горло 3 500, Дождь стрел 3 000,
-- Кража 2 000, Взрывная стрела 1 500 (the top five), then Мороз 600 and Тень 400 (the rest).
function F.build_chart()
    local f = Fight.new(0)
    local hp = F.OGRE.max_hp
    local function blow(t, who, skill, amount)
        F.hit(f, t, who, F.OGRE, hp, hp - amount, { skill = skill })
        hp = hp - amount
    end
    blow(1, F.TORI, F.NORMAL, 2500)
    blow(2, F.GUTS, { attack = "N_矢_1", normal = true }, 1000)
    blow(3, F.TORI, { id = "Job04_Cutthroat" }, 3500)
    blow(4, F.GUTS, { id = "Job02_ThreefoldArrow" }, 3000)
    blow(5, F.TORI, { id = "Job04_Pilfer" }, 2000)
    blow(6, F.GUTS, { id = "Job02_Explosive" }, 1500)
    blow(7, F.GUTS, { id = "Job03_Frigor" }, 600)
    blow(8, F.TORI, { id = "Job04_Shadow" }, 400)
    blow(9, F.TORI, F.NORMAL, 1500)
    f:finish(100, "win")
    return f, f:snapshot(100, true)
end

local _, snap = F.build()
F.snap = snap
local _, chart = F.build_chart()
F.chart = chart

-- Several kinds of one name ---------------------------------------------------------------------------

F.SKELETONS = { ch2300 = "Огр", ch2261 = "Скелет", ch2265 = "Скелет", ch2266 = "Скелет" }

function F.skeletons()
    local f = Fight.new(0)
    for i, e in ipairs({ { "ch2300", 40000 }, { "ch2261", 15000 }, { "ch2265", 15000 }, { "ch2266", 11000 },
            { "ch2261", 15000 }, { "ch2266", 11000 } }) do
        local id, hp = e[1], e[2]
        F.hit(f, i, i % 2 == 0 and F.GUTS or F.TORI, { key = "s" .. i, name = id, kind = "enemy", base_id = id,
            chara_id = tonumber(id:sub(3)), max_hp = hp }, hp, i < 6 and 0 or 1000,
            { region = F.region({ Slash = 100 }, { Slash = 100 * i }, "body") })
    end
    f:finish(20, "win")
    return f:snapshot(20, true)
end

function F.skeletons_ctx(told, badges)
    i18n.set("ru")
    return { names = Names.new({ enemy = function(id) return told[id] end }), i18n = i18n,
        badge = function(id) return badges and badges[id] or nil end }
end

-- The crowd -----------------------------------------------------------------------------------------

local LONG_PEOPLE = { "Gustave Константинович", "Alexandrina-Marie", "Victor", "Casca", "Broderick the Elder", "Ulrika",
    "Grigory-Rook", "Menella" }
local JOBS = { 10, 5, 6, 3, 1, 2, 4, 9 }
local KINDS = { "Высший скелет-военачальник", "Низший демон", "Блеммий", "Скелет", "Гуль", "Отступник", "Огр", "Гарпия",
    "Ночной грабитель с большой дороги", "Ящер", "Волк", "Химера", "Слизь", "Вурдалак" }
local LONG_SKILLS = { "Великое землетрясение", "Обычная атака небесного клинка", "Разрушительный выпад",
    "Серебряная поддержка", "Водоворот", "Горение", "Удар в небеса", "Клык дракона", "Великая вспышка",
    "Стальной раскол" }

local ITEM, ALLY = "Настойка укрепляющих трав и кореньев", "Ulrika of Melve"

function F.is_crowd_name(s)
    for _, list in ipairs({ LONG_PEOPLE, KINDS, LONG_SKILLS, { ITEM, ALLY } }) do
        for _, name in ipairs(list) do
            if name == s then return true end
        end
    end
    return false
end

local CROWD_NAMES = Names.new({
    enemy = function(base_id) return KINDS[tonumber(base_id:match("^ch3(%d%d)"))] end,
    skill = function(ref) return ref and ref.id and LONG_SKILLS[tonumber(ref.id:match("^Crowd_(%d+)"))] or nil end,
    item = function() return ITEM end,
    message = function(name, lang) return (MESSAGES[lang] or {})[name] end,
})

function F.crowd_ctx(lang)
    i18n.set(lang or "ru")
    return { names = CROWD_NAMES, i18n = i18n, badge = function(id) return id % 3 == 0 and 20 + id % 14 or nil end }
end

function F.crowd(people)
    local f, t, party, foes = Fight.new(0), 1, {}, {}
    for i = 1, people or 4 do
        party[i] = { key = "p" .. i, name = LONG_PEOPLE[i], kind = i == 1 and "player" or "pawn", job = JOBS[i],
            order = i > 1 and i - 1 or nil, max_hp = 3000, base_id = "ch10000" .. i .. "_00" }
    end
    local ally = { key = "ally", name = ALLY, kind = "ally", base_id = "ch300000_00", max_hp = 1800 }
    for i = 1, 36 do
        local kind = (i - 1) % #KINDS + 1
        -- the first ones are large, a kind comes in two sizes
        local hp = i <= 3 and 1234567 * (4 - i) or 5000 * kind + (i > 28 and 2500 or 0)
        local foe = { key = "e" .. i, name = "x", kind = "enemy", base_id = string.format("ch3%02d000_00", kind),
            chara_id = 2000 + kind, max_hp = hp }
        foes[i] = foe
        local left, steps = hp, 2 * #party * #LONG_SKILLS
        for j = 1, steps do
            if i > 3 and j > 12 then break end
            local who = party[(j - 1) % #party + 1]
            local skill = (j * 7 + i) % #LONG_SKILLS + 1
            local blow = math.floor(hp * (0.8 + 0.1 * (j % 4)) / (i > 3 and 13 or steps + 1))
            local types = ({ "Slash", "Blow", "Shoot", "Magic" })[j % 4 + 1]
            F.hit(f, t, who, foe, left, left - blow, { skill = { id = "Crowd_" .. skill },
                before = blow * 2, after = blow,
                element = ({ "Fire", "Ice", "Thunder", "Light" })[(j // 4) % 4 + 1], foe = { chara_id = foe.chara_id,
                    weak = 130, resist = 32, defence = 250, magic_defence = 180, enabled = 0 },
                region = F.region({ [types] = blow, Enchant = blow // 3 },
                    { [types] = blow * (j % 4 + 1) / 3, Enchant = blow // 7 }, j % 2 == 0 and "head" or "body") })
            left, t = left - blow, t + 0.2
        end
        F.hit(f, t, ally, foe, left, left - 20, { skill = F.NORMAL })
        F.hit(f, t, nil, foe, left - 20, left - 90, {})
        -- every fourth one lives
        if i % 4 ~= 0 then F.hit(f, t, party[i % #party + 1], foe, left - 90, 0, { skill = { id = "Crowd_1" } }) end
        for j, who in ipairs(party) do
            F.hit(f, t, foe, who, 3000, 3000 - 97 * i - 11 * j,
                { types = { Blow = 60, Slash = 41 }, before = 4000 * i, after = 97 * i + 11 * j })
        end
    end
    for j, who in ipairs(party) do
        for k = 1, #LONG_SKILLS do
            f:add_heal({ t = t, target = who, healer = party[(j + k) % #party + 1], amount = 100 * k + j,
                effective = 100 * k + j, source = { kind = "skill", id = "Crowd_" .. k } })
        end
        f:add_heal({ t = t, target = who, amount = 230.9, effective = 230.9, source = { kind = "item", item_id = 38 } })
        f:add_heal({ t = t, target = who, amount = 15, effective = 15, source = { kind = "other" } })
    end
    f:finish(t + 1, "win")
    local snap = f:snapshot(t + 1, true)
    snap.detail.signs = {
        c2001 = { place = { kind = "head", times = 1.9 }, weak = { "Light", "Fire" }, weak_weapon = "Blow",
            resist = { "Thunder", "Ice" }, resist_weapon = "Slash" },
        c2002 = { weak = {}, resist = { "Thunder" } },
    }
    return snap
end

function F.with_tables(snap)
    local function row(place, weak, state, ...) return { place = place, weak = weak, state = state, mult = { ... } } end
    local most = { row("spot", true, nil, 10.25, 10.25, 0.25, 6, 1.35, 0.75, 2, 1),
        row("body", nil, nil, 1, 1, 1, 1, 1, 1, 1, 1),
        row("hard", nil, nil, 0.25, 0.25, 0, 0.05, 0.01, 0.75, 0.25, 0.25),
        row("spot", true, "Rampage", 10.25, 10.25, 0.25, 6, 1.35, 0.75, 2, 1),
        row("body", nil, "HeartExposure", 4.5, 4, 4, 6, 2, 4, 4, 4) }
    snap.detail.weaknesses = { c2001 = most, c2002 = most }
    for i = 3, #KINDS do snap.detail.weaknesses["c" .. 2000 + i] = { most[2] } end
    return snap
end

-- `snap` with another table of enemies: a boss bar for the enemy `key`.
local function with_boss(snap, key)
    local copy, enemies, boss = {}, {}, { boss = true }
    for k, v in pairs(snap) do copy[k] = v end
    for k, v in pairs(snap.enemies) do enemies[k] = v end
    for k, v in pairs(enemies[key]) do boss[k] = v end
    enemies[key], copy.enemies = boss, enemies
    return copy
end

function F.crowd_session(people, bosses)
    local s, fights = Session.new(), {}
    for from = 1, people, 8 do
        local snap = F.crowd(math.min(8, people - from + 1))
        -- the second eight are the same people with other vocations
        for _, a in pairs(snap.actors) do
            if from > 1 and a.actor.job then a.actor.job = a.actor.job % 10 + 1 end
        end
        fights[#fights + 1] = snap
    end
    for _, snap in ipairs(fights) do s:keep(snap) end
    for i = 1, bosses do s:keep(with_boss(fights[1], "e" .. i)) end
    return s:total()
end

return F
