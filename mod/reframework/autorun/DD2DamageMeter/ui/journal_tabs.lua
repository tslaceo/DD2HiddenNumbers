-- The pages of the journal's tabs, drawn from their models (journal.lua, journal_tabs.lua) with the journal's pen
-- (ui/journal_pen.lua, whose units every place here is in). No game logic, and no texts of its own but the headings.
-- Every page has the same room, from Tabs.TOP to Tabs.BOTTOM and from the pen's one side to the other (p.x0, p.x1):
-- what does not fit is told by a last row "N more", and only the list at the left goes along with its choice. A wider
-- page has its columns further apart, nothing in it larger.
--
--   Tabs.summary(p, m), Tabs.enemies(p, m), Tabs.skills(p, m), Tabs.defense(p, m)   p: the pen, m: the tab's model
--   Tabs.session(p, m)   the whole session's, in place of the summary (JournalTabs.session)
local i18n = require("DD2DamageMeter/i18n")
local Journal = require("DD2DamageMeter/journal")
local Pen = require("DD2DamageMeter/ui/journal_pen")

local Tabs = {}

local C = Pen.COLORS
local on_line = Pen.on_line
local TOP, BOTTOM = 170, 918
Tabs.TOP, Tabs.BOTTOM = TOP, BOTTOM
local GAP = 14                 -- the least between a text and the number after it
local LABEL_PX, TOTAL_PX, PARTY_PX, TEXT_PX = 17, 29, 20, 18
local TOTAL_Y = TOP + 24       -- of the totals under their headings

-- Where the columns of the pen's page are, by their right ends unless said. The places are the design's on a page
-- WIDE wide, drawn out to the pen's.
local WIDE = 1412

local function places(p)
    if p.places then return p.places end
    local L, R = p.x0, p.x1
    local function out(x) return L + x * (R - L) / WIDE end
    local z = { L = L, R = R }
    -- the summary's table; the lower left block, where the lower right one starts, the enemies' health
    z.DEALT, z.PER_SEC, z.TAKEN = out(620), out(900), out(1140)
    z.SHARE = z.DEALT + 80
    z.HALF = out(720)
    z.MID, z.HP_X = z.HALF + 60, z.HALF - 200
    -- the session's
    z.FOUGHT, z.RATE, z.PART, z.WITH_BOSS, z.WITHOUT = out(434), out(604), out(714), out(899), out(1124)
    z.BOSS_TIME = z.HALF - 306
    -- the card of an enemy: where its table starts and the texts beside its medallion, which is `medal` large with its
    -- corner at medal_x, medal_y; the table's numbers stay by its right side
    local A = L + p.list_w + 57
    z.B, z.medal, z.medal_x, z.medal_y = A + 158, 156, A - 14, TOP + 1
    z.HITS, z.DAMAGE, z.PERCENT, z.AVERAGE = R - 482, R - 332, R - 250, R - 125
    z.card_y = TOP + 11
    z.A, z.NAME_X, z.THREAD_X, z.SKILL_X = A, A + 50, A + 17, A + 46
    -- the defense's: the armor, the health lost, where the heals start
    z.ARMOR, z.LOST = out(430), out(700)
    z.RIGHT_HALF, z.TEXT_X = z.LOST + 60, L + 60
    p.places = z
    return z
end

-- A total under its heading, its right end at x.
local function total(p, x, label, value, color, w)
    p:right(x, TOP, label, LABEL_PX, C.sand, w)
    p:number(x, TOTAL_Y, value, TOTAL_PX, color, w)
end

-- Whose totals they are, in their line.
local function party(p)
    p:text(places(p).L, TOTAL_Y + on_line(TOTAL_PX, PARTY_PX), i18n.t("jparty"), PARTY_PX, C.sand)
end

local TOTALS_H = 78            -- the totals over a table

-- Of `n` rows how many are drawn whole in `room`, `last` high the one for the rest: n, or fewer and then that one.
local function whole_rows(n, h, room, last)
    room = room + 0.01 -- a room that was a sum of parts may miss a hair of the whole
    if n * h <= room then return n end
    return math.max(0, math.floor((room - last) / h))
end

-- Summary -------------------------------------------------------------------------------------------

