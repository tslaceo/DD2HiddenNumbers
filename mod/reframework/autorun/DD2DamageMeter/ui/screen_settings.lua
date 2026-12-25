-- The settings on the mod's full screen (ui/screen.lua, whose brush draws all of this and whose units these are): the
-- list of the sections in the second column, the rows of the chosen one beside it, inside a section the help of the
-- chosen row and under it the live example (ui/example.lua), in a hole cut into the leather, through which a still of
-- the game's is seen (native/page.lua; without it there is no hole); one that belongs on the leather of the game's
-- menus has none. Beside the list the help stands where it comes in from, its first letters are seen at the picture's
-- edge; not on a display that is wider than the picture, where that edge is in the middle of the leather. No game logic
-- and no texts of its own.
--
-- Going inside, the columns move to the left: the rows take the place of the sections, which stay as a dim strip that
-- melts under the torn sheet of the rows. `s` is how far they are on their way, 0..1.
--
--   ScreenSettings.plan(b, state, s) -> plan    where everything is in this frame: plan = { what, lit (what the
--                  light lies under: a section, a row, a cell of the table), hole | nil (where the still is seen, and
--                  the example over it; its fifth number: how far the still goes, where the hole is cut at the
--                  picture's edge), ... }, both { x0, y0, x1, y1 }, the rest for draw
--   ScreenSettings.draw(b, state, plan, s) -> example_err    draws it; the message of an error of the example alone
--
-- A row's value is in the middle of its place, between two arrows on the chosen row; a size is a knob on the game's
-- slider (SettingsView.slider), with its number beside it, the real one also where it is between two marks or past the
-- end. A table's row has its two switches, the light lies on one of them.
local Skin = require("DD2DamageMeter/native/skin")
local Example = require("DD2DamageMeter/ui/example")
local SceneText = require("DD2DamageMeter/ui/scene_text")
local SettingsView = require("DD2DamageMeter/settings_view")
local Wrap = require("DD2DamageMeter/ui/wrap")
local Gfx = require("DD2DamageMeter/ui/gfx")
local i18n = require("DD2DamageMeter/i18n")

local faded = SceneText.faded

local ScreenSettings = {}

local WHITE, GREY, HELP, GOLD = 0x99F3FBFF, 0x59F3FBFF, 0x66B6D6EC, 0xFF6EB4DC
local PLAIN = 0xFFFFFFFF
local FAINT = 0x26F3FBFF                   -- a table's cell without a switch
local FAR, NEAR = 680, 392                 -- how far the rows and the sections go to the left
local TOP = 166

-- The sections: their place in the second column. The strip that is left of them inside a section melts away over MELT
-- units up to the sheet's edge, so that its first letters are as faint as the game's.
local SECTION_X, SECTION_TEXT, SECTION_W, SECTION_H, SECTION_SIZE = 504, 510, 346, 64, 28
local SECTION_ROOM = 340                   -- for its name
local SECTION_LIT_W = 364                  -- the light's box, wider than the row as in the game
local SIDE_ALPHA = 0.68                    -- of the line down their side, inside a section
local EDGE, MELT, LETTERS = 864, 190, 60

-- The rows, by their places inside a section.
local ROW_X, ROW_TEXT, ROW_END, ROW_H, ROW_SIZE = 211, 229, 1141, 48, 24
local ROW_LIT_W, CELL_LIT_W = 940, 238     -- the light's boxes
local LINE_X, LINE_END = 221, 1189
local ROOM = 10                            -- the least between two texts of a row
local VALUE_X, ARROW_X, ARROW = 952, 176, 36  -- the value's middle, the arrows' from there, their size
local ARROW_HALF = 24                      -- of the arrow's place for the mouse
local VALUE_W, WAIT_W = 2 * (ARROW_X - ARROW / 2 - ROOM), 398
local SLIDER_UP, ARROW_DOWN = 0.7, 1       -- from the middle of the row
local TICKS, TICK_STEP, TICK_W = { 12, 4, 6, 7, 8, 18, 9, 10, 11, 12, 12 }, 27.6, 2
local TRACK, SIGN_X, NUMBER_X = 142, 153, 757
local KNOB_W, KNOB_H = 20, 30
local CELLS, CELL_HALF, HEAD_Y, HEAD_SIZE = { 800, 1020 }, 110, 150, 18

-- The help and the example under it, which gives way to a long one.
local HELP_X, HELP_Y, HELP_W, HELP_LINE, HELP_LINES = 1196, 190, 628, 36, 3
local HELP_EDGE = { whole = 1874, last = 1912, gone = 1912, melt = 38, k = 1 }  -- where the game's melts
local HOLE, SEEN = { 1196, 304, 1824, 658 }, 1905
local EXAMPLE_FROM = 0.7                   -- of the way inside: from there it comes in

local function clamp(v) return math.max(0, math.min(1, v)) end

-- Where everything is -------------------------------------------------------------------------------

-- What the help says in lines; a no-break space holds two words together and is drawn as any other.
local function help_lines(b, text)
    local lines = {}
    for _, s in ipairs(Wrap.lines(text or "", HELP_W, 0, function(s) return b:width(s, ROW_SIZE) end)) do
        lines[#lines + 1] = (s:gsub("\u{A0}", " "))
    end
    return lines
end

function ScreenSettings.plan(b, state, s)
    local page, key, col = SettingsView.place(state.pictured, state.at.settings)
    local rows = state.model.pages[page].rows
    local n = 1
    for i, row in ipairs(rows) do
        if row.key == key then n = i end
    end
    local inside, dx, y = state.at.depth == 3, FAR * (1 - s), TOP + (n - 1) * ROW_H
    local plan = { page = page, rows = rows, row = rows[n], col = col, dx = dx, sx = -NEAR * s, edge = EDGE - FAR * s,
        inside = inside }
    if not inside then
        local at = TOP + (page - 1) * SECTION_H
        plan.what = "page:" .. page
        plan.lit = { SECTION_X + plan.sx, at, SECTION_X + SECTION_LIT_W + plan.sx, at + SECTION_H }
    elseif rows[n].cells then
        plan.what = "cell:" .. key .. ":" .. col
        local x = CELLS[col] - CELL_HALF + dx
        plan.lit = { x, y, x + CELL_LIT_W, y + ROW_H }
    else
        plan.what = "row:" .. key
        plan.lit = { ROW_X + dx, y, ROW_X + ROW_LIT_W + dx, y + ROW_H }
    end
    if s > 0 or b.x < 1 then plan.lines = help_lines(b, rows[n].help) end
    if s <= 0 then return plan end
    plan.kind, plan.focus = Example.of(state.pictured, key, col)
    if plan.kind ~= nil then
        local down = math.max(0, #plan.lines - HELP_LINES) * HELP_LINE
        plan.box = { HOLE[1] + dx, HOLE[2] + down, HOLE[3] + dx, HOLE[4] + down }
        if plan.box[1] >= SEEN then
            plan.box = nil
        elseif not Example.on_leather(plan.kind) then
            plan.hole = { plan.box[1], plan.box[2], math.min(plan.box[3], SEEN), plan.box[4], plan.box[3] }
        end
    end
    return plan
end

-- A text that melts away to the right: its letters are the fainter the nearer they are to `gone`, over `melt` units,
-- and none is drawn whose middle is past `last`. What ends before `whole` stays one text, only the letters behind it
-- are texts of their own. k: how much of all this there is yet, 0..1.
local function melting(b, x, middle, s, size, color, edge)
    local function letter(left, right, part)
        local at = (left + right) / 2
        if at >= edge.last then return false end
        local alpha = 1 + (clamp((edge.gone - at) / edge.melt) - 1) * edge.k
        if part ~= " " then b:text(left, middle, part, size, faded(color, alpha)) end
        return true
    end
    if x + b:width(s, size) <= edge.whole then
        letter(x, x + b:width(s, size), s)
        return
    end
    local whole = 0                        -- how many bytes of it stay one text
    for i, code in utf8.codes(s) do
        local ends = i + #utf8.char(code) - 1
        if x + b:width(s:sub(1, ends), size) > edge.whole then break end
        whole = ends
    end
    if whole > 0 then letter(x, x + b:width(s:sub(1, whole), size), s:sub(1, whole)) end
    for i, code in utf8.codes(s) do
        if i > whole then
            local one = utf8.char(code)
            local left = x + b:width(s:sub(1, i - 1), size)
            if not letter(left, left + b:width(one, size), one) then return end
        end
    end
end

-- The sections --------------------------------------------------------------------------------------

local function draw_sections(b, state, plan, s)
    local sx, edge = plan.sx, plan.edge
    local under = { whole = edge - LETTERS, last = edge, gone = edge, melt = MELT, k = s }  -- the sheet
    local lines = Skin.COLUMN
    b:upright(SECTION_X + sx, lines.y0, lines.y1, 1 + (SIDE_ALPHA - 1) * s)
    for i, out in ipairs(lines.x) do
        local x = SECTION_X + sx + out
        b:line(i == 1 and "top" or "row", x, math.min(x + lines.w, edge), TOP + (i - 1) * SECTION_H)
    end
    for i, page in ipairs(state.model.pages) do
        local y = TOP + (i - 1) * SECTION_H
        if s == 0 or s == 1 then
            b:hit("page:" .. page.id, SECTION_X + sx, y, math.min(SECTION_X + SECTION_W + sx, edge), y + SECTION_H)
        end
        local color, middle = i == plan.page and WHITE or GREY, y + SECTION_H / 2
        if s == 0 then
            b:text(SECTION_TEXT, middle, page.name, SECTION_SIZE, color, SECTION_ROOM)
        else
            melting(b, SECTION_TEXT + sx, middle, page.name, SECTION_SIZE, color, under)
        end
    end
end

-- The rows ------------------------------------------------------------------------------------------

local function draw_arrows(b, plan, middle)
    local x = VALUE_X + plan.dx
    b:picture("arrow", x - ARROW_X, middle + ARROW_DOWN, ARROW, ARROW, PLAIN)
    b:picture("arrow", x + ARROW_X, middle + ARROW_DOWN, ARROW, ARROW, PLAIN, 1, 180)
end

-- -> where the row's name has to end
local function draw_slider(b, plan, row, slider, middle, color)
    local x, y = VALUE_X + plan.dx, middle - SLIDER_UP
    local first = x - 5 * TICK_STEP
    b:line("track", x - TRACK, x + TRACK, y)
    for i, h in ipairs(TICKS) do b:picture("tick", first + (i - 1) * TICK_STEP, y, TICK_W, h, GREY) end
    b:rect(x - SIGN_X - 4, y - 1, x - SIGN_X + 4, y + 1, color)
    b:rect(x + SIGN_X - 5, y - 1, x + SIGN_X + 5, y + 1, color)
    b:rect(x + SIGN_X - 1, y - 5, x + SIGN_X + 1, y + 5, color)
    b:picture("knob", first + slider.at * TICK_STEP, y, KNOB_W, KNOB_H, PLAIN)
    return b:right(NUMBER_X + plan.dx, middle, row.value, ROW_SIZE, color)
end

local function draw_value(b, state, plan, row, middle, on, color)
    local x = VALUE_X + plan.dx
    if state.waiting == row.key then
        b:centre(x, middle, i18n.t(state.pad and "press_a_key_pad" or "press_a_key"), ROW_SIZE, GOLD, WAIT_W)
        return x - WAIT_W / 2
    end
    if row.kind == "key" then
        b:sign(b.key_pen, row.vk, x, middle, ROW_SIZE, VALUE_W)
        return x - VALUE_W / 2
    end
    if row.kind == "action" then return LINE_END + plan.dx end
    if on then draw_arrows(b, plan, middle) end
    local slider = row.kind == "number" and SettingsView.slider(state.pictured, row.key) or nil
    if slider then return draw_slider(b, plan, row, slider, middle, color) end
    b:centre(x, middle, row.value, ROW_SIZE, color, VALUE_W)
    return x - ARROW_X - ARROW / 2
end

local function draw_cells(b, plan, row, y, on)
    for c, cell in ipairs(row.cells) do
        local x = CELLS[c] + plan.dx
        local color = not cell and FAINT or on and c == plan.col and WHITE or GREY
        b:centre(x, y + ROW_H / 2, cell and cell.value or "—", ROW_SIZE, color, 2 * (CELL_HALF - ROOM))
        if cell and plan.inside then
            b:hit("cell:" .. row.key .. ":" .. c, x - CELL_HALF, y, x + CELL_HALF, y + ROW_H)
        end
    end
    return CELLS[1] - CELL_HALF + plan.dx
end

local function draw_rows(b, state, plan)
    local dx = plan.dx
    local page = state.model.pages[plan.page]
    for c, name in ipairs(page.columns or {}) do
        b:centre(CELLS[c] + dx, HEAD_Y, name, HEAD_SIZE, HELP, 2 * (CELL_HALF - ROOM))
    end
    b:line("top", LINE_X + dx, LINE_END + dx, TOP)
    for i, row in ipairs(plan.rows) do
        local y = TOP + (i - 1) * ROW_H
        local on, middle = row == plan.row, y + ROW_H / 2
        local color = on and WHITE or GREY
        if plan.inside then b:hit("row:" .. row.key, ROW_X + dx, y, ROW_END + dx, y + ROW_H) end
        local name_end = row.cells and draw_cells(b, plan, row, y, on)
            or draw_value(b, state, plan, row, middle, on, color)
        b:text(ROW_TEXT + dx, middle, row.label, ROW_SIZE, color, name_end - ROOM - ROW_TEXT - dx)
        b:line("row", LINE_X + dx, LINE_END + dx, y + ROW_H)
        if on and plan.inside and (row.kind == "number" or row.kind == "choice" or row.kind == "switch") then
            local x = VALUE_X + dx
            b:hit("less", x - ARROW_X - ARROW_HALF, y, x - ARROW_X + ARROW_HALF, y + ROW_H)
            b:hit("more", x + ARROW_X - ARROW_HALF, y, x + ARROW_X + ARROW_HALF, y + ROW_H)
        end
    end
end

-- The help and the example --------------------------------------------------------------------------

local function draw_help(b, plan)
    for i, s in ipairs(plan.lines or {}) do
        melting(b, HELP_X + plan.dx, HELP_Y + (i - 1) * HELP_LINE, s, ROW_SIZE, HELP, HELP_EDGE)
    end
end

local function draw_example(b, state, plan, s)
    local box, k = plan.box, (s - EXAMPLE_FROM) / (1 - EXAMPLE_FROM)
    if box == nil or k <= 0 then return nil end
    local u = b.k
    if k < 1 then Gfx.fade(k) end
    local err = Example.draw(plan.kind, state.pictured, { x0 = b.x + box[1] * u, y0 = b.y + box[2] * u,
        x1 = b.x + box[3] * u, y1 = b.y + box[4] * u, edge = b.x + SEEN * u }, plan.focus)
    if k < 1 then Gfx.fade(1) end
    return err
end

function ScreenSettings.draw(b, state, plan, s)
    draw_sections(b, state, plan, s)
    draw_rows(b, state, plan)
    draw_help(b, plan)
    return draw_example(b, state, plan, s)
end

return ScreenSettings
