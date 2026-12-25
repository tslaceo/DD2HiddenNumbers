-- What the mod says of the game's skills over what their cards say: the price in stamina and short rows with the hidden
-- numbers, in both languages, and where the game keeps each number. The words are placed by skill_rows.lua, the numbers
-- are read live by game/skill_numbers.lua. Pure data.
--
--   Data.skill[id], Data.core[id], Data.action[id] -> { prices = { Line | false, ... }, rows = { { Line, ... }, ... } }
--     skill: a weapon skill by its app.HumanCustomSkillID; core: a core skill by its app.HumanNormalSkillID; action: a
--       vocation's own action no skill stands for, by the vocation × 100 + its app.NormalActionID
--     prices, rows: one for each form of the skill, false for a form without; the last one given goes for the forms
--       after it. Either is nil when the skill has none
--   Line = { ru, en, value = { ru, en } | nil, nums = { Number, ... }, before | follows = true | nil }
--     a name and its number; without a value a line of words. "{n}" in the number, or in the words, stands for nums[n];
--     a "[...]" part is the other end of a range, left out when its number is written as the one before it, or a least
--     amount, left out when there is none
--     before: words over the rows after them: there only with one of these;  follows: words about the rows before them
--   Number = { key, build, as, over = { key, build } | nil, plus = { key, build } | nil, times = { key, build } | nil }
--     key: a whole number is an entry of the game's stamina table: how much it takes, or { share } of the maximum.
--       A text is the way to a number from the game's app.JobParameter: its fields, a whole number for a place in a
--       list (from 0), "(x)" after a curve for its value there, "-" in front of a number the game keeps below zero.
--       "Shell.<hash>" begins at the app.ShellParam of that hash, "Stamina.<ID>" at an entry of the stamina table (what
--       it has beside the amount). "heal" is counted, not read (skill_numbers.lua)
--     build: that number in the game's build 26256634, for when it cannot be read; nil: there is none to stand in
--     as: how it is written (skill_rows.lua);  plus: that one added;  times: multiplied by that one;  over: divided by it
-- Without a price here: the skills with two amounts under one number in the game's table (Ensnare 40, Inspirit 59 and
-- Ladder Launch 60).
local Data = { skill = {}, core = {}, action = {} }

local skill = Data.skill

-- the stamina -------------------------------------------------------------------------------------------------------

-- The entries of the game's stamina table the skills take: a whole amount, a frame's one below 5.
local TAKES = {
    [1000] = 130, [1001] = 110, [1002] = 80, [1005] = 160, [1009] = 140, [1010] = 140, [1011] = 140, [1012] = 140,
    [1013] = 180, [1014] = 30, [1015] = 1, [1016] = 50, [1017] = 0.8, [1019] = 480, [1020] = 0.6, [1021] = 140,
    [1022] = 0.4, [1023] = 100, [1024] = 90, [1028] = 40, [1029] = 120, [1030] = 80,
    [2004] = 140, [2005] = 140, [2006] = 180, [2007] = 60, [2008] = 0.7, [2009] = 20, [2010] = 60, [2011] = 60,
    [2012] = 60, [2014] = 200, [2015] = 80, [2016] = 0.5, [2017] = 24, [2018] = 200,
    [3000] = 130, [3002] = 150, [3003] = 35, [3007] = 200, [3008] = 250, [3009] = 150, [3010] = 250, [3011] = 250,
    [3012] = 250, [3013] = 300, [3015] = 300, [3016] = 300, [3017] = 150,
    [4011] = 100, [4012] = 200, [4014] = 150, [4016] = 350, [4017] = 125, [4018] = 350, [4019] = 175, [4020] = 75,
    [4022] = 25, [4031] = 150, [4032] = 250, [4111] = 50, [4120] = 25,
    [5110] = 100, [5111] = 1, [5120] = 160, [5131] = 160, [5140] = 120, [5142] = 100, [5150] = 60, [5160] = 60,
    [5161] = 30, [5170] = 40, [5180] = 360, [5190] = 360, [5200] = 125, [5300] = 100, [5301] = 0.1, [5400] = 150,
    [6002] = 300, [6004] = 250, [6005] = 300, [6006] = 400, [6007] = 450, [6009] = 200, [6010] = 100, [6011] = 50,
    [6012] = 200, [6013] = 0.6, [6014] = 150, [6015] = 70, [6016] = 30,
    [7202] = 130, [7203] = 180, [7204] = 250, [7205] = 80, [7206] = 300, [7207] = 110, [7210] = 125, [7211] = 190,
    [7214] = 220, [7215] = 300,
    [8001] = 300, [8002] = 75, [8003] = 200, [8004] = 275, [8006] = 225, [8007] = 150, [8008] = 200, [8009] = 150,
    [8011] = 100, [8012] = 350, [8020] = 300, [8021] = 200, [8022] = 55, [8023] = 250, [8505] = 100,
    [9002] = 200, [9003] = 200, [9004] = 0.5, [9005] = 150, [9006] = 1.8, [9007] = 0.35, [9008] = 0.5, [9009] = 0.35,
    [9011] = 250, [9014] = 250,
    [10000] = 50,
}
-- Those that take a share of the maximum.
local TAKES_SHARE = {
    [2019] = 0.18, [4030] = 0.24, [5220] = 1, [6000] = 0.8, [6008] = 0.8, [7208] = 0.25, [7209] = 0.15,
    [7212] = 0.09, [7213] = 0.12,
}

