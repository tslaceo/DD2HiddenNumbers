-- The mod's screen, the fight journal and the settings in one, a part of the entry file (DD2DamageMeter.lua): what
-- opens and closes it, its keys, the gamepad's buttons and the mouse on it, what the player's choices do, its models,
-- built when something of them changed, and its frame. How it comes and goes, and the hold on the game, is
-- main/windows.lua's; where the choice is and goes, screen_view.lua's; its look, ui/screen.lua's.
--
-- It opens at the press of the journal's key or the gamepad's (with the journal on) on the newest fight, at that of the
-- settings' key where they were left. Never over a menu of the game, the two that do not pause it included, nor under
-- the game's own fade, as in a load, nor without the player character, nor once the game has refused to show it three
-- times (Gfx.page_refused): such a press does nothing. The same key closes it from anywhere, the other one changes to
-- its half. Esc goes one step back, as in the game's menus: it answers a question with no, gives up the moving of the
-- meter for its row of the settings, and out of the first column closes the screen. Before the screen is seen, and in
-- the black on the way to the meter or from it, it closes it at once. A key or a button held on from before does
-- nothing in it, and until it is seen none but these does.
--
-- Whatever goes wrong here, the player is not left in a game that stands: what raises in the keys closes the screen, and
-- so does a frame that cannot be drawn. What main/windows.lua closed (a menu, a load, the pause gone) is closed here in
-- the same frame. The next press tries again.
--
--   ScreenFrame.init(env)        at each load, before anything else here. env = { S, settings, ctx, guard } of the entry
--                                file, keep_ended() puts a fight whose end is pending into the history,
--                                apply_changes(keys) the side effects of settings that changed, show_by_settings(
--                                in_fight, after) what another choice of when the meter shows itself does to it, by
--                                the two settings as they were. What is kept is in S.screen
--   ScreenFrame.on() -> boolean  whether it is wanted: open, on its way there, or the meter being moved from it
--   ScreenFrame.step() -> phase  once a frame, before anything is drawn: the keys, the gamepad and the mouse, what they
--                                do, and Windows.step. phase: as that gives it
--   ScreenFrame.draw()           what is drawn in "wait" (unseen: it is made there), "come", "open" and "go"
--   ScreenFrame.changed()        a setting, the language or a fight has changed: its models are built anew
--   ScreenFrame.fight_kept(snap, continued)   a fight's snapshot is in the history: as the newest one, or in the place
--                                of `continued`, the entry it had there. With the setting `journal` on it goes into the
--                                session's sum too (S.session, session.lua), that of the player who fought it; the
--                                journal shows that of the player who is in the world now
--   ScreenFrame.open_settings()  a button asks for the settings: they open in the next frame, where the key would
--   ScreenFrame.sign(vk) -> tag | nil, letters    what is drawn for a key in a hint: while the gamepad is in use the
--                                sign of its button that does the same, else the key's own
local Journal = require("DD2DamageMeter/journal")
local JournalTabs = require("DD2DamageMeter/journal_tabs")
local ScreenView = require("DD2DamageMeter/screen_view")
local Session = require("DD2DamageMeter/session")
local SettingsView = require("DD2DamageMeter/settings_view")
local actors = require("DD2DamageMeter/game/actors")
local Fade = require("DD2DamageMeter/game/fade")
local HiddenScreens = require("DD2DamageMeter/game/hidden_screens")
local Hook = require("DD2DamageMeter/game/hook")
local KeySigns = require("DD2DamageMeter/game/key_signs")
local Mouse = require("DD2DamageMeter/game/mouse")
local Sounds = require("DD2DamageMeter/game/sounds")
local MoveMeter = require("DD2DamageMeter/main/move_meter")
local PadKeys = require("DD2DamageMeter/main/pad_keys")
local Windows = require("DD2DamageMeter/main/windows")
local Clicks = require("DD2DamageMeter/ui/clicks")
local Gfx = require("DD2DamageMeter/ui/gfx")
local Menu = require("DD2DamageMeter/ui/menu")
local Screen = require("DD2DamageMeter/ui/screen")

local ScreenFrame = {}

local ESC = 0x1B
-- What the keys are for on the screen; Esc is "back" as well, and closes it while nothing can go back.
local ACTIONS = { [0x46] = "enter", [0x0D] = "enter", [0x08] = "back", [0x25] = "left", [0x26] = "up",
    [0x27] = "right", [0x28] = "down", [0x21] = "newer", [0x22] = "older", [0x52] = "reset", [0x2E] = "reset_all" }
