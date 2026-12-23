-- What the hidden-stats panel shows for each augment, ring, weapon and armour, for food, potions and extracts: short
-- rows, a name and a number. The game's own description over the panel says what the thing does, so a row says only how
-- much. What each number means in full, and where that is known from, is in hidden_stats_data.lua, which hands these
-- rows out with its entries; the numbers are the game's, read live (game/hidden_stats.lua, game/hidden_food.lua) and
-- placed by hidden_stats_model.lua. Pure data.
--
--   Rows.augments[name], Rows.types[special], Rows.fields[field], Rows.bane, Rows.all_debilitations -> { Row, ... }
--     for an augment, a ring by its Special type, a ring by an armour field, a ring against a list of enemies, the
--     ring whose nine resistances are equal; in the order they are shown
--   Rows.weapons[id] -> { Row, ... }   a weapon with a rule of its own, by its item id
--   Rows.against[id], Rows.stun, Rows.aura[words] -> Row   a weapon against a kind of enemies, a weapon's stun, a piece
--     of armour with the aura of the Lost Rites (words: "rites" | "trials", what its Russian description calls them);
--     hidden_stats_data.lua puts these together with each other and with a ring's by the item
--   Rows.food[what] -> Row   one thing food, a potion or an extract does; put together by the item too
--   Row = { ru, en, value, nums, ... }  the name in both languages and the number: a text for both or { ru, en };
--     "{n}" in them stands for nums[n] = { src, as, by }, as in hidden_stats_data.lua (as = { ru, en }: these words
--     when the number is there and not 0, for what the game keeps as a yes or no), a "[...]" part is left out when
--     a number in it is 0 or missing. "{whom}" in a name: "to you", or "to the pawn" when the screen shows one.
--     A row whose numbers are all 0 or missing is left out, one without numbers is always there.
--     text = { ru, en } in place of a name and a number: a line of words
--     stat, pct, add: a share of a stat of the character shown (stat: a key of HiddenStatsModel's base; pct, add: the
--       paths of the percent and of the fixed part): the number is what that comes to now, `value` stands in while
--       nobody is known; no_pawn: and for a pawn (it holds only without pawns); known: the row is left out while
--       nobody is known (a weapon's: the bare share would be taken for one of all the attack, the weapon's included)
--     fallback: there only when no row before it is;  follows: only when one is
--     Of the character shown, and left out when what they need cannot be read:
--     taken = "phys" | "magic": the change of the damage taken (with stat, pct, add or add alone as what is added)
--     attack = "attack" | "magic_attack": what the fixed amount `add` is of all of the attack now
--     lasts: the seconds all of the health lasts at a loss of so many a second (a path)
--     poison: the path of { rate, every }, a share of the full max health every so many frames: {1} in the value is
--       what that takes in a second
--     mark: "approx" for a number not settled yet, shown with "≈ " before it (hidden_stats_data.lua says when)
local Rows = { augments = {}, types = {}, fields = {}, weapons = {}, against = {}, aura = {}, food = {} }

local KG = { ru = "{1} кг", en = "{1} kg" }
local SECONDS, LESS_SECONDS = { ru = "{1} с", en = "{1} s" }, { ru = "-{1} с", en = "-{1} s" }
local FOR_SECONDS = { ru = "{1}, {2} с", en = "{1}, {2} s" }
local LOSS, GAIN = { ru = "-{1} в секунду", en = "-{1} per second" }, { ru = "+{1} в секунду", en = "+{1} per second" }
local UP_TO = { ru = "до {1}", en = "up to {1}" }

-- A row: its name in ru and en, its number's text, then one { src, as[, by] } per place {1}, {2}, ...
local function R(ru, en, value, ...)
    local nums = {}
    for i, n in ipairs({ ... }) do nums[i] = { src = n[1], as = n[2], by = n[3] } end
    return { ru = ru, en = en, value = value, nums = nums }
end

-- `row` with more fields.
local function with(row, more)
    for key, v in pairs(more) do row[key] = v end
    return row
end

-- What a share `pct` (and the fixed amount `add`) of the base stat `stat` comes to now.
local function now(ru, en, stat, pct, add)
    if add == nil then return with(R(ru, en, "{1}", { pct, "signed_pct" }), { stat = stat, pct = pct }) end
    return with(R(ru, en, { ru = "[{1} и ]{2}", en = "[{1} and ]{2}" }, { add, "signed" }, { pct, "signed_pct" }),
        { stat = stat, pct = pct, add = add })
