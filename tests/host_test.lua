package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local R = require("stubs/reframework")
local Engine = require("stubs/gui_engine")
local Host = require("DD2DamageMeter/native/host")
local Skin = require("DD2DamageMeter/native/skin")

local NAME = Skin.OBJECT_NAME
local LEATHER, BASE, GLOW = Skin.DONORS.leather.path, Skin.DONORS.base.path, Skin.DONORS.glow.path
local TICK = 0.016

local E, host, now

-- A fresh game and a host that knows the display.
local function world()
    package.loaded["DD2DamageMeter/game/safe"] = nil
    R.new()
    E = Engine.install(R)
    now = 100
    host = Host.new({ clock = function() return now end })
    host:display(3440, 1440)
end

-- One LateUpdateBehavior `dt` s after the last.
local function tick(n, dt)
    for _ = 1, n or 1 do
        now = now + (dt or TICK)
        E.late(host.step, host)
    end
end

local function ready()
    host:start()
    for i = 1, 150 do
        if host.state ~= "opening" then break end
        tick()
        if i == 150 then error("not ready: " .. tostring(host.phase)) end
    end
    eq(host.state, "ready", "state (" .. tostring(host.error) .. ")")
end

local function screen()
    for _, go in ipairs(E.live(NAME)) do
        if go.gui and go.gui.path == Skin.SCREEN then return go end
    end
    return nil
end

local function children()
    return screen().gui.view.children
end

