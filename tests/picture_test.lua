package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

-- A window that the game's picture does not fill (game/picture.lua, ui/gfx.lua): with black at the sides or above and
-- below, everything the mod draws and the mouse finds is in the picture as it is on a display of the picture's size,
-- in both looks; where the picture is all of the window nothing is done to any call. In the running mod, through the
-- entry file; what is seen is reckoned in the window's px (tests/stubs/view.lua).
local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local R = require("stubs/reframework")
local ui = require("stubs/ui")

local open = io.open -- taken before the stub puts its in-memory io in its place
local ENTRY = "mod/reframework/autorun/DD2DamageMeter.lua"
local SETTINGS_FILE, LOG_FILE = "DD2DamageMeter/settings.json", "DD2DamageMeter/debug.log"
local JOURNAL, SETTINGS, OVERLAY = "DD2DamageMeter journal", "DD2DamageMeter settings", "DD2DamageMeter overlay"
local F7, F8, ENTER, LEFT, UP = 0x76, 0x77, 0x0D, 0x25, 0x26
local HC, DI = "app.HitController", "app.HitController.DamageInfo"
local UPDATE = "updateDamage(" .. DI .. ", System.UInt32, System.Single, System.Boolean)"
local STATIC = { static = true }
local LOOKS = { "native", "imgui" }

-- { the window, the picture in the middle of it }
local SIDES = { 3440, 1440, 2560, 1440 }
local ABOVE = { 1920, 1200, 1920, 1080 }
local BARRED = { SIDES, ABOVE }

local W, E, V

local function mod(name) return require("DD2DamageMeter/" .. name) end

local function corner(d) return (d[1] - (d[3] or d[1])) / 2, (d[2] - (d[4] or d[2])) / 2 end

local function put(d) V.put(d[1], d[2], d[3], d[4]) end

local function char(go, o)
    local c = R.character({ go = go, hp = o.hp, max_hp = o.full or o.hp, chara_id = o.id })
    W.names[c] = o.name
    c.methods["isHostile(app.Character)"] = function() return o.hostile == true end
    c.hc = R.object(HC, {}, { get_Hp = function() return c.hp end, get_CachedCharacter = function() return c end })
    return c
end

local function new_state()
    for name in pairs(package.loaded) do
        if name:find("^DD2DamageMeter/") then package.loaded[name] = nil end
    end
    DD2DM, DD2DM_HOOKS = nil, nil
end

