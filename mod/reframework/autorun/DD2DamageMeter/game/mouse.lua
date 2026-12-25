-- The mouse on the mod's screen, as the game has it: where it is, its two buttons and its wheel, and whether the game
-- shows its cursor. Every game access under Safe, nothing of the game's kept.
--
--   Mouse.read() -> m | nil    once a frame while the screen is open. m = { x, y: in the pixels of the game's picture
--                              (ui/gfx.lua), moved: since the last read, left, right: went down since it, wheel: 1 a
--                              turn away from the player, -1 towards him, else 0 }. nil when the game does not tell
--                              it, and while REFramework's menu is open: the mouse is that menu's then, and what of
--                              the mod's it may click are the unseen windows of imgui. The first read after a nil or
--                              after the cursor was taken back knows no press and no move
--   Mouse.in_menu() -> x, y | nil   where imgui has it, to tell while REFramework's menu is open whether it moves: in
--                              the pixels of the game's window
--   Mouse.right_down() -> boolean   whether the right button is down now, by the game or else by imgui; false when
--                              neither tells it
--   Mouse.show(on)             the game's cursor shown for the screen, or as it was before. Call it every frame: it is
--                              set again when the game hid it, and one the game did not take back is told again. A
--                              cursor that was there already, or of which the game does not say, is left alone
local Safe = require("DD2DamageMeter/game/safe")
local Gfx = require("DD2DamageMeter/ui/gfx")

local Mouse = {}

local TYPE = "via.hid.Mouse"
local DEVICES = { "get_MergedDevice", "get_Device" }     -- the first of them the game has
local AT_CURSOR, AT_DEVICE = "get_ViewCursorPosition", "get_Position"
local SHOWN, SHOW = "get_ShowCursor", "set_ShowCursor(System.Boolean)"
local LEFT, RIGHT = 1, 2                                 -- via.hid.MouseButton

local last = nil             -- { x, y, buttons } of the last read; nil: none to compare with
local ours = false           -- the cursor is shown because the mod asked for it

local function device()
    for _, name in ipairs(DEVICES) do
        if Safe.method(TYPE, name) ~= nil then
            local found = Safe.native(TYPE, name)
            if found ~= nil then return found end
        end
    end
    return nil
end

local function coordinates(place) return place.x, place.y end
local function fields(place) return place:get_field("x"), place:get_field("y") end
local function at_imgui() return imgui.get_mouse() end
local function right_by_imgui() return imgui.is_mouse_down(1) end

-- A cursor is on a whole pixel: any other number is in other units (the game also has it as a part of the picture).
local function pixel(v)
    return type(v) == "number" and math.abs(v) < 1e6 and v == math.floor(v)
end

local function pixels(at)
    if at == nil then return nil end
    for _, read in ipairs({ coordinates, fields }) do
        local ok, x, y = pcall(read, at)
        if ok and pixel(x) and pixel(y) then return x, y end
    end
    return nil
end

-- In the pixels of the game's window: the cursor's place there, by which the game puts its own pointer back, else the
-- device's, else imgui's, which hears of the mouse in the same window.
local function place(from)
    local x, y = pixels(Safe.native(TYPE, AT_CURSOR))
    if x == nil then x, y = pixels(Safe.call(from, AT_DEVICE)) end
    if x == nil then x, y = pixels(Safe.try(at_imgui)) end
    return x, y
end

local function turned(from)
    local by = Safe.call(from, "get_WheelDelta")
    if type(by) ~= "number" or by ~= by or by == 0 then return 0 end
    return by > 0 and 1 or -1
end

function Mouse.read()
    if reframework:is_drawing_ui() == true then
        last = nil
        return nil
    end
    local from = device()
    local buttons = Safe.enum(Safe.call(from, "get_Button"))
    local x, y
    if buttons ~= nil then x, y = place(from) end
    if x == nil then
        last = nil
        return nil
    end
    local was = last
    last = { x = x, y = y, buttons = buttons }
    local function pressed(bit) return was ~= nil and buttons & bit ~= 0 and was.buttons & bit == 0 end
    local left, top = Gfx.corner()
    return { x = x - (left or 0), y = y - (top or 0), left = pressed(LEFT), right = pressed(RIGHT),
        wheel = turned(from), moved = was ~= nil and (math.abs(x - was.x) >= 1 or math.abs(y - was.y) >= 1) }
end

function Mouse.in_menu()
    return pixels(Safe.try(at_imgui))
end

function Mouse.right_down()
    local buttons = Safe.enum(Safe.call(device(), "get_Button"))
    if buttons ~= nil then return buttons & RIGHT ~= 0 end
    return Safe.try(right_by_imgui) == true
end

local function is_static(method) return method.it:is_static() end

-- A method of the mouse's own type, on its one object where the game needs one -> whether it was called, what it gave.
local function ask(sig, ...)
    local method, on = Safe.method(TYPE, sig), nil
    if method == nil then return false end
    if Safe.try(is_static, method) ~= true then
        on = Safe.try(sdk.get_native_singleton, TYPE)
        if on == nil then return false end
    end
    return pcall(method.call, method, on, ...)
end

function Mouse.show(on)
    if on then
        local told, shown = ask(SHOWN)
        if not told or shown ~= false then return end
        ours = true                    -- noted before it is asked for
        ask(SHOW, true)
    elseif ours then
        last = nil
        if ask(SHOW, false) then ours = false end
    end
end

return Mouse
