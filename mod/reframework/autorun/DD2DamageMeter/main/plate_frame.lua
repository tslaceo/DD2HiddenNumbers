-- The enemy plate's frame, a part of the entry file (DD2DamageMeter.lua, whose header tells what the plate shows and
-- when): the kinds near the player, the plate's model built for them (plate_model.lua) and drawn (ui/enemy_plate.lua),
-- the player's hits fed to that model, the kinds in sight met by the debug collector, and with `debug` on the plate's
-- cost. With the setting `enemy_info` at "signs" the same model is built for the boss of the boss bar alone and not
-- drawn: its row says what the signs under the bar show (main/bars_frame.lua). The functions work on the entry
-- file's state S and settings, and what they keep is kept in S (S.plate, S.plate_view, S.plate_cost), as when they were
-- in that file.
--
--   PlateFrame.init(env)   at each load of the entry file, before anything else here is called. env = { S, settings,
--     ctx (the views': the names), log_line, collecting, collector_meet (the entry file's: main/debug_log.lua's),
--     player_character (the entry file's: the player's character now, or nil) }. Makes the model anew, starts what the
--     plate shows and its cost afresh, and forgets the kinds in sight.
--   PlateFrame.view() -> { plate, buildup, model, status, signs, crowd }   what the settings ask for of the enemies
--     (view below); one table, filled anew by each call
--   PlateFrame.boss_row() -> Row | nil   the boss's row of the model's last build (boss_row below)
--   PlateFrame.in_sight() -> list | nil   the kinds in sight that this frame's plate build listed (in_sight below)
--   PlateFrame.forget_plate(), PlateFrame.log_plate_cost(), PlateFrame.feed_plate(h),
--   PlateFrame.measured_plate_frame(t, bars, boss), PlateFrame.meet_in_sight(t)   below
local actors = require("DD2DamageMeter/game/actors")
local enemies = require("DD2DamageMeter/game/enemies")
local EnemyTable = require("DD2DamageMeter/game/enemy_table")
local Safe = require("DD2DamageMeter/game/safe")
local Weapon = require("DD2DamageMeter/game/weapon")
local Ledger = require("DD2DamageMeter/ledger")
local PlateModel = require("DD2DamageMeter/plate_model")
local View = require("DD2DamageMeter/view")
local EnemyPlate = require("DD2DamageMeter/ui/enemy_plate")
local draw_failed = require("DD2DamageMeter/main/draw_failed")

local PlateFrame = {}

local PLATE_EVERY = 0.1          -- seconds between two builds of the enemy plate (each build looks its kinds up)
local PLATE_LINGER = 3           -- seconds the enemy plate stays after the last fight or hostile bar, and keeps the
                                 -- last kinds it listed while it lists none
local PLATE_DATA_EVERY = 1       -- seconds between two of the plate's tries at a kind's enemy data from a character:
                                 -- a failed one spends one of the 3 game/enemies.lua gives a CharaID, the hits' too

-- The entry file's, set by PlateFrame.init: its state, its settings, the ctx of the views, its debug.log line, its
-- debug collector's switch and meet, and its read of the player's character.
local S, settings, ctx, log_line, collecting, collector_meet, player_character

-- What the settings ask for of the enemies in a fight. With `enemy_info` "full" plate and buildup, the enemy plate and
-- the buildup bars, each by its own switch; with "signs" signs, the row under the boss bar, when one of its three is
-- on: model, the weak and the resist ones (the plate's model is needed for them), and status; with "off" none.
-- crowd: the model is built for every kind near the player, for the plate, or beside the signs for the debug collector,
-- which meets the kinds in sight through it; else for the boss alone.
local VIEW = {}
local function view()
    local v, V = settings.values, VIEW
    local full = v.enemy_info == "full"
    local signs = not full and v.enemy_info ~= "off"
    V.plate, V.buildup = full and v.enemy_plate, full and v.buildup_bars
    V.model = signs and (v.signs_weak ~= false or v.signs_resist ~= false)
    V.status = signs and v.signs_status ~= false
    V.signs = V.model or V.status
    V.crowd = V.plate or V.model and collecting()
    return V
end

-- What the enemy plate shows (plate_frame); forget_plate starts it afresh. near_at: the last time a fight was open or a
-- hostile bar drawn; order: each kind's (CharaID's) place by when it was first seen since the plate appeared, seen: the
-- kinds counted so far; plate: the model's last build, the one drawn (nil: none), built_at: its time, listed_at: the
-- last build that listed a kind; boss: the Actor of the boss bar's boss at the last build that read the bar, boss_at:
-- the last frame the bar was read (the boss held EnemyPlate.HOLD s after, plate_kinds); data_at: each kind's last try
-- at its enemy data from a character (plate_build).
local function forget_plate()
    S.plate_view = { order = {}, seen = 0, data_at = {} }
end

-- "plate frames=812 builds=81 avg=0.042ms max=1.300ms": the frames the enemy plate was shown since the last such line,
-- the builds among them, and plate_frame's average and largest time by os.clock; measured only with `debug` on (see
-- measured_plate_frame), written after each fight's line, none when it was not shown.
local function log_plate_cost()
    local c = S.plate_cost
    if c.frames == 0 then return end
    log_line(string.format("plate frames=%d builds=%d avg=%.3fms max=%.3fms", c.frames, c.builds, c.ms / c.frames,
        c.max))
    S.plate_cost = { frames = 0, builds = 0, ms = 0, max = 0 }
