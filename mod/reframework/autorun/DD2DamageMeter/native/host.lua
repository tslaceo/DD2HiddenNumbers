-- The mod's own screen in the game's GUI (via.gui), and the only file of the mod that writes it: a GameObject of its
-- own with a via.gui.GUI on one of the game's empty screens, the elements the canvas asks for on it, the pictures and
-- looks taken from the game's files, and the widths of the game's font. It knows nothing of layouts
-- (native/canvas.lua) and never writes to, copies whole or keeps an element of the game's own screens. The objects and
-- the view it keeps between ticks are in holders (Safe.hold: go.it, gui.it, view.it), its methods Safe.method's.
--
-- Everything here but em, start, fail, scene_changed and display runs right before LateUpdateBehavior (Gfx.tick), and
-- set also right after it (Gfx.follow, which writes places): the GUI may be written only there. hide() is the one
-- exception: a script reset hides from wherever it comes.
--
--   Host.new({ clock }) -> host      clock() -> seconds
--   host.state = "off" | "opening" | "ready" | "failed";  host.error = why it failed, else nil
--   host.elements    elements on the screen, never fewer until it is opened anew;  host.lost = { name }: the donor
--                    looks and picture sheets the game did not have (only what is drawn with them is missing), and
--                    "GUIBuffer" when the game's menus cover the mod. One that is looked for again stays here till it
--                    is found, a look the game refused till the screen is opened anew;  host.reasons[name] = why
--                    ("no file")
--   host.limit       nil, or the most elements there can be once there was no room for one more
--   host.epoch       grows when a text width asked before may be wrong (a glyph or a stretch learned late, another
--                    face in the font's slot, another display size) and when it gets ready
--   host.generation  grows when the elements made so far are gone: whoever keeps them forgets them
--   host.h           the display's height in px (nil before host:display)
--   host:check() -> nil | reason     whether the game and REFramework have what this stands on; asked once (that an
--                        object can be kept for good shows only on the first one made, in the first tick)
--   host:start()         off or failed -> opening, or failed at once by check
--   host:usable()        ready, or opening for no longer than PATIENCE s
--   host:step()          one tick: goes on opening (sweeps, makes the objects, takes the donors' looks, loads the
--                        pictures, measures glyphs), finds out that the game destroyed the screen, learns glyphs
--                        asked for, clears up after a failure. What is not there yet (the host opens at the first
--                        scene, before the title) is asked for again until OPEN_LIMIT, later seldom. A tick without a
--                        scene (a load) does nothing and does not count
--   host:close()         destroys everything -> off
--   host:fail(err)       -> failed; what was made is destroyed by the next step or close
--   host:scene_changed() the game changed its scene type: a host that was not ready in time opens again, one that is
--                        ready looks again, often for OPEN_LIMIT s and seldom after that, for what was lost and
--                        whether the font still has the widths measured (the world's face is another than the
--                        title's, a language's than another's): if not, all are measured again while the old ones
--                        serve. The reopenings so far do not count (a change of the world takes the screen, and that
--                        is all right)
--   host:sweep()         destroys, by their name, the GameObjects an earlier script state left, and the ones of its own
--                        that it could not tell were there: once an opening, when there is a scene
--   host:hide(), host:show(on)   the whole screen drawn or not
--   host:display(w, h)   the size in px of the game's picture, over which the game stretches the screen: a unit of the
--                        screen is one of its pixels
--   host:em(s) -> number         the width of `s` in font sizes; a glyph not known yet counts UNKNOWN_EM and is
--                                measured in the next step
--   host:stretch(raster) -> k    how many times as wide as host:em says a text is whose glyphs are made at the size
--                                `raster` (Skin.raster): small ones come out a little wider. 1 until it is measured, in
--                                the next step, or later when the font measures nothing then
--   host:room() -> integer       how many more elements it takes;  host:full(): there was none for one more
--   host:has(kind, art) -> boolean   whether elements of that art can be made; kind "Mask": whether a picture of that
--                                sheet can be made and be cut by a mask (MaskType 2: the mask, 0: cut by it); kind
--                                "Wedge": whether an item's picture, of the sheet "item", can be made, be grey on its
--                                panel and be cut by a part of a circle. Not any more once the game refused to put such
--                                a picture (host.lost has "item"), until the screen is opened anew
--   host:add(kind, art, parent) -> element | nil   a new element, seen, on `parent` (nil: on the screen): kind "Text",
--                                "Rect", "Panel", "Circle" (only with "Wedge"), "Texture" (art: a key of
--                                Skin.SHEETS) or "Copy" (art: a key of Skin.DONORS). nil when that art is not there, or
--                                not any more: it is waited for again. An error in making a "Copy" or a "Circle" is no
--                                error of the host's: nil, and that look is lost (host:has) until the screen is opened
--                                anew
--   host:set(element, name, a, b)    writes one property (SET below); writes each time: the caller keeps what it wrote.
--                                An error in it goes to the caller, but for a "Copy": that one is hidden for good
--                                (element.refused) and its look lost, as in host:add; and but for a "Circle" and an
--                                "ItemIcon": no more items' pictures then (host:has)
local Skin = require("DD2DamageMeter/native/skin")
local Safe = require("DD2DamageMeter/game/safe")

local Host = {}
Host.__index = Host

local OPEN_LIMIT = 10     -- seconds with a scene in which it must be ready
local PATIENCE = 2        -- seconds of opening with a scene in which nothing else draws for it
local ART_PATIENCE = 1    -- seconds the opening waits for the donors and the pictures; they can still come later, until
                          -- OPEN_LIMIT
local RETRY_EVERY = 0.25  -- seconds between two tries at a donor or a picture that is not there, and between two looks
                          -- at the font, until OPEN_LIMIT;
local LATER_EVERY = 5     -- the same after that:
local LATER_TRIES = 60    -- so many more at what is lost (a try can leave an object behind), the font for good
local READY_WITHIN = 4    -- seconds an object of the mod's gets to be ready, before another takes its place; less than
                          -- LATER_EVERY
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
local SAMPLE = "0 123 456 789" -- by its width it is told how much wider texts are with glyphs made at another size
local FACE_SIGNS = { "0", "4", "H", "Ж" } -- by their widths a face is told from another,
local SAME_WIDTH = 0.001  -- in font sizes: no less is another width
local NAME_AT = 0x10      -- where an element keeps the pointer to its name
local CHARS_AT = 0x14     -- where a managed string keeps its characters
local HELD_AT = 0x10      -- where a resource holder keeps the address of its resource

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
        "set_RegionSize", "get_DisplaySize", "get_Name", "set_DisableMessageTag" },
}
-- What a donor's look of a type it could do without needs: with one missing, that donor is lost.
local LOANS = {
    ["via.gui.Material"] = { "set_Position", "set_Size", "set_Color", "set_Priority", "set_Visible", "set_Rotation",
        "set_ControlPoint", "copyProperties", "get_Name", "get_Parent" },
}
-- What only makes it look better: a missing one is not written.
local WISHES = {
    ["via.gui.View"] = { "set_GUIBuffer" },
    ["via.gui.Panel"] = { "set_Saturation" },
    ["via.gui.Circle"] = { "set_Position", "set_Size", "set_Color", "set_Priority", "set_Visible", "set_ControlPoint",
        "set_MaskType", "set_ArcStart", "set_ArcAngle", "set_InnerRatio", "set_Subdiv", "get_Name" },
    ["via.gui.Rect"] = { "set_MaskType" },
    ["via.gui.Texture"] = { "set_MaskType", "set_BlendType" },
    ["via.gui.Scale9Grid"] = { "set_MaskType" },
    ["via.gui.Material"] = { "set_MaskType" },
    ["via.gui.Text"] = { "set_FontSlot", "set_RasterSize", "set_ShadowEnable", "set_ShadowBlurSize",
        "set_ShadowStrength", "set_ShadowRotation", "set_ShadowDistance", "set_ShadowColor" },
    ["app.GUIBase"] = { "setItemIconUV(via.gui.Texture, System.UInt32)" },
}
local SDK = { "find_type_definition", "typeof", "create_resource", "create_instance", "create_managed_string",
    "get_native_singleton", "call_native_func" }