end

local function no_pawn(row) return with(row, { no_pawn = true }) end
local function known(row) return with(row, { known = true }) end
local function fallback(row) return with(row, { fallback = true }) end
local function follows(row) return with(row, { follows = true }) end

-- The change of the damage taken by what a defense row adds.
local function taken(kind, stat, pct, add) return { taken = kind, stat = stat, pct = pct, add = add } end
-- What a fixed amount is of the attack now.
local function attack(kind) return { attack = kind, add = "v1" } end

-- One row a step of a curve: `value` at a distance or a load up to `to`; as many as game/hidden_stats.lua gives.
local function steps(ru, en)
    local rows = {}
    for n = 1, 4 do
        rows[n] = R(ru, en, "{1}", { "curve.steps." .. n .. ".y", "signed_pct" },
            { "curve.steps." .. n .. ".to", "dec" })
    end
    return rows
end

local A = Rows.augments

-- Fighter
A.Job01_00 = { R("Угроза", "Threat", "{1}", { "v1", "mult" }) }
A.Job01_01 = { now("Физ. защита", "Defense", "phys_defence", "v2", "v1"), taken("phys", "phys_defence", "v2", "v1") }
A.Job01_02 = { R("Предел веса", "Max carry weight", KG, { "v1", "signed" }) }
A.Job01_03 = { R("Удержание поднятого", "Holding one lifted", SECONDS, { "v1", "signed" }),
    R("Удержание прижатого", "Holding one pinned", SECONDS, { "v2", "signed" }) }
A.Job01_04 = { R("Подъём после падения", "Getting up after a fall", LESS_SECONDS, { "v1", "dec" }),
    R("Ползание", "Crawling", LESS_SECONDS, { "v2", "dec" }) }
-- Archer
A.Job02_00 = { R("Урон", "Damage", "{1}", { "v1", "add" }) }
A.Job02_01 = { R("Макс. выносливость", "Max stamina", "{1}", { "v1", "signed" }) }
A.Job02_02 = { R("Расход масла", "Oil use", "{1}", { "v1", "mult" }), R("Свет", "Light", "×{1}", { "v2", "dec" }) }
A.Job02_03 = { R("Урон по уязвимым местам", "Damage to weak points", "{1}", { "v1", "add" }) }
A.Job02_04 = { R("Скорость на скалах", "Speed on ledges", "{1}", { "v1", "mult" }),
    R("Скорость на враге", "Speed on an enemy", "{1}", { "v2", "mult" }) }
-- Mage
A.Job03_00 = { now("Маг. защита", "Magick defense", "magic_defence", "v2", "v1"),
    taken("magic", "magic_defence", "v2", "v1") }
A.Job03_01 = { R("Лечение", "Healing", "{1}", { "v1", "signed_pct" }) }
A.Job03_02 = { R("Длительность недугов", "Duration of debilitations", "{1}", { "v1", "mult" }) }
A.Job03_03 = { R("Длительность", "Duration", "{1}", { "v1", "mult" }) }
A.Job03_04 = { R("Скорость восстановления", "Recovery speed", "{1}", { "v1", "add" }) }
-- Thief
A.Job04_00 = { R("Угроза", "Threat", "{1}", { "v1", "mult" }) }
A.Job04_01 = { R("Здоровье за добивание", "Health per finishing blow", "{1}", { "v1", "signed_pct" }) }
A.Job04_02 = { R("Расход выносливости", "Stamina use", "{1}", { "v1", "mult" }) }
A.Job04_03 = { R("Расход выносливости", "Stamina use", "{1}", { "v1", "mult" }) }
A.Job04_04 = { R("Сила", "Strength", "{1}", { "v1", "signed" }), attack("attack") }
-- Warrior
A.Job05_00 = { R("Макс. здоровье", "Max health", "{1}", { "v1", "signed" }) }
A.Job05_01 = { R("Сила толчка и тяги", "Push and pull power", "{1}", { "v1", "mult" }) }
A.Job05_02 = { R("Пробивание блока", "Guard breaking", "{1}", { "v1", "signed_pct" }) }
A.Job05_03 = { R("Сбивание с ног", "Knockdown power", "{1}", { "v1", "signed_pct" }) }
A.Job05_04 = { R("Потеря макс. здоровья", "Loss of max health", "{1}", { "v1", "mult" }) }
-- Sorcerer
A.Job06_00 = { R("Накопление недугов", "Debilitation buildup", "{1}", { "v1", "signed_pct" }) }
A.Job06_01 = { R("Порча", "Spoiling", "-{1}", { "v1", "rest" }),
    R("Порча головы медузы", "Spoiling of a Medusa head", "-{1}", { "v2", "rest" }) }
