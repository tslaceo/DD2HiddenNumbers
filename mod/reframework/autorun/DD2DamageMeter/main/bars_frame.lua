-- The numbers drawn by the game's own bars (game/gauges.lua), a part of the entry file (DD2DamageMeter.lua, whose
-- header tells what each shows and when): one frame's read of the bars, the enemy HP numbers over the bars over heads
-- and by the boss bar (ui/enemy_bars.lua), the HP they read to the open fight and the live window's enemy line, the
-- hints under the boss bar: the row of signs (ui/boss_signs.lua) and the status buildup bars under it
-- (ui/buildup_bars.lua), the player's own numbers by his HUD bars (ui/player_numbers.lua), the time left of his meal
-- from the campfire (game/meal_time.lua, ui/meal_time.lua) and of the debilitations on him and the enchantment on his
-- weapon (game/ailment_time.lua, ui/ailment_time.lua). The functions work on the entry file's state S and settings, and
-- what they keep is kept in S (S.full_told, S.full_told_n, S.signs, S.bar_enemy), as when they were in that file.
--
--   BarsFrame.init(env)   at each load of the entry file, before anything else here is called. env = { S, settings,
--     log_line (the entry file's debug.log line), player_character (the entry file's: the player's character now, or
--     nil) }
--   BarsFrame.read_gauge(where, read, t), BarsFrame.enemy_bars_frame(bars), BarsFrame.follow_bars(),
--   BarsFrame.boss_bar_frame(bar),
--   BarsFrame.meter_hp(bars, boss), BarsFrame.note_boss(bar, journal), BarsFrame.hints_on(),
--   BarsFrame.signs_frame(t, bar), BarsFrame.buildup_frame(t), BarsFrame.forget_signs(), BarsFrame.meal(t),
--   BarsFrame.forget_meal(), BarsFrame.ailments(t), BarsFrame.forget_ailments(),
--   BarsFrame.player_frame(t, bars, meal, ailments)   below
local i18n = require("DD2DamageMeter/i18n")
local View = require("DD2DamageMeter/view")
local SignsModel = require("DD2DamageMeter/signs_model")
local Hook = require("DD2DamageMeter/game/hook")
local actors = require("DD2DamageMeter/game/actors")
local Buildup = require("DD2DamageMeter/game/buildup")
local EnemyTable = require("DD2DamageMeter/game/enemy_table")
local Safe = require("DD2DamageMeter/game/safe")
local PlayerVitals = require("DD2DamageMeter/game/player_vitals")
local gauges = require("DD2DamageMeter/game/gauges")
local AilmentTime = require("DD2DamageMeter/game/ailment_time")
local MealTime = require("DD2DamageMeter/game/meal_time")
local HiddenScreens = require("DD2DamageMeter/game/hidden_screens")
local EnemyBars = require("DD2DamageMeter/ui/enemy_bars")
local BuildupBars = require("DD2DamageMeter/ui/buildup_bars")
local BossSigns = require("DD2DamageMeter/ui/boss_signs")
local PlayerNumbers = require("DD2DamageMeter/ui/player_numbers")
local AilmentTimeUI = require("DD2DamageMeter/ui/ailment_time")
local MealTimeUI = require("DD2DamageMeter/ui/meal_time")
local Gfx = require("DD2DamageMeter/ui/gfx")
local draw_failed = require("DD2DamageMeter/main/draw_failed")

local BarsFrame = {}

local FULL_TOLD_MAX = 256        -- enemies kept as told by tell_full; past it the list starts afresh
local HOLD = 1                   -- s the hints under the boss bar stay after it went
local LOOK_EVERY = 0.1           -- s between two looks at who its boss is and what his table says

-- The entry file's, set by BarsFrame.init: its state, its settings, its debug.log line and its read of the player's
-- character.
local S, settings, log_line, player_character

-- One frame's read of the game's bars (gauges.shown, gauges.boss or gauges.player); one that raises is counted at
-- `where` and gives none.
local function read_gauge(where, read, t)
    local ok, v = pcall(read, t)
    if ok then return v end
    Hook.fail(where, v)
    return nil
end

