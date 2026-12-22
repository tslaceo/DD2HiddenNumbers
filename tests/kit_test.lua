-- The kit's native look (ui/kit.lua): what each piece draws, where, and what a change of the look forgets. Its imgui
-- look is tested with the windows drawn by it (journal_ui_test, journal_tabs_test, settings_window_test).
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
    Kit.new({ dl = rec.window, x = 0, y = 0, w = 400, h = 300, scale = 1 })
        :row({ { "a" } }, { fill = { C.vocation[1], 0.5 } })
    eq(#rec.calls_of("add_rect_filled_multi_color"), 1, "its gradient drawn")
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

test("a row: 26 px, its line inside of it, the texts over the line, the cells inside the row", function()
    native(function(rec, new)
        for _, scale in ipairs({ 0.6, 1, 1.45, 2 }) do
            rec.clear()
            local k = new({ scale = scale })
            k:row({ { "left" }, { "right", 60 * scale, align = "right" } })
            k:row({ { "next" } })
            eq(k:height(), 2 * 26 * scale, "two rows at " .. scale); eq(k.row_h, 26 * scale, "k.row_h")
            local line, left, right = rec.calls_of("line"), rec.find_text("left"), rec.find_text("right")
            eq(#line, 2, "a line each"); eq(line[1].x0, 100, "from its left"); eq(line[1].x1, 500, "to its right")
            eq(line[1].y >= 50 + 24 * scale - 1 and line[1].y + 2 <= 50 + 26 * scale + 1e-9, true, "at the row's foot")
            eq(left.x, 100, "no indent"); near(right.x + 5 * 7 * scale, 500, 1e-9, "right-aligned")
            near(left.y - 50, line[1].y - left.y - 14 * scale, 1e-9, "in the middle of what the line leaves")
        end
    end)
end)

test("a share: the colour's line at the row's foot and its light above, as long as the share; none for 0", function()
    native(function(rec, new)
        local k = new()
        k:filled(100, 50, 400, 26, C.vocation[2], 0.25)
        local light, line = rec.calls_of("add_rect_filled_multi_color")[1], rec.calls_of("add_rect_filled")[1]
        eq(light.x0, 100, "from the left"); eq(light.x1, 200, "a quarter"); eq(light.y1, 76, "down to the foot")
        eq(light.ul >> 24, 0, "clear at its top"); eq(light.br, light.bl, "even along the foot")
        eq(line.x1, 200, "the line as long"); eq(line.y0, 74, "2 px high"); eq(line.y1, 76, "at the foot")
        local top = math.max(line.color & 0xFF, (line.color >> 8) & 0xFF, (line.color >> 16) & 0xFF)
        eq(top, 230, "a dark vocation's colour glows")
        rec.clear()
        k:filled(100, 50, 400, 26, C.other, 0.5)
        eq(rec.calls_of("add_rect_filled")[1].color & 0xFFFFFF, C.other & 0xFFFFFF, "a grey stays that grey")
        rec.clear()
        k:filled(100, 50, 400, 26, C.vocation[2], 0); k:filled(100, 50, 400, 26, C.vocation[2], nil)
        k:filled(100, 50, 0, 26, C.vocation[2], 1)
        eq(#rec.calls, 0, "nothing for no share or no room")
        k:filled(100, 50, 400, 26, C.vocation[2], 7)
        eq(rec.calls_of("add_rect_filled")[1].x1, 500, "never past the row")
    end)
end)

test("a character's row: the crest, the cells over his bar; «?» without a job, no crest for the rest", function()
    native(function(rec, new)
        local k = new()
        k:fighter({ { "Guts" } }, "player", 2, 1, 0.5)
        k:fighter({ { "Ann" } }, "pawn", nil, 1, 0.25)
        k:fighter({ { "Leo" } }, "ally", nil, nil, 0.1)
        k:fighter({ { "Ogre" } }, "enemy", nil, nil, 3)
        eq(k:height(), 4 * 42, "42 px each")
        local crest, bar, name = rec.calls_of("crest"), rec.calls_of("gauge"), rec.find_text("Guts")
        eq(#crest, 2, "the party's only"); eq(crest[1].job, 2, "the archer's"); eq(crest[2].job, nil, "unknown: «?»")
        eq(#bar, 4, "a bar each"); eq(bar[1].x, name.x, "the name over the bar's start")
        eq(name.x > crest[1].x + crest[1].size, true, "after the crest")
        eq(name.y + 14 < bar[1].y, true, "above the bar")
        eq(bar[1].x + bar[1].w, 500, "to the row's right"); eq(bar[1].share, 0.5, "his share")
        eq(crest[1].y >= 50 and crest[1].y + crest[1].size <= 92, true, "the crest inside of the row")
        eq(bar[1].alpha, nil, "the party's in full"); eq(bar[3].alpha, 0.5, "an ally's grey faint")
        eq(bar[4].alpha, nil, "an enemy's in full"); eq(bar[4].share, 1, "a share is at most the whole")
        -- hardly any room: nothing raises, no bar of no width
        rec.clear()
        for _, w in ipairs({ 0, 20, 43, 60 }) do new({ w = w }):fighter({ { "Guts" } }, "player", 2, 1, 0.5) end
        for _, g in ipairs(rec.calls_of("gauge")) do eq(g.w > 0, true, "a bar has a width") end
    end)
end)

test("under imgui a character's row is the row filled in his colour, without native calls", function()
    local function shot(draw)
        ui.reset()
        Kit.reset()
        imgui.push_font_size(14)
        draw(Kit.new({ dl = imgui.get_window_draw_list(), x = 0, y = 0, w = 400, h = 300, scale = 1 }))
        imgui.pop_font_size()
        local out = {}
        for i, c in ipairs(ui.calls) do
            out[i] = table.concat({ c.fn, tostring(c.x or c.x0), tostring(c.y or c.y0), tostring(c.x1), tostring(c.y1),
                tostring(c.col), tostring(c.text) }, " ")
        end
        return table.concat(out, "\n")
    end
    local as_row = shot(function(k) k:row({ { "Guts" } }, { fill = { Kit.actor_color("player", 2, 1), 0.5 } }) end)
    eq(shot(function(k)
        k:fighter({ { "Guts" } }, "player", 2, 1, 0.5)
        k:crest("player", 2, 0, 0, 20); k:rule(0, 10, 5, 4)
    end), as_row, "the same calls")
    eq(as_row:find("Guts", 1, true) ~= nil, true, "something was drawn")
end)

test("a band: the crest, the title in its colour, the total at the right, a line under them", function()
    native(function(rec, new)
        local k = new()
        k:band("heal", "Healing", "1 234")
        k:band({ mark = C.bronze, title = C.bronze, crest = 5 }, "Guts", "7")
        eq(k:height(), 2 * Kit.NATIVE.BAND_H, "34 px each")
        local title, total, line = rec.find_text("Healing"), rec.find_text("1 234"), rec.calls_of("line")
        eq(title.x, 100, "no indent"); eq(title.color, C.block.heal.title, "the block's colour")
        eq(total.x + 5 * 7, 500, "the total at the right"); eq(total.color, WHITE, "white")
        eq(total.y, title.y, "beside the title")
        eq(line[1].y > title.y + 14 and line[1].y < 84, true, "the line under them, inside the unit")
        eq(#rec.calls_of("add_rect_filled"), 0, "no band"); eq(rec.calls_of("crest")[1].job, 5, "the crest")
        eq(rec.find_text("Guts").x > rec.calls_of("crest")[1].x + rec.calls_of("crest")[1].size, true, "then the name")
        eq(line[2].x0, 100, "the line under both")
    end)
end)

test("tabs: a button's light is the button, every text inside of its own, also when there is no room", function()
    native(function(rec, new)
        ui.drawing_ui = true
        local labels, ids = { "Summary", "Enemies", "Skills" }, { "t1", "t2", "t3" }
        for _, w in ipairs({ 400, 170, 90 }) do
            for _, crests in ipairs({ false, { false, 2, 3 } }) do
                rec.clear()
                ui.clear_calls()
                for _, id in ipairs(ids) do ui.hovered[id] = true end
                ui.press("t2")
                local k = new({ interactive = true })
                eq(k:button_row(labels, ids, 2, 100, 60, w, crests or nil), 2, "the one clicked")
                local light, texts, last = rec.calls_of("select"), rec.calls_of("text"), nil
                eq(#light, 3, "one under the mouse each")
                for i, id in ipairs(ids) do
                    local b, l = button(id), light[i]
                    eq(l.x0, b.x, "x0"); eq(l.y0, b.y, "y0"); near(l.x1, b.x + b.w, 1e-9, "x1")
                    near(l.y1, b.y + b.h, 1e-9, "y1")
                    eq(last == nil or b.x >= last - 1e-9, true, "side by side")
                    last = b.x + b.w
                end
                eq(last <= 100 + w + Kit.TAB_PAD + 1e-9, true, "within the width and the reach of a button")
                for _, t in ipairs(texts) do
                    local inside = false
                    for _, id in ipairs(ids) do
                        local b = button(id)
                        if t.x >= b.x and t.x + #t.text * t.px / 2 <= b.x + b.w + 1e-9 then inside = true end
                    end
                    eq(inside, true, t.text .. " inside of its button at " .. w)
                end
                if w == 400 then
                    eq(rec.find_text("Enemies").color, WHITE, "the current bright")
                    eq(rec.find_text("Skills").color, FAINT, "another faint")
                    eq(#rec.calls_of("crest"), crests and 2 or 0, "the crests that are known")
                    if not crests then eq(rec.find_text("Summary").x, 100, "the first text at x") end
                end
            end
        end
        ui.drawing_ui = false
    end)
end)

test("tags: faint plates that wrap inside the width, each text on its plate; «no» for an empty list", function()
    native(function(rec, new)
        local list = {}
        for i = 1, 12 do list[i] = "Status " .. i end
        list[13] = ("very long "):rep(12)
        local k = new()
        k:tags("Weak", list, "weak"); k:tags("Immune", {}, "immune", "none")
        local plates, texts = rec.calls_of("add_rect_filled"), {}
        for _, t in ipairs(rec.calls_of("text")) do if t.px == 12 then texts[#texts + 1] = t end end
        eq(#plates, 13, "a plate a tag"); eq(#texts, 13, "a text a tag")
        local lines = {}
        for i, p in ipairs(plates) do
            eq(p.color >> 24, 0x73, "faint"); eq(p.x1 <= 500 + 1e-9, true, "inside: " .. i)
            eq(texts[i].x > p.x0 and texts[i].x + #texts[i].text * 6 <= p.x1 + 1e-9, true, "its text on it: " .. i)
            lines[p.y0] = true
        end
        local n = 0
        for _ in pairs(lines) do n = n + 1 end
        eq(k:height(), (n + 1) * 26, "as high as its lines, and one for the empty list")
        eq(rec.find_text("none").color, DIM, "said when there are none")
    end)
end)

test("spans: a space before a text is room, not a letter; a crest has its own; the measure is what is drawn", function()
    native(function(rec, new)
        local k = new()
        local list = { { crest = 3 }, { "Guts", C.text }, { "  · fire", C.dim }, { nil, C.dim } }
        local w = k:spans_width(list)
        k:spans(100, 60, w, list)
        local crest, name, types = rec.calls_of("crest")[1], rec.find_text("Guts"), rec.find_text("· fire")
        eq(crest.x, 100, "the crest first"); eq(types ~= nil, true, "without its spaces")
        eq(types.x, name.x + 4 * 7 + 2 * 7, "after the room of two spaces")
        near(types.x + utf8.len("· fire") * 7, 100 + w, 1e-9, "ends where the measure does")
        rec.clear()
        k:spans(100, 60, 10, list)
        eq(#rec.calls, 0, "no room for the crest: nothing")
    end)
end)

test("what a text was measured at is room enough for it, at any place and scale, in fractions of a pixel", function()
    native(function(rec, new)
        rec.width = Bounds.width
        local list = { { "75 000 HP · убит на 4:12 · добил ", C.dim }, { crest = 4 }, { "Torinald", C.text },
            { " · Вор", C.dim }, { "7 600 HP each", C.dim } }
        for _, scale in ipairs({ 0.6, 0.85, 1, 1.18, 1.45, 1.8, 2 }) do
            local k = new({ scale = scale })
            for _, px in ipairs({ 12 * scale, 13 * scale, 14 * scale }) do
                local w = k:spans_width(list, px)
                for i = 0, 60 do
                    rec.clear()
                    k:spans(100 + i * 17.3 - w, 60, w, list, px)
                    eq(table.concat(rec.texts(), "|"), "75 000 HP · убит на 4:12 · добил |Torinald|· Вор|7 600 HP each",
                        "all of them whole at " .. scale)
                end
                -- a title given what is left of a sum that has it in
                local title = "Hidden Numbers · Settings"
                local sum = 13.7 * scale + k:width(title, px) + 0.1 * scale + 7.3 * scale
                eq(k:fit(title, sum - 7.3 * scale - 0.1 * scale - 13.7 * scale, px), title, "the title whole")
                eq(#k:wrap2(title, k:width(title, px) - 1e-12, px), 1, "nor wrapped")
                eq(k:fit(title, k:width(title, px) - 0.5, px) ~= title, true, "half a pixel short is cut")
            end
        end
    end)
end)

test("a short row: the bar goes first, then the cells that give way; the numbers and words stay whole", function()
    native(function(rec, new)
        rec.width = Bounds.width
        for _, scale in ipairs({ 0.6, 1, 1.45 }) do
            local k = new({ scale = scale })
            local function cells()
                local list = { { "Урон от состояния", gives = true }, { bar = { C.bronze, 0.5 } },
                    { "×1,6", align = "right" }, { "хорошо" }, { "140 000", align = "right" } }
                for _, c in ipairs(list) do c.w = c[1] and k:width(c[1]) end
                return list
            end
            local others, label = 0, k:width("Урон от состояния")
            for _, c in ipairs(cells()) do others = others + (c.gives and 0 or c.w or 0) end
            others = others + 4 * 8 * scale -- the gaps
            for more = -label, 60 * scale, 3.7 * scale do
                local w = others + label + more
                rec.clear()
                new({ scale = scale, w = w }):row(cells())
                local at = string.format("%.1f px over at scale %.2f", more, scale)
                for _, s in ipairs({ "×1,6", "хорошо", "140 000" }) do
                    eq(rec.find_text(s) ~= nil, true, s .. " " .. at)
                end
                eq(rec.find_text("Урон от состояния") ~= nil, more >= 0, "the label whole when it has room: " .. at)
                local bar = rec.calls_of("gauge")[1]
                eq(bar ~= nil, more >= 12 * scale, "a bar only where it can say something: " .. at)
                if bar then near(bar.w, more, 1e-6, "it takes what is left: " .. at) end
                for _, c in ipairs(rec.calls) do
                    local x0, _, x1 = Bounds.box(c)
                    eq(x0 >= 100 - 1e-6 and x1 <= 100 + w + 1e-6, true, c.fn .. " inside the row: " .. at)
                end
            end
        end
    end)
end)

test("under imgui a short row shrinks all its fixed cells as before, whichever give way", function()
    local function shot(gives)
        ui.reset()
        Kit.reset()
        imgui.push_font_size(14)
        Kit.new({ dl = imgui.get_window_draw_list(), x = 0, y = 0, w = 150, h = 300, scale = 1 })
            :row({ { "A long label", w = 90, gives = gives }, { bar = { C.bronze, 0.5 } }, { "140 000", w = 60 } })
        imgui.pop_font_size()
        local out = {}
        for i, c in ipairs(ui.calls) do
            out[i] = c.fn .. " " .. tostring(c.x or c.x0) .. " " .. tostring(c.text or c.x1)
        end
        return table.concat(out, "\n")
    end
    eq(shot(true), shot(nil), "the same calls")
    eq(shot(nil):find("140 000", 1, true), nil, "the number is cut there")
    Kit.reset()
end)

test("under imgui, where widths are whole pixels, a text is cut as before", function()
    ui.reset()
    Kit.reset()
    imgui.push_font_size(14)
    local k = Kit.new({ dl = imgui.get_window_draw_list(), x = 0, y = 0, w = 400, h = 300, scale = 1 })
    local w = k:width("Torinald")
    eq(k:fit("Torinald", w), "Torinald", "room for it"); eq(k:fit("Torinald", w - 0.005), "Torin..", "no tolerance")
    imgui.pop_font_size()
    Kit.reset()
end)

test("pages hold whole pieces of the native heights", function()
    native(function(rec, new)
        local shown = {}
        for page = 1, 3 do
            rec.clear()
            local k = new({ h = 100, page = page })
            for i = 1, 7 do k:row({ { "row " .. i } }) end
            k:fighter({ { "row 8" } }, "player", 1, 1, 1)
            eq(k:pages(), 3, "three pages")
            for _, c in ipairs(rec.calls_of("text")) do
                shown[#shown + 1] = c.text
                eq(c.y >= 50 and c.y + 14 <= 150, true, c.text .. " inside")
            end
            for _, c in ipairs(rec.calls_of("line")) do eq(c.y + 2 <= 150, true, "a line inside") end
        end
        eq(table.concat(shown, " "), "row 1 row 2 row 3 row 4 row 5 row 6 row 7 row 8", "each once, in order")
    end)
end)

test("a third member's bar and fill are the darker ones of his vocation, the first two's as bright as ever", function()
    native(function(rec, new)
        local bars, edges = {}, {}
        for shade = 1, 3 do
            rec.clear()
            local k = new()
            k:fighter({ { "Yves" } }, "pawn", 3, shade, 0.5)
            k:row({ { "Yves" } }, { fill = { Kit.actor_color("pawn", 3, shade), 0.5, Kit.bar_bright("pawn", shade) } })
            bars[shade] = rec.calls_of("gauge")[1]
            for _, r in ipairs(rec.calls_of("add_rect_filled")) do edges[shade] = r.color end
        end
        local function top(color) return math.max(color & 0xFF, (color >> 8) & 0xFF, (color >> 16) & 0xFF) end
        eq((bars[1].bright or 1) .. " " .. (bars[2].bright or 1), "1 1", "the first two in full")
        near(bars[3].bright, 0.7, 1e-9, "the third's bar darker")
        eq(top(edges[1]) .. " " .. top(edges[2]) .. " " .. top(edges[3]), "230 230 161", "the light of a row the same")
        eq(edges[2] ~= edges[1], true, "the second's paler")
        eq(Kit.bar_bright("ally", 3), 1, "nobody else has shades")
    end)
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
