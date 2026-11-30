-- The numbers drawn by the game's own bars (game/gauges.lua), a part of the entry file (DD2DamageMeter.lua, whose
-- header tells what each shows and when): one frame's read of the bars, the enemy HP numbers over the bars over
-- heads and by the boss bar (ui/enemy_bars.lua), the HP they read to the open fight and the live window's enemy line,
-- the status buildup bars under the boss bar (ui/buildup_bars.lua) and the player's own numbers by his HUD bars
-- (ui/player_numbers.lua). The functions work on the entry file's state S and settings, and what they keep is kept in S
-- (S.full_told, S.full_told_n), as when they were in that file.
--
--   BarsFrame.init(env)   at each load of the entry file, before anything else here is called. env = { S, settings,
--     log_line (the entry file's debug.log line), player_character (the entry file's: the player's character now, or
--     nil) }
--   BarsFrame.read_gauge(where, read, t), BarsFrame.enemy_bars_frame(bars), BarsFrame.boss_bar_frame(bar),
--   BarsFrame.meter_hp(bars, boss), BarsFrame.buildup_frame(t, bar), BarsFrame.player_numbers_frame(bars)   below
local i18n = require("DD2DamageMeter/i18n")
local View = require("DD2DamageMeter/view")
local Hook = require("DD2DamageMeter/game/hook")
local actors = require("DD2DamageMeter/game/actors")
local Buildup = require("DD2DamageMeter/game/buildup")
local PlayerVitals = require("DD2DamageMeter/game/player_vitals")
local fade = require("DD2DamageMeter/game/fade")
local EnemyBars = require("DD2DamageMeter/ui/enemy_bars")
local BuildupBars = require("DD2DamageMeter/ui/buildup_bars")
local PlayerNumbers = require("DD2DamageMeter/ui/player_numbers")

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
-- cannot be read gets no numbers.
local function enemy_bars_frame(bars)
    local list = {}
    for _, bar in ipairs(bars) do
        local hp, full = actors.health(bar.character)
        if hp then
            bar.hp, bar.full = hp, full
            list[#list + 1] = bar
        end
    end
    local err = EnemyBars.draw(list, settings)
    if err then Hook.fail("enemy bars", err) end
end

-- The boss bar the game draws now at the top of the screen (gauges.boss), with its target's HP; no numbers when that
-- HP cannot be read.
local function boss_bar_frame(bar)
    local hp, full = actors.health(bar.character)
    if hp == nil then return end
    bar.hp, bar.full = hp, full
    local err = EnemyBars.draw_boss(bar, settings)
    if err then Hook.fail("boss bar", err) end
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

-- The poise and the status buildup under the boss bar the game draws now (gauges.boss), read from its boss and its
-- hit controller at most every Buildup.READ_EVERY s; a status in effect drains at the frame's t in between.
local function buildup_frame(t, bar)
    local err = BuildupBars.draw(bar, Buildup.read(bar.character, t, bar.hc), settings, t)
    if err then Hook.fail("buildup bars", err) end
end

-- The player's own HP and stamina by the HUD bars the game draws now (gauges.player), read from the player's
-- character; none while the game's screen fade is up (game/fade.lua): on waking from a sleep the game draws its HUD
-- again while the screen is still black, and the numbers would stand alone on the black. Drawn at the HUD's alpha, so
-- that they come in with its bars once the fade is over.
local function player_numbers_frame(bars)
    if fade.up() then return end
    local err = PlayerNumbers.draw(bars, PlayerVitals.read(player_character()), settings)
    if err then Hook.fail("player numbers", err) end
end

function BarsFrame.init(env)
    S, settings, log_line, player_character = env.S, env.settings, env.log_line, env.player_character
    -- With `debug` on, the enemies (keys) whose bar tell_full told, and how many (a new world forgets them: the entry
    -- file's reset_world).
    S.full_told, S.full_told_n = S.full_told or {}, S.full_told_n or 0
end

BarsFrame.read_gauge, BarsFrame.enemy_bars_frame, BarsFrame.boss_bar_frame = read_gauge, enemy_bars_frame,
    boss_bar_frame
BarsFrame.meter_hp, BarsFrame.buildup_frame, BarsFrame.player_numbers_frame = meter_hp, buildup_frame,
    player_numbers_frame

return BarsFrame
