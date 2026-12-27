-- The models of the journal's tabs besides Enemies: the Summary, the Skills table and the Defense of a fight's
-- Snapshot, and the Summary of the whole session, ready-to-draw strings like journal.lua. Pure functions, no game and
-- no drawing; snap nil (no fight yet) gives an empty model. The Skills and the Defense take the session's sum as well
-- (session.lua: Session:total()). ctx as journal.lua's. No row shows a value of 0 (Journal.shows_zero: a blocked blow,
-- a grab), but for a member's own sums; totals and shares still count it. A party member in a row has { key, name,
-- kind, job, order, shade }.
--
--   JournalTabs.has(id, session) -> boolean   whether the page of the whole session (true) or of a fight has this tab
--     (one of Journal.TABS): the session has none of the enemies
--   JournalTabs.summary(snap|nil, ctx) -> { dealt, per_sec, taken, healed, people, killed, rows, rest, top }
--     dealt, per_sec, taken, healed: the party's totals
--     people = { a member + { job_label|nil, dealt, share, per_sec, taken, healed|nil, fill } }: by the damage dealt,
--              the most first (ties in party order); share of the party's damage, fill against the best; healed is
--              nil for one who healed nothing
--     killed = "убито 31 из 36";  rows = Journal.row of each of Journal.groups;  rest = Journal.rest
--     top    = { { label, name, value, who, kind, job, shade } }: the strongest hit and the skill with the most
--              damage (name = the skill), the most one member took from one source (name = the source), each with whose
--              it is (who = his name); then what the party's and the enemies' armor absorbed (name = "≈ 189 266",
--              value = "95%", nobody's). A line without a value is not there.
--   JournalTabs.skills(snap|nil, ctx, sel) -> { choices, sel, rows, rest }
--     choices = { { name, value } the whole party (jparty_all), then a member + { value, share } }: by the damage dealt
--     sel     = sel clamped to 1..#choices (1 when it is not a whole number)
--     rows    = { a member + { skill, who|nil, hits, value, share, avg, max, fill } }: the skills of the choice, the
--               most damage first, who = the member's name while the whole party is chosen; share of the choice's
--               damage, fill against the best
--     rest[n] = { name = "Ещё 5 навыков", value, share }, what stands for rows[n] and those after it
--   JournalTabs.defense(snap|nil, ctx) -> { armor, taken, healed, people }
--     armor = the share the party's armor absorbed ("—" when the game told none); taken, healed: the party's totals
--     people = { a member + { armor|nil, taken, taken_fill, hurts, hurts_rest, healed|nil, healed_fill, heals,
--              heals_rest } }: by the health lost, the most first (ties in party order). Both fills are on one scale,
--              the largest of all the losses and heals.
--     hurts = { { name, times|nil, value } }: what took it, the most first: enemies of one name ("Скелет", "×4"; a
--              boss of several phases is one, Fight.phases),
--              another character by name, his own damage by its source (View.own_name: Blood Pact, Self), Other
--     heals = { { name, value, healer, kind, job, shade } }: what gave him health, the most first, each source by who
--              healed: the healing spot by the game's message, a skill by its name, an item, a member's own heal by its
--              source (Lifesteal, Regeneration)
--     hurts_rest[n], heals_rest[n] = { name = "Ещё 3", value }, what stands for the n-th and those after it
--   JournalTabs.session_header(total|nil, ctx) -> what Journal.header gives of a fight: outcome = "21 бой", time =
--     "52:29" or "1:12:30", names = { "с боссами 11, остальных 10" }, fight = jsession; without a fight outcome =
--     jno_session and fight
--   JournalTabs.session(total, ctx) -> { time, per_sec, boss|nil, rest|nil, dealt, people, people_rest, bosses,
--                                        bosses_rest, top }
--     the party's: the time of all the fights, the damage a second of all, of those with a boss and of the others (nil
--     without such a fight), all the damage
--     people = { a member and vocation + { job_label|nil, time, per_sec, share, boss|nil, rest|nil, dealt, fill } }: by
--              the damage dealt, the most first; time: of the fights he was in, share: of the party's damage in them,
--              fill: his damage a second against the best one's
--     bosses = { { name, times|nil = "×4" fights, time, per_sec } }: by name, the most time first; per_sec: the party's
--     people_rest[n] = { name = "Ещё 3", dealt }, bosses_rest[n] = { name, time, per_sec }: what stands for the n-th
--              and those after it
--     top    = the first three lines of the summary's
local Fight = require("DD2DamageMeter/fight")
local Journal = require("DD2DamageMeter/journal")
local View = require("DD2DamageMeter/view")

