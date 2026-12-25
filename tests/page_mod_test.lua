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

-- What is seen on the mod's own screen, from the undermost up, the page's parts by their names.
local ORNAMENT = Skin.PAGE.ornament[1]
local function laid(W)
    local out = {}
    for _, go in ipairs(W.E.live(Skin.OBJECT_NAME)) do
        if go.gui.path == Skin.SCREEN and go.drawn and go.gui.view ~= nil then
            for _, o in ipairs(go.gui.view.children) do
                if o.props.Visible ~= false then
                    local it = { o = o, order = o.props.Priority, what = o.props.Message or o.class }
                    for _, part in ipairs(o.children or {}) do
                        local look = part.copied_from and part.copied_from.plain_name
                        if look == "mat_bg" then it.what = "ground" end
                        if look == "mat_line_00" then it.what = "header" end
                        if part.class == "Texture" and part.props.UVPatternNo == ORNAMENT.pattern then
                            it.ornament = part
                        end
                    end
                    out[#out + 1] = it
                end
            end
        end
    end
    table.sort(out, function(a, b) return a.order < b.order end)
    return out
end

test("the title lies over the leather, its ornament and lines over it, and all else over those, from the first frame "
    .. "to the last", function()
    for _, d in ipairs({ { 1280, 800 }, { 2560, 1440 }, { 3440, 1440 } }) do
        local W = ready({ display = d, settings = { journal = true } })
        local k, elements = math.min(d[1] / 1920, d[2] / 1080), {}
        Run.fight(2)
        local function look(what)
            local at = {}
            for i, it in ipairs(laid(W)) do at[it.what] = at[it.what] or { i = i, it = it } end
            local title, header = at["Hidden Numbers"], at.header
            eq((title ~= nil) == (header ~= nil), true, what .. ": both or none")
            if title == nil then return false end
            eq(at.ground.i < title.i, true, what .. ": the leather is under it")
            eq(header.i, title.i + 1, what .. ": the ornament is right over it")
            eq(header.i, 4, what .. ": with the leather and the hints' band there is nothing else under that")
            local ornament = header.it.ornament.props.Position
            local right = title.it.o.props.Position.x - ornament.x
            eq(math.abs(right - (93 - ORNAMENT.x) * k) < 1, true, what .. ": in its place by it: " .. right)
            return true
        end
        for round = 1, 4 do
            for _, key in ipairs({ F7, F8 }) do
                local seen, frames = 0, 0
                Run.press(key)
                while Run.phase() ~= nil do
                    if look(d[1] .. "x" .. d[2] .. ", " .. tostring(Run.phase())) then seen = seen + 1 end
                    frames = frames + 1
                    if frames == 90 then Run.press(key) end
                    Run.frame()
                    eq(frames < 400, true, "it closes")
                end
                eq(seen > 60, true, "it was seen: " .. seen)
                eq(look("closed"), false, "and is gone")
            end
            elements[round] = W.M.info().renderer.elements
        end
        eq(elements[4], elements[2], "no more elements each time")
        eq(Run.errors(), "0 nil", "no error")
    end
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

-- What is seen of the band behind the hints: how many pictures, how many plain pieces.
local function band(W)
    for _, it in ipairs(laid(W)) do
        if it.order == 2 and it.o.class == "Panel" then
            local n = { Texture = 0, Rect = 0 }
            for _, part in ipairs(it.o.children) do
                if part.props.Visible ~= false then n[part.class] = n[part.class] + 1 end
            end
            return n.Texture .. " " .. n.Rect
        end
    end
    return "none"
end

test("the picture of the band behind the hints refused: a plain one in its place, and the drawer goes on", function()
    local W = ready({ settings = { journal = true } })
    Run.press(F8)
    Run.until_phase("open")
    eq(band(W), "2 0", "the game's picture, where it is taken")
    W = ready({ settings = { journal = true } })
    local method = sdk.find_type_definition("via.gui.Texture"):get_method("set_UVSequence")
    local call, refused = method.call, 0
    rawset(method, "call", function(self, this, holder, ...)
        if holder.path == "Gui/ui01/ui0135/ui013502/UVS_ui011601.uvs" then
            refused = refused + 1
            error("refused")
        end
        return call(self, this, holder, ...)
    end)
    for i = 1, 5 do
        Run.press(i % 2 == 0 and F7 or F8)
        Run.until_phase("open")
        Run.frames(30)
        eq(Run.phase(), "open", i .. ": it stays"); eq(band(W), "0 3", i .. ": the plain band")
        Run.press(i % 2 == 0 and F7 or F8)
        Run.until_phase("closed")
    end
    eq(refused, 1, "tried once"); eq(lost(W), "foot", "told, and nothing else is lost")
    eq(W.M.info().renderer.state, "ready", "the drawer has never failed"); eq(Run.errors(), "0 nil", "no error")
    rawset(method, "call", nil)
end)

-- What it cannot do without -------------------------------------------------------------------------

-- The texts the player sees.
local function texts(W)
    local n = 0
    for _, go in ipairs(W.E.live(Skin.OBJECT_NAME)) do
        if go.gui.path == Skin.SCREEN and go.drawn and go.gui.view ~= nil then
            for _, o in ipairs(go.gui.view.children) do
                if o.class == "Text" and o.props.Visible ~= false then n = n + 1 end
            end
        end
    end
    return n
end

-- A world with the meter to be seen; the game refuses `setter` only while the mod's screen is there, black included.
local function refusing(setter)
    local W = ready({ json = { debug = false, language = "en" } })
    Run.battle(true)
    Run.blow(100)
    Run.frames(30)
    eq(texts(W) > 0, true, "the meter is there")
    W.refusing = true
    W.E.refuses = setmetatable({}, { __index = function(_, name)
        return W.refusing and name == setter and (W.page ~= nil or W.cover > 0)
    end })
    W.logs = #Run.R.logs
    return W
end

local function closed_by_itself(W, what)
    local from = W.t
    while W.S.screen.want ~= nil or Run.phase() ~= nil do
        Run.frame()
        eq(W.t - from < 3, true, what .. ": it closes by itself")
    end
    eq(Run.held(), Run.FREE, what .. ": the game goes on")
    from = W.t
    while texts(W) == 0 do
        Run.frame()
        eq(W.t - from < 1, true, what .. ": the meter is back within a second")
    end
end

-- What REFramework's menu says of something of the mod that cannot be seen.
local function menu(W)
    Run.ui.clear_calls()
    Run.ui.header_open = false
    for _, fn in ipairs(W.draw_ui) do fn() end
    local out = {}
    for _, s in ipairs(Run.ui.texts()) do
        if s:find("Hidden Numbers: ", 1, true) == 1 then out[#out + 1] = s end
    end
    return table.concat(out, " | ")
end

local function line(key) return "Hidden Numbers: " .. require("DD2DamageMeter/i18n").t(key) end

test("a write the page cannot do without, refused whenever it is up: three tries, then it does not open; the meter "
    .. "goes on, and a loaded save gives it its tries again", function()
    for _, setter in ipairs({ "set_Position", "set_Size", "set_Priority", "set_Color" }) do
        local W = refusing(setter)
        for i = 1, 3 do
            Run.press(F8)
            closed_by_itself(W, setter .. ", " .. i)
            Run.frames(30)
        end
        local lines = {}
        for i = W.logs + 1, #Run.R.logs do lines[#lines + 1] = tostring(Run.R.logs[i]) end
        local said = table.concat(lines, "\n")
        eq(select(2, said:gsub("until a save is loaded", "")), 1, setter .. ": said once: " .. said)
        eq(said:find(setter, 1, true) ~= nil, true, setter .. ": with the game's name of it")
        eq(menu(W), line("menu_part_off"), setter .. ": REFramework's menu says so")
        W.sounds = {}
        local objects, n = #W.E.objects, #Run.R.logs
        for _ = 1, 5 do
            for _, open in ipairs({ function() Run.press(F7) end, function() Run.press(F8) end, Run.chord }) do
                open()
                Run.frames(20)
                eq(Run.phase(), nil, setter .. ": it does not open")
            end
        end
        eq(#W.sounds, 0, setter .. ": without a sound"); eq(#Run.R.logs, n, setter .. ": and without a word more")
        eq(#W.E.objects, objects, setter .. ": nothing is made for it"); eq(texts(W) > 0, true, "the meter is there")
        W.refusing = false
        Run.press(F8)
        Run.frames(5)
        eq(Run.phase(), nil, setter .. ": nor when the game would do it again")
        Run.loading(function() Run.frames(10) end)
        Run.frames(60)
        Run.press(F8)
        Run.until_phase("open")
        eq(#W.M.info().renderer.lost, 0, setter .. ": after a load it is there, whole")
        eq(menu(W), "", setter .. ": nothing to say")
        Run.press(F8)
        Run.until_phase("closed")
    end
end)

test("a write refused once: the screen closes, the meter is back at once, and the next press opens it whole", function()
    for _, setter in ipairs({ "set_Position", "set_Color", "set_Visible", "set_FontSize" }) do
        local W = refusing(setter)
        Run.press(F8)
        for _ = 1, 60 do
            if W.M.info().renderer.state ~= "ready" then break end
            Run.frame()
        end
        W.refusing = false
        closed_by_itself(W, setter)
        Run.press(F8)
        Run.until_phase("open")
        eq(#W.M.info().renderer.lost, 0, setter .. ": whole"); eq(Run.held(), Run.HELD, setter .. ": held")
        Run.press(F8)
        Run.until_phase("closed")
    end
end)

test("a write refused from the page on, the meter's too: nothing stays held, the meter has all its tries, and a "
    .. "loaded save brings back both", function()
    local W = refusing("set_Position")
    W.E.refuses = setmetatable({}, { __index = function(_, name) return W.broken and name == "set_Position" end })
    Run.press(F8)
    Run.until_phase("open")
    W.broken = true
    Run.press(0x28)
    Run.frames(10)
    eq(Run.phase(), nil, "closed"); eq(Run.held(), Run.FREE, "the game goes on")
    Run.frames(60)
    eq(menu(W), line("menu_drawer_waiting"), "REFramework's menu: it is tried again")
    Run.frames(60 * 15)
    eq(W.M.info().renderer.state, "waiting", "given up"); eq(menu(W), line("menu_part_off"), "and so it says then")
    W.broken = false
    Run.loading(function() Run.frames(10) end)
    Run.frames(60)
    eq(texts(W) > 0, true, "the meter is there again after a load"); eq(menu(W), "", "nothing to say")
    Run.press(F8)
    Run.until_phase("open")
end)

-- The picture behind the examples --------------------------------------------------------------------

local STILL = Skin.SHEETS.still

-- What the player sees of an element: whether it and all it is on is there.
local function is_seen(o)
    while o ~= nil do
        if o.dead or o.props.Visible == false then return false end
        o = o.parent
    end
    return true
end

-- The picture as it is seen now, and the hole in the leather over it (nil: none).
local function example_place(W)
    local picture, hole
    for _, o in ipairs(W.E.elements) do
        if o.props.Texture ~= nil and is_seen(o) then picture = o end
        if o.class == "Rect" and o.props.MaskType == 2 and is_seen(o) then hole = o end
    end
    return picture, hole
end

local function first_example(W)
    Run.press(F8)
    Run.until_phase("open")
    if Run.at() == "settings 2 general" then Run.press(0x28) end -- none of its rows has one
    if not Run.at():find("^settings 3") then Run.press(0x0D) end
    Run.frames(60)
    eq(W.page.hole ~= nil, true, "an example is told: " .. Run.at())
end

test("an example stands over a picture of the game's own, which the hole shows and nothing else", function()
    for _, d in ipairs({ { 1280, 720 }, { 3440, 1440 } }) do
        local W = ready({ display = d })
        first_example(W)
        local picture, hole = example_place(W)
        eq(picture.props.Texture.path, STILL, "the picture")
        eq(T.str(picture.props.Position), T.str(hole.props.Position), "in the hole")
        local size, room = picture.props.Size, hole.props.Size
        eq(size.w, room.w, "as wide"); eq(size.h > room.h, true, "its black rows past it")
        Run.press(F8)
        Run.until_phase("closed")
        eq(example_place(W), nil, "gone with the screen")
        -- another world: the game takes all that hangs on the mod's screen
        for _, go in ipairs(W.E.live(Skin.OBJECT_NAME)) do W.E.kill(go) end
        for _, holder in ipairs(W.E.holders) do holder.dead = true end
        Run.loading(function() Run.frames(10) end)
        Run.frames(200)
        first_example(W)
        eq(select(2, example_place(W)) ~= nil and example_place(W).dead ~= true, true, "there again")
        eq(#W.M.info().renderer.lost, 0, "nothing is lost"); eq(Run.errors(), "0 nil", "no error")
    end
end)

test("the picture behind the examples and the one of the band behind the hints: each refused leaves the other",
    function()
    local FOOT = "Gui/ui01/ui0135/ui013502/UVS_ui011601.uvs"
    for _, w in ipairs({ { FOOT }, { STILL }, { FOOT, STILL } }) do
        local W, told = ready(), {}
        for _, path in ipairs(w) do told[path] = true end
        for path, setter in pairs({ [FOOT] = "set_UVSequence", [STILL] = "setTexture" }) do
            local method = sdk.find_type_definition("via.gui.Texture"):get_method(setter)
            local call = method.call
            rawset(method, "call", function(self, this, holder, ...)
                if told[holder.path] and holder.path == path then error("refused") end
                return call(self, this, holder, ...)
            end)
        end
        first_example(W)
        local what = table.concat(w, " and ")
        local picture, hole = example_place(W)
        eq(band(W), told[FOOT] and "0 3" or "2 0", what .. ": the band, the game's or a plain one")
        eq(picture ~= nil, not told[STILL], what .. ": the still"); eq(hole ~= nil, not told[STILL], "and its hole")
        local names = table.move(W.M.info().renderer.lost, 1, 9, 1, {})
        table.sort(names)
        eq(table.concat(names, ","), told[FOOT] and (told[STILL] and "foot,still" or "foot") or "still", "told")
        eq(Run.errors(), "0 nil", what .. ": no error")
    end
end)

test("no picture to be had: the example is on the leather, the screen stays, the log says it once; and it is there "
    .. "when it can be had at the next opening", function()
    for _, how in ipairs({ "missing", "raising", "setTexture", "set_UVType", "set_Position" }) do
        local W = ready()
        local broken = true
        local function breaks(o)
            return broken and (how ~= "set_Position" or o ~= nil and o.props.Texture ~= nil)
        end
        if W.E[how] then W.E[how][STILL] = true else W.E.refuses[how] = breaks end
        for _ = 1, 3 do
            first_example(W)
            Run.frames(700)
            local picture, hole = example_place(W)
            eq(picture, nil, how .. ": no picture"); eq(hole, nil, how .. ": no hole to the world")
            eq(Run.phase(), "open", how .. ": the screen stays"); eq(texts(W) > 0, true, how .. ": with its texts")
            eq(Run.errors(), "0 nil", how .. ": no error")
            Run.press(F8)
            Run.until_phase("closed")
        end
        local said, log = 0, Run.R.files["DD2DamageMeter/debug.log"]
        for why in log:gmatch("not found: still (%b())") do said, W.why = said + 1, why end
        eq(said, 1, how .. ": said once"); eq(#W.why > 6, true, how .. ": with why: " .. W.why)
        broken = false
        if W.E[how] then W.E[how] = {} end
        first_example(W)
        local picture, hole = example_place(W)
        eq(picture ~= nil and hole ~= nil, true, how .. ": there now")
        eq(table.concat(W.M.info().renderer.lost, ","), "", how .. ": and not lost any more")
        log = Run.R.files["DD2DamageMeter/debug.log"]
        eq(log:match(".*(renderer: [^\n]*)"):find("not found"), nil, how .. ": the log's last word on it")
    end
end)

-- An error in its drawing --------------------------------------------------------------------------

test("an error in the drawing of the screen: not one frame of it over the world, and the meter is back in the next",
    function()
    for _, phase in ipairs({ "wait", "come", "open", "go" }) do
        for _, how in ipairs({ "raises", "says so" }) do
            local W = refusing("nothing")
            local Screen = require("DD2DamageMeter/ui/screen")
            local draw = Screen.draw
            Run.press(F8)
            if phase == "go" then
                Run.until_phase("open")
                Run.frames(5)
                Run.press(F8)
            end
            Run.until_phase(phase)
            Screen.draw = function(...)
                local hits = draw(...)
                if how == "raises" then error("boom") end
                return hits, "boom"
            end
            Run.frame()
            eq(Run.phase(), nil, phase .. ", " .. how .. ": closed")
            eq(texts(W), 0, phase .. ", " .. how .. ": nothing of it is seen")
            eq(W.page, nil, phase .. ": no page"); eq(W.cover, 0, phase .. ": no black")
            Run.frame()
            eq(texts(W) > 0, true, phase .. ": the meter"); eq(Run.held(), Run.FREE, phase .. ": the game goes on")
            Screen.draw = draw
        end
    end
end)

T.finish()
