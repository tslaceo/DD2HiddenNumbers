-- The game's mouse, laid over tests/stubs/reframework.lua:
--
--   R.new(); local P = require("stubs/mouse").install(R[, opts])    opts.device: the name of the call that gives the
--                                  device; opts.instance: the cursor's calls are not static
--
--   P.x, P.y                       where the cursor is in the game's window, whole pixels; nil: it is not told
--   P.at_device = { x, y }         what the device says of its place (nil: nothing)
--   P.buttons, P.wheel             what the device tells (buttons: 1 left, 2 right); nil: it does not tell that
--   P.cursor                       whether the game shows its cursor now;  P.set  what was asked for: "+", "-"
--   P.raising = true               every call of the mouse's raises
--   P.at_imgui = { x, y }, P.imgui_right   what REFramework's imgui tells of the mouse
local M = {}

local TYPE, DEVICE = "via.hid.Mouse", "via.hid.MouseDevice"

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
    return P
end

return M
