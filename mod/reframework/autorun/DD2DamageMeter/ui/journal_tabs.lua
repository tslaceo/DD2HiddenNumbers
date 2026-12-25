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
local TEXT_MIDDLE = Pen.TEXT_MIDDLE
local TOP, BOTTOM = 170, 918
Tabs.TOP, Tabs.BOTTOM = TOP, BOTTOM
local GAP = 14                 -- the least between a text and the number after it
local LABEL_PX, TOTAL_PX, PARTY_PX, TEXT_PX = 17, 29, 20, 18

-- Where the columns of the pen's page are, by their right ends unless said. The places are the design's on a page
-- WIDE wide, drawn out to the pen's.
local WIDE = Pen.RIGHT - Pen.LEFT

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
    local A
    if p.screen then
        A = L + p.list_w + 57
        z.B, z.medal, z.medal_x, z.medal_y = A + 158, 156, A - 14, TOP + 1
        z.HITS, z.DAMAGE, z.PERCENT, z.AVERAGE = R - 482, R - 332, R - 250, R - 125
        z.card_y, z.bar_y, z.bar_h = TOP + 11, 346, 1
    else
        A = L + p.list_w + 70
        z.B, z.medal, z.medal_x, z.medal_y = A + 146, 136, A - 8, TOP - 10
        z.HITS, z.DAMAGE, z.PERCENT, z.AVERAGE = R - 452, R - 322, R - 242, R - 122
        z.card_y, z.bar_y, z.bar_h = TOP, 341, 1.9
    end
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
    p:number(x, TOP + 24, value, TOTAL_PX, color, w)
end

local TOTALS_H = 78            -- the totals over a table

local LEAST_PX = 15            -- how small a text of TEXT_PX can get to fit

-- Of `n` rows how many are drawn whole in `room`, `last` high the one for the rest: n, or fewer and then that one.
local function whole_rows(n, h, room, last)
    room = room + 0.01 -- a room that was a sum of parts may miss a hair of the whole
    if n * h <= room then return n end
    return math.max(0, math.floor((room - last) / h))
end

-- Summary -------------------------------------------------------------------------------------------

-- A row of the party's table: as high as FULL, down to LEAST with more than four people.
local PEOPLE_H, FULL, LEAST, MOST_PEOPLE = 288, 72, 50, 8
local BIG, SMALL = 70, 35      -- an enemy's row with a medallion and without
local TOP_H, TOP_CREST = 40, 30

-- A member's vocation after his name: smaller before it is cut, and beside a crest, which says it too, none rather than
-- a cut one.
local function vocation(p, x, y, label, room, crested)
    if room <= 60 then return end
    local px = p:px_in(label, TEXT_PX, LEAST_PX, room)
    if crested and p:width(label, px) > room then return end
    p:text(x, y + (TEXT_PX - px) * TEXT_MIDDLE, label, px, C.sand, room)
end

local function person_row(p, m, y, h)
    local z = places(p)
    local tight = (FULL - h) / (FULL - LEAST)
    local ty, crest = y + 6 - 4 * tight, math.min(54, h - 4)
    local crested = p:crest(m, z.L, y + 2, crest)
    local left = p:number(z.DEALT, ty, m.dealt, 22, C.white, 160)
    local x = p:text(z.L + 72, ty, m.name, 22, p:name_color(m), left - GAP - (z.L + 72))
    if m.job_label then vocation(p, x + GAP, ty + 3, m.job_label, left - GAP - (x + GAP), crested) end
    p:right(z.SHARE, ty + 3, m.share, TEXT_PX, C.sand)
    p:number(z.PER_SEC, ty, m.per_sec, 22, C.white, 180)
    p:number(z.TAKEN, ty, m.taken, 22, C.white, 220)
    p:number(z.R, ty, m.healed or "—", 22, m.healed and C.white or C.dim, 250)
    p:share(z.L + 72, y + 42 - 8 * tight, z.R - z.L - 72, m, m.fill)
end

local function enemy_row(p, r, y)
    local z = places(p)
    local big = r.badge ~= nil
    local px, color = big and 23 or 19, big and C.white or C.sand
    local other, ty = big and 20 or 19, y + (big and 14 or 4)
    if big then p:badge(r.badge, z.L - 6, y - 6, 70) end
    local oy = ty + (big and 2 or 0)
    p:right(z.HALF, oy, r.status, other, color)
    local left = p:right(z.HP_X, oy, r.hp, other, C.sand)
    p:counted(z.L + 72, ty, r.name, r.times, px, color, math.min(left, z.HP_X - 90) - GAP - (z.L + 72))
