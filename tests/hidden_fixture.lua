-- Every augment and ring of the hidden-stats panel with the numbers the game has for it (version 4.2.0.0) and the rows
-- the panel shows for them, for the tests of the model, of the drawing and of RINGS.md.
--
--   Fixture.LIST = { { kind = "augment" | "ring", id, name (English, as in RINGS.md), raw(lang) -> the record
--     game/hidden_stats.lua gives, ru, en, useful } }
--     ru, en: the rows as Fixture.text writes them, for a character nobody knows (Fixture.UNKNOWN); useful: the word
--     of the last row ("early" | "whole" | "late"), or nil. An entry without rows (a silent one) has neither.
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
    if item.kind == "augment" then return Data.augment(item.id) end
    return Data.ring(item.id)
end

function Fixture.text(panel)
    if panel == nil then return "nil" end
    local out = {}
    for _, r in ipairs(panel.rows) do out[#out + 1] = r.text or r.name .. ": " .. r.value end
    return table.concat(out, " | ")
end

local by_id = {}
function Fixture.of(id) return by_id[id] end

local function add(kind, id, name, raw, ru, en, useful)
    local item = { kind = kind, id = id, name = name, ru = ru, en = en, useful = useful,
        raw = type(raw) == "function" and raw or function() return raw end }
    Fixture.LIST[#Fixture.LIST + 1], by_id[id] = item, item
end

local function A(id, name, v1, v2, ru, en, useful) add("augment", id, name, { v1 = v1, v2 = v2 }, ru, en, useful) end

-- augments
A("Job01_00", "Provocation", 2, 0, "Угроза: +100%", "Threat: +100%")
A("Job01_01", "Mettle", 45, 30, "Физ. защита: +45 и +30%", "Defense: +45 and +30%", "whole")
A("Job01_02", "Thew", 10, 0, "Предел веса: +10 кг", "Max carry weight: +10 kg", "whole")
A("Job01_03", "Dominion", 2, 2, "Удержание поднятого: +2 с | Удержание прижатого: +2 с",
    "Holding one lifted: +2 s | Holding one pinned: +2 s")
A("Job01_04", "Diligence", 0.3, 1, "Подъём после падения: -0,3 с | Ползание: -1 с",
    "Getting up after a fall: -0.3 s | Crawling: -1 s")
A("Job02_00", "Ambuscade", 0.1, 0, "Урон: +10%", "Damage: +10%")
A("Job02_01", "Endurance", 150, 0, "Макс. выносливость: +150", "Max stamina: +150", "whole")
A("Job02_02", "Radiance", 0.66, 2, "Расход масла: -34% | Свет: ×2", "Oil use: -34% | Light: ×2")
A("Job02_03", "Lethality", 0.05, 0, "Урон по уязвимым местам: +5%", "Damage to weak points: +5%", "whole")
A("Job02_04", "Avidity", 1.1, 1.1, "Скорость на скалах: +10% | Скорость на враге: +10%",
    "Speed on ledges: +10% | Speed on an enemy: +10%")
A("Job03_00", "Apotropaism", 45, 30, "Маг. защита: +45 и +30%", "Magick defense: +45 and +30%", "whole")
A("Job03_01", "Beatitude", 10, 0, "Лечение: +10%", "Healing: +10%", "whole")
A("Job03_02", "Intervention", 0.7, 0, "Длительность недугов: -30%", "Duration of debilitations: -30%")
A("Job03_03", "Perpetuation", 1.2, 0, "Длительность: +20%", "Duration: +20%")
A("Job03_04", "Exaltation", 0.1, 0, "Скорость восстановления: +10%", "Recovery speed: +10%", "whole")
A("Job04_00", "Subtlety", 0.85, 0, "Угроза: -15%", "Threat: -15%")
A("Job04_01", "Gratification", 4, 0, "Здоровье за добивание: +4%", "Health per finishing blow: +4%")
A("Job04_02", "Poise", 0.8, 0, "Расход выносливости: -20%", "Stamina use: -20%")
A("Job04_03", "Vigor", 0.85, 0, "Расход выносливости: -15%", "Stamina use: -15%")
A("Job04_04", "Verve", 30, 0, "Сила: +30", "Strength: +30", "early")
A("Job05_00", "Vitality", 200, 0, "Макс. здоровье: +200", "Max health: +200", "whole")
A("Job05_01", "Impact", 1.5, 0, "Сила толчка и тяги: +50%", "Push and pull power: +50%")
A("Job05_02", "Pertinacity", 30, 0, "Пробивание блока: +30%", "Guard breaking: +30%")
A("Job05_03", "Dominance", 15, 0, "Сбивание с ног: +15%", "Knockdown power: +15%")
A("Job05_04", "Intrepidity", 0.95, 0, "Потеря макс. здоровья: -5%", "Loss of max health: -5%")
A("Job06_00", "Asperity", 20, 0, "Накопление недугов: +20%", "Debilitation buildup: +20%")
A("Job06_01", "Stasis", 75, 90, "Порча: -25% | Порча головы медузы: -10%",
    "Spoiling: -25% | Spoiling of a Medusa head: -10%")
A("Job06_02", "Constancy", 30, 0, "Сопротивление: +30%", "Resistance: +30%")
A("Job06_03", "Catalysis", 5, 0, "Урон стихией: +5%", "Elemental damage: +5%", "whole")
A("Job06_04", "Sagacity", 30, 0, "Магия: +30", "Magick: +30", "early")
A("Job07_00", "Conveyance", 1.1, 0, "Скорость с грузом: +10%", "Speed with a load: +10%")
A("Job07_01", "Opulence", 1.05, 0, "Золото из мешочков: +5%", "Gold from pouches: +5%")
A("Job07_02", "Polarity", 0, 5, "Сила днём: +5% | Магия ночью: +5%", "Strength by day: +5% | Magick at night: +5%")
A("Job07_03", "Refulgence", 1.05, 0, "Кристаллы Разлома: +5%", "Rift Crystals: +5%")
A("Job07_04", "Athleticism", 0.9, 0, "Расход выносливости: -10%", "Stamina use: -10%")
A("Job08_00", "Sustainment", 30, 0, "Защита пешек: +30", "Defense of the pawns: +30", "early")
A("Job08_01", "Voracity", 10, 0, "Выносливость за добивание: +10%", "Stamina per finishing blow: +10%")
A("Job08_02", "Prolificity", 1.2, 0, "Добыча: +1 на 100 врагов", "Loot: +1 in 100 enemies")
A("Job08_03", "Ascendancy", 30, 0, "Сила и магия пешек: +30", "Pawns' strength and magick: +30", "early")
A("Job08_04", "Amelioration", 1, 0, "Подъём пешки: -1 с", "Reviving a pawn: -1 s")
A("Job09_00", "Detection", 1.5, 0, "Дальность: 60 м", "Range: 60 m")
A("Job09_01", "Enlightenment", 15, 0, "Шанс на +1 изделие: 15%", "Chance of +1 item: 15%")
A("Job09_02", "Fugacity", 0.35, 0, "Шанс нападения: -65%", "Chance of an ambush: -65%")
A("Job09_03", "Obfuscation", 0.85, 0, "Зрение врагов: -15%", "Enemy sight: -15%")
A("Job09_04", "Allure", 1.1, 0, "Рост симпатии: +10%", "Affinity gain: +10%")
A("Job10_00", "Zeal", 0.95, 0, "Расход выносливости: -5%", "Stamina use: -5%", "whole")
A("Job10_01", "Dynamism", 1, 0, "Ступень веса: -1", "Weight class: -1")
A("Job10_02", "Advertence", 0, 0)
add("augment", "Job10_03", "Fortuity", { additional = { cash = 50, meat = 20, cash_min = 100, cash_max = 10000 } },
    "Шанс золота / мяса: 50% / 20%", "Chance of gold / meat: 50% / 20%")
A("Job10_04", "Lupinity", 0.4, 0, "Расход выносливости: -60%", "Stamina use: -60%")
A("Job10_05", "Generosity", 10, 0.3, "Доля для пешек: 30% | Расстояние: 10 м", "Pawns' share: 30% | Distance: 10 m")
A("Job10_06", "Proficiency", 0.85, 0, "Расход выносливости: -15%", "Stamina use: -15%", "whole")

-- rings
local function ring_raw(o)
    local r = { special = 0, v1 = 0, v2 = 0, v3 = 0, fields = {} }
    for k, v in pairs(o) do r[k] = v end
    return r
end
local function R(id, name, special, v1, v2, v3, ru, en, useful)
    add("ring", id, name, ring_raw({ special = special, v1 = v1, v2 = v2, v3 = v3 }), ru, en, useful)
end
local function F(id, name, fields, ru, en, useful) add("ring", id, name, ring_raw({ fields = fields }), ru, en, useful) end
local function O(id, name, o, ru, en, useful) add("ring", id, name, ring_raw(o), ru, en, useful) end

R(3501, "Ring of Exultation", 1, 100, 0, 0, "Макс. здоровье: +100", "Max health: +100", "early")
R(3502, "Ring of Acclamation", 1, 200, 0, 0, "Макс. здоровье: +200", "Max health: +200", "whole")
R(3503, "Ring of Tenacity", 2, 90, 0, 0, "Макс. выносливость: +90", "Max stamina: +90", "whole")
R(3504, "Ring of Momentum", 2, 150, 0, 0, "Макс. выносливость: +150", "Max stamina: +150", "whole")
R(3505, "Ring of Accrual", 3, 5, 0, 0, "Предел веса: +5 кг", "Max carry weight: +5 kg", "whole")
R(3506, "Ring of Profusion", 3, 10, 0, 0, "Предел веса: +10 кг", "Max carry weight: +10 kg", "whole")
R(3507, "Ring of Triumph", 4, 100, 100, 5, "Макс. здоровье: +100 | Макс. выносливость: +100 | Предел веса: +5 кг",
    "Max health: +100 | Max stamina: +100 | Max carry weight: +5 kg", "whole")
R(3508, "Ring of Aggression", 5, 30, 0, 0, "Сила: +30", "Strength: +30", "early")
F(3509, "Ring of Resiliency", { PhysicalDefence = 50 }, "Физ. защита: +50", "Defense: +50", "early")
R(3510, "Ring of Percipience", 6, 30, 0, 0, "Магия: +30", "Magick: +30", "early")
F(3511, "Ring of Conservation", { MagicDefence = 50 }, "Маг. защита: +50", "Magick defense: +50", "early")
F(3512, "Ring of Deflection", { SlashDefenceRate = 15 }, "Рубящий урон по тебе: -15%", "Slash damage to you: -15%",
    "whole")
F(3513, "Ring of Indifference", { StrikeDefenceRate = 15 }, "Дробящий урон по тебе: -15%",
    "Blunt damage to you: -15%", "whole")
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
R(3530, "Ring of Ambition", 7, 50, 0, 0, "Опыт с врагов: +50%", "Experience: +50%", "early")
R(3531, "Ring of Endeavor", 8, 50, 0, 0, "Дисциплина с врагов: +50%", "Discipline: +50%", "early")
R(3532, "Ring of Regeneration", 9, 50, 0, 0, "Здоровье за победу: +50", "Health per kill: +50", "early")
R(3533, "Ring of Articulacy", 10, 15, 0, 0, "Чтение заклинаний: +15%", "Casting speed: +15%", "whole")
R(3534, "Ring of Recitation", 11, 25, 20, 0, "Чтение заклинаний: +25% | Макс. здоровье: -20%",
    "Casting speed: +25% | Max health: -20%", "whole")
R(3535, "Ring of Resolution", 12, 100, 0, 0, "Сопротивление сбиванию: +100", "Knockdown resistance: +100")
R(3536, "Ring of Grit", 13, 25, 0, 0, "Расход на блок щитом: -25%", "Stamina per shield block: -25%")
R(3537, "Ring of Requital", 14, 15, 10, 0, "Вся атака после парирования: +15%, 10 с",
    "All attack after a parry: +15%, 10 s")
O(3538, "Ring of Brawn", { special = 15, curve = { top = 20, steps = { { y = 20, to = 10 }, { y = 10, to = 20 } } } },
    "Сила при грузе до 10: +20% | Сила при грузе до 20: +10%",
    "Strength with a load up to 10: +20% | Strength with a load up to 20: +10%")
R(3539, "Ring of Benevolence", 16, 25, 3, 0, "Порог здоровья: 25% | Лечение в секунду: 3%",
    "At health up to: 25% | Healing per second: 3%")
R(3540, "Ring of Recompense", 17, 25, 100, 0, "Порог здоровья: 25% | Сила: +100%",
    "At health up to: 25% | Strength: +100%")
R(3541, "Ring of Predominance", 18, 100, 10, 0, "Сила при полном здоровье: +100%", "Strength at full health: +100%")
R(3543, "Ring of Disfavor", 20, 1, 0, 0, "Угроза врагов: до +8 каждую 1 с | Расстояние: 20 м",
    "Enemies' threat: up to +8 every 1 s | Distance: 20 m")
R(3544, "Ring of Quickening", 21, 10, 0, 0, "Восстановление выносливости: +10%", "Stamina recovery: +10%", "whole")
R(3545, "Ring of Vehemence", 22, 100, 0, 0, "Сбивание с ног: +100", "Knockdown power: +100")
O(3548, "Ring of Proximity", { special = 23,
    curve = { top = 30, steps = { { y = 30, to = 5 }, { y = 20, to = 10 }, { y = 10, to = 15 } } } },
    "Выстрел до 5: +30% | Выстрел до 10: +20% | Выстрел до 15: +10%",
    "Shot within 5: +30% | Shot within 10: +20% | Shot within 15: +10%")
R(3549, "Ring of Gallantry", 24, 25, 25, 0, "Урон по тебе спереди: -25% | Урон по тебе сзади: +25%",
    "Damage to you from the front: -25% | Damage to you from behind: +25%")
R(3550, "Ring of Skullduggery", 25, 20, 0, 0, "Урон в спину: +20%", "Damage from behind: +20%")
R(3551, "Ring of Reassurance", 26, 50, 20, 0, "Защита поднятой пешки: +50%, 20 с",
    "Defense of a revived pawn: +50%, 20 s")
R(3552, "Ring of Amplification", 27, 10, 0, 0, "Лечение предметами: +10%", "Healing from items: +10%", "whole")
R(3553, "Turquoise Ring", 28, 0, 0, 0)
R(3554, "Ring of Derision", 29, 0, 0, 0, "Урон любого удара: 1", "Damage of any hit: 1")
R(3555, "Eternal Bond", 30, 10, 0, 0, "Рост симпатии: +10%", "Affinity gain: +10%")
F(8600, "Ring of Assurance", { PhysicalDefence = 10, MagicDefence = 10 }, "Физ. защита: +10 | Маг. защита: +10",
    "Defense: +10 | Magick defense: +10", "early")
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
    "Max health: +100% | Max stamina: -50%", "whole")
R(10209, "Ring of Reversal", 35, 120, 0, 0, "Здоровье в бою: -120 в секунду", "Health in battle: -120 per second",
    "late")
R(10210, "Ring of Nocturnality", 36, 5, 10, 0, "Здоровье днём: -5 в секунду | Здоровье ночью: +10 в секунду",
    "Health by day: -5 per second | Health at night: +10 per second", "early")
R(10211, "Ring of Cunicular Curiosity", 37, 20, 0, 0, "Шанс на кроликов: 20%", "Chance of rabbits: 20%")
R(10212, "Ring of Master", 38, 0, 0, 0, "Своя пешка: встаёт сразу | Наёмная: вдвое быстрее",
    "Your pawn: up at once | A hired one: twice as fast")
R(10213, "Ring of Rearrival", 39, 0, 0, 0)
O(10214, "Ring of Audacity", { special = 40, always = { per_sec = 120, cool = 1.0, cool_dodge = 0.3 } },
    "Здоровье без попаданий: -120 в секунду | Пауза за попадание: 1 с",
    "Health while you miss: -120 per second | Pause per hit: 1 s", "late")
R(10215, "Ring of Enervation", 41, 20, 0, 0, "Возврат выносливости: 20%", "Stamina returned: 20%", "whole")
R(10216, "Ring of Serenity", 42, 20, 0, 0, "Восстановление без пешек: +20%", "Recovery without pawns: +20%")
R(10217, "Ring of Soliloquy", 43, 20, 0, 0, "Чтение без пешек: +20%", "Casting without pawns: +20%")
R(10218, "Ring of Offense", 44, 20, 0, 0, "Сила без пешек: +20%", "Strength without pawns: +20%")
R(10219, "Ring of Spellcraft", 45, 20, 0, 0, "Магия без пешек: +20%", "Magick without pawns: +20%")
R(10220, "Ring of Sprinting", 46, 20, 0, 0, "Расход на рывок без пешек: -20%", "Sprint stamina without pawns: -20%")
R(10221, "Ring of Preservation", 47, 20, 0, 0, "Вся защита без пешек: +20%", "All defense without pawns: +20%")
R(10222, "Ring of Avarice", 48, 100, 33, 0, "Золото с врагов: +100% | Опыт: -33%",
    "Gold from enemies: +100% | Experience: -33%")

local function drop(id, name, rate_up, count_up, defeat, chance, useful)
    local ru, en = "Редкая добыча: 5% → " .. chance:gsub("%.", ",") .. "%", "Rarest loot: 5% → " .. chance .. "%"
    if count_up > 0 then
        ru, en = ru .. " | Попыток добычи: +" .. count_up, en .. " | Extra loot tries: +" .. count_up
    end
    if defeat > 0 then
        ru, en = ru .. " | Побед над Сатанакией: " .. defeat, en .. " | Wins over Satanakia: " .. defeat
    end
    O(id, name, { special = 49, drop = { rate_up = rate_up, count_up = count_up, defeat = defeat } }, ru, en, useful)
end
drop(10223, "Ring of Virtue", 8, 0, 0, "5.4")
R(10224, "Ring of Brawling", 50, 50, 0, 0, "Сила голыми руками: +50%", "Bare-handed strength: +50%")
R(10225, "Ring of Toppling", 51, 100, 0, 0, "Сбивание голыми руками: +100%", "Bare-handed knockdown: +100%")
R(10226, "Ring of Evasion", 52, 0, 0, 0)
bane(10227, "Ring of Demonsbane", 53, 20, 1, { "Барбатос" }, { "Barbatos" })
R(10228, "Ring of Gliding", 54, 7, 5, 0, "Прыжок по ветру: до +7% | Бросок по ветру: до +5%",
    "Jump with the wind: up to +7% | Throw with the wind: up to +5%")
R(10229, "Ring of Contingency", 55, 5, 0, 0, "Остаётся здоровья: 1 | Неуязвимость: 5 с",
    "Health left: 1 | Invulnerable: 5 s")
R(10230, "Ring of Levity", 56, 0, 0, 0, "Ступень веса: -1", "Weight class: -1", "whole")
O(10231, "Ring of Plunderage", { special = 57, pickpocket = { base = 1.5, factor = 1 } },
    "Шанс реликвии за удар: 1,5%", "Relic chance per hit: 1.5%")
O(10232, "Ring of Rejuvenescence", { special = 58, rejuv = { factor = 20, cap = 150 } },
    "Выносливость за удар: сила приёма × 20 | За серию не больше: 150",
    "Stamina per hit: power × 20 | Per combo at most: 150")
F(10233, "Ring of Clarity", { FaintResist = 100 }, "Стойкость к обмороку: +100%", "Fainting resistance: +100%")
drop(10234, "Ring of Wicked Appetite", 12, 0, 1, "5.6")
drop(10235, "Ring of Wicked Fare", 12, 1, 3, "5.6")
drop(10236, "Ring of Wicked Feed", 25, 2, 6, "6.2")
drop(10237, "Ring of Wicked Feast", 35, 3, 15, "6.6", "late")
drop(10238, "Ring of Wicked Glut", 50, 4, 50, "7.3", "late")
drop(10239, "Ring of Wicked Gore", 100, 5, 100, "9.5", "late")
R(10240, "Ring of Myrmidon", 59, 0, 0, 0, "Своя пешка: встаёт сразу | Наёмная: вдвое быстрее",
    "Your pawn: up at once | A hired one: twice as fast")

return Fixture
