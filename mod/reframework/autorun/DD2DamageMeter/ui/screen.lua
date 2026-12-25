-- The mod's full screen, made as the game's own System menu: its leather with the torn sheets, the title, the first
-- column (the fight journal, the settings), the light under what is chosen, the hints of the keys. What a column has in
-- it is drawn by ui/screen_settings.lua and ui/screen_journal.lua, the question before a reset by ui/screen_dialog.lua.
-- No game logic; the state is another's (screen_view.lua), only what moves is kept here, in state.motion.
--
-- Everything is laid out in the units of the game's menus, 1920 x 1080 of them. The picture of the game holds as many
-- pixels a unit as fit both ways, the field stands in its middle, and the leather goes on to its edges: so every
-- display has the same layout. A font size here is the game's own.
--
--   Screen.draw(state) -> hits, err, example_err, page_err    one frame, in the game's look alone. Never raises. state = {
--     at          where the choice is: { root = "journal" | "settings", depth = 1 (the first column) | 2 (the second) |
--                 3 (inside), settings = SettingsView.place's, fight, tab, sel, dialog = nil | { id = "reset" |
--                 "start_over", yes } }
--     model       SettingsView.build's
--     hints       { { word, action... } }, as they are read from the left, one word for one key or for pairs of them;
--                 none while a dialog is up
--     sign        sign(vk) -> tag | nil, name: the sign of the key, or of the gamepad's button that does the same. An
--                 action is asked for by the key it has: Screen.KEYS[action]
--     key_sign    the same for the keys that are values of the settings (nil: sign)
--     waiting     the key of the row that waits for a new key, pad: whether it was asked for with the gamepad
--     motion      a table kept by the caller as long as the screen is open; a new one: nothing is on its way. Its
--                 `fights` is where the journal's list was: nil as the journal is opened anew
--     t           seconds, also under a pause
--     journal     the journal's model (ui/screen_journal.lua)
--     pictured }  the settings, for the sliders and the example
--   hits = { { id, x0, y0, x1, y1 } } what the mouse can choose, in pixels of the picture, the topmost last:
--     "root:journal", "root:settings", "page:<id>", "row:<key>", "cell:<row key>:<1|2>", "less" and "more" (the arrows
--     of the chosen row), "yes", "no", and the journal's own. With a dialog up only its two answers
--   err           the message of an error caught: the frame is not whole, the screen is to be closed
--   example_err   the message of an error of the live example alone, which is then not there
--   page_err      the same of a page of the journal: the list of the fights, the summary beside it, the opened fight
--   Screen.KEYS   { [action] = virtual key code }
--   Screen.hint_line(hints, sign, place)    one line of such hints by itself, over whatever is there, `sign` as above.
--                 place(w, k, pw, ph) -> right, middle    where its right end and its middle go, in pixels of the
--                 picture, by its width, the pixels a unit takes and the picture's size; what lies under it can be
--                 drawn there. Raises what goes wrong
--
-- The page itself (leather, sheets, ornament, the hole for the example) is told to Gfx.page each frame; who closes the
-- screen tells it nil. Its ornament and the lines beside it lie over the background list and under the window's: on the
-- first is the title alone, all else is on the second.
--
-- The brush `b` the parts are handed; every place in units, `middle` the middle of the box the game would give a text:
--   b.k, b.x, b.y, b.dl     pixels a unit, the field's corner, the list;  b.hits
--   b.pen, b.key_pen        pens (ui/journal_pen.lua) whose unit is this one and whose corner is the field's
--   b:width(s, size);  b:fit(s, w, size) -> s, cut with "…"
--   b:text(x, middle, s, size, color[, w]) -> where it ends;  b:right(...) -> where it starts;  b:centre(...)
--   b:rect(x0, y0, x1, y1, color);  b:line(kind, x0, x1, y[, alpha]);  b:upright(x, y0, y1[, alpha])
--   b:picture(name, cx, cy, w, h, color[, alpha, turn])
--   b:sign(pen, vk, cx, middle, size[, room]);  b:sign_width(pen, vk, size)
--   b:hit(id, x0, y0, x1, y1)
--   b:light(what, x0, y0, x1, y1)    the light under a row whose rectangle this is; it flies there when `what` is
--                                    another one than a frame ago
local Gfx = require("DD2DamageMeter/ui/gfx")
local Kit = require("DD2DamageMeter/ui/kit")
local Pen = require("DD2DamageMeter/ui/journal_pen")
local Skin = require("DD2DamageMeter/native/skin")
local SceneText = require("DD2DamageMeter/ui/scene_text")
local ScreenSettings = require("DD2DamageMeter/ui/screen_settings")
local ScreenJournal = require("DD2DamageMeter/ui/screen_journal")
local ScreenDialog = require("DD2DamageMeter/ui/screen_dialog")
local i18n = require("DD2DamageMeter/i18n")

