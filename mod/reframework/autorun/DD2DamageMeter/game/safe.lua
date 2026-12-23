-- Game calls that never raise: every helper gives nil when the object, the method or the type is
-- missing or the call fails (each call runs under pcall).
-- The mod only asks the game. The one thing it sets is what its open windows hold, the pause and the hidden HUD
-- (game/hold.lua, through Safe.done); the game's GUI is written by native/ alone.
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
local function s_singleton(name) return sdk.get_managed_singleton(name) end
local function s_type(name) return sdk.find_type_definition(name) end
local function s_native(name, method)
    local obj = sdk.get_native_singleton(name)
    if obj == nil then return nil end
    return sdk.call_native_func(obj, sdk.find_type_definition(name), method)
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

function Safe.type(name)
    return Safe.try(s_type, name)
end

-- The method `type:get_method(sig)`, nil when the type or the method is missing; `sig` needs ", " between parameter
-- types (or is the bare name).
function Safe.method(type_name, sig)
    local td = Safe.type(type_name)
    if td == nil then return nil end
    return Safe.try(t_method, td, sig)
end

-- A static method called as `type:get_method(sig):call(nil, ...)`; `sig` needs ", " between parameter types.
function Safe.static(type_name, sig, ...)
    local method = Safe.method(type_name, sig)
    if method == nil then return nil end
    return Safe.try(m_static, method, ...)
end

-- via.GameObject's get_Valid, looked up the first time Safe.valid needs it: the method, false when the game has none.
local get_valid = nil
local function m_valid(method, go) return method:call(go) end

-- Whether a GameObject kept from an earlier frame is still there, asked before anything else is read on it (the game
-- logs an "Internal game exception" for a method called on one it destroyed; get_Valid is how other DD2 mods ask):
-- false when get_Valid gives false; true when it gives anything else, and when the game has no get_Valid (the caller
-- reads the object as it would without asking); nil when the call raises or `go` is nil. One call a GameObject.
function Safe.valid(go)
    if go == nil then return nil end
    if get_valid == nil then get_valid = Safe.method("via.GameObject", "get_Valid") or false end
    if not get_valid then return true end
    local ok, v = pcall(m_valid, get_valid, go)
    if not ok then return nil end
    return v ~= false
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