end

local function fallen(p, m, y)
    local z = places(p)
    p:title(z.L, z.HALF, y, i18n.t("jtab_enemies"), C.lilac, m.killed)
    y = y + 54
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
    y = y + 54
    for _, t in ipairs(m.top) do
        local left = math.min(p:number(z.R, y, t.value, 20, C.white, 240), z.R - 108)
        local crest = left - TOP_CREST
        p:crest(t, crest, y - 3, TOP_CREST)
        local room = crest - GAP - z.MID
        local ends = p:text(z.MID, y, t.label, TEXT_PX, C.sand, room * 0.6)
        local most = crest - GAP - ends - GAP
        local px = p:px_in(t.name, TEXT_PX, LEAST_PX, most)
        p:right(crest - GAP, y + (TEXT_PX - px) * TEXT_MIDDLE, t.name, px, p:name_color(t, C.sand), most)
        y = y + TOP_H
    end
end

function Tabs.summary(p, m)
    local z = places(p)
    p:text(z.L, TOP + 33, i18n.t("jparty"), PARTY_PX, C.sand)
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
    y = math.max(y, TOP + TOTALS_H + PEOPLE_H) + 12
    fallen(p, m, y)
    highlights(p, m, y)
end

-- The whole session ---------------------------------------------------------------------------------

local LEAST_LINES, REST_H = 4, 35 -- how many lines the lower blocks keep
local BLOCK_H = 54             -- a block's title and the air under it
local BIG_PX, SMALL_PX = 26, 22

-- How much lower a smaller text goes to stand on the line of a larger one.
local function on_line(px, small)
    return (px - small) * 0.78
end

local function session_totals(p, m)
    local z = places(p)
    p:text(z.L, TOP + 33, i18n.t("jparty"), PARTY_PX, C.sand)
    for _, c in ipairs({ { z.FOUGHT, "jcol_fought", m.time, SMALL_PX, C.sand, 180 },
                         { z.RATE, "jcol_per_sec", m.per_sec, TOTAL_PX, C.gold, 156 }, { z.PART, "jcol_share" },
                         { z.WITH_BOSS, "jcol_boss", m.boss or "—", BIG_PX, m.boss and C.white or C.dim, 170 },
                         { z.WITHOUT, "jcol_rest", m.rest or "—", BIG_PX, m.rest and C.white or C.dim, 210 },
                         { z.R, "jcol_total", m.dealt, SMALL_PX, C.sand, 250 } }) do
        p:right(c[1], TOP, i18n.t(c[2]), LABEL_PX, C.sand)
        if c[3] then p:number(c[1], TOP + 24 + on_line(TOTAL_PX, c[4]), c[3], c[4], c[5], c[6]) end
    end
end

local function session_row(p, m, y, h)
    local z = places(p)
    local tight = (FULL - h) / (FULL - LEAST)
    local ty, crest = y + 6 - 4 * tight, math.min(54, h - 4)
    local crested = p:crest(m, z.L, y + 2, crest)
    local left = p:number(z.FOUGHT, ty + 2, m.time, 19, C.sand, 120)
    local x = p:text(z.L + 72, ty, m.name, 22, p:name_color(m), left - GAP - (z.L + 72))
    if m.job_label then vocation(p, x + GAP, ty + 3, m.job_label, left - GAP - (x + GAP), crested) end
    p:number(z.RATE, ty, m.per_sec, 22, C.white, 156)
    p:right(z.PART, ty + 2, m.share, 19, C.sand)
    p:number(z.WITH_BOSS, ty + 1, m.boss or "—", 21, m.boss and C.white or C.dim, 170)
    p:number(z.WITHOUT, ty + 1, m.rest or "—", 21, m.rest and C.white or C.dim, 210)
    p:number(z.R, ty + 2, m.dealt, 19, C.sand, 250)
    p:share(z.L + 72, y + 42 - 8 * tight, z.R - z.L - 72, m, m.fill)
end

