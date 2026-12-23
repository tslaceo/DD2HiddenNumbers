-- The hidden-stats panel (its model: hidden_stats_model.lua, its place: game/hidden_screens.lua): on the augments,
-- item and equipment screens, by the game's description (under it on the item screens; at the guild, above the
-- header of the equipped augments), what the hovered augment or ring gives, in numbers. The enemy plate's look
-- (ui/enemy_plate.lua):
-- a translucent black panel with a thin border and small rounded corners (its COLORS back and border, its ROUNDING
-- px × the meter's scale), the text PAD_X / PAD_Y px × the meter's scale in from its edge, the lines LINE_GAP px ×
-- the font's factor apart; a row's name at the left and its number at the right in the plate's "name" beige, the word
-- of the last row and the lines of words in its "immune" grey. Each text in ui/scene_text.lua's look (outline and
-- shadow), measured there, at FONT_SIZE px × the meter's scale × the setting `hidden_stats_size` (1 while the setting
-- is missing or not a number), the font pushed as ui/enemy_bars.lua does, on imgui's background draw list (under every
-- window). No game access; the texts are the Panel's.
-- When the game draws the mod (ui/gfx.lua): the game's soft dark backing with a thin bronze line at its top and at its
-- bottom instead of a border, the texts as the game's own menus have them, each once, the beige ones in their bright
-- white, the grey ones in their faint beige; a little roomier (NATIVE).
--
--   HiddenStatsUI.draw(panel, anchor, settings) -> err
--     panel: HiddenStatsModel.panel's Panel, { rows = { { name, value, useful = true | nil } | { text } } }, drawn in
--       its order; a row that is neither, or whose words are blank, is skipped.
--     anchor: Hover.anchor (game/hidden_screens.lua), { x, y, width, up } in GUI space (1920 × 1080): the left end, the
--       top of the room under the game's description (up: the bottom of the room above y) and the
--       description box's width.
--     The panel's top left lands GAP px × the meter's scale under (x, y) put on the display by EnemyBars.to_screen;
--     when anchor.up is true, its bottom lands GAP px × the meter's scale above that point instead, so that it grows
--     upwards with its lines. It is as wide as the anchor's width × H / 1080. A name and its number stand on one line
--     while an em (the font size) is left between them inside the panel (its width less PAD_X × scale on both sides);
--     else the name is wrapped (ui/wrap.lua, its continuation lines an em in) and the number follows at the right of
--     its last line, or of the next one when there is no room there either. A line of words is wrapped the same way. The
--     panel never leaves the screen: when its bottom would go below the display it moves up until it is
--     at the bottom, and its top is never above 0 (a panel taller than the screen leaves at the bottom; an up panel
--     taller than the room above y reaches below y); when its right edge would pass the display's it moves left (its
--     left never below 0). All in whole pixels.
--     Nothing, not even an imgui call, without a row to show or without an anchor whose x, y and width are finite
--     numbers and width above 0. Never raises, whatever it is given: everything runs under one pcall and the font
--     size pushed is popped again; err = nil or the message of the error caught.
--   HiddenStatsUI.FONT_SIZE, HiddenStatsUI.GAP   the constants below
--   HiddenStatsUI.missing() -> { name }: the imgui calls found missing (get_display_size, get_background_draw_list,
--     add_rect: the border is four strips with square corners without it), in order, not tried again until
--     Gfx.epoch() grows or HiddenStatsUI.reset(), which also forgets the measured widths
local Kit = require("DD2DamageMeter/ui/kit")
local EnemyBars = require("DD2DamageMeter/ui/enemy_bars")
local EnemyPlate = require("DD2DamageMeter/ui/enemy_plate")
local SceneText = require("DD2DamageMeter/ui/scene_text")
local Gfx = require("DD2DamageMeter/ui/gfx")
local Wrap = require("DD2DamageMeter/ui/wrap")
local imgui = Gfx.imgui

local HiddenStatsUI = {}

