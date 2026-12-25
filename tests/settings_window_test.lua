package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

-- The settings window as it is drawn and moves (ui/settings_window.lua), in both looks. What is drawn is looked at in
-- the window's own units (SettingsUI.W x SettingsUI.H), the same on every display.
local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local ui = require("stubs/ui").install()
local Native = require("stubs/native")
local Bounds = require("window_bounds")
local i18n = require("DD2DamageMeter/i18n")
local Settings = require("DD2DamageMeter/settings")
local SettingsView = require("DD2DamageMeter/settings_view")
local Gfx = require("DD2DamageMeter/ui/gfx")
local Kit = require("DD2DamageMeter/ui/kit")
local Menu = require("DD2DamageMeter/ui/menu")
local Pen = require("DD2DamageMeter/ui/journal_pen")
local SettingsUI = require("DD2DamageMeter/ui/settings_window")

local W, H, L, R = SettingsUI.W, SettingsUI.H, 74, 1166
local LOOKS, LANGS = { "native", "imgui" }, { "ru", "en" }
local WHITE, GREY, DIM, SAND, HINT, LINE = 0xFFF3FBFF, 0xFF969C9F, 0xFF56616A, 0xFFA0BED2, 0xFFBEC4C7, 0xFF33465A
local GOLD = Pen.COLORS.gold

