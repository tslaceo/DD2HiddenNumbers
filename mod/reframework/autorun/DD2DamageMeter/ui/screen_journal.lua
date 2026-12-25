-- The journal on the full screen, in the units of the game's menus (1920 x 1080 on the picture): the list of the
-- fights in the second column, the summary of the one the choice is on beside it, and an opened fight over the whole
-- width, with its tabs (ui/journal_tabs.lua) and the list left as a dim strip. Drawn from the models of journal.lua and
-- journal_tabs.lua with the pen of ui/journal_pen.lua. No game logic and no texts of its own; the leather, the torn
-- sheets, the first column, the title and the hints of the keys are ui/screen.lua's.
--
--   p    a pen whose unit is one of those and whose corner is the corner of that field (Pen.new)
--   at   where the choice is (screen_view.lua): depth (1 the first column, 2 the list, 3 inside a fight), fight
--        (0 the whole session, else the place in the list), tab
--   m    the model: { list = Journal.list(...), header = Journal.header(...) of the fight chosen, or
--        JournalTabs.session_header(...), summary = JournalTabs.summary(...) or JournalTabs.session(...) of it, body =
--        the model of the tab `at.tab` of it, off = whether the journal is switched off }; what is nil leaves its place
--        empty (a list that is nil is not one without a fight). `list` serves every function, summary only
--        ScreenJournal.summary, body only ScreenJournal.fight
--   o    optional: { light = function(x0, y0, x1, y1) that draws the light under what is chosen, in pixels of the
--        picture (nil: it neither moves nor breathes), slide = 0..1, how far the list is on its way from the second
--        column to the strip at the left (nil: there where `at` says), kept = where the list was, that of the fights or
--        the one in the tab, as Pen.top has it }
--
--   ScreenJournal.list(p, m, at, o) -> hits     the list, a big enemy's medallion at the right of its fight's row;
--     switched off: where to switch it on, in its place
--   ScreenJournal.summary(p, m)                 the summary beside it; without any fight: that there is none
--   ScreenJournal.fight(p, m, at, o) -> hits    the opened fight: the tabs, its line, the tab's page
--   hits = { { id, x0, y0, x1, y1 } } for the mouse, in pixels of the picture, the topmost last: "fight:<0..>",
--     "tab:<id>" (the sign of a key at an end of the row has the tab that key leads to), "sel:<index>" in a tab's list.
--     The strip of an opened fight has none
local i18n = require("DD2DamageMeter/i18n")
local Journal = require("DD2DamageMeter/journal")
local JournalTabs = require("DD2DamageMeter/journal_tabs")
local Skin = require("DD2DamageMeter/native/skin")
local Pen = require("DD2DamageMeter/ui/journal_pen")
local Tabs = require("DD2DamageMeter/ui/journal_tabs")
local Wrap = require("DD2DamageMeter/ui/wrap")

local ScreenJournal = {}

local C = Pen.COLORS
local font, TEXT_MIDDLE = Pen.font, Pen.TEXT_MIDDLE
local HELP = 0x66B6D6EC                     -- the game's colour of a help text

local GAP = 10                              -- the least between a text and the number after it

-- Texts by the middle of their line. main: the size of the text whose middle that is, for one of another size beside
-- it: they stand on one lower line.
local function top_of(y, px, main)
    main = main or px
    return y - TEXT_MIDDLE * main + Pen.on_line(main, px)
end

local function put(p, x, y, s, px, color, w, main) return p:text(x, top_of(y, px, main), s, px, color, w) end
local function put_right(p, x, y, s, px, color, w, main) return p:right(x, top_of(y, px, main), s, px, color, w) end
local function put_number(p, x, y, s, px, color, w, main) return p:number(x, top_of(y, px, main), s, px, color, w) end