local function taken(entry)
    if TAKES_SHARE[entry] then return { share = TAKES_SHARE[entry] } end
    return TAKES[entry]
end

-- A number: an entry of the stamina table, or { key, build }; `rate`: { key, build } of the part of it that is taken.
local function number(source, as, rate)
    local times = rate and { key = rate[1], build = rate[2] }
    if type(source) == "table" then return { key = source[1], build = source[2], as = as, times = times } end
    return { key = source, build = taken(source), as = as, times = times }
end

-- The prices of a skill's forms, each written by `line` from what the form is given with.
local function by_form(line, ...)
    local prices = {}
    for i, given in ipairs({ ... }) do prices[i] = given and line(given) end
    return { prices = prices }
end

-- So much for one use; `more`: another entry taken with it.
local function one_use(entry, more)
    local taken_at_once = number(entry, "amount")
    if more then taken_at_once.plus = { key = more, build = taken(more) } end
    return { ru = "{1} выносливости", en = "{1} Stamina", nums = { taken_at_once } }
end
local function flat(...) return by_form(one_use, ...) end

-- So much all the time.
local function drain(...)
    return by_form(function(entry)
        return { ru = "{1} выносливости/с", en = "{1} Stamina per second", nums = { number(entry, "per_second") } }
    end, ...)
end

-- { a, b, rate = { key, build } | nil }: a at once, then b all the time; with a rate that part of both.
local function then_drain(...)
    return by_form(function(pair)
        return { ru = "{1} выносливости, потом {2}/с", en = "{1} Stamina, then {2} per second",
            nums = { number(pair[1], "amount", pair.rate), number(pair[2], "per_second", pair.rate) } }
    end, ...)
end

-- a for the first, b for each `what` after it.
local function each_more(a, b, what)
    return { ru = "{1} выносливости, потом по {2}", en = "{1} Stamina, +{2} per extra " .. what,
        nums = { number(a, "amount"), number(b, "amount") } }
end

-- A price in words of its own: a number of the stamina table, or one of a parameter, in each place.
local function price(ru, en, ...) return { ru = ru, en = en, nums = { ... } } end

-- A share of the maximum, but never less than the entry's own least amount, if it has one.
local function at_least(entry, least)
    return { prices = { price("{1}% выносливости[, не меньше {2}]", "{1}% Stamina[, at least {2}]",
        number(entry, "percent"), number({ "-Stamina." .. entry .. ".MinValue", least }, "least")) } }
end

local function words(ru, en) return { prices = { { ru = ru, en = en, nums = {} } } } end
local function all() return words("Вся выносливость", "All Stamina") end
local function none() return words("Без выносливости", "No Stamina Cost") end

-- Fighter
skill[1] = flat(1000) -- Blink Strike
skill[2] = flat(1001) -- Airward Slash
skill[3] = flat(1005) -- Shield Bash
-- Compass Slash: the third form can go on turning, for 1024..1028, less and less each time
skill[4] = { prices = { one_use(1009), one_use(1009), price("{1} выносливости, потом {2}[–{3}]",
    "{1} Stamina, then {2}[ to {3}]", number(1009, "amount"), number(1024, "amount"), number(1028, "amount")) } }