-- The members from y down: as many as leave the blocks under them LEAST_LINES lines, then one row for the others.
-- -> where they end
local function session_people(p, m, y)
    local z = places(p)
    local n, room = #m.people, BOTTOM - BLOCK_H - LEAST_LINES * TOP_H - 12 - y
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
    p:right(z.BOSS_TIME, y + 1, i18n.t("jcol_fought"), TEXT_PX, C.sand)
    y = y + BLOCK_H
    local shown = whole_rows(n, TOP_H, BOTTOM - y, TOP_H)
    for i = 1, math.min(n, shown + 1) do
        local b = i > shown and m.bosses_rest[i] or m.bosses[i]
        local color = i > shown and C.sand or C.white
        local left = p:number(z.BOSS_TIME, y, b.time, TEXT_PX, C.sand, 120)
        p:number(z.HALF, y, b.per_sec, 20, color, 200)
        p:counted(z.L, y, b.name, b.times, 20, color, left - GAP - z.L, C.sand)
        y = y + TOP_H
    end
end

function Tabs.session(p, m)
    session_totals(p, m)
    local y = TOP + TOTALS_H
    y = math.max(session_people(p, m, y), y + PEOPLE_H) + 12
    boss_block(p, m, y)
    highlights(p, m, y)
end

-- Enemies -------------------------------------------------------------------------------------------

local SEGMENT_GAP = 3
local PEOPLE_Y, PEOPLE_END, ATTACKS_Y = 414, 884, 895
local PERSON_H, LINE_H, AIR, LEAST_AIR = 35, 28, 22, 10
local ROOMY = 31               -- a line of the full screen's table where all of them have room so

local function list_rows(rows)
    local out = {}
    for i, r in ipairs(rows) do
        out[i] = { name = r.name, times = r.times, under = r.hp, note = r.status, badge = r.badge }
    end
    return out
end

-- The signs of the boss's bar: the place, then swords and words, the green ones first. px: the words' size, sword: the
-- signs', after: the space after the place and after each of them; smaller ones when they do not fit otherwise.
local SIGNS = {
    { px = 20, sword = 46, after_place = 46, after = 36 }, { px = 18, sword = 38, after_place = 22, after = 14 },
    { px = 16, sword = 32, after_place = 16, after = 10 },
}
local SWORD_GAP, SWORD_Y = 6, 13    -- a sword and its word; its middle from the line's top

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
        x = p:text(x + 28, y, i18n.t("signs_place_" .. s.place.kind) .. " ×" .. i18n.dec(s.place.times), 22, C.white)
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
        local middle = y + TEXT_MIDDLE * 22
        if p:has_icon(sign[1]) then
            p:icon(sign[1], x, y + SWORD_Y - z.sword / 2, z.sword, sign[2])
            x = x + z.sword + SWORD_GAP
        end
        x = p:text(x, middle - TEXT_MIDDLE * z.px, Journal.type_label(sign[1]), z.px, sign[2]) + z.after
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

local function mults_line(p, mults, x, y)
    local z = places(p)
    for i, m in ipairs(mults) do
        local from = i > 1 and x + 20 or x
        if from + p:width(m.label, TEXT_PX) + 7 + p:width(m.mult, TEXT_PX) > z.R then return end
        x = p:text(from, y, m.label, TEXT_PX, C.sand)
        x = p:text(x + 7, y, m.mult, TEXT_PX, TONES[m.tone] or C.white)
    end
end

-- Without a picture (none of this enemy, or the old look) the texts start at the card's left edge.
local function card_top(p, c)
    local z = places(p)
    local x = c.badge and p:badge(c.badge, z.medal_x, z.medal_y, z.medal) and z.B or z.A
    local left = p:right(z.R, z.card_y + 4, c.status, TEXT_PX, C.sand, (z.R - z.B) * 0.6)
    p:counted(x, z.card_y - 2, c.name, c.times, 26, C.white, left - 2 * GAP - x)
    local y = z.card_y + 48
    if c.signs then
        signs_line(p, c.signs, x, y)
        y = y + 42
    end
    if c.immune then
        immune_line(p, c.immune, x, y)
        y = y + 31
    end
    mults_line(p, c.mults, x, y)
end

-- The enemy's health by who took it; what is left of it stays dark.
local function health_bar(p, parts)
    local z = places(p)
    local x, w = z.A, z.R - z.A
    for _, part in ipairs(parts) do
        local wide = w * part.share
        local shown = math.max(1, wide - SEGMENT_GAP)
        if part.grey then
            p:bar(x, z.bar_y, shown, C.rest, 1, z.bar_h)
        else
            p:share(x, z.bar_y, shown, part, 1, z.bar_h)
        end
        x = x + wide
    end
    if z.R - x > SEGMENT_GAP then p:bar(x, z.bar_y, z.R - x, C.rest, 0, z.bar_h) end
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
    local left = cells(p, y, m, 21, C.white, C.white, p.screen and C.white)
    p:text(z.NAME_X, y, m.name, 21, p:name_color(m), left - GAP - z.NAME_X)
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