-- The first of the lines (the fullest first) that is at most w wide, else the last one, which is cut.
local function fullest(p, lines, px, w)
    for _, s in ipairs(lines) do
        if p:width(s, px) <= w then return s end
    end
    return lines[#lines]
end

-- The list of the fights ----------------------------------------------------------------------------

local TOP, ROW, SHOWN, ROW_W = 166, 64, 12, 346
local COLUMN_X, COLUMN_EDGE = 504, 864      -- the second column, and the edge of the sheet that lies over it
local STRIP_X, STRIP_EDGE = 112, 184        -- the same of an opened fight
local TEXT_X, TEXT_W = 6, 332
local SCROLL_X, SCROLL_OUT = 351, 6
local NAME_PX, NAME_Y, UNDER_PX, UNDER_Y = font(25), 23.5, font(17), 48
local SOFT = 52                             -- how far before the sheet's edge a text begins to melt
-- The medallion of a fight's main enemy: where it begins in the row, how large it is, how bright in one not chosen.
local MEDAL_X, MEDAL, MEDAL_OFF = 293, 44, 0.82
local OFF_PX, OFF_STEP = font(24), 36       -- the words in place of the list: the game's help text

-- The colours of a row in the column and in the strip: of the chosen one, of the others.
local NAME_ON, NAME_OFF = { 0x99F3FBFF, 0x50F3FBFF }, { 0x59F3FBFF, 0x14F3FBFF }
local UNDER_ON, UNDER_OFF = { 0x65B6D6EC, 0x45B6D6EC }, { 0x3EB6D6EC, 0x10B6D6EC }

local function between(a, b, k) return a + (b - a) * k end

local function on_the_way(colors, k)
    local alpha = math.floor(between(colors[1] >> 24, colors[2] >> 24, k) + 0.5)
    return (colors[1] & 0xFFFFFF) | (alpha << 24)
end

local function switched_off(p)
    local measure = function(s) return p:width(s, OFF_PX) end
    local y = TOP + ROW / 2
    for _, s in ipairs(Wrap.lines(i18n.t("journal_off_where"), TEXT_W, 0, measure)) do
        put(p, COLUMN_X + TEXT_X, y, s, OFF_PX, HELP)
        y = y + OFF_STEP
    end
end

-- The medallion in the row at x, fainter the nearer the sheet's edge comes to it.
local function medallion(p, number, x, y, edge, on)
    local left = (edge - x - MEDAL_X - MEDAL) / (COLUMN_EDGE - COLUMN_X - MEDAL_X - MEDAL)
    if left > 0 then
        p:badge(number, x + MEDAL_X, y + (ROW - MEDAL) / 2, MEDAL, (on and 1 or MEDAL_OFF) * left)
    end
end

local function fight_row(p, e, x, y, edge, on, k)
    local name_color = on_the_way(on and NAME_ON or NAME_OFF, k)
    local under_color = on_the_way(on and UNDER_ON or UNDER_OFF, k)
    local under = e.outcome and e.outcome .. ", " .. e.time or e.time
    local room = TEXT_W
    if Skin.badge(e.badge) then
        medallion(p, e.badge, x, y, edge, on)
        -- its place stays empty once it is gone: the texts would grow into it for a moment on the way to the strip
        room, edge = MEDAL_X - GAP - TEXT_X, math.min(edge, x + MEDAL_X)
    end
    x = x + TEXT_X
    if k > 0 then
        local name = e.times and e.name .. " " .. e.times or e.name
        p:melting(x, y + NAME_Y - TEXT_MIDDLE * NAME_PX, name, NAME_PX, name_color, edge, SOFT)
        p:melting(x, y + UNDER_Y - TEXT_MIDDLE * UNDER_PX, under, UNDER_PX, under_color, edge, SOFT)
        return
    end
    p:counted(x, y + NAME_Y - TEXT_MIDDLE * NAME_PX, e.name, e.times, NAME_PX, name_color, room)
    put(p, x, y + UNDER_Y, under, UNDER_PX, under_color, room)
end

function ScreenJournal.list(p, m, at, o)
    o = o or {}
    local hits, list = {}, m.list or {}
    p = p:on_screen({ x = 0, y = 0, w = 1920, hits = hits, light = o.light })
    if m.off then
        switched_off(p)
        return hits
    end
    local k = math.max(0, math.min(1, o.slide or (at.depth == 3 and 1 or 0)))
    local x, edge = between(COLUMN_X, STRIP_X, k), between(COLUMN_EDGE, STRIP_EDGE, k)
    local lines = Skin.COLUMN
    for i, out in ipairs(lines.x) do
        p:rule(x + out, math.min(x + out + lines.w, edge), TOP + (i - 1) * ROW)
    end
    p:upright(x, lines.y0, lines.y1)
    local first = list[0] and 0 or 1
    local n = #list - first + 1
    local top = Pen.top(o.kept, (at.fight or 1) - first + 1, n, SHOWN)
    for i = top, math.min(n, top + SHOWN - 1) do
        local fight, y = first + i - 1, TOP + (i - top) * ROW
        local on = fight == at.fight       -- in the first column's time too: its summary is there
        if k == 0 then
            if on and at.depth ~= 1 then p:strip(x, y, x + ROW_W, y + ROW) end
            p:button("fight:" .. fight, x, y, x + ROW_W, y + ROW)
        end
        fight_row(p, list[fight], x, y, edge, on, k)
    end
    if n > SHOWN and x + SCROLL_X + SCROLL_OUT < edge then
        p:scroll(x + SCROLL_X, TOP, TOP + SHOWN * ROW, (top - 1) / n, SHOWN / n)
    end
    return hits
end

-- The summary beside the list -------------------------------------------------------------------------
-- Narrower than the tab of the opened fight: every place from its left side.

local LEFT, WIDE = 911, 911.5
local HEAD_Y, HEAD_PX, NAMES_PX = 188, font(28), font(20)
local LABELS_Y, TOTALS_Y, LABEL_PX, TOTAL_PX = 244.5, 273, font(17), font(30)
local PARTY_PX = font(23)
-- A member's row: his name, vocation and numbers on one line, his bar under it; FULL high, down to LEAST with more than
-- four of them.
local PEOPLE_Y, PEOPLE_H, FULL, LEAST, MOST_PEOPLE = 295.5, 264, 66, 46, 8
local PERSON_X, CREST, PERSON_PX, NUMBER_PX, JOB_PX, SMALL_PX = 49.5, 45, font(25), font(23.5), font(18.5), font(19)
local LEAST_JOB_PX = font(15)
local DEALT, SHARE, PER_SEC, TAKEN = 401, 476, 581, 731
-- The two blocks under it: their titles, where the first ends and the second starts, the bottom.
local BLOCK_Y, FIRST_ROW, RULE_Y, TITLE_PX, NOTE_PX = 57, 46.5, 21, font(23), font(19)
local HALF, MID, BOTTOM = 431, 476, 940
local ENEMY_H, ENEMY_X, BADGE, HP_X, ENEMY_PX, ROW_PX = 37.5, 46.5, 37, 326, font(21.5), font(20)
local LEAST_ENEMY_PX = font(18)
-- A highlight's row: how high it is, one with a second line down to that when there is no more room; its label and its
-- second line from the middle of its number.
local BEST_H, BEST_TWO_H, BEST_UP, BEST_DOWN = 46.5, 59, 7.5, 14.5
local BEST_PX, BEST_VALUE_PX, LEAST_BEST_PX = font(18), font(21.5), font(15)

local function block_title(p, x0, x1, y, s, color, note)
    p:frieze(x0, x1, y, TITLE_PX, y + RULE_Y)
    local right = note and put_right(p, x1, y, note, NOTE_PX, C.sand, nil, TITLE_PX) - GAP or x1
    put(p, x0, y, s, TITLE_PX, color, right - x0)
end

-- A heading over its column, smaller before it leaves the room it has.
local function heading(p, x, s, w)
    put_right(p, x, LABELS_Y, s, p:px_in(s, LABEL_PX, font(12), w), C.sand, nil, LABEL_PX)
end

-- On a strip as high as a block's title has, over both blocks.
local function head_line(p, h)
    if h.outcome then p:frieze(0, WIDE, HEAD_Y, TITLE_PX, HEAD_Y + RULE_Y) end
    local x = put(p, 0, HEAD_Y, h.outcome or "", HEAD_PX, C.white, WIDE)
    if h.time then x = put(p, x + 13.5, HEAD_Y, h.time, HEAD_PX, C.sand) end
    if not h.names then return end
    local room = WIDE - x - 34
    put_right(p, WIDE, HEAD_Y, fullest(p, h.names, NAMES_PX, room), NAMES_PX, C.sand, room, HEAD_PX)
end

-- How high the rows of n members are.
local function person_h(n)
    return math.max(LEAST, math.min(FULL, PEOPLE_H / math.max(1, n)))
end

-- A member's crest, name and vocation (none rather than a cut one beside a crest, which says it too) up to `right`, and
-- his bar; y: the middle of the line.
local function person(p, m, y, h, right)
    local tight = (FULL - h) / (FULL - LEAST)
    local crest = CREST - 5 * tight
    local crested = p:crest(m, CREST / 2 - 4.5 - crest / 2, y + 1.5 - crest / 2, crest)
    local x = put(p, PERSON_X, y, m.name, PERSON_PX, C.white, right - GAP - PERSON_X)
    local room = right - GAP - (x + GAP)
    if m.job_label and room > 40 then
        local px = p:px_in(m.job_label, JOB_PX, LEAST_JOB_PX, room)
        if not (crested and p:width(m.job_label, px) > room) then
            put(p, x + GAP, y, m.job_label, px, C.sand, room, PERSON_PX)
        end
    end
    p:share(PERSON_X, y + 25.5 - 8 * tight - Pen.BAR_H / 2, WIDE - PERSON_X, m, m.fill)
end

-- The middle of the line of the i-th member's row.
local function person_y(i, h) return PEOPLE_Y + h * (i - 1) + h / 2 end

-- Where the title of the blocks under n rows of members is.
local function blocks_y(n, h) return PEOPLE_Y + n * h + BLOCK_Y end

local function enemies(p, m, y)
    block_title(p, 0, HALF, y, i18n.t("jtab_enemies"), C.lilac, m.killed)
    y = y + FIRST_ROW
    local n = #m.rows
    local shown = math.floor((BOTTOM - y) / ENEMY_H) + 1
    if n <= shown then shown = n else shown = shown - 1 end
    for i = 1, math.min(n, shown + 1) do
        local r = i > shown and m.rest[i] or m.rows[i]
        local big = r.badge ~= nil and p:badge(r.badge, (ENEMY_X - BADGE) / 2 - 3.5, y - BADGE / 2 + 0.5, BADGE)
        local left = put_right(p, HALF, y, r.status, ROW_PX, C.white, nil, ENEMY_PX)
        left = put_right(p, math.min(HP_X, left - GAP), y, r.hp, ROW_PX, C.sand, nil, ENEMY_PX)
        local room = math.min(left, HP_X - 60) - GAP - ENEMY_X
        local px = p:px_in(r.times and r.name .. " " .. r.times or r.name, ENEMY_PX, LEAST_ENEMY_PX, room)
        p:counted(ENEMY_X, top_of(y, px, ENEMY_PX), r.name, r.times, px, big and C.white or C.name, room)
        y = y + ENEMY_H
    end
end

-- How high the highlights' rows with a second line are, the first one's middle at y.
local function best_two_h(top, y)
    local two, room = 0, BOTTOM - y - (top[#top].who and BEST_DOWN or 0)
    for i = 1, #top - 1 do
        if top[i].who then two = two + 1 else room = room - BEST_H end
    end
    return math.max(BEST_H, math.min(BEST_TWO_H, room / math.max(1, two)))
end

local function highlights(p, top, y)
    if #top == 0 then return end
    block_title(p, MID, WIDE, y, i18n.t("jtop"), C.gold)
    y = y + FIRST_ROW
    local two_h = best_two_h(top, y)
    for _, t in ipairs(top) do
        local room = put_number(p, WIDE, y, t.value, BEST_VALUE_PX, C.white, 180) - GAP - MID
        if t.who then
            local under = t.name .. ", " .. t.who
            put(p, MID, y - BEST_UP, t.label, ROW_PX, C.name, room)
            put(p, MID, y + BEST_DOWN, under, p:px_in(under, BEST_PX, LEAST_BEST_PX, room), HELP, room, BEST_PX)
        else
            put(p, MID, y, t.label, ROW_PX, C.name, room, BEST_VALUE_PX)
        end
        y = y + (t.who and two_h or BEST_H)
    end
end

local function fight_summary(p, m)
    heading(p, DEALT, i18n.t("dealt"), 180)
    heading(p, PER_SEC, i18n.t("jcol_per_sec"), 160)
    heading(p, TAKEN, i18n.t("jcol_taken"), 135)
    heading(p, WIDE, i18n.t("healed"), 165)
    put(p, 0, TOTALS_Y, i18n.t("jparty"), PARTY_PX, C.sand, nil, TOTAL_PX)
    put_number(p, DEALT, TOTALS_Y, m.dealt, TOTAL_PX, C.gold, 260)
    put_number(p, PER_SEC, TOTALS_Y, m.per_sec, TOTAL_PX, C.white, 160)
    put_number(p, TAKEN, TOTALS_Y, m.taken, TOTAL_PX, C.lilac, 135)
    put_number(p, WIDE, TOTALS_Y, m.healed, TOTAL_PX, C.green, 165)
    local n = #m.people
    local rows = math.min(n, MOST_PEOPLE)
    local h = person_h(rows)
    for i = 1, rows do
        local one, y = m.people[i], person_y(i, h)
        if i == rows and n > rows then
            put(p, PERSON_X, y, i18n.t("jmore", n - rows + 1), ROW_PX, C.sand)
        else
            person(p, one, y, h, put_number(p, DEALT, y, one.dealt, NUMBER_PX, C.white, 160, PERSON_PX))
            put_right(p, SHARE, y, one.share, SMALL_PX, C.sand, nil, PERSON_PX)
            put_number(p, PER_SEC, y, one.per_sec, NUMBER_PX, C.white, 92, PERSON_PX)
            put_number(p, TAKEN, y, one.taken, NUMBER_PX, C.white, 135, PERSON_PX)
            put_number(p, WIDE, y, one.healed or "—", NUMBER_PX, one.healed and C.white or C.sand, 165, PERSON_PX)
        end
    end
    local y = blocks_y(rows, h)
    enemies(p, m, y)
    highlights(p, m.top, y)
end

-- The whole session's: the time in the fights, the damage a second of all and with and without a boss, all the damage.
local FOUGHT, RATE, PART, WITH_BOSS, WITHOUT, BOSS_TIME = 376, 482, 540, 648, 787, 316
local SIDE_PX, TIME_PX = font(26), font(20)

local function session_summary(p, m)
    local none = "—"
    heading(p, FOUGHT, i18n.t("jcol_fought"), 100)
    heading(p, RATE, i18n.t("jcol_per_sec"), 96)
    heading(p, PART, i18n.t("jcol_share"), 48)
    heading(p, WITH_BOSS, i18n.t("jcol_boss"), 98)
    heading(p, WITHOUT, i18n.t("jcol_rest"), 129)
    heading(p, WIDE, i18n.t("jcol_total"), 114)
    put(p, 0, TOTALS_Y, i18n.t("jparty"), PARTY_PX, C.sand, nil, TOTAL_PX)
    put_number(p, FOUGHT, TOTALS_Y, m.time, PARTY_PX, C.sand, 100, TOTAL_PX)
    put_number(p, RATE, TOTALS_Y, m.per_sec, TOTAL_PX, C.gold, 96)
    put_number(p, WITH_BOSS, TOTALS_Y, m.boss or none, SIDE_PX, m.boss and C.white or C.sand, 98, TOTAL_PX)
    put_number(p, WITHOUT, TOTALS_Y, m.rest or none, SIDE_PX, m.rest and C.white or C.sand, 129, TOTAL_PX)
    put_number(p, WIDE, TOTALS_Y, m.dealt, PARTY_PX, C.sand, 114, TOTAL_PX)
    local n = #m.people
    local rows = math.min(n, MOST_PEOPLE)
    local h = person_h(rows)
    for i = 1, rows do
        local one, y = m.people[i], person_y(i, h)
        if i == rows and n > rows then
            local rest = m.people_rest[i]
            put(p, PERSON_X, y, rest.name, ROW_PX, C.sand)
            put_number(p, WIDE, y, rest.dealt, ROW_PX, C.sand, 114)
        else
            person(p, one, y, h, put_number(p, FOUGHT, y, one.time, TIME_PX, C.sand, 90, PERSON_PX))
            put_number(p, RATE, y, one.per_sec, NUMBER_PX, C.white, 96, PERSON_PX)
            put_right(p, PART, y, one.share, SMALL_PX, C.sand, nil, PERSON_PX)
            put_number(p, WITH_BOSS, y, one.boss or none, NUMBER_PX, one.boss and C.white or C.sand, 98, PERSON_PX)
            put_number(p, WITHOUT, y, one.rest or none, NUMBER_PX, one.rest and C.white or C.sand, 129, PERSON_PX)
            put_number(p, WIDE, y, one.dealt, TIME_PX, C.sand, 114, PERSON_PX)
        end
    end
    local y = blocks_y(rows, h)
    highlights(p, m.top, y)
    n = #m.bosses
    if n == 0 then return end
    block_title(p, 0, HALF, y, i18n.t("jbosses"), C.lilac, i18n.t("jcol_per_sec"))
    put_right(p, BOSS_TIME, y, i18n.t("jcol_fought"), NOTE_PX, C.sand, nil, TITLE_PX)
    y = y + FIRST_ROW
    local shown = math.floor((BOTTOM - y) / ENEMY_H) + 1
    if n <= shown then shown = n else shown = shown - 1 end
    for i = 1, math.min(n, shown + 1) do
        local b = i > shown and m.bosses_rest[i] or m.bosses[i]
        local left = put_number(p, BOSS_TIME, y, b.time, ROW_PX, C.sand, 100, ENEMY_PX)
        put_number(p, HALF, y, b.per_sec, ROW_PX, C.white, 100, ENEMY_PX)
        p:counted(0, top_of(y, ENEMY_PX), b.name, b.times, ENEMY_PX, i > shown and C.name or C.white, left - GAP,
            C.sand)
        y = y + ENEMY_H
    end
end

function ScreenJournal.summary(p, m)
    if m.off then return end
    p = p:on_screen({ x = LEFT, y = 0, w = WIDE })
    local list, header = m.list, m.header or {}
    if list ~= nil and #list == 0 and list[0] == nil then
        put(p, 0, HEAD_Y, i18n.t("journal_empty"), OFF_PX, HELP, WIDE)
        return
    end
    head_line(p, header)
    if m.summary == nil then return end
    if m.summary.bosses then session_summary(p, m.summary) else fight_summary(p, m.summary) end
end

-- The opened fight ------------------------------------------------------------------------------------

local X0, X1 = 240, 1822.5
local TABS_Y0, TABS_Y1, CELL, TAB_PX, SIGN_PX = 159, 211.5, 52.5, font(26), 16
local LINE, POST_OUT = 1.5, 4.5             -- how thick the lines are; how far the outer uprights reach past them
local LEFT_KEY, RIGHT_KEY = 0x25, 0x27
local FIGHT_Y, FIGHT_PX, KINDS_PX = 249, font(27), font(20.5)
local PAGE_Y, PAGE_K, LIST_W = 285, 0.902, 433 -- where the tab's page is: its top, a unit of it, its list's width

-- The tab `step` from the current one, over those the page does not have; nil at the end of the row.
local function tab_beside(tab, step, session)
    local i
    for n, id in ipairs(Journal.TABS) do
        if id == tab then i = n end
    end
    if i == nil then return nil end
    repeat i = i + step until Journal.TABS[i] == nil or JournalTabs.has(Journal.TABS[i], session)
    return Journal.TABS[i]
end

-- The names in the middle of equal parts between two lines, a key's sign in a cell of its own at each end. One the page
-- does not have is dim and nothing for the mouse.
local function tab_row(p, current, session)
    local y0, y1, middle = TABS_Y0, TABS_Y1, (TABS_Y0 + TABS_Y1) / 2
    local t = math.max(1, math.floor(LINE * p.u + 0.5)) / p.u
    p:rect(X0, y0, X1, y0 + t, C.line)
    p:rect(X0, y1, X1, y1 + t, C.line)
    p:rect(X0, y0 - POST_OUT, X0 + t, y1 + t + POST_OUT, C.line)
    p:rect(X1 - t, y0 - POST_OUT, X1, y1 + t + POST_OUT, C.line)
    local part = (X1 - X0 - 2 * CELL) / #Journal.TABS
    for i = 0, #Journal.TABS do
        local x = X0 + CELL + i * part
        p:rect(x, y0 + t, x + t, y1, C.line)
    end
    for _, key in ipairs({ { LEFT_KEY, X0, -1 }, { RIGHT_KEY, X1 - CELL, 1 } }) do
        local beside = tab_beside(current, key[3], session)
        if beside then p:button("tab:" .. beside, key[2], y0, key[2] + CELL, y1) end
        p:sign(key[1], key[2] + CELL / 2, middle, SIGN_PX, CELL - 6)
    end
    for i, id in ipairs(Journal.TABS) do
        local x, there = X0 + CELL + (i - 1) * part, JournalTabs.has(id, session)
        if there then p:button("tab:" .. id, x, y0, x + part, y1) end
        p:middle(x + part / 2, middle, i18n.t("jtab_" .. id), TAB_PX,
            id == current and C.tab_on or there and C.tab or C.tab_off, part - 20)
    end
end

local function fight_line(p, h)
    if h.outcome then p:frieze(X0, X1, FIGHT_Y, TITLE_PX, FIGHT_Y + RULE_Y) end
    local x = put(p, X0, FIGHT_Y, h.outcome or "", FIGHT_PX, C.white, X1 - X0)
    if h.time then x = put(p, x + 12, FIGHT_Y, h.time, FIGHT_PX, C.sand) end
    if not h.names then return end
    x = x + 32
    put(p, x, FIGHT_Y, fullest(p, h.names, KINDS_PX, X1 - x), KINDS_PX, C.sand, X1 - x, FIGHT_PX)
end

function ScreenJournal.fight(p, m, at, o)
    o = o or {}
    local hits, session = {}, at.fight == 0
    local whole = p:on_screen({ x = 0, y = 0, w = 1920, hits = hits })
    tab_row(whole, at.tab, session)
    fight_line(whole, m.header or {})
    local page = Tabs[session and at.tab == "summary" and "session" or at.tab]
    if m.body and JournalTabs.has(at.tab, session) then
        page(p:on_screen({ x = X0, y = PAGE_Y - Tabs.TOP * PAGE_K, k = PAGE_K, w = (X1 - X0) / PAGE_K, list_w = LIST_W,
            hits = hits, light = o.light, kept = o.kept }), m.body)
    end
    return hits
end

return ScreenJournal
