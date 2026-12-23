-- Every augment, ring, weapon, piece of armour, food and potion of the hidden-stats panel with the numbers the game has
-- for it (version 4.2.0.0) and the rows the panel shows for them, for the tests of the model, of the drawing and of
-- RINGS.md. (The fields and tables food's numbers are read from: food_tables.lua.)
--
--   Fixture.LIST = { { kind = "augment" | "ring" | "gear" | "food", id, name (English, as in RINGS.md), raw(lang) ->
--     the record game/hidden_stats.lua or game/hidden_food.lua gives, ru, en } }
--     ru, en: the rows as Fixture.text writes them, for a character nobody knows (Fixture.UNKNOWN); an entry without
--     rows then (a silent one, or one whose number hangs on the character) has neither.
--   Fixture.PLAYER, Fixture.PAWN, Fixture.UNKNOWN   HiddenStatsModel.panel's `shown`: a character at the end of the
--     game, a pawn, and none
--   Fixture.entry(item) -> Entry       its HiddenStatsData entry
--   Fixture.text(panel) -> string      "Name: value | a text row", "nil" for no panel
--   Fixture.of(id) -> item
local Data = require("DD2DamageMeter/hidden_stats_data")

local Fixture = { LIST = {} }

Fixture.UNKNOWN = {}
Fixture.PLAYER = { who = "player",
    base = { who = "player", phys_defence = 380, magic_defence = 373.8, strength = 420, magic = 389 },
    total = { phys = 1645, magic = 1494.94, phys_base = 380, magic_base = 373.8, phys_factor = 1, magic_factor = 1,
        attack = 1681, magic_attack = 1657, equipped = false },
    health = 3100 }
Fixture.PAWN = { who = "pawn",
    base = { who = "pawn", phys_defence = 375, magic_defence = 370, strength = 380, magic = 300 },
    total = { phys = 1325, magic = 1240, phys_base = 375, magic_base = 370, phys_factor = 1, magic_factor = 1,
        attack = 1500, magic_attack = 1400, equipped = true },
    health = 2900 }

function Fixture.entry(item)
    return Data[item.kind](item.id)
end

function Fixture.text(panel)
    if panel == nil then return "nil" end
    local out = {}
    for _, r in ipairs(panel.rows) do out[#out + 1] = r.text or r.name .. ": " .. r.value end
    return table.concat(out, " | ")
end

local by_id = {}
function Fixture.of(id) return by_id[id] end

local function add(kind, id, name, raw, ru, en)
    local item = { kind = kind, id = id, name = name, ru = ru, en = en,
        raw = type(raw) == "function" and raw or function() return raw end }
    Fixture.LIST[#Fixture.LIST + 1], by_id[id] = item, item
end

local function A(id, name, v1, v2, ru, en) add("augment", id, name, { v1 = v1, v2 = v2 }, ru, en) end

-- augments
A("Job01_00", "Provocation", 2, 0, "Угроза: +100%", "Threat: +100%")
A("Job01_01", "Mettle", 45, 30, "Физ. защита: +45 и +30%", "Defense: +45 and +30%")
A("Job01_02", "Thew", 10, 0, "Предел веса: +10 кг", "Max carry weight: +10 kg")
A("Job01_03", "Dominion", 2, 2, "Удержание поднятого: +2 с | Удержание прижатого: +2 с",
    "Holding one lifted: +2 s | Holding one pinned: +2 s")
A("Job01_04", "Diligence", 0.3, 1, "Подъём после падения: -0,3 с | Ползание: -1 с",
    "Getting up after a fall: -0.3 s | Crawling: -1 s")
A("Job02_00", "Ambuscade", 0.1, 0, "Урон: +10%", "Damage: +10%")
A("Job02_01", "Endurance", 150, 0, "Макс. выносливость: +150", "Max stamina: +150")
A("Job02_02", "Radiance", 0.66, 2, "Расход масла: -34% | Свет: ×2", "Oil use: -34% | Light: ×2")
A("Job02_03", "Lethality", 0.05, 0, "Урон по уязвимым местам: +5%", "Damage to weak points: +5%")
A("Job02_04", "Avidity", 1.1, 1.1, "Скорость на скалах: +10% | Скорость на враге: +10%",
    "Speed on ledges: +10% | Speed on an enemy: +10%")
A("Job03_00", "Apotropaism", 45, 30, "Маг. защита: +45 и +30%", "Magick defense: +45 and +30%")
A("Job03_01", "Beatitude", 10, 0, "Лечение: +10%", "Healing: +10%")
A("Job03_02", "Intervention", 0.7, 0, "Длительность недугов: -30%", "Duration of debilitations: -30%")
A("Job03_03", "Perpetuation", 1.2, 0, "Длительность: +20%", "Duration: +20%")
A("Job03_04", "Exaltation", 0.1, 0, "Скорость восстановления: +10%", "Recovery speed: +10%")
A("Job04_00", "Subtlety", 0.85, 0, "Угроза: -15%", "Threat: -15%")
A("Job04_01", "Gratification", 4, 0, "Здоровье за добивание: +4%", "Health per finishing blow: +4%")
A("Job04_02", "Poise", 0.8, 0, "Расход выносливости: -20%", "Stamina use: -20%")
A("Job04_03", "Vigor", 0.85, 0, "Расход выносливости: -15%", "Stamina use: -15%")
A("Job04_04", "Verve", 30, 0, "Сила: +30", "Strength: +30")
A("Job05_00", "Vitality", 200, 0, "Макс. здоровье: +200", "Max health: +200")
A("Job05_01", "Impact", 1.5, 0, "Сила толчка и тяги: +50%", "Push and pull power: +50%")
A("Job05_02", "Pertinacity", 30, 0, "Пробивание блока: +30%", "Guard breaking: +30%")
A("Job05_03", "Dominance", 15, 0, "Сбивание с ног: +15%", "Knockdown power: +15%")
A("Job05_04", "Intrepidity", 0.95, 0, "Потеря макс. здоровья: -5%", "Loss of max health: -5%")
A("Job06_00", "Asperity", 20, 0, "Накопление недугов: +20%", "Debilitation buildup: +20%")
A("Job06_01", "Stasis", 75, 90, "Порча: -25% | Порча головы медузы: -10%",
    "Spoiling: -25% | Spoiling of a Medusa head: -10%")
A("Job06_02", "Constancy", 30, 0, "Сопротивление: +30%", "Resistance: +30%")
A("Job06_03", "Catalysis", 5, 0, "Урон стихией: +5%", "Elemental damage: +5%")
A("Job06_04", "Sagacity", 30, 0, "Магия: +30", "Magick: +30")
A("Job07_00", "Conveyance", 1.1, 0, "Скорость с грузом: +10%", "Speed with a load: +10%")
A("Job07_01", "Opulence", 1.05, 0, "Золото из мешочков: +5%", "Gold from pouches: +5%")
A("Job07_02", "Polarity", 0, 5, "Сила днём: +5% | Магия ночью: +5%", "Strength by day: +5% | Magick at night: +5%")
A("Job07_03", "Refulgence", 1.05, 0, "Кристаллы Разлома: +5%", "Rift Crystals: +5%")
A("Job07_04", "Athleticism", 0.9, 0, "Расход выносливости: -10%", "Stamina use: -10%")
A("Job08_00", "Sustainment", 30, 0, "Защита пешек: +30", "Defense of the pawns: +30")
A("Job08_01", "Voracity", 10, 0, "Выносливость за добивание: +10%", "Stamina per finishing blow: +10%")
A("Job08_02", "Prolificity", 1.2, 0, "Добыча: +1 на 100 врагов", "Loot: +1 in 100 enemies")
A("Job08_03", "Ascendancy", 30, 0, "Сила и магия пешек: +30", "Pawns' strength and magick: +30")
A("Job08_04", "Amelioration", 1, 0, "Подъём пешки: -1 с", "Reviving a pawn: -1 s")
A("Job09_00", "Detection", 1.5, 0, "Дальность: 60 м", "Range: 60 m")
A("Job09_01", "Enlightenment", 15, 0, "Шанс на +1 изделие: 15%", "Chance of +1 item: 15%")
A("Job09_02", "Fugacity", 0.35, 0, "Шанс нападения: -65%", "Chance of an ambush: -65%")
A("Job09_03", "Obfuscation", 0.85, 0, "Зрение врагов: -15%", "Enemy sight: -15%")
A("Job09_04", "Allure", 1.1, 0, "Рост симпатии: +10%", "Affinity gain: +10%")
A("Job10_00", "Zeal", 0.95, 0, "Расход выносливости: -5%", "Stamina use: -5%")
A("Job10_01", "Dynamism", 1, 0, "Ступень веса: -1", "Weight class: -1")
A("Job10_02", "Advertence", 0, 0)
add("augment", "Job10_03", "Fortuity", { additional = { cash = 50, meat = 20, cash_min = 100, cash_max = 10000 } },
    "Шанс золота / мяса: 50% / 20%", "Chance of gold / meat: 50% / 20%")
A("Job10_04", "Lupinity", 0.4, 0, "Расход выносливости: -60%", "Stamina use: -60%")
A("Job10_05", "Generosity", 10, 0.3, "Доля для пешек до 10 м: 30%", "Pawns' share within 10 m: 30%")
A("Job10_06", "Proficiency", 0.85, 0, "Расход выносливости: -15%", "Stamina use: -15%")

-- rings
local function ring_raw(o)
    local r = { special = 0, v1 = 0, v2 = 0, v3 = 0, fields = {} }
    for k, v in pairs(o) do r[k] = v end
    return r
end
local function R(id, name, special, v1, v2, v3, ru, en)
    add("ring", id, name, ring_raw({ special = special, v1 = v1, v2 = v2, v3 = v3 }), ru, en)
end
local function F(id, name, fields, ru, en) add("ring", id, name, ring_raw({ fields = fields }), ru, en) end
local function O(id, name, o, ru, en) add("ring", id, name, ring_raw(o), ru, en) end

R(3501, "Ring of Exultation", 1, 100, 0, 0, "Макс. здоровье: +100", "Max health: +100")
R(3502, "Ring of Acclamation", 1, 200, 0, 0, "Макс. здоровье: +200", "Max health: +200")
R(3503, "Ring of Tenacity", 2, 90, 0, 0, "Макс. выносливость: +90", "Max stamina: +90")
R(3504, "Ring of Momentum", 2, 150, 0, 0, "Макс. выносливость: +150", "Max stamina: +150")
R(3505, "Ring of Accrual", 3, 5, 0, 0, "Предел веса: +5 кг", "Max carry weight: +5 kg")
R(3506, "Ring of Profusion", 3, 10, 0, 0, "Предел веса: +10 кг", "Max carry weight: +10 kg")
R(3507, "Ring of Triumph", 4, 100, 100, 5, "Макс. здоровье: +100 | Макс. выносливость: +100 | Предел веса: +5 кг",
    "Max health: +100 | Max stamina: +100 | Max carry weight: +5 kg")
R(3508, "Ring of Aggression", 5, 30, 0, 0, "Сила: +30", "Strength: +30")
F(3509, "Ring of Resiliency", { PhysicalDefence = 50 }, "Физ. защита: +50", "Defense: +50")
R(3510, "Ring of Percipience", 6, 30, 0, 0, "Магия: +30", "Magick: +30")
F(3511, "Ring of Conservation", { MagicDefence = 50 }, "Маг. защита: +50", "Magick defense: +50")
F(3512, "Ring of Deflection", { SlashDefenceRate = 15 }, "Рубящий урон по тебе: -15%", "Slash damage to you: -15%")
F(3513, "Ring of Indifference", { StrikeDefenceRate = 15 }, "Дробящий урон по тебе: -15%",
    "Blunt damage to you: -15%")
F(3514, "Ring of Cooling", { FireDefence = 25 }, "Урон огнём: -25%", "Fire damage: -25%")
F(3515, "Ring of Tepidity", { IceDefence = 25 }, "Урон льдом: -25%", "Ice damage: -25%")
F(3518, "Ring of Purification", { PoisonResist = 100 }, "Стойкость к яду: +100%", "Poison resistance: +100%")
F(3519, "Ring of Awareness", { SleepResist = 40 }, "Стойкость ко сну: +40%", "Sleep resistance: +40%")
F(3520, "Ring of Insomnolence", { SleepResist = 100 }, "Стойкость ко сну: +100%", "Sleep resistance: +100%")
F(3521, "Ring of Desiccation", { WaterResist = 100 }, "Стойкость к намоканию: +100%", "Drenched resistance: +100%")
F(3522, "Ring of Repellency", { OilResist = 100 }, "Стойкость к осмолению: +100%", "Tarred resistance: +100%")
F(3524, "Ring of Loquacity", { SilentResist = 100 }, "Стойкость к немоте: +100%", "Silence resistance: +100%")
F(3525, "Ring of Pliancy", { StoneResist = 40 }, "Стойкость к окаменению: +40%", "Petrification resistance: +40%")
F(3526, "Ring of Motility", { StoneResist = 100 }, "Стойкость к окаменению: +100%",
    "Petrification resistance: +100%")
F(3527, "Ring of Quenching", { FireResist = 100 }, "Стойкость к воспламенению: +100%", "Burning resistance: +100%")
F(3528, "Ring of Thawing", { IceResist = 100 }, "Стойкость к заморозке: +100%", "Frozen resistance: +100%")
R(3530, "Ring of Ambition", 7, 50, 0, 0, "Опыт с врагов: +50%", "Experience: +50%")
R(3531, "Ring of Endeavor", 8, 50, 0, 0, "Дисциплина с врагов: +50%", "Discipline: +50%")
R(3532, "Ring of Regeneration", 9, 50, 0, 0, "Здоровье за победу: +50", "Health per kill: +50")
R(3533, "Ring of Articulacy", 10, 15, 0, 0, "Чтение заклинаний: +15%", "Casting speed: +15%")
R(3534, "Ring of Recitation", 11, 25, 20, 0, "Чтение заклинаний: +25% | Макс. здоровье: -20%",
    "Casting speed: +25% | Max health: -20%")
R(3535, "Ring of Resolution", 12, 100, 0, 0, "Сопротивление сбиванию: +100", "Knockdown resistance: +100")
R(3536, "Ring of Grit", 13, 25, 0, 0, "Расход на блок щитом: -25%", "Stamina per shield block: -25%")
R(3537, "Ring of Requital", 14, 15, 10, 0, "Вся атака после парирования: +15%, 10 с",
    "All attack after a parry: +15%, 10 s")
O(3538, "Ring of Brawn", { special = 15, curve = { top = 20, steps = { { y = 20, to = 10 }, { y = 10, to = 20 } } } },
    "Сила при грузе до 10 кг: +20% | Сила при грузе до 20 кг: +10%",
    "Strength with a load up to 10 kg: +20% | Strength with a load up to 20 kg: +10%")
R(3539, "Ring of Benevolence", 16, 25, 3, 0, "Порог здоровья: 25% | Лечение в секунду: 3%",
    "At health up to: 25% | Healing per second: 3%")
R(3540, "Ring of Recompense", 17, 25, 100, 0, "Порог здоровья: 25% | Сила: +100%",
    "At health up to: 25% | Strength: +100%")
R(3541, "Ring of Predominance", 18, 100, 10, 0, "Сила при 100% здоровья: +100%", "Strength at full health: +100%")
R(3543, "Ring of Disfavor", 20, 1, 0, 0, "Угроза врагов: до +8 каждую 1 с | Расстояние: 20 м",
    "Enemies' threat: up to +8 every 1 s | Distance: 20 m")
R(3544, "Ring of Quickening", 21, 10, 0, 0, "Восстановление выносливости: +10%", "Stamina recovery: +10%")
R(3545, "Ring of Vehemence", 22, 100, 0, 0, "Сбивание с ног: +100", "Knockdown power: +100")
O(3548, "Ring of Proximity", { special = 23,
    curve = { top = 30, steps = { { y = 30, to = 5 }, { y = 20, to = 10 }, { y = 10, to = 15 } } } },
    "Дистанция до 5 м: +30% | Дистанция до 10 м: +20% | Дистанция до 15 м: +10%",
    "Distance up to 5 m: +30% | Distance up to 10 m: +20% | Distance up to 15 m: +10%")
R(3549, "Ring of Gallantry", 24, 25, 25, 0, "Урон по тебе спереди: -25% | Урон по тебе сзади: +25%",
    "Damage taken from the front: -25% | Damage taken from behind: +25%")
R(3550, "Ring of Skullduggery", 25, 20, 0, 0, "Урон в спину: +20%", "Damage from behind: +20%")
R(3551, "Ring of Reassurance", 26, 50, 20, 0, "Защита поднятой пешки: +50%, 20 с",
    "Defense of a revived pawn: +50%, 20 s")
R(3552, "Ring of Amplification", 27, 10, 0, 0, "Лечение предметами: +10%", "Healing from items: +10%")
R(3553, "Turquoise Ring", 28, 0, 0, 0)
R(3554, "Ring of Derision", 29, 0, 0, 0, "Урон любого удара: 1", "Damage of any hit: 1")
R(3555, "Eternal Bond", 30, 10, 0, 0, "Рост симпатии: +10%", "Affinity gain: +10%")
F(8600, "Ring of Assurance", { PhysicalDefence = 10, MagicDefence = 10 }, "Физ. защита: +10 | Маг. защита: +10",
    "Defense: +10 | Magick defense: +10")
F(10200, "Ring of Insulation", { ThunderDefence = 30 }, "Урон молнией: -30%", "Lightning damage: -30%")

local function bane(id, name, special, rate, unnamed, ru_kinds, en_kinds)
    local function raw(lang)
        return ring_raw({ special = special,
            efficacy = { rate = rate, kinds = lang == "ru" and ru_kinds or en_kinds, unnamed = unnamed } })
    end
    add("ring", id, name, raw,
        string.format("Урон: +%d%% | %s и ещё %d", rate, table.concat(ru_kinds, ", "), unnamed),
        string.format("Damage: +%d%% | %s and %d more", rate, table.concat(en_kinds, ", "), unnamed))
end
bane(10201, "Ring of Exorcism", 0, 60, 5, { "Лич", "Вурдалак", "Смерть" }, { "Lich", "Wight", "Death" })
bane(10202, "Ring of Dragonsbane", 0, 50, 3,
    { "Низший дракон", "Каратель", "Разоритель Священного сада", "Разоритель Агамена", "Губитель Вермунда",
        "Губитель островного лагеря" },
    { "Lesser Dragon", "Nex", "Sacred Arbor Purgener", "Volcanic Island Purgener", "Vermund Purgener",
        "Island Encampment Purgener" })
R(10203, "Ring of Projection", 31, 50, 100, 50, "Урон предметами: +50% | Урон взрывчаткой: +100% | Урон существами: +50%",
    "Thrown objects: +50% | Thrown explosives: +100% | Thrown creatures: +50%")
R(10204, "Ring of Imperception", 32, 30, 5, 180, "Порог здоровья: 30% | Неуязвимость: 5 с | Перезарядка: 180 с",
    "At health up to: 30% | Invulnerable: 5 s | Cooldown: 180 s")
do
    local nine = {}
    for _, f in ipairs({ "FireResist", "IceResist", "PoisonResist", "SleepResist", "SilentResist", "StoneResist",
        "WaterResist", "OilResist", "FaintResist" }) do nine[f] = 40 end
    F(10205, "Ring of Alleviation", nine, "Стойкость ко всем недугам: +40%", "All debilitations: +40%")
end
F(10206, "Frostbright Ring", { IceResist = 100, ColdResist = 100 },
    "Стойкость к заморозке: +100% | Стойкость к холоду: +100%", "Frozen resistance: +100% | Cold resistance: +100%")
R(10207, "Ring of Retaliation", 33, 10, 240, 65, "Шанс: 10% | Замедление врага: 35%, 4 с",
    "Chance: 10% | Enemy slowed: 35%, 4 s")
R(10208, "Ring of Inversion", 34, 50, 100, 0, "Макс. здоровье: +100% | Макс. выносливость: -50%",
    "Max health: +100% | Max stamina: -50%")
R(10209, "Ring of Reversal", 35, 120, 0, 0, "Здоровье в бою: -120 в секунду", "Health in battle: -120 per second")
R(10210, "Ring of Nocturnality", 36, 5, 10, 0, "Здоровье днём: -5 в секунду | Здоровье ночью: +10 в секунду",
    "Health by day: -5 per second | Health at night: +10 per second")
R(10211, "Ring of Cunicular Curiosity", 37, 20, 0, 0, "Шанс на кроликов: 20%", "Chance of rabbits: 20%")
R(10212, "Ring of Master", 38, 0, 0, 0, "Своя пешка: встаёт сразу | Наёмная: вдвое быстрее",
    "Your pawn: up at once | A hired one: twice as fast")
R(10213, "Ring of Rearrival", 39, 0, 0, 0)
O(10214, "Ring of Audacity", { special = 40, always = { per_sec = 120, cool = 1.0, cool_dodge = 0.3 } },
    "Здоровье без попаданий: -120 в секунду | Пауза за попадание: 1 с",
    "Health while you miss: -120 per second | Pause per hit: 1 s")
R(10215, "Ring of Enervation", 41, 20, 0, 0, "Возврат выносливости: 20%", "Stamina returned: 20%")
R(10216, "Ring of Serenity", 42, 20, 0, 0, "Восстановление без пешек: +20%", "Recovery without pawns: +20%")
R(10217, "Ring of Soliloquy", 43, 20, 0, 0, "Чтение без пешек: +20%", "Casting without pawns: +20%")
R(10218, "Ring of Offense", 44, 20, 0, 0, "Сила без пешек: +20%", "Strength without pawns: +20%")
R(10219, "Ring of Spellcraft", 45, 20, 0, 0, "Магия без пешек: +20%", "Magick without pawns: +20%")
R(10220, "Ring of Sprinting", 46, 20, 0, 0, "Расход на рывок без пешек: -20%", "Sprint stamina without pawns: -20%")
R(10221, "Ring of Preservation", 47, 20, 0, 0, "Вся защита без пешек: +20%", "All defense without pawns: +20%")
R(10222, "Ring of Avarice", 48, 100, 33, 0, "Золото с врагов: +100% | Опыт: -33%",
    "Gold from enemies: +100% | Experience: -33%")

-- wins: those that turn it into the next ring, nil when none does
local function drop(id, name, rate_up, count_up, wins, chance)
    local ru, en = "Редкая добыча: 5% → " .. chance:gsub("%.", ",") .. "%", "Rarest loot: 5% → " .. chance .. "%"
    if count_up > 0 then
        ru, en = ru .. " | Попыток добычи: +" .. count_up, en .. " | Extra loot tries: +" .. count_up
    end
    if wins then
        ru, en = ru .. " | Побед до усиления: " .. wins, en .. " | Wins to strengthen it: " .. wins
    end
    O(id, name, { special = 49, drop = { rate_up = rate_up, count_up = count_up, wins = wins } }, ru, en)
end
drop(10223, "Ring of Virtue", 8, 0, nil, "5.4")
R(10224, "Ring of Brawling", 50, 50, 0, 0, "Сила голыми руками: +50%", "Bare-handed strength: +50%")
R(10225, "Ring of Toppling", 51, 100, 0, 0, "Сбивание голыми руками: +100%", "Bare-handed knockdown: +100%")
R(10226, "Ring of Evasion", 52, 0, 0, 0)
bane(10227, "Ring of Demonsbane", 53, 20, 1, { "Барбатос" }, { "Barbatos" })
R(10228, "Ring of Gliding", 54, 7, 5, 0, "Прыжок по ветру: до +7% | Бросок по ветру: до +5%",
    "Jump with the wind: up to +7% | Throw with the wind: up to +5%")
R(10229, "Ring of Contingency", 55, 5, 0, 0, "Остаётся здоровья: 1 | Неуязвимость: 5 с",
    "Health left: 1 | Invulnerable: 5 s")
R(10230, "Ring of Levity", 56, 0, 0, 0, "Ступень веса: -1", "Weight class: -1")
O(10231, "Ring of Plunderage", { special = 57, pickpocket = { base = 1.5, factor = 1 } },
    "Шанс реликвии за удар: 1,5%", "Relic chance per hit: 1.5%")
O(10232, "Ring of Rejuvenescence", { special = 58, rejuv = { factor = 20, cap = 150 } },
    "Выносливость за удар: сила удара × 20 | За серию не больше: 150",
    "Stamina per hit: power × 20 | Per combo at most: 150")
F(10233, "Ring of Clarity", { FaintResist = 100 }, "Стойкость к обмороку: +100%", "Fainting resistance: +100%")
drop(10234, "Ring of Wicked Appetite", 12, 0, 3, "5.6")
drop(10235, "Ring of Wicked Fare", 12, 1, 6, "5.6")
drop(10236, "Ring of Wicked Feed", 25, 2, 15, "6.2")
drop(10237, "Ring of Wicked Feast", 35, 3, 50, "6.6")
drop(10238, "Ring of Wicked Glut", 50, 4, 100, "7.3")
drop(10239, "Ring of Wicked Gore", 100, 5, nil, "9.5")
R(10240, "Ring of Myrmidon", 59, 0, 0, 0, "Своя пешка: встаёт сразу | Наёмная: вдвое быстрее",
    "Your pawn: up at once | A hired one: twice as fast")

-- weapons and armour whose card is silent about a number: the tables' numbers as game/hidden_stats.lua gives them
local function G(id, name, raw, ru, en) add("gear", id, name, raw, ru, en) end

-- a share of the base strength or magick is never the bare percent, so nobody known leaves no row of these four
G(1010, "Dragon's Dogma", { v1 = 5, v2 = 100 })
G(1207, "Dragon's Bite", { v1 = 1, v2 = 1, health = { add = 300, to = 25 } })
G(1610, "Caged Fury", { v1 = 5, v2 = 100, health = { add = 50, from = 90 } })
G(2010, "Lindworm Fang", { v1 = 3.4000000953674316, v2 = 100 })
G(1413, "Dowsing Spikes", { v1 = 1, v2 = 1, glow = { range = 20 } }, "Расстояние до сокровищ: до 20 м",
    "Distance to treasure: up to 20 m")
G(1513, "Legion's Might", { v1 = 1, v2 = 1 })
G(1804, "Medusan Spellbow", { v1 = 300, v2 = 400 }, "Опыт с врагов: +300% | Расход выносливости: ×5",
    "Experience: +300% | Stamina use: ×5")
G(1906, "Militant Dove", { v1 = 150, v2 = 1.5 }, "Здоровье, пока стоишь: +150 в секунду | Урон по тебе: +150%",
    "Health while still: +150 per second | Damage to you: +150%")
G(2103, "Whimsical Daydream", { v1 = 50, v2 = 50, gold = { { chance = 15, gold = 100 }, { chance = 2, gold = 1000 },
    { chance = 0.10000000149011612, gold = 50000 }, limit = 3000, rest = 10 } },
    "Шанс золота за удар: 15% / 2% / 0,1% | Золото: 100 / 1 000 / 50 000",
    "Chance of gold per hit: 15% / 2% / 0.1% | Gold: 100 / 1 000 / 50 000")
G(2210, "Daughter of the Evening", { v1 = 200, v2 = 0 }, "Окаменение за блок: +200", "Petrification per block: +200")

-- a weapon against the enemies `ru`, `en`, with the stun of its hits, and one with that alone
local function against(id, name, ru, en, stun)
    ru, en = "Урон по " .. ru .. ": +150%", "Damage to " .. en .. ": +150%"
    if stun then ru, en = ru .. " | Оглушение: " .. stun, en .. " | Stun: " .. stun end
    G(id, name, { efficacy = { rate = 150 }, stun = stun }, ru, en)
end
local function stuns(id, name, stun) G(id, name, { stun = stun }, "Оглушение: " .. stun, "Stun: " .. stun) end

against(1100, "Bane of Bones", "скелетам", "skeletons", 100)
against(1104, "Labyrinthus", "минотаврам", "minotaurs", 100)
against(1205, "Ogresbane", "ограм", "ogres")
against(1301, "Eyecrusher", "циклопам", "cyclopes", 200)
against(1303, "Dragon's Flight", "драконам", "dragons", 150)
against(1405, "Peltflayers", "волкам", "wolves")
against(1408, "Bardiche Daggers", "людям", "humanoids")
against(1517, "Goblin Bane", "гоблинам", "goblins")
against(1708, "Darkening Storm", "грифонам", "griffins")
against(1709, "Repeller Bow", "химерам", "chimeras")
against(1803, "Predator", "гарпиям", "harpies")
against(1904, "Metered Catharsis", "людям", "humanoids")
against(1908, "Grianmhar", "драконам", "dragons")
against(2002, "Fool's Prize", "гоблинам", "goblins")
against(2006, "Tail Trimmer", "ящерам", "saurians")
stuns(1101, "Molten Fury", 100)
stuns(1102, "The Exalted", 100)
stuns(1103, "Threaded Cudgel", 100)
stuns(1300, "Steel Urchin", 150)
stuns(1302, "Cinderspine", 150)
stuns(1304, "Black Matter", 150)

-- a piece with the aura of the Lost Rites; ru: what its Russian description calls them, in the row's words; special,
-- v1: a bonus of its own, bonus_ru, bonus_en: its row
local RITES, TRIALS = "забытых обрядах", "Землях испытаний"
local function aura(id, name, rate, ru, special, v1, bonus_ru, bonus_en)
    ru = "Урон по тебе в " .. ru .. ": -" .. rate .. "%"
    local en = "Damage to you in Lost Rites: -" .. rate .. "%"
    if bonus_ru then ru, en = bonus_ru .. " | " .. ru, bonus_en .. " | " .. en end
    G(id, name, { special = special or 0, v1 = v1 or 0, aura = { rate = rate } }, ru, en)
end

aura(10300, "Glory Laurel", 5, RITES)
aura(10301, "Thorns of Agony", 5, RITES)
aura(10302, "Wyrmhorne Helm", 5, TRIALS)
aura(10303, "Horns of Moloch", 5, RITES)
aura(10304, "Ophidian Diadem", 5, RITES)
aura(10305, "Crown of Blades", 5, RITES)
aura(10306, "Azurequill Circlet", 5, RITES)
aura(10307, "Glasrew Galea", 5, TRIALS)
aura(10308, "Canopy of Plenty", 5, TRIALS)
aura(10309, "Geirolul's Helm", 5, RITES)
aura(10310, "Band of Dunscaith", 5, RITES)
aura(10311, "Mystic Eye", 5, RITES)
aura(10313, "Crown of the Mad Sovran", 5, RITES)
-- type 12, the knockdown resistance: the card has it in its own number
aura(10400, "Triumpher's Guerdon", 10, TRIALS, 12, 200)
aura(10401, "Allegoric Plate", 10, RITES)
aura(10402, "Kibisis Coat", 10, RITES)
aura(10403, "Lex Talionis", 10, RITES, 12, 170)
aura(10404, "Catamount Jacket", 10, RITES)
aura(10405, "Wyrmscale Cuirass", 10, RITES)
aura(10406, "Circumventor's Burthen", 10, RITES, 12, 90)
aura(10407, "Eldritch Threnody", 10, TRIALS)
aura(10408, "Dragonscoil Harness", 10, TRIALS)
aura(10410, "Plate of the Mad Sovran", 10, RITES, 1, 200, "Макс. здоровье: +200", "Max health: +200")
aura(10500, "Meteoric Cuisses", 5, RITES)
aura(10501, "Steelsilk Sabatons", 5, TRIALS)
aura(10502, "Sanctified Boots", 5, RITES)
aura(10503, "Wildskirl Breeches", 5, RITES)
aura(10504, "Reaper's Tread", 5, RITES)
aura(10505, "Insidiator's Boots", 5, RITES)
aura(10506, "Pyrolytic Cloth", 5, RITES)
aura(10507, "Greaves of the Mad Sovran", 5, RITES, 2, 90, "Макс. выносливость: +90",
    "Max stamina: +90")
aura(10508, "Padarn's Wrap", 5, RITES)
aura(10509, "Fleetstride Cuisses", 5, RITES)
aura(10510, "Archaic Boots", 5, RITES)
aura(10511, "Staunch Sabatons", 5, RITES)
G(10409, "Sovran's Plate", { special = 3, v1 = 5 }, "Предел веса: +5 кг", "Max carry weight: +5 kg")
G(10512, "Sovran's Greaves", { special = 3, v1 = 5 }, "Предел веса: +5 кг", "Max carry weight: +5 kg")

-- food, potions and extracts, as game/hidden_food.lua gives them; the row of the poison is not there for a character
-- nobody knows
local function C(id, name, raw, ru, en) add("food", id, name, raw, ru, en) end
local POISON = { rate = 0.014999999664723873, every = 180 }
local FULL = { health = 1, stamina = 1, max_health = 1, max_stamina = 1 }

C(1, "Apple", { health = 80, later = { days = 3, heal = 200 } },
    "Здоровье: +80 | Спустя 3 дня: +200",
    "Health: +80 | After 3 days: +200")
C(2, "Ripened Apple", { health = 200, later = { days = 2, heal = 40, poison = 1 } },
    "Здоровье: +200 | Спустя 2 дня: +40 и яд",
    "Health: +200 | After 2 days: +40 and poison")
C(3, "Rotten Apple", { health = 40, poison = POISON }, "Здоровье: +40", "Health: +40")
C(4, "Grapes", { health = 80, later = { days = 3, heal = 200 } },
    "Здоровье: +80 | Спустя 3 дня: +200",
    "Health: +80 | After 3 days: +200")
C(5, "Ripened Grapes", { health = 200, later = { days = 2, heal = 40, poison = 1 } },
    "Здоровье: +200 | Спустя 2 дня: +40 и яд",
    "Health: +200 | After 2 days: +40 and poison")
C(6, "Rotten Grapes", { health = 40, poison = POISON }, "Здоровье: +40", "Health: +40")
C(7, "Quince", { health = 80, later = { days = 3, heal = 200 } },
    "Здоровье: +80 | Спустя 3 дня: +200",
    "Health: +80 | After 3 days: +200")
C(8, "Ripened Quince", { health = 200, later = { days = 2, heal = 40, poison = 1 } },
    "Здоровье: +200 | Спустя 2 дня: +40 и яд",
    "Health: +200 | After 2 days: +40 and poison")
C(9, "Rotten Quince", { health = 40, poison = POISON }, "Здоровье: +40", "Health: +40")
C(10, "Fig", { health = 90, later = { days = 3, heal = 210 } },
    "Здоровье: +90 | Спустя 3 дня: +210",
    "Health: +90 | After 3 days: +210")
C(11, "Ripened Fig", { health = 210, later = { days = 2, heal = 45, poison = 1 } },
    "Здоровье: +210 | Спустя 2 дня: +45 и яд",
    "Health: +210 | After 2 days: +45 and poison")
C(12, "Rotten Fig", { health = 45, poison = POISON }, "Здоровье: +45", "Health: +45")
C(13, "Raspberry", { health = 70, later = { days = 3, heal = 160 } },
    "Здоровье: +70 | Спустя 3 дня: +160",
    "Health: +70 | After 3 days: +160")
C(14, "Ripened Raspberry", { health = 160, later = { days = 2, heal = 35, poison = 1 } },
    "Здоровье: +160 | Спустя 2 дня: +35 и яд",
    "Health: +160 | After 2 days: +35 and poison")
C(15, "Rotten Raspberry", { health = 35, poison = POISON }, "Здоровье: +35", "Health: +35")
C(16, "Cranberry", { health = 70, later = { days = 3, heal = 160 } },
    "Здоровье: +70 | Спустя 3 дня: +160",
    "Health: +70 | After 3 days: +160")
C(17, "Ripened Cranberry", { health = 160, later = { days = 2, heal = 35, poison = 1 } },
    "Здоровье: +160 | Спустя 2 дня: +35 и яд",
    "Health: +160 | After 2 days: +35 and poison")
C(18, "Rotten Cranberry", { health = 35, poison = POISON }, "Здоровье: +35", "Health: +35")
C(19, "Blueberry", { health = 70, later = { days = 3, heal = 160 } },
    "Здоровье: +70 | Спустя 3 дня: +160",
    "Health: +70 | After 3 days: +160")
C(20, "Ripened Blueberry", { health = 160, later = { days = 2, heal = 35, poison = 1 } },
    "Здоровье: +160 | Спустя 2 дня: +35 и яд",
    "Health: +160 | After 2 days: +35 and poison")
C(21, "Rotten Blueberry", { health = 35, poison = POISON }, "Здоровье: +35", "Health: +35")
C(22, "Strawberry", { health = 70, later = { days = 3, heal = 160 } },
    "Здоровье: +70 | Спустя 3 дня: +160",
    "Health: +70 | After 3 days: +160")
C(23, "Ripened Strawberry", { health = 160, later = { days = 2, heal = 35, poison = 1 } },
    "Здоровье: +160 | Спустя 2 дня: +35 и яд",
    "Health: +160 | After 2 days: +35 and poison")
C(24, "Rotten Strawberry", { health = 35, poison = POISON }, "Здоровье: +35", "Health: +35")
C(25, "Scrag of Beast", { health = 110, later = { days = 2, heal = 230 }, meal = 5 },
    "Здоровье: +110 | Спустя 2 дня: +230 | Ужин: атака и защита: +5%",
    "Health: +110 | After 2 days: +230 | Camp meal: attack and defense: +5%")
C(26, "Aged Scrag of Beast", { health = 230, later = { days = 1, heal = 55, poison = 1 }, meal = 10 },
    "Здоровье: +230 | Спустя день: +55 и яд | Ужин: атака и защита: +10%",
    "Health: +230 | After 1 day: +55 and poison | Camp meal: attack and defense: +10%")
C(27, "Rotten Scrag of Beast", { health = 55, poison = POISON, meal = 2 },
    "Здоровье: +55 | Ужин: атака и защита: +2%",
    "Health: +55 | Camp meal: attack and defense: +2%")
C(28, "Beast-Steak", { health = 160, later = { days = 2, heal = 300 }, meal = 10 },
    "Здоровье: +160 | Спустя 2 дня: +300 | Ужин: атака и защита: +10%",
    "Health: +160 | After 2 days: +300 | Camp meal: attack and defense: +10%")
C(29, "Aged Beast-Steak", { health = 300, later = { days = 1, heal = 55, poison = 1 }, meal = 15 },
    "Здоровье: +300 | Спустя день: +55 и яд | Ужин: атака и защита: +15%",
    "Health: +300 | After 1 day: +55 and poison | Camp meal: attack and defense: +15%")
C(30, "Rotten Beast-Steak", { health = 55, poison = POISON, meal = 2 },
    "Здоровье: +55 | Ужин: атака и защита: +2%",
    "Health: +55 | Camp meal: attack and defense: +2%")
C(31, "Shorefish", { health = 110, later = { days = 2, heal = 210 } },
    "Здоровье: +110 | Спустя 2 дня: +210",
    "Health: +110 | After 2 days: +210")
C(32, "Aged Shorefish", { health = 210, later = { days = 1, heal = 55, poison = 1 } },
    "Здоровье: +210 | Спустя день: +55 и яд",
    "Health: +210 | After 1 day: +55 and poison")
C(33, "Rotten Shorefish", { health = 55, poison = POISON }, "Здоровье: +55", "Health: +55")
C(34, "Tideswimmer", { health = 120, later = { days = 2, heal = 230 } },
    "Здоровье: +120 | Спустя 2 дня: +230",
    "Health: +120 | After 2 days: +230")
C(35, "Aged Tideswimmer", { health = 230, later = { days = 1, heal = 55, poison = 1 } },
    "Здоровье: +230 | Спустя день: +55 и яд",
    "Health: +230 | After 1 day: +55 and poison")
C(36, "Rotten Tideswimmer", { health = 55, poison = POISON }, "Здоровье: +55", "Health: +55")
C(37, "Dried Fruit", { health = 250 }, "Здоровье: +250", "Health: +250")
C(38, "Fruit Roborant", { health = 550 }, "Здоровье: +550", "Health: +550")
C(39, "Fine Fruit Roborant", { health = 900 }, "Здоровье: +900", "Health: +900")
C(41, "Dried Meat", { health = 300, meal = 5 },
    "Здоровье: +300 | Ужин: атака и защита: +5%",
    "Health: +300 | Camp meal: attack and defense: +5%")
C(42, "Mincemeat Roborant", { health = 650 }, "Здоровье: +650", "Health: +650")
C(43, "Fine Mincemeat Roborant", { health = 850 }, "Здоровье: +850", "Health: +850")
C(45, "Dried Fish", { health = 270 }, "Здоровье: +270", "Health: +270")
C(46, "Roe Roborant", { health = 600 }, "Здоровье: +600", "Health: +600")
C(47, "Fine Roe Roborant", { health = 800 }, "Здоровье: +800", "Health: +800")
C(49, "Harspud", { stamina = 150, later = { days = 3, heal = 300 } },
    "Выносливость: +150 | Спустя 3 дня: +300",
    "Stamina: +150 | After 3 days: +300")
C(50, "Ripened Harspud", { stamina = 300, later = { days = 2, heal = 70, poison = 1 } },
    "Выносливость: +300 | Спустя 2 дня: +70 и яд",
    "Stamina: +300 | After 2 days: +70 and poison")
C(51, "Rotten Harspud", { stamina = 70, poison = POISON }, "Выносливость: +70", "Stamina: +70")
C(52, "Princess Harspud", { stamina = 200, later = { days = 3, heal = 350 } },
    "Выносливость: +200 | Спустя 3 дня: +350",
    "Stamina: +200 | After 3 days: +350")
C(53, "Ripened Princess Harspud", { stamina = 350, later = { days = 2, heal = 70, poison = 1 } },
    "Выносливость: +350 | Спустя 2 дня: +70 и яд",
    "Stamina: +350 | After 2 days: +70 and poison")
C(54, "Rotten Princess Harspud", { stamina = 70, poison = POISON }, "Выносливость: +70", "Stamina: +70")
C(55, "Dried Spud", { stamina = 400 }, "Выносливость: +400", "Stamina: +400")
C(56, "Harspud Roborant", { stamina = 600 }, "Выносливость: +600", "Stamina: +600")
C(57, "Fine Harspud Roborant", { stamina = 900 }, "Выносливость: +900", "Stamina: +900")
C(67, "Panacea", { health = 1000, stamina = 1000 },
    "Здоровье: +1 000 | Выносливость: +1 000",
    "Health: +1 000 | Stamina: +1 000")
C(70, "Allheal Elixir", { full = FULL },
    "Возврат макс. здоровья: полностью | Возврат макс. выносливости: полностью",
    "Max health restored: in full | Max stamina restored: in full")
C(72, "Stability Extract", { boost = { resist = 75, seconds = 300 } },
    "Стойкость ко всем недугам: +75%, 5 мин",
    "All debilitations: +75%, 5 min")
C(73, "Savagery Extract", { boost = { attack = 20, seconds = 300 } },
    "Вся атака: +20%, 5 мин",
    "All attack: +20%, 5 min")
C(74, "Stoutness Extract", { boost = { defence = 25, seconds = 300 } },
    "Вся защита: +25%, 5 мин",
    "All defense: +25%, 5 min")
C(114, "Exquisite Dried Meat", { health = 400, meal = 10 },
    "Здоровье: +400 | Ужин: атака и защита: +10%",
    "Health: +400 | Camp meal: attack and defense: +10%")
C(115, "Exquisite Dried Fish", { health = 350 }, "Здоровье: +350", "Health: +350")
C(116, "Exquisite Dried Spud", { stamina = 500 }, "Выносливость: +500", "Stamina: +500")
C(184, "Greenwarish", { health = 200 }, "Здоровье: +200", "Health: +200")
C(302, "Rotten Soft-Boiled Egg", { health = 10, poison = POISON, boost = { recovery = -10, seconds = 300 } },
    "Здоровье: +10 | Восстановление выносливости: -10%, 5 мин",
    "Health: +10 | Stamina recovery: -10%, 5 min")
C(350, "Fruit Wine", { boost = { attack = 15, defence = 15, seconds = 180 } },
    "Вся атака: +15%, 3 мин | Вся защита: +15%, 3 мин",
    "All attack: +15%, 3 min | All defense: +15%, 3 min")
C(361, "Newt Liqueur",
    { boost = { attack = 35, defence = 35, seconds = 60 }, after = { recovery = -30, seconds = 300 } },
    "Вся атака: +35%, 1 мин | Вся защита: +35%, 1 мин | Восстановление выносливости потом: -30%, 5 мин",
    "All attack: +35%, 1 min | All defense: +35%, 1 min | Stamina recovery afterwards: -30%, 5 min")
C(453, "Partcrystal", { full = FULL },
    "Здоровье: полностью | Выносливость: полностью | Возврат макс. здоровья: полностью"
        .. " | Возврат макс. выносливости: полностью",
    "Health: in full | Stamina: in full | Max health restored: in full | Max stamina restored: in full")
C(456, "Soldier's Cord", { stamina = 150 }, "Выносливость: +150", "Stamina: +150")
C(457, "Enchanter's Alarm", { stamina = 150 }, "Выносливость: +150", "Stamina: +150")
C(458, "Paladin's Energizer", { stamina = 150 }, "Выносливость: +150", "Stamina: +150")
C(459, "Pesterer's Handbook", { stamina = 150 }, "Выносливость: +150", "Stamina: +150")
C(460, "Legend's Hocus", { stamina = 150 }, "Выносливость: +150", "Stamina: +150")
C(461, "Hunter's Sonnet", { stamina = 150 }, "Выносливость: +150", "Stamina: +150")
C(462, "Champion's Foible", { stamina = 150 }, "Выносливость: +150", "Stamina: +150")
C(463, "Myrddin's Cubicle", { stamina = 150 }, "Выносливость: +150", "Stamina: +150")
C(464, "Conjurer's Jabberings", { stamina = 150 }, "Выносливость: +150", "Stamina: +150")
C(465, "Spellbow's Parabola", { stamina = 150 }, "Выносливость: +150", "Stamina: +150")
C(466, "Theurgist's Rote", { stamina = 150 }, "Выносливость: +150", "Stamina: +150")
C(467, "Grandmother's Path", { stamina = 150 }, "Выносливость: +150", "Stamina: +150")
C(469, "Seeder's Token", { health = 80 }, "Здоровье: +80", "Health: +80")
C(474, "Golden Stove Beetle", { health = 80 }, "Здоровье: +80", "Health: +80")
C(477, "Wooden Wordsmith's Tome", { health = 50, max_health = 50 },
    "Здоровье: +50 | Возврат макс. здоровья: +50",
    "Health: +50 | Max health restored: +50")
C(478, "Surgeon's Tome", { health = 50, max_health = 50 },
    "Здоровье: +50 | Возврат макс. здоровья: +50",
    "Health: +50 | Max health restored: +50")
C(479, "Logician's Tome", { health = 50, max_health = 50 },
    "Здоровье: +50 | Возврат макс. здоровья: +50",
    "Health: +50 | Max health restored: +50")
C(480, "Gawker's Tome", { health = 50, max_health = 50 },
    "Здоровье: +50 | Возврат макс. здоровья: +50",
    "Health: +50 | Max health restored: +50")
C(481, "Forayer's Tome", { health = 50, max_health = 50 },
    "Здоровье: +50 | Возврат макс. здоровья: +50",
    "Health: +50 | Max health restored: +50")
C(482, "Aphony's Tome", { health = 50, max_health = 50 },
    "Здоровье: +50 | Возврат макс. здоровья: +50",
    "Health: +50 | Max health restored: +50")
C(500, "Salubrious Draught", { health = 300 }, "Здоровье: +300", "Health: +300")
C(501, "Nomad's Dried Fruit", { health = 500 }, "Здоровье: +500", "Health: +500")
C(502, "Mighty Roborant", { health = 900, stamina = 250 },
    "Здоровье: +900 | Выносливость: +250",
    "Health: +900 | Stamina: +250")
C(503, "Exquisite Roborant", { health = 1200, stamina = 600 },
    "Здоровье: +1 200 | Выносливость: +600",
    "Health: +1 200 | Stamina: +600")
C(504, "Miracle Roborant", { health = 1500, stamina = 1000 },
    "Здоровье: +1 500 | Выносливость: +1 000",
    "Health: +1 500 | Stamina: +1 000")
C(623, "Liquid Vim", { no_spend = 60 }, "Выносливость не тратится: 1 мин", "Stamina is not spent: 1 min")
C(631, "Dried Hare Meat", { health = 150, meal = 5 },
    "Здоровье: +150 | Ужин: атака и защита: +5%",
    "Health: +150 | Camp meal: attack and defense: +5%")
C(636, "Norgan Partcrystal", { party = 1, cold = { resist = 100, seconds = 180 } },
    "Стойкость к холоду: +100, 3 мин | Кому: всему отряду",
    "Cold resistance: +100, 3 min | Works on: the whole party")
C(666, "Arkanist's Tome", { health = 50, max_health = 50 },
    "Здоровье: +50 | Возврат макс. здоровья: +50",
    "Health: +50 | Max health restored: +50")
C(667, "Orienter's Tome", { health = 50, max_health = 50 },
    "Здоровье: +50 | Возврат макс. здоровья: +50",
    "Health: +50 | Max health restored: +50")
C(668, "Gourdian's Tome", { health = 50, max_health = 50 },
    "Здоровье: +50 | Возврат макс. здоровья: +50",
    "Health: +50 | Max health restored: +50")
C(708, "Vitalic Drench", { stamina = 200, max_stamina = 200 },
    "Выносливость: +200 | Возврат макс. выносливости: +200",
    "Stamina: +200 | Max stamina restored: +200")
C(709, "Fine Vitalic Drench", { stamina = 400, max_stamina = 400 },
    "Выносливость: +400 | Возврат макс. выносливости: +400",
    "Stamina: +400 | Max stamina restored: +400")
C(712, "Winterweed", { health = 200 }, "Здоровье: +200", "Health: +200")
C(729, "Alpine Hare Meat", { health = 50, later = { days = 3, heal = 100 }, meal = 5 },
    "Здоровье: +50 | Спустя 3 дня: +100 | Ужин: атака и защита: +5%",
    "Health: +50 | After 3 days: +100 | Camp meal: attack and defense: +5%")
C(730, "Aged Alpine Hare Meat", { health = 100, later = { days = 2, heal = 25, poison = 1 }, meal = 10 },
    "Здоровье: +100 | Спустя 2 дня: +25 и яд | Ужин: атака и защита: +10%",
    "Health: +100 | After 2 days: +25 and poison | Camp meal: attack and defense: +10%")
C(731, "Rotten Alpine Hare Meat", { health = 25, poison = POISON, meal = 2 },
    "Здоровье: +25 | Ужин: атака и защита: +2%",
    "Health: +25 | Camp meal: attack and defense: +2%")
C(800, "Norgan Salmon", { health = 200, later = { days = 3, heal = 400 } },
    "Здоровье: +200 | Спустя 3 дня: +400",
    "Health: +200 | After 3 days: +400")
C(801, "Boreal Tuber", { stamina = 100, later = { days = 3, heal = 300 } },
    "Выносливость: +100 | Спустя 3 дня: +300",
    "Stamina: +100 | After 3 days: +300")
C(803, "Coldstool", { poison_chance = 25 }, "Шанс отравиться: 25%", "Chance of poison: 25%")
C(804, "Norgan Maple Sap", { health = 200 }, "Здоровье: +200", "Health: +200")
C(806, "Heatstone", { party = 1, cold = { resist = 100, seconds = 180 } },
    "Стойкость к холоду: +100, 3 мин | Кому: всему отряду",
    "Cold resistance: +100, 3 min | Works on: the whole party")
C(966, "Aged Norgan Salmon", { health = 400, later = { days = 2, heal = 50, poison = 1 } },
    "Здоровье: +400 | Спустя 2 дня: +50 и яд",
    "Health: +400 | After 2 days: +50 and poison")
C(967, "Rotten Norgan Salmon", { health = 50, poison = POISON }, "Здоровье: +50", "Health: +50")
C(970, "Ripened Boreal Tuber", { stamina = 300, later = { days = 2, heal = 70, poison = 1 } },
    "Выносливость: +300 | Спустя 2 дня: +70 и яд",
    "Stamina: +300 | After 2 days: +70 and poison")
C(971, "Rotten Boreal Tuber", { stamina = 70, poison = POISON }, "Выносливость: +70", "Stamina: +70")
C(973, "Regeneration Elixir", { health = 40, max_health = 40, party = 1 },
    "Здоровье: +40% | Возврат макс. здоровья: +40%",
    "Health: +40% | Max health restored: +40%")
C(974, "Fungal Cure-All", { health = 200, max_health = 200 },
    "Здоровье: +200 | Возврат макс. здоровья: +200",
    "Health: +200 | Max health restored: +200")

return Fixture
