package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

-- settings.json in the running mod (main/settings_json.lua): a file that is there but cannot be read, as one with a
-- comma too few after a hand has been in it, is kept aside before the mod writes its own over it. How such a file is
-- copied (the modes, a sandbox that refuses them) is the history's too: main_test.lua.
local T = require("testlib")
local test, eq = T.test, T.eq
local json_decode = require("json_decode")
local Run = require("running_mod")
local R = Run.R

local FILE, COPY = "DD2DamageMeter/settings.json", "DD2DamageMeter/settings.unreadable.json"
local BROKEN = '{\r\n  "language": "ru"\r\n  "opacity": 0.5,\r\n  "window_x": 900\r\n}'
local DISPLAYS = { { 1920, 1080 }, { 2560, 1440 }, { 3440, 1440 }, { 3840, 2160 }, { 1280, 720 } }

-- The settings' file as it is on the disk: its bytes for io.open, and what REFramework's reader gives for them: nothing
-- for a text that is not JSON.
local function on_disk(text)
    R.files[FILE] = text
    local ok, decoded = pcall(json_decode, text or "")
    R.json_files[FILE] = ok and decoded or nil
end

-- The mod started with that file. o: as Run.world's, and before(): the last thing before the mod is loaded.
local function start(text, o)
    o = o or {}
    local before = o.before
    o.before = function(W)
        on_disk(text)
        if before then before(W) end
    end
    return Run.world(o)
end

local function told(part)
    local n = 0
    for _, line in ipairs(R.logs) do
        if line:find(part, 1, true) then n = n + 1 end
    end
    return n
end

test("a settings.json that cannot be read is kept as settings.unreadable.json before it is written over", function()
    for _, d in ipairs(DISPLAYS) do
        local what = d[1] .. " x " .. d[2]
        local write = nil
        local W = start(BROKEN, { display = d, before = function()
            local dump = json.dump_file
            json.dump_file = function(path, ...)
                if path == FILE then write = write or R.files[COPY] or "no copy" end
                return dump(path, ...)
            end
        end })
        eq(R.files[COPY], BROKEN, what .. ": every byte of it")
        eq(W.v.opacity, require("DD2DamageMeter/settings").DEFAULTS.opacity, what .. ": the settings are new ones")
        Run.frames(5)
        eq(write, nil, what .. ": nothing of a new install has to be saved")
        W.S.settings:set("opacity", 0.3)
        Run.press(0x77)
        Run.until_phase("open")
        Run.leave()
        Run.until_phase("closed")
        Run.frames(2)
        eq(R.json_files[FILE].opacity, 0.3, what .. ": and it is saved again")
        eq(write, BROKEN, what .. ": the copy was there before the first write")
        eq(R.files[COPY], BROKEN, what)
        eq(told("[DD2DamageMeter] settings.json could not be read"), 1, what .. ": said once")
        eq(told("kept as settings.unreadable.json"), 1, what)
        eq(Run.errors(), "0 nil", what)
        Run.reload()
        Run.frames(2)
        eq(told("settings.json"), 1, what .. ": not again when the script is loaded again")
    end
end)

test("whatever is no table of settings is kept, in place of an older copy", function()
    for _, text in ipairs({ "42", '"settings"', "true", "null", "{", "\0\0\0\0", " " }) do
        start(text, { before = function() R.files[COPY] = "an older copy" end })
        eq(R.files[COPY], text, text)
        eq(told("settings.json could not be read"), 1, text)
    end
    start(BROKEN, { before = function()
        local load_file = json.load_file
        json.load_file = function(path)
            if path == FILE then error("not json") end
            return load_file(path)
        end
    end })
    eq(R.files[COPY], BROKEN, "a reader that raises")
end)

test("no file, an empty one, a good one: nothing is kept and nothing is said", function()
    for what, text in pairs({ none = false, empty = "", good = '{"opacity": 0.5}', bare = "{}", list = "[]" }) do
        local W = start(text or nil, { display = { 2560, 1440 } })
        Run.frames(5)
        eq(R.files[COPY], nil, what); eq(told("settings.json"), 0, what)
        eq(W.v.opacity, what == "good" and 0.5 or 0.78, what)
        eq(Run.errors(), "0 nil", what)
    end
end)

test("one that cannot be copied either is left as it is; the settings work for this session", function()
    for _, how in ipairs({ "the copy does not open", "its bytes are not given" }) do
        local W = start(BROKEN, { display = { 2560, 1440 }, before = function()
            local open = io.open
            io.open = function(path, mode)
                if path == COPY then return nil end
                if path == FILE and how == "its bytes are not given" then
                    return { read = function() return nil, "read failed", 5 end, close = function() return true end }
                end
                return open(path, mode)
            end
        end })
        Run.frames(5)
        W.S.settings:set("opacity", 0.3)
        Run.press(0x77)
        Run.until_phase("open")
        Run.leave()
        Run.until_phase("closed")
        Run.reload()
        Run.frames(5)
        eq(W.S.settings.values.opacity, 0.3, how)
        eq(R.files[FILE], BROKEN, how); eq(R.json_files[FILE], nil, how .. ": not written")
        eq(told("settings.json could not be read nor copied to settings.unreadable.json"), 1, how .. ": said once")
        eq(Run.errors(), "0 nil", how)
    end
end)

T.finish()