local imgui = Gfx.imgui
local faded = SceneText.faded

local Screen = {}

local W, H = 1920, 1080
local FRAME = 1 / 60                       -- the times are the game's, counted in its frames
local SLIDE, FLY = 11 * FRAME, 3 * FRAME
local BREATH, BRIGHT, DIM = 3.0, 0x40 / 255, 0x20 / 255

-- The game's colours of its menus (ImU32, 0xAABBGGRR).
local WHITE, GREY, SAND = 0x99F3FBFF, 0x59F3FBFF, 0x99B6D6EC

local TITLE, TITLE_X, TITLE_Y, TITLE_SIZE = "Hidden Numbers", 93, 83.5, 42
-- The first column: its rows, the chosen one's light, the line down its left side; what goes on under that is the stem
-- of the red ornament, a part of the page.
local ROOT_X, ROOT_TEXT, ROOT_W, TOP, STEP, ROOT_SIZE = 112, 118, 242, 166, 64, 28
local ROOT_LIT_W, ROOT_LIT_Y0, ROOT_LIT_Y1 = 256, 2, 62
local ROOT_LINES, ROOT_LINE_W, ROOT_ROOM = { 108, 109, 106 }, 334, 313  -- where each line begins; a text's room
local SIDE_Y0, SIDE_Y1 = 158, 318
local ROOTS = { { "journal", "setting_fight_journal" }, { "settings", "settings_title" } }
local ROOT_GONE = 0.6                      -- of the way inside: from there on it is not seen
-- The torn sheets' left edges: the second column's, the third's; how far that one goes, and the second column with it.
local SHEET_2, SHEET_3, FAR, NEAR = 461, 864, 680, 392
-- The light is so much larger, all round, than the box it is given.
local LIGHT_OUT = 4
local HINT_RIGHT, HINT_Y, HINT_SIZE, HINT_GAP, HINT_APART, HINT_PAIR = 1824, 1002, 18, 7, 9, 4

-- F, the right mouse button by its key (Backspace), R, Del.
Screen.KEYS = { enter = 0x46, back = 0x08, reset = 0x52, reset_all = 0x2E, up = 0x26, down = 0x28, left = 0x25,
    right = 0x27, newer = 0x21, older = 0x22 }

-- Movement ------------------------------------------------------------------------------------------

local function clamp(v) return math.max(0, math.min(1, v)) end

-- How far the columns are on their way from the second (0) to the inside (1).
local function slide(m, goal, t)
    local way = math.max(0, t - (m.at or t)) / SLIDE
    if m.p == nil then m.p = goal end
    if goal > m.p then m.p = math.min(goal, m.p + way) else m.p = math.max(goal, m.p - way) end
    if math.abs(goal - m.p) < 1e-6 then m.p = goal end -- the frames' times add up to a hair less
    m.at = t
    return m.p
end

local EDGES = { "x0", "y0", "x1", "y1" }

-- Where the light is now: `to` is where it belongs, `what` it lies under. On something else than a frame ago it sets
-- off from where it is, also when that belongs to a column that moves.
local function fly(m, what, to, t)
    local s = m.strip
    if s == nil then
        s = { what = what, since = -math.huge, from = to }
        m.strip, m.breath = s, t
    elseif s.what ~= what or t < s.since then
        s.what, s.since, s.from = what, t, { x0 = s.x0, y0 = s.y0, x1 = s.x1, y1 = s.y1 }
    end
    local k = clamp((t - s.since + FRAME) / FLY)
    for _, e in ipairs(EDGES) do s[e] = k < 1 and s.from[e] + (to[e] - s.from[e]) * k or to[e] end
    s.told = true
    return s
