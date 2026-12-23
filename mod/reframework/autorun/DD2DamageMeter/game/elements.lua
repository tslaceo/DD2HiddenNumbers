-- The elements of the game's own GUI screens (via.gui): found by their names, and where they are and whether they are
-- shown, as the screens the hidden stats stand on are read (game/hidden_screens.lua, game/camp_screen.lua). Read-only,
-- every call under Safe; nil for a nil element. What is found is for the frame it is asked in, or to be kept the way
-- game/safe.lua says; places and sizes are in GUI space (1920 x 1080).
--
--   Elements.child(el, name) -> element | nil    the direct child called `name`, among the first MAX_CHILDREN
--   Elements.path(el, names) -> element | nil    down from `el`, each name a direct child of the one before
--   Elements.position(el) -> x, y | nil, nil     its global position; nil, nil when it is not two finite numbers
--   Elements.size(el) -> w | nil, h | nil        its get_Size(), each nil unless a finite number above 0
--   Elements.turn(el) -> degrees | nil           how far it is turned
--   Elements.shown(el) -> boolean                get_ActualVisible(), else get_Visible(), not false; one that cannot be
--                                                read counts as shown (a missing method must not hide the mod's part)
--   Elements.MAX_CHILDREN                        an element's children looked at for one name
local Safe = require("DD2DamageMeter/game/safe")

local Elements = {}

local MAX_CHILDREN = 64
Elements.MAX_CHILDREN = MAX_CHILDREN

local function finite(v)
    return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
end

function Elements.child(el, name)
    local c = Safe.call(el, "get_Child")
    for _ = 1, MAX_CHILDREN do
        if c == nil then return nil end
        if Safe.call(c, "get_Name") == name then return c end
        c = Safe.call(c, "get_Next")
    end
    return nil
end

function Elements.path(el, names)
    for _, name in ipairs(names) do
        if el == nil then return nil end
        el = Elements.child(el, name)
    end
    return el
end

local function v_x(v) return v.x end
local function v_y(v) return v.y end
local function v_z(v) return v.z end
local function v_w(v) return v.w end
local function v_h(v) return v.h end

function Elements.position(el)
    local pos = Safe.call(el, "get_GlobalPosition")
    if pos == nil then return nil, nil end
    local x, y = Safe.try(v_x, pos), Safe.try(v_y, pos)
    if finite(x) and finite(y) then return x, y end
    return nil, nil
end

function Elements.size(el)
    local s = Safe.call(el, "get_Size")
    if s == nil then return nil, nil end
    local w, h = Safe.try(v_w, s), Safe.try(v_h, s)
    return (finite(w) and w > 0) and w or nil, (finite(h) and h > 0) and h or nil
end

function Elements.turn(el)
    local z = Safe.try(v_z, Safe.call(el, "get_Rotation"))
    return finite(z) and z or nil
end

function Elements.shown(el)
    local v = Safe.call(el, "get_ActualVisible")
    if v == nil then v = Safe.call(el, "get_Visible") end
    return v ~= false
end

return Elements
