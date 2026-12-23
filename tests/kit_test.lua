-- The kit (ui/kit.lua): its colours, what each piece draws in the game's look, where, and what a change of the look
-- forgets. Its imgui look is tested with the windows drawn by it too (journal_ui_test, settings_window_test).
package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local ui = require("stubs/ui").install()
local Gfx = require("DD2DamageMeter/ui/gfx")
local Kit = require("DD2DamageMeter/ui/kit")
local SceneText = require("DD2DamageMeter/ui/scene_text")
local Native = require("stubs/native")
local Bounds = require("window_bounds")

local C = Kit.COLORS
local WHITE, DIM = 0xFFF3FBFF, 0xC8B6D6EC -- the menus' white and beige

-- `fn(rec, new)` with the game drawing; new(over) -> a kit of 400 × 300 px at 100, 50, its base font size pushed as its
-- caller has to; a text is half its size a letter wide.
local function native(fn)
    ui.reset()
    local rec = Native.install()
    local function new(over)
        local o = { dl = rec.window, x = 100, y = 50, w = 400, h = 300, scale = 1 }
        for k, v in pairs(over or {}) do o[k] = v end
        Gfx.imgui.push_font_size(14 * o.scale)
        return Kit.new(o)
    end
    local ok, err = pcall(fn, rec, new)
    rec.remove()
    Kit.reset()
    if not ok then error(err, 0) end
end

test("widths are kept within an epoch and dropped with the next one", function()
    native(function(rec, new)
        local asked = 0
        rec.width = function(s, px)
            asked = asked + 1
            return #s * px
        end
        eq(new():width("abc"), 42, "measured"); eq(new():width("abc"), 42, "again")
        eq(asked, 1, "asked once")
        rec.width = function(s, px) return 2 * #s * px end
        eq(new():width("abc"), 42, "kept while the epoch is the same")
        Gfx.fake(rec) -- grows the epoch
        eq(new():width("abc"), 84, "measured again")
    end)
end)

