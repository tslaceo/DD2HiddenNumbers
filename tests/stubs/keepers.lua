-- What the mod keeps of the things REFramework gives (objects, methods, types), watched as Lua's generational collector
-- sees it.
--
-- REFramework gives a thing by a wrapper and has a weak cache of the wrappers there are. Builds of it from before
-- 2026-11-21 change the colour of one they give again from the cache, and Lua's write barrier does not see such a one:
-- put straight into a table or an upvalue that was there before it, it is freed while it is still held, and the next
-- use of it crashes the game. A table made after the wrapper was got, with the wrapper put in while that table is new,
-- holds it, and may be put anywhere (Safe.hold, game/safe.lua). Whether a wrapper comes from the cache is not the
-- mod's to know: any script of the player's may have asked for the same thing. So here every wrapper counts as given
-- again.
--
--   local K = require("stubs/keepers").new(R, { name = root })   roots: tables and functions that live on; what they
--                       reach (table entries, keys, metatables, the upvalues of the mod's own functions) is watched,
--                       but for the globals. nil: Keepers.mod()
--   Keepers.mod(more) -> roots   the modules of the mod loaded now and what it keeps in the globals DD2DM and
--                       DD2DM_HOOKS; more: { name = root } besides, such as the callbacks it registered
--   K.collect() -> { string }   one collection: every place where a wrapper that is not old yet was put, since the
--                       last one, straight into a table or an upvalue that was there at the last one ("gauges.boss
--                       .base"); the ones told once are not told again
--   K.held() -> n, { string }   the wrappers held now, and where
-- A wrapper is what R.is_wrapper says; what is inside one is the game's.
local M = {}

local OLD = 2                -- collections lived through after which the collector takes a thing for old
local MINE = "DD2DamageMeter" -- in the source of every function of the mod's

function M.mod(more)
    local roots = {}
    for name, module in pairs(package.loaded) do
        local short = name:match("^DD2DamageMeter/(.+)$")
        if short and (type(module) == "table" or type(module) == "function") then roots[short] = module end
    end
    roots.DD2DM, roots.DD2DM_HOOKS = rawget(_G, "DD2DM"), rawget(_G, "DD2DM_HOOKS")
    for name, root in pairs(more or {}) do roots[name] = root end
    return roots
end

local function label(key)
    if type(key) == "string" and key:find("^[%a_][%w_]*$") then return "." .. key end
    if type(key) == "table" or type(key) == "function" then return "[a " .. type(key) .. "]" end
    return "[" .. tostring(key) .. "]"
end

-- Every table and upvalue the roots reach: node -> { by = the node it was met from, name }, and what each holds
-- itself: holds[node] = { [wrapper] = the name of the place }. An upvalue is one node, whoever shares it.
local function walk(R, roots)
    local nodes, holds, queue = {}, {}, {}
    local function meet(value, by, name)
        local kind = type(value)
        if kind == "nil" or kind == "string" or kind == "number" or kind == "boolean" then return end
        if R.is_wrapper(value) then
            if by ~= nil then
                local held = holds[by] or {}
                holds[by] = held
                held[value] = held[value] or name
            end
            return
        end
        if (kind == "table" or kind == "function") and value ~= _G and nodes[value] == nil then
            nodes[value] = { by = by, name = name }
            queue[#queue + 1] = value
        end
    end
    for name, root in pairs(roots) do meet(root, nil, name) end
    local at = 0
    while at < #queue do
        at = at + 1
        local value = queue[at]
        if type(value) == "table" then
            for k, v in next, value do
                meet(k, value, " key")
                meet(v, value, label(k))
            end
            meet(debug.getmetatable(value), value, " metatable")
        elseif debug.getinfo(value, "S").source:find(MINE, 1, true) then
            for i = 1, 255 do
                local name, v = debug.getupvalue(value, i)
                if name == nil then break end
                local id = debug.upvalueid(value, i)
                if nodes[id] == nil and v ~= _G then
                    nodes[id] = { by = value, name = "." .. name, upvalue = true }
                    meet(v, id, "")
                end
            end
        end
    end
    return nodes, holds
end

local function path(nodes, node, last)
    local parts = { last }
    while node ~= nil do
        local n = nodes[node]
        if n == nil then break end
        table.insert(parts, 1, n.name)
        node = n.by
    end
    return table.concat(parts)
end

function M.new(R, roots)
    local ages, had = {}, {}     -- as of the last collection: node or wrapper -> collections lived through; holds
    local K = {}

    function K.collect()
        local nodes, holds = walk(R, roots or M.mod())
        local found, now = {}, {}
        for node, held in pairs(holds) do
            for wrapper, name in pairs(held) do
                local before = had[node] and had[node][wrapper]
                if ages[node] ~= nil and before == nil and (ages[wrapper] or 0) < OLD then
                    found[#found + 1] = path(nodes, node, name)
                end
                now[wrapper] = (ages[wrapper] or 0) + 1
            end
        end
        for node in pairs(nodes) do now[node] = (ages[node] or 0) + 1 end
        ages, had = now, holds
        table.sort(found)
        return found
    end

    function K.held()
        local nodes, holds = walk(R, roots or M.mod())
        local list = {}
        for node, held in pairs(holds) do
            for _, name in pairs(held) do list[#list + 1] = path(nodes, node, name) end
        end
        table.sort(list)
        return #list, list
    end

    return K
end

return M
