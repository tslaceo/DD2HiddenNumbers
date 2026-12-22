-- The mod's own screen in the game's GUI (via.gui), and the only file of the mod that writes it: a GameObject of its
-- own with a via.gui.GUI on one of the game's empty screens, the elements the canvas asks for on it, the pictures and
-- looks taken from the game's files, and the widths of the game's font. It knows nothing of layouts
-- (native/canvas.lua) and never writes to, copies whole or keeps an element of the game's own screens.
--
-- Everything here but em, start, fail, scene_changed and display runs from LateUpdateBehavior (Gfx.tick): the GUI may
-- be written only there. hide() is the one exception: a script reset hides from wherever it comes.
--
--   Host.new({ clock }) -> host      clock() -> seconds
--   host.state = "off" | "opening" | "ready" | "failed";  host.error = why it failed, else nil
--   host.elements    elements on the screen;  host.lost = { name }: the donor looks and picture sheets the game did
--                    not have, and the room for more elements when it ran out (only what is drawn with them is missing)
--   host.epoch       grows when a text width asked before may be wrong (a glyph learned late, another display size)
--                    and when it gets ready
--   host.generation  grows when the elements made so far are gone: whoever keeps them forgets them
--   host.h           the display's height in px (nil before host:display)
--   host:check() -> nil | reason     whether the game and REFramework have what this stands on; asked once (that an
--                        object can be kept for good shows only on the first one made, in the first tick)
--   host:start()         off or failed -> opening, or failed at once by check
--   host:usable()        ready, or opening for no longer than PATIENCE s
--   host:step()          one tick: goes on opening (sweeps, makes the objects, takes the donors' looks, loads the
--                        pictures, measures glyphs), finds out that the game destroyed the screen, learns glyphs
--                        asked for, clears up after a failure. What is not there yet (the host opens at the first
--                        scene, before the title) is asked for again until OPEN_LIMIT
--   host:close()         destroys everything -> off
--   host:fail(err)       -> failed; what was made is destroyed by the next step or close
--   host:scene_changed() the game changed its scene type: a host that was not ready in time opens again, and the
--                        reopenings so far do not count (a change of the world takes the screen, and that is all right)
--   host:sweep()         destroys, by their name, the GameObjects an earlier script state left, and the ones of its own
--                        that it could not tell were there: once an opening, when there is a scene
--   host:hide(), host:show(on)   the whole screen drawn or not
--   host:display(w, h)   the display's size: a unit of the screen is one of its pixels
--   host:em(s) -> number         the width of `s` in font sizes; a glyph not known yet counts UNKNOWN_EM and is
--                                measured in the next step
--   host:room() -> integer       how many more elements it takes;  host:full(): there was no room for one more
--   host:has(kind, art) -> boolean   whether elements of that art can be made
--   host:add(kind, art, parent) -> element | nil   a new element, seen, on `parent` (nil: on the screen): kind "Text",
--                                "Rect", "Panel", "Texture" (art: a key of Skin.SHEETS) or "Copy" (art: a key of
--                                Skin.DONORS). nil when that art is not there
--   host:set(element, name, a, b)    writes one property (SET below); writes each time: the caller keeps what it wrote
local Skin = require("DD2DamageMeter/native/skin")
local Safe = require("DD2DamageMeter/game/safe")

local Host = {}
Host.__index = Host

local OPEN_LIMIT = 10     -- seconds with a scene in which it must be ready
local PATIENCE = 2        -- seconds of opening with a scene in which nothing else draws for it
local ART_PATIENCE = 1    -- seconds the opening waits for the donors and the pictures; they can still come later, until
                          -- OPEN_LIMIT
local RETRY_EVERY = 0.25  -- seconds between two tries at a donor or a picture that is not there
local REOPEN_AFTER = 1    -- seconds after the game destroyed the screen; each opening leaves its elements' memory
local REOPEN_SOON = 3     -- behind (they are kept for good), so after this many reopenings
local REOPEN_WITHIN = 60  -- within so many seconds
local REOPEN_LATER = 20   -- the next one waits this long
local LONGEST_TICK = 0.25 -- a tick longer than this (a load) counts as this
local LEARN_A_TICK = 60   -- glyphs measured a tick
local MAX_ELEMENTS = 1500
local NAMES = MAX_ELEMENTS + 100
local MAX_WIDTHS = 4000   -- texts whose widths are kept
local MAX_GUIS = 4000     -- GUIs of the scene looked at by the sweep
local RULER_PX = 40       -- the font size glyphs are measured at (a width is exactly linear in it)
local NAME_AT = 0x10      -- where an element keeps the pointer to its name
local CHARS_AT = 0x14     -- where a managed string keeps its characters

