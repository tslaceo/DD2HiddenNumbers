-- The game's mouse, laid over tests/stubs/reframework.lua:
--
--   R.new(); local P = require("stubs/mouse").install(R[, opts])    opts.device: the name of the call that gives the
--                                  device; opts.instance: the cursor's calls are not static; opts.pointer = false: a
--                                  game that is not asked whether its own pointer is wanted
--
--   P.x, P.y                       where the cursor is in the game's window, whole pixels; nil: it is not told
--   P.at_device = { x, y }         what the device says of its place (nil: nothing)
--   P.buttons, P.wheel             what the device tells (buttons: 1 left, 2 right); nil: it does not tell that
--   P.cursor                       whether the game shows its cursor now;  P.set  what was asked for: "+", "-"
--   P.raising = true               every call of the mouse's raises
--   P.at_imgui = { x, y }, P.imgui_right   what REFramework's imgui tells of the mouse
--
-- The game's own pointer, as its screen app.ui013109 has it: each frame it asks app.GuiManager.IsMousePointerDispGui,
-- and while it is not shown it puts the mouse back to the middle of the window.
--   P.menu = true                  a menu of the game's own wants the pointer
--   P.ask() -> boolean, raw        what the game hears now, the mod's hook on it included
--   P.pointer, P.pad               whether it is shown;  whether the game takes the gamepad for the one in use: a
--                                  mouse that moved ends that
--   P.pass(), P.after()            the game's part of a frame, before the mod's and after it: the mouse is put back
--                                  after the frame has read where it was
--   M.queued()                     from now on sdk.hook takes a hook and makes none, as REFramework, which makes them
--                                  later and tells nobody when it could not -> make(): it is made after all
local M = {}

local TYPE, DEVICE = "via.hid.Mouse", "via.hid.MouseDevice"
local GUI, ASKED = "app.GuiManager", "IsMousePointerDispGui"
local YES, NO = { i = 1 }, { i = 0 }          -- what the game's own method returns

function M.queued()
    local make, waiting = sdk.hook, {}
    sdk.hook = function(...) waiting[#waiting + 1] = table.pack(...) end
    return function()
        for _, hook in ipairs(waiting) do make(table.unpack(hook, 1, hook.n)) end
        waiting = {}
    end
end

function M.install(R, opts)
    opts = opts or {}
    local P = { x = 100, y = 50, buttons = 0, wheel = 0, cursor = false, set = {} }
    local function call(fn)
        return function(...)
            if P.raising then error("the mouse raised") end
            return fn(...)
        end
    end
    local device = R.object(DEVICE, {}, {
        get_Position = call(function() return P.at_device and R.object("via.Point", P.at_device) or nil end),
        get_Button = call(function() return P.buttons end),
        get_WheelDelta = call(function() return P.wheel end),
    })
    local static = { static = not opts.instance }
    R.native(TYPE, R.object(TYPE))
    R.method(TYPE, opts.device or "get_MergedDevice", call(function() return device end), { static = true })
    R.method(TYPE, "get_ViewCursorPosition", call(function()
        return P.x and R.object("via.Point", { x = P.x, y = P.y }) or nil
    end), { static = true })
    R.method(TYPE, "get_ShowCursor", call(function() return P.cursor end), static)
    local function show(on)
        P.set[#P.set + 1] = on and "+" or "-"
        P.cursor = on
    end
    R.method(TYPE, "set_ShowCursor(System.Boolean)",
        call(opts.instance and function(_, on) show(on) end or show), static)
    imgui.get_mouse = function() return P.at_imgui end
    imgui.is_mouse_down = function(button)
        local ui = package.loaded["stubs/ui"]
        if button == 0 then return ui ~= nil and ui.mouse_down == true end
        return button == 1 and P.imgui_right == true
    end
    if opts.pointer ~= false then
        R.method(GUI, ASKED .. "()", function() return P.menu == true end)
    end
    function P.ask()
        local own = P.menu and YES or NO
        local hook = R.hook_of(GUI, ASKED)
        if hook == nil then return P.menu == true, own end
        local heard = R.fire(hook, nil, own)
        return heard.i & 0xFF ~= 0, heard
    end
    function P.middle()
        local size = imgui.get_display_size()
        return math.floor(size.x / 2 + 2), math.floor(size.y / 2 + 2)
    end
    function P.pass()
        if P.x ~= P.was_x or P.y ~= P.was_y then P.pad = false end
        P.back = not P.pointer
        P.pointer = P.ask() and not P.pad
    end
    function P.after()
        if P.back and P.x ~= nil then P.x, P.y = P.middle() end
        P.was_x, P.was_y = P.x, P.y
    end
    return P
end

return M