local VALUES = { "via.Size", "via.Color", "via.Float4" }
local PAIR = "via.Float2"   -- only a circle's
local ARC_FROM, ARC_SIDES = 270.0, 100 -- twelve o'clock; how many sides a whole circle has
local SCENE_MANAGER = "via.SceneManager"

function Host.new(o)
    return setmetatable({
        clock = o.clock, state = "off", error = nil, epoch = 0, generation = 0, elements = 0, lost = {}, reasons = {},
        adv = {}, fresh = {}, ems = {}, n_ems = 0, wanted = {}, queue = {},
        stretches = {}, rasters = {}, rasters_at = 0, face_at = 0, measure_at = 0,
        sheets = {}, sheet_at = {}, held = {}, donors = {}, used = 0, reopened = {},
        waited = 0, age = 0, give_up = OPEN_LIMIT, later_at = 0, tries = 0, sweep_at = 0, open_at = 0,
    }, Host)
end

-- What it stands on ----------------------------------------------------------------------------------

local function find_type(name)
    return Safe.type(name)
end

-- Fills `into` (type -> bare method name -> method) from a list; the first one missing, nil when all are there.
local function look_up(list, into)
    for type_name, names in pairs(list) do
        local methods = into[type_name] or {}
        into[type_name] = methods
        for _, sig in ipairs(names) do
            local method = Safe.method(type_name, sig)
            methods[sig:match("^[^(]+")] = method
            if method == nil then into.first_missing = into.first_missing or (type_name .. "." .. sig) end
        end
    end
