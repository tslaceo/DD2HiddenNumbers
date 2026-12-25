-- settings.json, a part of the entry file (DD2DamageMeter.lua): the store that settings.lua reads and writes. A file
-- that is there but gives no settings is kept aside as it is, as settings.unreadable.json, before anything is written
-- over it (main/unreadable.lua): the README sends the player into this file by hand, and one comma too few would cost
-- him all he had set. When it cannot be copied either it is not written in this Lua state: it stays as it is, and what
-- is set lasts for this session.
--
--   SettingsJson.store(data) -> { read, write }   for Settings.load. data: the entry file's data folder, relative to
--                       reframework/data. Keep it as long as the settings: it knows whether the file may be written
local Unreadable = require("DD2DamageMeter/main/unreadable")

local SettingsJson = {}

function SettingsJson.store(data)
    local file, copy, locked = data .. "settings.json", data .. "settings.unreadable.json", false
    -- debug.log is off then, like every other setting a new one: REFramework's log alone says it
    local function keep_unreadable()
        local bytes, lost = Unreadable.keep(file, copy)
        if bytes then
            Unreadable.tell(string.format("settings.json could not be read (%d bytes): kept as "
                .. "settings.unreadable.json, the settings start anew", bytes))
        elseif lost then
            locked = true
            Unreadable.tell("settings.json could not be read nor copied to settings.unreadable.json: it is left as it "
                .. "is and not written in this game session (mend it, or move or delete it to start a new one)")
        end
    end
    return {
        read = function()
            local ok, saved = pcall(json.load_file, file)
            if ok and type(saved) == "table" then return saved end
            keep_unreadable()
            return nil
        end,
        write = function(values)
            if locked then return end
            if json.dump_file(file, values) == false then error("json.dump_file failed") end
        end,
    }
end

return SettingsJson