local JournalTabs = {}

local PARTY = { player = true, pawn = true }
local JOBS = 10                           -- vocations with a name (job_1 .. job_10)
local shows_zero = Journal.shows_zero
local HEAL_SPOT = "ヒーリング"             -- part of the healing spot's attack name (game/hits.lua)
local HEAL_SPOT_MESSAGE = "job03_act_01" -- the game's name of that skill, the mage's Anodyne

local function finite(x)
    return type(x) == "number" and x == x and x ~= math.huge and x ~= -math.huge
end

-- The party members of a snapshot by order (the player, then the pawns by slot, then by key), each with the shade
-- of its vocation colour: { { key, stats, name, kind, job, order, shade } }.
local function members_of(snap, ctx)
    local list = {}
    if not snap then return list end
    for key, s in pairs(snap.actors or {}) do
        local a = s.actor
        if PARTY[a.kind] then
            list[#list + 1] = { key = key, stats = s, name = View.actor_name(a, ctx), kind = a.kind, job = a.job,
                                order = a.order, rank = a.order or (a.kind == "player" and 0 or math.huge) }
        end
    end
    table.sort(list, function(a, b)
        if a.rank ~= b.rank then return a.rank < b.rank end
        return tostring(a.key) < tostring(b.key)
    end)
    local shades = #list > 0 and View.shades(snap) or {}
    for _, m in ipairs(list) do
        m.shade = shades[tostring(m.key)]
        m.rank = nil
    end
    return list
end

-- A Stats counter as a number to sort and compare by: one that is not a finite number counts as 0.
local function counter(m, field)
    local v = tonumber(m.stats[field])
    return finite(v) and v or 0
end

-- The members (members_of) by a Stats counter, the most first; ties keep party order.
local function most_first(members, field)
    local list = {}
    for i, m in ipairs(members) do list[i] = { m = m, i = i, v = counter(m, field) } end
    table.sort(list, function(a, b)
        if a.v ~= b.v then return a.v > b.v end
        return a.i < b.i
    end)
    for i, e in ipairs(list) do list[i] = e.m end
    return list
end

-- What a row of the member says about whom it is of.
local function row_of(m, row)
    row.key, row.name, row.kind, row.job, row.order, row.shade = m.key, m.name, m.kind, m.job, m.order, m.shade
    return row
end

local function sum_of(members, field)
    local sum = 0
    for _, m in ipairs(members) do sum = sum + counter(m, field) end
    return sum
end

local function fill_of(value, top)
    return top > 0 and math.max(0, math.min(1, value / top)) or 0
end

local function share_of(value, sum, i18n)
    return i18n.pct(sum > 0 and value / sum or 0)
end

-- sel as a whole number in 1..n (1 when it is not one, or n is 0).
local function clamp(sel, n)
    local i = type(sel) == "number" and math.tointeger(sel) or 1
    return math.max(1, math.min(i, n))
end

local function groups_of(m, ctx)
    return View.skill_groups(m.stats.skills or {}, ctx)
end

-- The snapshot's detail (ledger.lua), nil without one.
local function detail_of(snap)
    local d = snap and snap.detail
    return type(d) == "table" and d or nil
