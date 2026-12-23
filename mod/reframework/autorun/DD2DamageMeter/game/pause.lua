-- Who holds the game paused: a menu of the game (the pause menu, the map and the others), the mod itself while one of
-- its windows is open (game/hold.lua), or both. Read-only, under Safe, from app.PauseManager.
--
--   Pause.look(o) -> others, ours, records    others: the game is paused by somebody else than the mod, which is what
--     "paused in a menu" means everywhere in the mod; ours: a pause in the mod's name is there. Both are true only when
--     the game says so: whatever cannot be read (no manager, a lookup or a call that raises, an answer that is not a
--     boolean) is false. records: how many records but the mod's own hold a pause; nil when they were not read.
--     o, what the mod knows of its own pause (nil: it has none):
--       before     how many records held a pause as the mod took its own, when the game did not count itself paused:
--                  they are nobody's pause, only more than those are
--       held       the mod holds one: when the game does not say whether it is there, it is taken to be
--       settling   it was asked for or given back a moment ago, so that the game may count itself paused while the
--                  record of it is not there yet or already empty: others is then only what has a record of its own
--   Pause.paused() -> boolean   others alone
--   Pause.records(manager) -> n | nil    how many of the manager's records hold a pause now; nil: not readable
--   Pause.OWNER, Pause.KIND     the name and the kind (InGame) of the mod's pause. The game's own pause menu has the
--     same kind under another name: the kind alone tells nothing.
--   Pause.HELD                  the method that tells whether a kind is held by a name
--
-- The manager is looked up by name at each read and never kept: a scene change can destroy it between two frames, and a
-- game method called on a destroyed object can fault inside the game. A read is that lookup and one game call while
-- nobody holds the game, one more in a menu, and the list of the records (a handful) while the mod does.
local Safe = require("DD2DamageMeter/game/safe")

local Pause = { OWNER = "HiddenNumbers", KIND = 5, HELD = "isPaused(app.PauseManager.PauseType, System.String)" }

local MANAGER, ANY = "app.PauseManager", "isPausedAny"
local COUNT = "<CallCount>k__BackingField"
local MOST_RECORDS = 64

function Pause.records(manager)
    local list = Safe.field(manager, "PauseInfoList")
    local n = Safe.call(list, "get_Count")
    if math.type(n) ~= "integer" then return nil end
    local held = 0
    for i = 0, math.min(n, MOST_RECORDS) - 1 do
        local count = Safe.field(Safe.call(list, "get_Item", i), COUNT)
        if type(count) == "number" and count > 0 then held = held + 1 end
    end
    return held
end

function Pause.look(o)
    local manager = Safe.singleton(MANAGER)
    if manager == nil or Safe.call(manager, ANY) ~= true then return false, false end
    local ours = Safe.call(manager, Pause.HELD, Pause.KIND, Pause.OWNER)
    if type(ours) ~= "boolean" then ours = o ~= nil and o.held == true end
    if not ours and not (o and o.settling) then return true, false end
    local records = Pause.records(manager)
    if records == nil then return false, ours end
    if ours then records = math.max(0, records - 1) end
    return records > (o and o.before or 0), ours, records
end

function Pause.paused()
    return (Pause.look())
end

return Pause
