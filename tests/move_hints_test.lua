package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

-- The line of the keys while the meter is moved (ui/move_hints.lua), in both looks.
local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local ui = require("stubs/ui").install()
local Native = require("stubs/native")
local Bounds = require("window_bounds")
local i18n = require("DD2DamageMeter/i18n")
local Settings = require("DD2DamageMeter/settings")
local Gfx = require("DD2DamageMeter/ui/gfx")
local Kit = require("DD2DamageMeter/ui/kit")
local MoveHints = require("DD2DamageMeter/ui/move_hints")

local KEYBOARD = { [0x25] = "ARROW_L", [0x26] = "ARROW_U", [0x27] = "ARROW_R", [0x28] = "ARROW_D", [0x0D] = "ENTER_L",
    [0x08] = "BACK" }
local NAMES = { [0x25] = "Left", [0x26] = "Up", [0x27] = "Right", [0x28] = "Down", [0x0D] = "Enter",
    [0x08] = "Backspace" }
local GAMEPAD = { [0x25] = "POV_L", [0x26] = "POV_U", [0x27] = "POV_R", [0x28] = "POV_D", [0x0D] = "R_D",
    [0x08] = "R_R" }

-- o: look, lang, display, scale, signs, meter, click. -> { actions, box = { x0, y0, x1, y1 } of its soft backdrop,
-- calls of its window, words = { word = its call } }
local function line(o)
    ui.reset()
    ui.display = { x = o.display and o.display[1] or 1920, y = o.display and o.display[2] or 1080 }
    ui.drawing_ui = o.click ~= nil
    i18n.set(o.lang or "en")
    Kit.reset() MoveHints.reset()
    local rec = o.look ~= "imgui" and Native.install() or nil
    if rec then rec.width = Bounds.width end
    local s = Settings.load({ read = function() return { renderer = o.look or "native", scale = o.scale or 1,
        scale_by_display = true } end, write = function() end })
    s:follow_display((Gfx.factor()))
    local out
    for n = 1, 2 do -- how wide it is is known once it was drawn
        ui.clear_calls()
        if rec then rec.clear() end
        if n == 2 and o.click then ui.press(o.click) end
        local actions, err = MoveHints.draw({ meter = o.meter,
            sign = function(vk) return (o.signs or KEYBOARD)[vk], NAMES[vk] end }, s)
        eq(err, nil, "drawn")
        out = { actions = actions, words = {}, calls = {} }
    end
    for _, c in ipairs(rec and rec.calls or ui.calls) do
        if c.fn == "back" or c.fn == "add_rect_filled" and c.layer == "background" then
            eq(out.box, nil, "one backdrop")
            out.box = { c.x0, c.y0, c.x1, c.y1 }
        elseif c.layer == "window" then
            out.calls[#out.calls + 1] = c
            if c.text then out.words[c.text] = c end
        end
    end
    if rec then rec.remove() end
    eq(ui.balanced(), true, "all that was begun is ended")
    return out
end

local function box_of(look, c)
    if look == "native" then return Bounds.box(c) end
    return c.x, c.y, c.x + utf8.len(c.text) * ui.char_w * c.px / 14, c.y + c.px
end

test("Move, Done and Cancel with their signs, in the middle of the bottom, in both looks and languages", function()
    for _, look in ipairs({ "native", "imgui" }) do
        for lang, words in pairs({ en = { "Move", "Done", "Cancel" }, ru = { "Двигать", "Готово", "Отмена" } }) do
            local l, last = line({ look = look, lang = lang }), 0
            for _, word in ipairs(words) do
                eq(l.words[word] ~= nil, true, look .. " " .. word)
                eq(l.words[word].x > last, true, "from the left: " .. word)
                last = l.words[word].x
            end
            near((l.box[1] + l.box[3]) / 2, 960, 1, look .. ": in the middle")
            eq(l.box[4] > 1040 and l.box[4] < 1080, true, look .. ": at the bottom")
        end
    end
end)

test("all of it is on its backdrop and the backdrop on the display, by the keyboard and by the gamepad", function()
    for _, look in ipairs({ "native", "imgui" }) do
        for _, lang in ipairs({ "en", "ru" }) do
            for _, d in ipairs({ { 1280, 720 }, { 1280, 800 }, { 1920, 1080 }, { 3440, 1440 }, { 3840, 2160 },
                                 { 5120, 1440 } }) do
                for _, scale in ipairs({ 0.5, 1, 2 }) do
                    for _, signs in ipairs({ KEYBOARD, GAMEPAD }) do
                        local what = table.concat({ look, lang, d[1], d[2], scale }, " ")
                        local l = line({ look = look, lang = lang, display = d, scale = scale, signs = signs })
                        eq(l.box[1] >= 0 and l.box[2] >= 0 and l.box[3] <= d[1] and l.box[4] <= d[2], true, what)
                        eq(#l.calls > 5, true, what .. ": words and signs")
                        for _, c in ipairs(l.calls) do
                            local x0, y0, x1, y1 = box_of(look, c)
                            eq(x0 >= l.box[1] and x1 <= l.box[3] and y0 >= l.box[2] - 1 and y1 <= l.box[4] + 1, true,
                                what .. ": " .. tostring(c.text or c.tag))
                        end
                    end
                end
            end
        end
    end
end)

test("the gamepad's cross is one sign for each two ways", function()
    local l, tags = line({ signs = GAMEPAD }), {}
    for _, c in ipairs(l.calls) do
        if c.fn == "key" then tags[#tags + 1] = c.tag end
    end
    table.sort(tags)
    eq(table.concat(tags, " "), "POV_LR POV_UD R_D R_R", "its signs")
end)

test("where the meter stands the line does not: beside it, else at the top, back in the middle when it is gone",
    function()
    local free = line({}).box
    local function at(meter)
        local b = line({ meter = meter }).box
        eq(b[3] <= meter[1] or b[1] >= meter[3] or b[4] <= meter[2] or b[2] >= meter[4], true, "clear of the meter")
        return b
    end
    eq(at({ 40, 300, 400, 700 })[1], free[1], "away from it: in the middle")
    eq(at({ 800, 700, 1160, 1080 })[1] > 1160, true, "in the middle: at the right")
    eq(at({ 1000, 700, 1900, 1080 })[3] < 1000, true, "at the right: at the left")
    local top = at({ 20, 600, 1900, 1080 })
    eq(top[4] < 200, true, "all along the bottom: at the top")
    near((top[1] + top[3]) / 2, 960, 1, "in the middle there")
    eq(line({ meter = { 0, 0, 1920, 1080 } }).box[1], free[1], "everywhere: where it always is")
end)

test("the mouse: each sign and word does what its key does", function()
    local function said(id)
        local a = line({ click = id }).actions
        return table.concat({ tostring(a.done), tostring(a.cancel), a.dx, a.dy }, " ")
    end
    eq(said("dd2dm_mdone"), "true false 0 0", "Done"); eq(said("dd2dm_mcancel"), "false true 0 0", "Cancel")
    eq(said("dd2dm_mleft"), "false false -1 0", "left"); eq(said("dd2dm_mright"), "false false 1 0", "right")
    eq(said("dd2dm_mup"), "false false 0 -1", "up"); eq(said("dd2dm_mdown"), "false false 0 1", "down")
    eq(said("nothing"), "false false 0 0", "nothing")
end)

i18n.set("en")
T.finish()
