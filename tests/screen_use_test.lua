package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

-- The mod's screen used by the player in the running mod: the fights he reads while the world stands, the settings he
-- changes, the questions, the keys that wait, by the keyboard, by the gamepad and by the mouse. How it comes and goes
-- and what happens when something fails: screen_frame_test.lua.
local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local json_decode = require("json_decode")
local Keepers = require("stubs/keepers")
local Run = require("running_mod")
local ui, R, B = Run.ui, Run.R, Run.B
local HELD, FREE = Run.HELD, Run.FREE
local frame, frames, press, until_phase = Run.frame, Run.frames, Run.press, Run.until_phase

local LEFT, UP, RIGHT, DOWN, PGUP, PGDN = 0x25, 0x26, 0x27, 0x28, 0x21, 0x22
local F, ENTER, BACK, DEL, KEY_R, ESC, F6, F7, F8, KEY_K = 0x46, 0x0D, 0x08, 0x2E, 0x52, 0x1B, 0x75, 0x76, 0x77, 0x4B
local SETTINGS_FILE, HISTORY_FILE = "DD2DamageMeter/settings.json", "DD2DamageMeter/history.json"

local function mod(name) return require("DD2DamageMeter/" .. name) end

local function seconds(s)
    for _ = 1, math.floor(s * 10 + 0.5) do frame(0.1) end
end

local function close()
    Run.leave()
    until_phase("closed")
end

local function open(root)
    press(root == "journal" and F7 or F8)
    until_phase("open")
end

local function world(o)
    local W = Run.world(o)
    frames(3)
    return W
end

-- The settings open on that row.
local function on_row(page, row, col, W)
    W = W or Run.open("settings")
    W.S.screen.at.settings = { page = page, inside = true, rows = { [page] = row }, col = col }
    W.S.screen.at.root, W.S.screen.at.depth = "settings", 3
    frame()
    return W
end

local function saved(key) return (R.json_files[SETTINGS_FILE] or {})[key] end

-- The file with the fights as it would be read at a start.
local function on_disk()
    local text = R.files[HISTORY_FILE]
    return text and #json_decode(text) or 0
end

local function dealt(snap)
    local sum = 0
    for _, s in pairs(snap.actors) do sum = sum + s.dealt end
    return sum
end

-- The fights ----------------------------------------------------------------------------------------

test("reading in the middle of a fight: its time, its end after quiet and its DPS stand still", function()
    for _, root in ipairs({ "journal", "settings" }) do
        local W = world()
        local from = W.S.t
        Run.blow(1000)
        seconds(4)                             -- of a fight without the battle mode
        local fight = W.S.fight
        eq(fight ~= nil, true, "the fight")
        open(root)
        local stood = W.S.t
        seconds(30)
        eq(W.S.fight, fight, root .. ": still open after 30 s of reading"); eq(W.S.t, stood, "the world stood")
        close()
        seconds(2)
        Run.blow(1000)
        seconds(10.5)
        eq(W.S.fight, nil, root .. ": over 10 s after the last blow")
        local snap = W.S.history:get(1)
        near(snap.duration, W.S.t - from - 10.5, 0.2, "none of the reading in it")
        eq(snap.duration < 9, true, "its time: " .. snap.duration); eq(dealt(snap), 2000)
        eq(Run.errors(), "0 nil")
    end
end)

-- A battle: a blow of 1000 after a second, its end one second later, and `after` more.
local function battle(W, after)
    Run.battle(true)
    local from = W.S.t
    seconds(1)
    Run.blow(1000)
    seconds(1)
    Run.battle(false)
    local to = W.S.t
    seconds(after)
    return from, to
end

test("the journal opened right after a battle has that fight, and it is kept once", function()
    for _, way in ipairs({ { F7 }, { F8, F7 } }) do
        local W = world({ settings = { history_file = true } })
        local from, to = battle(W, 1)
        eq(W.S.history:count(), 0, "the clock still waits")
        for _, vk in ipairs(way) do
            press(vk)
            until_phase("open")
        end
        eq(W.S.history:count(), 1, "the fight is there"); eq(Run.at(), "journal 2 fight 1")
        eq(Run.has("Goblin"), true, "in the list")
        local seen = W.S.history:get(1)
        near(seen.duration, to - from, 1e-6, "with its end"); eq(dealt(seen), 1000, "and all of its damage")
        eq(seen.detail ~= nil, true, "and what an opened one shows")
        close()
        open("journal")                        -- again within the wait
        eq(W.S.history:count(), 1, "still one"); eq(W.S.mode, "live", "not at its end yet: the world stands")
        close()
        seconds(4)
        eq(W.S.fight, nil, "over"); eq(W.S.mode, "summary"); eq(W.S.history:count(), 1, "kept once")
        near(W.S.history:get(1).duration, to - from, 1e-6, "as long"); eq(dealt(W.S.history:get(1)), 1000)
        eq(W.S.session:total().session.fights, 1, "once in the session")
        Run.leave()
        seconds(3)
        eq(on_disk(), 1, "written"); eq(Run.errors(), "0 nil")
    end
end)

test("a battle that ends while the world goes black for the journal is in it as it opens", function()
    local W = world()
    Run.fight(1)
    W.goblin = Run.char("ch221000_00_16", { name = "Harpy", id = 221000, hostile = true, hp = 100000 })
    Run.battle(true)
    Run.blow(777)
    seconds(1)
    press(F7)
    eq(Run.phase(), "dark"); eq(W.S.history:count(), 1, "the battle goes on")
    Run.battle(false)
    eq(Run.phase(), "dark", "it ends in the black")
    until_phase("open")
    eq(W.S.history:count(), 2); eq(Run.at(), "journal 2 fight 1"); eq(Run.has("777"), true, "its page")
    close()
    seconds(4)
    eq(W.S.history:count(), 2, "kept once"); eq(W.S.session:total().session.fights, 2, "in the session too")
    eq(Run.errors(), "0 nil")
end)

test("a fight whose end waits comes into the session when the journal was switched on in the settings meanwhile", function()
    local W = world({ settings = { journal = false } })
    battle(W, 0.5)
    open("settings")
    eq(W.S.session:total(), nil, "off: not counted")
    W.S.settings:set("journal", true)
    close()
    open("journal")
    eq(W.S.history:count(), 1); eq(W.S.mode, "live", "its end still waits")
    eq(W.S.session:total() ~= nil and W.S.session:total().session.fights, 1, "the session has it")
    close()
    seconds(4)
    eq(W.S.session:total().session.fights, 1, "once"); eq(Run.errors(), "0 nil")
end)

