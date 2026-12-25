-- The part of the game that the mod's windows hold and are driven by, laid over tests/stubs/reframework.lua: its pause
-- manager, the HUD's hide bits, the balloon of the passers-by, the prompt to talk to somebody, the gamepad and the
-- signs of its buttons.
--
--   R.new(); local G = require("stubs/pauses").install(R[, opts])    opts.talk = false: a game without the switch that
--                          hides the spoken lines; opts.words = false: one without the screens of the balloon and
--                          the prompt
--
--   G.ours() -> integer    how often the game holds a pause in the mod's name now
--   G.hidden() -> string   the hide bits set now ("1 2", "")
--   G.pass(dt)             the game goes on for dt seconds: what a hide bit takes away fades out in FADE s, and comes
--                          back in as long. A game held by a pause stands, and that fade with it
--   G.hud() -> number      how much of the HUD the player sees now, 0..1
--   G.line = true          somebody speaks;  G.talk  whether the game's switch hides that;  G.drawn  whether the line
--                          is on the screen: it follows both as the game goes on, at once and without a fade
--   G.balloon.on           whether the screen of the passers-by's balloon is drawn: they speak all the time, and what is
--                          drawn is seen under a pause too;  G.other_balloon()  the game makes that screen anew, drawn;
--                          G.balloon = nil  there is none
--   G.prompt, G.other_prompt()   the same of the prompt to talk to somebody
--   G.menu(on)             a menu of the game pauses it (the same kind under another name), or no longer
--   G.answer = fn          asked at each read of isPausedAny: whether a menu of the game is up (G.menu); an answer that
--                          is not a boolean is what isPausedAny gives then
--   G.asked, G.set, G.told   what was asked for, in order: "+" / "-" a pause taken / given back; "+1", "-2" the bits;
--                          "+" / "-" the lines hidden / shown;  G.balloon_told, G.prompt_told   the same of those two
--   G.sticks = true        the line is drawn whatever the switch says
--   G.renew()              the game makes its managers anew: nothing is held on them
--   G.gone(name)           a manager is not there ("app.PauseManager", "app.GuiManager"); G.back(name): it is again
--   G.raising[sig] = true  a call of that method raises (now); "after": it does what it does, then raises
--   G.lag = n              the records follow what is asked n reads of isPausedAny later; isPausedAny itself at once,
--                          or with G.late = true as late as they
--   G.stray = n            so many records of somebody else's hold a pause that isPausedAny does not count
--   G.twice = true         the game notes a pause in the mod's name in two records
--   G.buttons              the gamepad's bits down now;  G.suffix  "_PS" | "" | nil, whose signs the game draws
--   G.decide, G.cancel     the tags of the buttons that confirm and cancel
-- A pause given back that is not there is an error, and so is a kind or a name the mod does not use.
local M = {}

M.REQUEST = "requestPause(System.Boolean, app.PauseManager.PauseType, System.String, System.Action)"
M.OURS = "isPaused(app.PauseManager.PauseType, System.String)"
M.IS_HIDDEN = "isHideHudBit(app.GuiDefine.HideHudBits)"
M.HIDE = "setHideHudBit(app.GuiDefine.HideHudBits, System.Boolean)"
M.IS_TALK_HIDDEN = "get_IsHideTalkHud"
M.HIDE_TALK = "set_IsHideTalkHud(System.Boolean)"
M.IS_DRAWN = "get_Enabled"
M.DRAW = "set_Enabled(System.Boolean)"

local PAUSES, SCREENS, GUI = "app.PauseManager", "app.GuiManager", "via.gui.GUI"
local NAME, KIND, GAME = "HiddenNumbers", 5, "PauseMenu"
local FADE = 0.24

