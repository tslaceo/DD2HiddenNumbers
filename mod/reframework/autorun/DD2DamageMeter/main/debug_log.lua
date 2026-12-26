-- debug.log and collect.jsonl, a part of the entry file (DD2DamageMeter.lua, whose header tells what each file gets
-- and when): their writing, whether the debug collector collects, its meets and the hidden-stats evidence's
-- snapshots that the entry file times, their cost line, and the debug.log lines about the game objects kept that the
-- game destroyed (note_gone, note_bars_gone), an address the game gave to another character (tell_reuse), whether the
-- game's screen the mod is drawn on is there (note_renderer), a game that does not say where in its window its
-- picture is (note_picture) and one that does not say whether the player is in a talk (note_talk) or whether a
-- ferrystone takes him away (note_warp). The functions work on the entry file's state S and settings, and what they
-- keep is kept in S, as when they were in that file.
--
--   DebugLog.init(env)   at each load of the entry file, before anything else here is called. env = { S, settings,
--     guard (the entry file's: guard(where, fn, ...)), data (its data folder, relative to reframework/data),
--     stat_after_pause (its STAT_AFTER_PAUSE) }. Takes the drop counts anew (note_gone, note_bars_gone), starts the
--     collector's cost afresh (log_collect_cost) and sets S.reuse_told when a load before did not (tell_reuse).
--   DebugLog.log_line(text)   a line in debug.log, only with `debug` on; never raises
--   DebugLog.tell(text)   the same, and whatever `debug` says a line in REFramework's own log: what the player sees
--     something missing by
--   DebugLog.write_collect(text)   a record of the debug collector appended to collect.jsonl (Collector.output)
--   DebugLog.collecting() -> boolean   whether the debug collector works now
--   DebugLog.table_read(chara_id, ms, tbl)   a read of one state of an enemy kind's table for the journal
--     (EnemyTable.learn's note): "enemy table: 2270 read in 1.000ms, state Normal"
--   DebugLog.collector_meet(character, actor, t), DebugLog.stat_sample(t), DebugLog.log_collect_cost(),
--   DebugLog.note_gone(), DebugLog.note_bars_gone(), DebugLog.tell_reuse(old, new, old_go, new_go),
--   DebugLog.note_renderer(), DebugLog.note_picture(), DebugLog.note_talk(why), DebugLog.note_warp(why),
--   DebugLog.log_elements(), DebugLog.tell_afresh()   below
local Hook = require("DD2DamageMeter/game/hook")
local gauges = require("DD2DamageMeter/game/gauges")
local Collector = require("DD2DamageMeter/game/collector")
local HiddenScreens = require("DD2DamageMeter/game/hidden_screens")
local Picture = require("DD2DamageMeter/game/picture")
local StatCheck = require("DD2DamageMeter/game/stat_check")
local Gfx = require("DD2DamageMeter/ui/gfx")

local DebugLog = {}

local LOG_MAX = 5 * 1024 * 1024  -- debug.log never grows past this in one game session
local LOG_FULL = "debug.log reached 5 MB: nothing more is written in this game session\n"
local COLLECT_MAX = 200 * 1024 * 1024  -- collect.jsonl never grows past this, whatever the game sessions
local COLLECT_FULL = "collect.jsonl reached 200 MB: nothing more is written to it"
local REUSE_TOLD_MAX = 20        -- debug.log lines a game session about reused addresses, of each kind (tell_reuse)
local RENDERER_TOLD_MAX = 20     -- lines in REFramework's log about the game's screen (note_renderer)
local STAT_EVERY = 2             -- seconds between two snapshots of the hidden-stats evidence

-- The entry file's, set by DebugLog.init: its state, its settings, its guard, the two files and its STAT_AFTER_PAUSE.
local S, settings, guard, LOG_FILE, COLLECT_FILE, STAT_AFTER_PAUSE

-- With `debug` on, the debug collector's meets and the hidden-stats evidence's snapshots, and their time, since they
-- were last logged (log_collect_cost).
local function collect_cost()
    return { calls = 0, ms = 0, max = 0, samples = 0, sample_ms = 0, sample_max = 0 }
end

-- Debug log -----------------------------------------------------------------------------------------

local function write_log(text)
    if not settings.values.debug or S.log_full then return end
    local line = os.date("%Y-%m-%d %H:%M:%S ") .. (tostring(text):gsub("[\r\n]+", " ")) .. "\n"
    -- the first line of a game session (a reload is the same session) replaces an earlier session's log
    local f = io.open(LOG_FILE, S.log_bytes == nil and "w" or "a")
    if f == nil then return end
    local bytes = S.log_bytes or 0
    if bytes + #line + #LOG_FULL > LOG_MAX then
        line = LOG_FULL
        S.log_full = true
    end
    f:write(line)
    f:close()
    S.log_bytes = bytes + #line
end

local function log_line(text)
    pcall(write_log, text)
end

local function tell(text)
    if log then pcall(log.warn, "[DD2DamageMeter] " .. text) end
    log_line(text)
end

-- collect.jsonl --------------------------------------------------------------------------------------

-- A record of the debug collector, appended: the file is kept across game sessions. Its size is the file's at the
-- session's first record (seek("end") of the handle; 0 when that gives no number), told in debug.log once
-- ("collect.jsonl: 1234 bytes at start"), then counted. A record that would take it past COLLECT_MAX is not written,
-- nor any after it in this game session, and debug.log says so once.
local function write_collect(text)
    if S.collect_full then return end
    local f = io.open(COLLECT_FILE, "a")
    if f == nil then return end
    local bytes = S.collect_bytes
    if bytes == nil then
        local ok, size = pcall(f.seek, f, "end")
        if ok and math.type(size) == "integer" then
            bytes = size
            log_line(string.format("collect.jsonl: %d bytes at start", size))
        else
            bytes = 0
            log_line("collect.jsonl: no size at start (seek gave none), counted from 0")
        end
    end
    if bytes + #text > COLLECT_MAX then
        f:close()
        S.collect_full, S.collect_bytes = true, bytes
        log_line(COLLECT_FULL)
        return
    end
    f:write(text)
    f:close()
    S.collect_bytes = bytes + #text
end

-- The debug collector works only with `debug` on and never while the game is paused, in a menu or for a window of the
-- mod's (the pause is read in each frame).
local function collecting()
    return settings.values.debug == true and not S.paused and not S.hold.paused
end

-- A meet of the debug collector (a hit's living enemy), timed by os.clock for log_collect_cost.
local function collector_meet(character, actor, t)
    local c0 = os.clock()
    guard("collector", Collector.enemy, character, actor, t)
    local ms, c = (os.clock() - c0) * 1000, S.collect_cost
    c.calls, c.ms, c.max = c.calls + 1, c.ms + ms, math.max(c.max, ms)
end

-- os.clock steps by whole milliseconds on Windows: the average over many such lines says more than one of them.
local function table_read(chara_id, ms, tbl)
    log_line(string.format("enemy table: %d read in %.3fms, %s", chara_id, ms,
        tbl and "state " .. tbl.state or "nothing found"))
end

-- "collect calls=95 avg=0.004ms max=2.100ms samples=12 sample_avg=0.310ms sample_max=1.200ms": the debug
-- collector's meets since the last such line and their average and largest time, then the hidden-stats evidence's
-- snapshots taken since (stat_sample) and theirs, written after each fight's line, none when there was neither.
local function log_collect_cost()
    local c = S.collect_cost
    if c.calls == 0 and c.samples == 0 then return end
    local avg = c.calls > 0 and c.ms / c.calls or 0
    local sample_avg = c.samples > 0 and c.sample_ms / c.samples or 0
    log_line(string.format("collect calls=%d avg=%.3fms max=%.3fms samples=%d sample_avg=%.3fms sample_max=%.3fms",
        c.calls, avg, c.max, c.samples, sample_avg, c.sample_max))
    S.collect_cost = collect_cost()
end

-- The hidden-stats evidence, while the debug collector collects: a snapshot of the player's numbers and equipment
-- (game/stat_check.lua) for Collector.stat_check, at most every STAT_EVERY s, and STAT_AFTER_PAUSE s after a pause's
-- end (S.stat_due, its time, set by the entry file's set_paused): the equipment is changed in the game's paused menus.
-- None in that second, whatever the 2 s say (quitting from the pause menu ends a pause just as the world starts going,
-- and a snapshot then would read status calculators being torn down); at its end it is taken only with the player
-- character there in that frame (stat_sample runs only in a frame the entry file's world_frame found him, read anew),
-- else in the first frame after with him there. Likewise STAT_AFTER_PAUSE s after he comes back (world_frame sets
-- S.stat_due). A
-- snapshot that is nil because no augment slot can be read is told in debug.log once a game session
-- (S.stat_augments_told): without the augments no change of them can make a record. Each snapshot with its record is
-- timed by os.clock for log_collect_cost.
local function stat_sample(t)
    local due, last = S.stat_due, S.stat_at
    if type(due) == "number" then
        -- the second after a pause (a clock that went back does not hold it longer)
        if t < due and due - t <= STAT_AFTER_PAUSE then return end
    elseif last ~= nil and t >= last and t - last < STAT_EVERY then
        return
    end
    S.stat_at, S.stat_due = t, nil
    local c0 = os.clock()
    local snapshot, why = StatCheck.snapshot()
    if why == "augments" and not S.stat_augments_told then
        S.stat_augments_told = true
        log_line("stat_check: the augment slots cannot be read (getAbility gave nothing for all 7): no snapshot, "
            .. "so no stat_check record")
    end
    Collector.stat_check(t, snapshot)
    local ms, c = (os.clock() - c0) * 1000, S.collect_cost
    c.samples, c.sample_ms, c.sample_max = c.samples + 1, c.sample_ms + ms, math.max(c.sample_max, ms)
end

-- A hidden-stats screen kept that the game destroyed under the mod is one debug.log line, with the frame, told apart
-- by how it was caught: its get_Valid gave false (HiddenScreens.invalid), with how many in that frame as the bars'
-- line: "hidden screens: N kept no longer valid at frame F: dropped"; its get_Valid or get_DrawSelf raised (the last
-- guard, HiddenScreens.gone): "hidden screens: a kept screen raised at frame N (the game destroyed it): dropped". Two
-- numbers compared a frame.
local function note_gone()
    local invalid = HiddenScreens.invalid()
    if invalid ~= S.hidden_invalid then
        log_line(string.format("hidden screens: %d kept no longer valid at frame %d: dropped",
            invalid - S.hidden_invalid, S.frame))
        S.hidden_invalid = invalid
    end
    local n = HiddenScreens.gone()
    if n == S.hidden_gone then return end
    S.hidden_gone = n
    log_line(string.format("hidden screens: a kept screen raised at frame %d (the game destroyed it): dropped",
        S.frame))
end

-- The game's bars kept (over heads, the boss's, the player's HUD) that the game destroyed under the mod, told the same
-- way, with how many in that frame: "game bars: N kept no longer valid at frame F: dropped" (gauges.invalid) and
-- "game bars: N kept raised at frame F (the game destroyed them): dropped" (gauges.gone). Two numbers compared a frame.
local function note_bars_gone()
    local invalid, n = gauges.invalid(), gauges.gone()
    if invalid ~= S.bars_invalid then
        log_line(string.format("game bars: %d kept no longer valid at frame %d: dropped", invalid - S.bars_invalid,
            S.frame))
        S.bars_invalid = invalid
    end
    if n ~= S.bars_gone then
        log_line(string.format("game bars: %d kept raised at frame %d (the game destroyed them): dropped",
            n - S.bars_gone, S.frame))
        S.bars_gone = n
    end
end

-- With `debug` on, an address the game gave to another character (actors.on_reuse; not told when the old one is a party
-- member who has a new object: the new Actor's key is another then): the new Actor has the old one's key, so an open
-- fight that has that key as an enemy counts the newcomer as that enemy (its damage on it, no second kill). Told to
-- measure how often that happens before anything is changed: the key, both GameObject names (with the
-- Actors' names) and what the old key is to the open fight, e.g. "address reused at frame 812: a65792 was
-- ch220003_00_15 (Goblin), now ch230005_00_7 (Wolf); open fight: its enemy, killed". A key the fight counts as one of
-- its enemies (a linked body folded into the body kept, a returning enemy's new object) is that enemy's: the newcomer
-- merges into it all the same. At most REUSE_TOLD_MAX lines a game session about an enemy of the open fight and as
-- many about anything else (a busy area must not use up the fights' lines), then one line each that says more are not
-- logged.
local function tell_reuse(old, new, old_go, new_go)
    if not settings.values.debug then return end
    local fight = S.fight
    local e = fight and fight.enemies[old.key]
    if fight and not e then
        local kept = fight.links[old.key] or fight.aliases[old.key]
        e = kept and fight.enemies[kept.key]
    end
    local kind = e and "enemy" or "other"
    local told = S.reuse_told
    if told[kind] > REUSE_TOLD_MAX then return end
    told[kind] = told[kind] + 1
    if told[kind] > REUSE_TOLD_MAX then
        log_line(string.format("address reused: %d lines about %s told, more not logged in this game session",
            REUSE_TOLD_MAX, e and "an enemy of the open fight" or "anything else"))
        return
    end
    local where = "no fight open"
    if e then
        where = "open fight: its enemy, " .. (e.killed and "killed" or "alive")
    elseif fight then
        where = "open fight: not its enemy"
    end
    log_line(string.format("address reused at frame %d: %s was %s (%s), now %s (%s); %s", S.frame, tostring(old.key),
        tostring(old_go), tostring(old.name), tostring(new_go), tostring(new.name), where))
end

-- "renderer: 212 elements": how many elements the game holds for the mod while it draws it (native/host.lua sets the
-- most). They are kept until its screen is opened anew, so each such line has the largest count since then: the one
-- after a fight's line (written by the entry file) what the fight took, the one after the mod's screen has closed
-- (note_renderer) what that took. Only with `debug` on.
local function log_elements()
    if settings.values.debug and Gfx.state() == "ready" then
        log_line(string.format("renderer: %d elements", Gfx.status().elements))
    end
end

-- How it stands with the game's screen the mod is drawn on (ui/gfx.lua), one line each time that changes: "renderer:
-- opening", "renderer: ready" (with "; not found: leather (no file), job (no holder)": what the game did not have and
-- why, only what is drawn with it is missing, and without the "GUIBuffer" the game's menus cover the mod; and with
-- "; no room for more than 1500 elements": a frame needed more, what it drew last is missing), "renderer: waiting
-- (<why>)": nothing of the mod is seen; it is tried again by itself three times, then as a save is loaded and as the
-- scripts are reset (Gfx.tick; one that was only not ready in time is tried on). That it waits, and that this is over,
-- is told whatever `debug` says, at most RENDERER_TOLD_MAX times a game session. A few values compared a frame. Also
-- log_elements, each time the mod's screen has closed.
local function note_renderer()
    local open = S.window.phase ~= nil
    if S.renderer_window and not open then log_elements() end
    S.renderer_window = open
    local state, err, lost, limit = Gfx.state()
    if state == S.renderer_state and lost == S.renderer_lost and err == S.renderer_error
            and limit == S.renderer_limit then return end
    local say = log_line
    if state ~= S.renderer_state and (state == "waiting" or S.renderer_state == "waiting") then
        S.renderer_told = (S.renderer_told or 0) + 1
        if S.renderer_told <= RENDERER_TOLD_MAX then say = tell end
    end
    S.renderer_state, S.renderer_lost, S.renderer_error, S.renderer_limit = state, lost, err, limit
    local text = state
    if state == "waiting" then
        text = "waiting (" .. tostring(err) .. ")"
    elseif state == "ready" then
        if lost > 0 then
            local status, names = Gfx.status(), {}
            for i, name in ipairs(status.lost) do names[i] = name .. " (" .. tostring(status.reasons[name]) .. ")" end
            text = text .. "; not found: " .. table.concat(names, ", ")
        end
        if limit then text = text .. "; no room for more than " .. limit .. " elements" end
    end
    say("renderer: " .. text)
end

-- The game does not say where in its window its picture is (game/picture.lua). One line, "picture: empty: 0.0 0.0 0.0
-- 0.0; the last one known stays" or "picture: not in the middle: 0.0 0.0 2560.0 1440.0 in 3840 x 2160; the whole window
-- is taken for it" (what the mod draws is in the wrong place then if there is black beside the picture): each of the
-- two once, and again after tell_afresh.
local function note_picture()
    local why, kept = Picture.trouble()
    if why == nil or not settings.values.debug then return end
    local told, taken = S.picture_told or {}, kept and "the last one known stays" or "the whole window is taken for it"
    if told[taken] then return end
    told[taken], S.picture_told = true, told
    log_line("picture: " .. why .. "; " .. taken)
end

-- A scene for which the game takes the camera cannot be told: each reason once, and again after tell_afresh.
local function note_camera(what, why, when)
    if why == nil or not settings.values.debug then return end
    local told = S.camera_told or {}
    if told[why] then return end
    told[why], S.camera_told = true, told
    log_line(what .. ": " .. why .. "; taken for none, the meter and the numbers stay on the screen " .. when)
end

-- The game does not say whether the player is in a talk; why: Talk.look's, nil when it does. One line, "talk:
-- app.TalkEventManager is not there; taken for none, the meter and the numbers stay on the screen in talks".
local function note_talk(why) note_camera("talk", why, "in talks") end

-- Nor whether a ferrystone takes him away; why: Warp.look's. "warp: app.FerrystoneFlowController is not there; taken
-- for none, the meter and the numbers stay on the screen while a ferrystone takes him away".
local function note_warp(why) note_camera("warp", why, "while a ferrystone takes him away") end

-- `debug` was switched on: the errors caught while it was off are not in debug.log, but they counted as told. What
-- still fails is told from now on as if for the first time, and so is how it stands with the game's screen.
local function tell_afresh()
    Hook.count_afresh()
    S.renderer_state, S.picture_told, S.camera_told = nil, nil, nil
end

function DebugLog.init(env)
    S, settings, guard = env.S, env.settings, env.guard
    LOG_FILE, COLLECT_FILE = env.data .. "debug.log", env.data .. "collect.jsonl"
    STAT_AFTER_PAUSE = env.stat_after_pause
    -- HiddenScreens.gone() and .invalid() as debug.log last told them (note_gone), and gauges.gone() and .invalid()
    -- (note_bars_gone). Taken anew at each load: a load that loads those modules anew starts their counts at 0 (an
    -- old baseline would give a negative count, or hide the drops until the counts caught up with it), and a load
    -- that keeps them has nothing untold (each frame tells what it dropped).
    S.hidden_gone, S.hidden_invalid = HiddenScreens.gone(), HiddenScreens.invalid()
    S.bars_gone, S.bars_invalid = gauges.gone(), gauges.invalid()
    -- With `debug` on, the lines tell_reuse wrote in this game session, of each kind (a reload keeps them).
    S.reuse_told = S.reuse_told or { enemy = 0, other = 0 }
    S.collect_cost = collect_cost()
end

DebugLog.log_line, DebugLog.tell = log_line, tell
DebugLog.write_collect, DebugLog.collecting = write_collect, collecting
DebugLog.collector_meet, DebugLog.stat_sample, DebugLog.log_collect_cost = collector_meet, stat_sample, log_collect_cost
DebugLog.note_gone, DebugLog.note_bars_gone, DebugLog.tell_reuse = note_gone, note_bars_gone, tell_reuse
DebugLog.note_renderer, DebugLog.tell_afresh = note_renderer, tell_afresh
DebugLog.log_elements, DebugLog.table_read, DebugLog.note_picture = log_elements, table_read, note_picture
DebugLog.note_talk, DebugLog.note_warp = note_talk, note_warp

return DebugLog