skill[5] = flat(1010, 1023) -- Springboard
skill[6] = flat(1002) -- Shield Summons
skill[7] = flat(1011) -- Gouging Skewer
skill[8] = flat(1012) -- Hindsight Slash
skill[9] = flat(1013, 1021) -- Impeccable Guard
skill[10] = then_drain({ 1014, 1015 }, { 1014, 1020 }) -- Counter Slash
skill[11] = then_drain({ 1016, 1017 }, { 1016, 1022 }) -- Perfect Defense: 1018 while a blow is being stopped
skill[12] = flat(1019) -- Riotous Fury
-- Whirlwind Strike: 1030 for the blow it can be ended with
skill[102] = { prices = { price("{1} выносливости, потом {2}", "{1} Stamina, then {2}", number(1029, "amount"),
    number(1030, "amount")) } }
skill[103] = drain({ "-Job01Parameter.AscertainParam.ConsumeStamina", 0.5 }) -- Shield Precision
-- Archer
skill[13] = flat(2004) -- Barrage Shot
skill[14] = flat(2005) -- Sweep Shot
skill[15] = flat(2006) -- Dire Arrow
-- Keen Sight: the aiming, and each shot
skill[16] = by_form(function(entry)
    return price("{1} выносливости/с, выстрел {2}", "{1} Stamina per second, {2} per shot", number(entry, "per_second"),
        number(2015, "amount"))
end, 2008, 2016)
skill[17] = flat(2007) -- Exploding Shot
skill[18] = flat(2010) -- Drenching Shot
skill[19] = flat(2011) -- Tarring Shot
skill[20] = flat(2012) -- Blighting Shot
-- Torrent Shot: the last volley is 2009 in the third form too
skill[21] = by_form(function(entry)
    return price("{1} выносливости за залп", "{1} Stamina per volley", number(entry, "amount"))
end, 2009, 2009, 2017)
skill[22] = flat(2014) -- Whirling Arrow
skill[23] = all() -- Heavenly Shot
skill[104] = flat(2018) -- Falcon Arrow
skill[105] = flat(2019) -- Cloudburst Shot
-- Mage
skill[24] = flat(3000) -- Flagration
skill[25] = { prices = { each_more(3002, 3003, "bolt") } } -- Levin
skill[26] = flat(3008) -- Frigor
-- Spellhold takes nothing of its own: while a spell is held, everything takes so many times as much
skill[27] = by_form(function(given)
    return price("Расход выносливости ×{1}", "Stamina Cost ×{1}",
        number({ "Job03Parameter.SpellStockParam.FactorStaminaPenalty" .. given[1], given[2] }, "dec"))
end, { "", 1.75 }, { "Lv2", 1.5 }, { "LvEx", 1 })
skill[28] = flat(3007) -- Palladium
skill[29] = flat(3009) -- Fire Boon
skill[30] = flat(3009) -- Ice Boon
skill[31] = flat(3009) -- Lightning Boon
skill[32] = flat(3010) -- Empyrean
skill[33] = flat(3011) -- Halidom
skill[34] = flat(3012) -- Celerity
skill[35] = flat(3013) -- Argent Tonic
skill[36] = flat(3015) -- Solemnity
skill[37] = all() -- Celestial Paean: 3014 to begin with, and at its end the stamina is taken down below zero
skill[106] = flat(3016) -- Virtuous Bolt
skill[107] = flat(3017) -- Benediction
-- Thief
skill[38] = { prices = { each_more(4011, 4111, "dash") } } -- Biting Wind: 4111 for each turn back
skill[39] = flat(4012) -- Helm Splitter: 4112 when it is begun in the air
skill[41] = flat(4014) -- Easy Kill
-- Formless Feint
skill[42] = drain({ "-Job04Parameter._AbsoluteAvoidanceParam._Elements.0._Param._ConsumeStamina", 0.8 })
skill[43] = flat(4016) -- Gut and Run
skill[44] = flat(4017) -- Enkindled Blades: 4029 while clinging to a foe or pinning one down, so is 4028 for the next
skill[45] = flat(4018) -- Smoke Screen
skill[46] = flat(4019) -- Powder Charge
skill[47] = flat(4020, 4120) -- Concussive Step
-- Shadow Cloak
skill[48] = drain({ "-Job04Parameter._StealthParam._Elements.0._Param._ConsumeStamina", 0.06 },
    { "-Job04Parameter._StealthParam._Elements.1._Param._ConsumeStamina", 0.035 })