-- A row of the party's table: as high as FULL, down to LEAST with more than four people.
local PEOPLE_H, FULL, LEAST, MOST_PEOPLE = 288, 72, 50, 8
local PEOPLE_GAP = 18          -- between the last member and the blocks under him
local NAME_PX, VALUE_PX = 22, 20 -- a member's name and numbers; the number of a line in a block
local BLOCK_H = 48             -- a block's title and the air under it
local BIG, SMALL = 70, 35      -- an enemy's row with a medallion and without
local TOP_H, TOP_CREST = 40, 30

-- A member's vocation after his name, whose top is at y: in narrower letters before it is cut, and beside a crest,
-- which says it too, none rather than a cut one.
local function vocation(p, x, y, label, room, crested)
    if room <= 60 then return end
    local narrow, whole = p:narrow(label, TEXT_PX, room)
    if crested and not whole then return end
    p:text(x, y + on_line(NAME_PX, TEXT_PX), label, TEXT_PX, C.sand, room, narrow)
end

local function person_row(p, m, y, h)
    local z = places(p)
    local tight = (FULL - h) / (FULL - LEAST)
    local ty, crest = y + 6 - 4 * tight, math.min(54, h - 4)
    local crested = p:crest(m, z.L, y + 2, crest)
    local left = p:number(z.DEALT, ty, m.dealt, NAME_PX, C.white, 160)
    local x = p:text(z.L + 72, ty, m.name, NAME_PX, C.white, left - GAP - (z.L + 72))
    if m.job_label then vocation(p, x + GAP, ty, m.job_label, left - GAP - (x + GAP), crested) end
    p:right(z.SHARE, ty + on_line(NAME_PX, TEXT_PX), m.share, TEXT_PX, C.sand)
    p:number(z.PER_SEC, ty, m.per_sec, NAME_PX, C.white, 180)
    p:number(z.TAKEN, ty, m.taken, NAME_PX, C.white, 220)
    p:number(z.R, ty, m.healed or "—", NAME_PX, m.healed and C.white or C.dim, 250)
    p:share(z.L + 72, y + 42 - 8 * tight, z.R - z.L - 72, m, m.fill)
end

local function enemy_row(p, r, y)
    local z = places(p)
    local big = r.badge ~= nil
    local px, color = big and 23 or 19, big and C.white or C.sand
    local other, ty = big and 20 or 19, y + (big and 14 or 4)
    if big then p:badge(r.badge, z.L - 6, y - 6, 70) end
    local oy = ty + on_line(px, other)
    p:right(z.HALF, oy, r.status, other, color)
    local left = p:right(z.HP_X, oy, r.hp, other, C.sand)
    p:counted(z.L + 72, ty, r.name, r.times, px, color, math.min(left, z.HP_X - 90) - GAP - (z.L + 72))
end

local function fallen(p, m, y)
    local z = places(p)
    p:title(z.L, z.HALF, y, i18n.t("jtab_enemies"), C.lilac, m.killed)
    y = y + BLOCK_H
    -- as many as fit, the largest first; one row for the others
    local n, shown, h, best = #m.rows, 0, 0, 0
    for i, r in ipairs(m.rows) do
        h = h + (r.badge and BIG or SMALL)
        if y + h + (i < n and SMALL or 0) <= BOTTOM then best = i end
    end
    shown = best
    for i = 1, shown do
        enemy_row(p, m.rows[i], y)
        y = y + (m.rows[i].badge and BIG or SMALL)
    end
    if shown < n then enemy_row(p, m.rest[shown + 1], y) end
end

local function highlights(p, m, y)
    local z = places(p)
    if #m.top == 0 then return end
    p:title(z.MID, z.R, y, i18n.t("jtop"), C.gold)
    y = y + BLOCK_H
    for _, t in ipairs(m.top) do
        local left = math.min(p:number(z.R, y, t.value, VALUE_PX, C.white, 240) - 8, z.R - 108)
        local crest = left - TOP_CREST
        p:crest(t, crest, y - 3, TOP_CREST)
        local room = crest - GAP - z.MID
        local ends = p:text(z.MID, y + on_line(VALUE_PX, TEXT_PX), t.label, TEXT_PX, C.sand, room * 0.6)
        local most = crest - GAP - ends - GAP
        local narrow = p:narrow(t.name, TEXT_PX, most)
        p:right(crest - GAP, y + on_line(VALUE_PX, TEXT_PX), t.name, TEXT_PX, C.sand, most, narrow)
        y = y + TOP_H
    end
end