end

-- A detail field that is not a table (a damaged history) read as an empty one.
local function table_or_empty(t)
    return type(t) == "table" and t or {}
end

-- rest[n] = what stands for list[n] and those after it, by the sums of their `value`.
local function rest_of(list, name_of)
    local rest, sum = {}, 0
    for n = #list, 1, -1 do
        sum = sum + list[n].value
        rest[n] = name_of(#list - n + 1, sum)
    end
    return rest
end

local function by_value(a, b)
    if a.value ~= b.value then return a.value > b.value end
    if a.name ~= b.name then return a.name < b.name end
    return a.id < b.id
end

-- What took a party member's health, by whom it is blamed on: the enemies of one name (counted, whatever their kinds),
-- another character, his own damage by its source (View.own_name), or Other (no attacker, or one the snapshot does not
-- know): { { id, name, times|nil, value: number } }, the most first.
local function hurts_of(snap, m, ctx)
    local i18n, by, list = ctx.i18n, {}, {}
    local phases, met = Fight.phases(snap), {}
    for from, amount in pairs(m.stats.taken_from or {}) do
        local akey = phases[from] or from
        local own = View.own_name(akey, i18n)
        local s = not own and akey ~= "other" and snap.actors[akey] or nil
        local actor = s and s.actor
        local enemy = actor ~= nil and actor.kind == "enemy"
        local name = own or (actor and View.actor_name(actor, ctx)) or i18n.t("other")
        local id = (own and "s:" .. akey) or (enemy and "e:" .. name) or (actor and "a:" .. tostring(akey)) or "other"
        local g = by[id]
        if not g then
            g = { id = id, value = 0, enemies = 0, name = name }
            by[id] = g
            list[#list + 1] = g
        end
        g.value = g.value + amount
        -- only those that took health, each once; in a session's sum one key stands for all of a kind (session.lua)
        if enemy and amount > 0 and not met[akey] then
            met[akey] = true
            g.enemies = g.enemies + (m.stats.taken_by and m.stats.taken_by[akey] or 1)
        end
    end
    local shown = {}
    for _, g in ipairs(list) do
        if g.enemies > 1 then g.times = "×" .. i18n.num(g.enemies) end
        if not shows_zero(g.value) then shown[#shown + 1] = g end
    end
    table.sort(shown, by_value)
    return shown
end

-- A heal's source by name: an item by the game's text, the healing spot by the game's message, any other skill (or
-- the spot without its message) and an item the game did not name by the mod's word, never by an internal attack
-- name; a skill by its id as skills are named (Argent Tonic); a member's own heal by its source (View.own_name);
-- anything else Other.
local function source_name(source, ctx)
    local i18n = ctx.i18n
    if type(source) ~= "string" then return i18n.t("other") end
    local own = View.own_name(source, i18n)
    if own then return own end
    local skill_id = source:match("^skill_id:(.+)$")
    if skill_id then return ctx.names:skill({ id = skill_id }) end
    local id = source:match("^item:(.*)$")
    if id then
        if id == "" or id == "?" then return i18n.t("item") end
        return ctx.names:item(tonumber(id) or id)
    end
    local name = source:match("^skill:(.*)$")
    if name then
        return name:find(HEAL_SPOT, 1, true) and ctx.names:message(HEAL_SPOT_MESSAGE) or i18n.t("skill")
    end
    return i18n.t("other")
end

-- What gave a party member health, by its source and who healed (the healing spot and its larger form are one):
-- { { id, name, value: number, who } }, the most first.
local function heals_of(snap, m, ctx, cache)
    local d = detail_of(snap)
    local by, list = {}, {}
    for healer, by_target in pairs(table_or_empty(d and d.heals)) do
        for source, cell in pairs(table_or_empty(table_or_empty(by_target)[m.key])) do
            local amount = type(cell) == "table" and tonumber(cell.amount)
            if finite(amount) then
                local name = source_name(source, ctx)
                local id = tostring(healer) .. "\0" .. name
                local r = by[id]
                if not r then
                    r = { id = id, name = name, value = 0,
                          who = Journal.who_of(snap, healer ~= "other" and healer or nil, ctx, cache) }
                    by[id] = r
                    list[#list + 1] = r
                end
                r.value = r.value + amount
            end
        end
    end
    local shown = {}
    for _, r in ipairs(list) do
        if not shows_zero(r.value) then shown[#shown + 1] = r end
    end
    table.sort(shown, by_value)
    return shown
end

-- The share a defence step took off; nil when the game told of none.
local function cut_of(before, after, i18n)
    if not (finite(before) and finite(after) and before > 0) then return nil end
    return i18n.pct((before - after) / before)
end

function JournalTabs.has(id, session)
    if session and id == "enemies" then return false end
    for _, tab in ipairs(Journal.TABS) do
        if tab == id then return true end
    end
    return false
end

-- The Summary -------------------------------------------------------------------------------------------------------

local function job_label(m, i18n)
    local job = type(m.job) == "number" and math.tointeger(m.job) or nil
    if job == nil or job < 1 or job > JOBS then return nil end
    return i18n.t("job_" .. job)
end

-- The best numbers, each with whose it is.
local function best_of(snap, members, ctx)
    local i18n, top = ctx.i18n, {}
    local hit, skill, hurt
    for _, m in ipairs(members) do
        for _, g in ipairs(groups_of(m, ctx)) do
            if hit == nil or g.max > hit.value then hit = { m = m, ref = g.ref, value = g.max } end
            if skill == nil or g.value > skill.value then skill = { m = m, ref = g.ref, value = g.value } end
        end
        local h = hurts_of(snap, m, ctx)[1]
        if h and (hurt == nil or h.value > hurt.value) then
            hurt = { m = m, name = h.name, times = h.times, value = h.value }
        end
    end
    local function add(label, best)
        if best == nil or shows_zero(best.value) then return end
        local name = best.name or ctx.names:skill(best.ref)
        if best.times then name = name .. " " .. best.times end
        top[#top + 1] = { label = i18n.t(label), name = name, value = i18n.num(best.value), who = best.m.name,
                          kind = best.m.kind, job = best.m.job, shade = best.m.shade }
    end
    add("jtop_hit", hit)
    add("jtop_skill", skill)
    add("jtop_taken", hurt)
    return top
end

-- With what the armor absorbed.
local function top_of(snap, members, ctx)
    local i18n, top = ctx.i18n, best_of(snap, members, ctx)
    local function add_cut(label, field)
        local before, after = sum_of(members, field .. "_before"), sum_of(members, field .. "_after")
        local share = cut_of(before, after, i18n)
        if share then
            top[#top + 1] = { label = i18n.t(label), name = "≈ " .. i18n.num(sum_of(members, field .. "_saved")),
                              value = share }
        end
    end
    add_cut("jtop_armor", "armor")
    add_cut("jtop_defence", "enemy_def")
    return top
end

function JournalTabs.summary(snap, ctx)
    local i18n = ctx.i18n
    local members = most_first(members_of(snap, ctx), "dealt")
    local dealt, duration = sum_of(members, "dealt"), math.max(1, snap and snap.duration or 0)
    local best = members[1] and counter(members[1], "dealt") or 0
    local people = {}
    for i, m in ipairs(members) do
        local v, healed = counter(m, "dealt"), counter(m, "heal_done")
        people[i] = row_of(m, {
            job_label = job_label(m, i18n), dealt = i18n.num(v), share = share_of(v, dealt, i18n),
            per_sec = i18n.num(v / duration), taken = i18n.num(counter(m, "taken")),
            healed = not shows_zero(healed) and i18n.num(healed) or nil, fill = fill_of(v, best),
        })
    end
    local groups, rows, killed, count = snap and Journal.groups(snap, ctx) or {}, {}, 0, 0
    for i, g in ipairs(groups) do
        rows[i] = Journal.row(g, ctx)
        killed, count = killed + g.killed, count + #g.members
    end
    return {
        dealt = i18n.num(dealt), per_sec = i18n.num(dealt / duration), taken = i18n.num(sum_of(members, "taken")),
        healed = i18n.num(sum_of(members, "heal_done")), people = people,
        killed = i18n.t("jkilled_count", killed, count),
        rows = rows, rest = Journal.rest(groups, ctx), top = snap and top_of(snap, members, ctx) or {},
    }
end

-- The whole session -------------------------------------------------------------------------------------------------

-- The damage a second of a sum { time, dealt }; nil without any time.
local function rate(p, i18n)
    return p.time > 0 and i18n.num(p.dealt / p.time) or nil
end

function JournalTabs.session_header(total, ctx)
    local i18n = ctx.i18n
    if total == nil then return { outcome = i18n.t("jno_session"), fight = i18n.t("jsession") } end
    local s = total.session
    return { outcome = i18n.tn("jfights", s.fights), time = i18n.long_time(s.time), fight = i18n.t("jsession"),
             names = { i18n.t("jfights_kinds", i18n.num(s.boss.fights), i18n.num(s.rest.fights)) } }
end

-- The session's bosses, those of one name together (the game has a kind of its own for some of them), the most time
-- first.
local function bosses_of(total, ctx)
    local by, list = {}, {}
    for _, b in pairs(total.session.bosses) do
        local name = View.actor_name(b.actor, ctx)
        local r = by[name]
        if r == nil then
            r = { name = name, fights = 0, time = 0, dealt = 0 }
            by[name], list[#list + 1] = r, r
        end
        r.fights, r.time, r.dealt = r.fights + b.fights, r.time + b.time, r.dealt + b.dealt
    end
    table.sort(list, function(a, b)
        if a.time ~= b.time then return a.time > b.time end
        return a.name < b.name
    end)
    return list
end

function JournalTabs.session(total, ctx)
    local i18n, all = ctx.i18n, total.session
    local members = most_first(members_of(total, ctx), "dealt")
    local people, people_rest, best, sum = {}, {}, 0, 0
    for _, m in ipairs(members) do best = math.max(best, counter(m, "dealt") / m.stats.session.time) end
    for i, m in ipairs(members) do
        local v, s = counter(m, "dealt"), m.stats.session
        people[i] = row_of(m, {
            job_label = job_label(m, i18n), time = i18n.long_time(s.time), per_sec = i18n.num(v / s.time),
            share = share_of(v, s.party, i18n), boss = rate(s.boss, i18n), rest = rate(s.rest, i18n),
            dealt = i18n.num(v), fill = fill_of(v / s.time, best),
        })
    end
    for n = #members, 1, -1 do
        sum = sum + counter(members[n], "dealt")
        people_rest[n] = { name = i18n.t("jmore", #members - n + 1), dealt = i18n.num(sum) }
    end
    local bosses, bosses_rest, some = {}, {}, { time = 0, dealt = 0 }
    local list = bosses_of(total, ctx)
    for i, b in ipairs(list) do
        bosses[i] = { name = b.name, times = View.times(b.fights, i18n), time = i18n.long_time(b.time),
                      per_sec = rate(b, i18n) }
    end
    for n = #list, 1, -1 do
        some.time, some.dealt = some.time + list[n].time, some.dealt + list[n].dealt
        bosses_rest[n] = { name = i18n.t("jmore", #list - n + 1), time = i18n.long_time(some.time),
                           per_sec = rate(some, i18n) }
    end
    return {
        time = i18n.long_time(all.time), per_sec = rate(all, i18n), boss = rate(all.boss, i18n),
        rest = rate(all.rest, i18n), dealt = i18n.num(all.dealt), people = people, people_rest = people_rest,
        bosses = bosses, bosses_rest = bosses_rest, top = best_of(total, members, ctx),
    }
end

-- The Skills --------------------------------------------------------------------------------------------------------

function JournalTabs.skills(snap, ctx, sel)
    local i18n = ctx.i18n
    local members = most_first(members_of(snap, ctx), "dealt")
    local dealt = sum_of(members, "dealt")
    local choices = { { name = i18n.t("jparty_all"), value = i18n.num(dealt) } }
    for _, m in ipairs(members) do
        local v = counter(m, "dealt")
        choices[#choices + 1] = row_of(m, { value = i18n.num(v), share = share_of(v, dealt, i18n) })
    end
    local i = clamp(sel, #choices)
    -- the (member, skill) pairs of the choice, the most damage first; ties keep the choices' order, then the skills'
    local list, total = {}, 0
    for _, m in ipairs(i == 1 and members or { members[i - 1] }) do
        for _, g in ipairs(groups_of(m, ctx)) do
            total = total + g.value
            if not shows_zero(g.value) then list[#list + 1] = { m = m, g = g, n = #list + 1, value = g.value } end
        end
    end
    table.sort(list, function(a, b)
        if a.value ~= b.value then return a.value > b.value end
        return a.n < b.n
    end)
    local best = list[1] and list[1].value or 0
    local rows = {}
    for n, e in ipairs(list) do
        local m, g = e.m, e.g
        rows[n] = row_of(m, {
            skill = ctx.names:skill(g.ref), who = i == 1 and m.name or nil, hits = i18n.num(g.hits),
            value = i18n.num(g.value), share = share_of(g.value, total, i18n),
            avg = i18n.num(g.hits > 0 and g.value / g.hits or 0), max = i18n.num(g.max), fill = fill_of(g.value, best),
        })
    end
    local rest = rest_of(list, function(n, sum)
        return { name = i18n.tn("jmore_skills", n), value = i18n.num(sum), share = share_of(sum, total, i18n) }
    end)
    return { choices = choices, sel = i, rows = rows, rest = rest }
end

-- The Defense -------------------------------------------------------------------------------------------------------

function JournalTabs.defense(snap, ctx)
    local i18n = ctx.i18n
    local members, cache = most_first(members_of(snap, ctx), "taken"), {}
    local top = 0
    for _, m in ipairs(members) do top = math.max(top, counter(m, "taken"), counter(m, "heal_received")) end
    local function more(n, sum) return { name = i18n.t("jmore", n), value = i18n.num(sum) } end
    local people = {}
    for i, m in ipairs(members) do
        local taken, healed = counter(m, "taken"), counter(m, "heal_received")
        local p = row_of(m, {
            armor = cut_of(m.stats.armor_before, m.stats.armor_after, i18n), taken = i18n.num(taken),
            taken_fill = fill_of(taken, top), healed = not shows_zero(healed) and i18n.num(healed) or nil,
            healed_fill = fill_of(healed, top), hurts = {}, heals = {},
        })
        local hurts, heals = hurts_of(snap, m, ctx), heals_of(snap, m, ctx, cache)
        for n, h in ipairs(hurts) do p.hurts[n] = { name = h.name, times = h.times, value = i18n.num(h.value) } end
        for n, h in ipairs(heals) do
            p.heals[n] = { name = h.name, value = i18n.num(h.value), healer = h.who.name, kind = h.who.kind,
                           job = h.who.job, shade = h.who.shade }
        end
        p.hurts_rest, p.heals_rest = rest_of(hurts, more), rest_of(heals, more)
        people[i] = p
    end
    return {
        armor = cut_of(sum_of(members, "armor_before"), sum_of(members, "armor_after"), i18n) or "—",
        taken = i18n.num(sum_of(members, "taken")), healed = i18n.num(sum_of(members, "heal_received")),
        people = people,
    }
end

return JournalTabs