A.Job06_02 = { R("Сопротивление", "Resistance", "{1}", { "v1", "signed_pct" }) }
A.Job06_03 = { R("Урон стихией", "Elemental damage", "{1}", { "v1", "signed_pct" }) }
A.Job06_04 = { R("Магия", "Magick", "{1}", { "v1", "signed" }), attack("magic_attack") }
-- Mystic Spearhand
A.Job07_00 = { R("Скорость с грузом", "Speed with a load", "{1}", { "v1", "mult" }) }
A.Job07_01 = { R("Золото из мешочков", "Gold from pouches", "{1}", { "v1", "mult" }) }
A.Job07_02 = { now("Сила днём", "Strength by day", "strength", "v2", "v1"),
    now("Магия ночью", "Magick at night", "magic", "v2", "v1") }
A.Job07_03 = { R("Кристаллы Разлома", "Rift Crystals", "{1}", { "v1", "mult" }) }
A.Job07_04 = { R("Расход выносливости", "Stamina use", "{1}", { "v1", "mult" }) }
-- Magick Archer
A.Job08_00 = { R("Защита пешек", "Defense of the pawns", "{1}", { "v1", "signed" }) }
A.Job08_01 = { R("Выносливость за добивание", "Stamina per finishing blow", "{1}", { "v1", "signed_pct" }) }
-- one percentage point: one enemy in a hundred more that leaves something
A.Job08_02 = { R("Добыча", "Loot", { ru = "{1} на 100 врагов", en = "{1} in 100 enemies" }, { "v1", "whole" }) }
A.Job08_03 = { R("Сила и магия пешек", "Pawns' strength and magick", "{1}", { "v1", "signed" }) }
A.Job08_04 = { R("Подъём пешки", "Reviving a pawn", LESS_SECONDS, { "v1", "dec" }) }
-- Trickster
A.Job09_00 = { R("Дальность", "Range", { ru = "60 м", en = "60 m" }) }
A.Job09_01 = { R("Шанс на +1 изделие", "Chance of +1 item", "{1}", { "v1", "pct" }) }
A.Job09_02 = { R("Шанс нападения", "Chance of an ambush", "{1}", { "v1", "mult" }) }
A.Job09_03 = { R("Зрение врагов", "Enemy sight", "{1}", { "v1", "mult" }) }
A.Job09_04 = { R("Рост симпатии", "Affinity gain", "{1}", { "v1", "mult" }) }
-- Warfarer
A.Job10_00 = { R("Расход выносливости", "Stamina use", "{1}", { "v1", "mult" }) }
A.Job10_01 = { R("Ступень веса", "Weight class", "-{1}", { "v1", "num" }) }
-- one row: its description is the longest, the block at the guild has no room for a second
A.Job10_03 = { R("Шанс золота / мяса", "Chance of gold / meat", "{1} / {2}", { "additional.cash", "pct" },
    { "additional.meat", "pct" }) }
A.Job10_04 = { R("Расход выносливости", "Stamina use", "{1}", { "v1", "mult" }) }
-- one row too: in some of the game's languages its description is four lines long
A.Job10_05 = { R("Доля для пешек[ до {2} м]", "Pawns' share[ within {2} m]", "{1}", { "v2", "share" },
    { "v1", "dec" }) }
A.Job10_06 = { R("Расход выносливости", "Stamina use", "{1}", { "v1", "mult" }) }

-- Rings by an armour field --------------------------------------------------------------------------------------------

local function field(name, ru, en, value, as) Rows.fields[name] = { R(ru, en, value, { "fields." .. name, as }) } end