test("a battle that comes back after the journal goes on as the fight in it, exactly as without the journal", function()
    local BACK_AGAIN = {
        { "the battle", function(W) W.mode = 2 end, 1, 1500 },
        { "a blow on the same enemy", function() Run.blow(500) end, 1, 2000 },
        { "a blow on another enemy", function(W) Run.blow(500, { victim = W.other }) end, 2, 2000 },
    }
    for _, c in ipairs(BACK_AGAIN) do
        for _, journal in ipairs({ false, true }) do
            local W = world()
            W.other = Run.char("ch221000_00_16", { name = "Harpy", id = 221000, hostile = true, hp = 100000 })
            local what = c[1] .. (journal and ", the journal between" or "")
            local from, to = battle(W, 1)
            local fight = W.S.fight
            if journal then
                open("journal")
                eq(W.S.history:count(), 1, what .. ": in the journal")
                close()
            end
            c[2](W)
            frame()
            eq(W.S.fight == fight, c[3] == 1, what .. ": the same fight goes on, or another")
            W.mode = 2
            seconds(1)
            Run.blow(500, { victim = c[3] == 2 and W.other or nil })
            W.mode = 0
            frame()
            local last = W.S.t
            seconds(4)
            local H = W.S.history
            eq(H:count(), c[3], what .. ": the fights"); eq(W.S.session:total().session.fights, c[3], what)
            local total = 0
            for i = 1, H:count() do total = total + dealt(H:get(i)) end
            eq(total, c[4], what .. ": every blow once")
            near(H:get(c[3]).duration, (c[3] == 1 and last or to) - from, 1e-6, what .. ": its time")
            eq(Run.errors(), "0 nil")
        end
    end
end)

test("a fight whose end waits while it might still be the one before: its own in the journal, and kept once", function()
    local W = world()
    battle(W, 5)
    eq(W.S.history:count(), 1, "the first one, its enemy alive")
    Run.battle(true)
    Run.blow(10, { victim = W.player, attacker = W.goblin })
    frame(0.1)
    eq(W.S.returning ~= nil, true, "no blow of the party's yet")
    Run.battle(false)
    open("journal")
    eq(W.S.history:count(), 2, "both in the journal")
    close()
    Run.battle(true)
    Run.blow(500)
    W.mode = 0
    seconds(4)
    eq(W.S.history:count(), 2, "still two"); eq(dealt(W.S.history:get(2)), 1000, "the first as it was")
    eq(Run.errors(), "0 nil")
end)

test("a battle without a blow does not come into the journal; a fight of blows alone comes after its 10 s", function()
    local W = world()
    Run.battle(true)
    frames(30)
    Run.battle(false)
    open("journal")
    eq(W.S.history:count(), 0, "nothing to show"); eq(Run.at(), "journal 1"); eq(Run.has("No fights yet"), true)
    close()
    seconds(4)
    eq(W.S.history:count(), 0, "nor kept")
    Run.blow(1000)
    seconds(5)
    open("journal")
    eq(W.S.history:count(), 0, "5 s after the blow: it goes on")
    close()
    seconds(6)
    eq(W.S.history:count(), 1, "10 s after it: kept"); eq(Run.errors(), "0 nil")
end)

test("no fight, one, a hundred: the list, its ends, an opened one, and the neighbours of that", function()
    local W = world()
    open("journal")
    for _, vk in ipairs({ F, DOWN, PGDN, PGUP, KEY_R, DEL, LEFT, RIGHT }) do press(vk) end
    eq(Run.at():match("^%a+ 1"), W.S.screen.at.root .. " 1", "nothing to go into")
    close()
    -- one: the whole session over it
    Run.fight(1)
    open("journal")
    press(DOWN)
    eq(Run.at(), "journal 2 fight 1", "the last one")
    press(UP)
    eq(Run.at(), "journal 2 fight 0"); eq(Run.has("Whole Session"), true)
    press(UP)
    eq(Run.at(), "journal 2 fight 0", "the first one")
    press(PGDN) press(ENTER)
    eq(Run.at(), "journal 3 fight 1 enemies 1", "opened on the enemies")
    press(PGUP)
    eq(Run.at():match("^journal 3 fight 0"), "journal 3 fight 0", "the session, without going back")
    close()
    -- a hundred and more: the oldest fall out
    Run.fight(104)
    open("journal")
    local count = W.S.history:count()
    eq(count, 100, "as many as are kept")
    ui.keys_down[DOWN] = true
    frames(60 * 12)                            -- a held arrow goes on by itself
    ui.keys_down[DOWN] = nil
    frame()
    eq(Run.at(), "journal 2 fight 100", "the oldest")
    press(ENTER) press(PGDN)
    eq(Run.at():match("^journal 3 fight 100"), "journal 3 fight 100")
    press(PGUP)
    eq(Run.at():match("^journal 3 fight 99"), "journal 3 fight 99"); eq(Run.errors(), "0 nil")
end)

test("a fight kept while the list is on another one: the choice stays with that, the oldest falls out", function()
    local W = world()
    Run.fight(100)
    open("journal")
    for _ = 1, 4 do press(DOWN) end
    press(F)
    local at = W.S.screen.at
    local shown = W.S.history:get(5)
    eq(Run.at():match("fight 5"), "fight 5")
    -- as the end of a fight that was still open keeps it
    local function keep()
        W.S.fight = nil
        mod("main/screen_frame").fight_kept(W.S.history:get(1), nil)
        frame()
    end
    W.S.history:push(W.S.history:get(1))
    keep()
    eq(at.fight, 6, "one further down"); eq(W.S.history:get(6), shown, "the same fight"); eq(at.depth, 3)
    at.fight = 100
    frame()
    W.S.history:push(W.S.history:get(1))
    keep()
    eq(at.fight, 100, "on the oldest there is, when that one fell out"); eq(Run.phase(), "open")
    eq(Run.errors(), "0 nil")
end)

test("the start over of the session: asked first, on No; the fights stay", function()
    local W = Run.open("journal", { fights = 3 })
    press(UP)
    eq(W.S.session:total().session.fights, 3); eq(Run.text("Whole Session") ~= nil, true)
    press(KEY_R)
    eq(Run.at(), "journal 2 fight 0, start_over? no")
    press(ENTER)
    eq(Run.at(), "journal 2 fight 0", "No"); eq(W.S.session:total() ~= nil, true)
    press(DEL)
    eq(Run.at(), "journal 2 fight 0", "Del is not for that")
    press(KEY_R) press(BACK)
    eq(Run.at(), "journal 2 fight 0", "back is No")
    press(F) press(KEY_R) press(UP) press(F)
    eq(W.S.session:total(), nil, "started over"); eq(W.S.history:count(), 3, "the fights are there")
    eq(Run.at(), "journal 2 fight 1", "the session's row is gone")
    eq(Run.text("Whole Session"), nil, "from the list too")
    close()
    Run.fight(1)
    eq(W.S.session:total().session.fights, 1, "and it counts anew"); eq(Run.errors(), "0 nil")
end)

