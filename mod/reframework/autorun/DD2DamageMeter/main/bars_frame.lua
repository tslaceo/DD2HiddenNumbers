-- The numbers drawn by the game's own bars (game/gauges.lua), a part of the entry file (DD2DamageMeter.lua, whose
-- header tells what each shows and when): one frame's read of the bars, the enemy HP numbers over the bars over heads
-- and by the boss bar (ui/enemy_bars.lua), the HP they read to the open fight and the live window's enemy line, the
-- status buildup bars under the boss bar (ui/buildup_bars.lua) or, in their place, the row of signs
-- (ui/boss_signs.lua), the player's own numbers by his HUD bars (ui/player_numbers.lua) and the time left of his meal
-- from the campfire (game/meal_time.lua, ui/meal_time.lua). The functions work on
-- the entry file's state S and settings, and what they keep is kept in S (S.full_told, S.full_told_n, S.signs), as
-- when they were in that file.
--
--   BarsFrame.init(env)   at each load of the entry file, before anything else here is called. env = { S, settings,
--     log_line (the entry file's debug.log line), player_character (the entry file's: the player's character now, or
--     nil) }
--   BarsFrame.read_gauge(where, read, t), BarsFrame.enemy_bars_frame(bars), BarsFrame.follow_bars(),
--   BarsFrame.boss_bar_frame(bar),
--   BarsFrame.meter_hp(bars, boss), BarsFrame.note_boss(bar), BarsFrame.buildup_frame(t, bar),
--   BarsFrame.signs_frame(t, bar, row), BarsFrame.forget_signs(), BarsFrame.meal(t), BarsFrame.forget_meal(),
--   BarsFrame.player_frame(t, bars, meal)   below
local i18n = require("DD2DamageMeter/i18n")
local View = require("DD2DamageMeter/view")
local SignsModel = require("DD2DamageMeter/signs_model")
local Hook = require("DD2DamageMeter/game/hook")
local actors = require("DD2DamageMeter/game/actors")
local Buildup = require("DD2DamageMeter/game/buildup")
local PlayerVitals = require("DD2DamageMeter/game/player_vitals")
local fade = require("DD2DamageMeter/game/fade")
local gauges = require("DD2DamageMeter/game/gauges")
local MealTime = require("DD2DamageMeter/game/meal_time")
local HiddenScreens = require("DD2DamageMeter/game/hidden_screens")
local EnemyBars = require("DD2DamageMeter/ui/enemy_bars")
local BuildupBars = require("DD2DamageMeter/ui/buildup_bars")
local BossSigns = require("DD2DamageMeter/ui/boss_signs")
local EnemyPlate = require("DD2DamageMeter/ui/enemy_plate")
local PlayerNumbers = require("DD2DamageMeter/ui/player_numbers")
local MealTimeUI = require("DD2DamageMeter/ui/meal_time")
local Gfx = require("DD2DamageMeter/ui/gfx")
local draw_failed = require("DD2DamageMeter/main/draw_failed")

local BarsFrame = {}

local FULL_TOLD_MAX = 256        -- enemies kept as told by tell_full; past it the list starts afresh

-- The entry file's, set by BarsFrame.init: its state, its settings, its debug.log line and its read of the player's
-- character.
local S, settings, log_line, player_character