test("texts in the menus' style and colours, at the size asked for", function()
    native(function(rec, new)
        local k = new()
        k:text(1, 2, C.text, "a"); k:text(1, 2, C.dim, "b", 20); k:text(1, 2, C.enemy, "c"); k:text(1, 2, C.text, "")
        local a, b, c = rec.find_text("a"), rec.find_text("b"), rec.find_text("c")
        eq(a.fn, "text", "the native call"); eq(a.style, "menu", "style"); eq(a.px, 14, "the base size")
        eq(a.color, WHITE, "white"); eq(b.color, DIM, "beige"); eq(b.px, 20, "its own size")
        eq(c.color, C.enemy, "a colour that says something stays"); eq(#rec.calls, 3, "nothing for an empty text")
        eq(#ui.calls_of("push_font_size"), 1, "no font size pushed for them")
    end)
end)

test("a line: the menu's bronze one, imgui's a pixel high; none without a length", function()
    native(function(rec, new)
        new():line(110, 300, 70)
        new():line(110, 110, 70)
        local line = rec.calls_of("line")
        eq(#line, 1, "one"); eq(line[1].x0 .. " " .. line[1].x1 .. " " .. line[1].y, "110 300 70", "its place")
    end)
    ui.reset()
    local k = Kit.new({ dl = imgui.get_window_draw_list(), x = 0, y = 0, w = 400, h = 300 })
    k:line(110, 300, 70)
    local r = ui.find("add_rect_filled")
    eq(r.x0 .. " " .. r.y0 .. " " .. r.x1 .. " " .. r.y1, "110 70 300 71", "imgui's"); eq(r.col, C.border, "its colour")
end)

test("what is selected: the menu's light, or a lighter box with a mark, as strong as alpha says", function()
    native(function(rec, new)
        new():selected(110, 60, 300, 90, C.bronze, 0.5)
        new():selected(110, 60, 110, 90)
        local light = rec.calls_of("select")
        eq(#light, 1, "none without a size"); eq(light[1].alpha, 0.5, "at half")
    end)
    ui.reset()
    local k = Kit.new({ dl = imgui.get_window_draw_list(), x = 0, y = 0, w = 400, h = 300 })
    k:selected(110, 60, 300, 90, C.bronze)
    k:selected(110, 60, 300, 90, C.bronze, 0.5)
    local r = ui.calls_of("add_rect_filled")
    eq(#r, 4, "a box and a mark each"); eq(r[1].col, C.selected, "the box"); eq(r[2].col, C.bronze, "the mark")
    eq(r[2].x1 - r[2].x0, 3, "3 px")
    eq(r[3].col, SceneText.faded(C.selected, 0.5), "the box at half"); eq(r[4].col, SceneText.faded(C.bronze, 0.5), "")
end)

test("what a text was measured at is room enough for it, at any scale, in fractions of a pixel", function()
    native(function(rec, new)
        rec.width = Bounds.width
        for _, scale in ipairs({ 0.6, 0.85, 1, 1.18, 1.45, 1.8, 2 }) do
            local k = new({ scale = scale })
            for _, px in ipairs({ 12 * scale, 13 * scale, 14 * scale }) do
                -- a title given what is left of a sum that has it in
                local title = "Hidden Numbers · Settings"
                local sum = 13.7 * scale + k:width(title, px) + 0.1 * scale + 7.3 * scale
                eq(k:fit(title, sum - 7.3 * scale - 0.1 * scale - 13.7 * scale, px), title, "the title whole")
                eq(k:fit(title, k:width(title, px) - 0.5, px) ~= title, true, "half a pixel short is cut")
            end
        end
    end)
end)

test("under imgui, where widths are whole pixels, a text is cut as before", function()
    ui.reset()
    Kit.reset()
    imgui.push_font_size(14)
    local k = Kit.new({ dl = imgui.get_window_draw_list(), x = 0, y = 0, w = 400, h = 300, scale = 1 })
    local w = k:width("Torinald")
    eq(k:fit("Torinald", w), "Torinald", "room for it"); eq(k:fit("Torinald", w - 0.005), "Torin..", "no tolerance")
    eq(k:fit("Torinald", w - 0.005, nil, "…"), "Torina…", "another mark")
    eq(k:fit("abcdef", 10), "", "no room for «..»"); eq(k:fit("abcdef", 14), "..", "just «..»")
    imgui.pop_font_size()
    Kit.reset()
end)

test("a character's colours, tints and mixes", function()
    local thief = Kit.actor_color("pawn", 4, 1)
    eq(thief, C.vocation[4], "a party member: his vocation's colour")
    eq(Kit.actor_color("ally"), C.ally, "an ally"); eq(Kit.actor_color("other"), C.other, "Other")
    eq(Kit.actor_color("enemy"), C.enemy, "an enemy")
    local tint = Kit.tint(thief, 0.4)
    eq(tint >> 24, 255, "alpha kept")
    eq(Kit.actor_text("pawn", 4, 1), tint, "a name: the colour 40 % towards white")
    eq(Kit.actor_text("enemy"), C.enemy_label, "an enemy's name light purple")
    eq(Kit.actor_text("ally"), C.dim, "an ally's grey"); eq(Kit.actor_text("other"), C.dim, "Other's grey")
    eq(Kit.tint(0xFF000000, 1), 0xFFFFFFFF, "black all the way to white")
    eq(Kit.tint(0xFFFFFFFF, -1), 0xFF000000, "white all the way to black")
    eq(Kit.tint(0x80808080, 0), 0x80808080, "0: unchanged")
    eq(Kit.tint(0xFF000064, -0.5), 0xFF000032, "half way to black")
    eq(Kit.mix(0xFF000064, 0xFF0000C8, 0.5), 0xFF000096, "half way to another colour")
    eq(Kit.mix(0xFF102030, 0x10000000, 1), 0xFF000000, "all the way, its own alpha kept")
    eq(Kit.mix(0x80808080, 0xFFFFFFFF, 0), 0x80808080, "0: unchanged")
    near(Kit.bar_bright("pawn", 3), 0.7, 1e-9, "a third one's bar is the darker one")
    eq((Kit.bar_bright("pawn", 1) or 1) .. " " .. (Kit.bar_bright("player", 2) or 1), "1 1", "the first two's in full")
    eq(Kit.bar_bright("ally", 3), 1, "nobody else has shades")
end)

test("the window: the leather as tall as fill says, h when it says nothing; an error is its answer alone", function()
    native(function(rec)
        local function panel(fill, vine)
            rec.clear()
            return Kit.panel({ name = "w", missing = {}, vine = vine, fill = fill,
                place = function() return 10, 20, 400, 300, 1 end })
        end
        eq(panel(function(k) k:text(30, 40, C.text, "a"); return 120 end, 0.2), nil, "no error")
        local l, v = rec.calls_of("leather", "back")[1], rec.calls_of("corners", "back")[1]
        eq(l.x0 .. " " .. l.y0 .. " " .. l.x1 .. " " .. l.y1, "10 20 410 140", "its own height")
        eq(v.y1, 140, "the vines in its corners"); eq(v.size, 80, "a fifth of the width")
        panel(function() end)
        eq(rec.calls_of("leather")[1].y1, 320, "h"); eq(rec.calls_of("corners")[1].size, 0.145 * 400, "the usual vines")
        panel(function() return 60 end, 0.5)
        eq(rec.calls_of("corners")[1].size, 45, "a low window's vines are smaller than it")
        local fail, told = Gfx.fail, nil
        Gfx.fail = function(e) told = e end
        local err = panel(function(k) k:text(nil, 1, C.text, "a") end)
        Gfx.fail = fail
        eq(type(err), "string", "the message"); eq(told, nil, "the look is not given up here, without the part's name")
        eq(ui.balanced(), true, "balanced")
    end)
end)

test("a window over another one: its panel lies on its own list, under what it holds", function()
    local function panel(over, fill)
        ui.clear_calls()
        return Kit.panel({ name = "w", missing = {}, over = over, fill = fill,
            place = function() return 10, 20, 400, 300, 1 end })
    end
    native(function(rec)
        eq(panel(true, function(k) k:text(30, 40, C.text, "a"); return 120 end), nil, "no error")
        local said = {}
        for i, c in ipairs(rec.calls) do said[i] = c.fn .. " " .. c.layer end
        eq(table.concat(said, ", "), "leather window, corners window, text window", "the leather first")
        eq(rec.calls[1].y1, 320, "as high as the window: it is drawn before its content is known")
    end)
    ui.reset()
    for _, over in ipairs({ false, true }) do
        eq(panel(over, function(k) k:text(30, 40, C.text, "a") end), nil, "no error")
        eq(ui.find("begin_window")[3] & 8192, 8192, "never before REFramework's menu, whatever is clicked")
        local own = {}
        for _, c in ipairs(ui.calls) do
            if c.layer == "window" and c.fn:find("^add_") then own[#own + 1] = c end
        end
        eq(#own, over and 2 or 1, "on its own list")
        if over then
            eq(own[1].col, C.panel, "the panel, then the text")
            eq(own[1].x0 .. " " .. own[1].y0 .. " " .. own[1].x1 .. " " .. own[1].y1, "11 21 409 319", "in its edge")
        end
    end
end)

test("a window introduced: known to imgui by its name, with nothing to see and nothing for the mouse", function()
    ui.reset()
    ui.drawing_ui = true
    local border
    local begin = imgui.begin_window
    imgui.begin_window = function(...)
        border = ui.styles[#ui.styles]
        return begin(...)
    end
    Kit.introduce("w")
    imgui.begin_window = begin
    local w = ui.find("begin_window", "w")
    eq(w ~= nil, true, "begun"); eq(w[3] & 8192, 8192, "as the panel is, or its place in the order is another")
    eq(w[3] & 128, 128, "no background"); eq(border ~= nil, true, "its border has a colour of its own: none")
    eq(w[3] & 512, 512, "no mouse, with the menu open too"); eq(ui.balanced(), true, "ended")
end)

test("the mouse on a button: the menu's light over all of it in the game's look, a lighter box in imgui's", function()
    local function hover(k)
        k.interactive = true
        ui.hovered["##b"] = true
        k:button("##a", 110, 60, 50, 20)
        k:button("##b", 110, 90, 50, 20)
    end
    native(function(rec, new)
        hover(new())
        local light = rec.calls_of("select")
        eq(#light, 1, "on the one the mouse is on")
        eq(light[1].x0 .. " " .. light[1].y0 .. " " .. light[1].x1 .. " " .. light[1].y1, "110 90 160 110", "its place")
        eq(light[1].alpha > 0 and light[1].alpha < 0.5, true, "fainter than what is chosen")
        eq(#rec.calls_of("add_rect_filled"), 0, "no box")
    end)
    ui.reset()
    hover(Kit.new({ dl = imgui.get_window_draw_list(), x = 0, y = 0, w = 400, h = 300 }))
    local r = ui.calls_of("add_rect_filled")
    eq(#r, 1, "one box"); eq(r[1].col, C.hover, "its colour"); eq(r[1].y0, 90, "its place")
end)

test("imgui without a call for a window's size: the window takes the size of its content, which is all of it", function()
    ui.reset()
    local set, item, at = imgui.set_next_window_size, imgui.item_size, nil
    imgui.set_next_window_size = nil
    imgui.item_size = function(a, b)
        at = table.concat({ ui.cursor.x, ui.cursor.y, a[1], a[2], b[1], b[2] }, " ")
        return item(a, b)
    end
    local missing = {}
    local function panel()
        ui.clear_calls()
        return Kit.panel({ name = "w", missing = missing, fill = function() end,
            place = function() return 10, 20, 400, 300, 1 end })
    end
    local err = panel()
    local flags = ui.find("begin_window")[3]
    imgui.set_next_window_size = set
    local again, placed = panel(), at
    imgui.item_size = item
    eq(err, nil, "no error"); eq(again, nil, "nor later"); eq(missing.set_next_window_size, true, "noted")
    eq(flags & 64, 64, "it sizes itself"); eq(placed, "18 28 18 28 402 312", "from inside its padding, corner to corner")
    eq(#ui.calls_of("set_next_window_size"), 0, "not asked for again")
    at, missing = nil, {}
    eq(panel(), nil, "with the call"); eq(at, nil, "no content is needed")
    eq(ui.find("begin_window")[3] & 64, 0, "and it does not size itself")
end)

T.finish()