-- How many fights the session's line in the list says, nil without one.
local function session_line(W)
    for _, s in ipairs(W.rec.texts()) do
        local fights = s:match("^(%d+ fights?), ")
        if fights then return fights end
    end
    return nil
end

test("another character's save loaded without quitting: each has a session, the list has the fights of all", function()
    local W = world()
    local guts_ = W.player
    guts_.real_name = "Guts"
    seconds(2)
    Run.fight(2)
    local merigold = Run.char("ch000000_00", { name = "Merigold", id = 2891076981, hp = 1500, real = "Merigold" })
    local function load_save(who)
        Run.loading(function() seconds(1) end, who)
        seconds(1)
    end
    -- loaded in the middle of a fight of his
    Run.battle(true)
    Run.blow(10, { victim = Run.char("ch221000_00_16", { name = "Harpy", id = 221000, hostile = true, hp = 100000 }) })
    seconds(1)
    W.mode = 0
    load_save(merigold)
    open("journal")
    eq(session_line(W), nil, "she has fought nobody"); eq(Run.at(), "journal 2 fight 1", "the list is there")
    close()
    Run.fight(4)
    open("journal")
    eq(session_line(W), "4 fights", "hers"); eq(W.S.history:count(), 7, "the fights of both")
    close()
    load_save(guts_)
    open("journal")
    eq(session_line(W), "3 fights", "his again, with the one the load cut off")
    -- started over: his alone
    press(UP) press(KEY_R) press(UP) press(F)
    eq(session_line(W), nil, "started over"); eq(W.S.history:count(), 7, "the fights stay")
    close()
    load_save(merigold)
    open("journal")
    eq(session_line(W), "4 fights", "hers is as it was"); eq(Run.errors(), "0 nil")
end)

test("the game's language changed in the middle of a run: one session, one row, under the name shown now", function()
    local W = world()
    W.player.real_name = "Guts"
    seconds(2)
    Run.fight(1)
    W.names[W.player] = "Gustave"
    seconds(2)
    Run.fight(1)
    open("journal")
    press(UP)
    eq(session_line(W), "2 fights"); eq(Run.has("Gustave"), true, "as he is called now")
    eq(Run.has("Guts"), false, "no row under the other name")
    press(DOWN) press(DOWN)
    eq(Run.has("Guts"), true, "the fight before keeps the name it was written with")
    eq(Run.errors(), "0 nil")
end)

test("the name that could be read only after the fight had begun, or ended: the fight is on the page shown", function()
    for _, when in ipairs({ "begun", "ended", "seen" }) do
        local W = world()
        local guts_ = W.player
        guts_.real_name = "Guts"
        seconds(2)
        Run.fight(1)
        -- the same save again, by now in another language, and his record is not there at once
        guts_.real_name = nil
        W.names[guts_] = "Gustave"
        Run.loading(function() seconds(1) end)
        W.goblin = Run.char("ch221000_00_16", { name = "Harpy", id = 221000, hostile = true, hp = 100000 })
        frame()
        Run.battle(true)
        Run.blow(50)
        frame()
        if when == "begun" then guts_.real_name = "Guts" seconds(2) end
        Run.battle(false)
        seconds(3.2)
        if when == "seen" then
            open("journal")
            eq(session_line(W), "1 fight", "by the shown name, he is another for now")
        end
        guts_.real_name = "Guts"
        seconds(2)
        if when ~= "seen" then open("journal") end
        eq(session_line(W), "2 fights", when); eq(Run.errors(), "0 nil")
    end
end)

test("the journal switched off in its row: its place says where to turn it on, and it can be", function()
    local W = on_row("general", "fight_journal")
    local before = W.v.journal
    eq(before, true)
    press(LEFT)
    for _ = 1, 3 do if W.v.journal then press(LEFT) end end
    eq(W.v.journal, false, "off by the arrows")
    press(BACK) press(BACK) press(UP)
    eq(Run.at(), "journal 1"); eq(Run.has("The fight journal is off"), true)
    press(F)
    eq(Run.at(), "journal 1", "nothing to go into"); eq(Run.phase(), "open")
    close()
    press(F7)
    frames(5)
    eq(Run.phase(), nil, "its key does nothing")
    open("settings")
    press(F)
    eq(Run.at(), "settings 3 general fight_journal", "still on its row")
    press(RIGHT)
    eq(W.v.journal, true, "on again"); eq(Run.errors(), "0 nil")
end)

-- The world meanwhile -------------------------------------------------------------------------------