-- What it cannot do without, by type: the methods as they are looked up.
local NEEDS = {
    ["via.GameObject"] = { "create(System.String)", "destroy(via.GameObject)", "createComponent(System.Type)",
        "get_Valid", "get_Name", "set_DrawSelf" },
    ["via.gui.GUI"] = { "set_Asset", "set_RenderOutputID", "set_Segment", "get_View", "get_Ready",
        "findObjects(System.Type)" },
    ["via.gui.View"] = { "addChildByScript", "set_ScreenSize" },
    ["via.gui.Panel"] = { "addChildByScript", "set_Position", "set_Priority", "set_Visible", "set_ColorScale" },
    ["via.gui.Rect"] = { "set_Position", "set_Size", "set_Color", "set_Priority", "set_Visible", "set_Rotation",
        "set_ControlPoint", "set_ColorType", "set_ColorLeft", "set_ColorRight", "set_ColorTop", "set_ColorBottom" },
    ["via.gui.Texture"] = { "set_Position", "set_Size", "set_Color", "set_Priority", "set_Visible", "set_Rotation",
        "set_ControlPoint", "set_UVSequence", "set_UVSequenceNo", "set_UVPatternNo", "copyProperties", "get_Name",
        "get_Parent" },
    ["via.gui.Scale9Grid"] = { "set_Position", "set_Size", "set_Color", "set_Priority", "set_Visible", "set_Rotation",
        "set_ControlPoint", "copyProperties", "get_Name", "get_Parent" },
    ["via.gui.Text"] = { "set_Position", "set_Color", "set_Priority", "set_Visible", "set_Message", "set_FontSize",
        "set_RegionSize", "get_DisplaySize", "get_Name" },
}
-- What only makes it look better: a missing one is not written.
local WISHES = {
    ["via.gui.Panel"] = { "set_Saturation" },
    ["via.gui.Rect"] = { "set_MaskType", "set_BlendType" },
    ["via.gui.Texture"] = { "set_MaskType", "set_BlendType" },
    ["via.gui.Scale9Grid"] = { "set_MaskType" },
    ["via.gui.Text"] = { "set_FontSlot", "set_DisableMessageTag", "set_GlowEnable", "set_GlowBlurSize",
        "set_GlowStrength", "set_GlowColor", "set_ShadowEnable", "set_ShadowBlurSize", "set_ShadowStrength",
        "set_ShadowRotation", "set_ShadowDistance", "set_ShadowColor" },
}
local SDK = { "find_type_definition", "typeof", "create_resource", "create_instance", "create_managed_string",
    "get_native_singleton", "call_native_func" }
local VALUES = { "via.Size", "via.Color", "via.Float4" }
local SCENE_MANAGER = "via.SceneManager"

function Host.new(o)
    return setmetatable({
        clock = o.clock, state = "off", error = nil, epoch = 0, generation = 0, elements = 0, lost = {},
        adv = {}, fresh = {}, ems = {}, n_ems = 0, wanted = {}, queue = nil, asked = false,
        sheets = {}, sheet_at = {}, donors = {}, templates = {}, used = 0, reopened = {},
        waited = 0, age = 0, sweep_at = 0, open_at = 0,
    }, Host)
end

-- What it stands on ----------------------------------------------------------------------------------

local function find_type(name)
    return Safe.type(name)
end

-- Fills `into` (type -> bare method name -> method) from a list; the first one missing, nil when all are there.
local function look_up(list, into)
    for type_name, names in pairs(list) do
        local td = find_type(type_name)
        local methods = into[type_name] or {}
        into[type_name] = methods
        for _, sig in ipairs(names) do
            local method = td ~= nil and Safe.try(function() return td:get_method(sig) end) or nil
            methods[sig:match("^[^(]+")] = method or nil
            if method == nil then into.first_missing = into.first_missing or (type_name .. "." .. sig) end
        end
    end
end

