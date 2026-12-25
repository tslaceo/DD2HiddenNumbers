package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local R = require("stubs/reframework")
local ui = require("stubs/ui")
local json_decode = require("json_decode")

local ENTRY = "mod/reframework/autorun/DD2DamageMeter.lua"
local SETTINGS_FILE = "DD2DamageMeter/settings.json"
local LOG_FILE = "DD2DamageMeter/debug.log"
local HISTORY_FILE = "DD2DamageMeter/history.json"
local UNREADABLE_FILE = "DD2DamageMeter/history.unreadable.json"
local LOG_MAX = 5 * 1024 * 1024
local STATIC = { static = true }
local F6, F8 = 0x75, 0x77

local HC, PDC, EDC, CDC = "app.HitController", "app.PlayerDamageCalculator", "app.ExceptPlayerDamageCalculator",
    "app.CharacterDamageCalculator"
local IM, GM, BM = "app.ItemManager", "app.GuiManager", "app.BattleManager"
local DI = "app.HitController.DamageInfo"
local SIG = {
    damageProc = "damageProc(" .. DI .. ")",
    defence = "calcDamageValueDefence(" .. DI .. ")",
    region = "calcRegionDamageRate(" .. DI .. ")",
    updateDamage = "updateDamage(" .. DI .. ", System.UInt32, System.Single, System.Boolean)",
    subGuardHp = "subGuardHp(System.Single, " .. DI .. ")",
    status = "applyStatusDamage(" .. DI .. ", app.StatusConditionDef.StatusConditionEnum, System.Single)",
    recoverHp = "recoverHp(System.Single, System.Boolean, System.Int32, System.Boolean)",
    useItem = "useItem(System.Int32, app.Character, app.Character)",
    convert = "convertHealHp(System.Single, app.Character, app.CharacterID, app.ItemIDEnum, System.Boolean)",
    -- the mod looks the scene change up by its name, so the parameter list here is only an example
    scene = "OnChangeSceneType(System.Int32)",
}
-- Every hooked method as DD2DM.info().missing names it, and the battle mode getter that is polled.
local HOOKED = {
    HC .. "." .. SIG.damageProc, PDC .. "." .. SIG.defence, EDC .. "." .. SIG.defence, HC .. "." .. SIG.region,
    HC .. "." .. SIG.updateDamage, HC .. "." .. SIG.subGuardHp, CDC .. "." .. SIG.status, HC .. "." .. SIG.recoverHp,
    IM .. "." .. SIG.useItem, IM .. "." .. SIG.convert, GM .. ".OnChangeSceneType",
}
local BATTLE_MODE = BM .. ".get_BattleMode"
-- The game methods the mod calls without hooking them, as DD2DM.info().missing names them.
local CALLED = {
    "app.CharacterManager.get_ManualPlayer", "app.PawnManager.get_PawnCharacterList", HC .. ".get_Hp",
    HC .. ".get_CachedCharacter", "app.GUIBase.getName(app.Character)",
    DI .. ".get_ElementType", EDC .. ".get_WeakPointSettings", "app.RegionStatusCtrl.getActiveRegionParam(System.Int32)",
}
local ACTIVE = "IsStatusConditionActive(app.StatusConditionDef.StatusConditionEnum, System.Boolean)"
local CAUSED = "getStatusConditionCausedCharacterId(app.StatusConditionDef.StatusConditionEnum)"
local FIRE_SPREAD = 5

local W

-- A new Lua state: no module of the mod loaded, none of its globals.
local function new_state()
    for name in pairs(package.loaded) do
        if name:find("^DD2DamageMeter/") then package.loaded[name] = nil end
    end
    DD2DM, DD2DM_HOOKS = nil, nil
end

-- A module of the mod as the entry file loaded it.
local function mod(name)
    return require("DD2DamageMeter/" .. name)
end

local function char(go, o)
    o = o or {}
    local c = R.character{ go = go, hp = o.hp or 1000, max_hp = o.max_hp or 2000, chara_id = o.chara_id }
    W.names[c] = o.name
    c.methods["isHostile(app.Character)"] = function() return o.hostile == true end
    c.hc = R.object(HC, {}, {
        get_Hp = function() return c.hp end,
        get_CachedCharacter = function() return c end,
    })
    if o.job then
        local jobs = R.object("app.JobContext", { CurrentJob = o.job })
        local human = R.object("app.Human", {}, { get_JobContext = function() return jobs end })
        c.methods.get_Human = function() return human end
    end
    return c
end

-- The game of hits_test.lua and heals_test.lua, plus the battle mode (W.mode, W.ending) and the scene change.
local function declare_game()
    R.method("app.GUIBase", "getName(app.Character)", function(c) return W.names[c] end, STATIC)
    R.method(HC, SIG.damageProc, function() return true end)
    R.method(PDC, SIG.defence, function() end)
    R.method(EDC, SIG.defence, function() end)
    R.method(HC, SIG.region, function() end)
    R.method(HC, SIG.updateDamage, function() end)
    R.method(HC, SIG.subGuardHp, function() return false end)
    R.method(CDC, SIG.status, function() end)
    R.type(PDC, CDC)
    R.type(EDC, CDC)
    -- called, not hooked (the hit's element, the enemy's data and its parts)
    R.method(DI, "get_ElementType", function() end)
    R.method(EDC, "get_WeakPointSettings", function() end)
    R.method("app.RegionStatusCtrl", "getActiveRegionParam(System.Int32)", function() end)
    R.method(HC, SIG.recoverHp, function() end)
    R.method(IM, SIG.useItem, function() return true end)
    R.method(IM, SIG.convert, function(amount) return math.floor(amount) end, STATIC)
    R.method(GM, SIG.scene, function() end)
    R.method(BM, "get_BattleMode", function() return W.mode end)
    R.method(BM, "get_IsBattleEnding", function() return W.ending end)
    R.method(BM, "get_IsInBigEnemyOrBossEnemyCombat", function() return false end)
    R.singleton(BM, R.object(BM))
    W.gui = R.object(GM)
    W.im = R.object(IM)
    W.player = char("ch000000_00", { name = "Guts", chara_id = 2891076981, hp = 1913.991, max_hp = 2400 })
    W.casca = char("ch100000_00", { name = "Casca", chara_id = 2283028347, hp = 1500, max_hp = 1800 })
    W.goblin = char("ch220003_00_15", { name = "Goblin", hostile = true, hp = 3053.035, max_hp = 3700 })
    -- the goblin's active statuses: W.burning[status value] = the causer's CharacterID, as the game records it
    W.burning = {}
    local sc = R.object("app.StatusConditionCtrl", {}, {
        [ACTIVE] = function(_, s) return W.burning[s] ~= nil end,
        [CAUSED] = function(_, s) return W.burning[s] or 0 end,
    })
    W.goblin.methods.get_StatusConditionCtrl = function() return sc end
    W.pawns = { W.casca }
    R.method("app.CharacterManager", "get_ManualPlayer", function() return W.player end)
    R.singleton("app.CharacterManager", R.object("app.CharacterManager"))
    R.method("app.PawnManager", "get_PawnCharacterList", function() return R.list(W.pawns) end)
    R.singleton("app.PawnManager", R.object("app.PawnManager"))
    -- each character's hit controller answers for itself (char); declared so that the self-check finds them
    R.method(HC, "get_Hp", function() return nil end)
    R.method(HC, "get_CachedCharacter", function() return nil end)
end

-- A fresh game and Lua state. opts.settings: the saved settings.json; opts.game = false: no game types at all.
-- The mod's clock is W.t; the callbacks it registers are kept in W (W.entries: before a stage of the game's frame,
-- W.after: after one).
local function world(opts)
    opts = opts or {}
    new_state()
    R.new({ io = true })
    ui.install()
    W = { t = 100, mode = 0, ending = false, names = {}, entries = {}, after = {}, draw_ui = {}, entry_regs = 0,
        frame_regs = 0 }
    local on_frame = re.on_frame
    re.on_pre_application_entry = function(name, fn)
        if name == "BeginRendering" then W.entry_regs = W.entry_regs + 1 end
        W.entries[#W.entries + 1] = { name = name, fn = fn }
    end
    re.on_application_entry = function(name, fn) W.after[#W.after + 1] = { name = name, fn = fn } end
    re.on_frame = function(fn)
        W.frame_regs = W.frame_regs + 1
        return on_frame(fn)
    end
    re.on_draw_ui = function(fn) W.draw_ui[#W.draw_ui + 1] = fn end
    if opts.settings then R.json_files[SETTINGS_FILE] = opts.settings end
    if opts.game ~= false then declare_game() end
    DD2DM = { clock = function() return W.t end }
    return W
end

-- The windows come and go at once here; how they fade, and what holds the game meanwhile: windows_test.lua.
local function load()
    local M = dofile(ENTRY)
    mod("main/windows").SECONDS = 0
    return M
end

-- One game frame `dt` seconds after the last one: BeginRendering (a callback that returns STOP is removed, as in
-- REFramework builds since 2026-08), then the frame callbacks. ui.calls holds what this frame drew.
local function frame(dt)
    W.t = W.t + (dt or 0.02)
    for i = #W.entries, 1, -1 do
        local e = W.entries[i]
        if e.name == "BeginRendering" and e.fn() == re.CallbackNextAction.STOP then table.remove(W.entries, i) end
    end
    ui.clear_calls()
    R.advance(1)
end

-- The REFramework menu draws the scripts' UI.
local function draw_ui()
    ui.clear_calls()
    for _, fn in ipairs(W.draw_ui) do fn() end
end

local function shown()
    return ui.find("begin_window") ~= nil
end

local F7, F9, F10 = 0x76, 0x78, 0x79
local PGUP, PGDN, HOME, END, UP, DOWN, LEFT, RIGHT = 0x21, 0x22, 0x24, 0x23, 0x26, 0x28, 0x25, 0x27
local ENTER, ESC, BACK, KEY_R = 0x0D, 0x1B, 0x08, 0x52
local JOURNAL_WINDOW, OVERLAY_WINDOW, SETTINGS_WINDOW = "DD2DamageMeter journal", "DD2DamageMeter overlay",
    "DD2DamageMeter settings"

local function journal_shown()
    return ui.find("begin_window", JOURNAL_WINDOW) ~= nil
end

local function overlay_shown()
    return ui.find("begin_window", OVERLAY_WINDOW) ~= nil
end

local function settings_shown()
    return ui.find("begin_window", SETTINGS_WINDOW) ~= nil
end

-- `vk` held for one frame, then released for one; ui.calls hold the second frame.
local function press(vk)
    ui.keys_down[vk] = true
    frame()
    ui.keys_down[vk] = nil
    frame()
end

-- The settings window's choice on the row of `key` (a row of the model, a cell's switch or one of the settings that the
-- row is of), among its page's rows and at its place; the window is opened with F8 first when it is closed. -> the row
local function window_row(key)
    local SW = DD2DM.state.settings_window
    if not SW.open then press(F8) end
    for _, row in ipairs(mod("settings_view").ROWS) do
        for col, cell in ipairs({ row.key, table.unpack(row.cells or row.sets) }) do
            if cell == key then
                SW.page, SW.inside, SW.motion = mod("settings_view").GROUPS[row.group].id, true, {}
                SW.rows[SW.page] = row.key
                if row.cells and col > 1 then SW.col = col - 1 end
                return row
            end
        end
    end
    error("no row " .. key, 2)
end

-- A click on the button `id` of a row of the settings window ("dd2dm_srow:<key>", "dd2dm_snext:<key>"...), the choice
-- being on it, with the REFramework menu open; the window is left open. The click is one frame, and the meter drawn
-- after it shows what it changed.
local function window_click(id)
    ui.drawing_ui = true
    window_row(id:match(":(.+)$"))
    ui.press(id)
    frame()
end

-- A setting made `value` in the settings window, when it differs: a click on its switch; on a choice clicks on the
-- arrows until it is `value` and, where its row is of two settings, the other one as it was.
local function window_set(key, value)
    local v = DD2DM.state.settings.values
    if v[key] == value then
        if not DD2DM.state.settings_window.open then
            ui.drawing_ui = true
            press(F8)
        end
        return
    end
    local row = window_row(key)
    if row.kind == "switch" or row.cells then return window_click("dd2dm_srow:" .. key) end
    local other = row.sets[2] and (row.sets[1] == key and row.sets[2] or row.sets[1]) or "language" -- one it leaves
    local as_it_was = v[other]
    -- one step back where that does it, else on round
    local at = { page = DD2DM.state.settings_window.page, inside = true, rows = DD2DM.state.settings_window.rows }
    local back = {}
    for _, x in ipairs(mod("settings_view").act(DD2DM.state.settings, at, { step = -1 }).set) do back[x[1]] = x[2] end
    local way = back[key] == value and (back[other] == nil or back[other] == as_it_was) and "prev" or "next"
    for _ = 1, 4 do
        window_click("dd2dm_s" .. way .. ":" .. row.key)
        if v[key] == value and v[other] == as_it_was then return end
    end
    error("no way to " .. key .. " " .. tostring(value) .. " beside " .. other .. " " .. tostring(as_it_was), 2)
end

local function contains(list, value)
    for _, v in ipairs(list) do
        if v == value then return true end
    end
    return false
end

local function hook(type_name, name)
    local hk = R.hook_of(type_name, name)
    assert(hk, "not hooked: " .. type_name .. "." .. name)
    return hk
end

local slot = R.obj_slot

-- One melee hit in the game's call order: damageProc > updateDamage, the victim's HP changes inside updateDamage.
-- `fields`: more fields of the DamageInfo (its Position, IsWeakDamage, DamageRate...); a metatable of theirs serves
-- the fields the DamageInfo lacks. `defence`: the enemy calculator's defence step runs first and sets these fields
-- (none: no such step). `region`: the region step runs next and leaves this part's number (none: no such step).
local function hit(attacker, victim, final, hp1, fields, defence, region)
    local aud = R.object("app.AttackUserData", { _ElementType = -1 }, { get_Name = function() return "弱攻撃" end })
    local di = R.object(DI, {
        ["<DamageHitController>k__BackingField"] = victim.hc,
        ["<AttackHitController>k__BackingField"] = attacker.hc,
        ["<AttackUserData>k__BackingField"] = aud,
    }, {})
    for k, v in pairs(fields or {}) do di.fields[k] = v end
    if getmetatable(fields or {}) then setmetatable(di.fields, getmetatable(fields)) end
    R.enter(hook(HC, "damageProc"), { R.CTX, slot(victim.hc), slot(di) })
    if defence then
        R.enter(hook(EDC, "calcDamageValueDefence"), { R.CTX, slot(R.object(EDC)), slot(di) })
        for k, v in pairs(defence) do di.fields[k] = v end
        R.leave(nil)
    end
    if region then
        R.enter(hook(HC, "calcRegionDamageRate"), { R.CTX, slot(victim.hc), slot(di) })
        di.fields.RegionStatusNo = region
        R.leave(nil)
    end
    R.enter(hook(HC, "updateDamage"), { R.CTX, slot(victim.hc), slot(di), R.int_slot(0xFFFFFFFF), R.f32_slot(final),
        R.int_slot(0) })
    victim.hp = hp1
    R.leave(nil)
    return R.leave(true)
end

-- A small hit of Casca's on the goblin: enough for a fight to be kept.
local function strike()
    hit(W.casca, W.goblin, 10, W.goblin.hp - 10)
end

-- A burn tick: a DamageInfo without attack or attacker; the victim's active status names who caused it.
local function dot_tick(victim, final, hp1)
    local di = R.object(DI, { ["<DamageHitController>k__BackingField"] = victim.hc }, {})
    R.enter(hook(HC, "damageProc"), { R.CTX, slot(victim.hc), slot(di) })
    R.enter(hook(HC, "updateDamage"), { R.CTX, slot(victim.hc), slot(di), R.int_slot(0xFFFFFFFF), R.f32_slot(final),
        R.int_slot(0) })
    victim.hp = hp1
    R.leave(nil)
    return R.leave(true)
end

-- `user` drinks item `id` (useItem > convertHealHp, then recoverHp on him; the target slot is null).
local function use_item(id, user, requested, hp1)
    R.enter(hook(IM, "useItem"), { R.CTX, slot(W.im), R.int_slot(id), slot(user), R.null_slot() })
    R.fire(hook(IM, "convertHealHp"), { R.CTX, R.f32_slot(requested), slot(user), R.int_slot(user.chara_id or 0),
        R.int_slot(id), R.int_slot(0) }, R.int_slot(requested))
    R.enter(hook(HC, "recoverHp"), { R.CTX, slot(user.hc), R.f32_slot(requested), R.int_slot(0), R.int_slot(0),
        R.int_slot(0) })
    user.hp = hp1
    R.leave(nil)
    return R.leave(true)
end

local function scene_change()
    return R.fire(hook(GM, "OnChangeSceneType"), { R.CTX, slot(W.gui), R.int_slot(3) }, nil)
end

-- `healer`'s healing spot touches `target`: a damageProc without updateDamage.
local function spot_touch(healer, target)
    local aud = R.object("app.AttackUserData", { _ElementType = -1 },
        { get_Name = function() return "ヒーリングスポット" end })
    local di = R.object(DI, {
        ["<DamageHitController>k__BackingField"] = target.hc,
        ["<AttackHitController>k__BackingField"] = healer.hc,
        ["<AttackUserData>k__BackingField"] = aud,
    }, {})
    R.enter(hook(HC, "damageProc"), { R.CTX, slot(target.hc), slot(di) })
    return R.leave(true)
end

-- recoverHp on `c` with no item use around it: its HP rises by `amount`.
local function spot_heal(c, amount)
    R.enter(hook(HC, "recoverHp"), { R.CTX, slot(c.hc), R.f32_slot(amount), R.int_slot(0), R.int_slot(0),
        R.int_slot(0) })
    c.hp = c.hp + amount
    R.leave(nil)
end

-- The battle mode drops to Normal and stays there: the fight finishes when the 3 s end grace is over.
local function end_battle()
    W.mode = 0
    frame()
    frame(3.1)
end

-- Battle music starts and ends around `inside`.
local function fight(inside)
    W.mode = 2
    frame()
    if inside then inside() end
    end_battle()
end

local function party_dealt(snap)
    local sum = 0
    for _, s in pairs(snap.actors) do sum = sum + s.dealt end
    return sum
end

-- The history keeps `n` fights, not a hundred: before load(), to have a full one after a few.
local function keep_only(n)
    mod("history").KEPT = n
end

local function lines_with(text, needle)
    local n = 0
    for line in (text or ""):gmatch("[^\n]+") do
        if line:find(needle, 1, true) then n = n + 1 end
    end
    return n
end

-- The lines of REFramework's log that hold `needle`.
local function logged(needle)
    local n = 0
    for _, line in ipairs(R.logs) do
        if line:find(needle, 1, true) then n = n + 1 end
    end
    return n
end

test("loads with no game types and reports them missing", function()
    world({ game = false })
    local M = load()
    local info = M.info()
    eq(info.version, "1.0.2", "version")
    eq(info.hooks, 0, "nothing hooked")
    eq(#R.hooks, 0, "no sdk.hook call")
    eq(#info.missing, #HOOKED + 1 + #CALLED, "every hooked method, the battle mode and the called ones are missing")
    for _, name in ipairs(HOOKED) do eq(contains(info.missing, name), true, "missing " .. name) end
    eq(contains(info.missing, BATTLE_MODE), true, "missing " .. BATTLE_MODE)
    for _, name in ipairs(CALLED) do eq(contains(info.missing, name), true, "missing " .. name) end
    eq(info.fighting, false, "fighting")
    eq(info.history, 0, "history")
    eq(mod("i18n").lang(), "en", "auto language without an answer from the game: English")

    frame()
    frame(1)
    frame(5)
    eq(M.info().frame, 3, "frames run")
    eq(M.info().errors, 0, "and raise nothing")
    eq(shown(), false, "no window without a fight")
    draw_ui()
    eq(ui.has_text(mod("i18n").t("missing_methods", #HOOKED + 1 + #CALLED)), true, "the notice in the REFramework menu")
    eq(#R.bad, 0, "no slot read with the wrong kind")
end)

test("the self-check also lists the game methods the meter calls without a hook", function()
    world()
    R.undeclare("app.GUIBase")
    local hc = R.type(HC)
    for i = #hc.methods, 1, -1 do
        if hc.methods[i].sig == "get_Hp" then table.remove(hc.methods, i) end
    end
    local M = load()
    local missing = M.info().missing
    eq(#missing, 2, "two missing: " .. T.str(missing))
    eq(contains(missing, HC .. ".get_Hp"), true, "HitController.get_Hp")
    eq(contains(missing, "app.GUIBase.getName(app.Character)"), true, "GUIBase.getName")
    eq(M.info().hooks, #HOOKED, "every hook is still installed")
    local notice = mod("i18n").t("missing_methods", 2)
    frame() -- the menu callback is registered from the first frame
    draw_ui()
    eq(ui.has_text(notice), true, "the notice in the REFramework menu")
    W.mode = 2
    frame()
    eq(ui.has_text(notice), true, "and under the live window")
    local logged = false
    for _, line in ipairs(R.logs) do
        if line:find("not found", 1, true) and line:find(HC .. ".get_Hp", 1, true) then logged = true end
    end
    eq(logged, true, "REFramework's log names them")
    -- the rest keeps working: the hit controllers still answer for themselves
    strike()
    end_battle()
    eq(M.info().history, 1, "the fight is counted")
end)

test("a full fake fight: mode 2, two hits, one heal, mode 0 → one history entry with the right totals", function()
    world({ settings = { debug = true } })
    local M = load()
    eq(#M.info().missing, 0, "nothing missing")
    eq(M.info().hooks, #HOOKED, "every method hooked")
    eq(M.info().hooks, 11, "v1's ten and the region step")
    frame() -- the first one has imgui know the settings window
    frame()
    eq(M.info().fighting, false, "no fight in mode 0")
    eq(shown(), false, "nothing to show before the first fight")

    W.mode = 2
    frame()
    eq(M.info().fighting, true, "mode 2 starts the fight")
    eq(shown(), true, "the live window appears with the battle music")
    hit(W.casca, W.goblin, 405.1336, 2647.901)
    frame()
    hit(W.player, W.goblin, 500, 2147.901)
    frame()
    use_item(38, W.player, 550, 2144.926)
    frame(1)
    eq(ui.has_text("Casca"), true, "Casca's bar in the live window")
    eq(ui.has_text("Guts"), true, "Guts' bar in the live window")

    W.mode = 0
    frame()
    eq(M.info().fighting, true, "mode 0 only opens the end grace")
    eq(M.info().history, 0, "nothing is kept yet")
    eq(ui.has_text("Casca"), true, "the live window stays")
    frame(3.1)
    local info = M.info()
    eq(info.fighting, false, "the end of the grace ends it")
    eq(info.history, 1, "one history entry")
    local snap = M.state.history:get(1)
    local actors = mod("game/actors")
    local guts, casca, goblin = actors.of(W.player), actors.of(W.casca), actors.of(W.goblin)
    eq(snap.outcome, "end", "outcome")
    near(snap.actors[casca.key].dealt, 405.134, 1e-6, "Casca dealt")
    near(snap.actors[guts.key].dealt, 500, 1e-6, "Guts dealt")
    near(party_dealt(snap), 905.134, 1e-6, "party dealt")
    near(snap.actors[goblin.key].taken, 905.134, 1e-6, "the goblin took it all")
    eq(snap.actors[goblin.key].hits_taken, 2, "in two hits")
    near(snap.actors[guts.key].heal_done, 230.935, 1e-6, "Guts healed himself")
    near(snap.actors[guts.key].heal_sources["item:38"], 230.935, 1e-6, "with item 38")
    eq(shown(), true, "the window turns into the summary")
    eq(ui.has_text(mod("i18n").t("fight_over")), true, "summary title")

    local log = R.files[LOG_FILE] or ""
    eq(lines_with(log, "fight end"), 1, "one debug line for the fight")
    eq(lines_with(log, "dealt=905 taken=0 healed=231"), 1, "with its totals")

    -- after the fight nothing is counted anywhere
    use_item(38, W.player, 550, 2300)
    frame()
    eq(M.state.fight, nil, "no open fight")
    eq(M.info().fighting, false, "a heal starts no fight")
    eq(M.info().history, 1, "still one entry")
    eq(M.info().errors, 0, "no error caught")
    eq(#R.bad, 0, "no slot read with the wrong kind")
end)

test("scene change abandons the fight", function()
    world()
    local M = load()
    frame()
    W.mode = 2
    frame()
    hit(W.casca, W.goblin, 405.1336, 2647.901)
    local actors = mod("game/actors")
    local goblin = actors.of(W.goblin)
    eq(M.info().fighting, true, "fighting")

    -- a loaded save: the game has a new player character and is back in mode 0 (the party read on the frame after
    -- the hook sees the other player)
    W.player = char("ch000000_00", { name = "Guts", chara_id = 2891076981, hp = 2000, max_hp = 2400 })
    W.mode = 0
    scene_change()
    eq(M.info().fighting, true, "the hook itself only asks for a party read")
    local reads = #R.calls_of("get_PawnCharacterList")
    frame()
    eq(#R.calls_of("get_PawnCharacterList") > reads, true, "the party is read on the next frame")
    eq(M.info().fighting, false, "the open fight is over")
    eq(M.info().history, 1, "and is kept")
    local snap = M.state.history:get(1)
    eq(snap.outcome, "abandoned", "abandoned, not ended by the new world's battle mode")
    near(party_dealt(snap), 405.134, 1e-6, "with its hit")
    eq(mod("game/hits").info().open, 0, "no hit context left")
    eq(actors.of(W.goblin) ~= goblin, true, "cached actors dropped")
    eq(actors.of(W.goblin).key, goblin.key, "the same character gets the same key again")
    eq(shown(), true, "the abandoned fight's summary")
    eq(M.info().errors, 0, "no error caught")
end)

test("a player swap found by the party read resets once; the scene hook then only re-reads", function()
    world()
    local M = load()
    frame()
    W.mode = 2
    frame()
    frame() -- the party read the fight start asked for
    hit(W.casca, W.goblin, 405.1336, 2647.901)
    local actors = mod("game/actors")
    local reset, resets = actors.reset, 0
    actors.reset = function()
        resets = resets + 1
        return reset()
    end
    -- no hook at all: the once-a-second party read sees the new player
    W.player = char("ch000000_00", { name = "Guts", chara_id = 2891076981, hp = 2000, max_hp = 2400 })
    frame()
    eq(resets, 0, "not before the party is read")
    W.mode = 0 -- the new world's battle mode is read after the party, so the fight is abandoned, not ended
    frame(1)
    eq(resets, 1, "the read after a second resets")
    eq(M.info().fighting, false, "the fight is over")
    eq(M.state.history:get(1).outcome, "abandoned", "abandoned")
    -- the scene hook comes late, with the new player already remembered
    scene_change()
    frame()
    frame(1)
    actors.reset = reset
    eq(resets, 1, "reset happened once")
    eq(M.info().history, 1, "one fight")
    eq(M.info().errors, 0, "no error caught")
end)

test("a scene change with the same player keeps the open fight; a missing player resets", function()
    world()
    local M = load()
    frame()
    W.mode = 2
    frame()
    hit(W.casca, W.goblin, 405.1336, 2647.901)
    local actors = mod("game/actors")
    local goblin = actors.of(W.goblin)
    local reads = #R.calls_of("get_PawnCharacterList")
    scene_change()
    eq(M.info().fighting, true, "same player: the fight goes on")
    eq(actors.of(W.goblin), goblin, "cached actors kept")
    eq(#R.calls_of("get_PawnCharacterList"), reads, "nothing read inside the hook")
    frame()
    eq(#R.calls_of("get_PawnCharacterList") > reads, true, "the party is read again on the next frame")
    hit(W.player, W.goblin, 500, 2147.901)
    end_battle()
    eq(M.info().history, 1, "one fight")
    eq(M.state.history:get(1).outcome, "end", "it ended by the battle mode")
    near(party_dealt(M.state.history:get(1)), 905.134, 1e-6, "with both hits, before and after the scene change")

    -- no player (a load in progress): everything is reset
    W.mode = 2
    frame()
    strike()
    W.player = nil
    scene_change()
    eq(M.info().fighting, false, "no player: the fight is abandoned")
    eq(M.state.history:get(1).outcome, "abandoned", "outcome")
    eq(actors.of(W.goblin) ~= goblin, true, "cached actors dropped")
    W.mode = 0
    frame()
    eq(M.info().errors, 0, "no error caught")
end)

test("scene reset forgets enemy data", function()
    world()
    local calc = R.object(EDC, {}, {
        get_WeakPointSettings = function() return 64 end,
        get_ResistSettings = function() return 16 end,
        get_Defence = function() return 250 end,
        get_MagicDefence = function() return 250 end,
    })
    W.goblin.chara_id = 5201
    W.goblin.methods.get_DamageCalculator = function() return calc end
    local M = load()
    local actors, enemies = mod("game/actors"), mod("game/enemies")
    M.state.settings:set("journal", false) -- the journal reads the kind's table on its own
    local function reads() return #R.calls_of("get_DamageCalculator") end
    frame()
    W.mode = 2
    frame()
    strike()
    eq(reads(), 1, "the first hit on the kind reads it")
    strike()
    eq(reads(), 1, "the second does not")
    local foe = enemies.data(W.goblin, actors.of(W.goblin))
    eq(foe.weak, 64, "the record")
    eq(foe.defence, 250, "with its numbers")
    eq(reads(), 1, "kept")
    -- a scene change that keeps the player keeps the data
    scene_change()
    eq(enemies.data(W.goblin, actors.of(W.goblin)), foe, "same player: the record stays")
    eq(reads(), 1, "nothing read again")
    -- no player: a new world, nothing is kept
    W.player = nil
    scene_change()
    local after = enemies.data(W.goblin, actors.of(W.goblin))
    eq(reads(), 2, "read again after the reset")
    eq(after ~= foe, true, "a new record")
    eq(after.weak, 64, "from the game")
    W.mode = 0
    frame()
    eq(M.info().errors, 0, "no error caught")
end)

test("the healing spot's heal goes on after its touches, but not into the next fight nor past a load", function()
    world()
    local M = load()
    local actors = mod("game/actors")
    frame()
    spot_touch(W.casca, W.player)       -- the frame before the fight opens
    W.mode = 2
    frame()
    strike()
    for _ = 1, 5 do frame(0.4) end      -- 2 s later, no touch since
    spot_heal(W.player, 1.5)
    spot_touch(W.casca, W.player)
    spot_heal(W.player, 1.5)            -- in the touch's frame
    for _ = 1, 5 do frame(0.5) end      -- 5 frames and 2.5 s later the spot no longer touches
    spot_heal(W.player, 1.5)
    frame(4)                            -- 6.5 s after the touch
    spot_heal(W.player, 1.5)
    -- touched as the battle ends; healed 4 frames and 3.2 s later, in the next fight
    spot_touch(W.casca, W.player)
    end_battle()
    frame()
    W.mode = 2
    frame()
    strike()
    spot_heal(W.player, 1.5)
    end_battle()
    eq(M.info().history, 2, "two fights")
    local casca = actors.of(W.casca).key
    local first, second = M.state.history:get(2), M.state.history:get(1)
    near(first.actors[casca].heal_done, 4.5, 1e-6, "2 s after the touch before the fight, the touch's frame and 2.5 s "
        .. "later: Casca")
    -- a heal on a party member that nobody can be found for is his own; the player did not hit: regeneration
    local player = actors.of(W.player).key
    near(first.actors[player].heal_sources["self:regen"], 1.5, 1e-6, "6.5 s later: his own")
    near(second.actors[player].heal_sources["self:regen"], 1.5, 1e-6, "the next fight: his own")
    eq(first.actors.other, nil, "nothing is «other»'s"); eq(second.actors.other, nil, "nor in the next fight")
    eq(second.actors[casca].heal_done, 0, "not Casca")

    -- a load forgets the touches
    W.mode = 2
    frame()
    spot_touch(W.casca, W.player)
    local key, f, t = actors.of(W.player).key, M.info().frame, M.state.t
    eq(M.state.attrib:healer_for(f, key, t), actors.of(W.casca), "the touch is known")
    W.player = nil
    scene_change()
    eq(M.state.attrib:healer_for(f, key, t), nil, "forgotten when the player is gone")
    eq(M.state.attrib:healer_for(f + 10, key, t + 1), nil, "and its lingering heal too")
    eq(M.info().errors, 0, "no error caught")
end)

-- What «Прочее» held turned out, logged in game, to be self-effects (a member's own damage and heals).
local EQUIPPED = "hasEquipedSkill(app.Character.JobEnum, app.HumanCustomSkillID)"

-- `c` is a Warrior; `pact`: with Blood Pact (Job05_ScarletVow) equipped.
local function warrior(c, pact)
    R.enum("app.HumanCustomSkillID", { None = 0, Job05_IndomitableLash = 58, Job05_ScarletVow = 111 })
    local jobs = R.object("app.JobContext", { CurrentJob = 5 })
    local skills = R.object("app.HumanSkillContext", {}, {
        [EQUIPPED] = function(_, job, id) return pact and job == 5 and id == 111 end,
    })
    local human = R.object("app.Human", { ["<SkillContext>k__BackingField"] = skills },
        { get_JobContext = function() return jobs end })
    c.methods.get_Human = function() return human end
end

-- A hit `victim` does to himself: no attacker, the DamageInfo names his own GameObject (Blood Pact's cost, a fall).
-- `fields`: more fields of the DamageInfo (its Position).
local function own_tick(victim, final, fields)
    local di = R.object(DI, {
        ["<DamageHitController>k__BackingField"] = victim.hc,
        ["<AttackGameObject>k__BackingField"] = victim.go, ["<DamageGameObject>k__BackingField"] = victim.go,
    }, {})
    for k, v in pairs(fields or {}) do di.fields[k] = v end
    R.enter(hook(HC, "damageProc"), { R.CTX, slot(victim.hc), slot(di) })
    R.enter(hook(HC, "updateDamage"), { R.CTX, slot(victim.hc), slot(di), R.int_slot(0xFFFFFFFF), R.f32_slot(final),
        R.int_slot(0) })
    victim.hp = victim.hp - final
    R.leave(nil)
    return R.leave(true)
end

local function row_names(rows)
    local out = {}
    for _, r in ipairs(rows or {}) do out[#out + 1] = r.name or r.label end
    return table.concat(out, ", ")
end

test("self-effects: Blood Pact's cost and a member's sourceless heals are his own, an enemy's fall a row of its own", function()
    world()
    warrior(W.casca, true)
    local M = load()
    local actors = mod("game/actors")
    frame()
    W.mode = 2
    frame()
    strike()                            -- Casca's own hit
    spot_heal(W.casca, 100)             -- in its frame: lifesteal
    frame(); frame(); frame()
    spot_heal(W.casca, 50)              -- 3 frames after it: lifesteal
    frame()
    spot_heal(W.casca, 2)               -- 4 frames after it: regeneration
    hit(W.player, W.goblin, 10, W.goblin.hp - 10)
    spot_heal(W.casca, 1)               -- the player's hit does not make Casca's heal lifesteal
    own_tick(W.casca, 1.6)              -- Blood Pact's cost, every frame
    frame()
    own_tick(W.casca, 1.6)
    own_tick(W.player, 5)               -- the player has no Blood Pact
    frame(3.1)
    own_tick(W.goblin, 1000)            -- the goblin falls, over 3 s after the party's last hit on it
    frame(1)
    local live = M.state.live_model
    eq(row_names(live.damage.rows), "Guts, Casca, Falls and environment", "the fall: a grey row after the party")
    eq(live.damage.rows[3].kind, "other", "grey"); eq(live.damage.total, "20", "outside the party's total")
    eq(row_names(live.taken.rows), "Self → Guts, Blood Pact → Casca", "each one's own, by source")
    eq(row_names(live.heal.rows), "Casca", "his own heals: his healing row"); eq(live.heal.total, "153", "in the total")
    end_battle()
    eq(M.info().history, 1, "the fight is kept")
    local snap = M.state.history:get(1)
    local casca, guts = snap.actors[actors.of(W.casca).key], snap.actors[actors.of(W.player).key]
    near(casca.heal_sources["self:lifesteal"], 150, 1e-6, "lifesteal: 0 and 3 frames after his hit")
    near(casca.heal_sources["self:regen"], 3, 1e-6, "regeneration: 4 frames after, and after another's hit")
    near(casca.taken_from["self:blood_pact"], 3.2, 1e-5, "Blood Pact's cost"); eq(casca.taken_from.other, nil, "not Other")
    near(casca.dealt, 10, 1e-9, "never dealt: his blow only")
    near(guts.taken_from["self:self"], 5, 1e-6, "the player's own"); near(guts.dealt, 10, 1e-9, "his blow only")
    near(snap.actors.env.dealt, 1000, 1e-6, "the fall"); eq(snap.actors.other, nil, "nothing left for «Прочее»")
    local summary = M.state.summary_model
    eq(row_names(summary.allies.rows), "Falls and environment", "the summary's grey rows")
    eq(row_names(summary.heal.rows), "Casca", "the summary's healing")
    eq(M.info().errors, 0, "no error caught")
    eq(#R.bad, 0, "no slot read with the wrong kind")
end)

-- A loaded save, the battle music on in it at once: another player character, the pawn and the goblin at the
-- addresses they had.
local function load_a_save()
    W.player = char("ch000000_00", { name = "Guts", chara_id = 2891076981, hp = 2000, max_hp = 2400 })
    scene_change()
    frame()
end

test("a new world forgets the blow before it: an enemy that falls right after a load was not knocked down", function()
    world()
    local M = load()
    local actors = mod("game/actors")
    frame()
    W.mode = 2
    frame()
    strike()
    own_tick(W.goblin, 300)             -- right after Casca's blow: hers
    load_a_save()
    own_tick(W.goblin, 200)             -- a frame later, but in another world
    hit(W.player, W.goblin, 20, W.goblin.hp - 20)
    end_battle()
    eq(M.info().history, 2, "a fight in each world")
    local before, after = M.state.history:get(2), M.state.history:get(1)
    local casca = actors.of(W.casca).key
    near(before.actors[casca].dealt, 310, 1e-6, "her blow and the fall after it")
    near(after.actors.env and after.actors.env.dealt or 0, 200, 1e-6, "the fall after the load: the enemy's own")
    eq(after.actors[casca] and after.actors[casca].dealt or 0, 0, "not hers")
    eq(M.info().errors, 0, "no error caught")
end)

test("a new world forgets the party's health before it: more of it after a load is no heal", function()
    world()
    local M = load()
    local actors = mod("game/actors")
    frame()
    W.mode = 2
    frame()
    strike()
    W.casca.hp = W.casca.hp + 100       -- no heal call: seen by her health alone
    frame()
    W.casca.hp = W.casca.hp + 150       -- the save was made with more of it
    load_a_save()
    strike()
    W.casca.hp = W.casca.hp + 30
    frame()
    end_battle()
    eq(M.info().history, 2, "a fight in each world")
    local casca = actors.of(W.casca).key
    near(M.state.history:get(2).actors[casca].heal_done, 100, 1e-6, "the rise in the fight before")
    near(M.state.history:get(1).actors[casca].heal_done, 30, 1e-6, "the one after the load, not the load's")
    eq(M.info().errors, 0, "no error caught")
end)

-- Lifesteal is a heal the game asked to be at least 10 HP (logged in game: 30-507 HP; regeneration 1-4 HP).
test("self-effects: a heal of less than 10 HP right after his hit is regeneration; the amount asked decides", function()
    world()
    local M = load()
    local actors = mod("game/actors")
    frame()
    W.mode = 2
    frame()
    strike()
    spot_heal(W.casca, 9)               -- in the hit's frame, 9 HP: regeneration
    spot_heal(W.casca, 10)              -- 10 HP: lifesteal
    -- 50 HP asked, 5 gained (near his full HP): the amount asked says lifesteal
    R.enter(hook(HC, "recoverHp"), { R.CTX, slot(W.casca.hc), R.f32_slot(50), R.int_slot(0), R.int_slot(0),
        R.int_slot(0) })
    W.casca.hp = W.casca.hp + 5
    R.leave(nil)
    end_battle()
    local casca = M.state.history:get(1).actors[actors.of(W.casca).key]
    near(casca.heal_sources["self:regen"], 9, 1e-6, "the 9 HP heal")
    near(casca.heal_sources["self:lifesteal"], 15, 1e-6, "the 10 HP heal and the 5 HP one asked as 50")
end)

-- The in-game check found no lifesteal at all: the game heals inside his damageProc, before the hit is counted.
test("self-effects: lifesteal from the start of his hit, inside it too; a blow that removed nothing counts", function()
    world()
    local M = load()
    local actors = mod("game/actors")
    frame()
    W.mode = 2
    frame()
    strike()                            -- opens the fight
    for _ = 1, 5 do frame() end         -- that hit is too old now
    -- Casca's blow on the goblin: the game heals him inside it, before updateDamage
    local function di_of()
        local aud = R.object("app.AttackUserData", { _ElementType = -1 },
            { get_Name = function() return "CS_14_緋染_N軽攻撃" end })
        return R.object(DI, { ["<DamageHitController>k__BackingField"] = W.goblin.hc,
            ["<AttackHitController>k__BackingField"] = W.casca.hc, ["<AttackUserData>k__BackingField"] = aud }, {})
    end
    local di = di_of()
    R.enter(hook(HC, "damageProc"), { R.CTX, slot(W.goblin.hc), slot(di) })
    spot_heal(W.casca, 120)             -- inside the hit, before it is counted: lifesteal
    R.enter(hook(HC, "updateDamage"), { R.CTX, slot(W.goblin.hc), slot(di), R.int_slot(0xFFFFFFFF), R.f32_slot(300),
        R.int_slot(0) })
    W.goblin.hp = W.goblin.hp - 300
    R.leave(nil)
    R.leave(true)
    frame(); frame(); frame()
    spot_heal(W.casca, 40)              -- 3 frames after the start: lifesteal
    frame()
    spot_heal(W.casca, 30)              -- 4 frames: regeneration
    for _ = 1, 4 do frame() end
    -- a blow that removed nothing (blocked: no updateDamage) began all the same
    R.enter(hook(HC, "damageProc"), { R.CTX, slot(W.goblin.hc), slot(di_of()) })
    R.leave(true)
    spot_heal(W.casca, 25)              -- lifesteal
    for _ = 1, 4 do frame() end
    hit(W.player, W.goblin, 10, W.goblin.hp - 10)
    spot_heal(W.casca, 20)              -- the player's hit: regeneration
    end_battle()
    local casca = M.state.history:get(1).actors[actors.of(W.casca).key]
    near(casca.heal_sources["self:lifesteal"], 185, 1e-6, "inside his hit, 3 frames after it, after the blocked blow")
    near(casca.heal_sources["self:regen"], 50, 1e-6, "4 frames after, and after the player's hit")
    near(casca.dealt, 310, 1e-6, "his hits counted as before"); eq(casca.hits, 2, "two that took HP")
    eq(M.info().errors, 0, "no error caught")
end)

-- A strike is a hit on an enemy; the mage's healing-spot touch on a friend is none.
test("self-effects: a healing-spot touch on a friend does not make the mage's own heal lifesteal", function()
    world()
    local M = load()
    local actors = mod("game/actors")
    frame()
    W.mode = 2
    frame()
    hit(W.player, W.goblin, 10, W.goblin.hp - 10) -- opens the fight; the player's hit
    for _ = 1, 5 do frame() end
    spot_touch(W.casca, W.player)       -- Casca's healing spot touches the player
    spot_heal(W.casca, 50)              -- in the touch's frame, 50 HP on Casca with no source
    frame()
    strike()                            -- her blow on the goblin
    spot_heal(W.casca, 40)              -- lifesteal
    end_battle()
    local casca = M.state.history:get(1).actors[actors.of(W.casca).key]
    near(casca.heal_sources["self:regen"], 50, 1e-6, "after the touch: regeneration")
    near(casca.heal_sources["self:lifesteal"], 40, 1e-6, "after her blow on an enemy: lifesteal")
end)

-- Eir, an ally who casts from grimoires, healed herself and it went to «Прочее»: an ally's heal with no source is her
-- own, as a party member's.
test("self-effects: an ally's sourceless heals are her own, lifesteal after her blow; the party's and others' as before",
        function()
    world()
    -- the heal sink, to hand it a heal the game passes for friends only
    local heals = mod("game/heals")
    local install = heals.install
    heals.install = function(sink, attrib)
        W.heal_sink = sink
        return install(sink, attrib)
    end
    local M = load()
    local actors = mod("game/actors")
    local eir = char("ch300700_00_1", { name = "Eir", hp = 1200, max_hp = 1500 })
    local villager = char("ch300522_00_1", { name = "Claudia", hp = 500, max_hp = 800 })
    frame()
    W.mode = 2
    frame()
    strike()                            -- Casca's blow opens the fight
    hit(eir, W.goblin, 10, W.goblin.hp - 10)   -- Eir fights for the party: an ally from the end of this blow
    eq(actors.of(eir).kind, "ally", "an ally")
    for _ = 1, 5 do frame() end
    spot_heal(eir, 100)                 -- no blow of hers just before: her regeneration
    hit(eir, W.goblin, 10, W.goblin.hp - 10)   -- her blow
    spot_heal(eir, 100)                 -- in its frame: lifesteal
    frame(); frame(); frame()
    spot_heal(eir, 50)                  -- 3 frames after it: lifesteal
    frame()
    spot_heal(eir, 2)                   -- 4 frames after it: regeneration
    strike()
    spot_heal(W.casca, 40)              -- a party member's as before: lifesteal after her blow
    -- a neutral character in the fight (the player's blow) healed with no source: «Прочее»'s as before
    hit(W.player, villager, 5, villager.hp - 5)
    W.heal_sink.heal({ t = W.t, target = actors.of(villager), amount = 30, effective = 30, source = { kind = "other" } })
    end_battle()
    eq(M.info().history, 1, "the fight is kept")
    local snap = M.state.history:get(1)
    local her = snap.actors[actors.of(eir).key]
    near(her.heal_sources["self:lifesteal"], 150, 1e-6, "lifesteal: 0 and 3 frames after her blow")
    near(her.heal_sources["self:regen"], 102, 1e-6, "regeneration: before her blow, and 4 frames after it")
    near(her.heal_done, 252, 1e-6, "she healed"); near(her.heal_received, 252, 1e-6, "herself")
    eq(her.heal_sources.other, nil, "nothing of hers is «Прочее»'s")
    near(snap.actors[actors.of(W.casca).key].heal_sources["self:lifesteal"], 40, 1e-6, "Casca's lifesteal")
    near(snap.actors.other.heal_done, 30, 1e-6, "the neutral character's heal: «Прочее»'s")
    near(snap.actors.other.heal_sources.other, 30, 1e-6, "with no source")
    near(snap.actors[actors.of(villager).key].heal_received, 30, 1e-6, "on her")
    eq(M.info().errors, 0, "no error caught")
end)

-- Argent Tonic heals the party as the mage's Job03_FullRecover state ends; states are read only in a fight.
test("Argent Tonic: the mage's heal on the party is hers; her state is read only while a fight is open", function()
    world()
    R.enum("app.HumanCustomSkillID", { None = 0, Job03_FullRecover = 210 })
    local reads, value = 0, 0
    local human = R.object("app.Human", {}, {})
    setmetatable(human.fields, { __index = function(_, k)
        if k == "<CustomSkillState>k__BackingField" then reads = reads + 1; return value end
    end })
    W.casca.methods.get_Human = function() return human end
    local M = load()
    local actors = mod("game/actors")
    frame()
    -- no fight: her state is not read, so a Tonic just before the fight opens is not seen
    value = 210
    frame(); frame()
    value = 0
    eq(reads, 0, "nothing read outside a fight")
    W.mode = 2
    frame()
    strike()
    W.player.hp = 1000
    spot_heal(W.player, 1400)           -- 2 frames after her state ended, but it was never read
    eq(reads > 0, true, "read in the fight")
    for _ = 1, 12 do frame() end
    -- in the fight: her Tonic, then the heal as the state ends
    value = 210
    frame(); frame()
    value = 0
    frame()
    W.player.hp = 1000
    spot_heal(W.player, 1400)           -- 1 frame after her last frame in the state: hers
    for _ = 1, 10 do frame() end
    W.player.hp = 1000
    spot_heal(W.player, 1400)           -- 11 frames after it: the player's own
    end_battle()
    local snap = M.state.history:get(1)
    local casca, player = actors.of(W.casca).key, actors.of(W.player).key
    near(snap.actors[casca].heal_sources.skill, 1400, 1e-6, "Casca's Argent Tonic")
    near(snap.actors[player].heal_sources["self:regen"], 2800, 1e-6, "the other two: the player's own")
    eq(snap.detail.heals[casca][player]["skill_id:Job03_FullRecover"].n, 1, "by the skill")
    local after = reads
    for _ = 1, 5 do frame() end
    eq(reads, after, "no reads once the fight is over")
    eq(M.info().errors, 0, "no error caught")
end)

-- A slam or a part break on an enemy has no attacker and no AttackGameObject: «Падения и среда».
test("self-effects: a sourceless hit on an enemy with no AttackGameObject is «Падения и среда»; a DoT tick «Прочее»",
        function()
    world()
    local M = load()
    frame()
    W.mode = 2
    frame()
    strike()
    frame(3.1)                                    -- over 3 s after the party's last hit on it
    dot_tick(W.goblin, 1700, W.goblin.hp - 1700)  -- no attacker, no status: a slam
    W.burning[FIRE_SPREAD] = 0                    -- a burn nobody known caused
    dot_tick(W.goblin, 30, W.goblin.hp - 30)
    W.burning = {}
    end_battle()
    local snap = M.state.history:get(1)
    near(snap.actors.env.dealt, 1700, 1e-6, "the slam"); near(snap.actors.other.dealt, 30, 1e-6, "the burn tick")
end)

-- The Evil Eye's two bodies (one CharaID, one HP pool); a hit on one is mirrored on the other by a sourceless hit
-- whose Flag has bit 39 set.
test("linked bodies: the Evil Eye's hits are counted once, on one enemy", function()
    world()
    local eye_a = char("ch270000_00", { name = "Лихое око", chara_id = 469873306, hostile = true, hp = 650000,
        max_hp = 650000 })
    local eye_b = char("ch270000_00", { name = "Лихое око", chara_id = 469873306, hostile = true, hp = 650000,
        max_hp = 650000 })
    -- both bodies burn, by Casca's fire: a mirror on a burning body is still no tick of hers
    local burning = R.object("app.StatusConditionCtrl", {}, {
        [ACTIVE] = function(_, st) return st == FIRE_SPREAD end,
        [CAUSED] = function() return W.casca.chara_id end,
    })
    eye_a.methods.get_StatusConditionCtrl = function() return burning end
    eye_b.methods.get_StatusConditionCtrl = function() return burning end
    local function mirror(body, final, flag)
        local di = R.object(DI, { ["<DamageHitController>k__BackingField"] = body.hc, Flag = flag or 566935691817 }, {})
        R.enter(hook(HC, "damageProc"), { R.CTX, slot(body.hc), slot(di) })
        R.enter(hook(HC, "updateDamage"), { R.CTX, slot(body.hc), slot(di), R.int_slot(0xFFFFFFFF), R.f32_slot(final),
            R.int_slot(0) })
        body.hp = body.hp - final
        R.leave(nil)
        return R.leave(true)
    end
    local M = load()
    local actors = mod("game/actors")
    frame()
    W.mode = 2
    frame()
    hit(W.casca, eye_a, 1000, eye_a.hp - 1000)
    mirror(eye_b, 1000)                         -- the same frame
    frame()
    hit(W.player, eye_a, 2000, eye_a.hp - 2000)
    frame()
    mirror(eye_b, 2000)                         -- the next frame
    mirror(eye_b, 0, 549755822665)              -- a sync with no loss
    frame()
    hit(W.player, eye_b, 3000, eye_b.hp - 3000)  -- the party hits the other body
    mirror(eye_a, 3000)
    frame(1)
    local live = M.state.live_model
    eq(live.damage.total, "6 000", "the party's damage, once"); eq(#live.damage.rows, 2, "no grey row")
    end_battle()
    local snap = M.state.history:get(1)
    local a, b = actors.of(eye_a).key, actors.of(eye_b).key
    eq(snap.enemies[b], nil, "one body is no enemy of its own"); near(snap.actors[a].taken, 6000, 1e-6, "the pool's loss")
    near(snap.actors[actors.of(W.casca).key].dealt, 1000, 1e-6, "Casca's own hit only: no mirror as her burn tick")
    eq(snap.actors.env, nil, "nothing for «Падения и среда»")
    eq(#M.state.summary_model.enemies, 1, "one enemy row in the summary")
    eq(M.info().errors, 0, "no error caught")
end)

-- In a fight with Gagana the game made each pawn anew (two actor keys per pawn, one CharaID).
test("a pawn the game makes anew mid-fight stays one row; a late hit of his old object is his", function()
    world()
    local M = load()
    local actors = mod("game/actors")
    frame()
    W.mode = 2
    frame()
    frame()
    local old = W.casca
    hit(old, W.goblin, 100, W.goblin.hp - 100)
    local casca = actors.of(old)
    W.casca = char("ch100000_00", { name = "Casca", chara_id = old.chara_id, hp = 1500, max_hp = 1800 })
    W.pawns = { W.casca }
    hit(W.casca, W.goblin, 200, W.goblin.hp - 200)   -- before the next party read
    frame(1)                                          -- the party read
    hit(W.casca, W.goblin, 300, W.goblin.hp - 300)
    hit(old, W.goblin, 50, W.goblin.hp - 50)          -- the old object's late hit
    hit(W.goblin, old, 30, old.hp - 30)               -- and a late hit on it
    hit(W.goblin, W.casca, 40, W.casca.hp - 40)
    frame(1)
    local live = M.state.live_model
    eq(row_names(live.damage.rows), "Casca", "one row"); eq(live.damage.total, "650", "all her damage")
    eq(row_names(live.taken.rows), "Goblin → Casca", "one row of damage taken")
    end_battle()
    local snap = M.state.history:get(1)
    local rows = 0
    for _, s in pairs(snap.actors) do
        if s.actor.name == "Casca" then rows = rows + 1 end
    end
    eq(rows, 1, "one Casca in the fight")
    near(snap.actors[casca.key].dealt, 650, 1e-6, "before, after and the old object's late hit")
    near(snap.actors[casca.key].taken, 70, 1e-6, "taken on both objects")
    eq(actors.of(W.casca), casca, "the same actor"); eq(casca.kind, "pawn", "still a pawn")
    eq(M.info().errors, 0, "no error caught")
end)

test("self-effects: «Падения и среда» follows the «Прочее» switches", function()
    world({ settings = { live_other = false, summary_other = false, language = "ru" } })
    local M = load()
    frame()
    W.mode = 2
    frame()
    strike()
    frame(3.1)                          -- over 3 s after the party's last hit on it
    own_tick(W.goblin, 1000)
    frame(1)
    eq(row_names(M.state.live_model.damage.rows), "Casca", "no grey row in the live window")
    end_battle()
    eq(row_names(M.state.summary_model.allies.rows), "", "nor in the summary")
    near(M.state.history:get(1).actors.env.dealt, 1000, 1e-6, "still counted")
end)

test("a fight without a hit between the party and an enemy is not kept", function()
    world({ settings = { debug = true } })
    local M = load()
    frame()
    fight()
    eq(M.info().history, 0, "empty fight not pushed")
    eq(M.info().fighting, false, "not fighting")
    eq(shown(), false, "the window goes back to showing nothing")

    fight(strike)
    eq(M.info().history, 1, "a real fight is pushed")
    local real = M.state.history:get(1)
    eq(shown(), true, "its summary")

    -- battle music with only Casca's burn ticks in it: not a real fight either
    W.burning[FIRE_SPREAD] = W.casca.chara_id
    fight(function()
        dot_tick(W.goblin, 30, W.goblin.hp - 30)
        frame()
        dot_tick(W.goblin, 30, W.goblin.hp - 30)
    end)
    W.burning = {}
    eq(M.info().fighting, false, "ended with the music")
    eq(M.info().history, 1, "DoT-only fight not pushed")
    eq(M.state.history:get(1), real, "the real fight is still the newest")
    eq(shown(), true, "its summary is back")
    eq(ui.has_text(mod("i18n").t("fight_over")), true, "the summary title")
    local log = R.files[LOG_FILE] or ""
    eq(lines_with(log, "fight end"), 1, "one kept fight in the debug log")
    eq(lines_with(log, "dropped end"), 2, "two dropped ones")

    -- hidden before an empty fight, hidden after it
    ui.keys_down[F6] = true
    frame()
    ui.keys_down[F6] = nil
    eq(shown(), false, "hidden")
    fight()
    eq(shown(), false, "still hidden")
    eq(M.info().history, 1, "still one fight")

    -- an enemy's blow on the party counts too
    fight(function() hit(W.goblin, W.casca, 50, W.casca.hp - 50) end)
    eq(M.info().history, 2, "enemy -> party is a real fight")
    eq(#R.bad, 0, "no slot read with the wrong kind")
end)

test("a fight that is not kept leaves the window as F6 or the × left it during the music", function()
    world()
    local M = load()
    frame()
    fight(strike)
    eq(overlay_shown(), true, "the summary")
    -- battle music with no blow, the window hidden during it: the summary does not come back when the music ends
    fight(function()
        eq(overlay_shown(), true, "the live window")
        press(F6)
        eq(overlay_shown(), false, "F6 hides it")
    end)
    eq(M.info().history, 1, "not kept")
    eq(M.state.mode, "summary", "the summary's mode again")
    eq(overlay_shown(), false, "still hidden")
    -- hidden before the music and by nobody during it: hidden after it
    fight(function() eq(overlay_shown(), true, "the music shows the live window") end)
    eq(overlay_shown(), false, "as before the music")
    -- hidden and shown again during it: shown after it
    fight(function()
        press(F6)
        press(F6)
        eq(overlay_shown(), true, "hidden and shown again")
    end)
    eq(overlay_shown(), true, "the summary shown")
    -- the × hides it as F6 does
    fight(function()
        ui.drawing_ui = true
        ui.press("hide")
        frame()
        ui.drawing_ui = false
        frame()
        eq(overlay_shown(), false, "× hides the live window")
    end)
    eq(overlay_shown(), false, "and the summary stays hidden")
    eq(M.info().history, 1, "none of them kept")

    -- fights that start with the window hidden: what F6 shows during the music stays shown after it
    world({ settings = { meter_in_fight = false } })
    M = load()
    frame()
    fight(strike)
    eq(overlay_shown(), false, "the summary hidden")
    fight(function()
        press(F6)
        eq(overlay_shown(), true, "F6 shows the live window")
    end)
    eq(M.info().history, 1, "not kept")
    eq(overlay_shown(), true, "the summary, as F6 left the window")
    eq(M.info().errors, 0, "no error caught")
end)

test("a corpse hit after the end opens no fight", function()
    world()
    local M = load()
    frame()
    fight(function() hit(W.casca, W.goblin, 4000, 0) end) -- the goblin dies
    eq(M.info().history, 1, "the real fight")
    local real = M.state.history:get(1)
    eq(real.enemies[mod("game/actors").of(W.goblin).key].killed, true, "with its kill")

    -- the game still runs updateDamage on the dead goblin (hp0 = 0)
    hit(W.player, W.goblin, 500, 0)
    eq(M.info().fighting, false, "a hit on a corpse starts no fight")
    frame()
    hit(W.casca, W.goblin, 300, 0)
    frame(10.5)
    eq(M.info().history, 1, "no phantom fight")
    eq(M.state.history:get(1), real, "the real fight is still the newest")
    eq(M.state.mode, "summary", "its summary stays")
    eq(ui.has_text(mod("i18n").t("victory")), true, "the summary title: the goblin was killed")

    -- battle music with only corpse hits in it is not kept either
    fight(function() hit(W.player, W.goblin, 500, 0) end)
    eq(M.info().history, 1, "music and corpse hits only: not kept")
    eq(M.state.history:get(1), real, "still the real fight")
    eq(M.info().errors, 0, "no error caught")
end)

test("a burn tick after the end keeps the summary", function()
    world()
    local M = load()
    frame()
    fight(strike)
    eq(M.info().history, 1, "the real fight")
    local real = M.state.history:get(1)

    -- Casca's fire burns on after the music stopped
    W.burning[FIRE_SPREAD] = W.casca.chara_id
    dot_tick(W.goblin, 30, W.goblin.hp - 30)
    eq(M.info().fighting, false, "a burn tick starts no fight")
    frame()
    eq(M.state.mode, "summary", "the summary stays")
    eq(shown(), true, "on screen")
    eq(ui.has_text(mod("i18n").t("fight_over")), true, "the summary title")
    dot_tick(W.goblin, 30, W.goblin.hp - 30)
    frame(10.5)
    eq(M.info().history, 1, "nothing added")
    eq(M.state.history:get(1), real, "the real fight is still the newest")
    eq(M.info().errors, 0, "no error caught")
end)

test("toggle key hides and shows on the press edge", function()
    world()
    local M = load()
    frame()
    fight(strike)
    eq(shown(), true, "summary shown")
    ui.keys_down[F6] = true
    frame()
    eq(shown(), false, "pressed: hidden")
    frame()
    eq(shown(), false, "held: still hidden")
    ui.keys_down[F6] = nil
    frame()
    eq(shown(), false, "released: still hidden")
    ui.keys_down[F6] = true
    frame()
    eq(shown(), true, "pressed again: shown")
    frame()
    eq(shown(), true, "held: still shown")
    ui.keys_down[F6] = nil
    frame(600)
    eq(shown(), true, "summary_autohide 0: the summary stays")

    -- hidden during the summary, the next fight brings the window back
    ui.keys_down[F6] = true
    frame()
    ui.keys_down[F6] = nil
    eq(shown(), false, "hidden")
    W.mode = 2
    frame()
    eq(shown(), true, "a new fight shows the live window")
    eq(M.info().fighting, true, "fighting")

    -- the key comes from the settings (F8 is the settings window's)
    eq(M.state.settings:set("toggle_key", F9), true, "F9 set")
    ui.keys_down[F6] = true
    frame()
    eq(shown(), true, "F6 is no longer the key")
    ui.keys_down[F9] = true
    frame()
    eq(shown(), false, "F9 is")
end)

test("reload does not install hooks twice", function()
    world()
    load()
    frame()
    eq(#R.hooks, #HOOKED, "every method hooked once")
    W.mode = 2
    frame()
    hit(W.casca, W.goblin, 405.1336, 2647.901)

    local M = load() -- the same Lua state: DD2DM and DD2DM_HOOKS stay
    eq(#R.hooks, #HOOKED, "no method hooked twice")
    eq(M.info().hooks, #HOOKED, "all still counted as hooked")
    eq(W.entry_regs, 1, "BeginRendering asked for once")
    frame()
    eq(W.frame_regs, 1, "one frame callback")
    eq(#W.draw_ui, 1, "one menu callback")
    local f0 = M.info().frame
    frame()
    eq(M.info().frame, f0 + 1, "one step per frame")
    eq(M.info().loads, 2, "two loads")
    eq(M.info().fighting, true, "the open fight survived the reload")

    -- the hooks of the first load reach the handlers of the second, and the same fight
    hit(W.player, W.goblin, 500, 2147.901)
    end_battle()
    eq(M.info().history, 1, "one fight")
    near(party_dealt(M.state.history:get(1)), 905.134, 1e-6, "both hits, before and after the reload")
    eq(M.info().errors, 0, "no error caught")
end)

test("a reload keeps the last kept fight's return window when an older load kept no time for the window to count from",
    function()
    world()
    local M = load()
    frame()
    fight(strike)
    local last = { fight = M.state.history:get(1), snap = M.state.history:get(1), t1 = M.state.t - 3.1 }
    M.state.last_kept = last                      -- as an older load kept it: no `since`
    M = load()
    eq(M.state.last_kept, last, "kept")
    hit(W.player, W.goblin, 10, W.goblin.hp - 10) -- a new fight opens inside the window
    eq(M.info().errors, 0, "no error caught")
    eq(M.state.fight ~= nil, true, "it opens")
    eq(last.since, last.t1, "the window counts from its end, as it did")
end)

test("a missing method shows a one-line notice in the window, the rest keeps working", function()
    world()
    R.undeclare(CDC)
    local M = load()
    eq(#M.info().missing, 1, "one missing")
    eq(M.info().missing[1], CDC .. "." .. SIG.status, "applyStatusDamage")
    eq(M.info().hooks, #HOOKED - 1, "the others are hooked")
    frame()
    W.mode = 2
    frame()
    local notice = mod("i18n").t("missing_methods", 1)
    eq(ui.has_text(notice), true, "the notice under the live window")
    eq(ui.texts()[#ui.texts()], notice, "as its last line")
    hit(W.casca, W.goblin, 405.1336, 2647.901)
    end_battle()
    eq(ui.has_text(notice), true, "and under the summary")
    near(party_dealt(M.state.history:get(1)), 405.134, 1e-6, "hits are still counted")

    -- in Russian too, uncut (auto -> en -> ru in the settings window)
    window_click("dd2dm_snext:language")
    window_click("dd2dm_snext:language")
    eq(mod("i18n").lang(), "ru", "in Russian")
    frame()
    eq(ui.has_text(mod("i18n").t("missing_methods", 1)), true, "the Russian notice fits the window")
end)

test("the language follows the game; the settings window changes it at once and the save waits", function()
    world()
    R.method("via.gui.GUISystem", "get_MessageLanguage", function() return 6 end, STATIC)
    load()
    local i18n = mod("i18n")
    eq(i18n.lang(), "ru", "auto: the game's Russian")

    -- the settings window with its keys, the REFramework menu closed: the language is on its first page
    frame()
    press(F8)
    press(ENTER)
    press(DOWN)
    press(RIGHT) -- auto -> en
    eq(i18n.lang(), "en", "English at once")
    frame(1)
    eq(R.json_files[SETTINGS_FILE], nil, "not saved within 5 s")
    frame(4.1)
    eq(R.json_files[SETTINGS_FILE].language, "en", "saved after 5 s with the window open")
    press(RIGHT) -- en -> ru
    eq(i18n.lang(), "ru", "Russian at once")
    frame()
    eq(R.json_files[SETTINGS_FILE].language, "en", "the next save waits again")
    press(F8)
    eq(R.json_files[SETTINGS_FILE].language, "ru", "saved when the window closes")

    -- with the REFramework menu open too: saved once both are closed
    ui.drawing_ui = true
    window_click("dd2dm_sprev:language") -- ru -> en
    eq(i18n.lang(), "en", "English by the mouse")
    press(F8)
    eq(R.json_files[SETTINGS_FILE].language, "ru", "the menu is still open: the save waits")
    ui.drawing_ui = false
    frame()
    eq(R.json_files[SETTINGS_FILE].language, "en", "saved when the menu closes")

    -- auto again: the game is asked again now and then
    world()
    local lang = 1
    R.method("via.gui.GUISystem", "get_MessageLanguage", function() return lang end, STATIC)
    load()
    eq(mod("i18n").lang(), "en", "auto: the game's English")
    lang = 6
    frame(3)
    eq(mod("i18n").lang(), "ru", "the game switched to Russian")
end)

test("the summary hides itself after summary_autohide seconds", function()
    world({ settings = { summary_autohide = 5 } })
    load()
    frame()
    fight(strike)
    eq(shown(), true, "summary")
    frame(4.9)
    eq(shown(), true, "4.9 s")
    frame(0.2)
    eq(shown(), false, "5.1 s: hidden")
    ui.keys_down[F6] = true
    frame()
    eq(shown(), true, "the key shows it again")
    ui.keys_down[F6] = nil
    frame(5.1)
    eq(shown(), false, "and it hides again")
end)

test("window actions: history, details, back, hide and move", function()
    world()
    local M = load()
    frame()
    fight(function() hit(W.casca, W.goblin, 405.1336, 2647.901) end)
    fight(function() hit(W.player, W.goblin, 500, 2147.901) end)
    eq(M.info().history, 2, "two fights")
    local actors = mod("game/actors")
    ui.drawing_ui = true
    frame()
    eq(ui.has_text("Guts"), true, "the newest fight: Guts")
    eq(ui.has_text("Casca"), false, "Casca not in it")

    ui.press("history_next")
    frame()
    frame()
    eq(M.state.history_index, 2, "one step back")
    eq(ui.has_text("Casca"), true, "the older fight: Casca")
    ui.press("history_next")
    frame()
    eq(M.state.history_index, 2, "the oldest is the end")
    eq(ui.find("invisible_button", "history_next"), nil, "› is disabled there")
    ui.pressed = {}

    ui.press("damage:" .. actors.of(W.casca).key)
    frame()
    frame()
    eq(ui.find("invisible_button", "back") ~= nil, true, "Casca's details")
    ui.press("back")
    frame()
    frame()
    eq(ui.find("invisible_button", "back"), nil, "back to the summary")
    ui.press("damage:" .. actors.of(W.casca).key)
    frame()
    frame()
    eq(M.state.details_key, actors.of(W.casca).key, "details again")
    ui.drawing_ui = false
    frame()
    eq(M.state.details_key, nil, "dropped when the REFramework menu closes")
    frame()
    eq(ui.find("invisible_button", "back"), nil, "the summary again")

    ui.drawing_ui = true
    ui.press("hide")
    frame()
    frame()
    eq(shown(), false, "× hides")
    ui.keys_down[F6] = true
    frame()
    ui.keys_down[F6] = nil
    eq(shown(), true, "the key shows it")

    ui.mouse_down = true
    frame()
    ui.window_pos = { x = 220, y = 140 }
    frame()
    ui.mouse_down = false
    frame()
    eq(M.state.settings.values.window_x, 220, "dragged to x")
    eq(M.state.settings.values.window_y, 140, "and y")
    ui.drawing_ui = false
    frame()
    eq(R.json_files[SETTINGS_FILE].window_x, 220, "saved when the menu closes")
end)

test("a switched-off block is not built", function()
    world({ settings = { live_taken = false, summary_armor = false, summary_allies = false, summary_other = false } })
    local M = load()
    local i18n = mod("i18n")
    frame()
    W.mode = 2
    frame()
    strike()
    frame(1)
    local live = M.state.live_model
    eq(live.taken, nil, "the damage to the party is off")
    eq(live.damage ~= nil and live.heal ~= nil, true, "damage and healing are built")
    eq(ui.has_text(i18n.t("damage_to_party")), false, "and the window does not show it")
    eq(ui.has_text(i18n.t("damage_to_enemies")), true, "while the others it does")

    end_battle()
    frame()
    local summary = M.state.summary_model
    eq(summary.armor, nil, "the armor block is off"); eq(summary.allies, nil, "so is the allies block: both its switches")
    eq(summary.enemies ~= nil and summary.damage ~= nil and summary.heal ~= nil, true, "the others are built")
    eq(ui.has_text(i18n.t("armor")), false, "not shown either"); eq(ui.has_text(i18n.t("enemies")), true, "enemies are")
end)

test("the window is built with the settings' switches", function()
    world({ settings = { live_damage = false, live_other = false, show_allies = false, summary_enemies = false,
        summary_allies = false, summary_heal = false } })
    local M = load()
    local View = mod("view")
    local live, summary, live_show, summary_show = View.live, View.summary, nil, nil
    View.live = function(snap, t, ctx, show)
        live_show = show
        return live(snap, t, ctx, show)
    end
    View.summary = function(snap, ctx, show)
        summary_show = show
        return summary(snap, ctx, show)
    end
    frame()
    fight(strike)
    View.live, View.summary = live, summary
    local function show_of(show)
        local keys = {}
        for key, value in pairs(show) do keys[#keys + 1] = key .. "=" .. tostring(value) end
        table.sort(keys)
        return table.concat(keys, ",")
    end
    eq(show_of(live_show), "allies=false,damage=false,heal=true,other=false,taken=true", "live: live_*, show_allies")
    eq(show_of(summary_show), "allies=false,armor=true,damage=true,enemies=false,heal=false,other=true", "summary_*")
    eq(M.state.live_model, nil, "the live model went with the fight")
    eq(M.state.summary_model.enemies, nil, "and the summary was built with them")
end)

test("a switch change rebuilds the windows at once", function()
    world({ settings = { renderer = "imgui" } }) -- the outline is a setting of that look alone
    local M = load()
    local i18n = mod("i18n")
    frame()
    fight(strike)
    eq(M.state.summary_model.heal ~= nil, true, "the summary has a healing block")
    window_row("summary_heal")
    ui.keys_down[ENTER] = true
    frame()
    ui.keys_down[ENTER] = nil
    eq(M.state.summary_model.heal, nil, "the summary is rebuilt without the block, in the frame of the key")
    eq(ui.has_text(i18n.t("healed")), false, "and drawn without it")
    frame()
    window_set("summary_heal", true)
    frame()
    eq(M.state.summary_model.heal ~= nil, true, "and with it again, a frame after a click")

    -- every switch rebuilds the models, and a look setting does not
    local keys = { "live_damage", "live_taken", "live_heal", "show_allies", "live_other", "summary_enemies",
        "summary_damage", "summary_armor", "summary_heal", "summary_allies", "summary_other" }
    for _, key in ipairs(keys) do
        frame()
        local before = M.state.summary_model
        window_set(key, not M.state.settings.values[key])
        frame()
        eq(M.state.summary_model ~= before, true, key .. " rebuilds the summary")
    end
    frame()
    local before = M.state.summary_model
    window_set("outline", false)
    frame()
    eq(M.state.settings.values.outline, false, "the outline is off")
    eq(M.state.summary_model, before, "the look of the window needs no rebuild")

    -- in a fight the live window changes with the next frame, not within 0.1 s
    world()
    M = load()
    frame()
    W.mode = 2
    frame()
    strike()
    frame(1)
    eq(M.state.live_model.taken ~= nil, true, "the damage to the party is there")
    window_set("live_taken", false)
    frame()
    eq(M.state.live_model.taken, nil, "gone in the frame after the click")
end)

test("the live window is rebuilt at most 10 times a second", function()
    world()
    load()
    frame()
    W.mode = 2
    frame()
    local View = mod("view")
    local live, builds = View.live, 0
    View.live = function(...)
        builds = builds + 1
        return live(...)
    end
    for _ = 1, 60 do
        hit(W.casca, W.goblin, 10, W.goblin.hp - 10)
        frame(1 / 60)
    end
    View.live = live
    -- 6 or 7 frames of 1/60 s per build, depending on float rounding
    eq(builds >= 8 and builds <= 11, true, "about 10 builds in one second, got " .. builds)
end)

test("a failing view build is tried again only every 0.1 s and the window keeps drawing", function()
    world()
    local M = load()
    frame()
    W.mode = 2
    frame()
    strike()
    frame(1)
    eq(shown(), true, "a good live window")
    local View = mod("view")
    local live, summary, tries = View.live, View.summary, 0
    View.live = function()
        tries = tries + 1
        error("view broke")
    end
    local drawn = 0
    for _ = 1, 60 do
        frame(1 / 60)
        if shown() then drawn = drawn + 1 end
    end
    View.live = live
    eq(tries >= 8 and tries <= 11, true, "about 10 tries in one second, got " .. tries)
    eq(drawn, 60, "the last good live window stays on screen")
    eq(M.info().errors, tries, "every failure counted")

    -- a failing summary is not rebuilt on every frame either
    local summaries = 0
    View.summary = function()
        summaries = summaries + 1
        error("summary broke")
    end
    end_battle()
    frame()
    frame()
    View.summary = summary
    eq(summaries, 1, "one try")
    eq(M.info().history, 1, "the fight is kept anyway")
end)

test("a failing first live build is tried again only every 0.1 s too", function()
    world()
    local M = load()
    frame()
    local View = mod("view")
    local live, tries = View.live, 0
    View.live = function()
        tries = tries + 1
        error("view broke")
    end
    W.mode = 2
    frame()
    eq(M.info().fighting, true, "the fight is open")
    eq(tries, 1, "the first build is tried at once")
    for _ = 1, 59 do frame(1 / 60) end
    View.live = live
    eq(tries >= 8 and tries <= 11, true, "about 10 tries in one second, got " .. tries)
    eq(M.info().errors, tries, "every failure counted")
    frame(0.2)
    eq(M.state.live_model ~= nil, true, "a good build follows")
end)

test("each step of the game frame is guarded on its own", function()
    world()
    local M = load()
    frame()
    local battle, heals = mod("game/battle"), mod("game/heals")
    local poll, heals_poll, heal_polls = battle.poll, heals.poll, 0
    battle.poll = function() error("battle broke") end
    heals.poll = function(...)
        heal_polls = heal_polls + 1
        return heals_poll(...)
    end
    frame()
    frame()
    frame()
    eq(heal_polls, 3, "the HP poll runs although the battle poll raises")
    eq(M.info().errors, 3, "one error per frame")
    -- the clock still ticks: a hit-started fight ends by its idle timeout
    strike()
    eq(M.info().fighting, true, "a party hit starts a fight")
    frame(10.5)
    eq(M.info().fighting, false, "the idle timeout ends it")
    eq(M.info().history, 1, "and it is kept")
    battle.poll, heals.poll = poll, heals_poll
end)

test("the toggle key does nothing while the settings window waits for a new key, nor when it is the new key", function()
    world()
    local M = load()
    local Menu = mod("ui/menu")
    frame()
    fight(strike)
    eq(shown(), true, "summary")
    -- the settings window with its keys: the last page's first row, Enter waits for a key
    press(F8)
    for _ = 1, 7 do press(DOWN) end
    press(ENTER)
    press(ENTER)
    eq(Menu.waiting_for(), "toggle_key", "the window waits for the toggle key")
    ui.keys_down[F6] = true
    frame()
    eq(M.state.hidden, false, "F6 while the window waits: no toggle")
    eq(M.state.settings.values.toggle_key, F6, "F6 is its own key: taken again, the wait is over")
    ui.keys_down[F6] = nil
    frame()
    press(ENTER)
    eq(Menu.capturing(), true, "waiting again")
    ui.keys_down[F9] = true
    frame()
    eq(M.state.settings.values.toggle_key, F9, "the window took F9")
    eq(Menu.capturing(), false, "the wait is over")
    eq(M.state.hidden, false, "F9 pressed for the wait: no toggle")
    frame()
    eq(M.state.hidden, false, "F9 still held right after it was chosen: no toggle")
    ui.keys_down[F9] = nil
    frame()
    press(F9)
    eq(M.state.hidden, true, "the next F9 press toggles")
    eq(overlay_shown(), true, "the meter stays while the settings window is open")
    press(F8)
    eq(overlay_shown(), false, "and hides when it closes")
    press(F9)
    eq(shown(), true, "F9 shows it again")

    -- a wait of the REFramework menu's button left behind by closing the menu does not keep the keys dead
    ui.drawing_ui = true
    frame()
    ui.press("dd2dm_settings_key")
    draw_ui()
    eq(Menu.waiting_for(), "settings_key", "the menu waits")
    ui.keys_down[F9] = true
    frame()
    eq(M.state.hidden, false, "the menu open and waiting: F9 does not toggle")
    ui.keys_down[F9] = nil
    ui.drawing_ui = false
    frame()
    press(F9)
    eq(M.state.hidden, true, "the menu is closed: F9 toggles")
    press(F8)
    eq(settings_shown(), true, "and F8 opens the settings window")
    eq(M.info().errors, 0, "no error caught")
end)

test("a short break of the game's battle does not split the fight; the debug log notes it", function()
    world({ settings = { debug = true } })
    local M = load()
    frame()
    W.mode = 2
    frame()
    hit(W.casca, W.goblin, 405.1336, 2647.901)
    local open = M.state.fight
    -- the game drops to Normal (the battle is ending) for two frames, then back to Battle
    W.mode, W.ending = 0, true
    frame()
    frame(0.03)
    eq(M.info().fighting, true, "the fight is still open")
    eq(M.state.mode, "live", "the window still shows it")
    W.mode = 2
    frame(0.03)
    W.ending = false
    eq(M.state.fight, open, "the same fight")
    eq(M.state.mode, "live", "nothing changed on screen")
    eq(M.info().history, 0, "nothing was finished")
    eq(lines_with(R.files[LOG_FILE], "fight resumed after 0.1s"), 1, "the debug log says so")
    hit(W.player, W.goblin, 500, 2147.901)
    end_battle()
    eq(M.info().history, 1, "one fight")
    local snap = M.state.history:get(1)
    near(party_dealt(snap), 905.134, 1e-6, "with the hits from before and after the break")
    eq(snap.outcome, "win", "the ending flag seen at the break stays")
    local log = R.files[LOG_FILE]
    eq(lines_with(log, "fight win"), 1, "one fight line")
    eq(lines_with(log, "resumed"), 1, "one resume line")
    eq(M.info().errors, 0, "no error caught")
end)

test("a party blow in the end grace takes the end back; the fight ends 3 s after the last mode 0", function()
    world({ settings = { debug = true } })
    local M = load()
    frame()
    W.mode = 2
    frame()
    strike()
    W.mode = 0
    frame()
    frame(1)
    strike() -- the blow comes while the mode is still Normal
    eq(M.info().fighting, true, "the same fight")
    eq(lines_with(R.files[LOG_FILE], "fight resumed after 1.0s"), 1, "the gap is in the debug log")
    -- the mode is still Normal: the next frame opens the grace again, from there
    frame()
    local at = M.state.t
    frame(2.9)
    eq(M.info().fighting, true, "2.9 s")
    frame(0.2)
    eq(M.info().fighting, false, "3.1 s")
    local snap = M.state.history:get(1)
    near(snap.t1, at, 1e-6, "it ends where the mode dropped, the grace is not in its length")
    eq(M.info().errors, 0, "no error caught")
end)

test("a pawn who leaves the party in the middle of a fight stays in it a pawn, with all she did", function()
    world()
    local M = load()
    local actors = mod("game/actors")
    frame()
    W.mode = 2
    frame()
    for _ = 1, 3 do strike() end                             -- Casca: 30
    hit(W.player, W.goblin, 50, W.goblin.hp - 50)
    W.pawns = {}                                             -- she is gone
    frame(1.5)
    hit(W.goblin, W.casca, 40, W.casca.hp - 40)              -- and hit once more
    strike()                                                 -- and strikes back
    local casca = actors.of(W.casca)
    eq(casca.kind, "ally", "no pawn of the party any more")
    local ctx = { names = mod("names").new({}), i18n = mod("i18n") }
    local live = mod("view").live(M.state.fight:snapshot(M.state.t), M.state.t, ctx)
    eq(#live.damage.rows, 2, "the meter: two in the party"); eq(live.damage.total, "90", "with all of hers")
    end_battle()
    local snap = M.state.history:get(1)
    local her = snap.actors[casca.key].actor
    eq(her.kind, "pawn", "the journal: a pawn"); eq(her.order, 1, "at her place")
    eq(M.state.session:total().session.dealt, 90, "the session: the party's damage")
    -- the next fight has her as what she is now
    frame(1)
    fight(function()
        hit(W.player, W.goblin, 50, W.goblin.hp - 50)
        strike()
    end)
    eq(M.state.history:get(1).actors[casca.key].actor.kind, "ally", "the next fight: an ally")
    eq(M.info().errors, 0, "no error caught")
end)

test("an enemy that burns to death after the battle was killed at the fight's end, not after it", function()
    world()
    local M = load()
    frame()
    W.mode = 2
    frame()
    strike()                              -- opens the fight's numbers
    frame(5)
    W.mode = 0
    frame()
    frame(2)
    W.burning[FIRE_SPREAD] = W.casca.chara_id
    dot_tick(W.goblin, W.goblin.hp, 0)    -- 2 s into the 3 s in which the battle may come back
    local at = M.state.fight.enemies[mod("game/actors").of(W.goblin).key].killed_at
    frame(1.5)
    eq(M.info().fighting, false, "over")
    local snap = M.state.history:get(1)
    local e = snap.enemies[mod("game/actors").of(W.goblin).key]
    eq(e.killed, true, "it died in this fight"); eq(at > snap.duration + 1, true, "after the end it was given")
    eq(e.killed_at, snap.duration, "the time told")
    local ctx = { names = mod("names").new({}), i18n = mod("i18n") }
    local m = mod("view").summary(snap, ctx)
    eq(m.enemies[1].status, m.time, "the summary: the fight's length")
    eq(M.info().errors, 0, "no error caught")
end)

test("a party hit on a new enemy in the end grace starts a new fight: the minotaur and the deer", function()
    world({ settings = { debug = true } })
    W.deer = char("ch221001_00_1", { name = "Doe", hostile = true, hp = 250, max_hp = 250 })
    local M = load()
    frame()
    W.mode = 2
    frame()
    strike()                              -- the first enemy, W.goblin
    local first = M.state.fight
    W.mode, W.ending = 0, true            -- it dies, the battle ends
    frame()
    local ended_at = M.state.t
    frame(0.3)
    hit(W.player, W.deer, 100, 150)       -- the player hits a deer in the break
    eq(M.info().fighting, true, "a fight is open")
    eq(M.state.fight ~= first, true, "it is a new one")
    eq(M.info().history, 1, "the old fight was finished and kept")
    local actors = mod("game/actors")
    local old = M.state.history:get(1)
    eq(old.outcome, "win", "as a win")
    near(old.t1, ended_at, 1e-6, "at the moment the battle ended")
    eq(old.enemies[actors.of(W.goblin).key] ~= nil, true, "with its enemy")
    eq(old.enemies[actors.of(W.deer).key], nil, "and without the deer")
    near(party_dealt(old), 10, 1e-6, "and without the deer's damage")
    -- the deer's hit is in the new fight
    local snap = M.state.fight:snapshot(M.state.t)
    near(party_dealt(snap), 100, 1e-6, "the hit lands in the new fight")
    eq(snap.enemies[actors.of(W.deer).key] ~= nil, true, "the deer is its enemy")
    eq(snap.enemies[actors.of(W.goblin).key], nil, "not the goblin")
    eq(M.state.mode, "live", "the window shows the new fight")
    -- the game's battle mode stays at Normal; a fight that started with a hit ends by the idle timeout
    frame(10.5)
    eq(M.info().fighting, false, "the new fight ended")
    eq(M.info().history, 2, "and was kept")
    eq(M.state.history:get(1).enemies[actors.of(W.deer).key] ~= nil, true, "the newest is the deer's")
    eq(M.state.history:get(1).outcome, "end", "by the idle timeout")
    local log = R.files[LOG_FILE] or ""
    eq(lines_with(log, "fight win"), 1, "the first fight's line"); eq(lines_with(log, "fight end"), 1, "the second's")
    eq(lines_with(log, "resumed"), 0, "no resume")
    eq(M.info().errors, 0, "no error caught")
end)

test("townsfolk of 10 health who fight along are allies: the meter shows their damage", function()
    world()
    local townsman = char("ch300757_00_1", { name = "Claudia", hp = 10, max_hp = 10 })
    local M = load()
    frame()
    fight(function()
        strike()
        hit(townsman, W.goblin, 268, W.goblin.hp - 268)
    end)
    local m = mod("view").summary(M.state.history:get(1), { names = mod("names").new({}), i18n = mod("i18n") })
    eq(#m.allies.rows, 1, "one grey row"); eq(m.allies.rows[1].name, "Claudia", "hers")
    eq(m.allies.rows[1].value, "268", "all she did")
    eq(M.info().errors, 0, "no error caught")
end)

test("a critter is no enemy: a party hit on a 1-HP hostile opens no fight, lists nothing, keeps none going", function()
    world()
    W.chicken = char("ch280000_00_4", { name = "Курица", hostile = true, hp = 1, max_hp = 1 })
    W.hen = char("ch280000_00_5", { name = "Курица", hostile = true, hp = 1, max_hp = 1 })
    W.deer = char("ch221001_00_1", { name = "Doe", hostile = true, hp = 250, max_hp = 250 })
    local M = load()
    frame()
    hit(W.player, W.chicken, 5, 0)          -- Uri's lightning on a chicken
    eq(M.info().fighting, false, "no fight")
    frame(1)
    hit(W.player, W.deer, 100, 150)         -- a deer of 250 HP still is a fight of its own
    eq(M.info().fighting, true, "the deer opens a fight")
    frame(6)
    hit(W.casca, W.hen, 5, 0)               -- 6 s later: Casca's blow on a critter is no party hit
    local actors = mod("game/actors")
    local snap = M.state.fight:snapshot(M.state.t, true)
    eq(snap.enemies[actors.of(W.hen).key], nil, "the hen is not its enemy")
    eq(snap.enemies[actors.of(W.deer).key] ~= nil, true, "the deer is")
    eq(snap.detail.foes[actors.of(W.hen).key], nil, "no enemy card")
    frame(4.5)                              -- 10.5 s after the deer: the idle timeout, the hen kept nothing going
    eq(M.info().fighting, false, "the fight ended")
    eq(M.info().history, 1, "one fight kept")
    local kept = M.state.history:get(1)
    eq(kept.enemies[actors.of(W.chicken).key], nil, "without the chicken")
    eq(kept.enemies[actors.of(W.hen).key], nil, "without the hen")
    local m = mod("journal").enemies(kept, { names = mod("names").new({}), i18n = mod("i18n") }, 1)
    eq(#m.rows, 1, "the journal lists the deer only")
    eq(M.info().errors, 0, "no error caught")
end)

test("the debug log writes every mode resume but only the first hit resume of a fight", function()
    world({ settings = { debug = true } })
    local M = load()
    frame()
    W.mode = 2
    frame()
    strike()
    W.mode = 0
    frame()
    strike()                      -- resumed by a hit on the goblin
    frame()                       -- the mode is still Normal: the grace opens again
    strike()                      -- and again
    frame()
    W.mode = 2
    frame()                       -- resumed by the mode
    W.mode = 0
    frame()
    W.mode = 2
    frame()                       -- and again
    W.mode = 0
    frame()
    strike()                      -- a hit again: not logged twice for this fight
    local log = R.files[LOG_FILE] or ""
    eq(lines_with(log, "fight resumed"), 3, "one hit resume and two mode resumes: " .. log)
    eq(lines_with(log, "by hit"), 1, "one by hit")
    eq(lines_with(log, "by mode"), 2, "two by mode")
    frame()
    frame(3.1)
    eq(M.info().history, 1, "one fight")
    -- the next fight logs its own first hit resume
    W.mode = 2
    frame()
    strike()
    W.mode = 0
    frame()
    strike()
    eq(lines_with(R.files[LOG_FILE], "by hit"), 2, "the next fight's first one")
    eq(M.info().errors, 0, "no error caught")
end)

test("a new world in the end grace ends the fight as the end said, not abandoned", function()
    world()
    local M = load()
    frame()
    W.mode = 2
    frame()
    frame()
    strike()
    W.mode, W.ending = 0, true
    frame()
    W.player = char("ch000000_00", { name = "Guts", chara_id = 2891076981, hp = 2000, max_hp = 2400 })
    frame(1)
    eq(M.info().fighting, false, "the load ends the fight")
    eq(M.state.history:get(1).outcome, "win", "with the outcome of the pending end")
end)

test("the fight line counts the hits that waited for an enemy the party never fought", function()
    world({ settings = { debug = true } })
    W.goblin2 = char("ch220003_00_16", { name = "Goblin", hostile = true, hp = 3000, max_hp = 3700 })
    W.hermit = char("ch300001_00", { name = "Hermit" })
    local M = load()
    frame()
    fight(function()
        strike()
        -- an NPC fights another goblin far away: its numbers do not join this fight
        hit(W.hermit, W.goblin2, 50, W.goblin2.hp - 50)
        hit(W.goblin2, W.hermit, 20, W.hermit.hp - 20)
        hit(W.hermit, W.goblin2, 50, W.goblin2.hp - 50)
    end)
    eq(M.info().history, 1, "one fight")
    local snap = M.state.history:get(1)
    local count = 0
    for _ in pairs(snap.enemies) do count = count + 1 end
    eq(count, 1, "only the goblin the party fought")
    near(party_dealt(snap), 10, 1e-6, "only Casca's blow")
    local log = R.files[LOG_FILE] or ""
    eq(lines_with(log, "enemies=1 killed=0 held=3"), 1, "three hits waited and were not counted: " .. log)
    -- the party touches the other goblin: the ally's blow that waited for it is counted, in front of the party's
    fight(function()
        strike()
        hit(W.hermit, W.goblin2, 50, W.goblin2.hp - 50)
        hit(W.casca, W.goblin2, 10, W.goblin2.hp - 10)
    end)
    snap = M.state.history:get(1)
    near(party_dealt(snap), 70, 1e-6, "Casca's two blows and the hermit's")
    eq(lines_with(R.files[LOG_FILE], "held=0"), 1, "nothing held in that fight")
    eq(M.info().errors, 0, "no error caught")
end)

-- The game's HP bars: the scene, a bar over a head, the boss bar (the HP numbers, the meter's enemy line and the
-- returning enemies use them) -------------------------------------------------------------------------

-- The game calls that read the scene's GUIs and whether one is drawn.
local GUI_READS = { get_CurrentScene = true, ["findComponents(System.Type)"] = true, get_DrawSelf = true }

-- The game's HP bars over heads (game/gauges.lua): the current scene's GUIs are W.guis. The hidden-stats panel looks
-- through the same GUIs for its screens (game/hidden_screens.lua, every 0.5 s while none is drawn, paused or not):
-- the reads made inside HiddenScreens.current are counted apart, in W.hidden_reads.
local function bars_scene()
    W.guis = {}
    R.type("via.gui.GUI")
    R.type("app.ui020601")
    W.scene = R.object("via.Scene", {}, {
        ["findComponents(System.Type)"] = function(_, t)
            if t == nil or t.runtime_type ~= "via.gui.GUI" then return nil end
            local arr = R.object("via.gui.GUI[]")
            arr.items = W.guis
            return arr
        end,
    })
    R.method("via.SceneManager", "get_CurrentScene", function() return W.scene end, STATIC)
    R.native("via.SceneManager", R.object("via.SceneManager"))
    local HS = mod("game/hidden_screens")
    local current = HS.current
    W.hidden_reads = {}
    HS.current = function(...)
        local from = #R.calls
        local hover = current(...)
        for i = from + 1, #R.calls do
            local sig = R.calls[i].sig
            if GUI_READS[sig] then W.hidden_reads[sig] = (W.hidden_reads[sig] or 0) + 1 end
        end
        return hover
    end
end

-- A bar over `c`, drawn and hostile unless o says otherwise (g.drawn, g.hostile change it later), centred at
-- (o.x, o.y) in GUI space (960, 400 by default).
local function gauge(c, o)
    o = o or {}
    local g = { drawn = o.drawn ~= false, hostile = o.hostile ~= false }
    g.panel = R.object("via.gui.Panel", {}, {
        get_GlobalPosition = function() return { x = o.x or 960, y = o.y or 400, z = 0 } end,
    })
    g.comp = R.object("app.ui020601", { CompChara = c, All = g.panel })
    setmetatable(g.comp.fields, { __index = function(_, k) if k == "IsHostile" then return g.hostile end end })
    g.go = R.object("via.GameObject", {}, {
        get_Name = function() return "ui020601" end,
        get_DrawSelf = function() return g.drawn end,
        ["getComponent(System.Type)"] = function() return g.comp end,
    })
    g.gui = R.object("via.gui.GUI", {}, { get_GameObject = function() return g.go end })
    W.guis[#W.guis + 1] = g.gui
    return g
end

-- The boss bar at the top of the screen (ui020501) over `c`: drawn unless o.drawn is false (b.drawn changes it later),
-- its base element s9g_Base under All, 776 × 7, at (564, 106) in GUI space as on a 16:9 display (b.x, b.y move it).
-- As in the game, its Target is c's GameObject (whose getComponent(System.Type) gives c for app.Character) and its
-- TargetHitCtrl c's hit controller (get_CachedCharacter gives c).
local function boss_bar(c, o)
    o = o or {}
    R.type("app.ui020501")
    c.go.methods["getComponent(System.Type)"] = function(_, t)
        if t ~= nil and t.runtime_type == "app.Character" then return c end
        return nil
    end
    local b = { drawn = o.drawn ~= false, x = 564, y = 106 }
    b.base = R.object("via.gui.Scale9Grid", {}, {
        get_Name = function() return "s9g_Base" end,
        get_GlobalPosition = function() return { x = b.x, y = b.y, z = 0 } end,
        get_Size = function() return { w = 776, h = 7 } end,
    })
    b.all = R.object("via.gui.Panel", {}, { get_Child = function() return b.base end })
    b.comp = R.object("app.ui020501", { Target = c.go, TargetHitCtrl = c.hc, All = b.all })
    b.go = R.object("via.GameObject", {}, {
        get_Name = function() return "ui020501" end,
        get_DrawSelf = function() return b.drawn end,
        ["getComponent(System.Type)"] = function() return b.comp end,
    })
    b.gui = R.object("via.gui.GUI", {}, { get_GameObject = function() return b.go end })
    W.guis[#W.guis + 1] = b.gui
    return b
end

-- A returning enemy continues the fight ------------------------------------------------------------------

-- A lesser demon (CharaID 7 unless said, 260 000 HP) at `hp`: each call a new game object, as the game makes it anew.
-- It can burn by Casca's fire (W.burning).
local function demon(hp, chara_id)
    local c = char("ch255000_00", { name = "Lesser demon", chara_id = chara_id or 7, hostile = true, hp = hp or 260000,
        max_hp = 260000 })
    local sc = R.object("app.StatusConditionCtrl", {}, {
        [ACTIVE] = function(_, s) return W.burning[s] ~= nil end,
        [CAUSED] = function(_, s) return W.burning[s] or 0 end,
    })
    c.methods.get_StatusConditionCtrl = function() return sc end
    return c
end

-- One frame at time `t` exactly.
local function frame_at(t)
    W.t = t
    frame(0)
end

-- Fight A: battle music from t = 50, the player takes the demon down to `left` (22 612 unless said), the battle ends
-- at t = 100 as a win, and the fight is finished at 103.1. `blow` replaces the player's blow. Gives the demon.
local function demon_fight(left, blow)
    local d = demon()
    W.mode = 2
    frame_at(50)
    if blow then blow(d) else hit(W.player, d, 237388, left or 22612) end
    W.mode, W.ending = 0, true
    frame_at(100)
    frame_at(103.1)
    W.ending = false
    return d
end

local function count_of(t)
    local n = 0
    for _ in pairs(t) do n = n + 1 end
    return n
end

test("a returning enemy continues the fight: one fight, one enemy, the gap no fighting time", function()
    world({ settings = { debug = true, history_file = true } })
    local M = load()
    local actors = mod("game/actors")
    frame()
    local d1 = demon_fight()
    eq(M.info().history, 1, "fight A is kept")
    local a = M.state.history:get(1)
    near(a.duration, 50, 1e-6, "A: 50 s"); eq(a.outcome, "win", "as a win")
    -- the game makes the demon anew: a new object and key, the same CharaID, the HP it was left with
    local d2 = demon(22612)
    frame_at(115.5)
    hit(W.player, d2, 1000, 21612)
    eq(actors.of(d2).key ~= actors.of(d1).key, true, "a new key")
    eq(M.info().fighting, true, "a fight is open")
    eq(M.info().history, 1, "nothing more is kept")
    eq(M.state.history:get(1), a, "A's entry stays while it goes on")
    local open = M.state.fight:snapshot(M.state.t)
    eq(open.t0, 50, "the open fight is A, going on")
    eq(count_of(open.enemies), 1, "one enemy")
    near(open.enemies[actors.of(d1).key].hp, 21612, 1e-6, "the new object's hit lands on the old enemy")
    near(open.duration, 50, 1e-6, "the 15.5 s gap is no fighting time")
    eq(lines_with(R.files[LOG_FILE], "fight continued after 15.5s by a returning Lesser demon"), 1, "the debug line")
    -- the battle music comes back, Casca kills the demon, the battle ends
    W.mode = 2
    frame_at(116)
    frame_at(120)
    hit(W.casca, d2, 21612, 0)
    W.mode, W.ending = 0, true
    frame_at(125)
    eq(M.info().history, 1, "still one entry in the end grace")
    frame_at(128.1)
    eq(M.info().fighting, false, "it ended")
    eq(M.info().history, 1, "kept once: still one entry")
    local snap = M.state.history:get(1)
    eq(snap ~= a, true, "A's entry is replaced")
    eq(snap.t0, 50, "from A's start"); eq(snap.t1, 125, "to the new end"); eq(snap.outcome, "win", "its own outcome")
    near(snap.duration, 125 - 50 - 15.5, 1e-6, "without the gap"); near(snap.paused, 15.5, 1e-6, "the gap")
    eq(count_of(snap.enemies), 1, "one enemy")
    local e = snap.enemies[actors.of(d1).key]
    eq(e.killed, true, "the kill lands on the one enemy"); eq(e.killer, actors.of(W.casca).key, "Casca's")
    near(e.killed_at, 120 - 50 - 15.5, 1e-6, "killed at, in fighting time")
    near(snap.actors[actors.of(d1).key].taken, 260000, 1e-6, "all its HP, on one row")
    eq(snap.actors[actors.of(d2).key], nil, "no row for the new object")
    near(party_dealt(snap), 260000, 1e-6, "the party's damage, A's and the rest")
    eq(M.state.mode, "summary", "its summary")
    eq(M.state.history_index, 1, "the newest")
    frame()
    local back = json_decode(R.files[HISTORY_FILE])
    eq(#back, 1, "one fight in history.json"); near(back[1].duration, 59.5, 1e-6, "the continued one")
    local log = R.files[LOG_FILE]
    eq(lines_with(log, "fight win"), 2, "A's line and the continued fight's")
    eq(lines_with(log, "fight win 59.5s"), 1, "the continued fight's, with its fighting time")
    eq(M.info().errors, 0, "no error caught")
end)

test("the enemy's own blow first, then the party's: the blow before is the continued fight's too", function()
    world({ settings = { debug = true } })
    local M = load()
    local actors = mod("game/actors")
    frame()
    local d1 = demon_fight()
    local d2 = demon(22612)
    frame_at(115.5)
    hit(d2, W.player, 300, W.player.hp - 300)     -- it opens a fight of its own first
    eq(M.info().fighting, true, "a fight is open")
    eq(M.state.fight:snapshot(M.state.t).t0, 115.5, "a new one so far")
    frame_at(116)
    hit(W.player, d2, 1000, 21612)               -- the party's first blow decides
    local open = M.state.fight:snapshot(M.state.t)
    eq(open.t0, 50, "A goes on")
    near(open.duration, 50 + 0.5, 1e-6, "from the moment the new fight opened")
    eq(count_of(open.enemies), 1, "one enemy")
    near(open.actors[actors.of(W.player).key].taken_from[actors.of(d1).key], 300, 1e-6,
        "the blow before is counted, as the old enemy's")
    near(open.actors[actors.of(d1).key].taken, 237388 + 1000, 1e-6, "and the party's blow")
    eq(lines_with(R.files[LOG_FILE], "fight continued after 15.5s by a returning Lesser demon"), 1, "the debug line")
    frame(10.5)                                   -- no battle music: the idle timeout ends it
    eq(M.info().history, 1, "kept once")
    eq(M.info().errors, 0, "no error caught")
end)

test("no continuation when the hit is late, another kind, another HP, the enemy was killed or the fight dropped",
    function()
    -- `fight_a` makes the fight before (nil: the demon left at 22 612), then `first` lands the new fight's first blows
    -- at 115.5 unless said; the new fight is a fight of its own. `setup` readies the game before the mod loads.
    local function separate(what, first, fight_a, setup)
        world({ settings = { debug = true } })
        if setup then setup() end
        local M = load()
        frame()
        if fight_a then fight_a() else demon_fight() end
        local kept = M.info().history
        local before = M.state.history:get(1)
        first()
        eq(M.info().fighting, true, what .. ": a fight is open")
        eq(M.state.fight:snapshot(M.state.t).t0 > 103.1, true, what .. ": a new one")
        eq(M.info().history, kept, what .. ": nothing kept yet")
        eq(lines_with(R.files[LOG_FILE], "fight continued"), 0, what .. ": no debug line")
        W.mode = 0
        frame()
        frame(10.5)                               -- the music's end grace, or the idle timeout
        eq(M.info().history, kept + 1, what .. ": kept as a fight of its own")
        eq(M.state.history:get(2), before, what .. ": the one before untouched")
        eq(M.info().errors, 0, what .. ": no error caught")
    end
    separate("31 s after", function()
        frame_at(131)
        hit(W.player, demon(22612), 1000, 21612)
    end)
    -- the battle music opens the fight inside the 30 s, the first blow lands after them
    separate("the music at 125, the blow 31 s after", function()
        W.mode = 2
        frame_at(125)
        frame_at(131)
        hit(W.player, demon(22612), 1000, 21612)
    end)
    separate("another CharaID", function()
        frame_at(115.5)
        hit(W.player, demon(22612, 8), 1000, 21612)
    end)
    separate("hp0 30 000", function()
        frame_at(115.5)
        hit(W.player, demon(30000), 1000, 29000)
    end)
    -- it never comes back healed (at most 0.1 % of its max HP above) nor more than 2 % lower
    separate("hp0 300 above", function()
        frame_at(115.5)
        hit(W.player, demon(22612 + 300), 1000, 22612 + 300 - 1000)
    end)
    separate("hp0 5 300 below, past 2 %", function()
        frame_at(115.5)
        hit(W.player, demon(22612 - 5300), 1000, 22612 - 5300 - 1000)
    end)
    separate("a full-HP enemy of the kind", function()
        frame_at(115.5)
        hit(W.player, demon(260000), 1000, 259000)
    end)
    -- killed: its 0 HP is within 260 of the new object's 100
    separate("the old enemy was killed", function()
        frame_at(115.5)
        hit(W.player, demon(100), 50, 50)
    end, function() demon_fight(0) end)
    -- only Casca's burn ticks on the demon in fight A: no hit between them, not kept, nothing to continue
    separate("the old fight was dropped", function()
        frame_at(115.5)
        hit(W.player, demon(22612), 1000, 21612)
    end, function()
        demon_fight(nil, function(d)
            W.burning[FIRE_SPREAD] = W.casca.chara_id
            dot_tick(d, 237388, 22612)
            W.burning = {}
        end)
    end)
    separate("the first blow on another kind", function()
        frame_at(115.5)
        hit(W.player, W.goblin, 10, W.goblin.hp - 10)
        hit(W.player, demon(22612), 1000, 21612)  -- too late: the first blow decided
    end)
    -- a demon the party never hit, that only clawed the player while `bar` was drawn over it (a bar over its head, or
    -- the boss bar; there before the mod's first look at the scene): its HP is known from the bar's numbers, full, and
    -- is no HP a counted hit left; the other demon was killed. An untouched demon of the kind at full HP 12 s after: a
    -- fight of its own. Gives the fight before and the setup.
    local function only_clawed(bar)
        local clawing
        local function setup()
            bars_scene()
            clawing = demon()
            bar(clawing)
        end
        local function fight_a()
            local killed = demon()
            W.mode = 2
            frame_at(50)
            hit(W.player, killed, 260000, 0)
            hit(clawing, W.player, 300, W.player.hp - 300)
            frame_at(51)                          -- the bar's numbers read: 260 000 / 260 000
            eq(DD2DM.state.fight:snapshot(51).enemies[mod("game/actors").of(clawing).key].hp, 260000,
                "the clawing demon's HP from its bar")
            W.mode, W.ending = 0, true
            frame_at(100)
            frame_at(103.1)
            W.ending = false
        end
        return fight_a, setup
    end
    local function fresh_demon()
        frame_at(115)
        hit(W.player, demon(), 1000, 259000)
    end
    local fight_a, setup = only_clawed(gauge)
    separate("an untouched demon, its bar over its head seen", fresh_demon, fight_a, setup)
    fight_a, setup = only_clawed(boss_bar)
    separate("an untouched demon, its boss bar seen", fresh_demon, fight_a, setup)
end)

test("a returning enemy is matched by the HP its hits left, not by the HP its bar showed after them", function()
    -- fight A: the player takes the demon down to 22 612; then, under its bar over its head, it loses HP the hits do
    -- not see and its numbers read 16 000 (6 612 lower, past the 2 %); the fight ends at 103.1. Gives the mod.
    local function fight_a()
        world({ settings = { debug = true } })
        bars_scene()
        local d = demon()
        gauge(d)
        local M = load()
        frame()
        W.mode = 2
        frame_at(50)
        hit(W.player, d, 237388, 22612)
        d.hp = 16000
        frame_at(51)
        eq(M.state.fight:snapshot(51).enemies[mod("game/actors").of(d).key].hp, 16000, "the fight took the bar's HP")
        W.mode, W.ending = 0, true
        frame_at(100)
        frame_at(103.1)
        W.ending = false
        return M
    end
    -- back at the hit's HP: the fight goes on
    local M = fight_a()
    frame_at(115)
    hit(W.player, demon(22612), 1000, 21612)
    eq(M.state.fight:snapshot(M.state.t).t0, 50, "back at 22 612: fight A goes on")
    eq(lines_with(R.files[LOG_FILE], "fight continued"), 1, "its debug line")
    -- back at the bar's HP alone: a fight of its own
    M = fight_a()
    frame_at(115)
    hit(W.player, demon(16000), 1000, 15000)
    eq(M.state.fight:snapshot(M.state.t).t0, 115, "back at 16 000: a new fight")
    eq(lines_with(R.files[LOG_FILE], "fight continued"), 0, "no debug line")
    eq(M.info().errors, 0, "no error caught")
end)

test("the demon's real numbers: left at 22 612, back at 21 504.8 (0.43 % lower), it continues the fight",
    function()
    world({ settings = { debug = true } })
    local M = load()
    local actors = mod("game/actors")
    frame()
    local d1 = demon_fight()
    local d2 = demon(21504.8)
    frame_at(115.5)
    hit(W.player, d2, 21504.8, 0)               -- the party takes what was there and kills it
    eq(M.state.fight:snapshot(M.state.t).t0, 50, "A goes on")
    eq(lines_with(R.files[LOG_FILE], "fight continued after 15.5s by a returning Lesser demon"), 1, "the debug line")
    frame(10.5)
    eq(M.info().history, 1, "one fight")
    local snap = M.state.history:get(1)
    eq(count_of(snap.enemies), 1, "one enemy")
    local e = snap.enemies[actors.of(d1).key]
    eq(e.killed, true, "killed, on the one enemy"); eq(e.killer, actors.of(W.player).key, "by the player")
    near(snap.actors[actors.of(d1).key].taken, 237388 + 21504.8, 1e-6, "what each fight's blows took")
    eq(M.info().errors, 0, "no error caught")
end)

test("at most 30 s: a blow 30 s after the end still continues the fight", function()
    world({ settings = { debug = true } })
    local M = load()
    frame()
    demon_fight()
    W.mode = 2
    frame_at(120)                                 -- the battle music first
    frame_at(130)
    hit(W.player, demon(22612), 1000, 21612)
    eq(M.state.fight:snapshot(M.state.t).t0, 50, "A goes on")
    eq(lines_with(R.files[LOG_FILE], "fight continued after 20.0s by a returning Lesser demon"), 1,
        "the gap ends where the new fight opened")
    near(M.state.fight:snapshot(M.state.t).duration, 50 + 10, 1e-6, "from 120 on it is fighting time")
    eq(M.info().errors, 0, "no error caught")
end)

test("a fight the battle mode never confirmed ends at its last blow: five blows over 4 s last 4 s, not 14", function()
    world({ settings = { debug = true, summary_autohide = 5 } })
    local M = load()
    local actors = mod("game/actors")
    frame()
    -- no battle music: the player's five blows on the goblin from 200 to 204, the last one kills it
    for i = 0, 4 do
        frame_at(200 + i)
        hit(W.player, W.goblin, 500, i < 4 and W.goblin.hp - 500 or 0)
    end
    frame_at(213.9)
    eq(M.info().fighting, true, "9.9 s after the last blow: still open")
    frame_at(214)
    eq(M.info().fighting, false, "10 s after it: the end is decided")
    eq(M.info().history, 1, "and the fight kept")
    local snap = M.state.history:get(1)
    eq(snap.outcome, "end", "an end")
    eq(snap.t0, 200, "from the first blow"); eq(snap.t1, 204, "to the last")
    near(snap.duration, 4, 1e-9, "4 s")
    near(snap.enemies[actors.of(W.goblin).key].killed_at, 4, 1e-9, "the kill at its end")
    eq(lines_with(R.files[LOG_FILE], "fight end 4.0s"), 1, "the debug line with its length")
    -- the summary comes when the end is decided, and its auto-hide counts from then
    eq(M.state.mode, "summary", "the summary")
    eq(M.state.summary_model.time, mod("i18n").time(4), "with the fight's time")
    frame_at(218.9)
    eq(shown(), true, "4.9 s after it came")
    frame_at(219.1)
    eq(shown(), false, "5.1 s after: hidden")
    eq(M.info().errors, 0, "no error caught")
end)

test("a fight the battle mode never confirmed: a later status tick is in its length; the player's fall, a heal not",
    function()
    world()
    local M = load()
    frame()
    frame_at(200)
    hit(W.player, W.goblin, 500, W.goblin.hp - 500)
    frame_at(202)
    hit(W.player, W.goblin, 500, W.goblin.hp - 500)  -- the party's last blow
    W.burning[FIRE_SPREAD] = W.casca.chara_id
    frame_at(205)
    dot_tick(W.goblin, 30, W.goblin.hp - 30)          -- Casca's fire burns on
    W.burning = {}
    frame_at(207)
    use_item(38, W.player, 100, W.player.hp + 100)    -- the player drinks a potion
    frame_at(209)
    own_tick(W.player, 5)                             -- and drops off a ledge
    frame_at(211.9)
    eq(M.info().fighting, true, "the end is still decided 10 s after the party's last blow...")
    frame_at(212)
    eq(M.info().fighting, false, "...not after the burn tick")
    local snap = M.state.history:get(1)
    eq(snap.t1, 205, "it ends at the burn tick")
    near(snap.duration, 5, 1e-9, "5 s")
    local guts = snap.actors[mod("game/actors").of(W.player).key]
    near(guts.heal_received, 100, 1e-6, "the potion is counted")
    near(guts.taken_from["self:self"], 5, 1e-6, "and the fall")
    eq(M.info().errors, 0, "no error caught")
end)

test("a fight the battle mode confirmed ends at its mode 0, whatever the fight counts in the end grace", function()
    world()
    local M = load()
    frame()
    W.mode = 2
    frame_at(300)
    strike()                                          -- Casca's blow on the goblin
    W.mode = 0
    frame_at(305)                                     -- the battle ends: the grace opens
    W.burning[FIRE_SPREAD] = W.casca.chara_id
    frame_at(306)
    dot_tick(W.goblin, 30, W.goblin.hp - 30)          -- her fire burns on in the grace
    W.burning = {}
    frame_at(308.1)
    eq(M.info().fighting, false, "it ended")
    local snap = M.state.history:get(1)
    near(party_dealt(snap), 40, 1e-6, "the burn tick is counted")
    eq(snap.t1, 305, "at its mode 0, not at the burn tick")
    near(snap.duration, 5, 1e-9, "5 s")
    eq(M.info().errors, 0, "no error caught")
end)

test("a fight the battle mode never confirmed: a returning enemy has 30 s from when its end was decided", function()
    -- fight A with no battle music: the player's blows on the demon at 50 and 54, the end decided at 64. Gives the
    -- mod and the demon.
    local function fight_a()
        world({ settings = { debug = true } })
        local M = load()
        frame()
        local d = demon()
        frame_at(50)
        hit(W.player, d, 200000, 60000)
        frame_at(54)
        hit(W.player, d, 37388, 22612)
        frame_at(63.9)
        eq(M.info().fighting, true, "A still open")
        frame_at(64)
        eq(M.info().fighting, false, "A ended")
        local a = M.state.history:get(1)
        eq(a.t1, 54, "at its last blow"); near(a.duration, 4, 1e-9, "4 s")
        return M
    end
    -- back 30 s after the end was decided (40 s after its last blow): A goes on
    local M = fight_a()
    local d2 = demon(22612)
    frame_at(94)
    hit(W.player, d2, 1000, 21612)
    local open = M.state.fight:snapshot(M.state.t)
    eq(open.t0, 50, "A goes on")
    near(open.duration, 4, 1e-6, "the 40 s from its last blow to the new fight are no fighting time")
    eq(lines_with(R.files[LOG_FILE], "fight continued after 40.0s by a returning Lesser demon"), 1, "the debug line")
    frame_at(96)
    hit(W.player, d2, 1000, 20612)
    frame_at(106)
    eq(M.info().fighting, false, "it ended again")
    eq(M.info().history, 1, "kept once")
    local snap = M.state.history:get(1)
    eq(snap.t1, 96, "at its last blow")
    near(snap.duration, 4 + 2, 1e-6, "4 s, then 2"); near(snap.paused, 40, 1e-6, "the gap")
    -- back 30.1 s after it: a fight of its own
    M = fight_a()
    frame_at(94.1)
    hit(W.player, demon(22612), 1000, 21612)
    eq(M.state.fight:snapshot(M.state.t).t0, 94.1, "a new fight")
    eq(lines_with(R.files[LOG_FILE], "fight continued"), 0, "no debug line")
    eq(M.info().errors, 0, "no error caught")
end)

test("two kept fights in a row: only the newest can be continued", function()
    world({ settings = { debug = true } })
    local M = load()
    frame()
    local d = demon_fight()
    -- B: the goblin, kept at 111.1
    W.mode = 2
    frame_at(105)
    strike()
    W.mode = 0
    frame_at(108)
    frame_at(111.1)
    eq(M.info().history, 2, "A and B kept")
    local b = M.state.history:get(1)
    frame_at(115.5)
    hit(W.player, demon(22612), 1000, 21612)      -- A's demon, back: A is not the newest
    eq(M.state.fight:snapshot(M.state.t).t0, 115.5, "a fight of its own")
    eq(lines_with(R.files[LOG_FILE], "fight continued"), 0, "no debug line")
    frame(10.5)
    eq(M.info().history, 3, "kept as a third fight")
    eq(M.state.history:get(2), b, "B untouched")
    eq(d ~= nil, true, "A's demon was left alive")

    -- the newest fight is the demon's: it is continued, and once it ends it can be continued again
    world({ settings = { debug = true } })
    M = load()
    frame()
    W.mode = 2
    frame_at(20)
    strike()
    W.mode = 0
    frame_at(25)
    frame_at(28.1)
    demon_fight()
    frame_at(115.5)
    hit(W.player, demon(22612), 1000, 21612)
    frame(10.5)
    eq(M.info().history, 2, "the goblin's fight and the demon's")
    eq(M.state.history:get(1).t1, 115.5, "it ended at its last blow, 115.5; the idle timeout decided that at 126")
    frame_at(130)
    hit(W.player, demon(21612), 1000, 20612)      -- back again, 4 s after the continued fight's end was decided
    eq(M.state.fight:snapshot(M.state.t).t0, 50, "the demon's fight goes on again")
    frame(10.5)
    eq(M.info().history, 2, "still two")
    near(M.state.history:get(1).paused, 15.5 + 14.5, 1e-6, "both gaps, each from the end to the next start")
    eq(lines_with(R.files[LOG_FILE], "fight continued"), 2, "two debug lines")
    eq(M.info().errors, 0, "no error caught")
end)

test("a continued fight that ends again is kept once, in place of the old entry; the journal shows it newest",
    function()
    world({ settings = { history_file = true } })
    local M = load()
    local i18n = mod("i18n")
    frame()
    W.mode = 2
    frame_at(20)
    strike()
    W.mode = 0
    frame_at(25)
    frame_at(28.1)
    local goblin = M.state.history:get(1)
    demon_fight()
    eq(M.info().history, 2, "the goblin's fight and A")
    press(F7)
    local J = M.state.journal
    eq(J.index, 1, "the journal on A")
    frame_at(115.5)
    hit(W.player, demon(22612), 1000, 21612)
    W.mode = 2
    frame_at(116)
    W.mode = 0
    frame_at(120)
    frame_at(123.1)
    eq(M.info().fighting, false, "it ended")
    eq(M.info().history, 2, "kept once: still two fights")
    eq(M.state.history:get(2), goblin, "the goblin's fight still second")
    eq(J.index, 1, "the journal on the newest")
    eq(J.model.header.fight, i18n.t("jfight_of", 1, 2), "of two")
    eq(J.model.header.time, i18n.time(120 - 50 - 15.5), "with the continued fight's time")
    frame()
    local back = json_decode(R.files[HISTORY_FILE])
    eq(#back, 2, "two fights in history.json")
    near(back[1].duration, 54.5, 1e-6, "the newest is the continued fight")
    eq(back[1].t0, 50, "from A's start")
    eq(M.info().errors, 0, "no error caught")
end)

test("debug log: one line per fight and per caught error, only when on, at most 5 MB", function()
    world()
    load()
    frame()
    fight(strike)
    eq(R.files[LOG_FILE], nil, "debug off: no file")

    world({ settings = { debug = true } })
    local M = load()
    frame()
    W.mode = 2
    frame()
    local begin_window = imgui.begin_window
    imgui.begin_window = function() error("boom") end
    frame()
    local log = R.files[LOG_FILE] or ""
    eq(lines_with(log, "error overlay"), 1, "the drawing error is logged")
    eq(lines_with(log, "boom"), 1, "with its message")
    for _ = 1, 50 do frame() end
    imgui.begin_window = begin_window
    eq(lines_with(R.files[LOG_FILE], "boom"), 10, "an error of every frame: its first 10 only")
    eq(M.info().errors, 51, "but all counted")
    eq(ui.balanced(), true, "imgui stacks balanced")

    -- the cap: one more line fits, then a last line says the log is full (drawn by imgui: no line about who draws)
    world({ settings = { debug = true, renderer = "imgui" } })
    M = load()
    M.state.log_bytes = LOG_MAX - 200
    frame()
    fight(strike)
    fight(strike)
    fight(strike)
    log = R.files[LOG_FILE] or ""
    eq(lines_with(log, "fight end"), 1, "one fight line fits")
    eq(lines_with(log, "5 MB"), 1, "then the log says it is full")
    eq(M.state.log_bytes <= LOG_MAX, true, "never past 5 MB")

    -- each game session starts the log afresh, then appends; a reload is the same session
    world({ settings = { debug = true } })
    R.files[LOG_FILE] = "an earlier session, with room left\n"
    load()
    frame()
    fight(strike)
    log = R.files[LOG_FILE]
    eq(log:find("an earlier session", 1, true), nil, "the earlier session's log is gone")
    eq(lines_with(log, "fight end"), 1, "the first fight of the session")
    fight(strike)
    eq(lines_with(R.files[LOG_FILE], "fight end"), 2, "the next one is appended")
    load()
    frame()
    fight(strike)
    eq(lines_with(R.files[LOG_FILE], "fight end"), 3, "a reload appends too")
end)

test("a draw call the overlay finds missing is named in info() and once in the debug log", function()
    world({ settings = { debug = true } })
    local M = load()
    frame()
    W.mode = 2
    frame()
    eq(#M.info().draw_missing, 0, "nothing missing")
    eq(lines_with(R.files[LOG_FILE], "draw call missing"), 0, "nothing logged")

    -- a REFramework without the gradient: the bands fade in steps, and the mod says so
    local multi = ui.draw_list.add_rect_filled_multi_color
    ui.draw_list.add_rect_filled_multi_color = nil
    frame()
    for _ = 1, 5 do frame() end
    ui.draw_list.add_rect_filled_multi_color = multi
    eq(table.concat(M.info().draw_missing, ","), "add_rect_filled_multi_color", "named in info()")
    eq(lines_with(R.files[LOG_FILE], "draw call missing: add_rect_filled_multi_color"), 1, "one debug line, not one a frame")
    eq(M.info().errors, 0, "no error: the overlay draws without it")

    -- without the debug log nothing is written, info() still tells
    world()
    M = load()
    frame()
    W.mode = 2
    ui.draw_list.add_rect_filled_multi_color = nil
    frame()
    ui.draw_list.add_rect_filled_multi_color = multi
    eq(table.concat(M.info().draw_missing, ","), "add_rect_filled_multi_color", "info() with debug off")
    eq(R.files[LOG_FILE], nil, "no debug.log")
end)

test("errors caught before Debug is switched on use up none of its lines in debug.log", function()
    world()
    local M = load()
    frame()
    W.mode = 2
    frame()
    -- a REFramework without the gradient, and hits that raise, both with Debug off
    local multi = ui.draw_list.add_rect_filled_multi_color
    ui.draw_list.add_rect_filled_multi_color = nil
    frame()
    ui.draw_list.add_rect_filled_multi_color = multi
    mod("fight").add_hit = function() error("the game changed") end
    for _ = 1, 25 do strike() end
    local caught, last = M.info().errors, M.info().last_error
    eq(caught, 25, "every one counted")
    eq(last:find("the game changed", 1, true) ~= nil, true, "the last one named: " .. last)
    eq(R.files[LOG_FILE], nil, "Debug off: no debug.log")
    -- Debug on: what goes on failing is told as if it were the first time, the counts of info() go on
    local ref_log = #R.logs
    window_set("debug", true)
    eq(M.info().errors, caught, "info() counts on, not afresh")
    eq(M.info().last_error, last, "and keeps the last one")
    eq(lines_with(R.files[LOG_FILE], "draw call missing: add_rect_filled_multi_color"), 1, "the missing draw call")
    for _ = 1, 25 do
        strike()
        frame()
    end
    eq(lines_with(R.files[LOG_FILE], "the game changed"), 10, "the first 10 errors since Debug came on, no more")
    eq(M.info().errors, caught + 25, "all counted")
    eq(lines_with(R.files[LOG_FILE], "draw call missing"), 1, "the draw call told once")
    -- off and on again: afresh once more; off, nothing
    window_set("debug", false)
    local log = R.files[LOG_FILE]
    for _ = 1, 25 do strike() end
    eq(R.files[LOG_FILE], log, "off: nothing written")
    window_set("debug", true)
    strike()
    eq(lines_with(R.files[LOG_FILE], "the game changed"), 11, "on again: told again")
    eq(#R.logs, ref_log + 2, "REFramework's log: the first error of each time Debug came on, no draw call")
end)

test("the first error of each place is in REFramework's log, also with Debug off", function()
    world()
    local M = load()
    frame()
    W.mode = 2
    frame()
    eq(logged("error "), 0, "no error, nothing said")
    mod("fight").add_hit = function() error("the game changed") end
    strike()
    eq(logged("[DD2DamageMeter] error hits sink.hit: "), 1, "the first one, with its place")
    eq(logged("the game changed"), 1, "and its message")
    for _ = 1, 25 do strike() end
    eq(M.info().errors, 26, "the later ones are caught")
    eq(logged("the game changed"), 1, "and not said")
    local begin_window = imgui.begin_window
    imgui.begin_window = function() error("boom") end
    for _ = 1, 5 do frame() end
    imgui.begin_window = begin_window
    eq(logged("[DD2DamageMeter] error overlay: "), 1, "another place: its first one")
    eq(logged("error "), 2, "nothing else")
    eq(R.files[LOG_FILE], nil, "Debug off: no debug.log")
end)

test("without REFramework's log an error is caught as ever", function()
    world({ settings = { debug = true } })
    log = nil
    local M = load()
    frame()
    W.mode = 2
    frame()
    mod("fight").add_hit = function() error("the game changed") end
    strike()
    eq(M.info().errors, 1, "caught")
    eq(lines_with(R.files[LOG_FILE], "the game changed"), 1, "in debug.log")
    local ok, err = pcall(DD2DM_HOOKS.on_error, "another place", "boom", 1)
    eq(ok, true, "telling it raises nothing: " .. tostring(err))
    eq(lines_with(R.files[LOG_FILE], "error another place: boom"), 1, "and it is in debug.log")
end)

-- history.json ---------------------------------------------------------------------------------------

-- A fight as the file holds it once decoded; i = 1 is the newest.
local function saved_fight(i)
    return { v = 2, t0 = 1000 - i, t1 = 1001 - i, outcome = "end", duration = i, actors = {}, enemies = {}, types = {} }
end

local function saved_fights(n)
    local list = {}
    for i = 1, n do list[i] = saved_fight(i) end
    return list
end

-- What the mod does to history.json from now on: seen.reads (json.load_file calls), seen.opens (the modes of io.open
-- calls that write it), seen.peeks (the modes of those that read its bytes), seen.copies (the modes of io.open calls on
-- history.unreadable.json); seen.fail makes opening history.json fail, seen.broken makes reading it raise,
-- seen.copy_fail makes opening the copy fail. seen.refused[mode] = "raises" or "nil": opening history.json for reading,
-- or the copy, in that mode raises or gives nil (a sandbox that refuses the mode); seen.bad_read = "raises" or "nil":
-- history.json opens for reading, but its read raises or gives nil.
local function watch_history_file()
    local seen = { reads = 0, opens = {}, peeks = {}, copies = {}, refused = {} }
    local load_file, open = json.load_file, io.open
    json.load_file = function(path, ...)
        if path == HISTORY_FILE then
            seen.reads = seen.reads + 1
            if seen.broken then error("not json") end
        end
        return load_file(path, ...)
    end
    local function refusal(mode)
        local how = seen.refused[mode]
        if how == "raises" then error("mode " .. mode .. " refused") end
        return how == "nil"
    end
    io.open = function(path, mode, ...)
        if path == HISTORY_FILE then
            local writes = (mode or "r"):find("[wa]") ~= nil
            local list = writes and seen.opens or seen.peeks
            list[#list + 1] = mode or "r"
            if seen.fail then return nil end
            if not writes then
                if refusal(mode or "r") then return nil end
                if seen.bad_read then
                    local f = open(path, mode, ...)
                    if f == nil then return nil end
                    return {
                        read = function()
                            if seen.bad_read == "raises" then error("read failed") end
                            return nil, "read failed", 5
                        end,
                        close = function() return f:close() end,
                    }
                end
            end
        elseif path == UNREADABLE_FILE then
            seen.copies[#seen.copies + 1] = mode or "r"
            if seen.copy_fail or refusal(mode or "r") then return nil end
        end
        return open(path, mode, ...)
    end
    return seen
end

-- history.json as one file on the disk: its bytes for io.open, and what REFramework's reader gives back for them (nil
-- for text that is not JSON).
local function history_on_disk(text)
    R.files[HISTORY_FILE] = text
    local ok, decoded = pcall(json_decode, text)
    R.json_files[HISTORY_FILE] = ok and decoded or nil
end

test("history_file off: nothing read or written", function()
    world()
    R.json_files[HISTORY_FILE] = saved_fights(3)
    R.files[HISTORY_FILE] = "an earlier session's file"
    local seen = watch_history_file()
    local M = load()
    eq(M.info().history, 0, "nothing loaded")
    frame()
    fight(strike)
    fight(strike)
    eq(M.info().history, 2, "the two fights of this session only")
    ui.drawing_ui = true
    frame()
    draw_ui()
    frame()
    eq(seen.reads, 0, "never read")
    eq(#seen.opens, 0, "never opened")
    eq(#seen.peeks, 0, "nor its bytes read")
    eq(R.files[HISTORY_FILE], "an earlier session's file", "the file is left alone")
    window_set("history_file", false)
    eq(#seen.opens, 0, "and switching it off writes nothing")
    eq(M.info().errors, 0, "no error caught")
end)

test("a kept fight writes history.json", function()
    world({ settings = { history_file = true } })
    local seen = watch_history_file()
    local M = load()
    frame()
    fight()
    eq(M.info().history, 0, "a fight with no blow is dropped")
    eq(R.files[HISTORY_FILE], nil, "and writes nothing")
    fight(strike)
    local text = R.files[HISTORY_FILE]
    eq(text:sub(1, 2), "[{", "an array of fights")
    eq(text:find('"v":2', 1, true) ~= nil, true, "with the version")
    local actors = mod("game/actors")
    local goblin, casca = actors.of(W.goblin).key, actors.of(W.casca).key
    local back = json_decode(text)
    eq(#back, 1, "one fight")
    near(back[1].actors[casca].dealt, 10, 1e-6, "Casca's damage")
    near(back[1].detail.foes[goblin].by[casca].dealt, 10, 1e-6, "the detail is there")
    eq(#seen.opens, 1, "one write")
    eq(seen.opens[1], "w", "that replaces the file")

    fight(strike)
    back = json_decode(R.files[HISTORY_FILE])
    eq(#back, 2, "the whole history")
    eq(back[1].t0 > back[2].t0, true, "newest first")
    eq(#seen.opens, 2, "one write per kept fight")
    eq(M.info().errors, 0, "no error caught")
end)

test("history loads at start, newest first, the last hundred", function()
    world({ settings = { history_file = true } })
    R.json_files[HISTORY_FILE] = saved_fights(110)
    local seen = watch_history_file()
    local M = load()
    eq(M.info().history, 100, "100 of the 110")
    eq(M.state.history:get(1).duration, 1, "the newest first")
    eq(M.state.history:get(100).duration, 100, "down to the 100th")
    eq(seen.reads, 1, "read once")
    eq(#seen.opens, 0, "loading writes nothing")
    load()
    eq(seen.reads, 1, "a reload of the script is the same Lua state: not read again")
    eq(M.info().history, 100, "and the history stays")

    frame()
    fight(strike)
    local back = json_decode(R.files[HISTORY_FILE])
    eq(#back, 100, "the loaded fights are written back with the new one, the oldest gone")
    eq(back[2].duration, 1, "the loaded newest follows the new fight")
    eq(back[100].duration, 99, "(the 100th is the 99th of the file)")
    eq(M.state.session:total().session.fights, 1, "the session has the new one alone")
    eq(M.info().errors, 0, "no error caught")
end)

test("the fights of the file are made into text at the load, not in the frame of the first kept fight", function()
    world({ settings = { history_file = true } })
    local walked = 0
    local old = setmetatable(saved_fight(1), { __pairs = function(t)
        walked = walked + 1
        return next, t, nil
    end })
    R.json_files[HISTORY_FILE] = { old }
    local M = load()
    eq(M.info().history, 1, "loaded")
    eq(walked, 1, "written out once, at the load")
    frame()
    fight(strike)
    eq(walked, 1, "and not again when the next fight is kept")
    eq(#json_decode(R.files[HISTORY_FILE]), 2, "yet it is in the file")
end)

-- (A file with no usable fight at all, a cut one or one of another format, is kept aside: the tests after this one.)
test("a history.json with broken entries loads its valid fights", function()
    world({ settings = { history_file = true } })
    history_on_disk(mod("history_file").encode({ saved_fight(2), "junk", saved_fight(1) }))
    local M = load()
    eq(M.info().history, 2, "the valid fights of a half-broken file")
    eq(M.state.history:get(1).duration, 2, "in their order")
    eq(R.files[UNREADABLE_FILE], nil, "no copy: it is a history")
end)

-- The history.json an earlier game session wrote with 3 fights.
local function earlier_history_text()
    world({ settings = { history_file = true } })
    load()
    frame()
    for _ = 1, 3 do fight(strike) end
    return R.files[HISTORY_FILE]
end

test("a history.json cut off in the middle is kept as history.unreadable.json", function()
    -- the game stopped while a write was half done: the first half, then zeros the disk had not written yet
    local whole = earlier_history_text()
    local cut = whole:sub(1, #whole // 2) .. string.rep("\0", 16)

    world({ settings = { history_file = true, debug = true } })
    history_on_disk(cut)
    eq(R.json_files[HISTORY_FILE], nil, "(the reader gives nothing back for it)")
    local seen = watch_history_file()
    local M = load()
    eq(R.files[UNREADABLE_FILE], cut, "its bytes kept as they were")
    eq(table.concat(seen.peeks, ","), "rb", "read as bytes")
    eq(table.concat(seen.copies, ","), "wb", "and written as bytes")
    eq(#seen.opens, 0, "history.json not written at the load")
    eq(M.info().history, 0, "no fight loaded")
    eq(lines_with(R.files[LOG_FILE], "history.json could not be read"), 1, "one debug line")
    eq(logged("[DD2DamageMeter] history.json could not be read"), 1, "and one line in REFramework's log")
    frame()
    fight(strike)
    eq(#json_decode(R.files[HISTORY_FILE]), 1, "the next kept fight writes a new history.json")
    eq(R.files[UNREADABLE_FILE], cut, "the copy stays as it was")
    fight(strike)
    eq(#json_decode(R.files[HISTORY_FILE]), 2, "and the history goes on from there")
    eq(table.concat(seen.copies, ","), "wb", "copied once")
    eq(lines_with(R.files[LOG_FILE], "history.json could not be read"), 1, "said once")
    eq(M.info().errors, 0, "no error caught")

    -- a reader that raises on it: the same; without Debug only REFramework's log says it
    world({ settings = { history_file = true } })
    history_on_disk(cut)
    seen = watch_history_file()
    seen.broken = true
    M = load()
    eq(seen.reads, 1, "a reader that raises was tried")
    eq(M.info().history, 0, "no fight loaded")
    eq(R.files[UNREADABLE_FILE], cut, "a reader that raises: kept too")
    eq(R.files[LOG_FILE], nil, "Debug off: no debug.log")
    eq(logged("history.json could not be read"), 1, "REFramework's log says it")
    frame()
    fight(strike)
    eq(#json_decode(R.files[HISTORY_FILE]), 1, "a new history.json")
    eq(M.info().errors, 0, "no error caught")

    -- switched on in the middle of a game session: kept before the write of the switch
    world()
    history_on_disk(cut)
    M = load()
    frame()
    fight(strike)
    eq(R.files[UNREADABLE_FILE], nil, "off: not read, not kept")
    ui.drawing_ui = true
    frame()
    window_set("history_file", true)
    eq(R.files[UNREADABLE_FILE], cut, "switched on: kept before the write")
    eq(#json_decode(R.files[HISTORY_FILE]), 1, "and history.json holds this session's fight")
    eq(M.info().errors, 0, "no error caught")
end)

test("a missing or an empty history.json is not copied", function()
    for _, case in ipairs({ { what = "missing" }, { what = "empty", text = "" } }) do
        local what = case.what
        world({ settings = { history_file = true, debug = true } })
        if case.text then history_on_disk(case.text) end
        local M = load()
        eq(R.files[UNREADABLE_FILE], nil, what .. ": no copy")
        eq(lines_with(R.files[LOG_FILE], "history.json"), 0, what .. ": no debug line")
        eq(logged("history.json"), 0, what .. ": nothing in REFramework's log")
        frame()
        fight(strike)
        eq(#json_decode(R.files[HISTORY_FILE]), 1, what .. ": the next kept fight writes history.json")
        eq(R.files[UNREADABLE_FILE], nil, what .. ": still no copy")
        eq(M.info().errors, 0, what .. ": no error caught")
    end
end)

test("a readable history.json loads and is not copied", function()
    local cases = {
        { what = "as the mod wrote it", text = earlier_history_text(), loaded = 3 },
        { what = "an empty history", text = "[]", loaded = 0 },
        { what = "fights not all usable", text = '[{"v":2,"duration":1,"actors":{},"enemies":{}},"junk"]', loaded = 1 },
    }
    for _, case in ipairs(cases) do
        local what = case.what
        world({ settings = { history_file = true, debug = true } })
        history_on_disk(case.text)
        local seen = watch_history_file()
        local M = load()
        eq(M.info().history, case.loaded, what .. ": its fights loaded")
        eq(R.files[UNREADABLE_FILE], nil, what .. ": no copy")
        eq(#seen.peeks, 0, what .. ": its bytes not even read")
        eq(lines_with(R.files[LOG_FILE], "history.json"), 0, what .. ": no debug line")
        eq(logged("history.json"), 0, what .. ": nothing in REFramework's log")
        frame()
        fight(strike)
        eq(#json_decode(R.files[HISTORY_FILE]), case.loaded + 1, what .. ": written back with the new fight")
        eq(M.info().errors, 0, what .. ": no error caught")
    end
end)

test("a history.json of another format is kept as history.unreadable.json", function()
    local others = {
        { what = "a newer version's fights", text = '[{"v":3,"duration":1,"actors":{},"enemies":{}}]' },
        { what = "an array without a fight", text = '["x",1,{"v":1}]' },
        { what = "fights without a duration", text = '[{"v":2,"actors":{},"enemies":{}}]' },
        { what = "one fight not in an array", text = '{"v":2,"duration":1,"actors":{},"enemies":{}}' },
        { what = "an object", text = '{"fights":[]}' },
        { what = "a string", text = '"history"' },
        { what = "a number", text = "42" },
        { what = "true", text = "true" },
        { what = "null", text = "null" },
    }
    for _, case in ipairs(others) do
        local what = case.what
        world({ settings = { history_file = true, debug = true } })
        history_on_disk(case.text)
        R.files[UNREADABLE_FILE] = "an older copy"
        local M = load()
        eq(M.info().history, 0, what .. ": nothing loaded")
        eq(R.files[UNREADABLE_FILE], case.text, what .. ": kept, in place of the older copy")
        eq(lines_with(R.files[LOG_FILE], "history.json could not be read"), 1, what .. ": said in debug.log")
        eq(logged("history.json could not be read"), 1, what .. ": and in REFramework's log")
        frame()
        fight(strike)
        eq(#json_decode(R.files[HISTORY_FILE]), 1, what .. ": the next kept fight writes a new history.json")
        eq(M.info().errors, 0, what .. ": no error caught")
    end
end)

test("binary modes refused: the unreadable history.json is copied in the text modes", function()
    local cut = '[{"v":2,"t0":1,"dur'
    local cases = {
        { what = "rb raises", refused = { rb = "raises" }, peeks = "rb,r", copies = "wb" },
        { what = "rb gives nil", refused = { rb = "nil" }, peeks = "rb,r", copies = "wb" },
        { what = "wb raises", refused = { wb = "raises" }, peeks = "rb", copies = "wb,w" },
        { what = "wb gives nil", refused = { wb = "nil" }, peeks = "rb", copies = "wb,w" },
        { what = "both raise", refused = { rb = "raises", wb = "raises" }, peeks = "rb,r", copies = "wb,w" },
    }
    for _, case in ipairs(cases) do
        local what = case.what
        world({ settings = { history_file = true, debug = true } })
        history_on_disk(cut)
        local seen = watch_history_file()
        seen.refused = case.refused
        local M = load()
        eq(table.concat(seen.peeks, ","), case.peeks, what .. ": read in these modes")
        eq(table.concat(seen.copies, ","), case.copies, what .. ": copied in these modes")
        eq(R.files[UNREADABLE_FILE], cut, what .. ": the copy made")
        eq(lines_with(R.files[LOG_FILE], "kept as history.unreadable.json"), 1, what .. ": said so")
        frame()
        fight(strike)
        eq(#json_decode(R.files[HISTORY_FILE]), 1, what .. ": the next kept fight writes a new history.json")
        eq(M.info().errors, 0, what .. ": no error caught")
    end

    -- a missing file that "rb" does not open is tried once more in "r", and is still none
    world({ settings = { history_file = true, debug = true } })
    local seen = watch_history_file()
    local M = load()
    eq(table.concat(seen.peeks, ","), "rb,r", "missing: both modes tried")
    eq(#seen.copies, 0, "missing: no copy")
    eq(lines_with(R.files[LOG_FILE], "history.json"), 0, "missing: nothing said")
    frame()
    fight(strike)
    eq(#json_decode(R.files[HISTORY_FILE]), 1, "missing: the next kept fight writes history.json")
    eq(M.info().errors, 0, "missing: no error caught")
end)

test("an unreadable history.json that cannot be copied is not written over in this game session", function()
    local cut = '[{"v":2,"t0":1,"dur'
    world({ settings = { history_file = true, debug = true } })
    history_on_disk(cut)
    local seen = watch_history_file()
    seen.copy_fail = true
    local M = load()
    eq(table.concat(seen.copies, ","), "wb,w", "the copy was tried in the binary mode, then in the text mode")
    eq(R.files[UNREADABLE_FILE], nil, "and could not be made")
    eq(lines_with(R.files[LOG_FILE], "history.json could not be read nor copied"), 1, "one debug line")
    eq(logged("[DD2DamageMeter] history.json could not be read nor copied"), 1, "and one in REFramework's log")
    eq(lines_with(R.files[LOG_FILE], "move or delete history.json to start a new one"), 1,
        "the debug line tells what to do")
    eq(logged("move or delete history.json to start a new one"), 1, "and so does REFramework's log")
    frame()
    fight(strike)
    fight(strike)
    eq(M.info().history, 2, "the fights are kept in the game session")
    eq(#seen.opens, 0, "history.json is not written")
    eq(R.files[HISTORY_FILE], cut, "it stays as it was")
    ui.drawing_ui = true
    frame()
    window_set("history_file", false)
    window_set("history_file", true)
    eq(#seen.opens, 0, "nor when the setting is switched off and on")
    ui.drawing_ui = false
    load()
    frame()
    fight(strike)
    eq(#seen.opens, 0, "nor after a reload of the script (the same game session)")
    eq(R.files[HISTORY_FILE], cut, "still as it was")
    eq(table.concat(seen.copies, ","), "wb,w", "the copy not tried again")
    eq(lines_with(R.files[LOG_FILE], "could not be read"), 1, "said once")
    eq(M.info().errors, 0, "no error caught")

    -- the copy refused in both modes by a sandbox that raises: the same
    world({ settings = { history_file = true } })
    history_on_disk(cut)
    seen = watch_history_file()
    seen.refused = { wb = "raises", w = "raises" }
    M = load()
    frame()
    fight(strike)
    eq(table.concat(seen.copies, ","), "wb,w", "both modes refused: both tried")
    eq(R.files[HISTORY_FILE], cut, "both modes refused: history.json stays as it was")
    eq(logged("history.json could not be read nor copied"), 1, "both modes refused: REFramework's log says it")
    eq(M.info().errors, 0, "both modes refused: no error caught")

    -- history.json opens but its bytes cannot be read: there is a file and nothing to copy from, so the same
    for _, bad in ipairs({ "raises", "nil" }) do
        world({ settings = { history_file = true } })
        history_on_disk(cut)
        seen = watch_history_file()
        seen.bad_read = bad
        M = load()
        frame()
        fight(strike)
        eq(#seen.copies, 0, "its read " .. bad .. ": no copy tried")
        eq(#seen.opens, 0, "its read " .. bad .. ": history.json not written")
        eq(R.files[HISTORY_FILE], cut, "its read " .. bad .. ": it stays as it was")
        eq(logged("history.json could not be read nor copied"), 1, "its read " .. bad .. ": REFramework's log says it")
        eq(M.info().errors, 0, "its read " .. bad .. ": no error caught")
    end

    -- a copy that opens but whose bytes cannot be written (a full disk), at its write or at its close: the same
    for _, broken in ipairs({ "write", "close" }) do
        world({ settings = { history_file = true } })
        history_on_disk(cut)
        local open = io.open
        io.open = function(path, mode)
            local f = open(path, mode)
            if path ~= UNREADABLE_FILE or f == nil then return f end
            return {
                write = function(self, ...)
                    if broken == "write" then return nil, "No space left on device", 28 end
                    f:write(...)
                    return self
                end,
                close = function()
                    if broken == "close" then return nil, "No space left on device", 28 end
                    return f:close()
                end,
            }
        end
        M = load()
        frame()
        fight(strike)
        eq(R.files[HISTORY_FILE], cut, broken .. " fails: history.json stays as it was")
        eq(logged("history.json could not be read nor copied"), 1, broken .. " fails: REFramework's log says it")
        eq(M.info().errors, 0, broken .. " fails: no error caught")
    end

    -- the next game session that can copy it does, and starts a new history.json
    world({ settings = { history_file = true } })
    history_on_disk(cut)
    M = load()
    frame()
    fight(strike)
    eq(R.files[UNREADABLE_FILE], cut, "the next game session keeps it")
    eq(#json_decode(R.files[HISTORY_FILE]), 1, "and writes a new history.json")
end)

test("switching history_file on writes at once", function()
    world()
    local seen = watch_history_file()
    local M = load()
    frame()
    fight(strike)
    eq(R.files[HISTORY_FILE], nil, "off: nothing written")
    ui.drawing_ui = true
    frame()
    window_set("history_file", true)
    eq(#seen.opens, 1, "written within the frame of the click")
    eq(seen.opens[1], "w", "as a whole")
    local back = json_decode(R.files[HISTORY_FILE])
    eq(#back, 1, "the fight of this session")
    eq(M.state.settings.values.history_file, true, "the setting is on")
    eq(R.json_files[SETTINGS_FILE].history_file, true, "and saved with the settings")
    frame()
    eq(#seen.opens, 1, "once, not on every frame")

    window_set("history_file", false)
    eq(#seen.opens, 1, "switching it off writes nothing")
    ui.drawing_ui = false
    frame()
    fight(strike)
    eq(#seen.opens, 1, "and a fight while it is off does not touch the file")
    eq(#json_decode(R.files[HISTORY_FILE]), 1, "the file keeps what it had")

    -- nothing to write yet: the history of this session is empty, so is the file
    world()
    load()
    frame()
    ui.drawing_ui = true
    frame()
    window_set("history_file", true)
    eq(R.files[HISTORY_FILE], "[]", "an empty history")
end)

test("switching history_file on keeps the fights the file already has", function()
    -- an earlier game session kept 3 fights in the file, then the setting was switched off
    world({ settings = { history_file = true } })
    load()
    frame()
    for _ = 1, 3 do fight(strike) end
    local earlier = json_decode(R.files[HISTORY_FILE])
    eq(#earlier, 3, "the earlier session wrote 3 fights")

    -- this game session starts with the setting off, so the file is not read at the start
    world()
    R.json_files[HISTORY_FILE] = earlier
    local seen = watch_history_file()
    local M = load()
    eq(seen.reads, 0, "off at the start: not read")
    eq(M.info().history, 0, "nothing loaded")
    ui.drawing_ui = true
    frame()
    window_set("history_file", true)
    eq(seen.reads, 1, "read when the setting is switched on")
    local back = json_decode(R.files[HISTORY_FILE])
    eq(#back, 3, "the 3 fights of the earlier session are still in the file")
    eq(back[1].t0, earlier[1].t0, "newest first")
    eq(back[3].t0, earlier[3].t0, "down to the oldest")
    eq(M.info().history, 3, "and in the history")

    -- off and on again in the same Lua state: the file is not read again, so nothing is in it twice
    window_set("history_file", false)
    window_set("history_file", true)
    eq(seen.reads, 1, "read once per Lua state")
    eq(#json_decode(R.files[HISTORY_FILE]), 3, "nothing twice")
    eq(M.info().history, 3, "nor in the history")
    eq(M.info().errors, 0, "no error caught")

    -- fights of this session kept before the switch-on are newer than the file's: they come first
    world()
    R.json_files[HISTORY_FILE] = saved_fights(3)
    M = load()
    frame()
    fight(strike)
    local this_one = M.state.history:get(1)
    ui.drawing_ui = true
    frame()
    window_set("history_file", true)
    back = json_decode(R.files[HISTORY_FILE])
    eq(#back, 4, "1 fight of this session and the 3 of the file")
    near(back[1].t0, this_one.t0, 1e-6, "this session's fight first")
    eq(back[2].duration, 1, "then the file's newest")
    eq(back[4].duration, 3, "down to its oldest")
    eq(M.state.history:get(1), this_one, "the history in the same order")
    eq(M.info().history, 4, "4 fights")

    -- the two together are no more than the history keeps, the file's oldest go first
    world()
    keep_only(5)
    R.json_files[HISTORY_FILE] = saved_fights(40)
    M = load()
    frame()
    fight(strike)
    fight(strike)
    ui.drawing_ui = true
    frame()
    window_set("history_file", true)
    eq(M.info().history, 5, "5 in all")
    eq(M.state.history:get(3).duration, 1, "after this session's 2, the file's newest")
    eq(M.state.history:get(5).duration, 3, "and the file's third")
    eq(#json_decode(R.files[HISTORY_FILE]), 5, "the file holds the same 5")
    eq(M.info().errors, 0, "no error caught")
end)

test("a history.json that cannot be written costs one debug line", function()
    world({ settings = { history_file = true, debug = true } })
    local seen = watch_history_file()
    seen.fail = true
    local M = load()
    frame()
    fight(strike)
    eq(M.info().history, 1, "the fight is kept")
    eq(M.info().errors, 0, "no error caught")
    eq(lines_with(R.files[LOG_FILE], "history: could not write DD2DamageMeter/history.json"), 1, "one debug line")
    seen.fail = false
    fight(strike)
    eq(#json_decode(R.files[HISTORY_FILE]), 2, "the next fight writes it all")
    eq(lines_with(R.files[LOG_FILE], "history: could not write"), 1, "and says nothing more")

    -- without the debug log nothing is said
    world({ settings = { history_file = true } })
    seen = watch_history_file()
    seen.fail = true
    M = load()
    frame()
    fight(strike)
    eq(R.files[LOG_FILE], nil, "no debug.log")
    eq(M.info().history, 1, "the fight is kept")
end)

test("the history keeps the last 100 fights, the session counts them all", function()
    world({ settings = { history_file = true } })
    local M = load()
    frame()
    for _ = 1, 103 do fight(strike) end
    eq(M.info().history, 100, "100 of the 103")
    eq(M.state.session:total().session.fights, 103, "the session has the three that are gone as well")
    for i = 1, 99 do
        eq(M.state.history:get(i).t0 > M.state.history:get(i + 1).t0, true, "newest first at " .. i)
    end
    eq(M.state.history:get(1).detail ~= nil, true, "each with its detail")
    local text = R.files[HISTORY_FILE]
    eq(#json_decode(text), 100, "the file holds the same 100")
    eq(#text <= mod("history_file").MAX_BYTES, true, "under 4 MB")
    eq(M.info().errors, 0, "no error caught")
end)

test("a kept fight takes one full snapshot, a dropped one and the live window none", function()
    world()
    local M = load()
    local Fight = mod("fight")
    local snapshot, full = Fight.snapshot, 0
    Fight.snapshot = function(self, now, is_full)
        if is_full then full = full + 1 end
        return snapshot(self, now, is_full)
    end
    frame()
    W.mode = 2
    frame()
    strike()
    for _ = 1, 5 do frame(0.2) end
    eq(full, 0, "the live window takes none")
    end_battle()
    eq(full, 1, "one at the end of a kept fight")
    local goblin = mod("game/actors").of(W.goblin).key
    local detail = M.state.history:get(1).detail
    eq(type(detail), "table", "the kept fight carries its detail")
    eq(detail.foes[goblin] ~= nil, true, "with the enemy")
    fight()
    eq(full, 1, "a dropped fight takes none")
    Fight.snapshot = snapshot
    eq(M.info().errors, 0, "no error caught")
end)

-- The session ---------------------------------------------------------------------------------------

test("the session has each kept fight once, with who was there; none of a dropped one, none with the journal off",
    function()
        world({ settings = { journal = false } })
        local M = load()
        frame()
        fight(strike)
        eq(M.info().history, 1, "kept for the summary")
        eq(M.state.session:total(), nil, "the journal off: not counted")
        M.state.settings:set("journal", true)
        fight(strike)
        fight()
        eq(M.info().history, 2, "the battle without a blow is dropped")
        local all = M.state.session:total()
        eq(all.session.fights, 1, "one fight")
        near(all.session.dealt, party_dealt(M.state.history:get(1)), 1e-6, "its damage")
        -- a reload of the scripts in the same Lua state goes on with it
        load()
        frame()
        fight(strike)
        eq(M.state.session:total().session.fights, 2, "the next one is the second")
        -- the pawn did nothing in them and was there all the same
        local pawns = 0
        for id, row in pairs(M.state.session:total().actors) do
            if id:find("^pawn:") then
                pawns = pawns + 1
                eq(row.session.time, M.state.session:total().session.time, "a pawn's time is the fights'")
            end
        end
        eq(pawns > 0, true, "the party's pawns have a row")
        eq(M.info().errors, 0, "no error caught")
    end)

test("a fight continued by a returning enemy is one fight of the session, as it is one of the history", function()
    world()
    local M = load()
    frame()
    demon_fight()
    eq(M.state.session:total().session.dealt, 237388, "the first part")
    local back = demon(22612)
    W.mode = 2
    frame_at(110)
    hit(W.player, back, 22612, 0)
    W.mode, W.ending = 0, true
    frame_at(120)
    frame_at(123.1)
    eq(M.info().history, 1, "one fight")
    local all = M.state.session:total().session
    eq(all.fights, 1, "one of the session too"); eq(all.dealt, 260000, "with all of its damage")
    near(all.time, M.state.history:get(1).duration, 1e-6, "and its time")
    eq(M.info().errors, 0, "no error caught")
end)

-- The demon of demon_fight comes back with `hp`, takes a blow that leaves it `left`, and the battle ends at `t` + 10.
local function goes_on(t, hp, left)
    local back = demon(hp)
    W.mode = 2
    frame_at(t)
    hit(W.player, back, hp - left, left)
    W.mode, W.ending = 0, true
    frame_at(t + 10)
    frame_at(t + 13.1)
    W.ending = false
end

test("a fight counted once stays one when the journal is off for a part of it", function()
    -- the switch in the first part, in the second and in the third
    for _, on in ipairs({ { true, false, true }, { false, true, true }, { true, false, false }, { false, false, true },
                          { false, true, false }, { true, true, false } }) do
        local what = string.format("%s, %s, %s: ", tostring(on[1]), tostring(on[2]), tostring(on[3]))
        world({ settings = { journal = on[1] } })
        local M = load()
        frame()
        demon_fight()
        M.state.settings:set("journal", on[2])
        goes_on(110, 22612, 12612)
        M.state.settings:set("journal", on[3])
        goes_on(130, 12612, 0)
        eq(M.info().history, 1, what .. "one fight")
        local all = M.state.session:total().session
        eq(all.fights, 1, what .. "one of the session"); eq(all.dealt, 260000, what .. "whole")
        near(all.time, M.state.history:get(1).duration, 1e-6, what .. "its time")
        eq(M.info().errors, 0, what .. "no error caught")
    end
    -- off all along: none
    world({ settings = { journal = false } })
    local M = load()
    frame()
    demon_fight()
    goes_on(110, 22612, 0)
    eq(M.state.session:total(), nil, "never counted")
end)

test("a hired pawn the game shows under two names in turn is one row of the session", function()
    world()
    local human = R.object("app.Human", {}, {
        get_PawnDataContext = function()
            return R.object("app.PawnDataContext", { _Name = "Torinald", _Nickname = "Godwin" }, {})
        end,
        get_JobContext = function() return R.object("app.JobContext", { CurrentJob = 1 }) end,
    })
    W.casca.methods.get_Human = function() return human end
    local M = load()
    for _, shown in ipairs({ "Godwin", "Torinald", "Godwin" }) do
        W.names[W.casca] = shown
        frame(2)
        fight(strike)
    end
    local all, rows = M.state.session:total(), {}
    for id, row in pairs(all.actors) do
        if row.actor.kind == "pawn" then rows[#rows + 1] = id .. " " .. row.actor.name end
    end
    eq(table.concat(rows, ", "), "pawn:Torinald:1 Godwin", "one row, under the name shown last")
    near(all.actors["pawn:Torinald:1"].dealt, 30, 1e-6, "all of the damage")
    eq(all.actors["pawn:Torinald:1"].session.time, all.session.time, "and of the time")
    eq(M.info().errors, 0, "no error caught")
end)

-- The journal ---------------------------------------------------------------------------------------

-- The keys the mod asks reframework:is_key_down about from now on: vk -> times asked.
local function watch_keys()
    local asked = {}
    local is_key_down = reframework.is_key_down
    reframework.is_key_down = function(self, vk)
        asked[vk] = (asked[vk] or 0) + 1
        return is_key_down(self, vk)
    end
    return asked
end

test("F7 opens and closes the journal", function()
    world()
    local M = load()
    local i18n = mod("i18n")
    frame()
    fight(strike)
    eq(M.info().journal, false, "closed at the start")
    eq(journal_shown(), false, "not drawn")
    ui.keys_down[F7] = true
    frame()
    eq(M.info().journal, true, "pressed: open")
    eq(journal_shown(), true, "drawn")
    frame()
    eq(M.info().journal, true, "held: still open")
    ui.keys_down[F7] = nil
    frame()
    eq(journal_shown(), true, "released: still open")
    eq(M.state.journal.index, 1, "on the newest fight")
    eq(ui.has_text(i18n.t("jclose")), true, "the hint"); eq(ui.has_text("F7"), true, "names the key")
    press(F7)
    eq(M.info().journal, false, "pressed again: closed")
    eq(journal_shown(), false, "not drawn")

    -- opening takes the fight the summary shows; a click on the hint closes it too
    fight(strike)
    ui.drawing_ui = true
    ui.press("history_next")
    frame()
    eq(M.state.history_index, 2, "the summary shows the older fight")
    press(F7)
    eq(M.state.journal.index, 2, "the journal opens on it")
    ui.press("jclose")
    frame()
    eq(M.info().journal, false, "the hint closes it")
    ui.drawing_ui = false
    frame()

    -- the key comes from the settings
    M.state.settings:set("journal_key", F9)
    press(F7)
    eq(M.info().journal, false, "F7 is no longer the key")
    press(F9)
    eq(M.info().journal, true, "F9 is")
    eq(ui.has_text("F9"), true, "and the hint says so")
    eq(M.info().errors, 0, "no error caught")
end)

test("journal keys act only while it is open", function()
    world({ settings = { language = "ru" } })
    local M = load()
    local i18n = mod("i18n")
    frame()
    fight(strike)
    fight(strike)
    press(RIGHT)
    eq(M.state.journal.tab, "enemies", "Right with the journal closed: nothing")
    eq(M.info().journal, false, "still closed")
    press(F7)
    local J = M.state.journal
    eq(i18n.t("jtab_" .. J.tab), "Враги", "it opens on «Враги»")
    press(RIGHT)
    eq(i18n.t("jtab_" .. J.tab), "Навыки", "Right: «Навыки»")
    frame()
    eq(type(J.model.body.choices), "table", "the Skills model is built")
    press(RIGHT)
    press(RIGHT)
    eq(i18n.t("jtab_" .. J.tab), "Защита", "it stops at the last tab")
    press(LEFT)
    eq(J.tab, "skills", "Left: back")
    for _ = 1, 4 do press(LEFT) end
    eq(i18n.t("jtab_" .. J.tab), "Сводка", "and stops at the first")
    -- the fights; Home and End are nothing any more
    press(END)
    press(PGUP)
    eq(J.index, 1, "PgUp on the newest: before it"); eq(J.session, true, "is the page of the session")
    press(PGUP)
    eq(J.session, true, "which is the first: stays")
    press(PGDN)
    eq(J.index, 1, "PgDn: the newest"); eq(J.session, false, "is a fight again")
    press(PGDN)
    eq(J.index, 2, "PgDn: the older one")
    press(PGDN)
    eq(J.index, 2, "on the oldest: stays")
    press(HOME)
    eq(J.index, 2, "Home: nothing")
    press(PGUP)
    eq(J.index, 1, "PgUp: the newer one")
    press(F7)
    press(RIGHT)
    press(PGDN)
    eq(J.tab, "summary", "closed again: nothing")
    eq(J.index, 1, "nor PgDn")
    eq(M.info().errors, 0, "no error caught")
end)

test("the page of the whole session: before the newest fight, without the enemies, and back on them", function()
    world({ settings = { language = "ru" } })
    local M = load()
    frame()
    fight(strike)
    fight(strike)
    press(F7)
    local J = M.state.journal
    press(PGUP)
    frame()
    eq(J.tab, "summary", "from the enemies to the summary"); eq(J.model.header.fight, "Вся сессия", "it says so")
    eq(J.model.header.outcome, "2 боя", "its fights"); eq(type(J.model.body.bosses), "table", "its own summary")
    eq(ui.has_text("Начать заново"), true, "the hint")
    press(PGDN)
    eq(J.tab, "enemies", "back on the enemies of the fight")
    frame()
    eq(J.model.header.fight, "Бой 1 из 2", "the newest")
    -- the steps between the tabs go over the enemies; the tab chosen there is the fight's too
    press(PGUP)
    press(RIGHT)
    eq(J.tab, "skills", "Right of the summary: the skills")
    press(LEFT)
    eq(J.tab, "summary", "Left of them: the summary")
    press(LEFT)
    eq(J.tab, "summary", "the first one: stays")
    press(PGDN)
    eq(J.tab, "summary", "another tab was chosen meanwhile")
    -- the rows of the skills are the sum's
    press(PGUP)
    press(RIGHT)
    frame()
    eq(#J.model.body.choices > 1, true, "somebody to choose")
    press(DOWN)
    eq(J.sel.skills, 2, "the choice moves")
    -- a fight that ends meanwhile is in the sum at once, the page stays
    fight(strike)
    eq(J.session, true, "the page stays"); eq(J.sel.skills, 2, "and its choice")
    eq(J.model.header.outcome, "3 боя", "one more")
    -- the settings lead back to it, the journal's own key to the last fight
    press(F8)
    eq(settings_shown(), true, "the settings")
    press(BACK)
    press(BACK)
    eq(journal_shown(), true, "back in the journal"); eq(J.session, true, "on the page"); eq(J.tab, "skills", "its tab")
    press(F7)
    press(F7)
    eq(J.session, false, "opened anew: a fight"); eq(J.index, 1, "the last one")
    eq(M.info().errors, 0, "no error caught")
end)

test("start over: only on the page of the session, at the second press within 3 s; the fights stay", function()
    world({ settings = { language = "ru" } })
    local M = load()
    frame()
    fight(strike)
    fight(strike)
    press(F7)
    local J, session = M.state.journal, M.state.session
    press(KEY_R)
    press(KEY_R)
    eq(session:total().session.fights, 2, "on a fight: nothing")
    press(PGUP)
    press(KEY_R)
    frame()
    eq(session:total().session.fights, 2, "asked first"); eq(ui.has_text("Точно? Ещё раз"), true, "so")
    frame(3)
    eq(ui.has_text("Начать заново"), true, "3 s later it has forgotten")
    press(KEY_R)
    eq(session:total().session.fights, 2, "asked anew")
    -- anything else is a no
    press(RIGHT)
    press(KEY_R)
    eq(session:total().session.fights, 2, "after another tab")
    press(F7)
    press(F7)
    press(PGUP)
    press(KEY_R)
    eq(session:total().session.fights, 2, "after the journal was closed")
    press(F8)
    press(BACK)
    press(BACK)
    eq(J.session, true, "from the settings back on the page")
    press(KEY_R)
    eq(session:total().session.fights, 2, "after a look at the settings")
    frame(3)
    -- a fight that ends between the two presses
    W.mode = 2
    frame()
    strike()
    W.mode = 0
    frame()
    frame(2)
    press(KEY_R)
    eq(J.sure ~= nil, true, "asked")
    frame(1.2)
    eq(session:total().session.fights, 3, "one more meanwhile")
    press(KEY_R)
    eq(session:total() ~= nil, true, "after another fight")
    press(KEY_R)
    frame()
    eq(session:total(), nil, "the second press: empty"); eq(M.info().history, 3, "the fights stay")
    eq(ui.has_text("В этой сессии боёв пока нет"), true, "the page says so")
    eq(ui.has_text("Начать заново"), false, "nothing more to start over")
    press(PGDN)
    frame()
    eq(J.model.header.fight, "Бой 1 из 3", "a fight beside it as ever")
    fight(strike)
    eq(session:total().session.fights, 1, "the next one is the first")
    eq(M.info().errors, 0, "no error caught")
end)

test("the time to be sure runs on while the game stands for the journal", function()
    world({ settings = { language = "ru" } })
    local M = load()
    frame()
    fight(strike)
    M.state.hold.paused = true -- it stood before already
    frame(20)
    M.state.hold.paused = false
    press(F7)
    press(PGUP)
    press(KEY_R)
    local t = M.state.t
    frame(1)
    eq(ui.has_text("Точно? Ещё раз"), true, "1 s later still asked")
    M.state.hold.paused = true
    frame(3)
    M.state.hold.paused = false
    eq(M.state.t - t < 3, true, "the world's time stood")
    eq(ui.has_text("Точно? Ещё раз"), false, "forgotten by the clock's")
    eq(M.info().errors, 0, "no error caught")
end)

test("R as the overlay's key: it starts the session over on its page and is the overlay's everywhere else", function()
    world({ settings = { toggle_key = KEY_R } })
    local M = load()
    frame()
    fight(strike)
    press(F7)
    local hidden = M.state.hidden
    press(KEY_R)
    eq(M.state.hidden, not hidden, "on a fight's page: the overlay's")
    press(PGUP)
    press(KEY_R)
    eq(M.state.hidden, not hidden, "on the session's: not"); eq(M.state.journal.sure ~= nil, true, "asked")
    eq(M.info().errors, 0, "no error caught")
end)

test("a tab of an older version that is no more is the first one, its model built anew", function()
    world()
    local M = load()
    frame()
    fight(strike)
    M.state.journal = { open = true, tab = "chart", index = 1, sel = { chart = 2 }, page = { chart = 3 }, dirty = false,
        keys = {}, pages = 4, model = { header = { line = "old", numbers = {} }, body = { bars = {} } } }
    M = load()
    frame()
    local J = M.state.journal
    eq(J.tab, "summary", "the first tab"); eq(type(J.model.body.people), "table", "its model")
    eq(ui.has_text(mod("i18n").t("jtop")), true, "drawn")
    press(RIGHT)
    eq(J.tab, "enemies", "the next one")
    eq(M.info().errors, 0, "no error caught")
end)

test("a journal key that is also the toggle key acts only for the journal", function()
    world()
    local M = load()
    frame()
    fight(strike)
    M.state.settings:set("toggle_key", RIGHT)
    press(F7)
    press(RIGHT)
    eq(M.state.journal.tab, "skills", "the journal takes Right")
    eq(M.state.hidden, false, "the window does not hide")
    press(F7)
    eq(overlay_shown(), true, "closed: the summary is back")
    press(RIGHT)
    eq(overlay_shown(), false, "Right is the toggle key again")
    eq(M.state.journal.tab, "skills", "and leaves the journal alone")
end)

test("the journal setting off ignores F7", function()
    world({ settings = { journal = false } })
    local asked = watch_keys()
    local M = load()
    frame()
    fight(strike)
    press(F7)
    eq(M.info().journal, false, "F7: still closed")
    eq(journal_shown(), false, "nothing drawn")
    eq(asked[F7], nil, "F7 is never asked")
    for vk in pairs(mod("ui/journal").KEYS) do eq(asked[vk], nil, "nor the journal's key " .. vk) end

    -- on again, F7 opens it; switched off while open, it closes
    M.state.settings:set("journal", true)
    frame()
    press(F7)
    eq(M.info().journal, true, "on: F7 opens it")
    M.state.settings:set("journal", false)
    frame()
    eq(M.info().journal, false, "switched off: closed")
    eq(journal_shown(), false, "not drawn")
    eq(overlay_shown(), true, "the summary is back")
    eq(M.info().errors, 0, "no error caught")
end)

test("a key capture does not reach the journal", function()
    world()
    local M = load()
    local Menu = mod("ui/menu")
    frame()
    fight(strike)
    -- the settings window waits for the journal key (its row clicked with the menu open)
    window_click("dd2dm_srow:journal_key")
    eq(Menu.waiting_for(), "journal_key", "the window waits for a key")
    ui.keys_down[F9] = true
    frame()
    eq(M.info().journal, false, "F9 while the window waits: still closed")
    eq(M.state.settings.values.journal_key, F9, "the window took F9")
    eq(Menu.capturing(), false, "the wait is over")
    frame()
    eq(M.info().journal, false, "F9 still held right after it was chosen: still closed")
    ui.keys_down[F9] = nil
    frame()
    press(F9)
    eq(M.info().journal, true, "the next F9 press opens it")
    eq(settings_shown(), false, "and closes the settings window")

    -- open: a wait of the REFramework menu's button keeps the journal's own keys from it too
    ui.press("dd2dm_settings_key")
    draw_ui()
    eq(Menu.waiting_for(), "settings_key", "the menu waits")
    ui.keys_down[RIGHT] = true
    frame()
    eq(M.state.journal.tab, "enemies", "Right while the menu waits: no tab change")
    ui.keys_down[RIGHT] = nil
    frame()
    ui.keys_down[F10] = true
    draw_ui()
    eq(M.state.settings.values.settings_key, F10, "the menu took F10")
    frame()
    eq(settings_shown(), false, "F10 still held right after it was chosen: no settings window")
    eq(M.info().journal, true, "the journal stays")
    ui.keys_down[F10] = nil
    frame()
    press(RIGHT)
    eq(M.state.journal.tab, "skills", "the next Right press is the journal's")
    eq(M.info().errors, 0, "no error caught")
end)

test("the journal draws nothing while closed", function()
    world()
    local asked = watch_keys()
    local M = load()
    local Journal = mod("journal")
    local header, built = Journal.header, 0
    Journal.header = function(...)
        built = built + 1
        return header(...)
    end
    frame()
    W.mode = 2
    frame()
    strike()
    frame(0.2)
    eq(journal_shown(), false, "no journal window during a fight")
    end_battle()
    eq(journal_shown(), false, "nor with the summary")
    ui.drawing_ui = true
    frame()
    eq(journal_shown(), false, "nor with the REFramework menu open")
    ui.drawing_ui = false
    frame()
    eq(built, 0, "no journal model built")
    for vk in pairs(mod("ui/journal").KEYS) do eq(asked[vk], nil, "the journal's key " .. vk .. " is not asked") end
    eq(asked[F7], asked[F6], "the journal key is asked once a frame, as the toggle key")

    -- open, its models are built once and again only after a change
    press(F7)
    for _ = 1, 5 do frame() end
    eq(built, 1, "built once while nothing changes")
    press(RIGHT)
    eq(built, 2, "a tab change builds it again")
    press(F7)
    for _ = 1, 5 do frame() end
    eq(built, 2, "closed: built no more")
    Journal.header = header
    eq(M.info().errors, 0, "no error caught")
end)

test("the overlay is hidden while the journal is open", function()
    world({ settings = { summary_autohide = 5 } })
    local M = load()
    frame()
    fight(strike)
    eq(overlay_shown(), true, "the summary")
    press(F7)
    eq(journal_shown(), true, "the journal")
    eq(overlay_shown(), false, "the summary is hidden")
    -- a fight starts while it is open: the live window stays hidden too
    W.mode = 2
    frame()
    strike()
    frame(0.2)
    eq(M.info().fighting, true, "fighting")
    eq(overlay_shown(), false, "the live window is hidden")
    press(F7)
    eq(journal_shown(), false, "closed")
    eq(overlay_shown(), true, "the live window is back")

    -- the summary does not hide itself behind the journal
    end_battle()
    eq(overlay_shown(), true, "the summary")
    press(F7)
    frame(10)
    press(F7)
    eq(overlay_shown(), true, "after 10 s in the journal the summary is back")
    frame(4.8)
    eq(overlay_shown(), true, "its auto-hide counts from the journal's closing")
    frame(0.3)
    eq(overlay_shown(), false, "and hides it 5 s after")
    eq(M.info().errors, 0, "no error caught")
end)

test("a kept fight while the journal is open", function()
    world()
    keep_only(4)
    local M = load()
    local i18n = mod("i18n")
    frame()
    fight(strike)
    fight(strike)
    press(F7)
    local J = M.state.journal
    eq(J.index, 1, "open on the newest")
    fight(strike)
    eq(M.info().history, 3, "a third fight is kept")
    eq(J.index, 1, "index 1 stays on the newest: the new fight")
    eq(J.model.header.fight, i18n.t("jfight_of", 1, 3), "the header is rebuilt")
    press(PGDN)
    eq(J.index, 2, "PgDn: the older fight")
    local seen = M.state.history:get(2)
    fight(strike)
    eq(J.index, 3, "index 2 becomes 3")
    eq(M.state.history:get(J.index), seen, "the same fight")
    eq(J.model.header.fight, i18n.t("jfight_of", 3, 4), "rebuilt again")
    press(PGDN)
    eq(J.index, 4, "the oldest")
    fight(strike)
    eq(M.info().history, 4, "the history is full")
    eq(J.index, 4, "the viewed fight is gone: the oldest one left")
    eq(M.info().journal, true, "the journal stays open through the fights")
    eq(M.info().errors, 0, "no error caught")
end)

test("a language switch rebuilds the journal", function()
    world({ settings = { language = "ru" } })
    local M = load()
    local i18n = mod("i18n")
    frame()
    fight(strike)
    press(F7)
    eq(ui.has_text("Враги"), true, "the tab title in Russian")
    eq(ui.has_text("Навыки"), true, "and the other tabs")
    eq(ui.has_text("Закрыть"), true, "the hint in Russian")
    local J = M.state.journal
    eq(J.model.header.outcome, "Бой окончен", "the fight's line in Russian")
    local status = J.model.body.card.status
    eq(status:find("убит", 1, true) ~= nil or status:find("жив", 1, true) ~= nil, true,
        "the card in Russian: " .. J.model.body.card.status)
    -- the settings window (it closes the journal): the language ru -> auto -> en, then the journal again
    press(F8)
    eq(M.info().journal, false, "the settings window closed the journal")
    window_row("language")
    press(RIGHT)
    press(RIGHT)
    eq(i18n.lang(), "en", "English")
    press(F7)
    eq(settings_shown(), false, "the journal closed the settings window")
    eq(ui.has_text("Enemies"), true, "the tab title in English")
    eq(ui.has_text("Skills"), true, "and the other tabs")
    eq(ui.has_text("Враги"), false, "no Russian title left")
    eq(ui.has_text("Close"), true, "the hint in English")
    local english = J.model.header.outcome
    eq(english, i18n.t("fight_over"), "the fight's line rebuilt"); eq(english ~= "Бой окончен", true, "in English")
    eq(M.info().errors, 0, "no error caught")

    -- "auto": the game switches its language while the journal is open, with the menu closed
    world()
    local lang = 6
    R.method("via.gui.GUISystem", "get_MessageLanguage", function() return lang end, STATIC)
    M = load()
    i18n = mod("i18n")
    eq(i18n.lang(), "ru", "auto: the game's Russian")
    frame()
    fight(strike)
    press(F7)
    J = M.state.journal
    lang = 1
    frame(3)
    eq(i18n.lang(), "en", "the game switched to English")
    frame()
    eq(J.model.header.outcome, english, "the fight's line rebuilt")
    eq(ui.has_text("Close"), true, "the hint in English")
    eq(M.info().errors, 0, "no error caught")
end)

test("journal actions: the fights stop at both ends, the choice does not build up, the mouse does the same", function()
    world()
    local M = load()
    frame()
    fight(strike)
    fight(strike)
    press(F7)
    local J = M.state.journal
    -- Skills: the choices are the whole party and its members
    press(RIGHT)
    frame()
    local n = #J.model.body.choices
    eq(n >= 2, true, "the whole party and its members")
    press(DOWN)
    eq(J.sel.skills, 2, "Down: the next choice")
    for _ = 1, n + 2 do press(DOWN) end
    eq(J.sel.skills, n, "Down past the last: the last")
    press(UP)
    eq(J.sel.skills, n - 1, "one Up goes back one")
    press(DOWN)
    press(PGDN)
    eq(J.index, 2, "the older fight"); eq(J.sel.skills or 1, 1, "another fight: from the first row")
    -- the mouse: rows, tabs and the signs of the keys
    ui.drawing_ui = true
    local function click(id)
        ui.press(id)
        frame()
        frame()
    end
    click("jrow:2")
    eq(J.sel.skills, 2, "a click picks a row")
    click("jsel_prev")
    eq(J.sel.skills, 1, "the sign of Up")
    click("jsel_next")
    eq(J.sel.skills, 2, "the sign of Down")
    click("jhist_prev")
    eq(J.index, 1, "the sign of PgUp: the newer fight")
    click("jhist_next")
    eq(J.index, 2, "the sign of PgDn: the older one")
    click("jtab:defense")
    eq(J.tab, "defense", "a click picks a tab")
    click("jtab_next")
    eq(J.tab, "defense", "the sign of Right on the last one")
    click("jtab_prev")
    eq(J.tab, "skills", "the sign of Left")
    click("jclose")
    eq(M.info().journal, false, "the hint closes it")
    ui.drawing_ui = false
    eq(M.info().errors, 0, "no error caught")
end)

-- Journal.header, counted: one call per build of the journal's models. Gives the counter and a function that puts
-- the original back.
local function count_builds()
    local Journal = mod("journal")
    local header, seen = Journal.header, { n = 0 }
    Journal.header = function(...)
        seen.n = seen.n + 1
        return header(...)
    end
    return seen, function() Journal.header = header end
end

test("a scale saved in pixels is turned into one of the display once, in the world, and saved at once", function()
    local function start(saved, w, h, player)
        world({ settings = saved })
        ui.display = { x = w, y = h }
        local me = W.player
        if player == false then W.player = nil end
        local M = load()
        frame()
        return M, M.state.settings.values, me
    end
    -- at the title nothing is turned: the game may still be setting its window up
    local M, v, me = start({ scale = 1.43, window_x = 2900, window_y = 850 }, 1280, 720, false)
    eq(v.scale_by_display, false, "pixels at the title"); near(v.scale, 1.43, 1e-12, "as saved")
    eq(R.json_files[SETTINGS_FILE].scale_by_display, nil, "the file as it was")
    ui.display = { x = 3440, y = 1440 }
    W.player = me
    frame()
    near(v.scale, 1.05, 1e-12, "in the world: the same size on this display")
    local file = R.json_files[SETTINGS_FILE]
    near(file.scale, 1.05, 1e-12, "saved in that frame"); eq(file.scale_by_display, true, "with the mark")
    eq(file.window_x, 2900, "the window where it was"); eq(file.window_y, 850, "in pixels")
    eq(M.info().errors, 0, "no error caught")
    -- another resolution in the same session, then a second start on a third one
    ui.display = { x = 1920, y = 1080 }
    frame()
    near(v.scale, 1.05, 1e-12, "not turned again")
    M, v = start(file, 3840, 2160)
    near(v.scale, 1.05, 1e-12, "nor at the next start"); eq(v.window_x, 2900, "nor the place")
    eq(M.info().errors, 0, "no error caught")

    -- no file on 1920 x 1080: nothing to turn, nothing written; on a larger display the window's place is
    start(nil, 1920, 1080)
    eq(R.json_files[SETTINGS_FILE], nil, "no file made")
    M, v = start(nil, 3840, 2160)
    near(v.scale, 1, 1e-12, "100 %"); eq(v.window_x, 80, "x"); eq(v.window_y, 600, "y")
    eq(R.json_files[SETTINGS_FILE].window_y, 600, "saved")
    -- a file with a broken value, and a display that cannot be asked
    M, v = start({ scale = "big", window_x = {} }, 3440, 1440)
    near(v.scale, 1, 1e-12, "the default for what cannot be read")
    M, v = start({ scale = 1.43 }, 0, 0)
    near(v.scale, 1.43, 1e-12, "no size yet: it waits")
    ui.display = { x = 3440, y = 1440 }
    frame()
    near(v.scale, 1.05, 1e-12, "turned when there is one")
    eq(M.info().errors, 0, "no error caught")
    -- a game minimized while it loads: the size known from the title is not the display's now
    M, v, me = start({ scale = 1.43 }, 1280, 720, false)
    eq(mod("ui/gfx").factor(), 2 / 3, "known at the title")
    ui.display = { x = 0, y = 0 }
    W.player = me
    frame(); frame()
    eq(v.scale_by_display, false, "nothing is turned by it"); near(v.scale, 1.43, 1e-12, "as saved")
    ui.display = { x = 3440, y = 1440 }
    frame()
    near(v.scale, 1.05, 1e-12, "turned when the display's is there")
    -- a new install on a small display
    M, v = start(nil, 1280, 720)
    near(v.scale, 1.5, 1e-12, "as large as at 1920 x 1080"); eq(R.json_files[SETTINGS_FILE].scale, 1.5, "saved")
    eq(M.info().errors, 0, "no error caught")
end)

test("a key that changes nothing builds no model", function()
    world()
    local M = load()
    local built, restore = count_builds()
    frame()
    fight(strike) -- one enemy: one row
    press(F7)
    local J = M.state.journal
    eq(J.tab, "enemies", "the Enemies tab"); eq(#J.model.body.rows, 1, "one row")
    local before = built.n
    press(DOWN)
    eq(J.sel.enemies, 1, "Down on the last row: the same row")
    press(UP)
    press(PGDN)
    press(KEY_R)
    eq(built.n, before, "nor Up on the first one, an older fight where there is one, or R of the session")

    -- the Skills choices: Down on the last one
    press(RIGHT)
    local n = #J.model.body.choices
    for _ = 1, n do press(DOWN) end
    eq(J.sel.skills, n, "the last choice")
    before = built.n
    press(DOWN)
    eq(J.sel.skills, n, "Down: still the last")
    eq(built.n, before, "no model built")
    press(UP)
    eq(J.sel.skills, n - 1, "Up moves")
    eq(built.n, before + 1, "and builds")
    press(RIGHT)
    before = built.n
    press(RIGHT)
    press(DOWN)
    eq(J.tab, "defense", "the last tab, without a choice"); eq(built.n, before, "nothing to build")
    restore()
    eq(M.info().errors, 0, "no error caught")
end)

-- Casca and the player each hit the goblin: two party members with damage.
local function two_strikes()
    strike()
    hit(W.player, W.goblin, 10, W.goblin.hp - 10)
end

test("the journal opened on another fight starts its selections afresh", function()
    world()
    local M = load()
    frame()
    fight(strike)
    fight(two_strikes)
    press(F7)
    local J = M.state.journal
    press(RIGHT)
    press(DOWN)
    eq(J.sel.skills, 2, "Skills: a member chosen")
    press(F7)
    ui.drawing_ui = true
    ui.press("history_next")
    frame()
    ui.drawing_ui = false
    eq(M.state.history_index, 2, "the summary shows the older fight")
    press(F7)
    eq(J.index, 2, "the journal opens on it")
    eq(J.sel.skills or 1, 1, "no member chosen")
    -- opened again on the fight it showed: the selection stays
    press(DOWN)
    eq(J.sel.skills, 2, "a member chosen")
    press(F7)
    press(F7)
    eq(J.index, 2, "the same fight")
    eq(J.sel.skills, 2, "the member still chosen")
    eq(M.info().errors, 0, "no error caught")
end)

test("a kept fight that changes the fight the journal shows starts its selections afresh", function()
    world()
    keep_only(4)
    local M = load()
    frame()
    fight(strike)
    press(F7)
    local J = M.state.journal
    press(RIGHT)
    press(DOWN)
    eq(J.sel.skills, 2, "Skills: a member chosen")
    fight(strike)
    eq(J.index, 1, "index 1: the new fight")
    eq(J.sel.skills or 1, 1, "no member chosen")

    -- the fight shown moves one further down: the same fight, its choice kept
    press(PGDN)
    press(DOWN)
    eq(J.sel.skills, 2, "the older fight's member")
    local shown = M.state.history:get(J.index)
    fight(strike)
    eq(J.index, 3, "one further down")
    eq(M.state.history:get(J.index), shown, "the same fight")
    eq(J.sel.skills, 2, "still chosen")

    -- the fight shown falls out of a full history: the oldest left is another fight
    fight(strike)
    eq(M.info().history, 4, "the history is full")
    eq(J.index, 4, "the same fight, now the oldest")
    eq(J.sel.skills, 2, "still chosen")
    fight(strike)
    eq(M.info().history, 4, "still 4")
    eq(J.index, 4, "the oldest left")
    eq(J.sel.skills or 1, 1, "another fight: from the first row")
    eq(M.info().errors, 0, "no error caught")
end)

test("a fight kept inside a hit is written to history.json on the next frame, once", function()
    local function kept_inside_a_hit()
        W.deer = char("ch221001_00_1", { name = "Doe", hostile = true, hp = 250, max_hp = 250 })
        local M = load()
        frame()
        W.mode = 2
        frame()
        strike()
        W.mode, W.ending = 0, true
        frame()
        frame(0.3)
        local seen = watch_history_file()
        hit(W.player, W.deer, 100, 150) -- a new enemy in the end grace: the goblin's fight ends inside the hit
        eq(M.info().history, 1, "the fight is kept inside the hit")
        return M, seen
    end
    world({ settings = { history_file = true } })
    local M, seen = kept_inside_a_hit()
    eq(#seen.opens, 0, "nothing written inside the hook")
    eq(R.files[HISTORY_FILE], nil, "no file yet")
    frame()
    eq(#seen.opens, 1, "written on the next frame")
    eq(#json_decode(R.files[HISTORY_FILE]), 1, "with the kept fight")
    frame()
    eq(#seen.opens, 1, "once")
    eq(M.info().errors, 0, "no error caught")

    -- switched off before that frame: the file is not touched
    world({ settings = { history_file = true } })
    M, seen = kept_inside_a_hit()
    M.state.settings:set("history_file", false)
    eq(M.state.settings.values.history_file, false, "switched off")
    frame()
    eq(#seen.opens, 0, "never written")
    eq(M.info().errors, 0, "no error caught")
end)

test("info reports 1.0.2, 11 hooks and the journal", function()
    world()
    local M = load()
    local info = M.info()
    eq(info.version, "1.0.2", "version")
    eq(M.version, "1.0.2", "DD2DM.version")
    -- the line the README's "Report a bug" asks for: the name players see and the version, tagged with the files' name
    local named = 0
    for _, line in ipairs(R.logs) do
        if line:find("[DD2DamageMeter] Hidden Numbers 1.0.2 loaded (load ", 1, true) then named = named + 1 end
    end
    eq(named, 1, "REFramework's log names the mod and its version, once")
    eq(info.hooks, 11, "hooks")
    eq(#HOOKED, 11, "the hooked methods")
    eq(info.journal, false, "the journal is closed")
    eq(type(info.journal_missing), "table", "journal_missing")
    eq(type(info.enemy_bars_missing), "table", "enemy_bars_missing")
    eq(type(info.enemy_plate_missing), "table", "enemy_plate_missing")
    eq(#info.journal_missing, 0, "nothing missing before it is drawn")
    frame()
    press(F7)
    eq(M.info().journal, true, "open")
    eq(#M.info().journal_missing, 0, "nothing missing: " .. T.str(M.info().journal_missing))
    local get = imgui.get_display_size
    imgui.get_display_size = nil
    frame()
    imgui.get_display_size = get
    eq(contains(M.info().journal_missing, "get_display_size"), true, "a missing imgui call is named")
    eq(journal_shown(), true, "and the journal still draws")
    eq(M.info().errors, 0, "no error caught")
end)

-- The enemy HP numbers ---------------------------------------------------------------------------------

-- The enemy plate's backing drawn this frame on the background list, nil without one.
local function plate_box()
    local back = mod("ui/enemy_plate").COLORS.back
    for _, c in ipairs(ui.calls_of("add_rect_filled")) do
        if c.layer == "background" and c.col == back then return c end
    end
    return nil
end

-- Whether the text call `c` lies inside `box` (nil: no box).
local function inside(c, box)
    return box ~= nil and c.x >= box.x0 and c.x <= box.x1 and c.y >= box.y0 and c.y <= box.y1
end

-- The enemy numbers drawn this frame: the texts in the meter's text colour on the background list, joined by "|";
-- not the enemy plate's names, which have that colour too.
local function numbers()
    local list = {}
    local text, box = mod("ui/enemy_bars").COLORS.text, plate_box()
    for _, c in ipairs(ui.calls_of("add_text")) do
        if c.layer == "background" and c.col == text and not inside(c, box) then list[#list + 1] = c.text end
    end
    return table.concat(list, "|")
end

-- The font size of the first enemy number drawn this frame.
local function numbers_px()
    local text = mod("ui/enemy_bars").COLORS.text
    for _, c in ipairs(ui.calls_of("add_text")) do
        if c.layer == "background" and c.col == text then return c.px end
    end
    return nil
end

-- The game calls that read the bars: those that read the scene's GUIs, but the hidden-stats panel's (bars_scene).
local function bar_reads()
    local n = 0
    for sig in pairs(GUI_READS) do n = n + #R.calls_of(sig) - ((W.hidden_reads or {})[sig] or 0) end
    return n
end

test("a boss is who the game shows its boss bar for: noted in a fight even with all that reads the bar off", function()
    world({ settings = { enemy_hp_numbers = "off", boss_hp_numbers = "off", enemy_info = "off",
        player_numbers = false } })
    bars_scene()
    local M = load()
    local ogre = char("ch250000_00", { hostile = true, hp = 40000, max_hp = 90000, chara_id = 77 })
    local bar = boss_bar(ogre, { drawn = false })
    gauge(W.goblin)
    frame()
    for _ = 1, 5 do frame(0.5) end
    eq(bar_reads(), 0, "no fight: the bar is not read")
    W.mode = 2
    frame()
    hit(W.player, ogre, 100, 39900)
    hit(W.player, W.goblin, 10, W.goblin.hp - 10)
    frame()
    local function marked(key) return M.state.fight:enemy(key).boss end
    local ogre_key, goblin_key = mod("game/actors").of(ogre).key, mod("game/actors").of(W.goblin).key
    eq(marked(ogre_key), nil, "no bar yet: no boss")
    bar.drawn = true
    frame(0.5)
    eq(marked(ogre_key), true, "the bar comes: a boss")
    eq(marked(goblin_key), nil, "the one with a bar overhead is none")
    local from = #R.calls
    frame()
    for i = from + 1, #R.calls do eq(R.calls[i].this == ogre, false, "noted once: nothing more read of him") end
    end_battle()
    local all = M.state.session:total().session
    eq(all.boss.fights .. " " .. all.rest.fights, "1 0", "a fight with a boss")
    eq(all.bosses.c77.fights, 1, "by his kind")
    fight(strike)
    eq(M.state.session:total().session.rest.fights, 1, "the next one is without")
    eq(M.info().errors, 0, "no error caught")
end)

test("enemy HP numbers over the hostile bars the game draws, with the meter's HP, under the windows", function()
    world()
    bars_scene()
    local M = load()
    gauge(W.goblin)
    local guard = gauge(char("ch300659_00", { hp = 900, max_hp = 900 }), { hostile = false, x = 200 })
    local hidden = gauge(char("ch220003_00_16", { hostile = true }), { drawn = false, x = 300 })
    local ghost = R.character({ go = "ch220003_00_17", max_hp = 3700 }) -- no current HP
    gauge(ghost, { x = 400 })
    frame()
    eq(numbers(), "3 053 / 3 700 · 83%", "the goblin's HP, all by default; nothing for the others")
    -- a hit: the numbers and the meter say the same
    W.mode = 2
    frame()
    strike()
    frame(0.2)
    eq(numbers(), "3 043 / 3 700 · 82%", "after a hit")
    eq(ui.has_text("3 043 / 3 700"), true, "the meter's header says the same")
    -- the game shows and hides the bars
    hidden.drawn, guard.hostile = true, true
    frame()
    eq(numbers(), "3 043 / 3 700 · 82%|900 / 900 · 100%|1 000 / 2 000 · 50%", "every bar drawn and hostile")
    hidden.drawn, guard.hostile = false, false
    -- a format from the settings window; the numbers are drawn before its panel, so they lie under it
    window_click("dd2dm_sprev:enemy_hp_numbers")
    eq(M.state.settings.values.enemy_hp_numbers, "current_percent", "all <- current_percent")
    frame()
    eq(numbers(), "3 043 · 82%", "the new format")
    local panel = mod("ui/kit").COLORS.panel
    local first_number, first_panel
    for i, c in ipairs(ui.calls) do
        if c.fn == "add_text" and c.layer == "background" and not first_number then first_number = i end
        if c.fn == "add_rect_filled" and c.col == panel and c.layer == "background" and not first_panel then
            first_panel = i
        end
    end
    eq(first_number ~= nil and first_panel ~= nil and first_number < first_panel, true, "under the settings panel")
    -- their size from the settings window: 15 px × scale × the setting, 10 % a step
    eq(numbers_px(), 15, "15 px at scale 1 and 100 %")
    window_click("dd2dm_snext:enemy_hp_size")
    eq(M.state.settings.values.enemy_hp_size, 1.1, "100 % -> 110 %")
    frame()
    eq(numbers_px(), 16.5, "15 px × 1.1")
    window_click("dd2dm_snext:scale")
    frame()
    near(numbers_px(), 15 * 1.05 * 1.1, 1e-9, "and × the meter's scale")
    press(F8)
    ui.drawing_ui = false
    end_battle()
    eq(numbers(), "3 043 · 82%", "with the summary too")
    eq(M.info().errors, 0, "no error caught")
    eq(#M.info().enemy_bars_missing, 0, "no imgui call missing")
end)

test("enemy HP numbers off, or the journal open: the game's bars are neither read nor drawn", function()
    -- the enemy plate, the buildup bars, the player's numbers and the journal off too: they read the bars for
    -- themselves
    world({ settings = { enemy_hp_numbers = "off", boss_hp_numbers = "off", enemy_plate = false,
        enemy_info = "full", buildup_bars = false, player_numbers = false, journal = false } })
    bars_scene()
    local M = load()
    gauge(W.goblin)
    frame()
    fight(strike)
    for _ = 1, 5 do frame() end
    eq(bar_reads(), 0, "off: nothing read")
    eq(numbers(), "", "nor drawn")
    -- on from the settings window: read and drawn at once
    window_click("dd2dm_snext:enemy_hp_numbers")
    eq(M.state.settings.values.enemy_hp_numbers, "current", "off -> current")
    press(F8)
    ui.drawing_ui = false
    frame()
    eq(numbers(), "3 043", "the current HP")
    eq(bar_reads() > 0, true, "read")
    M.state.settings:set("journal", true)
    frame()
    -- the journal open: nothing read, nothing drawn; closed: back
    press(F7)
    eq(M.info().journal, true, "the journal is open")
    local reads = bar_reads()
    for _ = 1, 5 do frame(0.5) end
    eq(bar_reads(), reads, "the journal open: nothing read")
    eq(numbers(), "", "nor drawn")
    press(F7)
    eq(numbers(), "3 043", "closed: back")
    -- switched off: the bars found are forgotten, nothing more is read
    eq(mod("game/gauges").count(), 1, "one bar kept")
    window_click("dd2dm_sprev:enemy_hp_numbers")
    eq(M.state.settings.values.enemy_hp_numbers, "off", "current -> off")
    eq(mod("game/gauges").count(), 0, "forgotten")
    press(F8)
    ui.drawing_ui = false
    reads = bar_reads()
    for _ = 1, 5 do frame(0.5) end
    eq(bar_reads(), reads, "off again: nothing read")
    eq(numbers(), "", "nor drawn")
    eq(M.info().errors, 0, "no error caught")
end)

test("a bar or a character that raises does not break the frame; a new world forgets the bars", function()
    world()
    bars_scene()
    local M = load()
    local goblin = gauge(W.goblin)
    local other = char("ch220003_00_16", { hostile = true, hp = 500, max_hp = 1000 })
    gauge(other, { x = 300 })
    frame()
    fight(strike)
    eq(numbers(), "3 043 / 3 700 · 82%|500 / 1 000 · 50%", "two bars")
    -- a character that raises: no numbers for it, nothing else changes
    other.poison = true
    frame()
    eq(numbers(), "3 043 / 3 700 · 82%", "the other one's numbers are gone")
    eq(M.info().errors, 0, "no error: its HP could not be read")
    other.poison = false
    -- a bar whose game calls raise (the game destroyed it): dropped without an error, the rest of the frame goes on
    goblin.go.poison = true
    frame()
    eq(numbers(), "500 / 1 000 · 50%", "the other bar still")
    eq(overlay_shown(), true, "the meter still draws")
    for _ = 1, 10 do frame() end
    eq(M.info().errors, 0, "no error: normal play")
    local gauges = mod("game/gauges")
    eq(gauges.gone(), 1, "counted as gone, once")
    -- the whole step raising is caught like the others
    local shown = gauges.shown
    gauges.shown = function() error("reader broke") end
    frame()
    eq(M.info().errors, 1, "caught")
    eq(overlay_shown(), true, "the meter still draws")
    gauges.shown = shown
    -- a new world: the bars found are forgotten
    frame(1)
    eq(gauges.count(), 1, "one bar kept")
    R.method("app.CharacterManager", "get_ManualPlayer", function() return nil end)
    scene_change()
    eq(gauges.count(), 0, "forgotten with the old world")
end)

-- The enemy number drawn this frame whose text is `text` (its text-coloured copy), nil without one.
local function number_call(text)
    local beige = mod("ui/enemy_bars").COLORS.text
    for _, c in ipairs(ui.calls_of("add_text")) do
        if c.layer == "background" and c.col == beige and c.text == text then return c end
    end
    return nil
end

test("boss HP numbers right of the boss bar the game draws, with the meter's HP, under the windows", function()
    world()
    bars_scene()
    local M = load()
    local griffin = char("ch250000_00", { name = "Griffin", hostile = true, hp = 40000, max_hp = 90000 })
    local b = boss_bar(griffin)
    frame()
    eq(numbers(), "40 000 / 90 000 · 44%", "the griffin's HP, all by default")
    -- its place on the stub's 1920 × 1080 display: the bar's right end at 564 + 776, the text 10 px after it, its
    -- middle on the bar's (106 + 7 / 2), 18 px
    local c = number_call("40 000 / 90 000 · 44%")
    eq(c.x, 1340 + 10, "10 px after the bar's right end")
    eq(c.y, math.floor(109.5 - 9 + 0.5), "its middle on the bar's")
    eq(c.px, 18, "18 px at scale 1 and 100 %")
    -- with the bars over heads: both, the overhead ones first
    gauge(W.goblin)
    frame(1)
    eq(numbers(), "3 053 / 3 700 · 83%|40 000 / 90 000 · 44%", "both")
    -- a hit on the griffin: the numbers follow its HP
    griffin.hp = 35500
    frame()
    eq(numbers(), "3 053 / 3 700 · 83%|35 500 / 90 000 · 39%", "after a hit")
    -- the game hides the bar, or has no target for it: none
    b.drawn = false
    frame()
    eq(numbers(), "3 053 / 3 700 · 83%", "not drawn: none")
    b.drawn = true
    b.comp.fields.Target, b.comp.fields.TargetHitCtrl = nil, nil
    frame()
    eq(numbers(), "3 053 / 3 700 · 83%", "no target: none")
    b.comp.fields.Target, b.comp.fields.TargetHitCtrl = griffin.go, griffin.hc
    -- the Target GameObject is never read as if it were the character (its name is the griffin's own GameObject's,
    -- read for the enemy plate's Actor of the boss)
    local asked = 0
    for _, call in ipairs(R.calls) do
        if call.this == griffin.go and call.sig ~= "getComponent(System.Type)" and call.sig ~= "get_Name" then
            asked = asked + 1
        end
    end
    eq(asked, 0, "nothing but its app.Character component and its name asked of the GameObject")
    -- the format from the settings window; drawn before its panel, so under it
    window_click("dd2dm_sprev:boss_hp_numbers")
    eq(M.state.settings.values.boss_hp_numbers, "current_percent", "all <- current_percent")
    eq(M.state.settings.values.enemy_hp_numbers, "all", "the numbers over enemies keep theirs")
    frame()
    eq(numbers(), "3 053 / 3 700 · 83%|35 500 · 39%", "the new format")
    local panel = mod("ui/kit").COLORS.panel
    local boss_at, panel_at
    for i, call in ipairs(ui.calls) do
        if call.fn == "add_text" and call.text == "35 500 · 39%" and not boss_at then boss_at = i end
        if call.fn == "add_rect_filled" and call.col == panel and call.layer == "background" and not panel_at then
            panel_at = i
        end
    end
    eq(boss_at ~= nil and panel_at ~= nil and boss_at < panel_at, true, "under the settings panel")
    -- the size of both from «Размер цифр»: 18 px × 1.1
    window_click("dd2dm_snext:enemy_hp_size")
    frame()
    near(number_call("35 500 · 39%").px, 18 * 1.1, 1e-9, "18 px × 1.1")
    -- the numbers over enemies off: the boss's stay
    M.state.settings:set("enemy_hp_size", 1)
    for _ = 1, 5 do window_click("dd2dm_sprev:enemy_hp_numbers") end
    eq(M.state.settings.values.enemy_hp_numbers, "off", "the numbers over enemies off")
    frame()
    eq(numbers(), "35 500 · 39%", "the boss's alone")
    -- the bar moves: read every frame
    b.x = 600
    frame()
    eq(number_call("35 500 · 39%").x, 600 + 776 + 10, "after the moved bar")
    press(F8)
    ui.drawing_ui = false
    end_battle()
    eq(numbers(), "35 500 · 39%", "with the summary too")
    eq(M.info().errors, 0, "no error caught")
    eq(#M.info().enemy_bars_missing, 0, "no imgui call missing")
end)

-- The game calls made on `c` itself (its own methods, not its hit controller's or its GameObject's) so far.
local function calls_on_char(c)
    local n = 0
    for _, call in ipairs(R.calls) do
        if call.this == c then n = n + 1 end
    end
    return n
end

-- One frame (frame()); the game calls it made, on every object and the statics, in order.
local function frame_calls()
    local from = #R.calls
    frame()
    return table.move(R.calls, from + 1, #R.calls, 1, {})
end

-- Each call as "<object> <owner>.<method>": the object by the order it first comes in `calls` ("o1", "o2"...; "static"
-- for none), so that a list the game makes anew for each call (the pawns') is the same in two frames.
local function call_keys(calls)
    local keys, seen, n = {}, {}, 0
    for i, c in ipairs(calls) do
        local o = "static"
        if c.this ~= nil then
            if not seen[c.this] then
                n = n + 1
                seen[c.this] = "o" .. n
            end
            o = seen[c.this]
        end
        keys[i] = o .. " " .. tostring(c.owner) .. "." .. c.sig
    end
    return keys
end

-- The calls made on the objects of `names` (object -> name): "<name> <method> <count>", sorted, joined by ", ".
local function tally(calls, names)
    local counts, list = {}, {}
    for _, c in ipairs(calls) do
        local name = names[c.this]
        if name then
            local k = name .. " " .. c.sig
            counts[k] = (counts[k] or 0) + 1
        end
    end
    for k, n in pairs(counts) do list[#list + 1] = k .. " " .. n end
    table.sort(list)
    return table.concat(list, ", ")
end

-- The HP the last fight kept of its enemy with the full HP `full`: "1 500 / 3 700".
local function kept_hp(M, full)
    for _, e in pairs(M.state.history:get(1).enemies) do
        if e.max_hp == full then return mod("view").header_hp(e, mod("i18n")) end
    end
    return nil
end

test("the meter's enemy line shows the HP the boss bar's numbers show, in the same frame, from their one read",
        function()
    -- seen in game: the meter's line said 151 551 while the boss bar and its numbers said 149 232
    world({ settings = { enemy_hp_numbers = "off", enemy_plate = false, buildup_bars = false } })
    bars_scene()
    local M = load()
    local drake = char("ch255000_00", { name = "Drake", hostile = true, hp = 160000, max_hp = 200000 })
    boss_bar(drake)
    W.mode = 2
    frame()
    hit(W.casca, drake, 8449, 151551)
    frame(0.2)
    eq(numbers(), "151 551 / 200 000 · 76%", "the boss bar's numbers")
    eq(ui.has_text("151 551 / 200 000"), true, "the meter's line says the same")
    -- a hit right after the live window's last build: both follow it in the next frame
    hit(W.casca, drake, 2319, 149232)
    frame()
    eq(numbers(), "149 232 / 200 000 · 75%", "the numbers after the hit")
    eq(ui.has_text("149 232 / 200 000"), true, "the meter's line in the same frame")
    eq(ui.has_text("151 551 / 200 000"), false, "not the HP before the hit")
    -- HP the game takes away outside the hits the mod sees: the line follows the bar all the same
    drake.hp = 148000
    frame()
    eq(numbers(), "148 000 / 200 000 · 74%", "the numbers")
    eq(ui.has_text("148 000 / 200 000"), true, "the meter's line in the same frame")
    frame(0.2)
    eq(ui.has_text("148 000 / 200 000"), true, "and after the live window's next build")
    -- no game call of its own: a frame's calls, on every object the game gives (the drake, its hit controller and
    -- GameObject, the boss bar's objects, the managers, the statics), are those of a frame in which the meter takes
    -- nothing from the bar (no Actor matched)
    local actors = mod("game/actors")
    local cached = actors.cached
    actors.cached = function() return nil end
    local idle = frame_calls()
    eq(ui.has_text("148 000 / 200 000"), true, "the line as it was")
    actors.cached = cached
    drake.hp = 147000
    local taking = frame_calls()
    eq(ui.has_text("147 000 / 200 000"), true, "the line took the bar's HP")
    eq(table.concat(call_keys(taking), "\n"), table.concat(call_keys(idle), "\n"), "the same calls, in the same order")
    -- of the boss's own objects, only the numbers' read: its HP and full HP, the bar's boss through its hit controller
    eq(tally(taking, { [drake] = "drake", [drake.hc] = "hc", [drake.go] = "go" }),
        "drake get_Hp 1, drake get_OriginalMaxHp 1, hc get_CachedCharacter 1", "the boss's objects")
    -- the fight keeps it, for the journal
    end_battle()
    eq(M.state.summary_model.enemies[1].name, "Drake", "the drake's row")
    eq(kept_hp(M, 200000), "147 000 / 200 000", "its HP as the bar showed it")
    eq(M.info().errors, 0, "no error caught")
end)

test("the meter's enemy line: a bar over another character at a reused address, or at 0 HP, is left out", function()
    -- the enemy plate on: its look at the bars caches the newcomer under the address's key
    world({ settings = { enemy_info = "full", boss_hp_numbers = "off", buildup_bars = false } })
    bars_scene()
    local M = load()
    local actors = mod("game/actors")
    local g = gauge(W.goblin)
    W.mode = 2
    frame()
    strike()
    frame(0.2)
    eq(ui.has_text("3 043 / 3 700"), true, "the goblin's line")
    local key = actors.of(W.goblin).key
    -- the goblin goes, alive; the game gives its address to an ogre, under the bar
    local ogre = char("ch230001_00_1", { name = "Ogre", hostile = true, hp = 8000, max_hp = 9000 })
    ogre.addr = W.goblin.addr
    g.comp.fields.CompChara = ogre
    frame()
    eq(numbers(), "8 000 / 9 000 · 89%", "the ogre's numbers")
    eq(actors.cached(ogre).key, key, "the address's Actor")
    eq(ui.has_text("3 043 / 3 700"), true, "the line still the goblin's")
    frame(0.2)
    eq(actors.cached(ogre).max_hp, 9000, "the plate's look cached the ogre, under the same key")
    eq(actors.cached(ogre).key, key, "the same key")
    frame()
    eq(ui.has_text("3 043 / 3 700"), true, "the line still the goblin's")
    local e = M.state.fight:snapshot(M.state.t).enemies[key]
    near(e.hp, 3043.035, 1e-6, "the goblin's HP untouched"); eq(e.max_hp, 3700, "its full HP too")
    -- debug off: nothing told; on: one debug.log line for the enemy, with both full HPs, the first time only
    eq(R.files[LOG_FILE], nil, "no debug.log")
    M.state.settings:set("debug", true)
    frame()
    local told = string.format("enemy line: the bar over Goblin (%s) left out at frame %d: its full HP 9000.00, "
        .. "the fight's 3700.00", key, M.state.frame)
    eq(lines_with(R.files[LOG_FILE], told), 1, "told: " .. tostring(R.files[LOG_FILE]))
    frame()
    frame(0.2)
    eq(lines_with(R.files[LOG_FILE], "enemy line:"), 1, "once")
    M.state.settings:set("debug", false)
    -- the goblin back under the bar at 0 HP (something the hits do not see): no kill, its HP stays
    g.comp.fields.CompChara = W.goblin
    W.goblin.hp = 0
    frame()
    eq(numbers(), "0 / 3 700 · 0%", "its numbers")
    e = M.state.fight:snapshot(M.state.t).enemies[key]
    near(e.hp, 3043.035, 1e-6, "its HP stays"); eq(e.killed, false, "not killed")
    eq(M.info().errors, 0, "no error caught")
end)

test("with debug on, an address the game gives to another character is told in debug.log: the key, both names and "
    .. "the open fight's enemy; at most 20 lines a game session about a fight's enemy and 20 about anything else",
    function()
    world()
    local M = load()
    local actors = mod("game/actors")
    frame()
    -- debug off: nothing told, and nothing counted
    local npc = char("ch300100_00_1", { name = "Villager" })
    actors.of(npc)
    npc.go.methods.get_Name = function() return "ch300100_00_2" end
    actors.of(npc)
    eq(R.files[LOG_FILE], nil, "no debug.log")
    M.state.settings:set("debug", true)
    -- Casca kills the goblin; the game gives its address to a wolf, which bites her
    W.mode = 2
    frame()
    hit(W.casca, W.goblin, 3053.035, 0)
    local key = actors.of(W.goblin).key
    local wolf = char("ch230005_00_7", { name = "Wolf", hostile = true, hp = 900, max_hp = 900 })
    wolf.addr = W.goblin.addr
    hit(wolf, W.casca, 50, W.casca.hp - 50)
    local told = string.format("address reused at frame %d: %s was ch220003_00_15 (Goblin), now ch230005_00_7 (Wolf); "
        .. "open fight: its enemy, killed", M.state.frame, key)
    eq(lines_with(R.files[LOG_FILE], told), 1, "told: " .. tostring(R.files[LOG_FILE]))
    hit(wolf, W.casca, 50, W.casca.hp - 50)
    eq(lines_with(R.files[LOG_FILE], "address reused"), 1, "the wolf again: nothing more")
    -- an enemy of the fight still alive, its address given to a deer
    local imp = char("ch220003_00_16", { name = "Imp", hostile = true, hp = 500, max_hp = 500 })
    hit(W.casca, imp, 100, 400)
    local deer = char("ch250000_00_3", { name = "Deer", hp = 250, max_hp = 250 })
    deer.addr = imp.addr
    actors.of(deer)
    told = string.format("address reused at frame %d: a%d was ch220003_00_16 (Imp), now ch250000_00_3 (Deer); "
        .. "open fight: its enemy, alive", M.state.frame, imp.addr)
    eq(lines_with(R.files[LOG_FILE], told), 1, "an enemy alive: " .. tostring(R.files[LOG_FILE]))
    -- a character the fight has no enemy at
    npc.go.methods.get_Name = function() return "ch300100_00_3" end
    actors.of(npc)
    told = string.format("address reused at frame %d: a%d was ch300100_00_2 (Villager), now ch300100_00_3 (Villager); "
        .. "open fight: not its enemy", M.state.frame, npc.addr)
    eq(lines_with(R.files[LOG_FILE], told), 1, "no enemy of the fight: " .. tostring(R.files[LOG_FILE]))
    -- no fight open
    end_battle()
    eq(M.state.fight, nil, "the fight ended")
    npc.go.methods.get_Name = function() return "ch300100_00_4" end
    actors.of(npc)
    told = string.format("address reused at frame %d: a%d was ch300100_00_3 (Villager), now ch300100_00_4 (Villager); "
        .. "no fight open", M.state.frame, npc.addr)
    eq(lines_with(R.files[LOG_FILE], told), 1, "no fight: " .. tostring(R.files[LOG_FILE]))
    -- the lines about anything else stop at 20 a game session, with one line that says so; a reload keeps the count
    for i = 5, 30 do
        npc.go.methods.get_Name = function() return "ch300100_00_" .. i end
        actors.of(npc)
    end
    local OTHER_FULL = "address reused: 20 lines about anything else told, more not logged in this game session"
    local ENEMY_FULL = "address reused: 20 lines about an enemy of the open fight told, more not logged in this game "
        .. "session"
    local function count()
        local log = R.files[LOG_FILE]
        local enemy = lines_with(log, "open fight: its enemy")
        return enemy, lines_with(log, "address reused at frame") - enemy
    end
    local enemy, other = count()
    eq(enemy, 2, "the fight's enemies: the goblin and the imp"); eq(other, 20, "anything else: 20")
    eq(lines_with(R.files[LOG_FILE], OTHER_FULL), 1, "then one line that says so")
    eq(lines_with(R.files[LOG_FILE], "more not logged"), 1, "that one only")
    load()
    frame()
    npc.go.methods.get_Name = function() return "ch300100_00_31" end
    actors.of(npc)
    enemy, other = count()
    eq(other, 20, "a reload: still none")
    -- the fight's enemies have lines of their own, as many
    W.mode = 2
    frame()
    local ogre = char("ch230001_00_1", { name = "Ogre", hostile = true, hp = 8000, max_hp = 9000 })
    hit(W.casca, ogre, 10, 7990)
    for i = 2, 30 do
        ogre.go.methods.get_Name = function() return "ch230001_00_" .. i end
        actors.of(ogre)
    end
    enemy, other = count()
    eq(enemy, 20, "the fight's enemies: 20"); eq(other, 20, "anything else as it was")
    eq(lines_with(R.files[LOG_FILE], ENEMY_FULL), 1, "then one line that says so")
    eq(lines_with(R.files[LOG_FILE], "more not logged"), 2, "one of each")
    eq(M.info().errors, 0, "no error caught")
end)

test("with debug on, a reused address of a linked body or of a returning enemy's new object is told as the open "
    .. "fight's enemy it counts as", function()
    world({ settings = { debug = true } })
    local M = load()
    local actors = mod("game/actors")
    frame()
    -- the Evil Eye's two bodies: Casca's hit on one is mirrored on the other (a sourceless hit, Flag bit 39), which is
    -- folded into the body hit
    local function eye()
        return char("ch270000_00", { name = "Evil Eye", chara_id = 469873306, hostile = true, hp = 650000,
            max_hp = 650000 })
    end
    local eye_a, eye_b = eye(), eye()
    W.mode = 2
    frame()
    hit(W.casca, eye_a, 1000, eye_a.hp - 1000)
    local di = R.object(DI, { ["<DamageHitController>k__BackingField"] = eye_b.hc, Flag = 566935691817 }, {})
    R.enter(hook(HC, "damageProc"), { R.CTX, slot(eye_b.hc), slot(di) })
    R.enter(hook(HC, "updateDamage"), { R.CTX, slot(eye_b.hc), slot(di), R.int_slot(0xFFFFFFFF), R.f32_slot(1000),
        R.int_slot(0) })
    eye_b.hp = eye_b.hp - 1000
    R.leave(nil)
    R.leave(true)
    local b = actors.of(eye_b).key
    eq(M.state.fight.enemies[b], nil, "the other body is no enemy of its own")
    eq(M.state.fight.links[b], actors.of(eye_a), "it counts as the body hit")
    -- the game gives the other body's address to a wolf
    eye_b.go.methods.get_Name = function() return "ch230005_00_7" end
    W.names[eye_b] = "Wolf"
    actors.of(eye_b)
    local told = string.format("address reused at frame %d: %s was ch270000_00 (Evil Eye), now ch230005_00_7 (Wolf); "
        .. "open fight: its enemy, alive", M.state.frame, b)
    eq(lines_with(R.files[LOG_FILE], told), 1, "a linked body: " .. tostring(R.files[LOG_FILE]))
    -- a returning demon's new object continues the last fight; Casca kills it
    world({ settings = { debug = true } })
    M = load()
    actors = mod("game/actors")
    frame()
    local d1 = demon_fight()
    local d2 = demon(22612)
    frame_at(115.5)
    hit(W.player, d2, 1000, 21612)
    local k1, k2 = actors.of(d1).key, actors.of(d2).key
    eq(M.state.fight.enemies[k2], nil, "the new object is no enemy of its own")
    eq(M.state.fight.aliases[k2], actors.of(d1), "it counts as the demon")
    W.mode = 2
    frame_at(116)
    hit(W.casca, d2, 21612, 0)
    eq(M.state.fight.enemies[k1].killed, true, "the demon killed")
    -- the game gives the new object's address to a wolf
    d2.go.methods.get_Name = function() return "ch230005_00_8" end
    W.names[d2] = "Wolf"
    actors.of(d2)
    told = string.format("address reused at frame %d: %s was ch255000_00 (Lesser demon), now ch230005_00_8 (Wolf); "
        .. "open fight: its enemy, killed", M.state.frame, k2)
    eq(lines_with(R.files[LOG_FILE], told), 1, "a returning enemy's new object: " .. tostring(R.files[LOG_FILE]))
    eq(M.info().errors, 0, "no error caught")
end)

test("the meter's enemy line and the numbers over heads: the enemy the line is about takes their HP", function()
    world({ settings = { boss_hp_numbers = "off", enemy_plate = false, buildup_bars = false } })
    bars_scene()
    local M = load()
    gauge(W.goblin)
    W.mode = 2
    frame()
    strike()
    frame(0.2)
    eq(numbers(), "3 043 / 3 700 · 82%", "the goblin's numbers")
    eq(ui.has_text("3 043 / 3 700"), true, "the meter's line says the same")
    hit(W.casca, W.goblin, 500, 2543.035)
    frame()
    eq(numbers(), "2 543 / 3 700 · 69%", "after a hit")
    eq(ui.has_text("2 543 / 3 700"), true, "the meter's line in the same frame")
    W.goblin.hp = 2000
    frame(0.2)
    eq(ui.has_text("2 000 / 3 700"), true, "HP lost outside the hits")
    -- an ogre with more HP heads the line: the goblin's numbers leave it alone, its own HP is the ogre's
    local ogre = char("ch230001_00_1", { name = "Ogre", hostile = true, hp = 9000, max_hp = 9000 })
    hit(W.casca, ogre, 1000, 8000)
    frame(0.2)
    eq(M.state.live_model.header.title, "Ogre", "the ogre heads the line")
    eq(ui.has_text("8 000 / 9 000"), true, "with its HP")
    W.goblin.hp = 1500
    frame()
    eq(numbers(), "1 500 / 3 700 · 41%", "the goblin's numbers")
    eq(ui.has_text("8 000 / 9 000"), true, "the line still the ogre's")
    -- the numbers over heads off: nothing read, the line goes by the hits as before
    for _ = 1, 5 do window_click("dd2dm_sprev:enemy_hp_numbers") end
    eq(M.state.settings.values.enemy_hp_numbers, "off", "off")
    press(F8)
    ui.drawing_ui = false
    local before = calls_on_char(W.goblin)
    W.goblin.hp = 1000
    frame(0.2)
    eq(calls_on_char(W.goblin), before, "nothing read of the goblin")
    end_battle()
    eq(kept_hp(M, 3700), "1 500 / 3 700", "the goblin's HP as its numbers last showed it")
    eq(M.info().errors, 0, "no error caught")
end)

test("the meter's enemy line stays with one of two equal enemies, and goes to the living one", function()
    world({ settings = { boss_hp_numbers = "off", enemy_hp_numbers = "off", enemy_plate = false } })
    local M = load()
    W.mode = 2
    frame()
    local ogre = char("ch230001_00_1", { name = "Ogre", hostile = true, hp = 9000, max_hp = 9000 })
    local cyclops = char("ch230002_00_1", { name = "Cyclops", hostile = true, hp = 9000, max_hp = 9000 })
    local function title() return M.state.live_model.header.title end
    hit(W.casca, ogre, 9000, 8900)
    frame(0.5)
    eq(title(), "Ogre", "the first")
    for i = 1, 4 do
        hit(W.casca, cyclops, 9100 - 100 * i, 9000 - 100 * i)
        frame(0.5)
        eq(title(), "Ogre", "the other one hit: no jump, " .. i)
    end
    hit(W.casca, ogre, 8900, 0)
    frame(0.5)
    eq(title(), "Cyclops", "the ogre dead: the living one")
    eq(ui.has_text("8 600 / 9 000"), true, "with its HP")
    hit(W.casca, cyclops, 8600, 0)
    frame(0.5)
    eq(ui.has_text("0 / 9 000"), true, "none alive")
    eq(M.info().errors, 0, "no error caught")
end)

test("boss HP numbers off, or the journal open: the boss bar is neither read nor drawn", function()
    -- the enemy plate, the buildup bars, the player's numbers and the journal off too: they read the game's bars for
    -- themselves
    world({ settings = { enemy_hp_numbers = "off", boss_hp_numbers = "off", enemy_plate = false,
        enemy_info = "full", buildup_bars = false, player_numbers = false, journal = false } })
    bars_scene()
    local M = load()
    boss_bar(char("ch250000_00", { hostile = true, hp = 40000, max_hp = 90000 }))
    local overhead = gauge(W.goblin)
    frame()
    fight(strike)
    for _ = 1, 5 do frame(0.5) end
    eq(bar_reads(), 0, "both off: nothing read")
    eq(numbers(), "", "nor drawn")
    -- on from the settings window: read and drawn at once; the numbers over enemies stay off
    window_click("dd2dm_snext:boss_hp_numbers")
    eq(M.state.settings.values.boss_hp_numbers, "current", "off -> current")
    press(F8)
    ui.drawing_ui = false
    frame()
    eq(numbers(), "40 000", "the boss's current HP alone")
    eq(bar_reads() > 0, true, "read")
    local overhead_reads = 0
    for _, call in ipairs(R.calls) do
        if (call.this == overhead.go and call.sig == "get_DrawSelf") or call.this == overhead.panel then
            overhead_reads = overhead_reads + 1
        end
    end
    eq(overhead_reads, 0, "the overhead bar found in the look, but never read")
    M.state.settings:set("journal", true)
    frame()
    -- the journal open: nothing read, nothing drawn; closed: back
    press(F7)
    eq(M.info().journal, true, "the journal is open")
    local reads = bar_reads()
    for _ = 1, 5 do frame(0.5) end
    eq(bar_reads(), reads, "the journal open: nothing read")
    eq(numbers(), "", "nor drawn")
    press(F7)
    eq(numbers(), "40 000", "closed: back")
    -- switched off: forgotten, nothing more is read
    window_click("dd2dm_sprev:boss_hp_numbers")
    eq(M.state.settings.values.boss_hp_numbers, "off", "current -> off")
    eq(mod("game/gauges").count(), 0, "the bars found forgotten")
    press(F8)
    ui.drawing_ui = false
    reads = bar_reads()
    for _ = 1, 5 do frame(0.5) end
    eq(bar_reads(), reads, "off again: nothing read")
    eq(numbers(), "", "nor drawn")
    eq(M.info().errors, 0, "no error caught")
end)

test("boss HP numbers off, the overhead ones on: the looks take nothing of the boss bar", function()
    -- the enemy plate and the buildup bars off too: they take the boss bar for themselves
    world({ settings = { enemy_info = "full", boss_hp_numbers = "off", enemy_plate = false, buildup_bars = false } })
    bars_scene()
    local M = load()
    local griffin = char("ch250000_00", { hostile = true, hp = 40000, max_hp = 90000 })
    local b = boss_bar(griffin)
    gauge(W.goblin)
    for _ = 1, 5 do frame(0.5) end
    eq(numbers(), "3 053 / 3 700 · 83%", "the overhead numbers alone")
    eq(#R.calls_of("findComponents(System.Type)") >= 2, true, "the scene looked through")
    local touched = 0
    for _, c in ipairs(R.calls) do
        if (c.this == b.go and c.sig ~= "get_Name") or c.this == b.comp or c.this == b.all or c.this == b.base
                or c.this == griffin.hc or c.this == griffin.go then
            touched = touched + 1
        end
    end
    eq(touched, 0, "of the boss bar only its GameObject's name, as of every GUI")
    -- on: taken at once
    window_click("dd2dm_snext:boss_hp_numbers")
    press(F8)
    ui.drawing_ui = false
    frame()
    eq(numbers(), "3 053 / 3 700 · 83%|40 000", "on: its numbers at once")
    eq(M.info().errors, 0, "no error caught")
end)

test("a boss bar or a target that raises does not break the frame; a new world forgets the boss bar", function()
    world()
    bars_scene()
    local M = load()
    local griffin = char("ch250000_00", { hostile = true, hp = 40000, max_hp = 90000 })
    local b = boss_bar(griffin)
    frame()
    fight(strike)
    eq(numbers(), "40 000 / 90 000 · 44%", "drawn")
    eq(overlay_shown(), true, "the meter shows the fight")
    -- a target that raises: no numbers, no error (its HP cannot be read)
    griffin.poison = true
    frame()
    eq(numbers(), "", "none")
    eq(M.info().errors, 0, "no error")
    griffin.poison = false
    -- its hit controller raising or without a character: the Target GameObject's app.Character, the same numbers
    griffin.hc.poison = true
    frame()
    eq(numbers(), "40 000 / 90 000 · 44%", "a raising hit controller: through the GameObject")
    griffin.hc.poison = false
    b.comp.fields.TargetHitCtrl = R.object("app.HitController", {}, { get_CachedCharacter = function() end })
    frame()
    eq(numbers(), "40 000 / 90 000 · 44%", "no cached character: through the GameObject")
    b.comp.fields.TargetHitCtrl = griffin.hc
    eq(M.info().errors, 0, "no error")
    -- a base that raises (the game destroyed it): dropped without an error, the rest of the frame goes on
    local gauges = mod("game/gauges")
    b.base.poison = true
    frame()
    eq(numbers(), "", "none")
    eq(overlay_shown(), true, "the meter still draws")
    for _ = 1, 10 do frame() end
    eq(M.info().errors, 0, "no error: normal play")
    eq(gauges.gone(), 1, "counted as gone, once")
    b.base.poison = false
    frame(1)
    eq(numbers(), "40 000 / 90 000 · 44%", "back at the next look")
    -- the whole step raising is caught like the others
    local boss = gauges.boss
    gauges.boss = function() error("reader broke") end
    frame()
    eq(M.info().errors, 1, "caught")
    eq(overlay_shown(), true, "the meter still draws")
    gauges.boss = boss
    -- a drawing that fails is reported, the meter still draws
    local draw_boss = mod("ui/enemy_bars").draw_boss
    mod("ui/enemy_bars").draw_boss = function() return "boom" end
    frame()
    eq(M.info().errors, 2, "reported")
    eq(overlay_shown(), true, "the meter still draws")
    mod("ui/enemy_bars").draw_boss = draw_boss
    -- a new world: the boss bar found is forgotten and looked for again
    frame()
    local FIND = "findComponents(System.Type)"
    local looks, hidden_looks = #R.calls_of(FIND) - (W.hidden_reads[FIND] or 0), W.hidden_reads[FIND] or 0
    R.method("app.CharacterManager", "get_ManualPlayer", function() return nil end)
    scene_change()
    -- nothing is looked for or read while there is no player character
    frame()
    eq(#R.calls_of(FIND) - (W.hidden_reads[FIND] or 0), looks, "no look without a player character")
    eq(W.hidden_reads[FIND] or 0, hidden_looks, "nor of the hidden-stats panel's screens")
    eq(numbers(), "", "no numbers")
    -- the new world's player character
    R.method("app.CharacterManager", "get_ManualPlayer", function() return W.player end)
    frame()
    -- the overhead numbers' look first (the reset forgot that the boss bar and the player's HUD were asked for), then
    -- the boss bar's own, then the HUD's own
    eq(#R.calls_of(FIND) - W.hidden_reads[FIND], looks + 3, "looked for again at once")
    -- and the hidden-stats panel's screens, forgotten too
    eq(W.hidden_reads[FIND], hidden_looks + 1, "its screens looked for again at once")
    eq(numbers(), "40 000 / 90 000 · 44%", "and found")
end)

-- The damage numbers --------------------------------------------------------------------------------------

local POSITION = "<Position>k__BackingField"

-- A DamageInfo's fields at the world point (x, y) (the stub's projection puts it there on the screen), plus `extra`.
local function at(x, y, extra)
    local f = { [POSITION] = { x = x, y = y, z = 3 } }
    for k, v in pairs(extra or {}) do f[k] = v end
    return f
end

-- The texts drawn this frame on the background list whose colour, without its alpha, is `color`'s.
local function texts_in(color)
    local list = {}
    for _, c in ipairs(ui.calls_of("add_text")) do
        if c.layer == "background" and c.col & 0xFFFFFF == color & 0xFFFFFF then list[#list + 1] = c.text end
    end
    return table.concat(list, "|")
end

-- A world with a projection, the player (a Fighter) and two Warrior pawns.
local function numbers_world(settings)
    world({ settings = settings })
    R.state.project = function(p) return { x = p.x, y = p.y } end
    W.player = char("ch000000_00", { name = "Guts", chara_id = 2891076981, hp = 1913.991, max_hp = 2400, job = 1 })
    W.casca = char("ch100000_00", { name = "Casca", chara_id = 2283028347, hp = 1500, max_hp = 1800, job = 5 })
    W.rook = char("ch100001_00", { name = "Rook", chara_id = 2283028348, hp = 1500, max_hp = 1800, job = 5 })
    W.pawns = { W.casca, W.rook }
    return W
end

-- DamageInfo fields at the world point (x, y), a DamageRate of 1, that count their reads of the Position,
-- IsWeakDamage and DamageRate in reads.n (the victim's own position would be read through get_Transform).
local function counted_at(reads, x, y)
    return setmetatable({}, { __index = function(_, k)
        if k == POSITION or k == "IsWeakDamage" or k == "DamageRate" then
            reads.n = reads.n + 1
            if k == POSITION then return { x = x, y = y, z = 3 } end
            if k == "DamageRate" then return 1 end
        end
    end })
end

test("damage numbers: each counted hit on an enemy at its point, in the meter's colours, over the enemy numbers", function()
    numbers_world()
    bars_scene()
    local M = load()
    gauge(W.goblin)
    local kit = mod("ui/kit")
    -- on, but no fight open: an ally's hit on the goblin opens none, and nothing of it is read
    local reads = { n = 0 }
    hit(char("ch111003_00", { hp = 1500 }), W.goblin, 10, W.goblin.hp - 10, counted_at(reads, 1, 1), {})
    frame()
    eq(M.state.fight, nil, "no fight")
    eq(reads.n, 0, "on, no fight: nothing read")
    eq(#R.calls_of("get_Transform"), 0, "nor the victim's position")
    eq(#M.state.numbers.items, 0, "no number")
    W.mode = 2
    frame()
    hit(W.player, W.goblin, 100, W.goblin.hp - 100, at(300, 400))
    hit(W.casca, W.goblin, 10, W.goblin.hp - 10, at(800, 500))
    hit(W.rook, W.goblin, 20, W.goblin.hp - 20, at(1000, 500))
    frame()
    local fighter, first, second = kit.actor_color("player", 1, 1), kit.actor_color("pawn", 5, 1),
        kit.actor_color("pawn", 5, 2)
    eq(first ~= second, true, "two Warriors, two shades")
    eq(texts_in(fighter), "100", "the player's hit")
    eq(texts_in(first), "10", "the first Warrior's in its shade")
    eq(texts_in(second), "20", "the second Warrior's in the other shade")
    -- the order: the enemy numbers, then the damage numbers, then the settings window's panel
    window_click("dd2dm_srow:damage_numbers_size")
    hit(W.casca, W.goblin, 15, W.goblin.hp - 15, at(800, 500))
    frame()
    local beige, panel = mod("ui/enemy_bars").COLORS.text, kit.COLORS.panel
    local enemy_at, number_at, panel_at
    for i, c in ipairs(ui.calls) do
        if c.fn == "add_text" and c.layer == "background" then
            if c.col == beige then enemy_at = enemy_at or i end
            if c.col & 0xFFFFFF == first & 0xFFFFFF then number_at = number_at or i end
        end
        if c.fn == "add_rect_filled" and c.col == panel and c.layer == "background" then panel_at = panel_at or i end
    end
    eq(enemy_at ~= nil and number_at ~= nil and panel_at ~= nil, true, "all three drawn")
    eq(enemy_at < number_at, true, "over the enemy HP numbers")
    eq(number_at < panel_at, true, "under the settings window's panel")
    -- Casca's second hit came within 0.3 s of the first: one number, the sum; the numbers add up to the meter
    eq(texts_in(first), "25", "merged with the first")
    local dealt = M.state.fight:snapshot(W.t).actors[mod("game/actors").of(W.casca).key].dealt
    eq(dealt, 25, "the meter counts the same")
    press(F8)
    ui.drawing_ui = false
    -- a hit on the party, a hit the fight holds, a hit with no HP: no number
    local ogre = char("ch221004_60_24", { hostile = true, hp = 9000, max_hp = 9000 })
    frame(1)
    hit(W.goblin, W.casca, 30, W.casca.hp - 30, at(600, 600))
    hit(char("ch111003_00", { hp = 1500 }), ogre, 500, 8500, at(600, 600))
    hit(W.player, W.goblin, 0, W.goblin.hp, at(600, 600))
    frame()
    eq(#M.state.numbers.items, 0, "none of them")
    eq(M.info().errors, 0, "no error caught")
    eq(#M.info().damage_numbers_missing, 0, "no call missing")
end)

test("damage numbers off, or the journal open: the hit point is not read and nothing is drawn", function()
    numbers_world({ damage_numbers = false })
    local M = load()
    local first = mod("ui/kit").actor_color("pawn", 5, 1)
    local reads = { n = 0 }
    local function strike_at(x, y)
        hit(W.casca, W.goblin, 10, W.goblin.hp - 10, counted_at(reads, x, y), {})
    end
    -- without a fight nothing is read either
    hit(char("ch111003_00", { hp = 1500 }), W.goblin, 10, W.goblin.hp - 10, counted_at(reads, 1, 1), {})
    eq(reads.n, 0, "no fight: nothing read")
    W.mode = 2
    frame()
    strike_at(800, 500)
    for _ = 1, 3 do frame() end
    eq(reads.n, 0, "off: nothing read")
    eq(#R.calls_of("get_Transform"), 0, "nor the victim's position")
    eq(texts_in(first), "", "nothing drawn")
    -- on from the settings window: read and drawn
    window_set("damage_numbers", true)
    eq(M.state.settings.values.damage_numbers, true, "on")
    press(F8)
    ui.drawing_ui = false
    strike_at(800, 500)
    frame()
    eq(reads.n, 4, "on: the Position, IsWeakDamage and the DamageRate around the enemy's defence step")
    eq(texts_in(first), "10", "drawn")
    -- the journal open: the numbers live are forgotten, nothing is read or drawn
    press(F7)
    eq(M.info().journal, true, "the journal is open")
    eq(#M.state.numbers.items, 0, "forgotten")
    reads.n = 0
    strike_at(800, 500)
    frame()
    eq(reads.n, 0, "the journal open: nothing read")
    eq(texts_in(first), "", "nor drawn")
    press(F7)
    strike_at(800, 500)
    frame()
    eq(texts_in(first), "10", "closed: a new hit is drawn")
    -- off again: forgotten, nothing read or drawn
    window_set("damage_numbers", false)
    eq(M.state.settings.values.damage_numbers, false, "off")
    eq(#M.state.numbers.items, 0, "forgotten")
    press(F8)
    ui.drawing_ui = false
    reads.n = 0
    strike_at(800, 500)
    for _ = 1, 3 do frame() end
    eq(reads.n, 0, "off again: nothing read")
    eq(texts_in(first), "", "nor drawn")
    eq(M.info().errors, 0, "no error caught")
end)

test("damage numbers: the style and the size from the settings window; a crit and a weak point", function()
    numbers_world()
    local M = load()
    local first = mod("ui/kit").actor_color("pawn", 5, 1)
    W.mode = 2
    frame()
    -- the enemy's defence step raised the DamageRate (a downed enemy): a crit; a weak point too
    hit(W.casca, W.goblin, 380, W.goblin.hp - 380, at(800, 500, { DamageRate = 1, IsWeakDamage = true }),
        { DamageRate = 1.5 })
    -- a DamageRate of 2.2 the step left as it was (the Trickster's incense, a buff): no crit
    hit(W.player, W.goblin, 220, W.goblin.hp - 220, at(300, 400, { DamageRate = 2.2 }), {})
    frame()
    eq(texts_in(first), "380!", "a crit: «!»")
    eq(texts_in(mod("ui/kit").actor_color("player", 1, 1)), "220", "the incense: no «!»")
    eq(#ui.calls_of("add_quad_filled") >= 2, true, "a weak point: its diamond")
    -- plates
    window_click("dd2dm_snext:hit_numbers")
    eq(M.state.settings.values.damage_numbers_style, "plates", "rise -> plates")
    eq(#M.state.numbers.items, 0, "a new style starts afresh")
    press(F8)
    ui.drawing_ui = false
    hit(W.casca, W.goblin, 50, W.goblin.hp - 50, at(800, 500))
    frame()
    local plate
    for _, r in ipairs(ui.calls_of("add_rect_filled")) do
        if r.layer == "background" and r.col & 0xFFFFFF == first & 0xFFFFFF then plate = r end
    end
    eq(plate ~= nil, true, "a plate in Casca's colour on the background list")
    near((plate.x0 + plate.x1) / 2, 800, 0.5, "on the hit point")
    -- the size: × 1.1 a step
    local function px_of(text)
        for _, c in ipairs(ui.calls_of("add_text")) do
            if c.text == text and c.layer == "background" then return c.px end
        end
    end
    eq(px_of("50"), 14, "14 px")
    window_click("dd2dm_snext:damage_numbers_size")
    eq(M.state.settings.values.damage_numbers_size, 1.1, "100 % -> 110 %")
    press(F8)
    ui.drawing_ui = false
    hit(W.rook, W.goblin, 60, W.goblin.hp - 60, at(1000, 500))
    frame()
    near(px_of("60"), 14 * 1.1, 1e-9, "14 px × 1.1")
    eq(M.info().errors, 0, "no error caught")
end)

test("a projection that raises does not break the frame; a new world forgets the numbers", function()
    numbers_world()
    local M = load()
    W.mode = 2
    frame()
    R.state.project = function() error("projection broke") end
    hit(W.casca, W.goblin, 10, W.goblin.hp - 10, at(800, 500))
    frame()
    eq(M.info().errors, 1, "caught")
    eq(overlay_shown(), true, "the meter still draws")
    eq(#M.state.numbers.items, 1, "the number lives on")
    R.method("app.CharacterManager", "get_ManualPlayer", function() return nil end)
    scene_change()
    eq(#M.state.numbers.items, 0, "forgotten with the old world")
end)

-- An enemy's slam within 3 s of a friend's hit on it is that friend's hit, so its number takes the friend's colour
-- where it lands; nothing else is drawn.
test("damage numbers: an enemy's slam within 3 s of a friend's hit on it is in that friend's colour", function()
    numbers_world()
    local M = load()
    local kit = mod("ui/kit")
    local actors = mod("game/actors")
    local first = kit.actor_color("pawn", 5, 1)
    local eir = char("ch300700_00_1", { name = "Eir", hp = 1200, max_hp = 1500 })
    local function has(texts, text) return ("|" .. texts .. "|"):find("|" .. text .. "|", 1, true) ~= nil end
    W.mode = 2
    frame()
    hit(W.casca, W.goblin, 10, W.goblin.hp - 10, at(800, 500))   -- Casca's blow
    frame(0.5)
    own_tick(W.goblin, 900, at(600, 300))                       -- the goblin slams down 0.5 s later
    frame()
    eq(has(texts_in(first), "900"), true, "the slam in Casca's shade: " .. texts_in(first))
    eq(texts_in(kit.COLORS.other), "", "nothing grey")
    near(M.state.fight:snapshot(W.t).actors[actors.of(W.casca).key].dealt, 910, 1e-6, "the meter counts it hers")
    hit(eir, W.goblin, 20, W.goblin.hp - 20, at(900, 500))       -- Eir's spell, an ally from its end
    frame(0.5)
    own_tick(W.goblin, 540, at(650, 300))
    frame()
    eq(has(texts_in(kit.COLORS.ally), "540"), true, "an ally's slam in the ally colour: " .. texts_in(kit.COLORS.ally))
    eq(texts_in(kit.COLORS.other), "", "still nothing grey")
    -- no friend's hit on it in the 3 s before: «Падения и среда», grey as before
    frame(3.5)
    own_tick(W.goblin, 150, at(700, 300))
    frame()
    eq(texts_in(kit.COLORS.other), "150", "a slam nobody caused: grey")
    eq(M.info().errors, 0, "no error caught")
end)

-- The settings window ----------------------------------------------------------------------------------

-- Where the choice of the settings window is: "pages: <page>", "rows: <page> <row>", with the column on a row of the
-- table.
local function choice()
    local view, SW = mod("settings_view"), DD2DM.state.settings_window
    local page, row, col = view.place(DD2DM.state.settings, SW)
    if not SW.inside then return "pages: " .. view.GROUPS[page].id end
    return "rows: " .. view.GROUPS[page].id .. " " .. row .. (col and " " .. col or "")
end

test("F8 opens and closes the settings window, also with the journal off", function()
    world({ settings = { journal = false } })
    local M = load()
    frame()
    frame()
    eq(settings_shown(), false, "closed at the start")
    ui.keys_down[F8] = true
    frame()
    eq(settings_shown(), true, "pressed: open")
    frame()
    eq(settings_shown(), true, "held: still open")
    ui.keys_down[F8] = nil
    frame()
    eq(settings_shown(), true, "released: still open")
    eq(ui.has_text(mod("i18n").t("settings_title")), true, "its title")
    press(F8)
    eq(settings_shown(), false, "pressed again: closed")
    eq(M.state.settings_window.open, false, "closed")

    -- the button in REFramework's menu opens it; the hint in the window closes it
    ui.drawing_ui = true
    frame()
    ui.press("dd2dm_open_settings")
    draw_ui()
    frame()
    eq(settings_shown(), true, "the menu's button opens it")
    ui.press("dd2dm_open_settings")
    draw_ui()
    frame()
    eq(settings_shown(), true, "and leaves it open")
    ui.press("dd2dm_sclose")
    frame()
    frame()
    eq(settings_shown(), false, "a click on Close closes it")
    ui.drawing_ui = false
    frame()

    -- the key comes from the settings
    M.state.settings:set("settings_key", F10)
    press(F8)
    eq(settings_shown(), false, "F8 is no longer the key")
    press(F10)
    eq(settings_shown(), true, "F10 is")
    eq(ui.has_text("F10") and not ui.has_text("F8"), true, "and the hint says so")
    eq(M.info().errors, 0, "no error caught")
end)

-- imgui's order of its windows, the one in front last, by its rules: a new one goes before all others when it has
-- NoBringToFrontOnFocus, else after them; a click brings forward only one without that flag. REFramework's menu is
-- there first. -> the list, stop()
local function window_order()
    local list, seen, begin = { "menu" }, {}, imgui.begin_window
    imgui.begin_window = function(name, open, flags)
        if not seen[name] then
            seen[name] = true
            table.insert(list, (flags & 8192) ~= 0 and 1 or #list + 1, name)
        end
        eq(flags & 8192, 8192, name .. " stays where it is when it is clicked")
        return begin(name, open, flags)
    end
    return list, function() imgui.begin_window = begin end
end

test("for the mouse the settings window lies over the meter, and REFramework's menu over both", function()
    for _, first in ipairs({ "the meter", "the settings" }) do
        world()
        local order, stop = window_order()
        local M = load()
        frame()
        if first == "the settings" then press(F8) press(F8) end
        fight(strike)
        ui.drawing_ui = true
        press(F8)
        eq(settings_shown() and overlay_shown(), true, "both are there")
        press(F8)
        stop()
        local at = {}
        for i, name in ipairs(order) do at[name] = i end
        eq(at[OVERLAY_WINDOW] < at[SETTINGS_WINDOW] and at[SETTINGS_WINDOW] < at.menu, true,
            first .. " first: " .. table.concat(order, " < "))
        eq(M.info().errors, 0, "no error caught")
    end
    -- introduced once: a closed window is not begun again
    frame()
    eq(settings_shown(), false, "closed: not begun")
end)

test("the settings window is drawn after the meter, on which it lies in the game's look", function()
    world()
    load()
    frame()
    fight(strike)
    local order = {}
    for _, part in ipairs({ "overlay", "settings_window" }) do
        local UI = mod("ui/" .. part)
        local draw = UI.draw
        UI.draw = function(...)
            order[#order + 1] = part
            return draw(...)
        end
    end
    ui.keys_down[F8] = true
    frame()
    eq(table.concat(order, " "), "overlay settings_window", "the order of the drawing")
end)

test("the settings window opens at its pages at once, wherever it was when it closed", function()
    world()
    local M = load()
    local SW = M.state.settings_window
    frame()
    press(F8)
    for _ = 1, 3 do press(DOWN) end
    press(ENTER)
    press(DOWN)
    for _ = 1, 20 do frame() end
    eq(SW.motion.p, 1, "among the rows")
    local x = SW.motion.strip.x0
    press(F8)
    ui.keys_down[F8] = true
    frame()
    eq(SW.motion.p, 0, "opened again: the pages, no way to go")
    eq(SW.motion.strip.x0 .. " " .. SW.motion.strip.y0, "64 " .. 104 + 3 * 48, "the strip under the page it was left on")
    eq(x, 64, "(the rows' strip begins there too)")
end)

test("a load builds the settings window's model anew: the older one may be of another shape", function()
    world()
    load()
    frame()
    press(F8)
    local old = DD2DM.state.settings_window
    eq(old.model ~= nil, true, "open, with a model")
    old.model = { title = "old", groups = {} }
    old.dirty = false
    for name in pairs(package.loaded) do
        if name:find("^DD2DamageMeter/") then package.loaded[name] = nil end
    end
    local M = load()
    local SW = M.state.settings_window
    eq(SW, old, "the same state"); eq(SW.model, nil, "without the older load's model")
    frame()
    eq(SW.open and settings_shown(), true, "it is still open"); eq(#SW.model.pages, 7, "with its own model")
    eq(M.info().errors, 0, "no error caught: " .. tostring(M.info().last_error))
end)

test("the settings window and the journal never open together", function()
    world()
    local M = load()
    frame()
    fight(strike)
    press(F7)
    eq(journal_shown(), true, "the journal")
    press(F8)
    eq(settings_shown(), true, "F8: the settings window")
    eq(journal_shown(), false, "the journal closed")
    eq(M.info().journal, false, "closed")
    press(F7)
    eq(journal_shown(), true, "F7: the journal")
    eq(settings_shown(), false, "the settings window closed")
    eq(M.state.settings_window.open, false, "closed")
    -- the menu's button too
    ui.drawing_ui = true
    frame()
    ui.press("dd2dm_open_settings")
    draw_ui()
    frame()
    eq(settings_shown(), true, "the menu's button opens it")
    eq(M.info().journal, false, "and closes the journal")
    eq(M.info().errors, 0, "no error caught")
end)

test("the meter is shown while the settings window is open; the hidden state comes back after", function()
    world({ settings = { summary_autohide = 5 } })
    local M = load()
    frame()
    -- no fight: the meter shows nothing, the window or not
    press(F8)
    eq(settings_shown(), true, "the settings window")
    eq(overlay_shown(), false, "no fight: no meter")
    press(F8)
    fight(strike)
    eq(overlay_shown(), true, "the summary")
    press(F6)
    eq(overlay_shown(), false, "hidden by the toggle key")
    press(F8)
    eq(overlay_shown(), true, "the settings window shows it")
    eq(M.state.hidden, true, "the hidden state is kept")
    frame(10)
    eq(overlay_shown(), true, "and stays")
    press(F8)
    eq(overlay_shown(), false, "closed: hidden again")

    -- shown, it does not hide itself while the window is open; its auto-hide counts from the closing
    press(F6)
    eq(overlay_shown(), true, "shown again")
    press(F8)
    frame(10)
    eq(overlay_shown(), true, "10 s with the window open: still there")
    press(F8)
    eq(overlay_shown(), true, "closed: the summary")
    frame(4.8)
    eq(overlay_shown(), true, "its auto-hide counts from the closing")
    frame(0.3)
    eq(overlay_shown(), false, "and hides it 5 s after")
    eq(M.state.hidden, true, "hidden")

    -- a fight: the live window, hidden or not
    press(F8)
    W.mode = 2
    frame()
    strike()
    frame(0.2)
    eq(M.state.mode, "live", "fighting")
    press(F6)
    eq(M.state.hidden, true, "hidden by the key")
    eq(overlay_shown(), true, "the live window still shows")
    eq(M.state.live_model ~= nil, true, "and is built")
    press(F8)
    eq(overlay_shown(), false, "closed: hidden again")
    eq(M.info().errors, 0, "no error caught")
end)

-- Meter opens in a fight (meter_in_fight) off: a fight does not show the meter; F6 shows it until the next fight.

-- Battle music and a blow in it: a fight is open, and will be kept.
local function fight_open()
    W.mode = 2
    frame()
    strike()
    frame(0.2)
end

test("Meter opens in a fight off: each fight starts hidden, F6 shows it until the next one", function()
    world({ settings = { meter_in_fight = false } }) -- of a version without the summary's switch: that is off too
    local M = load()
    frame()
    fight_open()
    eq(M.state.mode, "live", "the window goes to its fight mode")
    eq(M.state.hidden, true, "hidden")
    eq(overlay_shown(), false, "the fight does not show the meter")
    press(F6)
    eq(overlay_shown(), true, "F6 shows the live window")
    press(F6)
    eq(overlay_shown(), false, "and hides it again")
    end_battle()
    eq(M.info().history, 1, "the fight is kept: its data were collected")
    eq(M.state.mode, "summary", "the summary")
    eq(overlay_shown(), false, "it stays hidden")
    frame(600)
    eq(overlay_shown(), false, "and does not come by itself")
    press(F6)
    eq(overlay_shown(), true, "F6 shows the summary")
    -- the next fight starts hidden again; the summary of a fight F6 showed stays shown
    fight_open()
    eq(overlay_shown(), false, "the next fight starts hidden again")
    press(F6)
    eq(overlay_shown(), true, "F6 shows it")
    end_battle()
    eq(M.info().history, 2, "kept")
    eq(overlay_shown(), true, "its summary stays as F6 left it")
    -- the journal as before
    press(F7)
    eq(M.info().journal, true, "the journal opens")
    eq(journal_shown(), true, "and is drawn")
    press(F7)
    eq(M.info().journal, false, "and closes")
    fight_open()
    eq(overlay_shown(), false, "the fight after it starts hidden again")
    eq(M.info().errors, 0, "no error caught")
end)

test("Meter opens in a fight off: the auto-hide, the × and a fight not kept never show the meter by themselves",
    function()
    world({ settings = { meter_in_fight = false, summary_autohide = 5 } })
    local M = load()
    frame()
    fight(strike)
    eq(M.info().history, 1, "kept")
    eq(overlay_shown(), false, "the summary hidden")
    -- battle music with no blow: not kept, the window goes back to what it was: hidden
    fight()
    eq(M.info().history, 1, "not kept")
    eq(M.state.mode, "summary", "the summary's mode again")
    eq(overlay_shown(), false, "still hidden")
    frame(10)
    eq(overlay_shown(), false, "and stays so")
    -- shown by F6, the summary hides itself after 5 s, and stays hidden
    press(F6)
    eq(overlay_shown(), true, "F6 shows it")
    frame(5.1)
    eq(overlay_shown(), false, "the auto-hide hides it")
    frame(60)
    eq(overlay_shown(), false, "for good")
    -- shown by F6 before a fight that is not kept: after it, as F6 left it
    press(F6)
    fight()
    eq(M.state.mode, "summary", "the summary's mode again")
    eq(overlay_shown(), true, "what F6 showed before the fight is back")
    -- the × hides the live window F6 showed; the summary after it stays hidden
    fight_open()
    eq(overlay_shown(), false, "hidden at the start")
    press(F6)
    eq(overlay_shown(), true, "F6 shows it")
    ui.drawing_ui = true
    ui.press("hide")
    frame()
    frame()
    eq(overlay_shown(), false, "× hides it")
    ui.drawing_ui = false
    end_battle()
    eq(M.info().history, 2, "kept")
    eq(overlay_shown(), false, "its summary stays hidden")
    frame(10)
    eq(overlay_shown(), false, "and stays so")
    eq(M.info().errors, 0, "no error caught")
end)

test("the meter not in fights any more: hidden as the settings close; in them again, it waits for a fight or F6",
    function()
    world()
    local M = load()
    frame()
    fight(strike)
    eq(overlay_shown(), true, "on: the summary")
    W.mode = 2
    frame()
    eq(overlay_shown(), true, "on: a fight shows the live window")
    -- switched off in the settings window: shown while it is open, hidden once it closes
    window_set("meter_in_fight", false)
    eq(M.state.settings.values.meter_in_fight, false, "switched off")
    eq(M.state.settings.values.summary_after_fight, true, "the summary stays")
    eq(overlay_shown(), true, "the settings window still shows it")
    ui.drawing_ui = false
    press(F8)
    eq(overlay_shown(), false, "closed: hidden")
    -- the fight had no blow: not kept, and the summary it opened over does not come back by itself
    end_battle()
    eq(M.info().history, 1, "not kept")
    eq(M.state.mode, "summary", "the summary's mode again")
    eq(overlay_shown(), false, "still hidden")
    -- switched on again: nothing changes until F6 or the next fight
    window_set("meter_in_fight", true)
    eq(M.state.settings.values.meter_in_fight, true, "switched on")
    ui.drawing_ui = false
    press(F8)
    eq(overlay_shown(), false, "still hidden")
    frame(10)
    eq(overlay_shown(), false, "and stays so")
    fight_open()
    eq(overlay_shown(), true, "the next fight shows it")
    end_battle()
    eq(overlay_shown(), true, "on: its summary")
    -- switched off with the summary shown: that stays, only fights do not show the meter any more
    window_set("meter_in_fight", false)
    ui.drawing_ui = false
    press(F8)
    eq(overlay_shown(), true, "switched off: the summary stays")
    -- hidden by F6 before the settings are open it stays hidden
    press(F6)
    window_set("meter_in_fight", true)
    window_set("meter_in_fight", false)
    ui.drawing_ui = false
    press(F8)
    eq(overlay_shown(), false, "hidden by F6")
    -- with no summaries wanted either it goes
    window_set("meter_in_fight", true)
    ui.drawing_ui = false
    press(F8)
    press(F6)
    window_set("meter_in_fight", false)
    window_set("summary_after_fight", false)
    ui.drawing_ui = false
    press(F8)
    eq(overlay_shown(), false, "by its key alone: hidden")
    press(F6)
    eq(overlay_shown(), true, "F6 shows it")
    eq(M.info().errors, 0, "no error caught")
end)

test("Meter opens in a fight off: the settings window shows the meter while open; a reload keeps it as it was",
    function()
    world({ settings = { meter_in_fight = false } })
    local M = load()
    frame()
    fight_open()
    eq(overlay_shown(), false, "hidden")
    press(F8)
    eq(overlay_shown(), true, "the settings window shows the live window")
    eq(M.state.live_model ~= nil, true, "built")
    press(F8)
    eq(overlay_shown(), false, "closed: hidden again")
    -- a reload of the script in the fight: still hidden, the fight goes on
    M = load()
    frame()
    eq(M.info().fighting, true, "the fight goes on")
    eq(overlay_shown(), false, "still hidden after the reload")
    frame(10)
    eq(overlay_shown(), false, "and stays so")
    press(F6)
    eq(overlay_shown(), true, "F6 shows it")
    -- shown by F6, a reload keeps it shown
    M = load()
    frame()
    eq(overlay_shown(), true, "shown after the reload too")
    end_battle()
    eq(M.info().history, 1, "the fight kept")
    eq(overlay_shown(), true, "its summary, as F6 left it")
    press(F6)
    eq(overlay_shown(), false, "hidden")
    press(F8)
    eq(overlay_shown(), true, "the settings window shows the summary")
    press(F8)
    eq(overlay_shown(), false, "closed: hidden again")
    eq(M.info().errors, 0, "no error caught")
end)

-- What the player does in a fight (`presses` of the toggle key) and whether the window is shown: `after` its end,
-- `later` 6 s later with an auto-hide of 5 s, `asked` 6 s after the key showed it then.
local WINDOW = {
    { meter = true, summary = true, presses = 0, after = true, later = false, asked = false },
    { meter = true, summary = true, presses = 1, after = false, later = false, asked = false }, -- hidden by the key
    { meter = true, summary = true, presses = 2, after = true, later = false, asked = false },  -- and shown again
    { meter = true, summary = false, presses = 0, after = false, later = false, asked = true },
    { meter = true, summary = false, presses = 1, after = false, later = false, asked = true },
    { meter = true, summary = false, presses = 2, after = false, later = false, asked = true },
    { meter = false, summary = true, presses = 0, after = true, later = false, asked = false },
    { meter = false, summary = true, presses = 1, after = true, later = false, asked = false }, -- shown by the key
    { meter = false, summary = true, presses = 2, after = false, later = false, asked = false }, -- and hidden again
    { meter = false, summary = false, presses = 0, after = false, later = false, asked = false },
    { meter = false, summary = false, presses = 1, after = true, later = false, asked = false },
    { meter = false, summary = false, presses = 2, after = false, later = false, asked = false },
}

test("the window after a fight: both switches on and off, the toggle key in the fight, with and without the auto-hide",
    function()
    for _, w in ipairs(WINDOW) do
        for _, hide in ipairs({ 0, 5 }) do
            local what = string.format("meter %s, summary %s, F6 x%d, auto-hide %d: ", tostring(w.meter),
                tostring(w.summary), w.presses, hide)
            world({ settings = { meter_in_fight = w.meter, summary_after_fight = w.summary, summary_autohide = hide } })
            local M = load()
            frame()
            for n = 1, 2 do -- the second fight begins with what the first one left
                fight_open()
                eq(overlay_shown(), w.meter, what .. "the fight begins")
                for _ = 1, w.presses do press(F6) end
                eq(overlay_shown(), w.meter == (w.presses % 2 == 0), what .. "in the fight")
                end_battle()
                eq(M.info().history, n, what .. "kept"); eq(M.state.mode, "summary", what .. "its summary is there")
                eq(overlay_shown(), w.after, what .. "after the fight")
                frame(6)
                local later = w.after
                if hide > 0 then later = w.later end
                eq(overlay_shown(), later, what .. "later")
                if later then press(F6) end
                press(F6)
                eq(overlay_shown(), true, what .. "the key shows the summary")
                frame(6)
                eq(overlay_shown(), hide == 0 or w.asked, what .. "and 6 s after it")
            end
            eq(M.info().errors, 0, what .. "no error caught")
        end
    end
end)

test("Summary after a fight switched off with a meter that does not open in fights: nothing hides", function()
    world({ settings = { meter_in_fight = false, summary_after_fight = true } })
    local M = load()
    frame()
    fight(strike)
    eq(overlay_shown(), true, "its summary")
    window_set("summary_after_fight", false)
    eq(M.state.settings.values.summary_after_fight, false, "switched off")
    ui.drawing_ui = false
    press(F8)
    eq(overlay_shown(), true, "the summary stays")
    -- during battle music: the summary before it is back after it
    M.state.settings:set("summary_after_fight", true)
    W.mode = 2
    frame()
    window_set("summary_after_fight", false)
    ui.drawing_ui = false
    press(F8)
    end_battle()
    eq(M.info().history, 1, "no blow: not kept"); eq(overlay_shown(), true, "the summary from before")
    eq(M.info().errors, 0, "no error caught")
end)

test("Summary after a fight: it opens also when the fight did not open the meter, not when the player hid it",
    function()
    world({ settings = { meter_in_fight = false, summary_after_fight = true, summary_autohide = 5 } })
    local M = load()
    frame()
    fight_open()
    eq(overlay_shown(), false, "the fight does not show the meter")
    end_battle()
    eq(M.info().history, 1, "kept")
    eq(overlay_shown(), true, "its end shows the summary")
    frame(5.1)
    eq(overlay_shown(), false, "which hides itself after its 5 s")
    -- shown and hidden by F6 during the fight: his own choice
    fight_open()
    press(F6)
    press(F6)
    eq(overlay_shown(), false, "F6 hid it")
    end_battle()
    eq(M.info().history, 2, "kept"); eq(overlay_shown(), false, "it stays hidden")
    -- only shown by F6: the summary as ever; the next fight has forgotten the choice
    fight_open()
    press(F6)
    end_battle()
    eq(overlay_shown(), true, "the summary")
    fight_open()
    eq(overlay_shown(), false, "the next fight starts hidden")
    end_battle()
    eq(overlay_shown(), true, "and ends with its summary")
    -- battle music without a blow: no fight, no summary of its own
    press(F6)
    fight()
    eq(M.info().history, 4, "not kept"); eq(overlay_shown(), false, "as it was before")
    eq(M.info().errors, 0, "no error caught")
end)

test("Summary after a fight, the meter in fights: hidden by F6 it stays hidden; by the setting it opens at the end",
    function()
    world({ settings = { summary_after_fight = true } })
    local M = load()
    frame()
    fight_open()
    press(F6)
    end_battle()
    eq(overlay_shown(), false, "F6 hid the meter: no summary")
    -- the meter switched off during a fight, in the settings window: its summary comes all the same
    fight_open()
    eq(overlay_shown(), true, "the next fight shows it")
    window_set("meter_in_fight", false)
    ui.drawing_ui = false
    press(F8)
    eq(overlay_shown(), false, "hidden by the setting")
    end_battle()
    eq(overlay_shown(), true, "its summary")
    -- hidden by F6 first, then the setting: still his own choice
    M.state.settings:set("meter_in_fight", true)
    fight_open()
    press(F6)
    window_set("meter_in_fight", false)
    ui.drawing_ui = false
    press(F8)
    end_battle()
    eq(M.info().history, 3, "kept"); eq(overlay_shown(), false, "hidden")
    eq(M.info().errors, 0, "no error caught")
end)

test("Summary after a fight off: the meter goes with the fight; F6 shows the summary, which no time hides",
    function()
    world({ settings = { summary_after_fight = false, summary_autohide = 5 } })
    local M = load()
    frame()
    fight_open()
    eq(overlay_shown(), true, "the live window as ever")
    end_battle()
    eq(M.info().history, 1, "kept"); eq(M.state.mode, "summary", "its summary is there")
    eq(overlay_shown(), false, "not shown")
    press(F6)
    eq(overlay_shown(), true, "F6 shows it")
    frame(60)
    eq(overlay_shown(), true, "it stays")
    -- music without a blow goes back to what was there
    fight()
    eq(overlay_shown(), true, "the summary F6 showed")
    fight_open()
    eq(overlay_shown(), true, "a fight shows the live window")
    -- switched on during it: its end shows the summary, and the 5 s count again
    window_set("summary_after_fight", true)
    eq(M.state.settings.values.summary_after_fight, true, "switched on")
    ui.drawing_ui = false
    press(F8)
    end_battle()
    eq(overlay_shown(), true, "the summary"); frame(5.1)
    eq(overlay_shown(), false, "5 s later gone")
    press(F6)
    -- switched off with the summary shown: hidden
    window_set("summary_after_fight", false)
    ui.drawing_ui = false
    press(F8)
    eq(overlay_shown(), false, "switched off: hidden")
    eq(M.info().errors, 0, "no error caught")
end)

test("Summary after a fight switched off during battle music: the summary before it does not come back", function()
    world()
    local M = load()
    frame()
    fight(strike)
    eq(overlay_shown(), true, "a summary")
    W.mode = 2
    frame()
    window_set("summary_after_fight", false)
    ui.drawing_ui = false
    press(F8)
    eq(overlay_shown(), true, "the live window stays: the fight goes on")
    end_battle()
    eq(M.info().history, 1, "no blow: not kept")
    eq(overlay_shown(), false, "no summary by itself")
    eq(M.info().errors, 0, "no error caught")
end)

-- "Show Meter", each choice by the two settings it is of.
local SHOWN = { both = { true, true }, fight = { true, false }, after = { false, true }, key = { false, false } }

test("when the meter shows itself, from every choice to every other: what is on the screen as the settings close",
    function()
        for from, was in pairs(SHOWN) do
            for to, now in pairs(SHOWN) do
                for _, during in ipairs({ "a fight", "its summary" }) do
                    local what = from .. " to " .. to .. " in " .. during .. ": "
                    world({ settings = { meter_in_fight = was[1], summary_after_fight = was[2] } })
                    local M = load()
                    frame()
                    fight_open()
                    eq(overlay_shown(), was[1], what .. "the fight")
                    if during == "its summary" then
                        end_battle()
                        eq(overlay_shown(), was[2], what .. "after it")
                    end
                    window_row("when_shown")
                    ui.drawing_ui = true
                    local v = M.state.settings.values
                    -- on to it, the long way round when it is the same
                    for n = 1, 4 do
                        window_click("dd2dm_snext:when_shown")
                        eq(overlay_shown(), true, what .. "the meter is there while the settings are open")
                        if v.meter_in_fight == now[1] and v.summary_after_fight == now[2] then break end
                        eq(n < 4, true, what .. "a choice of the row")
                    end
                    ui.drawing_ui = false
                    press(F8)
                    if during == "a fight" then
                        eq(overlay_shown(), was[1] and now[1], what .. "the live window")
                        end_battle()
                        eq(overlay_shown(), now[2], what .. "the end of the fight")
                    else
                        eq(overlay_shown(), was[2] and (now[2] or not was[1] and not now[1]), what .. "the summary")
                    end
                    fight_open()
                    eq(overlay_shown(), now[1], what .. "the next fight")
                    end_battle()
                    eq(overlay_shown(), now[2], what .. "and its end")
                    eq(M.info().errors, 0, what .. "no error caught")
                end
            end
        end
    end)

test("Summary after a fight: settings of an older version's load, without the key, take the meter's switch", function()
    for _, meter in ipairs({ true, false }) do
        world({ settings = { meter_in_fight = meter } })
        local M = load()
        frame()
        M.state.settings.values.summary_after_fight = nil
        M = load()
        eq(M.state.settings.values.summary_after_fight, meter, "as the meter: " .. tostring(meter))
        frame()
        fight(strike)
        eq(overlay_shown(), meter, "the summary")
        eq(M.info().errors, 0, "no error caught")
    end
end)

test("Meter opens in a fight: settings kept from an older version's load, without the key, count as on", function()
    world()
    local M = load()
    frame()
    -- an update loaded over 1.0.1 in the same Lua state keeps its settings: no such key in them
    M.state.settings.values.meter_in_fight, M.state.settings.values.summary_after_fight = nil, nil
    M = load()
    frame()
    fight_open()
    eq(M.state.hidden, false, "not hidden")
    eq(overlay_shown(), true, "the fight shows the meter, as before")
    end_battle()
    eq(overlay_shown(), true, "and its summary")
    fight_open()
    eq(overlay_shown(), true, "the next fight too")
    eq(M.info().errors, 0, "no error caught")
end)

test("with no fight of this session the settings window shows the last fight of history.json", function()
    world({ settings = { history_file = true } })
    R.json_files[HISTORY_FILE] = saved_fights(2)
    local M = load()
    frame()
    eq(M.info().history, 2, "two fights from the file")
    eq(M.state.mode, "idle", "no summary yet")
    eq(overlay_shown(), false, "nothing shown")
    press(F8)
    eq(overlay_shown(), true, "the settings window shows the last fight's summary")
    eq(M.state.summary_model ~= nil, true, "built for it")
    press(F8)
    eq(overlay_shown(), false, "closed: nothing again")
    eq(M.state.mode, "idle", "the mode it had")
    eq(M.info().errors, 0, "no error caught")
end)

test("a toggle key that is one of the settings window's keys acts only for the window", function()
    world()
    local M = load()
    frame()
    fight(strike)
    M.state.settings:set("toggle_key", DOWN)
    press(F8)
    press(DOWN)
    eq(choice(), "pages: meter", "the window takes Down")
    eq(M.state.hidden, false, "the meter does not hide")
    press(F8)
    press(DOWN)
    eq(M.state.hidden, true, "closed: Down is the toggle key again")
    eq(choice(), "pages: meter", "and leaves the window alone")
    -- the key that closes the window is still the window's in that frame
    press(DOWN)
    M.state.settings:set("toggle_key", BACK)
    press(F8)
    press(BACK)
    eq(settings_shown(), false, "back closes the window"); eq(M.state.hidden, false, "and hides no meter")
    press(BACK)
    eq(M.state.hidden, true, "the next press does")
    eq(M.info().errors, 0, "no error caught")
end)

test("the settings window's keys: the pages, the rows of one, back; only while it is open", function()
    world({ settings = { renderer = "imgui" } }) -- the outline is a setting of that look alone
    local M = load()
    local v = M.state.settings.values
    frame()
    press(DOWN)
    eq(choice(), "pages: general", "Down with the window closed: nothing")
    press(F8)
    press(LEFT)
    eq(choice(), "pages: general", "it opens among the pages, on the first")
    press(ENTER)
    eq(choice(), "rows: general scale", "Enter goes in"); eq(v.scale, 1, "and changes nothing")
    press(RIGHT)
    eq(v.scale, 1.05, "Right: scale + 0.05")
    press(LEFT)
    press(LEFT)
    eq(v.scale, 0.95, "Left twice")
    press(ENTER)
    eq(v.scale, 0.95, "Enter: nothing on a number")
    press(UP)
    eq(choice(), "rows: general scale", "Up on the first row stays")
    press(PGDN)
    press(PGUP)
    eq(choice(), "rows: general scale", "PgUp and PgDn turn no page")
    press(BACK)
    eq(choice(), "pages: general", "back to the pages")
    press(DOWN)
    press(RIGHT)
    eq(choice(), "rows: meter when_shown", "Right goes in too")
    eq(v.meter_in_fight and v.summary_after_fight, true, "and changes nothing")
    for _ = 1, 9 do press(DOWN) end
    eq(choice(), "rows: meter outline", "the outline switch, the last one")
    press(ENTER)
    eq(v.outline, false, "Enter: off")
    press(RIGHT)
    eq(v.outline, true, "Right flips it too")
    for _ = 1, 9 do press(UP) end
    -- one row for two settings: both at once
    press(LEFT)
    eq(tostring(v.meter_in_fight) .. " " .. tostring(v.summary_after_fight), "false false", "by the key only")
    press(RIGHT)
    eq(v.meter_in_fight and v.summary_after_fight, true, "and back")
    press(DOWN)
    press(DOWN)
    eq(choice(), "rows: meter backdrop", "the backdrop")
    press(ENTER)
    eq(v.halo, true, "Enter: there"); eq(v.opacity, 0.78, "as dark as it was")
    press(RIGHT)
    eq(v.opacity, 0.83, "Right: darker")
    -- closed: the keys are the game's again; opened again, on the page and the row it had
    press(F8)
    press(DOWN)
    press(RIGHT)
    press(F8)
    eq(choice(), "pages: meter", "opened again among the pages")
    press(ENTER)
    eq(choice(), "rows: meter backdrop", "and in the page on its row")
    press(BACK)
    press(BACK)
    eq(settings_shown(), false, "back from the pages closes it"); eq(M.info().journal, false, "and opens nothing")
    eq(R.json_files[SETTINGS_FILE].halo, true, "the changes are saved")
    eq(M.info().errors, 0, "no error caught")
end)

test("the settings window's table: Left/Right between columns, past a «—»; Enter flips the cell", function()
    world()
    local M = load()
    local v = M.state.settings.values
    frame()
    press(F8)
    press(DOWN)
    press(DOWN)
    press(ENTER)
    eq(choice(), "rows: sections section_enemies 2", "its first row, the summary's switch")
    press(LEFT)
    eq(choice(), "rows: sections section_enemies 2", "Left: no such section in a fight")
    press(ENTER)
    eq(v.summary_enemies, false, "Enter flips the summary's enemies")
    press(DOWN)
    press(RIGHT)
    press(LEFT)
    eq(choice(), "rows: sections section_damage 1", "Left: the fight's switch")
    eq(v.live_damage and v.summary_damage, true, "the arrows flip nothing")
    press(ENTER)
    eq(v.live_damage, false, "Enter flips the fight's damage"); eq(v.summary_damage, true, "not the summary's")
    press(RIGHT)
    press(DOWN)
    eq(choice(), "rows: sections section_taken 1", "the damage taken is only the fight's")
    press(DOWN)
    eq(choice(), "rows: sections section_heal 2", "the healing: the column that was chosen")
    press(ENTER)
    eq(v.summary_heal, false, "the summary's healing"); eq(v.live_heal, true, "not the fight's")
    eq(M.info().errors, 0, "no error caught")
end)

test("the settings window by the mouse: a page, a row, an arrow, a cell, back, close", function()
    world()
    local M = load()
    local v = M.state.settings.values
    frame()
    press(F8)
    ui.drawing_ui = true
    frame()
    -- a click, and time for the columns to be there
    local function click(id)
        ui.press("dd2dm_s" .. id)
        frame()
        eq(#ui.pressed, 0, id .. " was there")
        frame(0.3)
        frame()
    end
    click("page:numbers")
    eq(choice(), "pages: numbers", "a page")
    click("row:enemy_hp_size")
    eq(choice(), "rows: numbers enemy_hp_size", "a row beside the pages: into them, on it")
    click("next:enemy_hp_size")
    eq(v.enemy_hp_size, 1.1, "an arrow")
    click("row:player_numbers")
    eq(choice(), "rows: numbers player_numbers", "a choice is only chosen")
    click("next:player_numbers")
    eq(v.player_numbers, "off", "its arrow")
    click("back")
    click("page:hidden_stats")
    click("page:hidden_stats")
    click("row:hidden_rings")
    eq(v.hidden_rings, false, "a switch flips where it is clicked")
    click("back")
    click("page:numbers")
    click("page:numbers")
    click("back")
    eq(choice(), "pages: numbers", "the hint")
    click("page:sections")
    click("page:sections")
    eq(choice(), "rows: sections section_enemies 2", "the chosen page once more: into it")
    click("row:live_heal")
    eq(v.live_heal, false, "a cell of the table"); eq(choice(), "rows: sections section_heal 1", "and it is chosen")
    click("back")
    click("close")
    eq(settings_shown(), false, "the hint of the pages closes the window")
    eq(M.info().errors, 0, "no error caught")
end)

test("opened from the journal, the settings window's back leads there again, on what was shown", function()
    world()
    local M = load()
    local J = M.state.journal
    frame()
    for _ = 1, 3 do fight(strike) end
    press(F7)
    press(PGDN)
    press(RIGHT)
    press(DOWN)
    local tab, row = J.tab, J.sel[J.tab]
    eq(J.index, 2, "the second fight"); eq(row, 2, "a row of " .. tab)
    press(F8)
    eq(settings_shown() and not journal_shown(), true, "the settings in its place")
    press(ENTER)
    press(BACK)
    eq(settings_shown(), true, "back from the rows: the pages")
    press(BACK)
    eq(journal_shown() and not settings_shown(), true, "back from the pages: the journal")
    eq(J.index .. " " .. J.tab .. " " .. J.sel[J.tab], "2 " .. tab .. " " .. row, "as it was left")
    press(F8)
    press(F8)
    eq(settings_shown() or journal_shown(), false, "the settings key closes it, wherever it came from")
    press(F8)
    press(BACK)
    eq(settings_shown() or journal_shown(), false, "opened by itself: back closes it")
    -- by the button in REFramework's menu, with the journal open: from the journal as well
    press(F7)
    ui.drawing_ui = true
    ui.press("dd2dm_open_settings")
    draw_ui()
    ui.drawing_ui = false
    frame()
    eq(settings_shown() and not journal_shown(), true, "the menu's button")
    press(BACK)
    eq(journal_shown(), true, "leads back too")
    press(F7)
    ui.drawing_ui = true
    ui.press("dd2dm_open_settings")
    draw_ui()
    ui.drawing_ui = false
    frame()
    press(BACK)
    eq(settings_shown() or journal_shown(), false, "pressed without the journal: closed")
    -- the journal switched off in it is not opened again
    press(F7)
    press(F8)
    window_set("journal", false)
    press(BACK)
    press(BACK)
    eq(settings_shown() or journal_shown(), false, "no journal to go back to")
    eq(M.info().errors, 0, "no error caught")
end)

test("a change from the settings window has the side effects of one from the menu", function()
    world()
    local M = load()
    local i18n = mod("i18n")
    frame()
    for _ = 1, 3 do fight(strike) end
    eq(M.info().history, 3, "three fights")
    -- the language: at once, and the journal is rebuilt
    local J = M.state.journal
    J.dirty = false
    window_click("dd2dm_snext:language") -- auto -> en
    window_click("dd2dm_snext:language") -- en -> ru
    eq(i18n.lang(), "ru", "Russian at once")
    eq(J.dirty, true, "the journal will be built again")
    frame()
    eq(ui.has_text("Настройки"), true, "the window itself in Russian, from the next frame")
    -- history_file: written at once
    local seen = watch_history_file()
    window_set("history_file", true)
    eq(#seen.opens, 1, "history.json written in the frame of the click")
    eq(#json_decode(R.files[HISTORY_FILE]), 3, "with the three fights")
    eq(R.json_files[SETTINGS_FILE].history_file, true, "and the settings saved first")
    eq(M.info().errors, 0, "no error caught")
end)

test("the settings window's key wait: the next new key; Esc gives up; another key's code is refused", function()
    world()
    local M = load()
    local Menu = mod("ui/menu")
    local v = M.state.settings.values
    frame()
    press(F8)
    for _ = 1, 6 do press(DOWN) end -- the keys' page, the toggle key first
    press(ENTER)
    -- Enter waits; the Enter still held is not taken
    ui.keys_down[ENTER] = true
    frame()
    eq(Menu.waiting_for(), "toggle_key", "waiting for the toggle key")
    frame()
    eq(ui.has_text(mod("i18n").t("press_a_key")), true, "the row says so")
    eq(v.toggle_key, F6, "the held Enter is not taken")
    ui.keys_down[ENTER] = nil
    frame()
    -- F8 and F7 are the other keys' codes: refused, the wait goes on, F8 does not close the window
    press(F8)
    eq(settings_shown(), true, "F8 while the window waits: still open")
    eq(Menu.capturing(), true, "still waiting")
    eq(v.toggle_key, F6, "F8 not taken")
    press(F7)
    eq(M.info().journal, false, "F7 does not open the journal")
    eq(v.toggle_key, F6, "F7 not taken")
    eq(Menu.capturing(), true, "still waiting")
    -- the window's own keys do nothing while it waits; Down is free, so it is taken
    press(DOWN)
    eq(choice(), "rows: keys toggle_key", "Down while waiting: no move")
    eq(v.toggle_key, DOWN, "Down taken as the toggle key")
    -- Esc gives up
    press(ENTER)
    eq(Menu.capturing(), true, "waiting again")
    press(ESC)
    eq(Menu.capturing(), false, "Esc: the wait is over")
    eq(v.toggle_key, DOWN, "unchanged")
    -- a free key is taken
    press(ENTER)
    eq(Menu.capturing(), true, "waiting")
    press(0x41)
    eq(v.toggle_key, 0x41, "A taken")
    eq(Menu.capturing(), false, "the wait is over")
    eq(ui.has_text("A"), true, "the row shows it")
    press(DOWN)
    eq(choice(), "rows: keys journal_key", "the keys move the choice again")
    -- the settings key itself, from its row
    press(DOWN)
    press(ENTER)
    press(F10)
    eq(v.settings_key, F10, "the settings window's own key")
    eq(settings_shown(), true, "still open: F10 was the key that was chosen")
    press(F10)
    eq(settings_shown(), false, "F10 closes it now")
    eq(M.info().errors, 0, "no error caught")
end)

test("a click in the settings window ends a key wait", function()
    world()
    local M = load()
    local Menu = mod("ui/menu")
    frame()
    window_click("dd2dm_srow:journal_key")
    eq(Menu.waiting_for(), "journal_key", "the window waits")
    -- a click on anything else ends the wait, one on the row or its hint does only that
    ui.press("dd2dm_sback")
    frame()
    eq(Menu.capturing(), false, "Cancel"); eq(choice(), "rows: keys journal_key", "on the same row")
    window_click("dd2dm_srow:journal_key")
    window_click("dd2dm_srow:journal_key")
    eq(Menu.capturing(), false, "the row again")
    window_click("dd2dm_srow:journal_key")
    ui.press("dd2dm_srow:settings_key")
    frame()
    eq(Menu.waiting_for(), "settings_key", "another row: it waits instead")
    window_click("dd2dm_srow:scale")
    eq(Menu.capturing(), false, "another page's row: no wait")
    -- a wait of the menu's button is seen in the window and ends there as its own
    window_row("settings_key")
    ui.press("dd2dm_settings_key")
    draw_ui()
    eq(Menu.waiting_for(), "settings_key", "the menu waits")
    frame()
    eq(ui.has_text(mod("i18n").t("press_a_key")), true, "the row says so")
    ui.press("dd2dm_sback")
    frame()
    eq(Menu.capturing(), false, "Cancel"); eq(settings_shown(), true, "the window stays")
    eq(M.info().errors, 0, "no error caught")
end)

test("window closed: one more key read a frame; open: its model only when something changed", function()
    world()
    local asked = watch_keys()
    local M = load()
    local SettingsView = mod("settings_view")
    local build, built = SettingsView.build, 0
    SettingsView.build = function(...)
        built = built + 1
        return build(...)
    end
    frame()
    fight(strike)
    for vk in pairs(asked) do asked[vk] = nil end
    for _ = 1, 10 do frame() end
    local total = 0
    for _, n in pairs(asked) do total = total + n end
    eq(asked[F8], 10, "the settings key once a frame")
    eq(asked[F6], 10, "as the toggle key"); eq(asked[F7], 10, "and the journal key")
    eq(total, 30, "nothing else")
    eq(built, 0, "no model built")
    eq(settings_shown(), false, "nothing drawn")
    -- the journal off: two
    M.state.settings:set("journal", false)
    frame()
    for vk in pairs(asked) do asked[vk] = nil end
    for _ = 1, 10 do frame() end
    total = 0
    for _, n in pairs(asked) do total = total + n end
    eq(total, 20, "the toggle and the settings key")

    -- open: built once, again after a change, not for a move of the selection
    press(F8)
    for _ = 1, 5 do frame() end
    eq(built, 1, "built once while nothing changes")
    for vk in pairs(mod("ui/settings_window").KEYS) do eq(asked[vk] ~= nil, true, "its key " .. vk .. " is read") end
    press(DOWN)
    press(ENTER)
    press(DOWN)
    eq(built, 1, "a move of the choice, into a page or in it, builds nothing")
    press(RIGHT) -- summary_autohide 0 -> 1
    eq(M.state.settings.values.summary_autohide, 1, "a change")
    eq(built, 2, "builds it again")
    press(LEFT)
    press(LEFT) -- at 0: no step, nothing changed
    eq(built, 3, "only a change builds")
    press(F8)
    for _ = 1, 5 do frame() end
    eq(built, 3, "closed: built no more")
    SettingsView.build = build
    eq(M.info().errors, 0, "no error caught")
end)

test("a settings window that fails to draw is reported and the meter still draws", function()
    world()
    local M = load()
    frame()
    fight(strike)
    local UI = mod("ui/settings_window")
    local draw = UI.draw
    UI.draw = function() return {}, "drawing exploded" end
    press(F8)
    eq(overlay_shown(), true, "the meter still draws")
    eq(M.info().errors > 0, true, "the error is caught and counted")
    UI.draw = draw
    frame()
    eq(settings_shown(), true, "and the window draws again")
end)

test("a key wait ends when REFramework's menu opens or closes", function()
    world()
    local M = load()
    local Menu = mod("ui/menu")
    local i18n = mod("i18n")
    local v = M.state.settings.values
    local INSERT = 0x2D
    frame()
    -- the menu's button waits, the menu closes without a key: the wait is gone, not a prompt in the window
    ui.drawing_ui = true
    frame()
    ui.press("dd2dm_settings_key")
    draw_ui()
    eq(Menu.waiting_for(), "settings_key", "the menu waits")
    ui.drawing_ui = false
    frame()
    eq(Menu.capturing(), false, "closed: the wait is over")
    press(F8)
    eq(settings_shown(), true, "F8 opens the window")
    eq(ui.has_text(i18n.t("press_a_key")), false, "no key prompt in it")
    press(F10)
    eq(v.settings_key, F8, "F10 does not become the settings key")
    window_row("settings_key")
    press(ENTER)
    local key, by = Menu.waiting_for()
    eq(key, "settings_key", "Enter starts a fresh wait"); eq(by, "window", "the window's")
    press(ESC)

    -- a wait started by a click: the Insert that closes the menu does not become the key
    window_click("dd2dm_srow:toggle_key")
    eq(Menu.waiting_for(), "toggle_key", "a click waits")
    ui.keys_down[INSERT] = true
    ui.drawing_ui = false
    frame()
    eq(Menu.capturing(), false, "the menu closed: the wait is over")
    eq(v.toggle_key, F6, "Insert is not the toggle key")
    ui.keys_down[INSERT] = nil
    frame()
    eq(settings_shown(), true, "the window stays open")

    -- a wait started by Enter with the menu closed goes on until a key; opening the menu ends it
    eq(choice(), "rows: keys toggle_key", "the toggle key's row, from the click")
    press(ENTER)
    for _ = 1, 5 do frame() end
    eq(Menu.waiting_for(), "toggle_key", "still waiting after five frames")
    ui.keys_down[INSERT] = true
    ui.drawing_ui = true
    frame()
    eq(Menu.capturing(), false, "the menu opened: the wait is over")
    eq(v.toggle_key, F6, "Insert is not the toggle key")
    ui.keys_down[INSERT] = nil
    frame()
    eq(M.info().errors, 0, "no error caught")
end)

test("the journal key and the settings key act only for the window that has them", function()
    world()
    local M = load()
    frame()
    fight(strike)
    -- the journal key is Down, one of the settings window's keys
    M.state.settings:set("journal_key", DOWN)
    press(F8)
    press(DOWN)
    eq(choice(), "pages: meter", "the window takes Down")
    eq(M.info().journal, false, "the journal does not open")
    eq(settings_shown(), true, "the window stays")
    press(F8)
    press(DOWN)
    eq(M.info().journal, true, "the window closed: Down opens the journal")
    -- the settings key is PgDn, one of the journal's keys
    fight(strike)
    M.state.settings:set("settings_key", PGDN)
    press(PGDN)
    eq(M.state.journal.index, 2, "the journal takes PgDn: the older fight")
    eq(M.state.settings_window.open, false, "the settings window does not open")
    eq(M.info().journal, true, "the journal stays")
    press(DOWN)
    eq(M.info().journal, false, "closed")
    press(PGDN)
    eq(M.state.settings_window.open, true, "the journal closed: PgDn opens the settings window")
    eq(M.info().errors, 0, "no error caught")
end)

test("info names the imgui calls the settings window found missing", function()
    world()
    local M = load()
    eq(type(M.info().settings_missing), "table", "settings_missing")
    eq(#M.info().settings_missing, 0, "nothing before it is drawn")
    frame()
    press(F8)
    eq(#M.info().settings_missing, 0, "nothing missing: " .. T.str(M.info().settings_missing))
    local get = imgui.get_display_size
    imgui.get_display_size = nil
    frame()
    imgui.get_display_size = get
    eq(contains(M.info().settings_missing, "get_display_size"), true, "a missing imgui call is named")
    eq(settings_shown(), true, "and the window still draws")
    eq(M.info().errors, 0, "no error caught")
end)

test("a settings window that cannot begin leaves its place and size to no other window", function()
    world()
    local M = load()
    frame()
    fight(strike)
    local begin = imgui.begin_window
    press(F8)
    ui.next_pos, ui.next_size = nil, nil
    imgui.begin_window = function(name, ...)
        if name == SETTINGS_WINDOW then error("no window") end
        return begin(name, ...)
    end
    frame()
    imgui.begin_window = begin
    eq(ui.next_size, nil, "the next window gets no size of the settings window's")
    eq(ui.next_pos, nil, "nor its place")
    eq(M.info().errors > 0, true, "the failure is caught")
    eq(ui.balanced(), true, "balanced")
end)

-- The game's pause ---------------------------------------------------------------------------------------

-- app.PauseManager as read in game: isPausedAny() is true while a menu of the game is open (W.paused). Gives
-- the manager.
local function pause_manager()
    W.paused = false
    R.method("app.PauseManager", "isPausedAny", function() return W.paused end)
    local manager = R.object("app.PauseManager")
    R.singleton("app.PauseManager", manager)
    return manager
end

-- The game calls made on any of `objects` from now on: a function that counts them.
local function calls_on(objects)
    local set = {}
    for _, o in ipairs(objects) do set[o] = true end
    local from = #R.calls
    return function()
        local n = 0
        for i = from + 1, #R.calls do
            if set[R.calls[i].this] then n = n + 1 end
        end
        return n
    end
end

test("paused in a menu: no meter, no enemy or boss numbers, no damage numbers; all back when it closes", function()
    numbers_world()
    bars_scene()
    pause_manager()
    local M = load()
    gauge(W.goblin)
    local griffin = char("ch250000_00", { name = "Griffin", hostile = true, hp = 40000, max_hp = 90000 })
    boss_bar(griffin)
    local first = mod("ui/kit").actor_color("pawn", 5, 1)
    W.mode = 2
    frame()
    hit(W.casca, W.goblin, 10, W.goblin.hp - 10, at(800, 500))
    frame()
    eq(overlay_shown(), true, "the live meter")
    eq(numbers(), "3 043 / 3 700 · 82%|40 000 / 90 000 · 44%", "the enemy and the boss numbers")
    eq(texts_in(first), "10", "the damage number")
    -- the map opens
    W.paused = true
    frame()
    eq(overlay_shown(), false, "no meter")
    eq(numbers(), "", "no enemy or boss numbers")
    eq(texts_in(first), "", "no damage number")
    eq(#M.state.numbers.items, 0, "the numbers live are forgotten")
    -- nothing of the bars or of their characters' HP is read
    local bars_before = bar_reads()
    local on_them = calls_on({ W.goblin, W.goblin.hc, griffin, griffin.hc, griffin.go })
    for _ = 1, 5 do frame(0.5) end
    eq(bar_reads(), bars_before, "no bar read")
    eq(on_them(), 0, "nor the HP of their characters")
    eq(overlay_shown(), false, "still no meter")
    -- a hit meanwhile: counted by the fight, its point not read, no number
    local reads = { n = 0 }
    hit(W.casca, W.goblin, 10, W.goblin.hp - 10, counted_at(reads, 800, 500))
    frame()
    eq(reads.n, 0, "no hit point read")
    eq(#M.state.numbers.items, 0, "no number made")
    eq(M.state.fight:snapshot(W.t).actors[mod("game/actors").of(W.casca).key].dealt, 20, "the fight counts it")
    eq(M.state.mode, "live", "the fight goes on")
    -- the menu closes: all back, no stale number; the next hit makes one
    W.paused = false
    frame()
    eq(overlay_shown(), true, "the meter back")
    eq(numbers(), "3 033 / 3 700 · 82%|40 000 / 90 000 · 44%", "the enemy and the boss numbers back")
    eq(texts_in(first), "", "no stale damage number")
    hit(W.casca, W.goblin, 10, W.goblin.hp - 10, at(800, 500))
    frame()
    eq(texts_in(first), "10", "a new damage number")
    eq(M.info().errors, 0, "no error caught")
end)

test("in the game's menus F7 and F8 open nothing", function()
    world()
    pause_manager()
    local M = load()
    frame()
    fight(strike)
    W.paused = true
    frame()
    eq(overlay_shown(), false, "paused: no summary")
    press(F7)
    eq(M.info().journal, false, "F7: no journal"); eq(journal_shown(), false, "nothing drawn")
    press(F8)
    eq(M.state.settings_window.open, false, "F8: no settings window"); eq(settings_shown(), false, "nothing drawn")
    -- a key pressed in the menu and still held after it is no press
    ui.keys_down[F7] = true
    frame()
    W.paused = false
    frame()
    eq(M.info().journal, false, "held over the menu's end: nothing")
    ui.keys_down[F7] = nil
    frame()
    eq(overlay_shown(), true, "the pause over: the summary")
    press(F7)
    eq(journal_shown(), true, "the next press opens it")
    eq(M.info().errors, 0, "no error caught")
end)

test("a journal open as a menu of the game comes up waits unseen, takes no keys, and is back after it", function()
    world()
    pause_manager()
    local M = load()
    frame()
    fight(strike)
    fight(strike)
    press(F7)
    press(RIGHT)
    press(DOWN)
    local J = M.state.journal
    eq(J.tab, "skills", "on Skills"); eq(J.sel.skills, 2, "with a member chosen")
    W.paused = true
    frame()
    eq(journal_shown(), false, "not drawn"); eq(overlay_shown(), false, "nor the meter in its place")
    for _, vk in ipairs({ LEFT, RIGHT, UP, DOWN, PGUP, PGDN }) do press(vk) end
    press(F7)
    eq(J.tab, "skills", "its keys do nothing"); eq(J.index, 1, "the same fight"); eq(J.sel.skills, 2, "the same row")
    -- the menu closes with a key of the journal held
    ui.keys_down[RIGHT] = true
    frame()
    W.paused = false
    frame()
    eq(journal_shown(), true, "back"); eq(J.tab, "skills", "the key held is no press")
    ui.keys_down[RIGHT] = nil
    frame()
    press(RIGHT)
    eq(J.tab, "defense", "the next one is")
    press(F7)
    eq(journal_shown(), false, "F7 closes it"); eq(overlay_shown(), true, "the summary")
    eq(M.info().errors, 0, "no error caught")
end)

test("a settings window open as a menu of the game comes up waits unseen and is back after it", function()
    world()
    pause_manager()
    local M = load()
    local Menu = mod("ui/menu")
    frame()
    fight(strike)
    window_click("dd2dm_srow:toggle_key")
    eq(Menu.waiting_for(), "toggle_key", "it waits for a key")
    W.paused = true
    frame()
    eq(settings_shown(), false, "not drawn"); eq(overlay_shown(), false, "nor the meter beside it")
    eq(Menu.capturing(), false, "the wait for a key is over")
    press(F9)
    press(DOWN)
    press(F8)
    eq(M.state.settings.values.toggle_key, F6, "no key taken"); eq(choice(), "rows: keys toggle_key", "no row moved")
    W.paused = false
    frame()
    eq(settings_shown() and overlay_shown(), true, "both back")
    press(DOWN)
    eq(choice(), "rows: keys journal_key", "Down: the next row")
    press(F8)
    eq(settings_shown(), false, "F8 closes it")
    -- the button of REFramework's menu, pressed in a menu of the game: the window comes after it
    W.paused = true
    frame()
    ui.press("dd2dm_open_settings")
    draw_ui()
    frame()
    eq(settings_shown(), false, "not over the menu")
    W.paused = false
    frame()
    eq(settings_shown(), true, "after it")
    eq(M.info().errors, 0, "no error caught")
end)

test("a pause keeps the shown or hidden state; the summary's auto-hide counts from its end", function()
    world({ settings = { summary_autohide = 5 } })
    pause_manager()
    local M = load()
    frame()
    fight(strike)
    eq(overlay_shown(), true, "the summary")
    -- 20 s in the map: the summary does not hide itself meanwhile
    W.paused = true
    frame()
    frame(20)
    eq(M.state.hidden, false, "not hidden")
    W.paused = false
    frame()
    eq(overlay_shown(), true, "the summary back")
    frame(4.8)
    eq(overlay_shown(), true, "its auto-hide counts from the pause's end")
    frame(0.3)
    eq(overlay_shown(), false, "and hides it 5 s after")
    -- hidden: hidden after a pause too
    W.paused = true
    frame()
    W.paused = false
    frame()
    eq(overlay_shown(), false, "still hidden")
    -- a fight hidden with the toggle key: hidden after a pause, shown with the key
    W.mode = 2
    frame()
    strike()
    frame(0.2)
    press(F6)
    eq(M.state.hidden, true, "hidden by the key")
    W.paused = true
    frame()
    W.paused = false
    frame()
    eq(overlay_shown(), false, "still hidden after the pause")
    press(F6)
    eq(overlay_shown(), true, "the key shows it")
    W.paused = true
    frame()
    eq(M.state.hidden, false, "the pause hides it, the hidden state stays")
    W.paused = false
    frame()
    eq(overlay_shown(), true, "shown after the pause")
    eq(M.info().errors, 0, "no error caught")
end)

test("a PauseManager that is missing, raises or gives no answer counts as not paused", function()
    numbers_world()
    bars_scene()
    local M = load()
    gauge(W.goblin)
    local first = mod("ui/kit").actor_color("pawn", 5, 1)
    local function all_drawn(what)
        hit(W.casca, W.goblin, 10, W.goblin.hp - 10, at(800, 500))
        frame()
        eq(overlay_shown(), true, what .. ": the meter")
        eq(numbers() ~= "", true, what .. ": the enemy numbers")
        eq(texts_in(first) ~= "", true, what .. ": the damage numbers")
        frame(1)
    end
    W.mode = 2
    frame()
    all_drawn("no PauseManager")
    local manager = pause_manager()
    W.paused = true
    manager.poison = true
    all_drawn("its call raises")
    manager.poison = false
    for _, odd in ipairs({ 1, "true" }) do
        W.paused = odd
        all_drawn("an answer of " .. tostring(odd))
    end
    W.paused = nil
    all_drawn("no answer")
    local lookup = sdk.get_managed_singleton
    sdk.get_managed_singleton = function(name)
        if name == "app.PauseManager" then error("no singleton") end
        return lookup(name)
    end
    all_drawn("its lookup raises")
    sdk.get_managed_singleton = lookup
    W.paused = true
    frame()
    eq(overlay_shown(), false, "it answers again: paused")
    eq(M.info().errors, 0, "no error caught")
end)

test("the pause costs one game call a frame, the journal open or not", function()
    world()
    pause_manager()
    local lookups = 0
    local lookup = sdk.get_managed_singleton
    sdk.get_managed_singleton = function(name)
        if name == "app.PauseManager" then lookups = lookups + 1 end
        return lookup(name)
    end
    local M = load()
    frame()
    fight(strike)
    local function reads() return #R.calls_of("isPausedAny") end
    local at_start, looked = reads(), lookups
    for _ = 1, 10 do frame() end
    eq(reads() - at_start, 10, "one isPausedAny a frame")
    eq(lookups - looked, 10, "the manager looked up by name each frame, not kept")
    W.paused = true
    at_start, looked = reads(), lookups
    for _ = 1, 10 do frame() end
    eq(reads() - at_start, 10, "paused: the same")
    eq(lookups - looked, 10, "paused: looked up each frame")
    W.paused = false
    frame()
    -- the journal open: read as well (a pause stops the debug collector, the journal open or not)
    press(F7)
    eq(M.info().journal, true, "the journal is open")
    at_start, looked = reads(), lookups
    for _ = 1, 5 do frame() end
    eq(reads() - at_start, 5, "the journal open: one isPausedAny a frame")
    eq(lookups - looked, 5, "the journal open: looked up each frame")
    press(F7)
    eq(M.info().errors, 0, "no error caught")
end)

-- The status buildup bars ---------------------------------------------------------------------------------

local STATUS_ENUM = "app.StatusConditionDef.StatusConditionEnum"

-- The boss bar's boss, its statuses building: statuses = { { id, value, max } } (a test changes value), a status set
-- off with active = true, remain (frames left) and frames (its param's ActiveTimerMaxFrame); every object of its
-- status controller in c.status_objects, for calls_on.
local LEAN, BLOWN = "getDmgReactionLeanPoint(System.Int32)", "getDmgReactionBlownPoint(System.Int32)"
local THRESHOLD = "getNextThreshold(System.Boolean, System.Int32)"

local function building_boss(statuses, poise)
    R.enum(STATUS_ENUM, { Poison = 1, Faint = 3, FireSpread = 5 })
    local c = char("ch250000_00", { name = "Griffin", hostile = true, hp = 40000, max_hp = 90000, chara_id = 1303 })
    -- its hit controller's poise: poise = { lean, blown } its points, Fimbul's thresholds 65 000 and 195 000
    if poise then
        c.hc.methods[LEAN] = function() return poise.lean end
        c.hc.methods[BLOWN] = function() return poise.blown end
        c.hc.methods[THRESHOLD] = function(_, blown) return blown and 195000 or 65000 end
    end
    local objects, infos = {}, {}
    for i, o in ipairs(statuses) do
        local param = R.object("app.StatusConditionActionParam", { EnduranceMax = o.max,
            ActiveTimerMaxFrame = o.frames })
        local res = R.object("app.StatusConditionParamRes", { _ActionParamList = R.list({ param }) })
        infos[i] = R.object("app.StatusConditionInfo", {}, {
            get_StatusConditionId = function() return o.id end,
            getEnduranceValue = function() return o.value end,
            get_ParamRes = function() return res end,
            get_IsActive = function() return o.active == true end,
            get_ActiveRemainTime = function() return o.remain or -1 end,
        })
        for _, obj in ipairs({ infos[i], res, param }) do objects[#objects + 1] = obj end
    end
    local list = R.list(infos)
    local ctrl = R.object("app.StatusConditionCtrl", { StatusConditionInfoList = list })
    objects[#objects + 1], objects[#objects + 1] = ctrl, list
    c.methods.get_StatusConditionCtrl = function() return ctrl end
    c.status_objects = objects
    return c
end

-- The buildup rows drawn this frame: the texts on the background list under the boss bar (FULL HD: x 564 to 1340,
-- under y 113), each SceneText's own copy, a row's joined by " ", the rows by " | "; "" without one.
local function buildup_text()
    local st = mod("ui/scene_text").COLORS
    local rows, y = {}, nil
    for _, c in ipairs(ui.calls_of("add_text")) do
        if c.layer == "background" and c.x >= 564 and c.x <= 1340 and c.y > 113 and c.col ~= st.shadow
                and c.col ~= st.outline then
            if c.y ~= y then
                rows[#rows + 1] = c.text
                y = c.y
            else
                rows[#rows] = rows[#rows] .. " " .. c.text
            end
        end
    end
    return table.concat(rows, " | ")
end

-- The rows read: each read asks every status's value once.
local function buildup_reads(statuses)
    return #R.calls_of("getEnduranceValue") / statuses
end

-- The poise calls made so far.
local function poise_reads()
    return #R.calls_of(LEAN) + #R.calls_of(BLOWN) + #R.calls_of(THRESHOLD)
end

test("the poise rows: stagger and knock-down from the boss bar's TargetHitCtrl, over the status rows", function()
    world({ settings = { enemy_info = "full" } })
    bars_scene()
    local M = load()
    local poise = { lean = 41841, blown = 41841 }
    local griffin = building_boss({ { id = 3, value = 313, max = 1400 } }, poise)
    local b = boss_bar(griffin)
    frame()
    eq(buildup_text(), "Stagger 41 841 / 65 000 | Knock down 41 841 / 195 000 | Unconscious 313 / 1 400",
        "the poise first, then the statuses")
    poise.lean, poise.blown = 42841, 42841
    frame(0.15)
    eq(buildup_text(), "Stagger 42 841 / 65 000 · ≈ 23 hits | Knock down 42 841 / 195 000 | Unconscious 313 / 1 400",
        "a rise of 1 000 on both: the stagger ceil(22 159 / 1 000), the knock-down no estimate")
    poise.lean, poise.blown = 0, 0
    frame(0.15)
    eq(buildup_text(), "Unconscious 313 / 1 400", "staggered and reset: the poise rows gone")
    -- no boss bar: nothing of it read
    b.drawn = false
    local reads = poise_reads()
    for _ = 1, 5 do frame(0.2) end
    eq(poise_reads(), reads, "the bar gone: nothing read")
    eq(M.info().errors, 0, "no error caught")
end)

test("the buildup bars: under the boss bar while it is drawn, from the frame's one boss read, 10 reads a second",
    function()
    world({ settings = { enemy_info = "full" } })
    bars_scene()
    local M = load()
    local faint = { id = 3, value = 313, max = 1400 }
    local griffin = building_boss({ faint, { id = 5, value = 0, max = 5000 } })
    local b = boss_bar(griffin)
    frame()
    eq(buildup_text(), "Unconscious 313 / 1 400", "the status building, under the bar; the burning at 0 has no row")
    -- one boss read a frame for the HP numbers, the plate and the buildup bars together
    local sizes = #R.calls_of("get_Size")
    frame()
    eq(#R.calls_of("get_Size") - sizes, 1, "the boss bar's size read once")
    -- at most 10 reads a second, the last answer drawn in between
    local reads = buildup_reads(2)
    for _ = 1, 50 do frame(0.02) end
    local n = buildup_reads(2) - reads
    eq(n >= 8 and n <= 10, true, "a second of 50 frames: " .. n .. " reads")
    eq(buildup_text(), "Unconscious 313 / 1 400", "drawn every frame")
    -- the party's hits raise it: the hits left from the rises
    for _, v in ipairs({ 413, 513 }) do
        faint.value = v
        frame(0.15)
    end
    eq(buildup_text(), "Unconscious 513 / 1 400 · ≈ 9 hits", "two rises of 100: ceil(887 / 100)")
    -- the bar gone: nothing read, nothing drawn
    b.drawn = false
    reads = buildup_reads(2)
    for _ = 1, 5 do frame(0.2) end
    eq(buildup_reads(2), reads, "the bar gone: nothing read")
    eq(buildup_text(), "", "nor drawn")
    eq(M.info().errors, 0, "no error caught")
    eq(#M.info().buildup_bars_missing, 0, "no imgui call missing")
end)

test("a status set off drains every frame, between the reads: the frame's t reaches the buildup bars", function()
    world({ settings = { enemy_info = "full" } })
    bars_scene()
    local M = load()
    -- Faint set off: 420.6 frames (7.01 s) left of its 480
    boss_bar(building_boss({ { id = 3, value = 0, max = 1400, active = true, remain = 420.6, frames = 480 } }))
    frame()
    eq(buildup_text(), "Unconscious 8 s left", "read: 7.01 s, 8 whole seconds rounded up")
    local reads = buildup_reads(1)
    frame(0.05)
    eq(buildup_reads(1), reads, "0.05 s later: not read again")
    eq(buildup_text(), "Unconscious 7 s left", "but drawn at the frame's t: 6.96 s")
    eq(M.info().errors, 0, "no error caught")
end)

test("nothing is read for the buildup bars while paused, with the journal open, or with the setting off", function()
    -- the HP numbers, the plate and the player's numbers off: the buildup bars alone want the game's bars
    world({ settings = { enemy_hp_numbers = "off", boss_hp_numbers = "off", enemy_plate = false,
        player_numbers = false, enemy_info = "full" } })
    bars_scene()
    pause_manager()
    local M = load()
    local griffin = building_boss({ { id = 3, value = 313, max = 1400 } }, { lean = 0, blown = 0 })
    boss_bar(griffin)
    frame()
    eq(buildup_text(), "Unconscious 313 / 1 400", "on: shown")
    eq(poise_reads() > 0, true, "the poise read too")
    local function none(what)
        local before, on_them, poised = bar_reads(), calls_on(griffin.status_objects), poise_reads()
        for _ = 1, 5 do frame(0.5) end
        eq(on_them(), 0, what .. ": nothing of the boss's statuses read")
        eq(poise_reads(), poised, what .. ": nor its poise")
        eq(bar_reads(), before, what .. ": nor the boss bar")
        eq(buildup_text(), "", what .. ": nothing drawn")
    end
    W.paused = true
    none("paused")
    W.paused = false
    frame()
    eq(buildup_text(), "Unconscious 313 / 1 400", "the pause over: back")
    press(F7)
    eq(M.info().journal, true, "the journal is open")
    none("the journal open")
    press(F7)
    eq(buildup_text(), "Unconscious 313 / 1 400", "closed: back")
    -- switched off: the bars found forgotten, the boss bar read no more
    window_set("buildup_bars", false)
    eq(M.state.settings.values.buildup_bars, false, "off")
    eq(mod("game/gauges").count(), 0, "the bars found forgotten")
    press(F8)
    ui.drawing_ui = false
    none("off")
    window_set("buildup_bars", true)
    press(F8)
    ui.drawing_ui = false
    eq(buildup_text(), "Unconscious 313 / 1 400", "on again: read and drawn")
    eq(M.info().errors, 0, "no error caught")
end)

-- The player's own numbers ---------------------------------------------------------------------------------

-- The player's HUD (ui020901) as read in game: its GUI's view holds PNL_Playergauge/PNL_All, under it PNL_Sp
-- and PNL_Hp. Each holds its bar's fill (PNL_Hp/PNL_Line/PNL_Mline/s9g_Line, 469.7 × 6 at 60 % HP;
-- PNL_Sp/PNL_Spline/PNL_Mspline/rec_Line, 710.6 × 2), then its full-length background, the one the numbers go by:
-- PNL_Hp/PNL_Hpbg/PNL_Mhpbg/s9g_Base (669.8, 1010, 780 × 7 in GUI space) and
-- PNL_Sp/PNL_Spbg/PNL_Mspbg/s9g_Base (669.8, 1026.6, 780 × 6). Drawn unless o.drawn is false (h.drawn changes it
-- later). Its view's get_ColorScale gives h.scale, (1, 1, 1, 1) as in play. The player's get_Hit and
-- get_StaminaManager give h.hc and h.sm, which answer with h.v's numbers (a test changes them). h.lines: the view and
-- its elements; h.numbers: h.hc and h.sm (for calls_on).
local function player_hud(o)
    o = o or {}
    local h = { drawn = o.drawn ~= false, lines = {}, scale = { x = 1, y = 1, z = 1, w = 1 } }
    h.v = { hp = 3030.84, hp_max = 3030.84, hp_full = 3100, sp = 1202, sp_max = 1300, sp_full = 1300 }
    local function el(name, children, pos, size)
        local e = R.object("via.gui.Control", {}, {
            get_Name = function() return name end,
            get_Child = function() return children and children[1] end,
            get_GlobalPosition = function() return pos and { x = pos[1], y = pos[2], z = 0 } end,
            get_Size = function() return size and { w = size[1], h = size[2] } end,
        })
        for i, child in ipairs(children or {}) do
            local nxt = children[i + 1]
            child.methods.get_Next = function() return nxt end
        end
        h.lines[#h.lines + 1] = e
        return e
    end
    local hp = el("PNL_Hp", {
        el("PNL_Line", { el("PNL_Mline", { el("s9g_Line", nil, { 669.8, 1013.5 }, { 469.7, 6 }) }) }),
        el("PNL_Hpbg", { el("PNL_Mhpbg", { el("s9g_Base", nil, { 669.8, 1010 }, { 780, 7 }) }) }),
    })
    local sp = el("PNL_Sp", {
        el("PNL_Spline", { el("PNL_Mspline", { el("rec_Line", nil, { 669.8, 1028.6 }, { 710.6, 2 }) }) }),
        el("PNL_Spbg", { el("PNL_Mspbg", { el("s9g_Base", nil, { 669.8, 1026.6 }, { 780, 6 }) }) }),
    })
    local root = el("PNL_Playergauge", { el("PNL_All", { sp, hp }, { 671.3, 1010 }) })
    h.view = R.object("via.gui.View", {}, {
        get_Child = function() return root end,
        get_ColorScale = function() return h.scale end,
    })
    h.lines[#h.lines + 1] = h.view
    h.go = R.object("via.GameObject", {}, {
        get_Name = function() return "ui020901" end,
        get_DrawSelf = function() return h.drawn end,
    })
    h.gui = R.object("via.gui.GUI", {}, {
        get_GameObject = function() return h.go end,
        get_View = function() return h.view end,
    })
    W.guis[#W.guis + 1] = h.gui
    h.hc = R.object(HC, {}, {
        get_Hp = function() return h.v.hp end,
        get_ReducedMaxHp = function() return h.v.hp_max end,
        get_OriginalMaxHp = function() return h.v.hp_full end,
    })
    h.sm = R.object("app.StaminaManager", {}, {
        get_RemainingAmount = function() return h.v.sp end,
        get_ReducedMaxValue = function() return h.v.sp_max end,
        get_MaxValue = function() return h.v.sp_full end,
    })
    h.numbers = { h.hc, h.sm }
    W.player.methods.get_Hit = function() return h.hc end
    W.player.methods.get_StaminaManager = function() return h.sm end
    return h
end

-- The player's numbers drawn this frame: the texts in the enemy numbers' beige on the background list at the bottom
-- of the screen (under y 900), joined by "|".
local function player_numbers()
    local beige, list = mod("ui/enemy_bars").COLORS.text, {}
    for _, c in ipairs(ui.calls_of("add_text")) do
        if c.layer == "background" and c.col == beige and c.y > 900 then list[#list + 1] = c.text end
    end
    return table.concat(list, "|")
end

test("the player's numbers: HP above its HUD bar, stamina below its bar, from the player; under the windows",
    function()
    world()
    bars_scene()
    local M = load()
    local h = player_hud()
    frame()
    eq(player_numbers(), "3 031 / 3 031 (3 100)|1 202 / 1 300", "the HP with its full max in brackets, the stamina")
    -- on 1920 × 1080, by the bars' full-length backgrounds, not their fills: the HP text's right edge at the HP
    -- bar's right end (669.8 + 780), its bottom 3 px above the bar's top (1010); the stamina text's right edge at
    -- its bar's right end (669.8 + 780), its top 3 px under the bar's bottom (1026.6 + 6)
    local function width(text) return utf8.len(text) * ui.char_w * 15 / 14 end
    local hp, sp = number_call("3 031 / 3 031 (3 100)"), number_call("1 202 / 1 300")
    near(hp.x + width(hp.text), 669.8 + 780, 0.5, "the HP text's right edge"); near(hp.y + 15, 1010 - 3, 0.5, "y")
    near(sp.x + width(sp.text), 669.8 + 780, 0.5, "the stamina text's right edge"); near(sp.y, 1032.6 + 3, 0.5, "y")
    -- read every frame: healed up to the full max, a sprint below 0
    h.v.hp, h.v.hp_max, h.v.sp = 3100, 3100, -120
    frame()
    eq(player_numbers(), "3 100 / 3 100|-120 / 1 300", "no brackets at the full max; the sign")
    -- only the player's numbers: no pawn's
    eq(#R.calls_of("get_Hit") > 0, true, "read")
    for _, c in ipairs(R.calls_of("get_Hit")) do eq(c.this, W.player, "asked of the player alone") end
    -- their size: the enemy numbers', from the settings window; drawn before its panel, so they lie under it
    window_click("dd2dm_snext:enemy_hp_size")
    eq(M.state.settings.values.enemy_hp_size, 1.1, "100 % -> 110 %")
    frame()
    eq(number_call("3 100 / 3 100").px, 16.5, "15 px × 1.1")
    local panel = mod("ui/kit").COLORS.panel
    local first_number, first_panel
    for i, c in ipairs(ui.calls) do
        if c.fn == "add_text" and c.text == "3 100 / 3 100" and not first_number then first_number = i end
        if c.fn == "add_rect_filled" and c.col == panel and c.layer == "background" and not first_panel then
            first_panel = i
        end
    end
    eq(first_number ~= nil and first_panel ~= nil and first_number < first_panel, true, "under the settings panel")
    press(F8)
    ui.drawing_ui = false
    -- the game hides its HUD: none, and the numbers are not read
    h.drawn = false
    local on_numbers = calls_on(h.numbers)
    for _ = 1, 3 do frame() end
    eq(player_numbers(), "", "the HUD hidden: none")
    eq(on_numbers(), 0, "the player's numbers not read")
    h.drawn = true
    frame()
    eq(player_numbers(), "3 100 / 3 100|-120 / 1 300", "shown again")
    eq(M.info().errors, 0, "no error caught")
    eq(#M.info().player_numbers_missing, 0, "no imgui call missing")
end)

test("nothing is read for the player's numbers while paused, with the journal open, or with the setting off", function()
    -- the enemy numbers, the plate and the buildup bars off: the player's numbers alone want the game's bars
    world({ settings = { enemy_hp_numbers = "off", boss_hp_numbers = "off", enemy_plate = false,
        enemy_info = "full", buildup_bars = false } })
    bars_scene()
    pause_manager()
    local M = load()
    local h = player_hud()
    frame()
    eq(player_numbers(), "3 031 / 3 031 (3 100)|1 202 / 1 300", "on: shown")
    local function none(what)
        local before, on_lines, on_numbers = bar_reads(), calls_on(h.lines), calls_on(h.numbers)
        for _ = 1, 5 do frame(0.5) end
        eq(bar_reads(), before, what .. ": the HUD not read")
        eq(on_lines(), 0, what .. ": nor its lines")
        eq(on_numbers(), 0, what .. ": nor the player's numbers")
        eq(player_numbers(), "", what .. ": nothing drawn")
    end
    W.paused = true
    none("paused")
    W.paused = false
    frame()
    eq(player_numbers(), "3 031 / 3 031 (3 100)|1 202 / 1 300", "the pause over: back")
    press(F7)
    eq(M.info().journal, true, "the journal is open")
    none("the journal open")
    press(F7)
    eq(player_numbers(), "3 031 / 3 031 (3 100)|1 202 / 1 300", "closed: back")
    -- switched off: the bars found forgotten, nothing read
    local gauges = mod("game/gauges")
    local reset, resets = gauges.reset, 0
    gauges.reset = function()
        resets = resets + 1
        return reset()
    end
    window_set("player_numbers", "off")
    gauges.reset = reset
    eq(M.state.settings.values.player_numbers, "off", "off")
    eq(resets, 1, "the bars found forgotten")
    press(F8)
    ui.drawing_ui = false
    none("off")
    window_set("player_numbers", "current_max")
    press(F8)
    ui.drawing_ui = false
    eq(player_numbers(), "3 031 / 3 031|1 202 / 1 300", "on again, without the full max: read and drawn")
    window_set("player_numbers", "current_max_full")
    press(F8)
    ui.drawing_ui = false
    eq(player_numbers(), "3 031 / 3 031 (3 100)|1 202 / 1 300", "and with it")
    eq(M.info().errors, 0, "no error caught")
end)

test("a HUD or a reader that raises does not break the frame", function()
    world()
    bars_scene()
    local M = load()
    local h = player_hud()
    frame()
    fight(strike)
    eq(player_numbers(), "3 031 / 3 031 (3 100)|1 202 / 1 300", "both")
    -- the stamina manager raises: the HP alone, no error
    h.sm.poison = true
    frame()
    eq(player_numbers(), "3 031 / 3 031 (3 100)", "the HP alone")
    h.sm.poison = false
    -- the HUD's GameObject raises (the game destroyed it): none until the next look, without an error
    h.go.poison = true
    frame()
    eq(player_numbers(), "", "none")
    eq(mod("game/gauges").gone(), 1, "counted as gone")
    h.go.poison = false
    frame(1)
    eq(player_numbers(), "3 031 / 3 031 (3 100)|1 202 / 1 300", "back at the next look")
    eq(M.info().errors, 0, "no error: normal play")
    -- the whole step raising is caught like the others
    local gauges = mod("game/gauges")
    local player = gauges.player
    gauges.player = function() error("reader broke") end
    frame()
    eq(M.info().errors, 1, "caught")
    eq(overlay_shown(), true, "the meter still draws")
    gauges.player = player
    frame()
    eq(player_numbers(), "3 031 / 3 031 (3 100)|1 202 / 1 300", "and the numbers again")
end)

-- app.GuiManager as the probe read it through a sleep at an inn, the game's singleton (W.gui, whose
-- OnChangeSceneType is hooked): isFadeDispAny() gives W.fade_any, isFadeDispExAny() W.fade_ex, isFadeMove()
-- W.fade_move; all false in play. Gives the manager.
local function gui_manager()
    W.fade_any, W.fade_ex, W.fade_move = false, false, false
    R.method(GM, "isFadeDispAny()", function() return W.fade_any end)
    R.method(GM, "isFadeDispExAny()", function() return W.fade_ex end)
    R.method(GM, "isFadeMove()", function() return W.fade_move end)
    R.singleton(GM, W.gui)
    return W.gui
end

-- The player's numbers' own copies drawn this frame (their beige at any alpha, at the bottom of the screen), in order.
local function player_calls()
    local beige, list = mod("ui/enemy_bars").COLORS.text & 0xFFFFFF, {}
    for _, c in ipairs(ui.calls_of("add_text")) do
        if c.layer == "background" and c.col & 0xFFFFFF == beige and c.y > 900 then list[#list + 1] = c end
    end
    return list
end

local BOTH = "3 031 / 3 031 (3 100)|1 202 / 1 300"

test("the player's numbers: none while the game's screen fade is up, then faded in with the HUD", function()
    world()
    bars_scene()
    gui_manager()
    local M = load()
    local h = player_hud()
    frame()
    eq(player_numbers(), BOTH, "in play: shown")
    -- falling asleep (the probe's sleep_01): the screen fades to black, the game stops drawing its HUD
    W.fade_any, W.fade_ex = true, true
    h.drawn = false
    frame()
    eq(player_numbers(), "", "asleep: none")
    -- waking (sleep_09): the HUD drawn again while the screen is still black, its view at 0.484949; of the fade's
    -- calls isFadeDispExAny and isFadeMove answer true
    W.fade_any, W.fade_ex, W.fade_move = false, true, true
    h.drawn = true
    h.scale = { x = 1, y = 1, z = 1, w = 0.484949 }
    local on_numbers = calls_on(h.numbers)
    for _ = 1, 3 do frame() end
    eq(#player_calls(), 0, "on the black: none, at any alpha")
    eq(on_numbers(), 0, "the player's numbers not read")
    -- the fade over while the HUD still fades in: the numbers at its alpha (124 of 255), read each frame
    W.fade_ex = false
    frame()
    local list = player_calls()
    eq(#list, 2, "both"); eq(list[1].text, "3 031 / 3 031 (3 100)", "the HP")
    eq(list[1].col, 0x7CB2DBEA, "at the HUD's alpha"); eq(list[2].col, 0x7CB2DBEA, "the stamina too")
    h.scale = { x = 1, y = 1, z = 1, w = 0.5 }
    frame()
    eq(player_calls()[1].col, 0x80B2DBEA, "half")
    -- the picture back (sleep_10): isFadeMove alone still true, the HUD in full
    h.scale = { x = 1, y = 1, z = 1, w = 1 }
    frame()
    eq(player_numbers(), BOTH, "in full, isFadeMove alone")
    eq(#R.calls_of("isFadeMove()"), 0, "isFadeMove never asked")
    -- isFadeDispAny alone hides them too
    W.fade_any = true
    frame()
    eq(#player_calls(), 0, "isFadeDispAny: none")
    W.fade_any = false
    frame()
    eq(player_numbers(), BOTH, "back")
    eq(M.info().errors, 0, "no error caught")
end)

test("the screen fade is read only while the player's numbers are on and the HUD drawn: a lookup, at most two calls",
    function()
    world({ settings = { enemy_hp_numbers = "off", boss_hp_numbers = "off", enemy_plate = false,
        buildup_bars = false } })
    bars_scene()
    pause_manager()
    gui_manager()
    local lookups = 0
    local lookup = sdk.get_managed_singleton
    sdk.get_managed_singleton = function(name)
        if name == GM then lookups = lookups + 1 end
        return lookup(name)
    end
    load()
    local h = player_hud()
    frame()
    local function reads() return #R.calls_of("isFadeDispAny()") + #R.calls_of("isFadeDispExAny()") end
    local function costs(what, n_reads, n_lookups)
        local r, l = reads(), lookups
        for _ = 1, 10 do frame(0.05) end
        eq(reads() - r, n_reads, what .. ": the calls")
        eq(lookups - l, n_lookups, what .. ": the lookups")
    end
    costs("in play", 20, 10)
    W.fade_ex = true
    costs("isFadeDispExAny up", 10, 10)
    W.fade_ex = false
    h.drawn = false
    costs("the HUD not drawn", 0, 0)
    h.drawn = true
    W.paused = true
    costs("paused", 0, 0)
    W.paused = false
    press(F7)
    costs("the journal open", 0, 0)
    press(F7)
    window_set("player_numbers", "off")
    press(F8)
    ui.drawing_ui = false
    costs("the setting off", 0, 0)
    window_set("player_numbers", "current_max_full")
    press(F8)
    ui.drawing_ui = false
    costs("on again", 20, 10)
    eq(player_numbers(), BOTH, "shown")
end)

-- The time of the player's meal -----------------------------------------------------------------------------

-- A meal the player ate at the campfire: W.meal = { kind, gone } (a test changes them), 1440 s in all, by the meat's
-- own numbers. W.meal_reads: how often the game was asked for it.
local function eat(gone)
    W.meal, W.meal_reads = { kind = 6, gone = gone or 720.0 }, 0
    local kind = setmetatable({}, { __index = function(_, name)
        if name == "_HasValue" then return W.meal.kind ~= nil end
        if name == "_Value" then return W.meal.kind end
    end })
    local context = setmetatable({}, { __index = function(_, name)
        if name == "CampTimer" then return W.meal.gone end
        if name ~= "CampType" then return nil end
        W.meal_reads = W.meal_reads + 1
        return R.object("System.Nullable`1<app.HumanSpecialBuffDefine.Camp>", kind)
    end })
    W.player.fields["<Human>k__BackingField"] = R.object("app.Human",
        { SpecialBuffContext = R.object("app.HumanSpecialBuffContext", context) })
    mod("game/hidden_food").meal = function(id) return id == 29 and { seconds = 1440 } or nil end
    mod("game/hidden_stats").item = function(id)
        return id == 29 and R.object("app.ItemDataParam", { _IconNo = 38 }) or nil
    end
    mod("game/hidden_screens").player_augments = function() return {} end
end

-- The row of signs over his HP bar, from 910 to 1010: player_hud has no such row.
local function signs_at()
    mod("game/gauges").signs = function() return { left = { x = 910, y = 996 }, right = { x = 1010, y = 996 } } end
end

test("the time of the player's meal: by his HUD's signs, gone in every case his numbers go", function()
    world()
    bars_scene()
    pause_manager()
    gui_manager()
    local M = load()
    local h = player_hud()
    eat()
    signs_at()
    frame()
    local BOTH_AND = BOTH .. "|12 min"
    eq(player_numbers(), BOTH_AND, "half of 24 minutes left; imgui has the number for the picture")
    local time = number_call("12 min")
    near(time.x + utf8.len(time.text) * ui.char_w * 15 / 14, 910 - 24 + 9.75, 0.51, "it ends left of the first sign")
    local function gone(what)
        frame(0.5)
        eq(player_numbers(), "", what .. ": none")
    end
    h.drawn = false
    gone("the HUD hidden")
    h.drawn, W.fade_ex = true, true
    gone("the screen black")
    W.fade_ex, W.paused = false, true
    gone("paused")
    W.paused = false
    press(F7)
    gone("the journal open")
    press(F7)
    frame(0.5)
    eq(player_numbers(), BOTH_AND, "back")
    h.scale = { x = 1, y = 1, z = 1, w = 0.5 }
    frame()
    local list = player_calls()
    eq(list[#list].text, "12 min", "it"); eq(list[#list].col, 0x80B2DBEA, "fades in with the HUD")
    h.scale = { x = 1, y = 1, z = 1, w = 1 }
    for _, case in ipairs({ { 1398.0, "|0:42" }, { 1440.0, "" }, { 0.0, "" }, { 10.0, "|24 min" } }) do
        W.meal.gone = case[1]
        frame(0.5)
        eq(player_numbers(), BOTH .. case[2], case[1] .. " s gone")
    end
    W.meal.kind = nil
    frame(0.5)
    eq(player_numbers(), BOTH, "no meal")
    eq(M.info().errors, 0, "no error caught"); eq(#M.info().meal_time_missing, 0, "no imgui call missing")
end)

test("the meal's time has a switch of its own: with it off nothing is read for it, with his numbers off it stays",
    function()
    world({ settings = { enemy_hp_numbers = "off", boss_hp_numbers = "off", enemy_info = "off",
        player_numbers = false, hidden_camp = false, meal_time = "off" } })
    bars_scene()
    local M = load()
    local h = player_hud()
    eat()
    signs_at()
    local on_hud = calls_on(h.lines)
    for _ = 1, 10 do frame(0.5) end
    eq(W.meal_reads, 0, "off: the meal is not read"); eq(bar_reads(), 0, "nor the HUD")
    eq(on_hud(), 0, "nor its lines")
    window_click("dd2dm_snext:meal_time")
    press(F8)
    ui.drawing_ui = false
    eq(M.state.settings.values.meal_time, "both", "on")
    frame()
    eq(player_numbers(), "12 min", "the time alone: no numbers of his")
    local reads = W.meal_reads
    for _ = 1, 60 do frame(1 / 60) end
    eq(W.meal_reads - reads <= 4, true, "read at most four times a second: " .. W.meal_reads - reads)
    -- without a meal the HUD is not read for it
    W.meal.kind = nil
    frame(0.5)
    local before = bar_reads()
    for _ = 1, 10 do frame(0.5) end
    eq(bar_reads(), before, "no meal: the HUD is left alone")
    W.meal.kind = 6
    frame(0.5)
    eq(player_numbers(), "12 min", "a meal: there")
    local resets, reset = 0, mod("game/gauges").reset
    mod("game/gauges").reset = function()
        resets = resets + 1
        return reset()
    end
    window_click("dd2dm_sprev:meal_time")
    eq(M.state.settings.values.meal_time, "off", "off again")
    eq(resets, 1, "what was found is forgotten")
    press(F8)
    ui.drawing_ui = false
    reads = W.meal_reads
    for _ = 1, 5 do frame(0.5) end
    eq(W.meal_reads, reads, "not read"); eq(player_numbers(), "", "not drawn")
    eq(M.info().errors, 0, "no error caught")
end)

test("the journal's boss bar and the meal's HUD: each read once a frame, neither needs nor stops the other", function()
    world({ settings = { enemy_hp_numbers = "off", boss_hp_numbers = "off", enemy_info = "off",
        player_numbers = false } })
    bars_scene()
    local M = load()
    local gauges, reads = mod("game/gauges"), { boss = 0, player = 0 }
    for name in pairs(reads) do
        local read = gauges[name]
        gauges[name] = function(t)
            reads[name] = reads[name] + 1
            return read(t)
        end
    end
    local function costs(what, boss, player, text)
        frame(0.5)
        reads.boss, reads.player = 0, 0
        frame()
        eq(reads.boss .. " " .. reads.player, boss .. " " .. player, what .. ": the boss bar's reads, the HUD's")
        eq(player_numbers(), text, what .. ": the timer")
    end
    local function click(what, key, value)       -- in the settings window, which stays closed before and after
        ui.drawing_ui = true
        press(F8)
        if what then window_click(what .. key) else window_set(key, value) end
        eq(M.state.settings.values[key], value, key)
        press(F8)
        ui.drawing_ui = false
    end
    player_hud()
    eat()
    signs_at()
    costs("no fight", 0, 1, "12 min")
    local ogre = char("ch250000_00", { hostile = true, hp = 40000, max_hp = 90000, chara_id = 77 })
    local bar = boss_bar(ogre, { drawn = false })
    W.mode = 2
    frame()
    hit(W.player, ogre, 100, 39900)
    costs("a fight", 1, 1, "12 min")
    click("dd2dm_sprev:", "meal_time", "off")
    costs("the timer off", 1, 0, "")
    bar.drawn = true
    frame(0.5)
    eq(M.state.fight:enemy(mod("game/actors").of(ogre).key).boss, true, "the boss is noted all the same")
    click("dd2dm_snext:", "meal_time", "both"); click(nil, "journal", false)
    costs("the journal off", 0, 1, "12 min")
    click(nil, "journal", true)
    costs("both on again", 1, 1, "12 min")
    eq(M.info().errors, 0, "no error caught")
end)

test("a new world forgets the meal, and a read of it that raises does not break the frame", function()
    world()
    bars_scene()
    local M = load()
    player_hud()
    eat()
    signs_at()
    frame()
    eq(player_numbers(), BOTH .. "|12 min", "there")
    local MealTime = mod("game/meal_time")
    local read = MealTime.read
    MealTime.read = function() error("reader broke") end
    frame()
    eq(M.info().errors, 1, "caught"); eq(player_numbers(), BOTH, "his numbers all the same")
    MealTime.read = read
    local augments = 0
    mod("game/hidden_screens").player_augments = function()
        augments = augments + 1
        return {}
    end
    R.method("app.CharacterManager", "get_ManualPlayer", function() return nil end)
    scene_change()
    R.method("app.CharacterManager", "get_ManualPlayer", function() return W.player end)
    frame()
    eq(augments, 1, "read anew after a new world"); eq(player_numbers(), BOTH .. "|12 min", "there again")
end)

test("a GuiManager that is missing, raises or gives no answer: the player's numbers as before", function()
    world()
    bars_scene()
    local M = load()
    local h = player_hud()
    frame()
    eq(player_numbers(), BOTH, "no GuiManager")
    local manager = gui_manager()
    W.fade_any, W.fade_ex = true, true
    manager.poison = true
    frame()
    eq(player_numbers(), BOTH, "its calls raise")
    manager.poison = false
    for _, odd in ipairs({ 1, "true" }) do
        W.fade_any, W.fade_ex = odd, odd
        frame()
        eq(player_numbers(), BOTH, "answers of " .. tostring(odd))
    end
    W.fade_any, W.fade_ex = nil, nil
    frame()
    eq(player_numbers(), BOTH, "no answers")
    local lookup = sdk.get_managed_singleton
    sdk.get_managed_singleton = function(name)
        if name == GM then error("no singleton") end
        return lookup(name)
    end
    W.fade_ex = true
    frame()
    eq(player_numbers(), BOTH, "its lookup raises")
    sdk.get_managed_singleton = lookup
    frame()
    eq(player_numbers(), "", "it answers again: hidden")
    -- the view's ColorScale that cannot be read: in full
    W.fade_ex = false
    h.view.methods.get_ColorScale = function() error("Invoke threw an exception") end
    frame()
    eq(player_numbers(), BOTH, "a ColorScale that raises: in full")
    eq(mod("game/gauges").gone(), 0, "the HUD kept")
    eq(M.info().errors, 0, "no error caught")
end)

-- The enemy plate ------------------------------------------------------------------------------------------

-- A hostile character of the enemy kind `chara_id`, called `name` (o.hp, o.max_hp: 3000 by default).
local function foe(go, name, chara_id, o)
    o = o or {}
    return char(go, { name = name, hostile = true, chara_id = chara_id, hp = o.hp or 3000, max_hp = o.max_hp or 3000 })
end

-- The lines the enemy plate drew this frame: the texts on the background list inside its backing, a line's pieces
-- joined, with a space where a gap lies between two (the table's cells), the lines joined by " / "; "" without a
-- plate.
local function plate_text()
    local box = plate_box()
    if box == nil then return "" end
    local lines, y, right = {}, nil, nil
    for _, c in ipairs(ui.calls_of("add_text")) do
        if c.layer == "background" and inside(c, box) then
            if c.y ~= y then
                lines[#lines + 1] = ""
                y, right = c.y, nil
            end
            if right and c.x > right + 0.5 then lines[#lines] = lines[#lines] .. " " end
            lines[#lines] = lines[#lines] .. c.text
            right = c.x + utf8.len(c.text) * ui.char_w * c.px / 14
        end
    end
    return table.concat(lines, " / ")
end

-- The font size of the plate's first text this frame.
local function plate_px()
    local box = plate_box()
    for _, c in ipairs(ui.calls_of("add_text")) do
        if c.layer == "background" and inside(c, box) then return c.px end
    end
    return nil
end

-- The builds of the plate's model from now on: { t, kinds, weapon, boss_id } each.
local function watch_builds(M)
    local built, model = {}, M.state.plate
    local build = model.build
    model.build = function(self, t, kinds, weapon, boss_id)
        built[#built + 1] = { t = t, kinds = kinds, weapon = weapon, boss_id = boss_id }
        return build(self, t, kinds, weapon, boss_id)
    end
    return built
end

-- A build's kinds: "1101 Goblin ×3, 1202 Ogre ×1".
local function kinds_of(b)
    local out = {}
    for _, k in ipairs(b and b.kinds or {}) do
        out[#out + 1] = string.format("%d %s ×%d", k.chara_id, k.name, k.count)
    end
    return table.concat(out, ", ")
end

test("a player's hit on an enemy feeds the plate model, only while enemy_plate is on", function()
    world({ settings = { enemy_info = "full" } })
    local M = load()
    local fed = {}
    local model = M.state.plate
    local add_hit = model.add_hit
    model.add_hit = function(self, t, parts)
        fed[#fed + 1] = { t = t, parts = parts }
        return add_hit(self, t, parts)
    end
    local ogre = foe("ch221004_00_01", "Ogre", 1202)
    W.mode = 2
    frame()
    hit(W.player, ogre, 100, ogre.hp - 100, nil, { SlashDamage = 100 })
    eq(#fed, 1, "the player's hit")
    eq(fed[1].t, W.t, "at its time")
    eq(fed[1].parts.Slash ~= nil and fed[1].parts.Slash.w, 100, "its parts as the ledger splits them")
    eq(#model.hits, 1, "kept by the model")
    -- the ogre slams down right after his blow: his damage, but no attack of his
    own_tick(ogre, 300)
    local guts = mod("game/actors").of(W.player).key
    near(M.state.fight:snapshot(W.t).actors[guts].dealt, 400, 1e-6, "the slam is the player's")
    eq(#fed, 1, "but feeds no plate")
    -- a pawn's hit, an enemy's hit on the player, the player's hit on a pawn: none
    hit(W.casca, ogre, 10, ogre.hp - 10, nil, { SlashDamage = 10 })
    hit(ogre, W.player, 50, W.player.hp - 50, nil, { BlowDamage = 50 })
    hit(W.player, W.casca, 5, W.casca.hp - 5, nil, { SlashDamage = 5 })
    eq(#fed, 1, "only the player's hits on enemies")
    -- a burn tick the player caused: his, but no attack of his
    local player_key = mod("game/actors").of(W.player).key
    local dealt = M.state.fight:snapshot(W.t).actors[player_key].dealt
    W.burning[FIRE_SPREAD] = W.player.chara_id
    dot_tick(W.goblin, 5, W.goblin.hp - 5)
    eq(M.state.fight:snapshot(W.t).actors[player_key].dealt, dealt + 5, "the tick is the player's")
    eq(#fed, 1, "but feeds no plate")
    -- off from the settings window: the hits are forgotten, none is fed
    window_set("enemy_plate", false)
    eq(M.state.settings.values.enemy_plate, false, "off")
    eq(#M.state.plate.hits, 0, "the hits forgotten")
    press(F8)
    ui.drawing_ui = false
    hit(W.player, ogre, 100, ogre.hp - 100, nil, { SlashDamage = 100 })
    eq(#fed, 1, "off: not fed")
    -- on again: fed again
    window_set("enemy_plate", true)
    press(F8)
    ui.drawing_ui = false
    hit(W.player, ogre, 100, ogre.hp - 100, nil, { SlashDamage = 100 })
    eq(#fed, 2, "on: fed")
    eq(M.info().errors, 0, "no error caught")
end)

test("the plate lists kinds from the hostile bars and the fight's living enemies, one row per chara_id with the count",
    function()
    world({ settings = { enemy_info = "full" } })
    bars_scene()
    local M = load()
    local built = watch_builds(M)
    local g1, g2, g3 = foe("ch220003_00_20", "Goblin", 1101), foe("ch220003_00_21", "Goblin", 1101),
        foe("ch220003_00_22", "Goblin", 1101)
    local ogre = foe("ch221004_00_01", "Ogre", 1202)
    local b1 = gauge(g1, { x = 300 })
    gauge(ogre, { x = 500 })
    local b2 = gauge(g2, { x = 700 })
    gauge(W.goblin, { x = 900 }) -- no CharaID: no kind
    frame()
    eq(kinds_of(built[#built]), "1101 Goblin ×2, 1202 Ogre ×1", "the bars: one entry per kind, in the scene's order")
    eq(plate_text(), "Goblin ×2 no data / Ogre no data", "drawn: one row per kind")
    eq(numbers(), "3 000 / 3 000 · 100%|3 000 / 3 000 · 100%|3 000 / 3 000 · 100%|3 053 / 3 700 · 83%",
        "the HP numbers as before")
    -- a fight: its living enemies count too, out of sight or not, each enemy once
    W.mode = 2
    frame()
    hit(W.casca, g3, 10, g3.hp - 10)
    hit(W.casca, g1, 10, g1.hp - 10)
    frame(0.2)
    eq(kinds_of(built[#built]), "1101 Goblin ×3, 1202 Ogre ×1", "the goblin out of sight counts, those in sight once")
    eq(plate_text(), "Goblin ×3 no data / Ogre no data", "drawn")
    -- one killed: no longer counted, though its bar is still drawn
    hit(W.casca, g1, g1.hp, 0)
    frame(0.2)
    eq(kinds_of(built[#built]), "1101 Goblin ×2, 1202 Ogre ×1", "the killed one is gone")
    -- the goblins out of sight or dead: the ogre alone; one back, the goblins keep their first place
    b1.drawn, b2.drawn = false, false
    hit(W.casca, g3, g3.hp, 0)
    frame(0.2)
    eq(plate_text(), "Ogre no data", "the ogre alone")
    b2.drawn = true
    frame(0.2)
    eq(plate_text(), "Goblin no data / Ogre no data", "the goblins back in their first place")
    eq(built[#built].boss_id, nil, "no boss")
    eq(M.info().errors, 0, "no error caught")
end)

test("the plate counts a returning enemy's new object as the enemy it continues, once", function()
    world({ settings = { enemy_info = "full" } })
    bars_scene()
    local M = load()
    local built = watch_builds(M)
    frame()
    demon_fight()
    local d2 = demon(22612)
    gauge(d2)
    frame_at(115.5)
    eq(kinds_of(built[#built]), "7 Lesser demon ×1", "its bar, before the fight")
    hit(W.player, d2, 1000, 21612)
    frame_at(115.7)
    eq(M.state.fight:snapshot(M.state.t).t0, 50, "the demon's fight goes on")
    eq(kinds_of(built[#built]), "7 Lesser demon ×1", "its bar and the fight's living enemy are one demon")
    eq(M.info().errors, 0, "no error caught")
end)

test("the plate counts an enemy of two linked bodies once, whichever body the bar belongs to; killed, not at all",
    function()
    -- the body the party hits, and the one its hits are mirrored on; the boss bar's is body `bar_on` of the two
    for bar_on, what in ipairs({ "the body hit", "the other body" }) do
        world({ settings = { enemy_info = "full" } })
        bars_scene()
        local M = load()
        local built = watch_builds(M)
        local bodies = {}
        for i = 1, 2 do bodies[i] = foe("ch270000_00", "Evil Eye", 1404, { hp = 650000, max_hp = 650000 }) end
        local function blow(final)
            local a, b = bodies[1], bodies[2]
            hit(W.player, a, final, a.hp - final)
            local di = R.object(DI, { ["<DamageHitController>k__BackingField"] = b.hc, Flag = 566935691817 }, {})
            R.enter(hook(HC, "damageProc"), { R.CTX, slot(b.hc), slot(di) })
            R.enter(hook(HC, "updateDamage"), { R.CTX, slot(b.hc), slot(di), R.int_slot(0xFFFFFFFF),
                R.f32_slot(final), R.int_slot(0) })
            b.hp = b.hp - final
            R.leave(nil)
            R.leave(true)
        end
        boss_bar(bodies[bar_on])
        W.mode = 2
        frame()
        eq(kinds_of(built[#built]), "1404 Evil Eye ×1", what .. ": its bar, before a hit")
        blow(1000)
        frame(0.2)
        eq(kinds_of(built[#built]), "1404 Evil Eye ×1", what .. ": one enemy, its bar and the fight's")
        eq(built[#built].boss_id, 1404, what .. ": the boss")
        -- killed, the bar still drawn: no kind listed; the plate goes PLATE_LINGER (3 s) after its last kind
        blow(649000)
        frame(0.2)
        eq(kinds_of(built[#built]), "1404 Evil Eye ×1", what .. ": no build with the dead boss")
        local builds = #built
        frame(3)
        frame(0.2)
        eq(#built, builds, what .. ": nor any later")
        eq(plate_text(), "", what .. ": no plate for a dead boss")
        eq(M.info().errors, 0, what .. ": no error caught")
    end
end)

test("the boss bar's boss heads the plate, left of its bar; its kind is always listed", function()
    world({ settings = { enemy_info = "full" } })
    bars_scene()
    local M = load()
    local built = watch_builds(M)
    local griffin = foe("ch250000_00", "Griffin", 1303, { hp = 40000, max_hp = 90000 })
    local b = boss_bar(griffin)
    gauge(foe("ch220003_00_20", "Goblin", 1101))
    frame()
    local last = built[#built]
    eq(last.boss_id, 1303, "the boss bar's boss")
    eq(kinds_of(last), "1303 Griffin ×1, 1101 Goblin ×1", "first, the others after it")
    eq(plate_text(), "Griffin no data / Goblin no data", "its row first, then the goblin's")
    local box = plate_box()
    local left = mod("ui/enemy_bars").boss_left({ x = b.x, y = b.y + 3.5, width = 776 }, 1920, 1080)
    eq(box.x1 <= left - mod("ui/enemy_plate").GAP, true, "left of the boss bar: " .. box.x1 .. " < " .. left)
    -- the boss in the fight and in sight: counted once
    W.mode = 2
    frame()
    hit(W.casca, griffin, 100, griffin.hp - 100)
    frame(0.2)
    eq(kinds_of(built[#built]), "1303 Griffin ×1, 1101 Goblin ×1", "the boss once")
    -- the bar gone: still the boss for HOLD (1 s), then a living enemy of the fight without a boss bar
    b.drawn = false
    frame(0.2)
    eq(built[#built].boss_id, 1303, "the bar gone 0.2 s: still the boss")
    frame(1)
    eq(built[#built].boss_id, nil, "gone 1.2 s: no boss bar, no boss")
    eq(kinds_of(built[#built]), "1303 Griffin ×1, 1101 Goblin ×1", "in the order the kinds were first seen")
    eq(M.info().errors, 0, "no error caught")
end)

test("the boss's block holds HOLD (1 s) after its bar went, with its cached table; then crowd lines", function()
    world({ settings = { enemy_info = "full" } })
    bars_scene()
    local M = load()
    local built = watch_builds(M)
    local ET, E = mod("game/enemy_table"), mod("game/enemies")
    -- the griffin's table, read from it in sight, the last one taken out of sight
    local GRIFFIN = { chara_id = 1303, state = "Normal", body = { Fire = 1.5 }, parts = {} }
    local read, cache, data = ET.read, ET.cached, E.data
    local seen = {}
    ET.read = function(c, id, t)
        if id ~= 1303 then return read(c, id, t) end
        seen[#seen + 1] = "read"
        return GRIFFIN
    end
    ET.cached = function(id)
        if id ~= 1303 then return cache(id) end
        seen[#seen + 1] = "cached"
        return GRIFFIN
    end
    E.data = function(c, actor)
        if actor and actor.chara_id == 1303 then seen[#seen + 1] = c == nil and "data:none" or "data:character" end
        return data(c, actor)
    end
    local griffin = foe("ch250000_00", "Griffin", 1303, { hp = 40000, max_hp = 90000 })
    local b = boss_bar(griffin)
    gauge(foe("ch220003_00_20", "Goblin", 1101))
    W.mode = 2
    frame()
    hit(W.casca, griffin, 100, griffin.hp - 100)
    frame(0.2)
    eq(built[#built].boss_id, 1303, "the boss")
    local BLOCK = "Slash Blunt Rngd Fire Ice Thndr Holy Mag / Griffin ? ? ? 1.5 ? ? ? ? / Goblin no data"
    eq(plate_text(), BLOCK, "its row first (the columns its table has no number of «?»), then the goblin's")
    -- the bar off for one build, then back
    b.drawn = false
    seen = {}
    frame(0.2)
    local last = built[#built]
    eq(last.boss_id, 1303, "the bar gone: still the boss")
    eq(kinds_of(last), "1303 Griffin ×1, 1101 Goblin ×1", "first, once")
    eq(table.concat(seen, " "), "cached data:none", "its last table and its data, without a character")
    eq(plate_text(), BLOCK, "the block kept")
    b.drawn = true
    frame(0.2)
    eq(built[#built].boss_id, 1303, "the bar back: the boss"); eq(plate_text(), BLOCK, "the block")
    -- gone for longer than HOLD: crowd lines (the griffin a living enemy of the fight)
    b.drawn = false
    frame(0.5)
    frame(0.4)
    eq(built[#built].boss_id, 1303, "0.9 s: still the boss"); eq(plate_text(), BLOCK, "the block")
    frame(0.2)
    eq(built[#built].boss_id, nil, "1.1 s: no boss")
    eq(plate_text(), BLOCK, "the same rows, the griffin a living enemy of the fight")
    local box = plate_box()
    near((box.x0 + box.x1) / 2, 960, 1, "centred: no boss bar to stand by")
    -- a boss killed while held is left out
    b.drawn = true
    frame(0.2)
    eq(built[#built].boss_id, 1303, "the bar back")
    b.drawn = false
    hit(W.casca, griffin, griffin.hp, 0)
    frame(0.2)
    eq(built[#built].boss_id, nil, "killed: no boss"); eq(kinds_of(built[#built]), "1101 Goblin ×1", "nor listed")
    eq(M.info().errors, 0, "no error caught")
end)

test("the plate tries a kind's enemy data with a character at most once a second; without one it spends no try",
    function()
    world({ settings = { enemy_info = "full" } })
    bars_scene()
    local M = load()
    local E, actors = mod("game/enemies"), mod("game/actors")
    local data, asked = E.data, {}
    E.data = function(c, actor)
        asked[#asked + 1] = c ~= nil and "c" or "-"
        return data(c, actor)
    end
    -- no DamageCalculator yet: each try from the goblin fails and spends one of its kind's 3
    local goblin = foe("ch220003_00_20", "Goblin", 1101)
    gauge(goblin)
    frame()
    for _ = 1, 3 do frame(0.3) end
    eq(table.concat(asked), "c---", "four builds in 0.9 s: one try with the character, the others without")
    -- readable now: the next try, a second after the first, finds it (the budget not spent)
    local calc = R.object(EDC, {}, {
        get_WeakPointSettings = function() return 64 end,
        get_ResistSettings = function() return 16 end,
    })
    goblin.methods.get_DamageCalculator = function() return calc end
    frame(0.3)
    eq(table.concat(asked), "c---c", "1.2 s after the first: tried again")
    local record = data(nil, actors.of(goblin))
    eq(record ~= nil and record.weak, 64, "the kind's record read")
    eq(M.info().errors, 0, "no error caught")
end)

test("only enemies make rows: a critter under a hostile bar (a chicken) gets none", function()
    world({ settings = { enemy_info = "full" } })
    bars_scene()
    local M = load()
    local built = watch_builds(M)
    local chicken = foe("ch280000_00_01", "Chicken", 1999, { hp = 1, max_hp = 1 })
    eq(mod("game/actors").of(chicken).kind, "other", "a critter is no enemy")
    local bar = gauge(chicken)
    gauge(foe("ch220003_00_20", "Goblin", 1101))
    frame()
    eq(kinds_of(built[#built]), "1101 Goblin ×1", "the goblin only")
    eq(plate_text(), "Goblin no data", "drawn")
    -- the chicken's bar alone: no kind, no plate
    W.guis = { bar.gui }
    frame(1.2)
    eq(plate_text(), "Goblin no data", "the last plate kept a while")
    frame(3)
    eq(plate_text(), "", "then none: the chicken never listed")
    eq(M.info().errors, 0, "no error caught")
end)

test("a fight enemy with no bar now uses EnemyTable.cached; one in sight is read; each kind's statuses", function()
    world({ settings = { enemy_info = "full" } })
    bars_scene()
    local M = load()
    local ET, E = mod("game/enemy_table"), mod("game/enemies")
    local reads, cached, asked = {}, {}, {}
    local read, cache, data = ET.read, ET.cached, E.data
    ET.read = function(c, id, t)
        reads[#reads + 1] = { c = c, id = id, t = t }
        return read(c, id, t)
    end
    ET.cached = function(id)
        cached[#cached + 1] = id
        if id ~= 1202 then return cache(id) end
        return { chara_id = 1202, state = "Normal", body = { Fire = 1.5, Ice = 0.5 }, parts = {} }
    end
    -- the ogre: every status but sleep works on it
    local mask = 0
    for _, st in ipairs(mod("journal").STATUSES) do
        if st.name ~= "Sleep" then mask = mask | st.bit end
    end
    E.data = function(c, actor)
        asked[#asked + 1] = { c = c, id = actor and actor.chara_id }
        if actor and actor.chara_id == 1202 then return { chara_id = 1202, weak = 0, resist = 0, enabled = mask } end
        return data(c, actor)
    end
    local goblin, ogre = foe("ch220003_00_20", "Goblin", 1101), foe("ch221004_00_01", "Ogre", 1202)
    gauge(goblin)
    W.mode = 2
    frame()
    hit(W.casca, ogre, 10, ogre.hp - 10) -- the ogre in the fight, out of sight
    reads, cached, asked = {}, {}, {}
    frame(1.2) -- a second after the first build: the goblin's data tried with its character again
    eq(#reads, 1, "one kind read"); eq(reads[1].c, goblin, "the goblin, from its character in sight")
    eq(reads[1].id, 1101, "by its kind"); eq(reads[1].t, W.t, "at the frame's time")
    eq(T.str(cached), "1202", "the ogre out of sight: its last table")
    local who = {}
    for _, a in ipairs(asked) do
        who[#who + 1] = a.id .. (a.c == goblin and ":goblin" or a.c == nil and ":none" or ":?")
    end
    eq(table.concat(who, " "), "1101:goblin 1202:none", "the enemy data with the character in sight, else without")
    eq(plate_text(), "Slash Blunt Rngd Fire Ice Thndr Holy Mag / Goblin no data / Ogre ? ? ? 1.5 0.5 ? ? ? / Ogre: immune to Sleep",
        "the ogre's table and statuses; the goblin has none")
    eq(M.info().errors, 0, "no error caught")
end)

test("nothing is read for the plate while paused, with the journal open, or with the setting off", function()
    -- the buildup bars and the player's numbers off: they read the game's bars for themselves
    world({ settings = { enemy_hp_numbers = "off", boss_hp_numbers = "off", buildup_bars = false,
        player_numbers = false, enemy_info = "full" } })
    bars_scene()
    pause_manager()
    local M = load()
    local goblin = foe("ch220003_00_20", "Goblin", 1101)
    local griffin = foe("ch250000_00", "Griffin", 1303, { hp = 40000, max_hp = 90000 })
    gauge(goblin)
    boss_bar(griffin)
    -- the plate's own reads: its modules' and the game calls on the characters it shows
    local n = 0
    for _, f in ipairs({ { "game/enemy_table", "read" }, { "game/enemy_table", "cached" }, { "game/weapon", "read" },
                         { "game/enemies", "data" } }) do
        local m = mod(f[1])
        local fn = m[f[2]]
        m[f[2]] = function(...)
            n = n + 1
            return fn(...)
        end
    end
    local function reads() return n + bar_reads() end
    W.mode = 2
    frame()
    eq(plate_text(), "Griffin no data / Goblin no data", "on: shown")
    eq(n > 0 and bar_reads() > 0, true, "and read")
    local function none(what)
        local before, on_them = reads(), calls_on({ goblin, griffin, goblin.go, griffin.go, griffin.hc })
        for _ = 1, 5 do frame(0.5) end
        eq(reads(), before, what .. ": nothing read")
        eq(on_them(), 0, what .. ": nothing of its enemies")
        eq(plate_text(), "", what .. ": nothing drawn")
    end
    -- paused in a menu
    W.paused = true
    none("paused")
    W.paused = false
    frame()
    eq(plate_text(), "Griffin no data / Goblin no data", "the pause over: back")
    -- the journal open
    press(F7)
    eq(M.info().journal, true, "the journal is open")
    none("the journal open")
    press(F7)
    eq(plate_text(), "Griffin no data / Goblin no data", "closed: back")
    -- switched off, and the journal too (it wants to know a fight with a boss): the bars found are forgotten
    M.state.settings:set("journal", false)
    window_set("enemy_plate", false)
    eq(mod("game/gauges").count(), 0, "the bars found forgotten")
    press(F8)
    ui.drawing_ui = false
    none("off")
    -- on again: read and drawn at once
    window_set("enemy_plate", true)
    press(F8)
    ui.drawing_ui = false
    eq(plate_text(), "Griffin no data / Goblin no data", "on again: drawn")
    eq(M.info().errors, 0, "no error caught")
end)

test("the plate shows while a fight is open or a hostile bar is drawn, and for LINGER (3 s) after neither, then not",
    function()
    world({ settings = { enemy_info = "full" } })
    bars_scene()
    local M = load()
    local goblin = foe("ch220003_00_20", "Goblin", 1101)
    local bar = gauge(goblin)
    frame()
    eq(M.state.fight, nil, "no fight")
    eq(plate_text(), "Goblin no data", "a hostile bar drawn: shown")
    bar.drawn = false
    frame(1)
    eq(plate_text(), "Goblin no data", "the bar gone: still there")
    frame(1.9)
    eq(plate_text(), "Goblin no data", "2.9 s after")
    frame(0.2)
    eq(plate_text(), "", "3 s after: gone")
    frame(5)
    eq(plate_text(), "", "and stays gone")
    -- a fight, the goblin out of sight: shown; gone 3 s after the fight
    W.mode = 2
    frame()
    hit(W.casca, goblin, 10, goblin.hp - 10)
    frame(0.2)
    eq(plate_text(), "Goblin no data", "a fight: its living enemy")
    W.mode = 0
    for _ = 1, 100 do
        if M.state.fight == nil then break end
        frame(0.1)
    end
    eq(M.state.fight, nil, "the fight is over")
    eq(plate_text(), "Goblin no data", "still there")
    frame(2.8)
    eq(plate_text(), "Goblin no data", "2.9 s after the fight")
    frame(0.2)
    eq(plate_text(), "", "3 s after: gone")
    -- a fight whose last enemy is killed: its plate for 3 s more, then none, the fight going on
    W.mode = 2
    frame()
    hit(W.casca, goblin, 10, goblin.hp - 10)
    frame(0.2)
    eq(plate_text(), "Goblin no data", "a new fight")
    hit(W.casca, goblin, goblin.hp, 0)
    frame(0.2)
    eq(plate_text(), "Goblin no data", "its last enemy killed: the plate stays")
    frame(2.7)
    eq(plate_text(), "Goblin no data", "2.9 s after it last listed one")
    frame(0.2)
    eq(plate_text(), "", "3 s after: gone")
    eq(M.state.fight ~= nil, true, "the fight goes on")
    eq(M.info().errors, 0, "no error caught")
end)

test("gauges.shown is looked at for the plate even with enemy_hp_numbers off, the boss bar with boss_hp_numbers off",
    function()
    world({ settings = { enemy_info = "full", enemy_hp_numbers = "off", boss_hp_numbers = "off" } })
    bars_scene()
    local M = load()
    gauge(foe("ch220003_00_20", "Goblin", 1101))
    frame()
    eq(plate_text(), "Goblin no data", "the plate")
    eq(numbers(), "", "no HP numbers")
    eq(bar_reads() > 0, true, "the bars read for it")
    boss_bar(foe("ch250000_00", "Griffin", 1303, { hp = 40000, max_hp = 90000 }))
    frame(1)
    eq(plate_text(), "Griffin no data / Goblin no data", "the boss bar's boss too")
    eq(numbers(), "", "still no HP numbers")
    -- the HP numbers on as well: the bars and the boss bar read once a frame for both
    M.state.settings:set("enemy_hp_numbers", "all")
    M.state.settings:set("boss_hp_numbers", "all")
    frame()
    local draws, bosses = #R.calls_of("get_GlobalPosition"), #R.calls_of("get_Size")
    frame()
    eq(#R.calls_of("get_GlobalPosition") - draws, 2, "the overhead bar's and the boss bar's position once each")
    eq(#R.calls_of("get_Size") - bosses, 1, "the boss bar's size once")
    eq(numbers(), "3 000 / 3 000 · 100%|40 000 / 90 000 · 44%", "and their HP numbers")
    eq(plate_text(), "Griffin no data / Goblin no data", "with the plate")
    eq(M.info().errors, 0, "no error caught")
end)

test("the plate lies over the HP numbers, under the damage numbers and the windows; its size from the settings",
    function()
    numbers_world({ enemy_info = "full" })
    bars_scene()
    local M = load()
    local goblin = foe("ch220003_00_20", "Goblin", 1101)
    gauge(goblin)
    W.mode = 2
    frame()
    eq(plate_px(), 14, "14 px at scale 1 and 100 %")
    window_click("dd2dm_snext:enemy_plate_size")
    eq(M.state.settings.values.enemy_plate_size, 1.1, "100 % -> 110 %")
    hit(W.casca, goblin, 10, goblin.hp - 10, at(800, 500))
    frame()
    near(plate_px(), 14 * 1.1, 1e-9, "14 px × 1.1")
    local kit = mod("ui/kit")
    local back, beige, panel = mod("ui/enemy_plate").COLORS.back, mod("ui/enemy_bars").COLORS.text, kit.COLORS.panel
    local casca = kit.actor_color("pawn", 5, 1)
    local hp_at, plate_at, number_at, panel_at
    for i, c in ipairs(ui.calls) do
        if c.layer == "background" then
            if c.fn == "add_text" and c.col == beige then hp_at = hp_at or i end
            if c.fn == "add_rect_filled" and c.col == back then plate_at = plate_at or i end
            if c.fn == "add_text" and c.col & 0xFFFFFF == casca & 0xFFFFFF then number_at = number_at or i end
            if c.fn == "add_rect_filled" and c.col == panel then panel_at = panel_at or i end
        end
    end
    eq(hp_at ~= nil and plate_at ~= nil and number_at ~= nil and panel_at ~= nil, true, "all four drawn")
    eq(hp_at < plate_at, true, "over the HP numbers")
    eq(plate_at < number_at, true, "under the damage numbers")
    eq(number_at < panel_at, true, "under the settings window's panel")
    eq(M.info().errors, 0, "no error caught")
    eq(#M.info().enemy_plate_missing, 0, "no imgui call missing")
end)

test("a new world resets EnemyTable, Weapon, Buildup and the model", function()
    world({ settings = { enemy_info = "full" } })
    bars_scene()
    local M = load()
    local resets = {}
    for _, name in ipairs({ "game/enemy_table", "game/weapon", "ui/enemy_plate", "game/buildup" }) do
        local m = mod(name)
        local reset = m.reset
        m.reset = function(...)
            resets[name] = (resets[name] or 0) + 1
            return reset(...)
        end
    end
    local goblin = foe("ch220003_00_20", "Goblin", 1101)
    gauge(goblin)
    W.mode = 2
    frame()
    hit(W.player, goblin, 100, goblin.hp - 100, nil, { SlashDamage = 100 })
    frame(0.2)
    eq(#M.state.plate.hits, 1, "a hit in the model")
    eq(plate_text(), "Goblin no data / you: Slash", "and on the plate")
    R.method("app.CharacterManager", "get_ManualPlayer", function() return nil end)
    scene_change()
    eq(resets["game/enemy_table"], 1, "EnemyTable reset")
    eq(resets["game/weapon"], 1, "Weapon reset")
    eq(resets["ui/enemy_plate"], 1, "the plate's drawing reset")
    eq(resets["game/buildup"], 1, "the buildup's rises forgotten")
    eq(#M.state.plate.hits, 0, "the model's hits forgotten")
    eq(next(M.state.plate_view.order), nil, "and the order of its kinds")
    eq(M.info().errors, 0, "no error caught")
end)

test("with debug on, the plate's cost is in the debug log at each fight's end", function()
    world({ settings = { enemy_info = "full", debug = true } })
    bars_scene()
    local M = load()
    local goblin = foe("ch220003_00_20", "Goblin", 1101)
    gauge(goblin)
    frame()
    W.mode = 2
    frame()
    hit(W.casca, goblin, 10, goblin.hp - 10)
    for _ = 1, 5 do frame(0.05) end
    end_battle()
    local log = R.files[LOG_FILE] or ""
    eq(lines_with(log, "plate frames="), 1, "one line, after the fight's")
    local frames, builds, avg, max = log:match("plate frames=(%d+) builds=(%d+) avg=([%d.]+)ms max=([%d.]+)ms")
    -- the fight ends in the game step of the last frame, before that frame's plate
    eq(tonumber(frames), 8, "the frames it was shown before the fight's end")
    eq(tonumber(builds) >= 3 and tonumber(builds) < 9, true, "a build every 0.1 s at most: " .. tostring(builds))
    eq(tonumber(avg) <= tonumber(max), true, "the average and the largest, in ms")
    -- the next fight's line counts its own frames: the last one of the fight before, its two
    fight(strike)
    eq(tonumber(R.files[LOG_FILE]:match(".*plate frames=(%d+)")), 3, "counted afresh")
    eq(lines_with(R.files[LOG_FILE], "plate frames="), 2, "a line per fight")
    -- off: not measured
    M.state.settings:set("debug", false)
    local measured = M.state.plate_cost.frames
    for _ = 1, 5 do frame() end
    eq(M.state.plate_cost.frames, measured, "debug off: no frame measured")
    eq(M.info().errors, 0, "no error caught")
end)

-- The debug collector: collect.jsonl ----------------------------------------------------------------------------

local COLLECT_FILE = "DD2DamageMeter/collect.jsonl"
local COLLECT_MAX = 200 * 1024 * 1024
local PYS = "getDamageAdjustRatePys(app.AttackUserData.AttrPhysicsEnum)"
local MGC = "getDamageAdjustRateMgc(app.AttackUserData.ElementType)"

-- The records of collect.jsonl, decoded; of `kind` only when given (a line that is no JSON is left out).
local function collected(kind)
    local out = {}
    for line in (R.files[COLLECT_FILE] or ""):gmatch("[^\n]+") do
        local ok, r = pcall(json_decode, line)
        if ok and type(r) == "table" and (kind == nil or r.kind == kind) then out[#out + 1] = r end
    end
    return out
end

-- `c`'s damage calculator with its enemy data and a table of two states, Normal (a Body r0, a Head r1) and Down (a
-- Body r2); its state in use is the returned table's `prio` (Normal).
local function region_table(c)
    local function part(no, kind, v)
        return R.object("app.IntermediateRegionParam", { _RegionNo = no, _RegionType = kind, _Attr = 0 }, {
            get_RegionNo = function() return no end,
            get_RegionType = function() return kind end,
            [PYS] = function() return v end,
            [MGC] = function() return v end,
        })
    end
    local o = { prio = "Normal", states = { { id = "Normal", parts = { part(0, 1, 0.8), part(1, 0, 1.5) } },
        { id = "Down", parts = { part(2, 1, 1.2) } } } }
    local states = {}
    for i, s in ipairs(o.states) do
        local list = R.list(s.parts, "System.Collections.Generic.List`1<app.IntermediateRegionParam>")
        states[i] = R.object("app.IntermediateRegionStatusParam", {}, {
            get_StatusId = function() return s.id end,
            get_IntermediateRegionParams = function() return list end,
        })
    end
    local list = R.list(states, "System.Collections.Generic.List`1<app.IntermediateRegionStatusParam>")
    local data = R.object("app.IntermediateRegionStatusData", {}, {
        get_IntermediateRegionStatusParams = function() return list end,
    })
    local rsc = R.object("app.RegionStatusCtrl", {}, {
        get_PrioStatusId = function() return o.prio end,
        get_RegionStatusDataProp = function() return data end,
        ["getActiveRegionParam(System.Int32)"] = function(_, no)
            for _, s in ipairs(o.states) do
                if s.id == o.prio then
                    for _, p in ipairs(s.parts) do
                        if p.fields._RegionNo == no then return p end
                    end
                end
            end
            return nil
        end,
    })
    local calc = R.object(EDC, {}, {
        get_RegionStatusCtrl = function() return rsc end,
        get_WeakPointSettings = function() return 64 end,
        get_ResistSettings = function() return 16 end,
    })
    c.methods.get_DamageCalculator = function() return calc end
    return o
end

-- The player holds a weapon (a GameObject named `id`) in his right hand; NowElementType of that hand is o.now. The
-- WeaponElementInfos array is a game array: get_Count answers, get_Item gives nil, get_elements gives the entry.
local function armed(id, o)
    o = o or { now = -1 }
    local go = R.object("via.GameObject", {}, { get_Name = function() return id end })
    local weapon = R.object("app.Weapon", { IsBlunt = false, ElementType = -1, Job = 1 },
        { get_GameObject = function() return go end })
    W.player.methods.get_RightWeapon = function() return weapon end
    W.player.methods.get_WeaponElementController = function()
        local arr = R.array({ R.object("app.WeaponElementControllerBase.WeaponElementInfo",
            { ["<WeaponType>k__BackingField"] = 1, NowElementType = o.now }, {}) },
            "app.WeaponElementControllerBase.WeaponElementInfo[]")
        return R.object("app.WeaponElementController", { WeaponElementInfos = arr }, {})
    end
    return o
end

test("the plate's \"you\" line before the first hit: the weapon's type and the enchant read from its array", function()
    world({ settings = { enemy_info = "full" } })
    bars_scene()
    local M = load()
    local ogre = foe("ch221004_00_01", "Ogre", 1202)
    region_table(ogre)
    gauge(ogre)
    local hand = armed("wp01_000_00", { now = -1 })
    frame()
    eq(plate_text():match("you: .*$"), "you: Slash ×0.8", "no enchant: the weapon's type, the ogre's body value")
    -- fire on the blades (NowElementType 1), still no hit: the enchant on the line, as after hits
    hand.now = 1
    frame(1)
    eq(#M.state.plate.hits, 0, "no hit yet")
    eq(plate_text():match("you: .*$"), "you: Slash ×0.8 · Fire (enchant) ×0.8", "the fire enchant from the weapon")
    -- the enchant over: off the line at the next read
    hand.now = -1
    frame(1)
    eq(plate_text():match("you: .*$"), "you: Slash ×0.8", "the enchant over")
    eq(M.info().errors, 0, "no error caught")
end)

-- The signs at the boss: the clean view ------------------------------------------------------------------------

-- A table as game/enemy_table.lua gives it: a body and a weak head twice as easy to cut, ×1 but for `over`.
local function weak_head(id, over)
    local body, head = {}, {}
    for _, jt in ipairs({ "Slash", "Blow", "Shoot", "Fire", "Ice", "Thunder", "Light", "Magic" }) do
        body[jt] = over[jt] or 1
        head[jt] = body[jt] * 2
    end
    return { chara_id = id, state = "Normal", body = body, parts = { { kind = "weak", mult = head } },
        weak = { { no = 1, part = "head", mult = head } } }
end

-- A griffin under the boss bar, its head its weak part, fire good against it and ice wasted on it, Faint building, its
-- poise up; a goblin under a bar over its head. o = the settings, faint = the Faint of another kind. Returns the mod
-- and w: the griffin, the goblin, b (the boss bar), n (the reads of the tables, the weapon and the enemy data by
-- name).
local function signs_scene(o, faint)
    world({ settings = o })
    bars_scene()
    pause_manager()
    local M = load()
    local w = { n = {} }
    w.griffin = building_boss({ faint or { id = 3, value = 700, max = 1400 } }, { lean = 41841, blown = 41841 })
    w.goblin = foe("ch220003_00_20", "Goblin", 1101)
    w.b = boss_bar(w.griffin)
    w.over = gauge(w.goblin, { x = 300 })
    for _, f in ipairs({ { "game/enemy_table", "read" }, { "game/enemy_table", "cached" }, { "game/weapon", "read" },
                         { "game/enemies", "data" } }) do
        local m = mod(f[1])
        local fn = m[f[2]]
        m[f[2]] = function(c, id, ...)
            local what = f[1]:match("[%w_]+$") .. "." .. f[2] .. (type(id) == "number" and " " .. id or "")
            w.n[what] = (w.n[what] or 0) + 1
            if what == "enemy_table.read 1303" then
                return weak_head(1303, { Fire = 1.5, Ice = 0.4 })
            end
            return fn(c, id, ...)
        end
    end
    return M, w
end

-- What was read in `frames` frames of 0.2 s: "enemy_table.read 1303, statuses, poise, bars" (see signs_scene).
local function read_in(w, frames)
    w.n = {}
    local statuses, poise, bars = buildup_reads(1), poise_reads(), bar_reads()
    for _ = 1, frames do frame(0.2) end
    local out = {}
    for what in pairs(w.n) do out[#out + 1] = what end
    table.sort(out)
    if buildup_reads(1) > statuses then out[#out + 1] = "statuses" end
    if poise_reads() > poise then out[#out + 1] = "poise" end
    if bar_reads() > bars then out[#out + 1] = "bars" end
    return table.concat(out, ", ")
end

-- Whose names the plate shows: those drawn on the background list. (plate_box does not find the plate beside the
-- buildup rows or the signs: their bars' tracks have its backing's colour.)
local function on_plate()
    local out = {}
    for _, c in ipairs(ui.calls_of("add_text")) do
        if c.layer == "background" and (c.text == "Griffin" or c.text == "Goblin") then out[#out + 1] = c.text end
    end
    return table.concat(out, ", ")
end

local ROW = "Head ×2 Fire Ice Unconscious"

test("signs, the default: one row under the boss bar, no plate, no buildup rows; only the boss read", function()
    local M, w = signs_scene({ enemy_hp_numbers = "off", boss_hp_numbers = "off", player_numbers = false })
    eq(M.state.settings.values.enemy_info, "signs", "the default")
    frame()
    eq(buildup_text(), ROW, "the row"); eq(on_plate(), "", "no plate")
    local on_goblin = calls_on({ w.goblin, w.over.comp })
    eq(read_in(w, 5), "enemy_table.read 1303, statuses, bars", "the boss's table and statuses alone, not its poise")
    eq(on_goblin(), 0, "the goblin and what its bar shows not looked at")
    -- drawn every frame, the table looked up at most every 0.1 s, the boss bar read once a frame
    w.n = {}
    local sizes = #R.calls_of("get_Size")
    for _ = 1, 50 do
        frame(0.02)
        eq(buildup_text(), ROW, "every frame")
    end
    local n = w.n["enemy_table.read 1303"]
    eq(n >= 8 and n <= 10, true, "a second of 50 frames: " .. n .. " builds")
    eq(#R.calls_of("get_Size") - sizes, 50, "the boss bar read once a frame")
    eq(M.info().errors, 0, "no error caught"); eq(#M.info().boss_signs_missing, 0, "no imgui call missing")
end)

test("signs: a kind of sign switched off costs no reading that only it needs", function()
    local quiet = { enemy_hp_numbers = "off", boss_hp_numbers = "off", player_numbers = false }
    local function scene(over)
        for k, v in pairs(quiet) do over[k] = v end
        local M, w = signs_scene(over)
        frame()
        return buildup_text(), read_in(w, 5), M
    end
    local row, read = scene({ signs_status = false })
    eq(row, "Head ×2 Fire Ice", "no status"); eq(read, "enemy_table.read 1303, bars", "")
    row, read = scene({ signs_weak = false })
    eq(row, "Ice Unconscious", "no place, nothing green"); eq(read, "enemy_table.read 1303, statuses, bars", "")
    row, read = scene({ signs_weak = false, signs_resist = false })
    eq(row, "Unconscious", "the status alone"); eq(read, "statuses, bars", "no table")
    local M
    row, read, M = scene({ signs_weak = false, signs_resist = false, signs_status = false })
    eq(row, "", "none"); eq(read, "", "nothing, not even the boss bar")
    eq(M.info().errors, 0, "no error caught")
end)

test("the enemies' part off: no plate, no buildup, no signs, nothing read; the HP numbers stay", function()
    local M, w = signs_scene({ enemy_info = "off", player_numbers = false })
    frame()
    eq(buildup_text() .. on_plate(), "", "nothing drawn")
    eq(numbers(), "3 000 / 3 000 · 100%|40 000 / 90 000 · 44%", "the HP numbers are their own settings'")
    eq(read_in(w, 5), "bars", "the bars alone, for the HP numbers")
    hit(W.player, w.goblin, 10, w.goblin.hp - 10, nil, { SlashDamage = 10 })
    eq(#M.state.plate.hits, 0, "no hit fed to the plate")
    -- the HP numbers and the journal off as well: the bars are not read either
    M.state.settings:set("journal", false)
    M.state.settings:set("enemy_hp_numbers", "off")
    M.state.settings:set("boss_hp_numbers", "off")
    frame()
    eq(read_in(w, 5), "", "nothing at all")
    eq(M.info().errors, 0, "no error caught")
end)

test("signs: no row without a boss bar, and nothing read of ordinary enemies, in a fight or not", function()
    local M, w = signs_scene({ enemy_hp_numbers = "off", boss_hp_numbers = "off", player_numbers = false })
    w.b.drawn = false
    frame()
    eq(buildup_text(), "", "no row")
    W.mode = 2
    frame()
    hit(W.player, w.goblin, 10, w.goblin.hp - 10, nil, { SlashDamage = 10 })
    eq(read_in(w, 5), "bars", "the boss bar looked for, nothing else")
    eq(buildup_text() .. on_plate(), "", "nothing drawn"); eq(#M.state.plate.hits, 0, "no hit fed to the plate")
    eq(M.info().errors, 0, "no error caught")
end)

test("signs: the row holds its place HOLD (1 s) after the bar went, without reading the boss; then it goes", function()
    local M, w = signs_scene({ player_numbers = false })
    frame()
    local x = number_call("Head ×2").x
    w.b.drawn = false
    local on_him = calls_on(table.move(w.griffin.status_objects, 1, #w.griffin.status_objects, 2, { w.griffin }))
    w.n = {}
    frame(0.5)
    eq(buildup_text(), ROW, "0.5 s: the same row"); eq(number_call("Head ×2").x, x, "in the same place")
    frame(0.45)
    eq(buildup_text(), ROW, "0.95 s")
    frame(0.1)
    eq(buildup_text(), "", "1.05 s: gone")
    eq(on_him(), 0, "nothing of the boss read meanwhile"); eq(next(w.n), nil, "nor any table")
    w.b.drawn = true
    frame()
    eq(buildup_text(), ROW, "the bar back: the row at once")
    eq(M.info().errors, 0, "no error caught")
end)

test("signs: a status in effect drains while the bar blinks off", function()
    local _, w = signs_scene({ signs_weak = false, signs_resist = false, player_numbers = false },
        { id = 3, value = 0, max = 1400, active = true, remain = 120, frames = 240 }) -- 2 of 4 s left
    local function fill()
        for _, c in ipairs(ui.calls_of("add_rect_filled")) do
            if c.layer == "background" and c.col == mod("ui/buildup_bars").color_of("Faint") then return c.x1 - c.x0 end
        end
        return 0
    end
    frame()
    local full = fill() * 2
    w.b.drawn = false
    frame(0.9)
    near(fill() / full, (2 - 0.9) / 4, 0.02, "0.9 s later")
end)

test("signs: the row of a boss is never another one's; one with no table has no weakness", function()
    local M, w = signs_scene({ player_numbers = false, boss_hp_numbers = "off" })
    frame()
    eq(buildup_text(), ROW, "the griffin's")
    -- the bar goes over to a boss the game gives no CharaID for: no kind of the plate's, whose model stays as it was
    local nobody = char("ch299999_00", { name = "?", hostile = true, hp = 10, max_hp = 10 })
    W.guis = {}
    w.b.drawn = false
    boss_bar(nobody)
    frame(1)
    eq(M.state.plate_view.plate.boss.chara_id, 1303, "the griffin's model kept for its last seconds")
    eq(buildup_text(), "", "no CharaID: not the last boss's row")
    -- then to one with no table
    W.guis = {}
    boss_bar(foe("ch221004_00_01", "Ogre", 1202))
    frame(1)
    eq(M.state.plate_view.plate.boss.chara_id, 1202, "the ogre's model")
    eq(buildup_text(), "", "an unknown table: nothing invented")
    eq(M.info().errors, 0, "no error caught")
end)

-- The boss bar w.b goes over to `c`: the same bar of the game with another target.
local function retarget(w, c)
    c.go.methods["getComponent(System.Type)"] = function(_, t)
        return t ~= nil and t.runtime_type == "app.Character" and c or nil
    end
    w.b.comp.fields.Target, w.b.comp.fields.TargetHitCtrl = c.go, c.hc
end

test("signs: the bar gone over to another boss shows nothing of the first one, from its first frame on", function()
    for _, debug in ipairs({ false, true }) do
        local M, w = signs_scene({ player_numbers = false, boss_hp_numbers = "off", debug = debug })
        local ogre = foe("ch221004_00_01", "Ogre", 1202)
        region_table(ogre)
        frame()
        eq(buildup_text(), ROW, "the griffin's")
        retarget(w, ogre)
        local built = watch_builds(M)
        frame(0.02)
        eq(#built, 1, "built at once"); eq(built[1].boss_id, 1202, "for the ogre")
        eq(buildup_text(), "", "the ogre, with nothing above ×1 and nothing wasted")
        for _ = 1, 4 do frame(0.02) end
        eq(#built, 1, "then at the usual pace")
        retarget(w, w.griffin)
        frame(0.02)
        eq(buildup_text(), ROW, "back: the griffin's at once")
        eq(M.info().errors, 0, "no error caught")
    end
end)

test("signs: a killed boss has none, whether his bar is still drawn or not, with debug on as with it off", function()
    for _, debug in ipairs({ false, true }) do
        for _, drawn in ipairs({ true, false }) do
            local what = (debug and "debug on" or "debug off") .. (drawn and ", the bar drawn" or ", the bar gone")
            local M, w = signs_scene({ player_numbers = false, boss_hp_numbers = "off", debug = debug })
            W.mode = 2
            frame()
            hit(W.player, w.griffin, 100, w.griffin.hp - 100)
            frame(0.02)
            eq(buildup_text(), ROW, what .. ": alive")
            hit(W.player, w.griffin, w.griffin.hp, 0)
            w.b.drawn = drawn
            for _ = 1, 40 do
                frame(0.1)
                eq(buildup_text(), "", what .. ": no row")
            end
            eq(M.info().errors, 0, what .. ": no error caught")
        end
    end
end)

test("signs: a killed boss has none once the fight has closed either; the next boss at his address has his", function()
    -- the battle is over 1 s after the kill, so the fight closes 3 s later; the bar goes at 5 s, or stays
    for _, stays in ipairs({ false, true }) do
        local what = stays and "the bar stays" or "the bar goes"
        local M, w = signs_scene({ player_numbers = false, boss_hp_numbers = "off" })
        W.mode = 2
        frame()
        hit(W.player, w.griffin, 100, w.griffin.hp - 100)
        frame(0.02)
        eq(buildup_text(), ROW, what .. ": alive")
        hit(W.player, w.griffin, w.griffin.hp, 0)
        for i = 1, 80 do
            if i == 10 then W.mode = 0 end
            if i == 50 then w.b.drawn = stays end
            frame(0.1)
            eq(buildup_text(), "", what .. ": no row " .. i / 10 .. " s after the kill")
            if i == 30 then eq(M.info().fighting, true, what .. ": the fight still open") end
            if i == 45 then eq(M.info().fighting, false, what .. ": the fight closed") end
        end
        -- a living boss of the same name where the dead one was: for the mod the same enemy
        w.griffin.hp = 40000
        if stays then W.mode = 2 else w.b.drawn = true end
        frame(0.1)
        eq(M.info().fighting, stays, what .. ": the next fight")
        eq(buildup_text(), ROW, stays and "the next fight opens: his row" or "the bar is back: his row")
        eq(M.info().errors, 0, what .. ": no error caught")
    end
end)

test("signs: while a status in effect drains the row is not built anew each frame, only its time goes on", function()
    local M, w = signs_scene({ player_numbers = false },
        { id = 3, value = 0, max = 1400, active = true, remain = 120, frames = 240 }) -- 2 of 4 s left
    local model = mod("signs_model")
    local build, built = model.build, 0
    model.build = function(...)
        built = built + 1
        return build(...)
    end
    frame()
    w.b.drawn = false -- nothing is read any more: the row stands on the last reads
    frame(0.02)
    local signs, status = M.state.signs.signs, M.state.signs.signs.status
    built = 0
    for i = 2, 40 do
        frame(0.02)
        near(status.remain, 2 - 0.02 * i, 1e-6, "its time left at frame " .. i)
        near(status.share, (2 - 0.02 * i) / 4, 1e-6, "its share")
    end
    eq(built, 0, "not built once"); eq(M.state.signs.signs == signs, true, "the same row")
    eq(signs.status == status, true, "the same status")
    model.build = build
    eq(M.info().errors, 0, "no error caught")
end)

test("signs: a status whose time is over while the bar blinks off makes room for the next one at once", function()
    local _, w = signs_scene({ signs_weak = false, signs_resist = false, player_numbers = false },
        { id = 3, value = 0, max = 1400, active = true, remain = 30, frames = 240 }) -- half a second left
    frame()
    eq(buildup_text(), "Unconscious", "in effect")
    w.b.drawn = false
    frame(0.4)
    eq(buildup_text(), "Unconscious", "0.1 s left")
    frame(0.2)
    eq(buildup_text(), "", "over")
end)

test("signs: none while paused, with the journal open or without the player, and a new world forgets it", function()
    local M, w = signs_scene({ enemy_hp_numbers = "off", boss_hp_numbers = "off", player_numbers = false })
    frame()
    local function none(what)
        eq(read_in(w, 1), "", what .. ": nothing read"); eq(buildup_text(), "", what .. ": nothing drawn")
    end
    W.paused = true
    none("paused")
    W.paused = false
    frame()
    eq(buildup_text(), ROW, "the pause over: back")
    press(F7)
    none("the journal open")
    press(F7)
    eq(buildup_text(), ROW, "closed: back")
    local player = W.player
    W.player = nil
    scene_change()
    frame()
    none("no player: a load")
    W.player, w.b.drawn = player, false
    frame()
    eq(buildup_text(), "", "back within the second: the old world's row is forgotten")
    eq(M.info().errors, 0, "no error caught")
end)

test("the view switched in the settings window: each shows its own at once, what is not shown is forgotten", function()
    local M, w = signs_scene({ player_numbers = false, enemy_hp_numbers = "off", boss_hp_numbers = "off",
        journal = false })
    frame()
    local function to(view)
        window_click("dd2dm_snext:enemy_info")
        eq(M.state.settings.values.enemy_info, view, "the view")
        press(F8)
        ui.drawing_ui = false
        frame(0.2)
    end
    to("full")
    eq(on_plate(), "Griffin, Goblin", "the plate")
    eq(buildup_text():match("^Stagger.*Knock down.*Unconscious 700 / 1 400") ~= nil, true,
        "the rows: " .. buildup_text())
    W.mode = 2
    frame()
    hit(W.player, w.griffin, 10, w.griffin.hp - 10, nil, { SlashDamage = 10 })
    eq(#M.state.plate.hits, 1, "a hit for the plate's line")
    to("off")
    eq(on_plate() .. buildup_text(), "", "nothing"); eq(#M.state.plate.hits, 0, "the hits forgotten")
    eq(mod("game/gauges").count(), 0, "the bars found forgotten"); eq(M.state.plate_view.plate, nil, "and the plate")
    eq(next(M.state.signs), nil, "and the row")
    to("signs")
    eq(buildup_text(), ROW, "the row"); eq(on_plate(), "", "no plate")
    -- a sign switched off and on in the window
    window_set("signs_resist", false)
    frame(0.2)
    eq(buildup_text(), "Head ×2 Fire Unconscious", "no resistance at once")
    window_set("signs_resist", true)
    frame(0.2)
    eq(buildup_text(), ROW, "and back")
    eq(M.info().errors, 0, "no error caught")
end)

test("signs: with debug on the kinds in sight are still met for collect.jsonl", function()
    local M, w = signs_scene({ debug = true, player_numbers = false })
    region_table(w.goblin)
    frame()
    eq(buildup_text(), ROW, "the row alone is drawn"); eq(on_plate(), "", "no plate")
    local names = {}
    for _, r in ipairs(collected("enemy")) do names[#names + 1] = r.name end
    eq(contains(names, "Goblin"), true, "the goblin in sight met: " .. T.str(names))
    eq(M.info().errors, 0, "no error caught")
end)

-- A hit with no attacker on `victim` whose DamageInfo has this DamageType and Flag (a slam: Falls and environment).
local function slam(victim, final, damage_type, flag)
    local di = R.object(DI, { ["<DamageHitController>k__BackingField"] = victim.hc, DamageType = damage_type,
        Flag = flag }, {})
    R.enter(hook(HC, "damageProc"), { R.CTX, slot(victim.hc), slot(di) })
    R.enter(hook(HC, "updateDamage"), { R.CTX, slot(victim.hc), slot(di), R.int_slot(0xFFFFFFFF), R.f32_slot(final),
        R.int_slot(0) })
    victim.hp = victim.hp - final
    R.leave(nil)
    return R.leave(true)
end

-- The player's blow on `victim` through the enemy's defence step, its DamageRate 1 -> `to`.
local function bonus_hit(victim, to)
    hit(W.player, victim, 100, victim.hp - 100, { DamageRate = 1 }, { DamageRate = to, SlashDamage = 100 })
end

local function counts()
    local n = {}
    for _, r in ipairs(collected()) do n[r.kind] = (n[r.kind] or 0) + 1 end
    return string.format("enemy=%d weapon=%d enchant=%d bonus=%d sourceless=%d party_join=%d", n.enemy or 0,
        n.weapon or 0, n.enchant or 0, n.bonus or 0, n.sourceless or 0, n.party_join or 0)
end

test("collect.jsonl: with debug on, what the plate and the hits meet, each once; with debug off or paused nothing",
    function()
    world({ settings = { debug = true } })
    bars_scene()
    pause_manager()
    local M = load()
    local ogre = foe("ch221004_00_01", "Ogre", 1202)
    local ogre_table = region_table(ogre)
    gauge(ogre)
    local hand = armed("wp01_000_00")
    frame()
    eq(counts(), "enemy=1 weapon=1 enchant=1 bonus=0 sourceless=0 party_join=0", "the ogre in sight, the sword")
    local r = collected("enemy")[1]
    eq(r.name, "Ogre", "the ogre"); eq(r.chara_id, 1202, "its kind"); eq(r.state, "Normal", "its state")
    eq(#r.states, 2, "both states"); eq(r.has_body, true, "a Body part"); eq(r.table.body.Slash, 0.8, "the body")
    eq(r.data.weak, 64, "its enemy data")
    eq(collected("weapon")[1].id, "wp01_000_00", "the sword"); eq(collected("weapon")[1].answer.phys, "Slash", "slash")
    for _ = 1, 5 do frame(0.3) end
    eq(counts(), "enemy=1 weapon=1 enchant=1 bonus=0 sourceless=0 party_join=0", "seen: nothing more")
    -- the ogre downed: its new state; an enchant
    ogre_table.prio = "Down"
    hand.now = 3
    frame(1)
    eq(counts(), "enemy=2 weapon=1 enchant=2 bonus=0 sourceless=0 party_join=0", "Down and the enchant")
    eq(collected("enemy")[2].state, "Down", "the state Down"); eq(collected("enchant")[2].value, 3, "Thunder")
    -- the hit path: a goblin out of sight, a blow with a bonus, a slam; each once
    local goblin = foe("ch220003_00_20", "Goblin", 1101)
    region_table(goblin)
    W.mode = 2
    frame()
    bonus_hit(goblin, 3)
    bonus_hit(goblin, 3)
    frame(3.1)                          -- the slams over 3 s after his blows: «Падения и среда»
    slam(goblin, 300, 14, 10753)
    slam(goblin, 300, 14, 10753)
    eq(counts(), "enemy=3 weapon=1 enchant=2 bonus=1 sourceless=1 party_join=0", "each once")
    local b = collected("bonus")[1]
    eq(b.attack, "弱攻撃", "the attack"); eq(b.bonus, 2, "the bonus"); eq(b.rate_before, 1, "the rate before")
    eq(b.victim, "Goblin", "on the goblin"); eq(b.chara_id, 1101, "its kind")
    eq(b.attacker_kind, "player", "the player's")
    local s = collected("sourceless")[1]
    eq(s.damage_type, 14, "DamageType"); eq(s.flag, 10753, "Flag"); eq(s.own, "self", "its own")
    eq(s.damage, 300, "its damage")
    eq(collected("enemy")[3].name, "Goblin", "the goblin met by the hit")
    -- Casca made anew by the game, joined at the next party read
    local old = W.casca
    W.casca = char("ch100000_00", { name = "Casca", chara_id = old.chara_id, hp = 1500, max_hp = 1800 })
    W.pawns = { W.casca }
    frame(1)
    eq(counts(), "enemy=3 weapon=1 enchant=2 bonus=1 sourceless=1 party_join=1", "her join")
    local j = collected("party_join")[1]
    eq(j.name, "Casca", "Casca"); eq(j.old, string.format("0x%X", old.addr), "her old address")
    eq(j.new, string.format("0x%X", W.casca.addr), "the new one")
    -- debug off: nothing
    M.state.settings:set("debug", false)
    local file = R.files[COLLECT_FILE]
    local imp = foe("ch222000_00_01", "Imp", 1303)
    region_table(imp)
    gauge(imp)
    armed("wp02_000_00")
    frame(1)
    bonus_hit(imp, 2)
    slam(imp, 10, 8, 1)
    eq(R.files[COLLECT_FILE], file, "debug off: nothing written")
    -- paused: nothing either, and no game read for it
    M.state.settings:set("debug", true)
    W.paused = true
    frame()
    frame(1)
    bonus_hit(imp, 2)
    slam(imp, 10, 8, 1)
    eq(R.files[COLLECT_FILE], file, "paused: nothing written")
    -- the pause over: the imp, the bow and the next blow and slam
    W.paused = false
    frame()
    bonus_hit(imp, 2)
    frame(3.1)
    slam(imp, 10, 8, 1)
    eq(counts(), "enemy=4 weapon=2 enchant=3 bonus=2 sourceless=2 party_join=1", "all of it now")
    eq(M.info().errors, 0, "no error caught")
end)

test("collect.jsonl: with debug on, the bone of a blow on a weak part or a head; with debug off nothing of it is read",
    function()
    local M, w
    local function blow(who)
        local joint = R.object("via.Joint", {}, { get_Name = function()
            w.names = w.names + 1
            return "Head_0"
        end })
        hit(who, w.ogre, 10, w.ogre.hp - 10, { ["<DamageJointA>k__BackingField"] = joint }, nil, 1)
    end
    for _, debug in ipairs({ false, true }) do
        world({ settings = { debug = debug } })
        bars_scene()
        M, w = load(), { names = 0 }
        w.ogre = foe("ch221004_00_01", "Ogre", 1202)
        region_table(w.ogre)
        W.mode = 2
        frame()
        blow(W.casca)
        blow(W.player)
        eq(#collected("weak_bone"), debug and 1 or 0, "debug " .. tostring(debug) .. ": the ogre's head, once")
        eq(w.names > 0, debug, "its bone read")
        eq(M.info().errors, 0, "no error caught")
    end
    local r = collected("weak_bone")[1]
    eq(r.name, "Ogre", "the ogre"); eq(r.state, "Normal", "its state"); eq(r.no, 1, "the part"); eq(r.type, 0, "a head")
    eq(r.bone, "Head_0", "the bone")
end)

test("collect.jsonl: a slam within 3 s of a friend's hit is a knock record, once per attack and kind, no sourceless one",
        function()
    world({ settings = { debug = true } })
    local M = load()
    local goblin = foe("ch220003_00_20", "Goblin", 1101)
    region_table(goblin)
    W.mode = 2
    frame()
    hit(W.casca, goblin, 100, goblin.hp - 100)
    frame(1)
    slam(goblin, 300, 14, 10753)
    slam(goblin, 200, 14, 10753)
    eq(#collected("knock"), 1, "once per (attack, kind)"); eq(#collected("sourceless"), 0, "no sourceless record")
    local k = collected("knock")[1]
    eq(k.attack, "弱攻撃", "the knocking attack"); eq(k.attacker_kind, "pawn", "a pawn's"); eq(k.attacker, "Casca", "hers")
    near(k.gap, 1, 1e-6, "a second after her blow")
    eq(k.damage, 300, "its damage"); eq(k.removed, 300, "the HP it took")
    eq(k.damage_type, 14, "its DamageType"); eq(k.flag, 10753, "its Flag")
    eq(k.victim, "Goblin", "on the goblin"); eq(k.chara_id, 1101, "its kind")
    frame(3.1)
    slam(goblin, 100, 14, 10753)
    eq(#collected("sourceless"), 1, "over 3 s later: a sourceless one"); eq(#collected("knock"), 1, "no knock")
    eq(M.info().errors, 0, "no error caught")
end)

test("collect.jsonl is kept across game sessions and stops at 200 MB with one debug line", function()
    world({ settings = { debug = true } })
    R.files[COLLECT_FILE] = '{"t":"2026-11-03T20:00:00","kind":"bonus","attack":"earlier"}\n'
    local earlier = R.files[COLLECT_FILE]
    local M = load()
    frame()
    W.mode = 2
    frame()
    bonus_hit(W.goblin, 1.5)
    local file = R.files[COLLECT_FILE]
    eq(file:sub(1, #earlier), earlier, "the earlier session's records kept")
    eq(#collected("bonus"), 2, "this one appended"); eq(M.state.collect_bytes, #file, "its size counted from the file")
    local at_start = string.format("collect.jsonl: %d bytes at start", #earlier)
    eq(lines_with(R.files[LOG_FILE], at_start), 1, "debug.log: its size at the session's first record")
    bonus_hit(W.goblin, 1.8)
    eq(#collected("bonus"), 3, "the next one"); eq(lines_with(R.files[LOG_FILE], "bytes at start"), 1, "said once")
    file = R.files[COLLECT_FILE]
    -- a record that would take it past 200 MB is not written, nor any after it; debug.log says so once
    M.state.collect_bytes = COLLECT_MAX - 50
    bonus_hit(W.goblin, 2)
    bonus_hit(W.goblin, 3)
    slam(W.goblin, 10, 14, 1)
    eq(R.files[COLLECT_FILE], file, "nothing more written")
    eq(lines_with(R.files[LOG_FILE], "collect.jsonl reached 200 MB"), 1, "one debug line")
    eq(M.state.collect_bytes <= COLLECT_MAX, true, "never past 200 MB")
    -- a reload is the same session: still full
    load()
    frame()
    bonus_hit(W.goblin, 4)
    eq(R.files[COLLECT_FILE], file, "full after a reload too")
    eq(lines_with(R.files[LOG_FILE], "200 MB"), 1, "and said once")
    -- a new session whose file is full already: its first record is not written and says so
    world({ settings = { debug = true } })
    R.files[COLLECT_FILE] = "x\n"
    local open = io.open
    io.open = function(path, mode)
        local f = open(path, mode)
        if f and path == COLLECT_FILE then f.seek = function() return COLLECT_MAX - 5 end end
        return f
    end
    M = load()
    frame()
    W.mode = 2
    frame()
    bonus_hit(W.goblin, 1.5)
    io.open = open
    eq(R.files[COLLECT_FILE], "x\n", "nothing written to a full file")
    eq(lines_with(R.files[LOG_FILE], "collect.jsonl reached 200 MB"), 1, "the debug line")
    eq(lines_with(R.files[LOG_FILE], string.format("collect.jsonl: %d bytes at start", COLLECT_MAX - 5)), 1,
        "after the size the file had")
    eq(M.info().errors, 0, "no error caught")
end)

test("Debug as the first setting ever changed: the data folder is made before anything is written into it", function()
    world()
    armed("wp01_000_00")
    -- a fresh install: no data folder; json.dump_file makes it (REFramework), io.open does not
    local folder, lost = false, {}
    local open, dump = io.open, json.dump_file
    io.open = function(path, mode)
        if not folder then
            lost[#lost + 1] = path
            return nil, "No such file or directory"
        end
        return open(path, mode)
    end
    json.dump_file = function(path, values)
        folder = true
        return dump(path, values)
    end
    local M = load()
    frame()
    eq(folder, false, "nothing written with the defaults")
    window_set("debug", true)
    eq(folder, true, "the settings saved at once")
    eq(R.json_files[SETTINGS_FILE].debug, true, "with Debug on")
    -- the settings window still open, its own save not due yet: the player's weapon is looked at
    frame(1)
    eq(T.str(lost), "", "no record or line lost for want of the folder")
    eq(#collected("weapon"), 1, "the weapon's record")
    eq(lines_with(R.files[LOG_FILE], "collect.jsonl: 0 bytes at start"), 1, "and its debug.log line")
    -- another change alone still waits for the window to close
    window_set("journal", false)
    eq(R.json_files[SETTINGS_FILE].journal, true, "not saved yet")
    eq(M.info().errors, 0, "no error caught")
end)

test("with debug and the damage numbers off a hit reads no DamageRate; with debug on it does, for its bonus record",
    function()
    world({ settings = { damage_numbers = false } })
    local M = load()
    frame()
    W.mode = 2
    frame()
    -- the DamageInfo's DamageRate (1 before the step) and its hit point, their reads counted
    local reads = { DamageRate = 0, ["<Position>k__BackingField"] = 0 }
    local function rate()
        return setmetatable({}, { __index = function(_, k)
            if reads[k] then reads[k] = reads[k] + 1 end
            if k == "DamageRate" then return 1 end
        end })
    end
    hit(W.player, W.goblin, 100, W.goblin.hp - 100, rate(), { SlashDamage = 100, DamageRate = 1.5 })
    eq(reads.DamageRate, 0, "debug and the numbers off: no DamageRate read")
    eq(R.files[COLLECT_FILE], nil, "no collect.jsonl")
    M.state.settings:set("debug", true)
    hit(W.player, W.goblin, 100, W.goblin.hp - 100, rate(), { SlashDamage = 100, DamageRate = 1.5 })
    eq(reads.DamageRate, 1, "debug on: read before the step (after it, the step's own value)")
    eq(collected("bonus")[1].bonus, 0.5, "the bonus written")
    eq(reads["<Position>k__BackingField"], 0, "the numbers off: no hit point read")
    eq(M.info().errors, 0, "no error caught")
end)

-- The hit path's read must not fill the plate's table cache.
test("with debug on, a kind hit but never in sight shows on the plate as with debug off", function()
    local function plate_of(debug)
        world({ settings = { enemy_info = "full", debug = debug } })
        bars_scene()
        local M = load()
        local built = watch_builds(M)
        local goblin = foe("ch220003_00_20", "Goblin", 1101)
        region_table(goblin)
        W.mode = 2
        frame()
        hit(W.casca, goblin, 10, goblin.hp - 10)
        frame(0.2)
        local kind = built[#built] and built[#built].kinds[1]
        eq(kind ~= nil and kind.chara_id, 1101, "the goblin listed")
        eq(M.info().errors, 0, "no error caught")
        return plate_text(), kind.table
    end
    local off_text, off_table = plate_of(false)
    local on_text, on_table = plate_of(true)
    eq(#collected("enemy"), 1, "debug on: the collector read the goblin")
    eq(off_table, nil, "debug off: no table for a kind never in sight")
    eq(on_table, nil, "debug on: none either")
    eq(on_text, off_text, "the same plate: " .. off_text)
end)

test("what the signs say of an enemy is kept with its fight while the journal is on", function()
    local function kept(journal)
        world({ settings = { journal = journal, enemy_info = "off", history_file = true } })
        local M = load()
        local goblin = foe("ch220003_00_20", "Goblin", 1101)
        region_table(goblin).states[1].parts[2].fields._Attr = 256 -- the head: a weak part
        frame()
        W.mode = 2
        frame()
        for i = 1, 5 do
            hit(W.casca, goblin, 10, goblin.hp - 10)
            frame(i)
        end
        local reads = #R.calls_of("get_RegionStatusCtrl")
        end_battle()
        frame()
        eq(M.info().errors, 0, "no error caught: " .. tostring(M.info().last_error))
        return M.state.history:get(1), reads
    end
    local snap, reads = kept(true)
    local place = snap.detail.signs.c1101.place
    eq(place.kind, "head", "where to hit it"); near(place.times, 1.9, 1e-6, "×1.9, as under the boss bar")
    eq(reads, 1, "read once, with nothing of it shown in the fight")
    local file = json_decode(R.files[HISTORY_FILE])
    eq(file[1].detail.signs.c1101.place.kind, "head", "and written to history.json")
    snap, reads = kept(false)
    eq(snap.detail.signs, nil, "the journal off: nothing kept"); eq(reads, 0, "nothing read")
end)

test("the signs kept are the usual state's, also of an enemy down at its first hits; debug tells the read's time",
    function()
    for _, debug in ipairs({ true, false }) do
        world({ settings = { enemy_info = "off", debug = debug } })
        local M = load()
        local goblin = foe("ch220003_00_20", "Goblin", 1101)
        local tbl = region_table(goblin)
        tbl.states[1].parts[2].fields._Attr = 256 -- the head: a weak part
        tbl.prio = "Down"
        frame()
        W.mode = 2
        frame()
        for i = 1, 8 do
            if i == 7 then tbl.prio = "Normal" end
            hit(W.casca, goblin, 10, goblin.hp - 10)
            frame(1.1)
        end
        end_battle()
        frame()
        local signs = M.state.history:get(1).detail.signs
        eq(signs and signs.c1101.place.kind, "head", "the weak part it has when it stands")
        local log = R.files[LOG_FILE] or ""
        eq(lines_with(log, "enemy table: "), debug and 1 or 0, "one line for the kind, with debug on alone")
        if debug then
            eq(log:match("enemy table: 1101 read in %d+%.%d%d%dms, state (%a+)"), "Down", "its first read")
        end
        eq(M.info().errors, 0, "no error caught: " .. tostring(M.info().last_error))
    end
end)

-- The plate's cost line is the plate's alone; the collector's meets have their own.
test("with debug on, the collector's meets are timed apart from the plate, in a line of their own after each fight",
    function()
    world({ settings = { debug = true } })
    bars_scene()
    local M = load()
    local ogre = foe("ch221004_00_01", "Ogre", 1202)
    region_table(ogre)
    gauge(ogre)
    -- os.clock stands still but for each meet of the collector, which takes 5 ms
    local C = mod("game/collector")
    local meet, clock, now = C.enemy, os.clock, 0
    os.clock = function() return now end
    C.enemy = function(...)
        now = now + 0.005
        return meet(...)
    end
    frame()
    W.mode = 2
    frame()
    hit(W.casca, ogre, 10, ogre.hp - 10)
    for _ = 1, 5 do frame(0.05) end
    end_battle()
    os.clock, C.enemy = clock, meet
    local log = R.files[LOG_FILE] or ""
    eq(lines_with(log, "collect calls="), 1, "one collector line")
    local plate_max = log:match("plate frames=%d+ builds=%d+ avg=[%d.]+ms max=([%d.]+)ms")
    eq(tonumber(plate_max), 0, "the plate's time holds none of the collector's")
    local calls, avg, max = log:match("collect calls=(%d+) avg=([%d.]+)ms max=([%d.]+)ms")
    eq(tonumber(max), 5, "the collector's largest: one meet"); eq(tonumber(avg), 5, "each meet 5 ms")
    eq(tonumber(calls) >= 3, true, "the plate's meets and the hit's: " .. tostring(calls))
    local fight_at, plate_at = log:find("fight end", 1, true), log:find("plate frames=", 1, true)
    local collect_at = log:find("collect calls=", 1, true)
    eq(fight_at < plate_at and plate_at < collect_at, true, "after the fight's line, next to the plate's")
    -- the next fight counts afresh; with debug off nothing is timed
    fight(strike)
    eq(lines_with(R.files[LOG_FILE], "collect calls="), 2, "a line per fight")
    M.state.settings:set("debug", false)
    local calls_now = M.state.collect_cost.calls
    for _ = 1, 5 do frame(0.3) end
    hit(W.casca, ogre, 10, ogre.hp - 10)
    eq(M.state.collect_cost.calls, calls_now, "debug off: nothing timed")
    eq(M.info().errors, 0, "no error caught")
end)

test("with debug on, the hidden-stats evidence's snapshots are timed apart from the meets, in the collector's line",
    function()
    world({ settings = { debug = true } })
    local M = load()
    local SC = mod("game/stat_check")
    local snapshot, clock, now, snaps = SC.snapshot, os.clock, 0, 0
    -- os.clock stands still but for each snapshot, which takes 3 ms
    os.clock = function() return now end
    SC.snapshot = function(...)
        snaps = snaps + 1
        now = now + 0.003
        return snapshot(...)
    end
    frame()
    for _ = 1, 10 do frame(0.25) end
    eq(snaps, 2, "two snapshots in 2.5 s")
    eq(M.state.collect_cost.samples, 2, "both timed")
    fight(strike)
    os.clock, SC.snapshot = clock, snapshot
    local log = R.files[LOG_FILE] or ""
    eq(lines_with(log, "collect calls="), 1, "one collector line")
    local calls, avg = log:match("collect calls=(%d+) avg=([%d.]+)ms")
    eq(tonumber(calls) > 0 and tonumber(avg), 0, "the meets' time holds none of the snapshots'")
    local samples, sample_avg, sample_max = log:match("samples=(%d+) sample_avg=([%d.]+)ms sample_max=([%d.]+)ms")
    eq(tonumber(samples) + M.state.collect_cost.samples, snaps, "every snapshot counted once")
    eq(tonumber(sample_avg), 3, "each 3 ms"); eq(tonumber(sample_max), 3, "the largest 3 ms")
    -- with debug off nothing is timed
    M.state.settings:set("debug", false)
    local before = M.state.collect_cost.samples
    for _ = 1, 10 do frame(0.5) end
    eq(M.state.collect_cost.samples, before, "debug off: nothing timed")
    eq(M.info().errors, 0, "no error caught")
end)

test("the collector reads nothing in the frames between its looks once its keys are seen", function()
    -- the game calls of 20 frames 0.02 s apart, after the frame that met the ogre and the sword
    local function window(debug)
        world({ settings = { enemy_info = "full", debug = debug } })
        bars_scene()
        local M = load()
        local ogre = foe("ch221004_00_01", "Ogre", 1202)
        region_table(ogre)
        gauge(ogre)
        armed("wp01_000_00")
        frame()
        frame()
        local from = #R.calls
        for _ = 1, 20 do frame(0.02) end
        local sigs = {}
        for i = from + 1, #R.calls do sigs[#sigs + 1] = R.calls[i].sig end
        return sigs, M
    end
    local off = window(false)
    local on, M = window(true)
    eq(#collected("enemy"), 1, "the ogre recorded"); eq(#collected("weapon"), 1, "the sword recorded")
    eq(#off > 0, true, "the plate reads the game in those frames: " .. #off .. " calls")
    eq(#on, #off, "as many game calls with debug on as off")
    eq(table.concat(on, ","), table.concat(off, ","), "the same calls")
    for _, sig in ipairs(on) do
        eq(sig ~= "get_PrioStatusId" and sig ~= "get_RightWeapon" and sig ~= "get_RegionStatusDataProp", true,
            "no look at the table or the weapon: " .. sig)
    end
    eq(M.info().errors, 0, "no error caught")
end)

-- The hidden-stats panel ---------------------------------------------------------------------------------------------

local PLAYER_ID, CASCA_ID, PAWN2_ID = 2891076981, 2283028347, 3459096238
-- The anchors game/hidden_screens.lua gives: the item screens', the guild's (above the header, growing up).
local ITEMS_ANCHOR = { x = 1212, y = 423, width = 470 }
local GUILD_ANCHOR = { x = 967.4, y = 561, width = 600, up = true }
-- Кольцо признания (3502) and Кольцо ликования (3501) as game/hidden_stats.lua reads them: type 1, max health.
local RING_3502 = { special = 1, v1 = 200, v2 = 0, v3 = 0, fields = {} }
local RING_3501 = { special = 1, v1 = 100, v2 = 0, v3 = 0, fields = {} }
-- Стойкость (Job01_01): +45 and +30 % of the base defence.
local AUG_0101 = { v1 = 45, v2 = 30 }

-- A Base as HiddenScreens.base gives it, with this base defence.
local function base_of(who, phys_defence)
    return { who = who, phys_defence = phys_defence, magic_defence = 373.8, strength = 420, magic = 372.2 }
end

-- The hidden-stats screens and the game's numbers faked at the modules' edge (game/hidden_screens.lua and
-- game/hidden_stats.lua have their own tests); the data, the model and the panel's drawing are the mod's own.
-- HiddenScreens.current gives W.hover (its calls counted in W.hs.current, the kinds it was last asked for, sorted, in
-- W.hs.parts); its forget is counted in W.hs.forgotten; base(chara_id) W.bases[chara_id] (each
-- chara_id asked in W.hs.base); ring_job(chara_id) W.jobs[chara_id], else W.jobs.player (the fallback);
-- HiddenStatsGame.ring(id, job) W.rings[id], or W.rings[id](job) when it is a function (each job in W.hs.ring_jobs);
-- augment(name) W.augments[name]; gear(id) W.gear[id]; HiddenFood.food(id) W.food[id]; totals(chara_id) a copy of
-- W.totals[chara_id] (read anew each call, as the game's; the bases 380 and 373.8 and the multipliers 1 unless it says
-- else) and equipped(chara_id)
-- W.equipped[chara_id] (each chara_id asked in W.hs.totals / W.hs.equipped); max_health(chara_id) W.health[chara_id];
-- HiddenFood.clock(id, owner) a copy of W.clocks[id .. " " .. owner] (each such pair asked in W.hs.clocks);
-- HiddenStatsGame.won() W.won (its calls counted in W.hs.won).
local function hidden_screens()
    local HS, HG = mod("game/hidden_screens"), mod("game/hidden_stats")
    W.hs = { current = 0, forgotten = 0, base = {}, ring_jobs = {}, totals = {}, equipped = {}, clocks = {}, won = 0 }
    W.rings, W.augments, W.gear, W.food, W.bases, W.jobs = {}, {}, {}, {}, {}, { player = 4 }
    W.totals, W.equipped, W.health, W.clocks, W.won = {}, {}, {}, {}, nil
    HS.current = function(_, parts)
        W.hs.current = W.hs.current + 1
        local on = {}
        for kind, wanted in pairs(parts) do
            if wanted then on[#on + 1] = kind end
        end
        table.sort(on)
        W.hs.parts = table.concat(on, " ")
        return W.hover
    end
    local forget = HS.forget
    HS.forget = function()
        W.hs.forgotten = W.hs.forgotten + 1
        forget()
    end
    HS.base = function(id)
        W.hs.base[#W.hs.base + 1] = id
        return W.bases[id]
    end
    HS.totals = function(id)
        W.hs.totals[#W.hs.totals + 1] = id
        local t = W.totals[id]
        if t == nil then return nil end
        local out = { phys_base = 380, magic_base = 373.8, phys_factor = 1, magic_factor = 1 }
        for key, v in pairs(t) do out[key] = v end
        return out
    end
    HS.equipped = function(id)
        W.hs.equipped[#W.hs.equipped + 1] = id
        return W.equipped[id]
    end
    HS.max_health = function(id) return W.health[id] end
    HS.ring_job = function(id) return id ~= nil and W.jobs[id] or W.jobs.player end
    HG.ring = function(id, job)
        W.hs.ring_jobs[#W.hs.ring_jobs + 1] = job
        local r = W.rings[id]
        if type(r) == "function" then return r(job) end
        return r
    end
    HG.augment = function(name) return W.augments[name] end
    HG.gear = function(id) return W.gear[id] end
    HG.won = function()
        W.hs.won = W.hs.won + 1
        return W.won
    end
    local HF = mod("game/hidden_food")
    HF.food = function(id) return W.food[id] end
    HF.clock = function(id, owner, t)
        eq(type(t), "number", "the time")
        local key = id .. " " .. tostring(owner)
        W.hs.clocks[#W.hs.clocks + 1] = key
        if W.clocks[key] == nil then return nil end
        local out = {}
        for k, v in pairs(W.clocks[key]) do out[k] = v end
        return out
    end
end

-- A ring hovered on `screen` (`who`, `chara_id`: whose); without `screen`, on the item screen in the player's bag.
local function ring_hover(id, screen, who, chara_id)
    if screen == nil then screen, who, chara_id = "items", "player", PLAYER_ID end
    return { kind = "ring", id = id, screen = screen, who = who, chara_id = chara_id, anchor = ITEMS_ANCHOR }
end

-- A weapon or armour, as a ring; under the card's lower part.
local function gear_hover(id, ...)
    local h = ring_hover(id, ...)
    h.kind = "gear"
    h.anchor = { x = 1212, y = 888, width = 480, bottom = 974, section = { x = 1193.7, y = 888 } }
    return h
end

-- Food or a potion, as a ring; it lies with the one shown.
local function food_hover(id, ...)
    local h = ring_hover(id, ...)
    h.kind = "food"
    h.owner = h.chara_id
    return h
end

local function augment_hover(name, who, chara_id)
    return { kind = "augment", name = name, screen = "augments", who = who, chara_id = chara_id,
             anchor = GUILD_ANCHOR }
end

-- The panel's lines drawn this frame, in order, "name: value" for a row: the texts on the background list in the
-- plate's beige or grey (not SceneText's shadow or outline copies), those at one height joined.
local function hidden_lines()
    local C = mod("ui/enemy_plate").COLORS
    local out, y = {}, nil
    for _, c in ipairs(ui.calls_of("add_text")) do
        if c.layer == "background" and (c.col == C.name or c.col == C.immune) then
            if c.y == y then out[#out] = out[#out] .. ": " .. c.text else out[#out + 1] = c.text end
            y = c.y
        end
    end
    return out
end

local function hidden_text()
    return table.concat(hidden_lines(), " / ")
end

test("paused, Кольцо признания hovered on the item screen: the panel is drawn and the meter is not", function()
    world({ settings = { language = "ru" } })
    pause_manager()
    local M = load()
    hidden_screens()
    frame()
    fight(strike)
    eq(overlay_shown(), true, "the summary")
    eq(hidden_text(), "", "no panel without a hover")
    -- the item screen opens (it pauses the game) with 3502 under the cursor
    W.paused = true
    W.rings[3502] = RING_3502
    W.hover = ring_hover(3502)
    frame()
    eq(overlay_shown(), false, "paused: no meter")
    eq(hidden_text(), "Макс. здоровье: +200", "the ring's panel")
    eq(#ui.calls_of("add_rect_filled") > 0, true, "on its panel")
    frame()
    eq(hidden_text(), "Макс. здоровье: +200", "drawn each frame")
    eq(W.hs.ring_jobs[#W.hs.ring_jobs], 4, "read by the player's vocation")
    -- the screen closes
    W.hover = nil
    frame()
    eq(hidden_text(), "", "no panel")
    eq(M.info().errors, 0, "no error caught")
    eq(#M.info().hidden_stats_missing, 0, "no imgui call missing")
end)

local PARTS = { hidden_augments = "augment", hidden_rings = "ring", hidden_gear = "gear", hidden_food = "food",
    hidden_camp = "camp" }

test("with every part off, HiddenScreens.current is never called; one on, it is, for that; off again, it is forgotten",
    function()
    -- as a file of a version with one switch says it
    world({ settings = { language = "ru", hidden_stats = false } })
    local M = load()
    hidden_screens()
    W.rings[3502] = RING_3502
    W.hover = ring_hover(3502)
    for _ = 1, 5 do frame() end
    eq(W.hs.current, 0, "never called")
    eq(hidden_text(), "", "no panel")
    -- switched on in the settings window
    window_set("hidden_rings", true)
    eq(M.state.settings.values.hidden_rings, true, "on")
    frame()
    eq(W.hs.current > 0, true, "called"); eq(W.hs.parts, "ring", "for the rings alone")
    eq(hidden_text(), "Макс. здоровье: +200", "the panel, by the settings window")
    local forgotten = W.hs.forgotten
    window_set("hidden_rings", false)
    eq(M.state.settings.values.hidden_rings, false, "off")
    eq(M.state.hidden_view.panel, nil, "the panel kept is forgotten")
    eq(W.hs.forgotten > forgotten, true, "and the screens found")
    local calls = W.hs.current
    for _ = 1, 5 do frame() end
    eq(W.hs.current, calls, "not called again")
    eq(hidden_text(), "", "no panel")
    eq(M.info().errors, 0, "no error caught")
end)

test("each part of the hidden stats is switched by itself", function()
    world({ settings = { language = "ru" } })
    local M = load()
    hidden_screens()
    frame()
    eq(W.hs.parts, "augment camp food gear ring", "all of them on")
    for key, kind in pairs(PARTS) do
        window_set(key, false)
        frame()
        eq(W.hs.parts, (("augment camp food gear ring "):gsub(kind .. " ", ""):gsub(" $", "")), key .. " off")
        window_set(key, true)
        frame()
        eq(W.hs.parts, "augment camp food gear ring", key .. " on again")
    end
    eq(M.info().errors, 0, "no error caught")
end)

test("with the journal open: no panel and no screen read; closed: the panel is back", function()
    world({ settings = { language = "ru" } })
    local M = load()
    hidden_screens()
    W.rings[3502] = RING_3502
    W.hover = ring_hover(3502)
    frame()
    eq(hidden_text(), "Макс. здоровье: +200", "the panel")
    local calls = W.hs.current
    press(F7)
    eq(journal_shown(), true, "F7 opens the journal")
    for _ = 1, 3 do frame() end
    eq(W.hs.current, calls, "the screens not read while it is open")
    eq(hidden_text(), "", "no panel")
    press(F7)
    eq(journal_shown(), false, "F7 closes it")
    eq(hidden_text(), "Макс. здоровье: +200", "the panel back")
    eq(M.info().errors, 0, "no error caught")
end)

test("the hover goes from 3502 to 3501: the next frame's panel is 3501's", function()
    world({ settings = { language = "ru" } })
    pause_manager()
    local M = load()
    hidden_screens()
    W.paused = true
    W.rings[3502], W.rings[3501] = RING_3502, RING_3501
    W.hover = ring_hover(3502)
    frame()
    eq(hidden_text(), "Макс. здоровье: +200", "3502")
    W.hover = ring_hover(3501)
    frame()
    eq(hidden_text(), "Макс. здоровье: +100", "3501 at once")
    W.hover = ring_hover(3502)
    frame()
    eq(hidden_text(), "Макс. здоровье: +200", "3502 again")
    eq(M.info().errors, 0, "no error caught")
end)

test("a ring whose number is in the game's code, then a silent one: no stale row", function()
    world({ settings = { language = "ru" } })
    local M = load()
    hidden_screens()
    W.hover = ring_hover(3554) -- Кольцо насмешки: its 1 is in the game's code
    frame()
    eq(hidden_text(), "Урон любого удара: 1", "its one row")
    W.hover = ring_hover(10213) -- Кольцо возвращения: no number to show
    frame()
    eq(hidden_text(), "", "no panel, not the last one")
    W.hover = ring_hover(3554)
    frame()
    eq(hidden_text(), "Урон любого удара: 1", "back")
    eq(M.info().errors, 0, "no error caught")
end)

test("the language set from ru to en between frames: the next frame's text is en", function()
    world({ settings = { language = "ru" } })
    local M = load()
    hidden_screens()
    W.rings[3502] = RING_3502
    W.hover = ring_hover(3502)
    frame()
    eq(hidden_text(), "Макс. здоровье: +200", "ru")
    mod("i18n").set("en")
    frame()
    eq(hidden_text(), "Max Health: +200", "en at once")
    -- through the settings window as well: ru -> en (the language already en), then en -> ru
    window_click("dd2dm_sprev:language")
    eq(M.state.settings.values.language, "en", "the setting en")
    frame()
    eq(hidden_text(), "Max Health: +200", "en still")
    window_click("dd2dm_snext:language")
    eq(mod("i18n").lang(), "ru", "the window's step: en -> ru")
    frame()
    eq(hidden_text(), "Макс. здоровье: +200", "ru again")
    eq(M.info().errors, 0, "no error caught")
end)

test("the panel is built again only when what it shows changed: the thing, whose, the base, the numbers, the language",
    function()
    world({ settings = { language = "ru" } })
    local M = load()
    hidden_screens()
    local Model = mod("hidden_stats_model")
    local panel, builds = Model.panel, 0
    Model.panel = function(...)
        builds = builds + 1
        return panel(...)
    end
    W.augments.Job01_01 = AUG_0101
    W.bases[PLAYER_ID] = base_of("player", 380)
    W.hover = augment_hover("Job01_01", "player", PLAYER_ID)
    for _ = 1, 5 do frame() end
    eq(builds, 1, "built once for five frames")
    eq(hidden_text(), "Физ. защита: сейчас +159", "45 + 30 % × 380")
    W.bases[PLAYER_ID] = base_of("player", 380)
    frame()
    eq(builds, 1, "the same numbers read anew: not built again")
    W.bases[PLAYER_ID] = base_of("player", 400)
    frame()
    eq(builds, 2, "the base changed")
    eq(hidden_lines()[1], "Физ. защита: сейчас +165", "45 + 30 % × 400")
    -- Z on the guild screen: Casca's augments, her own base
    W.bases[CASCA_ID] = base_of("pawn", 375)
    W.hover = augment_hover("Job01_01", "pawn", CASCA_ID)
    frame()
    eq(builds, 3, "whose changed")
    eq(hidden_lines()[1], "Физ. защита: сейчас +158", "45 + 30 % × 375")
    eq(W.hs.base[#W.hs.base], CASCA_ID, "the base of the chara id the screen shows")
    -- the game's numbers read anew
    W.augments.Job01_01 = { v1 = 50, v2 = 30 }
    frame()
    eq(builds, 4, "the numbers changed")
    eq(hidden_lines()[1], "Физ. защита: сейчас +163", "50 + 30 % × 375")
    mod("i18n").set("en")
    frame()
    eq(builds, 5, "the language changed")
    eq(hidden_text(), "Defense: now +163", "en")
    for _ = 1, 3 do frame() end
    eq(builds, 5, "then not again")
    -- another augment
    W.augments.Job01_02 = { v1 = 15, v2 = 0 }
    W.hover = augment_hover("Job01_02", "pawn", CASCA_ID)
    frame()
    eq(builds, 6, "the thing changed")
    eq(hidden_text(), "Max carry weight: +15 kg", "Job01_02")
    eq(M.info().errors, 0, "no error caught")
end)

test("whose unknown: no base is read and the row says the share; a ring with no such row reads none",
    function()
    world({ settings = { language = "ru" } })
    local M = load()
    hidden_screens()
    W.augments.Job01_01 = AUG_0101
    W.bases[PLAYER_ID], W.bases[CASCA_ID] = base_of("player", 380), base_of("pawn", 375)
    W.hover = augment_hover("Job01_01", nil, CASCA_ID)
    frame()
    eq(#W.hs.base, 0, "no base read")
    eq(hidden_text(), "Физ. защита: +45 и +30%", "the share itself")
    W.hover = augment_hover("Job01_01", nil, nil)
    frame()
    eq(#W.hs.base, 0, "nor without a chara id")
    W.rings[3502] = RING_3502
    W.hover = ring_hover(3502)
    frame()
    eq(#W.hs.base, 0, "none for a ring without a share of a stat")
    eq(hidden_text(), "Макс. здоровье: +200", "the ring")
    W.hover = augment_hover("Job01_01", "player", PLAYER_ID)
    frame()
    eq(W.hs.base[1], PLAYER_ID, "known: the base of that chara id")
    eq(hidden_lines()[1], "Физ. защита: сейчас +159", "what it comes to")
    eq(M.info().errors, 0, "no error caught")
end)

test("a ring with a share of a stat reads the base of the one the screen shows", function()
    world({ settings = { language = "ru" } })
    local M = load()
    hidden_screens()
    -- Кольцо нападения (10218, type 44): +20 % of the base strength without pawns
    W.rings[10218] = { special = 44, v1 = 20, v2 = 0, v3 = 0, fields = {} }
    W.bases[PLAYER_ID] = base_of("player", 380)
    W.bases[CASCA_ID] = { who = "pawn", phys_defence = 375, magic_defence = 370, strength = 380, magic = 300 }
    -- the item screen: the player's
    W.hover = ring_hover(10218)
    frame()
    eq(W.hs.base[#W.hs.base], PLAYER_ID, "his base")
    eq(hidden_text(), "Сила без пешек: +84", "20 % × 420")
    -- the equipment screen on Casca: hers, for Кольцо раздора (10224, type 50); Кольцо нападения gives her nothing,
    -- a pawn being in the party, so the share itself
    W.rings[10224] = { special = 50, v1 = 50, v2 = 0, v3 = 0, fields = {} }
    W.hover = ring_hover(10224, "equipment", "pawn", CASCA_ID)
    frame()
    eq(W.hs.base[#W.hs.base], CASCA_ID, "her base")
    eq(hidden_text(), "Сила голыми руками: +190", "50 % × 380")
    W.hover = ring_hover(10218, "equipment", "pawn", CASCA_ID)
    frame()
    eq(hidden_text(), "Сила без пешек: +20%", "the share for a pawn")
    -- her base cannot be read: the share
    local casca = W.bases[CASCA_ID]
    W.bases[CASCA_ID] = nil
    W.hover = ring_hover(10224, "equipment", "pawn", CASCA_ID)
    frame()
    eq(W.hs.base[#W.hs.base], CASCA_ID, "her base asked")
    eq(hidden_text(), "Сила голыми руками: +50%", "unread base")
    W.bases[CASCA_ID] = casca
    frame()
    eq(hidden_text(), "Сила голыми руками: +190", "read again: her number")
    -- whose unknown: no base read
    local asked = #W.hs.base
    W.hover = ring_hover(10218, "equipment", nil, CASCA_ID)
    frame()
    eq(#W.hs.base, asked, "no base read")
    eq(hidden_text(), "Сила без пешек: +20%", "the share")
    eq(M.info().errors, 0, "no error caught")
end)

test("a weapon and armour: their rows by the character shown, by no vocation; no panel while the card has no place",
    function()
    world({ settings = { language = "ru", debug = true } })
    local M = load()
    hidden_screens()
    -- Драконья догма (1010): 5 % of the base strength a hit, 100 % at most
    W.gear[1010] = { v1 = 5, v2 = 100 }
    W.bases[PLAYER_ID] = base_of("player", 380)
    W.bases[CASCA_ID] = { who = "pawn", phys_defence = 375, magic_defence = 370, strength = 380, magic = 300 }
    W.hover = gear_hover(1010)
    frame()
    eq(hidden_text(), "Сила за удар: +21 (макс. +420)", "of his 420")
    eq(#W.hs.ring_jobs, 0, "no ring read"); eq(#W.hs.totals, 0, "nor the totals")
    local back = ui.calls_of("add_rect_filled")
    eq(back[#back].y0 >= 888, true, "under the card")
    W.hover = gear_hover(1010, "equipment", "pawn", CASCA_ID)
    frame()
    eq(hidden_text(), "Сила за удар: +19 (макс. +380)", "of her 380")
    W.hover = gear_hover(1010, "items", nil, nil)
    frame()
    eq(hidden_text(), "", "of no one known: nothing it could say")
    -- the card is still another thing's
    W.hover = gear_hover(1010)
    W.hover.anchor = nil
    frame()
    eq(hidden_text(), "", "no place")
    eq(M.state.hidden_view.panel ~= nil, true, "the panel is ready")
    W.hover = gear_hover(1010)
    frame()
    eq(#hidden_lines(), 1, "drawn when the card is there")
    -- one with no entry of rows and one the game gives nothing for
    W.hover = gear_hover(1513)
    frame()
    eq(hidden_text(), "", "nothing to say")
    W.hover = gear_hover(1100)
    frame()
    eq(hidden_text(), "", "its numbers unread")
    eq(M.info().errors, 0, "no error caught")
end)

test("food: its rows, the poison's by the max health of the one the screen shows", function()
    world({ settings = { language = "ru" } })
    local M = load()
    hidden_screens()
    W.food[2] = { health = 200, later = { days = 2, heal = 40, poison = 1 } }
    W.food[3] = { health = 40, poison = { rate = 0.015, every = 180, longest = 54000 } }
    W.health[PLAYER_ID], W.health[CASCA_ID] = 3100, 2900
    W.hover = food_hover(2)
    frame()
    eq(hidden_text(), "Здоровье: +200 / Станет гнилым яблоком через 2 дня", "a ripened apple")
    W.hover = food_hover(3)
    frame()
    eq(hidden_text(), "Здоровье: +40 / Отравление: -15,5 в секунду, до 15 мин", "a rotten one in his bag")
    W.hover = food_hover(3, "items", "pawn", CASCA_ID)
    frame()
    eq(hidden_text(), "Здоровье: +40 / Отравление: -14,5 в секунду, до 15 мин", "in hers")
    W.hover = food_hover(3, "items", nil, nil)
    frame()
    eq(hidden_text(), "Здоровье: +40", "of no one known: the poison is not guessed")
    eq(#W.hs.ring_jobs, 0, "no ring read"); eq(#W.hs.base, 0, "no base"); eq(#W.hs.totals, 0, "nor the totals")
    W.hover = food_hover(4)
    frame()
    eq(hidden_text(), "", "its numbers unread")
    eq(M.info().errors, 0, "no error caught")
end)

test("food that turns: when the very thing under the cursor does, built again only when that changes", function()
    world({ settings = { language = "en" } })
    local M = load()
    hidden_screens()
    local Model = mod("hidden_stats_model")
    local panel, builds = Model.panel, 0
    Model.panel = function(...)
        builds = builds + 1
        return panel(...)
    end
    W.food[1] = { health = 80, later = { days = 3, heal = 200 } }
    W.clocks["1 " .. PLAYER_ID] = { hours = 53 }
    W.clocks["1 " .. CASCA_ID] = { hours = 5, count = 2, of = 5 }
    W.clocks["1 65535"] = { hours = 30, stored = true }
    W.hover = food_hover(1)
    for _ = 1, 5 do frame() end
    eq(hidden_text(), "Health: +80 / Becomes Ripened Apple in 2 days 5 h", "his")
    eq(builds, 1, "the same time, read anew: built once")
    W.clocks["1 " .. PLAYER_ID] = { hours = 52 }
    frame()
    eq(hidden_lines()[2], "Becomes Ripened Apple in 2 days 4 h", "an hour later"); eq(builds, 2, "built again")
    W.clocks["1 " .. PLAYER_ID] = { hours = 52, count = 1, of = 3 }
    frame()
    eq(hidden_lines()[2], "1 of 3 becomes Ripened Apple in 2 days 4 h", "more of them picked up")
    W.hover = food_hover(1, "items", "pawn", CASCA_ID)
    frame()
    eq(hidden_lines()[2], "2 of 5 become Ripened Apple in 5 h", "hers")
    -- the storage chest's, with him chosen at its left
    W.hover = food_hover(1)
    W.hover.owner = 65535
    frame()
    eq(table.concat(hidden_lines(), " / ", 2), "Becomes Ripened Apple in 1 day 6 h / Does Not Age in Storage",
        "in the chest")
    W.hover = food_hover(1)
    W.clocks["1 " .. PLAYER_ID] = nil
    frame()
    eq(hidden_lines()[2], "Becomes Ripened Apple in 3 days", "its clock unread: a fresh one's")
    -- what does not turn has no clock to read
    local asked = #W.hs.clocks
    W.food[3] = { health = 40 }
    W.hover = food_hover(3)
    frame()
    eq(#W.hs.clocks, asked, "not asked for")
    eq(M.info().errors, 0, "no error caught")
end)

test("a wicked ring: the wins left, the next one at once", function()
    world({ settings = { language = "en" } })
    local M = load()
    hidden_screens()
    W.rings[10238] = { special = 49, v1 = 0, v2 = 0, v3 = 0, fields = {},
        drop = { rate_up = 50, count_up = 4, wins = 100 } }
    W.rings[3502], W.won = RING_3502, 43
    W.hover = ring_hover(10238)
    frame()
    eq(hidden_text(), "Rarest Loot: 5% → 7.3% / Extra Loot Rolls: +4 / Wins to Upgrade: 57 of 100 left", "43 there")
    W.won = 44
    frame()
    eq(hidden_lines()[3], "Wins to Upgrade: 56 of 100 left", "one more")
    W.won = nil
    frame()
    eq(hidden_lines()[3], "Wins to Upgrade: 100", "unread: all it takes")
    local asked = W.hs.won
    W.hover = ring_hover(3502)
    frame()
    eq(W.hs.won, asked, "read only for a ring that takes it")
    eq(M.info().errors, 0, "no error caught")
end)

test("the campfire: the meal's numbers while a meat is chosen, built once a meal, and nothing of them after", function()
    world({ settings = { language = "ru" } })
    local M = load()
    hidden_screens()
    local usual = { attack = 10, defence = 10, stamina = 10, max_health = 0, cold = 30 }
    local words = { attack = "Сила ++++", defence = "Защита ++++", stamina = "Бег +", max_health = "Восстановление" }
    local meal = { usual = usual, set = usual, seconds = 1440, words = words }
    local window = { x = 1000.2, y = 570 }
    local function camp(m) return { kind = "camp", screen = "camp", id = 28, meal = m, anchor = window } end
    W.hover = camp(meal)
    frame()
    eq(hidden_text(), "+10% / +10% / расход -10% / Длительность: 24 мин", "in the game's rows, not paused")
    eq(#ui.calls_of("add_rect_filled", "background"), 0, "no panel")
    local rows = M.state.hidden_view.rows
    W.hover = camp(meal)
    frame()
    eq(M.state.hidden_view.rows, rows, "not built again")
    W.hover = camp({ usual = usual, set = usual, seconds = 1728, words = words })
    frame()
    eq(hidden_text(), "+10% / +10% / расход -10% / Длительность: 28 мин 48 с", "another meal")
    M.state.settings.values.language = "en"
    mod("i18n").set("en")
    frame()
    eq(hidden_text(), "+10% / +10% / use -10% / Duration: 28 min 48 s", "another language")
    W.hover = nil
    frame()
    eq(hidden_text(), "", "nothing left"); eq(next(M.state.hidden_view), nil, "nothing kept")
    -- a ring right after it
    W.hover = camp(meal)
    frame()
    W.rings[3502], W.hover = RING_3502, ring_hover(3502)
    frame()
    eq(hidden_text(), "Max Health: +200", "the ring's panel")
    W.hover = camp(meal)
    frame()
    eq(hidden_text(), "+10% / +10% / use -10% / Duration: 24 min", "and back")
    eq(M.info().errors, 0, "no error caught")
end)

test("the totals and what is on reach the panel, read only for an entry with a row that takes them", function()
    world({ settings = { language = "ru" } })
    local M = load()
    hidden_screens()
    local Model = mod("hidden_stats_model")
    local panel, builds = Model.panel, 0
    Model.panel = function(...)
        builds = builds + 1
        return panel(...)
    end
    -- Стойкость on the player: his totals and his augments, by the chara id shown
    W.augments.Job01_01 = AUG_0101
    W.bases[PLAYER_ID] = base_of("player", 380)
    W.totals[PLAYER_ID] = { phys = 1645, magic = 1494.94 }
    W.equipped[PLAYER_ID] = { augments = { Job01_01 = true, Job05_00 = true }, items = { [3502] = true } }
    W.hover = augment_hover("Job01_01", "player", PLAYER_ID)
    for _ = 1, 3 do frame() end
    eq(hidden_text(), "Физ. защита: сейчас +159 / Физ. урон по тебе: -10%",
        "on him: the 159 is in his 1645")
    eq(W.hs.totals[1], PLAYER_ID, "his totals")
    eq(W.hs.equipped[1], PLAYER_ID, "what he has on")
    eq(builds, 1, "the same totals read anew: built once")
    -- not on him: the 159 comes on top
    W.totals[PLAYER_ID] = { phys = 1486, magic = 1337.8 }
    W.equipped[PLAYER_ID] = { augments = { Job05_00 = true }, items = {} }
    frame()
    eq(builds, 2, "the totals and what is on changed")
    eq(hidden_lines()[2], "Физ. урон по тебе: -10%", "not on him")
    -- what he has on cannot be read: no row of the damage
    W.equipped[PLAYER_ID] = { items = {} }
    frame()
    eq(hidden_text(), "Физ. защита: сейчас +159", "unknown: left out")
    W.equipped[PLAYER_ID] = nil
    frame()
    eq(hidden_text(), "Физ. защита: сейчас +159", "none read: left out")
    -- Кольцо стойкости on Casca's equipment screen: her totals, her gear, the pawn's damage
    W.rings[3509] = { special = 0, v1 = 0, v2 = 0, v3 = 0, fields = { PhysicalDefence = 50 } }
    W.totals[CASCA_ID] = { phys = 1325, magic = 1240 }
    W.equipped[CASCA_ID] = { augments = {}, items = { [2001] = true, [3509] = true } }
    W.hover = ring_hover(3509, "equipment", "pawn", CASCA_ID)
    frame()
    eq(hidden_text(), "Защита: +50 / Получаемый физ. урон: -4%", "on her")
    eq(W.hs.totals[#W.hs.totals], CASCA_ID, "her totals")
    eq(W.hs.equipped[#W.hs.equipped], CASCA_ID, "her gear")
    -- a change of her totals, of the base in them or of the game's multiplier builds it again
    W.totals[CASCA_ID] = { phys = 450, magic = 1240, phys_base = 100 }
    frame()
    eq(hidden_lines()[2], "Получаемый физ. урон: -10%", "450 / 500 with 100 of it base")
    W.totals[CASCA_ID] = { phys = 450, magic = 1240 }
    frame()
    eq(hidden_lines()[2], "Получаемый физ. урон: -14%", "310 / 360 with 380")
    W.totals[CASCA_ID] = { phys = 450, magic = 1240, phys_factor = 1.5 }
    frame()
    eq(hidden_lines()[2], "Получаемый физ. урон: -15%", "415 / 490 with the multiplier")
    -- whose unknown: no row of the damage
    W.hover = ring_hover(3509, "equipment", nil, CASCA_ID)
    frame()
    eq(hidden_text(), "Защита: +50", "nobody's damage is not told")
    -- a ring without such a row: neither is read
    local asked = #W.hs.totals + #W.hs.equipped
    W.rings[3502] = RING_3502
    W.hover = ring_hover(3502)
    for _ = 1, 3 do frame() end
    eq(#W.hs.totals + #W.hs.equipped, asked, "not read for 3502")
    eq(hidden_text(), "Макс. здоровье: +200", "its panel")
    eq(M.info().errors, 0, "no error caught")
end)

test("the attack and the health of the one on the screen reach the panel, and a change of either builds it again",
    function()
    world({ settings = { language = "ru" } })
    local M = load()
    hidden_screens()
    -- Кольцо агрессии: 30 of his 1681, on him; then a stronger weapon
    W.rings[3508] = { special = 5, v1 = 30, v2 = 0, v3 = 0, fields = {} }
    W.totals[PLAYER_ID] = { phys = 1645, magic = 1494.94, attack = 1681, magic_attack = 300 }
    W.equipped[PLAYER_ID] = { augments = {}, items = { [3508] = true } }
    W.hover = ring_hover(3508)
    frame()
    eq(hidden_text(), "Сила: +30 (+1,8% к атаке)", "of his attack")
    W.totals[PLAYER_ID] = { phys = 1645, magic = 1494.94, attack = 1030, magic_attack = 300 }
    frame()
    eq(hidden_text(), "Сила: +30 (+3% к атаке)", "another weapon")
    W.totals[PLAYER_ID] = { phys = 1645, magic = 1494.94 }
    frame()
    eq(hidden_text(), "Сила: +30", "unread: left out")
    -- a rotten apple in her bag: the poison by her health
    W.food[3] = { health = 40, poison = { rate = 0.015, every = 180, longest = 54000 } }
    W.health[PLAYER_ID], W.health[CASCA_ID] = 3100, 2900
    W.hover = food_hover(3, "equipment", "pawn", CASCA_ID)
    frame()
    eq(hidden_lines()[2], "Отравление: -14,5 в секунду, до 15 мин", "hers")
    W.health[CASCA_ID] = 3600
    frame()
    eq(hidden_lines()[2], "Отравление: -18 в секунду, до 15 мин", "more health")
    eq(M.info().errors, 0, "no error caught")
end)

-- app.HumanAbilityID for the tests that read what is on as the game gives it: Job01_00 .. Job10_06 = 4 .. 55.
local ABILITY_IDS = {}
do
    local i = 0
    for job = 1, 10 do
        for slot = 0, job == 10 and 6 or 4 do
            i = i + 1
            ABILITY_IDS[string.format("Job%02d_%02d", job, slot)] = i + 3
        end
    end
end

local STOUT = "Физ. защита: сейчас +159"

-- A world where what the player has on is read by the real HiddenScreens.equipped, the rest of the
-- hidden-stats screens faked as hidden_screens() fakes them: his Human (a Thief, 4) with an AbilityContext whose
-- getAbility(4, slot) is W.slots[slot] (Жизненная сила and Стойкость in No0..No6, the rest 0), and the calculators'
-- dictionary with his calculator, whose getEquipData().Data.Equips is the game array of W.equips (an item id; false:
-- a null entry; "unread": an entry whose get_ItemId gives nothing). His totals 1645 / 1494.94, his base 380;
-- Стойкость's and Кольцо стойкости's (3509) numbers.
local function equipped_world()
    world({ settings = { language = "ru" } })
    R.enum("app.HumanAbilityID", ABILITY_IDS)
    local M = load()
    local HS = mod("game/hidden_screens")
    local equipped = HS.equipped
    hidden_screens()
    HS.equipped = equipped
    W.slots = { [0] = ABILITY_IDS.Job05_00, [1] = 0, [2] = ABILITY_IDS.Job01_01, [3] = 0, [4] = 0, [5] = 0, [6] = 0 }
    W.equips = { 1001, 3509, 0, false }
    local jobs = R.object("app.JobContext", { CurrentJob = 4 })
    local ac = R.object("app.AbilityContext", {}, {
        ["getAbility(app.Character.JobEnum, app.AbilityContext.AbilitySlot)"] = function(_, job, slot)
            if job ~= 4 then return nil end
            return W.slots[slot]
        end,
    })
    local human = R.object("app.Human", { ["<AbilityContext>k__BackingField"] = ac },
        { get_JobContext = function() return jobs end })
    W.player.methods.get_Human = function() return human end
    local calc = R.object("app.PlayerStatusCalculator", {}, {
        getEquipData = function()
            local entries = {}
            for i, id in ipairs(W.equips) do
                entries[i] = id ~= false and R.object("app.ItemDefine.StorageData", {}, {
                    get_ItemId = function() if id ~= "unread" then return id end end,
                }) or false
            end
            local equips = R.array(entries, "app.ItemDefine.StorageData[]")
            return R.object("app.ReadOnlyEquipData", { Data = R.object("app.EquipData", { Equips = equips }) })
        end,
    })
    local dict = R.object("System.Collections.Generic.Dictionary`2<app.CharacterID,app.PlayerStatusCalculator>", {}, {
        GetEnumerator = function()
            local given = false
            return R.object("Enumerator", {}, {
                MoveNext = function()
                    local more = not given
                    given = true
                    return more
                end,
                get_Current = function() return R.object("KeyValuePair", { key = PLAYER_ID, value = calc }) end,
            })
        end,
    })
    local holder = R.object("app.PlayerStatusCalculatorHolder", { Calculators = dict })
    R.method("app.CharacterManager", "get_PlayerStatusCalculatorHolder", function() return holder end)
    W.augments.Job01_01 = AUG_0101
    W.bases[PLAYER_ID] = base_of("player", 380)
    W.totals[PLAYER_ID] = { phys = 1645, magic = 1494.94 }
    W.rings[3509] = { special = 0, v1 = 0, v2 = 0, v3 = 0, fields = { PhysicalDefence = 50 } }
    return M
end

test("an augment slot that reads nothing leaves out the damage taken, never «not on»", function()
    local M = equipped_world()
    W.hover = augment_hover("Job01_01", "player", PLAYER_ID)
    frame()
    eq(hidden_text(), STOUT .. " / Физ. урон по тебе: -10%",
        "every slot read: Стойкость on him")
    W.slots[4] = nil
    frame()
    eq(hidden_text(), STOUT, "slot No4 read nothing: left out")
    -- Стойкость not in the slots read: still unknown, not «not on him»
    W.slots[2] = 0
    frame()
    eq(hidden_text(), STOUT, "a slot unread is never «not on»")
    W.slots[4] = 0
    frame()
    eq(hidden_text(), STOUT .. " / Физ. урон по тебе: -9%",
        "every slot read and Стойкость in none: not on him")
    eq(M.info().errors, 0, "no error caught")
end)

test("an augment id with no name in app.HumanAbilityID leaves out the damage taken", function()
    local M = equipped_world()
    W.slots[5] = 999
    W.hover = augment_hover("Job01_01", "player", PLAYER_ID)
    frame()
    eq(hidden_text(), STOUT, "999 has no name: left out, Стойкость found or not")
    W.slots[2] = 0
    frame()
    eq(hidden_text(), STOUT, "999 might be Стойкость: never «not on»")
    W.slots[2], W.slots[5] = ABILITY_IDS.Job01_01, 0
    frame()
    eq(hidden_text(), STOUT .. " / Физ. урон по тебе: -10%",
        "every id named: there")
    eq(M.info().errors, 0, "no error caught")
end)

test("an Equips entry that cannot be read leaves out the damage taken with the ring", function()
    local M = equipped_world()
    W.totals[PLAYER_ID] = { phys = 1536, magic = 1494.94 }
    W.hover = ring_hover(3509)
    frame()
    eq(hidden_text(), "Защита: +50 / Получаемый физ. урон: -3%",
        "every entry read (a null one is an empty slot): Кольцо стойкости on him")
    W.equips[3] = "unread"
    frame()
    eq(hidden_text(), "Защита: +50", "an entry unread: left out")
    W.equips = { 1001, "unread", false }
    frame()
    eq(hidden_text(), "Защита: +50", "the ring not among those read: never «not on»")
    W.equips = { 1001, 0, false }
    frame()
    eq(hidden_text(), "Защита: +50 / Получаемый физ. урон: -3%",
        "every entry read, the ring in none: not on him")
    eq(M.info().errors, 0, "no error caught")
end)

test("a ring's numbers are read by the vocation of the character the screen shows", function()
    world({ settings = { language = "ru" } })
    local M = load()
    hidden_screens()
    -- Кольцо ограбления (10231): the player a Thief (4), Casca a Warrior (5), the other pawn a Trickster (9)
    W.jobs = { player = 4, [CASCA_ID] = 5, [PAWN2_ID] = 9 }
    local factors = { [4] = 0.4, [5] = 1.0, [9] = 2.5 }
    local raws = {}
    W.rings[10231] = function(job)
        raws[job] = raws[job] or { special = 57, v1 = 0, v2 = 0, v3 = 0, fields = {},
                                   pickpocket = { base = 1.5, factor = factors[job] } }
        return raws[job]
    end
    W.hover = ring_hover(10231, "equipment", "pawn", CASCA_ID)
    frame()
    eq(W.hs.ring_jobs[#W.hs.ring_jobs], 5, "Casca's vocation")
    eq(hidden_text(), "Шанс реликвии за удар: 1,5%", "her factor: 1.5 × 1")
    -- C: the next pawn, a pawn too: built again by her own numbers
    W.hover = ring_hover(10231, "equipment", "pawn", PAWN2_ID)
    frame()
    eq(W.hs.ring_jobs[#W.hs.ring_jobs], 9, "the other pawn's vocation")
    eq(hidden_text(), "Шанс реликвии за удар: 3,75%", "her factor")
    -- the item screen: the player's
    W.hover = ring_hover(10231)
    frame()
    eq(W.hs.ring_jobs[#W.hs.ring_jobs], 4, "the player's vocation")
    eq(hidden_text(), "Шанс реликвии за удар: 0,6%", "his factor")
    eq(M.info().errors, 0, "no error caught")
end)

test("the item screen counts a ring in a pawn's bag for that pawn; a bag of no one known gets the share", function()
    world({ settings = { language = "ru" } })
    local M = load()
    hidden_screens()
    W.bases[PLAYER_ID] = base_of("player", 380)
    W.bases[CASCA_ID] = { who = "pawn", phys_defence = 375, magic_defence = 370, strength = 380, magic = 300 }
    W.jobs = { player = 4, [CASCA_ID] = 5 }
    -- Кольцо раздора (10224, type 50): +50 % of the base strength bare-handed
    W.rings[10224] = { special = 50, v1 = 50, v2 = 0, v3 = 0, fields = {} }
    W.hover = ring_hover(10224)
    frame()
    eq(hidden_text(), "Сила голыми руками: +210", "in his bag: his")
    -- Casca's tab on the item screen: hers
    W.hover = ring_hover(10224, "items", "pawn", CASCA_ID)
    frame()
    eq(W.hs.base[#W.hs.base], CASCA_ID, "her base")
    eq(W.hs.ring_jobs[#W.hs.ring_jobs], 5, "read by her vocation")
    eq(hidden_text(), "Сила голыми руками: +190", "in her bag: 50 % × 380")
    -- Кольцо стойкости (3509) in her bag: her defence, her gear, the pawn's damage (his are there too, to be
    -- seen if they were taken)
    W.rings[3509] = { special = 0, v1 = 0, v2 = 0, v3 = 0, fields = { PhysicalDefence = 50 } }
    W.totals[PLAYER_ID] = { phys = 1645, magic = 1494.94 }
    W.equipped[PLAYER_ID] = { augments = {}, items = {} }
    W.totals[CASCA_ID] = { phys = 1325, magic = 1240 }
    W.equipped[CASCA_ID] = { augments = {}, items = { [2001] = true, [3509] = true } }
    W.hover = ring_hover(3509, "items", "pawn", CASCA_ID)
    frame()
    eq(W.hs.totals[#W.hs.totals], CASCA_ID, "her totals")
    eq(W.hs.equipped[#W.hs.equipped], CASCA_ID, "her gear")
    eq(hidden_text(), "Защита: +50 / Получаемый физ. урон: -4%", "on her")
    -- the bag's owner unknown: no base read, the share; no damage
    local bases = #W.hs.base
    W.hover = ring_hover(10224, "items", nil, nil)
    frame()
    eq(#W.hs.base, bases, "no base read")
    eq(hidden_text(), "Сила голыми руками: +50%", "the share, not his number")
    W.hover = ring_hover(3509, "items", nil, nil)
    frame()
    eq(hidden_text(), "Защита: +50", "no damage, not his")
    eq(M.info().errors, 0, "no error caught")
end)

test("a ring on the item screen of no one known is read with no vocation: its row for none",
    function()
    world({ settings = { language = "ru" } })
    local M = load()
    hidden_screens()
    W.jobs = { player = 4, [CASCA_ID] = 5 }
    local factors = { [4] = 0.4, [5] = 1.0 }
    -- Кольцо ограбления (10231): each read noted by its vocation ("none" without one)
    local reads = {}
    W.rings[10231] = function(job)
        reads[#reads + 1] = job or "none"
        return { special = 57, v1 = 0, v2 = 0, v3 = 0, fields = {},
                 pickpocket = { base = 1.5, factor = job and factors[job] or nil } }
    end
    W.hover = ring_hover(10231, "items", "pawn", CASCA_ID)
    frame()
    eq(reads[#reads], 5, "her bag: her vocation")
    eq(hidden_text(), "Шанс реликвии за удар: 1,5%", "her factor")
    W.hover = ring_hover(10231, "items", nil, nil)
    frame()
    eq(reads[#reads], "none", "no one known: no vocation, not his")
    eq(hidden_text(), "Базовый шанс реликвии: 1,5%", "the base chance alone, no factor")
    -- the equipment screen without a readable character: as before, the player's vocation
    W.hover = ring_hover(10231, "equipment", nil, nil)
    frame()
    eq(reads[#reads], 4, "the equipment screen: unchanged")
    eq(hidden_text(), "Шанс реликвии за удар: 0,6%", "his factor")
    eq(M.info().errors, 0, "no error caught")
end)

test("a new world resets the hidden-stats modules and forgets the panel kept", function()
    world({ settings = { language = "ru" } })
    local M = load()
    local resets = {}
    for _, name in ipairs({ "game/hidden_screens", "game/hidden_stats", "game/hidden_food",
        "ui/hidden_stats" }) do
        local m = mod(name)
        local reset = m.reset
        m.reset = function(...)
            resets[name] = (resets[name] or 0) + 1
            return reset(...)
        end
    end
    hidden_screens()
    W.rings[3502] = RING_3502
    W.hover = ring_hover(3502)
    frame()
    eq(M.state.hidden_view.panel ~= nil, true, "a panel kept")
    R.method("app.CharacterManager", "get_ManualPlayer", function() return nil end)
    scene_change()
    eq(resets["game/hidden_screens"], 1, "the screens forgotten")
    eq(resets["game/hidden_stats"], 1, "the game's numbers read forgotten")
    eq(resets["game/hidden_food"], 1, "food's too")
    eq(resets["ui/hidden_stats"], 1, "the panel's drawing reset")
    eq(M.state.hidden_view.panel, nil, "the panel kept forgotten")
    eq(M.info().errors, 0, "no error caught")
end)

test("with debug on, the panel's cost is in the debug log each time it stops being shown, HiddenScreens.current's "
    .. "time included", function()
    world({ settings = { language = "ru", debug = true } })
    local M = load()
    hidden_screens()
    W.rings[3502] = RING_3502
    -- os.clock stands still but for HiddenScreens.current, which takes 1 ms
    local HS = mod("game/hidden_screens")
    local current, clock, now = HS.current, os.clock, 0
    os.clock = function() return now end
    HS.current = function(...)
        now = now + 0.001
        return current(...)
    end
    frame()
    frame()
    local before = R.files[LOG_FILE] or ""
    W.hover = ring_hover(3502)
    for _ = 1, 3 do frame() end
    local during = R.files[LOG_FILE] or ""
    W.hover = nil
    frame()
    local first = R.files[LOG_FILE] or ""
    -- a second look at the ring
    W.hover = ring_hover(3502)
    frame()
    frame()
    W.hover = nil
    frame()
    os.clock = clock
    local log = R.files[LOG_FILE] or ""
    eq(lines_with(before, "hidden stats"), 0, "nothing hovered yet: no line")
    eq(lines_with(during, "hidden stats"), 0, "none while it is shown")
    eq(lines_with(first, "hidden stats"), 1, "one when it stops")
    local pattern = "hidden stats frames=(%d+) builds=(%d+) avg=([%d.]+)ms max=([%d.]+)ms idle=(%d+) "
        .. "idle_avg=([%d.]+)ms idle_max=([%d.]+)ms"
    local frames, builds, avg, max, idle, idle_avg, idle_max = first:match(pattern)
    eq(tonumber(frames), 3, "the frames it was shown")
    eq(tonumber(builds), 1, "built once")
    eq(avg, "1.000", "HiddenScreens.current's time in each frame"); eq(max, "1.000", "the largest")
    eq(tonumber(idle), 2, "the frames before with nothing hovered")
    eq(idle_avg, "1.000", "their time: HiddenScreens.current's"); eq(idle_max, "1.000", "the largest")
    eq(lines_with(log, "hidden stats"), 2, "a line per look")
    frames, builds, avg, max, idle = log:match(".*" .. pattern)
    eq(tonumber(frames), 2, "counted afresh"); eq(tonumber(builds), 1, "built again for the new look")
    eq(tonumber(idle), 1, "the frame it stopped in, then idle")
    -- debug off: nothing measured, nothing written
    M.state.settings:set("debug", false)
    local cost = M.state.hidden_cost
    local idle_now = cost.idle
    W.hover = ring_hover(3502)
    frame()
    W.hover = nil
    frame()
    eq(M.state.hidden_cost.frames, 0, "debug off: no frame measured")
    eq(M.state.hidden_cost.idle, idle_now, "nor an idle one")
    eq(lines_with(R.files[LOG_FILE] or "", "hidden stats"), 2, "no line")
    eq(M.info().errors, 0, "no error caught")
end)

test("with debug on, the first time a screen's panel is placed by an anchor with a part fallen back, debug.log names "
    .. "the parts, once per screen", function()
    world({ settings = { language = "ru", debug = true } })
    local M = load()
    hidden_screens()
    W.rings[3502] = RING_3502
    W.augments.Job05_00 = { v1 = 200, v2 = 0 }
    -- a hover whose anchor's parts read as `read` says (true: read, false: fell back)
    local function with(hover, x, y, width, read)
        hover.anchor = { x = x, y = y, width = width, up = hover.anchor.up, read = read }
        return hover
    end
    local function log() return R.files[LOG_FILE] or "" end
    W.hover = with(ring_hover(3502), 1212, 423, 480, { x = true, y = true, width = true })
    frame()
    eq(lines_with(log(), "anchor fell back"), 0, "every part read: no line")
    -- the item screen's width fell back
    W.hover = with(ring_hover(3502), 1212, 423, 470, { x = true, y = true, width = false })
    for _ = 1, 3 do frame() end
    eq(lines_with(log(), "hidden stats: items anchor fell back: width (x=1212 y=423 width=470)"), 1,
        "one line naming the part and the place taken")
    W.hover = nil
    frame()
    W.hover = with(ring_hover(3502), 1212, 423, 470, { x = true, y = true, width = false })
    frame()
    eq(lines_with(log(), "anchor fell back"), 1, "once for the screen, however often it is shown")
    -- the guild: its own line
    W.hover = with(augment_hover("Job05_00", "player", PLAYER_ID), 967.4, 567, 600,
        { x = true, y = false, width = false })
    frame()
    eq(lines_with(log(), "hidden stats: augments anchor fell back: y, width (x=967.4 y=567 width=600)"), 1,
        "the guild's line")
    -- a hover with no panel (a ring with no number to show) places nothing: no line
    W.hover = with(ring_hover(10213, "equipment", "player", PLAYER_ID), 1212, 423, 470,
        { x = false, y = true, width = true })
    frame()
    eq(lines_with(log(), "equipment anchor"), 0, "no panel shown: no line")
    -- debug off: nothing written, nothing noted; on again, the first time it is shown
    M.state.settings:set("debug", false)
    W.hover = with(ring_hover(3502, "equipment", "player", PLAYER_ID), 1212, 423, 470,
        { x = false, y = true, width = true })
    frame()
    eq(lines_with(log(), "equipment anchor"), 0, "debug off: no line")
    M.state.settings:set("debug", true)
    frame()
    eq(lines_with(log(), "hidden stats: equipment anchor fell back: x (x=1212 y=423 width=470)"), 1, "on again: written")
    frame()
    eq(lines_with(log(), "anchor fell back"), 3, "one line per screen")
    eq(M.info().errors, 0, "no error caught")
end)

-- The hidden-stats evidence -------------------------------------------------------------------------------------------

-- game/stat_check.lua faked at the module's edge (it has its own tests): snapshot() gives W.snap and W.why, each call
-- counted in W.snaps. The collector is the mod's own.
local function stat_snapshots()
    local SC = mod("game/stat_check")
    W.snaps = 0
    SC.snapshot = function()
        W.snaps = W.snaps + 1
        return W.snap, W.why
    end
end

-- A snapshot of the Warfarer with these rings and this max HP.
local function stat_snap(rings, hp_max)
    return { numbers = { ["total.BasicDefence"] = 380, ["total.AdditionalDefence"] = 159,
                         ["total.ArmorDefence"] = 1106, hp_max = hp_max },
             equipped = { job = 10, augments = { "Job01_01", "Job05_00" }, rings = rings, items = { 1001, 2001 } } }
end

test("hidden-stats evidence: with debug on and the game not paused, a snapshot at most every 2 s and 1 s after a "
    .. "pause's end (none before it); paused or with debug off, none", function()
    world({ settings = { debug = true } })
    pause_manager()
    local M = load()
    stat_snapshots()
    frame()
    eq(W.snaps, 1, "the first frame")
    for _ = 1, 9 do frame(0.2) end
    eq(W.snaps, 1, "not again within 2 s")
    frame(0.2)
    eq(W.snaps, 2, "2 s after the last")
    -- a short pause (a menu): none in it, one 1 s after its end (quitting from the pause menu ends a pause as the
    -- world starts going), before 2 s are over
    frame(0.2)
    W.paused = true
    frame(0.2)
    frame(0.2)
    eq(W.snaps, 2, "paused: none")
    W.paused = false
    frame(0.2)
    eq(W.snaps, 2, "the first frame after the pause: none")
    frame(0.5)
    eq(W.snaps, 2, "0.5 s after it: none")
    frame(0.6)
    eq(W.snaps, 3, "1 s after the pause's end, 1.9 s after the last")
    frame(0.2)
    eq(W.snaps, 3, "then 2 s apart again")
    -- a long one: none however long, and none in the second after it, though the last was long ago
    W.paused = true
    for _ = 1, 10 do frame(1) end
    eq(W.snaps, 3, "paused 10 s: none")
    W.paused = false
    frame()
    frame(0.5)
    eq(W.snaps, 3, "not at once, though the last is 10 s old")
    frame(0.6)
    eq(W.snaps, 4, "1 s after it")
    -- debug off: none
    M.state.settings:set("debug", false)
    for _ = 1, 10 do frame(1) end
    eq(W.snaps, 4, "debug off: none")
    M.state.settings:set("debug", true)
    frame()
    eq(W.snaps, 5, "on again: at once")
    eq(M.info().errors, 0, "no error caught")
end)

test("hidden-stats evidence: a ring changed on the paused equipment screen is one stat_check record, written 1 s "
    .. "after the pause's end", function()
    world({ settings = { debug = true } })
    pause_manager()
    local M = load()
    stat_snapshots()
    W.snap = stat_snap({ 10223, 10227 }, 3100)
    frame()
    frame(2)
    eq(W.snaps, 2, "two looks"); eq(#collected("stat_check"), 0, "nothing changed")
    -- the equipment screen pauses the game: Кольцо признания in place of Кольцо бескорыстия, max HP 3100 -> 3300
    W.paused = true
    frame()
    W.snap = stat_snap({ 3502, 10227 }, 3300)
    for _ = 1, 5 do frame(1) end
    eq(#collected("stat_check"), 0, "none while paused")
    W.paused = false
    frame()
    eq(#collected("stat_check"), 0, "none at the first frame after the pause")
    frame(1)
    local list = collected("stat_check")
    eq(#list, 1, "one record 1 s after the pause's end")
    local r = list[1]
    eq(T.str(r.added), "3502", "Кольцо признания in"); eq(T.str(r.removed), "10223", "Кольцо бескорыстия out")
    eq(r.changed.hp_max.from, 3100, "max HP from 3100"); eq(r.changed.hp_max.to, 3300, "to 3300")
    eq(r.job, 10, "the Warfarer")
    for _ = 1, 5 do frame(1) end
    eq(#collected("stat_check"), 1, "the same snapshot after it: no more")
    eq(M.info().errors, 0, "no error caught")
end)

test("the journal open in a pause: no weapon look and no evidence snapshot in it, the snapshot 1 s after its end; "
    .. "the journal back", function()
    world({ settings = { debug = true } })
    pause_manager()
    local M = load()
    stat_snapshots()
    armed("wp01_000_00")
    frame()
    fight(strike)
    eq(overlay_shown(), true, "the summary")
    eq(#collected("weapon"), 1, "the sword seen")
    -- the journal open, then the pause menu, a bow taken meanwhile
    press(F7)
    eq(journal_shown(), true, "the journal")
    W.paused = true
    frame()
    local snaps = W.snaps
    eq(M.state.paused, true, "the pause read with the journal open")
    armed("wp02_000_00")
    for _ = 1, 5 do frame(1) end
    eq(W.snaps, snaps, "no snapshot in the pause")
    eq(#collected("weapon"), 1, "no weapon look in the pause")
    eq(journal_shown(), false, "no journal over the menu")
    eq(overlay_shown(), false, "no meter either")
    eq(M.state.hidden, false, "its hidden state untouched")
    -- the pause ends with the journal open (quitting to the title ends it as the world starts going): none in the
    -- second after it, one then
    W.paused = false
    frame()
    eq(M.state.paused, false, "the pause's end read with the journal open")
    eq(W.snaps, snaps, "none at the first frame after the pause")
    eq(#collected("weapon"), 2, "the bow seen")
    frame(0.5)
    eq(W.snaps, snaps, "none 0.5 s after it")
    frame(0.6)
    eq(W.snaps, snaps + 1, "one 1 s after it")
    eq(journal_shown(), true, "the journal is back")
    -- the pause menu again: none in it either
    frame(2)
    W.paused = true
    frame()
    snaps = W.snaps
    for _ = 1, 5 do frame(1) end
    eq(W.snaps, snaps, "paused with the journal open: none")
    W.paused = false
    frame()
    eq(journal_shown(), true, "the pause over: the journal")
    frame(0.5)
    eq(W.snaps, snaps, "none 0.5 s after the pause's end")
    frame(0.6)
    eq(W.snaps, snaps + 1, "one 1 s after it")
    eq(M.info().errors, 0, "no error caught")
end)

test("hidden-stats evidence: augments that cannot be read are told in debug.log once a game session", function()
    world({ settings = { debug = true } })
    local M = load()
    stat_snapshots()
    W.snap = stat_snap({ 10223, 10227 }, 3100)
    frame()
    local told = "stat_check: the augment slots cannot be read (getAbility gave nothing for all 7)"
    eq(lines_with(R.files[LOG_FILE] or "", told), 0, "readable: no line")
    -- a snapshot that is nil for another reason (no calculator...) says nothing
    W.snap = nil
    frame(2)
    eq(lines_with(R.files[LOG_FILE] or "", "stat_check:"), 0, "no line for another reason")
    -- getAbility gives nothing for all 7 slots: no snapshot
    W.snap, W.why = nil, "augments"
    for _ = 1, 5 do frame(2) end
    eq(W.snaps, 7, "looked every 2 s")
    eq(lines_with(R.files[LOG_FILE], told), 1, "one line, not one a look")
    -- readable again, then not: still the one line in this game session
    W.snap, W.why = stat_snap({ 10223, 10227 }, 3100), nil
    frame(2)
    W.snap, W.why = nil, "augments"
    frame(2)
    eq(lines_with(R.files[LOG_FILE], told), 1, "once a game session")
    eq(#collected("stat_check"), 0, "no record")
    eq(M.info().errors, 0, "no error caught")
end)

test("hidden-stats evidence: Debug off and on again starts afresh: what changed while it was off is no record",
    function()
    world({ settings = { debug = true } })
    local M = load()
    stat_snapshots()
    W.snap = stat_snap({ 10223, 10227 }, 3100)
    frame()
    eq(W.snaps, 1, "a snapshot")
    window_set("debug", false)
    eq(M.state.settings.values.debug, false, "Debug off in the settings window")
    -- while it is off: a ring changed and the numbers with it (and a meal, a level up...)
    W.snap = stat_snap({ 3502, 10227 }, 3300)
    for _ = 1, 5 do frame(1) end
    eq(W.snaps, 1, "none while it is off")
    window_set("debug", true)
    eq(M.state.settings.values.debug, true, "on again")
    frame(2)
    eq(W.snaps >= 2, true, "looked again")
    eq(#collected("stat_check"), 0, "no record of what changed while it was off")
    -- the next change is one, against the snapshot taken after it came on
    W.snap = stat_snap({ 3501, 10227 }, 3000)
    frame(2)
    local list = collected("stat_check")
    eq(#list, 1, "the next change is one")
    eq(T.str(list[1].removed), "3502", "from the ring worn when Debug came on")
    eq(M.info().errors, 0, "no error caught")
end)

test("hidden-stats evidence: a new world (a loaded save) is no equipment change", function()
    world({ settings = { debug = true } })
    local M = load()
    stat_snapshots()
    W.snap = stat_snap({ 10223, 10227 }, 3100)
    frame()
    -- a save loaded: the player gone at a scene change, then back with other rings and numbers
    local player = W.player
    R.method("app.CharacterManager", "get_ManualPlayer", function() return nil end)
    scene_change()
    R.method("app.CharacterManager", "get_ManualPlayer", function() return player end)
    W.snap = stat_snap({ 3501 }, 2500)
    frame(2)
    eq(W.snaps, 2, "looked again")
    eq(#collected("stat_check"), 0, "no record for the loaded save")
    W.snap = stat_snap({ 3502 }, 2600)
    frame(2)
    eq(#collected("stat_check"), 1, "the next change is one")
    eq(T.str(collected("stat_check")[1].removed), "3501", "from the loaded save's ring")
    eq(M.info().errors, 0, "no error caught")
end)

-- No game object kept across a scene change --------------------------------------------------------------------------

-- A screen of the hidden-stats panel in the scene of bars_scene (the item screen, ui060301_00), not drawn: the real
-- game/hidden_screens.lua finds and keeps it, and asks its GameObject each frame whether it is drawn.
local function item_gui()
    R.type("app.ui060301_00")
    local s = { drawn = false }
    s.comp = R.object("app.ui060301_00", {})
    s.go = R.object("via.GameObject", {}, {
        get_Name = function() return "ui060301_00" end,
        get_DrawSelf = function() return s.drawn end,
        ["getComponent(System.Type)"] = function() return s.comp end,
    })
    s.gui = R.object("via.gui.GUI", {}, { get_GameObject = function() return s.go end })
    W.guis[#W.guis + 1] = s.gui
    return s
end

test("without a player character nothing kept is read and the screens and bars kept are dropped; when he is "
    .. "back they are found again", function()
    world()
    bars_scene()
    local M = load()
    local bar = gauge(W.goblin)
    local screen = item_gui()
    frame()
    local HS, gauges = mod("game/hidden_screens"), mod("game/gauges")
    eq(HS.kept(), 1, "the item screen kept")
    eq(gauges.count(), 1, "the bar kept")
    eq(numbers(), "3 053 / 3 700 · 83%", "the bar's numbers")
    local asked = calls_on({ screen.go, screen.gui, bar.go, bar.gui, bar.panel })
    frame()
    eq(asked() > 0, true, "while the world is there, both are asked each frame")
    -- the world goes (a title screen, a load): the objects kept may be destroyed under the mod from now on
    local player = W.player
    W.player = nil
    asked = calls_on({ screen.go, screen.gui, bar.go, bar.gui, bar.panel, player })
    for _ = 1, 30 do frame(0.1) end
    eq(asked(), 0, "nothing kept is asked: the screen, the bar, the player's character")
    eq(HS.kept(), 0, "no screen kept")
    eq(gauges.count(), 0, "no bar kept")
    eq(numbers(), "", "nothing drawn")
    eq(M.info().errors, 0, "no error caught")
    -- he is back: looked for again at once
    W.player = player
    frame()
    eq(HS.kept(), 1, "the screen found again")
    eq(gauges.count(), 1, "the bar found again")
    eq(numbers(), "3 053 / 3 700 · 83%", "drawn again")
    eq(M.info().errors, 0, "no error caught")
end)

test("a scene-type change drops the screens and bars kept, whatever the player; with him the fight goes on",
        function()
    world()
    bars_scene()
    local M = load()
    local bar = gauge(W.goblin)
    local screen = item_gui()
    frame()
    W.mode = 2
    frame()
    strike()
    local HS, gauges = mod("game/hidden_screens"), mod("game/gauges")
    eq(HS.kept(), 1, "the screen kept"); eq(gauges.count(), 1, "the bar kept")
    local asked = calls_on({ screen.go, screen.gui, bar.go, bar.gui, bar.panel })
    scene_change()
    eq(HS.kept(), 0, "the screen dropped by the hook"); eq(gauges.count(), 0, "the bar too")
    eq(asked(), 0, "neither asked in the hook")
    eq(M.info().fighting, true, "the player is there: the fight goes on")
    frame()
    eq(HS.kept(), 1, "the screen found again"); eq(gauges.count(), 1, "the bar found again")
    eq(numbers(), "3 043 / 3 700 · 82%", "its numbers")
    eq(M.info().errors, 0, "no error caught")
end)

test("with debug on, debug.log tells by frame the world's changes, each scene-type change and the last guard",
        function()
    world({ settings = { debug = true } })
    bars_scene()
    local M = load()
    local screen = item_gui()
    local function log() return R.files[LOG_FILE] or "" end
    frame()
    eq(lines_with(log(), "world:"), 0, "the first frame tells nothing")
    local player = W.player
    W.player = nil
    frame()
    eq(lines_with(log(), "world: no player character at frame 2: the screens and bars kept dropped"), 1, "gone")
    frame()
    eq(lines_with(log(), "world:"), 1, "once")
    W.player = player
    frame()
    eq(lines_with(log(), "world: player character back at frame 4"), 1, "back")
    scene_change()
    eq(lines_with(log(), "scene type changed after frame 4 (player here)"), 1, "the hook, with the player")
    frame()
    eq(mod("game/hidden_screens").kept(), 1, "the screen found again")
    -- the last guard: the game destroyed the kept screen under the mod while the player was still there
    screen.go.methods.get_DrawSelf = function() error("Invoke threw an exception") end
    frame()
    eq(lines_with(log(), "hidden screens: a kept screen raised at frame 6 (the game destroyed it): dropped"), 1,
        "the last guard")
    frame()
    eq(lines_with(log(), "hidden screens:"), 1, "once")
    W.player = nil
    scene_change()
    eq(lines_with(log(), "scene type changed after frame 7 (no player)"), 1, "the hook, without him")
    eq(M.info().errors, 0, "no error caught")
end)

test("with debug on, debug.log tells a screen or bar kept that get_Valid dropped apart from one that raised",
        function()
    world({ settings = { debug = true } })
    bars_scene()
    -- via.GameObject's get_Valid as the game has it: go.valid, true when not set ("raise": the call raises)
    R.method("via.GameObject", "get_Valid", function(go)
        if go.valid == "raise" then error("Invoke threw an exception") end
        return go.valid ~= false
    end)
    local M = load()
    local goblin = gauge(W.goblin)
    local other = gauge(char("ch220003_00_16", { hostile = true, hp = 500, max_hp = 1000 }), { x = 300 })
    local screen = item_gui()
    local function log() return R.files[LOG_FILE] or "" end
    local function draws(go)
        local n = 0
        for _, c in ipairs(R.calls_of("get_DrawSelf")) do if c.this == go then n = n + 1 end end
        return n
    end
    frame()
    local HS, gauges = mod("game/hidden_screens"), mod("game/gauges")
    eq(HS.kept(), 1, "the screen kept"); eq(gauges.count(), 2, "the bars kept")
    -- a menu closed: the game destroyed the kept screen, and it left the scene
    screen.go.valid = false
    table.remove(W.guis)
    local screen_draws = draws(screen.go)
    frame()
    eq(lines_with(log(), "hidden screens: 1 kept no longer valid at frame 2: dropped"), 1, "the screen, counted")
    eq(draws(screen.go), screen_draws, "its get_DrawSelf not called")
    frame()
    eq(lines_with(log(), "hidden screens:"), 1, "once")
    -- an enemy gone: the game destroyed its bar
    goblin.go.valid = false
    table.remove(W.guis, 1)
    local goblin_draws = draws(goblin.go)
    frame()
    eq(lines_with(log(), "game bars: 1 kept no longer valid at frame 4: dropped"), 1, "the bar")
    eq(draws(goblin.go), goblin_draws, "its get_DrawSelf not called")
    frame()
    eq(lines_with(log(), "game bars:"), 1, "once")
    -- the last guard: a bar whose get_Valid raises
    other.go.valid = "raise"
    frame()
    eq(lines_with(log(), "game bars: 1 kept raised at frame 6 (the game destroyed them): dropped"), 1, "raised")
    eq(lines_with(log(), "game bars:"), 2, "told apart")
    eq(lines_with(log(), "kept raised"), 1, "the bar no longer valid not told as raised")
    eq(lines_with(log(), "kept screen raised"), 0, "nor the screen")
    eq(M.info().errors, 0, "no error caught")
end)

test("with debug on, a load that loads the modules anew counts their drops from 0: never a negative count", function()
    world({ settings = { debug = true } })
    bars_scene()
    R.method("via.GameObject", "get_Valid", function(go) return go.valid ~= false end)
    load()
    local function log() return R.files[LOG_FILE] or "" end
    local a = gauge(W.goblin)
    local b = gauge(char("ch220003_00_16", { hostile = true, hp = 500, max_hp = 1000 }), { x = 300 })
    local screen = item_gui()
    frame()
    -- two bars and a screen dropped as no longer valid
    a.go.valid, b.go.valid, screen.go.valid = false, false, false
    W.guis = {}
    frame()
    eq(lines_with(log(), "game bars: 2 kept no longer valid at frame 2: dropped"), 1, "the two bars")
    eq(lines_with(log(), "hidden screens: 1 kept no longer valid at frame 2: dropped"), 1, "the screen")
    -- the mod's modules loaded anew, its state kept: their counts start at 0
    for name in pairs(package.loaded) do
        if name:find("^DD2DamageMeter/") then package.loaded[name] = nil end
    end
    local M = load()
    eq(M.state.loads, 2, "the second load, the same state")
    local c = gauge(char("ch220003_00_17", { hostile = true, hp = 400, max_hp = 1000 }), { x = 500 })
    local screen2 = item_gui()
    frame(1)
    eq(mod("game/gauges").count(), 1, "the new bar kept")
    eq(mod("game/hidden_screens").kept(), 1, "the new screen kept")
    c.go.valid, screen2.go.valid = false, false
    W.guis = {}
    frame()
    eq(lines_with(log(), "game bars: 1 kept no longer valid at frame 4: dropped"), 1, "the bar after the load, counted")
    eq(lines_with(log(), "hidden screens: 1 kept no longer valid at frame 4: dropped"), 1, "the screen too")
    eq(lines_with(log(), ": -"), 0, "no negative count")
    eq(M.info().errors, 0, "no error caught")
end)

test("no hidden-stats evidence is taken without a player character", function()
    world({ settings = { debug = true } })
    pause_manager()
    local M = load()
    stat_snapshots()
    frame()
    eq(W.snaps, 1, "the first frame")
    local player = W.player
    W.player = nil
    for _ = 1, 5 do frame(1) end
    -- a pause that ends while he is gone: its snapshot waits for him, and for its second
    W.paused = true
    frame()
    W.paused = false
    frame()
    eq(W.snaps, 1, "none without him")
    W.player = player
    frame()
    eq(W.snaps, 1, "he is back within the second: not yet")
    frame(1)
    eq(W.snaps, 2, "1 s after the pause's end and his return, with him there")
    eq(M.info().errors, 0, "no error caught")
end)

test("the snapshot after a pause is taken 1 s after its end and only with the player character there then",
        function()
    world({ settings = { debug = true } })
    pause_manager()
    local M = load()
    stat_snapshots()
    frame()
    eq(W.snaps, 1, "the first frame")
    -- the pause menu, then «save and return to the title»: the pause ends, the player goes within the second
    W.paused = true
    for _ = 1, 5 do frame(1) end
    W.paused = false
    frame()
    frame(0.4)
    local player = W.player
    W.player = nil
    for _ = 1, 10 do frame(0.2) end
    eq(W.snaps, 1, "no snapshot: the player went before the second was over")
    -- a pause that ends with him there all along: one, 1 s after
    W.player = player
    frame()
    eq(W.snaps, 1, "he is back, the pause's second long over: none yet (he waits a second of his own)")
    frame(1)
    eq(W.snaps, 2, "1 s after his return")
    W.paused = true
    frame(1)
    W.paused = false
    frame()
    for _ = 1, 4 do frame(0.2) end
    eq(W.snaps, 2, "0.8 s after: none")
    frame(0.3)
    eq(W.snaps, 3, "1 s after")
    eq(M.info().errors, 0, "no error caught")
end)

test("the pause manager is never kept: a scene change's new manager is read, the old one never asked again",
        function()
    world()
    local old = pause_manager()
    local lookups = 0
    local lookup = sdk.get_managed_singleton
    sdk.get_managed_singleton = function(name)
        if name == "app.PauseManager" then lookups = lookups + 1 end
        return lookup(name)
    end
    local M = load()
    frame()
    frame()
    eq(lookups, 2, "looked up in each frame")
    -- a scene-type change with the player there, the game's manager made anew: the next frame reads the new one
    local fresh = R.object("app.PauseManager")
    R.singleton("app.PauseManager", fresh)
    scene_change()
    local on_old, on_fresh = calls_on({ old }), calls_on({ fresh })
    W.paused = true
    frame()
    eq(M.state.paused, true, "the new manager's pause is read")
    eq(on_old(), 0, "the old manager not asked")
    eq(on_fresh(), 1, "the new one asked once")
    W.paused = false
    frame()
    -- the player gone (a load): still looked up in each frame it is read, never kept into the next
    local player = W.player
    W.player = nil
    local looked = lookups
    frame()
    frame()
    eq(lookups - looked, 2, "looked up in each frame without him")
    W.player = player
    frame()
    eq(lookups - looked, 3, "and with him back")
    eq(on_old(), 0, "the old manager never asked")
    eq(M.info().errors, 0, "no error caught")
end)

test("the party listing is read once a frame, shared by the world read, the HP poll and the skill states",
        function()
    world()
    R.enum("app.HumanCustomSkillID", { None = 0, Job03_FullRecover = 210 })
    local M = load()
    frame()
    W.mode = 2
    frame()
    strike()
    frame() -- the party read the fight start asked for
    eq(M.info().fighting, true, "a fight is open: the skill states are read too")
    local players, lists = #R.calls_of("get_ManualPlayer"), #R.calls_of("get_PawnCharacterList")
    for _ = 1, 10 do frame(0.02) end
    eq(#R.calls_of("get_PawnCharacterList") - lists, 10, "the pawn list once a frame")
    eq(#R.calls_of("get_ManualPlayer") - players, 10, "the player once a frame")
    eq(M.info().errors, 0, "no error caught")
end)

test("a scene-type change with the player there costs the bars one look, not one for each kind", function()
    world()
    bars_scene()
    local M = load()
    gauge(W.goblin)
    boss_bar(char("ch250000_00", { hostile = true, hp = 40000, max_hp = 90000 }))
    frame()
    frame(1)
    local FIND = "findComponents(System.Type)"
    local function bar_looks() return #R.calls_of(FIND) - (W.hidden_reads[FIND] or 0) end
    local looks, hidden = bar_looks(), W.hidden_reads[FIND] or 0
    scene_change()
    frame()
    eq(bar_looks(), looks + 1, "one look takes the bars over heads, the boss bar and the HUD again")
    eq(W.hidden_reads[FIND] or 0, hidden + 1, "and one for the hidden-stats screens")
    eq(numbers(), "3 053 / 3 700 · 83%|40 000 / 90 000 · 44%", "both drawn again at once")
    eq(M.info().errors, 0, "no error caught")
end)

test("the evidence snapshot waits 1 s after the player character comes back (a load), as after a pause",
        function()
    world({ settings = { debug = true } })
    pause_manager()
    local M = load()
    stat_snapshots()
    frame()
    eq(W.snaps, 1, "the first frame of the mod")
    local player = W.player
    W.player = nil
    for _ = 1, 5 do frame(1) end
    W.player = player
    frame()
    eq(W.snaps, 1, "the frame he is back: none, though the last is 5 s old")
    frame(0.5)
    eq(W.snaps, 1, "0.5 s after: none")
    frame(0.6)
    eq(W.snaps, 2, "1 s after he is back")
    eq(M.info().errors, 0, "no error caught")
end)

test("in the frame the player character comes back the party is read: a pawn's hit right after is the pawn's",
        function()
    world()
    local M = load()
    frame()
    local actors = mod("game/actors")
    eq(actors.of(W.casca).kind, "pawn", "Casca is a pawn")
    -- a load: the player gone at a scene change; the party read without him finds nobody
    local player = W.player
    W.player = nil
    scene_change()
    frame()
    eq(#actors.party(), 0, "no party without him")
    frame(0.1)
    -- he is back, well within the second of the once-a-second party read
    W.player = player
    local reads = #R.calls_of("get_PawnCharacterList")
    frame(0.1)
    eq(#actors.party(), 2, "the party read in that very frame: the player and Casca")
    eq(#R.calls_of("get_PawnCharacterList") > reads, true, "the pawn list read")
    -- Casca's hit before the next frame
    strike()
    local casca = actors.of(W.casca)
    eq(casca.kind, "pawn", "her hit is the pawn's, not «other» or an ally's")
    eq(actors.of(W.player).kind, "player", "and he is the player")
    eq(M.info().errors, 0, "no error caught")
end)

-- Drawn by the game ------------------------------------------------------------------------------------------

local GUI_NAME, GUI_SCREEN = "HiddenNumbers.gui", "Gui/ui01/Common/Dummy.gui"

-- A game that also has what the mod's own GUI stands on (tests/stubs/gui_engine.lua). Returns the engine; W.resets
-- keeps the script reset callbacks.
local function gui_world(opts)
    world(opts)
    W.resets = {}
    re.on_script_reset = function(fn) W.resets[#W.resets + 1] = fn end
    ui.display = { x = 2560, y = 1440 }
    return require("stubs/gui_engine").install(R)
end

-- The game's LateUpdateBehavior: what the mod does right before it, what the game does in it (W.moves), what the mod
-- does right after it.
local function late_update(E)
    local function run(entries)
        for i = 1, #entries do
            local e = entries[i]
            if e.name == "LateUpdateBehavior" then
                eq(E.late(e.fn) ~= re.CallbackNextAction.STOP, true, "never removed by its answer")
            end
        end
    end
    run(W.entries)
    if W.moves then W.moves() end
    run(W.after)
end

-- One frame as the game runs it: the drawing, then the LateUpdateBehavior of the next one.
local function game_frame(E, dt)
    frame(dt)
    late_update(E)
end

local function until_ready(E, M)
    for _ = 1, 100 do
        game_frame(E)
        if M.info().renderer.state == "ready" then return end
    end
    error("not ready: " .. T.str(M.info().renderer))
end

local function gui_screen(E)
    for _, go in ipairs(E.live(GUI_NAME)) do
        if go.gui and go.gui.path == GUI_SCREEN then return go end
    end
    return nil
end

-- Whether a text of the mod's in the game's GUI has `s` in it and is seen.
local function game_shows(E, s)
    local go = gui_screen(E)
    if go == nil or not go.drawn then return false end
    for _, el in ipairs(go.gui.view.children) do
        if el.class == "Text" and el.props.Visible ~= false and tostring(el.props.Message):find(s, 1, true) then
            return true
        end
    end
    return false
end

test("the game draws the mod: from its first frame on, switched to imgui and back in the settings window", function()
    local E = gui_world({ settings = { debug = true } })
    local M = load()
    game_frame(E)
    eq(M.info().renderer.state, "opening", "opening")
    eq(#W.resets, 1, "a script reset is told")
    fight(strike)
    until_ready(E, M)
    game_frame(E)
    eq(game_shows(E, "Casca"), true, "the summary, by the game")
    eq(ui.has_text("Casca"), false, "not by imgui")
    eq(ui.balanced(), true, "imgui's stacks are balanced")
    local info = M.info().renderer
    eq(info.elements > 5, true, "elements: " .. tostring(info.elements)); eq(#info.lost, 0, "nothing lost")
    eq(info.error, nil, "no error")
    local log = R.files[LOG_FILE]
    eq(lines_with(log, "renderer: opening"), 1, "told once"); eq(lines_with(log, "renderer: ready"), 1, "and once")
    eq(log:find("renderer: ready\n", 1, true) ~= nil, true, "with no count: hardly anything is made yet")
    -- the old look, live: a click on the row's arrow in a window the game draws
    window_click("dd2dm_snext:renderer")
    eq(M.state.settings.values.renderer, "imgui", "switched")
    press(F8)
    ui.drawing_ui = false
    game_frame(E)
    eq(ui.has_text("Casca"), true, "imgui draws it")
    eq(#E.live(GUI_NAME), 0, "nothing of the mod's is left in the game")
    eq(M.info().renderer.state, "off", "off")
    game_frame(E)
    eq(lines_with(R.files[LOG_FILE], "renderer: imgui"), 1, "told")
    -- and back
    window_click("dd2dm_snext:renderer")
    press(F8)
    ui.drawing_ui = false
    until_ready(E, M)
    game_frame(E)
    eq(game_shows(E, "Casca"), true, "the game's look again"); eq(ui.has_text("Casca"), false, "alone")
    eq(M.info().errors, 0, "no error caught: " .. tostring(M.info().last_error))
end)

test("with debug on, how many elements the game holds for the mod is told after a fight and after a window", function()
    local E = gui_world({ settings = { debug = true } })
    local M = load()
    until_ready(E, M)
    local function told()
        local list = {}
        for n in (R.files[LOG_FILE] or ""):gmatch("renderer: (%d+) elements") do list[#list + 1] = tonumber(n) end
        return list
    end
    fight(strike)
    eq(#told(), 1, "after the fight's line")
    for _ = 1, 5 do game_frame(E) end
    eq(#told(), 1, "not a line a frame")
    for i, key in ipairs({ F7, F8 }) do
        press(key)
        for _ = 1, 20 do game_frame(E) end
        eq(#told(), i, "none while a window is open")
        press(key)
        for _ = 1, 3 do game_frame(E) end
        eq(#told(), i + 1, "one when it closed")
        eq(told()[i + 1], M.info().renderer.elements, "as many as there are")
    end
    eq(told()[3] >= told()[2] and told()[2] > told()[1], true, "never fewer: " .. T.str(told()))
    M.state.settings:set("renderer", "imgui")
    game_frame(E)
    press(F7)
    press(F7)
    game_frame(E)
    eq(#told(), 3, "none when imgui draws")
    eq(M.info().errors, 0, "no error caught")
end)

test("with debug on, what the game did not have is told once, with why", function()
    local E = gui_world({ settings = { debug = true } })
    local Skin = mod("native/skin")
    E.missing[Skin.DONORS.base.path], E.bad_holder[Skin.SHEETS.job] = true, "other"
    local M = load()
    until_ready(E, M)
    for _ = 1, 1600 do game_frame(E) end
    local last
    for line in (R.files[LOG_FILE] or ""):gmatch("renderer: ready; not found: ([^\n]+)") do last = line end
    eq(last == "base (no file), job (holds something else)" or last == "job (holds something else), base (no file)",
        true, "so worded when both are given up: " .. tostring(last))
    eq(M.info().errors, 0, "no error caught")
end)

test("with debug on, no room for more elements is told apart from what the game did not have", function()
    local E = gui_world({ settings = { debug = true } })
    local M = load()
    fight(strike)
    until_ready(E, M)
    local draw = mod("ui/overlay").draw
    mod("ui/overlay").draw = function(...)
        local dl = mod("ui/gfx").imgui.get_window_draw_list()
        for i = 1, 1600 do dl:add_rect_filled({ i, 0 }, { i + 5, 5 }, 0xFFFFFFFF) end
        return draw(...)
    end
    for _ = 1, 40 do game_frame(E) end
    eq(M.info().renderer.state, "ready", "it goes on"); eq(#M.info().renderer.lost, 0, "nothing was not found")
    local log = R.files[LOG_FILE]
    eq(lines_with(log, "renderer: ready; no room for more than 1500 elements"), 1, "one line, so worded")
    eq(lines_with(log, "not found"), 0, "nothing not found")
end)

test("a part that raises while the game draws: one debug line, and imgui goes on from the next frame", function()
    local E = gui_world({ settings = { debug = true } })
    local M = load()
    game_frame(E)
    fight(strike)
    until_ready(E, M)
    game_frame(E)
    local begin_window = imgui.begin_window
    imgui.begin_window = function() error("boom") end
    game_frame(E)
    imgui.begin_window = begin_window
    eq(M.info().renderer.state, "failed", "failed")
    eq(M.info().renderer.error:find("boom", 1, true) ~= nil, true, "why: " .. tostring(M.info().renderer.error))
    eq(#E.live(GUI_NAME), 0, "destroyed")
    for _ = 1, 20 do game_frame(E) end
    eq(ui.has_text("Casca"), true, "imgui draws the mod")
    eq(lines_with(R.files[LOG_FILE], "renderer: failed (overlay: "), 1, "one line")
    eq(M.info().errors, 1, "one error, not one a frame")
    scene_change()
    game_frame(E)
    eq(M.info().renderer.state, "failed", "a scene change does not try it again")
end)

test("the settings window offers what the look that draws now has, also after the game's look has failed", function()
    local E = gui_world()
    local M = load()
    until_ready(E, M)
    press(F8)
    game_frame(E)
    local function has(key)
        for _, page in ipairs(M.state.settings_window.model.pages) do
            for _, r in ipairs(page.rows) do
                if r.key == key then return true end
            end
        end
        return false
    end
    eq(has("bar_size") and not has("bar_px"), true, "the game draws: the bars in percent")
    mod("ui/gfx").begin_frame(M.state.settings)
    mod("ui/gfx").fail("boom")
    game_frame(E); game_frame(E); game_frame(E)
    eq(M.info().renderer.state, "failed", "failed"); eq(M.state.settings.values.renderer, "native", "the setting stays")
    eq(has("bar_px") and not has("bar_size"), true, "REFramework draws: in pixels")
end)

local function boom() return "boom" end

-- Each part that draws: the name its errors go by, its ui module and the function of it that draws (a window's gives
-- its actions first), and what has to be there for it to be drawn.
local function some_boss() return { character = W.goblin } end
local PARTS = {
    { "overlay", "ui/overlay", "draw", window = true },
    { "settings window", "ui/settings_window", "draw", window = true, ready = function() press(F8) end },
    { "journal", "ui/journal", "draw", window = true, ready = function() press(F7) end },
    { "enemy bars", "ui/enemy_bars", "draw", ready = function()
        mod("game/gauges").shown = function() return {} end
    end },
    { "boss bar", "ui/enemy_bars", "draw_boss", ready = function() mod("game/gauges").boss = some_boss end },
    { "buildup bars", "ui/buildup_bars", "draw", ready = function()
        mod("game/gauges").boss = some_boss
        mod("game/buildup").read = function() return nil end
    end },
    { "player numbers", "ui/player_numbers", "draw", ready = function()
        mod("game/gauges").player = function() return {} end
    end },
    { "meal time", "ui/meal_time", "draw", ready = function()
        mod("game/gauges").player = function() return {} end
        mod("game/meal_time").read = function() return { left = 720, gone = 0.5, picture = 38 } end
    end },
    { "enemy plate", "ui/enemy_plate", "draw", ready = function() -- one built a moment ago
        local view = DD2DM.state.plate_view
        view.plate, view.listed_at, view.built_at, view.near_at = {}, W.t, W.t, W.t
    end },
    { "damage numbers", "ui/damage_numbers", "draw" },
    { "hidden stats", "ui/hidden_stats", "draw", ready = function()
        hidden_screens()
        mod("hidden_stats_model").panel = function() return {} end
        W.hover = augment_hover("Vitality", "player", PLAYER_ID)
    end },
}

test("an error of any part's drawing gives the game's look up, by that part's name", function()
    for _, part in ipairs(PARTS) do
        local name = part[1]
        local E = gui_world({ settings = { enemy_info = "full" } })
        local M = load()
        fight(strike)
        until_ready(E, M)
        if part.ready then part.ready() end
        mod(part[2])[part[3]] = part.window and function() return {}, "boom" end or boom
        game_frame(E)
        eq(M.info().renderer.state, "failed", name)
        eq(M.info().renderer.error, name .. ": boom", name .. ": why")
        eq(M.info().last_error, name .. ": boom", name .. ": reported too")
        eq(M.info().errors, 1, name .. ": once")
    end
end)

-- A boss under its bar with a weak head, fire good against it, arrows and ice wasted on it, the settings those of a
-- new install but for `over`.
local function boss_with_signs(over)
    local E = gui_world({ settings = over })
    local M = load()
    mod("game/enemy_table").read = function()
        return weak_head(1303, { Fire = 2, Ice = 0.4, Shoot = 0.4 })
    end
    local bar = { character = foe("ch250000_00", "Griffin", 1303), x = 564, y = 109.5, width = 776 }
    mod("game/gauges").boss = function() return bar end
    until_ready(E, M)
    game_frame(E, 0.2)
    return E, M
end

test("the signs under the boss bar drawn by the game: its own signs, a word for a type without one", function()
    local E, M = boss_with_signs()
    local signs = {}
    for _, el in ipairs(gui_screen(E).gui.view.children) do
        local p = el.props
        if el.class == "Texture" and p.Visible ~= false and p.UVSequence
                and tostring(p.UVSequence.path):find("statuseffect", 1, true) then
            signs[#signs + 1] = p.UVSequenceNo .. ":" .. p.UVPatternNo
        end
    end
    table.sort(signs)
    local Skin, want = mod("native/skin"), {}
    for _, name in ipairs({ "Fire", "Ice" }) do want[#want + 1] = ("%d:%d"):format(Skin.icon(name)) end
    table.sort(want)
    eq(table.concat(signs, " "), table.concat(want, " "), "fire and ice")
    eq(game_shows(E, "Ranged"), true, "an arrow has no sign"); eq(game_shows(E, "Fire"), false, "fire has")
    eq(game_shows(E, "Head ×2"), true, "the place"); eq(ui.has_text("Head ×2"), false, "nothing of it by imgui")
    eq(M.info().errors, 0, "no error caught: " .. tostring(M.info().last_error))
end)

test("the meal drawn by the game: the meat's own picture, greying; with a number when there is none", function()
    local E = gui_world({ settings = { meal_time = "both" } })
    local M = load()
    mod("game/gauges").player = function()
        return { hp = { x = 570, y = 1010, width = 780, height = 7 }, alpha = 1 }
    end
    eat()
    signs_at()
    until_ready(E, M)
    game_frame(E, 0.2); game_frame(E)
    local function dials()
        local arcs, rims = {}, 0
        for _, panel in ipairs(gui_screen(E).gui.view.children) do
            if panel.class == "Circle" and panel.props.Visible ~= false then rims = rims + 1 end
            for _, el in ipairs(panel.props.Visible ~= false and panel.children or {}) do
                if el.class == "Circle" then arcs[#arcs + 1] = el.props.ArcAngle.x end
                if el.item then
                    eq(el.item, 38, "the meat's picture")
                    near(panel.props.Position.x + el.props.Size.w / 2, (910 - 24) * 1440 / 1080, 1,
                        "left of the first sign")
                end
            end
        end
        eq(rims, 1, "a rim about it")
        return table.concat(arcs, " ")
    end
    eq(dials(), "180.0", "half of it grey"); eq(game_shows(E, "12 min"), true, "and the number")
    eq(M.info().errors, 0, "no error caught: " .. tostring(M.info().last_error))
    -- the picture of another meat is one the game refuses
    E.no_icons = true
    mod("game/meal_time").reset()
    mod("game/hidden_stats").item = function() return R.object("app.ItemDataParam", { _IconNo = 36 }) end
    M.state.settings:set("meal_time", "picture")
    game_frame(E, 0.5); game_frame(E); game_frame(E)
    eq(game_shows(E, "12 min"), true, "the number in its place")
    eq(M.info().renderer.state, "ready", "the game goes on drawing"); eq(M.info().renderer.lost[1], "item", "told")
end)

test("his numbers drawn by the game keep clear of its signs, with a meal or without; imgui's do not ask for them",
    function()
    local asked = 0
    local function signs_to(x)
        mod("game/gauges").signs = function()
            asked = asked + 1
            return x and { left = { x = 1920 - x, y = 996 }, right = { x = x, y = 996 } } or nil
        end
    end
    local settings = { meal_time = "off", enemy_info = "off" }
    local E = gui_world({ settings = settings })
    local M = load()
    W.guis = {}
    player_hud()
    mod("game/gauges").player = function()
        return { hp = { x = 570, y = 1010, width = 780, height = 7 },
            sp = { x = 570, y = 1026.6, width = 780, height = 6 }, alpha = 1 }
    end
    signs_to(nil)
    until_ready(E, M)
    -- how large the stamina's text is, and how dense
    local function stamina()
        game_frame(E); game_frame(E)
        for _, el in ipairs(gui_screen(E).gui.view.children) do
            local p = el.props
            local s = el.class == "Text" and p.Visible ~= false and tostring(p.Message):gsub("<.->", "") or ""
            if s:find("202%s*/%s*1") then return p.FontSize.w, p.Color >> 24 end
        end
    end
    local free, alpha = stamina()
    near(free, 24, 1, "18 at 1080 is 24 on a display 1440 high"); eq(alpha, 0x99, "the control hints' density")
    signs_to(1300)
    eq(stamina() < 20, true, "smaller beside a long row")
    eq(M.info().errors, 0, "no error caught: " .. tostring(M.info().last_error))
    settings.renderer = "imgui"
    world({ settings = settings })
    bars_scene()
    load()
    player_hud()
    signs_to(1300)
    asked = 0
    frame(); frame()
    eq(player_numbers(), BOTH, "imgui's"); eq(asked, 0, "the signs are not read")
end)

test("with every part drawn by the game at once each text stands once: no copies behind it, no other part over it",
    function()
    for info, words in pairs({ signs = { "Casca", "Head ×2" }, full = { "Casca", "Stagger" } }) do
        local E, M = boss_with_signs({ enemy_info = info, player_numbers = true, boss_hp_numbers = "all",
            enemy_hp_numbers = "all", outline = true, shadow = 1 })
        local gauges = mod("game/gauges")
        local boss, ogre = gauges.boss().character, foe("ch221004_00_01", "Ogre", 1202)
        gauges.shown = function() return { { character = ogre, x = 960, y = 540 } } end
        gauges.player = function()
            return { hp = { x = 400, y = 1000, width = 400, height = 7 },
                sp = { x = 400, y = 1012, width = 400, height = 7 }, alpha = 1 }
        end
        W.guis = W.guis or {}
        player_hud()
        mod("game/buildup").read = function() return { { id = "lean", value = 1800, max = 5000, hits = 7 } } end
        W.mode = 2
        game_frame(E)
        hit(W.casca, boss, 43, boss.hp - 43, nil, { SlashDamage = 43 })
        hit(W.casca, ogre, 157, ogre.hp - 157, nil, { SlashDamage = 157 })
        for _ = 1, 5 do game_frame(E, 0.1) end
        eq(M.info().errors, 0, "no error caught: " .. tostring(M.info().last_error))
        eq(M.info().renderer.state, "ready", "the game draws")
        local at, numbers, pairs_of = {}, 0, 0
        for _, el in ipairs(gui_screen(E).gui.view.children) do
            local p = el.props
            if el.class == "Text" and p.Visible ~= false and p.Message then
                local s, x, y = tostring(p.Message), p.Position.x, p.Position.y
                at[s] = at[s] or {}
                for _, o in ipairs(at[s]) do
                    eq(math.abs(x - o.x) + math.abs(y - o.y) > p.FontSize.w / 4, true, "drawn twice: " .. s)
                end
                table.insert(at[s], { x = x, y = y })
                if p.DisableMessageTag == false then       -- a number: its digits have cells of one width
                    numbers = numbers + 1
                    if s:find(" / ", 1, true) then pairs_of = pairs_of + 1 end
                end
            end
        end
        for _, word in ipairs(words) do eq(at[word] ~= nil, true, info .. ": " .. word) end
        eq(pairs_of, info == "full" and 6 or 5,
            info .. ": the boss's HP by his bar and in the meter, the ogre's, the player's two, and the poise row's")
        eq(numbers > 5, true, info .. ": the numbers: " .. numbers)
    end
end)

test("an error of the signs' drawing gives the game's look up, by their name; imgui draws the words", function()
    local E, M = boss_with_signs({ debug = true })
    local draw = mod("ui/boss_signs").draw
    mod("ui/boss_signs").draw = boom
    game_frame(E)
    eq(M.info().renderer.state, "failed", "given up"); eq(M.info().renderer.error, "boss signs: boom", "why")
    eq(M.info().last_error, "boss signs: boom", "reported too"); eq(M.info().errors, 1, "once")
    mod("ui/boss_signs").draw = draw
    game_frame(E)
    eq(ui.has_text("Fire") and ui.has_text("Head ×2") and ui.has_text("Ice"), true, "imgui's words")
end)

test("a read or a model that raises is told, but the game goes on drawing; the same part's drawing ends it", function()
    local E = gui_world({ settings = { debug = true, enemy_info = "full" } })
    local M = load()
    fight(strike)
    until_ready(E, M)
    -- a fight that goes on, with an enemy the plate lists
    W.mode = 2
    game_frame(E)
    local ogre = foe("ch221004_00_01", "Ogre", 1202)
    hit(W.casca, ogre, 100, ogre.hp - 100, nil, { SlashDamage = 100 })
    local errors = 0
    local function told(where, what)
        errors = errors + 1
        game_frame(E)
        eq(M.info().errors, errors, what .. ": counted, once")
        eq(lines_with(R.files[LOG_FILE], "error " .. where .. ": "), 1, what .. ": in debug.log")
        eq(M.info().renderer.state, "ready", what .. ": the game goes on drawing")
    end
    -- the game's bars
    local gauges = mod("game/gauges")
    local shown, boss = gauges.shown, gauges.boss
    gauges.shown = function() error("a dying bar") end
    told("enemy bars", "a bar's read")
    gauges.shown = shown
    gauges.boss = function() error("a dying boss") end
    told("boss bar", "the boss bar's read")
    gauges.boss = boss
    -- the plate's build, whose guard has the name of its drawing
    M.state.plate.build = function() error("a dying enemy") end
    M.state.plate_view.built_at = nil
    told("enemy plate", "the plate's model")
    M.state.plate.build = nil -- the class's again
    for _ = 1, 10 do game_frame(E) end
    eq(game_shows(E, "Casca"), true, "the meter, by the game"); eq(ui.has_text("Casca"), false, "not by imgui")
    -- the drawing of the first of them
    gauges.shown = function() return {} end
    mod("ui/enemy_bars").draw = boom
    game_frame(E)
    eq(M.info().renderer.state, "failed", "its drawing")
    eq(M.info().renderer.error, "enemy bars: boom", "why")
    game_frame(E)
    eq(ui.has_text("Casca"), true, "imgui draws")
end)

test("an error no part caught gives the game's look up", function()
    local E = gui_world()
    local M = load()
    fight(strike)
    until_ready(E, M)
    mod("ui/overlay").draw = function() error("boom") end
    game_frame(E)
    eq(M.info().renderer.state, "failed", "failed")
    eq(M.info().renderer.error:find("^window: .*boom") ~= nil, true, "why: " .. M.info().renderer.error)
end)

test("an error inside the journal's or the settings window tells which one gave the game's look up", function()
    for name, w in pairs({ journal = { F7, JOURNAL_WINDOW }, ["settings window"] = { F8, SETTINGS_WINDOW } }) do
        local E = gui_world({ settings = { debug = true } })
        local M = load()
        fight(strike)
        until_ready(E, M)
        press(w[1])
        local begin_window = imgui.begin_window
        imgui.begin_window = function(title, ...)
            if title == w[2] then error("boom") end
            return begin_window(title, ...)
        end
        game_frame(E)
        imgui.begin_window = begin_window
        local r = M.info().renderer
        eq(r.state, "failed", name .. ": given up")
        eq(r.error:find("^" .. name .. ": .*boom") ~= nil, true, name .. ": by its name: " .. r.error)
        eq(M.info().errors, 1, name .. ": one error")
        for _ = 1, 3 do game_frame(E) end
        eq(lines_with(R.files[LOG_FILE], "renderer: failed (" .. name .. ": "), 1, name .. ": told so, once")
        eq(ui.find("begin_window", w[2]) ~= nil, true, name .. ": the window is there")
        eq(#ui.calls_of("add_text") > 0, true, name .. ": imgui draws it")
        eq(#E.live(GUI_NAME), 0, name .. ": nothing left in the game")
    end
end)

test("a part that failed ten times under imgui ends the game's look at its first error there", function()
    local E = gui_world({ settings = { debug = true, renderer = "imgui" } })
    local M = load()
    fight(strike)
    local draw = mod("ui/damage_numbers").draw
    mod("ui/damage_numbers").draw = boom
    for _ = 1, 12 do game_frame(E) end
    eq(M.info().errors, 12, "failed twelve times")
    eq(lines_with(R.files[LOG_FILE], "error damage numbers: boom"), 10, "the first ten told")
    eq(M.info().renderer.state, "off", "imgui's")
    mod("ui/damage_numbers").draw = draw
    M.state.settings:set("renderer", "native")
    until_ready(E, M)
    mod("ui/damage_numbers").draw = boom
    game_frame(E)
    eq(M.info().renderer.state, "failed", "given up at once")
    eq(M.info().renderer.error, "damage numbers: boom", "why")
    game_frame(E)
    eq(lines_with(R.files[LOG_FILE], "error damage numbers: boom"), 10, "that error is not told")
    eq(lines_with(R.files[LOG_FILE], "renderer: failed (damage numbers: boom)"), 1, "but why imgui draws is")
end)

test("a projection that raises is told, but the game goes on drawing", function()
    local E = gui_world({ settings = { debug = true } })
    local M = load()
    fight(strike)
    until_ready(E, M)
    W.mode = 2
    game_frame(E)
    R.state.project = function() error("no camera") end
    hit(W.casca, W.goblin, 10, W.goblin.hp - 10, at(800, 500))
    for _ = 1, 12 do game_frame(E) end
    eq(M.info().errors, 12, "each one counted")
    eq(M.info().last_error:find("^damage numbers: .*no camera") ~= nil, true, "as before: " .. M.info().last_error)
    eq(lines_with(R.files[LOG_FILE], "error damage numbers: "), 10, "told as any other")
    eq(M.info().renderer.state, "ready", "the game goes on drawing")
    eq(game_shows(E, "Casca"), true, "the meter with it"); eq(ui.has_text("Casca"), false, "not by imgui")
end)

test("a game GUI that takes no writes is given up: no error repeats, imgui draws", function()
    local E = gui_world({ settings = { debug = true } })
    R.method("via.gui.TransformObject", "addChildByScript(via.gui.PlayObject)", function() return false end)
    R.method("via.gui.View", "addChildByScript(via.gui.PlayObject)", function() return false end)
    local M = load()
    fight(strike)
    for _ = 1, 30 do game_frame(E) end
    eq(M.info().renderer.state, "failed", "failed")
    eq(ui.has_text("Casca"), true, "imgui draws the mod")
    eq(lines_with(R.files[LOG_FILE], "renderer: failed"), 1, "one line")
    eq(#E.live(GUI_NAME), 0, "nothing left")
end)

test("a screen not ready in time is tried again after a scene change", function()
    local E = gui_world()
    E.ready[GUI_SCREEN] = false
    local M = load()
    for _ = 1, 110 do game_frame(E, 0.1) end
    eq(M.info().renderer.state, "failed", "ten seconds")
    E.ready[GUI_SCREEN] = nil
    scene_change()
    until_ready(E, M)
    eq(M.info().errors, 0, "no error caught")
end)

-- The numbers over enemies, whose bars the game moves inside LateUpdateBehavior -----------------------------------

local Heads = {} -- one local for all: this file has nearly as many as Lua takes

-- `n` enemies under their bars, side by side, on a game that can draw the mod, and a frame drawn: each { c, bar, at },
-- at = { x, y } being where the game has the bar (its centre in GUI space), changed at will.
function Heads.new(n, over)
    local E = gui_world({ settings = over })
    bars_scene()
    E.scene = W.scene
    local list = {}
    for i = 1, n do
        local c = foe("ch220003_00_2" .. i, "Goblin", 1100 + i, { hp = 1000 + i })
        local where = { x = 200 + 250 * i, y = 400 }
        list[i] = { c = c, at = where, bar = gauge(c, where) }
    end
    local M = load()
    if (over or {}).renderer ~= "imgui" then until_ready(E, M) end
    game_frame(E)
    return E, M, list
end

-- Where the number of this enemy's HP is on the screen; nil when it is not there.
function Heads.number(E, head)
    for _, el in ipairs(gui_screen(E).gui.view.children) do
        local p = el.props
        if el.class == "Text" and p.Visible ~= false
                and tostring(p.Message):find(mod("i18n").num(head.c.hp), 1, true) then
            return { p.Position.x, p.Position.y }
        end
    end
    return nil
end

-- In the next LateUpdateBehavior the game moves every bar by (dx, dy), and `also` happens.
function Heads.camera(list, dx, dy, also)
    W.moves = function()
        for _, head in ipairs(list) do head.at.x, head.at.y = head.at.x + dx, head.at.y + dy end
        if also then also() end
    end
end

function Heads.same(a, b, what)
    eq(a and T.str(a) or "none", b and T.str(b) or "none", what)
end

test("the numbers over enemies are where their bars are in the very frame the game moves them", function()
    local E, M, list = Heads.new(5)
    local still = Heads.number(E, list[3])
    Heads.camera(list, 30.3, -12.6)
    for turn = 1, 4 do
        game_frame(E)
        local moved = {}
        for i, head in ipairs(list) do moved[i] = Heads.number(E, head) end
        near(moved[3][1], still[1] + turn * 30.3 * 2560 / 1920, 1, "along with the bar")
        near(moved[3][2], still[2] - turn * 12.6 * 1440 / 1080, 1, "up with it")
        -- the camera stands: the next frame draws them there itself
        W.moves = nil
        game_frame(E)
        for i, head in ipairs(list) do
            Heads.same(Heads.number(E, head), moved[i], "as drawn there, to the pixel: " .. i)
        end
        Heads.camera(list, 30.3, -12.6)
    end
    -- what it takes: for each bar its Valid, its DrawSelf, its place and the text's; and whether the screen is there
    frame()
    local mid
    Heads.camera(list, 5, 5, function() mid = #R.calls end)
    late_update(E)
    local count = {}
    for i = mid + 1, #R.calls do
        local sig = R.calls[i].sig:match("^[^(]+")
        count[sig] = (count[sig] or 0) + 1
    end
    Heads.same(count, { get_Valid = 6, get_DrawSelf = 5, get_GlobalPosition = 5, set_Position = 5 }, "the game calls")
    eq(M.info().errors, 0, "no error caught: " .. tostring(M.info().last_error))
end)

test("a bar that vanishes as the game moves them: its number stays for that frame, the others go with theirs",
        function()
    local gone = {
        ["destroyed"] = function(head) head.bar.go.dead = true end,
        ["not drawn"] = function(head) head.bar.drawn = false end,
        ["no place"] = function(head) head.at.x = 0 / 0 end,
        ["raising"] = function(head)
            head.bar.panel.methods.get_GlobalPosition = function() error("Invoke threw an exception") end
        end,
    }
    for what, vanish in pairs(gone) do
        local E, M, list = Heads.new(3)
        local was = {}
        for i, head in ipairs(list) do was[i] = Heads.number(E, head) end
        Heads.camera(list, 60, 0, function() vanish(list[1]) end)
        game_frame(E)
        Heads.same(Heads.number(E, list[1]), was[1], what .. ": stays where the frame had it")
        for i = 2, 3 do
            near(Heads.number(E, list[i])[1], was[i][1] + 80, 1, what .. ": its own bar's, not the next one's: " .. i)
        end
        W.moves = nil
        game_frame(E)
        eq(Heads.number(E, list[1]), nil, what .. ": gone with the next frame")
        near(Heads.number(E, list[2])[1], was[2][1] + 80, 1, what .. ": the others are there")
        eq(M.info().errors, 0, what .. ": no error caught: " .. tostring(M.info().last_error))
        eq(M.info().renderer.state, "ready", what .. ": the game goes on drawing")
    end
end)

test("a bar that goes over to another character does not take the number of the one before along", function()
    local E, M, list = Heads.new(2)
    local was = Heads.number(E, list[1])
    local other = foe("ch220003_00_29", "Goblin", 1109, { hp = 2222 })
    Heads.camera(list, 60, 0, function() list[1].bar.comp.fields.CompChara = other end)
    game_frame(E)
    Heads.same(Heads.number(E, list[1]), was, "stays")
    W.moves = nil
    game_frame(E)
    eq(Heads.number(E, list[1]), nil, "the next frame has the other one's")
    near(Heads.number(E, { c = other })[1], was[1] + 80, 1, "over the bar")
    eq(M.info().errors, 0, "no error caught")
end)

test("a frame shown more than once: the numbers are where the bars are each time, nothing adds up", function()
    local E, M, list = Heads.new(2)
    local was = Heads.number(E, list[2])
    frame()
    Heads.camera(list, 30, 0)
    for turn = 1, 5 do
        late_update(E)
        near(Heads.number(E, list[2])[1], was[1] + turn * 40, 1, "with the bar, time " .. turn)
    end
    Heads.camera(list, 0, 0)
    late_update(E)
    near(Heads.number(E, list[2])[1], was[1] + 200, 1, "it stands")
    Heads.camera(list, -150, 0)
    late_update(E)
    Heads.same(Heads.number(E, list[2]), was, "back to the pixel")
    eq(M.info().errors, 0, "no error caught")
end)

test("after LateUpdateBehavior nothing is asked of the game: imgui's look, no numbers, a look still opening", function()
    -- the calls made after LateUpdateBehavior
    local function after(E, list, also)
        local mid
        frame()
        Heads.camera(list, 30, 0, function()
            if also then also() end
            mid = #R.calls
        end)
        late_update(E)
        return #R.calls - mid
    end
    local E, M, list = Heads.new(5, { renderer = "imgui" })
    eq(#ui.calls_of("add_text") > 0, true, "imgui draws the numbers")
    mod("game/gauges").mark = function() error("no mark is needed") end
    eq(after(E, list), 0, "imgui's look"); eq(M.info().errors, 0, "nor is anything more read in the frame")
    E, M, list = Heads.new(5, { enemy_hp_numbers = "off", enemy_info = "full" })
    eq(#mod("game/gauges").shown(W.t), 5, "the bars are read for the enemy plate")
    eq(after(E, list), 0, "the numbers off")
    E, M, list = Heads.new(5)
    eq(after(E, list) > 0, true, "drawn by the game: asked")
    for _, head in ipairs(list) do head.bar.drawn = false end
    eq(after(E, list), 0, "no bar")
    for _, head in ipairs(list) do head.bar.drawn = true end
    -- a scene change in the middle of it: what the mod kept of the bars is gone, and only its own screen is asked for
    local was
    eq(after(E, list, function()
        was = Heads.number(E, list[1])
        scene_change()
    end), 1, "a scene change")
    Heads.same(Heads.number(E, list[1]), was, "the numbers stay")
    for _, fn in ipairs(W.resets) do fn() end
    eq(after(E, list, function() for _, fn in ipairs(W.resets) do fn() end end), 0, "a script reset")
    eq(M.info().errors, 0, "no error caught")
    E = gui_world()
    E.ready[GUI_SCREEN] = false
    bars_scene()
    E.scene = W.scene
    gauge(W.goblin)
    M = load()
    for _ = 1, 5 do game_frame(E) end
    eq(M.info().renderer.state, "opening", "opening")
    eq(after(E, {}), 0, "while it opens")
end)

test("an error after LateUpdateBehavior is told once, and the game goes on drawing the numbers", function()
    local E, M, list = Heads.new(2, { debug = true })
    local was = Heads.number(E, list[1])
    local gauges = mod("game/gauges")
    local place = gauges.place
    gauges.place = function() error("boom") end
    Heads.camera(list, 30, 0)
    for turn = 1, 20 do
        game_frame(E)
        near(Heads.number(E, list[1])[1], was[1] + (turn - 1) * 40, 1, "a frame behind, as the frame has it")
    end
    eq(M.info().errors, 1, "one error")
    eq(lines_with(R.files[LOG_FILE], "error enemy bars moved: "), 1, "told once")
    eq(M.info().renderer.state, "ready", "the game's look stays")
    gauges.place = place
    scene_change()
    game_frame(E)
    game_frame(E)
    near(Heads.number(E, list[1])[1], was[1] + 22 * 40, 1, "tried again after a scene change")
    eq(M.info().errors, 1, "no other error")
end)

test("a script reset hides the screen, the next Lua state destroys it before it makes its own", function()
    local E = gui_world()
    local M = load()
    fight(strike)
    until_ready(E, M)
    game_frame(E)
    local old = gui_screen(E)
    eq(old.drawn, true, "shown")
    for _, fn in ipairs(W.resets) do fn() end
    eq(old.drawn, false, "hidden")
    -- the new Lua state in the same game
    new_state()
    DD2DM = { clock = function() return W.t end }
    W.entries, W.after, W.resets = {}, {}, {}
    M = load()
    until_ready(E, M)
    eq(old.dead, true, "the old one destroyed")
    eq(#E.live(GUI_NAME), 6, "one screen and its five donors")
end)

test("the game's callbacks are registered once, and drive the handlers of the latest load", function()
    local E = gui_world()
    load()
    game_frame(E)
    local M = load()
    game_frame(E)
    local late = 0
    for _, e in ipairs(W.entries) do
        if e.name == "LateUpdateBehavior" then late = late + 1 end
    end
    eq(late, 1, "LateUpdateBehavior once"); eq(#W.resets, 1, "the reset once")
    eq(#W.after, 1, "and once after it"); eq(W.after[1].name, "LateUpdateBehavior", "after that")
    local ticks = ""
    M.on_late_update = function() ticks = ticks .. "before " end
    M.on_late_updated = function() ticks = ticks .. "after" end
    game_frame(E)
    eq(ticks, "before after", "the latest handlers")
    M.on_late_update = function() error("boom") end
    M.on_late_updated = nil
    game_frame(E)
    eq(M.info().errors, 1, "one that raises is caught")
    -- a game without what the look stands on: nothing of its GUI is asked in them, and info() says what is missing
    world()
    local resets = {}
    re.on_script_reset = function(fn) resets[#resets + 1] = fn end
    M = load()
    frame()
    local calls = #R.calls
    late = 0
    for _, e in ipairs(W.entries) do
        if e.name == "LateUpdateBehavior" then
            late = late + 1
            for _ = 1, 40 do e.fn() end
        end
    end
    for _, fn in ipairs(resets) do fn() end
    eq(late .. " " .. #resets, "1 1", "both callbacks: a pause for a window is given back in them")
    eq(#R.calls, calls, "no call of the game's")
    eq(M.info().renderer.state, "failed", "failed")
    eq(M.info().renderer.error, "sdk.create_resource is missing", "why")
    eq(M.info().errors, 0, "no error: imgui draws")
end)

T.finish()