end

-- The light breathes from its brightest to half of that and back, evenly.
local function breath(since, t)
    local k = math.max(0, t - since) % BREATH / BREATH
    return BRIGHT + (DIM - BRIGHT) * (1 - math.abs(1 - 2 * k))
end

-- The brush -----------------------------------------------------------------------------------------

local Brush = {}
Brush.__index = Brush

-- A text's box has its middle where the game's would; the lists ask for a font size and a top of their own.
local FONT_K = Skin.FONT_K
local TEXT_UP = 0.75 - Skin.TEXT_TOP / FONT_K

function Brush:width(s, size) return self.kit:width(s, size / FONT_K * self.k) / self.k end

function Brush:fit(s, w, size) return self.kit:fit(s, math.max(0, w) * self.k, size / FONT_K * self.k, "…") end

function Brush:text(x, middle, s, size, color, w)
    if w ~= nil then s = self:fit(s, w, size) end
    if s == nil or s == "" then return x end
    self.kit:text(self.x + x * self.k, self.y + (middle - TEXT_UP * size) * self.k, color, s, size / FONT_K * self.k)
    return x + self:width(s, size)
end

function Brush:right(x, middle, s, size, color, w)
    if w ~= nil then s = self:fit(s, w, size) end
    local from = x - self:width(s, size)
    self:text(from, middle, s, size, color)
    return from
end

function Brush:centre(x, middle, s, size, color, w)
    if w ~= nil then s = self:fit(s, w, size) end
    self:text(x - self:width(s, size) / 2, middle, s, size, color)
end

function Brush:rect(x0, y0, x1, y1, color)
    local k = self.k
    self.kit:rect(self.x + x0 * k, self.y + y0 * k, self.x + x1 * k, self.y + y1 * k, color)
end

function Brush:line(kind, x0, x1, y, alpha)
    if x1 <= x0 then return end
    self.dl:screen_line(kind, self.x + x0 * self.k, self.x + x1 * self.k, self.y + y * self.k, alpha or 1)
end

function Brush:upright(x, y0, y1, alpha)
    self.dl:upright(self.x + x * self.k, self.y + y0 * self.k, self.y + y1 * self.k, alpha or 1)
end

function Brush:picture(name, cx, cy, w, h, color, alpha, turn)
    local k = self.k
    self.dl:picture(name, self.x + cx * k, self.y + cy * k, w * k, h * k, color, alpha or 1, turn or 0)
end

function Brush:sign_width(pen, vk, size) return pen:sign_width(vk, size / FONT_K) end

-- The digits of a text stand a little under the middle of its box: so does the sign beside it.
local SIGN_DOWN = 0.072
function Brush:sign(pen, vk, cx, middle, size, room)
    pen:sign(vk, cx, middle + SIGN_DOWN * size, size / FONT_K, room)
end

