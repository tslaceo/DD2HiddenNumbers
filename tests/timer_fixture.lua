-- The player's HUD as the timers over his HP bar are drawn at it, for their tests (meal_time_ui_test.lua,
-- ailment_time_ui_test.lua). Sizes and places in units of the HUD, the display's height / 1080 px each.
--
--   Fixture.DISPLAYS                    { w, h } each
--   Fixture.LONG, Fixture.SHORT         the longest and the shortest HP bar there is in the game
--   Fixture.hud(d, width) -> bars       as gauges.player gives them on the display d
--   Fixture.signs(n, d) -> { { x, y } } the middles of `n` signs, from the left, as gauges.signs and gauges.icons do
--   Fixture.VITALS
--   Fixture.width(s, px) -> number      a text's width: the digits and the letters of the minutes as the game's face
--                                       has them, the rest as Bounds.width; for rec.width
--   Fixture.digits(c) -> x0, y0, x1, y1 where the digits of a text drawn (stubs/native.lua's record) are, in px
--   Fixture.over(c, cx, d) -> nil | what is wrong with the number `c` over the sign whose middle is at cx px
local Bounds = require("window_bounds")

local Fixture = {}

Fixture.DISPLAYS = { { 1024, 768 }, { 1280, 720 }, { 1600, 900 }, { 1920, 1080 }, { 2560, 1440 }, { 3440, 1440 },
    { 3840, 2160 }, { 5120, 1440 } }
Fixture.LONG, Fixture.SHORT = 780, 379
Fixture.VITALS = { hp = 3030.84, hp_max = 3030.84, hp_full = 3100, sp = 1202, sp_max = 1300, sp_full = 1300 }

-- Places across are squeezed by the display's width, sizes are not. The bars and the row of signs have their middle in
-- the display's.
local function squeeze(d) return (1920 / 1080) / (d[1] / d[2]) end

function Fixture.hud(d, width)
    local x = 960 - width / 2 * squeeze(d)
    return { hp = { x = x, y = 1010, width = width, height = 7 },
        sp = { x = x, y = 1026.6, width = width, height = 6 }, alpha = 1 }
end

function Fixture.signs(n, d)
    local list = {}
    for i = 1, n do list[i] = { x = 960 + (i - (n + 1) / 2) * 24 * squeeze(d), y = 996 } end
    return list
end

-- Read in the game, in Russian, on 2026-12-25, in font sizes.
local FACE = { ["0"] = 0.5976, ["1"] = 0.504, ["2"] = 0.5511, ["3"] = 0.5202, ["4"] = 0.4965, ["5"] = 0.5809,
    ["6"] = 0.589, ["7"] = 0.5996, ["8"] = 0.5515, ["9"] = 0.5733, m = 0.9741, ["м"] = 0.6866 }
local FONT_K = 1.2 -- the font size of a text asked at 1 px

function Fixture.width(s, px)
    local w = 0
    for _, cp in utf8.codes(s) do
        local c = utf8.char(cp)
        w = w + (FACE[c] and FACE[c] * px * FONT_K or Bounds.width(c, px))
    end
    return w
end

function Fixture.digits(c)
    -- a number has its digits in cells as wide as the widest one
    local text = c.fn == "number" and c.text:gsub("%d", "7") or c.text
    return c.x, c.y + 0.07 * c.px, c.x + Fixture.width(text, c.px) * (c.narrow or 1), c.y + 0.9 * c.px
end

function Fixture.over(c, cx, d)
    local unit = d[2] / 1080
    local x0, y0, x1, y1 = Fixture.digits(c)
    local gap = 985 * unit - y1                       -- from the ring's top
    if math.abs((x0 + x1) / 2 - cx) > 0.51 then return "not in the middle" end
    if gap < 1 or math.abs(gap - 2.5 * unit) > 0.51 then return "not right over the ring: " .. gap / unit end
    if y0 < 972.75 * unit - 0.51 then return "too high: " .. y0 / unit end
    if x1 - x0 > 24 * unit then return "too wide: " .. (x1 - x0) / unit end
    return nil
end

return Fixture