local function prerequisites(self)
    local lib = rawget(_G, "sdk")
    if lib == nil then return "no sdk" end
    for _, name in ipairs(SDK) do
        if lib[name] == nil then return "sdk." .. name .. " is missing" end
    end
    local values = rawget(_G, "ValueType")
    if values == nil or values.new == nil then return "ValueType is missing" end
    local vectors = rawget(_G, "Vector3f")
    if vectors == nil or vectors.new == nil then return "Vector3f is missing" end
    local methods = {}
    look_up(NEEDS, methods)
    if methods.first_missing then return methods.first_missing .. " is missing" end
    for _, name in ipairs(VALUES) do
        if find_type(name) == nil then return name .. " is missing" end
    end
    if find_type(SCENE_MANAGER) == nil then return SCENE_MANAGER .. " is missing" end
    look_up(WISHES, methods)
    self.m = methods
    -- one of each kind of value, filled anew for each write (a setter copies it)
    self.size_v = values.new(find_type("via.Size"))
    self.color_v = values.new(find_type("via.Color"))
    self.float4_v = values.new(find_type("via.Float4"))
    return nil
end

function Host:check()
    if self.checked == nil then
        local ok, reason = pcall(prerequisites, self)
        if not ok then reason = "the check raised: " .. tostring(reason) end
        self.checked = reason or false
    end
    return self.checked or nil
end

-- Writing --------------------------------------------------------------------------------------------

local function size(self, w, h)
    local v = self.size_v
    v.w, v.h = w, h
    return v
end

local function color(self, abgr)
    local v = self.color_v
    v:set_field("rgba", abgr)
    return v
end

local function write(el, setter, value)
    local method = el.m[setter]
    if method ~= nil then method:call(el.obj, value) end
end

-- name -> function(host, element, a, b).
local SET = {
    Position = function(_, el, x, y) write(el, "set_Position", Vector3f.new(x, y, 0)) end,
    Size = function(self, el, w, h) write(el, "set_Size", size(self, w, h)) end,
    Color = function(self, el, c) write(el, "set_Color", color(self, c)) end,
    Priority = function(_, el, n) write(el, "set_Priority", n) end,
    Visible = function(_, el, on) write(el, "set_Visible", on) end,
    Rotation = function(_, el, degrees) write(el, "set_Rotation", Vector3f.new(0, 0, degrees)) end,
    ControlPoint = function(_, el, n) write(el, "set_ControlPoint", n) end,   -- 0: left top, 5: the middle
    MaskType = function(_, el, n) write(el, "set_MaskType", n) end,           -- 2: the mask, 0: cut by it, 1: not
    BlendType = function(_, el, n) write(el, "set_BlendType", n) end,         -- 1: adds its light
    Saturation = function(_, el, v) write(el, "set_Saturation", v) end,       -- a panel's; 0.0: grey
    Fade = function(self, el, alpha)                                          -- a panel's, with all that is on it
        local v = self.float4_v
        v.x, v.y, v.z, v.w = 1.0, 1.0, 1.0, alpha + 0.0
        write(el, "set_ColorScale", v)
    end,
    -- a rect's colours at its ends, left to right (a, b) or top to bottom
    Across = function(self, el, a, b)
        write(el, "set_ColorType", 2)
        write(el, "set_ColorLeft", color(self, a))
        write(el, "set_ColorRight", color(self, b))
    end,
    Down = function(self, el, a, b)
        write(el, "set_ColorType", 1)
        write(el, "set_ColorTop", color(self, a))
        write(el, "set_ColorBottom", color(self, b))
    end,
    Pattern = function(_, el, seq, pat)
        write(el, "set_UVSequenceNo", seq)
        write(el, "set_UVPatternNo", pat)
    end,
    Message = function(_, el, s) write(el, "set_Message", s) end,
    FontSize = function(self, el, px) write(el, "set_FontSize", size(self, px, px)) end,
    Region = function(self, el, w, h) write(el, "set_RegionSize", size(self, w, h)) end,
    -- a text's style (Skin.STYLES) on a display `h` px high
    Style = function(self, el, name, h)
        local style, k = Skin.STYLES[name], h / 1080
        local shadow, glow = style.shadow, style.glow
        if shadow then
            write(el, "set_ShadowEnable", true)
            write(el, "set_ShadowBlurSize", size(self, shadow.blur * k, shadow.blur * k))
            write(el, "set_ShadowStrength", shadow.strength)
            write(el, "set_ShadowRotation", shadow.rotation)
            write(el, "set_ShadowDistance", shadow.distance)
            write(el, "set_ShadowColor", color(self, shadow.color))
        end
        if glow then
            write(el, "set_GlowEnable", true)
            write(el, "set_GlowBlurSize", size(self, glow.blur * k, glow.blur * k))
            write(el, "set_GlowStrength", glow.strength)
            write(el, "set_GlowColor", color(self, glow.color))
        end
    end,
}

