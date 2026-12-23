package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

-- The journal's window as it is drawn (ui/journal.lua, its pen ui/journal_pen.lua, its pages ui/journal_tabs.lua), in
-- both looks. What is drawn is looked at in the window's own units (Pen.W x Pen.H), the same on every display.
local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local ui = require("stubs/ui").install()
local Native = require("stubs/native")
local Bounds = require("window_bounds")
local i18n = require("DD2DamageMeter/i18n")
local Settings = require("DD2DamageMeter/settings")
local Journal = require("DD2DamageMeter/journal")
local JournalTabs = require("DD2DamageMeter/journal_tabs")
local Fight = require("DD2DamageMeter/fight")
local Session = require("DD2DamageMeter/session")
local Skin = require("DD2DamageMeter/native/skin")
local Gfx = require("DD2DamageMeter/ui/gfx")
local Kit = require("DD2DamageMeter/ui/kit")
local Pen = require("DD2DamageMeter/ui/journal_pen")
local JournalUI = require("DD2DamageMeter/ui/journal")
local F = require("journal_fixture")

local C = Pen.COLORS
local L, R = Pen.LEFT, Pen.RIGHT
local LOOKS = { "native", "imgui" }

-- imgui's letters in the same proportions as the game's (Bounds.width counts the game's larger size in).
local function imgui_width(s, px) return Bounds.width(s, px) / 1.2 end
ui.imgui.calc_text_size = function(s)
    local px = ui.fonts[#ui.fonts] or 16
    return { x = imgui_width(s, px), y = px }
end

-- The keys the journal draws, as game/key_signs.lua and the entry file name them.
local TAGS = { [0x21] = "PAGE_U", [0x22] = "PAGE_D", [0x25] = "ARROW_L", [0x26] = "ARROW_U", [0x27] = "ARROW_R",
    [0x28] = "ARROW_D", [0x76] = "F7", [0x77] = "F8", [0x78] = "F9", [0x52] = "R" }
local NAMES = { [0x21] = "PgUp", [0x22] = "PgDn", [0x25] = "Left", [0x26] = "Up", [0x27] = "Right", [0x28] = "Down",
    [0x76] = "F7", [0x77] = "F8", [0x78] = "F9", [0x52] = "R" }

local function sign_of(vk) return TAGS[vk], NAMES[vk] end
-- The same while a gamepad is in use.
local PAD_TAGS = { [0x21] = "LT_B", [0x22] = "RT_B", [0x25] = "LT_T", [0x26] = "POV_U", [0x27] = "RT_T",
    [0x28] = "POV_D", [0x76] = "R_R", [0x77] = "R_U", [0x52] = "R_L" }
local PAD_NAMES = { [0x21] = "L2", [0x22] = "R2", [0x25] = "L1", [0x26] = "Up", [0x27] = "R1", [0x28] = "Down",
    [0x76] = "Circle", [0x77] = "Triangle", [0x52] = "Square" }
local function pad_sign(vk) return PAD_TAGS[vk], PAD_NAMES[vk] end
local function letters_of(vk) return nil, NAMES[vk] end

local BUILD = { summary = JournalTabs.summary, enemies = Journal.enemies, skills = JournalTabs.skills,
    defense = JournalTabs.defense }

-- o.session: the page of the whole session of this sum, "none" for one without a fight; o.sure: its second question.
local function state(o)
    o = o or {}
    local snap, ctx = o.snap or F.snap, (o.ctx or F.ctx)(o.lang or "ru")
    local tab = o.tab or "summary"
    if o.session then
        local total = o.session ~= "none" and o.session or nil
        local build = tab == "summary" and JournalTabs.session or BUILD[tab]
        return { tab = tab, header = JournalTabs.session_header(total, ctx), sign = o.sign or sign_of,
            body = total and build(total, ctx, o.sel or 1), session = { sure = o.sure == true } }
    end
    return { tab = tab, header = Journal.header(snap, ctx, o.index or 2, o.count or 32),
        body = BUILD[tab](snap, ctx, o.sel or 1), sign = o.sign or sign_of }
end

local function settings(o)
    local saved = { scale = o.scale or 1.05, scale_by_display = true, journal_key = o.key }
    return Settings.load({ read = function() return saved end, write = function() end })
end

-- One frame. o: look ("native"), display ({ 2560, 1440 }: a unit is a pixel at the scale 1.05), scale, key (the
-- journal's), menu (REFramework's open), press, hovered (a button's id), st (the state; else state(o)), broken (the
-- error is wanted).
-- -> shot = { actions, err, window = { x, y, w, h } and u in pixels, calls, texts, buttons (all in units, a text with
--    x1 and its middle), raw = the native calls }
local X, Y, SIZE = { "x", "x0", "x1" }, { "y", "y0", "y1" }, { "w", "h", "size", "px" }

local function draw(o)
    o = o or {}
    ui.reset()
    local d = o.display or { 2560, 1440 }
    ui.display = { x = d[1], y = d[2] }
    ui.drawing_ui = o.menu == true
    if o.press then ui.press(o.press) end
    if o.hovered then ui.hovered[o.hovered] = true end
    local native = o.look ~= "imgui"
    local rec = native and Native.install() or nil
    if rec then
        rec.width = Bounds.width
        if o.icons == false then setmetatable(rec.icons, { __index = function() return false end }) end
    end
    JournalUI.reset()
    local ok, actions, err = pcall(JournalUI.draw, o.st or state(o), settings(o))
    if rec then rec.remove() end
    if not ok then error("draw raised: " .. tostring(actions), 2) end
    if err and not o.broken then error("draw failed: " .. err, 2) end
    eq(ui.balanced(), true, "stacks balanced")
    local pos, size = ui.calls_of("set_next_window_pos")[1], ui.calls_of("set_next_window_size")[1]
    local win = pos and size and { x = pos.x, y = pos.y, w = size.w, h = size.h } or nil
    local shot = { actions = actions, err = err, window = win, calls = {}, texts = {}, buttons = {}, raw = rec,
        native = native }
    if not win then return shot end
    local u = Gfx.scale(settings(o).values) * 1120 / Pen.W
    u = math.min(u, Gfx.factor() * (1080 - 32) / Pen.H)
    shot.u = u
    local function units(c)
        local r = setmetatable({}, { __index = c })
        for _, f in ipairs(X) do r[f] = c[f] and (c[f] - win.x) / u end
        for _, f in ipairs(Y) do r[f] = c[f] and (c[f] - win.y) / u end
        for _, f in ipairs(SIZE) do r[f] = c[f] and c[f] / u end
        r.raw, r.color = c, c.color or c.col
        return r
    end
    for _, c in ipairs(rec and rec.calls or ui.calls) do
        if c.layer == "window" and (not rec or Bounds.seen(c)) then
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

local function of(shot, fn)
    local out = {}
    for _, c in ipairs(shot.calls) do
        if c.fn == fn then out[#out + 1] = c end
    end
    return out
end

-- The n-th (1) text `s`; an error when there is none.
local function text(shot, s, n)
    n = n or 1
    for _, c in ipairs(shot.texts) do
        if c.text == s then
            n = n - 1
            if n == 0 then return c end
        end
    end
    error("no text «" .. s .. "» in " .. table.concat((function()
        local all = {}
        for i, c in ipairs(shot.texts) do all[i] = c.text end
        return all
    end)(), " | "), 2)
end

local function has(shot, s)
    for _, c in ipairs(shot.texts) do
        if c.text == s then return true end
    end
    return false
end

-- The texts on one line, from the left.
local function line(shot, middle, from, to)
    local list, out = {}, {}
    for _, c in ipairs(shot.texts) do
        if math.abs(c.middle - middle) < 4 and c.x >= (from or 0) and c.x1 <= (to or Pen.W) then list[#list + 1] = c end
    end
    table.sort(list, function(a, b) return a.x < b.x end)
    for i, c in ipairs(list) do out[i] = c.text end
    return table.concat(out, " | "), list
end

local function button(shot, id)
    for _, b in ipairs(shot.buttons) do
        if b.id == id then return b end
    end
    error("no button " .. id, 2)
end

-- Each look with each tab: fn(look, tab).
local function each_page(fn)
    for _, look in ipairs(LOOKS) do
        for _, tab in ipairs(Journal.TABS) do fn(look, tab) end
    end
end

-- The frame -----------------------------------------------------------------------------------------

local DISPLAYS = { { 1280, 720 }, { 1920, 1080 }, { 1920, 1200 }, { 2560, 1440 }, { 3440, 1440 }, { 3840, 2160 } }
local SCALES = { 0.5, 0.85, 1, 1.05, 1.3, 2 }

test("one window for every tab, whole on every display at every scale, in the middle", function()
    for _, look in ipairs(LOOKS) do
        for _, d in ipairs(DISPLAYS) do
            for _, scale in ipairs(SCALES) do
                local where = string.format("%s %dx%d x%s", look, d[1], d[2], scale)
                local first
                for _, tab in ipairs(Journal.TABS) do
                    local w = draw({ look = look, tab = tab, display = d, scale = scale }).window
                    local size = string.format("%d %d %d %d", w.x, w.y, w.w, w.h)
                    first = first or size
                    eq(size, first, where .. " " .. tab .. ": the same window")
                    eq(w.x >= 0 and w.y >= 0 and w.x + w.w <= d[1] and w.y + w.h <= d[2], true, where .. ": whole")
                    near(w.x + w.w / 2, d[1] / 2, 1, where .. ": in the middle")
                    near(w.h / w.w, Pen.H / Pen.W, 0.002, where .. ": its shape")
                end
            end
        end
    end
end)

test("the size: the scale's until the display is too small for it, and then all it has", function()
    local w = draw({}).window
    eq(w.w .. " x " .. w.h, "1568 x 980", "the design's own size on 2560 x 1440 at 105 %")
    eq(draw({ scale = 0.5 }).window.w, 747, "half of 1 120 px at 1920, 4/3 of it here")
    local most = draw({ scale = 2, display = { 1920, 1080 } }).window
    eq(most.y .. " " .. most.h, "16 1048", "as high as the display less 16 px on each side")
    eq(draw({ scale = 1.4, display = { 1920, 1080 } }).window.h, 980, "and before that as asked")
    near(draw({ scale = 0.5 }).window.y, 0.075 * 1440, 1, "a small one hangs near the top")
end)

test("without a fight, or a tab's model, the window is the same, with its tabs and hints", function()
    for _, look in ipairs(LOOKS) do
        local header = Journal.header(nil, F.ctx("ru"), 0, 0)
        for _, tab in ipairs(Journal.TABS) do
            local empty = draw({ look = look, st = { tab = tab, header = header, body = BUILD[tab](nil, F.ctx("ru"), 1),
                sign = sign_of } })
            eq(empty.window.h, 980, "its size"); eq(has(empty, "Боёв пока нет"), true, "it says so")
            eq(has(empty, "Враги") and has(empty, "Закрыть"), true, "tabs and hints")
            local bare = draw({ look = look, st = { tab = tab, sign = sign_of } })
            eq(bare.window.h, 980, "nothing at all: its size"); eq(has(bare, "Закрыть"), true, "and its hints")
        end
        eq(has(draw({ look = look, st = { tab = "record", header = header } }), "Сводка"), true, "an unknown tab")
    end
end)

test("the display's size missing: as large as on 1920 x 1080, and listed; the window's size call missing", function()
    local asked, sized = ui.imgui.get_display_size, ui.imgui.set_next_window_size
    ui.imgui.get_display_size = nil
    local w = draw({ look = "imgui", scale = 1 }).window
    ui.imgui.get_display_size = asked
    eq(T.str(JournalUI.missing()), "get_display_size", "listed")
    near(w.x + w.w / 2, 960 * Gfx.factor(), 1, "in the middle of that")
    ui.imgui.set_next_window_size = nil
    draw({ look = "imgui" })
    ui.imgui.set_next_window_size = sized
    eq(T.str(JournalUI.missing()), "set_next_window_size", "listed")
    draw({ look = "imgui" })
    eq(#JournalUI.missing(), 0, "a reset forgets them")
end)

test("the old look: a dark panel; the game's: leather and vines, no box of its own", function()
    local n = draw({}).raw
    eq(#n.calls_of("leather", "back") .. " " .. #n.calls_of("corners", "back"), "1 1", "leather, vines")
    draw({ look = "imgui" })
    eq(ui.calls_of("add_rect_filled")[1].layer, "background", "the panel behind the window")
end)

-- The row of tabs -----------------------------------------------------------------------------------

test("the tabs: equal parts between two lines, thin uprights between them, a key's sign at each end", function()
    for _, look in ipairs(LOOKS) do
        local shot = draw({ look = look, tab = "enemies" })
        local across, up = {}, {}
        for _, c in ipairs(of(shot, "add_rect_filled")) do
            if c.color == C.line and c.y1 < 100 then
                if c.x1 - c.x0 > 100 then across[#across + 1] = c else up[#up + 1] = c end
            end
        end
        eq(#across, 2, look .. ": two lines")
        for _, c in ipairs(across) do near(c.x0, L, 0.6, "from side"); near(c.x1, R, 0.6, "to side") end
        eq(#up, 7, "the ends, the two cells and three between the names")
        table.sort(up, function(a, b) return a.x0 < b.x0 end)
        local parts = {}
        for i = 2, 5 do parts[#parts + 1] = up[i + 1].x0 - up[i].x0 end
        for i, part in ipairs(parts) do near(part, parts[1], 0.01, "part " .. i .. " as wide as the first") end
        for i, name in ipairs({ "Сводка", "Враги", "Навыки", "Защита" }) do
            local t = text(shot, name)
            near((t.x + t.x1) / 2, (up[i + 1].x0 + up[i + 2].x0) / 2, 0.6, name .. " in the middle of its part")
            near(t.middle, (across[1].y0 + across[2].y0) / 2, 0.6, "and of its height")
            eq(t.color, name == "Враги" and C.tab_on or C.tab, "the chosen one light, the others dim")
        end
        if look == "native" then
            local keys = of(shot, "key")
            eq(keys[1].tag .. " " .. keys[2].tag, "ARROW_L ARROW_R", "the game's signs")
            near(keys[1].x, (up[1].x0 + up[2].x0) / 2, 1, "in the middle of the first cell")
            near(keys[2].x, (up[6].x0 + up[7].x1) / 2, 1, "and of the last")
        else
            eq(text(shot, "Left").x1 < up[2].x0 and text(shot, "Left").x > up[1].x0, true, "the key's name in its cell")
            eq(text(shot, "Right").x1 < R and text(shot, "Right").x > up[6].x0, true, "and in the last")
        end
    end
end)

test("a key without a sign in the game's look is its name in letters, in the same place", function()
    local with, without = draw({ tab = "enemies" }), draw({ tab = "enemies", sign = letters_of })
    eq(#of(with, "key"), 8, "tabs, fights, close, settings, choice"); eq(#of(without, "key"), 0, "no signs")
    for i, name in ipairs({ "Left", "Right", "PgDn", "PgUp", "F7", "F8", "Down", "Up" }) do
        local key, t = of(with, "key")[i], text(without, name)
        near(t.middle, key.y, 0.6, name .. " at the same height")
        eq(key.tag, TAGS[({ 0x25, 0x27, 0x22, 0x21, 0x76, 0x77, 0x28, 0x26 })[i]], "the sign of " .. name)
    end
end)

-- The fight's line ----------------------------------------------------------------------------------

test("the fight's line: the outcome white, the time and the enemies in sand, gaps between them", function()
    for _, look in ipairs(LOOKS) do
        local shot = draw({ look = look })
        local out, time, names = text(shot, "Победа"), text(shot, "4:15"), text(shot, "Огр, Ящер ×2")
        eq(out.color, C.white, "the outcome"); eq(time.color .. " " .. names.color, C.sand .. " " .. C.sand, "the rest")
        near(out.x, L, 0.01, "from the left side")
        eq(time.x - out.x1 >= 12 and names.x - time.x1 >= 24, true, "clear gaps")
    end
end)

test("no dot separates anything, in any tab, look and language", function()
    each_page(function(look, tab)
        for _, lang in ipairs({ "ru", "en" }) do
            for _, o in ipairs({ { }, { snap = F.crowd(4), ctx = F.crowd_ctx } }) do
                for _, t in ipairs(draw({ look = look, tab = tab, lang = lang, snap = o.snap, ctx = o.ctx }).texts) do
                    eq(t.text:find("·", 1, true), nil, look .. " " .. tab .. ": " .. t.text)
                end
            end
        end
    end)
end)

test("the switch between the fights: a sign, «Бой 2 из 32», a sign, at the right end; no fight, none", function()
    for _, look in ipairs(LOOKS) do
        local shot = draw({ look = look, menu = true })
        local t, newer, older = text(shot, "Бой 2 из 32"), button(shot, "jhist_prev"), button(shot, "jhist_next")
        near(older.x + older.w, R, 0.01, "its end is the side's")
        eq(newer.x + newer.w <= t.x and t.x1 <= older.x, true, "the text between the signs")
        eq(t.color, C.sand, "in sand")
        eq(has(draw({ look = look, index = 1, count = 1 }), "Бой 1 из 1"), true, "the session is beside the only one")
        local none = draw({ look = look, menu = true,
            st = { tab = "summary", header = Journal.header(nil, F.ctx("ru"), 1, 0), sign = sign_of } })
        for _, x in ipairs(none.texts) do eq(x.text:find("Бой ", 1, true), nil, "no text") end
        for _, b in ipairs(none.buttons) do eq(b.id:find("jhist", 1, true), nil, "no signs") end
        if look == "native" then eq(#of(none, "key"), 4, "the tabs', Close's and Settings' only") end
    end
end)

test("many kinds: as many named as there is room for, never into the switch", function()
    for _, look in ipairs(LOOKS) do
        local st = state({ snap = F.crowd(4), ctx = F.crowd_ctx })
        st.header.names = { string.rep("Огр ", 60), string.rep("Огр ", 12), "Огр, ещё 13" }
        eq(has(draw({ look = look, st = st }), string.rep("Огр ", 12)), true, "the second fits")
        st.header.names = { string.rep("Огр ", 60) }
        local shot = draw({ look = look, st = st })
        local cut
        for _, t in ipairs(shot.texts) do
            if t.text:find("Огр Огр", 1, true) then cut = t end
        end
        eq(cut.text:sub(-#"…"), "…", "the shortest is cut when even it does not fit")
        eq(cut.x1 < text(shot, "Бой 2 из 32").x - 20, true, "before the switch")
    end
end)

-- The hints and the keys ----------------------------------------------------------------------------

test("the hints: Close with the key the user set, Settings, Select where there is a list, left of them", function()
    for _, look in ipairs(LOOKS) do
        for _, tab in ipairs(Journal.TABS) do
            local shot = draw({ look = look, tab = tab, key = 0x78 })
            local close = text(shot, "Закрыть")
            near(close.x1, R, 0.01, "at the bottom right"); eq(close.y > 915, true, "under the page")
            local setup = text(shot, "Настройки")
            eq(setup.x1 < close.x - 30, true, "Settings left of it"); near(setup.middle, close.middle, 0.01, "in line")
            local lists = tab == "enemies" or tab == "skills"
            eq(has(shot, "Выбрать"), lists, tab .. ": a choice or none")
            if lists then eq(text(shot, "Выбрать").x1 < setup.x - 30, true, "left of them") end
            if look == "native" then
                local tags = {}
                for _, k in ipairs(of(shot, "key")) do
                    if k.y > 900 then tags[#tags + 1] = k.tag end
                end
                eq(table.concat(tags, " "), lists and "F9 F8 ARROW_D ARROW_U" or "F9 F8", "their signs")
            else
                eq(has(shot, "F9"), true, "the key's name"); eq(has(shot, "Up"), lists, "and those of the choice")
            end
            for _, t in ipairs(shot.texts) do
                for _, arrow in ipairs({ "←", "→", "↑", "↓" }) do
                    eq(t.text:find(arrow, 1, true), nil, "no arrows of letters: " .. t.text)
                end
            end
        end
    end
    eq(has(draw({ lang = "en", tab = "skills" }), "Select"), true, "English")
    eq(has(draw({ lang = "en" }), "Close"), true)
end)

test("with a gamepad every sign is the button's, and the choice's two ways are one cross", function()
    for _, look in ipairs(LOOKS) do
        local shot = draw({ look = look, tab = "enemies", sign = pad_sign, menu = true })
        if look == "native" then
            local tags = {}
            for i, k in ipairs(of(shot, "key")) do tags[i] = k.tag end
            eq(table.concat(tags, " "), "LT_T RT_T RT_B LT_B R_R R_U POV_UD", "the signs")
        else
            for _, name in ipairs({ "L1", "R1", "L2", "R2", "Circle", "Triangle", "Up/Down" }) do
                eq(has(shot, name), true, "in letters: " .. name)
            end
            eq(has(shot, "Up") or has(shot, "Down"), false, "no single ways")
        end
        -- each half of the cross is its way for the mouse, and nothing overlaps
        local down, up, word = button(shot, "jsel_next"), button(shot, "jsel_prev"), text(shot, "Выбрать")
        near(up.y + up.h, down.y, 0.01, "one over the other"); near(up.x, down.x, 0.01, "alike")
        eq(down.x + down.w < word.x, true, "before the word")
        eq(word.x1 < button(shot, "jsettings").x, true, "clear of the next hint")
        for id, step in pairs({ jsel_next = 1, jsel_prev = -1 }) do
            local a = draw({ look = look, tab = "enemies", sign = pad_sign, menu = true, press = id }).actions
            eq(a.select_step, step, id)
        end
    end
end)

test("keys: Left and Right the tabs, PgUp and PgDn the fights, Up and Down the choice, R starts over", function()
    local function act(...)
        local down = {}
        for _, vk in ipairs({ ... }) do down[vk] = true end
        local a = JournalUI.key_actions(down)
        return a.tab_step .. " " .. a.history .. " " .. a.select_step
    end
    eq(act(0x25), "-1 0 0", "Left"); eq(act(0x27), "1 0 0", "Right")
    eq(act(0x21), "0 -1 0", "PgUp: a newer fight"); eq(act(0x22), "0 1 0", "PgDn: an older one")
    eq(act(0x26), "0 0 -1", "Up"); eq(act(0x28), "0 0 1", "Down")
    eq(act(0x24, 0x23), "0 0 0", "Home and End do nothing")
    eq(act(0x25, 0x27), "0 0 0", "two at once cancel out"); eq(act(0x27, 0x28), "1 0 1", "two of different fields")
    local n = 0
    for _ in pairs(JournalUI.KEYS) do n = n + 1 end
    eq(n, 7, "seven keys")
    eq(JournalUI.key_actions({ [0x52] = true }).start_over, true, "R")
    eq(JournalUI.key_actions(nil).tab_step, 0, "none pressed")
    eq(JournalUI.key_actions({ [0x25] = true }).start_over, false, "another key: not that")
end)

test("the mouse: a click on a tab, a row or a sign does what its key does", function()
    for _, look in ipairs(LOOKS) do
        local function act(id, tab)
            local a = draw({ look = look, tab = tab or "enemies", menu = true, press = id }).actions
            return string.format("%s %d %d %s %d %s", a.tab, a.tab_step, a.history, a.select, a.select_step, a.close)
        end
        eq(act("nothing"), "nil 0 0 nil 0 false", look .. ": no click")
        eq(act("jtab:defense"), "defense 0 0 nil 0 false", "a tab")
        eq(act("jtab_prev"), "nil -1 0 nil 0 false", "Left"); eq(act("jtab_next"), "nil 1 0 nil 0 false", "Right")
        eq(act("jhist_prev"), "nil 0 -1 nil 0 false", "PgUp"); eq(act("jhist_next"), "nil 0 1 nil 0 false", "PgDn")
        eq(act("jrow:2"), "nil 0 0 2 0 false", "a row"); eq(act("jrow:3", "skills"), "nil 0 0 3 0 false", "of a list")
        eq(act("jsel_prev"), "nil 0 0 nil -1 false", "Up"); eq(act("jsel_next"), "nil 0 0 nil 1 false", "Down")
        eq(act("jclose"), "nil 0 0 nil 0 true", "Close")
        eq(draw({ look = look, menu = true, press = "jsettings" }).actions.settings, true, "Settings")
        eq(draw({ look = look, menu = true, press = "jclose" }).actions.settings, false, "only there")
    end
end)

test("the mouse works while REFramework's menu is open, and only then", function()
    each_page(function(look, tab)
        local open, shut = draw({ look = look, tab = tab, menu = true }), draw({ look = look, tab = tab })
        eq(#shut.buttons, 0, "no buttons without the menu")
        eq(ui.calls_of("begin_window")[1][3] & 512, 512, "nor any mouse input")
        local ids = {}
        for _, b in ipairs(open.buttons) do
            eq(ids[b.id], nil, "one button of the id " .. b.id)
            ids[b.id] = true
        end
        eq(ids["jtab:" .. tab] and ids.jclose and ids.jhist_next, true, tab .. ": its buttons")
    end)
end)

test("a button is where its sign or name is", function()
    for _, look in ipairs(LOOKS) do
        local shot = draw({ look = look, tab = "enemies", menu = true })
        local function holds(id, x0, y, x1)
            local b = button(shot, id)
            eq(b.x <= x0 + 0.5 and b.x + b.w >= x1 - 0.5 and b.y < y and b.y + b.h > y, true, look .. ": " .. id)
        end
        for id, name in pairs({ ["jtab:summary"] = "Сводка", ["jtab:defense"] = "Защита", jclose = "Закрыть",
                                jsettings = "Настройки", ["jrow:2"] = "Ящер" }) do
            local t = text(shot, name)
            holds(id, t.x, t.middle, t.x1)
        end
        if look == "native" then
            for i, id in ipairs({ "jtab_prev", "jtab_next", "jhist_next", "jhist_prev", "jclose", "jsettings",
                                  "jsel_next", "jsel_prev" }) do
                local k = of(shot, "key")[i]
                local half = Skin.KEY.w * Skin.FONT_K * k.px / 2
                holds(id, k.x - half, k.y, k.x + half)
            end
        end
    end
end)

-- The list ------------------------------------------------------------------------------------------

test("the chosen row: a strip, and one middle for it, the two lines and the picture, in every list", function()
    for _, look in ipairs(LOOKS) do
        for _, o in ipairs({ { tab = "enemies", sel = 1, name = "Высший скелет-военачальник", under = "3 703 701 HP" },
                             { tab = "enemies", sel = 9, name = "Ночной грабитель", under = "45 000 HP" },
                             { tab = "skills", sel = 1, name = "Вся группа", under = "8 582 456" },
                             { tab = "skills", sel = 3, name = "Alexandrina-Marie", under = "2 372 194" } }) do
            local shot = draw({ look = look, tab = o.tab, sel = o.sel, snap = F.crowd(4), ctx = F.crowd_ctx })
            local y0, y1
            if look == "native" then
                local strip = of(shot, "strip")
                eq(#strip, 1, "one strip"); eq(#of(shot, "select"), 0, "no other light")
                y0, y1 = strip[1].y0, strip[1].y1
            else
                for _, c in ipairs(of(shot, "add_rect_filled")) do
                    if c.color == Kit.COLORS.selected then y0, y1 = c.y0, c.y1 end
                end
            end
            local middle = (y0 + y1) / 2
            local names = {}
            for _, t in ipairs(shot.texts) do
                if math.abs(t.x - L - 70) < 1 and t.middle > y0 and t.middle < y1 then names[#names + 1] = t end
            end
            eq(#names, 2, "two lines")
            table.sort(names, function(a, b) return a.middle < b.middle end)
            local name, under = names[1], names[2]
            eq(name.text:sub(1, 12), o.name:sub(1, 12), "the row chosen"); eq(under.text, o.under, "the line under it")
            near((name.middle + under.middle) / 2, middle, 0.6, o.name .. ": the texts in the strip's middle")
            for _, fn in ipairs({ "badge", "crest" }) do
                for _, c in ipairs(of(shot, fn)) do
                    if c.x < L + 70 and c.y + c.size > y0 and c.y < y1 then
                        near(c.y + c.size / 2, middle, 0.6, "the picture too")
                    end
                end
            end
        end
    end
end)

test("the chosen name is white, the others grey; the game's strip is its own dim grey", function()
    local shot = draw({ tab = "enemies", sel = 2 })
    eq(text(shot, "Ящер").color, C.white, "chosen"); eq(text(shot, "Огр").color, C.name, "not chosen")
    eq(C.name, 0xFF969C9F, "the game's grey of a line not chosen")
    eq(Skin.STRIP.color, 0xFF6A726E, "the strip's colour"); eq(Skin.STRIP.alpha, 0.5, "half seen through")
    local who = draw({ tab = "skills", sel = 1 })
    eq(text(who, "Вся группа").color, C.white, "in the other list too"); eq(text(who, "Guts").color, C.name, "too")
end)

test("a list longer than its place goes along with the choice and has a thin bar at its right", function()
    local function rows_of(shot)
        local out = {}
        for _, b in ipairs(shot.buttons) do out[#out + 1] = b.id:match("^jrow:(%d+)$") end
        return table.concat(out, " ")
    end
    for _, look in ipairs(LOOKS) do
        local function at(sel)
            return draw({ look = look, tab = "enemies", sel = sel, menu = true, snap = F.crowd(4), ctx = F.crowd_ctx })
        end
        local n = #Journal.enemies(F.crowd(4), F.crowd_ctx("ru"), 1).rows
        eq(n > 15, true, "more than fit: " .. n)
        eq(rows_of(at(1)), "1 2 3 4 5 6 7 8 9 10", "from the top"); eq(rows_of(at(6)), "1 2 3 4 5 6 7 8 9 10", "still")
        eq(rows_of(at(9)), "4 5 6 7 8 9 10 11 12 13", "along with the choice")
        eq(rows_of(at(n)):match("%d+$"), tostring(n), "to the end")
        local function bar(shot)
            local track, thumb
            for _, c in ipairs(of(shot, "add_rect_filled")) do
                if c.x0 > L + 340 and c.x1 < L + 380 and c.y1 - c.y0 > 100 then
                    if c.color == C.line then track = c elseif c.color == C.thumb then thumb = c end
                end
            end
            return track, thumb
        end
        local track, first = bar(at(1))
        local _, last = bar(at(n))
        near((first.y1 - first.y0) / (track.y1 - track.y0), 10 / n, 0.01, "as long as what is shown of it")
        near(first.y0, track.y0, 0.6, "at the top"); near(last.y1, track.y1, 0.6, "at the bottom")
        for _, t in ipairs(at(1).texts) do
            if t.x < L + 330 then eq(t.text:find("^Ещё"), nil, "no line «N more» there") end
        end
        local short = draw({ look = look, tab = "enemies" })
        eq(bar(short), nil, "a short list has none")
    end
end)

-- Summary -------------------------------------------------------------------------------------------

test("summary: the totals over the columns they belong to, in their colours", function()
    for _, look in ipairs(LOOKS) do
        local shot = draw({ look = look })
        local m = JournalTabs.summary(F.snap, F.ctx("ru"))
        for _, c in ipairs({ { "Нанесено", m.dealt, C.gold }, { "В секунду", m.per_sec, C.white },
                             { "Получено", m.taken, C.lilac }, { "Вылечено", m.healed, C.green } }) do
            local head, total = text(shot, c[1]), text(shot, c[2])
            near(head.x1, total.x1, 0.01, c[1] .. ": one right end"); eq(total.color, c[3], "its colour")
            eq(total.middle > head.middle + 10, true, "under its name")
        end
        near(text(shot, m.per_sec).x1, text(shot, m.people[1].per_sec).x1, 0.01, "the column under it")
    end
end)

test("summary: a member's crest, name and numbers over his bar, against the best", function()
    local m = JournalTabs.summary(F.snap, F.ctx("ru"))
    local shot = draw({})
    local crest, bars = of(shot, "crest"), of(shot, "gauge")
    eq(crest[1].job .. " " .. crest[2].job, "4 2", "Torinald first, then Guts"); eq(#bars, 2, "a bar each")
    near(bars[1].share, 1, 1e-9, "the best one's is full"); near(bars[2].share, m.people[2].fill, 1e-9, "against it")
    eq(text(shot, "Torinald").color, C.white, "his name white beside the crest")
    local p = m.people[1]
    eq(line(shot, text(shot, "Torinald").middle), table.concat({ "Torinald", "Вор", p.dealt, p.share, p.per_sec,
        p.taken, "—" }, " | "), "his line, healed nothing")
    -- the old look has no crests: the same places, the names in their colours
    local old = draw({ look = "imgui" })
    near(text(old, "Torinald").x, text(shot, "Torinald").x, 0.01, "the same place")
    eq(text(old, "Torinald").color, Kit.actor_text("pawn", 4, 1), "his colour")
end)

test("summary: the enemies under it, large with a medallion and small without, and one row for the rest", function()
    local m = JournalTabs.summary(F.crowd(4), F.crowd_ctx("ru"))
    for _, look in ipairs(LOOKS) do
        local shot = draw({ look = look, snap = F.crowd(4), ctx = F.crowd_ctx })
        eq(has(shot, m.killed), true, "how many were killed")
        local shown, large = 0, 0
        for i, r in ipairs(m.rows) do
            local _, on = pcall(text, shot, r.hp)
            if type(on) == "table" and on.y > 540 then
                shown = shown + 1
                eq(shown, i, "from the largest down")
                near(on.px, r.badge and 20 or 19, 0.01, r.name .. ": large or small")
                large = large + (r.badge and 1 or 0)
            end
        end
        eq(shown > 3 and shown < #m.rows, true, "not all of them: " .. shown)
        eq(has(shot, m.rest[shown + 1].name), true, "one row for the rest: " .. m.rest[shown + 1].name)
        eq(has(shot, m.rest[shown + 1].status), true, "how many of them were killed")
        if look == "native" then
            local badges = of(shot, "badge")
            eq(#badges, large, "a medallion each"); eq(badges[1].number, m.rows[1].badge, "the largest one's first")
            eq(badges[1].size, 70, "its size")
        else
            eq(#of(shot, "badge"), 0, "none")
        end
    end
end)

test("summary: the highlights, each with whose it is; a line without a value is left out", function()
    local m = JournalTabs.summary(F.crowd(4), F.crowd_ctx("ru"))
    eq(#m.top, 5, "all five")
    local shot = draw({ snap = F.crowd(4), ctx = F.crowd_ctx })
    local owned = {}
    for _, t in ipairs(m.top) do
        local label = text(shot, t.label)
        local _, on = line(shot, label.middle, Pen.W / 2)
        eq(on[#on].text, t.value, t.label .. ": its value"); near(on[#on].x1, R, 0.01, "at the right end")
        for _, c in ipairs(of(shot, "crest")) do
            if c.x > Pen.W / 2 and math.abs(c.y + c.size / 2 - label.middle) < 6 then owned[#owned + 1] = c.job end
        end
    end
    eq(#owned, 3, "a crest for the hit, the skill and the damage taken, none for the armor")
    local st = state({})
    st.body.top = {}
    eq(has(draw({ st = st }), "Главное"), false, "nothing to tell: no heading either")
    st.body.top = { { label = "Самый сильный удар", name = "Мороз", value = "400", kind = "player", job = 2 } }
    eq(has(draw({ st = st }), "Больше всего урона"), false, "a line that is not there")
end)

test("summary: a highlight's label and the longest names beside it are whole, a longer one is cut", function()
    for _, look in ipairs(LOOKS) do
        for _, display in ipairs({ { 1280, 720 }, { 2560, 1440 }, { 3840, 2160 } }) do
            for _, name in ipairs({ "Пакт крови", "Норганский великан", "Кровавый минотавр ×2", "Блуждающий огонь ×12",
                                    "Норганский великан и все его братья" }) do
                local st = state({})
                st.body.top = { { label = i18n.t("jtop_taken"), name = name, value = "1 286 458", kind = "pawn",
                                  job = 2 } }
                local shot = draw({ look = look, display = display, st = st })
                local label = text(shot, "Больше всего получено")
                local on = select(2, line(shot, label.middle, Pen.W / 2))
                local shown = on[2]
                eq(shown.text == name, name ~= "Норганский великан и все его братья", look .. ": " .. shown.text)
                eq(shown.x - label.x1 >= 13.9, true, look .. ": apart from the label: " .. name)
                eq(on[3].text, "1 286 458", "its value on the same line")
            end
        end
    end
end)

test("summary: the longest vocation is whole beside a long name, smaller; without room the crest says it", function()
    local function seen(look, name, dealt)
        local st = state({})
        local m = st.body.people[1]
        m.name, m.dealt, m.job, m.job_label = name, dealt, 7, "Мистический копейщик"
        local shot = draw({ look = look, st = st })
        local at = text(shot, name)
        local _, on = line(shot, at.middle, at.x)
        return on
    end
    for _, look in ipairs(LOOKS) do
        for _, c in ipairs({ { "Guts", "1 591 895" }, { "Merigold", "1 591 895" }, { "Основная пешка", "71 362" } }) do
            local on = seen(look, c[1], c[2])
            eq(on[2].text, "Мистический копейщик", look .. ": whole beside " .. c[1])
            eq(on[2].px >= 15 and on[2].px <= 18, true, "not too small: " .. on[2].px)
            eq(on[3].x - on[2].x1 >= 13.9, true, "clear of the damage")
        end
    end
    eq(seen("native", "Merigold", "1 591 895")[2].px, 18, "with the room as large as ever")
    eq(seen("native", "Основная пешка", "71 362")[2].px < 18, true, "smaller beside the long one")
    eq(seen("native", "Alexandrina-Marie", "1 591 895")[2].text, "1 591 895", "left out: the damage is next")
    local on = seen("imgui", "Alexandrina-Marie Elisabeth", "1 591 895")
    eq(on[2].text:find("^Мист.*…$") ~= nil, true, "no crest in the old look, a part of the word: " .. on[2].text)
end)

test("summary: more than four people stand closer, more than eight end in «ещё»", function()
    for _, look in ipairs(LOOKS) do
        local six = draw({ look = look, snap = F.crowd(6), ctx = F.crowd_ctx })
        for _, name in ipairs({ "Gustave Константинович", "Alexandrina-Marie", "Victor", "Casca",
                                "Broderick the Elder", "Ulrika" }) do
            eq(text(six, name).y < 540, true, name .. " is there")
        end
        local st = state({})
        for i = 3, 11 do st.body.people[i] = st.body.people[2] end
        eq(has(draw({ look = look, st = st }), "Ещё 4"), true, "eleven: seven and one line for four")
    end
end)

-- The whole session ---------------------------------------------------------------------------------

-- A session of three fights: two with a boss (300 s), one without (100 s), Torinald in none of the last.
local function sum_of_three()
    local f = Fight.new(0)
    F.hit(f, 1, F.GUTS, F.LIZ1, 7600, 0, { skill = F.NORMAL })
    f:finish(100, "win")
    local rest = f:snapshot(100, true)
    local big, small = F.build(), F.build_chart()
    big:note_boss("a10", 75000)
    small:note_boss("a10", 75000)
    local s = Session.new()
    s:keep(big:snapshot(255, true))
    s:keep(small:snapshot(100, true))
    s:keep(rest)
    return s:total()
end
local THREE = sum_of_three()

test("session: the switch says so, the header its fights; the tab of the enemies is dim and no button", function()
    for _, look in ipairs(LOOKS) do
        local shot = draw({ look = look, session = THREE, menu = true })
        eq(has(shot, "Вся сессия"), true, "where a fight has its number")
        eq(button(shot, "jhist_next").x > text(shot, "Вся сессия").x1, true, "its signs beside it")
        eq(line(shot, text(shot, "3 боя").middle, 0, 800), "3 боя | 7:35 | с боссами 2, остальных 1", "the header")
        eq(text(shot, "Враги").color, C.tab_off, "dim"); eq(text(shot, "Навыки").color, C.tab, "another as ever")
        for _, b in ipairs(shot.buttons) do eq(b.id == "jtab:enemies", false, "no button") end
        eq(draw({ look = look, session = THREE, menu = true, press = "jtab:skills" }).actions.tab, "skills", "a click")
        eq(text(draw({ look = look, tab = "summary" }), "Враги").color, C.tab, "a fight has it")
    end
    eq(JournalUI.has_tab("enemies", true), false, "not there"); eq(JournalUI.has_tab("enemies", false), true, "there")
    eq(JournalUI.has_tab("defense", true), true, "the others are")
end)

test("session: the party's row over the members', each number under its column's name", function()
    for _, look in ipairs(LOOKS) do
        local shot = draw({ look = look, session = THREE })
        local heads = { "В бою", "В секунду", "Доля", "С боссами", "С остальными", "Всего урона" }
        local ends = {}
        for i, s in ipairs(heads) do ends[i] = text(shot, s).x1 end
        near(ends[6], R, 0.01, "the last at the side")
        local all = line(shot, text(shot, "7:35", 2).middle, 200)
        eq(all, "7:35 | 233 | 277 | 76 | 106 100", "the party's")
        eq(text(shot, "233").color, C.gold, "a second: the main one"); eq(text(shot, "233").px > 26, true, "and large")
        for _, name in ipairs({ "Torinald", "Guts" }) do
            local t = text(shot, name)
            local _, row = line(shot, t.middle, t.x1 + 1)
            eq(#row, 7, name .. ": his vocation and six numbers")
            for i = 1, 6 do near(row[i + 1].x1, ends[i], 0.6, name .. " under " .. heads[i]) end
        end
        local none = text(shot, "—")
        near(none.x1, ends[5], 0.6, "Torinald in no fight without a boss"); eq(none.color, C.dim, "dim")
    end
end)

test("session: the bosses and the highlights under the members; without a boss the highlights alone", function()
    for _, look in ipairs(LOOKS) do
        local shot = draw({ look = look, session = THREE })
        eq(line(shot, text(shot, "Боссы").middle, 0, Pen.W), "Боссы | В бою | В секунду | Главное", "the two titles")
        local ogre = text(shot, "Огр")
        eq(line(shot, ogre.middle, 0, L + 725), "Огр | ×2 | 5:55 | 277", "one of them")
        eq(ogre.y > text(shot, "Guts").y + 40, true, "under the members")
        eq(has(shot, "Самый сильный удар") and has(shot, "Больше всего получено"), true, "the highlights")
        eq(has(shot, "Поглощено группой") or has(shot, "Поглощено врагами"), false, "without the armor's")
        local plain = draw({ look = look, session = F.crowd_session(4, 0), ctx = F.crowd_ctx })
        eq(has(plain, "Боссы"), false, "none"); eq(has(plain, "Главное"), true, "the highlights")
    end
end)

-- How many lines the lower left block has, by the damage a second at its right end.
local function lines_under(shot, title)
    local head, n = text(shot, title), 0
    for _, c in ipairs(shot.texts) do
        if c.y > head.y + 30 and c.y < 920 and math.abs(c.x1 - (L + 720)) < 0.6 then n = n + 1 end
    end
    return n
end

test("session: as many members as leave four lines under them, then «Ещё N» with their damage", function()
    for _, look in ipairs(LOOKS) do
        for people = 1, 16 do
            local st = state({ session = F.crowd_session(people, 9), ctx = F.crowd_ctx })
            local shot = draw({ look = look, st = st })
            local where = look .. ", " .. people .. " people: "
            local shown = 0
            for _, c in ipairs(shot.texts) do
                if c.text:find("%d%%$") then shown = shown + 1 end
            end
            eq(shown, people <= 8 and people or 8, where .. "members drawn")
            if people > 8 then
                local rest, sum = text(shot, "Ещё " .. people - 8), 0
                for i = 9, people do sum = sum + tonumber((st.body.people[i].dealt:gsub("%s", ""))) end
                local _, row = line(shot, rest.middle)
                eq(#row, 2, where .. "one more line and its damage"); near(row[2].x1, R, 0.6, "under «Всего урона»")
                near(tonumber((row[2].text:gsub("%s", ""))), sum, people, where .. "theirs together")
            end
            local lines = lines_under(shot, "Боссы")
            eq(lines >= 4 and lines <= 9, true, where .. lines .. " lines of bosses")
            local rest = st.body.bosses_rest[lines]
            eq(has(shot, rest.name) and has(shot, rest.per_sec), true, where .. "the last of them for the rest")
        end
        local four = draw({ look = look, session = F.crowd_session(8, 4), ctx = F.crowd_ctx })
        eq(lines_under(four, "Боссы"), 4, look .. ": four bosses, each its line")
    end
end)

test("session: the longest vocation is whole beside a name, smaller; without the room the crest says it", function()
    local function seen(look, lang, name, time)
        local st = state({ session = THREE, lang = lang })
        for i, m in ipairs(st.body.people) do
            m.job, m.job_label = 7, i18n.t("job_7")
            if i == 1 then m.name, m.time = name, time or m.time end
        end
        local shot = draw({ look = look, st = st, lang = lang })
        local at = text(shot, name)
        local _, on = line(shot, at.middle, at.x)
        return on, i18n.t("job_7")
    end
    for _, look in ipairs(LOOKS) do
        for _, c in ipairs({ { "ru", "Leo" }, { "ru", "Guts", "0:20" }, { "en", "Victor" },
                             { "en", "Casca", "47:01" } }) do
            local on, job = seen(look, c[1], c[2], c[3])
            eq(on[2].text, job, look .. ": whole beside " .. c[2])
            eq(on[2].px >= 15 and on[2].px <= 18, true, "not too small: " .. on[2].px)
            eq(on[3].x - on[2].x1 >= 13.9, true, "clear of the time")
        end
    end
    for _, c in ipairs({ { "ru", "Merigold" }, { "ru", "Guts", "1:12:30" }, { "en", "Основная пешка", "47:01" } }) do
        local on = seen("native", c[1], c[2], c[3])
        eq(on[2].text:find("^[%d:]+$") ~= nil, true, "left out beside " .. c[2] .. ", not " .. on[2].text)
    end
    -- no crest in the old look: a part of the word
    local on = seen("imgui", "ru", "Основная пешка", "0:20")
    eq(on[2].text:find("^Мист.*…$") ~= nil, true, "cut: " .. on[2].text); eq(on[2].px, 15, "as small as it gets")
    i18n.set("ru")
end)

test("session: the hint to start over, asked for the second time; none without a fight or on a fight's page", function()
    for _, look in ipairs(LOOKS) do
        for _, tab in ipairs({ "summary", "skills", "defense" }) do
            local shot = draw({ look = look, tab = tab, session = THREE, menu = true })
            local t = text(shot, "Начать заново")
            local next_one = tab == "skills" and "Выбрать" or "Настройки"
            eq(t.x1 < text(shot, next_one).x - 30, true, tab .. ": left of the others"); near(t.middle,
                text(shot, "Закрыть").middle, 0.01, "in line")
            local a = draw({ look = look, tab = tab, session = THREE, menu = true, press = "jstart_over" }).actions
            eq(a.start_over, true, "a click"); eq(a.settings or a.close, false, "nothing else")
        end
        local sure = draw({ look = look, session = THREE, sure = true })
        eq(has(sure, "Точно? Ещё раз"), true, "asked again"); eq(has(sure, "Начать заново"), false, "in its place")
        eq(has(draw({ look = look }), "Начать заново"), false, "not of a fight")
        local none = draw({ look = look, session = "none" })
        eq(has(none, "В этой сессии боёв пока нет"), true, "no fight yet"); eq(has(none, "Вся сессия"), true, "where")
        eq(has(none, "Начать заново"), false, "nothing to start over")
        eq(has(draw({ look = look, lang = "en", session = THREE }), "Start over"), true, "English")
        eq(has(draw({ look = look, session = THREE, sign = pad_sign }), look == "native" and "Square" or "R"), false,
            "the pad's button")
    end
    eq(of(draw({ session = THREE, sign = pad_sign }), "key")[7].tag, "R_L", "its sign")
end)

-- Enemies -------------------------------------------------------------------------------------------

test("enemies: the card's title, how it ended, its medallion", function()
    local shot = draw({ tab = "enemies", snap = F.crowd(4), ctx = F.crowd_ctx, sel = 5 })
    local m = Journal.enemies(F.crowd(4), F.crowd_ctx("ru"), 5)
    local title = text(shot, m.card.name, 2)
    near(title.px, 26, 0.01, "large"); eq(title.color, C.white, "white")
    eq(has(shot, m.card.status), true, "how it ended")
    eq(has(shot, m.card.times), true, "how many of them")
    local large = {}
    for _, c in ipairs(of(shot, "badge")) do
        if c.size == 136 then large[#large + 1] = c.number end
    end
    eq(T.str(large), tostring(m.card.badge), "one large medallion, its number")
    near(title.x, L + 546, 0.01, "the name beside it")
end)

test("enemies: a card without a picture has its texts at its left edge, the list keeps its column", function()
    for _, o in ipairs({ { look = "native", badge = 21, x = L + 546 }, { look = "native", x = L + 400 },
                         { look = "imgui", badge = 21, x = L + 400 }, { look = "imgui", x = L + 400 } }) do
        local st = state({ tab = "enemies", snap = F.crowd(4), ctx = F.crowd_ctx })
        for _, r in ipairs({ st.body.rows[1], st.body.card }) do r.name, r.badge = "Скелет", o.badge end
        local shot = draw({ look = o.look, st = st })
        local what = o.look .. (o.badge and ", with a badge: " or ", without: ")
        near(text(shot, "Скелет", 1).x, L + 70, 0.01, what .. "its row in the list")
        near(text(shot, "Скелет", 2).x, o.x, 0.01, what .. "the name")
        near(text(shot, "Голова ×1,9").x, o.x + 28, 0.01, what .. "the signs, behind the diamond")
        near(text(shot, "Не действует").x, o.x, 0.01, what .. "what does nothing")
        near(text(shot, st.body.card.mults[1].label, 1).x, o.x, 0.01, what .. "the multipliers")
    end
end)

local function signs_shot(o)
    return draw({ look = o.look, tab = "enemies", snap = F.crowd(4), ctx = F.crowd_ctx, sel = o.sel or 1, lang = o.lang,
        icons = o.icons })
end

test("enemies: the place, then green and red swords and their words, the ones of the boss's bar", function()
    for _, lang in ipairs({ "ru", "en" }) do
        local shot = signs_shot({ lang = lang })
        local head = text(shot, lang == "ru" and "Голова ×1,9" or "Head ×1.9")
        eq(#of(shot, "add_quad_filled"), 1, "a diamond before the place")
        local _, on = line(shot, head.middle, head.x)
        local words = {}
        for i = 2, #on do
            words[i - 1] = on[i].text .. (on[i].color == C.good and "+" or on[i].color == C.bad and "-" or "?")
        end
        eq(table.concat(words, " "), lang == "ru" and "Дробящий+ Свет+ Огонь+ Молния- Лёд- Режущий-"
            or "Blunt+ Holy+ Fire+ Lightning- Ice- Slash-", "the weak ones, then the others")
        local swords = of(shot, "icon")
        eq(#swords, 4, "a sword for each element")
        for _, s in ipairs(swords) do eq(s.x + s.size <= R, true, "inside") end
    end
end)

test("enemies: without room the signs get smaller and closer; the game's swords gone, their words stay", function()
    local st = state({ tab = "enemies", snap = F.crowd(4), ctx = F.crowd_ctx })
    st.body.card.signs = { place = { kind = "head", times = 1.9 }, weak = { "Light" }, resist = { "Thunder" } }
    local roomy = draw({ st = st })
    near(of(roomy, "icon")[1].size, 46, 0.01, "as large as by the bar")
    near(text(roomy, "Свет").px, 20, 0.01, "its word")
    st.body.card.signs = F.crowd(4).detail.signs.c2001
    local full = draw({ st = st })
    eq(of(full, "icon")[1].size < 40 and of(full, "icon")[1].size > 30, true, "smaller")
    eq(text(full, "Свет").px < 20 and text(full, "Свет").px >= 16, true, "its word too")
    local bare = signs_shot({ icons = false })
    eq(#of(bare, "icon"), 0, "no swords"); eq(has(bare, "Свет"), true, "the words")
    eq(has(signs_shot({ look = "imgui" }), "Свет"), true, "the old look has the words")
end)

test("enemies: a fight without the signs has no empty row for them", function()
    local with, without = signs_shot({}), signs_shot({ sel = 3 })
    local a, b = text(with, "Не действует"), text(without, "Не действует")
    near(a.y - b.y, 42, 0.01, "what is under it moves up")
end)

test("enemies: what does nothing to it, the names without room counted, never Blind", function()
    for _, look in ipairs(LOOKS) do
        for _, lang in ipairs({ "ru", "en" }) do
            local shot = signs_shot({ look = look, lang = lang })
            local head = text(shot, lang == "ru" and "Не действует" or "No effect")
            local got, on = line(shot, head.middle, head.x)
            eq(got:find(lang == "ru" and "ещё %d+$" or "%d+ more$") ~= nil, true, "the rest counted: " .. got)
            eq(got:find(lang == "ru" and "Ослепление" or "Blind"), nil, "without Blind")
            eq(on[#on].x1 <= R, true, "inside")
        end
    end
end)

test("enemies: the measured multipliers, bad in red, good in green, cut at the last one that fits", function()
    local st = state({ tab = "enemies" })
    st.body.card.mults = { { label = "Дробящий", mult = "×0,5", tone = "bad" },
        { label = "Свет", mult = "×1,2", tone = "good" }, { label = "Режущий", mult = "×0,8" } }
    for i = 4, 20 do st.body.card.mults[i] = { label = "Стрелковый", mult = "×1," .. i } end
    for _, look in ipairs(LOOKS) do
        local shot = draw({ look = look, st = st })
        eq(text(shot, "×0,5").color, C.bad, "red"); eq(text(shot, "×1,2").color, C.good, "green")
        eq(text(shot, "×0,8").color, C.white, "white")
        local _, on = line(shot, text(shot, "×0,5").middle, L + 400)
        eq(#on % 2, 0, "no name without its number"); eq(#on < 40 and on[#on].x1 <= R, true, "those that fit")
    end
end)

test("enemies: one bar of the enemy's health, a part for each who took it, the rest dark", function()
    local parts = { { share = 0.5, kind = "player", job = 2, shade = 1 },
        { share = 0.2, kind = "pawn", job = 4, shade = 1 }, { share = 0.1, grey = true } }
    for _, look in ipairs(LOOKS) do
        local st = state({ tab = "enemies" })
        st.body.card.bar = parts
        local shot = draw({ look = look, st = st })
        if look == "native" then
            local bars = of(shot, "gauge")
            eq(#bars, 4, "three parts and what is left"); near(bars[1].x, L + 400, 1, "from the table's left")
            near(bars[4].x + bars[4].w, R, 1, "to its right")
            near(bars[1].w / (bars[1].w + bars[2].w), 5 / 7, 0.01, "in proportion")
            near(bars[2].x - bars[1].x - bars[1].w, 3, 0.6, "a thin gap")
            eq(bars[1].color, Kit.actor_color("player", 2, 1), "his colour")
            eq(bars[3].color, C.rest, "grey for others")
            eq(bars[4].share .. " " .. bars[3].share, "0 1", "the end empty, the parts full")
        else
            local whole = 0
            for _, c in ipairs(of(shot, "add_rect_filled")) do
                if c.color == Kit.actor_color("player", 2, 1) and c.y1 - c.y0 > 10 then whole = c.x1 - c.x0 end
            end
            near(whole, (R - L - 400) / 2 - 3, 1, "half of it his")
        end
        st.body.card.bar = { { share = 1, kind = "player", job = 2, shade = 1 } }
        if look == "native" then eq(#of(draw({ st = st }), "gauge"), 1, "all his: no dark end") end
    end
end)

test("enemies: a member's crest, name and sums; his skills under it at a thread of his colour", function()
    local st = state({ tab = "enemies" })
    local shot = draw({ st = st })
    local p = st.body.card.people[1]
    local name = text(shot, p.name)
    local _, on = line(shot, name.middle, L + 400)
    eq(on[1].text .. " " .. on[3].text .. " " .. on[4].text, p.name .. " " .. p.value .. " " .. p.share, "his sums")
    eq(on[3].color, C.white, "the damage white"); eq(on[2].color, C.quiet, "the hits quieter")
    local s = text(shot, p.skills[1].name)
    eq(s.color, C.sand, "a skill in sand"); near(s.x, name.x, 0.01, "under his name")
    eq(text(shot, p.skills[1].max).color, C.quiet, "its numbers quieter")
    local thread
    for _, c in ipairs(of(shot, "add_rect_filled")) do
        if c.x1 - c.x0 < 4 and c.x0 > L + 400 and c.x0 < L + 450 then thread = thread or c end
    end
    eq(thread.y0 < s.middle and thread.y1 > s.middle and thread.x1 < s.x, true, "a thread beside the skill")
    eq(thread.color >> 24, 0xC0, "a little see-through")
    local crest = of(shot, "crest")[1]
    eq(crest.y + crest.size <= thread.y0, true, "from under his crest")
end)

test("enemies: the skills share the room fairly, the strongest first, then «ещё» for each", function()
    for _, look in ipairs(LOOKS) do
        local st = state({ tab = "enemies", snap = F.crowd(4), ctx = F.crowd_ctx })
        local shot = draw({ look = look, st = st })
        local names, counts = {}, {}
        for i, p in ipairs(st.body.card.people) do names[i] = text(shot, p.name).y end
        names[#names + 1] = text(shot, "Ulrika of Melve").y
        for i, p in ipairs(st.body.card.people) do
            local n, last = 0, nil
            for _, t in ipairs(shot.texts) do
                if t.x > L + 440 and t.x < L + 460 and t.y > names[i] + 5 and t.y < names[i + 1] - 5 then
                    n, last = n + 1, t.text
                end
            end
            counts[i] = n
            eq(text(shot, p.skills[1].name, 1).y > names[1], true, "the strongest is there")
            eq(n >= 2, true, p.name .. ": two lines at least"); eq(last, p.rest[n].name, "the rest counted")
        end
        eq(math.max(table.unpack(counts)) - math.min(table.unpack(counts)) <= 1, true,
            "as many each: " .. T.str(counts))
        eq(text(shot, "Прочее").y > names[4], true, "nobody's damage last")
    end
end)

test("enemies: what it did in one line at the bottom; nobody hit it: one line says so, once", function()
    for _, look in ipairs(LOOKS) do
        local shot = draw({ look = look, tab = "enemies", snap = F.crowd(4), ctx = F.crowd_ctx })
        local head = text(shot, "Сам нанёс")
        eq(head.color, C.lilac, "in the colour of the damage taken")
        eq(head.y > 880 and head.y < 915, true, "at the bottom, over the hints")
        local st = state({ tab = "enemies" })
        local card = st.body.card
        card.empty, card.bar, card.people, card.others, card.mults = "По нему не попали", {}, {}, {}, {}
        local bare = draw({ look = look, st = st })
        local said = 0
        for _, t in ipairs(bare.texts) do said = said + (t.text == "По нему не попали" and 1 or 0) end
        eq(said, 1, "once"); eq(has(bare, "Ударов"), false, "no table")
        eq(has(bare, card.status), true, "the title stays")
    end
end)

-- Skills and Defense --------------------------------------------------------------------------------

test("skills: the party and each member at the left; a thin bar under each skill against the best", function()
    local st = state({ tab = "skills" })
    local shot = draw({ st = st })
    eq(has(shot, "Вся группа") and has(shot, "Guts"), true, "the choices")
    local bars = of(shot, "gauge")
    eq(#bars, #st.body.rows, "a bar each")
    for i, r in ipairs(st.body.rows) do
        near(bars[i].share, r.fill, 1e-9, r.skill .. ": against the best")
        eq(text(shot, r.skill).middle < bars[i].y, true, "under its name")
        near(bars[i].x + bars[i].w, R, 1, "as wide as the table")
    end
    eq(has(shot, st.body.rows[1].who), true, "whose it is")
    local one = draw({ tab = "skills", sel = 2 })
    eq(#of(one, "gauge") < #bars, true, "a member's skills only"); eq(has(one, "Мороз"), false, "not the others'")
end)

test("skills: what does not fit is one line «ещё N навыков»; nothing dealt says so", function()
    for _, look in ipairs(LOOKS) do
        local st = state({ look = look, tab = "skills", snap = F.crowd(4), ctx = F.crowd_ctx })
        local shot = draw({ look = look, st = st })
        local shown = 0
        for _, t in ipairs(shot.texts) do
            local n = tonumber(t.text:match("^Ещё (%d+) навык"))
            if n then
                shown = #st.body.rows - n
                eq(has(shot, st.body.rest[shown + 1].value), true, "their damage together")
            end
        end
        eq(shown >= 13, true, "the skills shown: " .. shown)
        local empty = draw({ look = look, st = { tab = "skills", header = st.header,
            body = JournalTabs.skills(nil, F.ctx("ru"), 1) } })
        eq(has(empty, "Урона не было"), true, "nothing dealt")
    end
end)

test("defense: the armor, what he took and from what; what he was healed by and who healed", function()
    local st = state({ tab = "defense" })
    local shot = draw({ st = st })
    local g = st.body.people[1]
    local _, on = line(shot, text(shot, g.name).middle)
    eq(on[1].text, g.name, "his name"); eq(on[#on].text, g.healed, "healed at the right end")
    eq(#of(shot, "gauge"), 2 * #st.body.people - 1, "two bars, without the one of him who was not healed")
    local bars = of(shot, "gauge")
    eq(bars[1].color, Kit.actor_color(g.kind, g.job, g.shade), "his colour"); eq(bars[2].color, C.heal, "green")
    near(bars[1].share, g.taken_fill, 1e-9, "one scale"); near(bars[2].share, g.healed_fill, 1e-9, "for both")
    eq(text(shot, g.hurts[1].name).x1 < Pen.W / 2, true, "the sources at the left")
    eq(text(shot, g.heals[1].name).x > Pen.W / 2, true, "the heals at the right")
end)

test("defense: four people with many sources share the height, what is left in «ещё»", function()
    for _, look in ipairs(LOOKS) do
        local shot = draw({ look = look, tab = "defense", snap = F.crowd(4), ctx = F.crowd_ctx })
        local more, heals = 0, 0
        for _, t in ipairs(shot.texts) do
            if t.text:find("^Ещё %d+$") then more = more + 1 end
            if t.text == "Ещё 9" then heals = heals + 1 end
        end
        eq(more, 8, "both halves of each: " .. more)
        if look == "native" then
            local small = {}
            for _, c in ipairs(of(shot, "crest")) do
                if c.size == 27 then small[#small + 1] = c.job end
            end
            eq(#small >= 4, true, "the healers' crests")
        end
    end
end)

-- The whole of it -----------------------------------------------------------------------------------

test("the old look asks for no picture: no crest, medallion, sword or sign", function()
    for _, tab in ipairs(Journal.TABS) do
        draw({ look = "imgui", tab = tab, snap = F.crowd(4), ctx = F.crowd_ctx })
        for _, c in ipairs(ui.calls) do
            eq(c.fn == "crest" or c.fn == "badge" or c.fn == "icon" or c.fn == "key", false, tab .. ": " .. c.fn)
        end
    end
end)

-- What a call covers for the eye, in units: x0, y0, x1, y1 (a text without the empty room over and under its letters).
local function seen(c)
    if c.text ~= nil then
        local half = (c.native and 1.2 or 1) * c.px * 0.4
        return c.x, c.middle - half, c.x1, c.middle + half
    elseif c.fn == "crest" or c.fn == "badge" or c.fn == "icon" or c.fn == "key" or c.fn == "gauge" then
        return Bounds.box(c)
    end
    return nil
end

local function name_of(c) return c.text and "«" .. c.text .. "»" or c.fn end

local function overlaps(shot, where, out)
    local list = {}
    for _, c in ipairs(shot.calls) do
        local x0, y0, x1, y1 = seen(c)
        if x0 then list[#list + 1] = { x0, y0, x1, y1, c } end
    end
    table.sort(list, function(a, b) return a[2] < b[2] end)
    local e = 0.6 / shot.u -- places are whole pixels in the end
    for i, a in ipairs(list) do
        for j = i + 1, #list do
            local b = list[j]
            if b[2] >= a[4] - e then break end
            if a[1] < b[3] - e and b[1] < a[3] - e then
                out[#out + 1] = string.format("%s: %s and %s", where, name_of(a[5]), name_of(b[5]))
            end
        end
    end
    return #list
end

local function first_of(list) return #list .. ": " .. table.concat(list, "\n", 1, math.min(#list, 12)) end

test("a crowded fight and session on every display, at every scale: nothing overlaps or leaves the frame", function()
    local over, out, looked = {}, {}, 0
    local function look_at(st, what)
        for _, look in ipairs(LOOKS) do
            for _, d in ipairs(DISPLAYS) do
                for _, scale in ipairs({ 0.5, 1, 2 }) do
                    local where = string.format("%s %s, %dx%d x%s", look, what, d[1], d[2], scale)
                    local shot = draw({ look = look, st = st, display = d, scale = scale, menu = true })
                    looked = looked + overlaps(shot, where, over)
                    if look == "native" then
                        local buttons = ui.calls_of("invisible_button")
                        for _, p in ipairs(Bounds.problems(shot.raw, d[2], buttons)) do
                            out[#out + 1] = where .. ": " .. p
                        end
                    end
                    for _, c in ipairs(shot.calls) do
                        local x0, y0, x1, y1 = seen(c)
                        if x0 and (x0 < 0 or y0 < 0 or x1 > Pen.W or y1 > Pen.H) then
                            out[#out + 1] = where .. ": " .. name_of(c)
                        end
                    end
                end
            end
        end
    end
    for _, people in ipairs({ 4, 7 }) do
        local snap = F.crowd(people)
        for _, lang in ipairs({ "ru", "en" }) do
            for _, tab in ipairs(Journal.TABS) do
                for _, sel in ipairs(tab == "enemies" and { 1, 2, 9, 20 } or tab == "skills" and { 1, 3 } or { 1 }) do
                    look_at(state({ tab = tab, sel = sel, snap = snap, ctx = F.crowd_ctx, lang = lang, index = 128,
                        count = 1000 }), string.format("%s %s %d, %d people", lang, tab, sel, people))
                end
            end
        end
    end
    for _, size in ipairs({ { 4, 14 }, { 7, 5 }, { 16, 0 } }) do
        local total = F.crowd_session(size[1], size[2])
        -- a hundred hours of it
        total.session.time, total.session.fights, total.session.rest.fights = 360000, 1234, 1234
        for _, a in pairs(total.actors) do
            if a.session then a.session.time = 359999 end
        end
        for _, lang in ipairs({ "ru", "en" }) do
            for _, tab in ipairs({ "summary", "skills", "defense" }) do
                look_at(state({ tab = tab, session = total, ctx = F.crowd_ctx, lang = lang, sure = lang == "ru" }),
                    string.format("session %s %s, %d people", lang, tab, size[1]))
            end
        end
    end
    eq(looked > 50000, true, "looked at: " .. looked)
    eq(#over, 0, first_of(over))
    eq(#out, 0, first_of(out))
end)

test("only names are cut, with «…»; a number, a word of the table or a label never", function()
    local cut, stop = Bounds.cuts(Kit)
    local ok, err = pcall(function()
        for _, look in ipairs(LOOKS) do
            for _, lang in ipairs({ "ru", "en" }) do
                for _, people in ipairs({ 4, 8 }) do
                    local snap = F.crowd(people)
                    for _, tab in ipairs(Journal.TABS) do
                        for _, sel in ipairs({ 1, 5, 9 }) do
                            draw({ look = look, lang = lang, tab = tab, sel = sel, snap = snap, ctx = F.crowd_ctx })
                        end
                    end
                    for _, tab in ipairs({ "summary", "skills", "defense" }) do
                        draw({ look = look, lang = lang, tab = tab, session = F.crowd_session(people * 2, 5),
                            ctx = F.crowd_ctx })
                    end
                end
            end
        end
    end)
    stop()
    if not ok then error(err) end
    local allowed = {}
    for _, lang in ipairs({ "ru", "en" }) do
        i18n.set(lang)
        for job = 1, 10 do allowed[i18n.t("job_" .. job)] = true end
    end
    eq(#cut > 0, true, "some are")
    for _, c in ipairs(cut) do
        eq(allowed[c.text] or F.is_crowd_name(c.text), true, "cut: «" .. c.text .. "» to «" .. c.shown .. "»")
        eq(c.shown == "" or c.shown:sub(-#"…") == "…", true, "with «…»: " .. c.shown)
    end
end)

test("a number too long for its column gets smaller, whole, and keeps the row's middle", function()
    local st = state({ tab = "enemies" })
    local p = st.body.card.people[1]
    p.value = "1 234 567 890"
    local shot = draw({ st = st })
    local wide, name = text(shot, "1 234 567 890"), text(shot, p.name)
    eq(wide.px < name.px, true, "smaller"); near(wide.middle, name.middle, 0.01, "in the middle of the row")
    eq(wide.x > text(shot, p.hits).x1, true, "clear of the hits")
end)

test("the lines shared: one each in turn, the first first", function()
    eq(T.str(Pen.share_lines({ 5, 1, 3 }, 7)), "3 1 3", "what one does not need the others get")
    eq(T.str(Pen.share_lines({ 5, 5 }, 3)), "2 1", "the first has more")
    eq(T.str(Pen.share_lines({ 1, 1 }, 9)), "1 1", "never more than needed")
    eq(T.str(Pen.share_lines({ 2 }, -1)), "0", "none")
end)

test("an error while drawing is the answer, everything begun is ended, the actions kept", function()
    for _, look in ipairs(LOOKS) do
        local shot = draw({ look = look, broken = true, menu = true, press = "jtab:skills",
            st = { tab = "summary", header = {}, body = {}, sign = sign_of } })
        eq(type(shot.err), "string", "the message"); eq(shot.actions.tab, "skills", "the click before it")
        eq(draw({ look = look }).err, nil, "the next frame is well")
    end
end)

test("a call found missing by one look is asked for again by the other", function()
    ui.reset()
    local quads, tried = ui.draw_list.add_quad_filled, 0
    ui.draw_list.add_quad_filled = function() tried = tried + 1 error("no quads") end
    local st = state({ tab = "enemies", snap = F.crowd(4), ctx = F.crowd_ctx })
    local s = settings({})
    JournalUI.reset()
    JournalUI.draw(st, s)
    JournalUI.draw(st, s)
    eq(tried, 1, "tried once"); eq(T.str(JournalUI.missing()), "add_quad_filled", "listed")
    local rec = Native.install()
    JournalUI.draw(st, s)
    eq(#rec.calls_of("add_quad_filled"), 1, "the game's look draws it"); eq(#JournalUI.missing(), 0, "nothing missing")
    rec.remove()
    ui.draw_list.add_quad_filled = quads
    JournalUI.draw(st, s)
    eq(#ui.calls_of("add_quad_filled"), 1, "and imgui's is there again")
end)

T.finish()
