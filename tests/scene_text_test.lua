package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local ui = require("stubs/ui").install()
local Native = require("stubs/native")
local Gfx = require("DD2DamageMeter/ui/gfx")
local SceneText = require("DD2DamageMeter/ui/scene_text")
local Skin = require("DD2DamageMeter/native/skin")

-- fn(rec) while the game draws the mod; the frame after it is imgui's again, also after an error.
local function natively(fn)
    ui.reset()
    local rec = Native.install()
    local ok, err = pcall(fn, rec)
    rec.remove()
    if not ok then error(err, 0) end
end

test("imgui: the shadow, eight copies of the outline and the text; the sizes and the reach as asked", function()
    ui.reset()
    SceneText.reset()
    local dl = Gfx.imgui.get_background_draw_list()
    SceneText.draw(dl, 100, 50, "1 234", 0xFFB2DBEA, 15, 0.5)
    eq(#ui.calls_of("add_text"), 10, "ten texts")
    eq(SceneText.reach(15), 1, "the outline's reach")
    eq(select(2, SceneText.reach(15)), 2, "the shadow's")
    eq(SceneText.hud_px(18), 18, "the size asked is the size drawn")
end)

test("native: one text in the game's own style, faded by alpha", function()
    natively(function(rec)
        SceneText.draw(rec.back, 100, 50, "1 234", 0xFFB2DBEA, 15, 0.5)
        SceneText.draw(rec.back, 10, 20, "Гоблин", 0xFFFFFFFF, 14, nil, "menu")
        eq(#rec.calls, 2, "a call a text")
        local c = rec.calls[1]
        eq(c.fn, "text", "the native text"); eq(c.style, "scene", "as all over the scene unless told")
        eq(c.alpha, 0.5, "its alpha")
        eq(c.x, 100, "x"); eq(c.y, 50, "y"); eq(c.px, 15, "px"); eq(c.color, 0xFFB2DBEA, "the colour as given")
        eq(rec.calls[2].style, "menu", "the style asked"); eq(rec.calls[2].alpha, nil, "no alpha: opaque")
        eq(#ui.calls_of("add_text"), 0, "nothing from imgui")
    end)
end)

test("a number by a bar: imgui draws it as any text; the game each digit in a cell, in the one white", function()
    ui.reset()
    SceneText.reset()
    ui.char_w = 9
    local dl = Gfx.imgui.get_background_draw_list()
    SceneText.number(dl, 100, 50, "1 234", 0xFFB2DBEA, 15, 0.5)
    eq(#ui.calls_of("add_text"), 10, "imgui: the shadow, the outline, the text")
    eq(SceneText.number_size("1 234", 15), SceneText.size("1 234", 15), "imgui: as wide")
    natively(function(rec)
        rec.width = function(s, px)
            local w = 0
            for ch in s:gmatch(".") do w = w + (ch == "1" and 0.4 or ch == "7" and 0.6 or 0.5) end
            return w * px
        end
        near(SceneText.number_size("11 1", 10), 3 * 6 + 5, 1e-9, "three cells and a space")
        near(SceneText.number_size("77 7", 10), 3 * 6 + 5, 1e-9, "whatever the digits")
        eq(select(2, SceneText.number_size("77 7", 10)), 10, "as high as its size")
        local full = SceneText.NUMBERS_OPACITY
        for _, opacity in ipairs({ 1, 0.6 }) do
            rec.clear()
            SceneText.NUMBERS_OPACITY = opacity
            local ok, err = pcall(function()
                SceneText.number(rec.back, 100, 50, "1 234", 0xFFB2DBEA, 15, 0.5)
                SceneText.number(rec.back, 100, 50, "1 234", 0xFFB2DBEA, 15)
            end)
            SceneText.NUMBERS_OPACITY = full
            if not ok then error(err, 0) end
            eq(#rec.calls, 2, "one call a number")
            local c = rec.calls[1]
            eq(c.fn, "number", "in cells"); eq(c.style, "scene", "in the one shade")
            eq(c.color, 0xFFF3FBFF, "in the one white"); near(c.alpha, 0.5 * opacity, 1e-9, "faded, at " .. opacity)
            near(rec.calls[2].alpha, opacity, 1e-9, "no alpha given, at " .. opacity)
        end
        eq(full, 1, "opaque for now")
    end)
end)

test("native: no copies to reach past the text; over the scene the game's font comes out the size asked", function()
    natively(function()
        local outline, shadow = SceneText.reach(30)
        eq(outline, 0, "no outline"); eq(shadow, 0, "no shadow")
        near(SceneText.hud_px(18) * 1.2, 18, 1e-9, "the facade draws 1.2 times the size asked")
    end)
end)

test("native: a text is measured in the style it is drawn in, at the size it comes to rest at", function()
    natively(function(rec)
        local asked = {}
        rec.width = function(s, px, style)
            asked[#asked + 1] = style
            return (style == "menu" and 2 or 1) * px
        end
        eq(SceneText.size("Гоблин", 10), 10, "over the scene")
        eq(SceneText.size("Гоблин", 10, "menu"), 20, "on leather")
        eq(SceneText.size("Гоблин", 10), 10, "over the scene again")
        eq(select(2, SceneText.size("Гоблин", 10)), 10, "height")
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
    local ok, err = pcall(natively, function() SceneText.size("9", 14, nil, 10) end)
    Gfx.text_width = real
    if not ok then error(err, 0) end
    eq(got[1], 14, "its size now"); eq(got[2], "scene", "style"); eq(got[3], 10, "its resting size")
end)

test("the whites over the scene are one: the pawns' speech's", function()
    eq(SceneText.HUD.text, 0xFFF3FBFF, "the white"); eq(SceneText.HUD.dim, 0xB3F0FBFF, "the dimmer ones as they were")
    eq(SceneText.HUD.faint, 0x99F0FBFF, "faint")
end)

test("the sizes measured are dropped when the epoch grows: another renderer, a glyph learned", function()
    ui.reset()
    SceneText.reset()
    ui.char_w = 9
    -- the width of four letters, measured or remembered, at 14 px pushed
    local function width()
        Gfx.imgui.push_font_size(14)
        local w = SceneText.size("abcd", 14)
        Gfx.imgui.pop_font_size()
        return w
    end
    eq(width(), 36, "imgui's width")
    ui.char_w = 10
    eq(width(), 36, "kept within the epoch")
    ui.char_w = 9
    local rec = Native.install()
    eq(width(), 28, "the game's font has its own")
    rec.width = function(s, px) return utf8.len(s) * px end
    eq(width(), 56, "whose widths the facade keeps itself")
    rec.remove()
    eq(width(), 36, "and imgui's again")
end)

test("the font's numbers are those of the skin the game's texts are drawn with", function()
    natively(function()
        near(SceneText.hud_px(100) * Skin.FONT_K, 100, 1e-9, "hud_px undoes Skin.FONT_K")
    end)
    -- the digits' middle is 0.822 of the font size down from the text's top, that TEXT_TOP above the y asked
    near(SceneText.MIDDLE, 0.822 * Skin.FONT_K - Skin.TEXT_TOP, 1e-9, "the middle goes with Skin.TEXT_TOP")
end)

T.finish()
