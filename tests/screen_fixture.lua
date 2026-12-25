-- The mod's full screen in the tests (screen_test, screen_settings_test, example_test), drawn frame after frame.
--
--   local S = require("screen_fixture")
--   S.record() -> rec        stubs/native.lua's recorder; rec.page: the page told last (Gfx.page), rec.pages: how many
--                            times; end it with rec.remove()
--   S.settings(set) -> settings, the mod's own with the values of `set`, the game drawing
--   S.open(o) -> show        a screen: o = { lang ("ru"), display ({ 1920, 1080 }), set (settings), depth (3), root
--                            ("settings"), page, row, col, waiting, pad, hints, dialog, journal, fight, tab, sign,
--                            key_sign, still = true (each frame is at the end of every movement), t, sizes (settings
--                            as they are, whatever the file would make of them) }
--   show.frame(more) -> shot    one frame with the fields of `more` changed for good; show.wait(s): seconds pass
--   shot = { hits, by_id, err, example_err, rec, page, calls, model, row, k, x, y }: calls: those on the lists in the
--                            screen's own units (1920 x 1080), each { fn, ... }: a text { x, x1, middle, size (the
--                            game's font size), color, text }, any other piece its box x0, y0, x1, y1 and `alpha`;
--                            hits and by_id in units too; row: the model of the chosen one
--   shot.texts(from, to) -> { call }    the texts that start between the two x;  shot.text(s) -> call | nil
--   shot.of(fn[, kind]) -> { call }     the calls of one name
--   S.near_box(call, x0, y0, x1, y1, eps)
local T = require("testlib")
local ui = require("stubs/ui")
local Native = require("stubs/native")
local Bounds = require("window_bounds")
local i18n = require("DD2DamageMeter/i18n")
local Settings = require("DD2DamageMeter/settings")
local SettingsView = require("DD2DamageMeter/settings_view")
local Gfx = require("DD2DamageMeter/ui/gfx")
local Menu = require("DD2DamageMeter/ui/menu")

local S = {}

local FONT_K, TEXT_TOP = 1.2, 0.822 * 1.2 - 0.485

-- What belongs to the other parts of the full screen and may not be there yet: as their contract says.
for lang, texts in pairs({
    ru = { dialog_reset = "Сбросить все настройки? Клавиши и место метра тоже вернутся к начальным. Язык и журнал боёв "
        .. "останутся как есть.",
        dialog_start_over = "Начать сессию заново? «Вся сессия» начнёт считать с нуля. Бои в журнале останутся.",
        dialog_yes = "Да", dialog_no = "Нет" },
    en = { dialog_reset = "Reset all settings? Keys and the meter's place go back to the defaults too. The language "
        .. "and the fight journal stay as they are.",
        dialog_start_over = "Start the session over? “Whole Session” will count from zero. The fights in the journal "
        .. "stay.",
        dialog_yes = "Yes", dialog_no = "No" },
}) do
    local own = require("DD2DamageMeter/lang/" .. lang)
    for key, text in pairs(texts) do own[key] = own[key] or text end
end
if SettingsView.slider == nil then
    function SettingsView.slider(settings, key)
        local v, step = settings.values, SettingsView.STEPS[key]
        if key == "backdrop" then
            local value = v.halo and v.opacity or 0
            return { at = math.max(0, math.min(10, value * 10)), value = value }
        end
        if key ~= "scale" and key ~= "bar_size" and not key:find("_size$") or step == nil then return nil end
        return { at = math.max(0, math.min(10, (v[key] - 0.5) * 10)), value = v[key] }
    end
end

function S.record()
    local rec = Native.install()
    rec.width = Bounds.width
    rec.pages = 0
    local told = Gfx.page
    Gfx.page = function(spec) rec.page, rec.pages = spec, rec.pages + 1 end
    local remove = rec.remove
    function rec.remove()
        Gfx.page = told
        remove()
    end
    return rec
end

function S.settings(set)
    local saved = { scale_by_display = true }
    for k, v in pairs(set or {}) do saved[k] = v end
    local s = Settings.load({ read = function() return saved end, write = function() end })
    s.drawn_by = "native"
    return s
end

local TAGS = { [0x08] = "BACK", [0x46] = "F", [0x52] = "R", [0x2E] = "DELETE", [0x25] = "ARROW_L", [0x27] = "ARROW_R",
    [0x26] = "ARROW_U", [0x28] = "ARROW_D", [0x21] = "PAGE_U", [0x22] = "PAGE_D", [0x75] = "F6", [0x76] = "F7",
    [0x77] = "F8" }
local function sign_of(vk) return TAGS[vk], Menu.key_name(vk) end

