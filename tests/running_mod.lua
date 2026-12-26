-- The whole mod running in a game of stubs, with the player in the world: what the tests of its screen drive
-- (screen_frame_test, move_meter_test).
--
--   local Run = require("running_mod")
--   local W = Run.world(o)      a fresh game and Lua state, the mod loaded. o: settings (the saved ones), json (that
--                               file as it is), title (no player character), engine (the game's own GUI is faked under
--                               the mod's drawer, tests/stubs/gui_engine.lua; else what it draws is only recorded),
--                               display ({ w, h }), before(W): called before the mod is loaded, history (that file)
--   W.G, W.P, W.E               the game's pause, HUD and gamepad (stubs/pauses.lua), its mouse (stubs/mouse.lua), its
--                               GUI (o.engine)
--   W.M, W.S, W.v               DD2DM, its state, the values of the settings
--   W.talk                      whether the player is in a talk: W.talk.on (stubs/talks.lua)
--   W.warp                      whether a ferrystone takes him away: W.warp.step (stubs/warps.lua)
--   W.t, W.mode                 the clock, the game's battle mode;  W.player, W.pawn, W.goblin  characters (char)
--   W.rec                       what this frame drew (stubs/native.lua);  W.page, W.cover  what Gfx.page and Gfx.cover
--                               were told last;  W.sounds  the game's sounds played, in order: "MenuOpen", ...
--   Run.frame(dt), .frames(n)   dt: 1/60 s. In every frame: no page without the game held, nothing
--                               held and nothing left on the screen once the mod's is closed
--   Run.phase() -> phase        Run.until_phase(phase)   on until it is there, at most 5 s ("closed": none)
--   Run.press(vk), .pad(bits), .chord(), .click(id), .point(id), .right(), .wheel(by)    what the player does, for a
--                               frame, and lets go in the next one. id: of Screen.draw's hits
--   Run.open(root, o) -> W      a world with the screen open on "journal" or "settings"
--   Run.leave()                 out of it by Esc, step by step, until it is not wanted any more
--   Run.at() -> string          where the choice is: "journal 2 fight 1", "journal 3 fight 1 skills 2", "settings 1",
--                               "settings 2 meter", "settings 3 general language" (with ", reset? no" for a question)
--   Run.held() -> string        what the game holds for the mod: Run.HELD, Run.FREE, or as it is
--   Run.errors() -> string      "0 nil" without any
--   Run.blow(amount, o)         a hit on the goblin by the player; o: victim, attacker, point
--   Run.fight(n) , Run.battle(on)    n kept fights;  battle music on or off
--   Run.reset()                 REFramework resets the scripts: its callback
--   Run.reload(state) -> W      the mod's file is loaded again, in the same Lua state or ("new") in a new one with the
--                               files as they are
--   Run.loading(fn, player)     the player character is gone while fn runs, and a scene change is told before and
--                               after; `player`: who is there then, nil for the same one
--   Run.text(s) -> call | nil   a text drawn in this frame;  Run.has(part)   whether one with this in it was
local R = require("stubs/reframework")
local ui = require("stubs/ui")
local Pauses = require("stubs/pauses")
local MouseStub = require("stubs/mouse")
local Talks = require("stubs/talks")
local Warps = require("stubs/warps")
local Bounds = require("window_bounds")

local Run = { R = R, ui = ui }

local ENTRY = "mod/reframework/autorun/DD2DamageMeter.lua"
local SETTINGS_FILE, HISTORY_FILE = "DD2DamageMeter/settings.json", "DD2DamageMeter/history.json"
local HC, DI = "app.HitController", "app.HitController.DamageInfo"
local UPDATE = "updateDamage(" .. DI .. ", System.UInt32, System.Single, System.Boolean)"
local SCENE = "OnChangeSceneType(System.Int32)"
local SOUNDS = { "MenuOpen", "Decide", "Cursor", "Cancel", "Disable", "MenuClose" }
local STATIC = { static = true }
local DT = 1 / 60
Run.B = { up = 1, down = 2, left = 4, right = 8, square = 64, cross = 32 | 131072, circle = 128 | 262144, l1 = 256,
    l2 = 512, r1 = 1024, r2 = 2048, r3 = 8192 }
Run.HELD, Run.FREE = "1 pause, bits 1 2, no lines", "0 pauses"

local W

-- o.real: his real name, where the game keeps the player's (c.real_name of the stubs)
local function char(go, o)
    local c = R.character({ go = go, hp = o.hp, max_hp = o.hp, chara_id = o.id, real_name = o.real })
    W.names[c] = o.name
    c.methods["isHostile(app.Character)"] = function() return o.hostile == true end
    c.hc = R.object(HC, {}, { get_Hp = function() return c.hp end, get_CachedCharacter = function() return c end })
    return c
end
Run.char = char

local function new_state()
    for name in pairs(package.loaded) do
        if name:find("^DD2DamageMeter/") then package.loaded[name] = nil end
    end
    DD2DM, DD2DM_HOOKS = nil, nil
end

local function callbacks()
    W.entries, W.after, W.resets, W.draw_ui, W.frame_fns = {}, {}, {}, {}, {}
    re.on_frame = function(fn) W.frame_fns[#W.frame_fns + 1] = fn end
    re.on_pre_application_entry = function(name, fn) W.entries[#W.entries + 1] = { name = name, fn = fn } end
    re.on_application_entry = function(name, fn) W.after[#W.after + 1] = { name = name, fn = fn } end
    re.on_script_reset = function(fn) W.resets[#W.resets + 1] = fn end
    re.on_draw_ui = function(fn) W.draw_ui[#W.draw_ui + 1] = fn end
end

local function game()
    W.G, W.P = Pauses.install(R), MouseStub.install(R)
    W.talk, W.warp = Talks.install(R), Warps.install(R)
    R.method("app.GUIBase", "getName(app.Character)", function(c) return W.names[c] end, STATIC)
    R.method(HC, "damageProc(" .. DI .. ")", function() return true end)
    R.method(HC, UPDATE, function() end)
    R.method("app.GuiManager", SCENE, function() end)
    R.method("app.BattleManager", "get_BattleMode", function() return W.mode end)
    R.method("app.BattleManager", "get_IsBattleEnding", function() return false end)
    R.singleton("app.BattleManager", R.object("app.BattleManager"))
    -- the sounds of its menus, by the numbers it has for their names
    local numbers = {}
    for i, name in ipairs(SOUNDS) do numbers[name] = 1000 + i end
    R.enum("app.GUIBase.SeId", numbers)
    R.method("app.GUIBase", "callSe(System.UInt32)", function(n) W.sounds[#W.sounds + 1] = SOUNDS[n - 1000] end, STATIC)
    W.pawn = char("ch100000_00", { name = "Casca", id = 2283028347, hp = 1800 })
    W.goblin = char("ch220003_00_15", { name = "Goblin", id = 220003, hostile = true, hp = 100000 })
    W.player = not W.o.title and char("ch000000_00", { name = "Guts", id = 2891076981, hp = 2400 }) or nil
    R.method("app.CharacterManager", "get_ManualPlayer", function() return W.player end)
    R.singleton("app.CharacterManager", R.object("app.CharacterManager"))
    R.method("app.PawnManager", "get_PawnCharacterList", function()
        return R.list(W.player and { W.pawn } or {})
    end)
    R.singleton("app.PawnManager", R.object("app.PawnManager"))
end

local function load()
    dofile(ENTRY)
    W.M, W.S, W.v = DD2DM, DD2DM.state, DD2DM.state.settings.values
    local Gfx = require("DD2DamageMeter/ui/gfx")
    if W.o.engine then
        W.rec = nil
        local page, cover = Gfx.page, Gfx.cover
        Gfx.page = function(spec) W.page = spec return page(spec) end
        Gfx.cover = function(a) W.cover = a return cover(a) end
    else
        W.rec = require("stubs/native").install()
        W.rec.width = Bounds.width
        W.rec.page = function(spec) W.page = spec end
        W.rec.cover = function(a) W.cover = a end
        W.rec.page_ready = function() return W.page_ready ~= false end
    end
end

function Run.world(o)
    o = o or {}
    new_state()
    R.new({ io = true })
    ui.install()
    local d = o.display or { 1920, 1080 }
    ui.display = { x = d[1], y = d[2] }
    W = { o = o, t = 100, names = {}, mode = 0, sounds = {}, cover = 0 }
    callbacks()
    local saved = o.json or { debug = true, language = "en" }
    for k, v in pairs(o.settings or {}) do saved[k] = v end
    R.json_files[SETTINGS_FILE] = saved
    if o.history then R.json_files[HISTORY_FILE] = o.history end
    game()
    if o.engine then W.E = require("stubs/gui_engine").install(R) end
    if o.before then o.before(W) end
    DD2DM = { clock = function() return W.t end }
    load()
    return W
end

function Run.phase() return W.S.window.phase end

function Run.held()
    local G = W.G
    if G.ours() == 0 and G.hidden() == "" and not G.talk and G.balloon.on and G.prompt.on then return Run.FREE end
    return string.format("%d pause, bits %s, %s", G.ours(), G.hidden(), G.talk and "no lines" or "lines")
end

function Run.errors()
    local info = W.M.info()
    return info.errors .. " " .. tostring(info.last_error)
end

local PAGE = { come = true, open = true, go = true }

-- What holds in every frame, whatever a test does.
local function watch()
    local phase, G = Run.phase(), W.G
    if W.careless then return end
    if W.page ~= nil then
        if not (PAGE[phase] or phase == "wait") then error("a page in " .. tostring(phase), 0) end
        if PAGE[phase] and G.ours() ~= 1 then error("a page over a game that goes on", 0) end
    end
    if phase == nil then
        if Run.held() ~= Run.FREE then error("closed, but the game is held: " .. Run.held(), 0) end
        if W.cover ~= 0 then error("closed, but it is black: " .. tostring(W.cover), 0) end
        if W.P.ask() then error("closed, but the game's pointer is asked for", 0) end
    end
    if #W.P.set > 0 then error("the ordinary cursor is asked for", 0) end
end

local function late()
    for _, e in ipairs(W.entries) do
        if e.name == "LateUpdateBehavior" then
            if W.E then W.E.late(e.fn) else e.fn() end
        end
    end
    for _, e in ipairs(W.after) do
        if e.name == "LateUpdateBehavior" then
            if W.E then W.E.late(e.fn) else e.fn() end
        end
    end
end

function Run.frame(dt)
    dt = dt or DT
    W.t = W.t + dt
    W.G.pass(dt)
    if W.G.buttons ~= 0 then W.P.pad = true elseif next(ui.keys_down) then W.P.pad = false end
    W.P.pass()
    for i = #W.entries, 1, -1 do
        local e = W.entries[i]
        if e.name == "BeginRendering" and e.fn() == re.CallbackNextAction.STOP then table.remove(W.entries, i) end
    end
    ui.clear_calls()
    if W.rec then W.rec.clear() end
    if not W.no_frames then
        for _, fn in ipairs(W.frame_fns) do fn() end
    end
    late()
    watch()
    W.P.after()
end

function Run.frames(n)
    for _ = 1, n or 1 do Run.frame() end
end

function Run.until_phase(phase)
    if phase == "closed" then phase = nil end
    for _ = 1, 300 do
        if Run.phase() == phase then return end
        Run.frame()
    end
    error("never " .. tostring(phase) .. ", but " .. tostring(Run.phase()), 2)
end

function Run.press(vk)
    ui.keys_down[vk] = true
    Run.frame()
    ui.keys_down[vk] = nil
    Run.frame()
end

function Run.pad(bits)
    W.G.buttons = bits
    Run.frame()
    W.G.buttons = 0
    Run.frame()
end

-- L1, then R3 with it.
function Run.chord()
    W.G.buttons = Run.B.l1
    Run.frame()
    Run.pad(Run.B.l1 | Run.B.r3)
end

-- The mouse goes to the middle of what has this id.
function Run.point(id)
    for _, hit in ipairs(W.S.screen.hits) do
        if hit[1] == id then
            W.P.x, W.P.y = math.floor((hit[2] + hit[4]) / 2), math.floor((hit[3] + hit[5]) / 2)
            return Run.frame()
        end
    end
    error("nothing called " .. id, 2)
end

function Run.click(id)
    if id ~= nil then Run.point(id) end
    W.P.buttons = 1
    Run.frame()
    W.P.buttons = 0
    Run.frame()
end

function Run.right()
    W.P.buttons = 2
    Run.frame()
    W.P.buttons = 0
    Run.frame()
end

function Run.wheel(by)
    W.P.wheel = by
    Run.frame()
    W.P.wheel = 0
end

function Run.open(root, o)
    Run.world(o)
    if o and o.engine then
        for _ = 1, 200 do
            if W.M.info().renderer.state == "ready" then break end
            Run.frame()
        end
    end
    Run.frames(3)
    if o and o.fights then Run.fight(o.fights) end
    Run.press(root == "journal" and 0x76 or 0x77)
    Run.until_phase("open")
    return W
end

function Run.leave()
    for _ = 1, 3 do
        if W.S.screen.want == nil then return end
        Run.press(0x1B)
    end
    if W.S.screen.want ~= nil then error("three steps back do not close it: " .. Run.at(), 2) end
end

function Run.at()
    local at = W.S.screen.at
    local text = at.root .. " " .. at.depth
    if at.root == "settings" then
        local V = require("DD2DamageMeter/settings_view")
        local page, key, col = V.place(W.S.settings, at.settings)
        if at.depth > 1 then text = text .. " " .. V.GROUPS[page].id end
        if at.depth == 3 then text = text .. " " .. key .. (col and " " .. col or "") end
    else
        if at.depth > 1 then text = text .. " fight " .. at.fight end
        if at.depth == 3 then text = text .. " " .. at.tab .. " " .. at.sel end
    end
    if at.dialog then text = text .. ", " .. at.dialog.id .. "? " .. (at.dialog.yes and "yes" or "no") end
    return text
end

function Run.blow(amount, o)
    o = o or {}
    local victim, attacker = o.victim or W.goblin, o.attacker or W.player
    local aud = R.object("app.AttackUserData", { _ElementType = -1 }, { get_Name = function() return "弱攻撃" end })
    local di = R.object(DI, {
        ["<DamageHitController>k__BackingField"] = victim.hc,
        ["<AttackHitController>k__BackingField"] = attacker.hc,
        ["<AttackUserData>k__BackingField"] = aud,
        ["<Position>k__BackingField"] = o.point,
    }, {})
    local slot = R.obj_slot
    R.enter(R.hook_of(HC, "damageProc"), { R.CTX, slot(victim.hc), slot(di) })
    R.enter(R.hook_of(HC, "updateDamage"), { R.CTX, slot(victim.hc), slot(di), R.int_slot(0xFFFFFFFF),
        R.f32_slot(amount), R.int_slot(0) })
    victim.hp = victim.hp - amount
    R.leave(nil)
    R.leave(true)
end

function Run.battle(on)
    W.mode = on and 2 or 0
    Run.frame()
end

-- One after the other, each of another length and with its own damage: 100, 200, ... by the player.
function Run.fight(n)
    for i = 1, n or 1 do
        W.goblin = char("ch22000" .. i .. "_00_" .. i, { name = "Goblin " .. i, id = 220000 + i, hostile = true,
            hp = 1000 * i })
        Run.battle(true)
        Run.blow(100 * i)
        Run.frame(i)
        Run.blow(100 * i, { attacker = W.pawn })
        Run.battle(false)
        Run.frame(3.1)
    end
    Run.frame()
end

function Run.reset()
    for _, fn in ipairs(W.resets) do fn() end
end

function Run.reload(state)
    if state == "new" then
        new_state()
        callbacks()
        for i = #R.hooks, 1, -1 do R.hooks[i] = nil end
        DD2DM = { clock = function() return W.t end }
    end
    load()
    return W
end

function Run.scene()
    R.fire(R.hook_of("app.GuiManager", "OnChangeSceneType"), { R.CTX, R.obj_slot(R.object("app.GuiManager")),
        R.int_slot(3) }, nil)
end

function Run.loading(fn, player)
    player = player or W.player
    W.player = nil
    Run.scene()
    fn()
    W.player = player
    Run.scene()
end

function Run.text(s) return W.rec.find_text(s) end

function Run.has(part)
    for _, s in ipairs(W.rec.texts()) do
        if s:find(part, 1, true) then return true end
    end
    return false
end

return Run