skill[49] = flat(4022) -- Pilfer
skill[101] = flat(4030) -- Blades of the Pyre
skill[108] = flat(4031) -- Fanged Schism
skill[109] = flat(4032) -- Combustive Caper
-- Warrior
-- Goring Lunge: from the second form on the lunge itself takes a part of it; and 5113, whole, for the blow at its end
skill[50] = then_drain({ 5110, 5111 },
    { 5110, 5111, rate = { "Job05Parameter.HeavyRunningThrustParam.StaminaConsumeRate", 0.65 } })
skill[51] = flat(5120) -- Rending Sweep
skill[52] = flat(5131) -- Skyward Sunder
-- what comes before the first swing and the swing itself; 5142 again for each one after it whose moment was missed
skill[53] = { prices = { one_use(5140, 5142) } } -- Gale Slash
skill[54] = flat(5150) -- Surging Strike
skill[55] = flat(5160, 5160, 5161) -- Tidal Fury: 5164 or 5165 more when it stops a blow
skill[56] = flat(5170) -- Bellow
skill[57] = flat(5180) -- Knoll Breaker
skill[58] = flat(5190) -- Savage Lash
skill[59] = flat(5200, false) -- Revivify
skill[61] = flat(5220) -- Arc of Might: never less than 800
skill[110] = flat(5400) -- Iron Cleave
skill[111] = then_drain({ 5300, 5301 }) -- Blood Pact
-- Sorcerer
skill[62] = flat(6002) -- Salamander
skill[63] = flat(6002) -- Hagol
skill[64] = flat(6005) -- Thundermine
skill[65] = flat(6004) -- Decanter
skill[66] = flat(6007) -- Seism
skill[67] = flat(6006) -- Prescient Flare
skill[68] = at_least(6000, 700) -- Meteoron
skill[69] = at_least(6008, 700) -- Maelstrom
-- Brontide: the cast, a lash to the left, a lash to the right
skill[112] = by_form(function(given)
    return price("{1} выносливости, потом {2} и {3}", "{1} Stamina, then {2} and {3}", number(given[1], "amount"),
        number(given[2], "amount"), number(given[3], "amount"))
end, { 6009, 6010, 6011 }, { 6014, 6015, 6016 })
skill[113] = then_drain({ 6012, 6013 }) -- Chilling Embrace
-- Mystic Spearhand
skill[70] = flat(7203) -- Humble Offringe
skill[71] = flat(7204, 7211) -- Unto Skie
skill[72] = flat(7205) -- Thef's Hond
skill[73] = flat(7202) -- Dragoun's Stabbe
skill[74] = flat(7206) -- Mirour Vesture
-- Seching Blade
skill[75] = by_form(function(given)
    return price("{1} выносливости за клинок", "{1} Stamina per blade",
        number({ "Job07Parameter.BladeShootParam.ConsumeStamina" .. given[1], given[2] }, "amount"))
end, { "", 30 }, { "Lv2", 20 }, { "LvEx", 20 })
skill[76] = flat(7207) -- Skiedragoun's Fangtooth
skill[77] = then_drain({ 7210, { "Job07Parameter.GungnirParam.ConsumeStaminaOnFrame", 3 } }) -- Magike Sperepelote
skill[78] = flat(7208, 7209) -- Swift Charge
-- Wild Furie: 7213 for the last swing
skill[79] = { prices = { price("{1}[–{2}]% выносливости за удар", "{1}% Stamina per swing[, last {2}%]",
    number(7212, "percent"), number(7213, "percent")) } }
skill[114] = flat(7214) -- Bataille Twinne
skill[115] = flat(7215) -- Hindringe Mirke
-- Magick Archer
skill[80] = flat(8001) -- Flamefang Arrow
skill[81] = flat(8002) -- Irradiant Orb
skill[82] = flat(8003) -- Frostseeker Bolt
skill[83] = flat(8004) -- Hailstone Bolt
-- Sparkchain Stake: 8505 for a stake (8005 without aiming), 8008 for the last one
skill[84] = { prices = { price("{1}[–{2}] выносливости", "{1} Stamina per stake[, last {2}]", number(8505, "amount"),
    number(8008, "amount")) } }