field("PhysicalDefence", "Физ. защита", "Defense", "{1}", "signed")
field("MagicDefence", "Маг. защита", "Magick defense", "{1}", "signed")
table.insert(Rows.fields.PhysicalDefence, taken("phys", nil, nil, "fields.PhysicalDefence"))
table.insert(Rows.fields.MagicDefence, taken("magic", nil, nil, "fields.MagicDefence"))
field("SlashDefenceRate", "Рубящий урон {whom}", "Slash damage {whom}", "-{1}", "pct")
field("StrikeDefenceRate", "Дробящий урон {whom}", "Blunt damage {whom}", "-{1}", "pct")
field("FireDefence", "Урон огнём", "Fire damage", "-{1}", "pct")
field("IceDefence", "Урон льдом", "Ice damage", "-{1}", "pct")
field("ThunderDefence", "Урон молнией", "Lightning damage", "-{1}", "pct")
field("PoisonResist", "Стойкость к яду", "Poison resistance", "{1}", "signed_pct")
field("SleepResist", "Стойкость ко сну", "Sleep resistance", "{1}", "signed_pct")
field("WaterResist", "Стойкость к намоканию", "Drenched resistance", "{1}", "signed_pct")
field("OilResist", "Стойкость к осмолению", "Tarred resistance", "{1}", "signed_pct")
field("SilentResist", "Стойкость к немоте", "Silence resistance", "{1}", "signed_pct")
field("StoneResist", "Стойкость к окаменению", "Petrification resistance", "{1}", "signed_pct")
field("FireResist", "Стойкость к воспламенению", "Burning resistance", "{1}", "signed_pct")
field("IceResist", "Стойкость к заморозке", "Frozen resistance", "{1}", "signed_pct")
field("FaintResist", "Стойкость к обмороку", "Fainting resistance", "{1}", "signed_pct")
field("ColdResist", "Стойкость к холоду", "Cold resistance", "{1}", "signed_pct")

Rows.all_debilitations = { R("Стойкость ко всем недугам", "All debilitations", "{1}",
    { "fields.PoisonResist", "signed_pct" }) }

-- The enemies' names have no place in a row: a line of words under it.
Rows.bane = { R("Урон", "Damage", "{1}", { "efficacy.rate", "signed_pct" }),
    follows({ text = { ru = "{1}[ и ещё {2}]", en = "{1}[ and {2} more]" },
        nums = { { src = "efficacy.kinds", as = "list" }, { src = "efficacy.unnamed", as = "num" } } }) }

-- Rings by their Special type -----------------------------------------------------------------------------------------

local T = Rows.types

local function max_health(path) return R("Макс. здоровье", "Max health", "{1}", { path, "signed" }) end
local function max_stamina(path) return R("Макс. выносливость", "Max stamina", "{1}", { path, "signed" }) end
local function carry_weight(path) return R("Предел веса", "Max carry weight", KG, { path, "signed" }) end
local function threshold() return R("Порог здоровья", "At health up to", "{1}", { "v1", "pct" }) end
local function invulnerable(path) return R("Неуязвимость", "Invulnerable", SECONDS, { path, "dec" }) end

T[1], T[2], T[3] = { max_health("v1") }, { max_stamina("v1") }, { carry_weight("v1") }
T[4] = { max_health("v1"), max_stamina("v2"), carry_weight("v3") }
T[5] = { R("Сила", "Strength", "{1}", { "v1", "signed" }), attack("attack") }
T[6] = { R("Магия", "Magick", "{1}", { "v1", "signed" }), attack("magic_attack") }
T[7] = { R("Опыт с врагов", "Experience", "{1}", { "v1", "signed_pct" }) }
T[8] = { R("Дисциплина с врагов", "Discipline", "{1}", { "v1", "signed_pct" }) }
T[9] = { R("Здоровье за победу", "Health per kill", "{1}", { "v1", "signed" }) }
T[10] = { R("Чтение заклинаний", "Casting speed", "{1}", { "v1", "signed_pct" }) }
T[11] = { R("Чтение заклинаний", "Casting speed", "{1}", { "v1", "signed_pct" }),
    R("Макс. здоровье", "Max health", "-{1}", { "v2", "pct" }) }
T[12] = { R("Сопротивление сбиванию", "Knockdown resistance", "{1}", { "v1", "signed" }) }
T[13] = { R("Расход на блок щитом", "Stamina per shield block", "-{1}", { "v1", "pct" }) }
T[14] = { R("Вся атака после парирования", "All attack after a parry", FOR_SECONDS, { "v1", "signed_pct" },
    { "v2", "dec" }) }