-- A call in the units of the screen, by what it covers.
local function in_units(c, f)
    local function X(v) return (v - f.x) / f.k end
    local function Y(v) return (v - f.y) / f.k end
    local r = { fn = c.fn, raw = c, color = c.color, alpha = c.alpha, layer = c.layer }
    if c.fn == "text" or c.fn == "number" then
        r.text, r.size, r.x = c.text, c.px * FONT_K / f.k, X(c.x)
        r.x1 = r.x + Bounds.width(c.text, c.px) / f.k
        -- the middle of the element's box, as the game places a text
        r.middle = Y(c.y - c.px * TEXT_TOP) + 0.75 * r.size
        r.x0, r.y0, r.y1 = r.x, r.middle - r.size / 2, r.middle + r.size / 2
        return r
    end
    if c.fn == "picture" then
        r.name, r.turn = c.name, c.turn
        r.cx, r.cy, r.w, r.h = X(c.cx), Y(c.cy), c.w / f.k, c.h / f.k
        r.x0, r.x1, r.y0, r.y1 = r.cx - r.w / 2, r.cx + r.w / 2, r.cy - r.h / 2, r.cy + r.h / 2
    elseif c.fn == "screen_line" then
        r.kind, r.x0, r.x1, r.y0, r.y1 = c.kind, X(c.x0), X(c.x1), Y(c.y), Y(c.y)
    elseif c.fn == "upright" then
        r.x0, r.x1, r.y0, r.y1 = X(c.x), X(c.x), Y(c.y0), Y(c.y1)
    elseif c.fn == "glow" or c.fn == "plate" then
        r.x0, r.y0, r.x1, r.y1 = X(c.x0), Y(c.y0), X(c.x1), Y(c.y1)
    else
        local x0, y0, x1, y1 = Bounds.box(c)
        r.x0, r.y0, r.x1, r.y1 = X(x0), Y(y0), X(x1), Y(y1)
        r.tag = c.tag
    end
    return r
end

local DEPTH_ROW = { general = "scale" }

function S.open(o)
    local show, motion = { t = o.t or 100 }, {}
    function show.wait(s) show.t = show.t + s end
    function show.frame(more)
        for k, v in pairs(more or {}) do o[k] = v end
        ui.reset()
        local d = o.display or { 1920, 1080 }
        ui.display = { x = d[1], y = d[2] }
        i18n.set(o.lang or "ru")
        local rec = S.record()
        local settings = S.settings(o.set)
        for k, v in pairs(o.sizes or {}) do settings.values[k] = v end
        local page = o.page or "general"
        local at = { root = o.root or "settings", depth = o.depth or 3, fight = o.fight or 1, tab = o.tab or "summary",
            sel = 1, dialog = o.dialog or nil,
            settings = { page = page, inside = (o.depth or 3) == 3, rows = { [page] = o.row or DEPTH_ROW[page] },
                col = o.col } }
        local model = SettingsView.build(settings, i18n)
        local Screen = require("DD2DamageMeter/ui/screen")
        local ok, hits, err, example_err = pcall(Screen.draw, { at = at, model = model, hints = o.hints or {},
            sign = o.sign or sign_of, key_sign = o.key_sign, waiting = o.waiting, pad = o.pad,
            motion = o.still and {} or motion, t = show.t, journal = o.journal or {}, pictured = settings })
        rec.remove()
        i18n.set("en")
        if not ok then error("Screen.draw raised: " .. tostring(hits), 2) end
        if err and not o.broken then error("Screen.draw failed: " .. err, 2) end
        T.eq(ui.balanced(), true, "stacks balanced")
        local f = { k = math.min(d[1] / 1920, d[2] / 1080) }
        f.x, f.y = (d[1] - 1920 * f.k) / 2, (d[2] - 1080 * f.k) / 2
        local shot = { rec = rec, page = rec.page, err = err, example_err = example_err, model = model, calls = {},
            hits = {}, by_id = {}, k = f.k, x = f.x, y = f.y, settings = settings }
        local p, key = SettingsView.place(settings, at.settings)
        shot.chosen_page = model.pages[p]
        for _, row in ipairs(model.pages[p].rows) do
            if row.key == key then shot.row = row end
        end
        for i, c in ipairs(rec.calls) do shot.calls[i] = in_units(c, f) end
        for i, h in ipairs(hits) do
            local u = { id = h[1], x0 = (h[2] - f.x) / f.k, y0 = (h[3] - f.y) / f.k, x1 = (h[4] - f.x) / f.k,
                y1 = (h[5] - f.y) / f.k }
            shot.hits[i], shot.by_id[u.id] = u, u
        end
        function shot.of(fn, kind)
            local out = {}
            for _, c in ipairs(shot.calls) do
                if c.fn == fn and (kind == nil or c.kind == kind or c.name == kind) then out[#out + 1] = c end
            end
            return out
        end
        function shot.texts(from, to)
            local out = {}
            for _, c in ipairs(shot.calls) do
                if c.fn == "text" and c.x >= from and c.x < to then out[#out + 1] = c end
            end
            return out
        end
        function shot.text(s)
            for _, c in ipairs(shot.calls) do
                if c.text == s then return c end
            end
            return nil
        end
        return shot
    end
    return show
end

function S.near_box(c, x0, y0, x1, y1, eps)
    T.near(c.x0, x0, eps, "x0")
    T.near(c.y0, y0, eps, "y0")
    T.near(c.x1, x1, eps, "x1")
    T.near(c.y1, y1, eps, "y1")
end

return S
