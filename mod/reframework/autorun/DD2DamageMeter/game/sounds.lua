-- The sounds of the game's own menus for the mod's screen, as loud as the game has them and from the set the player
-- chose in it: they are played by the call its menus use.
--
--   Sounds.play(name)   "open", "enter", "move", "back", "stop" (nothing further that way) or "close". Only noted: of
--                       what is asked for between two calls of Sounds.flush the last is played, so one key that does
--                       two things sounds once
--   Sounds.flush()      plays it. From the game's own update (main/windows.lua), where its menus play theirs
--   Sounds.reset()      forgets the game's numbers and what was asked for (tests)
-- Never raises. A sound the game does not have is silence: its numbers are made from names as the game starts, so they
-- are read by those names, and asked for again at most MAX_TRIES times while one is missing.
local Safe = require("DD2DamageMeter/game/safe")

local Sounds = {}

local TYPE, PLAY = "app.GUIBase", "callSe(System.UInt32)"
local NUMBERS = "app.GUIBase.SeId"
local FIELDS = { open = "MenuOpen", enter = "Decide", move = "Cursor", back = "Cancel", stop = "Disable",
    close = "MenuClose" }
local MAX_TRIES = 3

local numbers, tries = {}, 0         -- field name -> the game's number
local asked = nil                    -- the name asked for last

function Sounds.reset()
    numbers, tries, asked = {}, 0, nil
end

function Sounds.play(name)
    if FIELDS[name] ~= nil then asked = name end
end

local function fields(td) return td:get_fields() end
local function name_of(field) return field:is_static() and field:get_name() or nil end
local function value_of(field) return field:get_data(nil) end

local function read()
    tries = tries + 1
    local td = Safe.type(NUMBERS)
    if td == nil then return end
    for _, field in ipairs(Safe.items(Safe.try(fields, td))) do
        local name = field and Safe.try(name_of, field) or nil
        if name ~= nil then
            local n = Safe.enum(Safe.try(value_of, field))
            if n ~= nil and n ~= 0 then numbers[name] = n end
        end
    end
end

function Sounds.flush()
    if asked == nil then return end
    local field = FIELDS[asked]
    asked = nil
    if numbers[field] == nil and tries < MAX_TRIES then read() end
    if numbers[field] ~= nil then Safe.static(TYPE, PLAY, numbers[field]) end
end

return Sounds
