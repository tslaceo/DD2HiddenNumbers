package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local R = require("stubs/reframework")
local Keepers = require("stubs/keepers")
local Engine = require("stubs/gui_engine")
local Host = require("DD2DamageMeter/native/host")
local Skin = require("DD2DamageMeter/native/skin")

local NAME = Skin.OBJECT_NAME
local LEATHER, BASE, GLOW = Skin.DONORS.leather.path, Skin.DONORS.base.path, Skin.DONORS.glow.path
local ITEMS, GUILD = Skin.DONORS.items_line.path, Skin.DONORS.guild_line.path
local SCREENS = 6                  -- the mod's screen and the five that lend a look
-- What is opened and loaded at once; the full screen's looks and sheets only when they are asked for.
local DONORS, SHEETS = {}, {}
for art, donor in pairs(Skin.DONORS) do DONORS[art] = not donor.page and donor or nil end
for art, path in pairs(Skin.SHEETS) do SHEETS[art] = not Skin.PAGE_SHEETS[art] and path or nil end
local TICK = 0.016

local E, host, now

-- A fresh game and a host that knows the display.
local function world()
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
    host:step()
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
    eq(host:has("Texture", "status"), true, "the signs are there"); eq(host:has("Mask", "status"), false, "no masks")
    world()
    ready()
    eq(host:has("Mask", "status"), true, "masks"); eq(host:has("Mask", "none"), false, "of a sheet that is there")
end)

-- An item's picture on a panel, cut by a part of a circle, as the canvas makes it: the panel, the picture, the circle.
-- Without a number a picture of the sheet `art`.
local function wedge(number, art)
    return E.late(function()
        local panel = host:add("Panel")
        local pic, circle = host:add("Texture", art or "item", panel), host:add("Circle", nil, panel)
        if number then host:set(pic, "ItemIcon", number) end
        if circle then host:set(circle, "Arc", 90, 360) end
        return panel, pic, circle
    end)
end

test("an item's picture: put by the game itself, grey by its panel, cut by a part of a circle", function()
    world()
    eq(host:has("Wedge", "item"), false, "not before it is open")
    ready()
    eq(host:has("Wedge", "item"), true, "it can be made")
    local panel, pic, circle = wedge(1009)
    eq(pic.obj.props.UVSequence.path, "Gui/ui01/Common/item/c00/UVS_ui01c00.uvs", "of the items' sheet")
    eq(pic.obj.item, 1009, "the game got the picture's number")
    E.late(host.set, host, panel, "Saturation", 0)
    eq(panel.obj.props.Saturation, 0.0, "grey")
    local p = circle.obj.props
    eq(p.ArcStart, 270.0, "from twelve o'clock"); eq(p.ArcAngle.x, 90.0, "from here")
    eq(p.ArcAngle.y, 360.0, "to here")
    eq(p.InnerRatio, 0.0, "no hole"); eq(p.Subdiv, 100, "round"); eq(circle.obj.parent, panel.obj, "on the panel")
    E.late(host.set, host, pic, "Blend", 1)
    eq(pic.obj.props.BlendType, 1, "a picture whose light is added to what is under it")
end)

test("a picture of a sheet cut by a part of a circle: the ring of a timer", function()
    world()
    eq(host:has("Wedge", "ring"), false, "not before it is open")
    ready()
    eq(host:has("Wedge", "ring"), true, "it can be made")
    eq(host:has("Wedge", "none"), false, "of a sheet that is there")
    local panel, pic, circle = wedge(nil, "ring")
    eq(pic.obj.props.UVSequence.path, "Gui/ui01/ui0104/UVS_ui010401_02.uvs", "of its sheet")
    eq(pic.obj.item, nil, "the game puts none"); eq(circle.obj.parent, panel.obj, "on the panel")
    E.late(host.set, host, pic, "MaskType", 0)
    eq(pic.obj.props.MaskType, 0, "cut by the mask")
end)

test("a game that cannot add a picture's light goes without", function()
    world()
    local list = sdk.find_type_definition("via.gui.Rect").methods
    for i = #list, 1, -1 do
        if list[i].name == "set_BlendType" then table.remove(list, i) end
    end
    ready()
    local _, pic = wedge(38)
    E.late(host.set, host, pic, "Blend", 1)
    eq(host.state, "ready", "no error"); eq(host:has("Wedge", "item"), true, "the pictures stay")
end)

test("without a part of what an item's picture needs there is none, and nothing else is lost", function()
    local function without(type_name, method)
        local list = sdk.find_type_definition(type_name).methods
        for i = #list, 1, -1 do
            if list[i].name == method then table.remove(list, i) end
        end
    end
    local GONE = {
        circle = function() R.undeclare("via.gui.Circle") end,
        arc = function() without("via.gui.Circle", "set_ArcAngle") end,
        pair = function() R.undeclare("via.Float2") end,
        saturation = function() without("via.gui.Control", "set_Saturation") end,
        icons = function() R.undeclare("app.GUIBase") end,
        masks = function() sdk.find_type_definition("via.gui.MaskableElement").methods = {} end,
        sheet = function() E.missing[Skin.SHEETS.item] = true end,
    }
    for what, take in pairs(GONE) do
        world()
        take()
        ready()
        tick(700)
        eq(host:has("Wedge", "item"), false, what .. ": none"); eq(host.state, "ready", what .. ": ready")
        eq(host:has("Wedge", "ring"), what == "icons" or what == "sheet", what .. ": the ring needs no item")
        eq(host:has("Texture", "status"), true, what .. ": the signs")
        eq(host.lost[1], what == "sheet" and "item" or nil, what .. ": lost")
    end
    world()
    E.missing[Skin.SHEETS.ring] = true
    ready()
    tick(700)
    eq(host:has("Wedge", "ring"), false, "without its sheet no ring")
    eq(host:has("Wedge", "item"), true, "the pictures")
    eq(host.lost[1], "ring", "told")
end)

test("an item's picture or a circle that the game refuses: no more of them on this screen, and that is told", function()
    world()
    ready()
    E.no_icons = true
    local _, pic = wedge(36)
    eq(pic.obj.props.Visible, false, "hidden"); eq(host.state, "ready", "it goes on")
    eq(host:has("Wedge", "item"), false, "no more"); eq(host.lost[1], "item", "told")
    eq(host.reasons.item:find("setItemIconUV raised", 1, true) ~= nil, true, "why: " .. host.reasons.item)
    eq(host:has("Wedge", "ring"), true, "a ring is no item's")
    E.no_icons = nil
    tick(1000)
    eq(host:has("Wedge", "item"), false, "not tried again")
    for _, go in ipairs(E.live(NAME)) do E.kill(go) end
    tick(100)
    ready()
    eq(host:has("Wedge", "item"), true, "until it is opened anew")
    E.no_instance = "via.gui.Circle"
    local _, _, circle = wedge(36)
    eq(circle, nil, "no circle"); eq(host.state, "ready", "it goes on"); eq(host:has("Wedge", "item"), false, "no more")
    eq(host:has("Wedge", "ring"), false, "nor a ring"); eq(table.concat(host.lost, " "), "item ring", "both told")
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
    eq(go.gui.Segment, 53, "over the game's menus and talk, under its questions and its pointer")
    eq(go.gui.view.props.ScreenSize.w, 3440, "width"); eq(go.gui.view.props.ScreenSize.h, 1440, "height")
    eq(go.drawn, false, "still hidden: nothing was shown yet")
    E.late(host.show, host, true)
    eq(go.drawn, true, "shown")
    tick(60 * 11)       -- in its first seconds it looks whether the font stays the same
    local writes = E.writes
    E.late(host.show, host, true)
    tick(5)
    eq(E.writes, writes, "a ready host that nobody asks for anything writes nothing")
    eq(E.refused, 0, "no child refused")
end)