skill[85] = flat(8006) -- Ricochet Seeker
skill[86] = flat(8007) -- Vimtaking Arrow
skill[87] = flat(8008) -- Remedy Arrow
skill[88] = flat(8009) -- Bartizan
skill[89] = flat(8011) -- Sedative Bolt
skill[90] = { prices = { one_use(8012), one_use(8012), each_more(8012, 8022, "volley") } } -- Sagittate Downpour
-- Martyr's Bolt
skill[91] = { prices = { { ru = "{1}% здоровья/с", en = "{1}% Health per second",
    nums = { number({ "Job08Parameter.SpiritArrowParam.MaxHpDamageRateByFrame", 0.33 }, "whole_per_second") } } } }
skill[116] = flat(8020, 8021) -- Shadebind Bolt
skill[117] = flat(8023) -- Harmonic Pentad
-- Trickster
skill[92] = flat(9002) -- Delusory Screen
skill[93] = flat(9003) -- Fickle Floor
skill[94] = drain(9004, 9007) -- Espial Incense
skill[95] = flat(9005) -- Sweeping Shroud
skill[96] = flat(9011) -- Latching Effigy
skill[97] = none() -- Aromatic Rally
skill[98] = drain(9008, 9009) -- Scented Alarum
skill[99] = drain(9006) -- Dragon's Delusion
-- Curing Cloud
skill[118] = { prices = { { ru = "{1}% здоровья", en = "{1}% Health",
    nums = { number({ "Job09Parameter._HealingSmokeParam.ReduceHPRate", 0.15 }, "share") } } } }
skill[119] = none() -- Diverting Fume: it is the simulacrum that pays for it, with its health
skill[120] = flat(9014) -- Dream Giant's Pommel
-- Warfarer
skill[100] = flat(10000) -- Rearmament

-- the rows ------------------------------------------------------------------------------------------------------------

-- A row: its name in ru and en, the text of its number (one for both languages or { ru, en }), then for each place {1},
-- {2}, ... { key, build, as }, with over = { key, build } when it has one.
local function R(ru, en, value, ...)
    local nums = {}
    for i, n in ipairs({ ... }) do
        local over = n.over
        nums[i] = { key = n[1], build = n[2], as = n[3], over = over and { key = over[1], build = over[2] } }
    end
    if type(value) == "string" then value = { ru = value, en = value } end
    return { ru = ru, en = en, value = value, nums = nums }
end

-- Words over the rows after them, and words about the rows before them.
local function before(ru, en) return { ru = ru, en = en, nums = {}, before = true } end
local function follows(ru, en) return { ru = ru, en = en, nums = {}, follows = true } end

local FOR_SECONDS = { ru = "{1}, {2} с", en = "{1}, {2} s" }
local PER_SECOND = { ru = "-{1} в секунду", en = "-{1} per second" }

-- Bump and Lift
Data.core[20] = { rows = { { R("Шанс успеха", "Success Rate", { ru = "{1}% за удар", en = "{1}% per hit" },
    { "Job04Parameter._PickpocketParam._Rate", 0.5, "dec" }) } } }

-- Pilfer, Plunder: what each steal adds to the chance, and a chance of its own for the large foes
local function pilfer(form, step, large)
    local at = "Job04Parameter._SnatchParam._Elements." .. form - 1 .. "._Param._HightRerityTableAddPer"
    return {
        R("Шанс редкого предмета за каждую кражу", "Rare Item Chance per Steal", "+{1}%", { at, step, "dec" }),
        R("Шанс редкого предмета у крупных целей", "Rare Item Chance per Steal, Larger Targets", "+{1}%",
            { at .. "_LargeEM", large, "dec" }),
        follows("После редкого предмета снова 0%", "Goes back to 0% after a rare item"),
    }
end
skill[49].rows = { pilfer(1, 1, 8), pilfer(2, 2, 16) }