local KEYS = { [ESC] = true }
for vk in pairs(ACTIONS) do KEYS[vk] = true end
-- The keys that open it, by their settings.
local OPENERS = { { "journal_key", "journal" }, { "settings_key", "settings" } }
-- The keys of the hints in letters, where the game has no sign of them.
local KEY_NAMES = { [0x21] = "PgUp", [0x22] = "PgDn", [0x25] = "Left", [0x26] = "Up", [0x27] = "Right", [0x28] = "Down" }
local BACKSPACE = 0x08
local SEEN = { come = true, open = true }

-- The entry file's, set by ScreenFrame.init.
local S, settings, ctx, guard, env
-- S.screen = { want = nil | "screen" | "move" (Windows.step), at = where the choice is (screen_view.lua), kept while it
-- is closed, held = its keys' last state, empty as it opens, seen = { [setting] = { vk, down } }, the same of the keys
-- that open it, hits = what the last frame's drawing gave the mouse, over = { id, x, y }: what the mouse was over and
-- where it was while REFramework's menu is open, waits = the setting that waits for its key, by_pad = whether that was
-- asked for with the gamepad, shows = the two settings of when the meter shows itself, as they were when it opened,
-- motion (Screen.draw), asked = a button wants the settings, ended = the end of the fight that was kept as it opened,
-- told = the errors told since it opened, foes = { snap, rows }: the tab of the enemies as it was built last, of which
-- fight and the rows that the choice there counts, kept while it is closed; sum = the session's sum as it was asked for
-- last; rev = counts what changed, models =
-- { settings, journal = Screen.draw's, keys = { [name] = what each was built from }, rows = { of = the page and the
-- tab, n } } }
local X

-- Opening and closing ------------------------------------------------------------------------------------

function ScreenFrame.on()
    return X.want ~= nil
end

function ScreenFrame.changed()
    X.rev = X.rev + 1
end

-- The clock's wait for a battle to come back stands still under the pause, so a fight whose end is pending is put into
-- the journal now.
local function keep_ended()
    local pending = S.clock.pending
    if pending == nil or pending.t == X.ended then return end
    X.ended = pending.t
    guard("fight that ended", env.keep_ended)
end

-- Without the player character (the title) nothing is paused, and no key is ever taken from the game: its own menu
-- would take the same ones behind the screen.
local function can_open()
    if S.world ~= true or S.paused or Gfx.page_refused() ~= nil then return false end
    return not (Fade.up() or HiddenScreens.menu_up())
end

local function open(root)
    if X.want == nil then
        X.shows = { in_fight = settings.values.meter_in_fight, after = settings.values.summary_after_fight }
        X.ended, X.told = nil, {}
        X.models = { journal = {}, keys = {} }  -- also one that raised is tried again
        S.numbers:clear()
        keep_ended()
        Sounds.play("open")
    else
        MoveMeter.cancel()
        Sounds.play("enter")
    end
    X.want, X.held, X.over = "screen", {}, nil
    X.motion.fights = nil                     -- the journal's list begins at the newest one again
    ScreenView.open(X.at, root)
end

-- Its own key wait ends with it, and the choice of when the meter shows itself counts as it is left: one passed on the
-- way to another one hides nothing.
local function close(quiet)
    X.want, X.held, X.waits = nil, {}, nil
    MoveMeter.cancel()
    if select(2, Menu.waiting_for()) == "window" then Menu.cancel() end
    local shows = X.shows
    X.shows = nil
    if type(shows) == "table" then env.show_by_settings(shows.in_fight, shows.after) end
    S.summary_at = S.t                        -- the summary's auto-hide counts from here
    if not quiet then Sounds.play("close") end
end

-- Closed by main/windows.lua.
local function lost()
    if Windows.lost() ~= nil and X.want ~= nil then close(true) end
end

local function press(root)
    if X.want ~= nil then
        if X.at.root == root then close() else open(root) end
    elseif can_open() then
        open(root)
    end
end

function ScreenFrame.open_settings()
    X.asked = true
end

-- What the player presses -------------------------------------------------------------------------------