T[15] = steps("Сила при грузе до {2} кг", "Strength with a load up to {2} kg")
T[15][5] = fallback(R("Сила с лёгким грузом", "Strength with a light load", UP_TO, { "curve.top", "signed_pct" }))
T[16] = { threshold(), R("Лечение в секунду", "Healing per second", "{1}", { "v2", "pct" }) }
T[17] = { threshold(), now("Сила", "Strength", "strength", "v2") }
T[18] = { now("Сила при 100% здоровья", "Strength at full health", "strength", "v1") }
T[20] = { R("Угроза врагов", "Enemies' threat", { ru = "до +8 каждую {1} с", en = "up to +8 every {1} s" },
    { "v1", "dec" }), follows(R("Расстояние", "Distance", { ru = "20 м", en = "20 m" })) }
T[21] = { R("Восстановление выносливости", "Stamina recovery", "{1}", { "v1", "signed_pct" }) }
T[22] = { R("Сбивание с ног", "Knockdown power", "{1}", { "v1", "signed" }) }
T[23] = steps("Дистанция до {2} м", "Distance up to {2} m")
T[23][5] = fallback(R("Выстрел вблизи", "Shot from close by", UP_TO, { "curve.top", "signed_pct" }))
T[24] = { R("Урон {whom} спереди", "Damage taken from the front", "-{1}", { "v1", "pct" }),
    R("Урон {whom} сзади", "Damage taken from behind", "{1}", { "v2", "signed_pct" }) }
T[25] = { R("Урон в спину", "Damage from behind", "{1}", { "v1", "signed_pct" }) }
T[26] = { R("Защита поднятой пешки", "Defense of a revived pawn", FOR_SECONDS, { "v1", "signed_pct" },
    { "v2", "dec" }) }
T[27] = { R("Лечение предметами", "Healing from items", "{1}", { "v1", "signed_pct" }) }
T[29] = { R("Урон любого удара", "Damage of any hit", "1") }
T[30] = { R("Рост симпатии", "Affinity gain", "{1}", { "v1", "signed_pct" }) }
T[31] = { R("Урон предметами", "Thrown objects", "{1}", { "v1", "signed_pct" }),
    R("Урон взрывчаткой", "Thrown explosives", "{1}", { "v2", "signed_pct" }),
    R("Урон существами", "Thrown creatures", "{1}", { "v3", "signed_pct" }) }
T[32] = { threshold(), invulnerable("v2"), R("Перезарядка", "Cooldown", SECONDS, { "v3", "dec" }) }
T[33] = { R("Шанс", "Chance", "{1}", { "v1", "pct" }),
    R("Замедление врага", "Enemy slowed", FOR_SECONDS, { "v3", "rest" }, { "v2", "frames" }) }
T[34] = { R("Макс. здоровье", "Max health", "{1}", { "v2", "signed_pct" }),
    R("Макс. выносливость", "Max stamina", "-{1}", { "v1", "pct" }) }
T[35] = { R("Здоровье в бою", "Health in battle", LOSS, { "v1", "dec" }), { lasts = "v1" } }
T[36] = { R("Здоровье днём", "Health by day", LOSS, { "v1", "dec" }),
    R("Здоровье ночью", "Health at night", GAIN, { "v2", "dec" }) }
T[37] = { R("Шанс на кроликов", "Chance of rabbits", "{1}", { "v1", "pct" }) }
-- one effect of the two rings together
T[38] = { R("Своя пешка", "Your pawn", { ru = "встаёт сразу", en = "up at once" }),
    R("Наёмная", "A hired one", { ru = "вдвое быстрее", en = "twice as fast" }) }
T[59] = T[38]
T[40] = { R("Здоровье без попаданий", "Health while you miss", LOSS, { "always.per_sec", "num" }),
    R("Пауза за попадание", "Pause per hit", SECONDS, { "always.cool", "dec" }) }