end

-- Whether the game has every method wished for of that type.
local function has_all(methods, type_name)
    for _, sig in ipairs(WISHES[type_name]) do
        if methods[type_name][sig:match("^[^(]+")] == nil then return false end
    end
    return true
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
    look_up(LOANS, methods)
    look_up(WISHES, methods)
    self.m = methods
    self.whole_wedge = has_all(methods, "via.gui.Circle") and has_all(methods, "app.GUIBase")
        and methods["via.gui.Panel"].set_Saturation ~= nil and methods["via.gui.Texture"].set_MaskType ~= nil
    -- one of each kind of value, filled anew for each write (a setter copies it)
    self.size_v = values.new(find_type("via.Size"))
    self.color_v = values.new(find_type("via.Color"))
    self.float4_v = values.new(find_type("via.Float4"))
    if find_type(PAIR) ~= nil then self.float2_v = values.new(find_type(PAIR)) end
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

-- The part of a circle that is there: from one angle to the other, in degrees clockwise from twelve o'clock; inner: how
-- much of it is a hole, a share of its radius.
local function arc(self, el, from, to, inner)
    local v = self.float2_v
    v.x, v.y = from + 0.0, to + 0.0
    write(el, "set_ArcStart", ARC_FROM)
    write(el, "set_ArcAngle", v)
    write(el, "set_InnerRatio", inner + 0.0)
    write(el, "set_Subdiv", ARC_SIDES)
end

