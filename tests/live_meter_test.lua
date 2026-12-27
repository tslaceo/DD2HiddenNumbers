package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

-- What the entry file gives the models of the running mod: the live meter its own last model, the journal the game's
-- medallions. The models by themselves: view_test.lua, journal_test.lua; the medallions: badges_test.lua.
local T = require("testlib")
local test, eq = T.test, T.eq
local Run = require("running_mod")
local R = Run.R

local PAWN = "app.PawnDefine"
local STATIC = { static = true }

local function rows(W)
    Run.frame(1)
    local keys = {}
    for _, row in ipairs(W.S.live_model.damage.rows) do keys[#keys + 1] = row.key end
    return #keys, keys[#keys]
end

test("a small grey row the meter has stays until there is clearly less than a hundredth of it", function()
    local W = Run.world({ settings = { live_other = true } })
    Run.frames(3)
    local function falls(amount)
        Run.frame(5)                          -- long after the last blow, or it is that one's
        Run.blow(amount, { attacker = W.goblin })
    end
    local function fight()
        W.goblin.hp = 100000
        Run.battle(true)
        Run.blow(9950)
        falls(99)
        eq(rows(W), 1, "less than a hundredth")
        falls(1)
        local n, last = rows(W)
        eq(n .. " " .. last, "2 env", "a hundredth")
        Run.blow(1050)
        eq(rows(W), 2, "0.9 %")
    end
    fight()
    Run.battle(false)
    Run.frame(3.1)
    Run.frame()
    eq(W.S.fight, nil, "over")
    fight()
    Run.blow(2000)
    eq(rows(W), 1, "0.77 %"); eq(Run.errors(), "0 nil")
end)

test("medallions the game does not tell as the journal opens are there later, however many fights ask", function()
    local answers, asked = false, 0
    local W = Run.world({ before = function()
        R.method(PAWN, "convertEnemyToBadgeID(app.CharacterID)", function()
            asked = asked + 1
            if not answers then error("not yet") end
            return 1 << 20
        end, STATIC)
        R.method(PAWN, "covertBadgeIDToNumber(app.PawnDefine.BadgeID)", function() return 21 end, STATIC)
    end })
    Run.frames(3)
    local function battle()
        W.goblin.hp = 100000
        Run.battle(true)
        Run.blow(1000)
        Run.battle(false)
        Run.frame(3.1)
        Run.frame()
    end
    for _ = 1, 4 do
        battle()
        Run.frame(60)
    end
    eq(W.S.history:count(), 4, "fights of one kind")
    Run.press(0x76)
    Run.until_phase("open")
    local list = W.S.screen.models.journal.list
    eq(#list, 4); eq(list[1].badge or list[4].badge, nil, "no answer")
    eq(asked < 3, true, "asked " .. asked .. " times")
    Run.leave()
    Run.until_phase("closed")
    answers = true
    Run.press(0x76)
    Run.until_phase("open")
    list = W.S.screen.models.journal.list
    for i = 1, 4 do eq(list[i].badge, 21, "the medallion of " .. i) end
    eq(Run.errors(), "0 nil")
end)

T.finish()