local GUI_H = 1080                         -- the GUI space's height: a GUI unit of size is dh / GUI_H px
local FONT_SIZE = 14                       -- px × the meter's scale × hidden_stats_size (the enemy plate's)
local GAP = 6                              -- px × the meter's scale between the anchor and the panel's top
local PAD_X, PAD_Y = EnemyPlate.PAD_X, EnemyPlate.PAD_Y -- px × the meter's scale between the edge and the text
local LINE_GAP = EnemyPlate.LINE_GAP       -- px × the font's factor between two lines
local ROUNDING = EnemyPlate.ROUNDING       -- px × the meter's scale: the panel's corners
local BORDER = 1                           -- px: the border's width
HiddenStatsUI.FONT_SIZE, HiddenStatsUI.GAP = FONT_SIZE, GAP
-- The paddings and the line gap by what draws the panel.
local IMGUI = { pad_x = PAD_X, pad_y = PAD_Y, line_gap = LINE_GAP }
local NATIVE = { pad_x = 13, pad_y = 11, line_gap = 8 }

local C = EnemyPlate.COLORS
-- The two when the game draws: its menus' bright white and faint beige.
local MENU_COLOR = { [C.name] = 0xFFF3FBFF, [C.immune] = 0x99B6D6EC }

local missing, epoch -- the calls found missing, and Gfx.epoch() as of then

function HiddenStatsUI.reset()
    missing, epoch = {}, Gfx.epoch()
    SceneText.reset()
end
HiddenStatsUI.reset()