-- name -> function(host, element, a, b).
local SET = {
    Position = function(_, el, x, y) write(el, "set_Position", Vector3f.new(x, y, 0)) end,
    Size = function(self, el, w, h) write(el, "set_Size", size(self, w, h)) end,
    Color = function(self, el, c) write(el, "set_Color", color(self, c)) end,
    Priority = function(_, el, n) write(el, "set_Priority", n) end,
    Visible = function(_, el, on) write(el, "set_Visible", on) end,
    Rotation = function(_, el, degrees) write(el, "set_Rotation", Vector3f.new(0, 0, degrees)) end,
    ControlPoint = function(_, el, n) write(el, "set_ControlPoint", n) end,   -- 0: left top, 4: left, 5: the middle
    MaskType = function(_, el, n) write(el, "set_MaskType", n) end,           -- 2: the mask, 0: cut by it, 1: not
    Fade = function(self, el, alpha)                                          -- a panel's, with all that is on it
        local v = self.float4_v
        v.x, v.y, v.z, v.w = 1.0, 1.0, 1.0, alpha + 0.0
        write(el, "set_ColorScale", v)
    end,
    -- a panel's, with all that is on it: 0 is grey, 1 the pictures' own colours
    Saturation = function(_, el, k) write(el, "set_Saturation", k + 0.0) end,
    Arc = function(self, el, from, to) arc(self, el, from, to, 0) end,
    Ring = function(self, el, inner) arc(self, el, 0, 360, inner) end,
    Blend = function(_, el, n) write(el, "set_BlendType", n) end,             -- 1: its light is added to what is there
    -- the picture of an item by its number (an item's _IconNo), put by the game itself: it knows where on which sheet
    ItemIcon = function(self, el, number) self.m["app.GUIBase"].setItemIconUV:call(nil, el.obj, number) end,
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
    Raster = function(self, el, px) write(el, "set_RasterSize", size(self, px + 0.0, px + 0.0)) end, -- Skin.raster
    Region = function(self, el, w, h) write(el, "set_RegionSize", size(self, w, h)) end,
    Tags = function(_, el, on) write(el, "set_DisableMessageTag", not on) end,
    -- a text's style (Skin.STYLES), its shade `k` times as large as there (Skin.shade)
    Style = function(self, el, name, k)
        local shadow = Skin.STYLES[name].shadow
        if not shadow then return end
        write(el, "set_ShadowEnable", true)
        write(el, "set_ShadowBlurSize", size(self, shadow.blur * k, shadow.blur * k))
        write(el, "set_ShadowStrength", shadow.strength)
        write(el, "set_ShadowRotation", shadow.rotation)
        write(el, "set_ShadowDistance", shadow.distance * k)
        write(el, "set_ShadowColor", color(self, shadow.color))
    end,
}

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
    self.limit = MAX_ELEMENTS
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
    local on, methods = nil, self.m["via.gui.View"]
    if parent ~= nil then on, methods = parent.obj, parent.m else on = self.view.it end
    if methods.addChildByScript:call(on, obj) ~= true then error("the screen refused a " .. class) end
    return el
end

local function holds(holder, res)
    local at = res:get_address()
    return at ~= nil and at ~= 0 and holder:read_qword(HELD_AT) == at
end

-- A holder of a file of the game's; nil and why when the game has no such file (yet). It is made for one use, in the
-- same call, and never kept: ones made at the title of a game just started were dead some minutes later, and the game
-- takes from a dead one whatever lies there for the file, and crashes when it draws it. So one is given only when what
-- it holds is the file just found. The file itself gets one reference, the first time: it stays loaded.
local function holder_of(self, kind, path)
    local res = sdk.create_resource(kind, path)
    if res == nil then return nil, "no file" end
    if not self.held[path] then
        res:add_ref()
        self.held[path] = true
    end
    local holder = res:create_holder(kind .. "Holder")
    if holder == nil then return nil, "no holder" end
    holder:add_ref()
    if not Safe.try(holds, holder, res) then return nil, "holds something else" end
    return holder
end

local function sheet_holder(self, name)
    return holder_of(self, "via.uvsequence.UVSequenceResource", Skin.SHEETS[name])
end

-- host.lost: what is lost is told once, also when it is looked for again and again in vain; `why` as of the last try.
local function add_lost(self, name, why)
    self.reasons[name] = tostring(why)
    for _, other in ipairs(self.lost) do
        if other == name then return end
    end
    self.lost[#self.lost + 1] = name
end

local function not_lost(self, name)
    for i, other in ipairs(self.lost) do
        if other == name then
            table.remove(self.lost, i)
            self.reasons[name] = nil
            return
        end
    end
end

-- Loads the picture sheets, one file a tick, each once: self.sheets[name] is true when it is there, nil while it is
-- waited for, false when it is lost (its loading raised, or it was not there until self.give_up; try_lost, the next
-- opening or scene change try it again). The one tried longest ago comes first, so that the missing ones do not take
-- every turn. "loaded" when one was in this tick, "waiting" when some are not there, nil when none is waited for.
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
    local ok, holder, why = pcall(sheet_holder, self, name)
    if ok and holder ~= nil then
        self.sheets[name] = true
        not_lost(self, name)
        return "loaded"
    end
    if not ok or self.age > self.give_up then
        self.sheets[name] = false
        add_lost(self, name, ok and why or holder)
    else
        self.sheet_at[name] = self.age + RETRY_EVERY
    end
    return "waiting"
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

function Host:stretch(raster)
    local k = self.stretches[raster]
    if k == nil then
        k = 1
        self.stretches[raster] = k
        self.rasters[#self.rasters + 1], self.rasters_at = raster, 0
    end
    return k
end

local function width_of(self, s)
    SET.Message(self, self.ruler, s)
    local d = self.ruler.m.get_DisplaySize:call(self.ruler.obj)
    return d.w
end

-- A glyph's own width: between two H, as a text's ends are its glyphs' ink.
local function glyph_width(self, ch)
    local w = (width_of(self, "H" .. ch .. "H") - self.pair) / RULER_PX
    if w ~= w or w < 0 or w > 10 then return Skin.UNKNOWN_EM end
    return w
end

-- What is measured for a face: the skin's glyphs and every other one known. All of them each time, as another face may
-- be in the font's slot by now (the title's, the world's, another language's).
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

-- Measures the two H that the glyphs are measured between; false when the game measures nothing (no font yet).
local function measure_pair(self)
    width_of(self, "H")     -- another text in between: the same one again may keep the size it was measured with
    local pair = width_of(self, "HH")
    if not (pair > 0) then return false end
    self.pair = pair
    return true
end

-- Has the face measured by the next ticks. Until the last glyph is, the old widths are the better guess: a frame is
-- never laid out with some of both.
local function measure_face(self)
    self.fresh, self.queue, self.rasters, self.rasters_at = {}, glyphs_to_learn(self), {}, 0
    for raster in pairs(self.stretches) do self.rasters[#self.rasters + 1] = raster end
end

-- Measures up to LEARN_A_TICK glyphs: the ones a text asked for first, which serve at once, then the face's, which
-- serve when all of them are there. With either the widths asked before are dropped: texts are measured again. A glyph
-- whose measuring raises stays to be measured.
local function learn_some(self)
    local wanted, queue, fresh = self.wanted, self.queue, self.fresh
    if #wanted == 0 and #queue == 0 then return end
    local left, learned, rest = LEARN_A_TICK, false, {}
    for _, ch in ipairs(wanted) do
        if left > 0 then
            self.adv[ch], learned = glyph_width(self, ch), true
            left = left - 1
        else
            rest[ch] = true
            rest[#rest + 1] = ch
        end
    end
    self.wanted = rest
    while left > 0 and #queue > 0 do
        local ch = queue[#queue]
        fresh[ch] = glyph_width(self, ch)
        queue[#queue] = nil
        left = left - 1
        if #queue == 0 then
            for known, w in pairs(fresh) do self.adv[known] = w end
            learned = true
        end
    end
    if learned then
        self.ems, self.n_ems = {}, 0
        self.epoch = self.epoch + 1
    end
end

-- When the font is looked at again: often at first, seldom later.
local function next_look(self)
    return self.age + (self.age > self.give_up and LATER_EVERY or RETRY_EVERY)
end

-- Whether the font's slot still has the face that was measured, as far as a few signs tell; if not, all is measured
-- again.
local function check_face(self)
    if #self.queue > 0 or self.age < self.face_at then return end
    self.face_at = next_look(self)
    if not measure_pair(self) then return end
    for _, ch in ipairs(FACE_SIGNS) do
        if math.abs(glyph_width(self, ch) - self.adv[ch]) >= SAME_WIDTH then return measure_face(self) end
    end
end

local function sample_at(self, raster)
    SET.Raster(self, self.ruler, raster)
    width_of(self, "H")     -- another text in between, as for the pair
    return width_of(self, SAMPLE)
end

-- Measures the stretch of the glyphs' sizes asked for since the last tick. One factor for all signs: what they
-- differ in is a small part of a pixel. While the font measures nothing it raises, to be called again as after any
-- raise; a size whose own sample is no width of this text stays 1 and is tried at the next look.
local function learn_stretches(self)
    local rasters, left = self.rasters, {}
    if #rasters == 0 or self.age < self.rasters_at then return end
    local ok, err = pcall(function()
        local plain = sample_at(self, self.ruler_raster)
        if not (plain > 0) then error("the font measures nothing", 0) end
        for _, raster in ipairs(rasters) do
            local k = sample_at(self, raster) / plain
            if k > 0.5 and k < 2 then self.stretches[raster] = k else left[#left + 1] = raster end
        end
    end)
    SET.Raster(self, self.ruler, self.ruler_raster)
    if not ok then error(err, 0) end
    if #left < #rasters then self.epoch = self.epoch + 1 end
    self.rasters, self.rasters_at = left, next_look(self)
end

local function measure(self)
    check_face(self)
    learn_some(self)
    learn_stretches(self)
end

-- The measuring of a tick once it is ready. A raise in it is no reason to give up the game's look: the widths known
-- serve, and it is tried again a little later.
local function keep_widths(self)
    if self.age >= self.measure_at and not pcall(measure, self) then self.measure_at = self.age + RETRY_EVERY end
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

-- Gives `of` (the host or a donor) a hidden GameObject of the mod's own with a GUI on the screen `path`, all in one
-- call; false and why, and nothing made, when the game has no such screen (yet). The two are kept for good, as the
-- elements: what is asked of them after the game has destroyed them is asked of what they were.
-- A GUI that was given its screen before the game had loaded the file never gets ready, also when the file is there
-- later, and nothing tells that beforehand. So one that is not ready after READY_WITHIN is of no use and another is
-- made; what is left of each is a little memory.
local function make_object(self, path, of)
    local holder, why = holder_of(self, "via.gui.GUIResource", path)
    if holder == nil then return false, why end
    local object = self.m["via.GameObject"]
    local go = object.create:call(nil, Skin.OBJECT_NAME)
    if go == nil then error("no GameObject was made") end
    of.go = Safe.hold(keep(go))                -- first of all: whatever fails from here on, it is destroyed
    object.set_DrawSelf:call(go, false)
    local gui = object.createComponent:call(go, sdk.typeof("via.gui.GUI"))
    if gui == nil then error("no GUI was made") end
    self.m["via.gui.GUI"].set_Asset:call(keep(gui), holder)
    of.gui = Safe.hold(gui)
    of.seen = valid(self, go)                  -- the game may take it before the next tick
    of.made = self.age
    return true
end

local function is_ready(self, of)
    local gui_m = self.m["via.gui.GUI"]
    return gui_m.get_Ready:call(of.gui.it) == true and gui_m.get_View:call(of.gui.it) ~= nil
end

-- Whether the object of `of` is so new that it may still get ready.
local function is_new(self, of)
    return self.age - of.made < READY_WITHIN
end

-- False and why when the game has no such screen yet.
local function open_screen(self)
    self.shown = false                         -- unseen until the first frame is on it
    local made, why = make_object(self, Skin.SCREEN, self)
    if not made then return false, why end
    local gui_m = self.m["via.gui.GUI"]
    gui_m.set_RenderOutputID:call(self.gui.it, Skin.OUTPUT)
    gui_m.set_Segment:call(self.gui.it, Skin.SEGMENT)
    return true
end

local function lose(self, name, why)
    self.donors[name].state = "lost" -- its object, if there is one, stays, hidden
    add_lost(self, name, why)
end

local function elements_of(array)
    return Safe.items(array:get_elements(), MAX_GUIS)
end

-- The element on a donor's screen that lends its look, nil when it is not there (yet).
local function find_look(self, name)
    local spec = Skin.DONORS[name]
    local type_name = "via.gui." .. spec.kind
    local m, gui = self.m[type_name], self.donors[name].gui.it
    for _, o in ipairs(elements_of(self.m["via.gui.GUI"].findObjects:call(gui, sdk.typeof(type_name)))) do
        if o and m.get_Name:call(o) == spec.name then
            if spec.parent == nil then return o end
            local parent = m.get_Parent:call(o)
            local parent_name = parent ~= nil and parent:call("get_Name") or ""
            if parent_name:sub(1, #spec.parent) == spec.parent then return o end
        end
    end
    return nil
end

-- Gives a donor another object a little later: not in the tick that destroys the one it had. Not for one that is lent.
local function renew(self, name)
    local go = self.donors[name].go
    if go ~= nil then remove(self, go.it) end
    self.donors[name] = { state = "waiting", at = self.age + RETRY_EVERY }
end

-- One try at a donor: its screen in a hidden object of the mod's own, then the element on it. True: it is there; false
-- and why: not yet.
local function try_donor(self, name, donor)
    if donor.gui == nil then
        local type_name = "via.gui." .. Skin.DONORS[name].kind
        for _, method in ipairs(LOANS[type_name] or {}) do
            if self.m[type_name][method] == nil then error(type_name .. "." .. method .. " is missing", 0) end
        end
        local made, why = make_object(self, Skin.DONORS[name].path, donor)
        if made then return false, "its screen is not ready" end
        donor.at = self.age + RETRY_EVERY
        return false, why
    end
    if not is_ready(self, donor) then
        if self.age <= self.give_up and not donor.lent and not is_new(self, donor) then renew(self, name) end
        return false, "its screen is not ready"
    end
    if find_look(self, name) ~= nil then return true end
    donor.at = self.age + RETRY_EVERY
    return false, "no " .. Skin.DONORS[name].name .. " on its screen"
end

-- Whether a donor not found is waited for no longer. One whose object was made after self.give_up (try_lost) has as
-- long as any other to get ready.
local function given_up(self, donor)
    if self.age <= self.give_up then return false end
    return donor.made == nil or donor.made <= self.give_up or not is_new(self, donor)
end

-- Looks after the donors still waited for: one that raises, or is given up in a try, is lost. The objects of the others
-- stay: they hold the pictures. True when none is waited for.
local function poll_donors(self)
    local settled = true
    for name, donor in pairs(self.donors) do
        if donor.state == "waiting" then
            local tried, ok, done, why = self.age >= donor.at, true, false, nil
            if tried then ok, done, why = pcall(try_donor, self, name, donor) end
            if not ok or (tried and not done and given_up(self, donor)) then
                lose(self, name, ok and why or done)
            elseif done then
                donor.state = "done"
                not_lost(self, name)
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

-- The game refused an element with the donor's look `art`: the mod does without that look. A new try would be refused
-- too and leave one more object behind, so there is none on this screen. `el`: the element, when it is on the screen.
local function refuse(self, art, why, el)
    if el ~= nil then
        el.refused = true
        pcall(SET.Visible, self, el, false)
    end
    local donor = self.donors[art]
    if donor.refused then return end
    donor.refused = true
    lose(self, art, why)
end

-- The game refused to put an item's picture, or the circle that cuts it: no more of them on this screen. `el`: the
-- element, when there is one.
local function refuse_items(self, why, el)
    self.no_items = true
    if el ~= nil then pcall(SET.Visible, self, el, false) end
    add_lost(self, "item", why)
end

function Host:set(el, name, a, b)
    if el.circle or name == "ItemIcon" then
        local ok, err = pcall(SET[name], self, el, a, b)
        if not ok then refuse_items(self, err, el) end
        return
    end
    if el.look == nil then return SET[name](self, el, a, b) end
    if el.refused then return end
    local ok, err = pcall(SET[name], self, el, a, b)
    if not ok then refuse(self, el.look, err, el) end
end

function Host:has(kind, art)
    if kind == "Texture" then return self.sheets[art] == true end
    if kind == "Mask" then
        return self.sheets[art] == true and self.m["via.gui.Rect"].set_MaskType ~= nil
            and self.m["via.gui.Texture"].set_MaskType ~= nil
    end
    if kind == "Wedge" then
        return self.sheets.item == true and not self.no_items and self.float2_v ~= nil and self.whole_wedge
    end
    if kind == "Copy" then
        local donor = self.donors[art]
        return donor ~= nil and donor.state == "done"
    end
    return true
end

-- What was there is not any more: it is waited for again, as in an opening.
local function wait_again(self, kind, art)
    local at = self.age + RETRY_EVERY
    self.give_up = self.age + OPEN_LIMIT
    if kind == "Texture" then
        self.sheets[art], self.sheet_at[art] = nil, at
    else
        self.donors[art].state, self.donors[art].at = "waiting", at
    end
end

-- Gives an element the look of `from`, an element on a donor's screen.
local function copy_look(self, el, from)
    el.m.copyProperties:call(from, el.obj)     -- from the receiver into the argument
    SET.ControlPoint(self, el, 0)
    SET.Rotation(self, el, 0)
    SET.Visible(self, el, true)
end

function Host:add(kind, art, parent)
    if not self:has(kind, art) then return nil end
    -- what the element is to show, taken anew each time and before anything is on the screen
    local from
    if kind == "Texture" or kind == "Copy" then
        from = Safe.try(kind == "Texture" and sheet_holder or find_look, self, art)
        if from == nil then return wait_again(self, kind, art) end
    end
    if kind == "Copy" then
        local made, el = pcall(make, self, Skin.DONORS[art].kind, parent)
        if not made then return refuse(self, art, el) end
        el.look = art
        self.donors[art].lent = true               -- its object holds what the element shows from now on
        local ok, err = pcall(copy_look, self, el, from)
        if not ok then return refuse(self, art, err, el) end
        return el
    end
    if kind == "Circle" then
        local made, el = pcall(make, self, kind, parent)
        if not made then return refuse_items(self, el) end
        el.circle = true
        return el
    end
    local el = make(self, kind, parent)
    if kind == "Texture" then
        write(el, "set_UVSequence", from)
    elseif kind == "Text" then
        write(el, "set_FontSlot", 0)               -- the game's main face
        SET.Tags(self, el, false)                  -- a "<" in a name is a letter
    end
    return el
end

function Host:show(on)
    if self.go == nil or self.shown == on then return end
    self.m["via.GameObject"].set_DrawSelf:call(self.go.it, on)
    self.shown = on
end

function Host:hide()
    if self.go == nil then return end
    pcall(function()
        if valid(self, self.go.it) then self.m["via.GameObject"].set_DrawSelf:call(self.go.it, false) end
    end)
    self.shown = false
end

-- Everything made on the screen is gone or not to be touched any more; the pictures loaded stay loaded.
local function forget(self)
    self.go, self.gui, self.view, self.ruler, self.shown, self.seen = nil, nil, nil, nil, false, nil
    self.donors = {}
    self.used, self.elements, self.limit = 0, 0, nil
    self.generation = self.generation + 1
end

local function destroy(self)
    local sure = self.go == nil or remove(self, self.go.it)
    for _, donor in pairs(self.donors) do
        if donor.go ~= nil and not remove(self, donor.go.it) then sure = false end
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
        local object = self.m["via.GameObject"]
        local left = {}
        for _, gui in ipairs(elements_of(scene:call("findComponents(System.Type)", sdk.typeof("via.gui.GUI")))) do
            -- one the game is destroying is still listed and must not be asked for its GameObject
            local go = gui and Safe.game_object(gui) or nil
            if go ~= nil and Safe.call(go, "get_Name") == Skin.OBJECT_NAME then left[#left + 1] = go end
        end
        for _, go in ipairs(left) do
            pcall(set_drawn, object, go, false)
            pcall(destroy_object, object, go)
        end
    end)
end

-- Opening -------------------------------------------------------------------------------------------

-- From now on what is not there is tried often for OPEN_LIMIT s, and after that what is lost LATER_TRIES times more.
local function try_often(self)
    self.give_up = self.age + OPEN_LIMIT
    self.later_at, self.tries = self.give_up + LATER_EVERY, LATER_TRIES
end

-- `wait`: seconds until anything is made. `waited` counts the seconds with a scene since now, `age` the ones since
-- `wait` was over, also when it is ready.
local function begin_opening(self, wait)
    local now = self.clock()
    self.state, self.error, self.phase, self.why = "opening", nil, "objects", nil
    self.waited, self.age, self.last, self.timed_out = 0, 0, nil, false
    self.look_again, self.face_at, self.measure_at = false, 0, 0
    try_often(self)
    self.sweep_at, self.open_at, self.swept = now + math.min(wait, REOPEN_AFTER), now + wait, false
    self.lost, self.reasons, self.limit, self.sheet_at, self.no_items = {}, {}, nil, {}, nil
    for name, there in pairs(self.sheets) do
        if not there then self.sheets[name] = nil end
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

-- Waits anew for what is lost; in self.lost it stays till it is found. A donor gets another object, unless its own is
-- to be `kept` and is ready by now; one whose look is on the mod's elements keeps it always (they show what it holds).
-- One whose look the game refused is not waited for.
local function wait_for_lost(self, kept)
    for name, donor in pairs(self.donors) do
        if donor.state == "lost" and not donor.refused then
            if donor.lent or (kept and donor.gui ~= nil and valid(self, donor.go.it)
                    and Safe.try(is_ready, self, donor)) then
                donor.state, donor.at = "waiting", self.age + RETRY_EVERY
            else
                renew(self, name)
            end
        end
    end
    for name, there in pairs(self.sheets) do
        if not there then self.sheets[name] = nil end
    end
end

-- What was lost before a scene change may be there now (a screen of the world is not at the title), and the font may
-- have another face.
local function look_again(self)
    self.look_again, self.face_at = false, self.age
    try_often(self)
    wait_for_lost(self, false)
end

-- What is lost may still come without a scene change: a try at each now and then, over before the next one.
local function try_lost(self)
    if #self.lost == 0 or self.tries == 0 or self.age <= self.give_up or self.age < self.later_at then return end
    self.later_at, self.tries = self.age + LATER_EVERY, self.tries - 1
    wait_for_lost(self, true)
end

function Host:scene_changed()
    self.reopened = {}
    self.look_again = true                          -- by the next step that is ready
    if self.state == "failed" and self.timed_out then self:start() end
end

function Host:display(w, h)
    if type(w) ~= "number" or type(h) ~= "number" or not (w > 0 and h > 0) then return end
    if self.w == w and self.h == h then return end
    if self.w ~= nil then self.epoch = self.epoch + 1 end
    self.w, self.h, self.resized = w, h, true
end

-- Every screen the game draws has its view in the GUI's buffer. The game's menus cover one that has not, whatever its
-- segment.
local function over_menus(self)
    local method = self.m["via.gui.View"].set_GUIBuffer
    if method == nil then return add_lost(self, "GUIBuffer", "no method") end
    local ok, err = pcall(function() method:call(self.view.it, true) end)
    if not ok then add_lost(self, "GUIBuffer", err) end
end

local function fit_display(self)
    if not self.resized then return end
    self.m["via.gui.View"].set_ScreenSize:call(self.view.it, size(self, self.w, self.h))
    self.resized = false
end

-- What the opening does next, one step a tick. A step that finds something not there yet gives what it is, and is done
-- again in the next tick.
local PHASES = {
    objects = function(self)
        local opened, why = open_screen(self)
        if not opened then return "the game has no " .. Skin.SCREEN .. " (" .. why .. ")" end
        if next(self.donors) == nil then open_donors(self) end -- they are there when the screen is another one (view)
        self.phase = "view"
    end,
    view = function(self)
        if self.h == nil then return "the display's size is not known" end
        if not is_ready(self, self) then
            if self.ruler == nil and not is_new(self, self) then
                remove(self, self.go.it)
                self.go, self.gui, self.phase = nil, nil, "objects"   -- another one, by the next tick
            end
            return "the screen is not ready"
        end
        self.view = Safe.hold(self.m["via.gui.GUI"].get_View:call(self.gui.it))
        if self.ruler == nil then
            over_menus(self)
            self.resized = true
            fit_display(self)
            self.ruler = self:add("Text")
            SET.Visible(self, self.ruler, false)
            SET.FontSize(self, self.ruler, RULER_PX)
            self.ruler_raster = Skin.raster("menu", RULER_PX, self.h)
            SET.Raster(self, self.ruler, self.ruler_raster)
            SET.Region(self, self.ruler, 1600, RULER_PX * 1.6)
        end
        if not measure_pair(self) then return "the game does not measure texts" end
        measure_face(self)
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
    if valid(self, of.go.it) then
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
        if (donor.lent or donor.state ~= "lost") and taken(self, donor) then return true end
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
    if current_scene() == nil then
        self.last = nil                             -- no scene (a start, a load): this time does not count
        return
    end
    local now = self.clock()
    local dt = tick_time(self, now)
    if self.state == "ready" then
        self.age = self.age + dt
        fit_display(self)
        if self.look_again then look_again(self) end
        try_lost(self)
        poll_donors(self)
        load_sheets(self)
        keep_widths(self)
        return
    end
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
