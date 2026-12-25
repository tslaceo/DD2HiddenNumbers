package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

-- What is there only while the scripts are loaded: REFramework has its autorun folder in package.path as it runs a
-- script and takes it out again after it, so a file of the mod that is asked for later, from a frame or a hook, is not
-- found. Hence the entry file has to load all of them, and what it draws must do without looking for one.
local T = require("testlib")
local test, eq = T.test, T.eq
local popen = io.popen -- taken before the stubs put their in-memory io in place of Lua's
local Run = require("running_mod")

local FOLDER = "mod/reframework/autorun/"
local F, BACK, DEL, F7, F8 = 0x46, 0x08, 0x2E, 0x76, 0x77

-- The mod's files under its folder, by the names they are required by.
local function files()
    local list = {}
    local p = assert(popen('find ' .. FOLDER .. 'DD2DamageMeter -name "*.lua"'))
    for path in p:lines() do list[#list + 1] = path:match("^" .. FOLDER .. "(.+)%.lua$") end
    p:close()
    table.sort(list)
    return list
end

-- The names of the mod's modules in package.loaded, as a set.
local function loaded()
    local set = {}
    for name in pairs(package.loaded) do
        if name:find("^DD2DamageMeter/") then set[name] = true end
    end
    return set
end

test("the entry file loads every file of the mod: nothing is left to be looked for later", function()
    eq(next(loaded()), nil, "loaded before it, by the test")
    Run.R.new({ io = true })
    Run.ui.install()
    DD2DM = { clock = function() return 100 end }
    dofile(FOLDER .. "DD2DamageMeter.lua")
    local all, there, missing = files(), loaded(), {}
    eq(#all > 0, true, "find lists the mod's files")
    for _, name in ipairs(all) do
        if not there[name] then missing[#missing + 1] = name end
    end
    eq(table.concat(missing, " "), "", "not loaded")
end)

test("the journal and the settings draw where no file is found any more", function()
    local W = Run.world()
    Run.frames(3)
    Run.fight(1)
    W.careless = true -- so that an error is told as it is, not by what it left behind
    local function there(vk, at, text)
        Run.press(vk)
        Run.frames(60)
        eq(Run.errors(), "0 nil", at); eq(Run.at(), at); eq(Run.phase(), "open", at)
        eq(Run.has(text), true, at .. " has " .. text)
    end
    local path, cpath = package.path, package.cpath
    package.path, package.cpath = "", ""
    local ok, err = pcall(function()
        eq(pcall(require, "stubs/keepers"), false, "a file that is there is found")
        there(F7, "journal 2 fight 1", "Goblin 1")
        there(F, "journal 3 fight 1 enemies 1", "Skills")
        there(F8, "settings 2 general", "Language")
        there(DEL, "settings 2 general, reset? no", "This will restore all settings to their defaults")
        there(BACK, "settings 2 general", "Language")
        there(F, "settings 3 general language", "Language")
    end)
    package.path, package.cpath = path, cpath
    if not ok then error(err, 0) end
end)

T.finish()