-- The mod's Lua state on the game there is. The bars are the game's as game/gauges.lua gives them: W.heads over two
-- enemies, W.boss, W.hud, changed at will.
local function load_mod()
    new_state()
    W.entries, W.after = {}, {}
    re.on_pre_application_entry = function(name, fn) W.entries[#W.entries + 1] = { name = name, fn = fn } end
    re.on_application_entry = function(name, fn) W.after[#W.after + 1] = { name = name, fn = fn } end
    DD2DM = { clock = function() return W.t end }
    local M = dofile(ENTRY)
    mod("main/windows").SECONDS = 0
    local gauges = mod("game/gauges")
    gauges.shown = function()
        local list = {}
        for i, h in ipairs(W.heads) do list[i] = { character = h.character, x = h.x, y = h.y, head = h } end
        return list
    end
    gauges.mark = function(bar) return bar.head end
    gauges.place = function(head) return head.x, head.y end
    gauges.boss = function() return W.boss and { character = W.boss, x = 564, y = 109.5, width = 776 } or nil end
    gauges.player = function() return W.hud end
    gauges.signs = function() return nil end
    mod("game/player_vitals").read = function()
        return { hp = 1778, hp_max = 1790, hp_full = 1792, sp = 1212, sp_max = 1290, sp_full = 1290 }
    end
    return M
end

-- A fresh game on the display d, the player in the world. o: the saved settings.
local function world(look, d, o)
    new_state()
    R.new({ io = true })
    ui.install()
    W = { t = 100, names = {}, mode = 0 }
    local saved = { renderer = look, debug = true, scale = 1, scale_by_display = true, window_x = 40, window_y = 300,
        enemy_info = "off" }
    for k, v in pairs(o or {}) do saved[k] = v end
    R.json_files[SETTINGS_FILE] = saved
    E = require("stubs/gui_engine").install(R)
    V = E.view
    put(d)
    R.state.project = function(p) return V.project(p.x, p.y) end
    R.method("app.GUIBase", "getName(app.Character)", function(c) return W.names[c] end, STATIC)
    R.method(HC, "damageProc(" .. DI .. ")", function() return true end)
    R.method(HC, UPDATE, function() end)
    R.method("app.GuiManager", "OnChangeSceneType(System.Int32)", function() end)
    R.method("app.BattleManager", "get_BattleMode", function() return W.mode end)
    R.method("app.BattleManager", "get_IsBattleEnding", function() return false end)
    R.singleton("app.BattleManager", R.object("app.BattleManager"))
    W.player = char("ch000000_00", { name = "Guts", id = 2891076981, hp = 2400 })
    W.goblin = char("ch220003_00_15", { name = "Goblin", id = 220003, hostile = true, hp = 100000 })
    W.wolf = char("ch230005_00_7", { name = "Wolf", id = 230005, hostile = true, hp = 7777, full = 9000 })
    W.heads = { { character = W.goblin, x = 400, y = 380 }, { character = W.wolf, x = 1500, y = 520 } }
    W.boss = char("ch250000_00", { name = "Griffin", id = 250000, hostile = true, hp = 54321, full = 90000 })
    W.hud = { hp = { x = 570, y = 1010, width = 780, height = 7 },
        sp = { x = 570, y = 1026.6, width = 780, height = 6 }, alpha = 1 }
    R.method("app.CharacterManager", "get_ManualPlayer", function() return W.player end)
    R.singleton("app.CharacterManager", R.object("app.CharacterManager"))
    R.method("app.PawnManager", "get_PawnCharacterList", function() return R.list({}) end)
    R.singleton("app.PawnManager", R.object("app.PawnManager"))
    return load_mod()
end

local function late(entries)
    for _, e in ipairs(entries) do
        if e.name == "LateUpdateBehavior" then E.late(e.fn) end
    end
end

-- One frame as the game runs it: the drawing, then the LateUpdateBehavior of the next one, in which `moves` happens.
local function frame(moves)
    W.t = W.t + 1 / 60
    for i = #W.entries, 1, -1 do
        local e = W.entries[i]
        if e.name == "BeginRendering" and e.fn() == re.CallbackNextAction.STOP then table.remove(W.entries, i) end
    end
    ui.clear_calls()
    R.advance(1)
    late(W.entries)
    if moves then moves() end
    late(W.after)
end

local function frames(n) for _ = 1, n do frame() end end

local function press(vk)
    ui.keys_down[vk] = true
    frame()
    ui.keys_down[vk] = nil
    frame()
end

local function settle(M)
    for _ = 1, 100 do
        frame()
        local state = M.info().renderer.state
        if state == "ready" or state == "off" then return frames(3) end
    end
    error("not ready: " .. T.str({ M.info().renderer.state, tostring(M.info().renderer.error) }))
end

local function sound(M, what)
    eq(M.info().errors, 0, what .. ": no error caught: " .. tostring(M.info().last_error))
end

-- A blow of the player's on `victim` that lands at (x, y) of the picture (0..1 of its width and height).
local function blow(victim, amount, x, y)
    local aud = R.object("app.AttackUserData", { _ElementType = -1 }, { get_Name = function() return "attack" end })
    local di = R.object(DI, { ["<DamageHitController>k__BackingField"] = victim.hc,
        ["<AttackHitController>k__BackingField"] = W.player.hc, ["<AttackUserData>k__BackingField"] = aud,
        ["<Position>k__BackingField"] = { x = x, y = y, z = 1 } })
    R.enter(R.hook_of(HC, "damageProc"), { R.CTX, R.obj_slot(victim.hc), R.obj_slot(di) })
    R.enter(R.hook_of(HC, "updateDamage"), { R.CTX, R.obj_slot(victim.hc), R.obj_slot(di), R.int_slot(0xFFFFFFFF),
        R.f32_slot(amount), R.int_slot(0) })
    victim.hp = victim.hp - amount
    R.leave(nil)
    R.leave(true)
end

-- What is seen --------------------------------------------------------------------------------------------------

-- The mod's screen in the game's GUI, nil without one that is drawn.
local function gui_view()
    for _, go in ipairs(E.live("HiddenNumbers.gui")) do
        if go.gui and go.gui.path == "Gui/ui01/Common/Dummy.gui" and go.drawn then return go.gui.view end
    end
    return nil
end

-- Everything the game shows of the mod: { what, x, y, w, h } in the window's px.
local function game_seen()
    local view, out = gui_view(), {}
    if view == nil then return out end
    local size = view.props.ScreenSize
    local function walk(parent, dx, dy)
        for _, el in ipairs(parent.children) do
            local p = el.props
            if p.Visible ~= false and p.Position then
                local x, y = dx + p.Position.x, dy + p.Position.y
                local s = p.FontSize or p.Size or { w = 0, h = 0 }
                local x0, y0 = V.seen(x, y, size.w, size.h)
                local x1, y1 = V.seen(x + s.w, y + s.h, size.w, size.h)
                out[#out + 1] = { el.class .. " " .. tostring(p.Message or ""), x0, y0, x1 - x0, y1 - y0 }
                walk(el, x, y)
            end
        end
    end
    walk(view, 0, 0)
    return out
end

-- Everything imgui draws, and its windows and buttons, which are there for the mouse in both looks.
local function imgui_seen()
    local out = {}
    for _, c in ipairs(ui.calls) do
        local what = c.fn .. " " .. tostring(c.text or c.id or "")
        if c.points then
            for _, p in ipairs(c.points) do out[#out + 1] = { what, p.x, p.y, 0, 0 } end
        elseif c.x0 then
            out[#out + 1] = { what, c.x0, c.y0, c.x1 - c.x0, c.y1 - c.y0 }
        elseif c.x then
            out[#out + 1] = { what, c.x, c.y, c.w or c.px or 0, c.h or 0 }
        elseif c.fn == "begin_window" then
            out[#out + 1] = { what .. c[1], ui.places[c[1]].x, ui.places[c[1]].y, 0, 0 }
        end
    end
    return out
end

-- All of it as lines, against the corner (cx, cy) of the picture.
local function seen(cx, cy)
    local out = {}
    for _, list in ipairs({ game_seen(), imgui_seen() }) do
        for _, s in ipairs(list) do
            out[#out + 1] = string.format("%s at %.2f %.2f, %.2f x %.2f", s[1], s[2] - cx, s[3] - cy, s[4], s[5])
        end
    end
    table.sort(out)
    return out
end

local function same(got, want, what)
    eq(#want > 10, true, what .. ": something is drawn: " .. #want)
    for i = 1, math.max(#got, #want) do
        if got[i] ~= want[i] then
            error(string.format("%s: line %d of %d (%d): %s, not %s", what, i, #got, #want, tostring(got[i]),
                tostring(want[i])), 2)
        end
    end
end

-- Where the first thing whose words have `s` in them is seen in the window: x, y, and its height.
local function find(s)
    for _, list in ipairs({ game_seen(), imgui_seen() }) do
        for _, e in ipairs(list) do
            if e[1]:find(s, 1, true) and (e[1]:find("^Text") or e[1]:find("^add_text")) then return e[2], e[3], e[4] end
        end
    end
    return nil
end

-- A click of the mouse at (x, y) of the window: on the button there, the one drawn last.
local function click(x, y)
    local hit
    for _, c in ipairs(ui.calls_of("invisible_button")) do
        if x >= c.x and x < c.x + c.w and y >= c.y and y < c.y + c.h then hit = c.id end
    end
    if hit then ui.press(hit) end
    frame()
    return hit
end

-- What the player sees, scene after scene: name -> what brings it about.
local SCENES = {
    { "the world", function()
        W.mode = 2
        frames(2)
        blow(W.goblin, 1234, 0.21, 0.4)
        blow(W.wolf, 432, 0.93, 0.62)
        frames(20)
        blow(W.goblin, 555, 0.05, 0.1)
        frames(2)
    end },
    { "the enemy plate and the buildup", function(M)
        M.state.settings:set("enemy_info", "full")
        frames(5)
    end },
    { "the numbers after the game has moved its bars", function()
        frame(function() for _, h in ipairs(W.heads) do h.x, h.y = h.x + 31.3, h.y - 12.6 end end)
    end },
    { "the journal", function()
        W.mode = 0
        frames(400)
        press(F7)
        frames(3)
    end },
    { "the settings, the mouse on", function()
        press(F7)
        ui.drawing_ui = true
        press(F8)
        frames(3)
    end },
    { "the meter being moved", function(M)
        local SW = M.state.settings_window
        SW.page, SW.inside, SW.rows = "meter", true, { meter = "move_meter" }
        press(ENTER)
        frames(3)
    end },
}

-- fn(scene's name) in each scene, one after the other in one game.
local function through(M, fn)
    settle(M)
    for _, s in ipairs(SCENES) do
        s[2](M)
        fn(s[1])
    end
    sound(M, "all the scenes")
end

for _, look in ipairs(LOOKS) do
    for _, d in ipairs(BARRED) do
        test(string.format("%s, a picture of %dx%d in a window of %dx%d: all as on a display of its size", look, d[3],
                d[4], d[1], d[2]), function()
            local want = {}
            through(world(look, { d[3], d[4] }), function(scene) want[scene] = seen(0, 0) end)
            local cx, cy = corner(d)
            through(world(look, d), function(scene) same(seen(cx, cy), want[scene], scene) end)
        end)
    end
end

test("the numbers stand by the game's own bars, and a blow's where it landed", function()
    for _, look in ipairs(LOOKS) do
        for _, d in ipairs(BARRED) do
            local where = string.format("%s %dx%d", look, d[1], d[2])
            local M = world(look, d)
            settle(M)
            W.mode = 2
            frames(2)
            blow(W.goblin, 8642, 0.9, 0.3)
            frames(2)
            local f = d[4] / 1080
            local function by(text, gx, gy, far, what)
                local x, y = find(text)
                eq(x ~= nil, true, where .. ": " .. what .. " is there")
                local bx, by_ = V.seen(gx, gy, 1920, 1080)
                eq(math.abs(x - bx) < far * f and math.abs(y - by_) < 40 * f, true,
                    string.format("%s: %s at %.0f %.0f, its bar at %.0f %.0f", where, what, x, y, bx, by_))
            end
            by("91 358", 400, 380, 200, "the number over a head at the left")
            by("7 777", 1500, 520, 200, "the one at the right")
            by("54 321", 564 + 776, 109.5, 30, "the boss's")
            by("1 778", 570 + 780, 1010, 320, "the player's")
            by("8 642", 0.9 * 1920, 0.3 * 1080, 60, "the blow's")
            sound(M, where)
        end
    end
end)

test("a point of the world out of the picture has no number, one at its very edge has", function()
    for _, look in ipairs(LOOKS) do
        local M = world(look, SIDES)
        settle(M)
        W.mode = 2
        frames(2)
        blow(W.goblin, 1111, -0.02, 0.5)
        blow(W.goblin, 2222, 1.02, 0.5)
        frame()
        eq(find("1 111"), nil, look .. ": left of it"); eq(find("2 222"), nil, look .. ": right of it")
        eq(find("3 333"), nil, look .. ": nor one of both")
        blow(W.wolf, 3131, 0.999, 0.5)
        frame()
        eq(find("3 131") ~= nil, true, look .. ": at the edge")
    end
end)

-- The mouse -----------------------------------------------------------------------------------------------------

local function kept(M) return M.state.settings.values.window_x .. " " .. M.state.settings.values.window_y end

-- The player takes the meter's window with the mouse to (x, y) of the game's window and lets it go there.
local function drag(x, y)
    ui.mouse_down = true
    frame()
    ui.places[OVERLAY] = { x = x, y = y }
    frames(2)
    ui.mouse_down = false
    frames(3)
end

local function summary(M)
    settle(M)
    W.mode = 2
    frames(2)
    blow(W.goblin, 1234, 0.5, 0.5)
    frames(60)
end

test("the meter goes where the mouse takes it, and its place is told in the picture's pixels", function()
    for _, look in ipairs(LOOKS) do
        for _, d in ipairs(BARRED) do
            local where = string.format("%s %dx%d", look, d[1], d[2])
            local cx, cy = corner(d)
            local M = world(look, d)
            summary(M)
            ui.drawing_ui = true
            frame()
            local x0, y0 = find("Guts")
            drag(cx + 700, cy + 410)
            eq(kept(M), "700 410", where .. ": kept")
            local x1, y1 = find("Guts")
            near(x1 - x0, 660, 0.01, where .. ": seen as far across"); near(y1 - y0, 110, 0.01, where .. ": and down")
            local p = ui.places[OVERLAY]
            eq(p.x == cx + 700 and p.y == cy + 410, true, where .. ": the window under it")
            sound(M, where)
        end
    end
end)

-- Where the meter's window is in the picture of d, "x y"; and that all of the meter is where it may be: in the picture
-- when the game draws, in the window when imgui does.
local function stands(d)
    local cx, cy = corner(d)
    local p = ui.places[OVERLAY]
    return string.format("%.0f %.0f", p.x - cx, p.y - cy)
end

local function all_inside(look, d, what)
    local x0, y0 = corner(d)
    local w, h = d[3] or d[1], d[4] or d[2]
    if look == "imgui" then x0, y0, w, h = 0, 0, d[1], d[2] end
    local left, right, down = mod("ui/overlay").extent()
    local p = ui.places[OVERLAY]
    eq(p.x - left >= x0 and p.x + right <= x0 + w and p.y >= y0 and p.y + down <= y0 + h, true,
        string.format("%s, %s: all of it is there: %.0f %.0f", look, what, p.x, p.y))
end

test("the meter let go on the black: the old look leaves it there, the game's puts it into the picture", function()
    for _, look in ipairs(LOOKS) do
        for _, d in ipairs(BARRED) do
            local where = string.format("%s %dx%d", look, d[1], d[2])
            local M = world(look, d)
            summary(M)
            ui.drawing_ui = true
            frame()
            for _, to in ipairs({ { -20, -10 }, { d[1] - 60, d[2] - 20 }, { 5, 3 } }) do
                drag(to[1], to[2])
                all_inside(look, d, where)
                eq(kept(M), stands(d), where .. ": the place kept is the one seen")
            end
            local place = stands(d)
            if look == "imgui" then
                local p = ui.places[OVERLAY]
                eq(p.x .. " " .. p.y, "5 3", where .. ": left alone on the black")
            end
            ui.drawing_ui = false -- the settings are saved when the menu is closed
            frames(3)
            M = load_mod()
            summary(M)
            eq(stands(d), place, where .. ": and after a restart")
            eq(kept(M), place, where .. ": as it was saved")
            sound(M, where)
        end
    end
end)

test("the meter's place on the black waits while the game draws it, and while there is no black", function()
    for _, d in ipairs(BARRED) do
        local cx, cy = corner(d)
        local place = string.format("%d %d", 20 - cx, 10 - cy)
        local edge = string.format("%d %d", math.max(0, 20 - cx), math.max(0, 10 - cy))
        local M = world("native", d, { window_x = 20 - cx, window_y = 10 - cy })
        local function look(name)
            M.state.settings:set("renderer", name)
            for _ = 1, 40 do frame() end
        end
        summary(M)
        eq(stands(d), edge, "a place on the black: the picture's edge"); eq(kept(M), place, "it is kept")
        look("imgui")
        eq(stands(d), place, "there in the old look"); eq(kept(M), place, "and kept")
        look("native")
        eq(stands(d), edge, "and back")
        look("imgui")
        eq(stands(d), place, "there again")
        put({ d[3], d[4] })
        frames(3)
        eq(stands({ d[3], d[4] }), edge, "without the black: the edge")
        eq(kept(M), place, "the place waits")
        put(d)
        frames(3)
        eq(stands(d), place, "and is there with it")
        sound(M, "all of it")
    end
end)

test("the meter moved by the keys and the mouse stays where it may be, also when that changes meanwhile", function()
    for _, look in ipairs(LOOKS) do
        local M = world(look, SIDES)
        settle(M)
        ui.drawing_ui = true
        press(F8)
        local SW = M.state.settings_window
        SW.page, SW.inside, SW.rows = "meter", true, { meter = "move_meter" }
        press(ENTER)
        frames(3)
        eq(stands(SIDES), "40 300", look .. ": where it was")
        ui.keys_down[LEFT], ui.keys_down[UP] = true, true
        frames(200)
        ui.keys_down[LEFT], ui.keys_down[UP] = nil, nil
        frame()
        all_inside(look, SIDES, "the keys")
        local x, y = stands(SIDES):match("(%S+) (%S+)")
        eq(y, "0", look .. ": up to the edge")
        eq(tonumber(x) < -400, look == "imgui", look .. ": over the black: " .. x)
        drag(3300, 700)
        all_inside(look, SIDES, "the mouse")
        drag(440 + 900, 250)
        eq(stands(SIDES), "900 250", look .. ": where it was let go")
        put(ABOVE)
        frames(3)
        eq(stands(ABOVE), "900 250", look .. ": another picture")
        press(ENTER)
        frames(3)
        eq(M.state.move, nil, look .. ": done"); eq(kept(M), "900 250", look .. ": kept")
        sound(M, look)
    end
end)

test("a click finds what is seen there: a tab of the journal, a page and a switch of the settings", function()
    for _, look in ipairs(LOOKS) do
        for _, d in ipairs(BARRED) do
            local where = string.format("%s %dx%d", look, d[1], d[2])
            local M = world(look, d)
            summary(M)
            W.mode = 0
            frames(400)
            ui.drawing_ui = true
            press(F7)
            frame()
            local x, y, h = find("Skills")
            click(x + 3, y + h / 2)
            frame()
            eq(M.state.journal.tab, "skills", where .. ": the tab")
            press(F7)
            press(F8)
            frame()
            x, y, h = find("Hidden Stats")
            click(x + 3, y + h / 2)
            frame()
            eq(M.state.settings_window.page, "hidden_stats", where .. ": the page")
            sound(M, where)
        end
    end
end)

-- The window changes while the game runs ------------------------------------------------------------------------

test("another window mode in the running game: all goes along at the next frame, and back", function()
    -- the whole window, black at the sides with the same picture, a wide picture, black above and below
    local MODES = { { 2560, 1440 }, SIDES, { 3440, 1440 }, ABOVE, { 1920, 1080 }, SIDES, { 2560, 1440 } }
    for _, look in ipairs(LOOKS) do
        local function scene(M)
            summary(M)
            W.t = 200
            frames(5)
        end
        local M = world(look, MODES[1])
        scene(M)
        local Gfx = mod("ui/gfx")
        for i = 2, #MODES do
            local d, epoch = MODES[i], Gfx.epoch()
            put(d)
            frames(5)
            local where = string.format("%s, mode %d", look, i)
            eq(Gfx.epoch() > epoch, true, where .. ": the epoch grows")
            epoch = Gfx.epoch()
            frames(3)
            eq(Gfx.epoch(), epoch, where .. ": once")
            local cx, cy = corner(d)
            local w, h = Gfx.display()
            eq(w, d[3] or d[1], where .. ": as wide as the picture"); eq(h, d[4] or d[2], where .. ": as high")
            local p = ui.places[OVERLAY]
            eq(string.format("%.0f %.0f", p.x - cx, p.y - cy), "40 300", where .. ": the meter where it was in it")
            local gx, gy = find("7 777")
            local bx, by = V.seen(1500, 520, 1920, 1080)
            eq(math.abs(gx - bx) < 200 and math.abs(gy - by) < 50, true, where .. ": a number by its bar")
        end
        sound(M, look)
    end
end)

test("the meter put near the right edge of a wide picture is held in a narrower one, and is back after it", function()
    for _, look in ipairs(LOOKS) do
        local M = world(look, { 3440, 1440 }, { window_x = 2900, window_y = 900 })
        summary(M)
        eq(ui.places[OVERLAY].x, 2900, look .. ": where it was saved")
        put({ 3440, 1440, 1920, 1080 })
        frames(3)
        eq(kept(M), "2900 900", look .. ": the saved place stays")
        all_inside(look, { 3440, 1440, 1920, 1080 }, "a smaller picture")
        put({ 3440, 1440 })
        frames(3)
        eq(ui.places[OVERLAY].x .. " " .. ui.places[OVERLAY].y, "2900 900", look .. ": back")
        sound(M, look)
    end
end)

-- The rectangle ------------------------------------------------------------------------------------------------

-- How often debug.log has the line that ends so.
local function told(how)
    local _, n = (R.files[LOG_FILE] or ""):gsub("picture: [^\n]*; " .. (how or "the whole window is taken"), "")
    return n
end

test("a rectangle that cannot be read or is none: the whole window, as without one, and one line of it", function()
    local BAD = {
        ["no table"] = function() V.says = 17 end,
        ["not a number"] = function() V.says = { 440, 0, 0 / 0, 1440 } end,
        ["infinite"] = function() V.says = { 440, 0, math.huge, 1440 } end,
        ["a side missing"] = function() V.says = { 440, 0, nil, 1440 } end,
        ["empty"] = function() V.says = { 440, 0, 440, 1440 } end,
        ["turned about"] = function() V.says = { 3000, 0, 440, 1440 } end,
        ["left of the window"] = function() V.says = { -2, 0, 2560, 1440 } end,
        ["past its lower edge"] = function() V.says = { 440, 0, 3000, 1442 } end,
        ["in the upper left corner"] = function() V.says = { 0, 0, 2560, 1080 } end,
        ["nearer to one side"] = function() V.says = { 445, 0, 3000, 1440 } end,
        ["nearer to the top"] = function() V.says = { 0, 60, 3440, 1370 } end,
        ["raising"] = function() V.poison = true end,
        ["no such method"] = function() R.undeclare("via.SceneView") end,
    }
    for _, look in ipairs(LOOKS) do
        summary(world(look, { 3440, 1440 }))
        local want = seen(0, 0)
        for what, spoil in pairs(BAD) do
            local M = world(look, { 3440, 1440 })
            spoil()
            summary(M)
            same(seen(0, 0), want, look .. ", " .. what)
            eq(told(), 1, look .. ", " .. what .. ": told once")
            sound(M, what)
        end
    end
end)

test("a rectangle in the pixels the game draws at, in a larger window: not taken for black bars", function()
    for _, look in ipairs(LOOKS) do
        summary(world(look, { 3840, 2160 }))
        local want = seen(0, 0)
        local M = world(look, { 3840, 2160 })
        V.says = { 0, 0, 2560, 1440 }
        summary(M)
        same(seen(0, 0), want, look)
        eq(told(), 1, look .. ": told once")
        eq(R.files[LOG_FILE]:find("picture: not in the middle: 0.0 0.0 2560.0 1440.0 in 3840 x 2160;", 1, true) ~= nil,
            true, look .. ": and why")
        -- known before, and then such a one: nothing of the old one stays
        put(SIDES)
        V.says = nil
        frame()
        local Gfx = mod("ui/gfx")
        eq(Gfx.display(), 2560, look .. ": black bars")
        for what, says in pairs({ corner = { 0, 0, 2560, 1440 }, outside = { 1000, 0, 3560, 1440 } }) do
            V.says = says
            frame()
            eq(Gfx.display(), 3440, look .. ": the whole window at once: " .. what)
            V.says = nil
            frame()
            eq(Gfx.display(), 2560, look .. ": and back")
        end
        sound(M, look)
    end
end)

test("no rectangle for some frames: the picture stays what it was; for good: the whole window", function()
    local NONE = {
        ["empty"] = function() V.says = { 0, 0, 0, 0 } end,
        ["unreadable"] = function() V.says = 17 end,
        ["raising"] = function() V.poison = true end,
    }
    for _, look in ipairs(LOOKS) do
        for what, spoil in pairs(NONE) do
            local where = look .. ", " .. what
            local M = world(look, SIDES, look == "imgui" and { window_x = -400 } or nil)
            summary(M)
            local Gfx = mod("ui/gfx")
            local place, epoch = stands(SIDES), Gfx.epoch()
            local function still(n, why)
                for i = 1, n do
                    frame()
                    eq(Gfx.display(), 2560, where .. ", " .. why .. ": frame " .. i)
                    eq(stands(SIDES), place, where .. ", " .. why .. ": the meter")
                end
                eq(Gfx.epoch(), epoch, where .. ", " .. why .. ": nothing measured is forgotten")
            end
            spoil()
            still(60, "a second")
            W.t = W.t + 30 -- one frame of a load that takes as long
            still(30, "a long frame")
            V.says, V.poison = nil, nil
            still(5, "there again")
            spoil()
            still(100, "a second time: the time begins anew")
            eq(told("the last one known stays"), 1, where .. ": told once"); eq(told(), 0, where .. ": as it was")
            frames(30)
            eq(Gfx.display(), 3440, where .. ": not for ever")
            eq(told(), 1, where .. ": told as well")
            V.says, V.poison = nil, nil
            frame()
            eq(Gfx.display(), 2560, where .. ": known at once")
            -- another window meanwhile
            spoil()
            frame()
            ui.display = { x = 1920, y = 1080 }
            frame()
            eq(Gfx.display(), 1920, where .. ": nothing of it in another window")
            sound(M, where)
        end
    end
end)

test("no main view: at a start the whole window, in a load what the picture was", function()
    for _, look in ipairs(LOOKS) do
        local M = world(look, SIDES)
        V.gone = true
        settle(M)
        local Gfx = mod("ui/gfx")
        eq(Gfx.display(), 3440, look .. ": at a start")
        V.gone = false
        frame()
        eq(Gfx.display(), 2560, look .. ": known at once")
        V.gone = true
        local epoch = Gfx.epoch()
        frames(20)
        eq(Gfx.display(), 2560, look .. ": a load moves nothing"); eq(Gfx.epoch(), epoch, look .. ": nor forgets")
        put({ 1920, 1080 })
        frame()
        eq(Gfx.display(), 1920, look .. ": another window meanwhile: all of it")
        V.gone = false
        frame()
        eq(Gfx.display(), 1920, look .. ": and with the view there")
        eq(told(), 0, look .. ": nothing to tell")
        sound(M, look)
    end
end)

test("the picture's rectangle: whole pixels, its share of a projected point, a window known by another size", function()
    world("imgui", SIDES)
    local Picture = mod("game/picture")
    local function look(w, h)
        local p = Picture.look(w, h, 0)
        return p and string.format("%g %g %g %g, %.4f %.4f", p.x, p.y, p.w, p.h, p.across, p.down) or "all"
    end
    eq(look(3440, 1440), "440 0 2560 1440, 0.7442 1.0000", "black at the sides")
    eq(rawequal(Picture.look(3440, 1440, 0), Picture.look(3440, 1440, 0)), true, "the same as long as nothing changes")
    V.rect = { 440, 0, 3000, 1440 }
    eq(look(3440, 1440), "440 0 2560 1440, 0.7442 1.0000", "whole numbers from the game")
    V.rect = { 0.4, 59.6, 1920.3, 1140.4 }
    ui.display = { x = 1920, y = 1200 }
    eq(look(1920, 1200), "0 60 1920 1080, 1.0000 0.9000", "to whole pixels, cut to the window")
    for _, all in ipairs({ { 0, 0, 1920, 1200 }, { 0, 0.9, 1919.2, 1199.1 }, { -1, -1, 1921, 1201 } }) do
        V.rect = all
        eq(look(1920, 1200), "all", "within a pixel of the window: " .. T.str(all))
        eq(Picture.trouble(), nil, "nothing wrong with it")
    end
    -- edges that the game rounds: still in the middle
    for _, near_it in ipairs({ { 441, 0, 3001, 1440 }, { 438, 0, 2998, 1440 }, { 440.5, 0, 3000, 1440 } }) do
        V.rect, ui.display = near_it, { x = 3440, y = 1440 }
        eq(Picture.look(3440, 1440, 0) ~= nil, true, "a pixel or two off the middle: " .. T.str(near_it))
    end
    -- the game drawn at 1920 x 1080 and shown over all of a larger window
    V.rect = { 0, 0, 2560, 1440 }
    ui.display = { x = 2560, y = 1440 }
    eq(look(2560, 1440), "all", "whatever it is drawn at")
    -- a view that has the window at another size than imgui (the frame after a change): its share of the window counts
    V.window, V.rect = { 1720, 720 }, { 220, 0, 1500, 720 }
    eq(look(3440, 1440), "440 0 2560 1440, 1.4884 2.0000", "in imgui's pixels")
end)

-- The whole window ---------------------------------------------------------------------------------------------

test("where the picture is all of the window no call is touched: the same functions, the same calls", function()
    local function calls_of(d, view)
        local M = world("imgui", d)
        if not view then R.undeclare("via.SceneView"); V.gone = true end
        local out = {}
        through(M, function(scene)
            for _, c in ipairs(ui.calls) do
                local args = {}
                for i = 1, c.n do
                    local a = c[i]
                    args[i] = type(a) == "table" and tostring(a[1]) .. ":" .. tostring(a[2]) or tostring(a)
                end
                out[#out + 1] = scene .. ": " .. c.fn .. " " .. table.concat(args, " ")
            end
        end)
        return out
    end
    same(calls_of({ 2560, 1440 }, true), calls_of({ 2560, 1440 }, false), "call for call")

    local M = world("imgui", { 3440, 1440 })
    settle(M)
    local Gfx = mod("ui/gfx")
    Gfx.begin_frame(M.state.settings)
    for name, fn in pairs(imgui) do eq(rawequal(Gfx.imgui[name], fn), true, name .. " is imgui's own") end
    eq(rawequal(Gfx.draw.world_to_screen, draw.world_to_screen), true, "and the projection the game's")
    Gfx.end_frame()
    local asked = V.asked
    frames(10)
    eq(V.asked, asked + 10, "the game is asked once a frame")
end)

test("every call of a draw list that the mod makes is one whose places are known", function()
    world("imgui", SIDES)
    frame()
    local Gfx = mod("ui/gfx")
    Gfx.begin_frame(DD2DM.state.settings)
    ui.clear_calls()
    local dl = Gfx.imgui.get_background_draw_list()
    local P = { { 1, 2 }, { 3, 4 }, { 5, 6 }, { 7, 8 } }
    dl:add_text(P[1], 7, "a")
    dl:add_rect_filled(P[1], P[2], 7, 3, 0)
    dl:add_rect(P[1], P[2], 7, 3, 0, 2)
    dl:add_rect_filled_multi_color(P[1], P[2], 1, 2, 3, 4)
    dl:add_quad_filled(P[1], P[2], P[3], P[4], 7)
    dl:add_quad(P[1], P[2], P[3], P[4], 7, 2)
    Gfx.fade(0.5)
    Gfx.imgui.get_window_draw_list():add_text(P[1], 0x80FFFFFF, "weak")
    Gfx.end_frame()
    local faded = table.remove(ui.calls)
    eq(faded.x .. " " .. faded.y, "441 2", "a fading window: in its place"); eq(faded.col, 0x40FFFFFF, "and weaker")
    local known = {}
    for _, c in ipairs(ui.calls) do
        known[c.fn] = true
        eq(c.layer, "background", c.fn .. ": on its list")
        eq(c.x or c.x0 or c.points[1].x, 441, c.fn .. ": across"); eq(c.y or c.y0 or c.points[1].y, 2, c.fn .. ": down")
        if c.x1 then eq(c.x1, 443, c.fn .. ": its other corner") end
        if c.points then eq(c.points[4].x, 447, c.fn .. ": the last corner") end
        eq(c.col or c.ul == 1 and c.bl == 4 and 7, 7, c.fn .. ": the colours as they were")
    end
    eq(P[1][1], 1, "what was given stays as it is")
    -- and no file that draws makes another one (the damage numbers' own add_hit and add_heal draw nothing), nor asks
    -- imgui for a place that is not turned
    known.add_hit, known.add_heal = true, true
    local n = 0
    for module in pairs(package.loaded) do
        if module:find("^DD2DamageMeter/ui/") and module ~= "DD2DamageMeter/ui/gfx" then
            local f = assert(open("mod/reframework/autorun/" .. module .. ".lua", "rb"))
            local text = f:read("a"):gsub("%-%-[^\n]*", "")
            f:close()
            for name in text:gmatch("[.:\"](add_[a-z_]+)") do
                n = n + 1
                if not known[name] then error(module .. " calls " .. name) end
            end
            for name in text:gmatch("imgui%.([a-z_]*pos)%f[^a-z_]") do
                n = n + 1
                eq(rawequal(Gfx.imgui[name], imgui[name]), false, module .. ": " .. name)
            end
        end
    end
    eq(n > 40, true, "the files were read: " .. n)
end)

T.finish()