-- imgui's letters in the same proportions as the game's (Bounds.width counts the game's larger size in).
local function imgui_width(s, px) return Bounds.width(s, px) / 1.2 end
ui.imgui.calc_text_size = function(s)
    local px = ui.fonts[#ui.fonts] or 16
    return { x = imgui_width(s, px), y = px }
end

local TAGS = { [0x08] = "BACK", [0x0D] = "ENTER_L", [0x1B] = "ESC", [0x25] = "ARROW_L", [0x26] = "ARROW_U",
    [0x27] = "ARROW_R", [0x28] = "ARROW_D", [0x75] = "F6", [0x76] = "F7", [0x77] = "F8" }
local WORDS = { [0x25] = "Left", [0x26] = "Up", [0x27] = "Right", [0x28] = "Down" }
local function sign_of(vk) return TAGS[vk], WORDS[vk] or Menu.key_name(vk) end

local function settings(o)
    local saved = { scale = o.scale or 1.05, scale_by_display = true, renderer = o.look }
    for k, v in pairs(o.set or {}) do saved[k] = v end
    local s = Settings.load({ read = function() return saved end, write = function() end })
    s.drawn_by = o.look or "native"
    return s
end

local X, Y, SIZE = { "x", "x0", "x1" }, { "y", "y0", "y1" }, { "w", "h", "size", "px" }

-- A window that is drawn frame after frame. o: look ("native"), lang ("ru"), display ({ 2560, 1440 }: a unit is a pixel
-- at the scale 1.05), scale, set (settings), page (id), row, col, inside, waiting, sure, from_journal, menu
-- (REFramework's open), sign, still (nothing moves: each frame is at its end). show.frame(more) draws one with the
-- fields of `more` changed for good; seconds pass with show.wait(s).
-- -> shot = { actions, err, window = { x, y, w, h } and u in pixels, calls, texts, buttons (all in units, a text with
--    x1 and its middle), raw = the native calls, model = the chosen row's }
local function open(o)
    local show = { now = 100, motion = {} }
    local function pass_on(more)
        for k, v in pairs(more or {}) do o[k] = v end
    end
    function show.wait(s) show.now = show.now + s end
    function show.frame(more)
        pass_on(more)
        ui.reset()
        local d = o.display or { 2560, 1440 }
        ui.display = { x = d[1], y = d[2] }
        ui.drawing_ui = o.menu == true
        if o.press then ui.press(o.press) end
        if o.hovered then ui.hovered[o.hovered] = true end
        i18n.set(o.lang or "ru")
        local native = o.look ~= "imgui"
        local rec = native and Native.install() or nil
        if rec then rec.width = Bounds.width end
        SettingsUI.reset()
        local s, clock = settings(o), Gfx.clock
        Gfx.clock = function() return show.now end
        local at = { page = o.page, rows = { [o.page or "general"] = o.row }, col = o.col }
        local page, row, col = SettingsView.place(s, at)
        local state = { model = SettingsView.build(s, i18n), page = page, row = row, col = col,
            inside = o.inside == true, waiting = o.waiting, sure = o.sure, from_journal = o.from_journal,
            sign = o.sign or sign_of, pad = o.pad, key_sign = o.key_sign, motion = not o.still and show.motion or nil }
        local ok, actions, err = pcall(SettingsUI.draw, state, s)
        Gfx.clock = clock
        if rec then rec.remove() end
        i18n.set("en")
        if not ok then error("draw raised: " .. tostring(actions), 2) end
        if err and not o.broken then error("draw failed: " .. err, 2) end
        eq(ui.balanced(), true, "stacks balanced")
        local pos, size = ui.calls_of("set_next_window_pos")[1], ui.calls_of("set_next_window_size")[1]
        local win = pos and size and { x = pos.x, y = pos.y, w = size.w, h = size.h } or nil
        local shot = { actions = actions, err = err, window = win, calls = {}, texts = {}, buttons = {}, raw = rec }
        for _, x in ipairs(state.model.pages[page].rows) do
            if x.key == row then shot.model = x end -- the chosen row's
        end
        if not win then return shot end
        local f = Gfx.factor()
        local u = math.min(Gfx.scale(s.values) * 1120 / 1568, f * 1280 / W)
        shot.u = u
        local function units(c)
            local r = setmetatable({}, { __index = c })
            for _, k in ipairs(X) do r[k] = c[k] and (c[k] - win.x) / u end
            for _, k in ipairs(Y) do r[k] = c[k] and (c[k] - win.y) / u end
            for _, k in ipairs(SIZE) do r[k] = c[k] and c[k] / u end
            r.raw, r.color = c, c.color or c.col
            return r
        end
        for _, c in ipairs(rec and rec.calls or ui.calls) do
            if c.layer == "window" then
                local r = units(c)
                shot.calls[#shot.calls + 1] = r
                if c.text ~= nil then
                    r.x1 = r.x + (native and Bounds.width or imgui_width)(c.text, r.px)
                    r.middle = r.y + Pen.TEXT_MIDDLE * r.px
                    shot.texts[#shot.texts + 1] = r
                end
            end
        end
        for _, b in ipairs(ui.calls_of("invisible_button")) do shot.buttons[#shot.buttons + 1] = units(b) end
        return shot
    end
    return show
end

-- One frame of a window where everything is at its place.
local function draw(o)
    o = o or {}
    o.still = true
    return open(o).frame()
end

local function of(shot, fn)
    local out = {}
    for _, c in ipairs(shot.calls) do
        if c.fn == fn then out[#out + 1] = c end
    end
    return out
end

local function text(shot, s, n)
    n = n or 1
    local all = {}
    for i, c in ipairs(shot.texts) do
        all[i] = c.text
        if c.text == s then
            n = n - 1
            if n == 0 then return c end
        end
    end
    error("no text «" .. s .. "» in " .. table.concat(all, " | "), 2)
end

local function has(shot, s) return (pcall(text, shot, s)) end

local function button(shot, id)
    for _, b in ipairs(shot.buttons) do
        if b.id == "##dd2dm_s" .. id then return b end
    end
    return nil
end

-- The texts on the line of the i-th row or page (their middles in its part of the window), from the left.
local TOP, ROW = 104, 48
local function line(shot, i, from, to)
    local list, out = {}, {}
    for _, c in ipairs(shot.texts) do
        if math.abs(c.middle - (TOP + (i - 0.5) * ROW)) < 6 and c.x >= (from or 0) and c.x1 <= (to or W) then
            list[#list + 1] = c
        end
    end
    table.sort(list, function(a, b) return a.x < b.x end)
    for n, c in ipairs(list) do out[n] = c.text end
    return table.concat(out, " | "), list
end

-- What the hints say, from the left: the words with the tags of the keys before them.
local function hints(shot)
    local list, out = {}, {}
    for _, c in ipairs(shot.calls) do
        local middle = c.middle or c.y
        if middle and (c.fn == "key" or c.text) and math.abs(middle - 785.2) < 6 then list[#list + 1] = c end
    end
    table.sort(list, function(a, b) return a.x < b.x end)
    for n, c in ipairs(list) do out[n] = c.tag or c.text end
    return table.concat(out, " ")
end

-- Every page, among the pages and in its rows, in every look and language: fn(o, where) with the fields of a window.
local function every(fn)
    for _, look in ipairs(LOOKS) do
        for _, lang in ipairs(LANGS) do
            for gi, g in ipairs(SettingsView.GROUPS) do
                for _, inside in ipairs({ false, true }) do
                    fn({ look = look, lang = lang, page = g.id, inside = inside },
                        table.concat({ look, lang, g.id, inside and "rows" or "pages" }, " "), gi)
                end
            end
        end
    end
end

-- The window --------------------------------------------------------------------------------------------

test("the window: 1240 x 830 at 1440 lines, in the middle, its top 250 lines down; its place is its own", function()
    for _, look in ipairs(LOOKS) do
        local w = draw({ look = look, set = { window_x = 1500, window_y = 900 } }).window
        eq(table.concat({ w.x, w.y, w.w, w.h }, " "), "660 250 1240 830", look .. ": wherever the meter is")
        w = draw({ look = look, display = { 3440, 1440 } }).window
        eq(table.concat({ w.x, w.y, w.w, w.h }, " "), "1100 250 1240 830", look .. ": on an ultrawide display")
        w = draw({ look = look, display = { 1920, 1080 }, scale = 1 }).window
        eq(table.concat({ w.x, w.y, w.w, w.h }, " "), "517 188 886 593", look .. ": at the scale 1 on 1080 lines")
    end
    for _, d in ipairs({ { 1280, 720 }, { 1920, 1080 }, { 1920, 1200 }, { 3440, 1440 }, { 3840, 2160 } }) do
        for _, scale in ipairs({ 0.5, 1, 1.45, 2 }) do
            local w = draw({ display = d, scale = scale }).window
            local where = string.format("%dx%d x%s", d[1], d[2], scale)
            near(w.x + w.w / 2, d[1] / 2, 1, where .. ": in the middle"); near(w.h / w.w, H / W, 0.003, "its shape")
            eq(w.y >= 0 and w.y + w.h <= d[2], true, where .. ": whole")
            eq(w.w <= math.floor(2 / 3 * math.min(d[1], d[2] * 16 / 9) + 1), true, where .. ": room for the meter")
        end
    end
end)

test("the window lies over the meter: its leather first on its own list; the old look's panel on it", function()
    local shot = draw({})
    eq(shot.raw.calls[1].fn .. " " .. shot.raw.calls[2].fn, "leather corners", "under everything of its own")
    eq(shot.raw.calls[1].layer, "window", "over the meter's texts"); eq(#shot.raw.calls_of("leather"), 1, "once")
    eq(shot.raw.calls[2].size, 230, "the vines")
    shot = draw({ look = "imgui" })
    local panel = of(shot, "add_rect_filled")[1]
    eq(panel.color, Kit.COLORS.panel, "the panel"); eq(shot.calls[1].raw, panel.raw, "before anything else on it")
    local flags = ui.find("begin_window")[3]
    eq(flags & 8192, 8192, "under REFramework's menu, whatever is clicked"); eq(flags & 512, 512, "no mouse without it")
    draw({ look = "imgui", menu = true })
    eq(ui.find("begin_window")[3] & 512, 0, "the mouse with it")
end)

test("nothing leaves the frame or lies over a vine; no text is cut or lies over another", function()
    local wrong, frames = {}, 0
    every(function(o, where)
        o.menu = true
        for _, d in ipairs({ { 1280, 720 }, { 1920, 1080 }, { 3440, 1440 }, { 3840, 2160 } }) do
            for _, scale in ipairs({ 0.5, 1, 2 }) do
                o.display, o.scale = d, scale
                for _, row in ipairs(SettingsView.GROUPS[1].id == o.page and SettingsView.GROUPS[1].keys
                        or { false }) do
                    o.row = row or nil
                    local cuts, stop = Bounds.cuts(Kit)
                    local shot = draw(o)
                    stop()
                    frames = frames + 1
                    local at = string.format("%s %dx%d x%s: ", where, d[1], d[2], scale)
                    for _, c in ipairs(cuts) do wrong[#wrong + 1] = at .. c.text .. " cut" end
                    if shot.raw then
                        for _, p in ipairs(Bounds.problems(shot.raw, d[2], ui.calls_of("invisible_button"))) do
                            wrong[#wrong + 1] = at .. p
                        end
                    end
                    for i, a in ipairs(shot.texts) do
                        for j = i + 1, #shot.texts do
                            local b = shot.texts[j]
                            if a.x < b.x1 - 0.5 and b.x < a.x1 - 0.5 and math.abs(a.middle - b.middle) < 12 then
                                wrong[#wrong + 1] = at .. a.text .. " over " .. b.text
                            end
                        end
                    end
                end
            end
        end
    end)
    eq(#wrong, 0, #wrong .. " in " .. frames .. " frames: " .. table.concat(wrong, "\n", 1, math.min(#wrong, 12)))
end)

test("the help of every row is whole, over the hints; the longest value and prompt have their room", function()
    for _, look in ipairs(LOOKS) do
        for _, lang in ipairs(LANGS) do
            for _, row in ipairs(SettingsView.ROWS) do
                for _, info in ipairs({ "signs", "full" }) do
                    local id = SettingsView.GROUPS[row.group].id
                    if not SettingsView.shown(settings({ look = look, set = { enemy_info = info } }), row.key) then
                        goto next
                    end
                    local cuts, stop = Bounds.cuts(Kit)
                    local shot = draw({ look = look, lang = lang, page = id, row = row.key, inside = true,
                        set = { enemy_info = info }, waiting = row.kind == "key" and row.key or nil,
                        sure = row.key == "reset" and row.key or nil })
                    stop()
                    eq(#cuts, 0, row.key .. " " .. lang .. ": " .. (cuts[1] and cuts[1].text or ""))
                    local bottom, words = 0, {}
                    for _, c in ipairs(shot.texts) do
                        if c.x > 880 and c.middle < 700 then
                            bottom, words[#words + 1] = math.max(bottom, c.middle), c.text
                            eq(c.x1 <= R + 0.01, true, row.key .. ": its help ends at the window's right side")
                        end
                    end
                    eq(bottom > 100 and bottom < 600, true, row.key .. ": its help")
                    i18n.set(lang)
                    eq(table.concat(words):find("\u{A0}", 1, true), nil, "no such space reaches the font")
                    eq(table.concat(words, " "), (shot.model.help:gsub("\u{A0}", " ")), row.key .. ": all of it")
                    ::next::
                end
            end
        end
    end
    i18n.set("en")
end)

-- The settings that make a row show each value it can have: the row's own steps from its first one round to it again.
local function all_values(look, row)
    local s, list = settings({ look = look, set = { enemy_info = "full" } }), {}
    if not SettingsView.shown(s, row.key) then s:set("enemy_info", "signs") end
    local at = { page = SettingsView.GROUPS[row.group].id, inside = true, rows = {} }
    at.rows[at.page] = row.key
    for _ = 1, 12 do
        local copy = {}
        for k, v in pairs(s.values) do copy[k] = v end
        list[#list + 1] = copy
        local what = SettingsView.shown(s, row.key) and SettingsView.act(s, at, { step = 1 })
        for _, x in ipairs(what and what.set or {}) do s:set(x[1], x[2]) end
    end
    return list
end

test("every value of every row and its name are whole and clear of the arrows, at every size", function()
    local seen = {}
    for _, look in ipairs(LOOKS) do
        for _, lang in ipairs(LANGS) do
            for _, row in ipairs(SettingsView.ROWS) do
                for _, set in ipairs(row.kind == "pair" and {} or all_values(look, row)) do
                    for _, scale in ipairs({ 0.5, 1.05 }) do
                        set.scale = row.key == "scale" and set.scale or scale
                        local o = { look = look, lang = lang, page = SettingsView.GROUPS[row.group].id, row = row.key,
                            inside = true, set = set }
                        local cuts, stop = Bounds.cuts(Kit)
                        local shot = draw(o)
                        stop()
                        if shot.model == nil or shot.model.key ~= row.key then goto next end -- not in this look
                        local what = table.concat({ look, lang, row.key, shot.model.value }, " ")
                        eq(cuts[1] and cuts[1].text, nil, what .. ": whole")
                        eq(has(shot, shot.model.label), true, what)
                        seen[lang .. " " .. row.key .. " " .. shot.model.value] = true
                        if row.kind == "action" then
                            eq(has(shot, "◀") or has(shot, "‹"), false, what .. ": no arrows")
                        elseif row.kind ~= "key" then
                            local value, name = text(shot, shot.model.value), text(shot, shot.model.label)
                            local left, right = text(shot, look == "native" and "◀" or "‹"),
                                text(shot, look == "native" and "▶" or "›")
                            eq(left.x1 <= value.x and value.x1 <= right.x, true, what .. ": between its arrows")
                            eq(name.x1 < left.x, true, what .. ": its name before them")
                        end
                        ::next::
                    end
                end
            end
        end
    end
    for _, x in ipairs({ "ru when_shown Только по клавише", "en when_shown During and After Fights",
                         "ru fight_journal Сохранять на диск", "en boss_hp_numbers 12 340 / 18 000 · 69%",
                         "ru backdrop Выключено", "ru meal_time Значок и число", "en hit_numbers Underlined",
                         "ru player_numbers 1 240 / 1 500 (1 800)", "ru player_numbers Выключено" }) do
        eq(seen[x], true, x .. " was among them")
    end
end)

-- What it shows ----------------------------------------------------------------------------------------

test("among the pages: the chosen one on its strip, its rows beside them, the row it was left on white", function()
    for _, look in ipairs(LOOKS) do
        local shot = draw({ look = look, page = "enemy", row = "signs_resist" })
        eq(text(shot, "Настройки").x, L, "the title"); eq(text(shot, "Настройки").px, 30, "its size")
        local names = { "Общее", "Метр урона", "Что в метре", "Цифры на экране", "Слабости врагов", "Скрытые числа",
            "Клавиши" }
        for i, name in ipairs(names) do
            local said, list = line(shot, i, 0, 360)
            eq(said, name, "page " .. i); near(list[1].x, L + 8, 0.01, "its place"); eq(list[1].px, 22, "its size")
            eq(list[1].color, i == 5 and WHITE or GREY, name .. ": the chosen one white")
        end
        eq(line(shot, 8, 0, 360), "", "seven pages")
        local said, list = line(shot, 1, 390)
        eq(said, "Подсказки | Кратко", "its rows"); near(list[1].x, 394 + 8, 0.01, "320 right of the pages")
        near((list[2].x + list[2].x1) / 2, R - 178, 0.01, "the value in its column")
        said, list = line(shot, 3, 390)
        eq(said, look == "native" and "Устойчивость | ◀ | Включено | ▶" or "Устойчивость | ‹ | Включено | ›",
            "the arrows at the row it was left on")
        eq(list[1].color, WHITE, "it is white"); eq(list[2].color, HINT, "its arrows quieter")
        near(list[1].x, 394 + 8, 0.01, "all rows begin at one line")
        near((list[2].x + list[2].x1) / 2, R - 178 - 162, 0.01, "left"); near((list[4].x + list[4].x1) / 2, R - 16,
            0.01, "right")
        eq(select(2, line(shot, 5, 390))[1].color, GREY, "and the others grey")
        eq(line(shot, 5, 390) .. line(shot, 6, 390), "Размер подсказок | 100 %", "none of the other view's")
        eq(has(shot, "Красным:"), false, "no help there")
        if look == "native" then
            local strip = of(shot, "strip")
            eq(#strip, 1, "one strip")
            near(strip[1].x0, L - 10, 0.01, "under the page"); near(strip[1].x1, 374, 0.01, "all of it")
            near(strip[1].y0, TOP + 4 * ROW + 2, 0.01, "the fifth"); near(strip[1].y1, TOP + 5 * ROW, 0.01, "its height")
        end
    end
end)

test("in the rows: they are at the left with the page's name over them, the strip, the help at the right", function()
    for _, look in ipairs(LOOKS) do
        local shot = draw({ look = look, page = "enemy", row = "signs_resist", inside = true })
        local title, name = text(shot, "Настройки"), text(shot, "Слабости врагов")
        near(name.x, title.x1 + 22, 0.01, "the page's name after the title"); eq(name.color, SAND, "in sand")
        eq(has(shot, "Общее"), false, "no pages")
        local said, list = line(shot, 3, 0, 860)
        eq(said:find("Устойчивость", 1, true), 1, said)
        near(list[1].x, L + 8, 0.01, "at the left side")
        near((list[3].x + list[3].x1) / 2, 846 - 178, 0.01, "its value")
        local help = {}
        for _, c in ipairs(shot.texts) do
            if c.x >= 880 and c.middle < 700 then
                help[#help + 1] = c.text
                eq(c.x .. " " .. c.px .. " " .. c.color, 886 .. ".0 20.0 " .. SAND, "a line of the help")
                near(c.y, TOP + 11 + 28 * (#help - 1), 0.01, "each under the one before")
            end
        end
        eq(table.concat(help, " "), "Красным: стихии и оружие, которые действуют на босса хуже всего.", "the help")
        local lines = 0
        for _, c in ipairs(of(shot, "add_rect_filled")) do
            if c.color == LINE then
                lines = lines + 1
                near(c.x0, L, 0.6, "from side"); near(c.x1, 846, 0.6, "to side"); near(c.y1 - c.y0, 2, 0.01, "thin")
            end
        end
        eq(lines, 6, "a line over the rows and one under each")
        if look == "native" then
            local strip = of(shot, "strip")[1]
            near(strip.x0, L - 10, 0.01, "under the row"); near(strip.x1, 856, 0.01, ""); eq(strip.alpha, 1, "in full")
            near(strip.y0, TOP + 2 * ROW + 2, 0.01, "the third")
        end
    end
end)

test("the backdrop's row: its arrows go from off to 100 %, a confirm switches it and is told so", function()
    local select, change = "ARROW_U ARROW_D Выбрать ", "ARROW_L ARROW_R Изменить BACK Назад"
    local shot = draw({ page = "meter", row = "backdrop", inside = true })
    eq(line(shot, 3, 0, 860), "Тёмный фон | ◀ | Выключено | ▶", "off")
    eq(hints(shot), select .. "ENTER_L Включить " .. change, "a confirm brings it")
    shot = draw({ page = "meter", row = "backdrop", inside = true, set = { halo = true } })
    eq(line(shot, 3, 0, 860), "Тёмный фон | ◀ | 78 % | ▶", "on")
    eq(hints(shot), select .. "ENTER_L Выключить " .. change, "a confirm takes it away")
end)

test("the table: two columns with names, the strip on the chosen cell alone, a dash where there is no section", function()
    for _, look in ipairs(LOOKS) do
        local shot = draw({ look = look, page = "sections", row = "section_heal", col = 2, inside = true,
            set = { live_heal = false } })
        local c1, c2 = 846 - 298, 846 - 108
        for x, name in pairs({ [c1] = "В бою", [c2] = "После боя" }) do
            local head = text(shot, name)
            near((head.x + head.x1) / 2, x, 0.01, name); eq(head.color, SAND, "in sand"); eq(head.y, TOP - 26, "over them")
        end
        local said, list = line(shot, 4, 0, 860)
        eq(said, "Лечение | Выключено | Включено", "no arrows")
        eq(list[1].color .. " " .. list[2].color .. " " .. list[3].color, WHITE .. " " .. GREY .. " " .. WHITE,
            "the row's name and the chosen cell white")
        near((list[2].x + list[2].x1) / 2, c1, 0.01, "in its column")
        said, list = line(shot, 1, 0, 860)
        eq(said, "Враги | — | Включено", "no such section in a fight"); eq(list[2].color, DIM, "a dim dash")
        if look == "native" then
            local strip = of(shot, "strip")[1]
            near(strip.x0, c2 - 95, 0.01, "the strip"); near(strip.x1, c2 + 95, 0.01, "on the cell")
        end
        local help = {}
        for _, c in ipairs(shot.texts) do
            if c.x >= 880 and c.middle < 700 then help[#help + 1] = c.text end
        end
        eq(table.concat(help, " "), "Сколько вылечил каждый в группе.", "the section's help")
    end
end)

test("the table: the page's name stands clear of the first column's, beside it and over it", function()
    for _, look in ipairs(LOOKS) do
        for _, lang in ipairs(LANGS) do
            i18n.set(lang)
            local title, column = i18n.t("sgroup_sections"), i18n.t("scol_live")
            for _, d in ipairs({ { 1280, 720 }, { 1920, 1080 }, { 3840, 2160 } }) do
                for _, scale in ipairs({ 0.5, 1, 2 }) do
                    local shot = draw({ look = look, lang = lang, display = d, scale = scale, page = "sections",
                        inside = true })
                    local name, head = text(shot, title), text(shot, column)
                    local where = string.format("%s %s %dx%d x%s", look, lang, d[1], d[2], scale)
                    eq(head.x - name.x1 >= 10, true, where .. ": beside it, " .. head.x - name.x1)
                    local _, _, _, under = Bounds.box({ fn = "text", text = title, x = name.x, y = name.y, px = name.px })
                    local _, over = Bounds.box({ fn = "text", text = column, x = head.x, y = head.y, px = head.px })
                    eq(over > under, true, where .. ": under it, " .. over - under)
                end
            end
        end
    end
    i18n.set("en")
end)

test("the keys: the game's signs of the keyboard as values; the row that waits says so", function()
    local pad = function() return "R_D", "x" end -- what the hints would show with a pad
    local shot = draw({ page = "keys", row = "journal_key", inside = true, sign = pad, key_sign = sign_of })
    local signs = {}
    for _, c in ipairs(of(shot, "key")) do
        if c.y < 700 then
            signs[#signs + 1] = c.tag
            near(c.x, 846 - 178, 0.01, "in the values' column")
            near(c.y, TOP + (#signs - 0.5) * ROW, 0.01, "in its row")
        else eq(c.tag, "R_D", "a hint's") end
    end
    eq(table.concat(signs, " "), "F6 F7 F8", "the keyboard's")
    eq(line(shot, 2, 0, 860), "Открыть журнал", "no arrows")
    shot = draw({ look = "imgui", page = "keys", inside = true })
    eq(line(shot, 1, 0, 860), "Показать или скрыть метр | F6", "the old look writes them")
    shot = draw({ page = "keys", inside = true, set = { toggle_key = 0xC0 } })
    eq(line(shot, 1, 0, 860), "Показать или скрыть метр | 0xC0", "and so does the game's for a key without a sign")
    for _, look in ipairs(LOOKS) do
        shot = draw({ look = look, page = "keys", row = "settings_key", inside = true, waiting = "settings_key" })
        local said, list = line(shot, 3, 0, 860)
        eq(said, "Открыть настройки | Нажми клавишу (Esc: отмена)", "it waits")
        eq(list[2].color, GOLD, "it stands out")
        eq(list[2].x1 <= 846, true, "in the row")
    end
end)

test("a reset asks for a second confirm in its own row, in both looks and languages", function()
    for _, look in ipairs(LOOKS) do
        for lang, want in pairs({ ru = { "Сбросить настройки", "Точно? Нажми ещё раз" },
            en = { "Reset Settings", "Sure? Press Again" } }) do
            local shot = draw({ look = look, lang = lang, page = "general", row = "reset", inside = true })
            eq(line(shot, 6, 0, 860), want[1], "nothing beside its name")
            shot = draw({ look = look, lang = lang, page = "general", row = "reset", inside = true, sure = "reset" })
            local said, list = line(shot, 6, 0, 860)
            eq(said, want[1] .. " | " .. want[2], "it asks")
            eq(list[2].color, GOLD, "it stands out"); eq(list[2].x1 <= 846, true, "in the row")
            eq(list[2].x > list[1].x1, true, "beside the name")
            eq(hints(shot):find(lang == "ru" and "Выбрать" or "Select", 1, true) ~= nil, true, "the hints stay")
        end
    end
end)

test("what opens the journal on a gamepad is a choice among the keys", function()
    local shot = draw({ page = "keys", row = "pad_open", inside = true, menu = true })
    eq(line(shot, 4, 0, 860), "Журнал с геймпада | ◀ | L1 + R3 | ▶", "with its arrows")
    eq(hints(shot), "ARROW_U ARROW_D Выбрать ARROW_L ARROW_R Изменить BACK Назад", "and its own hint")
    eq(button(shot, "next:pad_open") ~= nil, true, "for the mouse too")
end)

test("with a gamepad: its signs, two ways of its cross as one, and a wait for a key that says where", function()
    local TAGS = { [0x26] = "POV_U", [0x28] = "POV_D", [0x25] = "POV_L", [0x27] = "POV_R", [0x0D] = "R_D",
        [0x08] = "R_R", [0x1B] = "R_R", [0x77] = "R_R" }
    local LETTERS = { POV_U = "Up", POV_D = "Down", POV_L = "Left", POV_R = "Right", R_D = "Cross", R_R = "Circle" }
    local function sign(vk) return TAGS[vk], LETTERS[TAGS[vk]] end
    local function with(o)
        o.sign, o.pad, o.key_sign = sign, true, sign_of
        return draw(o)
    end
    eq(hints(with({})), "POV_UD Выбрать R_D Подтвердить R_R Закрыть", "among the pages")
    eq(hints(with({ from_journal = true })), "POV_UD Выбрать R_D Подтвердить R_R Назад", "from the journal")
    eq(hints(with({ inside = true })), "POV_UD Выбрать POV_LR Изменить R_R Назад", "a value")
    eq(hints(with({ page = "sections", row = "section_damage", inside = true })),
        "POV_UD Выбрать POV_LR Столбец R_D Изменить R_R Назад", "the table")
    eq(hints(with({ look = "imgui", inside = true, lang = "en" })),
        "Up/Down Select Left/Right Change Circle Back", "in letters")
    for _, look in ipairs(LOOKS) do
        for _, lang in ipairs({ "ru", "en" }) do
            local shot = with({ look = look, lang = lang, page = "sections", row = "section_damage", inside = true,
                menu = true })
            eq(button(shot, "up").x >= 74, true, look .. " " .. lang .. ": the longest line has its room")
            local left, right = button(shot, "left"), button(shot, "right")
            near(left.x + left.w, right.x, 0.01, "side by side"); near(left.y, right.y, 0.01, "in line")
        end
    end
    for _, look in ipairs(LOOKS) do
        local shot = with({ look = look, page = "keys", row = "toggle_key", inside = true, waiting = "toggle_key" })
        local said, list = line(shot, 1, 0, 860)
        eq(said, "Показать или скрыть метр | Нажми клавишу на клавиатуре", "the row")
        eq(list[2].x1 <= 846, true, "in the row")
        eq(hints(shot), (look == "native" and "R_R" or "Circle") .. " Отмена", "what gives the wait up")
        -- each half of the cross is the button of its key
        for id, want in pairs({ up = { "select_step", -1 }, down = { "select_step", 1 }, left = { "step", -1 },
                                right = { "step", 1 } }) do
            local a = with({ look = look, inside = true, menu = true, press = "##dd2dm_s" .. id }).actions
            eq(a[want[1]], want[2], id)
        end
    end
end)

test("the hints: what the keys do where the choice is", function()
    local function said(o) return hints(draw(o)) end
    local select = "ARROW_U ARROW_D Выбрать "
    eq(said({}), select .. "ENTER_L Подтвердить F8 Закрыть", "among the pages")
    eq(said({ set = { settings_key = 0x75, toggle_key = 0x77 } }), select .. "ENTER_L Подтвердить F6 Закрыть",
        "the key he chose")
    eq(said({ from_journal = true }), select .. "ENTER_L Подтвердить BACK Назад", "opened from the journal")
    eq(said({ inside = true }), select .. "ARROW_L ARROW_R Изменить BACK Назад", "a value")
    eq(said({ page = "keys", inside = true }), select .. "ENTER_L Назначить BACK Назад", "a key")
    eq(said({ page = "keys", inside = true, waiting = "toggle_key" }), "ESC Отмена", "a key that waits")
    eq(said({ page = "sections", row = "section_damage", inside = true }),
        select .. "ARROW_L ARROW_R Столбец ENTER_L Изменить BACK Назад", "a section with two switches")
    eq(said({ page = "sections", row = "section_armor", inside = true }), select .. "ENTER_L Изменить BACK Назад",
        "with one")
    eq(said({ look = "imgui", lang = "en", inside = true }), "Up Down Select Left Right Change Backspace Back",
        "the old look, in letters")
end)

-- Movement ----------------------------------------------------------------------------------------------

local function rows_x(shot) return text(shot, "Размер цифр урона").x - 8 end

test("a confirm: all columns slide left in 11/60 s, evenly; back is the same the other way", function()
    for _, look in ipairs(LOOKS) do
        local show = open({ look = look, page = "numbers", row = "boss_hp_numbers" })
        eq(rows_x(show.frame()), 394, "as it opens it stands")
        show.wait(3)
        near(rows_x(show.frame({ inside = true })), 394 - 320, 0.01, "after a long gap it is there")
        show = open({ look = look, page = "numbers", row = "boss_hp_numbers" })
        show.frame()
        local last = 394
        show.frame({ inside = true })
        for n = 1, 11 do
            show.wait(1 / 60)
            local shot = show.frame()
            near(rows_x(shot), 394 - 320 * n / 11, 0.01, "after " .. n .. "/60 s")
            eq(rows_x(shot) < last, true, "on its way"); last = rows_x(shot)
            -- the pages go with them and are gone before they reach the frame
            if has(shot, "Общее") then
                near(text(shot, "Общее").x - 8, L - 320 * n / 11, 0.01, "the pages go along")
                eq(text(shot, "Общее").x - 8 >= 0, true, "in the frame")
            else
                eq(L - 320 * n / 11 <= 0, true, "they are gone when there is no room")
            end
        end
        show.wait(1)
        eq(rows_x(show.frame()), 74, "it stays there")
        show.frame({ inside = false })
        show.wait(5.5 / 60)
        near(rows_x(show.frame()), 394 - 160, 0.01, "half way back")
        show.frame({ inside = true })
        show.wait(2.2 / 60)
        near(rows_x(show.frame()), 394 - 160 - 64, 0.01, "turned round on the way: from where it was")
    end
end)

test("the movement goes by time: the same at 30, 60 and 240 frames a second, and through a pause", function()
    local places = {}
    for _, fps in ipairs({ 30, 60, 240 }) do
        local show = open({ page = "numbers", row = "enemy_hp_size" })
        show.frame()
        show.frame({ inside = true })
        for _ = 1, fps / 30 * 2 do
            show.wait(1 / fps)
            places[fps] = show.frame()
        end
    end
    near(rows_x(places[30]), rows_x(places[60]), 0.01, "after 4/60 s"); near(rows_x(places[240]), rows_x(places[60]), 0.01, "")
    local a, b = of(places[30], "strip")[1], of(places[240], "strip")[1]
    eq(math.abs(a.x0 - b.x0) < 30 and math.abs(a.y0 - b.y0) < 30, true, "the strip too, but for its first step")
end)

test("the strip flies in 6/60 s from where it is: to another row, column or layer", function()
    local function strip(shot) return of(shot, "strip")[1] end
    local show = open({ page = "numbers", row = "hit_numbers", inside = true })
    show.frame()
    show.wait(1)
    local first = strip(show.frame({ row = "boss_hp_numbers" }))
    near(first.y0 - 2, TOP + 2 * ROW / 6, 0.01, "the first frame has its first step")
    for n = 2, 6 do
        show.wait(1 / 60)
        near(strip(show.frame()).y0 - 2, TOP + 2 * ROW * n / 6, 0.01, "step " .. n)
    end
    show.wait(1 / 60)
    near(strip(show.frame()).y0 - 2, TOP + 2 * ROW, 0.01, "there")
    -- another choice on the way: from where it is
    show.frame({ row = "hit_numbers" })
    show.wait(2 / 60)
    near(strip(show.frame()).y0 - 2, TOP + ROW, 0.01, "half way up")
    near(strip(show.frame({ row = "boss_hp_numbers" })).y0 - 2, TOP + ROW + ROW / 6, 0.01, "and down from there")
    -- a column of the table
    show = open({ page = "sections", row = "section_damage", col = 1, inside = true })
    near(strip(show.frame()).x0, 846 - 298 - 95, 0.01, "the first column")
    show.wait(1)
    show.frame({ col = 2 })
    show.wait(2 / 60)
    near(strip(show.frame()).x0, 846 - 298 - 95 + 95, 0.01, "half way to the second")
    -- from the pages to the row: along with the rows, which are on their way too
    show = open({ page = "numbers", row = "player_numbers" })
    local from = strip(show.frame())
    near(from.x0, 64, 0.01, "under the page")
    show.frame({ inside = true })
    show.wait(5 / 60)
    local there, shot = nil, show.frame()
    there = strip(shot)
    near(there.x0, rows_x(shot) - 10, 0.01, "at the row while that still moves")
    near(there.y0 - 2, TOP + 4 * ROW, 0.01, "at its height")
    -- another page, and back out of the rows: under the page again, seen only when the pages are
    show.wait(1)
    show.frame({ inside = false })
    for _ = 1, 7 do
        show.wait(1 / 60)
        shot = show.frame()
        if not has(shot, "Общее") and #of(shot, "strip") > 0 then
            eq(strip(shot).alpha < 1, true, "it fades where there are no pages yet")
        end
    end
    show.wait(1)
    shot = show.frame()
    near(strip(shot).x0, 64, 0.01, "at the page"); eq(strip(shot).alpha, 1, "in full")
end)

test("a clock that goes back: the strip stays in its column and sets off anew from where it is", function()
    local function strip(shot) return of(shot, "strip")[1] end
    local show = open({ page = "numbers", row = "hit_numbers", inside = true })
    show.frame()
    show.wait(1)
    show.frame({ row = "enemy_hp_size" })
    show.wait(2 / 60)
    local before = strip(show.frame()).y0
    near(before - 2, TOP + 2.5 * ROW, 0.01, "half way down five rows")
    show.wait(-50)
    local first = strip(show.frame()).y0
    near(first, before + 2.5 * ROW / 6, 0.01, "its first step from there")
    show.wait(5 / 60)
    near(strip(show.frame()).y0 - 2, TOP + 5 * ROW, 0.01, "and there in time")
    show.wait(-50)
    near(strip(show.frame()).y0 - 2, TOP + 5 * ROW, 0.01, "one that stands stays where it is")
    show.wait(-50)
    show.frame({ inside = false })
    show.wait(-50)
    local x = rows_x(show.frame())
    eq(x >= 74 and x <= 394, true, "and the columns stay in their way")
end)

test("on the way: the page's name and the help come in, nothing ever leaves the frame", function()
    local wrong = {}
    for _, lang in ipairs(LANGS) do
        for _, g in ipairs(SettingsView.GROUPS) do
            for _, d in ipairs({ { 1280, 720 }, { 2560, 1440 } }) do
                local show = open({ lang = lang, page = g.id, row = g.keys[#g.keys], display = d, menu = true })
                show.frame()
                for _, inside in ipairs({ true, false }) do
                    show.frame({ inside = inside })
                    for n = 1, 24 do
                        show.wait(1 / 120)
                        local shot = show.frame()
                        for _, p in ipairs(Bounds.problems(shot.raw, d[2], ui.calls_of("invisible_button"), true)) do
                            wrong[#wrong + 1] = string.format("%s %s %s %d: %s", lang, g.id, inside, n, p)
                        end
                    end
                end
            end
        end
    end
    eq(#wrong, 0, #wrong .. ": " .. table.concat(wrong, "\n", 1, math.min(#wrong, 12)))
    local show = open({ page = "enemy", row = "enemy_info" })
    show.frame()
    show.frame({ inside = true })
    local function alpha_of(s)
        local shot = show.frame()
        for _, c in ipairs(shot.texts) do
            if c.text:sub(1, #s) == s and (s ~= "Слабости врагов" or c.x > 200) then return c.color >> 24 end
        end
        return 0
    end
    show.wait(5 / 60)
    eq(alpha_of("Слабости врагов") .. " " .. alpha_of("Кратко: "), "0 0", "neither before the half of the way")
    show.wait(3.5 / 60)
    local name = alpha_of("Слабости врагов")
    eq(name > 60 and name < 200, true, "the page's name comes in"); eq(alpha_of("Кратко: "), 0, "the help not yet")
    show.wait(1.5 / 60)
    local help = alpha_of("Кратко: ")
    eq(help > 60 and help < 200, true, "then the help"); show.wait(1)
    eq(alpha_of("Слабости врагов") .. " " .. alpha_of("Кратко: "), "255 255", "in full at the end")
end)

-- Keys and the mouse ------------------------------------------------------------------------------------

local function told(a)
    local out = {}
    for _, k in ipairs({ "page", "row", "col", "select_step", "step", "activate", "back" }) do
        if a[k] and a[k] ~= 0 then out[#out + 1] = k .. " " .. tostring(a[k]) end
    end
    return table.concat(out, ", ")
end

test("keys: the arrows, Enter and Backspace, nothing else", function()
    local want = { [0x26] = "select_step -1", [0x28] = "select_step 1", [0x25] = "step -1", [0x27] = "step 1",
        [0x0D] = "activate true", [0x08] = "back true" }
    for vk, a in pairs(want) do eq(told(SettingsUI.key_actions({ [vk] = true })), a, string.format("0x%02X", vk)) end
    for vk in pairs(SettingsUI.KEYS) do eq(want[vk] ~= nil, true, string.format("0x%02X is told here", vk)) end
    eq(told(SettingsUI.key_actions({ [0x21] = true, [0x22] = true, [0x70] = true })), "", "PgUp and PgDn do nothing")
    eq(told(SettingsUI.key_actions({ [0x26] = true, [0x28] = true })), "", "up and down at once")
    eq(told(SettingsUI.key_actions(nil)), "", "none")
end)

test("the mouse: a page, a row, a cell, an arrow and every hint, while REFramework's menu is open", function()
    local function click(o, id)
        o.menu, o.press = true, "dd2dm_s" .. id
        local shot = draw(o)
        eq(#ui.pressed, 0, id .. " is there")
        return told(shot.actions)
    end
    local numbers = { page = "numbers", row = "damage_numbers_size" }
    eq(click(numbers, "page:keys"), "page 7", "a page")
    eq(click(numbers, "page:numbers"), "page 4", "the chosen one")
    eq(click({ page = "hidden_stats" }, "row:hidden_rings"), "row hidden_rings, activate true",
        "a switch beside the pages")
    eq(click(numbers, "next:damage_numbers_size"), "row damage_numbers_size, step 1", "an arrow there")
    eq(click(numbers, "up"), "select_step -1", "hints"); eq(click(numbers, "down"), "select_step 1", "")
    eq(click(numbers, "enter"), "activate true", ""); eq(click(numbers, "close"), "back true", "")
    numbers.inside = true
    eq(click(numbers, "row:boss_hp_numbers"), "row boss_hp_numbers", "a choice is only chosen")
    eq(click(numbers, "row:player_numbers"), "row player_numbers", "the player's numbers are one too")
    eq(click({ page = "hidden_stats", inside = true }, "row:hidden_rings"), "row hidden_rings, activate true",
        "a switch")
    eq(click(numbers, "prev:damage_numbers_size"), "row damage_numbers_size, step -1", "an arrow")
    eq(click(numbers, "left"), "step -1", "hints"); eq(click(numbers, "right"), "step 1", "")
    eq(click(numbers, "back"), "back true", "")
    local table_page = { page = "sections", inside = true }
    eq(click(table_page, "row:summary_heal"), "row section_heal, col 2, activate true", "a cell")
    eq(click(table_page, "row:live_taken"), "row section_taken, col 1, activate true", "the other column")
    eq(click(table_page, "row:section_heal"), "row section_heal", "its name")
    local keys = { page = "keys", inside = true }
    eq(click(keys, "row:journal_key"), "row journal_key, activate true", "a key")
    eq(click(keys, "enter"), "activate true", "its hint")
    keys.waiting = "toggle_key"
    eq(click(keys, "back"), "back true", "the wait's")
    -- none without the menu
    eq(#draw({ page = "numbers", inside = true }).buttons, 0, "no buttons without the menu")
end)

test("the buttons: whole rows and columns, one beside the other, none for the pages once they are left", function()
    every(function(o, where)
        o.menu = true
        local shot = draw(o)
        for i, a in ipairs(shot.buttons) do
            for j = i + 1, #shot.buttons do
                local b = shot.buttons[j]
                eq(a.x + a.w <= b.x + 0.01 or b.x + b.w <= a.x + 0.01 or a.y + a.h <= b.y + 0.01
                    or b.y + b.h <= a.y + 0.01, true, where .. ": " .. a.id .. " and " .. b.id)
            end
        end
        eq(button(shot, "page:general") ~= nil, not o.inside, where .. ": the pages' buttons")
    end)
    local shot = draw({ page = "numbers", row = "enemy_hp_size", inside = true, menu = true })
    local row = button(shot, "row:player_numbers")
    near(row.x, 64, 0.01, "a row"); near(row.w, 792, 0.01, "as wide as its strip"); near(row.h, ROW, 0.01, "as high")
    eq(button(shot, "next:player_numbers"), nil, "arrows only at the chosen row")
    local arrow = button(shot, "next:enemy_hp_size")
    near(arrow.x + arrow.w, 856, 0.01, "to the end of the row")
end)

-- Odds and ends -------------------------------------------------------------------------------------------

test("an error while drawing is the answer, everything begun is ended, the actions kept", function()
    for _, look in ipairs(LOOKS) do
        local shot = draw({ look = look, menu = true, press = "dd2dm_spage:meter", broken = true,
            sign = function() error("no sign") end })
        eq(type(shot.err) == "string" and shot.err:find("no sign") ~= nil, true, look .. ": the message")
        eq(told(shot.actions), "page 2", "what was clicked before it")
    end
end)

test("the display's size missing: as large as on 1920 x 1080, and listed; found again by the other look", function()
    local asked = ui.imgui.get_display_size
    ui.imgui.get_display_size = nil
    local w = draw({ look = "imgui", scale = 1 }).window
    ui.imgui.get_display_size = asked
    eq(T.str(SettingsUI.missing()), "get_display_size", "listed")
    near(w.x + w.w / 2, 960 * Gfx.factor(), 1, "in the middle of that")
    local s = settings({})
    local rec = Native.install() -- another epoch
    SettingsUI.draw({ model = SettingsView.build(s, i18n), page = 1, row = "scale", inside = false }, s)
    rec.remove()
    eq(#SettingsUI.missing(), 0, "asked again")
end)

test("the help is wrapped once for a text and a size", function()
    local s = settings({})
    local state = { model = SettingsView.build(s, i18n), page = 2, row = "backdrop", inside = true, sign = sign_of }
    local rec = Native.install()
    local measured = 0
    rec.width = function(t, px)
        measured = measured + 1
        return Bounds.width(t, px)
    end
    SettingsUI.reset()
    SettingsUI.draw(state, s)
    local first = measured
    SettingsUI.draw(state, s)
    eq(first > 20, true, "measured: " .. first); eq(measured, first, "nothing more in the next frame")
    -- another text, and the same text at another size, whose letters are of other widths: wrapped anew
    local function lines()
        rec.clear()
        SettingsUI.draw(state, s)
        local out = {}
        for _, c in ipairs(rec.calls_of("text")) do
            if c.color == SAND and c.px < 21 * Gfx.scale(s.values) and c.y > 300 then out[#out + 1] = c.text end
        end
        return out
    end
    i18n.set("en")
    state.model = SettingsView.build(s, i18n)
    local help = lines()
    eq(table.concat(help, " "):find(i18n.t("setting_help_backdrop"), 1, true), 1, "the backdrop's help")
    state.row = "summary_autohide"
    eq(table.concat(lines(), " "), i18n.t("setting_help_summary_autohide"), "another row's")
    state.row = "backdrop"
    eq(#lines(), #help, "the backdrop's again")
    rec.width = function(t, px) return Bounds.width(t, px) * (px > 25 and 1.5 or 1) end
    s:set("scale", 1.4)
    local wide = lines()
    eq(#wide > #help, true, "larger, in more lines: " .. #help .. " and " .. #wide)
    eq(table.concat(wide, " "), table.concat(help, " "), "the same words")
    rec.remove()
end)

i18n.set("en")
T.finish()
