-- The mouse on the mod's screen while REFramework's menu is open: it is that menu's then and the game does not hear of
-- it, so what it finds here is asked of REFramework's imgui, by a window over the whole picture with a button on each
-- thing that can be chosen. Nothing of it is seen, and it lies under that menu.
--
--   Clicks.read(hits) -> clicked | nil, over | nil, err | nil    once a frame, in a frame of REFramework's. hits =
--                         { { id, x0, y0, x1, y1 } }, in pixels of the picture, the topmost last (Screen.draw). The id
--                         of the one clicked just now and of the one the mouse is over. Never raises: err is the
--                         message of an error caught
local Gfx = require("DD2DamageMeter/ui/gfx")

local imgui = Gfx.imgui

local Clicks = {}

local NAME, ID = "DD2DamageMeter screen", "##dd2dm_at_"
-- ImGuiWindowFlags of ImGui 1.92.0: no title, no resizing, no moving, no scrollbar, no scrolling, no collapsing, no
-- background, no saved settings, no focus as it comes, never in front of another window, no keyboard.
local FLAGS = 1 | 2 | 4 | 8 | 16 | 32 | 128 | 256 | 4096 | 8192 | 196608
local AS_ITS_CONTENT = 64 -- its size is that of what is in it: in a REFramework that cannot be told a window's size
local ALWAYS = 1          -- ImGuiCond_Always
local COL_BORDER = 5      -- ImGuiCol_Border

local function find(hits, started)
    local w, h = Gfx.display()
    if w == nil then return nil end
    imgui.push_style_color(COL_BORDER, 0)
    started.colour = true
    imgui.set_next_window_pos({ 0, 0 }, ALWAYS, { 0, 0 })
    local sized = imgui.set_next_window_size ~= nil
    if sized then imgui.set_next_window_size({ w, h }, ALWAYS) end
    imgui.begin_window(NAME, nil, FLAGS | (sized and 0 or AS_ITS_CONTENT))
    started.window = true
    if not sized then
        imgui.set_cursor_screen_pos({ 0, 0 })
        imgui.item_size({ 0, 0 }, { w, h })
    end
    local clicked, over
    -- of two buttons one over the other imgui takes the one it was told first
    for i = #hits, 1, -1 do
        local id, x0, y0, x1, y1 = table.unpack(hits[i], 1, 5)
        imgui.set_cursor_screen_pos({ x0, y0 })
        if imgui.invisible_button(ID .. id, { math.max(1, x1 - x0), math.max(1, y1 - y0) }) then
            clicked = clicked or id
        end
        if imgui.is_item_hovered() then over = over or id end
    end
    return clicked, over
end

function Clicks.read(hits)
    local started = {}
    local ok, clicked, over = pcall(find, hits, started)
    if started.window then pcall(imgui.end_window) end
    if started.colour then pcall(imgui.pop_style_color, 1) end
    if ok then return clicked, over end
    return nil, nil, tostring(clicked)
end

return Clicks