-- The keys that open it, on their press edges; with the journal off its key is not read. Not the press that chose the
-- key, and none while a key is waited for; on the screen, not those that are for something else there.
local function openers()
    local waiting, was = Menu.capturing(), X.want
    for _, o in ipairs(OPENERS) do
        local name, root = o[1], o[2]
        local seen = X.seen[name] or {}
        X.seen[name] = seen
        if root == "journal" and not settings.values.journal then
            seen.vk, seen.down = nil, nil
        else
            local vk = settings.values[name]
            local down = reframework:is_key_down(vk) == true
            local went = down and seen.vk == vk and not seen.down
            seen.vk, seen.down = vk, down
            if went and not waiting and not S.paused and not (was ~= nil and KEYS[vk]) then
                PadKeys.key_used()
                press(root)
            end
        end
    end
    if X.asked then
        X.asked = nil
        if (X.want == nil or X.at.root ~= "settings") and not S.paused then press("settings") end
    end
end

local function pad()
    if S.paused then return PadKeys.forget() end
    local ready = settings.values.journal and S.world == true
    local what = PadKeys.read(S.now, X.want, ready, X.at)
    if what == "open" then
        if can_open() then open("journal") end
    elseif what == "close" then
        close()
    end
end

-- The topmost of what the last frame drew.
local function under(x, y)
    for i = #X.hits, 1, -1 do
        local id, x0, y0, x1, y1 = table.unpack(X.hits[i], 1, 5)
        if x >= x0 and x < x1 and y >= y0 and y < y1 then return id end
    end
    return nil
end

-- Whether the mouse has moved while REFramework's menu is open: a list goes along with the keys' choice, and what is
-- then under a mouse that stands still must not take the choice back. Where imgui does not say where the mouse is:
-- whether it is over something else.
local function moved_in_menu(over)
    local was, x, y = X.over, Mouse.in_menu()
    X.over = { id = over, x = x, y = y }
    if x == nil then return was == nil or was.id ~= over end
    return was ~= nil and (was.x ~= x or was.y ~= y)
end

