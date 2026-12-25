package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

-- The page of the mod's full screen in the whole running mod, with the game's GUI faked: what it asks of the game
-- before it is there, and what becomes of the screen, the meter and the held game when the game refuses a write of the
-- page's.
local T = require("testlib")
local test, eq = T.test, T.eq
local Run = require("running_mod")
local Skin = require("DD2DamageMeter/native/skin")

local F7, F8 = 0x76, 0x77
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

-- What the game refuses ------------------------------------------------------------------------------

local function lost(W)
    local names = {}
    for _, name in ipairs(W.M.info().renderer.lost) do names[#names + 1] = name end
    table.sort(names)
    return table.concat(names, " ")
end

-- A piece that can be missed: what the player has then is the screen without it.
for _, case in ipairs({
    { "set_ColorTop", "band" }, { "set_Scale", "Scale" },
    { "set_MaskMode", "MaskMode" }, { "set_VariableFloat0", "Float0" }, { "set_VariableFloat2", "Float2" },
    { "BTN BackCancel", "<BTN BackCancel>" }, { "copyProperties", nil },
}) do
    local what, names = case[1], case[2]
    test("the game never does " .. what .. ": the screen is there without what needs it, the meter is not touched",
        function()
        local W = ready({ settings = { journal = true } })
        Run.fight(2)
        local call, method
        if what:find("^set_") then
            W.E.refuses[what] = true
        else
            method = sdk.find_type_definition(what == "copyProperties" and "via.gui.TransformObject" or "via.gui.Text")
                :get_method(what == "copyProperties" and what or "set_Message")
            call = method.call
            rawset(method, "call", function(self, this, s, ...)
                if type(s) ~= "string" or s:find(what, 1, true) then error("refused") end
                return call(self, this, s, ...)
            end)
        end
        for i = 1, 5 do
            for _, key in ipairs({ F7, F8 }) do
                Run.press(key)
                Run.until_phase("open")
                Run.frames(30)
                eq(Run.phase(), "open", i .. ": it stays")
                Run.pad(Run.B.down)
                Run.frames(5)
                Run.press(key)
                Run.until_phase("closed")
            end
        end
        if names ~= nil then eq(lost(W), names, "told, and nothing else is lost") end
        eq(W.M.info().renderer.state, "ready", "the drawer has never failed"); eq(Run.errors(), "0 nil", "no error")
        if method ~= nil then rawset(method, "call", nil) end
    end)
end

T.finish()