test("the game's menus do not cover it: its view is in the GUI's buffer before a frame is shown, each time", function()
    world()
    E.ready[Skin.SCREEN] = 3      -- its view comes some ticks after its object
    -- opens, and shows itself as soon as it can; the view on the screen then
    local function shown()
        for _ = 1, 150 do
            if host.state == "ready" then E.late(host.show, host, true) end
            local go = screen()
            if go and go.drawn then return go.gui.view end
            tick()
        end
        error("never shown: " .. tostring(host.phase))
    end
    host:start()
    local first = shown()
    eq(first.props.GUIBuffer, true, "on")
    for _, go in ipairs(E.live(NAME)) do E.kill(go) end
    tick()
    local second = shown()
    eq(second ~= first, true, "another world, another screen"); eq(second.props.GUIBuffer, true, "on again")
    eq(#host.lost, 0, "nothing was not found")
end)

test("a game whose views have no such buffer, or refuse it, has the mod under its menus, and that is told", function()
    for what, why in pairs({ missing = "no method", raising = "not now" }) do
        world()
        local methods = sdk.find_type_definition("via.gui.View").methods
        for i = #methods, 1, -1 do
            if methods[i].sig:find("^set_GUIBuffer") then table.remove(methods, i) end
        end
        if what == "raising" then
            R.method("via.gui.View", "set_GUIBuffer(System.Boolean)", function() error("not now") end)
        end
        ready()
        E.late(host.show, host, true)
        eq(screen().drawn, true, what .. ": it draws as before")
        eq(table.concat(host.lost, ","), "GUIBuffer", what .. ": told")
        eq(host.reasons.GUIBuffer:find(why, 1, true) ~= nil, true, what .. ": why: " .. host.reasons.GUIBuffer)
        tick(650)
        host:scene_changed()
        tick(650)
        eq(table.concat(host.lost, ","), "GUIBuffer", what .. ": once"); eq(host.state, "ready", what .. ": and goes on")
    end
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

-- The face the title has in the font's slot and the world's: these signs differ, as in the game.
local TITLE = { ["0"] = 0.61, ["1"] = 0.61, ["4"] = 0.61, ["7"] = 0.61, [" "] = 0.31, ["Ж"] = 0.9 }
local WORLD = { ["0"] = 0.598, ["1"] = 0.504, ["4"] = 0.497, ["7"] = 0.6, [" "] = 0.328, ["Ж"] = 0.8 }

local function face(widths)
    for ch, w in pairs(widths) do E.widths[ch] = w end
end

test("the world has another face than the title: after a scene change all glyphs are measured again", function()
    world()
    face(TITLE)
    ready()
    host:em("漢")
    tick()
    near(host:em("10 4漢"), 3 * 0.61 + 0.31 + 0.6, 1e-9, "the title's")
    local generation, made, epoch, go = host.generation, host.elements, host.epoch, screen()
    face(WORLD)
    E.widths["漢"] = 1.5
    host:scene_changed()
    local ticks = 0
    for i = 1, 60 do
        tick()
        eq(host.state, "ready", "it goes on showing")
        local done = host.epoch > epoch
        if done then ticks = ticks + 1 end
        -- a text not asked before: the old widths until all are known, never some of both
        near(host:em(("1"):rep(i) .. "4 "), done and i * 0.504 + 0.497 + 0.328 or (i + 1) * 0.61 + 0.31, 1e-9,
            "after " .. i .. " ticks")
    end
    near(host:em("10 4漢"), 0.504 + 0.598 + 0.328 + 0.497 + 1.5, 1e-9, "the world's, the one learned late too")
    eq(ticks > 40, true, "within a second"); eq(host.epoch, epoch + 1, "texts are laid out anew once")
    eq(host.generation, generation, "nothing is made anew"); eq(host.elements, made, "no element more")
    eq(screen(), go, "the same screen")
end)

test("a face that comes some seconds after the scene change is noticed within a second", function()
    world()
    face(TITLE)
    ready()
    tick(60 * 20)
    host:scene_changed()
    tick(60 * 5)
    local epoch = host.epoch
    near(host:em("1"), 0.61, 1e-9, "still the title's")
    face(WORLD)
    tick(60)
    near(host:em("1"), 0.504, 1e-9, "the world's"); eq(host.epoch, epoch + 1, "laid out anew once")
    tick(60 * 20)
    eq(host.epoch, epoch + 1, "nor is anything changed later")
end)

test("a face that comes long after (another language chosen) is noticed: a few signs are asked every 5 s", function()
    world()
    face(TITLE)
    ready()
    tick(60 * 60)
    local asked, epoch = #R.calls_of("get_DisplaySize()"), host.epoch
    tick(3125)                    -- 50 s
    local n = #R.calls_of("get_DisplaySize()") - asked
    eq(n >= 9 * 6 and n <= 11 * 6, true, "two for the pair and four signs each time: " .. n)
    eq(host.epoch, epoch, "nothing is laid out anew")
    face(WORLD)
    tick(60 * 7)
    near(host:em("1"), 0.504, 1e-9, "the other face's"); eq(host.epoch, epoch + 1, "laid out anew once")
end)

test("measuring that raises while it is ready costs no look: the widths known stay, and it is tried again", function()
    world()
    face(TITLE)
    ready()
    E.bad_font = true
    host:scene_changed()
    local asked = #R.calls_of("get_DisplaySize()")
    tick(120)
    eq(host.state, "ready", "still the game's look"); near(host:em("1"), 0.61, 1e-9, "the widths known")
    local n = #R.calls_of("get_DisplaySize()") - asked
    eq(n > 1 and n < 12, true, "tried again now and then, not on every tick: " .. n)
    E.bad_font = false
    face(WORLD)
    tick(60)
    near(host:em("1"), 0.504, 1e-9, "the other face's when it can be measured")

    -- in the middle of the measuring, and for a sign asked for just then
    face(TITLE)
    E.widths["漢"] = 1.5
    host:scene_changed()
    for i = 1, 60 do
        tick()
        if #host.queue > 0 then break end
        eq(i < 60, true, "it measures")
    end
    local epoch = host.epoch
    E.bad_font = true
    near(host:em("漢"), 0.5, 1e-9, "a guess")
    tick(120)
    eq(host.state, "ready", "still"); eq(host.epoch, epoch, "nothing half done")
    near(host:em("4 "), 0.825, 1e-9, "the widths known")
    E.bad_font = false
    tick(60)
    near(host:em("10 4漢"), 3 * 0.61 + 0.31 + 1.5, 1e-9, "all of them, the one that raised too")
end)

test("while there is no scene (a load) a ready host makes, asks and counts nothing", function()
    for _, seconds in ipairs({ 0.5, 5, 30 }) do
        world()
        face(TITLE)
        E.missing[BASE], E.missing[Skin.SHEETS.job] = true, true
        ready()
        tick(700)
        eq(#host.lost, 2, "lost at the title")
        E.missing = {}
        host:scene_changed()
        local scene, resources, objects = E.scene, T.str(E.resources), #E.objects
        local asked, writes = #R.calls_of("get_DisplaySize()"), E.writes
        E.scene = nil
        host:em("漢")
        host:display(1920, 1080)
        local epoch = host.epoch
        tick(math.floor(seconds / TICK))
        eq(host.state, "ready", "ready"); eq(T.str(E.resources), resources, "no file asked for")
        eq(#E.objects, objects, "nothing made"); eq(E.writes, writes, "nothing written")
        eq(#R.calls_of("get_DisplaySize()"), asked, "nothing measured"); eq(host.epoch, epoch, "nothing learned")
        E.scene = scene
        tick(60 * 5)              -- the world's face comes some seconds later: they count from here
        face(WORLD)
        tick(60)
        eq(table.concat(host.lost, ","), "", "found after a load of " .. seconds .. " s")
        near(host:em("1"), 0.504, 1e-9, "the world's face")
        eq(screen().gui.view.props.ScreenSize.w, 1920, "the display")
    end
end)

test("a face that comes only after the opening is noticed too", function()
    world()
    face(TITLE)
    ready()
    tick(30)
    face(WORLD)
    tick(60)
    near(host:em("1"), 0.504, 1e-9, "the world's")
end)

test("the same face after a scene change: a few signs are asked now and then, nothing is laid out anew", function()
    world()
    ready()
    tick(60 * 20)
    local epoch, asked = host.epoch, #R.calls_of("get_DisplaySize()")
    host:scene_changed()
    tick(60 * 10)
    local n = #R.calls_of("get_DisplaySize()") - asked
    eq(n > 0, true, "asked"); eq(n <= 60 * 10 / 2, true, "seldom: " .. n)
    eq(host.epoch, epoch, "the epoch"); eq(#host.queue, 0, "nothing to learn")
end)

test("while the game measures nothing (a font on its way) the widths known stay", function()
    world()
    face(TITLE)
    ready()
    E.no_font = true
    host:scene_changed()
    tick(120)
    near(host:em("1"), 0.61, 1e-9, "as before")
    E.no_font = false
    face(WORLD)
    tick(60)
    near(host:em("1"), 0.504, 1e-9, "the world's when it is there")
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

test("a priority the game would fold back (it orders by it modulo 8192) is an error in the tests' engine", function()
    world()
    ready()
    local el = E.late(host.add, host, "Rect")
    for _, n in ipairs({ 0, 8191 }) do
        E.late(host.set, host, el, "Priority", n)
        eq(el.obj.props.Priority, n, "taken")
    end
    for _, n in ipairs({ 8192, 32000, 65535, -1, 7.5 }) do
        local ok, err = pcall(E.late, host.set, host, el, "Priority", n)
        eq(ok, false, "refused: " .. n)
        eq(tostring(err):find("priority", 1, true) ~= nil, true, tostring(err))
    end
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
    eq(#E.live(NAME), SCREENS, "the screen and the donors")
    for art, want in pairs({ leather = { LEATHER, 2 }, base = { BASE, 2 }, glow = { GLOW, 1 },
                             items_line = { ITEMS, 2 }, guild_line = { GUILD, 2 } }) do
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
        eq(el.obj.props.Color, 0xFFFFFFFF, art .. ": its picture's own colours, however faint the donor is just now")
    end
end)

-- The game refuses to copy the look of the donor whose screen is `path`, while broken[path].
local function copies_that_break()
    local broken, copy = {}, sdk.find_type_definition("via.gui.PlayObject"):get_method("copyProperties")
    local fn = copy.fn
    R.method("via.gui.PlayObject", copy.sig, function(from, to)
        fn(from, to)
        for _, go in ipairs(E.live(NAME)) do
            for _, o in ipairs(broken[go.gui.path] and go.gui.held or {}) do
                if o == from then error("no copy") end
            end
        end
    end)
    return broken
end

test("a donor's look that the game refuses is lost for good: hidden, told, not tried again on this screen", function()
    for art, donor in pairs(DONORS) do
        world()
        local broken = copies_that_break()
        ready()
        broken[donor.path] = true
        eq(E.late(host.add, host, "Copy", art), nil, art .. ": none")
        eq(children()[#children()].props.Visible, false, art .. ": what was made of it is hidden")
        eq(host.state, "ready", art .. ": ready"); eq(host:has("Copy", art), false, art .. ": not there")
        eq(table.concat(host.lost, ","), art, art .. ": told")
        eq(tostring(host.reasons[art]):find("no copy", 1, true) ~= nil, true, "why: " .. tostring(host.reasons[art]))
        for other in pairs(DONORS) do
            if other ~= art then
                eq(E.late(host.add, host, "Copy", other) ~= nil, true, art .. ": the others are there: " .. other)
            end
        end
        broken[donor.path] = nil
        local objects, generation = #E.objects, host.generation
        tick(1600, 0.25)
        host:scene_changed()
        tick(1600, 0.25)
        eq(host:has("Copy", art), false, art .. ": nor later"); eq(table.concat(host.lost, ","), art, "told once")
        eq(#E.objects, objects, art .. ": its screen is left alone"); eq(host.generation, generation, "the same screen")
        for _, go in ipairs(E.live(NAME)) do E.kill(go) end
        tick(70)
        ready()
        eq(#host.lost, 0, art .. ": a new screen, a new try")
        eq(E.late(host.add, host, "Copy", art) ~= nil, true, art .. ": there again")
    end
end)

test("a write the game refuses to an element with a donor's look loses that look; to another it is an error", function()
    world()
    ready()
    local a = E.late(host.add, host, "Copy", "leather")
    local b = E.late(host.add, host, "Copy", "leather")
    local rect = E.late(host.add, host, "Rect")
    E.late(host.set, host, a, "Priority", 9000)          -- one the tests' engine refuses
    eq(host.state, "ready", "ready"); eq(table.concat(host.lost, ","), "leather", "lost")
    eq(a.obj.props.Visible, false, "hidden"); eq(b.obj.props.Visible, true, "one that is well stays")
    E.late(host.set, host, a, "Visible", true)
    eq(a.obj.props.Visible, false, "and takes nothing more")
    E.late(host.set, host, b, "Priority", 7)
    eq(b.obj.props.Priority, 7, "the other does")
    local why = host.reasons.leather
    E.late(host.set, host, b, "Priority", 9001)
    eq(host.reasons.leather, why, "the first reason is kept")
    eq(pcall(E.late, host.set, host, rect, "Priority", 9000), false, "a rect's raises as ever")
end)

test("a write refused to a piece of the full screen's that can be missed leaves out that piece alone", function()
    for _, case in ipairs({ { "Rect", "hole", "MaskType", 2, "set_MaskType" },
            { "Rect", "band", "Down", 1, "set_ColorTop" }, { "Rect", "across", "Across", 1, "set_ColorLeft" },
            { "Rect", "down", "Down", 1, "set_ColorTop" }, { "Panel", "pulse", "Fade", 0.5, "set_ColorScale" },
            { "Texture", "slider", "ControlPoint", 5, "set_ControlPoint" },
            { "Texture", "header", "Pattern", 0, "set_UVPatternNo" } }) do
        local kind, art, name, value, setter = table.unpack(case)
        world()
        ready()
        E.late(host.lend_page, host)
        tick(10)
        local el, other = E.late(host.add, host, kind, art), E.late(host.add, host, kind, art)
        E.refuses = { [setter] = true }
        E.late(host.set, host, el, name, value, value)
        E.refuses = {}
        eq(host.state, "ready", art .. ": no failure"); eq(host:has(kind, art), false, art .. ": no more of them")
        eq(el.refused, true, art .. ": it says so"); eq(el.obj.props.Visible, false, art .. ": hidden")
        E.late(host.set, host, el, "Visible", true)
        eq(el.obj.props.Visible, false, art .. ": and takes nothing more")
        E.late(host.set, host, other, "Priority", 7)
        eq(other.obj.props.Priority, 7, art .. ": another one is well")
        eq(E.late(host.add, host, kind, art), nil, art .. ": none is made")
        eq(table.concat(host.lost, ","), art, art .. ": told")
        eq(host.reasons[art]:find(setter, 1, true) ~= nil, true, art .. ": with the game's name: " .. host.reasons[art])
        if kind ~= "Texture" then
            eq(E.late(host.add, host, kind) ~= nil, true, "a " .. kind .. " that is no such piece is made as ever")
        end
        tick(1600, 0.25)
        host:scene_changed()
        tick(60, 0.25)
        eq(host:has(kind, art), false, art .. ": nor later")
        for _, go in ipairs(E.live(NAME)) do E.kill(go) end
        tick(70)
        ready()
        E.late(host.lend_page, host)
        tick(10)
        eq(host:has(kind, art), true, art .. ": a new screen, a new try"); eq(#host.lost, 0, art .. ": nothing is lost")
    end
end)

test("the same for one that cannot be made; a plain one, or a picture of the world's, is an error as ever", function()
    world()
    ready()
    local create, broken = sdk.create_instance, false
    sdk.create_instance = function(...)
        if broken then return nil end
        return create(...)
    end
    broken = true
    eq(E.late(host.add, host, "Rect", "hole"), nil, "none"); eq(host:has("Rect", "hole"), false, "no more")
    eq(pcall(E.late, host.add, host, "Rect"), false, "a plain one raises")
    broken = false
    E.refuses = { set_UVPatternNo = true }
    local crest = E.late(host.add, host, "Texture", "job")
    eq(pcall(E.late, host.set, host, crest, "Pattern", 0, 1), false, "and so does the meter's picture")
    E.refuses = {}
    sdk.create_instance = create
end)

test("a key's sign that the game refuses: an empty text, told, and no error; another text's raises", function()
    world()
    ready()
    local text = E.late(host.add, host, "Text")
    E.late(host.set, host, text, "Message", "before")
    local set = sdk.find_type_definition("via.gui.Text"):get_method("set_Message")
    local call = set.call
    rawset(set, "call", function(self, this, s)
        if s:find("BTN", 1, true) then error("no such tag") end
        return call(self, this, s)
    end)
    E.late(host.set, host, text, "Message", "<BTN BackCancel>", true)
    eq(text.obj.props.Message, "", "nothing is left of what it said before"); eq(host.state, "ready", "ready")
    eq(table.concat(host.lost, ","), "<BTN BackCancel>", "told")
    eq(host.reasons["<BTN BackCancel>"]:find("no such tag", 1, true) ~= nil, true, "why")
    E.late(host.set, host, text, "Message", "<ICON KEY_F>", true)
    eq(text.obj.props.Message, "<ICON KEY_F>", "the next one is there")
    eq(pcall(E.late, host.set, host, text, "Message", "BTN"), false, "a text that is no sign raises")
    rawset(set, "call", nil)
end)

test("a failure names what the game was asked for", function()
    world()
    ready()
    local rect = E.late(host.add, host, "Rect")
    E.refuses = { set_Priority = true }
    local ok, err = pcall(E.late, host.set, host, rect, "Priority", 1)
    eq(ok, false, "raised")
    E.refuses = {}
    host:fail(err)
    eq(host.error:find("^set_Priority: "), 1, host.error)
    world()
    ready()
    host:fail("something else")
    eq(host.error, "something else", "only its own")
end)

test("a missing donor or picture sheet loses only what is drawn with it", function()
    world()
    E.missing[LEATHER], E.missing[Skin.SHEETS.job] = true, true
    E.screens[BASE] = { { "Scale9Grid", "s9g_Other" } }
    ready()
    eq(host.age < 2, true, "ready within two seconds")
    eq(#host.lost, 0, "they may still come")
    tick(650)
    table.sort(host.lost)
    eq(table.concat(host.lost, ","), "base,job,leather", "lost")
    eq(host:has("Copy", "leather"), false, "no leather"); eq(host:has("Copy", "base"), false, "no base")
    eq(host:has("Texture", "job"), false, "no crests")
    eq(E.late(host.add, host, "Texture", "job"), nil, "none made")
    eq(host:has("Copy", "glow"), true, "the glow is there"); eq(host:has("Texture", "soft"), true, "and the backing")
end)

test("without the type of the game's lines, or a method of it, only they are lost", function()
    world()
    R.undeclare("via.gui.Material")
    ready()
    table.sort(host.lost)
    eq(table.concat(host.lost, ","), "guild_line,items_line", "lost at once")
    eq(host.reasons.items_line, "via.gui.Material.set_Position is missing", "why")
    eq(host:has("Copy", "items_line"), false, "none"); eq(host:has("Copy", "leather"), true, "the leather is there")
    eq(#E.live(NAME), SCREENS - 2, "their screens are not opened for nothing")
end)

test("a donor that is slow does not hold it up, and its look joins later; one never ready is lost", function()
    world()
    E.ready[LEATHER], E.ready[GLOW] = 200, false
    ready()
    eq(host.age < 2, true, "ready within two seconds")
    eq(host:has("Copy", "leather"), false, "not there yet")
    tick(200)
    eq(host:has("Copy", "leather"), true, "there now")
    eq(#host.lost, 0, "the glow is still waited for")
    tick(500)
    eq(table.concat(host.lost, ","), "glow", "given up")
end)

test("a donor whose file the game does not have: its screen is never ready, and the tries end", function()
    world()
    E.screens[ITEMS] = nil
    ready()
    eq(host.age < 2, true, "ready within two seconds")
    eq(E.resources[ITEMS], 1, "there is a resource of it all the same")
    for _, after in ipairs({ "the opening", "a scene change" }) do
        tick(44, 0.25)            -- the ten seconds of trying often
        eq(table.concat(host.lost, ","), "items_line", after .. ": lost")
        eq(host.reasons.items_line, "its screen is not ready", after .. ": why")
        eq(E.late(host.add, host, "Copy", "items_line"), nil, after .. ": none made")
        for art in pairs(DONORS) do
            eq(host:has("Copy", art), art ~= "items_line", after .. ": the others are there: " .. art)
        end
        local tries, objects = E.resources[ITEMS], #E.objects
        tick(1600, 0.25)
        eq(E.resources[ITEMS] - tries, 60, after .. ": so many tries more")
        tick(1600, 0.25)
        eq(E.resources[ITEMS] - tries, 60, after .. ": and then none")
        eq(#E.objects - objects, 60, after .. ": one object a try")
        eq(#E.live(NAME), SCREENS, after .. ": the one before is gone")
        host:scene_changed()
    end
    eq(host.state, "ready", "ready all the time")
end)

test("the ten seconds count only ticks with a scene; a timeout is tried again after a scene change", function()
    world()
    E.ready[Skin.SCREEN] = false
    E.scene = nil
    host:start()
    tick(3000)                    -- 48 s of a start without a scene
    eq(host.state, "opening", "still opening")
    eq(#E.objects, 0, "nothing made without a scene")
    E.scene = R.object("via.Scene")
    tick(1)
    tick(100)                     -- 1.6 s
    tick(50)
    eq(host.state, "opening", "still opening")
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
    eq(#E.live(NAME), SCREENS, "one screen and its donors")
end)

test("another world took the screen: nothing of it is touched, and it opens again after a second", function()
    world()
    ready()
    E.late(host.show, host, true)
    local generation = host.generation
    for _, go in ipairs(E.live(NAME)) do E.kill(go) end
    tick()                        -- the engine fake raises on any call to a dead element
    eq(host.state, "opening", "opening")
    eq(host.generation, generation + 1, "the elements made are to be forgotten"); eq(host.elements, 0, "none")
    tick(50)
    eq(#E.live(NAME), 0, "not at once")
    tick(20)
    eq(#E.live(NAME), SCREENS, "after a second")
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
    eq(#E.live(NAME), SCREENS, "all anew")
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
        eq(#E.live(NAME), SCREENS, what .. ": after a second")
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
    eq(host.state, "opening", "opening"); eq(#E.live(NAME), SCREENS, "nothing made twice")
    valid = true
    ready()
    eq(#E.objects, SCREENS, "the same objects")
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
    eq(#E.live(NAME), SCREENS, "the new ones are there")
    ready()
    -- once: what is made later is the mod's own
    local later = E.other(NAME)
    E.late(host.sweep, host)
    eq(later.dead, nil, "swept once only")
end)

test("the sweep waits for a scene", function()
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

test("a failure destroys everything; opened again it is as new", function()
    world()
    ready()
    host:fail("x")
    tick()
    eq(host.state, "failed", "failed"); eq(#E.live(), 0, "nothing left"); eq(host.elements, 0, "no elements")
    ready()
    eq(#E.live(NAME), SCREENS, "there again")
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
    eq(#E.live(NAME), SCREENS, "all there")

    world()
    E.missing[Skin.SCREEN] = true
    host:start()
    tick(650)
    eq(host.state, "failed", "ten seconds")
    eq(host.error, "not ready after 10 s: the game has no " .. Skin.SCREEN .. " (no file)", "why")
    E.missing[Skin.SCREEN] = nil
    host:scene_changed()
    ready()
end)

test("donors and picture sheets that are not there yet come later", function()
    world()
    E.missing[LEATHER], E.hollow[BASE] = true, true
    for _, path in pairs(SHEETS) do E.missing[path] = true end
    ready()
    eq(host:has("Copy", "leather") or host:has("Copy", "base") or host:has("Texture", "hud"), false, "not yet")
    tick(100)
    local tries = E.resources[Skin.SHEETS.job]
    eq(tries > 1 and tries < 30, true, "asked again now and then, not on every tick: " .. tries)
    E.missing, E.hollow[BASE] = {}, nil
    tick(60)
    for art in pairs(DONORS) do eq(host:has("Copy", art), true, art) end
    for art in pairs(SHEETS) do eq(host:has("Texture", art), true, art) end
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
        for _, path in pairs(SHEETS) do E.missing[path] = true end
        host:start()
        for _ = 1, 2 * fps do
            tick(1, 1 / fps)
            if host.state ~= "opening" then break end
        end
        eq(host.state, "ready", fps .. " fps, after " .. host.age .. " s")
        eq(host.age < 1.5, true, fps .. " fps: " .. host.age .. " s")
        -- each has its turn, also when there are more of them than ticks between two tries
        for name, path in pairs(SHEETS) do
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
    for name in pairs(SHEETS) do eq(host:has("Texture", name), true, "4 fps: " .. name) end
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
    eq(host:has("Texture", "job") or host:has("Copy", "glow"), false, "not asked for again at once")
    for _, go in ipairs(E.live(NAME)) do E.kill(go) end
    tick(70)
    ready()
    eq(#host.lost, 0, "none lost"); eq(host:has("Texture", "job") and host:has("Copy", "glow"), true, "there now")
end)

test("what was lost is tried again after a scene change, on the same screen", function()
    world()
    E.missing[BASE], E.ready[GLOW], E.missing[Skin.SHEETS.job] = true, false, true
    ready()
    tick(650)
    eq(#host.lost, 3, "lost at the title")
    local go, generation, made = screen(), host.generation, #E.objects
    E.missing, E.ready = {}, {}
    host:scene_changed()          -- not inside a tick: nothing may be written there
    eq(#host.lost, 3, "told as lost till it is found: no line in the log for a try")
    tick()
    eq(#E.live(NAME), SCREENS - 2, "the one that was no use is destroyed")
    eq(#E.objects, made, "and none made in that tick")
    tick(60)
    eq(#host.lost, 0, "found: " .. table.concat(host.lost, ","))
    eq(host:has("Copy", "base") and host:has("Copy", "glow") and host:has("Texture", "job"), true, "all there")
    eq(screen(), go, "the same screen"); eq(host.generation, generation, "its elements stay")
    eq(host.state, "ready", "ready all the time")
    eq(#E.objects, made + 2, "two donors made"); eq(#E.live(NAME), SCREENS, "the one that was no use is destroyed")
    local loads = E.resources[Skin.SHEETS.job]
    host:scene_changed()
    tick(100)
    eq(E.resources[Skin.SHEETS.job], loads, "nothing lost: nothing tried"); eq(#E.objects, made + 2, "nor made")
end)

test("what was lost is tried again without a scene change too, every five seconds, on the same screen", function()
    world()
    E.missing[BASE], E.ready[GLOW], E.missing[Skin.SHEETS.job], E.raising[LEATHER] = true, false, true, true
    ready()
    tick(60 * 60)
    eq(#host.lost, 4, "lost")
    local generation, objects, asked = host.generation, #E.objects, E.resources[BASE]
    tick(3125)                    -- 50 s
    local n = E.resources[BASE] - asked
    eq(n >= 9 and n <= 11, true, "asked again every 5 s: " .. n)
    eq(#E.objects - objects, n, "another object a try for the screen that is there and not ready, none for the others")
    eq(#E.live(NAME), SCREENS - 2, "the one before is gone")
    E.missing, E.ready, E.raising = {}, {}, {}
    objects = #E.objects
    tick(60 * 6)
    eq(table.concat(host.lost, ","), "", "found by the next try")
    for art in pairs(DONORS) do eq(host:has("Copy", art), true, art) end
    eq(host:has("Texture", "job"), true, "the crests")
    eq(host.generation, generation, "the same screen"); eq(#E.live(NAME), SCREENS, "one object each")
    eq(#E.objects <= objects + 3, true, "no more than one try's")
end)

-- The object the mod has of the screen `path`.
local function object_of(path)
    for _, go in ipairs(E.live(NAME)) do
        if go.gui.path == path then return go end
    end
    return nil
end

test("a look whose screen the game had not loaded when it was asked for comes with a new object", function()
    world()
    E.unloaded[GLOW], E.unloaded[GUILD] = true, true
    ready()
    eq(host.age < 2, true, "ready within two seconds")
    local early, base = object_of(GLOW), object_of(BASE)
    tick(60)
    E.unloaded = {}
    tick(60 * 4)
    eq(host:has("Copy", "glow") and host:has("Copy", "guild_line"), true, "there some seconds later")
    eq(#host.lost, 0, "never lost")
    eq(early.dead, true, "the one made too early is destroyed"); eq(#E.live(NAME), SCREENS, "one object each")
    eq(object_of(BASE), base, "the one that was ready stays")
    eq(#E.objects, SCREENS + 2, "one more for each of the two")
    -- a load of the world in the first seconds at the title: what is still waited for was made there
    world()
    E.unloaded[GLOW] = true
    ready()
    tick(120)
    host:scene_changed()
    E.unloaded = {}
    tick(60 * 4)
    eq(host:has("Copy", "glow"), true, "in the world"); eq(#E.live(NAME), SCREENS, "one object each")
end)

test("a look whose screen the game loads minutes later comes within some seconds, and few objects are made for it",
    function()
    for _, seconds in ipairs({ 12, 17, 60, 280 }) do
        world()
        E.unloaded[GLOW], E.unloaded[BASE] = true, true
        ready()
        local generation, most = host.generation, 0
        for _ = 1, seconds * 4 do
            tick(1, 0.25)
            most = math.max(most, #E.live(NAME))
        end
        table.sort(host.lost)
        eq(table.concat(host.lost, ","), "base,glow", seconds .. ": lost so far")
        eq(host.reasons.glow, "its screen is not ready", seconds .. ": why")
        eq(most, SCREENS, seconds .. ": never two for one look")
        eq((#E.objects - SCREENS) / 2 <= 2 + (seconds - 10) / 5, true, seconds .. ": objects made " .. #E.objects)
        E.unloaded = {}
        tick(28, 0.25)
        eq(host:has("Copy", "glow") and host:has("Copy", "base"), true, seconds .. ": there within seven seconds")
        eq(#host.lost, 0, seconds .. ": nothing lost"); eq(host.generation, generation, seconds .. ": the same screen")
        local objects = #E.objects
        tick(1600, 0.25)
        eq(#E.objects, objects, seconds .. ": and no more objects"); eq(#E.live(NAME), SCREENS, "one each")
    end
end)

test("a screen that takes its time is not given up for another one: four seconds, and five in the later tries",
    function()
    world()
    E.ready[GLOW] = 230           -- 3.7 s
    ready()
    local first = object_of(GLOW)
    tick(230)
    eq(host:has("Copy", "glow"), true, "there"); eq(object_of(GLOW), first, "the first one")
    world()
    E.missing[GLOW] = true
    ready()
    tick(60, 0.25)
    local objects = #E.objects
    E.missing[GLOW], E.ready[GLOW] = nil, 16  -- a tick longer than it is waited for
    tick(60, 0.25)
    eq(host:has("Copy", "glow"), true, "one that got ready after it was given up is asked before it is replaced")
    eq(#E.objects, objects + 1, "the only one")
end)

test("no other object for a look that is on the mod's elements, ready or not", function()
    world()
    ready()
    local lender = E.late(host.add, host, "Copy", "glow").obj.copied_from
    local mine = object_of(GLOW)
    E.hollow[GLOW], E.ready[GLOW] = true, false
    eq(E.late(host.add, host, "Copy", "glow"), nil, "gone")
    tick(1600, 0.25)
    host:scene_changed()
    tick(1600, 0.25)
    eq(table.concat(host.lost, ","), "glow", "lost")
    eq(lender.dead, nil, "it stays"); eq(object_of(GLOW), mine, "the same"); eq(#E.objects, SCREENS, "none made")
end)

test("the mod's own screen made before the game had loaded it: another one, on which it opens", function()
    world()
    E.unloaded[Skin.SCREEN] = true
    host:start()
    tick(120)
    local early, donors = screen(), {}
    eq(early ~= nil, true, "made"); eq(host.state, "opening", "not ready")
    for path in pairs(E.screens) do donors[path] = path ~= Skin.SCREEN and object_of(path) or nil end
    E.unloaded = {}
    tick(60 * 4)
    eq(host.state, "ready", "within its ten seconds: " .. tostring(host.error or host.why))
    eq(early.dead, true, "the first one is destroyed"); eq(#E.live(NAME), SCREENS, "one screen and its donors")
    for path, go in pairs(donors) do eq(object_of(path), go, "the donors stay: " .. path) end
    eq(screen().gui.view.props.ScreenSize.w, 3440, "the display"); eq(#children(), 1, "the ruler")
    -- one that was ready is not taken away again: the ruler is on it
    world()
    E.no_font = true
    host:start()
    tick(60)
    local go = screen()
    E.ready[Skin.SCREEN] = false
    tick(300)
    eq(screen(), go, "the same screen"); eq(host.state, "opening", "waiting for the font")
    E.ready, E.no_font = {}, nil
    ready()
    -- one the game never loads: no more than its ten seconds, and nothing is left
    world()
    E.unloaded[Skin.SCREEN] = true
    host:start()
    tick(650)
    eq(host.state, "failed", "failed"); eq(host.error, "not ready after 10 s: the screen is not ready", "why")
    eq(#E.live(), 0, "destroyed"); eq(#E.objects, SCREENS + 2, "three were made")
    E.unloaded = {}
    host:scene_changed()
    ready()
end)

test("what stays lost is tried sixty times more after an opening or a scene change, then no more", function()
    world()
    E.missing[BASE] = true
    ready()
    tick(44, 0.25)                -- the ten seconds of trying often
    for _, after in ipairs({ "the opening", "a scene change" }) do
        local asked = E.resources[BASE]
        tick(1600, 0.25)
        eq(E.resources[BASE] - asked, 60, "after " .. after)
        host:scene_changed()
        tick(44, 0.25)
    end
end)

test("what stays lost is told once, however many scene changes there are, and is not asked for all the time", function()
    world()
    E.missing[BASE], E.raising[LEATHER], E.missing[Skin.SHEETS.job] = true, true, true
    ready()
    tick(650)
    local told = table.concat(host.lost, ",")
    for i = 1, 3 do
        local asked = E.resources[BASE]
        host:scene_changed()
        for _ = 1, 700 do
            tick()
            eq(table.concat(host.lost, ","), told, "the same list, change " .. i)
        end
        eq(E.resources[BASE] > asked, true, "asked again")
        asked = E.resources[BASE] + E.resources[Skin.SHEETS.job]
        tick(200)
        eq(E.resources[BASE] + E.resources[Skin.SHEETS.job], asked, "often for ten seconds only")
    end
end)

test("a donor whose look is on the mod's elements stays as long as they do, also lost and tried again", function()
    world()
    ready()
    local lender = E.late(host.add, host, "Copy", "glow").obj.copied_from
    local function lose_glow()
        E.hollow[GLOW] = true
        eq(E.late(host.add, host, "Copy", "glow"), nil, "gone")
        tick(700)
        eq(table.concat(host.lost, ","), "glow", "lost")
    end
    lose_glow()
    eq(lender.dead, nil, "it stays")
    tick(60 * 10)
    eq(lender.dead, nil, "tried again in vain: it stays")
    E.hollow[GLOW] = nil
    host:scene_changed()
    tick(60)
    eq(lender.dead, nil, "after a scene change too"); eq(host:has("Copy", "glow"), true, "and has its look again")
    eq(#E.live(NAME), SCREENS, "no other was made for it")
    -- the game takes it while it is lost: what is drawn with it has nothing under it, so all is opened anew
    lose_glow()
    local generation = host.generation
    for _, go in ipairs(E.live(NAME)) do
        if go.gui.path == GLOW then E.kill(go) end
    end
    tick()
    eq(host.generation, generation + 1, "opened anew")
end)

test("what is lost is told with why", function()
    world()
    local sheets = Skin.SHEETS
    E.missing[BASE], E.no_holder[sheets.job], E.bad_holder[sheets.hud] = true, true, "other"
    E.ready[GLOW], E.bad_holder[sheets.soft], E.raising[sheets.line] = false, "mute", true
    E.screens[LEATHER] = { { "Texture", "tex_Other", parent = "PNL_Bg00" } }
    ready()
    tick(650)
    eq(#host.lost, 7, "all lost")
    local why = host.reasons
    eq(why.base, "no file", "the file is not there"); eq(why.job, "no holder", "the file gives no holder")
    eq(why.hud, "holds something else", "another file"); eq(why.soft, "holds something else", "one that cannot tell")
    eq(tostring(why.line):find("loading raised", 1, true) ~= nil, true, "a raise: " .. tostring(why.line))
    eq(why.glow, "its screen is not ready", "a screen that never is")
    eq(why.leather, "no " .. Skin.DONORS.leather.name .. " on its screen", "a screen without it")
end)

test("the object of a lost donor taken by the game does not open everything anew, tried again or not", function()
    world()
    E.ready[GLOW] = false
    ready()
    tick(650)
    for _, go in ipairs(E.live(NAME)) do
        if go.gui.path == GLOW then E.kill(go) end
    end
    local generation = host.generation
    tick(3)
    host:scene_changed()
    tick(3)
    eq(host.generation, generation, "the same screen"); eq(host.state, "ready", "ready")
end)

test("a scene change before the ten seconds are over gives what is waited for ten more", function()
    world()
    E.missing[BASE] = true
    ready()
    tick(500)
    host:scene_changed()
    tick(500)
    eq(#host.lost, 0, "still waited for")
    tick(200)
    eq(table.concat(host.lost, ","), "base", "and given up")
end)

test("a picture sheet or a donor whose loading raises loses only what is drawn with it", function()
    world()
    E.raising[Skin.SHEETS.job], E.raising[LEATHER] = true, true
    ready()
    table.sort(host.lost)
    eq(table.concat(host.lost, ","), "job,leather", "lost at once")
    eq(host:has("Texture", "job"), false, "no crests"); eq(host:has("Texture", "hud"), true, "the others are there")
end)

test("a picture needs no holder kept from before: each one takes its sheet anew, the resource is held once", function()
    world()
    ready()
    for _, holder in ipairs(E.holders) do holder.dead = true end
    for i = 1, 20 do
        local pic = E.late(host.add, host, "Texture", "status")
        eq(pic.obj.props.UVSequence.path, Skin.SHEETS.status, "its sheet, picture " .. i)
        for _, holder in ipairs(E.holders) do holder.dead = true end
    end
    for art, path in pairs(SHEETS) do
        eq(E.refs[path], 1, art .. ": one reference, not one a picture")
        eq(host.sheets[art], true, art .. ": only known to be there")
    end
    for _, go in ipairs(E.live(NAME)) do E.kill(go) end
    tick(70)
    ready()
    for path, n in pairs(E.refs) do eq(n, 1, path .. ": nor one an opening") end
end)

test("a sheet that is gone when a picture wants it: no picture, no failure, and it is tried again", function()
    for what, switch in pairs({ ["no resource"] = "missing", ["no holder"] = "no_holder",
            ["a holder of something else"] = "bad_holder" }) do
        world()
        ready()
        tick(700)                 -- long after the opening
        local made, used = #E.elements, host.elements
        E[switch][Skin.SHEETS.job] = switch == "bad_holder" and "other" or true
        eq(E.late(host.add, host, "Texture", "job"), nil, what .. ": none made")
        eq(#E.elements, made, what .. ": nothing was put on the screen")
        eq(host.elements, used, what .. ": nor counted")
        eq(host:has("Texture", "job"), false, what .. ": not there"); eq(host.state, "ready", what .. ": still ready")
        tick(100)
        eq(#host.lost, 0, what .. ": waited for as in an opening")
        E[switch][Skin.SHEETS.job] = nil
        tick(20)
        eq(host:has("Texture", "job"), true, what .. ": there again")
        eq(E.late(host.add, host, "Texture", "job") ~= nil, true, what .. ": and drawn")
    end
    -- one whose loading raises is no reason to fail either
    world()
    ready()
    E.raising[Skin.SHEETS.job] = true
    eq(E.late(host.add, host, "Texture", "job"), nil, "none made"); eq(host.state, "ready", "still ready")
end)

test("a holder that does not hold the file just found is never handed over, nor one that cannot tell", function()
    for _, bad in ipairs({ "other", "mute" }) do
        world()
        for _, path in pairs(SHEETS) do E.bad_holder[path] = bad end
        E.bad_holder[LEATHER] = bad
        ready()                   -- the engine fake raises when it is given one
        for art in pairs(SHEETS) do
            eq(host:has("Texture", art), false, bad .. ": not there: " .. art)
            eq(E.late(host.add, host, "Texture", art), nil, bad .. ": no picture without its sheet")
        end
        eq(host:has("Copy", "leather"), false, bad .. ": nor the donor's screen"); eq(#host.lost, 0, "waited for")
        eq(#E.live(NAME), SCREENS - 1, bad .. ": and no object for it")
        E.bad_holder = {}
        tick(100)
        eq(host:has("Texture", "job") and host:has("Copy", "leather"), true, bad .. ": there with a sound one")
    end
    world()
    E.bad_holder[Skin.SCREEN] = "other"
    host:start()
    tick(100)
    eq(#E.objects, 0, "no screen of it either"); eq(host.state, "opening", "waited for")
    E.bad_holder = {}
    ready()
end)

test("the mod's own objects are kept for good: made at the title, they are used in the world", function()
    world()
    ready()
    for _, go in ipairs(E.live(NAME)) do
        eq(go.permanent, true, "the object: " .. go.gui.path); eq(go.gui.permanent, true, "its GUI: " .. go.gui.path)
    end
    E.late(host.add, host, "Copy", "leather")
    for _, el in ipairs(children()) do eq(el.permanent, true, "an element") end
end)

test("what is kept of the game's objects is held so that Lua cannot free it meanwhile (stubs/keepers.lua)", function()
    world()
    local K = Keepers.new(R, { host = host, safe = require("DD2DamageMeter/game/safe") })
    for _ = 1, 3 do K.collect() end
    local function watched(what, n)
        for _ = 1, n do
            tick()
            eq(table.concat(K.collect(), " "), "", what)
        end
    end
    E.ready[GLOW] = false                       -- a donor whose object is there long before its look is
    host:start()
    watched("opening", 150)
    eq(host.state, "ready", "ready"); eq(host.lost[1], nil, "nothing lost yet")
    E.ready[GLOW] = nil
    watched("the late donor", 30)
    eq(host:has("Copy", "glow"), true, "its look is there")
    local before = #children()
    E.late(host.add, host, "Text")
    E.late(host.add, host, "Copy", "glow")
    watched("elements added", 5)
    eq(#children(), before + 2, "both on the screen")
    for _, go in ipairs(E.live(NAME)) do E.kill(go) end
    watched("taken by the game and opened anew", 250)
    eq(host.state, "ready", "ready again: " .. tostring(host.error))
    local n, where = K.held()
    eq(n > 80, true, "watched: the methods, the objects, the view: " .. table.concat(where, " "))
end)

test("a look is taken from the donor's screen when it is needed, never from a copy kept from the title", function()
    world()
    ready()
    eq(E.copies, 0, "none taken before one is needed")
    local made = #E.elements
    E.late(host.add, host, "Copy", "base")
    eq(E.copies, 1, "straight from the donor"); eq(#E.elements, made + 1, "the element and nothing beside it")
    -- a donor that has it no more: as a sheet that is gone
    E.hollow[BASE] = true
    made = #E.elements
    eq(E.late(host.add, host, "Copy", "base"), nil, "none made"); eq(#E.elements, made, "nothing on the screen")
    eq(host:has("Copy", "base"), false, "not there"); eq(host.state, "ready", "still ready")
    tick(100)
    eq(#host.lost, 0, "waited for")
    E.hollow[BASE] = nil
    tick(20)
    eq(E.late(host.add, host, "Copy", "base") ~= nil, true, "there again")
end)

test("the shade of a text over the scene is the game's own: its pawns' speech's; one on leather has none", function()
    world()
    ready()
    local speech = E.late(host.add, host, "Text")
    E.late(host.set, host, speech, "Style", "scene", 1)
    local p = speech.obj.props
    eq(p.ShadowEnable, true, "a shadow"); eq(p.ShadowBlurSize.w, 8, "blur"); eq(p.ShadowStrength, 5.0, "strength")
    eq(p.ShadowDistance, 0.0, "straight under it"); eq(p.ShadowColor, 0xA8000000, "colour")
    eq(p.GlowEnable, nil, "no glow")
    -- a text half as large: the blur with it, how strong it is as before
    E.late(host.set, host, speech, "Style", "scene", 0.5)
    eq(p.ShadowBlurSize.w, 4, "half the blur"); eq(p.ShadowBlurSize.h, 4, "both ways")
    eq(p.ShadowStrength, 5.0, "strength")
    local menu = E.late(host.add, host, "Text")
    E.late(host.set, host, menu, "Style", "menu", 1)
    eq(menu.obj.props.ShadowEnable, nil, "no shadow on leather"); eq(menu.obj.props.GlowEnable, nil, "nor a glow")
end)

test("how much wider texts are with glyphs made at another size is measured once for each, a tick after it is asked",
    function()
    world()
    E.stretch = { [20] = 1.017, [36] = 1.005, [60] = 1 }
    ready()
    local epoch = host.epoch
    eq(host:stretch(20), 1, "not known yet: as measured"); eq(host:stretch(36), 1, "another"); host:stretch(20)
    eq(host.epoch, epoch, "and nothing to measure anew yet")
    tick()
    near(host:stretch(20), 1.017, 1e-9, "measured"); near(host:stretch(36), 1.005, 1e-9, "the other")
    eq(host.epoch, epoch + 1, "texts are measured again")
    near(host:em("HH"), 1.4, 1e-9, "the widths stay the ones of the ruler's size")
    eq(host.ruler.obj.props.RasterSize.w, 60, "which it has again")
    tick(60 * 11)
    local writes = E.writes
    host:stretch(20); host:stretch(36)
    tick(5)
    eq(E.writes, writes, "nothing more to measure"); eq(host.epoch, epoch + 1, "nor to tell")
    -- a sign learned after it is one of the ruler's size too
    E.widths["漢"] = 1
    host:em("漢")
    tick()
    near(host:em("漢"), 1, 1e-9, "a sign learned late")
    -- another face has its own
    E.stretch = { [20] = 1.03, [36] = 1.01, [60] = 1 }
    E.widths["0"] = 0.5
    host:scene_changed()
    tick(20)
    near(host:em("0"), 0.5, 1e-9, "another face"); near(host:stretch(20), 1.03, 1e-9, "measured anew with it")
end)

test("a size of glyphs whose sample measures nothing or raises leaves the widths as they are", function()
    world()
    ready()
    E.no_font = true
    host:stretch(20)
    tick()
    eq(host:stretch(20), 1, "nothing measured: as wide as ever"); eq(host.state, "ready", "still ready")
    world()
    ready()
    E.stretch = { [20] = 1.02 }
    E.bad_font = true
    host:stretch(20)
    tick()
    eq(host:stretch(20), 1, "it raised"); eq(host.state, "ready", "still ready")
    eq(host.ruler.obj.props.RasterSize.w, 60, "the ruler has its own size again")
    E.bad_font = nil
    tick(20)
    near(host:stretch(20), 1.02, 1e-9, "measured a little later")
end)

test("a size of glyphs asked while the font measures nothing is measured once it does", function()
    world()
    E.stretch = { [20] = 1.02, [24] = 1.03 }
    ready()
    tick(5)
    local epoch = host.epoch
    E.no_font = true
    host:stretch(20)
    tick(3)
    eq(host:stretch(20), 1, "nothing known"); eq(host.epoch, epoch, "nothing to measure texts again for")
    eq(host.ruler.obj.props.RasterSize.w, 60, "the ruler has its own size again")
    E.no_font = nil
    tick(20)
    near(host:stretch(20), 1.02, 1e-9, "a third of a second after the font is back"); eq(host.epoch, epoch + 1, "told")
end)

test("a size whose sample alone measures nothing is tried again, at first often, then seldom, never every tick",
    function()
    world()
    ready()
    tick(5)
    local epoch = host.epoch
    E.stretch = { [20] = 0, [24] = 1.03 }
    host:stretch(20); host:stretch(24)
    tick()
    near(host:stretch(24), 1.03, 1e-9, "the other one is measured"); eq(host:stretch(20), 1, "not this one")
    eq(host.epoch, epoch + 1, "told of the other one")
    local function tries(n)
        local count, writes = 0, E.writes
        for _ = 1, n do
            tick()
            if E.writes > writes then count, writes = count + 1, E.writes end
        end
        return count
    end
    eq(tries(60) <= 8, true, "a few times a second")
    eq(host.epoch, epoch + 1, "and nothing told, as nothing is learned")
    tick(60 * 12)
    eq(tries(60 * 10) <= 4, true, "later every few seconds")
    -- another size does not wait for it, nor it for long once it can be measured
    E.stretch[28] = 1.01
    host:stretch(28)
    tick()
    near(host:stretch(28), 1.01, 1e-9, "another size at once"); eq(host.epoch, epoch + 2, "told")
    E.stretch[20] = 1.02
    tick(60 * 6)
    near(host:stretch(20), 1.02, 1e-9, "measured in the end"); eq(host.epoch, epoch + 3, "told")
    eq(tries(60 * 4) <= 1, true, "then it is left alone")
end)

test("a text's glyphs are made at a size of their own; a game that has no such setting only draws harder edges",
    function()
    world()
    ready()
    local text = E.late(host.add, host, "Text")
    E.late(host.set, host, text, "Raster", 36)
    eq(text.obj.props.RasterSize.w, 36, "across"); eq(text.obj.props.RasterSize.h, 36, "down")
    eq(host.ruler.obj.props.RasterSize.w, 60, "the ruler's 40 px by the same rule")

    world()
    local methods = sdk.find_type_definition("via.gui.Text").methods
    for i = #methods, 1, -1 do
        if methods[i].name == "set_RasterSize" then table.remove(methods, i) end
    end
    ready()
    text = E.late(host.add, host, "Text")
    E.late(host.set, host, text, "Raster", 36)
    E.late(host.set, host, text, "FontSize", 24, 24)
    eq(text.obj.props.RasterSize, nil, "not written"); eq(text.obj.props.FontSize.w, 24, "the rest is")
end)

test("a text's letters can be as wide as they like, whatever their height; the ruler's are as wide as high", function()
    world()
    ready()
    local text = E.late(host.add, host, "Text")
    E.late(host.set, host, text, "FontSize", 21.6, 24)
    eq(text.obj.props.FontSize.w, 21.6, "across"); eq(text.obj.props.FontSize.h, 24, "down")
    local ruler = host.ruler.obj.props.FontSize
    eq(ruler.w, 40, "the ruler, across"); eq(ruler.h, 40, "the ruler, down")
end)

test("a screen that could not be asked whether it is there is found by its name and destroyed", function()
    world()
    ready()
    E.late(host.show, host, true)
    local old = screen()
    E.unsure = true
    tick()
    eq(old.dead, nil, "not destroyed while it cannot tell"); eq(host.state, "opening", "but opened anew")
    eq(old.drawn, false, "nor seen from that tick on: nothing writes to it any more")
    E.unsure = nil
    local stray = E.other(NAME)     -- and any other of that name: every opening looks
    ready()
    eq(old.dead, true, "destroyed"); eq(#E.live(NAME), SCREENS, "one screen and its donors")
    eq(stray.dead, true, "destroyed too")
    for _, go in ipairs(E.live(NAME)) do E.kill(go) end
    tick()
    stray = E.other(NAME)
    tick(70)
    eq(stray.dead, true, "by the next opening as well, though nothing was unsure")
    ready()
    -- the same as the host fails: nothing of the mod's is left over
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
    eq(#E.objects, made + SCREENS, "in the next one")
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
        eq(#E.live(NAME), SCREENS, "after a second, time " .. i)
        ready()
    end
    taken()
    tick(150)
    eq(#E.live(NAME), 0, "not after two")
    tick(1000)
    eq(#E.live(NAME), 0, "nor after eighteen"); eq(host.state, "opening", "and that is no failure")
    tick(200)
    eq(#E.live(NAME), SCREENS, "after twenty")
    ready()
    tick(4000)                    -- 64 s
    taken()
    tick(70)
    eq(#E.live(NAME), SCREENS, "a minute later it is a second again")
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
        eq(#E.live(NAME), SCREENS, "after a second, world " .. i)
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
    local p = text.obj.props
    for _, style in ipairs({ "menu", "scene" }) do
        E.late(host.set, host, text, "Style", style, 4 / 3)
    end
    near(p.ShadowBlurSize.w, 8 * 4 / 3, 1e-9, "the blur"); eq(p.FontSlot, 0, "face")
    eq(p.DisableMessageTag, true, "a \"<\" is a letter")
    E.late(host.set, host, text, "Tags", true)
    eq(p.DisableMessageTag, false, "or begins a tag")
    E.late(host.set, host, text, "Tags", false)
    eq(p.DisableMessageTag, true, "and is a letter again")
    local rect = E.late(host.add, host, "Rect")
    E.late(host.set, host, rect, "Across", 0xFF0000FF, 0x000000FF)
    eq(rect.obj.props.ColorType, 2, "left to right"); eq(rect.obj.props.ColorRight, 0x000000FF, "its right end")
    E.late(host.set, host, rect, "Down", 1, 2)
    eq(rect.obj.props.ColorType, 1, "top to bottom"); eq(rect.obj.props.ColorBottom, 2, "its bottom")
    E.late(host.set, host, rect, "Rotation", 45)
    eq(rect.obj.props.Rotation.z, 45, "in degrees")
    local panel = E.late(host.add, host, "Panel")
    E.late(host.set, host, panel, "Fade", 1)
    eq(panel.obj.props.ColorScale.w, 1, "alpha")
    local pic = E.late(host.add, host, "Texture", "status", panel)
    E.late(host.set, host, pic, "Pattern", 1, 3)
    eq(pic.obj.props.UVSequence.path, Skin.SHEETS.status, "its sheet"); eq(pic.obj.props.UVSequenceNo, 1, "sequence")
    eq(pic.obj.props.UVPatternNo, 3, "pattern"); eq(pic.obj.parent, panel.obj, "on the panel")
end)

-- The full screen's looks ---------------------------------------------------------------------------

local SYSTEM, CURSOR, DIALOG = Skin.DONORS.ground.path, Skin.DONORS.cursor.path, Skin.DONORS.plate.path
local PAGE = {}
for art, donor in pairs(Skin.DONORS) do PAGE[art] = donor.page and donor or nil end

-- `n` ticks with the full screen shown.
local function lend(n, dt)
    for _ = 1, n or 1 do
        tick(1, dt)
        E.late(host.lend_page, host)
    end
end

test("the full screen's looks are opened when it is first asked for, one object for those of one screen", function()
    for art, donor in pairs(PAGE) do
        for other, its in pairs(DONORS) do
            eq(donor.path ~= its.path, true, art .. " and " .. other .. " do not go together")
        end
    end
    world()
    ready()
    tick(700)
    eq(object_of(SYSTEM), nil, "no object at the start"); eq(E.resources[SYSTEM], nil, "nor its file")
    local loaded = {}                   -- one file can be a sheet of both
    for _, path in pairs(SHEETS) do loaded[path] = true end
    for name in pairs(Skin.PAGE_SHEETS) do
        local path = Skin.SHEETS[name]
        eq(loaded[path] or E.resources[path] == nil, true, name .. ": nor its sheets")
        eq(host:has("Texture", name), false, name .. ": not to be had")
    end
    eq(#host.lost, 0, "and nothing is told as lost"); eq(host:page_coming(), false, "nothing is waited for")
    lend()
    eq(host:page_coming(), true, "waited for")
    lend(10)
    eq(host:page_coming(), false, "all there")
    for art in pairs(PAGE) do eq(host:has("Copy", art), true, art) end
    for name in pairs(Skin.PAGE_SHEETS) do eq(host:has("Texture", name), true, name) end
    eq(#E.live(NAME), SCREENS + 3, "three more objects")
    eq(object_of(SYSTEM).drawn, false, "hidden")
    local el = E.late(host.add, host, "Copy", "ground")
    eq(el.obj.copied_from.parent.plain_name, "PNL_Bg_01", "the one on the right panel")
    eq(E.late(host.add, host, "Copy", "cursor").obj.copied_from.parent.plain_name, "PNL_02", "of two with one name")
    for art in pairs(PAGE) do
        eq(E.late(host.add, host, "Copy", art).obj.props.Color, 0xFFFFFFFF, art .. ": not as faint as the donor is")
    end
end)

-- How often a method was called since `from` calls were made.
local function called(name, from)
    local n = 0
    for i = from + 1, #R.calls do
        if tostring(R.calls[i].sig):find("^" .. name) then n = n + 1 end
    end
    return n
end

test("their files can be asked for before that: one a tick, once each, and nothing else is there of it", function()
    world()
    local function soon(n)
        for _ = 1, n do
            E.late(host.page_soon, host)
            tick()
        end
    end
    local function asked()
        local n = 0
        for _, path in ipairs({ SYSTEM, CURSOR, DIALOG }) do n = n + (E.resources[path] or 0) end
        return n
    end
    soon(5)
    eq(asked(), 0, "not by one that is not there")
    ready()
    tick(200)
    eq(asked(), 0, "nor while nobody says so")
    local scene, objects, elements = E.scene, #E.objects, host.elements
    E.scene = nil
    soon(5)
    eq(asked(), 0, "nor in a load")
    E.scene = scene
    host.sheets.job = nil
    local job = E.resources[SHEETS.job]
    soon(1)
    eq(E.resources[SHEETS.job], job + 1, "a picture's sheet comes first"); eq(asked(), 0, "and alone")
    for n = 1, 3 do
        soon(1)
        eq(asked(), n, "one a tick")
    end
    soon(300)
    eq(asked(), 3, "once each")
    for _, path in ipairs({ SYSTEM, CURSOR, DIALOG }) do eq(E.refs[path], 1, "each stays loaded") end
    eq(#E.objects, objects, "no object"); eq(host.elements, elements, "no element")
    eq(#host.lost, 0, "nothing is lost"); eq(host:page_coming(), false, "nothing is waited for")
    local ticks = 1                     -- and one for each of their sheets
    for _ in pairs(Skin.PAGE_SHEETS) do ticks = ticks + 1 end
    lend(ticks)
    eq(host:page_coming(), false, "and it is there at once"); eq(#E.objects, objects + 3, "with one object each")
end)

test("a file of theirs asked for early that is not there yet or raises: all as without that", function()
    for _, how in ipairs({ "unloaded", "missing", "raising", "no_holder", "no" }) do
        world()
        ready()
        if E[how] then E[how][SYSTEM] = true end
        if how ~= "no" then
            for _ = 1, 10 do
                E.late(host.page_soon, host)
                tick()
            end
        end
        eq(host.state, "ready", how .. ": no failure"); eq(#host.lost, 0, how .. ": nothing is told")
        lend(30)
        eq(host:has("Copy", "ground"), how == "no", how .. ": not there yet")
        eq(host:has("Copy", "plate"), true, how .. ": the others are")
        if how == "unloaded" or how == "missing" then
            E[how] = {}
            lend(100)
            eq(host:has("Copy", "ground"), true, how .. ": there with another object")
        end
        eq(#E.live(NAME), SCREENS + ((how == "raising" or how == "no_holder") and 2 or 3), how .. ": one each")
    end
end)

test("they stay as long as the screen does: opened again and again nothing is made, copied or waited for", function()
    world()
    ready()
    lend(10)
    local panel = E.late(host.add, host, "Panel")
    local ground, row = E.late(host.add, host, "Copy", "ground", panel), E.late(host.add, host, "Copy", "row")
    local objects, copies, epoch, elements = #E.objects, E.copies, host.page_epoch, host.elements
    for i = 1, 30 do
        tick(140, 0.25)
        eq(object_of(SYSTEM) ~= nil and host:has("Copy", "row"), true, "kept, closed for the " .. i .. "th time")
        lend()
        eq(host:page_coming(), false, "nothing to wait for")
        lend(5)
    end
    eq(#E.objects, objects, "no object more"); eq(#E.live(NAME), SCREENS + 3, "the same three")
    eq(E.copies, copies, "no look is copied a second time"); eq(host.elements, elements, "no element more")
    eq(host.page_epoch, epoch, "none is to be forgotten")
    eq(ground.obj.props.Visible, true, "nor touched"); eq(row.obj.props.Visible, true, "each")
end)

test("while the full screen is closed its objects are asked whether they are there, and nothing else", function()
    world()
    ready()
    tick(700)                        -- in its first seconds it looks whether the font stays the same
    local function calls_of_a_tick()
        local from = #R.calls
        tick(300)
        return (#R.calls - from) / 300, called("get_Valid", from) / 300
    end
    local before, valid_before = calls_of_a_tick()
    lend(10)
    E.late(host.veins, host)
    tick(700)
    local writes, from = E.writes, #R.calls
    local after, valid_after = calls_of_a_tick()
    eq(valid_after - valid_before, 3, "one question an object"); near(after - before, 3, 0.05, "and no other call")
    for _, name in ipairs({ "findObjects", "get_Variable", "get_ColorScale", "get_Ready", "create" }) do
        eq(called(name, from), 0, name)
    end
    eq(E.writes - writes < 10, true, "nothing is written but for the font's look: " .. E.writes - writes)
    eq(host.donors.veins.live, nil, "none of their elements is kept meanwhile")
end)

test("a screen of theirs the game had not loaded yet comes with another object, soon", function()
    world()
    ready()
    E.unloaded[SYSTEM] = true
    lend(5)
    E.unloaded = {}
    eq(host:page_coming(), true, "waited for")
    lend(20)
    eq(host:has("Copy", "ground"), true, "there within half a second"); eq(host:page_coming(), false, "all of them")
    eq(#E.live(NAME), SCREENS + 3, "the first one is destroyed")
end)

test("a file of theirs that comes within the second the full screen waits: its looks are there soon after", function()
    for _, after in ipairs({ 0.2, 0.5, 0.9, 1.1 }) do
        world()
        ready()
        E.unloaded[SYSTEM] = true
        local from = now
        while now - from < after do lend() end
        E.unloaded = {}
        while not host:has("Copy", "ground") do
            lend()
            eq(now - from < 3, true, after .. ": it comes")
        end
        eq(now - from - after < 0.4, true, after .. ": within " .. now - from - after)
        eq(#E.live(NAME), SCREENS + 3, after .. ": one object each")
    end
end)

test("a screen of theirs the game does not have is waited for a moment, the next time not at all", function()
    world()
    ready()
    E.screens[DIALOG], E.missing[Skin.SHEETS.slider] = nil, true
    lend(60)
    eq(host:page_coming(), true, "waited for")
    lend(60)
    eq(host:page_coming(), false, "no longer")
    eq(host:has("Copy", "plate"), false, "not there"); eq(host:has("Copy", "ground"), true, "the others are")
    local objects = #E.objects
    eq(objects - SCREENS - 3 <= 7, true, "objects made for it meanwhile: " .. objects - SCREENS - 3)
    lend(56, 0.25)
    table.sort(host.lost)
    eq(table.concat(host.lost, ","), "plate,plate_skin,slider", "lost")
    eq(#E.objects - objects <= 4, true, "a few objects for it: " .. #E.objects - objects)
    tick(130, 0.25)
    objects = #E.objects
    tick(400, 0.25)
    eq(#E.objects, objects, "none while the full screen is not there")
    for _ = 1, 10 do
        lend(8)
        eq(host:page_coming(), false, "not waited for again")
        tick(60, 0.25)
    end
    eq(#E.objects - objects, 10, "one more each time it is opened")
    lend(8)
    E.screens[DIALOG], E.missing = { { "Scale9Grid", "s9g_DialogBg", parent = "PNL_BgControl" } }, {}
    lend(200)
    eq(host:has("Copy", "plate"), true, "though it joins when it comes")
    eq(host:has("Texture", "slider"), true, "each")
end)

test("one of theirs that is lost is not asked for while the full screen is not there", function()
    world()
    ready()
    E.raising[CURSOR], E.raising[SHEETS.job] = true, true
    host.sheets.job = nil
    lend(10)
    table.sort(host.lost)
    eq(table.concat(host.lost, ","), "cursor,job", "lost at once")
    local job = E.resources[SHEETS.job]
    tick()
    lend(2)
    eq(E.resources[SHEETS.job], job, "what is not the full screen's is not looked for by it")
    E.raising[SHEETS.job] = nil
    tick(130, 0.25)
    local asked = E.resources[CURSOR]
    tick(400, 0.25)
    host:scene_changed()
    tick(10)
    eq(E.resources[CURSOR], asked, "neither now and then nor after a scene change")
    E.raising = {}
    lend(10)
    eq(host:has("Copy", "cursor"), true, "but when it is there again"); eq(#host.lost, 0, "found")
end)

test("one of theirs that stays lost is looked for sixty times, however often the full screen is opened", function()
    world()
    ready()
    E.ready[DIALOG] = false
    lend(10)
    tick(60 * 60, 0.25)
    eq(host.reasons.plate ~= nil, true, "lost")
    local objects = #E.objects
    local function open_often()
        for _ = 1, 70 do
            lend(2)
            tick(20, 0.25)
        end
    end
    open_often()
    eq(#E.objects - objects, 60, "tries, one object each; none is spent while it is closed")
    objects = #E.objects
    E.kill(object_of(CURSOR))
    open_often()
    eq(#E.objects - objects, 2, "no more of it when another one is destroyed: that and the third are made anew")
    host:scene_changed()
    tick()
    objects = #E.objects
    open_often()
    eq(#E.objects - objects, 60, "and as many after a scene change")
end)

test("an object of theirs destroyed by the game takes nothing else with it", function()
    world()
    ready()
    lend(10)
    local el = E.late(host.add, host, "Copy", "ground")
    local generation, epoch = host.generation, host.page_epoch
    E.kill(object_of(SYSTEM))
    tick()
    eq(host.page_epoch, epoch + 1, "their elements are to be forgotten"); eq(el.obj.props.Visible, false, "hidden")
    eq(host.generation, generation, "the screen stays"); eq(host.state, "ready", "ready")
    lend(10)
    eq(host:has("Copy", "ground"), true, "there again"); eq(#E.live(NAME), SCREENS + 3, "one object each")
    local copies = E.copies
    local anew = E.late(host.add, host, "Copy", "ground")
    eq(anew.obj ~= el.obj, true, "another element"); eq(E.copies, copies + 1, "each is dressed once")
    eq(anew.obj.copied_from, object_of(SYSTEM).gui.held[2], "with the look of the new object")
    eq(el.obj.props.Visible, false, "the old one stays hidden")
end)

test("an object of theirs destroyed while the full screen is closed: noticed at once, there again when it is opened",
    function()
    world()
    ready()
    lend(10)
    local el = E.late(host.add, host, "Copy", "row")
    tick(200, 0.25)
    local epoch, objects = host.page_epoch, #E.objects
    E.kill(object_of(CURSOR))
    tick()
    eq(host.page_epoch, epoch + 1, "their elements are to be forgotten"); eq(el.obj.props.Visible, false, "hidden")
    eq(#E.live(NAME), SCREENS, "none of the three is of use")
    tick(200, 0.25)
    eq(#E.objects, objects, "nothing is made for a closed one"); eq(#host.lost, 0, "nothing is told as lost")
    lend()
    eq(host:page_coming(), true, "waited for as the first time")
    lend(10)
    eq(host:page_coming(), false, "all there"); eq(#E.live(NAME), SCREENS + 3, "one object each")
    for art in pairs(PAGE) do eq(host:has("Copy", art), true, art) end
end)

test("objects of theirs destroyed again and again: the screen is opened anew before its room runs out", function()
    world()
    ready()
    local generation, times = host.generation, 0
    while host.generation == generation do
        times = times + 1
        eq(times < 100, true, "it is")
        lend(10)
        for _ = 1, 40 do E.late(host.add, host, "Copy", "row") end
        eq(host.limit, nil, "never full")
        E.kill(object_of(SYSTEM))
        tick()
    end
    eq(times > 20, true, "not for one: " .. times)
    tick(70)
    ready()
    lend(10)
    eq(host:has("Copy", "row"), true, "there"); eq(host:room() > 1400, true, "with all its room")
end)

test("an object of theirs destroyed in a load, when there is no scene, is not asked for the veins", function()
    world()
    ready()
    lend(10)
    eq(host:veins() ~= nil, true, "they are read")
    local asked, get_valid = 0, sdk.find_type_definition("via.GameObject"):get_method("get_Valid")
    local fn = get_valid.fn
    get_valid.fn = function(go)
        asked = asked + 1
        return fn(go)
    end
    tick()
    eq(asked, SCREENS + 3, "each object is asked once a tick whether it is there")
    local epoch = host.page_epoch
    E.scene = nil
    E.kill(object_of(SYSTEM))
    tick()
    eq(E.late(host.veins, host), nil, "none"); eq(host.donors.veins, nil, "nothing of it is kept")
    eq(host.page_epoch, epoch + 1, "their elements are to be forgotten"); eq(host.state, "ready", "ready")
end)

test("the screen destroyed with the full screen open: all anew, and theirs when they are asked for", function()
    world()
    ready()
    lend(10)
    E.kill(screen())
    tick(70)
    ready()
    eq(#E.live(NAME), SCREENS, "without theirs")
    lend(10)
    eq(host:has("Copy", "ground"), true, "there"); eq(#E.live(NAME), SCREENS + 3, "with theirs")
end)

test("a look of theirs that the game refuses is lost alone, for good", function()
    world()
    local broken = copies_that_break()
    ready()
    lend(10)
    broken[CURSOR] = true
    eq(E.late(host.add, host, "Copy", "cursor"), nil, "none")
    eq(table.concat(host.lost, ","), "cursor", "told"); eq(host.state, "ready", "ready")
    eq(E.late(host.add, host, "Copy", "row") ~= nil, true, "the others are there")
    tick(130, 0.25)
    broken[CURSOR] = nil
    lend(20)
    eq(host:has("Copy", "cursor"), false, "nor the next time"); eq(host:page_coming(), false, "not waited for")
    eq(host:has("Copy", "row"), true, "the others are")
end)

-- The picture behind the examples --------------------------------------------------------------------------

local STILL = "Gui/ui99/ui060804_Option/TEX_ui060804_OptionThumb_023_00_IM.tex"
local function still() return E.late(host.add, host, "Texture", "still") end

test("the picture behind the examples is one alone in its file: all of it, by a holder of its own each time", function()
    world()
    ready()
    lend(10)
    eq(host:has("Texture", "still"), true, "there")
    for _ = 1, 2 do
        for _, holder in ipairs(E.holders) do holder.dead = true end
        local p = still().obj.props
        eq(p.Texture.path, STILL, "the file"); eq(p.UVSequence, nil, "no sheet of pictures")
        eq(T.str({ p.UVType, p.UVU, p.UVV, p.UVW, p.UVH }), T.str({ 1, 0.0, 0.0, 1.0, 1.0 }), "all of it")
    end
    eq(E.refs[STILL], 1, "the file is held once"); eq(#host.lost, 0, "nothing is lost")
end)

test("a game without what puts that picture has all else, and says so once", function()
    for _, name in ipairs({ "setTexture", "set_UVType", "set_UVH" }) do
        world()
        local methods = sdk.find_type_definition("via.gui.Texture").methods
        for i = #methods, 1, -1 do
            if methods[i].name == name then table.remove(methods, i) end
        end
        ready()
        lend(10)
        eq(host:has("Texture", "still"), false, name .. ": none"); eq(still(), nil, "nor made")
        eq(table.concat(host.lost, ","), "still", "told")
        eq(host.reasons.still, "via.gui.Texture." .. name .. " is missing", "why")
        eq(host:has("Texture", "header"), true, "the other pictures are there"); eq(host.state, "ready", "ready")
    end
end)

test("that picture refused, as it is put or later: none now, told once, and tried when the screen is opened next",
    function()
    for _, setter in ipairs({ "setTexture", "set_UVW", "set_Position" }) do
        world()
        ready()
        lend(10)
        E.refuses[setter] = function(o) return o.props.Texture ~= nil or setter == "setTexture" end
        local el = still()
        if setter == "set_Position" then E.late(host.set, host, el, "Position", 1, 2) end
        if el then eq(el.refused, true, setter .. ": refused"); eq(el.obj.props.Visible, false, "hidden") end
        lend(50)
        eq(host:has("Texture", "still"), false, setter .. ": none while the screen is there")
        eq(host.state, "ready", "no failure"); eq(table.concat(host.lost, ","), "still", "told")
        for _ = 1, 3 do
            tick(3)
            lend(5)
            eq(host:has("Texture", "still"), true, setter .. ": the next time it is tried")
            eq(host:page_coming(), false, "and not waited for")
            el = still()
            if setter == "set_Position" then E.late(host.set, host, el, "Position", 1, 2) end
            eq(host:has("Texture", "still"), false, "refused again"); eq(#host.lost, 1, "told once")
        end
        E.refuses = {}
        tick(3)
        lend(5)
        eq(still().refused, nil, setter .. ": till the game takes it")
        eq(table.concat(host.lost, ","), "still", "all of it has to be seen first")
        host:found("still")
        eq(#host.lost, 0, setter .. ": it is not lost any more"); eq(host.reasons.still, nil, "nor why")
        host:found("still")
        eq(#host.lost, 0, "nothing the second time")
    end
end)

test("that picture's file not there or raising: the same", function()
    for _, how in ipairs({ "missing", "raising", "no_holder", "bad_holder" }) do
        world()
        ready()
        E[how][STILL] = how == "bad_holder" and "other" or true
        lend(100)
        eq(host:has("Texture", "still"), false, how .. ": none"); eq(still(), nil, "nor made")
        eq(host:page_coming(), false, "waited for no longer"); eq(host:has("Copy", "ground"), true, "the rest is there")
        eq(host.state, "ready", "no failure")
        lend(50, 0.25)
        eq(table.concat(host.lost, ","), "still", how .. ": told")
        E[how] = {}
        tick(3)
        lend(5)
        eq(host:has("Texture", "still"), true, how .. ": there the next time"); eq(#host.lost, 0, "and found")
    end
end)

test("a picture refused each time leaves the host its room", function()
    world()
    ready()
    lend(10)
    E.refuses.setTexture = true
    for i = 1, 2000 do
        lend(2)
        still()
        tick(1)
        if i % 50 == 0 then host:scene_changed() end
    end
    eq(host.state, "ready", "ready"); eq(host:room() >= 100, true, "room: " .. host:room())
end)

test("the veins are read from the hidden screen, where the game moves them", function()
    world()
    ready()
    eq(host:veins(), nil, "none before it is there")
    lend(10)
    local held
    for _, o in ipairs(object_of(SYSTEM).gui.held) do
        if o.plain_name == "mat_fireline" then held = o end
    end
    local p, near_panel, far_panel = held.props, held.parent, held.parent.parent
    p.VariableFloat0, p.VariableFloat1, p.VariableFloat2 = 0.25, 0.5, 0.75
    near_panel.props.ColorScale, far_panel.props.ColorScale = { w = 0.5 }, { w = 0.9 }
    local a, b, c, share = E.late(host.veins, host)
    eq(a, 0.25, "0"); eq(b, 0.5, "1"); eq(c, 0.75, "2"); near(share, 0.45, 1e-9, "both panels")
    E.late(host.wake_veins, host)
    eq(near_panel.props.PlayState, "FADE_IN", "they flare up"); eq(far_panel.props.PlayState, "FADE_IN", "both")
    host:scene_changed()
    eq(host.donors.veins.live, nil, "nothing of it is held over a scene change")
    lend()
    p.VariableFloat0 = 0.125
    eq((E.late(host.veins, host)), 0.125, "after a scene change")
    tick(130, 0.25)
    lend()
    p.VariableFloat0 = 0.25
    eq((E.late(host.veins, host)), 0.25, "and the next time the screen is opened")
    local scale = sdk.find_type_definition("via.gui.Control"):get_method("get_ColorScale")
    local fn = scale.fn
    scale.fn = function() error("no colour") end
    eq(E.late(host.veins, host), nil, "one that cannot be read"); eq(host.state, "ready", "is no failure")
    scale.fn = fn
    lend()
    eq(E.late(host.veins, host), nil, "nor is it asked again on every tick")
    tick()
    lend()
    eq((E.late(host.veins, host)), 0.25, "but when it is opened again")
    E.kill(object_of(SYSTEM))
    tick()
    eq(host:veins(), nil, "none when its object is gone")
    E.late(host.wake_veins, host)
    lend(10)
    eq((E.late(host.veins, host)), 0.0, "another object")
end)

test("a panel's stretch and hole and a material's numbers: written, and refused without harm", function()
    world()
    ready()
    lend(10)
    local panel = E.late(host.add, host, "Panel")
    local veins = E.late(host.add, host, "Copy", "veins", panel)
    eq(host:has("Scale"), true, "can be stretched"); eq(host:has("MaskMode"), true, "can have a hole")
    E.late(host.set, host, panel, "Scale", 1.5, 2)
    E.late(host.set, host, panel, "MaskMode", 2)
    E.late(host.set, host, veins, "Float1", 1)
    eq(panel.obj.props.Scale.x, 1.5, "across"); eq(panel.obj.props.Scale.y, 2, "down")
    eq(panel.obj.props.MaskMode, 2, "a hole"); eq(veins.obj.props.VariableFloat1, 1.0, "a number")
    local refused = { set_Scale = 0, set_MaskMode = 0, set_VariableFloat0 = 0 }
    E.refuses = setmetatable({}, { __index = function(_, name)
        if refused[name] == nil then return nil end
        refused[name] = refused[name] + 1
        return true
    end })
    for _ = 1, 2 do
        E.late(host.set, host, panel, "Scale", 1, 1)
        E.late(host.set, host, panel, "MaskMode", 0)
        E.late(host.set, host, veins, "Float0", 1)
    end
    for name, n in pairs(refused) do eq(n, 1, name .. " is asked for once") end
    eq(host:has("Scale"), false, "no stretch"); eq(host:has("MaskMode"), false, "no hole")
    eq(host:has("Copy", "veins"), true, "the veins stay"); eq(host.state, "ready", "ready")
    table.sort(host.lost)
    eq(table.concat(host.lost, " "), "Float0 MaskMode Scale", "told, once each")
    eq(tostring(host.reasons.Scale):find("set_Scale", 1, true) ~= nil, true, "with the game's name: "
        .. tostring(host.reasons.Scale))
    world()
    eq(host:has("Scale"), false, "not before it is asked what there is")
    local methods = sdk.find_type_definition("via.gui.TransformObject").methods
    for i = #methods, 1, -1 do
        if methods[i].name == "set_Scale" then table.remove(methods, i) end
    end
    ready()
    eq(host:has("Scale"), false, "nor where the game has none"); eq(host:has("MaskMode"), true, "that has a hole")
end)

test("a picture repeated over its box: only where the game does it, and refused it takes nothing else along", function()
    world()
    eq(host:has("Tiling"), false, "not before it is asked what there is")
    ready()
    lend(10)
    eq(host:has("Tiling"), true, "to be had")
    local strip = E.late(host.add, host, "Texture", "frieze")
    E.late(host.set, host, strip, "Tiling", 356, 64)
    local size = strip.obj.props.TilingSize
    eq(size.w .. " x " .. size.h, "356 x 64", "how large one of them is")
    E.refuses = { set_TilingSize = true }
    E.late(host.set, host, strip, "Tiling", 267, 48)
    E.refuses = {}
    eq(host.state, "ready", "no failure"); eq(strip.obj.props.Visible, false, "hidden: it would be one, drawn out")
    eq(host:has("Texture", "frieze"), false, "no more of them"); eq(table.concat(host.lost, ","), "frieze", "told")
    eq(host:has("Texture", "line"), true, "the other pictures of that file stay")
    world()
    local methods = sdk.find_type_definition("via.gui.Texture").methods
    for i = #methods, 1, -1 do
        if methods[i].name == "set_TilingSize" then table.remove(methods, i) end
    end
    ready()
    lend(10)
    eq(host:has("Tiling"), false, "a game that has it not"); eq(host:has("Texture", "slider"), true, "has the others")
end)

T.finish()