T[41] = { R("Возврат выносливости", "Stamina returned", "{1}", { "v1", "pct" }) }
T[42] = { R("Восстановление без пешек", "Recovery without pawns", "{1}", { "v1", "signed_pct" }) }
T[43] = { R("Чтение без пешек", "Casting without pawns", "{1}", { "v1", "signed_pct" }) }
T[44] = { no_pawn(now("Сила без пешек", "Strength without pawns", "strength", "v1")) }
T[45] = { no_pawn(now("Магия без пешек", "Magick without pawns", "magic", "v1")) }
T[46] = { R("Расход на рывок без пешек", "Sprint stamina without pawns", "-{1}", { "v1", "pct" }) }
T[47] = { R("Вся защита без пешек", "All defense without pawns", "{1}", { "v1", "signed_pct" }) }
T[48] = { R("Золото с врагов", "Gold from enemies", "{1}", { "v1", "signed_pct" }),
    R("Опыт", "Experience", "-{1}", { "v2", "pct" }) }
T[49] = { R("Редкая добыча", "Rarest loot", "5% → {1}", { "drop.rate_up", "rare" }),
    R("Попыток добычи", "Extra loot tries", "{1}", { "drop.count_up", "signed" }),
    R("Побед до усиления", "Wins to strengthen it", "{1}", { "drop.wins", "num" }) }
T[50] = { now("Сила голыми руками", "Bare-handed strength", "strength", "v1") }
T[51] = { R("Сбивание голыми руками", "Bare-handed knockdown", "{1}", { "v1", "signed_pct" }) }
T[53] = Rows.bane
T[54] = { R("Прыжок по ветру", "Jump with the wind", UP_TO, { "v1", "signed_pct" }),
    R("Бросок по ветру", "Throw with the wind", UP_TO, { "v2", "signed_pct" }) }
T[55] = { R("Остаётся здоровья", "Health left", "1"), invulnerable("v1") }
T[56] = { R("Ступень веса", "Weight class", "-1") }
-- the vocation's own chance; the one it is a share of while no vocation is known
T[57] = { R("Шанс реликвии за удар", "Relic chance per hit", "{1}",
        { "pickpocket.base", "pct", "pickpocket.factor" }),
    fallback(R("Базовый шанс реликвии", "Base relic chance", "{1}", { "pickpocket.base", "pct" })) }
T[58] = { R("Выносливость за удар", "Stamina per hit", { ru = "сила удара × {1}", en = "power × {1}" },
        { "rejuv.factor", "dec" }),
    R("За серию не больше", "Per combo at most", "{1}", { "rejuv.cap", "dec" }) }

-- Weapons with a rule of their own, by item id ------------------------------------------------------------------------

local W = Rows.weapons

-- `row` with the share of the health it holds at, the {2} of its name.
local function at_health(row, path)
    row.nums[2] = { src = path, as = "pct" }
    return known(row)
end

W[1010] = { known(now("Сила за удар", "Strength per hit", "strength", "v1")),
    known(now("За серию не больше", "Per combo at most", "strength", "v2")) }
W[2010] = W[1010]
W[1207] = { at_health(now("Сила при здоровье до {2}", "Strength at health up to {2}", "strength", "health.add"),
    "health.to") }
W[1610] = { at_health(now("Магия при здоровье от {2}", "Magick at health from {2}", "magic", "health.add"),
    "health.from") }
W[1413] = { R("Расстояние до сокровищ", "Distance to treasure", { ru = "до {1} м", en = "up to {1} m" },
    { "glow.range", "dec" }) }
W[1804] = { R("Опыт с врагов", "Experience", "{1}", { "v1", "signed_pct" }),
    R("Расход выносливости", "Stamina use", "{1}", { "v2", "times" }) }
W[1906] = { R("Здоровье, пока стоишь", "Health while still", GAIN, { "v1", "dec" }),
    R("Урон {whom}", "Damage {whom}", "{1}", { "v2", "add" }) }
W[2103] = { R("Шанс золота за удар", "Chance of gold per hit", "{1} / {2} / {3}", { "gold.1.chance", "pct" },
        { "gold.2.chance", "pct" }, { "gold.3.chance", "pct" }),
    R("Золото", "Gold", "{1} / {2} / {3}", { "gold.1.gold", "num" }, { "gold.2.gold", "num" },
        { "gold.3.gold", "num" }) }
W[2210] = { R("Окаменение за блок", "Petrification per block", "{1}", { "v1", "signed" }) }

-- Weapons against a kind of enemies -----------------------------------------------------------------------------------