function Tabs.summary(p, m)
    local z = places(p)
    party(p)
    total(p, z.SHARE, i18n.t("dealt"), m.dealt, C.gold, 300)
    total(p, z.PER_SEC, i18n.t("jcol_per_sec"), m.per_sec, C.white, 180)
    total(p, z.TAKEN, i18n.t("jcol_taken"), m.taken, C.lilac, 220)
    total(p, z.R, i18n.t("healed"), m.healed, C.green, 250)
    local y, n = TOP + TOTALS_H, #m.people
    local rows = math.min(n, MOST_PEOPLE)
    local h = math.max(LEAST, math.min(FULL, PEOPLE_H / math.max(1, rows)))
    for i = 1, rows do
        if i == rows and n > rows then
            p:text(z.L + 72, y + 6, i18n.t("jmore", n - rows + 1), TEXT_PX, C.sand)
        else
            person_row(p, m.people[i], y, h)
        end
        y = y + h
    end
    fallen(p, m, y + PEOPLE_GAP)
    highlights(p, m, y + PEOPLE_GAP)
end

-- The whole session ---------------------------------------------------------------------------------

local LEAST_LINES, REST_H = 4, 35 -- how many lines the lower blocks keep
local BIG_PX, SMALL_PX = 26, 22 -- the party's numbers beside the largest one
local SIDE_PX, TIME_PX = 21, 19 -- a member's

local function session_totals(p, m)
    local z = places(p)
    party(p)
    for _, c in ipairs({ { z.FOUGHT, "jcol_fought", m.time, SMALL_PX, C.sand, 180 },
                         { z.RATE, "jcol_per_sec", m.per_sec, TOTAL_PX, C.gold, 156 }, { z.PART, "jcol_share" },
                         { z.WITH_BOSS, "jcol_boss", m.boss or "—", BIG_PX, m.boss and C.white or C.dim, 170 },
                         { z.WITHOUT, "jcol_rest", m.rest or "—", BIG_PX, m.rest and C.white or C.dim, 210 },
                         { z.R, "jcol_total", m.dealt, SMALL_PX, C.sand, 250 } }) do
        p:right(c[1], TOP, i18n.t(c[2]), LABEL_PX, C.sand)
        if c[3] then p:number(c[1], TOTAL_Y + on_line(TOTAL_PX, c[4]), c[3], c[4], c[5], c[6]) end
    end
end

local function session_row(p, m, y, h)
    local z = places(p)
    local tight = (FULL - h) / (FULL - LEAST)
    local ty, crest = y + 6 - 4 * tight, math.min(54, h - 4)
    local crested = p:crest(m, z.L, y + 2, crest)
    local side_y, time_y = ty + on_line(NAME_PX, SIDE_PX), ty + on_line(NAME_PX, TIME_PX)
    local left = p:number(z.FOUGHT, time_y, m.time, TIME_PX, C.sand, 120)
    local x = p:text(z.L + 72, ty, m.name, NAME_PX, C.white, left - GAP - (z.L + 72))
    if m.job_label then vocation(p, x + GAP, ty, m.job_label, left - GAP - (x + GAP), crested) end
    p:number(z.RATE, ty, m.per_sec, NAME_PX, C.white, 156)
    p:right(z.PART, time_y, m.share, TIME_PX, C.sand)
    p:number(z.WITH_BOSS, side_y, m.boss or "—", SIDE_PX, m.boss and C.white or C.dim, 170)
    p:number(z.WITHOUT, side_y, m.rest or "—", SIDE_PX, m.rest and C.white or C.dim, 210)
    p:number(z.R, time_y, m.dealt, TIME_PX, C.sand, 250)
    p:share(z.L + 72, y + 42 - 8 * tight, z.R - z.L - 72, m, m.fill)
end

-- The members from y down: as many as leave the blocks under them LEAST_LINES lines, then one row for the others.
-- -> where they end
local function session_people(p, m, y)
    local z = places(p)
    local n, room = #m.people, BOTTOM - BLOCK_H - LEAST_LINES * TOP_H - PEOPLE_GAP - y
    local rows = whole_rows(n, LEAST, room, REST_H)
    local h = math.min(FULL, (room - (rows < n and REST_H or 0)) / math.max(1, rows))
    for i = 1, rows do
        session_row(p, m.people[i], y, h)
        y = y + h
    end
    local rest = m.people_rest[rows + 1]
    if rest == nil then return y end
    p:text(z.L + 72, y + 6, rest.name, TEXT_PX, C.sand)
    p:number(z.R, y + 6, rest.dealt, TEXT_PX, C.sand, 250)
    return y + REST_H
end