test("without what it stands on it fails at once, asks once and makes nothing", function()
    R.new()
    host = Host.new({ clock = function() return 0 end })
    host:start()
    eq(host.state, "failed", "state")
    eq(host.error, "sdk.create_resource is missing", "why")
    eq(host:usable(), false, "not usable")
    host:step()
    host:close()
    eq(host.state, "off", "closed")
    world()
    R.undeclare("via.gui.Text")
    host:start()
    eq(host.error:find("via.gui.Text.", 1, true), 1, "the missing type is named: " .. host.error)
    eq(#E.objects, 0, "nothing made")
    eq(host:check() ~= nil, true, "the answer is kept")
end)

test("a method that only makes it look better may be missing", function()
    world()
    local rect = sdk.find_type_definition("via.gui.MaskableElement")
    rect.methods = {}
    ready()
    local el = E.late(host.add, host, "Rect")
    E.late(host.set, host, el, "MaskType", 2)
    eq(el.obj.props.MaskType, nil, "not written")
end)

test("it opens over several ticks: hidden, over every menu, its units the display's pixels", function()
    world()
    host:start()
    eq(host.state, "opening", "opening")
    eq(#E.objects, 0, "nothing made outside of a tick")
    tick()
    local go = screen()
    eq(go ~= nil, true, "the screen's object")
    eq(go.drawn, false, "hidden while it opens")
    ready()
    eq(go.gui.RenderOutputID, 5, "output")
    eq(go.gui.Segment, 60, "segment")
    eq(go.gui.view.props.ScreenSize.w, 3440, "width"); eq(go.gui.view.props.ScreenSize.h, 1440, "height")
    eq(go.drawn, false, "still hidden: nothing was shown yet")
    E.late(host.show, host, true)
    eq(go.drawn, true, "shown")
    local writes = E.writes
    E.late(host.show, host, true)
    tick(5)
    eq(E.writes, writes, "a ready host that nobody asks for anything writes nothing")
    eq(E.refused, 0, "no child refused")
end)

test("glyphs are measured, at most 60 a tick, and widths are sums of them", function()
    world()
    E.widths["i"], E.widths["Ж"], E.widths["—"] = 0.25, 0.9, 1.1
    host:start()
    tick(2)
    local messages = 0
    for _ = 1, 20 do
        local before = #R.calls_of("get_DisplaySize()")
        tick()
        messages = math.max(messages, #R.calls_of("get_DisplaySize()") - before)
    end
    eq(host.state, "ready", "ready")
    eq(messages <= 61, true, "asks a tick: " .. messages)
    near(host:em("iЖi—"), 0.25 + 0.9 + 0.25 + 1.1, 1e-9, "the sum")
    near(host:em("HH"), 1.4, 1e-9, "H itself")
    near(host:em(""), 0, 1e-9, "nothing")
    near(host:em("a\nb"), 1.2, 1e-9, "a line feed has no width")
    near(host:em("a\xFFb"), 1.2, 1e-9, "nor has a broken byte")
    for _, s in ipairs({ "ABCxyz019~ ", "АЯаяЁёІі", "õäöüšžÕÄÖÜŠŽ", "·×≈→◆‹›…–—?°²“”„«»" }) do host:em(s) end
    eq(#host.wanted, 0, "all of these are known at the start")
end)

test("a glyph not known counts half, is learned in the next tick, and then the epoch grows", function()
    world()
    ready()
    E.widths["漢"] = 1.5
    local epoch = host.epoch
    near(host:em("a漢"), 1.1, 1e-9, "half a font size")
    eq(host.epoch, epoch, "nothing learned yet")
    tick()
    eq(host.epoch, epoch + 1, "the epoch grew")
    near(host:em("a漢"), 2.1, 1e-9, "its own width")
    tick(3)
    eq(host.epoch, epoch + 1, "once")
end)

test("texts drawn while it opens are measured again when their glyphs are known", function()
    world()
    E.widths["W"] = 1
    host:start()
    near(host:em("W"), 0.5, 1e-9, "a guess")
    local epoch = host.epoch
    ready()
    eq(host.epoch > epoch, true, "the epoch grew")
    near(host:em("W"), 1, 1e-9, "measured")
end)

test("the widths are right a frame before it is ready", function()
    world()
    E.widths["W"] = 1
    host:start()
    local last
    for _ = 1, 60 do
        last = host:em("W")     -- the frame drawn before this tick
        tick()
        if host.state == "ready" then break end
    end
    eq(host.state, "ready", "ready")
    near(last, 1, 1e-9, "the last frame before it is the one shown first")
end)

test("the elements have names of their own, and one gone astray stops it before anything is added", function()
    world()
    ready()
    local a = E.late(host.add, host, "Rect")
    local b = E.late(host.add, host, "Text")
    eq(#children(), 3, "the ruler and the two")
    eq(E.name_of(a.obj) ~= E.name_of(b.obj), true, "two names")
    eq(a.obj.permanent and E.strings[1].permanent, true, "they outlive the scripts")
    eq(host.elements, 3, "counted")

    world()
    R.method("via.gui.PlayObject", "get_Name()", function() return "something else" end)
    host:start()
    tick(1)
    local ok, err = pcall(tick, 5)
    eq(ok, false, "it raises")
    eq(tostring(err):find("name is not where it was", 1, true) ~= nil, true, tostring(err))
    eq(#screen().gui.view.children, 0, "nothing added")
    host:fail(err)
    tick()
    eq(#E.live(), 0, "all destroyed")
end)

test("the name of the last element is still inside the string", function()
    world()
    ready()
    host.used = 1498
    local el = E.late(host.add, host, "Rect")
    eq(#E.name_of(el.obj) > 0, true, "named")
    eq(host:room(), 1, "one more")
    E.late(host.add, host, "Rect")
    eq(host:room(), 0, "and no more")
end)

test("a refused child is an error", function()
    world()
    ready()
    R.method("via.gui.TransformObject", "addChildByScript(via.gui.PlayObject)", function() return false end)
    host:check()
    -- the methods are looked up once: point the one kept at the new answer
    host.m["via.gui.View"].addChildByScript = sdk.find_type_definition("via.gui.View"):get_method("addChildByScript")
    local ok, err = pcall(E.late, host.add, host, "Rect")
    eq(ok, false, "raised")
    eq(tostring(err):find("refused", 1, true) ~= nil, true, tostring(err))
end)

test("the donors lend their looks: from the right element, copied into the mod's own", function()
    world()
    ready()
    eq(#host.lost, 0, "nothing lost: " .. table.concat(host.lost, ", "))
    for _, go in ipairs(E.live(NAME)) do
        if go ~= screen() then eq(go.drawn, false, "a donor's screen stays hidden") end
    end
    eq(#E.live(NAME), 4, "the screen and three donors")
    for art, want in pairs({ leather = { LEATHER, 2 }, base = { BASE, 2 }, glow = { GLOW, 1 } }) do
        eq(host:has("Copy", art), true, art)
        local el = E.late(host.add, host, "Copy", art)
        local donor
        for _, go in ipairs(E.live(NAME)) do
            if go.gui.path == want[1] then donor = go end
        end
        eq(el.obj.copied_from, donor.gui.held[want[2]], art .. ": the look")
        eq(el.obj.parent, screen().gui.view, art .. ": on the mod's screen")
        eq(el.obj.props.ControlPoint, 0, "from its corner")
        eq(el.obj.props.Rotation.z, 0, "straight")
        eq(el.obj.props.Visible, true, "seen")
    end
end)

test("a missing donor or picture sheet loses only what is drawn with it", function()
    world()
    E.missing[LEATHER], E.missing[Skin.SHEETS.job] = true, true
    E.screens[BASE] = { { "Scale9Grid", "s9g_Other" } }
    ready()
    eq(host.waited < 2, true, "ready before anything else draws")
    eq(#host.lost, 0, "they may still come")
    tick(650)
    table.sort(host.lost)
    eq(table.concat(host.lost, ","), "base,job,leather", "lost")
    eq(host:has("Copy", "leather"), false, "no leather"); eq(host:has("Copy", "base"), false, "no base")
    eq(host:has("Texture", "job"), false, "no crests")
    eq(E.late(host.add, host, "Texture", "job"), nil, "none made")
    eq(host:has("Copy", "glow"), true, "the glow is there"); eq(host:has("Texture", "soft"), true, "and the backing")
end)

test("a donor that is slow does not hold it up, and its look joins later; one never ready is lost", function()
    world()
    E.ready[LEATHER], E.ready[GLOW] = 200, false
    ready()
    eq(host.waited < 2, true, "ready before anything else draws")
    eq(host:has("Copy", "leather"), false, "not there yet")
    tick(200)
    eq(host:has("Copy", "leather"), true, "there now")
    eq(#host.lost, 0, "the glow is still waited for")
    tick(500)
    eq(table.concat(host.lost, ","), "glow", "given up")
end)

test("the ten seconds count only ticks with a scene; a timeout is tried again after a scene change", function()
    world()
    E.ready[Skin.SCREEN] = false
    E.scene = nil
    host:start()
    tick(3000)                    -- 48 s of a start without a scene
    eq(host.state, "opening", "still opening")
    eq(host:usable(), true, "and nothing else draws")
    eq(#E.objects, 0, "nothing made without a scene")
    E.scene = R.object("via.Scene")
    tick(1)
    tick(100)                     -- 1.6 s
    eq(host:usable(), true, "within 2 s")
    tick(50)
    eq(host.state, "opening", "still opening"); eq(host:usable(), false, "but imgui draws meanwhile")
    tick(1, 60)
    eq(host.state, "opening", "one long tick (a load) is no minute")
    tick(520)
    eq(host.state, "failed", "ten seconds")
    eq(host.error, "not ready after 10 s: the screen is not ready", "why")
    eq(#E.live(), 0, "destroyed")
    tick(100)
    eq(#E.live(), 0, "not tried again by itself")
    E.ready[Skin.SCREEN] = nil
    host:scene_changed()
    eq(host.state, "opening", "after a scene change it is")
    ready()
end)

test("one that failed by an error is not tried again by a scene change, but by a start", function()
    world()
    ready()
    host:fail("a setter raised")
    eq(host.state, "failed", "failed"); eq(host.error, "a setter raised", "why")
    eq(#E.live() > 0, true, "outside of a tick nothing is destroyed")
    host:fail("another")
    eq(host.error, "a setter raised", "the first error is kept")
    tick()
    eq(#E.live(), 0, "the next tick destroys it all")
    host:scene_changed()
    eq(host.state, "failed", "stays failed")
    host:start()
    ready()
    eq(host.error, nil, "no error any more")
end)

test("a start right after a failure still destroys what the failed one made", function()
    world()
    ready()
    host:fail("x")
    host:start()
    ready()
    eq(#E.live(NAME), 4, "one screen and its donors")
end)

test("another world took the screen: nothing of it is touched, and it opens again after a second", function()
    world()
    ready()
    E.late(host.show, host, true)
    local generation = host.generation
    for _, go in ipairs(E.live(NAME)) do E.kill(go) end
    tick()                        -- the engine fake raises on any call to a dead element
    eq(host.state, "opening", "opening"); eq(host:usable(), true, "the old look does not come up")
    eq(host.generation, generation + 1, "the elements made are to be forgotten"); eq(host.elements, 0, "none")
    tick(50)
    eq(#E.live(NAME), 0, "not at once")
    tick(20)
    eq(#E.live(NAME), 4, "after a second")
    ready()
end)

test("every opening measures the glyphs anew: another face may be in the slot", function()
    world()
    E.widths["i"], E.widths["漢"] = 0.25, 1.5
    ready()
    host:em("漢")
    tick()
    near(host:em("i漢"), 1.75, 1e-9, "the first face")
    for _, go in ipairs(E.live(NAME)) do E.kill(go) end
    E.widths["i"], E.widths["漢"] = 0.5, 1
    tick()
    near(host:em("i漢"), 1.75, 1e-9, "till they are measured the old widths are the better guess")
    local epoch, last = host.epoch, nil
    for _ = 1, 150 do
        last = host:em("i漢")   -- the frame drawn before this tick
        tick()
        if host.state == "ready" then break end
    end
    eq(host.state, "ready", "ready"); eq(host.epoch > epoch, true, "the epoch grew")
    near(host:em("i漢"), 1.5, 1e-9, "both again, the one learned late too")
    near(last, 1.5, 1e-9, "the frame before it is the one shown first")
end)

test("a donor's object taken by the game opens everything anew", function()
    world()
    ready()
    for _, go in ipairs(E.live(NAME)) do
        if go.gui.path == GLOW then E.kill(go) end
    end
    tick()
    eq(host.state, "opening", "opening")
    eq(#E.live(NAME), 0, "the rest is destroyed")
    tick(70)
    ready()
    eq(#E.live(NAME), 4, "all anew")
end)

test("objects the game takes before the next tick are gone, not broken: all is opened anew", function()
    for what, path in pairs({ ["the screen"] = Skin.SCREEN, ["a donor"] = GLOW, all = false }) do
        world()
        host:start()
        tick()
        for _, go in ipairs(E.live(NAME)) do
            if not path or go.gui.path == path then E.kill(go) end
        end
        tick()                    -- the engine fake raises on any call to a dead GUI
        eq(host.state, "opening", what .. ": " .. tostring(host.error)); eq(#E.live(NAME), 0, what .. ": none yet")
        tick(70)
        eq(#E.live(NAME), 4, what .. ": after a second")
        ready()
        eq(host:has("Copy", "glow"), true, what .. ": its look is there"); eq(#host.lost, 0, what .. ": nothing lost")
    end
end)

test("an object that is not valid yet is only new", function()
    world()
    local valid = false
    R.method("via.GameObject", "get_Valid()", function(go) return valid and not go.dead end)
    host:start()
    tick(5)
    eq(host.state, "opening", "opening"); eq(#E.live(NAME), 4, "nothing made twice")
    valid = true
    ready()
    eq(#E.objects, 4, "the same objects")
end)

test("what an earlier script state left is destroyed before anything new is made, and only that", function()
    world()
    local left = { E.other(NAME), E.other(NAME, LEATHER) }
    local theirs = E.other("ui020501", BASE)
    local dying = E.other(NAME)
    E.kill(dying)
    dying.dying = true
    host:start()
    tick()
    eq(left[1].dead and left[2].dead, true, "destroyed")
    eq(theirs.dead, nil, "the game's own stays")
    eq(#E.live(NAME), 4, "the new ones are there")
    ready()
    -- once: what is made later is the mod's own
    E.late(host.close, host)
    local later = E.other(NAME)
    E.late(host.sweep, host)
    eq(later.dead, nil, "swept once only")
end)

test("the sweep alone, for a mod that draws by imgui, waits for a scene", function()
    world()
    local left = E.other(NAME)
    local scene = E.scene
    E.scene = nil
    E.late(host.sweep, host)
    eq(left.dead, nil, "no scene yet")
    E.scene = scene
    E.late(host.sweep, host)
    eq(left.dead, true, "destroyed")
    eq(#E.live(), 0, "nothing made")
end)

test("a sweep that raises does not stop the opening", function()
    world()
    R.method("via.Scene", "findComponents(System.Type)", function() error("the game changed") end)
    ready()
end)

test("a reset hides the screen from anywhere and never raises", function()
    world()
    host:hide()
    ready()
    E.late(host.show, host, true)
    local go = screen()
    host:hide()
    eq(go.drawn, false, "hidden")
    E.kill(go)
    host:hide()
end)

test("closing destroys everything; opened again it is as new", function()
    world()
    ready()
    E.late(host.close, host)
    eq(host.state, "off", "off"); eq(#E.live(), 0, "nothing left"); eq(host.elements, 0, "no elements")
    ready()
    eq(#E.live(NAME), 4, "there again")
end)

test("another display size: the screen's units follow, and widths are to be asked again", function()
    world()
    ready()
    local epoch = host.epoch
    host:display(3440, 1440)
    eq(host.epoch, epoch, "the same size")
    host:display(1920, 1080)
    eq(host.epoch, epoch + 1, "the epoch grew")
    tick()
    eq(screen().gui.view.props.ScreenSize.w, 1920, "width"); eq(screen().gui.view.props.ScreenSize.h, 1080, "height")
    host:display(nil, 5); host:display(0, 0)
    eq(host.h, 1080, "nonsense is not taken")
end)

test("a font not there yet is waited for; one that never comes ends the opening, till a scene change", function()
    world()
    E.no_font = true
    host:start()
    tick(100)
    eq(host.state, "opening", "waiting")
    eq(#children(), 1, "one ruler, not one a tick")
    E.no_font = nil
    ready()
    eq(#children(), 1, "the same one"); near(host:em("H"), 0.7, 1e-9, "measured")

    world()
    E.no_font = true
    host:start()
    tick(650)
    eq(host.state, "failed", "ten seconds")
    eq(host.error, "not ready after 10 s: the game does not measure texts", "why")
    eq(#E.live(), 0, "destroyed")
    E.no_font = nil
    host:scene_changed()
    ready()
end)

test("an empty screen that is not there yet is waited for, and nothing is made till then", function()
    world()
    E.missing[Skin.SCREEN] = true
    local left = E.other(NAME)
    host:start()
    tick(100)
    eq(host.state, "opening", "waiting"); eq(left.dead, true, "what was left is gone")
    eq(#E.objects, 1, "nothing made")
    eq(#R.calls_of("findComponents(System.Type)"), 1, "swept once")
    E.missing[Skin.SCREEN] = nil
    ready()
    eq(#E.live(NAME), 4, "all there")

    world()
    E.missing[Skin.SCREEN] = true
    host:start()
    tick(650)
    eq(host.state, "failed", "ten seconds")
    eq(host.error, "not ready after 10 s: the game has no " .. Skin.SCREEN, "why")
    E.missing[Skin.SCREEN] = nil
    host:scene_changed()
    ready()
end)

test("donors and picture sheets that are not there yet come later", function()
    world()
    E.missing[LEATHER], E.hollow[BASE] = true, true
    for _, path in pairs(Skin.SHEETS) do E.missing[path] = true end
    ready()
    eq(host:has("Copy", "leather") or host:has("Copy", "base") or host:has("Texture", "hud"), false, "not yet")
    tick(100)
    local tries = E.resources[Skin.SHEETS.job]
    eq(tries > 1 and tries < 30, true, "asked again now and then, not on every tick: " .. tries)
    E.missing, E.hollow[BASE] = {}, nil
    tick(60)
    for art in pairs(Skin.DONORS) do eq(host:has("Copy", art), true, art) end
    for art in pairs(Skin.SHEETS) do eq(host:has("Texture", art), true, art) end
    eq(#host.lost, 0, "nothing lost")
    for _, go in ipairs(E.live(NAME)) do
        if go ~= screen() then eq(go.drawn, false, "a donor's screen stays hidden") end
    end
    tries = E.resources[Skin.SHEETS.job]
    tick(100)
    eq(E.resources[Skin.SHEETS.job], tries, "loaded once")
end)

test("picture sheets that are not there hold the opening up for no more than a second, at any frame rate", function()
    for _, fps in ipairs({ 60, 22, 10 }) do
        world()
        for _, path in pairs(Skin.SHEETS) do E.missing[path] = true end
        host:start()
        for _ = 1, 2 * fps do
            tick(1, 1 / fps)
            if host.state ~= "opening" then break end
        end
        eq(host.state, "ready", fps .. " fps, after " .. host.age .. " s")
        eq(host.age < 1.5, true, fps .. " fps: " .. host.age .. " s")
        -- each has its turn, also when there are more of them than ticks between two tries
        for name, path in pairs(Skin.SHEETS) do
            eq((E.resources[path] or 0) > 0, true, fps .. " fps: " .. name .. " was never asked for")
        end
    end
    -- the ones that are there are all loaded first, though that takes a slow game longer
    world()
    host:start()
    for _ = 1, 20 do
        tick(1, 0.25)
        if host.state ~= "opening" then break end
    end
    eq(host.state, "ready", "4 fps")
    for name in pairs(Skin.SHEETS) do eq(host:has("Texture", name), true, "4 fps: " .. name) end
end)

test("what was lost is tried again by the next opening", function()
    world()
    E.missing[GLOW], E.missing[Skin.SHEETS.job] = true, true
    ready()
    tick(1, 60); tick(1, 60)
    eq(#host.lost, 0, "a long tick (a load) is no minute for them either")
    tick(650)
    eq(#host.lost, 2, "lost")
    E.missing = {}
    tick(100)
    eq(host:has("Texture", "job") or host:has("Copy", "glow"), false, "given up in this opening")
    for _, go in ipairs(E.live(NAME)) do E.kill(go) end
    tick(70)
    ready()
    eq(#host.lost, 0, "none lost"); eq(host:has("Texture", "job") and host:has("Copy", "glow"), true, "there now")
end)

test("a picture sheet or a donor whose loading raises loses only what is drawn with it", function()
    world()
    E.raising[Skin.SHEETS.job], E.raising[LEATHER] = true, true
    ready()
    table.sort(host.lost)
    eq(table.concat(host.lost, ","), "job,leather", "lost at once")
    eq(host:has("Texture", "job"), false, "no crests"); eq(host:has("Texture", "hud"), true, "the others are there")
end)

test("a screen that could not be asked whether it is there is found by its name and destroyed", function()
    world()
    ready()
    E.late(host.show, host, true)
    local old = screen()
    E.unsure = true
    tick()
    eq(old.dead, nil, "not touched while it cannot tell"); eq(host.state, "opening", "but opened anew")
    E.unsure = nil
    local stray = E.other(NAME)     -- and any other of that name: every opening looks
    ready()
    eq(old.dead, true, "destroyed"); eq(#E.live(NAME), 4, "one screen and its donors")
    eq(stray.dead, true, "destroyed too")
    for _, go in ipairs(E.live(NAME)) do E.kill(go) end
    tick()
    stray = E.other(NAME)
    tick(70)
    eq(stray.dead, true, "by the next opening as well, though nothing was unsure")
    ready()
    -- the same as the host fails: imgui draws, and nothing of the mod's stands beside it
    E.late(host.show, host, true)
    host:fail("x")
    E.unsure = true
    tick()
    E.unsure = nil
    tick()
    eq(#E.live(), 0, "all destroyed"); eq(host.state, "failed", "failed")
    local looks = #R.calls_of("findComponents(System.Type)")
    tick(50)
    eq(#R.calls_of("findComponents(System.Type)"), looks, "looked for once")
end)

test("nothing is made in the tick that destroys", function()
    world()
    ready()
    local made = #E.objects
    host:fail("x")
    host:start()
    tick()
    eq(#E.live(), 0, "destroyed"); eq(#E.objects, made, "nothing made")
    tick()
    eq(#E.objects, made + 4, "in the next one")
end)

test("a game that takes the screen again and again: the fourth time within a minute it waits longer", function()
    world()
    ready()
    local function taken()
        for _, go in ipairs(E.live(NAME)) do E.kill(go) end
        tick()
    end
    for i = 1, 3 do
        taken()
        tick(70)
        eq(#E.live(NAME), 4, "after a second, time " .. i)
        ready()
    end
    taken()
    tick(150)
    eq(#E.live(NAME), 0, "not after two"); eq(host:usable(), false, "imgui draws meanwhile")
    tick(1000)
    eq(#E.live(NAME), 0, "nor after eighteen"); eq(host.state, "opening", "and that is no failure")
    tick(200)
    eq(#E.live(NAME), 4, "after twenty")
    ready()
    tick(4000)                    -- 64 s
    taken()
    tick(70)
    eq(#E.live(NAME), 4, "a minute later it is a second again")
end)

test("a change of the world is no reason to wait longer, however many there are in a minute", function()
    world()
    ready()
    for i = 1, 6 do
        -- the game may tell of it before it takes the screen or after
        if i % 2 == 0 then host:scene_changed() end
        for _, go in ipairs(E.live(NAME)) do E.kill(go) end
        tick()
        if i % 2 == 1 then host:scene_changed() end
        tick(70)
        eq(#E.live(NAME), 4, "after a second, world " .. i)
        ready()
    end
end)

test("without add_ref_permanent it fails before anything is made, and stays so", function()
    world()
    E.no_permanent = true
    host:start()
    tick()
    eq(host.state, "failed", "failed"); eq(host.error, "add_ref_permanent is missing", "why")
    eq(#E.objects + #E.elements, 0, "nothing made")
    tick(5)
    host:scene_changed()
    eq(host.state, "failed", "stays so")
    host:start()
    eq(host.state, "failed", "at once"); eq(host.error, "add_ref_permanent is missing", "why")
    eq(host:check(), "add_ref_permanent is missing", "a thing it stands on")
end)

test("that the room ran out is told, until the next opening", function()
    world()
    ready()
    eq(host.limit, nil, "there is room")
    host:full(); host:full()
    eq(host.limit, 1500, "the most there can be"); eq(#host.lost, 0, "nothing the game does not have")
    for _, go in ipairs(E.live(NAME)) do E.kill(go) end
    tick(70)
    ready()
    eq(host.limit, nil, "there is room again")
end)

test("every property is written with the kind of number the game takes", function()
    world()
    ready()
    local text = E.late(host.add, host, "Text")
    for _, style in ipairs({ "hud", "menu", "number" }) do E.late(host.set, host, text, "Style", style, 1440) end
    local p = text.obj.props
    near(p.ShadowBlurSize.w, 10 * 1440 / 1080, 1e-9, "the blur grows with the display")
    eq(p.GlowColor, 0xFF000000, "the last style's glow"); eq(p.FontSlot, 0, "face")
    eq(p.DisableMessageTag, true, "tags")
    local rect = E.late(host.add, host, "Rect")
    E.late(host.set, host, rect, "Across", 0xFF0000FF, 0x000000FF)
    eq(rect.obj.props.ColorType, 2, "left to right"); eq(rect.obj.props.ColorRight, 0x000000FF, "its right end")
    E.late(host.set, host, rect, "Down", 1, 2)
    eq(rect.obj.props.ColorType, 1, "top to bottom"); eq(rect.obj.props.ColorBottom, 2, "its bottom")
    E.late(host.set, host, rect, "Rotation", 45)
    eq(rect.obj.props.Rotation.z, 45, "in degrees")
    local panel = E.late(host.add, host, "Panel")
    E.late(host.set, host, panel, "Fade", 1)
    E.late(host.set, host, panel, "Saturation", 0.0)
    eq(panel.obj.props.ColorScale.w, 1, "alpha")
    local pic = E.late(host.add, host, "Texture", "status", panel)
    E.late(host.set, host, pic, "Pattern", 1, 3)
    eq(pic.obj.props.UVSequence.path, Skin.SHEETS.status, "its sheet"); eq(pic.obj.props.UVSequenceNo, 1, "sequence")
    eq(pic.obj.props.UVPatternNo, 3, "pattern"); eq(pic.obj.parent, panel.obj, "on the panel")
end)

T.finish()
