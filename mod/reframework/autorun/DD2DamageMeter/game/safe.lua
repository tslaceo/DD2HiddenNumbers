-- Game calls that never raise: every helper gives nil when the object, the method or the type is
-- missing or the call fails (each call runs under pcall).
-- The mod only asks the game. What it sets it sets for its own screen: the pause, the hidden HUD, the hidden spoken
-- lines, the balloon and the prompt to talk that are not drawn while it is open (game/hold.lua), the game's mouse
-- pointer (game/mouse.lua), and the sounds it has the game play (game/sounds.lua). What is in the game's GUI is written
-- by native/ alone.
--
-- Keeping what the game gave. REFramework gives an object, a type or a method by a wrapper, and some builds of it give
-- one they still have in their cache in a state that Lua's garbage collector does not see: put straight into a table or
-- an upvalue that was there before it, it is freed while it is still held, and the next use of it crashes the game.
-- Whether it comes from the cache hangs on every script there is. A table made after the wrapper was got holds it, and
-- that table can be put anywhere. So what is kept longer than the call it was got in is kept either in a new table made
-- with it (local go = ...; bars[n] = { go = go }) or in a holder of its own (Safe.hold), and a method always comes
-- from Safe.method. The wrapper goes into a local first: { get() } makes the table before it calls.
local Safe = {}

function Safe.try(fn, ...)
    local ok, v = pcall(fn, ...)
    if ok then return v end
    return nil
end

local function m_call(obj, name, ...) return obj:call(name, ...) end
local function m_field(obj, name) return obj:get_field(name) end
local function m_addr(obj) return obj:get_address() end
local function m_elements(arr) return arr:get_elements() end
local function m_static(method, ...) return method:call(nil, ...) end
local function t_method(td, sig) return td:get_method(sig) end
local function t_field(td, name) return td:get_field(name) end
local function s_singleton(name) return sdk.get_managed_singleton(name) end
local function s_type(name) return sdk.find_type_definition(name) end
local function s_native(name, method)
    local obj = sdk.get_native_singleton(name)
    if obj == nil then return nil end
    return sdk.call_native_func(obj, Safe.type(name), method)
end

-- A new holder of `obj`: { it = obj }, to be kept anywhere and for as long as `obj` may be; nil for nil. A hot path
-- makes one only when it has another object to keep.
function Safe.hold(obj)
    if obj == nil then return nil end
    return { it = obj }
end

function Safe.call(obj, name, ...)
    if obj == nil then return nil end
    return Safe.try(m_call, obj, name, ...)
end

-- A call made for what it does, not for what it gives (nil either way): whether it was made and did not raise. An
-- object without such a method gives nil like any other call, so ask Safe.method first.
function Safe.done(obj, name, ...)
    if obj == nil then return false end
    return (pcall(m_call, obj, name, ...))
end

function Safe.field(obj, name)
    if obj == nil then return nil end
    return Safe.try(m_field, obj, name)
end

-- An enum value as an integer: a number, or the value__ of a boxed enum (the game gives either); nil for anything else.
function Safe.enum(v)
    if type(v) == "table" or type(v) == "userdata" then v = Safe.field(v, "value__") end
    if type(v) ~= "number" then return nil end
    return math.tointeger(v)
end

-- The object's address as an integer, nil when it has none.
function Safe.address(obj)
    if obj == nil then return nil end
    local addr = Safe.try(m_addr, obj)
    if type(addr) ~= "number" then return nil end
    return math.tointeger(addr) or addr
end

-- Name of the object's GameObject ("ch220003_00_15"), nil when empty or unreadable.
function Safe.go_name(obj)
    local go = Safe.call(obj, "get_GameObject")
    local name = Safe.call(go, "get_Name")
    if type(name) == "string" and name ~= "" then return name end
    return nil
end

function Safe.singleton(name)
    return Safe.try(s_singleton, name)
end

-- What a method without parameters of one of the engine's own singletons gives ("via.hid.GamePad", "get_MergedDevice").
function Safe.native(name, method)
    return Safe.try(s_native, name, method)
end

-- Each type and each method is asked of REFramework once; one it does not have is asked for again each time.
local types = {}     -- type name -> its holder
local methods = {}   -- type name -> signature -> Method

-- The type definition, for the call it is asked for in: ask again instead of keeping it.
function Safe.type(name)
    local known = types[name]
    if known ~= nil then return known.it end
    local td = Safe.try(s_type, name)
    if td ~= nil then types[name] = Safe.hold(td) end
    return td
end

-- A method in its holder: m:call(obj, ...) calls it, m.it is REFramework's own (for sdk.hook).
local Method = {}
Method.__index = Method
function Method:call(...) return self.it:call(...) end

-- The method `type:get_method(sig)`, nil when the type or the method is missing; `sig` needs ", " between parameter
-- types (or is the bare name). It can be kept anywhere, and each ask gives the same one.
function Safe.method(type_name, sig)
    local of_type = methods[type_name]
    local known = of_type and of_type[sig]
    if known ~= nil then return known end
    local td = Safe.type(type_name)
    if td == nil then return nil end
    local method = Safe.try(t_method, td, sig)
    if method == nil then return nil end
    known = setmetatable(Safe.hold(method), Method)
    if of_type == nil then
        of_type = {}
        methods[type_name] = of_type
    end
    of_type[sig] = known
    return known
