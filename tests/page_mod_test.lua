package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

-- The page of the mod's full screen in the whole running mod, with the game's GUI faked: what it asks of the game
-- before it is there, and what becomes of the screen, the meter and the held game when the game refuses a write of the
-- page's.
local T = require("testlib")
local test, eq = T.test, T.eq
local Run = require("running_mod")
local Skin = require("DD2DamageMeter/native/skin")

local F8 = 0x77
local PATHS = {}
for _, donor in pairs(Skin.DONORS) do
    if donor.page then PATHS[donor.path] = true end
end

local function ready(o)
    o = o or {}
    o.engine = true
    local W = Run.world(o)
    for _ = 1, 300 do
        if W.M.info().renderer.state == "ready" then return W end
        Run.frame()
    end
    error("the drawer is not ready")
end

local function asked(W)
    local n = 0
    for path in pairs(PATHS) do n = n + (W.E.resources[path] or 0) end
    return n
end

local function page_objects(W)
    local n = 0
    for _, go in ipairs(W.E.objects) do
        if go.gui ~= nil and PATHS[go.gui.path] then n = n + 1 end
    end
    return n
end

test("the page's files are asked for in the world, before the screen is opened, and never at the title", function()
    local W = ready({ title = true })
    Run.frames(300)
    eq(asked(W), 0, "at the title")
    W = ready()
    Run.frames(300)
    eq(asked(W), 3, "in the world"); eq(page_objects(W), 0, "and no object is made")
    Run.press(F8)
    Run.until_phase("wait")
    eq(page_objects(W), 3, "the first ones, made before the game is held, are the ones it needs")
    Run.until_phase("open")
    eq(page_objects(W), 3, "no other is made")
    eq(Run.errors(), "0 nil", "no error")
end)

test("a file of the page's asked for in the world that was not loaded yet: its object is replaced as ever", function()
    local W = ready({ before = function(w) for path in pairs(PATHS) do w.E.unloaded[path] = true end end })
    Run.frames(60)
    Run.press(F8)
    Run.frames(3)
    W.E.unloaded = {}
    Run.until_phase("open")
    eq(#W.M.info().renderer.lost, 0, "nothing is lost"); eq(page_objects(W) > 3, true, "with other objects")
end)

T.finish()