test("what does not go by the world's time goes on: the party, the game's language, the saving", function()
    local W = world({ settings = { language = "auto" } })
    open("settings")
    local stood, reads = W.S.t, #R.calls_of("getName(app.Character)")
    frames(180)
    eq(#R.calls_of("getName(app.Character)") - reads >= 3, true, "the party is read every second")
    R.method("via.gui.GUISystem", "get_MessageLanguage", function() return 6 end, { static = true })
    frames(150)
    eq(W.M.info().language, "ru", "the game's language is followed"); eq(Run.has("Настройки"), true, "at once")
    press(F) press(DOWN) press(DOWN) press(DOWN) press(UP)
    W.S.settings:set("damage_numbers_size", 1.3)
    eq(saved("damage_numbers_size"), nil)
    frames(330)
    eq(saved("damage_numbers_size"), 1.3, "saved after 5 s"); eq(W.S.t, stood, "the world stood")
    eq(Run.errors(), "0 nil")
end)

test("the summary's time to hide counts from the closing, and stands while it is open", function()
    local W = world({ settings = { summary_autohide = 5 } })
    Run.fight(1)
    eq(W.S.mode, "summary"); eq(W.S.hidden, false, "shown")
    open("journal")
    seconds(20)
    close()
    local closed = W.S.t
    seconds(3.7)                             -- the world has been coming up from the black for a second
    eq(W.S.hidden, false, "less than 5 s after it: " .. W.S.t - closed)
    seconds(1)
    eq(W.S.hidden, true, "5 s after it: " .. W.S.t - closed)
end)

test("nothing of the world is read or drawn under it, and a blow there makes no number", function()
    local W = world({ settings = { damage_numbers = true } })
    Run.blow(1000)
    frames(30)
    local gauges, read = mod("game/gauges"), 0
    local boss = gauges.boss
    gauges.boss = function(...) read = read + 1 return boss(...) end
    frames(5)
    eq(read > 0, true, "read in the world")
    open("settings")
    read = 0
    local points, point = 0, { x = 1, y = 2, z = 3 }
    local place = setmetatable({}, { __index = function(_, k) points = points + 1 return point[k] end })
    Run.blow(1000, { point = place })
    frames(20)
    eq(read, 0, "not the bars"); eq(points, 0, "nor the place of a blow"); eq(#W.S.numbers.items, 0, "no number")
    eq(#W.rec.calls_of("back", "back"), 0, "no backing under it")
    close()
    frames(5)
    eq(read > 0, true, "again after it")
    Run.blow(1000, { point = place })
    eq(#W.S.numbers.items, 1, "a blow has its number again"); eq(Run.errors(), "0 nil")
end)

-- The settings --------------------------------------------------------------------------------------

test("a value is there at once and saved by itself; what reads it knows in the same frame", function()
    local W = on_row("meter", "meter_size")
    local before = W.v.meter_size
    press(RIGHT)
    near(W.v.meter_size, before + 0.1, 1e-9, "the next mark"); eq(Run.has("110"), true, "in its row")
    eq(saved("meter_size"), nil, "not on the disk yet")
    seconds(5.5)
    near(saved("meter_size"), before + 0.1, 1e-9, "by itself, the screen still open")
    ui.keys_down[RIGHT] = true
    frames(120)
    ui.keys_down[RIGHT] = nil
    frame()
    near(W.v.meter_size, 1.5, 1e-9, "held on it goes to the end")
    press(KEY_R)
    near(W.v.meter_size, 1, 1e-9, "the row's own reset, without a question")
    eq(Run.at(), "settings 3 meter meter_size")
    close()
    eq(Run.errors(), "0 nil")
end)

test("another language: every text of the screen and of the journal's models is in it in the next frame", function()
    local W = Run.open("journal", { fights = 1 })
    eq(Run.has("Whole Session"), true)
    on_row("general", "language", nil, W)
    eq(Run.has("Fight Journal"), true)
    for _ = 1, 3 do if W.v.language ~= "ru" then press(RIGHT) end end
    eq(W.v.language, "ru"); eq(Run.has("Журнал боёв"), true); eq(Run.has("Fight Journal"), false)
    press(F7)
    eq(Run.has("Вся сессия"), true); eq(Run.has("Whole Session"), false); eq(Run.errors(), "0 nil")
end)

test("a switch by a confirm, a cell of the table by the arrows and a confirm", function()
    local W = on_row("numbers", "player_numbers")
    W.S.screen.at.settings.rows.numbers = nil
    on_row("meter", "summary_autohide", nil, W)
    on_row("sections", "section_heal", 1, W)
    local live, after = W.v.live_heal, W.v.summary_heal
    press(F)
    eq(W.v.live_heal, not live, "in the fight"); eq(W.v.summary_heal, after)
    press(RIGHT) press(F)
    eq(W.v.summary_heal, not after, "after it"); eq(Run.at(), "settings 3 sections section_heal 2")
    press(KEY_R)
    eq(W.v.summary_heal, after, "the reset of that cell"); eq(W.v.live_heal, not live, "alone")
    eq(Run.errors(), "0 nil")
end)

local CHANGED = { toggle_key = F7, journal_key = F6, meter_size = 1.5, window_x = 700, window_y = 100,
    damage_numbers = false, signs_status = "off", history_file = true, summary_after_fight = false }

local function is_reset(W)
    for key, default in pairs(mod("settings").DEFAULTS) do
        if key ~= "language" and key ~= "history_file" then eq(W.v[key], default, key) end
    end
    eq(W.S.settings.placed, false, "the meter is where nobody has put it")
    eq(W.v.language, "en", "the language stays"); eq(W.v.history_file, true, "the fights go on being saved")
end

test("the reset of all: a question that starts on No; then every setting is as new and no fight is lost", function()
    for _, o in ipairs({ {}, { engine = true }, { display = { 3840, 2160 } } }) do
        local W = Run.open("settings", { fights = 2, settings = CHANGED, engine = o.engine, display = o.display })
        seconds(3)
        local file = R.files[HISTORY_FILE]
        eq(on_disk(), 2, "the fights are on the disk")
        press(DEL)
        eq(Run.at(), "settings 2 general, reset? no")
        for _, no in ipairs({ F, BACK }) do
            press(no)
            eq(Run.at(), "settings 2 general"); eq(W.v.window_x, 700, "No")
            press(DEL)
        end
        press(DOWN)
        eq(Run.at(), "settings 2 general, reset? no", "already there")
        press(UP) press(F)
        is_reset(W)
        eq(Run.at(), "settings 2 general"); eq(Run.held(), HELD, "the screen is there, the game held")
        eq(W.S.history:count(), 2, "the fights"); eq(W.S.session:total().session.fights, 2, "the session")
        eq(R.files[HISTORY_FILE], file, "and their file")
        close()
        seconds(6)
        eq(saved("toggle_key"), F6, "saved"); eq(saved("window_x"), nil, "with no place of the meter")
        -- the keys are the first ones again
        open("journal")
        eq(Run.at(), "journal 2 fight 1", "the journal by F7")
        close()
        local hidden = W.S.hidden
        press(F6)
        eq(W.S.hidden, not hidden, "the meter by F6"); eq(Run.errors(), "0 nil")
    end
end)

test("after a reset the fights are there at the next start too; a journal that is off stays off", function()
    local W = Run.open("settings", { fights = 1, settings = CHANGED })
    W.S.settings:set("journal", false)
    press(DEL) press(UP) press(F)
    eq(W.S.settings.placed, false, "reset"); eq(W.v.journal, false, "but for the journal")
    close()
    seconds(6)
    local text = R.files[HISTORY_FILE]
    Run.reset()
    R.json_files[HISTORY_FILE] = json_decode(text)
    W = Run.reload("new")
    -- the file has the enemy's kind, its name is the game's
    mod("game/names_game").remember_enemy("ch220001_00", "Goblin")
    frames(5)
    eq(W.S.settings.placed, false, "the settings of the reset"); eq(W.v.meter_size, 1, "all of them")
    W.S.settings:set("journal", true)
    frame()
    open("journal")
    eq(Run.at(), "journal 2 fight 1")
    eq(Run.has("Goblin"), true, "with its enemy"); eq(Run.has("Casca"), true, "and the party")
    eq(Run.errors(), "0 nil")
end)

-- A key that is waited for ---------------------------------------------------------------------------

local function waiting(row, W)
    W = on_row("keys", row or "journal_key", nil, W)
    press(F)
    eq(W.S.screen.waits, row or "journal_key", "it waits"); eq(mod("ui/menu").capturing(), true)
    return W
end

test("a new key: the next press is it, does nothing else, and opens the journal from then on", function()
    local W = waiting()
    eq(Run.has("Press a Key"), true)
    press(KEY_K)
    eq(W.v.journal_key, KEY_K); eq(W.S.screen.waits, nil); eq(Run.at(), "settings 3 keys journal_key")
    press(KEY_K)
    eq(Run.at(), "journal 2 fight 1" and Run.at(), "it is the journal's key now")
    eq(W.S.screen.at.root, "journal")
    close()
    press(F7)
    frames(3)
    eq(Run.phase(), nil, "the old one is free")
    press(KEY_K)
    until_phase("open")
    seconds(6)
    eq(saved("journal_key"), KEY_K, "saved"); eq(Run.errors(), "0 nil")
end)

test("the wait is ended by Esc, by a click, by the circle and with the screen; the key stays", function()
    for what, out in pairs({ Esc = function() press(ESC) end, ["a click"] = function() Run.click() end,
            ["the right button"] = Run.right, circle = function() Run.pad(B.circle) end }) do
        local W = waiting()
        out()
        eq(W.S.screen.waits, nil, what); eq(mod("ui/menu").capturing(), false, what); eq(W.v.journal_key, F7, what)
        eq(Run.at(), "settings 3 keys journal_key", what .. ": on its row"); eq(Run.phase(), "open", what)
        press(UP)
        eq(Run.at(), "settings 3 keys toggle_key", what .. ": and the keys are the screen's again")
    end
    local W = waiting()
    Run.chord()
    eq(W.S.screen.waits, "journal_key", "no other button ends it"); eq(Run.phase(), "open")
    W.careless = true
    W.G.menu(true)
    frame()
    eq(Run.phase(), nil, "a menu of the game's"); eq(mod("ui/menu").capturing(), false)
    W.G.menu(false)
    frames(2)
    W.careless = false
    eq(Run.held(), FREE)
    press(KEY_K)
    eq(W.v.journal_key, F7, "no key is taken after it"); eq(Run.errors(), "0 nil")
end)

test("the key of another setting is not taken; one of the screen's own is, and Backspace of the wait's", function()
    local W = waiting()
    press(F8)
    eq(W.v.journal_key, F7); eq(W.S.screen.waits, "journal_key", "it waits on"); eq(Run.phase(), "open")
    press(F6)
    eq(W.S.screen.waits, "journal_key"); eq(W.S.hidden, false, "nor does it hide the meter")
    press(DOWN)
    eq(W.v.journal_key, DOWN, "an arrow can be one"); eq(Run.at(), "settings 3 keys journal_key", "and moved nothing")
    press(DOWN)
    eq(Run.at() ~= "settings 3 keys journal_key", true, "on the screen it is the arrow"); eq(Run.phase(), "open")
    close()
    press(DOWN)
    until_phase("open")
    eq(W.S.screen.at.root, "journal", "outside it opens"); eq(Run.errors(), "0 nil")
end)

test("asked for with the gamepad a key of the keyboard is waited for, and that is said", function()
    local W = on_row("keys", "toggle_key")
    Run.pad(B.cross)
    eq(W.S.screen.waits, "toggle_key"); eq(W.S.screen.by_pad, true)
    eq(Run.has("Press a Key on the Keyboard"), true)
    Run.pad(B.down)
    eq(W.S.screen.waits, "toggle_key", "no button is a key")
    press(KEY_K)
    eq(W.v.toggle_key, KEY_K); eq(W.S.hidden, false, "that press does not hide the meter"); eq(Run.errors(), "0 nil")
end)

test("REFramework's menu opened or closed ends the wait, and the key that does it is not taken", function()
    local INSERT = 0x2D
    for _, before in ipairs({ false, true }) do
        local W = Run.open("settings")
        ui.drawing_ui = before
        frame()
        waiting(nil, W)
        ui.drawing_ui = not before
        press(INSERT)
        local what = before and "closed" or "opened"
        eq(W.S.screen.waits, nil, what); eq(mod("ui/menu").capturing(), false, what)
        eq(W.v.journal_key, F7, what .. ": the key stays"); eq(Run.phase(), "open", what)
        eq(Run.at(), "settings 3 keys journal_key", what)
        ui.drawing_ui = false
        frame()
        eq(Run.errors(), "0 nil", what)
    end
end)

test("a meter's key that is one of the screen's own is only that there, and the meter's again after it", function()
    for _, vk in ipairs({ DOWN, F, ENTER, KEY_R, DEL, BACK }) do
        local W = world({ settings = { toggle_key = vk } })
        Run.fight(1)
        eq(W.v.toggle_key, vk); eq(W.S.hidden, false)
        open("settings")
        press(vk)
        eq(W.S.hidden, false, vk .. ": on the screen")
        Run.leave()
        until_phase("closed")
        frames(3)
        eq(W.S.hidden, false, vk .. ": nor by the closing")
        press(vk)
        eq(W.S.hidden, true, vk .. ": in the world"); eq(Run.errors(), "0 nil")
    end
end)

-- The gamepad ---------------------------------------------------------------------------------------

test("the gamepad alone: into a fight, its tabs, its neighbours, back, the settings, a value, out", function()
    local W = world()
    Run.fight(3)
    Run.chord()
    until_phase("open")
    Run.pad(B.down)
    eq(Run.at(), "journal 2 fight 2", "the cross")
    Run.pad(B.cross)
    eq(Run.at(), "journal 3 fight 2 enemies 1")
    Run.pad(B.r1)
    eq(Run.at(), "journal 3 fight 2 skills 1", "R1")
    Run.pad(B.l1) Run.pad(B.l1)
    eq(Run.at(), "journal 3 fight 2 summary 1", "L1")
    Run.pad(B.r2)
    eq(Run.at():match("fight 3"), "fight 3", "R2: an older one")
    Run.pad(B.l2)
    eq(Run.at():match("fight 2"), "fight 2", "L2")
    Run.pad(B.circle) Run.pad(B.circle)
    eq(Run.at(), "journal 1")
    Run.pad(B.down) Run.pad(B.cross) Run.pad(B.cross)
    eq(Run.at(), "settings 3 general language")
    local language = W.v.language
    Run.pad(B.right)
    eq(W.v.language ~= language, true, "a value")
    Run.pad(B.square)
    eq(W.v.language, "auto", "the square: its reset")
    Run.pad(B.circle) Run.pad(B.square)
    eq(Run.at(), "settings 2 general, reset? no", "among the sections: of all")
    Run.pad(B.circle)
    eq(Run.at(), "settings 2 general")
    Run.chord()
    until_phase("closed")
    eq(Run.held(), FREE); eq(Run.errors(), "0 nil")
end)

test("the touchpad is the game's: it opens the map, nothing of the mod's", function()
    local TOUCH = 65536
    local W = world()
    Run.pad(TOUCH)
    frames(5)
    eq(Run.phase(), nil); eq(#W.G.asked, 0)
    open("journal")
    Run.pad(TOUCH)
    frames(5)
    eq(Run.phase(), "open", "nor closes it"); eq(Run.held(), HELD); eq(Run.errors(), "0 nil")
end)

-- The tags of the signs drawn in this frame, in order.
local function signs(W)
    local list = {}
    for _, c in ipairs(W.rec.calls_of("key")) do list[#list + 1] = c.tag end
    table.sort(list)
    return table.concat(list, " ")
end

test("the signs are those of what was touched last: the gamepad, a key, the mouse", function()
    local W = Run.open("settings")
    local keys = signs(W)
    eq(keys ~= "" and keys:find("R_", 1, true), nil, "opened with a key: " .. keys)
    Run.pad(B.down)
    local pads = signs(W)
    eq(pads:find("R_D", 1, true) ~= nil and pads:find("R_L", 1, true) ~= nil, true, "the gamepad's: " .. pads)
    press(DOWN)
    eq(signs(W), keys, "a key")
    Run.pad(B.down)
    eq(signs(W), pads)
    W.P.x = W.P.x + 5
    frame()
    eq(signs(W), keys, "the mouse moved")
    -- the page of the keys has the keyboard's, whatever is used
    on_row("keys", "journal_key", nil, W)
    Run.pad(B.down)
    for _, name in ipairs({ "F6", "F7", "F8" }) do eq(Run.has(name), true, name .. ", its own") end
    eq(signs(W):find("R_L", 1, true) ~= nil, true, "the hints under it the gamepad's"); eq(Run.errors(), "0 nil")
end)

-- The mouse -----------------------------------------------------------------------------------------

test("the mouse: over a row it chooses, a press confirms, the wheel scrolls, the right button is back", function()
    local W = Run.open("settings")
    eq(W.P.pointer, true, "the game's pointer")
    Run.point("page:numbers")
    eq(Run.at(), "settings 2 numbers", "hovered")
    Run.click("page:sections")
    eq(Run.at():match("^settings 3 sections section_enemies"), "settings 3 sections section_enemies", "gone in")
    frames(30)
    Run.click("cell:section_heal:2")
    local after = W.v.summary_heal
    eq(Run.at(), "settings 3 sections section_heal 2")
    eq(after, not mod("settings").DEFAULTS.summary_heal, "switched")
    Run.wheel(-1)
    eq(Run.at():match("section_%a+"), "section_armor", "the wheel to the player: down")
    Run.wheel(1)
    eq(Run.at():match("section_%a+"), "section_heal")
    Run.right()
    eq(Run.at(), "settings 2 sections")
    frames(30)
    -- the arrows of a value
    Run.click("page:meter")
    frames(30)
    Run.click("row:meter_size")
    frames(30)
    Run.click("more")
    near(W.v.meter_size, 1.1, 1e-9, "the right arrow")
    Run.click("less")
    near(W.v.meter_size, 1, 1e-9, "the left one")
    Run.right()
    frames(30)
    Run.click("root:journal")
    eq(Run.at(), "journal 1", "another column")
    Run.right()
    until_phase("closed")
    eq(W.P.pointer, false, "the pointer goes with it"); eq(Run.errors(), "0 nil")
end)

test("the mouse in the journal: a fight, its tabs, a row in it; a question by its answers", function()
    local W = Run.open("journal", { fights = 3 })
    Run.point("fight:3")
    eq(Run.at(), "journal 2 fight 3")
    Run.click("fight:2")
    eq(Run.at(), "journal 3 fight 2 enemies 1", "opened")
    frames(30)
    Run.click("tab:skills")
    eq(Run.at():match("skills"), "skills")
    Run.click("sel:2")
    eq(Run.at(), "journal 3 fight 2 skills 2")
    Run.right()
    frames(30)
    Run.click("fight:0")
    eq(Run.at():match("^journal 3 fight 0"), "journal 3 fight 0", "the session")
    press(KEY_R)
    Run.point("yes")
    eq(Run.at():match("start_over%? %a+"), "start_over? yes", "hovered")
    Run.click("no")
    eq(W.S.session:total() ~= nil, true); eq(W.S.screen.at.dialog, nil)
    press(KEY_R)
    Run.click("yes")
    eq(W.S.session:total(), nil, "started over"); eq(W.S.history:count(), 3); eq(Run.errors(), "0 nil")
end)

test("a mouse that stands still chooses nothing, wherever the rows go under it", function()
    local W = Run.open("settings")
    Run.point("page:numbers")
    press(DOWN)
    eq(Run.at(), "settings 2 enemy")
    frames(30)
    eq(Run.at(), "settings 2 enemy", "the keys' choice stays")
    press(F)
    local row = Run.at()
    frames(30)
    eq(Run.at(), row); eq(W.P.x > 0, true)
end)

-- The id of what the last frame drew under the mouse.
local function under(W)
    local id
    for _, h in ipairs(W.S.screen.hits) do
        if W.P.x >= h[2] and W.P.x < h[4] and W.P.y >= h[3] and W.P.y < h[5] then id = h[1] end
    end
    return id
end

test("to the gamepad and back to the mouse: the game puts the mouse in the middle, and that chooses nothing", function()
    for _, size in ipairs({ { 1920, 1080 }, { 3440, 1440 }, { 1280, 720 } }) do
        local W = Run.open("settings", { display = size })
        Run.point("page:sections")
        frames(3)
        eq(Run.at(), "settings 2 sections", "by the mouse"); eq(W.P.pointer, true, "the game's pointer is there")
        Run.pad(B.down)
        local at, pads = Run.at(), signs(W)
        eq(at ~= "settings 2 sections", true, "one further down: " .. at)
        frames(10)
        eq(W.P.pointer, false, "the game has hidden it"); eq(W.P.x, size[1] // 2 + 2, "and put the mouse in the middle")
        eq(Run.at(), at, "the gamepad's choice stays"); eq(signs(W), pads, "and its signs")
        Run.pad(B.down)
        at = Run.at()
        frames(10)
        eq(Run.at(), at, "and the next one")
        W.P.x = W.P.x + 5
        frame()
        eq(signs(W) ~= pads, true, "the mouse moved: the keyboard's signs"); eq(W.P.pointer, true, "the pointer again")
        eq(Run.errors(), "0 nil")
    end
end)

test("opened with the mouse at rest in the middle it chooses nothing, by the gamepad as by a key", function()
    for _, by in ipairs({ "pad", "key" }) do
        local W = world()
        Run.fight(8)
        frames(5)                                  -- the game holds the mouse in the middle, as it does in the world
        if by == "pad" then Run.chord() else press(F7) end
        until_phase("open")
        local at = Run.at()
        eq(at, "journal 2 fight 1", by .. ": on the newest fight")
        frames(30)
        eq(Run.at(), at, by .. ": and it stays there"); eq(W.P.pointer, by == "key", by .. ": the pointer")
        eq(W.S.pad.used, by == "pad", by .. ": what was used")
        eq(Run.errors(), "0 nil")
    end
end)

-- The rows of a list that are seen, from the top: their ids.
local function rows_seen(W, kind)
    local ids = {}
    for _, h in ipairs(W.S.screen.hits) do
        if h[1]:find("^" .. kind .. ":") then ids[#ids + 1] = h[1] end
    end
    return ids
end

-- A fight with so many kinds of enemy, opened on them.
local function crowd(n)
    local W = world()
    Run.battle(true)
    for i = 1, n do
        local one = Run.char("ch22" .. 1000 + i .. "_00_" .. i, { name = "Kind " .. i, id = 221000 + i, hostile = true,
            hp = 1000 * i })
        Run.blow(50, { victim = one })
        frame()
    end
    Run.battle(false)
    frame(3.1)
    open("journal")
    press(F)
    frames(20)
    return W
end

-- The two lists that are longer than their column, each with { a world with it, what is chosen, its rows, how many }.
local LONG = {
    { "fight", function() return Run.open("journal", { fights = 40 }) end, function(at) return at.fight end, 12, 40 },
    { "sel", function() return crowd(24) end, function(at) return at.sel end, 10, 24 },
}

test("a long list stands still under the mouse: the row it is on is chosen and stays so while it moves there", function()
    for _, list in ipairs(LONG) do
        local kind, make, chosen, shown, last = table.unpack(list)
        local W = make()
        local at = W.S.screen.at
        for _, to in ipairs({ chosen(at), last // 2, last }) do     -- at its top, somewhere in it, at its end
            while chosen(at) < to do press(DOWN) end
            local ids = rows_seen(W, kind)
            eq(#ids, shown, kind .. ": as many as have room")
            for i = shown, 1, -1 do
                Run.point(ids[i])
                for _ = 1, 6 do
                    W.P.x, W.P.y = W.P.x + 2, W.P.y + 1
                    frame()
                    eq(kind .. ":" .. chosen(at), ids[i], "row " .. i .. " from " .. to)
                    eq(under(W), ids[i], "it is still under the mouse")
                end
                eq(table.concat(rows_seen(W, kind), " "), table.concat(ids, " "), "the list has not moved")
            end
        end
        eq(Run.errors(), "0 nil")
    end
    local W = LONG[1][2]()
    Run.click("fight:9")
    eq(Run.at():match("fight %d+"), "fight 9", "a press opens the one it was on")
end)

test("the wheel goes through all of a long list, the list along; the mouse chooses when it moves again", function()
    for _, list in ipairs(LONG) do
        local kind, make, chosen, _, last = table.unpack(list)
        local W = make()
        local at = W.S.screen.at
        Run.point(rows_seen(W, kind)[4])
        local from = chosen(at)
        for i = from + 1, last do
            Run.wheel(-1)
            frames(3)
            eq(chosen(at), i, kind .. ": one further down, and it stays")
        end
        eq(rows_seen(W, kind)[1] ~= kind .. ":" .. from - 3, true, "the list has gone along")
        local there = under(W)
        W.P.x = W.P.x + 1
        frame()
        eq(kind .. ":" .. chosen(at), there, "what is under the mouse now")
        for i = chosen(at) - 1, 1, -1 do
            Run.wheel(1)
            frames(2)
            eq(chosen(at), i, kind .. ": and up again")
        end
        eq(Run.errors(), "0 nil")
    end
end)

test("the list of the fights begins anew when the journal is opened; its choice is in sight wherever it goes", function()
    local W = Run.open("journal", { fights = 40 })
    local at = W.S.screen.at
    local function in_sight(what)
        frames(30)
        eq(#rows_seen(W, "fight"), 12, what)
        local seen = false
        for _, id in ipairs(rows_seen(W, "fight")) do seen = seen or id == "fight:" .. at.fight end
        eq(seen, true, what .. ": fight " .. at.fight .. " is seen")
    end
    press(F)
    for _ = 1, 25 do press(PGDN) end
    eq(at.fight, 26, "from fight to fight inside one")
    press(BACK)
    in_sight("back from it")
    press(F)
    for _ = 1, 20 do press(PGUP) end
    press(BACK)
    in_sight("the other way")
    for _ = 1, 30 do press(DOWN) end
    in_sight("by the arrows")
    -- the other half and back: on the newest, with what is over it
    press(F8) press(F7)
    frames(30)
    eq(rows_seen(W, "fight")[1], "fight:0", "from its top"); eq(at.fight, 1)
    -- closed, and opened again before the world is back
    for _ = 1, 30 do press(DOWN) end
    press(F7)
    eq(Run.phase(), "go")
    press(F7)
    until_phase("open")
    eq(rows_seen(W, "fight")[1], "fight:0", "from its top too"); eq(at.fight, 1)
    -- a look at the settings from the first column: it is where it was
    for _ = 1, 30 do press(DOWN) end
    local ids = table.concat(rows_seen(W, "fight"), " ")
    press(BACK) press(DOWN)
    eq(Run.at(), "settings 1")
    press(UP) press(F)
    frames(30)
    eq(table.concat(rows_seen(W, "fight"), " "), ids); eq(at.fight, 31)
    eq(Run.errors(), "0 nil")
end)

test("with REFramework's menu open a mouse that stands still chooses nothing either", function()
    for _, told in ipairs({ true, false }) do     -- whether that menu tells where the mouse is
        local W = Run.open("journal", { fights = 40 })
        local at = W.S.screen.at
        ui.drawing_ui = true
        local function step(n)
            for _ = 1, n do
                local id = under(W)
                ui.hovered = id and { ["##dd2dm_at_" .. id] = true } or {}
                W.P.at_imgui = told and { x = W.P.x, y = W.P.y } or nil
                frame()
            end
        end
        W.P.x, W.P.y = 10, 10
        step(2)
        local hit = W.S.screen.hits
        for _, h in ipairs(hit) do
            if h[1] == "fight:9" then W.P.x, W.P.y = h[2] // 1 + 100, h[3] // 1 + 20 end
        end
        step(30)
        eq(at.fight, 9, "the row it was moved onto, and no other")
        if told then
            for i = 10, 20 do
                press(DOWN)
                step(3)
                eq(at.fight, i, "the keys' choice stays, also when the list goes along")
            end
            W.P.x = W.P.x + 1
            local id = under(W)
            step(1)
            eq("fight:" .. at.fight, id, "moved again: what is under it")
        end
        ui.drawing_ui, ui.hovered = false, {}
        eq(Run.errors(), "0 nil")
    end
end)

test("with REFramework's menu open its mouse chooses and confirms; closing that menu closes nothing", function()
    local W = Run.open("settings")
    ui.drawing_ui = true
    frame()
    ui.hovered["##dd2dm_at_page:numbers"] = true
    frame()
    eq(Run.at(), "settings 2 numbers", "hovered")
    ui.hovered = {}
    ui.press("##dd2dm_at_page:sections")
    frames(2)
    eq(Run.at():match("^settings 3 sections section_enemies"), "settings 3 sections section_enemies", "clicked")
    frames(30)
    ui.press("##dd2dm_at_cell:section_heal:1")
    local before = W.v.live_heal
    frames(2)
    eq(W.v.live_heal, not before, "a cell")
    ui.drawing_ui = false
    frames(2)
    eq(Run.phase(), "open"); eq(Run.held(), HELD); eq(ui.balanced(), true); eq(Run.errors(), "0 nil")
end)

-- What it costs -------------------------------------------------------------------------------------

test("closed it costs the reading of its keys; open, no model is built while nothing changes", function()
    local W = world()
    Run.fight(2)
    local reads = {}
    local is_down = reframework.is_key_down
    reframework.is_key_down = function(self, vk)
        reads[vk] = (reads[vk] or 0) + 1
        return is_down(self, vk)
    end
    frames(10)
    local n = 0
    for vk, times in pairs(reads) do
        n = n + 1
        eq(times, 10, "key " .. vk .. ": once a frame")
    end
    eq(n, 3, "the meter's key, the journal's and the settings'")
    reframework.is_key_down = is_down
    local built = 0
    for _, m in ipairs({ { "journal", "list" }, { "journal", "header" }, { "journal", "enemies" },
            { "journal_tabs", "summary" }, { "journal_tabs", "session" }, { "settings_view", "build" } }) do
        local own = mod(m[1])[m[2]]
        mod(m[1])[m[2]] = function(...) built = built + 1 return own(...) end
    end
    open("journal")
    press(F)
    frames(3)
    eq(built > 0, true)
    built = 0
    frames(120)
    eq(built, 0, "nothing changed, nothing is built")
    press(RIGHT) press(LEFT)
    local tabs = built
    eq(tabs <= 4, true, "a tab: only that: " .. tabs)
    Run.leave()
    until_phase("closed")
    built = 0
    frames(60)
    eq(built, 0, "nor when it is closed"); eq(Run.errors(), "0 nil")
end)

-- The files -----------------------------------------------------------------------------------------

test("a settings file of any kind: the screen opens, every page is there, and what the file says stays", function()
    local FILES = {
        ["between two marks and past them"] = { meter_size = 1.05, enemy_plate_size = 3,
            damage_numbers_size = 0.2, backdrop = 0.33, summary_autohide = 7 },
        ["no numbers"] = { meter_size = "abc", enemy_plate_size = 0 / 0, backdrop = {}, window_x = 1 / 0,
            journal_key = "x", signs_status = 5, journal = "yes", language = 3 },
        ["of 1.0.2"] = { scale = 1.2, bar_px = 6, outline = true, toggle_key = F6, journal_key = F7,
            damage_numbers = true, live_heal = false, show_allies = true, journal = true, language = "en" },
        ["of an older 2.0"] = { scale = 1.3, scale_by_display = true, renderer = "imgui", hidden_stats_size = 1.2,
            settings_key = F8, shadow = false, language = "en" },
        ["empty"] = {},
    }
    for what, file in pairs(FILES) do
        local W = Run.world({ json = file })
        frames(3)
        local before = W.v.meter_size
        open("settings")
        for _, page in ipairs(mod("settings_view").GROUPS) do
            W.S.screen.at.settings.page = page.id
            press(F)
            eq(Run.at():match("^settings 3 " .. page.id) ~= nil, true, what .. ": " .. page.id)
            for _ = 1, #page.keys do press(DOWN) end
            press(BACK)
        end
        eq(W.v.meter_size, before, what .. ": looking changes nothing"); eq(Run.errors(), "0 nil", what)
        if file.meter_size == 1.05 then
            near(W.v.meter_size, 1.05, 1e-9, "as the file has it")
            on_row("meter", "meter_size", nil, W)
            eq(Run.has("105"), true, "shown as it is")
            press(RIGHT)
            near(W.v.meter_size, 1.1, 1e-9, "from there to the next mark")
        end
        close()
        open("journal")
        close()
        seconds(6)
        eq(Run.errors(), "0 nil", what .. ": saved")
        eq(type(W.v.meter_size), "number", what)
        eq(saved("scale"), nil, what .. ": only the sizes there are")
    end
end)

test("nothing the running mod keeps of the game's objects can be freed by Lua meanwhile (stubs/keepers.lua)", function()
    local W = Run.world({ engine = true, settings = { damage_numbers = true } })
    local roots = { entries = W.entries, after = W.after, resets = W.resets }
    local K = Keepers.new(R, Keepers.mod(roots))
    local function watched(what, n)
        for _ = 1, n do
            frames(4)
            eq(table.concat(K.collect(), " "), "", what)
        end
    end
    watched("the start", 50)
    Run.blow(1000)
    watched("a fight", 10)
    press(F7)
    watched("the journal", 40)
    press(F8)
    watched("the settings", 10)
    on_row("meter", "move_meter", nil, W)
    press(F)
    watched("the meter being moved", 30)
    press(ESC)
    watched("closed", 30)
    for _, go in ipairs(W.E.live("HiddenNumbers.gui")) do W.E.kill(go) end
    W.player = Run.char("ch000000_00", { name = "Guts", id = 2891076981, hp = 2400 })
    watched("another world", 60)
    press(F8)
    watched("the settings there", 40)
    eq(Run.errors(), "0 nil")
    local n = K.held()
    eq(n >= 80, true, "watched: " .. n)
end)

T.finish()