-- One frame's read of the game's bars (gauges.shown or gauges.boss), for the HP numbers and the enemy plate alike; one
-- that raises is counted at `where` and gives none.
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
-- out (checked there, on the fight's own Actor: the enemy plate's actors.of may have cached the newcomer under the same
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

-- The open fight's enemy the game shows its boss bar for (gauges.boss) is noted as a boss (Fight:note_boss), for the
-- journal's page of the whole session. Its full HP, which tells it from another character at a reused address, is read
-- only until then.
local function note_boss(bar)
    local fight, actor = S.fight, actors.cached(bar.character)
    local e = actor ~= nil and fight:enemy(actor.key) or nil
    if e == nil or e.boss then return end
    local _, full = actors.health(bar.character)
    fight:note_boss(actor.key, full)
end

-- The poise and the status buildup under the boss bar the game draws now (gauges.boss), read from its boss and its
-- hit controller at most every Buildup.READ_EVERY s; a status in effect drains at the frame's t in between.
local function buildup_frame(t, bar)
    if draw_failed.off("buildup bars") then return end
    draw_failed.note("buildup bars", BuildupBars.draw(bar, Buildup.read(bar.character, t, bar.hc), settings, t))
end

-- The row of signs starts afresh: nothing is held of the last boss bar.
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

-- The row of signs under the boss bar the game draws now (`bar`, nil when it draws none): what `row`, the boss's row
-- of the plate's model (main/plate_frame.lua), says of its table, and its statuses, read as for the buildup bars but
-- without the poise, which no sign tells; not read with `signs_status` off. Once the bar is gone the row stays in
-- its place for EnemyPlate.HOLD s with the statuses last read (a bar that blinks off does not take it along), then
-- nothing is drawn until the next bar. A boss the open fight has as killed has no row, whether the game still draws
-- his bar or not. The fight closes a few seconds after the kill and can no longer tell, while his bar may still be
-- there: what it said last (K.dead) holds until the bar is gone or the next fight opens, no longer, as the game may
-- give the dead boss's address to a living one, who can then have the same Actor. K: the bar's place (x, y, width),
-- when it was last there (at) and its boss's Actor (boss), his statuses (rows), and the signs built from them, built
-- again only when what they come from changed; while a status in effect drains, its time alone is brought up to date.
local function signs_frame(t, bar, row)
    if draw_failed.off("boss signs") then return end
    local K, v = S.signs, settings.values
    if bar ~= nil then
        K.x, K.y, K.width, K.at = bar.x, bar.y, bar.width, t
        K.boss = actors.cached(bar.character)
    elseif K.at == nil then
        return
    elseif t < K.at or t - K.at > EnemyPlate.HOLD then
        forget_signs()
        return
    end
    if S.fight ~= nil then K.dead = killed(K.boss) and K.boss or nil end
    if K.dead ~= nil and K.dead == K.boss then return end
    if bar ~= nil then K.rows = v.signs_status ~= false and Buildup.read(bar.character, t) or nil end
    local signs = K.signs
    local same = K.built and K.row == row and K.built_rows == K.rows and K.weak == v.signs_weak
        and K.resist == v.signs_resist and K.status == v.signs_status
    if same and signs ~= nil and signs.status ~= nil and signs.status.active then same = SignsModel.drain(signs, t) end
    if not same then
        signs = SignsModel.build(row, K.rows, t, settings)
        K.built, K.signs, K.row, K.built_rows = true, signs, row, K.rows
        K.weak, K.resist, K.status = v.signs_weak, v.signs_resist, v.signs_status
    end
    if signs == nil then return end
    draw_failed.note("boss signs", BossSigns.draw(signs, K, settings))
end

-- The player's own HP and stamina by the HUD bars the game draws now (gauges.player), read from the player's
-- character; none while the game's screen fade is up (game/fade.lua): on waking from a sleep the game draws its HUD
-- again while the screen is still black, and the numbers would stand alone on the black. Drawn at the HUD's alpha, so
-- that they come in with its bars once the fade is over, and clear of the game's signs over the same bars. Then `meal`,
-- the time of his meal (BarsFrame.meal, nil without one), left of those signs and clear of the numbers. The signs are
-- read only for these two.
local function player_frame(t, bars, meal)
    if fade.up() then return end
    local mine = settings.values.player_numbers ~= "off" and not draw_failed.off("player numbers")
    local timed = meal ~= nil and not draw_failed.off("meal time")
    if not mine and not timed then return end
    local signs, numbers = gauges.signs(t), nil
    if mine then
        draw_failed.note("player numbers",
            PlayerNumbers.draw(bars, PlayerVitals.read(player_character()), settings, signs and signs.right))
        numbers = PlayerNumbers.box()
    end
    if not timed then return end
    draw_failed.note("meal time", MealTimeUI.draw(meal, signs and signs.left, bars, numbers, settings))
end

-- The player's meal now, nil without one and with the setting off: nothing is read of the game then.
local function meal(t)
    if settings.values.meal_time == "off" then return nil end
    return MealTime.read(t, player_character, HiddenScreens.player_augments)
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
BarsFrame.meter_hp, BarsFrame.buildup_frame, BarsFrame.player_frame, BarsFrame.meal = meter_hp, buildup_frame,
    player_frame, meal
BarsFrame.note_boss = note_boss
BarsFrame.signs_frame, BarsFrame.forget_signs, BarsFrame.forget_meal = signs_frame, forget_signs, MealTime.reset

return BarsFrame