function Host:set(el, name, a, b)
    SET[name](self, el, a, b)
end

-- Elements -------------------------------------------------------------------------------------------

-- The game's tree keeps pointers to the elements and to their names: they have to outlive a script reset.
local function keep(obj)
    obj:add_ref_permanent()
    return obj
end

-- The names. A parent refuses a child whose name equals a sibling's, and every element made by a script has the same
-- empty one; an element's name is a pointer to characters. So one string that lives for good is made, and element
-- number i is named by the string's tail from character i on: no two tails are equally long. The letters are mixed, so
-- that the game, which compares a new child's name with every sibling's, sees at the first letters that two differ.
local function name_letters()
    local out, x = {}, 1
    for i = 1, NAMES do
        x = (x * 1103515245 + 12345) & 0x7FFFFFFF
        out[i] = string.char(97 + (x >> 16) % 26)
    end
    return table.concat(out)
end

-- nil, or why there can be none: an object that cannot be kept for good would leave the tree with pointers to nothing.
local function make_names(self)
    if self.names then return nil end
    local text = name_letters()
    local s = sdk.create_managed_string(text)
    if s.add_ref_permanent == nil then return "add_ref_permanent is missing" end
    keep(s)
    self.names = { text = text, s = s, base = s:get_address() + CHARS_AT }
    return nil
end

function Host:room()
    return math.max(0, MAX_ELEMENTS - self.used)
end

