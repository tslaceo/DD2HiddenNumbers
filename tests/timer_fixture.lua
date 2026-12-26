-- The player's HUD as the timers over his HP bar are drawn at it, for their tests (meal_time_ui_test.lua,
-- ailment_time_ui_test.lua). Sizes and places in units of the HUD, the display's height / 1080 px each.
--
--   Fixture.DISPLAYS                    { w, h } each
--   Fixture.LONG, Fixture.SHORT         the longest and the shortest HP bar there is in the game
--   Fixture.hud(d, width) -> bars       as gauges.player gives them on the display d
--   Fixture.signs(n, d) -> { { x, y } } the middles of `n` signs, from the left, as gauges.signs and gauges.icons do
--   Fixture.VITALS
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

function Fixture.digits(c)
    return c.x, c.y + 0.07 * c.px, c.x + Bounds.width(c.text, c.px) * (c.narrow or 1), c.y + 0.9 * c.px
end

function Fixture.over(c, cx, d)
    local unit = d[2] / 1080
    local x0, y0, x1, y1 = Fixture.digits(c)
    local gap = 985 * unit - y1                       -- from the ring's top
    if math.abs((x0 + x1) / 2 - cx) > 0.51 then return "not in the middle" end
    if gap < unit - 0.51 or gap > 2 * unit + 0.51 then return "not right over the ring: " .. gap / unit end
    if y0 < 972 * unit - 0.51 then return "too high: " .. y0 / unit end
    if x1 - x0 > 24 * unit then return "too wide: " .. (x1 - x0) / unit end
    return nil
end

return Fixture