-- What the mouse does, into `a` (ScreenView.act's). -> whether a button of it was pressed
local function mouse(a)
    if reframework:is_drawing_ui() == true then
        Mouse.read()                          -- it is that menu's: what was known of its buttons is forgotten
        if X.want ~= "screen" then return false end
        local clicked, over, err = Clicks.read(X.hits)
        if err ~= nil then Hook.fail("clicks", err) end
        a.click = clicked
        if moved_in_menu(over) then a.hover = over end
        return clicked ~= nil
    end
    X.over = nil
    local m = Mouse.read()
    if m == nil then return false end
    if m.moved or m.left or m.right or m.wheel ~= 0 then PadKeys.key_used() end
    if m.moved then a.hover = under(m.x, m.y) end
    if m.left then a.click = under(m.x, m.y) end
    if m.right then a.back = true end
    if m.wheel ~= 0 then a.wheel = m.wheel end
    return m.left or m.right
end

-- What the choices do -----------------------------------------------------------------------------------

-- Values from the screen, { { key, value }, ... }: all of them through settings:set, then the side effects of those that
-- changed.
local function change(list)
    local v, changed = settings.values, {}
    for _, x in ipairs(list) do
        local old = v[x[1]]
        if settings:set(x[1], x[2]) and v[x[1]] ~= old then changed[#changed + 1] = x[1] end
    end
    env.apply_changes(changed)
end

-- The page and the tab the choice is on, as the models are told apart.
local function page_of(at) return at.fight .. " " .. at.tab end

local function has_tab(id) return JournalTabs.has(id, X.at.fight == 0) end

local function rows_of()
    local rows = X.models.rows
    return rows ~= nil and rows.of == page_of(X.at) and rows.n or nil
end

-- An error of a part of it, that part is only not there.
local function tell(where, err)
    if err == nil or X.told[where] then return end
    X.told[where] = true
    Hook.fail(where, err)
end

local function session_now()
    S.session:play(actors.party())
    return S.session:total()
end

-- The sum of the session of the player there now. One that cannot be made is as none: it is asked for in every frame of
-- the screen, the settings' too, and must not close it. Another one than in the frame before (his name was read only
-- now): the models are built of it.
local function total()
    local ok, sum = pcall(session_now)
    if not ok then
        tell("session", sum)
        sum = nil
    end
    if sum ~= X.sum then
        X.sum = sum
        ScreenFrame.changed()
    end
    return sum
end

-- The display's, nil while it is not known.
local function display_factor()
    local f, known = Gfx.factor()
    return known and f or nil
end

-- What there is, for ScreenView: one table, its numbers as they are now.
local function there()
    local c = X.ctx
    c.fights, c.session, c.waiting = S.history:count(), total() ~= nil, X.waits ~= nil
    c.factor = display_factor()
    return c
end

local function act(a)
    local what = ScreenView.act(there(), X.at, a)
    if what.leave then return close() end
    if what.sound ~= nil then Sounds.play(what.sound) end
    if what.set then change(what.set) end
    if what.wait then
        Menu.capture(what.wait, "window")
        X.waits, X.by_pad = what.wait, S.pad.used
    end
    if what.reset_all then env.apply_changes(settings:reset(display_factor())) end
    if what.start_over then
        S.session:clear()
        ScreenFrame.changed()
    end
    if what.run == "move_meter" then
        MoveMeter.start()
        X.want = "move"
    end
end

-- The wait for a new key. -> whether there is one, or was until now: nothing else is done in this frame then. A click
-- ends it like Esc and does no more.
local function key_wait(clicked)
    if X.waits == nil then return false end
    if clicked then Menu.cancel() end
    local changed
    if select(2, Menu.waiting_for()) == "window" then changed = Menu.poll(settings) end
    if changed ~= nil then
        PadKeys.key_used()
        env.apply_changes({ changed })
    elseif select(2, Menu.waiting_for()) == "window" then
        return true
    end
    X.waits = nil
    Sounds.play(changed ~= nil and "enter" or "back")
    return true
end

local function input()
    pad()
    openers()
    if X.want == nil then return end
    local pressed, a = PadKeys.pressed(KEYS, X.held), {}
    local clicked = mouse(a)
    if key_wait(clicked) then return end
    local phase = Windows.phase()
    if pressed[ESC] then
        local seen = SEEN[phase]
        if X.want == "move" then seen = phase == "move" end
        if not seen then return close() end
        a.back = true
    end
    if X.want == "move" then
        if phase ~= "move" then return end
        local how = MoveMeter.keys(pressed, X.held, a.back)
        if how ~= nil then Sounds.play(how) end
    elseif SEEN[phase] then
        for vk, action in pairs(ACTIONS) do
            if pressed[vk] then a[action] = true end
        end
        act(a)
    end
end

function ScreenFrame.step()
    lost()
    if not guard("screen keys", input) and X.want ~= nil then
        X.at = ScreenView.new()               -- it may be where the choice was
        close(true)
        Windows.close("an error in its keys")
        Windows.lost()
    end
    -- the meter is where it is to be, or back where it was: the screen is there again on the same row
    if X.want == "move" and not MoveMeter.on() then X.want, X.held = "screen", {} end
    local was = Windows.phase()
    local phase = Windows.step(S.now, X.want)
    lost()
    -- a press in the frame after it closed itself: it does not come before it was not wanted for a frame
    if phase == nil and X.want ~= nil then close(true) end
    if phase ~= was then
        if phase == "wait" then X.motion, X.hits = {}, {} end
        if phase == "come" and was == "wait" then keep_ended() end
    end
    if S.move ~= nil and not MoveMeter.on() and phase ~= "dark" then MoveMeter.forget() end
    return phase
end

-- The models ---------------------------------------------------------------------------------------------

-- `build` anew when `of`, what it is built from, is another than the last time. Noted before it is built, so that one
-- that raises is not tried again on every frame; its place is empty then.
local function renew(where, name, of, build)
    local m = X.models
    if m.keys[name] == of then return end
    m.keys[name], where[name] = of, nil
    guard("model of " .. name, function() where[name] = build() end)
end

local function build_settings() return SettingsView.build(settings, ctx.i18n) end

-- The page of one tab. Its rows are what the choice there goes over; the model has put the choice on one of them.
local function build_body(snap)
    local at, m = X.at, X.models
    m.rows = nil
    if snap == nil then return nil end
    if at.tab == "summary" then return m.journal.summary end
    local body
    if at.tab == "enemies" then
        -- names the game told since can have made other rows of them: the choice stays on its enemy
        local was = X.foes ~= nil and X.foes.snap == snap and X.foes.rows[at.sel]
        body = Journal.enemies(snap, ctx, at.sel, was and was.key)
        X.foes = { snap = snap, rows = body.rows }
    else
        body = JournalTabs[at.tab](snap, ctx, at.sel)
    end
    local rows = at.tab == "enemies" and body.rows or at.tab == "skills" and body.choices or nil
    if rows ~= nil then
        m.rows = { of = page_of(at), n = #rows }
        at.sel = body.sel
    end
    return body
end

local function build_journal()
    local at, m, j = X.at, X.models, X.models.journal
    local rev = X.rev
    j.off = settings.values.journal == false
    renew(j, "list", rev, function() return Journal.list(S.history, S.session, ctx) end)
    local whole = at.fight == 0
    local snap
    if whole then snap = total() else snap = S.history:get(at.fight) end
    local of = rev .. " " .. at.fight
    renew(j, "header", of, function()
        if whole then return JournalTabs.session_header(snap, ctx) end
        return Journal.header(snap, ctx, at.fight, S.history:count())
    end)
    renew(j, "summary", of, function()
        if snap == nil then return nil end
        return whole and JournalTabs.session(snap, ctx) or JournalTabs.summary(snap, ctx)
    end)
    local function page() return of .. " " .. at.tab .. " " .. at.sel end
    if at.depth ~= 3 then
        -- the page of the fight gone back from slides out, but not once another one is chosen: its model is of no use to
        -- the pages of that
        if m.keys.body ~= page() then j.body, m.keys.body = nil, nil end
        return
    end
    renew(j, "body", page(), function() return build_body(snap) end)
    m.keys.body = page()                      -- as the model has put it
end

-- The frame ----------------------------------------------------------------------------------------------

function ScreenFrame.sign(vk)
    local tag, letters = PadKeys.sign(vk)
    if tag ~= nil then return tag, letters end
    if vk == BACKSPACE then tag = KeySigns.back() else tag = KeySigns.tag(vk) end
    return tag, KEY_NAMES[vk] or Menu.key_name(vk)
end

-- The sign of a key that is a value of the settings: always the keyboard's.
local function key_sign(vk)
    return KeySigns.tag(vk), Menu.key_name(vk)
end

local function frame()
    local at = X.at
    ScreenView.act(there(), at, {})           -- on what there is now
    renew(X.models, "settings", X.rev, build_settings)
    if at.root == "journal" then build_journal() end
    local hits, err, example_err, page_err = Screen.draw({ at = at, model = X.models.settings,
        hints = ScreenView.hints(there(), at), sign = ScreenFrame.sign, key_sign = key_sign, waiting = X.waits,
        pad = X.by_pad, motion = X.motion, t = S.now, journal = X.models.journal, pictured = settings })
    X.hits = hits
    tell("example", example_err)
    tell("journal", page_err)
    if err ~= nil then
        Hook.fail("screen", err)
        return false
    end
end

function ScreenFrame.draw()
    Windows.draw("screen", frame)
end

-- ---------------------------------------------------------------------------------------------------------

-- The choice stays on the fight it was on, one place further down now. With the journal off no fight is counted, but one
-- that is counted already goes on: left as it was, it would be a second one when it ends with the journal on again.
function ScreenFrame.fight_kept(snap, continued)
    ScreenFrame.changed()
    if settings.values.journal or S.session:has(continued) then S.session:keep(snap, continued, actors.party()) end
    if continued == nil then
        ScreenView.fight_kept(X.at, S.history:count())
    elseif X.foes ~= nil and X.foes.snap == continued then
        X.foes.snap = snap
    end
end

function ScreenFrame.init(e)
    env, S, settings, ctx, guard = e, e.S, e.settings, e.ctx, e.guard
    S.session = S.session or Session.new()
    if type(S.screen) ~= "table" then S.screen = {} end
    X = S.screen
    X.at = type(X.at) == "table" and X.at or ScreenView.new()
    X.seen, X.told, X.motion = X.seen or {}, X.told or {}, {}
    X.held, X.hits, X.rev = {}, {}, 0
    if X.want == "move" then X.want = "screen" end    -- the moving ended with the load before (MoveMeter.init)
    X.models = { journal = {}, keys = {} }
    X.ctx = { settings = settings, i18n = ctx.i18n, tabs = has_tab, rows = rows_of }
end

return ScreenFrame