end

-- A static method called as `type:get_method(sig):call(nil, ...)`; `sig` needs ", " between parameter types.
function Safe.static(type_name, sig, ...)
    local method = Safe.method(type_name, sig)
    if method == nil then return nil end
    return Safe.try(m_static, method, ...)
end

-- A field in its holder: f:get(obj) gives its value there and raises what that raises, f.it is REFramework's own.
local Member = {}
Member.__index = Member
function Member:get(obj) return self.it:get_data(obj) end

local members = {}   -- type name -> field name -> Member, false when the game has none

-- The field `name` of the type, for one that is read in every frame (Safe.field looks it up by its name at each read):
-- asked of REFramework once, found or not. nil when the type or the field is missing. It can be kept anywhere.
function Safe.member(type_name, name)
    local of_type = members[type_name]
    local known = of_type and of_type[name]
    if known == nil then
        local td = Safe.type(type_name)
        local field = td and Safe.try(t_field, td, name)
        known = field ~= nil and setmetatable(Safe.hold(field), Member) or false
        if of_type == nil then
            of_type = {}
            members[type_name] = of_type
        end
        of_type[name] = known
    end
    return known or nil
end

-- type name -> its get_Valid, false when the game has none; looked up the first time one of the type is asked.
local valids = {}
local function m_valid(method, obj) return method:call(obj) end

local function valid(type_name, obj)
    if obj == nil then return nil end
    local method = valids[type_name]
    if method == nil then
        method = Safe.method(type_name, "get_Valid") or false
        valids[type_name] = method
    end
    if not method then return true end
    local ok, v = pcall(m_valid, method, obj)
    if not ok then return nil end
    return v ~= false
end

-- Whether a GameObject kept from an earlier frame is still there, asked before anything else is read on it (the game
-- logs an "Internal game exception" for a method called on one it destroyed; get_Valid is how other DD2 mods ask):
-- false when get_Valid gives false; true when it gives anything else, and when the game has no get_Valid (the caller
-- reads the object as it would without asking); nil when the call raises or `go` is nil. One call a GameObject.
function Safe.valid(go)
    return valid("via.GameObject", go)
end

-- The GameObject of a component the scene lists; nil when the component's get_Valid (via.Component's) gives false or
-- raises. The scene still lists one the game is destroying, get_GameObject throws on it, and REFramework logs that even
-- though it is caught here.
function Safe.game_object(component)
    if not valid("via.Component", component) then return nil end
    return Safe.call(component, "get_GameObject")
end

-- Forgets the types, the methods and the fields (tests).
function Safe.reset()
    types, methods, members, valids = {}, {}, {}, {}
end

local function c_len(c) return #c end
local function c_at(c, i) return c[i] end

-- A container the game returned (td:get_fields(), arr:get_elements(): sol userdata, not a Lua table) as a plain Lua
-- sequence: anything with a length and 1-based indexes, else (no length, or 0) whatever ipairs walks. A null entry,
-- or one that cannot be read, is `false` so that positions hold. At most `max` items (all when nil); nothing for any
-- other value.
function Safe.items(c, max)
    local out = {}
    if c == nil then return out end
    max = max or math.huge
    local n = Safe.try(c_len, c)
    if math.type(n) == "integer" and n > 0 then
        for i = 1, math.min(n, max) do
            local v = Safe.try(c_at, c, i)
            if v == nil then v = false end
            out[i] = v
        end
        return out
    end
    pcall(function()
        for i, v in ipairs(c) do
            if i > max then break end
            out[i] = v
        end
    end)
    return out
end

local function t_name(obj) return obj:get_type_definition():get_full_name() end

-- Whether `obj` is one of the game's arrays (T[]): its type's full name ends in "[]" ("System.Single[]"), as the game
-- names them. False when the type cannot be read.
local function is_array(obj)
    local name = Safe.try(t_name, obj)
    return type(name) == "string" and name:sub(-2) == "[]"
end

-- Items of a List (get_Count, get_Item) or of a game array as a Lua sequence; a null entry is `false` so that positions
-- hold. At most `max` items. The game's arrays (T[]) answer get_Count but give nil from get_Item for every index
-- (checked live on 2026-11-06 on game/hidden_stats.lua's table arrays, and on 2026-11-30 on WeaponElementInfo[] and
-- Single[]), so when every entry asked comes back nil and the object is an array, its entries are what get_elements
-- gives; value-type entries come boxed, e.g. a System.Single. Only then is the type asked and get_elements called: a
-- List whose get_Item answers is read as it always was, and a List of null entries is never taken for an array. When
-- get_elements gives nothing, the null entries stay. Without an integer get_Count, what get_elements gives.
function Safe.list(list, max)
    if list == nil then return {} end
    max = max or 256
    local n = Safe.call(list, "get_Count")
    if math.type(n) == "integer" then
        local out, any = {}, false
        for i = 0, math.min(n, max) - 1 do
            local v = Safe.call(list, "get_Item", i)
            if v ~= nil then any = true end
            out[i + 1] = v or false
        end
        if any or #out == 0 or not is_array(list) then return out end
        local elements = Safe.items(Safe.try(m_elements, list), max)
        if #elements > 0 then return elements end
        return out
    end
    return Safe.items(Safe.try(m_elements, list), max)
end

return Safe
