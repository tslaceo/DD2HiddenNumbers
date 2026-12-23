-- The meanings of the augments' and rings' hidden numbers (the hidden-stats panel): what each line says and how
-- sure its reading is. The readings come from the game's code (what it does with each number), its descriptions and
-- field names, the developers' notes and checks in the game, cross-checked with two other mods (see `mark` below);
-- the numbers are not here: they are the game's, read live (game/hidden_stats.lua), and only placed by these texts.
-- The few the game keeps in its code or in a table the mod does not read are words of a text, with a comment.
-- Pure data, no game access; hidden_stats_model.lua writes the lines.
--
--   HiddenStatsData.augment(name) -> Entry | nil   name "Job01_00".."Job10_06" (app.HumanAbilityID), the 52 augments
--   HiddenStatsData.ring(id) -> Entry | nil        the 90 rings (EquipCategory 6) by item id
--   Entry = { silent = true }          no panel: the effect has no number (Внимательность, Кольцо возвращения 10213,
--                                      Бирюзовое кольцо, Кольцо уклонения)
--         | { lines = { Line, ... }, or_none = true | nil }
--                                      one line per effect, in the order of the game's description; or_none: the
--                                      one line «числа в игре не нашлось» when none of them can be written (Везение
--                                      unread)
--   Line = { mark, ru, en, nums = { { src, as, by }, ... }, base = BaseKey | nil, base_pct = src | nil,
--            base_add = src | nil, total = "phys" | "magic" | nil, total_add = src | nil, no_pawn = true | nil,
--            fallback = true | nil, follows = true | nil }
--     mark: "plain" when the game's code, a developers' note, a field name or an in-game check settles the line, or
--       when both Clear Effect Descriptions 2.04 (Filipe Ramos) and Better Better Item Description (xyzkljl1) read
--       its number as we do: the same meaning, unit and scale (each number compared with both on 2026-11-07);
--       "approx" (≈) when the meaning is clear but nothing of that confirms it; "guess" (?) when what the number means
--       is not clear. Every line is plain now; the other two are for a number a game update brings.
--     ru / en: the text without its mark, "{n}" for nums[n]; a "[...]" part is left out when a number it shows is
--       0 or missing (hidden_stats_model.lua); "{whose}" (an English text with a base only) is whose base it is
--       ("your", "the pawn's", "the"): Russian says it in the brackets after the line
--     nums: empty for a line whose text says all (its number is in the game's code): it is always written
--     src: a dotted path into the game's record: an augment's v1 / v2, Везение's additional.cash / meat / cash_min /
--       cash_max; a ring's v1 / v2 / v3, fields.<Name>, efficacy.rate / kinds / unnamed, drop.rate_up / count_up /
--       defeat, always.per_sec / cool / cool_dodge, pickpocket.base / factor, rejuv.factor / cap, curve.top,
--       curve.steps.<n>.y / to (the n-th step's value and the x where it ends, n 1..4)
--     as: num | signed | dec | pct | signed_pct | mult | add | share | points | wins | rest | frames | rare | list
--       (hidden_stats_model.lua says how each is shown)
--     by: the path of a second number the first is multiplied by before it is shown, or nil
--     base: "phys_defence" | "magic_defence" | "strength" | "magic", for a line that is a % of a base
--       stat: the line ends with that base in brackets and base_add + base × base_pct / 100 for the one whose
--       augments the screen shows; its flat part is in a "[...]" part, so a 0 is not written
--     no_pawn: a line with a base whose bonus holds only without pawns; on a pawn's screen it has no personal
--       number (that pawn is in the party)
--     fallback: written only when no line before it was (a curve's top when its steps cannot be read)
--     follows: written only when a line before it was (a text without numbers that belongs to that line)
--     total: the line is followed by the line of that total ("защита 1486 → 1645 (+11%)") and of the damage
--       taken; what the line adds to the total is its personal number (a line with a base) or total_add's
--       value (a ring's armour field). Стойкость, Изгнание and the defence rings 3509, 3511, 8600 only.
-- The tables are shared: not to be changed by the caller.
local HiddenStatsData = {}

local P = "plain"
local SILENT = { silent = true }

-- A line: its mark, its ru and en texts, then one { src, as } or { src, as, by } per place {1}, {2}, ...
local function L(mark, ru, en, ...)
    local nums = {}
    for i, n in ipairs({ ... }) do nums[i] = { src = n[1], as = n[2], by = n[3] } end
    return { mark = mark, ru = ru, en = en, nums = nums }
end

-- The line with the personal number of a % of the base stat `base`; `total`: the total line under it.
local function based(line, base, base_pct, base_add, total)
    line.base, line.base_pct, line.base_add, line.total = base, base_pct, base_add, total
    return line
end

-- A line with a base whose bonus holds only without pawns: no personal number for a pawn.
local function no_pawn(line)
    line.no_pawn = true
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
    Job01_00 = E(L(P, "{1} к постоянной угрозе", "{1} constant threat", { "v1", "mult" })),
    Job01_01 = E(based(L(P, "[{1} и ]{2} от базовой защиты", "[{1} and ]{2} of {whose} base defense",
        { "v1", "signed" }, { "v2", "signed_pct" }), "phys_defence", "v2", "v1", "phys")),
    Job01_02 = E(L(P, "{1} кг к пределу веса", "{1} kg max carry weight", { "v1", "signed" })),
    Job01_03 = E(L(P, "{1} с к удержанию поднятого врага", "{1} s holding a lifted enemy", { "v1", "signed" }),
        L(P, "{1} с к удержанию прижатого врага", "{1} s pinning an enemy down", { "v2", "signed" })),
    Job01_04 = E(L(P, "-{1} с на подъём после падения", "-{1} s getting up after a fall", { "v1", "dec" }),
        L(P, "-{1} с на ползание", "-{1} s crawling", { "v2", "dec" })),
    -- Лучник (Archer)
    Job02_00 = E(L(P, "{1} урона по врагам не в боевой стойке", "{1} damage to enemies not in a combat stance",
        { "v1", "add" })),
    Job02_01 = E(L(P, "{1} к макс. выносливости", "{1} max stamina", { "v1", "signed" })),
    -- the light: range or area, the note's 照らす範囲 says either; all three readings say ×2
    Job02_02 = E(L(P, "{1} к расходу масла", "{1} lantern oil use", { "v1", "mult" }),
        L(P, "свет ×{1}", "light ×{1}", { "v2", "dec" })),
    Job02_03 = E(L(P, "{1} урона по уязвимым местам", "{1} damage to weak points", { "v1", "add" })),
    Job02_04 = E(L(P, "{1} к скорости подъёма на уступы", "{1} speed climbing ledges", { "v1", "mult" }),
        L(P, "{1} к скорости лазания по врагу", "{1} speed climbing an enemy", { "v2", "mult" })),
    -- Маг (Mage)
    Job03_00 = E(based(L(P, "[{1} и ]{2} от базовой маг. защиты", "[{1} and ]{2} of {whose} base magick defense",
        { "v1", "signed" }, { "v2", "signed_pct" }), "magic_defence", "v2", "v1", "magic")),
    Job03_01 = E(L(P, "{1} к лечению предметами и магией", "{1} healing from items and magick", { "v1", "signed_pct" })),
    Job03_02 = E(L(P, "{1} к длительности недугов на тебе", "{1} duration of debilitations on you", { "v1", "mult" })),
    Job03_03 = E(L(P, "{1} к длительности чар и воодушевления", "{1} duration of enchantments and boons",
        { "v1", "mult" })),
    -- added to the same multiplier as Кольцо проворства's
    Job03_04 = E(L(P, "{1} к скорости восстановления выносливости", "{1} stamina recovery speed", { "v1", "add" })),
    -- Вор (Thief)
    Job04_00 = E(L(P, "{1} к постоянной угрозе", "{1} constant threat", { "v1", "mult" })),
    Job04_01 = E(L(P, "{1} здоровья за добивание", "{1} health per finishing blow", { "v1", "signed_pct" })),
    Job04_02 = E(L(P, "{1} к расходу выносливости в захвате врага", "{1} stamina use while held by an enemy",
        { "v1", "mult" })),
    Job04_03 = E(L(P, "{1} к расходу выносливости, пока висишь на враге или прижимаешь его",
        "{1} stamina use while clinging to or pinning an enemy", { "v1", "mult" })),
    Job04_04 = E(L(P, "{1} к силе", "{1} strength", { "v1", "signed" })),
    -- Воин (Warrior)
    Job05_00 = E(L(P, "{1} к макс. здоровью", "{1} max health", { "v1", "signed" })),
    Job05_01 = E(L(P, "{1} к силе толчка и тяги в захвате", "{1} push and pull power while grappling",
        { "v1", "mult" })),
    Job05_02 = E(L(P, "{1} к пробиванию блока врага", "{1} guard-breaking power", { "v1", "signed_pct" })),
    Job05_03 = E(L(P, "{1} к силе сбивания с ног", "{1} knockdown power", { "v1", "signed_pct" })),
    Job05_04 = E(L(P, "{1} к потере макс. здоровья от урона (серая часть шкалы)",
        "{1} max health lost to damage (the grey part of the bar)", { "v1", "mult" })),
    -- Чародей (Sorcerer)
    Job06_00 = E(L(P, "{1} к накоплению недугов от твоих атак", "{1} debilitation buildup from your attacks",
        { "v1", "signed_pct" })),
    -- by who carries the item; v2 is for the game's separate list of Medusa's heads
    Job06_01 = E(L(P, "ноша портится со скоростью {1} от обычной", "carried items spoil at {1} of the normal speed",
        { "v1", "pct" }),
        L(P, "голова медузы — {1} от обычной", "a Medusa head spoils at {1}", { "v2", "pct" })),
    Job06_02 = E(L(P, "{1} к сопротивлению сбиванию", "{1} knockdown resistance", { "v1", "signed_pct" })),
    Job06_03 = E(L(P, "{1} урона стихией, к которой враг уязвим", "{1} damage with the element the enemy is weak to",
        { "v1", "signed_pct" })),
    Job06_04 = E(L(P, "{1} к магии", "{1} magick", { "v1", "signed" })),
    -- Мистический копейщик (Mystic Spearhand)
    Job07_00 = E(L(P, "{1} к скорости, пока что-то несёшь или поднял", "{1} speed while carrying or lifting",
        { "v1", "mult" })),
    Job07_01 = E(L(P, "{1} золота из мешочков", "{1} gold from pouches", { "v1", "mult" })),
    Job07_02 = E(
        based(L(P, "[{1} и ]{2} от базовой силы днём", "[{1} and ]{2} of {whose} base strength by day",
            { "v1", "signed" }, { "v2", "signed_pct" }), "strength", "v2", "v1"),
        based(L(P, "[{1} и ]{2} от базовой магии ночью", "[{1} and ]{2} of {whose} base magick at night",
            { "v1", "signed" }, { "v2", "signed_pct" }), "magic", "v2", "v1")),
    Job07_03 = E(L(P, "{1} кристаллов Разлома", "{1} Rift Crystals", { "v1", "mult" })),
    Job07_04 = E(L(P, "{1} к расходу выносливости на рывок", "{1} stamina use when sprinting", { "v1", "mult" })),
    -- Маг-лучник (Magick Archer)
    Job08_00 = E(L(P, "{1} к физ. и маг. защите пешек", "{1} defense and magick defense for pawns", { "v1", "signed" })),
    Job08_01 = E(L(P, "{1} выносливости за добивание", "{1} stamina per finishing blow", { "v1", "signed_pct" })),
    -- the whole part of v1 (1.2) moves from the weight of "nothing" to that of the loot, and the weights of a small
    -- enemy's loot add up to 100: one percentage point, not the +20 % both other mods show
    Job08_02 = E(L(P, "{1} к шансу добычи с мелких врагов", "{1} of loot chance from smaller enemies",
        { "v1", "points" })),
    Job08_03 = E(L(P, "{1} к силе и магии пешек", "{1} strength and magick for pawns", { "v1", "signed" })),
    Job08_04 = E(L(P, "-{1} с на подъём павшей пешки", "-{1} s to revive a fallen pawn", { "v1", "dec" })),
    -- Иллюзионист (Trickster)
    -- its v1 (1.5) is not used: the code asks only whether the augment is on. The distances are those of the hint's
    -- own data, the same for every find (read in the running game)
    Job09_00 = E(L(P, "сигнал о ближайшей находке с 60 м, чаще с 30, 15 и 4 м",
        "signals the nearest find from 60 m, faster from 30, 15 and 4 m")),
    Job09_01 = E(L(P, "{1} шанс получить +1 изделие при сочетании", "{1} chance of +1 item when combining",
        { "v1", "pct" })),
    Job09_02 = E(L(P, "{1} к шансу нападения в лагере и на повозке", "{1} chance of an ambush at camp or on an oxcart",
        { "v1", "mult" })),
    Job09_03 = E(L(P, "{1} к зрению врагов, пока ты не в боевой стойке",
        "{1} enemy sight while you are not in a combat stance", { "v1", "mult" })),
    Job09_04 = E(L(P, "{1} к росту симпатии", "{1} affinity gain", { "v1", "mult" })),
    -- Ратник (Warfarer)
    Job10_00 = E(L(P, "{1} к расходу выносливости на навыки оружия", "{1} stamina use of weapon skills",
        { "v1", "mult" })),
    Job10_01 = E(L(P, "ступень веса при движении: -{1}", "weight class when moving: -{1}", { "v1", "num" })),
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
    -- the jump is the one out of a sprint
    Job10_04 = E(L(P, "рядом с гончей: {1} выносливости на рывок, а вне боя и на прыжок с рывка",
        "with a hound nearby: {1} stamina for sprints, and for sprint jumps out of battle", { "v1", "mult" })),
    -- Щедрость: pawns get v2 of the effect, a share of it, not a bonus on it
    Job10_05 = E(L(P, "пешки в {1} м получают {2} эффекта лечащего предмета",
        "pawns within {1} m get {2} of a restorative's effect", { "v1", "dec" }, { "v2", "share" })),
    Job10_06 = E(L(P, "{1} к расходу выносливости на высший навык оружия", "{1} stamina use of the top weapon skill",
        { "v1", "mult" })),
}

-- rings: Special 0 ------------------------------------------------------------------------------------------------
-- The ring's armour fields, named by the game: plain (checked: Кольцо очищения's poison resist +5 % -> +105 %).
-- The two defences are followed by their total line: the field's value is what the ring adds.

local FIELDS = {
    PhysicalDefence = { "{1} к физ. защите", "{1} defense", "signed", "phys" },
    MagicDefence = { "{1} к маг. защите", "{1} magick defense", "signed", "magic" },
    SlashDefenceRate = { "-{1} получаемого рубящего урона", "-{1} slash damage taken", "pct" },
    StrikeDefenceRate = { "-{1} получаемого дробящего урона", "-{1} blunt damage taken", "pct" },
    FireDefence = { "-{1} урона от огня", "-{1} fire damage taken", "pct" },
    IceDefence = { "-{1} урона от льда", "-{1} ice damage taken", "pct" },
    ThunderDefence = { "-{1} урона от молнии", "-{1} lightning damage taken", "pct" },
    PoisonResist = { "{1} устойчивости к отравлению", "{1} poison resistance", "signed_pct" },
    SleepResist = { "{1} устойчивости ко сну", "{1} sleep resistance", "signed_pct" },
    WaterResist = { "{1} устойчивости к намоканию", "{1} drenched resistance", "signed_pct" },
    OilResist = { "{1} устойчивости к осмолению", "{1} tarred resistance", "signed_pct" },
    SilentResist = { "{1} устойчивости к немоте", "{1} silence resistance", "signed_pct" },
    StoneResist = { "{1} устойчивости к окаменению", "{1} petrification resistance", "signed_pct" },
    FireResist = { "{1} устойчивости к воспламенению", "{1} burning resistance", "signed_pct" },
    IceResist = { "{1} устойчивости к ледяным оковам", "{1} frozen resistance", "signed_pct" },
    FaintResist = { "{1} устойчивости к обмороку", "{1} fainting resistance", "signed_pct" },
    ColdResist = { "{1} устойчивости к холоду (потере выносливости)", "{1} cold resistance (stamina loss)",
        "signed_pct" },
}

-- One plain line per named field (a defence with its total line).
local function fields(...)
    local lines = {}
    for i, name in ipairs({ ... }) do
        local f = FIELDS[name]
        lines[i] = L(P, f[1], f[2], { "fields." .. name, f[3] })
        if f[4] ~= nil then lines[i].total, lines[i].total_add = f[4], "fields." .. name end
    end
    return { lines = lines }
end

-- Экзорцизм, Драконья погибель (Special 0, no fields) and Погибель демонов (53): ArmorSpecialEfficacyParam's
-- AttackRate against its kinds, named by the game; the code adds it to the hit's damage, not to the attack.
local BANE = E(L(P, "{1} урона по врагам:[ {2}][ и ещё {3}]", "{1} damage to:[ {2}][ and {3} more]",
    { "efficacy.rate", "signed_pct" }, { "efficacy.kinds", "list" }, { "efficacy.unnamed", "num" }))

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
    [9] = E(L(P, "{1} здоровья за победу над врагом", "{1} health per enemy defeated", { "v1", "signed" })),
    -- a % of the speed: +15 % speed is 13 % less time
    [10] = E(L(P, "{1} к скорости чтения заклинаний", "{1} spell casting speed", { "v1", "signed_pct" })),
    [11] = E(L(P, "{1} к скорости чтения заклинаний", "{1} spell casting speed", { "v1", "signed_pct" }),
        L(P, "-{1} макс. здоровья", "-{1} max health", { "v2", "pct" })),
    [12] = E(L(P, "{1} к сопротивлению сбиванию и оглушению", "{1} knockdown and stagger resistance",
        { "v1", "signed" })),
    [13] = E(L(P, "-{1} выносливости на блок щитом", "-{1} stamina for shield blocks", { "v1", "pct" })),
    -- multiplies the whole attack: the stat, the weapon and what is added to them
    [14] = E(L(P, "{1} ко всей атаке, физической и магической, на {2} с после парирования",
        "{1} to all your attack, physical and magick, for {2} s after a parry", { "v1", "signed_pct" },
        { "v2", "dec" })),
    -- Кольцо атлетичности: a % of the base strength as both other mods read it, by the steps of its curve over
    -- the carried weight, the number the party screen shows (read live on 2026-11-07: up to 10 → 20, up to 20 → 10,
    -- then 0, as CED and BBID give them); no personal number, since each step holds only at its own load. Its curve's
    -- top when the steps cannot be read.
    [15] = E(L(P, "{1} от базовой силы при поклаже до {2}[, {3} — до {4}][, {5} — до {6}][, {7} — до {8}]",
            "{1} of the base strength with a load of up to {2}[, {3} up to {4}][, {5} up to {6}][, {7} up to {8}]",
            step_nums()),
        fallback(L(P, "до {1} от базовой силы при лёгкой поклаже", "up to {1} of the base strength with a light load",
            { "curve.top", "signed_pct" }))),
    -- Кольцо благодати: of the max health without its grey part, both the threshold and the heal
    [16] = E(L(P, "при здоровье не выше {1}: лечит {2} макс. здоровья в секунду",
        "at {1} health or less: heals {2} of max health per second", { "v1", "pct" }, { "v2", "pct" })),
    -- Кольцо вознаграждения: v1 the health threshold, v2 a % of the base strength, as both other mods read it (BBID
    -- cites the game's getJewelryPhysicalAttackStatusFactor, like 18's), with its personal number; the
    -- condition first
    [17] = E(based(L(P, "при здоровье не выше {1}: {2} от базовой силы", "at {1} health or less: {2} of {whose} base "
        .. "strength", { "v1", "pct" }, { "v2", "signed_pct" }), "strength", "v2")),
    -- Кольцо превосходства: v1 is the bonus at full health, v2 is not used (both other mods; BBID cites the game's
    -- getJewelryPhysicalAttackStatusFactor); the condition first
    [18] = E(based(L(P, "при полном здоровье: {1} от базовой силы", "at full health: {1} of {whose} base strength",
        { "v1", "signed_pct" }), "strength", "v1")),
    -- Кольцо немилости: v1 is the period; the threat (8, less with the distance) and the 20 m are the row of the
    -- game's threat table that the code names here (read in the running game)
    [20] = E(L(P, "в бою враги в 20 м получают до +8 угрозы каждые {1} с",
        "in battle, enemies within 20 m gain up to +8 threat every {1} s", { "v1", "dec" })),
    -- Кольцо проворства: checked in the game on 2026-11-07: with the ring the stamina refilled ≈ 12 % faster in
    -- both phases (after exhaustion 45.7 → 51.0 a second, then 88.6 → 100.0), so v1 adds to a multiplier; CED's
    -- "10 per second" is wrong
    [21] = E(L(P, "{1} к скорости восстановления выносливости", "{1} stamina recovery speed", { "v1", "signed_pct" })),
    [22] = E(L(P, "{1} к силе сбивания", "{1} knockdown power", { "v1", "signed" })),
    -- Кольцо близости: by the steps of its curve over the distance to the target (read live on 2026-11-07: up to 5 →
    -- 30, up to 10 → 20, up to 15 → 10, then 0); what it raises in the game's words («силу выстрела из лука», "bow
    -- attack" in the Japanese text too); no unit, since no source names one (CED says only "the closer", BBID
    -- "distance"). Its curve's top when the steps cannot be read.
    [23] = E(L(P, "{1} к силе выстрела из лука на расстоянии до {2} от цели[, {3} — до {4}][, {5} — до {6}]"
            .. "[, {7} — до {8}]",
            "{1} bow attack strength within {2} of the target[, {3} within {4}][, {5} within {6}][, {7} within {8}]",
            step_nums()),
        fallback(L(P, "до {1} к силе выстрела из лука вблизи цели", "up to {1} bow attack strength close to the target",
            { "curve.top", "signed_pct" }))),
    -- Кольцо отваги: any hit, near or far; the front is the half circle before the wearer
    [24] = E(L(P, "-{1} урона от ударов спереди", "-{1} damage from hits from the front", { "v1", "pct" }),
        L(P, "{1} урона от ударов сзади", "{1} damage from hits from behind", { "v2", "signed_pct" })),
    [25] = E(L(P, "{1} урона при атаке в спину", "{1} damage when attacking from behind", { "v1", "signed_pct" })),
    -- multiplies the pawn's whole defense, physical and magick, with its armor
    [26] = E(L(P, "{1} ко всей защите пешки на {2} с после того, как ты её поднял",
        "{1} to all of a pawn's defense for {2} s after you help it up", { "v1", "signed_pct" }, { "v2", "dec" })),
    [27] = E(L(P, "{1} к лечению от предметов", "{1} healing from items", { "v1", "signed_pct" })),
    [28] = SILENT,
    -- Кольцо насмешки: the 1 is in the code, for blows and projectiles
    [29] = E(L(P, "любой твой удар наносит ровно 1 урона", "every hit you land deals exactly 1 damage")),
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
    [33] = E(L(P, "{1} шанс при дробящем ударе по тебе: враг замедлен на {2}, {3} с",
        "{1} chance when a blunt hit lands on you: the attacker is {2} slower for {3} s", { "v1", "pct" },
        { "v3", "rest" }, { "v2", "frames" })),
    -- of the maximums without what other rings and augments add
    [34] = E(L(P, "-{1} базовой макс. выносливости", "-{1} base max stamina", { "v1", "pct" }),
        L(P, "{1} базового макс. здоровья", "{1} base max health", { "v2", "signed_pct" })),
    -- Кольцо отмены: v1 is the health lost each second in battle; the heal from enemy hits has no number. The
    -- drain is checked in the game on 2026-11-07: from the battle's start the wearer lost 120 health a second
    -- (the hired pawn Alex, 11 s steady); the heal from enemy hits was not settled by it and stays as both other mods
    -- read it
    [35] = E(L(P, "в бою -{1} здоровья в секунду, а удары врагов лечат",
        "-{1} health per second in battle; enemy hits heal you", { "v1", "dec" })),
    -- Кольцо лунатика: per second, as both other mods read it
    [36] = E(L(P, "днём -{1} здоровья в секунду, ночью +{2} в секунду",
        "-{1} health per second by day, +{2} per second at night", { "v1", "dec" }, { "v2", "dec" })),
    [37] = E(L(P, "{1} шанс на кроликов при сборе вне боя под открытым небом",
        "{1} chance of rabbits when you gather outdoors, out of battle", { "v1", "pct" })),
    -- Кольцо хозяина and Кольцо наёмника (59): one effect of the two together, its numbers in the code: no time for the
    -- main pawn, half of it for a hired one
    [38] = E(L(P, "с кольцом наёмника на пешке: своя пешка встаёт сразу, наёмная — вдвое быстрее",
        "with the Ring of Myrmidon on the pawn: your pawn is up at once, a hired one twice as fast")),
    [39] = SILENT,
    -- Кольцо храбрости: what stops the drain is a hit that lands on an enemy; the shorter stop holds while the
    -- Thief's Formless Feint is in effect. What it gives for the drain has no number
    [40] = E(L(P, "в бою -{1} здоровья в секунду, пока не попадаешь по врагам",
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
    -- 44, 45, 50: a % of the base stat, as both other mods read them, with its personal number; 51's knockdown power
    -- has no base the mod reads. 44 and 45 hold only without pawns: none for a pawn. The condition first, so that the
    -- base in brackets follows the stat (as for 17 and 18)
    [44] = E(no_pawn(based(L(P, "без пешек: {1} от базовой силы", "without pawns: {1} of {whose} base strength",
        { "v1", "signed_pct" }), "strength", "v1"))),
    [45] = E(no_pawn(based(L(P, "без пешек: {1} от базовой магии", "without pawns: {1} of {whose} base magick",
        { "v1", "signed_pct" }), "magic", "v1"))),
    [46] = E(L(P, "-{1} выносливости на рывок без пешек", "-{1} stamina for sprinting without pawns", { "v1", "pct" })),
    -- multiplies the whole defense, armor included: no base to count it from
    [47] = E(L(P, "без пешек: {1} ко всей защите, физической и магической",
        "without pawns: {1} to all your defense, physical and magick", { "v1", "signed_pct" })),
    [48] = E(L(P, "{1} золота с врагов", "{1} gold from enemies", { "v1", "signed_pct" }),
        L(P, "-{1} опыта", "-{1} experience", { "v2", "pct" })),
    -- the rate raises the lottery weight of the rarest loot, the count adds tries to an enemy that has any; the wins
    -- are those that turn the ring before it into this one, counted while that one is worn
    [49] = E(L(P, "самая редкая добыча падает чаще: шанс 5% станет {1}",
            "the rarest loot drops more often: a 5% chance becomes {1}", { "drop.rate_up", "rare" }),
        L(P, "ещё попыток добычи с врага, оставившего хоть что-то: {1}",
            "extra loot tries per enemy that leaves any: {1}", { "drop.count_up", "num" }),
        L(P, "чтобы получить: {1} над Сатанакией с предыдущим кольцом",
            "to earn it: {1} over Satanakia wearing the ring before it", { "drop.defeat", "wins" })),
    [50] = E(based(L(P, "голыми руками: {1} от базовой силы", "bare-handed: {1} of {whose} base strength",
        { "v1", "signed_pct" }), "strength", "v1")),
    [51] = E(L(P, "голыми руками: {1} к силе сбивания", "bare-handed: {1} knockdown power", { "v1", "signed_pct" })),
    [52] = SILENT,
    [53] = BANE,
    -- Кольцо воздушного планирования: a share of the speed, whole with a strong wind right behind
    [54] = E(L(P, "прыжок по ветру: до {1} скорости", "jumping with the wind: up to {1} speed", { "v1", "signed_pct" }),
        L(P, "бросок по ветру: до {1} скорости и силы", "throwing with the wind: up to {1} speed and power",
            { "v2", "signed_pct" })),
    -- Кольцо возвращения (Contingency): the 1 health is in the code; a fall or the weather still kills
    [55] = E(L(P, "смертельный удар врага: остаётся 1 здоровья, {1} с по тебе не попадают, кольцо ломается",
        "an enemy's fatal blow: 1 health is left, nothing hits you for {1} s, the ring breaks", { "v1", "dec" })),
    -- Кольцо лёгкости: the step is in the code
    [56] = E(L(P, "ступень веса -1, даже при перегрузе", "weight class -1, even when overburdened")),
    -- the base chance times the vocation's factor; the base alone when no vocation is known (a Warfarer's whose weapon
    -- in hand cannot be read)
    [57] = E(L(P, "{1} шанс забрать реликвию каждым обычным ударом, один раз с врага",
        "{1} chance per normal hit to take a relic, once per enemy",
        { "pickpocket.base", "pct", "pickpocket.factor" }),
        fallback(L(P, "базовый шанс {1} забрать реликвию обычным ударом, у призваний он разный",
            "base chance {1} per normal hit to take a relic, different by vocation", { "pickpocket.base", "pct" }))),
    -- the power is the attack's own (the number its damage is made from); the cap counts over one run of melee
    -- attacks, and for each arrow or spell alone
    [58] = E(L(P,
        "выносливость за обычный удар: сила приёма × {1}, не больше {2} за серию ударов, стрелу или заклинание",
        "stamina per normal hit: the move's power × {1}, at most {2} per melee combo, arrow or spell",
        { "rejuv.factor", "dec" }, { "rejuv.cap", "dec" })),
    [59] = E(L(P, "с кольцом хозяина на тебе: своя пешка встаёт сразу, наёмная — вдвое быстрее",
        "with the Ring of Master on you: your pawn is up at once, a hired one twice as fast")),
}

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
    [10201] = BANE,                                      -- Кольцо экзорцизма
    [10202] = BANE,                                      -- Кольцо драконьей погибели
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
    [10234] = TYPES[49], [10235] = TYPES[49], [10236] = TYPES[49],   -- нечестивой жажды, выгоды, ненасытности
    [10237] = TYPES[49], [10238] = TYPES[49], [10239] = TYPES[49],   -- нечестивого пира, жадности, крови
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

function HiddenStatsData.augment(name)
    return type(name) == "string" and AUGMENTS[name] or nil
end

function HiddenStatsData.ring(id)
    if type(id) ~= "number" then return nil end
    local key = math.tointeger(id)
    return key and RINGS[key] or nil
end

return HiddenStatsData