function Brush:hit(id, x0, y0, x1, y1)
    local k = self.k
    self.hits[#self.hits + 1] = { id, self.x + x0 * k, self.y + y0 * k, self.x + x1 * k, self.y + y1 * k }
end

local function glow(b, s)
    local k = b.k
    b.dl:glow(b.x + s.x0 * k, b.y + s.y0 * k, b.x + s.x1 * k, b.y + s.y1 * k, breath(b.motion.breath, b.t))
end

-- Under a dialog no row is lit.
function Brush:light(what, x0, y0, x1, y1)
    if self.quiet then return end
    glow(self, fly(self.motion, what, { x0 = x0 - LIGHT_OUT, y0 = y0 - LIGHT_OUT, x1 = x1 + LIGHT_OUT,
        y1 = y1 + LIGHT_OUT }, self.t))
end

-- The sign of a key, or of two of them that have one together: { vk, vk } (keys_of).
local function asked(sign)
    return sign and function(vk)
        if type(vk) ~= "table" then return sign(vk) end
        local tag, name = sign(vk[1])
        local other, its_name = sign(vk[2])
        return Skin.PAD_PAIR[tag][other], name .. "/" .. its_name
    end
end

local function brush(state, hits)
    local w, h = Gfx.display()
    if w == nil then return nil end
    local k = math.min(w / W, h / H)
    local x, y, dl = (w - W * k) / 2, (h - H * k) / 2, imgui.get_window_draw_list()
    local kit = Kit.new({ dl = dl, x = x, y = y, scale = k })
    return setmetatable({
        k = k, x = x, y = y, w = w, h = h, dl = dl, kit = kit, hits = hits, motion = state.motion or {}, t = state.t,
        quiet = state.at.dialog ~= nil, pen = Pen.new(kit, k, asked(state.sign)),
        key_pen = Pen.new(kit, k, state.key_sign or state.sign),
    }, Brush)
end

-- The page ------------------------------------------------------------------------------------------

-- The leather and what lies on it, in pixels of the picture; `hole`: where the example stands.
local function page(b, s, hole)
    local k = b.k
    local function X(x) return b.x + x * k end
    local function Y(y) return b.y + y * k end
    Gfx.page({
        k = k, x = b.x, y = b.y, w = b.w, h = b.h,
        sheets = { { x = X(SHEET_2 - NEAR * s), alpha = 1 - s }, { x = X(SHEET_3 - FAR * s), alpha = 1 } },
        head = 1, foot = 1, alpha = 1,
        hole = hole and { X(hole[1]), Y(hole[2]), X(hole[3]), Y(hole[4]), X(hole[5]) } or nil,
    })
end

-- As in the game the strokes of the ornament and the lines go over its letters: it is on the list under them.
local function draw_title(b)
    local kit = Kit.new({ dl = imgui.get_background_draw_list(), x = b.x, y = b.y, scale = b.k })
    setmetatable({ kit = kit }, { __index = b }):text(TITLE_X, TITLE_Y, TITLE, TITLE_SIZE, SAND)
end

local function root_y(i) return TOP + (i - 1) * STEP end

local function draw_root(b, state, s)
    local alpha = clamp(1 - s / ROOT_GONE)
    if alpha <= 0 then return end
    b:upright(ROOT_X, SIDE_Y0, SIDE_Y1, alpha)
    for i, x in ipairs(ROOT_LINES) do
        b:line(i == 1 and "top" or "row", x, x + ROOT_LINE_W, root_y(i), alpha)
    end
    for i, root in ipairs(ROOTS) do
        local y = root_y(i)
        if s == 0 then b:hit("root:" .. root[1], ROOT_X, y, ROOT_X + ROOT_W, y + STEP) end
        b:text(ROOT_TEXT, y + STEP / 2, i18n.t(root[2]), ROOT_SIZE,
            faded(root[1] == state.at.root and WHITE or GREY, alpha), ROOT_ROOM)
    end
end

local function light_root(b, state)
    for i, root in ipairs(ROOTS) do
        if root[1] == state.at.root then
            local y = root_y(i)
            b:light("root:" .. root[1], ROOT_X, y + ROOT_LIT_Y0, ROOT_X + ROOT_LIT_W, y + ROOT_LIT_Y1)
        end
    end
end

-- The keys of a hint, from the left; two ways of the gamepad's cross are one: the game has a sign of them together.
local function keys_of(b, hint)
    local keys = {}
    for i = 2, #hint, 2 do
        local one, two = Screen.KEYS[hint[i]], Screen.KEYS[hint[i + 1]]
        local both = two and Skin.PAD_PAIR[b.pen.asked(one)]
        if both and both[b.pen.asked(two)] then
            keys[#keys + 1] = { one, two }
        else
            keys[#keys + 1], keys[#keys + 2] = one, two
        end
    end
    return keys
end

-- The hints with their right end at x -> where they start. Unseen they are only measured.
local function draw_hints(b, hints, x, middle, unseen)
    for i = #hints, 1, -1 do
        local word = hints[i][1]
        if unseen then x = x - b:width(word, HINT_SIZE) else x = b:right(x, middle, word, HINT_SIZE, WHITE) end
        local keys, gap = keys_of(b, hints[i]), HINT_GAP
        for n = #keys, 1, -1 do
            local w = b:sign_width(b.pen, keys[n], HINT_SIZE)
            if not unseen then b:sign(b.pen, keys[n], x - gap - w / 2, middle, HINT_SIZE) end
            x, gap = x - gap - w, HINT_PAIR
        end
        if i > 1 then x = x - HINT_APART end
    end
    return x
end

-- The journal ---------------------------------------------------------------------------------------

-- The pen, all it draws so many units to the right.
local function moved(pen, dx) return setmetatable({ dx = pen.dx + dx * pen.u }, { __index = pen }) end

-- Where the list called `name` was, by what it is a list of (Pen.top); of something else than a frame ago: a new one.
local function kept(m, name, of)
    if m[name] == nil or m[name].of ~= of then m[name] = { of = of } end
    return m[name]
end

-- Its own part draws in the same units with a pen; what it lights is told in pixels, as large as the light is.
local function draw_journal(b, state, s)
    local at, m = state.at, state.journal or {}
    local function light_of(what)
        return function(x0, y0, x1, y1)
            local k = b.k
            b:light(what, (x0 - b.x) / k + LIGHT_OUT, (y0 - b.y) / k + LIGHT_OUT, (x1 - b.x) / k - LIGHT_OUT,
                (y1 - b.y) / k - LIGHT_OUT)
        end
    end
    -- one of its pages; an error in it, of one fight's numbers perhaps, leaves the others and the way back there
    local err
    local function put(draw, ...)
        local ok, hits = pcall(draw, ...)
        if not ok then
            Gfx.fade(1)
            err = err or tostring(hits)
            return
        end
        for _, hit in ipairs(hits or {}) do b.hits[#b.hits + 1] = hit end
    end
    put(ScreenJournal.list, b.pen, m, at, { light = light_of("fight:" .. tostring(at.fight)), slide = s,
        kept = kept(b.motion, "fights") })
    -- the summary beside the list goes, the opened fight comes, each with the sheet it is on
    if s < 0.5 then
        Gfx.fade(1 - 2 * s)
        put(ScreenJournal.summary, moved(b.pen, -FAR * s), m)
    elseif s > 0.5 then
        Gfx.fade(2 * s - 1)
        local what = "sel:" .. tostring(at.tab) .. ":" .. tostring(at.sel)
        put(ScreenJournal.fight, moved(b.pen, FAR * (1 - s)), m, at, { light = light_of(what),
            kept = kept(b.motion, "rows", tostring(at.fight) .. " " .. tostring(at.tab)) })
    end
    Gfx.fade(1)
    return err
end

-- The frame -----------------------------------------------------------------------------------------

local function fill(state, hits)
    local b = brush(state, hits)
    if b == nil then return nil end        -- a minimized game: nothing to draw on
    local at, m = state.at, b.motion
    local s = slide(m, at.depth == 3 and 1 or 0, b.t)
    if m.strip then m.strip.told = false end
    local settings = at.root == "settings"
    local plan = settings and ScreenSettings.plan(b, state, s) or nil
    page(b, s, plan and plan.hole)
    if at.depth == 1 then
        light_root(b, state)
    elseif plan then
        b:light(plan.what, table.unpack(plan.lit))
    end
    draw_title(b)
    draw_root(b, state, s)
    local example_err, page_err
    if settings then
        example_err = ScreenSettings.draw(b, state, plan, s)
    else
        page_err = draw_journal(b, state, s)
    end
    -- where nothing was lit this time the light does not set off from later
    if m.strip and not m.strip.told then m.strip = nil end
    if not b.quiet then draw_hints(b, state.hints, HINT_RIGHT, HINT_Y) end
    ScreenDialog.draw(b, at.dialog, breath)
    return example_err, page_err
end

function Screen.draw(state)
    local hits = {}
    local ok, result, page_err = pcall(fill, state, hits)
    if ok then return hits, nil, result, page_err end
    pcall(Gfx.fade, 1)
    return {}, tostring(result)
end

function Screen.hint_line(hints, sign, place)
    local b = brush({ at = {}, sign = sign, t = 0 }, {})
    if b == nil then return end
    local k, right, middle = b.k, place(-draw_hints(b, hints, 0, 0, true) * b.k, b.k, b.w, b.h)
    draw_hints(b, hints, (right - b.x) / k, (middle - b.y) / k)
end

return Screen