local function boss_block(p, m, y)
    local z = places(p)
    local n = #m.bosses
    if n == 0 then return end
    p:title(z.L, z.HALF, y, i18n.t("jbosses"), C.lilac, i18n.t("jcol_per_sec"))
    local note_y = y + on_line(Pen.TITLE_PX, Pen.NOTE_PX)
    p:right(z.BOSS_TIME, note_y, i18n.t("jcol_fought"), Pen.NOTE_PX, C.sand)
    y = y + BLOCK_H
    local shown = whole_rows(n, TOP_H, BOTTOM - y, TOP_H)
    for i = 1, math.min(n, shown + 1) do
        local b = i > shown and m.bosses_rest[i] or m.bosses[i]
        local color = i > shown and C.sand or C.white
        local left = p:number(z.BOSS_TIME, y + on_line(VALUE_PX, TEXT_PX), b.time, TEXT_PX, C.sand, 120)
        p:number(z.HALF, y, b.per_sec, VALUE_PX, color, 200)
        p:counted(z.L, y, b.name, b.times, VALUE_PX, color, left - GAP - z.L, C.sand)
        y = y + TOP_H
    end
end

function Tabs.session(p, m)
    session_totals(p, m)
    local y = session_people(p, m, TOP + TOTALS_H) + PEOPLE_GAP
    boss_block(p, m, y)
    highlights(p, m, y)
end

-- Enemies -------------------------------------------------------------------------------------------

local SEGMENT_GAP = 3
-- The bar of its health, under a table as low as that needs; the people's from the bar, where they and what it did end.
local BAR_Y, PEOPLE_FROM_BAR, PEOPLE_END, ATTACKS_Y = 346, 68, 884, 895
local PERSON_H, LINE_H, AIR, LEAST_AIR = 35, 28, 22, 10
local ROOMY = 31               -- a line of the table where all of them have room so
-- How the lines of a card with a table stand: from its headings to the first row, a row, the air under the last one,
-- "No Effect", the air over the bar. Close, and apart where the page has room.
local CLOSE = { heads = 24, row = 27, under = 4, immune = 31, bar = 10 }
local APART = { heads = 31, row = 35, under = 9, immune = 40, bar = 13 }

local function list_rows(rows)
    local out = {}
    for i, r in ipairs(rows) do
        out[i] = { name = r.name, times = r.times, under = r.under, note = r.status }
    end
    return out
end

-- The signs that a fight kept without a table can have: the place, then swords and words, the green ones first. px: the
-- words' size, sword: the signs', after: the space after the place and after each of them; smaller ones when they do
-- not fit otherwise.
local SIGNS = {
    { px = 20, sword = 46, after_place = 46, after = 36 }, { px = 18, sword = 38, after_place = 22, after = 14 },
    { px = 16, sword = 32, after_place = 16, after = 10 },
}
local SWORD_GAP, SWORD_Y = 6, 13    -- a sword and its word; its middle from the line's top
local PLACE_PX = 22

