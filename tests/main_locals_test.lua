-- The entry file's main chunk against Lua's limit of 200 local variables active at once in one function: each
-- top-level `local` of DD2DamageMeter.lua keeps its place to the end of the chunk, and with one too many the file does
-- not load at all. This fails past LIMIT, well before that wall; new code then goes into a part under main/.
--
-- How they are counted: the entry file runs on the stubs (as tests/main_test.lua loads it) under a return hook, and
-- when its main chunk returns, the locals active there (debug.getlocal at that level; the named ones, not the stack
-- slots Lua calls "(temporary)") are exactly its top-level ones: a do block's and a loop's are out of scope by then.
-- When luac runs, its listing (luac -l -l) gives the count as well: the main function's locals whose scope ends where
-- the chunk ends (endpc = its number of instructions + 1); the two must agree. Without luac that check is skipped,
-- with a line that says so.
package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq = T.test, T.eq
local R = require("stubs/reframework")
local ui = require("stubs/ui")

local ENTRY = "mod/reframework/autorun/DD2DamageMeter.lua"
local LIMIT = 160
local popen = io.popen -- taken before the stubs put their in-memory io in place of Lua's

-- The names of the locals active when the entry file's main chunk returns, in their order; a new Lua state of the
-- mod's (no module of it loaded, none of its globals) and no game types, as main_test.lua's "no game types" load.
local function top_level_locals()
    for name in pairs(package.loaded) do
        if name:find("^DD2DamageMeter/") then package.loaded[name] = nil end
    end
    DD2DM, DD2DM_HOOKS = nil, nil
    R.new({ io = true })
    ui.install()
    DD2DM = { clock = function() return 100 end }
    local chunk = assert(loadfile(ENTRY))
    local names = nil
    debug.sethook(function()
        if names ~= nil then return end
        local info = debug.getinfo(2, "f")
        if info == nil or info.func ~= chunk then return end
        names = {}
        local i = 1
        while true do
            local name = debug.getlocal(2, i)
            if name == nil or name:sub(1, 1) == "(" then break end
            names[i] = name
            i = i + 1
        end
    end, "r")
    local ok, err = pcall(chunk)
    debug.sethook()
    assert(ok, err)
    assert(names ~= nil, "the main chunk's return was not seen")
    return names
end

-- From luac's listing: the main function's locals whose scope ends at the end of the chunk; nil and why when luac does
-- not run or its listing is not as expected.
local function luac_count()
    local ok, p = pcall(popen, 'luac -l -l -p "' .. ENTRY .. '" 2>&1')
    if not ok or p == nil then return nil, "io.popen is not available" end
    local out = p:read("a") or ""
    p:close()
    local instructions = out:match("\nmain <[^\n]-> %((%d+) instructions")
    if instructions == nil then return nil, "luac gave no listing (" .. (out:match("[^\n]+") or "no output") .. ")" end
    local section = out:match("\nlocals %(%d+%) for [^\n]*\n(.-)\nupvalues")
    if section == nil then return nil, "no locals section in luac's listing" end
    local ends, n = tostring(tonumber(instructions) + 1), 0
    for line in (section .. "\n"):gmatch("([^\n]*)\n") do
        local endpc = line:match("^\t%d+\t.-\t%d+\t(%d+)$")
        if endpc == nil then return nil, "an unexpected line in luac's listing: " .. line end
        if endpc == ends then n = n + 1 end
    end
    return n
end

local names = top_level_locals()
print(string.format("main chunk: %d top-level locals (at most %d here, 200 for Lua)", #names, LIMIT))

test("the entry file's main chunk keeps its top-level locals at " .. LIMIT .. " or fewer", function()
    if #names > LIMIT then
        error(string.format("%d top-level locals, more than %d: move a group of them into a part under main/ (the last "
            .. "ones: %s)", #names, LIMIT, table.concat(names, ", ", math.max(1, #names - 9))))
    end
end)

test("the count is of the main chunk's own locals: its first ones, and none of a do block or loop", function()
    eq(names[1], "VERSION", "the first top-level local")
    for _, name in ipairs(names) do
        eq(name ~= "_" and name ~= "key" and name ~= "k" and name ~= "v", true, "a loop's variable counted: " .. name)
    end
end)

local n, why = luac_count()
if n == nil then
    print("SKIP the count checked against luac's listing: " .. why)
else
    test("luac's listing gives the same count", function()
        eq(n, #names, "top-level locals by luac -l -l")
    end)
end

T.finish()
