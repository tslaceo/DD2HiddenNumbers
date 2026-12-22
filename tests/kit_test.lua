-- The kit (ui/kit.lua): its colours, what each piece draws in the game's look, where, and what a change of the look
-- forgets. Its imgui look is tested with the windows drawn by it too (journal_ui_test, settings_window_test).
package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local ui = require("stubs/ui").install()
local Gfx = require("DD2DamageMeter/ui/gfx")
local Kit = require("DD2DamageMeter/ui/kit")
local Native = require("stubs/native")
local Bounds = require("window_bounds")

local C = Kit.COLORS
local WHITE, DIM, FAINT = 0xFFF3FBFF, 0xC8B6D6EC, 0x99B6D6EC -- the menus' white and beiges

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

local function button(id)
    for _, b in ipairs(ui.calls_of("invisible_button")) do if b.id == id then return b end end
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

test("a call missing under one look is not missing under the other, either way", function()
    local function imgui_band(dl)
        Kit.new({ dl = dl, x = 0, y = 0, w = 400, h = 300, scale = 1 }):band("damage", "Title", "1")
    end
    local tried, filled = 0, 0
    local broken = { add_text = function() end, add_rect_filled = function() filled = filled + 1 end,
        add_rect_filled_multi_color = function()
            tried = tried + 1
            error("no gradient")
        end }
    ui.reset()
    Kit.reset()
    imgui.push_font_size(14)
    imgui_band(broken)
    imgui_band(broken)
    eq(tried, 1, "imgui's gradient tried once"); eq(T.str(Kit.missing()), "add_rect_filled_multi_color", "noted")
    eq(filled > 4, true, "steps in its place")
    local rec = Native.install()
    eq(#Kit.missing(), 0, "the game's look starts with nothing missing")
    rec.remove()
    imgui_band(broken)
    eq(tried, 2, "and imgui's is tried again when it is back")
    imgui.pop_font_size()
    Kit.reset()
end)

test("texts in the menus' style and colours, at the size asked for", function()
    native(function(rec, new)
        local k = new()
        k:text(1, 2, C.text, "a"); k:text(1, 2, C.dim, "b", 20); k:text(1, 2, C.ok, "c"); k:text(1, 2, C.text, "")
        local a, b, c = rec.find_text("a"), rec.find_text("b"), rec.find_text("c")
        eq(a.fn, "text", "the native call"); eq(a.style, "menu", "style"); eq(a.px, 14, "the base size")
        eq(a.color, WHITE, "white"); eq(b.color, DIM, "beige"); eq(b.px, 20, "its own size")
        eq(c.color, C.ok, "a colour that says something stays"); eq(#rec.calls, 3, "nothing for an empty text")
        eq(#ui.calls_of("push_font_size"), 1, "no font size pushed for them")
    end)
end)

test("a band: the title in its colour, the total at the right, a line under them", function()
    native(function(rec, new)
        local k = new()
        k:band("heal", "Healing", "1 234")
        k:band({ mark = C.bronze, title = C.bronze }, "Guts", "7")
        eq(k:height(), 2 * Kit.NATIVE.BAND_H, "34 px each")
        local title, total, line = rec.find_text("Healing"), rec.find_text("1 234"), rec.calls_of("line")
        eq(title.x, 100, "no indent"); eq(title.color, C.block.heal.title, "the block's colour")
        eq(total.x + 5 * 7, 500, "the total at the right"); eq(total.color, WHITE, "white")
        eq(total.y, title.y, "beside the title")
        eq(line[1].y > title.y + 14 and line[1].y < 84, true, "the line under them, inside the unit")
        eq(#rec.calls_of("add_rect_filled"), 0, "no band")
        eq(rec.find_text("Guts").color, C.bronze, "colours of its own")
        eq(line[2].x0, 100, "the line under both")
    end)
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

test("pieces fill a page, then the next", function()
    ui.reset()
    local dl = imgui.get_window_draw_list()
    local drawn = {}
    local k = Kit.new({ dl = dl, x = 10, y = 100, w = 300, h = 50, scale = 1, page = 2 })
    eq(k.px, 14, "base font"); eq(k.x, 10, "x"); eq(k.y, 100, "y"); eq(k.w, 300, "w")
    for i = 1, 5 do
        eq(k:fits(20), i % 2 == 1 and i == 1 or i % 2 == 0, "room for piece " .. i)
        k:unit(20, function(x, y, w) drawn[#drawn + 1] = { i = i, x = x, y = y, w = w } end)
    end
    eq(k:pages(), 3, "two pieces a page"); eq(k:height(), 20, "the last page 20")
    eq(#drawn, 2, "only page 2 drawn")
    eq(drawn[1].i, 3, "the third piece first"); eq(drawn[1].y, 100, "at the top")
    eq(drawn[2].i, 4, "then the fourth"); eq(drawn[2].y, 120, "under it")
    eq(drawn[1].x, 10, "x"); eq(drawn[1].w, 300, "w")
    -- a piece taller than the page takes a page of its own
    k = Kit.new({ dl = dl, x = 0, y = 0, w = 100, h = 50, scale = 1, page = 1 })
    k:unit(80)
    k:unit(10)
    eq(k:pages(), 2, "tall piece alone")
    eq(Kit.new({ dl = dl, x = 0, y = 0, w = 100, h = 50, scale = 1, page = 1 }):pages(), 1, "an empty kit: one page")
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

T.finish()