end

-- The enemy plate's model takes the player's hits on enemies, a fight open or not; not a DoT tick nor a knock hit
-- (the enemy's own damage after his blow), no attack of his.
local function feed_plate(h)
    local a, v = h.attacker, h.victim
    if h.status ~= nil or h.knock or a == nil or v == nil or a.kind ~= "player" or v.kind ~= "enemy" then return end
    S.plate:add_hit(h.t, Ledger.split(h))
end

-- The kinds in sight (each { character, actor }) that the last plate build listed while the debug collector collects,
-- for meet_in_sight in the same frame; nil when none.
local in_sight = nil

-- The kinds near the player, in the plate's order (see forget_plate): the boss bar's boss, the characters under the
-- hostile bars and the open fight's living enemies, each enemy once (by its Actor's key, or the key of the enemy the
-- fight counts it as, Fight:kept_as: two linked bodies are one enemy, alive or killed), one entry per CharaID:
-- { chara_id, name (its first enemy's, as the meter names it), count, actor, character (one in sight, nil when none
-- is) }. Only enemies (Actor kind "enemy": no party member, NPC or critter, game/actors.lua) with a CharaID are listed,
-- none the fight has as killed. Also the boss's CharaID when it is listed. While no boss bar is read and the last one
-- was read at most EnemyPlate.HOLD s ago (V.boss_at), its boss's Actor as of the last build that read it is listed
-- first, with no character (its last table, nothing of a game object that may be gone), and is still the boss: the
-- plate's content holds with its place (ui/enemy_plate.lua) when the bar blinks off. Without `crowd` the boss alone is
-- listed.
local function plate_kinds(t, bars, boss, crowd)
    local V, fight = S.plate_view, S.fight
    local list, by_id, counted = {}, {}, {}
    local function add(actor, character)
        if actor == nil or actor.kind ~= "enemy" or math.type(actor.chara_id) ~= "integer" then return nil end
        -- a linked body or a returning enemy's new object is the fight's enemy it counts as, counted once with it
        local kept = fight and fight:kept_as(actor.key)
        local key = kept and kept.key or actor.key
        if counted[key] then return nil end
        local e = fight and fight.enemies[key]
        if e and e.killed then return nil end
        counted[key] = true
        local id = actor.chara_id
        local kind = by_id[id]
        if kind == nil then
            kind = { chara_id = id, name = View.actor_name(actor, ctx), count = 0, actor = actor }
            by_id[id], list[#list + 1] = kind, kind
            if V.order[id] == nil then
                V.seen = V.seen + 1
                V.order[id] = V.seen
            end
        end
        kind.count = kind.count + 1
        if kind.character == nil and character ~= nil then kind.character, kind.actor = character, actor end
        return id
    end
    local boss_id
    if boss ~= nil then
        V.boss = actors.of(boss.character)
        boss_id = add(V.boss, boss.character)
    elseif V.boss ~= nil and V.boss_at ~= nil and t - V.boss_at <= EnemyPlate.HOLD then
        boss_id = add(V.boss, nil)
    else
        V.boss = nil
    end
    if not crowd then return list, boss_id end
    for _, bar in ipairs(bars or {}) do add(actors.of(bar.character), bar.character) end
    if fight then
        -- by key: the order the fight's enemies are first seen in must not hang on pairs()
        local keys = {}
        for key, e in pairs(fight.enemies) do
            if not e.killed then keys[#keys + 1] = key end
        end
        table.sort(keys)
        for _, key in ipairs(keys) do add(fight.enemies[key].actor, nil) end
    end
    table.sort(list, function(a, b) return V.order[a.chara_id] < V.order[b.chara_id] end)
    return list, boss_id
end

-- The plate's model built for the kinds near the player: each with its table in use, read from a character in sight
-- (at most once a second a kind, game/enemy_table.lua), else the kind's last one, and the statuses that work on it
-- (game/enemies.lua: tried from a character in sight at most every PLATE_DATA_EVERY s a kind, else the kind's record,
-- which spends no try); the player's weapon; the boss. nil when no kind is listed. While the debug collector collects,
-- the kinds in sight are noted for it (in_sight). The signs need the boss's table alone: for them neither the statuses
-- (but for the collector) nor the weapon are read.
local function plate_build(t, bars, boss)
    local asked = view()
    local crowd = asked.crowd
    local list, boss_id = plate_kinds(t, bars, boss, crowd)
    if #list == 0 then return nil end
    local kinds, data_at, sight = {}, S.plate_view.data_at, collecting() and {} or nil
    for i, k in ipairs(list) do
        local id, tbl = k.chara_id, nil
        if k.character ~= nil then tbl = EnemyTable.read(k.character, id, t) else tbl = EnemyTable.cached(id) end
        local character = k.character
        if character ~= nil then
            if data_at[id] == nil or t - data_at[id] >= PLATE_DATA_EVERY then data_at[id] = t else character = nil end
        end
        local data = crowd and enemies.data(character, k.actor)
        if sight and k.character ~= nil then sight[#sight + 1] = { character = k.character, actor = k.actor } end
        kinds[i] = { chara_id = id, name = k.name, count = k.count, table = tbl, enabled = data and data.enabled }
    end
    in_sight = sight
    return S.plate:build(t, kinds, asked.plate and Weapon.read(player_character(), t) or nil, boss_id)
end

-- The enemy plate this frame (`bars`, `boss`: the game's bars as read for this frame, nil when not read). Shown while
-- a fight is open or a hostile bar is drawn (over a head or the boss's), and PLATE_LINGER s after neither; then its
-- kinds' order is forgotten. While one holds it is built at most every PLATE_EVERY s (at once when it appears); a
-- build that lists no kind keeps the last plate for PLATE_LINGER s after the last one that did, then none. Drawn
-- every frame it is shown. Each frame with a boss bar is noted for the boss's hold (plate_kinds). For the signs it is
-- built the same way and not drawn, but for the boss alone only while his bar is there, and at once when the bar has
-- gone over to another character (V.boss_addr: the address of the last one), so that his signs are never those of the
-- one before. Gives whether it was shown (for the signs: kept) and whether it was built.
local function plate_frame(t, bars, boss)
    local V, asked = S.plate_view, view()
    if boss ~= nil then V.boss_at = t end
    local near = boss ~= nil or asked.crowd and (S.fight ~= nil or (bars ~= nil and #bars > 0))
    if near then V.near_at = t end
    if V.near_at == nil then return false, false end
    if t - V.near_at >= PLATE_LINGER then
        forget_plate()
        return false, false
    end
    local built, addr = false, asked.model and boss ~= nil and Safe.address(boss.character) or V.boss_addr
    if near and (V.built_at == nil or t - V.built_at >= PLATE_EVERY or addr ~= V.boss_addr) then
        -- noted first: a build that raises is not tried again on every frame
        V.built_at, V.boss_addr, built = t, addr, true
        local plate = plate_build(t, bars, boss)
        if plate ~= nil then
            V.plate, V.listed_at = plate, t
        elseif V.listed_at == nil or t - V.listed_at >= PLATE_LINGER then
            V.plate = nil
        end
    end
    if V.plate ~= nil and asked.plate and not draw_failed.off("enemy plate") then
        draw_failed.note("enemy plate", EnemyPlate.draw(V.plate, settings, boss, t))
    end
    return true, built
end

-- The row (PlateModel's Row) of the boss bar's boss in the model's last build, for the signs; nil without one, or when
-- that build's boss is another enemy than the last one read from the bar (a build that lists no kind keeps the plate).
local function boss_row()
    local V = S.plate_view
    local row = V.plate and V.plate.boss
    if row == nil or V.boss == nil or V.boss.chara_id ~= row.chara_id then return nil end
    return row
end

-- The kinds in sight that this frame's plate build listed, met by the debug collector after the plate's frame, so that
-- the plate's time is its own; forgotten once met (no character is kept past its frame).
local function meet_in_sight(t)
    local list = in_sight
    in_sight = nil
    if list == nil or not collecting() then return end
    for _, k in ipairs(list) do collector_meet(k.character, k.actor, t) end
end

-- plate_frame; with `debug` on, its time by os.clock over the frames it is shown, for log_plate_cost.
local function measured_plate_frame(t, bars, boss)
    if not settings.values.debug then
        plate_frame(t, bars, boss)
        return
    end
    local c0 = os.clock()
    local shown, built = plate_frame(t, bars, boss)
    if not shown then return end
    local ms, c = (os.clock() - c0) * 1000, S.plate_cost
    c.frames, c.ms, c.max = c.frames + 1, c.ms + ms, math.max(c.max, ms)
    if built then c.builds = c.builds + 1 end
end

function PlateFrame.init(env)
    S, settings, ctx, log_line = env.S, env.settings, env.ctx, env.log_line
    collecting, collector_meet, player_character = env.collecting, env.collector_meet, env.player_character
    -- The enemy plate's model: the player's recent hits, made anew by each load (they last 10 s).
    S.plate = PlateModel.new()
    forget_plate()
    -- With `debug` on, the enemy plate's cost since it was last logged (log_plate_cost).
    S.plate_cost = { frames = 0, builds = 0, ms = 0, max = 0 }
    in_sight = nil
end

function PlateFrame.in_sight()
    return in_sight
end

PlateFrame.view, PlateFrame.boss_row = view, boss_row
PlateFrame.forget_plate, PlateFrame.log_plate_cost, PlateFrame.feed_plate = forget_plate, log_plate_cost, feed_plate
PlateFrame.measured_plate_frame, PlateFrame.meet_in_sight = measured_plate_frame, meet_in_sight

return PlateFrame