local function signs_of(s)
    local list = {}
    if s.weak_weapon then list[1] = { s.weak_weapon, C.good } end
    for _, jt in ipairs(s.weak) do list[#list + 1] = { jt, C.good } end
    for _, jt in ipairs(s.resist) do list[#list + 1] = { jt, C.bad } end
    if s.resist_weapon then list[#list + 1] = { s.resist_weapon, C.bad } end
    return list
end

local function signs_line(p, s, x, y)
    local right = p.x1
    local list = signs_of(s)
    if s.place then
        p:diamond(x, y + 6, 16)
        local place = i18n.t("signs_place_" .. s.place.kind) .. " ×" .. i18n.dec(s.place.times)
        x = p:text(x + 28, y, place, PLACE_PX, C.white)
    end
    local function room_of(size, sign)
        return (p:has_icon(sign[1]) and size.sword + SWORD_GAP or 0) + p:width(Journal.type_label(sign[1]), size.px)
    end
    local z
    for _, size in ipairs(SIGNS) do
        z = size
        local w = s.place and z.after_place or 0
        for i, sign in ipairs(list) do w = w + room_of(z, sign) + (i > 1 and z.after or 0) end
        if x + w <= right then break end
    end
    if s.place then x = x + z.after_place end
    for _, sign in ipairs(list) do
        if x + room_of(z, sign) > right then return end
        if p:has_icon(sign[1]) then
            p:icon(sign[1], x, y + SWORD_Y - z.sword / 2, z.sword, sign[2])
            x = x + z.sword + SWORD_GAP
        end
        x = p:text(x, y + on_line(PLACE_PX, z.px), Journal.type_label(sign[1]), z.px, sign[2]) + z.after
    end
end

-- What does nothing to it; the names that have no room are counted.
local function immune_line(p, names, x, y)
    local z = places(p)
    x = p:text(x, y, i18n.t("jimmune"), TEXT_PX, C.sand)
    for i, name in ipairs(names) do
        local more = i < #names and 18 + p:width(i18n.t("jmore_kinds", #names - i), TEXT_PX) or 0
        if x + 18 + p:width(name, TEXT_PX) + more > z.R then
            p:text(x + 18, y, i18n.t("jmore_kinds", #names - i + 1), TEXT_PX, C.sand)
            return
        end
        x = p:text(x + 18, y, name, TEXT_PX, C.white)
    end
end

local TONES = { bad = C.bad, good = C.good }

-- How much of each type it took by the hits; those that have no room are counted, as above.
local function mults_line(p, mults, x, y)
    local z = places(p)
    for i, m in ipairs(mults) do
        local from = i > 1 and x + 20 or x
        local more = i < #mults and 20 + p:width(i18n.t("jmore_kinds", #mults - i), TEXT_PX) or 0
        if from + p:width(m.label, TEXT_PX) + 7 + p:width(m.mult, TEXT_PX) + more > z.R then
            p:text(from, y, i18n.t("jmore_kinds", #mults - i + 1), TEXT_PX, C.sand)
            return
        end
        x = p:text(from, y, m.label, TEXT_PX, C.sand)
        x = p:text(x + 7, y, m.mult, TEXT_PX, TONES[m.tone] or C.white)
    end
end

-- How much of each type its places take. The columns are where they are on every card, with a medallion or without: as
-- wide as their headings or the numbers need, and the room that the labels do not want shared among them.
local HEAD_PX = 16
local COLUMN, COLUMN_GAP, LABEL_ROOM = 80, 20, 296
local BEST_Y, BEST_H = 21, 1.5      -- the line under the most of a row, from the row's top
local TAKES = { bad = C.bad, good = C.good, none = C.dim }

local function column_width(p, head)
    return math.max(COLUMN, p:width(head, HEAD_PX) + COLUMN_GAP)
end

-- stand: CLOSE or APART.
local function takes_table(p, takes, x, y, stand)
    local z = places(p)
    local first, spare = y + stand.heads, z.R - z.B - LABEL_ROOM
    for _, head in ipairs(takes.heads) do spare = spare - column_width(p, head) end
    spare = math.max(0, spare) / #takes.heads
    local right = z.R
    for i = #takes.heads, 1, -1 do
        p:right(right, y, takes.heads[i], HEAD_PX, C.sand)
        for n, row in ipairs(takes.rows) do
            local cell, cell_y = row.cells[i], first + (n - 1) * stand.row
            local color = TAKES[cell.tone] or C.white
            local left = p:right(right, cell_y, cell.text, TEXT_PX, color)
            if cell.best then p:rect(left, cell_y + BEST_Y, right, cell_y + BEST_Y + BEST_H, color) end
        end
        right = right - column_width(p, takes.heads[i]) - spare
    end
    for n, row in ipairs(takes.rows) do
        local from, row_y = x, first + (n - 1) * stand.row
        if row.weak then
            p:diamond(x, row_y + 3, 14)
            from = x + 24
        end
        local room = right - from
        p:text(from, row_y, row.label, TEXT_PX, C.white, room, (p:narrow(row.label, TEXT_PX, room)))
    end
end

local CARD_PX = 26

-- Where the lines under the name are, by `stand`: { stand, takes, signs, immune, mults, bar }.
local function card_lines(p, c, stand)
    local y = places(p).card_y + 48
    local at = { stand = stand, takes = y }
    if c.takes then y = y + stand.heads + #c.takes.rows * stand.row + stand.under end
    at.signs = y
    if c.signs then y = y + 42 end
    at.immune = y
    if c.immune then y = y + stand.immune end
    at.mults = y
    at.bar = c.takes and math.max(BAR_Y, y + stand.bar) or BAR_Y
    return at
end

-- at: card_lines. Without a picture of this enemy the texts start at the card's left edge; with nothing to say in the
-- right corner the name has the line to the card's side.
local function card_top(p, c, at)
    local z = places(p)
    local name_y = z.card_y - 2
    local x = c.badge and p:badge(c.badge, z.medal_x, z.medal_y, z.medal) and z.B or z.A
    local ends = z.R
    if c.status then
        ends = p:right(z.R, name_y + on_line(CARD_PX, TEXT_PX), c.status, TEXT_PX, C.sand, (z.R - z.B) * 0.6) - 2 * GAP
    end
    p:counted(x, name_y, c.name, c.times, CARD_PX, C.white, ends - x)
    if c.takes then takes_table(p, c.takes, x, at.takes, at.stand) end
    if c.signs then signs_line(p, c.signs, x, at.signs) end
    if c.immune then immune_line(p, c.immune, x, at.immune) end
    if c.mults then mults_line(p, c.mults, x, at.mults) end
end

-- The enemy's health by who took it, at y; what is left of it stays dark.
local function health_bar(p, parts, y)
    local z = places(p)
    local x, w = z.A, z.R - z.A
    for _, part in ipairs(parts) do
        local wide = w * part.share
        local shown = math.max(1, wide - SEGMENT_GAP)
        if part.grey then
            p:bar(x, y, shown, C.rest, 1)
        else
            p:share(x, y, shown, part, 1)
        end
        x = x + wide
    end
    if z.R - x > SEGMENT_GAP then p:bar(x, y, z.R - x, C.rest, 0) end
end

-- The cells of a table's row; whole: with the hits, the average and the maximum (of the sums only what a line has).
local function cells(p, y, r, px, damage, share, hits)
    local z = places(p)
    if r.avg then
        p:number(z.AVERAGE, y, r.avg, px, C.quiet, 106)
        p:number(z.R, y, r.max, px, C.quiet, 108)
    end
    p:right(z.PERCENT, y, r.share, px, share)
    local left = p:number(z.DAMAGE, y, r.value, px, damage, 116)
    if r.hits then left = p:number(z.HITS, y, r.hits, px, hits or C.quiet, 100) end
    return left
end

local function headings(p, y)
    local z = places(p)
    for _, h in ipairs({ { z.HITS, "jcol_hits", 96 }, { z.DAMAGE, "jcol_damage", 116 }, { z.AVERAGE, "jcol_avg", 106 },
                         { z.R, "jcol_max", 108 } }) do
        p:right(h[1], y, i18n.t(h[2]), 16, C.sand, h[3])
    end
    p:right(z.PERCENT, y, "%", 16, C.sand)
end

local function person_block(p, m, y, lines, line_h)
    local z = places(p)
    p:crest(m, z.A, y - 2, 38)
    local left = cells(p, y, m, 21, C.white, C.white, C.white)
    p:text(z.NAME_X, y, m.name, 21, C.white, left - GAP - z.NAME_X)
    local from, n = y + 38, #m.skills
    y = y + PERSON_H
    for i = 1, lines do
        local s = i == lines and i > 1 and lines < n and m.rest[i] or m.skills[i]
        left = cells(p, y, s, TEXT_PX, C.white, C.sand)
        p:text(z.NAME_X, y, s.name, TEXT_PX, C.sand, left - GAP - z.NAME_X)
        y = y + line_h
    end
    if lines > 0 then p:thread(z.THREAD_X, from, y - 6, m) end
    return y
end

-- From the height `top` on, how many of the people are shown, the air between them, the lines each has and how high one
-- is: the people first,
-- then the lines of the others, then the skills. Higher lines are tried first, and the people stand closer before a line
-- of theirs is left out, or when two lines each (a skill and "N more") need it.
local function plan(people, others, top)
    local n, skills, two = #people, 0, 0
    for _, m in ipairs(people) do
        skills, two = skills + #m.skills, two + math.min(2, #m.skills)
    end
    local function left_with(count, air, line_h)
        local room = PEOPLE_END - top - (others > 0 and others * line_h - 8 or 0)
        return room - count * (PERSON_H + air) + (others == 0 and air or 0)
    end
    local line_h, air = LINE_H, nil
    for _, try in ipairs({ { ROOMY, AIR }, { ROOMY, LEAST_AIR }, { LINE_H, AIR }, { LINE_H, LEAST_AIR } }) do
        if air == nil and left_with(n, try[2], try[1]) >= skills * try[1] then line_h, air = try[1], try[2] end
    end
    air = air or left_with(n, AIR, line_h) >= two * line_h and AIR or LEAST_AIR
    while n > 0 and left_with(n, air, line_h) - (n < #people and line_h or 0) < 0 do n = n - 1 end
    local needs = {}
    for i = 1, n do needs[i] = #people[i].skills end
    local lines = (left_with(n, air, line_h) - (n < #people and line_h or 0)) // line_h
    return n, air, Pen.share_lines(needs, math.tointeger(lines) or 0), line_h
end

-- The lines of the card (card_lines). A table stands apart only where the people and the others under it still have all
-- there is for them, every line, the higher ones and the whole air: it takes nothing from them.
local function stands(p, c)
    if c.takes then
        local at = card_lines(p, c, APART)
        local _, air, _, line_h = plan(c.people or {}, #(c.others or {}), at.bar + PEOPLE_FROM_BAR)
        if air == AIR and line_h == ROOMY then return at end
    end
    return card_lines(p, c, CLOSE)
end

local function people_table(p, c, y)
    local z = places(p)
    headings(p, y - 33)
    local n, air, lines, line_h = plan(c.people, #c.others, y)
    for i = 1, n do y = person_block(p, c.people[i], y, lines[i], line_h) + air end
    if n < #c.people then
        p:text(z.NAME_X, y - 8, i18n.t("jmore", #c.people - n), TEXT_PX, C.sand)
        y = y + line_h
    end
    if #c.people > 0 then y = y - 8 end
    for _, o in ipairs(c.others) do
        p:right(z.PERCENT, y, o.share, TEXT_PX, C.sand)
        local left = p:number(z.DAMAGE, y, o.value, TEXT_PX, C.sand, 116)
        p:text(z.NAME_X, y, o.name, TEXT_PX, C.sand, math.min(left, z.HITS) - GAP - z.NAME_X)
        y = y + line_h
    end
end

local function attacks_line(p, a)
    local z = places(p)
    local x = p:text(z.A, ATTACKS_Y, i18n.t("jattacks"), TEXT_PX, C.lilac)
    x = p:text(x + 10, ATTACKS_Y, a.total, TEXT_PX, C.white)
    for i, r in ipairs(a.rows) do
        local more = i < #a.rows and 28 + p:width(i18n.t("jmore_kinds", #a.rows - i), TEXT_PX) or 0
        if x + 28 + p:width(r.name, TEXT_PX) + 8 + p:width(r.value, TEXT_PX) + more > z.R then
            p:text(x + 28, ATTACKS_Y, i18n.t("jmore_kinds", #a.rows - i + 1), TEXT_PX, C.sand)
            return
        end
        x = p:text(x + 28, ATTACKS_Y, r.name, TEXT_PX, C.sand)
        x = p:text(x + 8, ATTACKS_Y, r.value, TEXT_PX, C.white)
    end
end

function Tabs.enemies(p, m)
    local z = places(p)
    p:list(list_rows(m.rows), m.sel, TOP)
    local c = m.card
    if c == nil then return end
    local at = stands(p, c)
    card_top(p, c, at)
    if c.empty then
        p:text(z.A, at.bar, c.empty, TEXT_PX, C.sand)
    else
        health_bar(p, c.bar, at.bar)
        people_table(p, c, at.bar + PEOPLE_FROM_BAR)
    end
    if c.attacks then attacks_line(p, c.attacks) end
end

-- Skills --------------------------------------------------------------------------------------------

local SKILL_H, SKILL_PX, WHO_PX = 50, 20, 17
local SKILLS_Y = TOP + 28

local function choices(list)
    local out = {}
    for i, c in ipairs(list) do
        out[i] = { name = c.name, under = c.value, note = c.share, who = c.kind and c or nil }
    end
    return out
end

local function skill_row(p, r, y)
    local z = places(p)
    p:crest(r, z.A, y + 1, 32)
    p:number(z.AVERAGE, y, r.avg, SKILL_PX, C.sand, 106)
    p:number(z.R, y, r.max, SKILL_PX, C.sand, 108)
    p:right(z.PERCENT, y, r.share, SKILL_PX, C.sand)
    p:number(z.DAMAGE, y, r.value, SKILL_PX, C.white, 116)
    local room = p:number(z.HITS, y, r.hits, SKILL_PX, C.sand, 100) - GAP - z.SKILL_X
    -- the skill's name first, his gives way
    local who = r.who and math.min(p:width(r.who, WHO_PX), 110) + GAP or 0
    local x = p:text(z.SKILL_X, y, r.skill, SKILL_PX, C.white, room - who)
    if r.who then p:text(x + GAP, y + on_line(SKILL_PX, WHO_PX), r.who, WHO_PX, C.sand, z.SKILL_X + room - x - GAP) end
    p:share(z.SKILL_X, y + 31, z.R - z.SKILL_X, r, r.fill, 0.8)
end

function Tabs.skills(p, m)
    local z = places(p)
    p:list(choices(m.choices), m.sel, TOP)
    if #m.rows == 0 then
        p:text(z.A, TOP + 13, i18n.t("jno_damage"), TEXT_PX, C.sand)
        return
    end
    headings(p, TOP)
    local n = whole_rows(#m.rows, SKILL_H, BOTTOM - SKILLS_Y, LINE_H)
    local y = SKILLS_Y
    for i = 1, n do
        skill_row(p, m.rows[i], y)
        y = y + SKILL_H
    end
    local rest = n < #m.rows and m.rest[n + 1]
    if rest then
        p:text(z.SKILL_X, y, rest.name, TEXT_PX, C.dim)
        p:number(z.DAMAGE, y, rest.value, TEXT_PX, C.dim, 116)
        p:right(z.PERCENT, y, rest.share, TEXT_PX, C.dim)
    end
end

-- Defense -------------------------------------------------------------------------------------------

local MEMBER_H, SOURCE_H, MEMBER_AIR = 47, 29, 14
local MEMBER_PX = 21

-- `shown` lines of list, the last one for the rest when they are not all.
local function sources(p, list, rest, shown, y, draw)
    for i = 1, math.min(shown, #list) do
        draw(p, i == shown and i > 1 and shown < #list and rest[i] or list[i], y)
        y = y + SOURCE_H
    end
end

local function hurt(p, s, y)
    local z = places(p)
    local left = p:number(z.LOST, y, s.value, TEXT_PX, C.sand, 160)
    p:counted(z.TEXT_X, y, s.name, s.times, TEXT_PX, C.sand, left - GAP - z.TEXT_X)
end

local function heal(p, s, y)
    local z = places(p)
    p:crest(s, z.RIGHT_HALF, y - 1, 27)
    local x, left = z.RIGHT_HALF + 38, p:number(z.R, y, s.value, TEXT_PX, C.sand, 160)
    p:text(x, y, s.name, TEXT_PX, C.sand, left - GAP - x)
end

local function member(p, m, y, shown)
    local z = places(p)
    p:crest(m, z.L, y - 2, 42)
    local left = m.armor and p:right(z.ARMOR, y + on_line(MEMBER_PX, TEXT_PX), m.armor, TEXT_PX, C.sand) or z.ARMOR
    p:text(z.TEXT_X, y, m.name, MEMBER_PX, C.white, left - GAP - z.TEXT_X)
    p:number(z.LOST, y, m.taken, MEMBER_PX, C.white, 200)
    p:share(z.TEXT_X, y + 31, z.LOST - z.TEXT_X, m, m.taken_fill)
    if m.healed then
        p:number(z.R, y, m.healed, MEMBER_PX, C.white, 200)
        p:bar(z.RIGHT_HALF, y + 31, z.R - z.RIGHT_HALF, C.heal, m.healed_fill)
    end
    y = y + MEMBER_H
    sources(p, m.hurts, m.hurts_rest, shown, y, hurt)
    sources(p, m.heals, m.heals_rest, shown, y, heal)
    return y + math.min(shown, math.max(#m.hurts, #m.heals)) * SOURCE_H + MEMBER_AIR
end

function Tabs.defense(p, m)
    local z = places(p)
    party(p)
    total(p, z.ARMOR, i18n.t("jcol_armor"), m.armor, C.white, 200)
    total(p, z.LOST, i18n.t("jcol_taken"), m.taken, C.lilac, 240)
    total(p, z.R, i18n.t("healed"), m.healed, C.green, 300)
    local y, people = TOP + TOTALS_H, m.people
    local room = BOTTOM - y + MEMBER_AIR
    local n = whole_rows(#people, MEMBER_H + MEMBER_AIR, room, SOURCE_H)
    local needs = {}
    for i = 1, n do needs[i] = math.max(#people[i].hurts, #people[i].heals) end
    local left = room - n * (MEMBER_H + MEMBER_AIR) - (n < #people and SOURCE_H or 0)
    local lines = Pen.share_lines(needs, math.tointeger(left // SOURCE_H) or 0)
    for i = 1, n do y = member(p, people[i], y, lines[i]) end
    if n < #people then p:text(z.TEXT_X, y, i18n.t("jmore", #people - n), TEXT_PX, C.sand) end
end

return Tabs