function HiddenStatsUI.missing()
    local list = {}
    for name in pairs(missing) do list[#list + 1] = name end
    table.sort(list)
    return list
end

local function finite(x)
    return type(x) == "number" and x == x and x ~= math.huge and x ~= -math.huge
end

local function round(v)
    return math.floor(v + 0.5)
end

local function words(s)
    return type(s) == "string" and s:find("%S") ~= nil
end

-- The Panel's rows that can be drawn; nil when none is left.
local function rows_of(panel)
    if type(panel) ~= "table" or type(panel.rows) ~= "table" then return nil end
    local out = {}
    for _, row in ipairs(panel.rows) do
        if type(row) == "table" and (words(row.text) or words(row.name) and words(row.value)) then
            out[#out + 1] = row
        end
    end
    return out[1] and out or nil
end

local function placed(anchor)
    return type(anchor) == "table" and finite(anchor.x) and finite(anchor.y) and finite(anchor.width)
        and anchor.width > 0
end

-- The display's size and the background list, nil when either is missing.
local function surface()
    if epoch ~= Gfx.epoch() then missing, epoch = {}, Gfx.epoch() end
    local dw, dh = Kit.display_size(missing)
    if not dw then return nil end
    local ok, bg = Kit.try(missing, "get_background_draw_list")
    if not ok or bg == nil then return nil end
    return bg, dw, dh
end

local P, Q = { 0, 0 }, { 0, 0 } -- positions handed to the draw list: filled anew for each call (the binding copies)

local function rect(dl, x0, y0, x1, y1, color, rounding)
    P[1], P[2], Q[1], Q[2] = x0, y0, x1, y1
    dl:add_rect_filled(P, Q, color, rounding or 0, 0)
end

local function outline(dl, x0, y0, x1, y1, color, rounding)
    P[1], P[2], Q[1], Q[2] = x0, y0, x1, y1
    dl:add_rect(P, Q, color, rounding, 0, BORDER)
end

-- The border: an outline with the panel's rounding; four strips with square corners when add_rect is missing (it
-- is not tried again until Gfx.epoch() grows or a reset).
local function border(dl, x0, y0, x1, y1, rounding)
    if not missing.add_rect then
        if pcall(outline, dl, x0, y0, x1, y1, C.border, rounding) then return end
        missing.add_rect = true
    end
    local b = BORDER
    rect(dl, x0, y0, x1, y0 + b, C.border)
    rect(dl, x0, y1 - b, x1, y1, C.border)
    rect(dl, x0, y0 + b, x0 + b, y1 - b, C.border)
    rect(dl, x1 - b, y0 + b, x1, y1 - b, C.border)
end

-- The top left of a w × h panel under the anchor (above it, when the anchor is up) on a dw × dh display, on screen.
local function place(anchor, w, h, dw, dh, scale)
    local sx, sy = EnemyBars.to_screen(anchor.x, anchor.y, dw, dh)
    local x, y = round(sx), nil
    if anchor.up == true then y = round(sy - GAP * scale - h) else y = round(sy + GAP * scale) end
    if x + w > dw then x = round(dw - w) end
    if y + h > dh then y = round(dh - h) end
    return math.max(0, x), math.max(0, y)
end

-- The rows in lines `width` px wide: { left, left_color, indent, right, right_color }, either text nil.
local function lines_of(rows, width, px, measure)
    local out = {}
    local function wrapped(text, color)
        for i, part in ipairs(Wrap.lines(text, width, px, measure)) do
            out[#out + 1] = { left = part, left_color = color, indent = i > 1 and px or 0 }
        end
    end
    for _, row in ipairs(rows) do
        if words(row.text) then
            wrapped(row.text, C.immune)
        else
            local color = row.useful and C.immune or C.name
            local value_w = measure(row.value)
            if measure(row.name) + px + value_w <= width then
                out[#out + 1] = { left = row.name, left_color = C.name, indent = 0 }
            else
                wrapped(row.name, C.name)
            end
            local last = out[#out]
            if last.indent + measure(last.left) + px + value_w <= width then
                last.right, last.right_color = row.value, color
            else
                for _, part in ipairs(Wrap.lines(row.value, width, 0, measure)) do
                    out[#out + 1] = { right = part, right_color = color }
                end
            end
        end
    end
    return out
end

local function draw_panel(started, panel, anchor, settings)
    local rows = rows_of(panel)
    if not rows or not placed(anchor) then return end
    local v = settings.values
    local scale = Gfx.scale(v)
    local size = v.hidden_stats_size
    if not finite(size) then size = 1 end
    local px = FONT_SIZE * scale * size
    local bg, dw, dh = surface()
    if not bg then return end
    imgui.push_font_size(px)
    started.fonts = started.fonts + 1
    local native = Gfx.native()
    local look = native and NATIVE or IMGUI
    local pad_x, pad_y = look.pad_x * scale, look.pad_y * scale
    local w = round(anchor.width * dh / GUI_H)
    local function measure(text) return (SceneText.size(text, px, "menu")) end
    local lines, line_h = lines_of(rows, w - 2 * pad_x, px, measure), 0
    for _, line in ipairs(lines) do
        for _, text in ipairs({ line.left or line.right, line.right }) do
            local _, th = SceneText.size(text, px, "menu")
            line_h = math.max(line_h, th)
        end
    end
    local gap = look.line_gap * px / FONT_SIZE
    local h = round(#lines * line_h + (#lines - 1) * gap + 2 * pad_y)
    local x0, y0 = place(anchor, w, h, dw, dh, scale)
    local x1, y1 = x0 + w, y0 + h
    if native then
        bg:back(x0, y0, x1, y1)
        bg:line(x0, x1, y0)
        bg:line(x0, x1, y1 - 2)
    else
        local rounding = ROUNDING * scale
        rect(bg, x0, y0, x1, y1, C.back, rounding)
        border(bg, x0, y0, x1, y1, rounding)
    end
    local function text(x, y, s, color)
        SceneText.draw(bg, round(x), round(y), s, native and MENU_COLOR[color] or color, px, nil, "menu")
    end
    local y = y0 + pad_y
    for _, line in ipairs(lines) do
        if line.left then text(x0 + pad_x + line.indent, y, line.left, line.left_color) end
        if line.right then text(x1 - pad_x - measure(line.right), y, line.right, line.right_color) end
        y = y + line_h + gap
    end
end

function HiddenStatsUI.draw(panel, anchor, settings)
    local started = { fonts = 0 }
    local ok, err = pcall(draw_panel, started, panel, anchor, settings)
    for _ = 1, started.fonts do pcall(imgui.pop_font_size) end
    if ok then return nil end
    return tostring(err)
end

return HiddenStatsUI
