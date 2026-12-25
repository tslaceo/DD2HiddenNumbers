-- What the hidden-stats panel shows for each augment, ring, weapon and armour, for food, potions and extracts: short
-- rows, a name and a number. The game's own description over the panel says what the thing does, so a row says only how
-- much. What each number means in full, and where that is known from, is in hidden_stats_data.lua, which hands these
-- rows out with its entries; the numbers are the game's, read live (game/hidden_stats.lua, game/hidden_food.lua) and
-- placed by hidden_stats_model.lua. Pure data.
--
--   Rows.augments[name], Rows.types[special], Rows.fields[field], Rows.bane[id], Rows.all_debilitations -> { Row, .. }
--     for an augment, a ring by its Special type, a ring by an armour field, a ring against some enemies by its item
--     id, the ring whose nine resistances are equal; in the order they are shown
--   Rows.weapons[id] -> { Row, ... }   a weapon with a rule of its own, by its item id
--   Rows.against[id], Rows.stun, Rows.aura -> Row   a weapon against a kind of enemies, a weapon's stun, a piece of
--     armour with the aura of the Lost Rites; hidden_stats_data.lua puts these together with each other and with a
--     ring's by the item
--   Rows.food[what] -> Row   one thing food, a potion or an extract does; put together by the item too
--   Rows.becomes[id] -> Row   food that turns into another thing: into what and when, by its item id
--   Rows.stored -> Row   that it does not in the storage chest
--   Row = { ru, en, value, nums, ... }  the name in both languages and the number: a text for both or { ru, en };
--     "{n}" in them stands for nums[n] = { src, as, by }, as in hidden_stats_data.lua, a "[...]" part is left out when
--     a number in it is 0 or missing. A row whose numbers are all 0 or missing is left out, one without numbers is
--     always there: so a row whose text says all has the number it stands for in nums and no place for it.
--     text = { ru, en } in place of a name and a number: a line of words
--     stat, pct, add: a share of a stat of the character shown (stat: a key of HiddenStatsModel's base; pct, add: the
--       paths of the percent and of the fixed part): the number is what that comes to, `value` stands in while nobody
--       is known; most: the path of the percent it adds up to, in brackets after it; no_pawn: `value` for a pawn too
--       (it holds only without pawns); known: the row is left out while nobody is known (a weapon's: the bare share
--       would be taken for one of all the attack, the weapon's included)
--     of_attack = "attack" | "magic_attack": in brackets after the number, what the fixed amount `add` is of all of the
--       attack of the character shown; without the brackets while that is not known
--     equal = { path, path }: left out unless the two are one number: the row says it once for both
--     lang = "ru" | "en": only in that language (where the two do not say it in the same rows)
--     fallback: there only when no row before it is;  follows: only when one is
--     Of the character shown or of the very thing under the cursor, and left out when what they need cannot be read:
--     taken = "phys" | "magic": the change of the damage taken (with stat, pct, add or add alone as what is added)
--     poison: the path of { rate, every, longest }, a share of the full max health every so many frames: {1} in the
--       value is what that takes in a second, {2} how long it goes on at most
--     becomes = { ru, en }: what the thing under the cursor turns into, days: the path of the days a fresh one has:
--       a line of words with the time it has left
--     stored: only of a thing in the storage chest
--     wins: the path of the number of wins that turn the ring into the next one: {1} in the value; {2} is how many of
--       them are left, the number of wins alone while that is not known
local Rows = { augments = {}, types = {}, fields = {}, bane = {}, weapons = {}, against = {}, food = {}, becomes = {} }

local KG = { ru = "{1} кг", en = "{1} kg" }
local SECONDS, LESS_SECONDS = { ru = "{1} с", en = "{1} s" }, { ru = "-{1} с", en = "-{1} s" }
local FOR_SECONDS = { ru = "{1}, {2} с", en = "{1}, {2} s" }
local PER_SECOND = { ru = "{1} в секунду", en = "{1} per second" }
local LOSS, GAIN = { ru = "-{1} в секунду", en = "-{1} per second" }, { ru = "+{1} в секунду", en = "+{1} per second" }
local UP_TO = { ru = "до {1}", en = "up to {1}" }

-- A row: its name in ru and en, its number's text, then one { src, as[, by] } per place {1}, {2}, ...
local function R(ru, en, value, ...)
    local nums = {}
    for i, n in ipairs({ ... }) do nums[i] = { src = n[1], as = n[2], by = n[3] } end
    return { ru = ru, en = en, value = value, nums = nums }
end

-- A line of words, then its numbers as R's.
local function S(ru, en, ...)
    local row = R(nil, nil, nil, ...)
    row.text = { ru = ru, en = en }
    return row
end

-- `row` with more fields.
local function with(row, more)
    for key, v in pairs(more) do row[key] = v end
    return row
end

-- What the share `pct` of the base stat `stat` comes to.
local function share(ru, en, stat, pct)
    return with(R(ru, en, "{1}", { pct, "signed_pct" }), { stat = stat, pct = pct })
end

-- What the fixed amount v1 and the share v2 of the base stat `stat` come to together, in the row `named` makes.
local function amount_and_share(named, stat)
    return with(named({ ru = "[{1} и ]{2}", en = "[{1} and ]{2}" }, { "v1", "signed" }, { "v2", "signed_pct" }),
        { stat = stat, pct = "v2", add = "v1" })
end

local function no_pawn(row) return with(row, { no_pawn = true }) end
local function known(row) return with(row, { known = true }) end
local function only(lang, row) return with(row, { lang = lang }) end
local function fallback(row) return with(row, { fallback = true }) end
local function follows(row) return with(row, { follows = true }) end

-- The names of what more than one thing gives, an augment and a ring for the most part: each has its words here alone.
-- Each makes a row as R does, from the number's text and its places.
local function called(ru, en)
    return function(value, ...) return R(ru, en, value, ...) end
end
local threat = called("Внимание врагов", "Enemy Attention")
local defense, magick_defense = called("Защита", "Defense"), called("Магическая защита", "Magick Defense")
local max_health, max_stamina = called("Макс. здоровье", "Max Health"), called("Макс. выносливость", "Max Stamina")
local carry_weight = called("Макс. переносимый вес", "Max Carry Weight")
local weight_class = called("Ступень веса", "Weight Carried Status")
local health_per_kill = called("Здоровье за убийство", "Health per Kill")
local stamina_recovery = called("Восстановление выносливости", "Stamina Recovery")
local knockdown_power = called("Сбивание с ног", "Knockdown Power")
local knockdown_resistance = called("Устойчивость к сбиванию", "Knockdown Resistance")
local affinity_gain = called("Рост симпатии", "Affinity Gain")

-- The change of the damage taken by what the defense row over it adds.
local TAKEN = { phys = { "Получаемый физический урон", "Physical Damage Taken" },
    magic = { "Получаемый магический урон", "Magick Damage Taken" } }
local function taken(kind, stat, pct, add)
    return { ru = TAKEN[kind][1], en = TAKEN[kind][2], taken = kind, stat = stat, pct = pct, add = add }
end

-- A fixed amount, v1, and what it is of all of the attack.
local function flat(ru, en, kind)
    return with(R(ru, en, "{1}", { "v1", "signed" }), { of_attack = kind, add = "v1" })
end
local STRENGTH, MAGICK = flat("Сила", "Strength", "attack"), flat("Магия", "Magick", "magic_attack")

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
A.Job01_00 = { threat("{1}", { "v1", "mult" }) }
A.Job01_01 = { amount_and_share(defense, "phys_defence"), taken("phys", "phys_defence", "v2", "v1") }
A.Job01_02 = { carry_weight(KG, { "v1", "signed" }) }
A.Job01_03 = { R("Удержание поднятого врага", "Holding a Lifted Enemy", SECONDS, { "v1", "signed" }),
    R("Удержание прижатого врага", "Holding a Pinned Enemy", SECONDS, { "v2", "signed" }) }
A.Job01_04 = { R("Подъём после падения", "Recovery Time when Downed", LESS_SECONDS, { "v1", "dec" }),
    R("Ползание", "Recovery Time when Crawling", LESS_SECONDS, { "v2", "dec" }) }
-- Archer
A.Job02_00 = { R("Урон", "Damage", "{1}", { "v1", "add" }) }
A.Job02_01 = { max_stamina("{1}", { "v1", "signed" }) }
A.Job02_02 = { R("Расход масла", "Oil Use", "{1}", { "v1", "mult" }),
    R("Свет фонаря", "Lantern Light", "×{1}", { "v2", "dec" }) }
A.Job02_03 = { R("Урон по слабым местам", "Damage to Weak Points", "{1}", { "v1", "add" }) }
A.Job02_04 = { R("Скорость лазания по скалам", "Climbing Speed on Cliffs", "{1}", { "v1", "mult" }),
    R("Скорость лазания по врагам", "Climbing Speed on Enemies", "{1}", { "v2", "mult" }) }
-- Mage
A.Job03_00 = { amount_and_share(magick_defense, "magic_defence"), taken("magic", "magic_defence", "v2", "v1") }
A.Job03_01 = { R("Лечение", "Healing", "{1}", { "v1", "signed_pct" }) }
A.Job03_02 = { R("Длительность недугов", "Debilitation Duration", "{1}", { "v1", "mult" }) }
A.Job03_03 = { R("Длительность", "Duration", "{1}", { "v1", "mult" }) }
A.Job03_04 = { stamina_recovery("{1}", { "v1", "add" }) }
-- Thief
A.Job04_00 = { threat("{1}", { "v1", "mult" }) }
A.Job04_01 = { health_per_kill("{1}", { "v1", "signed_pct" }) }
A.Job04_02 = { R("Расход выносливости в захвате", "Stamina Cost when Grabbed", "{1}", { "v1", "mult" }) }
A.Job04_03 = { R("Расход при удержании врага", "Clinging and Pinning Stamina Cost", "{1}", { "v1", "mult" }) }
A.Job04_04 = { STRENGTH }
-- Warrior
A.Job05_00 = { max_health("{1}", { "v1", "signed" }) }
A.Job05_01 = { R("Сила толчка и тяги", "Push and Pull Power", "{1}", { "v1", "mult" }) }
A.Job05_02 = { R("Пробивание блока", "Guard Breaking", "{1}", { "v1", "signed_pct" }) }
A.Job05_03 = { knockdown_power("{1}", { "v1", "signed_pct" }) }
A.Job05_04 = { R("Потеря макс. здоровья", "Loss Gauge Buildup", "{1}", { "v1", "mult" }) }
-- Sorcerer
A.Job06_00 = { R("Накопление недугов у врагов", "Debilitation Buildup on Enemies", "{1}", { "v1", "signed_pct" }) }
A.Job06_01 = { R("Скорость порчи", "Spoiling Speed", "-{1}", { "v1", "rest" }),
    R("Скорость порчи головы медузы", "Medusa Head Spoiling Speed", "-{1}", { "v2", "rest" }) }
A.Job06_02 = { knockdown_resistance("{1}", { "v1", "signed_pct" }) }
A.Job06_03 = { R("Урон стихией, к которой враг уязвим", "Damage to Elemental Weakness", "{1}", { "v1", "signed_pct" }) }
A.Job06_04 = { MAGICK }
-- Mystic Spearhand
A.Job07_00 = { R("Скорость при переноске", "Speed when Carrying or Lifting", "{1}", { "v1", "mult" }) }
A.Job07_01 = { R("Золото из мешочков", "Gold from Pouches", "{1}", { "v1", "mult" }) }
A.Job07_02 = { amount_and_share(called("Сила днём", "Strength by Day"), "strength"),
    amount_and_share(called("Магия ночью", "Magick at Night"), "magic") }
A.Job07_03 = { R("Кристаллы Разлома", "Rift Crystals", "{1}", { "v1", "mult" }) }
A.Job07_04 = { R("Расход на рывок", "Dash Stamina Cost", "{1}", { "v1", "mult" }) }
-- Magick Archer
A.Job08_00 = { R("Вся защита пешек", "All Defense of Pawns", "{1}", { "v1", "signed" }) }
A.Job08_01 = { R("Выносливость за убийство", "Stamina per Kill", "{1}", { "v1", "signed_pct" }) }
-- one percentage point: about one enemy in a hundred more that leaves something
A.Job08_02 = { R("Дополнительная добыча", "Extra Loot", "{1}", { "v1", "in_hundred" }) }
A.Job08_03 = { R("Сила и магия пешек", "Pawns' Strength and Magick", "{1}", { "v1", "signed" }) }
A.Job08_04 = { R("Время воскрешения пешек", "Pawns' Revival Time", LESS_SECONDS, { "v1", "dec" }) }
-- Trickster
A.Job09_00 = { R("Сигнал о редких предметах", "Rare Item Alert", { ru = "ближе 60 м", en = "within 60 m" }) }
A.Job09_01 = { R("Шанс на +1 изделие", "Chance of +1 Item", "{1}", { "v1", "pct" }) }
A.Job09_02 = { R("Шанс нападения", "Chance of an Ambush", "{1}", { "v1", "mult" }) }
A.Job09_03 = { R("Зрение врагов", "Enemy Sight", "{1}", { "v1", "mult" }) }
A.Job09_04 = { affinity_gain("{1}", { "v1", "mult" }) }
-- Warfarer
A.Job10_00 = { R("Расход на навык оружия", "Weapon Skill Stamina Cost", "{1}", { "v1", "mult" }) }
A.Job10_01 = { weight_class("-{1}", { "v1", "num" }) }
-- one row: its description is the longest, the block at the guild has no room for a second
A.Job10_03 = { R("Шанс золота / мяса", "Chance of Extra Gold / Meat", "{1} / {2}",
    { "additional.cash", "pct" }, { "additional.meat", "pct" }) }
A.Job10_04 = { R("Расход на рывок и прыжок", "Dash and Jump Stamina Cost", "{1}", { "v1", "mult" }) }
-- one row too: in some of the game's languages its description is four lines long
A.Job10_05 = { R("Доля для пешек[ ближе {2} м]", "Pawns' Share[ within {2} m]", "{1}", { "v2", "share" },
    { "v1", "dec" }) }
-- the third form of a skill, which only a property of Dark Arisen's gear gives
A.Job10_06 = { R("Расход на навык Dark Arisen", "Dark Arisen Skill Stamina Cost", "{1}", { "v1", "mult" }) }

-- Rings by an armour field --------------------------------------------------------------------------------------------

Rows.fields.PhysicalDefence = { defense("{1}", { "fields.PhysicalDefence", "signed" }),
    taken("phys", nil, nil, "fields.PhysicalDefence") }
Rows.fields.MagicDefence = { magick_defense("{1}", { "fields.MagicDefence", "signed" }),
    taken("magic", nil, nil, "fields.MagicDefence") }

-- by the names the game has for the debilitations and for the resistances on the cards of armour
local function resistance(name, ru, en)
    Rows.fields[name] = { R(ru, en .. " Resistance", "{1}", { "fields." .. name, "signed_pct" }) }
end

resistance("SlashDefenceRate", "Устойчивость к режущему урону", "Slash")
resistance("StrikeDefenceRate", "Устойчивость к дробящему урону", "Strike")
resistance("FireDefence", "Устойчивость к огню", "Fire")
resistance("IceDefence", "Устойчивость ко льду", "Ice")
resistance("ThunderDefence", "Устойчивость к молнии", "Lightning")
resistance("PoisonResist", "Устойчивость к отравлению", "Blighted")
resistance("SleepResist", "Устойчивость ко сну", "Sleep")
resistance("WaterResist", "Устойчивость к намоканию", "Drenched")
resistance("OilResist", "Устойчивость к осмолению", "Tarred")
resistance("SilentResist", "Устойчивость к немоте", "Silence")
resistance("StoneResist", "Устойчивость к окаменению", "Petrification")
resistance("FireResist", "Устойчивость к воспламенению", "Caught Fire")
resistance("IceResist", "Устойчивость к ледяным оковам", "Ice-Bound")
resistance("FaintResist", "Устойчивость к обмороку", "Unconsciousness")
resistance("ColdResist", "Защита от холода", "Chilled")

Rows.all_debilitations = { R("Накопление недугов", "Debilitation Buildup", "-{1}", { "fields.PoisonResist", "pct" }) }

-- The enemies are families, each with several of the kinds in the game's list: most of those have no name of their own.
-- They have no place in a row: a line of words under it.
local function bane(id, ru, en)
    Rows.bane[id] = { R("Урон", "Damage", "{1}", { "efficacy.rate", "signed_pct" }),
        S(ru, en, { "efficacy.rate", "num" }) }
end
bane(10201, "Упыри, скелеты, гули, призраки, наваждения, привидения, блуждающие огни, дуллаханы, личи, "
    .. "вурдалаки, Смерть",
    "Undead, Skeletons, Ghouls, Phantoms, Phantasms, Specters, Wisps, Dullahans, Liches, Wights, Death")
bane(10202, "Дрейки, низшие драконы, драконы, Фимбул, Каратель, все губители, разорители и опустошители",
    "Drakes, Lesser Dragons, Dragons, Fimbl, Nex, all Purgeners")
bane(10227, "Барбатос, Сатанакия, низшие демоны", "Barbatos, Satanachia, Lesser Demons")

-- Rings by their Special type -----------------------------------------------------------------------------------------

local T = Rows.types

local function casting() return R("Скорость чтения заклинаний", "Casting Speed", "{1}", { "v1", "signed_pct" }) end
-- for a row whose name has no room for these words in Russian
local ALONE = only("ru", follows(S("Если в отряде нет пешек")))

-- `row` with the share of the health it holds at or below, or from, the {2} of its name.
local function at_health(row, path)
    row.nums[2] = { src = path, as = "pct" }
    return row
end

T[1], T[2] = { max_health("{1}", { "v1", "signed" }) }, { max_stamina("{1}", { "v1", "signed" }) }
T[3] = { carry_weight(KG, { "v1", "signed" }) }
T[4] = { max_health("{1}", { "v1", "signed" }), max_stamina("{1}", { "v2", "signed" }),
    carry_weight(KG, { "v3", "signed" }) }
T[5], T[6] = { STRENGTH }, { MAGICK }
T[7] = { R("Опыт за врагов", "Experience", "{1}", { "v1", "signed_pct" }) }
T[8] = { R("Дисциплина за врагов", "Discipline", "{1}", { "v1", "signed_pct" }) }
T[9] = { health_per_kill("{1}", { "v1", "signed" }) }
T[10] = { casting() }
T[11] = { casting(), max_health("-{1}", { "v2", "pct" }) }
T[12] = { knockdown_resistance("{1}", { "v1", "signed" }) }
T[13] = { R("Расход выносливости на блок щитом", "Shield Stamina Cost", "-{1}", { "v1", "pct" }) }
T[14] = { R("Урон после парирования", "Damage after a Deflect", FOR_SECONDS, { "v1", "signed_pct" }, { "v2", "dec" }) }
T[15] = steps("Сила при поклаже ≤ {2} кг", "Strength when Load ≤ {2} kg")
T[15][5] = fallback(R("Сила с лёгкой поклажей", "Strength with a Light Load", UP_TO, { "curve.top", "signed_pct" }))
T[16] = { S("При здоровье ≤ {1}", "When Health ≤ {1}", { "v1", "pct" }),
    R("Восстановление здоровья", "Passive Healing", PER_SECOND, { "v2", "pct" }) }
T[17] = { at_health(share("Сила при здоровье ≤ {2}", "Strength when Health ≤ {2}", "strength", "v2"), "v1") }
T[18] = { share("Сила при полном здоровье", "Strength at Full Health", "strength", "v1") }
-- v1 is how often it is given, every second
T[20] = { threat({ ru = "до +8 в секунду", en = "up to +8 per second" }, { "v1", "dec" }),
    follows(R("Радиус", "Range", { ru = "20 м", en = "20 m" })) }
T[21] = { stamina_recovery("{1}", { "v1", "signed_pct" }) }
T[22] = { knockdown_power("{1}", { "v1", "signed" }) }
T[23] = steps("Сила лука ближе {2} м", "Bow Strength within {2} m")
T[23][5] = fallback(R("Сила лука вблизи", "Bow Strength Close By", UP_TO, { "curve.top", "signed_pct" }))
T[24] = { R("Получаемый урон спереди", "Damage Taken from the Front", "-{1}", { "v1", "pct" }),
    R("Получаемый урон сзади", "Damage Taken from Behind", "{1}", { "v2", "signed_pct" }) }
T[25] = { R("Урон в спину", "Damage Dealt from Behind", "{1}", { "v1", "signed_pct" }) }
T[26] = { R("Защита воскресшей пешки", "Defense of a Revived Pawn", FOR_SECONDS, { "v1", "signed_pct" },
    { "v2", "dec" }) }
T[27] = { R("Лечение предметами", "Healing from Items", "{1}", { "v1", "signed_pct" }) }
T[29] = { R("Урон любого удара", "Damage of Any Hit", "1") }
T[30] = { affinity_gain("{1}", { "v1", "signed_pct" }) }
T[31] = { R("Урон бросаемых предметов", "Thrown Object Damage", "{1}", { "v1", "signed_pct" }),
    R("Урон бросаемой взрывчатки", "Thrown Explosive Damage", "{1}", { "v2", "signed_pct" }),
    R("Урон бросаемых существ", "Thrown Creature Damage", "{1}", { "v3", "signed_pct" }) }
T[32] = { at_health(R("Неуязвимость при здоровье ≤ {2}", "Invulnerable when Health ≤ {2}", SECONDS, { "v2", "dec" }),
        "v1"),
    R("Перезарядка", "Cooldown", SECONDS, { "v3", "dec" }) }
T[33] = { R("Шанс", "Chance", "{1}", { "v1", "pct" }),
    R("Замедление врага", "Attacker Slowed", FOR_SECONDS, { "v3", "rest" }, { "v2", "frames" }) }
T[34] = { max_health("{1}", { "v2", "signed_pct" }), max_stamina("-{1}", { "v1", "pct" }) }
T[35] = { R("Здоровье в бою", "Health in Battle", LOSS, { "v1", "dec" }),
    follows(R("Удары врагов исцеляют", "Enemy Hits Heal You", { ru = "на 100% урона", en = "100% of damage" })) }
T[36] = { R("Здоровье днём", "Health by Day", LOSS, { "v1", "dec" }),
    R("Здоровье ночью", "Health at Night", GAIN, { "v2", "dec" }) }
T[37] = { R("Шанс появления кроликов", "Chance of Rabbits", "{1}", { "v1", "pct" }) }
-- one effect of the two rings together
T[38] = { R("Основная пешка воскресает", "Main Pawn's Revival", { ru = "сразу", en = "instant" }),
    R("Наёмная пешка воскресает", "Support Pawn's Revival", { ru = "вдвое быстрее", en = "twice as fast" }) }
T[59] = T[38]
T[40] = { only("en", R(nil, "Health without Hits", LOSS, { "always.per_sec", "num" })),
    only("en", R(nil, "Each Hit Stops It for", SECONDS, { "always.cool", "dec" })),
    only("ru", S("В бою теряете {1} здоровья в секунду, каждое попадание по врагу останавливает потерю на {2} с", nil,
        { "always.per_sec", "num" }, { "always.cool", "dec" })) }
T[41] = { R("Возврат выносливости за навык", "Weapon Skill Stamina Recovered", "{1}", { "v1", "pct" }) }
T[42] = { R("Восстановление выносливости", "Stamina Recovery without Pawns", "{1}", { "v1", "signed_pct" }), ALONE }
T[43] = { R("Скорость чтения заклинаний", "Casting without Pawns", "{1}", { "v1", "signed_pct" }), ALONE }
T[44] = { no_pawn(share("Сила без пешек", "Strength without Pawns", "strength", "v1")) }
T[45] = { no_pawn(share("Магия без пешек", "Magick without Pawns", "magic", "v1")) }
T[46] = { R("Расход на рывок без пешек", "Dash Stamina Cost without Pawns", "-{1}", { "v1", "pct" }) }
T[47] = { R("Вся защита без пешек", "All Defense without Pawns", "{1}", { "v1", "signed_pct" }) }
T[48] = { R("Золото", "Gold from Enemies", "{1}", { "v1", "signed_pct" }),
    R("Опыт", "Experience", "-{1}", { "v2", "pct" }) }
T[49] = { R("Шанс редких материалов", "Rare Material Drop Rate", "5% → {1}", { "drop.rate_up", "rare" }),
    R("Дополнительная добыча с врага", "Extra Loot Rolls", "{1}", { "drop.count_up", "signed" }),
    with(R("Побед до усиления", "Wins to Upgrade", { ru = "осталось {2} из {1}", en = "{2} of {1} left" }),
        { wins = "drop.wins" }) }
T[50] = { share("Сила голыми руками", "Bare-Handed Strength", "strength", "v1") }
T[51] = { R("Сбивание с ног голыми руками", "Bare-Handed Knockdown Power", "{1}", { "v1", "signed_pct" }) }
T[53] = Rows.bane[10227]
T[54] = { R("Скорость прыжка по ветру", "Jump Speed with Wind", UP_TO, { "v1", "signed_pct" }),
    R("Сила броска по ветру", "Throw Power with Wind", UP_TO, { "v2", "signed_pct" }) }
T[55] = { S("Смертельный удар оставит вам 1 здоровья и даст {1} с неуязвимости",
    "A fatal blow leaves you at 1 Health, invulnerable for {1} s", { "v1", "dec" }) }
T[56] = { weight_class("-1") }
-- the vocation's own chance; the one it is a share of while no vocation is known
T[57] = { R("Шанс реликвии за удар", "Chance of Spoils per Hit", "{1}",
        { "pickpocket.base", "pct", "pickpocket.factor" }),
    fallback(R("Базовый шанс реликвии", "Base Chance of Spoils", "{1}", { "pickpocket.base", "pct" })) }
T[58] = { R("Выносливость за серию ударов", "Stamina per Combo", UP_TO, { "rejuv.cap", "signed" }) }

-- Weapons with a rule of their own, by item id ------------------------------------------------------------------------

local W = Rows.weapons

W[1010] = { known(with(share("Сила за удар", "Strength per Hit", "strength", "v1"), { most = "v2" })) }
W[2010] = W[1010]
W[1207] = { known(at_health(share("Сила при здоровье ≤ {2}", "Strength when Health ≤ {2}", "strength", "health.add"),
    "health.to")) }
W[1610] = { known(at_health(share("Магия при здоровье ≥ {2}", "Magick when Health ≥ {2}", "magic", "health.add"),
    "health.from")) }
W[1413] = { R("Светятся у сокровищ", "Glows near Treasure", { ru = "ближе {1} м", en = "within {1} m" },
    { "glow.range", "dec" }) }
W[1804] = { R("Опыт", "Experience", "{1}", { "v1", "signed_pct" }),
    R("Расход выносливости", "Stamina Cost", "{1}", { "v2", "times" }) }
W[1906] = { S("Если стоять на месте", "When Standing Still", { "v1", "dec" }),
    R("Восстановление здоровья", "Passive Healing", PER_SECOND, { "v1", "dec" }),
    R("Получаемый урон", "Damage Taken", "{1}", { "v2", "add" }) }
W[2103] = { R("Шанс золота за удар", "Chance of Gold per Hit", "{1} / {2} / {3}", { "gold.1.chance", "pct" },
        { "gold.2.chance", "pct" }, { "gold.3.chance", "pct" }),
    R("Золото", "Gold", "{1} / {2} / {3}", { "gold.1.gold", "num" }, { "gold.2.gold", "num" },
        { "gold.3.gold", "num" }) }
W[2210] = { R("Отражённое окаменение", "Reflected Petrification", "{1}", { "v1", "signed" }) }

-- Weapons against a kind of enemies -----------------------------------------------------------------------------------

-- The enemies as the weapon's description names them: some of the game's list for a weapon have no name of their own.
local function against(ru, en, ...)
    local row = R("Урон по " .. ru, "Damage to " .. en, "{1}", { "efficacy.rate", "signed_pct" })
    for _, id in ipairs({ ... }) do Rows.against[id] = row end
end

against("скелетам", "Skeletons", 1100)
against("минотаврам", "Minotaurs", 1104)
against("ограм", "Ogres", 1205)
against("циклопам", "Cyclopes", 1301)
against("драконам", "Dragons", 1303, 1908)
against("волкам", "Wolves", 1405)
-- the list is bandits and all the people of the towns; "humanoids" is the English description's word
against("людям", "Humanoids", 1408, 1904)
against("гоблинам", "Goblins", 1517, 2002)
against("грифонам", "Griffins", 1708)
against("химерам", "Chimeras", 1709)
against("гарпиям", "Harpies", 1803)
against("ящерам", "Saurians", 2006)

Rows.stun = R("Накопление обморока", "Unconscious Buildup", "{1}", { "stun", "signed" })

-- Armour --------------------------------------------------------------------------------------------------------------

Rows.aura = R("Получаемый урон в забытых обрядах", "Damage Taken in the Lost Rites", "-{1}", { "aura.rate", "pct" })

-- Food, potions and extracts ------------------------------------------------------------------------------------------

local F = Rows.food

-- a thing made to look like another one: the game's card says so, not that it does something
F.fake = S("Подделка: действует при использовании", "Counterfeit: Works When Used")

-- What an item gives in points, and as the share of the maximum that 973 gives (its own number is one).
local function heals(key, ru, en)
    F[key] = R(ru, en, "{1}", { key, "signed" })
    F[key .. "_share"] = R(ru, en, "{1}", { key, "signed_pct" })
end
heals("health", "Здоровье", "Health")
heals("stamina", "Выносливость", "Stamina")
heals("max_health", "Восстановление макс. здоровья", "Loss Gauge Restored")
heals("max_stamina", "Восстановление макс. выносливости", "Stamina Loss Gauge Restored")
F.full = with(S("Полностью восстанавливает макс. здоровье и выносливость",
    "Fully Recovers Health, Stamina, and Loss Gauge",
    { "full.max_health", "num" }, { "full.max_stamina", "num" }), { equal = { "full.max_health", "full.max_stamina" } })

-- What rotten food takes; beside a number of stamina it says of what.
local function poison(ru, en) return with(R("Отравление", "Blighted", { ru = ru, en = en }), { poison = "poison" }) end
F.poison = poison("-{1} в секунду[, до {2}]", "-{1} per second[, up to {2}]")
F.poison_health = poison("-{1} здоровья/с[, до {2}]", "-{1} Health per second[, up to {2}]")

-- what the mushroom does: poison, or in the other cases what one of the extracts does
F.extract = R("Эффект случайного экстракта", "Random Extract Effect", "{1}", { "poison_chance", "rest" })
F.poison_chance = R("Шанс отравиться", "Chance to Be Blighted", "{1}", { "poison_chance", "pct" })

-- For a time: the number and how long.
local function for_a_time(ru, en, path, as, seconds, value)
    return R(ru, en, value or "{1}, {2}", { path, as }, { seconds, "length" })
end
local BOTH = { equal = { "boost.attack", "boost.defence" } }
F.resist = for_a_time("Накопление недугов", "Debilitation Buildup", "boost.resist", "pct", "boost.seconds",
    "-{1}, {2}")
F.attack = for_a_time("Сила и магия", "Strength and Magick", "boost.attack", "signed_pct", "boost.seconds")
F.defence = for_a_time("Вся защита", "All Defense", "boost.defence", "signed_pct", "boost.seconds")
F.both = with(for_a_time("Атака и защита", "All Attack and Defense", "boost.attack", "signed_pct",
    "boost.seconds"), BOTH)
F.both_then_tired = with(S("{1} к атаке и защите на {2}, потом {3} к восстановлению выносливости на {4}",
    "{1} Attack and Defense for {2}, then {3} Stamina Recovery for {4}", { "boost.attack", "signed_pct" },
    { "boost.seconds", "length" }, { "after.recovery", "signed_pct" }, { "after.seconds", "length" }), BOTH)
F.recovery = stamina_recovery("{1}, {2}", { "boost.recovery", "signed_pct" }, { "boost.seconds", "length" })
F.cold = for_a_time("Защита отряда от холода", "Party Chilled Resistance", "cold.resist", "signed_pct",
    "cold.seconds")
F.no_spend = R("Бесконечная выносливость", "Infinite Stamina", "{1}", { "no_spend", "length" })

-- the rest of what a meal gives is shown at the campfire
F.meal = R("Походная еда: атака и защита", "Camp Meal: Attack and Defense", "{1}", { "meal", "signed_pct" })

-- What food turns into, by the id of the food that turns: in Russian the name as it stands after "Станет", which no
-- rule makes out of the game's; in English the game's name.
Rows.stored = with(S("В хранилище не портится", "Kept Fresh in Storage"), { stored = true })
local function becomes(id, ru, en) Rows.becomes[id] = { becomes = { ru = ru, en = en }, days = "later.days" } end
becomes(1, "спелым яблоком", "Ripened Apple")
becomes(2, "гнилым яблоком", "Rotten Apple")
becomes(4, "спелым виноградом", "Ripened Grapes")
becomes(5, "гнилым виноградом", "Rotten Grapes")
becomes(7, "спелой айвой", "Ripened Quince")
becomes(8, "гнилой айвой", "Rotten Quince")
becomes(10, "спелым инжиром", "Ripened Fig")
becomes(11, "гнилым инжиром", "Rotten Fig")
becomes(13, "спелой малиной", "Ripened Raspberry")
becomes(14, "гнилой малиной", "Rotten Raspberry")
becomes(16, "спелой клюквой", "Ripened Cranberry")
becomes(17, "гнилой клюквой", "Rotten Cranberry")
becomes(19, "спелой голубикой", "Ripened Blueberry")
becomes(20, "гнилой голубикой", "Rotten Blueberry")
becomes(22, "спелой земляникой", "Ripened Strawberry")
becomes(23, "гнилой земляникой", "Rotten Strawberry")
becomes(25, "выдержанным ошейком животного", "Aged Scrag of Beast")
becomes(26, "гнилым ошейком дикого животного", "Rotten Scrag of Beast")
becomes(28, "выдержанной вырезкой зверя", "Aged Beast-Steak")
becomes(29, "гнилой вырезкой зверя", "Rotten Beast-Steak")
becomes(31, "выдержанным окунем", "Aged Shorefish")
becomes(32, "гнилым окунем", "Rotten Shorefish")
becomes(34, "выдержанным приливником", "Aged Tideswimmer")
becomes(35, "гнилым приливником", "Rotten Tideswimmer")
becomes(49, "спелым картофелем", "Ripened Harspud")
becomes(50, "гнилым картофелем", "Rotten Harspud")
becomes(52, "спелым королевским картофелем", "Ripened Princess Harspud")
becomes(53, "гнилым королевским картофелем", "Rotten Princess Harspud")
becomes(729, "выдержанным мясом зайца-беляка", "Aged Alpine Hare Meat")
becomes(730, "тухлым мясом зайца-беляка", "Rotten Alpine Hare Meat")
becomes(800, "выдержанным норганским лососем", "Aged Norgan Salmon")
becomes(801, "спелым северным клубнем", "Ripened Boreal Tuber")
becomes(966, "тухлым норганским лососем", "Rotten Norgan Salmon")
becomes(970, "гнилым северным клубнем", "Rotten Boreal Tuber")

return Rows