-- The bars the game draws now over hostile characters (gauges.shown), each with its character's HP; a bar whose HP
-- cannot be read gets no numbers. Each is marked for follow_bars. The HP is read for meter_hp too.
local function enemy_bars_frame(bars)
    local list = {}
    for _, bar in ipairs(bars) do
        local hp, full = actors.health(bar.character)
        if hp then
            bar.hp, bar.full = hp, full
            bar.mark = gauges.mark(bar)
            list[#list + 1] = bar
        end
    end
    if draw_failed.off("enemy bars") then return end
    draw_failed.note("enemy bars", EnemyBars.draw(list, settings))
end

-- Where the number of this tie (EnemyBars.draw's) goes now, by its bar; nothing when the bar cannot be read.
local function place_now(tie)
    local x, y = gauges.place(tie.mark)
    if x ~= nil then return EnemyBars.over(tie, x, y) end
end

-- Right after the game's LateUpdateBehavior, in which it moves its bars over heads: the frame shown was drawn before
-- that, so its numbers would stand where the bars were a frame ago. They go to where their bars are now.
local function follow_bars()
    local err = Gfx.follow(place_now)
    if err then Hook.fail("enemy bars moved", err) end
end

-- The boss bar the game draws now at the top of the screen (gauges.boss), with its target's HP; no numbers when that
-- HP cannot be read. It is read for meter_hp too.
local function boss_bar_frame(bar)
    local hp, full = actors.health(bar.character)
    if hp == nil then return end
    bar.hp, bar.full = hp, full
    if draw_failed.off("boss bar") then return end
    draw_failed.note("boss bar", EnemyBars.draw_boss(bar, settings))
end

-- With `debug` on, the first time the bar over an enemy of the open fight is left out for its full HP alone
-- (Fight:note_hp's `refused`), one debug.log line with both full HPs, so that an in-game check tells why: another
-- character at a reused address, an HP above the full one (actors.health then gives that HP as the full one), a full
-- HP that changed since the Actor was made, a linked body of another full HP. One line an enemy key since the world
-- was new (S.full_told; past FULL_TOLD_MAX keys the list starts afresh).
local function tell_full(refused, full)
    if not settings.values.debug then return end
    local told = S.full_told
    if told[refused.key] then return end
    if S.full_told_n >= FULL_TOLD_MAX then
        told = {}
        S.full_told, S.full_told_n = told, 0
    end
    told[refused.key], S.full_told_n = true, S.full_told_n + 1
    log_line(string.format("enemy line: the bar over %s (%s) left out at frame %d: its full HP %.2f, the fight's %.2f",
        tostring(refused.name), tostring(refused.key), S.frame, full, refused.max_hp))
end

-- The HP the HP numbers read this frame (bar.hp, bar.full of the bars over heads, then of the boss bar; a bar without
-- them was not read) goes to the open fight's enemy under the bar (Fight:note_hp), and to the live window's enemy line
-- when it is about that enemy: that line is built every LIVE_EVERY s (the entry file's) from the HP the counted hits
-- left, and so lagged the numbers by a hit or by HP the game took away outside them. No game call of its own: the
-- bar's character is matched to the Actor the hits made by its address (actors.cached), and a bar whose full HP is not
-- the full HP the fight's Actor of that enemy has is another character at a reused address: Fight:note_hp leaves it
-- out (checked there, on the fight's own Actor: the look at a bar's boss may have cached the newcomer under the same
-- key; with `debug` on, tell_full says so once an enemy). An HP of 0 or less is left out too (a kill is a counted
-- hit's), and the HP a returning enemy is matched against stays the counted hits' (the entry file's returnable).
local function meter_hp(bars, boss)
    local fight = S.fight
    local header = S.live_model and S.live_model.header
    local function take(bar)
        local actor = bar.hp ~= nil and actors.cached(bar.character) or nil
        if actor == nil then return end
        local key, got = fight:note_hp(actor.key, bar.hp, bar.full)
        if key == nil then
            if got ~= nil then tell_full(got, bar.full) end
        elseif header ~= nil and header.key == key then
            header.hp_text = View.header_hp(got, i18n)
        end
    end
    for _, bar in ipairs(bars or {}) do take(bar) end
    if boss then take(boss) end
end

-- The open fight's enemy the game shows its boss bar for (gauges.boss). Its key is kept, S.bar_enemy, for the live
-- window's enemy line, which is about that one of several as big (View.live): also while the bar is away or he is
-- killed, until it is on another enemy of the fight or the fight ends (the entry file forgets it then). It is no part
-- of the fight, whose snapshots are saved. With `journal` the enemy is also noted as a boss (Fight:note_boss), for the
-- journal's page of the whole session and for a boss of several phases to be one enemy of the lists (Fight.phases). Its
-- full HP, which tells it from another character at a reused address, is the one the HP numbers read this frame;
-- without them it is read here, only until both are done.
local function note_boss(bar, journal)
    local fight, actor = S.fight, actors.cached(bar.character)
    local e = actor ~= nil and fight:enemy(actor.key) or nil
    if e == nil or (e.actor.key == S.bar_enemy and (e.boss or not journal)) then return end
    local full = bar.full
    if full == nil then full = select(2, actors.health(bar.character)) end
    if fight:enemy(actor.key, full) == nil then return end
    S.bar_enemy = e.actor.key
    if journal then fight:note_boss(actor.key, full) end
end

-- The hints under the boss bar start afresh: nothing is held of the last one.
local function forget_signs()
    S.signs = {}
end

-- Whether the open fight has the enemy of this Actor as killed (a linked body by the enemy it counts as).
local function killed(actor)
    local fight = S.fight
    if fight == nil or actor == nil then return false end
    local e = fight:enemy(actor.key)
    return e ~= nil and e.killed == true
end

-- Whether the settings ask for any of the hints under the boss bar.
local function hints_on()
    local v = settings.values
    return v.signs_weak or v.signs_resist or v.signs_status ~= "off"
end

-- Who the boss of the bar is (K.boss, his Actor) and his table in the state he is in (K.tbl, for the row; nil when no
-- part of the row wants it and for one that is no enemy or whose kind has none): looked up every LOOK_EVERY s, and at
-- once when the bar has gone over to another character, so that his hints are never those of the one before.
local function look_at_boss(K, character, t)
    local addr, v = Safe.address(character), settings.values
    if addr == K.addr and K.looked ~= nil and t >= K.looked and t - K.looked < LOOK_EVERY then return end
    if addr ~= K.addr then K.row_was = nil end
    local boss = actors.of(character)
    K.looked, K.addr, K.boss, K.tbl = t, addr, boss, nil
    if (v.signs_weak or v.signs_resist) and boss ~= nil and boss.kind == "enemy" then
        K.tbl = EnemyTable.read(character, boss.chara_id, t)
    end
end

-- The hints under the boss bar the game draws now (`bar`, nil when it draws none), first the row of signs: what his
-- table says of the boss and, with `signs_status` at "one", the one of his statuses to watch, without the poise,
-- which no sign tells. The statuses are read at most every Buildup.READ_EVERY s, with the poise at "all", not at all at
-- "off". Once the bar is gone the hints stay in their place for HOLD s with what was read last (a bar that blinks off
-- does not take them along), then nothing is drawn until the next bar. A boss the open fight has as killed has none,
-- whether the game still draws his bar or not. The fight closes a few seconds after the kill and can no longer tell,
-- while his bar may still be there: what it said last (K.dead) holds until the bar is gone or the next fight opens, no
-- longer, as the game may give the dead boss's address to a living one, who can then have the same Actor. K: the bar's
-- place (x, y, width), when it was last there (at), its boss (look_at_boss), his statuses (rows), whether there are
-- hints this frame (here), and the signs built from all that, built again only when what they come from changed; while
-- a status in effect drains, its time alone is brought up to date.
local function signs_frame(t, bar)
    local K, v = S.signs, settings.values
    K.here = false
    if bar ~= nil then
        K.x, K.y, K.width, K.at = bar.x, bar.y, bar.width, t
        look_at_boss(K, bar.character, t)
    elseif K.at == nil then
        return
    elseif t < K.at or t - K.at > HOLD then
        forget_signs()
        return
    end
    if S.fight ~= nil then K.dead = killed(K.boss) and K.boss or nil end
    if K.dead ~= nil and K.dead == K.boss then return end
    K.here = true
    if bar ~= nil then
        K.rows = v.signs_status ~= "off"
            and Buildup.read(bar.character, t, v.signs_status == "all" and bar.hc or nil) or nil
    end
    local signs = K.signs
    local same = K.built and K.built_tbl == K.tbl and K.built_rows == K.rows and K.weak == v.signs_weak
        and K.resist == v.signs_resist and K.status == v.signs_status
    if same and signs ~= nil and signs.status ~= nil and signs.status.active then same = SignsModel.drain(signs, t) end
    if not same then
        signs = SignsModel.build(K.tbl, K.rows, t, settings)
        K.built, K.signs, K.built_tbl, K.built_rows = true, signs, K.tbl, K.rows
        K.weak, K.resist, K.status = v.signs_weak, v.signs_resist, v.signs_status
    end
    if signs == nil then return end
    K.row_was = true
    if not draw_failed.off("boss signs") then draw_failed.note("boss signs", BossSigns.draw(signs, K, settings)) end
end

-- Then, with `signs_status` at "all", his poise and each status that builds or is in effect, as signs_frame has them
-- this frame; one in effect drains at the frame's t between the reads. Under the row of signs, also while a boss who
-- had one has nothing to say in it, so that they do not go up and down; under the bar itself when he had none.
local function buildup_frame(t)
    local K = S.signs
    if not K.here or settings.values.signs_status ~= "all" or draw_failed.off("buildup bars") then return end
    draw_failed.note("buildup bars",
        BuildupBars.draw(K, K.rows, settings, t, K.row_was and BossSigns.bottom(K, settings) or nil))
end

-- The player's own HP and stamina by the HUD bars the game draws now (gauges.player), read from the player's
-- character. Not called while the game's screen fade is up (camera_taken in the entry file): on waking from a sleep the
-- game draws its HUD again while the screen is still black, and the numbers would stand alone on the black. Drawn at
-- the HUD's alpha, so that they come in with its bars once the fade is over, and clear of the game's signs over the
-- same bars. Then `meal`, the time of his meal (BarsFrame.meal, nil without one), left of those signs, and `ailments`,
-- the times of what the signs themselves are for (BarsFrame.ailments, nil without any), at each of them. Where the row
-- ends is read only for the first two, which signs are in it only for the last.
local function player_frame(t, bars, meal, ailments)
    local mine = settings.values.player_numbers ~= "off" and not draw_failed.off("player numbers")
    local timed = meal ~= nil and not draw_failed.off("meal time")
    local ailing = ailments ~= nil and not draw_failed.off("ailment time")
    if not mine and not timed and not ailing then return end
    local signs, px = (mine or timed) and gauges.signs(t) or nil, nil
    if mine then
        draw_failed.note("player numbers",
            PlayerNumbers.draw(bars, PlayerVitals.read(player_character()), settings, signs and signs.right))
        px = PlayerNumbers.px()
    end
    if timed then
        draw_failed.note("meal time", MealTimeUI.draw(meal, signs and signs.left, bars, px, settings))
    end
    if ailing then
        draw_failed.note("ailment time", AilmentTimeUI.draw(gauges.icons(t), ailments, bars, px, settings))
    end
end

-- The player's meal now, nil without one and with the setting off: nothing is read of the game then.
local function meal(t)
    if settings.values.meal_time == "off" then return nil end
    return MealTime.read(t, player_character, HiddenScreens.player_augments)
end

-- The times of what the signs over the player's HP bar are for, nil without any and with the setting off, likewise.
local function ailments(t)
    if settings.values.ailment_time == "off" then return nil end
    return AilmentTime.read(t, player_character)
end

function BarsFrame.init(env)
    S, settings, log_line, player_character = env.S, env.settings, env.log_line, env.player_character
    -- With `debug` on, the enemies (keys) whose bar tell_full told, and how many (a new world forgets them: the entry
    -- file's reset_world).
    S.full_told, S.full_told_n = S.full_told or {}, S.full_told_n or 0
    forget_signs()
end

BarsFrame.read_gauge, BarsFrame.enemy_bars_frame, BarsFrame.boss_bar_frame = read_gauge, enemy_bars_frame,
    boss_bar_frame
BarsFrame.follow_bars = follow_bars
BarsFrame.meter_hp, BarsFrame.buildup_frame, BarsFrame.player_frame = meter_hp, buildup_frame, player_frame
BarsFrame.meal, BarsFrame.ailments = meal, ailments
BarsFrame.note_boss = note_boss
BarsFrame.hints_on, BarsFrame.signs_frame = hints_on, signs_frame
BarsFrame.forget_signs, BarsFrame.forget_meal = forget_signs, MealTime.reset
BarsFrame.forget_ailments = AilmentTime.reset

return BarsFrame
