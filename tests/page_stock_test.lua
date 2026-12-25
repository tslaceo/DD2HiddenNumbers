-- The stock of elements made while all is black (native/skin.lua, PAGE.stock) is enough for every page of the mod's
-- screen: the journal and the settings as they are drawn, on the real canvas with a host that only counts. A page that
-- lacks some makes them as it comes, which is a long frame, and one that lacks many comes late.
package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq = T.test, T.eq
require("stubs/ui").install()
local Native = require("stubs/native")
local Bounds = require("window_bounds")
local Canvas = require("DD2DamageMeter/native/canvas")
local Journal = require("DD2DamageMeter/journal")
local JournalTabs = require("DD2DamageMeter/journal_tabs")
local SettingsView = require("DD2DamageMeter/settings_view")
local STOCK = require("DD2DamageMeter/native/skin").PAGE.stock
local F = require("journal_fixture")

local W, H = 2560, 1440
local host, canvas

-- made: how many elements there are; pictures: how many of them by the picture's name
local function world()
    host = { made = 0, pictures = {}, generation = 1, page_epoch = 0, w = W, h = H }
    function host:room() return 1500 - self.made end
    function host:has() return true end
    function host:full() error("no room") end
    function host:add(kind, art, parent)
        self.made = self.made + 1
        if art ~= nil then self.pictures[art] = (self.pictures[art] or 0) + 1 end
        return { kind = kind, art = art, parent = parent }
    end
    function host:set() end
    function host:lend_page() end
    function host:page_coming() return false end
    function host:veins() return 0.25, 0.5, 0.75, 0.2 end
    function host:wake_veins() end
    function host:found() end
    canvas = Canvas.new({ px = function() return 20 end, width = function(s) return Bounds.width(s, 1) end,
        stretch = function() return 1 end, epoch = function() return 0 end })
    local ticks, ready = 0, false
    repeat
        canvas:begin(H)
        canvas:cover(1)
        ready = canvas:page_ready()
        canvas:publish()
        canvas:apply(host)
        ticks = ticks + 1
    until ready or ticks == 20
    return ticks
end

-- Every call of a frame goes to the canvas as well; the frame is shown when the drawing is over.
local FEW = 10                 -- a panel's missing parts, or a word or two
local held, frames, now
local most, most_in = {}, {}   -- by kind: the most elements a frame of any page had, and which one it was

local function count_elements()
    local need = {}
    for _, layer in ipairs({ "window", "back" }) do
        for kind, pool in pairs(canvas.pools[layer]) do need[kind] = (need[kind] or 0) + pool.need end
    end
    for kind, n in pairs(need) do
        if n > (most[kind] or 0) then most[kind], most_in[kind] = n, now end
    end
end

