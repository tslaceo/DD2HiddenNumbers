-- The example the meter shows while the player moves it and no fight goes on (main/move_meter.lua), and all the numbers
-- of the live example beside the settings (ui/example.lua): a fight of its own, counted as any (fight.lua) and turned
-- into the models of the live window and of the summary (view.lua), and the enemies, the player's health and the things
-- its other parts are about. Nothing else ever sees it: not the open fight, nor the history, the journal's session or
-- the damage numbers. The numbers are made up here, once. Pure Lua, no game access.
--
--   ExampleFight.model(party, show, ctx) -> model     as View.live makes it
--     party   the party as game/actors.lua gives it (Actors.party(): the player, then his pawns): their names and
--             vocations are the example's; whoever is missing in it is "Arisen" or "Pawn", so that there are always
--             four. Read only
--     show    the switches of the blocks and rows, as View.live takes them: the example has the player's sections
--     ctx     { i18n, badge } as for the other models; its names are not asked
--   ExampleFight.summary(party, show, ctx) -> model   the same as View.summary makes it: the enemy killed and others
--             with it, so that every block of the summary has something
--   ExampleFight.hits() -> { Number }     four damage numbers (damage_numbers.lua's, new ones each time): one of the
--             player's, a crit, one on a weak point, a pawn's; `at`: { x, y }, where each stands, as shares of the
--             example's room: on the monster's leg in the picture behind it, so far from each other and from the
--             warrior that they do not meet with both of their sizes at 150 %; `age`: how many seconds old it is
--   ExampleFight.BOSS, .ENEMY = { hp, full }          the health of a boss and of an enemy
--   ExampleFight.VITALS                               the player's, as game/player_vitals.lua reads them: a part of the
--             maximum is lost
--   ExampleFight.MEAL                                 a campfire meal as game/meal_time.lua reads it, a part of it over
--   ExampleFight.plate(i18n) -> Plate                 plate_model.lua's of a boss with weak and with strong sides
--   ExampleFight.buildup(t) -> { Row }                game/buildup.lua's rows of him: the poise, a status that builds
--   ExampleFight.hidden(what) -> { Row }              HiddenStatsModel.panel's rows of one thing: "augment", "ring",
--             "gear", "food"
--   ExampleFight.skill(lang) -> { name, cost, rows }  a skill chosen at the guild: its name, and its card as
--             SkillRows.card gives it
--   ExampleFight.camp(lang) -> { Row }                CampModel.rows of a meal at the campfire
local CampModel = require("DD2DamageMeter/camp_model")
local Fight = require("DD2DamageMeter/fight")
local HiddenStatsData = require("DD2DamageMeter/hidden_stats_data")
local HiddenStatsModel = require("DD2DamageMeter/hidden_stats_model")
local Journal = require("DD2DamageMeter/journal")
local PlateModel = require("DD2DamageMeter/plate_model")
local View = require("DD2DamageMeter/view")

local ExampleFight = {}

local LASTED = 84                              -- seconds
local ENEMY_HP = 60000
local DEALT = { 12480, 8604, 5310, 2950 }      -- by the player and his pawns, a blow each
local ALLY, FALL = 1420, 960                   -- by an ally, by a fall of the enemy's own (enough for a row of it)
local HURT, HEALED = 840, 610                  -- one pawn, by the enemy and by another pawn
local JOBS = { 1, 3, 2, 4 }                    -- the vocations of those that cannot be read
-- The summary's fight: the enemy is killed by its last blow, and small ones with it. What the armor took: the damage
-- before it and after it, of a blow on the enemy and of one on the party.
local SMALL_HP, SMALL = 1800, 4
local ENEMY_ARMOR, PARTY_ARMOR = { 100, 62 }, { 100, 45 }

-- The boss's and the player's as the values of the settings' rows have them.
ExampleFight.BOSS = { hp = 12340, full = 18000 }
ExampleFight.ENEMY = { hp = 1260, full = 2400 }
ExampleFight.VITALS = { hp = 1240, hp_max = 1500, hp_full = 1800, sp = 1290, sp_max = 1290, sp_full = 1290 }
ExampleFight.MEAL = { left = 1080, gone = 0.4, picture = 37 }

-- The boss: fire works best on him and ice worst, a blow best and a slash worst, his head takes twice as much.
local BOSS_ID, BOSS_BODY = "example", { Slash = 0.4, Blow = 1.2, Shoot = 0.8, Fire = 1.2, Ice = 0.4, Thunder = 0.8,
    Light = 0.8, Magic = 0.8 }
local BOSS_IMMUNE = { Sleep = true, Freeze = true }

-- What the game has of the things whose hidden numbers are shown: Stasis, the Ring of Inversion, the Plate of the Mad
-- Sovran, a Beast-Steak.
local THINGS = {
    augment = { HiddenStatsData.augment("Job06_01"), { v1 = 75, v2 = 90 } },
    ring = { HiddenStatsData.ring(10208), { special = 34, v1 = 50, v2 = 100, v3 = 0, fields = {} } },
    gear = { HiddenStatsData.gear(10410),
        { special = 1, v1 = 200, v2 = 0, v3 = 0, fields = {}, aura = { rate = 10 } } },
    food = { HiddenStatsData.food(28), { health = 160, later = { days = 2, heal = 300 }, meal = 10 } },
}
-- Thundermine at the guild.
local SKILL = {
    ru = { name = "Раскат грома", cost = "300 выносливости",
        rows = { { name = "Рассеется через", value = "30 с или 9 атак" } } },
    en = { name = "Thundermine", cost = "300 Stamina",
        rows = { { name = "Dissipates after", value = "30 s or 9 attacks" } } },
}
-- A Beast-Steak at the campfire. The game's own words in that window, which the numbers stand beside.
local CAMP = { attack = 10, defence = 10, stamina = 10, max_health = 0 }
local CAMP_SECONDS = 1440
local CAMP_WORDS = {
    ru = { attack = "Сила", defence = "Защита", stamina = "Выносливость" },
    en = { attack = "Strength", defence = "Defense", stamina = "Stamina" },
}

-- The i-th of the four, an actor of the example's own: `real` is his in the game.
local function member(real, i, i18n)
    local kind = i == 1 and "player" or "pawn"
    local actor = { key = "example" .. i, kind = kind, order = i - 1 }
    if type(real) == "table" and real.kind == kind then
        actor.name, actor.job = real.name, real.job
    else
        actor.name, actor.job = i18n.t(i == 1 and "arisen" or "pawn"), JOBS[i]
    end
    return actor
end

-- The fight itself; `whole` (the summary's): the enemy falls and others with it, and the armor is told.
local function fought(party, i18n, whole)
    local members = {}
    for i = 1, #DEALT do members[i] = member(party[i], i, i18n) end
    local enemy = { key = "example enemy", kind = "enemy", max_hp = ENEMY_HP }
    local ally = { key = "example ally", kind = "ally", name = i18n.t("example_ally") }
    local fight, hp = Fight.new(0), ENEMY_HP
    local function blow(attacker, amount, own, t)
        fight:add_hit({ t = t or 1, attacker = attacker, victim = enemy, own = own, final = amount, hp0 = hp,
            hp1 = hp - amount, before = whole and ENEMY_ARMOR[1] or nil, after = whole and ENEMY_ARMOR[2] or nil })
        hp = hp - amount
    end
    for i, amount in ipairs(DEALT) do blow(members[i], amount) end
    blow(ally, ALLY)
    blow(nil, FALL, "self")
    fight:add_hit({ t = 1, attacker = enemy, victim = members[2], final = HURT, hp0 = 2000, hp1 = 2000 - HURT,
        before = whole and PARTY_ARMOR[1] or nil, after = whole and PARTY_ARMOR[2] or nil })
    fight:add_heal({ t = 1, target = members[2], healer = members[3], amount = HEALED, effective = HEALED,
        source = { kind = "skill" } })
    if not whole then return fight:snapshot(LASTED) end
    for i = 1, SMALL do
        local small = { key = "example small " .. i, kind = "enemy", base_id = "example small", max_hp = SMALL_HP }
        fight:add_hit({ t = 1, attacker = members[i], victim = small, final = SMALL_HP, hp0 = SMALL_HP, hp1 = 0 })
    end
    blow(members[1], hp, nil, LASTED)
    return fight:snapshot(LASTED)
end

local function models_ctx(ctx)
    local i18n = ctx.i18n
    return { names = { enemy = function() return i18n.t("example_enemy") end }, i18n = i18n, badge = ctx.badge }
end

function ExampleFight.model(party, show, ctx)
    local model = View.live(fought(party, ctx.i18n), LASTED, models_ctx(ctx), show)
    model.header.title = ctx.i18n.t("example_title")
    return model
end

function ExampleFight.summary(party, show, ctx)
    return View.summary(fought(party, ctx.i18n, true), models_ctx(ctx), show)
end

function ExampleFight.hits()
    return {
        { at = { 0.47, 0.66 }, age = 0.5, amount = 86, kind = "player", job = JOBS[1] },
        { at = { 0.475, 0.17 }, age = 0.45, amount = 142, kind = "pawn", job = JOBS[2] },
        { at = { 0.57, 0.488 }, age = 0.4, amount = 1208, kind = "player", job = JOBS[1], crit = true },
        { at = { 0.58, 0.316 }, age = 0.35, amount = 257, kind = "pawn", job = JOBS[3], weak = true },
    }
end

function ExampleFight.plate(i18n)
    local head, enabled = {}, 0
    for jt, mult in pairs(BOSS_BODY) do head[jt] = 2 * mult end
    for _, s in ipairs(Journal.STATUSES) do
        if not BOSS_IMMUNE[s.name] then enabled = enabled | s.bit end
    end
    return PlateModel.new():build(1, { { chara_id = BOSS_ID, name = i18n.t("example_enemy"), count = 1,
        enabled = enabled, table = { chara_id = BOSS_ID, state = "Normal", body = BOSS_BODY,
            parts = { { kind = "head", mult = head } }, weak = { { part = "head", mult = head } } } } },
        { phys = "Blow" }, BOSS_ID)
end

function ExampleFight.buildup(t)
    return {
        { id = "lean", name = "lean", value = 1800, max = 5000, hits = 7, at = t },
        { id = 5, name = "FireSpread", value = 3150, max = 5000, hits = 4, at = t },
    }
end

function ExampleFight.hidden(what)
    local panel = HiddenStatsModel.panel(THINGS[what][1], THINGS[what][2])
    return panel and panel.rows or {}
end

function ExampleFight.skill(lang) return SKILL[lang] or SKILL.en end

function ExampleFight.camp(lang)
    local none = { attack = 0, defence = 0, stamina = 0, max_health = 0 }
    return CampModel.rows({ usual = none, set = CAMP, seconds = CAMP_SECONDS,
        words = CAMP_WORDS[lang] or CAMP_WORDS.en })
end

return ExampleFight