-- Sedative Bolt, Soporific Bolt: the buildup is multiplied by how far the bolt is charged
local function sedative(charge, seconds)
    return { R("Сон при полном заряде", "Sleep Buildup at Full Charge",
        { ru = "×{1} (заряжать {2} с)", en = "×{1} ({2} s to charge)" },
        { "Job08Parameter.SleepArrowParam.SleepAmountCurve(1)", 20, "dec" },
        { "Job08Parameter.SleepArrowParam.ChargeArrowParam." .. charge, seconds, "tenth" }) }
end
skill[89].rows = { sedative("SecPrepare", 5.275), sedative("SecPrepareLv2", 3.75) }

-- Shield Precision, True Precision
local function precision(form)
    return {
        R("Получаемый урон", "Damage Taken", "{1}",
            { "Job01Parameter.AscertainParam.BuffParams." .. form - 1 .. "._DefenceMultipleFactor", 30, "factor" }),
        R("Расход выносливости за парирование", "Stamina Cost per Deflect", "{1}",
            { "-Job01Parameter.AscertainParam.JustGuardConsumeStamina", 60, "dec" }),
    }
end
skill[103].rows = { precision(1), precision(2) }

-- Fortifying Arrow: the pawns it raises cannot be hurt at first (the -100%, the game's code)
skill[87].rows = { {}, {}, { R("Урон по воскресшим пешкам", "Revived Pawns' Damage Taken",
    { ru = "-100% {1} с, {2} {3} с", en = "-100% {1} s, {2} {3} s" },
    { "Job08Parameter.LifeReturnParam.ReviveNodamageFrame", 600, "frames" },
    { "Job08Parameter.LifeReturnParam.BuffParams.0._DefenceMultipleFactor", 50, "factor" },
    { "Job08Parameter.LifeReturnParam.BuffParams.0._Time", 30, "dec" }) } }

-- The next three hit harder for what is burnt: the game adds the curve's value to 1
-- Heavenly Shot
local FULL_BLAST = "Job02Parameter.FullBlastParam.Damage"
skill[23].rows = { { R("Урон за 300 / 1 000 / 1 650 выносливости", "Damage for 300 / 1 000 / 1 650 Stamina",
    "×{1} / ×{2} / ×{3}", { FULL_BLAST .. "(300)", 2, "and_one" }, { FULL_BLAST .. "(1000)", 5, "and_one" },
    { FULL_BLAST .. "(1650)", 7, "and_one" }) } }
-- Magike Sperepelote, Magike Speregonne, Magike Sperebaliste
local GUNGNIR = "Job07Parameter.GungnirParam.AttackRate"
skill[77].rows = { { R("Урон за 250 / 1 000 выносливости", "Damage for 250 / 1 000 Stamina", "×{1} / ×{2}",
    { GUNGNIR .. "(250)", 3, "and_one" }, { GUNGNIR .. "(1000)", 4.5, "and_one" }) } }
-- Martyr's Bolt
skill[91].rows = { { R("Урон за 97,5% здоровья", "Damage for 97.5% of Health", "×{1}",
    { "Job08Parameter.SpiritArrowParam.AttackValue(97.5)", 120, "and_one" }) } }

-- Thundermine, High Thundermine
local function thundermine(hash, seconds, attacks)
    return { R("Рассеется через", "Dissipates after", { ru = "{1} с или {2} атак", en = "{1} s or {2} attacks" },
        { "Shell." .. hash .. "._ShellParameterBase.ShellBaseParam.LifeTime", seconds, "dec" },
        { "Shell." .. hash .. "._ShellAdditionalParameter.0._InterceptionNumber", attacks, "dec" }) }
end
skill[64].rows = { thundermine(3524349485, 30, 9), thundermine(3493273491, 40, 12) }

-- Prescient Flare, Augural Flare: the damage the mark has to take for each explosion after the first
local PRESCIENT = "Shell.2545705256._ShellAdditionalParameter.0."
local AUGURAL = "Shell.3639705881._ShellAdditionalParameter.0."
local function explosions(at)
    at = at .. "_AttackMinDamages."
    return R("Урона для 2/3/4/5 взрывов", "Damage for 2/3/4/5 Explosions", "{1}/{2}/{3}/{4}",
        { at .. 1, 1500, "num" }, { at .. 2, 3500, "num" }, { at .. 3, 6000, "num" }, { at .. 4, 8500, "num" })
end
skill[67].rows = {
    { explosions(PRESCIENT), R("Взрыв через", "Explodes after",
        { ru = "{1} с, без ударов рассеется за {2} с", en = "{1} s, fades after {2} s without hits" },
        { PRESCIENT .. "_IgnitionTime", 13, "dec" }, { PRESCIENT .. "_FinishTime", 6, "dec" }) },
    { explosions(AUGURAL), R("Урона для 6/7/8 взрывов", "Damage for 6/7/8 Explosions", "{1}/{2}/{3}",
        { AUGURAL .. "_AttackMinDamages.5", 12000, "num" }, { AUGURAL .. "_AttackMinDamages.6", 16000, "num" },
        { AUGURAL .. "_AttackMinDamages.7", 21000, "num" }) },
}

-- Anodyne: a second of its healing, for the one who heals
Data.action[302] = { rows = { {
    R("Лечение в секунду", "Healing per Second", { ru = "≈ {1} себе", en = "≈ {1} to yourself" },
        { "heal", nil, "num" }),
    R("После выхода из зоны", "After Leaving the Sigil", { ru = "длится {1} с", en = "lasts {1} s" },
        { "Job03Parameter.AnodyneParam.SecRecovery", 4, "dec" }),
} } }

-- Swift Charge, Moment's Charge
skill[78].rows = { { R("Расход здоровья", "Health Cost", { ru = "{1}% от макс.", en = "{1}% of max" },
    { "Job07Parameter.TwoSecondsParam.HpDamageRate", 0.24, "share" }) } }

-- Curing Cloud, Vitalizing Vapor, Gliding Gauze
local SMOKE = "Job09Parameter._HealingSmokeParam."
local function healing()
    return R("Лечение симулякра", "Simulacrum's Healing", { ru = "{1}% его макс.", en = "{1}% of its max" },
        { SMOKE .. "RecoverDecoyHPRate", 0.3, "share" })
end
local function distance(level, metres)
    return R("Дальность", "Distance", { ru = "{1} м", en = "{1} m" },
        { SMOKE .. level .. ".TargetLength", metres, "dec" })
end
skill[118].rows = {
    { healing(), distance("_Elements.0._Param", 20) },
    { healing(), distance("_Elements.1._Param", 25) },
    { healing(), R("Неуязвимость симулякра", "Simulacrum Invulnerable", { ru = "{1} с", en = "{1} s" },
        { SMOKE .. "InvincibleSec", 7.5, "dec" }), distance("_LevelExParam", 25) },
}

-- Aromatic Rally, Aromatic Resurgence
local function rally(form, damage, seconds, every)
    local at = "Job09Parameter._RageFregranceParam._Elements." .. form - 1 .. "._Param."
    return {
        R("Урон всех пешек", "All Pawns' Damage Dealt", FOR_SECONDS,
            { at .. "_BuffParam._AttackMultipleFactor", damage, "factor" }, { at .. "_BuffParam._Time", seconds, "dec" }),
        R("Получаемый урон всех пешек", "All Pawns' Damage Taken", "{1}",
            { at .. "_BuffParam._DefenceMultipleFactor", 33, "factor" }),
        R("Здоровье всех пешек", "All Pawns' Health", PER_SECOND,
            { at .. "_SlipDamageValue", 20, "dec", over = { at .. "_SlipDamageInterval", every } }),
    }
end
skill[97].rows = { rally(1, 200, 15, 2), rally(2, 220, 23, 2.5) }

-- Roar: Bellow has nothing of it
local WAR_CRY = "Job05Parameter.WarCryParam.BuffParams.1."
local CRY_TIME = { WAR_CRY .. "_Time", 15, "dec" }
skill[56].rows = { {}, {
    before("Нажмите ещё раз во время крика:", "Press again while shouting:"),
    R("Сбивание с ног и пробивание блока", "Knockdown Power and Guard Breaking", FOR_SECONDS,
        { WAR_CRY .. "_ReactionAttackMultipleFactor", 135, "factor" }, CRY_TIME),
    R("Получаемый урон", "Damage Taken", FOR_SECONDS, { WAR_CRY .. "_DefenceMultipleFactor", 135, "factor" }, CRY_TIME),
} }

return Data
