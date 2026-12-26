-- How long what the game shows a sign for over the player's HP bar still works on him: his debilitations and the
-- enchantment on his weapon. Read-only: every game access under Safe, no hooks. Nothing of the game's is kept between
-- two reads, only numbers.
--
--   AilmentTime.read(t, character) -> { [sign] = { left, gone } } | nil
--     t: seconds; character() -> the player's app.Character.
--       sign: the number of the sign (app.GUIBase.ConditionIconRef.ConditionEnum, what gauges.icons gives as
--         `condition`);   left: the seconds left, above 0;   gone: the share of the whole time that has passed, 0..1 (1
--         excluded).
--     Only signs whose time the mod knows: SIGNS below, the game's own table of which status a sign is for
--     (ConditionIconRef.getStatusCondition, read from its code; not all of it seen in the game). The two poisons stand
--     behind one sign: of both the longer one. A status without an end, or one that cannot be read, has none; nil when
--     there is none at all.
--     The statuses are the player's get_StatusConditionCtrl() field StatusConditionInfoList, read as a boss's
--     (game/buildup.lua). Augments make some of them shorter or longer, and whether the game's whole time goes with
--     that is not known. So the whole time of one that is seen to begin (not in effect at the read before, a moment
--     ago) is what is left then, and so it is when there is more left than before: it was renewed. One first seen under
--     way has the game's whole time, or what is left when that is more.
--     Read at most every READ_EVERY seconds, the same table in between; another character is read as if for the first
--     time.
--   AilmentTime.reset()   forgets what was read (a new world; the setting off)
local Safe = require("DD2DamageMeter/game/safe")
local Buildup = require("DD2DamageMeter/game/buildup")

local AilmentTime = {}

local READ_EVERY = 0.1
local MOMENT = 1         -- seconds from one read to the next at most for a status to be seen to begin between them
local MAX_STATUSES = 32  -- entries of the list looked at
-- The status (app.StatusConditionDef.StatusConditionEnum) -> the sign it is shown by. The other signs are for things
-- that are no statuses, whose time the mod does not know.
local SIGNS = {
    [5] = 0, [6] = 1, [8] = 2, [9] = 3, -- caught fire, torched, frostbite, ice-bound
    [3] = 4, [1] = 5, [7] = 5, [2] = 6, -- unconscious, the poison and the virulent one, sleep
    [11] = 7, [12] = 8, [10] = 9, [4] = 10, -- silence, petrification, tarred, drenched
    [15] = 22, [16] = 23, [17] = 24, [25] = 28, -- the weapon's fire, ice, lightning and light
    [24] = 26, -- cold
}

local read_at, times     -- when it was read, and what the read gave
local of                 -- the address of the character it was read of
local known = {}         -- status -> { left, whole } of those in effect at the last read
local whole_read = false -- whether the last read could tell of every status whether it is in effect

function AilmentTime.reset()
    read_at, times, of, known, whole_read = nil, nil, nil, {}, false
end

-- The whole time of a status with `left` seconds, `was`: what is known of it from the read before.
local function whole_of(info, left, was, begins)
    if was ~= nil and left <= was.left then return was.whole end
    if was ~= nil or begins then return left end
    return math.max(left, Buildup.whole(info) or 0)
end

local function read(t, character)
    local list = Safe.field(Safe.call(character, "get_StatusConditionCtrl"), "StatusConditionInfoList")
    local infos = Safe.list(list, MAX_STATUSES)
    local begins = whole_read and read_at ~= nil and t >= read_at and t - read_at <= MOMENT
    local now, found = {}, nil
    whole_read = #infos > 0
    for _, info in ipairs(infos) do
        local id = info and Safe.enum(Safe.call(info, "get_StatusConditionId")) or nil
        local sign = id ~= nil and SIGNS[id] or nil
        if id == nil then
            whole_read = false
        elseif sign ~= nil then
            local left, active = Buildup.left(info)
            if active == nil then whole_read = false end
            if left ~= nil then
                local whole = whole_of(info, left, known[id], begins)
                now[id] = { left = left, whole = whole }
                found = found or {}
                local other = found[sign]
                if other == nil or left > other.left then
                    found[sign] = { left = left, gone = math.max(0, 1 - left / whole) }
                end
            end
        end
    end
    known = now
    return found
end

function AilmentTime.read(t, character)
    if read_at ~= nil and t >= read_at and t - read_at < READ_EVERY then return times end
    local player = character()
    local address = Safe.address(player)
    if address == nil or address ~= of then AilmentTime.reset() end
    of = address
    times = address ~= nil and read(t, player) or nil
    read_at = t
    return times
end

return AilmentTime
