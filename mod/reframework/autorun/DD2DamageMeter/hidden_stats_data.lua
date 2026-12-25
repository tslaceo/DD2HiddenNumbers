-- The meanings of the hidden numbers of augments, rings, weapons, armour, food and potions (the hidden-stats panel):
-- what each number says, in a whole sentence, and how sure its reading is. The readings come from the game's code (what
-- it does with each number), its descriptions and field names, the developers' notes and checks in the game,
-- cross-checked with two other mods (see `mark` below); the numbers are not here: they are the game's, read live
-- (game/hidden_stats.lua, game/hidden_food.lua), and only placed by these texts. The few the game keeps in its code or
-- in a table the mod does not read are words of a text, with a comment. The panel itself shows short rows
-- (hidden_stats_rows.lua), which come with an entry; the sentences are what RINGS.md is made of. Pure data, no game
-- access; hidden_stats_model.lua writes both.
--
--   HiddenStatsData.augment(name) -> Entry | nil   name "Job01_00".."Job10_06" (app.HumanAbilityID), the 52 augments
--   HiddenStatsData.ring(id) -> Entry | nil        the 90 rings (EquipCategory 6) by item id
--   HiddenStatsData.gear(id) -> Entry | nil        the 68 weapons and pieces of armour whose card in the game is
--                                      silent about a number, by item id; at most three rows each
--   HiddenStatsData.food(id) -> Entry | nil        the 115 things to eat, drink or use up that have a number, by item
--                                      id; at most four rows each. None for a cure alone: its description says it all
--   Entry = { silent = true }          no panel: the effect has no number (Внимательность, Кольцо возвращения 10213,
--                                      Бирюзовое кольцо, Кольцо уклонения, Мощь легиона 1513)
--         | { lines = { Line, ... }, rows = { Row, ... }, or_none = true | nil }
--                                      lines: one sentence per effect, in the order of the game's description; rows:
--                                      hidden_stats_rows.lua; or_none: the one line «числа в игре не нашлось» when
--                                      nothing can be written (Везение unread)
--   Line = { mark, ru, en, nums = { { src, as, by }, ... }, fallback = true | nil, follows = true | nil }
--     mark: "plain" when the game's code, a developers' note, a field name or an in-game check settles the line, or
--       when both Clear Effect Descriptions 2.04 (Filipe Ramos) and Better Better Item Description (xyzkljl1) read
--       its number as we do: the same meaning, unit and scale (each number compared with both on 2026-11-07);
--       "approx" (≈) when the meaning is clear but nothing of that confirms it; "guess" (?) when what the number means
--       is not clear. Every line is plain now.
--     ru / en: the text without its mark, "{n}" for nums[n]; a "[...]" part is left out when a number it shows is
--       0 or missing (hidden_stats_model.lua)
--     nums: empty for a line whose text says all (its number is in the game's code): it is always written
--     src: a dotted path into the game's record: an augment's v1 / v2, Везение's additional.cash / meat / cash_min /
--       cash_max; a ring's v1 / v2 / v3, fields.<Name>, efficacy.rate, drop.rate_up / count_up /
--       wins, always.per_sec / cool / cool_dodge, pickpocket.base / factor, rejuv.factor / cap, curve.top,
--       curve.steps.<n>.y / to (the n-th step's value and the x where it ends, n 1..4); a weapon's v1 / v2,
--       efficacy.rate, stun, health.add / to / from, gold.<n>.chance / gold (n 1..3), gold.limit / rest, glow.range;
--       a piece of armour's v1, aura.rate; food's: game/hidden_food.lua's FoodRaw
--     as: num | signed | dec | pct | signed_pct | mult | add | times | share | points | in_hundred | wins | rest |
--       frames | rare | length | frames_length | days, or { ru, en } (hidden_stats_model.lua says how each is shown)
--     by: the path of a second number the first is multiplied by before it is shown, or nil
--     fallback: written only when no line before it was (a curve's top when its steps cannot be read)
--     follows: written only when a line before it was (a text without numbers that belongs to that line)
-- The tables are shared: not to be changed by the caller.
local Rows = require("DD2DamageMeter/hidden_stats_rows")

local HiddenStatsData = {}

local P = "plain"
local SILENT = { silent = true }

-- A line: its mark, its ru and en texts, then one { src, as } or { src, as, by } per place {1}, {2}, ...
local function L(mark, ru, en, ...)
    local nums = {}
    for i, n in ipairs({ ... }) do nums[i] = { src = n[1], as = n[2], by = n[3] } end
    return { mark = mark, ru = ru, en = en, nums = nums }
end

-- A line that is a % of a base stat: it ends with where the game shows that one.
local function of_base(line)
    line.ru = line.ru .. " (число в скобках на экране статуса)"
    line.en = line.en .. " (the number in brackets on the status screen)"
    return line
end

-- A line that stands in for the lines before it when none of them can be written.
local function fallback(line)
    line.fallback = true
    return line
end

-- A line that belongs to the lines before it: not written when none of them can be.
local function follows(line)
    line.follows = true
    return line
end

local function E(...) return { lines = { ... } } end

-- An entry that shows the none line when none of its lines can be written.
local function or_none(entry)
    entry.or_none = true
    return entry
end

-- The places of a curve's steps: {1} {2} the first step's value and the x where it ends, {3} {4} the second's,
-- up to the four game/hidden_stats.lua gives (a curve with more steps has none).
local function step_nums()
    local nums = {}
    for n = 1, 4 do
        nums[#nums + 1] = { "curve.steps." .. n .. ".y", "signed_pct" }
        nums[#nums + 1] = { "curve.steps." .. n .. ".to", "dec" }
    end
    return table.unpack(nums)
end

-- augments -----------------------------------------------------------------------------------------------------------
-- The 52 augments, all plain: a developers' note gives the formula or the unit, or a check in game (Стойкость,
-- Изгнание, Мускулатура, the flat adds); the lines both other mods read as we do (Засада, Летальность, Равновесие,
-- Полярность) and Яркость's light in neutral words, ×2, as all three say; Везение from its own table; Возвышение,
-- Стаз, Рог изобилия, Обнаружение and Волчья суть from the game's code, whatever the other mods say.

local AUGMENTS = {
    -- Боец (Fighter)
    Job01_00 = E(L(P, "{1} к постоянному вниманию врагов", "{1} constant enemy attention", { "v1", "mult" })),
    Job01_01 = E(of_base(L(P, "[{1} и ]{2} от базовой защиты", "[{1} and ]{2} of the base defense",
        { "v1", "signed" }, { "v2", "signed_pct" }))),
    Job01_02 = E(L(P, "{1} кг к пределу веса", "{1} kg max carry weight", { "v1", "signed" })),
    Job01_03 = E(L(P, "{1} с к удержанию поднятого врага", "{1} s holding a lifted enemy", { "v1", "signed" }),
        L(P, "{1} с к удержанию прижатого врага", "{1} s holding a pinned enemy", { "v2", "signed" })),
    Job01_04 = E(L(P, "-{1} с на подъём после падения", "-{1} s recovery time when downed", { "v1", "dec" }),
        L(P, "-{1} с на ползание", "-{1} s recovery time when crawling", { "v2", "dec" })),
    -- Лучник (Archer)
    Job02_00 = E(L(P, "{1} урона по врагам не в боевой стойке", "{1} damage to enemies not in a combat stance",
        { "v1", "add" })),
    Job02_01 = E(L(P, "{1} к макс. выносливости", "{1} max stamina", { "v1", "signed" })),
    -- the light: range or area, the note's 照らす範囲 says either; all three readings say ×2
    Job02_02 = E(L(P, "{1} к расходу масла", "{1} lantern oil use", { "v1", "mult" }),
        L(P, "свет фонаря ×{1}", "lantern light ×{1}", { "v2", "dec" })),
    Job02_03 = E(L(P, "{1} урона по слабым местам", "{1} damage to weak points", { "v1", "add" })),
    Job02_04 = E(L(P, "{1} к скорости лазания по скалам", "{1} climbing speed on cliffs", { "v1", "mult" }),
        L(P, "{1} к скорости лазания по врагам", "{1} climbing speed on enemies", { "v2", "mult" })),
    -- Маг (Mage)
    Job03_00 = E(of_base(L(P, "[{1} и ]{2} от базовой магической защиты", "[{1} and ]{2} of the base magick defense",
        { "v1", "signed" }, { "v2", "signed_pct" }))),
    Job03_01 = E(L(P, "{1} к лечению предметами и магией", "{1} healing from items and magick", { "v1", "signed_pct" })),
    Job03_02 = E(L(P, "{1} к длительности недугов на вас", "{1} duration of debilitations on you", { "v1", "mult" })),
    Job03_03 = E(L(P, "{1} к длительности чар и воодушевления", "{1} duration of enchantments and boons",
        { "v1", "mult" })),
    -- added to the same multiplier as Кольцо проворства's
    Job03_04 = E(L(P, "{1} к скорости восстановления выносливости", "{1} stamina recovery speed", { "v1", "add" })),
    -- Вор (Thief)
    Job04_00 = E(L(P, "{1} к постоянному вниманию врагов", "{1} constant enemy attention", { "v1", "mult" })),
    Job04_01 = E(L(P, "{1} здоровья за убийство", "{1} health per kill", { "v1", "signed_pct" })),
    Job04_02 = E(L(P, "{1} к расходу выносливости в захвате врага", "{1} stamina cost while grabbed by an enemy",
        { "v1", "mult" })),
    Job04_03 = E(L(P, "{1} к расходу выносливости, если висеть на враге или прижимать его",
        "{1} stamina cost while clinging to or pinning an enemy", { "v1", "mult" })),
    Job04_04 = E(L(P, "{1} к силе", "{1} strength", { "v1", "signed" })),
    -- Воин (Warrior)
    Job05_00 = E(L(P, "{1} к макс. здоровью", "{1} max health", { "v1", "signed" })),
    Job05_01 = E(L(P, "{1} к силе толчка и тяги в захвате", "{1} push and pull power while grappling",
        { "v1", "mult" })),
    Job05_02 = E(L(P, "{1} к пробиванию блока врага", "{1} guard-breaking power", { "v1", "signed_pct" })),
    Job05_03 = E(L(P, "{1} к силе сбивания с ног", "{1} knockdown power", { "v1", "signed_pct" })),
    Job05_04 = E(L(P, "{1} к потере макс. здоровья от урона (серая часть шкалы)",
        "{1} loss gauge buildup (the max health lost to damage, the grey part of the gauge)", { "v1", "mult" })),
    -- Чародей (Sorcerer)
    Job06_00 = E(L(P, "{1} к накоплению недугов у врагов от ваших атак",
        "{1} debilitation buildup on enemies from your attacks", { "v1", "signed_pct" })),
    -- by who carries the item; v2 is for the game's separate list of Medusa's heads
    Job06_01 = E(L(P, "ноша портится со скоростью {1} от обычной", "carried items spoil at {1} of the normal speed",
        { "v1", "pct" }),
        L(P, "голова медузы — {1} от обычной", "a Medusa head spoils at {1}", { "v2", "pct" })),
    Job06_02 = E(L(P, "{1} к устойчивости к сбиванию", "{1} knockdown resistance", { "v1", "signed_pct" })),
    Job06_03 = E(L(P, "{1} урона стихией, к которой враг уязвим", "{1} damage with the element the enemy is weak to",
        { "v1", "signed_pct" })),
    Job06_04 = E(L(P, "{1} к магии", "{1} magick", { "v1", "signed" })),
    -- Мистический копейщик (Mystic Spearhand)
    Job07_00 = E(L(P, "{1} к скорости при переноске и подъёме", "{1} speed while carrying or lifting",
        { "v1", "mult" })),
    Job07_01 = E(L(P, "{1} золота из мешочков", "{1} gold from pouches", { "v1", "mult" })),
    Job07_02 = E(
        of_base(L(P, "[{1} и ]{2} от базовой силы днём", "[{1} and ]{2} of the base strength by day",
            { "v1", "signed" }, { "v2", "signed_pct" })),
        of_base(L(P, "[{1} и ]{2} от базовой магии ночью", "[{1} and ]{2} of the base magick at night",
            { "v1", "signed" }, { "v2", "signed_pct" }))),
    Job07_03 = E(L(P, "{1} кристаллов Разлома", "{1} Rift Crystals", { "v1", "mult" })),
    Job07_04 = E(L(P, "{1} к расходу выносливости на рывок", "{1} stamina cost when dashing", { "v1", "mult" })),
    -- Маг-лучник (Magick Archer)
    Job08_00 = E(L(P, "{1} к физической и магической защите пешек", "{1} defense and magick defense for pawns",
        { "v1", "signed" })),
    Job08_01 = E(L(P, "{1} выносливости за убийство", "{1} stamina per kill", { "v1", "signed_pct" })),
    -- the whole part of v1 (1.2) moves from the weight of "nothing" to that of the loot, and the weights of a small
    -- enemy's loot add up to 100: one percentage point, not the +20 % both other mods show
    Job08_02 = E(L(P, "{1} к шансу добычи с мелких врагов", "{1} of loot chance from smaller enemies",
        { "v1", "points" })),
    Job08_03 = E(L(P, "{1} к силе и магии пешек", "{1} strength and magick for pawns", { "v1", "signed" })),
    Job08_04 = E(L(P, "-{1} с на воскрешение павшей пешки", "-{1} s to revive a fallen pawn", { "v1", "dec" })),
    -- Иллюзионист (Trickster)
    -- its v1 (1.5) is not used: the code asks only whether the augment is on. The distances are those of the hint's
    -- own data, the same for every find (read in the running game)
    Job09_00 = E(L(P, "сигнал о ближайшем редком предмете с 60 м, чаще с 30, 15 и 4 м",
        "signals the nearest rare item from 60 m, faster from 30, 15 and 4 m")),
    Job09_01 = E(L(P, "{1} шанс получить +1 изделие при сочетании", "{1} chance of +1 item when combining",
        { "v1", "pct" })),
    Job09_02 = E(L(P, "{1} к шансу нападения в лагере и на повозке", "{1} chance of an ambush at camp or on an oxcart",
        { "v1", "mult" })),
    Job09_03 = E(L(P, "{1} к зрению врагов, пока вы не в боевой стойке",
        "{1} enemy sight while you are not in a combat stance", { "v1", "mult" })),
    Job09_04 = E(L(P, "{1} к росту симпатии", "{1} affinity gain", { "v1", "mult" })),
    -- Ратник (Warfarer)
    Job10_00 = E(L(P, "{1} к расходу выносливости на навыки оружия", "{1} stamina cost of weapon skills",
        { "v1", "mult" })),
    Job10_01 = E(L(P, "ступень веса при движении: -{1}", "Weight Carried status when moving: -{1}", { "v1", "num" })),
    Job10_02 = SILENT,
    -- Везение: no row in the ability table; its numbers are AbilityParam.AdditionalItemParam's, read live on
    -- 2026-11-07 (CashProbability 50, MeatProbability 20, LotteryCashInfos' sums 100 to 10 000), in the order of the
    -- game's description. Plain: the field names say what each is, and both other mods read the chances as % (CED
    -- 50 % and 20 %, BBID the same fields). Unread: the none line, as before, never half of it.
    Job10_03 = or_none(E(
        L(P, "{1} шанс получить дополнительное золото из сундуков и тому подобного: от {2} до {3}",
            "{1} chance of extra gold from chests and the like: {2} to {3}",
            { "additional.cash", "pct" }, { "additional.cash_min", "num" }, { "additional.cash_max", "num" }),
        L(P, "{1} шанс получить мясо с определённых чудовищ и животных",
            "{1} chance of meat from certain monsters and animals", { "additional.meat", "pct" }))),
    -- the jump is the one out of a dash
    Job10_04 = E(L(P, "рядом с гончей: {1} выносливости на рывок, а вне боя и на прыжок с рывка",
        "with a hound nearby: {1} stamina cost of dashing, and of jumps out of a dash when not in battle",
        { "v1", "mult" })),
    -- Щедрость: pawns get v2 of the effect, a share of it, not a bonus on it
    Job10_05 = E(L(P, "пешки в {1} м получают {2} эффекта лечащего предмета",
        "pawns within {1} m get {2} of a restorative's effect", { "v1", "dec" }, { "v2", "share" })),
    Job10_06 = E(L(P, "{1} к расходу выносливости на навыки Dark Arisen (третья форма навыка оружия, от вещи)",
        "{1} stamina cost of Dark Arisen skills, the third form that some appraised gear gives a weapon skill",
        { "v1", "mult" })),
}

-- rings: Special 0 ------------------------------------------------------------------------------------------------
-- The ring's armour fields, named by the game: plain (checked: Кольцо очищения's poison resist +5 % -> +105 %).

local FIELDS = {
    PhysicalDefence = { "{1} к физической защите", "{1} defense", "signed" },
    MagicDefence = { "{1} к магической защите", "{1} magick defense", "signed" },
    SlashDefenceRate = { "-{1} получаемого режущего урона", "-{1} slash damage taken", "pct" },
    StrikeDefenceRate = { "-{1} получаемого дробящего урона", "-{1} strike damage taken", "pct" },
    FireDefence = { "-{1} урона от огня", "-{1} fire damage taken", "pct" },
    IceDefence = { "-{1} урона от льда", "-{1} ice damage taken", "pct" },
    ThunderDefence = { "-{1} урона от молнии", "-{1} lightning damage taken", "pct" },
    PoisonResist = { "{1} устойчивости к отравлению", "{1} blighted resistance", "signed_pct" },
    SleepResist = { "{1} устойчивости ко сну", "{1} sleep resistance", "signed_pct" },
    WaterResist = { "{1} устойчивости к намоканию", "{1} drenched resistance", "signed_pct" },
    OilResist = { "{1} устойчивости к осмолению", "{1} tarred resistance", "signed_pct" },
    SilentResist = { "{1} устойчивости к немоте", "{1} silence resistance", "signed_pct" },
    StoneResist = { "{1} устойчивости к окаменению", "{1} petrification resistance", "signed_pct" },
    FireResist = { "{1} устойчивости к воспламенению", "{1} caught fire resistance", "signed_pct" },
    IceResist = { "{1} устойчивости к ледяным оковам", "{1} ice-bound resistance", "signed_pct" },
    FaintResist = { "{1} устойчивости к обмороку", "{1} unconsciousness resistance", "signed_pct" },
    ColdResist = { "{1} защиты от холода (потери выносливости)",
        "{1} chilled resistance (stamina loss)", "signed_pct" },
}

-- One plain line per named field, and the fields' rows one after the other.
local function fields(...)
    local lines, rows = {}, {}
    for i, name in ipairs({ ... }) do
        local f = FIELDS[name]
        lines[i] = L(P, f[1], f[2], { "fields." .. name, f[3] })
        table.move(Rows.fields[name], 1, #Rows.fields[name], #rows + 1, rows)
    end
    return { lines = lines, rows = rows }
end

-- Экзорцизм, Драконья погибель (Special 0, no fields) and Погибель демонов (53): ArmorSpecialEfficacyParam's
-- AttackRate against its kinds; the code adds it to the hit's damage, not to the attack. The kinds are named here, by
-- their families: the game has no name of its own for most of the kinds in its list, only for their variants.
local function bane(id)
    local rows = Rows.bane[id]
    local names = rows[2].text
    return { rows = rows, lines = { L(P, "{1} урона по врагам: " .. names.ru, "{1} damage to: " .. names.en,
        { "efficacy.rate", "signed_pct" }) } }
end

-- rings: by Special type -------------------------------------------------------------------------------------------
-- The rings by their Special type, all plain: types 1-6 (Кольцо признания gave +200 max HP in game); the lines both
-- other mods read as we do (7, 8, 9, 11's health, 12, 13, 15, 17, 22, 23, 25, 27, 30, 36, 46, 48); the reading both
-- share, taken over ours, for 18, 35, 41, 44, 45, 50, 51; checked in the game on 2026-11-07: 21, 35's drain, 41; read
-- from the game's code, whatever the other mods say: 10, 11, 14, 16, 20, 24, 26, 29, 31, 32, 33, 34, 37, 38, 40, 42,
-- 43, 47, 49, 53 to 59. The numbers of 40, 49, 53, 57, 58 and of the curves (15, 23) are in the game's other tables
-- (read by game/hidden_stats.lua).

local TYPES = {
    [1] = E(L(P, "{1} к макс. здоровью", "{1} max health", { "v1", "signed" })),
    [2] = E(L(P, "{1} к макс. выносливости", "{1} max stamina", { "v1", "signed" })),
    [3] = E(L(P, "{1} кг к пределу веса", "{1} kg max carry weight", { "v1", "signed" })),
    [4] = E(L(P, "{1} к макс. здоровью", "{1} max health", { "v1", "signed" }),
        L(P, "{1} к макс. выносливости", "{1} max stamina", { "v2", "signed" }),
        L(P, "{1} кг к пределу веса", "{1} kg max carry weight", { "v3", "signed" })),
    [5] = E(L(P, "{1} к силе", "{1} strength", { "v1", "signed" })),
    [6] = E(L(P, "{1} к магии", "{1} magick", { "v1", "signed" })),
    [7] = E(L(P, "{1} опыта за врагов", "{1} experience from enemies", { "v1", "signed_pct" })),
    [8] = E(L(P, "{1} дисциплины за врагов", "{1} discipline from enemies", { "v1", "signed_pct" })),
    [9] = E(L(P, "{1} здоровья за убийство врага", "{1} health per kill", { "v1", "signed" })),
    -- a % of the speed: +15 % speed is 13 % less time
    [10] = E(L(P, "{1} к скорости чтения заклинаний", "{1} spell casting speed", { "v1", "signed_pct" })),
    [11] = E(L(P, "{1} к скорости чтения заклинаний", "{1} spell casting speed", { "v1", "signed_pct" }),
        L(P, "-{1} макс. здоровья", "-{1} max health", { "v2", "pct" })),
    [12] = E(L(P, "{1} к устойчивости к сбиванию и оглушению", "{1} knockdown and stagger resistance",
        { "v1", "signed" })),
    [13] = E(L(P, "-{1} выносливости на блок щитом", "-{1} stamina cost of shield blocks", { "v1", "pct" })),
    -- multiplies the whole attack: the stat, the weapon and what is added to them
    [14] = E(L(P, "{1} ко всей атаке, физической и магической, на {2} с после парирования",
        "{1} to all your attack, physical and magick, for {2} s after a deflect", { "v1", "signed_pct" },
        { "v2", "dec" })),
    -- Кольцо атлетичности: a % of the base strength as both other mods read it, by the steps of its curve over
    -- the carried weight, the number the party screen shows (read live on 2026-11-07: up to 10 → 20, up to 20 → 10,
    -- then 0, as CED and BBID give them); not what it comes to, since each step holds only at its own load. Its curve's
    -- top when the steps cannot be read.
    [15] = E(L(P, "{1} от базовой силы при поклаже до {2} кг[, {3} — до {4} кг][, {5} — до {6} кг]"
            .. "[, {7} — до {8} кг]",
            "{1} of the base strength with a load of up to {2} kg[, {3} up to {4} kg][, {5} up to {6} kg]"
            .. "[, {7} up to {8} kg]",
            step_nums()),
        fallback(L(P, "до {1} от базовой силы при лёгкой поклаже", "up to {1} of the base strength with a light load",
            { "curve.top", "signed_pct" }))),
    -- Кольцо благодати: of the max health without its grey part, both the threshold and the heal
    [16] = E(L(P, "при здоровье не выше {1}: восстанавливает {2} макс. здоровья в секунду",
        "at {1} health or less: heals {2} of max health per second", { "v1", "pct" }, { "v2", "pct" })),
    -- Кольцо вознаграждения: v1 the health threshold, v2 a % of the base strength, as both other mods read it (BBID
    -- cites the game's getJewelryPhysicalAttackStatusFactor, like 18's); the
    -- condition first
    [17] = E(of_base(L(P, "при здоровье не выше {1}: {2} от базовой силы", "at {1} health or less: {2} of the base "
        .. "strength", { "v1", "pct" }, { "v2", "signed_pct" }))),
    -- Кольцо превосходства: v1 is the bonus at full health, v2 is not used (both other mods; BBID cites the game's
    -- getJewelryPhysicalAttackStatusFactor); the condition first
    [18] = E(of_base(L(P, "при полном здоровье: {1} от базовой силы", "at full health: {1} of the base strength",
        { "v1", "signed_pct" }))),
    -- Кольцо немилости: v1 is the period; the threat (8, less with the distance) and the 20 m are the row of the
    -- game's threat table that the code names here (read in the running game)
    [20] = E(L(P, "в бою до +8 внимания от врагов в радиусе 20 м каждые {1} с",
        "in battle, up to +8 attention from enemies within 20 m every {1} s", { "v1", "dec" })),
    -- Кольцо проворства: checked in the game on 2026-11-07: with the ring the stamina refilled ≈ 12 % faster in
    -- both phases (after exhaustion 45.7 → 51.0 a second, then 88.6 → 100.0), so v1 adds to a multiplier; CED's
    -- "10 per second" is wrong
    [21] = E(L(P, "{1} к скорости восстановления выносливости", "{1} stamina recovery speed", { "v1", "signed_pct" })),
    [22] = E(L(P, "{1} к силе сбивания", "{1} knockdown power", { "v1", "signed" })),
    -- Кольцо близости: by the steps of its curve over the distance to the target (read live on 2026-11-07: up to 5 →
    -- 30, up to 10 → 20, up to 15 → 10, then 0); what it raises in the game's words («силу выстрела из лука», "bow
    -- attack" in the Japanese text too); in metres, which the game's units of length are (measured in the game by a
    -- character's height). Its curve's top when the steps cannot be read.
    [23] = E(L(P, "{1} к силе выстрела из лука на расстоянии до {2} м от цели[, {3} — до {4} м][, {5} — до {6} м]"
            .. "[, {7} — до {8} м]",
            "{1} bow attack strength within {2} m of the target[, {3} within {4} m][, {5} within {6} m]"
            .. "[, {7} within {8} m]",
            step_nums()),
        fallback(L(P, "до {1} к силе выстрела из лука вблизи цели", "up to {1} bow attack strength close to the target",
            { "curve.top", "signed_pct" }))),
    -- Кольцо отваги: any hit, near or far; the front is the half circle before the wearer
    [24] = E(L(P, "-{1} получаемого урона спереди", "-{1} damage taken from the front", { "v1", "pct" }),
        L(P, "{1} получаемого урона сзади", "{1} damage taken from behind", { "v2", "signed_pct" })),
    [25] = E(L(P, "{1} урона при атаке в спину", "{1} damage dealt when attacking from behind",
        { "v1", "signed_pct" })),
    -- multiplies the pawn's whole defense, physical and magick, with its armor
    [26] = E(L(P, "{1} ко всей защите пешки на {2} с после того, как вы её воскресили",
        "{1} to all of a pawn's defense for {2} s after you revive it", { "v1", "signed_pct" }, { "v2", "dec" })),
    [27] = E(L(P, "{1} к лечению от предметов", "{1} healing from items", { "v1", "signed_pct" })),
    [28] = SILENT,
    -- Кольцо насмешки: the 1 is in the code, for blows and projectiles
    [29] = E(L(P, "любой ваш удар наносит ровно 1 урона", "every hit you land deals exactly 1 damage")),
    [30] = E(L(P, "{1} к росту симпатии, пока кольцо надето", "{1} affinity gain while worn", { "v1", "signed_pct" })),
    -- Кольцо метательности: v3 is for a body thrown at others
    [31] = E(L(P, "{1} урона брошенными предметами", "{1} damage with thrown objects", { "v1", "signed_pct" }),
        L(P, "{1} урона брошенной взрывчаткой", "{1} damage with thrown explosives", { "v2", "signed_pct" }),
        L(P, "{1} урона брошенными существами", "{1} damage with thrown creatures", { "v3", "signed_pct" })),
    -- Кольцо невидимости: hides nobody; the threshold is of the full max health, with its grey part
    [32] = E(L(P, "при здоровье не выше {1}: удар врага не наносит урона, потом {2} с неуязвимости",
        "at {1} health or less: an enemy's hit deals no damage, then enemies can't hurt you for {2} s",
        { "v1", "pct" }, { "v2", "dec" }),
        L(P, "перезарядка {1} с после этого", "cooldown {1} s after that", { "v3", "dec" })),
    -- Кольцо воздаяния (Retaliation): v2 in frames, v3 the speed left to the attacker
    [33] = E(L(P, "{1} шанс при дробящем ударе по вам: враг замедлен на {2}, {3} с",
        "{1} chance when you are hit with a strike attack: the attacker is {2} slower for {3} s", { "v1", "pct" },
        { "v3", "rest" }, { "v2", "frames" })),
    -- of the maximums without what other rings and augments add
    [34] = E(L(P, "-{1} базовой макс. выносливости", "-{1} base max stamina", { "v1", "pct" }),
        L(P, "{1} базового макс. здоровья", "{1} base max health", { "v2", "signed_pct" })),
    -- Кольцо отмены: v1 is the health lost each second in battle; the heal from enemy hits has no number. The
    -- drain is checked in the game on 2026-11-07: from the battle's start the wearer lost 120 health a second
    -- (the hired pawn Alex, 11 s steady); the heal from enemy hits was not settled by it and stays as both other mods
    -- read it
    [35] = E(L(P, "в бою -{1} здоровья в секунду, а удары врагов исцеляют",
        "-{1} health per second in battle; enemy hits heal you", { "v1", "dec" })),
    -- Кольцо лунатика: per second, as both other mods read it
    [36] = E(L(P, "днём -{1} здоровья в секунду, ночью +{2} в секунду",
        "-{1} health per second by day, +{2} per second at night", { "v1", "dec" }, { "v2", "dec" })),
    [37] = E(L(P, "{1} шанс на кроликов при сборе вне боя под открытым небом",
        "{1} chance of rabbits when you gather outdoors, out of battle", { "v1", "pct" })),
    -- Кольцо хозяина and Кольцо наёмника (59): one effect of the two together, its numbers in the code: no time for the
    -- main pawn, half of it for a hired one
    [38] = E(L(P, "с кольцом наёмника на пешке: основная пешка воскресает сразу, наёмная — вдвое быстрее",
        "with the Ring of Myrmidon on the pawn: your main pawn is revived at once, a support pawn twice as fast")),
    [39] = SILENT,
    -- Кольцо храбрости: what stops the drain is a hit that lands on an enemy; the shorter stop holds while the
    -- Thief's Formless Feint is in effect. What it gives for the drain has no number
    [40] = E(L(P, "в бою -{1} здоровья в секунду, пока нет попаданий по врагам",
        "-{1} health per second in battle while you land no hits", { "always.per_sec", "num" }),
        L(P, "попадание останавливает потерю на {1} с[, во время Ложного манёвра — на {2} с]",
            "a hit stops the drain for {1} s[, {2} s during Formless Feint]",
            { "always.cool", "dec" }, { "always.cool_dodge", "dec" }),
        follows(L(P, "в бою навыки оружия и блоки не тратят выносливость",
            "in battle weapon skills and blocks cost no stamina"))),
    -- Кольцо бессилия: v1 % of the stamina the skill cost comes back (both other mods). Checked in the game on
    -- 2026-11-07: each weapon skill cost 104.5 stamina and about a second later 20.9 (20 %) came back, every time
    [41] = E(L(P, "возвращает {1} выносливости, потраченной на навык, если его первый удар попал",
        "{1} of the stamina spent on a weapon skill comes back when its first hit lands", { "v1", "pct" })),
    -- Кольцо безмятежности: only from the moment the stamina runs out until a part of it is back
    [42] = E(L(P, "без пешек: {1} к скорости восстановления выносливости после полного истощения",
        "without pawns: {1} stamina recovery speed after you run out of it", { "v1", "signed_pct" })),
    [43] = E(L(P, "без пешек: {1} к скорости чтения заклинаний", "without pawns: {1} spell casting speed",
        { "v1", "signed_pct" })),
    -- 44, 45, 50: a % of the base stat, as both other mods read them; 51's knockdown power has no base the mod reads.
    -- The condition first, so that the brackets follow the stat (as for 17 and 18)
    [44] = E(of_base(L(P, "без пешек: {1} от базовой силы", "without pawns: {1} of the base strength",
        { "v1", "signed_pct" }))),
    [45] = E(of_base(L(P, "без пешек: {1} от базовой магии", "without pawns: {1} of the base magick",
        { "v1", "signed_pct" }))),
    [46] = E(L(P, "-{1} выносливости на рывок без пешек", "-{1} stamina cost of dashing without pawns",
        { "v1", "pct" })),
    -- multiplies the whole defense, armor included: no base to count it from
    [47] = E(L(P, "без пешек: {1} ко всей защите, физической и магической",
        "without pawns: {1} to all your defense, physical and magick", { "v1", "signed_pct" })),
    [48] = E(L(P, "{1} золота с врагов", "{1} gold from enemies", { "v1", "signed_pct" }),
        L(P, "-{1} опыта", "-{1} experience", { "v2", "pct" })),
    -- the rate raises the lottery weight of the rarest loot, the count adds rolls to an enemy that has any; what a
    -- wicked ring turns into is said by `wicked` below
    [49] = E(L(P, "редкие материалы падают чаще: шанс 5% станет {1}",
            "rare materials drop more often: a 5% chance becomes {1}", { "drop.rate_up", "rare" }),
        L(P, "ещё попыток добычи с врага, оставившего хоть что-то: {1}",
            "extra loot rolls per enemy that leaves any: {1}", { "drop.count_up", "num" })),
    [50] = E(of_base(L(P, "голыми руками: {1} от базовой силы", "bare-handed: {1} of the base strength",
        { "v1", "signed_pct" }))),
    [51] = E(L(P, "голыми руками: {1} к силе сбивания", "bare-handed: {1} knockdown power", { "v1", "signed_pct" })),
    [52] = SILENT,
    [53] = bane(10227),
    -- Кольцо воздушного планирования: a share of the speed, whole with a strong wind right behind
    [54] = E(L(P, "прыжок по ветру: до {1} скорости", "jumping with the wind: up to {1} speed", { "v1", "signed_pct" }),
        L(P, "бросок по ветру: до {1} скорости и силы", "throwing with the wind: up to {1} speed and power",
            { "v2", "signed_pct" })),
    -- Кольцо возвращения (Contingency): the 1 health is in the code; a fall or the weather still kills
    [55] = E(L(P, "смертельный удар врага: остаётся 1 здоровья, {1} с по вам не попадают, кольцо ломается",
        "an enemy's fatal blow: 1 health is left, nothing hits you for {1} s, the ring breaks", { "v1", "dec" })),
    -- Кольцо лёгкости: the step is in the code
    [56] = E(L(P, "ступень веса -1, даже при перегрузе", "Weight Carried status -1, even when overburdened")),
    -- the base chance times the vocation's factor; the base alone when no vocation is known (a Warfarer's whose weapon
    -- in hand cannot be read)
    [57] = E(L(P, "{1} шанс забрать реликвию каждой обычной атакой, один раз с врага",
        "{1} chance per standard attack hit to take spoils, once per enemy",
        { "pickpocket.base", "pct", "pickpocket.factor" }),
        fallback(L(P, "базовый шанс {1} забрать реликвию обычной атакой, у призваний он разный",
            "base chance {1} per standard attack hit to take spoils, different by vocation",
            { "pickpocket.base", "pct" }))),
    -- the power is the attack's own (the number its damage is made from); the cap counts over one run of melee
    -- attacks, and for each arrow or spell alone
    [58] = E(L(P,
        "выносливость за попадание обычной атакой: сила приёма × {1}, не больше {2} за серию ударов, стрелу или "
            .. "заклинание",
        "stamina per standard attack hit: the move's power × {1}, at most {2} per melee combo, arrow or spell",
        { "rejuv.factor", "dec" }, { "rejuv.cap", "dec" })),
    [59] = E(L(P, "с кольцом хозяина на вас: основная пешка воскресает сразу, наёмная — вдвое быстрее",
        "with the Ring of Master on you: your main pawn is revived at once, a support pawn twice as fast")),
}
for special, entry in pairs(TYPES) do
    if not entry.silent then entry.rows = Rows.types[special] end
end

-- A wicked ring with one after it: type 49's lines, then the ring it turns into and after how many wins, counted while
-- it is worn.
local function wicked(ru, en)
    local loot, rolls = table.unpack(TYPES[49].lines)
    return { rows = TYPES[49].rows, lines = { loot, rolls,
        L(P, "чтобы превратилось в кольцо " .. ru .. ": {1} над Сатанакией с этим кольцом",
            "becomes the " .. en .. " after {1} over Satanachia with it on", { "drop.wins", "wins" }) } }
end

-- rings: by id -----------------------------------------------------------------------------------------------------

local RINGS = {
    -- Special 0
    [3509] = fields("PhysicalDefence"),                  -- Кольцо стойкости
    [3511] = fields("MagicDefence"),                     -- Кольцо сохранения
    [3512] = fields("SlashDefenceRate"),                 -- Кольцо отражения
    [3513] = fields("StrikeDefenceRate"),                -- Кольцо безразличия
    [3514] = fields("FireDefence"),                      -- Кольцо хлада
    [3515] = fields("IceDefence"),                       -- Кольцо тепла
    [3518] = fields("PoisonResist"),                     -- Кольцо очищения
    [3519] = fields("SleepResist"),                      -- Кольцо настороженности
    [3520] = fields("SleepResist"),                      -- Кольцо бессонницы
    [3521] = fields("WaterResist"),                      -- Кольцо иссушения
    [3522] = fields("OilResist"),                        -- Кольцо чистоты
    [3524] = fields("SilentResist"),                     -- Кольцо болтливости
    [3525] = fields("StoneResist"),                      -- Кольцо податливости
    [3526] = fields("StoneResist"),                      -- Кольцо подвижности
    [3527] = fields("FireResist"),                       -- Кольцо закалки
    [3528] = fields("IceResist"),                        -- Кольцо оттепели
    [8600] = fields("PhysicalDefence", "MagicDefence"),  -- Кольцо спокойствия
    [10200] = fields("ThunderDefence"),                  -- Кольцо громостойкости
    [10201] = bane(10201),                               -- Кольцо экзорцизма
    [10202] = bane(10202),                               -- Кольцо драконьей погибели
    -- Кольцо освобождения: its nine resists are equal (40 each), one line by the first
    [10205] = E(L(P, "{1} устойчивости ко всем 9 недугам", "{1} resistance to all 9 debilitations",
        { "fields.PoisonResist", "signed_pct" })),
    [10206] = fields("IceResist", "ColdResist"),         -- Морозное кольцо
    [10233] = fields("FaintResist"),                     -- Кольцо ясности сознания
    -- by type
    [3501] = TYPES[1], [3502] = TYPES[1],                -- ликования, признания
    [3503] = TYPES[2], [3504] = TYPES[2],                -- упорства, побуждения
    [3505] = TYPES[3], [3506] = TYPES[3],                -- накопления, изобилия
    [3507] = TYPES[4],                                   -- победы
    [3508] = TYPES[5],                                   -- агрессии
    [3510] = TYPES[6],                                   -- восприятия
    [3530] = TYPES[7],                                   -- устремлённости
    [3531] = TYPES[8],                                   -- стараний
    [3532] = TYPES[9],                                   -- восстановления
    [3533] = TYPES[10],                                  -- оратора
    [3534] = TYPES[11],                                  -- декламации
    [3535] = TYPES[12],                                  -- решимости
    [3536] = TYPES[13],                                  -- мужества
    [3537] = TYPES[14],                                  -- воздаяния (Requital)
    [3538] = TYPES[15],                                  -- атлетичности
    [3539] = TYPES[16],                                  -- благодати
    [3540] = TYPES[17],                                  -- вознаграждения
    [3541] = TYPES[18],                                  -- превосходства
    [3543] = TYPES[20],                                  -- немилости
    [3544] = TYPES[21],                                  -- проворства
    [3545] = TYPES[22],                                  -- бешенства
    [3548] = TYPES[23],                                  -- близости
    [3549] = TYPES[24],                                  -- отваги
    [3550] = TYPES[25],                                  -- надувательства
    [3551] = TYPES[26],                                  -- уверенности
    [3552] = TYPES[27],                                  -- преувеличения
    [3553] = TYPES[28],                                  -- Бирюзовое кольцо
    [3554] = TYPES[29],                                  -- насмешки
    [3555] = TYPES[30],                                  -- Вечные узы
    [10203] = TYPES[31],                                 -- метательности
    [10204] = TYPES[32],                                 -- невидимости
    [10207] = TYPES[33],                                 -- воздаяния (Retaliation)
    [10208] = TYPES[34],                                 -- преобразования
    [10209] = TYPES[35],                                 -- отмены
    [10210] = TYPES[36],                                 -- лунатика
    [10211] = TYPES[37],                                 -- любопытства
    [10212] = TYPES[38],                                 -- хозяина
    [10213] = TYPES[39],                                 -- возвращения (Rearrival)
    [10214] = TYPES[40],                                 -- храбрости
    [10215] = TYPES[41],                                 -- бессилия
    [10216] = TYPES[42],                                 -- безмятежности
    [10217] = TYPES[43],                                 -- монолога
    [10218] = TYPES[44],                                 -- нападения
    [10219] = TYPES[45],                                 -- колдовства
    [10220] = TYPES[46],                                 -- бега
    [10221] = TYPES[47],                                 -- сохранности
    [10222] = TYPES[48],                                 -- алчности
    [10223] = TYPES[49],                                 -- бескорыстия
    [10234] = wicked("нечестивой выгоды", "Ring of Wicked Fare"),         -- нечестивой жажды
    [10235] = wicked("нечестивой ненасытности", "Ring of Wicked Feed"),   -- нечестивой выгоды
    [10236] = wicked("нечестивого пира", "Ring of Wicked Feast"),         -- нечестивой ненасытности
    [10237] = wicked("нечестивой жадности", "Ring of Wicked Glut"),       -- нечестивого пира
    [10238] = wicked("нечестивой крови", "Ring of Wicked Gore"),          -- нечестивой жадности
    [10239] = TYPES[49],                                 -- нечестивой крови, the last
    [10224] = TYPES[50],                                 -- раздора
    [10225] = TYPES[51],                                 -- опрокидывания
    [10226] = TYPES[52],                                 -- уклонения
    [10227] = TYPES[53],                                 -- погибели демонов
    [10228] = TYPES[54],                                 -- воздушного планирования
    [10229] = TYPES[55],                                 -- возвращения (Contingency)
    [10230] = TYPES[56],                                 -- лёгкости
    [10231] = TYPES[57],                                 -- ограбления
    [10232] = TYPES[58],                                 -- омоложения
    [10240] = TYPES[59],                                 -- наёмника
}

RINGS[10205].rows = Rows.all_debilitations

-- weapons and armour: by id ----------------------------------------------------------------------------------------
-- What the card does not say itself: it counts types 5, 6, 12 and 22 of an armour's own bonus in its numbers, and shows
-- the poison, sleep and silence of a hit but not its stun. All plain: what each number does is read from the game's
-- code, the numbers from its tables in the running game.

local GEAR = {}

-- An entry with the lines and rows of its parts, one after the other; each part { lines, rows }.
local function joined(...)
    local entry = { lines = {}, rows = {} }
    for _, part in ipairs({ ... }) do
        table.move(part.lines, 1, #part.lines, #entry.lines + 1, entry.lines)
        table.move(part.rows, 1, #part.rows, #entry.rows + 1, entry.rows)
    end
    return entry
end

local function gear(id, ...) GEAR[id] = joined(...) end

-- A weapon with a rule of its own.
local function weapon(id, ...) gear(id, { lines = { ... }, rows = Rows.weapons[id] }) end

-- Драконья догма, Змееклык
local COMBO = { of_base(L(P, "каждый удар по живому врагу: {1} от базовой силы",
        "each hit on a living enemy: {1} of the base strength", { "v1", "signed_pct" })),
    L(P, "не больше {1} за серию; любой полученный урон её обрывает",
        "at most {1} in one run of hits; any damage you take ends the run", { "v2", "signed_pct" }) }
weapon(1010, table.unpack(COMBO))
weapon(2010, table.unpack(COMBO))
-- Укус дракона, Пленённая ярость: a curve over the share of the health that is left; what it gives beyond the threshold
-- (at most 10 and 5 %) is not said
weapon(1207, of_base(L(P, "при здоровье не выше {1}: {2} от базовой силы",
    "at {1} health or less: {2} of the base strength", { "health.to", "pct" }, { "health.add", "signed_pct" })))
weapon(1610, of_base(L(P, "при здоровье от {1}: {2} от базовой магии",
    "at {1} health or more: {2} of the base magick", { "health.from", "pct" }, { "health.add", "signed_pct" })))
-- Шипы кладоискателя
weapon(1413, L(P, "светятся в {1} м от сокровища, чем ближе, тем чаще",
    "glow within {1} m of treasure, faster the closer it is", { "glow.range", "dec" }))
-- Мощь легиона: a pawn with it gets up by itself, which its description says
GEAR[1513] = SILENT
-- Магический лук Горгоны: the blow the defeat is counted by has to be the wielder's; the stamina of everything but the
-- actions named
weapon(1804, L(P, "{1} опыта за врагов, которых победил сам владелец",
        "{1} experience from enemies the wielder defeats", { "v1", "signed_pct" }),
    L(P, "расход выносливости {1}, кроме бега, лазания, ноши и натянутого лука",
        "stamina cost {1}, except for running, climbing, carrying and a drawn bow", { "v2", "times" }))
-- Голубь войны
weapon(1906, L(P, "{1} здоровья в секунду, если стоять на месте", "{1} health per second while you stand still",
        { "v1", "signed" }),
    L(P, "{1} получаемого урона", "{1} damage taken", { "v2", "add" }))
-- Причудливый сон
weapon(2103, L(P, "удар даёт {2} золота с шансом {1}, {4} с шансом {3}, {6} с шансом {5}",
        "a hit gives {2} gold with a {1} chance, {4} with {3}, {6} with {5}", { "gold.1.chance", "pct" },
        { "gold.1.gold", "num" }, { "gold.2.chance", "pct" }, { "gold.2.gold", "num" }, { "gold.3.chance", "pct" },
        { "gold.3.gold", "num" }),
    L(P, "после {1} золота с одного врага: по {2} за раз", "after {1} gold from one enemy: {2} at a time",
        { "gold.limit", "num" }, { "gold.rest", "num" }))
-- Дочь заката
weapon(2210, L(P, "блок окаменяющего удара: {1} к накоплению окаменения у атакующего",
    "blocking a petrifying hit: {1} petrification buildup on the attacker", { "v1", "signed" }))

local STUN = { rows = { Rows.stun }, lines = { L(P,
    "удар добавляет {1} × коэффициент приёма к накоплению обморока у врага",
    "a hit adds {1} × the move's factor to the enemy's unconscious buildup", { "stun", "num" }) } }

-- The maces and hammers with a stun: these with nothing else, the others below.
for _, id in ipairs({ 1101, 1102, 1103, 1300, 1302, 1304 }) do gear(id, STUN) end
local STUNS = { [1100] = true, [1104] = true, [1301] = true, [1303] = true }

-- Against a kind of enemies: added to the hit's damage as a bane ring's is.
for id, row in pairs(Rows.against) do
    local line = L(P, "{1} урона " .. row.ru:gsub("^Урон ", ""), "{1} " .. row.en:lower(),
        { "efficacy.rate", "signed_pct" })
    gear(id, { lines = { line }, rows = { row } }, STUNS[id] and STUN or nil)
end

-- Armour: the aura's cut goes for the enemies of the Lost Rites only and adds up over the pieces worn.
local RITES = { rows = { Rows.aura }, lines = { L(P, "-{1} получаемого урона от врагов забытых обрядов",
    "-{1} damage taken from the enemies of the Lost Rites", { "aura.rate", "pct" }) } }
for first, last in pairs({ [10300] = 10311, [10313] = 10313, [10400] = 10408, [10500] = 10511 }) do
    for id = first, last do gear(id, RITES) end
end
-- with a bonus as a ring's
gear(10410, TYPES[1], RITES)                             -- Латы Владыки Безумного
gear(10507, TYPES[2], RITES)                             -- Наголенники Владыки Безумного
gear(10409, TYPES[3])                                    -- Латы Владыки
gear(10512, TYPES[3])                                    -- Наголенники Владыки

-- food, potions and extracts: by id ----------------------------------------------------------------------------------
-- What each field does is read from the game's code, the numbers from its tables in the running game. They are the
-- item's own: what an augment or a ring adds to them is in that one's rows. All plain; the poison's three seconds
-- between two hits are checked by the clock.

local FOOD = {}

-- Things an item does: a row, or none, for one or more sentences.
local function part(row, ...) return { rows = { row }, lines = { ... } } end

-- One thing an item does: its row and its sentence, the row's numbers in both.
local function does(row, ru, en) return part(row, { mark = P, ru = ru, en = en, nums = row.nums }) end

local F = Rows.food
-- the game's card says that it is one
local FAKE = part(F.fake)
local HEALTH = does(F.health, "{1} здоровья", "{1} health")
local STAMINA = does(F.stamina, "{1} выносливости", "{1} stamina")
-- it gives as much as it restores of the maximum lost: the first is said by HEALTH or STAMINA before it
local MAX_HEALTH = does(F.max_health, "{1} к потерянному макс. здоровью", "{1} of the max health lost")
local MAX_STAMINA = does(F.max_stamina, "{1} к потерянной макс. выносливости", "{1} of the max stamina lost")
local HEALTH_SHARE = does(F.health_share, "{1} макс. здоровья каждому в отряде", "{1} of the max health for everyone")
local MAX_HEALTH_SHARE = does(F.max_health_share, "столько же потерянного макс. здоровья: {1}",
    "as much of the max health lost: {1}")
local IN_FULL = { ru = "полностью", en = "in full" }
local FULL = part(F.full, L(P, "здоровье {1}", "health {1}", { "full.health", IN_FULL }),
    L(P, "выносливость {1}", "stamina {1}", { "full.stamina", IN_FULL }),
    L(P, "потерянное макс. здоровье {1}", "the max health lost, {1}", { "full.max_health", IN_FULL }),
    L(P, "потерянная макс. выносливость {1}", "the max stamina lost, {1}", { "full.max_stamina", IN_FULL }))
-- what turns into another thing: the row of each says into which one and when, the sentence what that one gives
local function later(what_ru, what_en)
    local line = L(P, "через {1} даёт {2} " .. what_ru .. "[ {3}]", "after {1} it gives {2} " .. what_en .. "[ {3}]",
        { "later.days", "days" }, { "later.heal", "signed" },
        { "later.poison", { ru = "и яд", en = "and poison" } })
    return function(id) return { rows = { Rows.becomes[id], Rows.stored }, lines = { line } } end
end
local LATER_HEALTH, LATER_STAMINA = later("здоровья", "health"), later("выносливости", "stamina")
local BLIGHT = L(P, "отравляет: -{1} полного макс. здоровья каждые {2} с[, до {3}]",
    "poisons: -{1} of the full max health every {2} s[, up to {3}]", { "poison.rate", "share" },
    { "poison.every", "frames" }, { "poison.longest", "frames_length" })
local POISON, POISON_HEALTH = part(F.poison, BLIGHT), part(F.poison_health, BLIGHT)
local RESIST = part(F.resist, L(P, "{1} устойчивости ко всем недугам на {2}",
    "{1} resistance to all debilitations for {2}", { "boost.resist", "signed_pct" }, { "boost.seconds", "length" }))
local ATTACK_RU, ATTACK_EN = "{1} ко всей атаке, физической и магической, на {2}",
    "{1} to all your attack, physical and magick, for {2}"
local DEFENCE_RU, DEFENCE_EN = "{1} ко всей защите, вместе с бронёй, на {2}",
    "{1} to all your defense, armor included, for {2}"
local ATTACK, DEFENCE = does(F.attack, ATTACK_RU, ATTACK_EN), does(F.defence, DEFENCE_RU, DEFENCE_EN)
local ATTACK_LINE, DEFENCE_LINE = ATTACK.lines[1], DEFENCE.lines[1]
local BOTH = part(F.both, ATTACK_LINE, DEFENCE_LINE)
local BOTH_THEN_TIRED = part(F.both_then_tired, ATTACK_LINE, DEFENCE_LINE,
    L(P, "потом {1} к скорости восстановления выносливости на {2}", "then {1} stamina recovery speed for {2}",
        { "after.recovery", "signed_pct" }, { "after.seconds", "length" }))
local RECOVERY = does(F.recovery, "{1} к скорости восстановления выносливости на {2}",
    "{1} stamina recovery speed for {2}")
local COLD = part(F.cold, L(P, "{1} к защите от холода на {2}", "{1} chilled resistance for {2}",
    { "cold.resist", "signed" }, { "cold.seconds", "length" }),
    follows(L(P, "действует на весь отряд", "works on the whole party")))
local NO_SPEND = does(F.no_spend, "ничто не тратит выносливость {1}", "nothing costs stamina for {1}")
-- the other three times in four it is one of the extracts 72, 73, 74, each as likely
local EXTRACT, POISON_CHANCE = part(F.extract), does(F.poison_chance,
    "с шансом {1} отравляет, иначе действует как один из экстрактов: стабильности, свирепости или отваги",
    "a {1} chance of poison, else it works as one of the extracts: Stability, Savagery or Stoutness")
local MEAL = does(F.meal, "походная еда из него: {1} ко всей атаке и защите",
    "as a camp meal: {1} to all attack and defense")

-- The items `ids` with the same parts; a part may be a function of the item's id.
local function food(ids, ...)
    for _, id in ipairs(ids) do
        local parts = {}
        for i, one in ipairs({ ... }) do parts[i] = type(one) == "function" and one(id) or one end
        FOOD[id] = joined(table.unpack(parts))
    end
end

-- dried food, roborants, herbs and draughts
food({ 37, 38, 39, 42, 43, 45, 46, 47, 115, 184, 500, 501, 712, 804 }, HEALTH)
food({ 55, 56, 57, 116 }, STAMINA)
food({ 67, 502, 503, 504 }, HEALTH, STAMINA)
-- what spoils: fruit, fish and meat, fresh and ripened, then rotten
food({ 1, 2, 4, 5, 7, 8, 10, 11, 13, 14, 16, 17, 19, 20, 22, 23, 31, 32, 34, 35, 800, 966 }, HEALTH, LATER_HEALTH)
food({ 49, 50, 52, 53, 801, 970 }, STAMINA, LATER_STAMINA)
food({ 3, 6, 9, 12, 15, 18, 21, 24, 33, 36, 967 }, HEALTH, POISON)
food({ 51, 54, 971 }, STAMINA, POISON_HEALTH)
food({ 25, 26, 28, 29, 729, 730 }, HEALTH, LATER_HEALTH, MEAL)
food({ 27, 30, 731 }, HEALTH, POISON, MEAL)
food({ 41, 114, 631 }, HEALTH, MEAL)
food({ 302 }, HEALTH, POISON, RECOVERY)                                  -- Тухлое яйцо всмятку
-- what gives back a lost maximum: the cure-all, drenches, the elixirs
food({ 974 }, HEALTH, MAX_HEALTH)
food({ 708, 709 }, STAMINA, MAX_STAMINA)
food({ 973 }, HEALTH_SHARE, MAX_HEALTH_SHARE)                            -- Восстанавливающий эликсир
food({ 70 }, FULL)                                                       -- Всеисцеляющий эликсир
-- for a time
food({ 72 }, RESIST)
food({ 73 }, ATTACK)
food({ 74 }, DEFENCE)
food({ 350 }, BOTH)                                                      -- Фруктовое вино
food({ 361 }, BOTH_THEN_TIRED)                                           -- Тритоновая настойка
food({ 806 }, COLD)
food({ 623 }, NO_SPEND)
food({ 803 }, EXTRACT, POISON_CHANCE)
-- the counterfeits: a token and a beetle, grimoires, tomes, crystals
food({ 469, 474 }, FAKE, HEALTH)
food({ 456, 457, 458, 459, 460, 461, 462, 463, 464, 465, 466, 467 }, FAKE, STAMINA)
food({ 477, 478, 479, 480, 481, 482, 666, 667, 668 }, FAKE, HEALTH, MAX_HEALTH)
food({ 453 }, FAKE, FULL)
food({ 636 }, FAKE, COLD)

for name, entry in pairs(AUGMENTS) do
    if not entry.silent then entry.rows = Rows.augments[name] end
end

function HiddenStatsData.augment(name)
    return type(name) == "string" and AUGMENTS[name] or nil
end

-- The entry of the item `id` in `items`: nil for an id that is no whole number.
local function by_id(items, id)
    if type(id) ~= "number" then return nil end
    local key = math.tointeger(id)
    return key and items[key] or nil
end

function HiddenStatsData.ring(id) return by_id(RINGS, id) end

function HiddenStatsData.gear(id) return by_id(GEAR, id) end

function HiddenStatsData.food(id) return by_id(FOOD, id) end

return HiddenStatsData
