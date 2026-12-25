-- A fake of the part of the game's GUI (via.gui) that native/host.lua stands on, laid over tests/stubs/reframework.lua:
--
--   R.new(); local E = require("stubs/gui_engine").install(R)
--
-- It keeps the rules measured in the game: a parent refuses a child whose name equals a sibling's (the name is the
-- pointer at 0x10 of the element, every new element has the same empty one); src:copyProperties(dst) writes into dst;
-- a method of a type is found on its children too. And it raises where the game would misbehave: a whole number for a
-- float argument (the binding hands over its bits) or a fraction for a whole one, a priority above 8191 (the game
-- orders the elements of a screen by it modulo 8192), a call on a destroyed object, and any write while E.writable is
-- false (the game's GUI may be written only right before and right after LateUpdateBehavior).
--
--   E.writable           whether the GUI may be written now (E.late(fn, ...) runs fn with it true; set_DrawSelf is
--                        always allowed: a script reset hides)
--   E.scene              the current scene; nil: none
--   E.objects            every GameObject made, in order: { go_name, drawn, dead, gui }
--   E.live(name) -> { GameObject }    the ones not destroyed (of that name)
--   E.kill(go)           the game destroys it, with its GUI and elements
--   E.other(name, path)  a GameObject with a GUI that somebody else made
--   E.writes             how many setters and other writes ran
--   E.elements           every element made: { class, props = { Position = { x, y, z }, ... }, parent, children,
--                        copied_from = the element it has its look of, brought = { [property] = true }: what came with
--                        that look and was not written since }
--   E.ready[path] = n    that screen is ready only after n asks of get_Ready (default 0); false: never
--   E.unloaded[path] = true   the game has not loaded that screen's file (now). There is a resource of it all the
--                        same, but a GUI it is given to is not ready for good, also once the file is loaded; one it is
--                        given to after that is
--   E.missing[path] = true    no such resource (now)
--   E.raising[path] = true    loading that resource raises
--   E.hollow[path] = true     findObjects finds nothing on that screen (now)
--   E.no_font = true     a text measures nothing (now); as any size measured, that is kept until the element has
--                        measured another text
--   E.no_permanent = true     objects without add_ref_permanent, as an older REFramework gives them
--   E.unsure = true      get_Valid raises
--   E.no_icons = true    the game's own setItemIconUV raises (now); else it keeps the number it was given in the
--                        texture's `item`
--   E.bad_font = true    asking a text for its size raises (now)
--   E.widths[char] = em  the width of a glyph (default 0.6; "H" 0.7). In a text whose DisableMessageTag is false
--                        "<SIZE n> </SIZE>" is a space as wide as one of the font size n, whatever the text's own; for
--                        an n that is no whole number it is nothing
--   E.stretch[raster] = k   texts are k times as wide with their glyphs made at that RasterSize (default 1). As the
--                        size, it shows only once the element has measured another text
--   E.screens[path] = { { class, name, parent = name, over = name } }   the elements a screen holds, with the panel
--                        each is on and the one that is on. A path that is not here is a file the game does not have:
--                        REFramework makes a resource of it all the same, and the screen is never ready
--   E.at_first           what those elements have at first, as on a screen just opened that is still coming: another
--                        place and size than the mod's, turned, hidden and with no strength in their colour
--   E.refuses[setter] = true   that setter raises (now), as "set_Scale";  E.refuses[setter] = fn(element) -> boolean:
--                        for those elements
--   E.resources          { [path] = times loaded }
--   E.refs               { [path] = references a script took on it }
--   E.holders            every resource holder made: { path, dead }; the game raises on a dead one
--   E.no_holder[path] = true  the resource gives no holder (now)
--   E.bad_holder[path] = "other" | "mute"   its holders hold something else, or cannot be read (now): the game would
--                        take what is there for a file and crash later, so handing one over is an error
--   E.no_instance = type name   create_instance gives nothing for it (now)
--   E.refused, E.copies  children refused, copyProperties calls
--   E.view               the main view and where in the window its picture is (tests/stubs/view.lua): all of it unless
--                        a test says otherwise
local M = {}

local SINGLE, WHOLE, ORDER, BOOL, STRING, SIZE, COLOR, VEC3, FLOAT2, FLOAT4, OBJECT = "single", "whole", "order",
    "bool", "string", "size", "color", "vec3", "float2", "float4", "object"

-- class -> its parent type and its properties with their argument types.
local CLASSES = {
    ["via.gui.PlayObject"] = { props = { Visible = BOOL, Priority = ORDER } },
    ["via.gui.TransformObject"] = { parent = "via.gui.PlayObject", props = { Position = VEC3, Rotation = VEC3,
        Scale = VEC3, MaskMode = WHOLE } },
    ["via.gui.Control"] = { parent = "via.gui.TransformObject", props = { ColorScale = FLOAT4, Saturation = SINGLE,
        PlayState = STRING } },
    ["via.gui.Panel"] = { parent = "via.gui.Control", props = {} },
    ["via.gui.View"] = { parent = "via.gui.Control", props = { ScreenSize = SIZE, GUIBuffer = BOOL } },
    ["via.gui.MaskableElement"] = { parent = "via.gui.PlayObject", props = { MaskType = WHOLE } },
    ["via.gui.Rect"] = { parent = "via.gui.MaskableElement", props = { Position = VEC3, Rotation = VEC3, Size = SIZE,
        ControlPoint = WHOLE, BlendType = WHOLE, ColorType = WHOLE, Color = COLOR, ColorLeft = COLOR,
        ColorRight = COLOR, ColorTop = COLOR, ColorBottom = COLOR } },
    ["via.gui.Texture"] = { parent = "via.gui.Rect", props = { UVSequence = OBJECT, UVSequenceNo = WHOLE,
        UVPatternNo = WHOLE, TilingSize = SIZE, UVType = WHOLE, UVU = SINGLE, UVV = SINGLE, UVW = SINGLE,
        UVH = SINGLE } },
    ["via.gui.Circle"] = { parent = "via.gui.MaskableElement", props = { Position = VEC3, Rotation = VEC3,
        Size = SIZE, ControlPoint = WHOLE, Color = COLOR, ArcStart = SINGLE, ArcAngle = FLOAT2, InnerRatio = SINGLE,
        Subdiv = WHOLE } },
    ["via.gui.Scale9Grid"] = { parent = "via.gui.MaskableElement", props = { Position = VEC3, Rotation = VEC3,
        Size = SIZE, ControlPoint = WHOLE, Color = COLOR } },
    ["via.gui.Material"] = { parent = "via.gui.MaskableElement", props = { Position = VEC3, Rotation = VEC3,
        Size = SIZE, ControlPoint = WHOLE, Color = COLOR, VariableFloat0 = SINGLE, VariableFloat1 = SINGLE,
        VariableFloat2 = SINGLE } },
    ["via.gui.TextureSet"] = { parent = "via.gui.MaskableElement", props = { Position = VEC3, Rotation = VEC3,
        ControlPoint = WHOLE, Color = COLOR } },
    ["via.gui.Text"] = { parent = "via.gui.MaskableElement", props = { Position = VEC3, Rotation = VEC3,
        RegionSize = SIZE, ControlPoint = WHOLE, Message = STRING, FontSlot = WHOLE, FontSize = SIZE, Color = COLOR,
        RasterSize = SIZE,
        DisableMessageTag = BOOL, GlowEnable = BOOL, GlowBlurSize = SIZE, GlowStrength = SINGLE, GlowColor = COLOR,
        ShadowEnable = BOOL, ShadowBlurSize = SIZE, ShadowStrength = SINGLE, ShadowRotation = SINGLE,
        ShadowDistance = SINGLE, ShadowColor = COLOR } },
}
local CREATED = { ["via.gui.Circle"] = true, ["via.gui.Panel"] = true, ["via.gui.Rect"] = true,
    ["via.gui.Texture"] = true, ["via.gui.Scale9Grid"] = true, ["via.gui.Material"] = true, ["via.gui.Text"] = true,
    ["via.gui.TextureSet"] = true }

local function finite(v) return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge end

-- What a setter keeps of its argument; raises on one the game would misread.
local TAKE = {
    [SINGLE] = function(v)
        assert(math.type(v) == "float", "a whole number for a System.Single: " .. tostring(v))
        return v
    end,
    [WHOLE] = function(v)
        assert(math.type(v) == "integer" and v >= 0 and v <= 65535, "not a whole number 0..65535: " .. tostring(v))
        return v
    end,
    [ORDER] = function(v)
        assert(math.type(v) == "integer" and v >= 0 and v <= 8191, "not a priority 0..8191: " .. tostring(v))
        return v
    end,
    [BOOL] = function(v)
        assert(type(v) == "boolean", "not a boolean: " .. tostring(v))
        return v
    end,
    [STRING] = function(v)
        assert(type(v) == "string", "not a string: " .. tostring(v))
        return v
    end,
    [SIZE] = function(v)
        assert(v.of == "via.Size" and finite(v.w) and finite(v.h) and v.w >= 0 and v.h >= 0, "not a via.Size")
        return { w = v.w, h = v.h }
    end,
    [COLOR] = function(v)
        assert(v.of == "via.Color" and math.type(v.rgba) == "integer" and v.rgba >= 0 and v.rgba <= 0xFFFFFFFF,
            "not a via.Color")
        return v.rgba
    end,
    [VEC3] = function(v)
        assert(finite(v.x) and finite(v.y) and finite(v.z), "not a vec3")
        return { x = v.x, y = v.y, z = v.z }
    end,
    [FLOAT2] = function(v)
        assert(v.of == "via.Float2" and math.type(v.x) == "float" and math.type(v.y) == "float", "not a via.Float2")
        return { x = v.x, y = v.y }
    end,
    [FLOAT4] = function(v)
        assert(v.of == "via.Float4" and finite(v.x) and finite(v.y) and finite(v.z) and finite(v.w), "not a via.Float4")
        return { x = v.x, y = v.y, z = v.z, w = v.w }
    end,
    [OBJECT] = function(v)
        assert(v ~= nil, "no object")
        assert(not v.dead, "a dead holder")
        assert(not v.bad, "a holder of something else")
        return v
    end,
}

function M.install(R)
    local E = { writable = false, objects = {}, writes = 0, elements = {}, ready = {}, missing = {}, widths = {},
        stretch = {}, resources = {}, strings = {}, refused = 0, copies = 0, raising = {}, hollow = {}, refs = {},
        holders = {}, no_holder = {}, bad_holder = {}, unloaded = {}, refuses = {} }
    E.at_first = { Position = { x = 7, y = 9, z = 0 }, Size = { w = 11, h = 13 }, Rotation = { x = 0, y = 0, z = 30 },
        ControlPoint = 8, Visible = false, Color = 0x00FFFFFF }
    E.screens = {
        ["Gui/ui01/Common/Dummy.gui"] = {},
        ["Gui/ui03/ui0301/ui030102.gui"] = { { "Texture", "tex_", parent = "PNL_Other" },
            { "Texture", "tex_", parent = "PNL_Bg00" } },
        ["Gui/ui02/ui0205/ui020501.gui"] = { { "Scale9Grid", "s9g_Glow" }, { "Scale9Grid", "s9g_Base" } },
        ["Gui/ui02/ui0226/ui022601.gui"] = { { "Scale9Grid", "s9g_Line" } },
        ["Gui/ui06/ui0603/ui060301_00.gui"] = { { "Material", "mat_Line0" }, { "Material", "mat_Line00" } },
        ["Gui/ui04/ui0401/ui040101_00.gui"] = { { "Material", "mat_Line02" }, { "Material", "mat_Line000" } },
        ["Gui/ui06/ui0608/ui060804.gui"] = {
            { "Texture", "tex_", parent = "PNL_Icon" }, { "Texture", "tex_", parent = "PNL_Bg_01" },
            { "Material", "mat_fireline", parent = "mat", over = "PNL_Bg_01" },
            { "Material", "mat_bg", parent = "PNL_Bg_00" }, { "Material", "mat_UnderLine", parent = "PNL_BorderLine" },
            { "Material", "mat_Line00", parent = "FSL_OptionList" },
            { "Material", "mat_Line00_v", parent = "PNL_Line0" },
            { "TextureSet", "texset_line", parent = "PNL_BG" },
            { "Material", "mat_line_00", parent = "PNL_Header" }, { "Material", "mat_line_01", parent = "PNL_Header" },
            { "Material", "mat_line_02", parent = "PNL_Header" }, { "Material", "mat_line_03", parent = "PNL_Header" },
            { "Material", "mat_line_04", parent = "PNL_Header" }, { "Material", "mat_line_05", parent = "PNL_Header" },
        },
        ["Gui/ui01/ui0131/ui013103/ui01310301.gui"] = { { "Scale9Grid", "s9g_cursor", parent = "PNL_00" },
            { "Scale9Grid", "s9g_cursor", parent = "PNL_02" } },
        ["Gui/ui01/ui0135/ui013501/ui010101.gui"] = { { "Scale9Grid", "s9g_DialogBg", parent = "PNL_BgControl" },
            { "Texture", "tex_", parent = "PNL_Bg_04" } },
    }
    E.scene = R.object("via.Scene")

    local function alive(o)
        assert(not o.dead, "a call on a destroyed " .. tostring(o.class or o.go_name or "GUI"))
        return o
    end
    local function write()
        assert(E.writable, "the game's GUI written outside LateUpdateBehavior")
        E.writes = E.writes + 1
    end

    local function refused(o, setter)
        local how = E.refuses[setter]
        if how == true or how and how(o) then error(setter .. " raised") end
    end

    local function permanent(o)
        o.permanent = true
        return o
    end

    -- Elements ----------------------------------------------------------------------------------------

    local function name_of(o)
        if o.plain_name then return o.plain_name end
        if o.name_at == nil then return "" end
        for _, s in ipairs(E.strings) do
            local from = o.name_at - (s:get_address() + 0x14)
            if from >= 0 and from % 2 == 0 and from // 2 < #s.text then return s.text:sub(from // 2 + 1) end
        end
        error("the name points outside the strings")
    end
    E.name_of = name_of
    local function element(class, plain_name)
        local o = R.object(class)
        o.class, o.props, o.children, o.plain_name = class:match("[^.]+$"), {}, {}, plain_name
        o.write_qword = function(self, at, v)
            assert(at == 0x10, "only the name is written")
            self.name_at = v
        end
        if not E.no_permanent then o.add_ref_permanent = permanent end
        o.add_ref = function(self) return self end
        E.elements[#E.elements + 1] = o
        return o
    end
    for class, def in pairs(CLASSES) do
        R.type(class, def.parent)
        for prop, kind in pairs(def.props) do
            R.method(class, "set_" .. prop .. "(" .. kind .. ")", function(o, v)
                alive(o)
                write()
                refused(o, "set_" .. prop)
                o.props[prop] = TAKE[kind](v)
                assert(prop ~= "UVSequence" or v.path:find("%.uvs$"), "no sheet of pictures")
                if o.brought then o.brought[prop] = nil end
            end)
        end
    end
    -- a picture that is alone in its file, in props.Texture
    R.method("via.gui.Texture", "setTexture(via.render.TextureResourceHolder)", function(o, holder)
        alive(o)
        write()
        refused(o, "setTexture")
        o.props.Texture = TAKE[OBJECT](holder)
        assert(holder.path:find("%.tex$"), "no picture alone")
    end)
    R.method("via.gui.Control", "get_ColorScale()", function(o)
        return alive(o).props.ColorScale or { x = 1.0, y = 1.0, z = 1.0, w = 1.0 }
    end)
    for i = 0, 2 do
        R.method("via.gui.Material", "get_VariableFloat" .. i .. "()", function(o)
            return alive(o).props["VariableFloat" .. i] or 0.0
        end)
    end
    R.type("app.GUIBase")
    R.method("app.GUIBase", "setItemIconUV(via.gui.Texture, System.UInt32)", function(texture, number)
        alive(texture)
        write()
        if E.no_icons then error("setItemIconUV raised") end
        assert(texture.class == "Texture" and texture.plain_name == nil, "not a texture of the mod's")
        texture.item = TAKE[WHOLE](number)
    end, { static = true })
    R.method("via.gui.PlayObject", "get_Name()", function(o) return name_of(alive(o)) end)
    R.method("via.gui.PlayObject", "get_Parent()", function(o) return alive(o).parent end)
    R.method("via.gui.PlayObject", "copyProperties(via.gui.PlayObject)", function(src, dst)
        write()
        assert(dst.plain_name == nil, "the game's own element written")
        E.copies = E.copies + 1
        dst.brought = dst.brought or {}
        for k, v in pairs(src.props) do dst.props[k], dst.brought[k] = v, true end
        dst.copied_from = src.copied_from or src
    end)
    R.method("via.gui.TransformObject", "addChildByScript(via.gui.PlayObject)", function(parent, child)
        alive(parent)
        write()
        local name = name_of(child)
        for _, c in ipairs(parent.children) do
            if name_of(c) == name then
                E.refused = E.refused + 1
                return false
            end
        end
        parent.children[#parent.children + 1] = child
        child.parent = parent
        return true
    end)
    R.method("via.gui.Text", "get_DisplaySize()", function(o)
        if E.bad_font then error("get_DisplaySize raised") end
        local text, px = o.props.Message or "", o.props.FontSize.w
        if o.measured ~= text or o.measured_px ~= px then
            local em, spaces, letters = 0, 0, text
            local function wide(ch) return E.widths[ch] or (ch == "H" and 0.7 or 0.6) end
            if o.props.DisableMessageTag == false then
                letters = text:gsub("<SIZE ([^>]*)> </SIZE>", function(n)
                    spaces = spaces + (math.tointeger(tonumber(n)) or 0) * wide(" ")
                    return ""
                end)
                assert(not letters:find("[<>]"), "a tag the mod does not know: " .. text)
            end
            for ch in letters:gmatch(utf8.charpattern) do em = em + wide(ch) end
            o.measured, o.measured_px = text, px
            local k = o.props.RasterSize and E.stretch[o.props.RasterSize.w] or 1
            o.size = E.no_font and { w = 0, h = 0 } or { w = (em * px + spaces) * k, h = 1.5 * px }
        end
        return { w = o.size.w, h = o.size.h }
    end)

    -- GameObjects and their GUI -----------------------------------------------------------------------

    local function gui_of(go)
        local gui = R.object("via.gui.GUI")
        gui.go, gui.asks = go, 0
        gui.add_ref = function(self) return self end
        gui.add_ref_permanent = permanent
        go.gui = gui
        return gui
    end
    R.method("via.GameObject", "create(System.String)", function(name)
        write()
        assert(E.scene ~= nil, "made without a scene")
        local go = R.object("via.GameObject")
        go.go_name, go.drawn = name, true
        go.add_ref = function(self) return self end
        go.add_ref_permanent = permanent
        E.objects[#E.objects + 1] = go
        return go
    end, { static = true })
    R.method("via.GameObject", "create(System.String, via.Folder)", function() error("not this one") end,
        { static = true })
    function E.kill(go)
        go.dead = true
        local gui = go.gui
        if gui == nil then return end
        gui.dead = true
        local function kill(o)
            o.dead = true
            for _, c in ipairs(o.children) do kill(c) end
        end
        if gui.view then kill(gui.view) end
        for _, o in ipairs(gui.held or {}) do o.dead, o.parent.dead, o.parent.parent.dead = true, true, true end
    end
    R.method("via.GameObject", "destroy(via.GameObject)", function(go)
        write()
        E.kill(alive(go))
    end, { static = true })
    R.method("via.GameObject", "createComponent(System.Type)", function(go, t)
        write()
        assert(t.runtime_type == "via.gui.GUI")
        return gui_of(alive(go))
    end)
    R.method("via.GameObject", "get_Valid()", function(go)
        if E.unsure then error("get_Valid raised") end
        return not go.dead
    end)
    R.method("via.GameObject", "get_Name()", function(go) return alive(go).go_name end)
    R.method("via.GameObject", "get_DrawSelf()", function(go) return alive(go).drawn end)
    R.method("via.GameObject", "set_DrawSelf(System.Boolean)", function(go, v)
        assert(type(v) == "boolean")
        alive(go).drawn = v
    end)
    R.type("via.gui.GUI", "via.Component")
    R.method("via.Component", "get_Valid()", function(c) return not c.dead end)
    R.method("via.Component", "get_GameObject()", function(c) return alive(c).go end)
    R.method("via.gui.GUI", "set_Asset(via.gui.GUIResourceHolder)", function(gui, holder)
        write()
        gui.path = TAKE[OBJECT](holder).path
        gui.too_early = E.unloaded[gui.path]
    end)
    for _, prop in ipairs({ "RenderOutputID", "Segment" }) do
        R.method("via.gui.GUI", "set_" .. prop .. "(System.UInt32)", function(gui, v)
            write()
            gui[prop] = TAKE[WHOLE](v)
        end)
    end
    R.method("via.gui.GUI", "get_Ready()", function(gui)
        alive(gui)
        gui.asks = gui.asks + 1
        local after = E.ready[gui.path]
        gui.is_ready = not gui.too_early and after ~= false and E.screens[gui.path] ~= nil and gui.asks > (after or 0)
        return gui.is_ready
    end)
    R.method("via.gui.GUI", "get_View()", function(gui)
        alive(gui)
        if not gui.is_ready then return nil end
        if gui.view == nil then
            gui.view, gui.held = element("via.gui.View", "Root"), {}
            for _, e in ipairs(E.screens[gui.path]) do
                local o = element("via.gui." .. e[1], e[2])
                for prop, v in pairs(E.at_first) do o.props[prop] = v end     -- copyProperties brings them along
                if e[1] == "TextureSet" then o.props.Size = nil end           -- it has none
                o.parent = element("via.gui.Panel", e.parent or "PNL_Main")
                o.parent.parent = element("via.gui.Panel", e.over or "PNL_Main")
                gui.held[#gui.held + 1] = o
            end
        end
        return gui.view
    end)
    R.method("via.gui.GUI", "findObjects(System.Type)", function(gui, t)
        alive(gui)
        local out = {}
        for _, o in ipairs(not E.hollow[gui.path] and gui.held or {}) do
            if "via.gui." .. o.class == t.runtime_type then out[#out + 1] = o end
        end
        return R.array(out)
    end)

    -- The scene ---------------------------------------------------------------------------------------

    E.view = require("stubs/view").install(R)
    R.method("via.SceneManager", "get_CurrentScene()", function() return E.scene end, { static = true })
    R.method("via.Scene", "findComponents(System.Type)", function(_, t)
        assert(t.runtime_type == "via.gui.GUI")
        local out = {}
        for _, go in ipairs(E.objects) do
            -- one the game is destroying is still listed
            if go.gui and (not go.dead or go.dying) then out[#out + 1] = go.gui end
        end
        return R.array(out)
    end)

    -- What the binding gives a script -----------------------------------------------------------------

    for _, t in ipairs({ "via.Size", "via.Color", "via.Float2", "via.Float4" }) do R.type(t).vt = true end
    ValueType = {
        new = function(td)
            local v = { of = td:get_full_name() }
            v.set_field = function(self, name, value) self[name] = value end
            return v
        end,
    }
    local addresses, n_addresses = {}, 0
    local function address_of(path)
        if addresses[path] == nil then
            n_addresses = n_addresses + 1
            addresses[path] = 0x20000000 + n_addresses * 0x1000
        end
        return addresses[path]
    end
    sdk.create_resource = function(kind, path)
        E.resources[path] = (E.resources[path] or 0) + 1
        if E.raising[path] then error("loading raised") end
        if E.missing[path] then return nil end
        local ending = { ["via.gui.GUIResource"] = "%.gui$", ["via.uvsequence.UVSequenceResource"] = "%.uvs$",
            ["via.render.TextureResource"] = "%.tex$" }
        assert(ending[kind] and path:find(ending[kind]), kind .. " of " .. path)
        return {
            get_address = function() return address_of(path) end,
            add_ref = function(self)
                E.refs[path] = (E.refs[path] or 0) + 1
                return self
            end,
            create_holder = function(_, name)
                assert(name == kind .. "Holder", name)
                if E.no_holder[path] then return nil end
                local holder = { path = path, bad = E.bad_holder[path] }
                holder.add_ref = function(self) return self end
                holder.read_qword = function(self, at)
                    assert(at == 0x10, "a holder keeps its file at 0x10")
                    assert(self.bad ~= "mute", "the holder cannot be read")
                    return self.bad and 0x7FF700001234 or address_of(path)
                end
                E.holders[#E.holders + 1] = holder
                return holder
            end,
        }
    end
    sdk.create_instance = function(name)
        assert(CREATED[name], "no instance of " .. tostring(name))
        if E.no_instance == name then return nil end
        return element(name)
    end
    sdk.create_managed_string = function(text)
        local s = R.object("System.String")
        s.addr = 0x10000000 + #E.strings * 0x100000
        s.text = text
        if not E.no_permanent then s.add_ref_permanent = permanent end
        s.add_ref = function(self) return self end
        E.strings[#E.strings + 1] = s
        return s
    end

    function E.live(name)
        local out = {}
        for _, go in ipairs(E.objects) do
            if not go.dead and (name == nil or go.go_name == name) then out[#out + 1] = go end
        end
        return out
    end

    function E.late(fn, ...)
        E.writable = true
        local r = table.pack(pcall(fn, ...))
        E.writable = false
        if not r[1] then error(r[2], 0) end
        return table.unpack(r, 2, r.n)
    end

    function E.other(name, path)
        return E.late(function()
            local go = sdk.find_type_definition("via.GameObject"):get_method("create(System.String)"):call(nil, name)
            gui_of(go).path = path or "Gui/ui01/Common/Dummy.gui"
            return go
        end)
    end

    return E
end

return M