function M.install(R, opts)
    local G = { asked = {}, set = {}, told = {}, balloon_told = {}, prompt_told = {},
        talk = false, line = false, drawn = false,
        raising = {}, lag = 0, stray = 0, buttons = 0, suffix = "_PS", decide = "R_D",
        cancel = "R_R", counts = {}, seen = {}, bits = {}, managers = {}, level = { 1, 1 } }

    local function record(owner, count)
        return R.object("app.PauseManager.PauseInfo", { ["<Type>k__BackingField"] = KIND,
            ["<CallCount>k__BackingField"] = count, ["<OwnerNameHash>k__BackingField"] = #owner })
    end
    -- the records as the game shows them, `lag` reads behind
    local function settle()
        if G.wait and G.wait > 0 then
            G.wait = G.wait - 1
            return
        end
        G.wait, G.seen = nil, {}
        for owner, n in pairs(G.counts) do G.seen[owner] = n end
    end
    local function call(sig, fn)
        return function(...)
            local how = G.raising[sig]
            if how and how ~= "after" then error("the game raised in " .. sig) end
            local result = fn(...)
            if how then error("the game raised after " .. sig) end
            return result
        end
    end
    local function method(type_name, sig, fn) R.method(type_name, sig, call(sig, fn)) end

    method(PAUSES, "isPausedAny", function()
        if G.answer then
            local up = G.answer()
            if type(up) ~= "boolean" then return up end
            G.menu(up)
        end
        settle()
        local list = {}
        for owner, n in pairs(G.seen) do
            for _ = 1, G.twice and owner == NAME and 2 or 1 do list[#list + 1] = record(owner, n) end
        end
        for i = 1, G.stray do list[#list + 1] = record("stray " .. i, 1) end
        G.managers[PAUSES].fields.PauseInfoList = R.list(list)
        for _, n in pairs(G.late and G.seen or G.counts) do if n > 0 then return true end end
        return false
    end)
    method(PAUSES, M.OURS, function(_, kind, owner)
        if kind ~= KIND or owner ~= NAME then error("not the mod's: " .. tostring(kind) .. " " .. tostring(owner)) end
        return (G.seen[owner] or 0) > 0
    end)
    method(PAUSES, M.REQUEST, function(_, on, kind, owner, action)
        if kind ~= KIND or owner ~= NAME or action ~= nil then error("not the mod's pause") end
        G.asked[#G.asked + 1] = on and "+" or "-"
        G.counts[owner] = (G.counts[owner] or 0) + (on and 1 or -1)
        if G.counts[owner] < 0 then G.below = true end
        if G.lag > 0 then G.wait = G.lag end
    end)
    method(SCREENS, M.IS_HIDDEN, function(_, bit) return G.bits[bit] == true end)
    method(SCREENS, M.HIDE, function(_, bit, on)
        G.set[#G.set + 1] = (on and "+" or "-") .. bit
        G.bits[bit] = on or nil
    end)
    if not (opts and opts.talk == false) then
        method(SCREENS, M.IS_TALK_HIDDEN, function() return G.talk end)
        method(SCREENS, M.HIDE_TALK, function(_, on)
            G.told[#G.told + 1] = on and "+" or "-"
            G.talk = on
        end)
    end
    -- the screens with somebody's words as the manager has them, looked up at each read
    local with_words = not (opts and opts.words == false)
    local WORDS = { TalkBalloon = { "balloon", "ui022901" }, TalkInteract = { "prompt", "ui021301" } }
    local screens = { __index = function(_, name)
        local word = WORDS[name]
        if word == nil or G[word[1]] == nil then return nil end
        return R.object("app." .. word[2], { CachedGUI = G[word[1]].gui })
    end }
    for _, word in pairs(WORDS) do
        local what, screen = word[1], word[2]
        G["other_" .. what] = function()
            local go = R.object("via.GameObject", {}, { get_Name = function() return screen end })
            local shown = { on = true, go = go }
            shown.gui = R.object(GUI, {}, {
                get_GameObject = function() return shown.go end,
                [M.IS_DRAWN] = call(M.IS_DRAWN, function() return shown.on end),
                [M.DRAW] = call(M.DRAW, function(_, on)
                    table.insert(G[what .. "_told"], on and "-" or "+")
                    shown.on = on
                end),
            })
            G[what] = shown
        end
    end
    if with_words then
        R.method(GUI, M.IS_DRAWN, function() end)
        R.method(GUI, M.DRAW, function() end)
    end
    method(SCREENS, "getBtnIconTag(via.hid.GamePadButton)", function(_, bit)
        return "<ICON " .. (bit == 131072 and G.decide or bit == 262144 and G.cancel or "?") .. ">"
    end)
    local messages = R.object("app.MessageManager")
    R.singleton("app.MessageManager", messages)
    method("app.MessageManager", "getIconSuffix(System.String)", function() return G.suffix end)
    method("app.MessageManager", "iconTagReplace(System.String)", function(_, text)
        return G.suffix and (text:gsub(">", G.suffix .. ">")) or nil
    end)
    local device = R.object("via.hid.GamePadDevice", {}, { get_Button = call("get_Button", function()
        return G.buttons
    end) })
    R.native("via.hid.GamePad", R.object("via.hid.GamePad"))
    R.method("via.hid.GamePad", "get_MergedDevice", function() return device end, { static = true })

    function G.back(name)
        R.singleton(name, G.managers[name])
    end
    function G.gone(name)
        R.singleton(name, nil)
    end
    function G.renew()
        G.counts, G.seen, G.bits, G.wait, G.talk = {}, {}, {}, nil, false
        if with_words then
            G.other_balloon()
            G.other_prompt()
        end
        for _, name in ipairs({ PAUSES, SCREENS }) do
            G.managers[name] = R.object(name, { PauseInfoList = R.list({}) })
            G.back(name)
        end
        setmetatable(G.managers[SCREENS].fields, screens)
    end
    function G.ours() return G.counts[NAME] or 0 end
    function G.menu(on)
        G.counts[GAME] = on and 1 or 0
    end
    function G.hidden()
        local list = {}
        for bit = 1, 8 do
            if G.bits[bit] then list[#list + 1] = tostring(bit) end
        end
        return table.concat(list, " ")
    end
    function G.pass(dt)
        for _, n in pairs(G.counts) do if n > 0 then return end end
        G.drawn = G.line and (G.sticks or not G.talk)
        for bit, level in ipairs(G.level) do
            G.level[bit] = math.max(0, math.min(1, level + (G.bits[bit] and -dt or dt) / FADE))
        end
    end
    function G.hud() return math.max(table.unpack(G.level)) end
    G.renew()
    return G
end

return M
