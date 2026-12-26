package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local ui = require("stubs/ui").install()
local Native = require("stubs/native")
local Gfx = require("DD2DamageMeter/ui/gfx")
local SceneText = require("DD2DamageMeter/ui/scene_text")
local Skin = require("DD2DamageMeter/native/skin")

-- fn(rec) with the game's lists recorded.
local function recorded(fn)
    ui.reset()
    local rec = Native.install()
    local ok, err = pcall(fn, rec)
    rec.remove()
    if not ok then error(err, 0) end
end

test("one text in the game's own style, faded by alpha", function()
    recorded(function(rec)
        SceneText.draw(rec.back, 100, 50, "1 234", 0xFFB2DBEA, 15, 0.5)
        SceneText.draw(rec.back, 10, 20, "Гоблин", 0xFFFFFFFF, 14, nil, "menu", 12, 0.9)
        eq(#rec.calls, 2, "a call a text")
        local c = rec.calls[1]
        eq(c.fn, "text", "a text"); eq(c.style, "scene", "as all over the scene unless told")
        eq(c.alpha, 0.5, "its alpha"); eq(c.rest, nil, "no size to come to rest at"); eq(c.narrow, 1, "wide letters")
        eq(c.x, 100, "x"); eq(c.y, 50, "y"); eq(c.px, 15, "px"); eq(c.color, 0x99B2DBEA, "the colour, 60 % opaque")
        c = rec.calls[2]
        eq(c.style, "menu", "the style asked"); eq(c.color, 0xFFFFFFFF, "on leather the colour as given")
        eq(c.alpha, nil, "no alpha: not faded"); eq(c.rest, 12, "its resting size")
        eq(c.narrow, 0.9, "narrower letters")
    end)
end)

test("a smaller text goes lower to stand on the line of a larger one, 0.9 of a text's size under its top", function()
    for _, px in ipairs({ 12, 20, 29.5 }) do
        for _, small in ipairs({ 9, 12, 26 }) do
            near(SceneText.on_line(px, small) + 0.9 * small, 0.9 * px, 1e-9, small .. " beside " .. px)
        end
    end
end)

test("a number by a bar: each digit in a cell, in the one white", function()
    recorded(function(rec)
        rec.width = function(s, px)
            local w = 0
            for ch in s:gmatch(".") do w = w + (ch == "1" and 0.4 or ch == "7" and 0.6 or 0.5) end
            return w * px
        end
        near(SceneText.number_size("11 1", 10), 3 * 6 + 5, 1e-9, "three cells and a space")
        near(SceneText.number_size("77 7", 10), 3 * 6 + 5, 1e-9, "whatever the digits")
        eq(select(2, SceneText.number_size("77 7", 10)), 10, "as high as its size")
        local bar = {}
        SceneText.number(rec.back, 100, 50, "1 234", 15, 0.5, bar)
        SceneText.number(rec.back, 100, 50, "1 234", 15)
        eq(#rec.calls, 2, "one call a number")
        local c = rec.calls[1]
        eq(c.fn, "number", "in cells"); eq(c.style, "scene", "in the one shade")
        eq(c.color, 0x99F3FBFF, "in the one white, 60 % opaque"); eq(c.alpha, 0.5, "faded")
        eq(c.tie, bar, "goes with its bar")
        eq(rec.calls[2].alpha, nil, "no alpha given: not faded"); eq(rec.calls[2].tie, nil, "stays")
    end)
end)

test("the one opacity of the texts over the scene: read at each draw, a fainter colour is itself, the menus' too",
    function()
    local usual = SceneText.OPACITY
    eq(usual, 0.6, "that of the game's control hints")
    for _, case in ipairs({ { 1, 0xFF, 0xB3, 0x99 }, { 0.8, 0xCC, 0xB3, 0x99 }, { 0.6, 0x99, 0x99, 0x99 },
            { 0.3, 0x4D, 0x4D, 0x4D }, { 0, 0, 0, 0 } }) do
        SceneText.OPACITY = case[1]
        local ok, err = pcall(recorded, function(rec)
            for i, color in ipairs({ 0xFFF3FBFF, 0xB3F0FBFF, 0x99B6D6EC }) do
                local want = color & 0xFFFFFF | case[i + 1] << 24
                eq(SceneText.seen(color), want, "seen " .. i .. " at " .. case[1])
                rec.clear()
                SceneText.draw(rec.back, 0, 0, "a", color, 15)
                SceneText.draw(rec.back, 0, 0, "a", color, 15, nil, "menu")
                eq(rec.calls[1].color, want, "over the scene"); eq(rec.calls[2].color, color, "on leather")
            end
            eq(SceneText.seen(0), 0, "nothing stays nothing")
            rec.clear()
            SceneText.number(rec.back, 0, 0, "1", 15)
            eq(rec.calls[1].color >> 24, case[2], "a number")
        end)
        SceneText.OPACITY = usual
        if not ok then error(err, 0) end
    end
end)

test("the numbers at the hits have an opacity of their own, which no other text goes by", function()
    eq(SceneText.HIT_OPACITY, 0.8, "80 %: they are there for a moment, over the busiest part of the picture")
    for _, case in ipairs({ { 1, 0xFF, 0xB3 }, { 0.8, 0xCC, 0xB3 }, { 0.3, 0x4D, 0x4D }, { 0, 0, 0 } }) do
        eq(SceneText.seen(0xFFF3FBFF, case[1]), 0xF3FBFF | case[2] << 24, "seen at " .. case[1])
        eq(SceneText.seen(0xB3F0FBFF, case[1]), 0xF0FBFF | case[3] << 24, "a fainter one at " .. case[1])
    end
    local usual = SceneText.HIT_OPACITY
    SceneText.HIT_OPACITY = 0.1
    local ok, err = pcall(recorded, function(rec)
        SceneText.draw(rec.back, 0, 0, "a", 0xFFF3FBFF, 15)
        SceneText.number(rec.back, 0, 0, "1", 15)
        for i = 1, 2 do eq(rec.calls[i].color, 0x99F3FBFF, "60 % still") end
    end)
    SceneText.HIT_OPACITY = usual
    if not ok then error(err, 0) end
end)

test("a text is measured in the style it is drawn in, at the size it comes to rest at", function()
    recorded(function(rec)
        local asked = {}
        rec.width = function(s, px, style)
            asked[#asked + 1] = style
            return (style == "menu" and 2 or 1) * px
        end
        eq(SceneText.size("Гоблин", 10), 10, "over the scene")
        eq(SceneText.size("Гоблин", 10, "menu"), 20, "on leather")
        eq(SceneText.size("Гоблин", 10), 10, "over the scene again")
        eq(select(2, SceneText.size("Гоблин", 10)), 10, "height")
        local w, h = SceneText.size("Гоблин", 10, "menu", nil, 0.9)
        eq(w, 18, "narrower letters"); eq(h, 10, "as high")
        asked = {}
        SceneText.number_size("1", 10)
        eq(asked[1], "scene", "a number too")
    end)
    -- one that pops is asked with the glyphs of its resting size, or each frame would need a size of its own
    local real, got = Gfx.text_width, nil
    Gfx.text_width = function(s, px, style, rest)
        got = { px, style, rest }
        return 7
    end
    local ok, err = pcall(recorded, function() SceneText.size("9", 14, nil, 10) end)
    Gfx.text_width = real
    if not ok then error(err, 0) end
    eq(got[1], 14, "its size now"); eq(got[2], "scene", "style"); eq(got[3], 10, "its resting size")
end)

test("texts too long for their room get narrower letters of the same height, and are smaller only past a limit",
    function()
    local function fitted(long, room)
        local px, narrow = SceneText.fitted(20, long, room)
        return px, narrow, long * px / 20 * narrow
    end
    for _, long in ipairs({ 0, 60, 100 }) do
        local px, narrow = fitted(long, 100)
        eq(px, 20, "as high"); eq(narrow, 1, "as wide: " .. long)
    end
    for _, long in ipairs({ 101, 110, 125 }) do
        local px, narrow, w = fitted(long, 100)
        eq(px, 20, "as high: " .. long); near(narrow, 100 / long, 1e-9, "narrower"); near(w, 100, 1e-9, "all the room")
    end
    for _, long in ipairs({ 126, 200, 400 }) do
        local px, narrow, w = fitted(long, 100)
        eq(narrow, 0.8, "no narrower: " .. long); eq(px < 20, true, "smaller"); near(w, 100, 1e-9, "all the room")
    end
end)

test("the whites over the scene are one: the pawns' speech's", function()
    eq(SceneText.HUD.text, 0xFFF3FBFF, "the white"); eq(SceneText.HUD.dim, 0xB3F0FBFF, "the dimmer ones as they were")
    eq(SceneText.HUD.faint, 0x99F0FBFF, "faint")
end)

test("the font's numbers are those of the skin the game's texts are drawn with", function()
    near(SceneText.hud_px(100) * Skin.FONT_K, 100, 1e-9, "hud_px undoes Skin.FONT_K")
    -- the digits' middle is 0.822 of the font size down from the text's top, that TEXT_TOP above the y asked
    near(SceneText.MIDDLE, 0.822 * Skin.FONT_K - Skin.TEXT_TOP, 1e-9, "the middle goes with Skin.TEXT_TOP")
end)

test("a diamond: a filled one, r from its middle to each corner", function()
    local rec = require("stubs/native").install()
    SceneText.diamond(rec.window, 50, 40, 6, 0xFF112233)
    local calls = rec.calls_of("add_quad_filled")
    rec.remove()
    eq(#calls, 1, "one"); eq(calls[1].color or calls[1].col, 0xFF112233, "its colour")
    local at = {}
    for _, p in ipairs({ calls[1][1], calls[1][2], calls[1][3], calls[1][4] }) do at[#at + 1] = p[1] .. "," .. p[2] end
    eq(table.concat(at, " "), "50,34 56,40 50,46 44,40", "its corners")
end)

T.finish()