function Host:full()
    if self.told_full then return end
    self.told_full = true
    self.lost[#self.lost + 1] = "room for more than " .. MAX_ELEMENTS .. " elements"
end

-- An element of the type via.gui.<class> with a name of its own, on `parent`.
local function make(self, class, parent)
    local i = self.used + 1
    if i >= NAMES then error("no names left for another element") end
    local type_name = "via.gui." .. class
    local obj = sdk.create_instance(type_name)
    if obj == nil then error("no instance of " .. type_name) end
    keep(obj)
    obj:write_qword(NAME_AT, self.names.base + 2 * i)
    local el = { obj = obj, m = self.m[type_name] }
    if i == 1 then
        -- the first one tells whether the name is still where it was: nothing is added with a name gone astray
        local name = el.m.get_Name:call(obj)
        if name ~= self.names.text:sub(i + 1) then
            error("an element's name is not where it was (got " .. tostring(name):sub(1, 20) .. ")")
        end
    end
    self.used, self.elements = i, i
    local on, methods = self.view, self.m["via.gui.View"]
    if parent ~= nil then on, methods = parent.obj, parent.m end
    if methods.addChildByScript:call(on, obj) ~= true then error("the screen refused a " .. class) end
    return el
end

-- The holder of a picture sheet, nil when the game has none (yet).
local function load_sheet(path)
    local res = sdk.create_resource("via.uvsequence.UVSequenceResource", path)
    if res == nil then return nil end
    res:add_ref()
    local holder = res:create_holder("via.uvsequence.UVSequenceResourceHolder")
    if holder ~= nil then holder:add_ref() end
    return holder
end

-- Loads the picture sheets, one file a tick, each once: self.sheets[name] is its holder, nil while it is waited for,
-- false when it is lost (its loading raised, or it was not there for OPEN_LIMIT s; the next opening tries it again).
-- The one tried longest ago comes first, so that the missing ones do not take every turn. "loaded" when one was in this
-- tick, "waiting" when some are not there, nil when none is waited for.
local function load_sheets(self)
    local name, at = nil, nil
    for other in pairs(Skin.SHEETS) do
        if self.sheets[other] == nil then
            local due = self.sheet_at[other] or 0
            if at == nil or due < at then name, at = other, due end
        end
    end
    if name == nil then return nil end
    if self.age < at then return "waiting" end
    local ok, holder = pcall(load_sheet, Skin.SHEETS[name])
    if ok and holder ~= nil then
        self.sheets[name] = holder
        return "loaded"
    end
    if not ok or self.age > OPEN_LIMIT then
        self.sheets[name] = false
        self.lost[#self.lost + 1] = name
    else
        self.sheet_at[name] = self.age + RETRY_EVERY
    end
    return "waiting"
end

function Host:has(kind, art)
    if kind == "Texture" then return (self.sheets[art] or false) ~= false end
    if kind == "Copy" then return self.templates[art] ~= nil end
    return true
end

function Host:add(kind, art, parent)
    if not self:has(kind, art) then return nil end
    if kind == "Copy" then
        local spec = Skin.DONORS[art]
        local el = make(self, spec.kind, parent)
        el.m.copyProperties:call(self.templates[art], el.obj)
        SET.ControlPoint(self, el, 0)
        SET.Rotation(self, el, 0)
        SET.Visible(self, el, true)
        return el
    end
    local el = make(self, kind, parent)
    if kind == "Texture" then
        write(el, "set_UVSequence", self.sheets[art])
    elseif kind == "Text" then
        write(el, "set_FontSlot", 0)               -- the game's main face
        write(el, "set_DisableMessageTag", true)   -- a "<" in a name is a letter
    end
    return el
end

-- Text widths ---------------------------------------------------------------------------------------

function Host:em(s)
    local em = self.ems[s]
    if em ~= nil then return em end
    em = 0
    local adv = self.adv
    for ch in s:gmatch(utf8.charpattern) do
        local a = adv[ch]
        if a == nil then
            if ch < " " then
                a = 0                              -- a line feed and its like
            else
                a = Skin.UNKNOWN_EM
                self.asked = true
                if self.wanted[ch] == nil then
                    self.wanted[ch] = true
                    self.wanted[#self.wanted + 1] = ch
                end
            end
        end
        em = em + a
    end
    if self.n_ems >= MAX_WIDTHS then self.ems, self.n_ems = {}, 0 end
    self.ems[s], self.n_ems = em, self.n_ems + 1
    return em
end

local function width_of(self, s)
    SET.Message(self, self.ruler, s)
    local d = self.ruler.m.get_DisplaySize:call(self.ruler.obj)
    return d.w
end

-- A glyph's own width: between two H, as a text's ends are its glyphs' ink.
local function learn(self, ch)
    local w = (width_of(self, "H" .. ch .. "H") - self.pair) / RULER_PX
    if w ~= w or w < 0 or w > 10 then w = Skin.UNKNOWN_EM end
    self.adv[ch], self.fresh[ch] = w, true
end

-- What an opening measures: the skin's glyphs and every other one known. All of them each time, as another face may be
-- in the font's slot by now (the title's, another language's); until then the old widths are the better guess.
local function glyphs_to_learn(self)
    local list, listed = {}, {}
    local function add(ch)
        if not listed[ch] then list[#list + 1], listed[ch] = ch, true end
    end
    for ch in pairs(self.adv) do add(ch) end
    for _, range in ipairs(Skin.GLYPH_RANGES) do
        for code = range[1], range[2] do add(utf8.char(code)) end
    end
    for ch in Skin.GLYPHS:gmatch(utf8.charpattern) do add(ch) end
    return list
end

-- The widths asked before are dropped: texts are measured again.
local function drop_widths(self)
    self.asked, self.ems, self.n_ems = false, {}, 0
    self.epoch = self.epoch + 1
end

-- Measures up to LEARN_A_TICK glyphs: the ones a text asked for first, then the opening's. Texts measured with a guess
-- are measured again.
local function learn_some(self)
    local left = LEARN_A_TICK
    local wanted = self.wanted
    if #wanted > 0 then
        local rest = {}
        for _, ch in ipairs(wanted) do
            if self.adv[ch] == nil then
                if left > 0 then
                    learn(self, ch)
                    left = left - 1
                else
                    rest[ch] = true
                    rest[#rest + 1] = ch
                end
            end
        end
        self.wanted = rest
    end
    local queue = self.queue
    while left > 0 and #queue > 0 do
        local ch = table.remove(queue)
        if not self.fresh[ch] then
            learn(self, ch)
            left = left - 1
        end
    end
    if self.asked and left < LEARN_A_TICK then drop_widths(self) end
end

-- Objects -------------------------------------------------------------------------------------------

local function current_scene()
    local manager = sdk.get_native_singleton(SCENE_MANAGER)
    if manager == nil then return nil end
    return sdk.call_native_func(manager, find_type(SCENE_MANAGER), "get_CurrentScene")
end

local function ask_valid(method, go) return method:call(go) end

local function valid(self, go)
    local ok, v = pcall(ask_valid, self.m["via.GameObject"].get_Valid, go)
    return ok and v ~= false
end

-- A GameObject with a GUI on the screen `path`, nil (and nothing made) when the game has no such screen (yet).
local function make_object(self, path)
    local res = sdk.create_resource("via.gui.GUIResource", path)
    if res == nil then return nil end
    res:add_ref()
    local holder = res:create_holder("via.gui.GUIResourceHolder")
    if holder == nil then return nil end
    holder:add_ref()
    local object, gui_m = self.m["via.GameObject"], self.m["via.gui.GUI"]
    local go = object.create:call(nil, Skin.OBJECT_NAME)
    if go == nil then error("no GameObject was made") end
    go:add_ref()
    return go, function(hidden)
        if hidden then object.set_DrawSelf:call(go, false) end
        local gui = object.createComponent:call(go, sdk.typeof("via.gui.GUI"))
        if gui == nil then error("no GUI was made") end
        gui:add_ref()
        gui_m.set_Asset:call(gui, holder)
        return gui
    end
end

-- False when the game has no such screen yet.
local function open_screen(self)
    local go, finish = make_object(self, Skin.SCREEN)
    if go == nil then return false end
    self.go, self.shown = go, false            -- first of all: whatever fails from here on, it is destroyed
    self.gui = finish(true)                    -- unseen until the first frame is on it
    local gui_m = self.m["via.gui.GUI"]
    gui_m.set_RenderOutputID:call(self.gui, Skin.OUTPUT)
    gui_m.set_Segment:call(self.gui, Skin.SEGMENT)
    self.seen = valid(self, go)                -- the game may take it before the next tick
    return true
end

local function lose(self, name)
    self.donors[name].state = "lost" -- its object, if there is one, stays hidden until the screen closes
    self.lost[#self.lost + 1] = name
end

local function elements_of(array)
    return Safe.items(array:get_elements(), MAX_GUIS)
end

local function take_look(self, name, donor)
    local spec = Skin.DONORS[name]
    local type_name = "via.gui." .. spec.kind
    local m = self.m[type_name]
    for _, o in ipairs(elements_of(self.m["via.gui.GUI"].findObjects:call(donor.gui, sdk.typeof(type_name)))) do
        if o and m.get_Name:call(o) == spec.name then
            local fits = spec.parent == nil
            if not fits then
                local parent = m.get_Parent:call(o)
                local parent_name = parent ~= nil and parent:call("get_Name") or ""
                fits = parent_name:sub(1, #spec.parent) == spec.parent
            end
            if fits then
                local template = keep(sdk.create_instance(type_name))
                m.copyProperties:call(o, template)     -- from the receiver into the argument
                self.templates[name] = template
                return true
            end
        end
    end
    return false
end

-- One try at a donor's look: its screen in a hidden object of the mod's own, then the element on it. True: taken;
-- false: not there yet.
local function try_donor(self, name, donor)
    local gui_m = self.m["via.gui.GUI"]
    if donor.gui == nil then
        local go, finish = make_object(self, Skin.DONORS[name].path)
        if go == nil then
            donor.at = self.age + RETRY_EVERY
            return false
        end
        donor.go = go
        donor.gui = finish(true)
        donor.seen = valid(self, go)
        return false
    end
    if gui_m.get_Ready:call(donor.gui) ~= true or gui_m.get_View:call(donor.gui) == nil then return false end
    if take_look(self, name, donor) then return true end
    donor.at = self.age + RETRY_EVERY
    return false
end

-- Looks after the donors still waited for: one that raises, or was not there for OPEN_LIMIT s, is lost. The objects of
-- the others stay: they hold the pictures. True when none is waited for.
local function poll_donors(self)
    local settled = true
    for name, donor in pairs(self.donors) do
        if donor.state == "waiting" then
            local ok, done = true, false
            if self.age >= donor.at then ok, done = pcall(try_donor, self, name, donor) end
            if not ok or (not done and self.age > OPEN_LIMIT) then
                lose(self, name)
            elseif done then
                donor.state = "done"
            else
                settled = false
            end
        end
    end
    return settled
end

local function open_donors(self)
    for name in pairs(Skin.DONORS) do self.donors[name] = { state = "waiting", at = 0 } end
    poll_donors(self)
end

function Host:show(on)
    if self.go == nil or self.shown == on then return end
    self.m["via.GameObject"].set_DrawSelf:call(self.go, on)
    self.shown = on
end

function Host:hide()
    if self.go == nil then return end
    pcall(function()
        if valid(self, self.go) then self.m["via.GameObject"].set_DrawSelf:call(self.go, false) end
    end)
    self.shown = false
end

-- Everything made on the screen is gone or not to be touched any more; the pictures loaded stay loaded.
local function forget(self)
    self.go, self.gui, self.view, self.ruler, self.shown, self.seen = nil, nil, nil, nil, false, nil
    self.donors, self.templates = {}, {}
    self.used, self.elements, self.told_full = 0, 0, false
    self.generation = self.generation + 1
end

local function set_drawn(object, go, on) object.set_DrawSelf:call(go, on) end
local function destroy_object(object, go) object.destroy:call(nil, go) end

-- Hides and destroys an object of the mod's own that the game has not destroyed; false when that could not be told or
-- done.
local function remove(self, go)
    local object = self.m["via.GameObject"]
    local ok, there = pcall(ask_valid, object.get_Valid, go)
    if not ok then return false end
    if there == false then return true end
    pcall(set_drawn, object, go, false)
    return (pcall(destroy_object, object, go))
end

local function destroy(self)
    local sure = self.go == nil or remove(self, self.go)
    for _, donor in pairs(self.donors) do
        if donor.go ~= nil and not remove(self, donor.go) then sure = false end
    end
    -- one it could not tell was there may still be: the sweep looks for it by its name
    if not sure then self.swept = false end
    forget(self)
    self.broken = false
end

function Host:sweep()
    if self.swept or self.go ~= nil then return end -- never the ones in use
    if self:check() then
        self.swept = true
        return
    end
    local ok, scene = pcall(current_scene)
    if ok and scene == nil then return end
    self.swept = true
    pcall(function()
        local component_valid = Safe.method("via.Component", "get_Valid")
        local object = self.m["via.GameObject"]
        local left = {}
        for _, gui in ipairs(elements_of(scene:call("findComponents(System.Type)", sdk.typeof("via.gui.GUI")))) do
            -- one the game is destroying is still listed and must not be asked for its GameObject
            local fine = gui and (component_valid == nil
                or Safe.try(function() return component_valid:call(gui) end) == true)
            local go = fine and Safe.call(gui, "get_GameObject") or nil
            if go ~= nil and Safe.call(go, "get_Name") == Skin.OBJECT_NAME then left[#left + 1] = go end
        end
        for _, go in ipairs(left) do
            pcall(set_drawn, object, go, false)
            pcall(destroy_object, object, go)
        end
    end)
end

-- Opening -------------------------------------------------------------------------------------------

-- `wait`: seconds until anything is made. `waited` counts the seconds with a scene since now, `age` the ones since
-- `wait` was over, also when it is ready.
local function begin_opening(self, wait)
    local now = self.clock()
    self.state, self.error, self.phase, self.why = "opening", nil, "objects", nil
    self.waited, self.age, self.last, self.timed_out = 0, 0, nil, false
    self.sweep_at, self.open_at, self.swept = now + math.min(wait, REOPEN_AFTER), now + wait, false
    self.lost, self.told_full, self.sheet_at = {}, false, {}
    for name, holder in pairs(self.sheets) do
        if holder == false then self.sheets[name] = nil end
    end
end

function Host:start()
    if self.state == "opening" or self.state == "ready" then return end
    local reason = self:check()
    if reason then
        self.state, self.error, self.timed_out = "failed", reason, false
        return
    end
    begin_opening(self, 0)
end

function Host:usable()
    return self.state == "ready" or (self.state == "opening" and self.waited <= PATIENCE)
end

function Host:fail(err)
    if self.state == "failed" then return end
    self.state, self.error, self.broken = "failed", tostring(err), true
end

function Host:scene_changed()
    self.reopened = {}
    if self.state == "failed" and self.timed_out then self:start() end
end

function Host:display(w, h)
    if type(w) ~= "number" or type(h) ~= "number" or not (w > 0 and h > 0) then return end
    if self.w == w and self.h == h then return end
    if self.w ~= nil then self.epoch = self.epoch + 1 end
    self.w, self.h, self.resized = w, h, true
end

local function fit_display(self)
    if not self.resized then return end
    self.m["via.gui.View"].set_ScreenSize:call(self.view, size(self, self.w, self.h))
    self.resized = false
end

-- What the opening does next, one step a tick. A step that finds something not there yet gives what it is, and is done
-- again in the next tick.
local PHASES = {
    objects = function(self)
        if not open_screen(self) then return "the game has no " .. Skin.SCREEN end
        open_donors(self)
        self.phase = "view"
    end,
    view = function(self)
        if self.h == nil then return "the display's size is not known" end
        local gui_m = self.m["via.gui.GUI"]
        if gui_m.get_Ready:call(self.gui) ~= true then return "the screen is not ready" end
        self.view = gui_m.get_View:call(self.gui)
        if self.view == nil then return "the screen is not ready" end
        if self.ruler == nil then
            self.resized = true
            fit_display(self)
            self.ruler = self:add("Text")
            SET.Visible(self, self.ruler, false)
            SET.FontSize(self, self.ruler, RULER_PX)
            SET.Region(self, self.ruler, 1600, RULER_PX * 1.6)
        else
            width_of(self, "H") -- another text in between: the same one again may keep the size it was measured with
        end
        self.pair = width_of(self, "HH")
        if not (self.pair > 0) then return "the game does not measure texts" end -- the font is not loaded yet
        self.fresh, self.queue = {}, glyphs_to_learn(self)
        self.phase = "learn"
    end,
    learn = function(self)
        learn_some(self)
        local sheets = load_sheets(self)
        if sheets == "loaded" or #self.queue > 0 then return "the glyphs and pictures are not all there" end
        if self.age < ART_PATIENCE then
            if sheets == "waiting" then return "a picture is not there" end
            for _, donor in pairs(self.donors) do
                if donor.state == "waiting" then return "a donor is not there" end
            end
        end
        drop_widths(self)
        self.phase = "last"
    end,
    -- a tick after the last glyph: the frame drawn in between is measured with the widths learned
    last = function(self)
        self.state, self.phase = "ready", nil
        self.epoch = self.epoch + 1
    end,
}

-- Whether the game destroyed an object (`of`: the host or a donor, with its go) that was there before; one that has
-- not been valid yet is only new.
local function taken(self, of)
    if of.go == nil then return false end
    if valid(self, of.go) then
        of.seen = true
        return false
    end
    return of.seen == true
end

-- The game destroyed the screen, or an object that holds its pictures (another world): nothing of it is touched again,
-- and it is opened anew a little later.
local function gone(self)
    if taken(self, self) then return true end
    for _, donor in pairs(self.donors) do
        if donor.state ~= "lost" and taken(self, donor) then return true end
    end
    return false
end

local function reopen(self)
    -- whichever of the objects is still there is the mod's own to destroy
    destroy(self)
    local now, times = self.clock(), self.reopened
    for i = #times, 1, -1 do
        if now - times[i] > REOPEN_WITHIN then table.remove(times, i) end
    end
    times[#times + 1] = now
    begin_opening(self, #times > REOPEN_SOON and REOPEN_LATER or REOPEN_AFTER)
end

-- The seconds since the last tick, a long one (a load) cut short.
local function tick_time(self, now)
    local dt = self.last ~= nil and math.max(0, math.min(now - self.last, LONGEST_TICK)) or 0
    self.last = now
    return dt
end

function Host:step()
    if self.broken then
        destroy(self)
        return                                      -- what it destroyed may still be listed in this tick
    end
    if self.state ~= "opening" and self.state ~= "ready" then return self:sweep() end
    if gone(self) then return reopen(self) end
    local now = self.clock()
    if self.state == "ready" then
        self.age = self.age + tick_time(self, now)
        fit_display(self)
        poll_donors(self)
        load_sheets(self)
        if #self.wanted > 0 then learn_some(self) end
        return
    end
    if current_scene() == nil then
        self.last = nil                             -- no scene (a start, a load): this time does not count
        return
    end
    local dt = tick_time(self, now)
    self.waited = self.waited + dt
    if now < self.sweep_at then return end
    self:sweep()
    if now < self.open_at then return end
    self.age = self.age + dt
    local reason = make_names(self)
    if reason then
        self.checked = reason                       -- one more thing it stands on: it will not come
        return self:fail(reason)
    end
    if self.age > OPEN_LIMIT then
        self:fail(string.format("not ready after %d s: %s", OPEN_LIMIT, self.why or self.phase))
        self.timed_out = true
        destroy(self)
        return
    end
    if self.gui ~= nil then poll_donors(self) end
    self.why = PHASES[self.phase](self)
end

function Host:close()
    if self:check() == nil then destroy(self) end
    self.state, self.error, self.timed_out = "off", nil, false
end

return Host
