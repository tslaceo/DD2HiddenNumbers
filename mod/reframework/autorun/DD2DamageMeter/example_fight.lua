-- The example the meter shows while the player moves it and no fight goes on (main/move_meter.lua): a fight of its own,
-- counted as any (fight.lua) and turned into the live window's model (view.lua), that nothing else ever sees: not the
-- open fight, nor the history, the journal's session or the damage numbers. Pure Lua, no game access.
--
--   ExampleFight.model(party, show, ctx) -> model     as View.live makes it
--     party   the party as game/actors.lua gives it (Actors.party(): the player, then his pawns): their names and
--             vocations are the example's; whoever is missing in it is "Arisen" or "Pawn", so that there are always
--             four. Read only
--     show    the switches of the blocks and rows, as View.live takes them: the example has the player's sections
--     ctx     { i18n, badge } as for the other models; its names are not asked
local Fight = require("DD2DamageMeter/fight")
local View = require("DD2DamageMeter/view")

local ExampleFight = {}

local LASTED = 84                              -- seconds
local ENEMY_HP = 60000
local DEALT = { 12480, 8604, 5310, 2950 }      -- by the player and his pawns, a blow each
local ALLY, FALL = 1420, 380                   -- by an ally, by a fall of the enemy's own
local HURT, HEALED = 840, 610                  -- one pawn, by the enemy and by another pawn
local JOBS = { 1, 3, 2, 4 }                    -- the vocations of those that cannot be read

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

function ExampleFight.model(party, show, ctx)
    local i18n, members = ctx.i18n, {}
    for i = 1, #DEALT do members[i] = member(party[i], i, i18n) end
    local enemy = { key = "example enemy", kind = "enemy", max_hp = ENEMY_HP }
    local ally = { key = "example ally", kind = "ally", name = i18n.t("example_ally") }
    local fight, hp = Fight.new(0), ENEMY_HP
    local function blow(attacker, amount, own)
        fight:add_hit({ t = 1, attacker = attacker, victim = enemy, own = own, final = amount, hp0 = hp,
            hp1 = hp - amount })
        hp = hp - amount
    end
    for i, amount in ipairs(DEALT) do blow(members[i], amount) end
    blow(ally, ALLY)
    blow(nil, FALL, "self")
    fight:add_hit({ t = 1, attacker = enemy, victim = members[2], final = HURT, hp0 = 2000, hp1 = 2000 - HURT })
    fight:add_heal({ t = 1, target = members[2], healer = members[3], amount = HEALED, effective = HEALED,
        source = { kind = "skill" } })
    local names = { enemy = function() return i18n.t("example_enemy") end }
    local model = View.live(fight:snapshot(LASTED), LASTED, { names = names, i18n = i18n, badge = ctx.badge }, show)
    model.header.title = i18n.t("example_title")
    return model
end

return ExampleFight