-- How many of the people are shown, the air between them, the lines each has and how high one is: the people first,
-- then the lines of the others, then the skills. The people stand closer when two lines each (a skill and "N more")
-- need it. roomy: higher lines are tried first, and the people stand closer before a line of theirs is left out.
local function plan(people, others, roomy)
    local n, skills, two = #people, 0, 0
    for _, m in ipairs(people) do
        skills, two = skills + #m.skills, two + math.min(2, #m.skills)
    end
    local function left_with(count, air, line_h)
        local room = PEOPLE_END - PEOPLE_Y - (others > 0 and others * line_h - 8 or 0)
        return room - count * (PERSON_H + air) + (others == 0 and air or 0)
    end
    local line_h, air = LINE_H, nil
    for _, try in ipairs(roomy and { { ROOMY, AIR }, { ROOMY, LEAST_AIR }, { LINE_H, AIR }, { LINE_H, LEAST_AIR } }
        or {}) do
        if air == nil and left_with(n, try[2], try[1]) >= skills * try[1] then line_h, air = try[1], try[2] end
    end
    air = air or left_with(n, AIR, line_h) >= two * line_h and AIR or LEAST_AIR
    while n > 0 and left_with(n, air, line_h) - (n < #people and line_h or 0) < 0 do n = n - 1 end
    local needs = {}
    for i = 1, n do needs[i] = #people[i].skills end
    local lines = (left_with(n, air, line_h) - (n < #people and line_h or 0)) // line_h
    return n, air, Pen.share_lines(needs, math.tointeger(lines) or 0), line_h
end

local function people_table(p, c)
    local z = places(p)
    headings(p, PEOPLE_Y - 33)
    local n, air, lines, line_h = plan(c.people, #c.others, p.screen)
    local y = PEOPLE_Y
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
    card_top(p, c)
    if c.empty then
        p:text(z.A, z.bar_y, c.empty, TEXT_PX, C.sand)
    else
        health_bar(p, c.bar)
        people_table(p, c)
    end
    if c.attacks then attacks_line(p, c.attacks) end
end

-- Skills --------------------------------------------------------------------------------------------

local SKILL_H = 50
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
    p:number(z.AVERAGE, y, r.avg, 20, C.sand, 106)
    p:number(z.R, y, r.max, 20, C.sand, 108)
    p:right(z.PERCENT, y, r.share, 20, C.sand)
    p:number(z.DAMAGE, y, r.value, 20, C.white, 116)
    local room = p:number(z.HITS, y, r.hits, 20, C.sand, 100) - GAP - z.SKILL_X
    -- the skill's name first, his gives way
    local who = r.who and math.min(p:width(r.who, 17), 110) + GAP or 0
    local x = p:text(z.SKILL_X, y, r.skill, 20, p:name_color(r), room - who)
    if r.who then p:text(x + GAP, y + 2, r.who, 17, C.sand, z.SKILL_X + room - x - GAP) end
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
    p:text(x, y, s.name, TEXT_PX, p:name_color(s, C.sand), left - GAP - x)
end

local function member(p, m, y, shown)
    local z = places(p)
    p:crest(m, z.L, y - 2, 42)
    local left = m.armor and p:right(z.ARMOR, y + 2, m.armor, TEXT_PX, C.sand) or z.ARMOR
    p:text(z.TEXT_X, y, m.name, 21, p:name_color(m), left - GAP - z.TEXT_X)
    p:number(z.LOST, y, m.taken, 21, C.white, 200)
    p:share(z.TEXT_X, y + 31, z.LOST - z.TEXT_X, m, m.taken_fill)
    if m.healed then
        p:number(z.R, y, m.healed, 21, C.white, 200)
        p:bar(z.RIGHT_HALF, y + 31, z.R - z.RIGHT_HALF, C.heal, m.healed_fill)
    end
    y = y + MEMBER_H
    sources(p, m.hurts, m.hurts_rest, shown, y, hurt)
    sources(p, m.heals, m.heals_rest, shown, y, heal)
    return y + math.min(shown, math.max(#m.hurts, #m.heals)) * SOURCE_H + MEMBER_AIR
end

function Tabs.defense(p, m)
    local z = places(p)
    p:text(z.L, TOP + 8, i18n.t("jparty"), PARTY_PX, C.sand)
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