local install = Native.install
Native.install = function()
    local rec = install()
    canvas:begin(H)
    for _, layer in ipairs({ "window", "back" }) do
        for fn, own in pairs(rec[layer]) do
            if type(own) == "function" then
                rawset(rec[layer], fn, function(self, ...)
                    canvas[layer][fn](canvas[layer], ...)
                    return own(self, ...)
                end)
            end
        end
    end
    local remove = rec.remove
    function rec.remove()
        remove()
        canvas:page(rec.page)
        canvas:cover(0)
        canvas:publish()
        frames = frames + 1
        local before = host.made
        local whole = canvas:apply(host)
        if not whole or host.made - before > FEW then held[#held + 1] = now .. ": " .. host.made - before end
        count_elements()
    end
    return rec
end
local S = require("screen_fixture")

local HINTS = { { "Подтвердить", 0x46 }, { "Назад", 0x08 }, { "Сбросить выбранное", 0x52 }, { "Сбросить всё", 0x2E } }

-- The page of `o` in every column and on the ways between them.
local function look(what, o)
    now = what
    o.display, o.hints, o.depth = { W, H }, HINTS, 1
    local show = S.open(o)
    for _, more in ipairs({ { depth = 1 }, { depth = 2 }, { depth = 3 }, { depth = 2 } }) do
        show.frame(more)
        for _ = 1, 6 do
            show.wait(0.05)
            show.frame()
        end
    end
end

local function start()
    held, frames = {}, 0
    local ticks = world()
    eq(ticks < 8, true, "the stock is made in some ticks: " .. ticks)
end

local function enough()
    eq(#held, 0, "made as they came: " .. table.concat(held, ", "))
    eq(frames > 100, true, "frames: " .. frames)
end

test("no page of the settings waits for an element", function()
    start()
    for _, lang in ipairs({ "ru", "en" }) do
        for _, set in ipairs({ {}, { halo = true, opacity = 1, meter_size = 0.5 },
                { signs_status = "all", meter_size = 1.5, enemy_plate_size = 1.5, halo = true, opacity = 0.8 } }) do
            local settings = S.settings(set)
            for _, page in ipairs(SettingsView.GROUPS) do
                for i, key in ipairs(page.keys) do
                    if SettingsView.shown(settings, key) and (i == 1 or page.id == "enemy" or page.id == "meter") then
                        look(table.concat({ lang, page.id, key }, " "), { lang = lang, set = set, page = page.id,
                            row = key })
                    end
                end
            end
        end
    end
    -- from the first section straight on to the meter's table, whose example at 50 % has the most rows
    now = "general to meter"
    local show = S.open({ lang = "ru", set = { meter_size = 0.5 }, page = "general", display = { W, H }, hints = HINTS,
        depth = 3 })
    show.frame()
    show.wait(1)
    show.frame()
    show.frame({ page = "meter" })
    for _ = 1, 6 do
        show.wait(0.03)
        show.frame()
    end
    enough()
end)

test("nor does one of the journal, however large the fight; the strips of its titles are all in the stock", function()
    start()
    local strips = host.pictures.frieze or 0
    local build = { summary = JournalTabs.summary, enemies = Journal.enemies, skills = JournalTabs.skills,
        defense = JournalTabs.defense }
    for _, lang in ipairs({ "ru", "en" }) do
        local ctx, list = F.crowd_ctx(lang), {}
        for i = 0, 100 do
            list[i] = { name = "Высший скелет-военачальник", times = "×23", outcome = "Бой окончен", time = "1:59:59",
                badge = 21 }
        end
        for _, people in ipairs({ 1, 5, 8 }) do
            local function tab_of(snap, tab, what)
                look(table.concat({ lang, people, tab, what }, " "), { lang = lang, root = "journal", fight = 50,
                    tab = tab, journal = { list = list, header = Journal.header(snap, ctx, 1, 3),
                        summary = JournalTabs.summary(snap, ctx), body = build[tab](snap, ctx, 1) } })
            end
            for _, tab in ipairs(Journal.TABS) do tab_of(F.crowd(people), tab) end
            tab_of(F.with_tables(F.crowd(people)), "enemies", "with tables")
        end
        local total = F.crowd_session(16, 0)
        for _, tab in ipairs({ "summary", "skills", "defense" }) do
            local summary = JournalTabs.session(total, ctx)
            look(lang .. " session " .. tab, { lang = lang, root = "journal", fight = 0, tab = tab,
                journal = { list = list, header = JournalTabs.session_header(total, ctx), summary = summary,
                    body = tab == "summary" and summary or build[tab](total, ctx, 1) } })
        end
    end
    enough()
    eq(strips > 0, true, "strips"); eq(host.pictures.frieze, strips, "no strip made as a page came")
end)

test("the stock has as many elements of each kind as the fullest of these pages, not just nearly", function()
    for kind, n in pairs(STOCK) do
        eq((most[kind] or 0) <= n, true, string.format("%s: %d in the stock, %s on the page %s", kind, n, most[kind],
            most_in[kind]))
    end
end)

T.finish()