-- The enemies as the weapon's description names them: some of the game's list for a weapon have no name of their own.
local function against(ru, en, ...)
    local row = R("Урон по " .. ru, "Damage to " .. en, "{1}", { "efficacy.rate", "signed_pct" })
    for _, id in ipairs({ ... }) do Rows.against[id] = row end
end

against("скелетам", "skeletons", 1100)
against("минотаврам", "minotaurs", 1104)
against("ограм", "ogres", 1205)
against("циклопам", "cyclopes", 1301)
against("драконам", "dragons", 1303, 1908)
against("волкам", "wolves", 1405)
-- the list is bandits and all the people of the towns; "humanoids" is the English description's word
against("людям", "humanoids", 1408, 1904)
against("гоблинам", "goblins", 1517, 2002)
against("грифонам", "griffins", 1708)
against("химерам", "chimeras", 1709)
against("гарпиям", "harpies", 1803)
against("ящерам", "saurians", 2006)

Rows.stun = R("Оглушение", "Stun", "{1}", { "stun", "num" })

-- Armour --------------------------------------------------------------------------------------------------------------

Rows.aura.rites = R("Урон {whom} в забытых обрядах", "Damage {whom} in Lost Rites", "-{1}", { "aura.rate", "pct" })
Rows.aura.trials = R("Урон {whom} в Землях испытаний", "Damage {whom} in Lost Rites", "-{1}", { "aura.rate", "pct" })

-- Food, potions and extracts ------------------------------------------------------------------------------------------

local F = Rows.food
local IN_FULL = { ru = "полностью", en = "in full" }

-- What an item gives in points, as the share of the maximum that 973 gives (its own number is one), and in full.
local function heals(key, ru, en)
    F[key] = R(ru, en, "{1}", { key, "signed" })
    F[key .. "_share"] = R(ru, en, "{1}", { key, "signed_pct" })
    F[key .. "_full"] = R(ru, en, "{1}", { "full." .. key, IN_FULL })
end
heals("health", "Здоровье", "Health")
heals("stamina", "Выносливость", "Stamina")
heals("max_health", "Возврат макс. здоровья", "Max health restored")
heals("max_stamina", "Возврат макс. выносливости", "Max stamina restored")

-- what it gives once it has turned into the next thing
F.later = R("Спустя {1}", "After {1}", "{2}[ {3}]", { "later.days", "days" }, { "later.heal", "signed" },
    { "later.poison", { ru = "и яд", en = "and poison" } })
-- Its mark is its sentence's too: how many of its frames the game counts in a second (hidden_stats_model.lua's FPS) has
-- not been timed. Once it has, the mark goes from here, and from RINGS.md, README.md and CHANGELOG.md with it.
F.poison = with(R("Отравление", "Poison", { ru = "-{1} в секунду", en = "-{1} a second" }),
    { poison = "poison", mark = "approx" })
F.poison_chance = R("Шанс отравиться", "Chance of poison", "{1}", { "poison_chance", "pct" })

-- For a time: the number and how long.
local function for_a_time(key, ru, en, path)
    F[key] = R(ru, en, "{1}, {2}", { path .. "." .. key, "signed_pct" }, { path .. ".seconds", "length" })
end
for_a_time("resist", "Стойкость ко всем недугам", "All debilitations", "boost")
for_a_time("attack", "Вся атака", "All attack", "boost")
for_a_time("defence", "Вся защита", "All defense", "boost")
for_a_time("recovery", "Восстановление выносливости", "Stamina recovery", "boost")
F.recovery_after = R("Восстановление выносливости потом", "Stamina recovery afterwards", "{1}, {2}",
    { "after.recovery", "signed_pct" }, { "after.seconds", "length" })
F.cold = R("Стойкость к холоду", "Cold resistance", "{1}, {2}", { "cold.resist", "signed" },
    { "cold.seconds", "length" })
F.party = R("Кому", "Works on", "{1}", { "party", { ru = "всему отряду", en = "the whole party" } })
F.no_spend = R("Выносливость не тратится", "Stamina is not spent", "{1}", { "no_spend", "length" })

-- the rest of what a meal gives is shown at the campfire
F.meal = R("Ужин: атака и защита", "Camp meal: attack and defense", "{1}", { "meal", "signed_pct" })

return Rows
