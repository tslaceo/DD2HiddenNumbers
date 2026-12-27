-- Display models: a Snapshot turned into rows of ready-to-draw strings for the live window,
-- the post-fight summary and the per-character details. Pure functions, no game and no
-- drawing; the window only lays the rows out.
-- ctx = { names = Names, i18n = i18n }; both are passed in so texts and names can be stubbed.
-- show = the player's switches (nil: everything): a block whose key is false is not built (nil in the model), and
-- `allies` / `other` = false leave the ally rows / the Other rows (Other, "Falls and Environment") out of the blocks
-- that have them. An Other row is there only when it has at least a hundredth of what the party did in that block, or
-- the party did nothing; one the live window has stays until it is below 0.8 %, or it would come and go with the hits.
--   View.live:    damage, taken, heal, allies, other
--   View.summary: enemies, damage, allies, other, heal, armor
-- The summary's title: "Victory" when the fight's biggest enemy was killed (Fight.victory), else "Fight Over". Each of
-- its lines has its facts apart, for the window to put in columns: enemies = View.enemies_row of each, armor = { label,
-- value = "≈ 1 032", share = "88%" }.
-- The live window's header = { title, time, key, hp_text }: key is the actor key of the enemy it is about (nil without
-- one), hp_text that enemy's View.header_hp. That is the biggest enemy alive, or the biggest once none is. Of several
-- alive and as big it is the one the game's boss bar is on (`boss`, its key; nil while not known): for a boss's second
-- phase the game can put another character there, with the same full HP, and never kill the first. Without that one it
-- is the one the header was about before, as it would jump from one to another with the hits. What there was before is
-- told by `shown`, the fight's model that View.live gave the last time. Once the boss of the bar is killed, the one his
-- first phase left alive is passed over (left_behind).
--   View.header_hp(e, i18n) -> "31 200 / 80 000" | nil   a snapshot's (or the fight's) enemy entry { max_hp, hp,
--     killed }: its HP left (0 once killed, its full HP while not known) / its full HP; nil without a full HP
--     (main/bars_frame.lua puts the HP its HP numbers read into the header between two builds of the live window)
-- Shared with the journal (journal.lua):
--   View.actor_name(actor, ctx) -> string
--   View.own_name(key, i18n) -> string | nil   the name of a member's own source ("self:blood_pact", "self:self",
--     "self:lifesteal", "self:regen": Fight's taken_from and heal source keys), nil for any other key
--   View.health(entry) -> left, full   an enemy entry's { max_hp, hp, killed }: the health it has left (0 once killed,
--     all of it while not known) and its full health (0 unknown)
--   View.enemies_row(some, ctx) -> { name, times = "×23"|nil, hp, status, killed }   a line about some of the fight's
--     enemies: some = { n = how many, killed = how many of them, lo, hi = their smallest and largest full HP (0
--     unknown), first = one of them when they look the same, nil for enemies of any, left = the health a single
--     living one has left (nil: not told) }
--       name: that one's, or "Ещё 4";  hp: "8 000", "до 22 400" when they are shown to differ, "" unknown;  status:
--       "убит", "жив, 21 982", or "жив" without `left`; of several "20 из 23", "живы" while none of them is killed;
--       killed: whether all of them were
--   View.times(n, i18n) -> "×23" | nil   nil for one
--   View.shades(snap) -> table<tostring(actor key), integer>   which member of its vocation each party member is
--   View.look(entry, ctx) -> text   what a line shows of an enemy (an entry of View.enemies) by itself, its name and
--     its full health: those with the same are one line, for nobody could tell them apart
--   View.alike(entries, look) -> { { entry } }   the entries with the same look(entry) together, in the place of the
--     first of them
--   View.enemies(snap) -> { { key, actor, max_hp, hp, killed, taken, last_hit } }   the fight's enemies in the order
--     every list of them keeps, a row of several where its first one stands: by full HP, the largest first and an
--     unknown one (0) last, then the one the party's side hit last, then the one that took the most damage. last_hit =
--     0 for never (or not kept)
--   View.foes(snap) -> the same list for whatever names or counts the enemies: a boss of several phases is one of them
--     (Fight.phases), the one killed, his entry with phases = { the keys of the characters he was before }. What was
--     done to those and by them is his too. The live window's header has a rule of its own (left_behind)
--   View.skill_groups(skills, ctx) -> { { key, ref, hits, value, max, perfect, before, after, types } }
--     skill entries (raw key -> { ref, hits, total, max[, before, after, types] }) merged into skills, best first
local Fight = require("DD2DamageMeter/fight")

local View = {}

local PARTY = { player = true, pawn = true }
local ALLY = { ally = true }

-- Whether `show` leaves `key` on: it does unless `show` is a table that has false there.
local function wanted(show, key)
    return type(show) ~= "table" or show[key] ~= false
end

local function finite(x)
    return type(x) == "number" and x == x and x ~= math.huge and x ~= -math.huge
end

-- Seconds a fight has lasted. The snapshot already knows it; `now` only covers a snapshot
-- that carries no duration.
local function duration_of(snap, now)
    return snap.duration or math.max(0, (snap.t1 or now or snap.t0) - snap.t0)
end

local function per_second(value, duration)
    return value / math.max(1, duration)
end

-- Best first: larger value, then player before pawns (by slot), then key.
local function sort_entries(list)
    table.sort(list, function(a, b)
        if a.value ~= b.value then return a.value > b.value end
        local oa, ob = a.order or 0, b.order or 0
        if oa ~= ob then return oa < ob end
        return a.key < b.key
    end)
end

local function fill_of(value, top)
    return top > 0 and math.min(1, value / top) or 0
end

-- The fight's pseudo-actors (fight.lua) by key: unattributed damage and healing, the enemies' own damage.
local PSEUDO = { other = "other", env = "env" }

-- The Arisen and the pawns, in the party or not, by their base id: their names are no texts of the game.
local NAMED_BY_PLAYERS = "^ch[01]"

-- Enemies are named by the game's text for their kind, the pseudo-actors by their texts ("Other", "Falls and
-- environment"), townsfolk and guards by the game's name for them, all in its language of now; the Arisen, the pawns and
-- whoever the game does not name now keep the name the actor was given.
local function actor_name(actor, ctx)
    local pseudo = PSEUDO[actor.key]
    if pseudo then return ctx.i18n.t(pseudo) end
    if actor.kind == "enemy" then return ctx.names:enemy(actor.base_id or actor.key, nil, actor) end
    local own = PARTY[actor.kind] or actor.chara_id == nil or tostring(actor.base_id):find(NAMED_BY_PLAYERS)
    return not own and ctx.names:character(actor.chara_id) or actor.name or actor.key
end
View.actor_name = actor_name

-- A member's own damage and heals by source.
local OWN = { blood_pact = "own_blood_pact", self = "own_self", lifesteal = "own_lifesteal", regen = "own_regen" }

function View.own_name(key, i18n)
    local source = type(key) == "string" and key:match("^self:(.+)$")
    local text = source and OWN[source]
    return text and i18n.t(text) or nil
end

-- Which member of their vocation each party member of the fight is (1, 2, 3 by party order: the player, then the
-- pawns by slot), by actor key; the vocations not known count as one. Every party member of the snapshot counts,
-- with a row or not, so a character's shade does not change when another starts hitting.
local function shades(snap)
    local list = {}
    for key, s in pairs(snap.actors) do
        local a = s.actor
        if PARTY[a.kind] then
            local order = a.order or (a.kind == "player" and 0 or math.huge)
            list[#list + 1] = { key = tostring(key), order = order, job = a.job or "?" }
        end
    end
    table.sort(list, function(a, b)
        if a.order ~= b.order then return a.order < b.order end
        return a.key < b.key
    end)
    local ranks, count = {}, {}
    for _, e in ipairs(list) do
        count[e.job] = (count[e.job] or 0) + 1
        ranks[e.key] = count[e.job]
    end
    return ranks
end
View.shades = shades

-- Characters of the given kinds ranked by the Stats counter `field`. A character is listed
-- when that counter or the counter `also` is above zero (a striker whose blows were all
-- absorbed still has a row), best first.
local function ranked(snap, kinds, field, also)
    local list, shade = {}, nil
    for key, s in pairs(snap.actors) do
        if kinds[s.actor.kind] and (s[field] > 0 or (also and s[also] > 0)) then
            shade = shade or shades(snap)
            list[#list + 1] = { key = key, order = s.actor.order, stats = s, value = s[field], shade = shade[tostring(key)] }
        end
    end
    sort_entries(list)
    return list
end

local function total_of(list)
    local sum = 0
    for _, e in ipairs(list) do sum = sum + e.value end
    return sum
end

-- A pseudo-actor of the fight (`key`: "other" for damage and healing nobody can be blamed for; "env" for
-- the enemies' own damage) as a list entry for the Stats counter `field`; nil when it has nothing there. Looked up by
-- its key: an object also has the kind "other".
local function pseudo_entry(snap, key, field)
    local s = snap.actors[key]
    if s and s.actor.key == key and (s[field] or 0) > 0 then
        return { key = key, stats = s, value = s[field] }
    end
    return nil
end

-- Whether the block of a model (nil for none) has a row of that actor.
local function has_row(block, key)
    if block == nil then return false end
    for _, row in ipairs(block.rows) do
        if row.key == key then return true end
    end
    return false
end

-- The entry of a pseudo-actor (pseudo_entry) when it is worth a row beside a party that did `total`: at least a
-- hundredth of that, or 1/125 when the block had its row before (`shown`: that block of the live window's last model,
-- nil for none); anything while the party did nothing.
local function worth_a_row(entry, total, shown)
    if entry == nil then return nil end
    return entry.value >= total / (has_row(shown, entry.key) and 125 or 100) and entry or nil
end

-- One row of a character list: `total` (when given) adds a share, `duration` a per-second value.
-- `order` is the pawn's roster slot (nil for the player and allies), `job` the party member's vocation (nil when
-- unknown) and `shade` which member of that vocation it is (see shades); the window colours by them.
local function character_row(e, name, ctx, top, total, duration)
    local i18n = ctx.i18n
    local row = {
        key = e.key, name = name, kind = e.stats.actor.kind, order = e.stats.actor.order, job = e.stats.actor.job,
        shade = e.shade,
        value = i18n.num(e.value), fill = fill_of(e.value, top),
    }
    if duration then row.per_sec = i18n.num(per_second(e.value, duration)) .. i18n.t("per_sec") end
    if total then row.share = i18n.pct(total > 0 and e.value / total or 0) end
    return row
end

-- Damage rows of the party (with shares; none when the damage block is off) and the grey rows (outside totals and
-- shares): the allies, then the enemies' own damage ("Falls and Environment"), then Other, each unless `show` leaves
-- it out (the last two both follow `other`) or, of these two, there is next to nothing of it (worth_a_row, `shown`).
local function damage_rows(snap, ctx, duration, show, shown)
    local party = ranked(snap, PARTY, "dealt", "hits")
    local total = total_of(party)
    local grey = wanted(show, "allies") and ranked(snap, ALLY, "dealt", "hits") or {}
    if wanted(show, "other") then
        grey[#grey + 1] = worth_a_row(pseudo_entry(snap, "env", "dealt"), total, shown)
        grey[#grey + 1] = worth_a_row(pseudo_entry(snap, "other", "dealt"), total, shown)
    end
    local top = party[1] and party[1].value or 0
    -- grey rows are measured against the party's best; with no party damage, against the biggest of their own
    local grey_top = top
    if top <= 0 then
        for _, e in ipairs(grey) do grey_top = math.max(grey_top, e.value) end
    end
    local party_rows, grey_rows = {}, {}
    for _, e in ipairs(wanted(show, "damage") and party or {}) do
        party_rows[#party_rows + 1] = character_row(e, actor_name(e.stats.actor, ctx), ctx, top, total, duration)
    end
    for _, e in ipairs(grey) do
        grey_rows[#grey_rows + 1] = character_row(e, actor_name(e.stats.actor, ctx), ctx, grey_top, nil, duration)
    end
    return party_rows, grey_rows, total
end

-- "Guts (potion)" for a healer whose healing came only from items, his own heals (lifesteal, regeneration) left aside;
-- the plain name otherwise.
local function heal_name(s, ctx)
    local name = actor_name(s.actor, ctx)
    local items = {}
    for source, amount in pairs(s.heal_sources) do
        if amount > 0 and source:sub(1, 5) ~= "self:" then
            local id = source:match("^item:(.*)$")
            if not id then return name end
            items[#items + 1] = { source = source, id = tonumber(id) or id, amount = amount }
        end
    end
    if #items == 0 then return name end
    table.sort(items, function(a, b)
        if a.amount ~= b.amount then return a.amount > b.amount end
        return a.source < b.source
    end)
    local labels = {}
    for _, item in ipairs(items) do
        labels[#labels + 1] = item.id == "?" and ctx.i18n.t("item") or ctx.names:item(item.id)
    end
    return string.format("%s (%s)", name, table.concat(labels, ", "))
end

-- Party healing rows (with shares), then the grey Other row (no share, outside the total) unless `show` leaves it out
-- or there is next to nothing of it (worth_a_row, `shown`).
local function heal_rows(snap, ctx, duration, show, shown)
    local list = ranked(snap, PARTY, "heal_done")
    local top = list[1] and list[1].value or 0
    local total = total_of(list)
    local other = wanted(show, "other") and worth_a_row(pseudo_entry(snap, "other", "heal_done"), total, shown) or nil
    local rows = {}
    for _, e in ipairs(list) do
        rows[#rows + 1] = character_row(e, heal_name(e.stats, ctx), ctx, top, total, duration)
    end
    if other then
        rows[#rows + 1] = character_row(other, actor_name(other.stats.actor, ctx), ctx, top > 0 and top or other.value,
            nil, duration)
    end
    return rows, total
end

-- What each party member took, with shares: whoever and whatever it came from, his own damage too.
local function taken_rows(snap, ctx, duration)
    local list = ranked(snap, PARTY, "taken")
    local top, total = list[1] and list[1].value or 0, total_of(list)
    local rows = {}
    for i, e in ipairs(list) do
        rows[i] = character_row(e, actor_name(e.stats.actor, ctx), ctx, top, total, duration)
    end
    return rows, total
end

-- When the party's side last hit an enemy entry (Fight's last_hit); 0 for never, or for an entry kept without it.
local function last_hit(e)
    local t = e.last_hit
    if type(t) == "number" and t == t then return t end
    return 0
end

-- An enemy that only hit the party has no HP yet: its full HP is shown.
function View.enemies(snap)
    local list = {}
    for key, e in pairs(snap.enemies or {}) do
        local s = snap.actors and snap.actors[key]
        local max_hp = finite(e.max_hp) and e.max_hp > 0 and e.max_hp or 0
        list[#list + 1] = {
            key = key, actor = e.actor, max_hp = max_hp, hp = e.hp or max_hp,
            killed = e.killed, taken = s and s.taken or 0, last_hit = last_hit(e),
        }
    end
    table.sort(list, function(a, b)
        if a.max_hp ~= b.max_hp then return a.max_hp > b.max_hp end
        if a.last_hit ~= b.last_hit then return a.last_hit > b.last_hit end
        if a.taken ~= b.taken then return a.taken > b.taken end
        return a.key < b.key
    end)
    return list
end

function View.foes(snap)
    local list, phases = View.enemies(snap), Fight.phases(snap)
    if next(phases) == nil then return list end
    local foes, by_key = {}, {}
    for _, e in ipairs(list) do
        by_key[e.key] = e
        if phases[e.key] == nil then foes[#foes + 1] = e end
    end
    for _, e in ipairs(list) do
        local boss = by_key[phases[e.key]]
        if boss ~= nil then
            boss.phases = boss.phases or {}
            boss.phases[#boss.phases + 1] = e.key
        end
    end
    return foes
end

-- "31 200 / 80 000": an enemy entry's HP left (0 once killed, its full HP while not known) and full HP; nil without a
-- full HP.
local function header_hp(e, i18n)
    local max_hp = e.max_hp or 0
    if max_hp <= 0 then return nil end
    return i18n.num(e.killed and 0 or e.hp or max_hp) .. " / " .. i18n.num(max_hp)
end
View.header_hp = header_hp

-- Whether the living enemy `e` may be only what the boss the bar was last on, now killed (`boss`, an entry of
-- View.enemies; nil without one), left behind as he took its place: of his kind and full HP, and the party's side hit
-- him last. Of two real bosses the other one is so until it is hit again or the bar is on it. A hit on both in one
-- frame counts as on the killed one last, or the HP of a phase long over could come back. Without a CharaID or the
-- time of a hit nothing is known: no.
local function left_behind(e, boss)
    local id = e.actor.chara_id
    return boss ~= nil and id ~= nil and boss.actor.chara_id == id and boss.max_hp == e.max_hp
        and e.last_hit > 0 and boss.last_hit >= e.last_hit
end

local function header_enemy(snap, shown, boss)
    local list = View.enemies(snap)
    local main, kept, dead, dead_boss
    for _, e in ipairs(list) do
        if e.killed then
            dead = dead or e
            if e.key == boss then dead_boss = e end
        end
    end
    for _, e in ipairs(list) do
        if not e.killed and not left_behind(e, dead_boss) then
            main = main or e
            if e.max_hp == main.max_hp then
                if e.key == boss then return e end
                if e.key == shown then kept = e end
            end
        end
    end
    return kept or main or dead
end

local function header_model(snap, duration, ctx, shown, boss)
    local i18n = ctx.i18n
    local main = header_enemy(snap, shown, boss)
    local header = { title = "", time = i18n.time(duration) }
    if main then
        header.title, header.key = actor_name(main.actor, ctx), main.key
        header.hp_text = header_hp(main, i18n)
    end
    return header
end

function View.times(n, i18n)
    return n > 1 and "×" .. i18n.num(n) or nil
end

function View.health(e)
    local full = finite(e.max_hp) and e.max_hp or 0
    if e.killed then return 0, full end
    return finite(e.hp) and e.hp or full, full
end

-- What became of the enemies of a line.
local function status_of(some, i18n)
    if some.first == nil then return i18n.t("jof", some.killed, some.n) end
    if some.n > 1 then
        return some.killed > 0 and i18n.t("jof", some.killed, some.n) or i18n.t("jalive_all")
    end
    if some.killed > 0 then return i18n.t("killed") end
    return some.left and i18n.t("jalive_left", i18n.num(some.left)) or i18n.t("jalive")
end

function View.enemies_row(some, ctx)
    local i18n = ctx.i18n
    local hp = some.hi > 0 and i18n.num(some.hi) or ""
    if hp ~= "" and i18n.num(some.lo) ~= hp then hp = i18n.t("jupto", hp) end
    return {
        name = some.first and actor_name(some.first.actor, ctx) or i18n.t("jmore", some.n),
        times = some.first and View.times(some.n, i18n) or nil,
        hp = hp, status = status_of(some, i18n), killed = some.killed == some.n,
    }
end

-- The line of a list of enemy entries: of those that look the same, or (`any`) of what is left over.
local function row_of(list, ctx, any)
    local some = { n = #list, killed = 0, lo = math.huge, hi = 0, first = not any and list[1] or nil }
    for _, e in ipairs(list) do
        some.lo, some.hi = math.min(some.lo, e.max_hp), math.max(some.hi, e.max_hp)
        if e.killed then some.killed = some.killed + 1 end
    end
    if #list == 1 and some.killed == 0 then
        local left, full = View.health(list[1])
        if full > 0 then some.left = left end
    end
    return View.enemies_row(some, ctx)
end

function View.look(e, ctx)
    return actor_name(e.actor, ctx) .. "\0" .. ctx.i18n.num(e.max_hp)
end

function View.alike(entries, look)
    local by_look, groups = {}, {}
    for _, e in ipairs(entries) do
        local how = look(e)
        local group = by_look[how]
        if not group then
            group = {}
            by_look[how] = group
            groups[#groups + 1] = group
        end
        group[#group + 1] = e
    end
    return groups
end

local MAX_ROWS = 4 -- of enemies that look the same, before the row of the others

-- A row for those that look the same, in the order of View.enemies, as in the journal's summary; then everything left
-- over counted in one row; a lone leftover enemy is named instead.
local function enemy_rows(snap, ctx)
    local rows, rest = {}, {}
    for i, group in ipairs(View.alike(View.foes(snap), function(e) return View.look(e, ctx) end)) do
        if i <= MAX_ROWS then
            rows[i] = row_of(group, ctx)
        else
            for _, e in ipairs(group) do rest[#rest + 1] = e end
        end
    end
    if #rest > 0 then rows[#rows + 1] = row_of(rest, ctx, #rest > 1) end
    return rows
end

-- The line of a defence step: the HP it saved (recomputed, hence the ≈) and the share it took off (before > 0).
local function armor_row(label, before, after, saved, i18n)
    return { label = label, value = "≈ " .. i18n.num(saved), share = i18n.pct((before - after) / before) }
end

-- One row per side that the game reported numbers for; none when it reported nothing.
local function armor_rows(snap, ctx)
    local i18n = ctx.i18n
    local def_before, def_after, def_saved = 0, 0, 0
    local arm_before, arm_after, arm_saved = 0, 0, 0
    for _, s in pairs(snap.actors) do
        if PARTY[s.actor.kind] then
            def_before, def_after, def_saved =
                def_before + s.enemy_def_before, def_after + s.enemy_def_after, def_saved + s.enemy_def_saved
            arm_before, arm_after, arm_saved =
                arm_before + s.armor_before, arm_after + s.armor_after, arm_saved + s.armor_saved
        end
    end
    local rows = {}
    if def_before > 0 then
        rows[#rows + 1] = armor_row(i18n.t("absorbed_enemies"), def_before, def_after, def_saved, i18n)
    end
    if arm_before > 0 then
        rows[#rows + 1] = armor_row(i18n.t("absorbed_party"), arm_before, arm_after, arm_saved, i18n)
    end
    return rows
end

-- A row keyed by an attack name's core (no skill id: a late hit the game no longer tied to its skill) joins the skill
-- row whose attack names have that core, when only one skill row has it; normal attacks and status rows stay apart.
local function merge_cores(list)
    local into = {}  -- core -> the one id row that has it, false when several do
    for _, g in ipairs(list) do
        if g.id then
            for core in pairs(g.cores) do into[core] = into[core] == nil and g end
        end
    end
    local out = {}
    for _, g in ipairs(list) do
        local target = not g.id and g.key ~= "normal" and g.key ~= "?" and not g.key:find("^dot:") and into[g.key]
        if target then
            target.value, target.hits = target.value + g.value, target.hits + g.hits
            target.max, target.perfect = math.max(target.max, g.max), target.perfect + g.perfect
            target.before, target.after = target.before + g.before, target.after + g.after
            for jt, v in pairs(g.types) do target.types[jt] = (target.types[jt] or 0) + v end
        else
            out[#out + 1] = g
        end
    end
    return out
end

-- Raw skill keys (every charge level and follow-up of a game attack) merged by names:skill_key, then the rows keyed by
-- an attack's core into their skill (merge_cores), best first. The ledger's entries also carry the damage before and
-- after the region step and the damage by journal type: summed too (0 and {} where the entries have none).
function View.skill_groups(skills, ctx)
    local groups, list = {}, {}
    for raw, sk in pairs(skills) do
        local key = ctx.names:skill_key(sk.ref)
        local g = groups[key]
        if not g then
            g = { key = key, value = 0, hits = 0, max = 0, perfect = 0, before = 0, after = 0, types = {},
                  best = -math.huge, cores = {} }
            groups[key] = g
            list[#list + 1] = g
        end
        g.value = g.value + sk.total
        g.hits = g.hits + sk.hits
        g.max = math.max(g.max, sk.max)
        g.before = g.before + (sk.before or 0)
        g.after = g.after + (sk.after or 0)
        for jt, v in pairs(sk.types or {}) do g.types[jt] = (g.types[jt] or 0) + v end
        local attack = sk.ref and sk.ref.attack
        if type(attack) == "string" and attack:find("_極", 1, true) then g.perfect = g.perfect + sk.hits end
        if sk.ref and sk.ref.id ~= nil then
            g.id = true
            if type(attack) == "string" then g.cores[ctx.names:skill_key({ attack = attack })] = true end
        end
        -- the biggest part names the row (ties: the smaller raw key, for a stable pick)
        local name = tostring(raw)
        if sk.total > g.best or (sk.total == g.best and name < g.raw) then
            g.best, g.raw, g.ref = sk.total, name, sk.ref
        end
    end
    list = merge_cores(list)
    sort_entries(list)
    for _, g in ipairs(list) do g.best, g.raw, g.cores, g.id = nil, nil, nil, nil end
    return list
end

-- The skill table of one character's details.
local function skill_rows(s, ctx)
    local i18n = ctx.i18n
    local list = View.skill_groups(s.skills, ctx)
    local total = total_of(list)
    local rows = {}
    for _, g in ipairs(list) do
        rows[#rows + 1] = {
            label = ctx.names:skill(g.ref),
            hits = i18n.num(g.hits), total = i18n.num(g.value), max = i18n.num(g.max),
            share = i18n.pct(total > 0 and g.value / total or 0),
            perfect = g.perfect > 0 and i18n.num(g.perfect) or "",
        }
    end
    return rows
end

-- Numbers that do not fit the skill table; a line appears only when it has something to say.
local function extra_rows(s, ctx)
    local i18n = ctx.i18n
    local rows = {}
    if s.dealt_full > 0 then
        rows[#rows + 1] = { label = i18n.t("details_full_damage"), value = i18n.num(s.dealt_full) }
    end
    if s.enemy_def_before > 0 then
        rows[#rows + 1] = armor_row(i18n.t("details_enemies_saved"), s.enemy_def_before, s.enemy_def_after,
            s.enemy_def_saved, i18n)
    end
    if s.armor_before > 0 then
        rows[#rows + 1] = armor_row(i18n.t("details_armor_saved"), s.armor_before, s.armor_after, s.armor_saved, i18n)
    end
    if s.guard > 0 then
        rows[#rows + 1] = { label = i18n.t("details_guard"), value = i18n.num(s.guard) }
    end
    return rows
end

-- Live window: header, damage (party, then the grey rows: the allies, the enemies' own damage, Other), what the party
-- took, healing (party, then Other).
-- A block `show` switches off is left out. `shown`: the model of this fight before, nil for none. `boss`: the key of
-- the enemy the game's boss bar is on, nil while not known.
-- The titles of the three, here and in the summary, are what the settings call them.
function View.live(snap, now, ctx, show, shown, boss)
    local i18n = ctx.i18n
    local duration = duration_of(snap, now)
    shown = shown or {}
    local m = { header = header_model(snap, duration, ctx, shown.header and shown.header.key, boss) }
    if wanted(show, "damage") then
        local party, grey, dealt = damage_rows(snap, ctx, duration, show, shown.damage)
        for _, row in ipairs(grey) do party[#party + 1] = row end
        m.damage = {
            title = i18n.t("setting_section_damage"), rows = party,
            total = i18n.num(dealt), per_sec = i18n.num(per_second(dealt, duration)) .. i18n.t("per_sec"),
        }
    end
    if wanted(show, "taken") then
        local hurt, taken = taken_rows(snap, ctx, duration)
        m.taken = {
            title = i18n.t("setting_section_taken"), rows = hurt,
            total = i18n.num(taken), per_sec = i18n.num(per_second(taken, duration)) .. i18n.t("per_sec"),
        }
    end
    if wanted(show, "heal") then
        local heal, healed = heal_rows(snap, ctx, duration, show, shown.heal)
        m.heal = {
            title = i18n.t("setting_section_heal"), rows = heal,
            total = i18n.num(healed), per_sec = i18n.num(per_second(healed, duration)) .. i18n.t("per_sec"),
        }
    end
    return m
end

-- Summary after a fight: values and shares, no per-second rates. A block `show` switches off is left out; the allies
-- block (the allies, then the Other row) is left out when neither of its kinds of row is wanted.
function View.summary(snap, ctx, show)
    local i18n = ctx.i18n
    local m = { title = i18n.t(Fight.victory(snap) and "victory" or "fight_over"), time = i18n.time(duration_of(snap)) }
    if wanted(show, "enemies") then m.enemies = enemy_rows(snap, ctx) end
    local grey_wanted = wanted(show, "allies") or wanted(show, "other")
    if wanted(show, "damage") or grey_wanted then
        local party, grey, dealt = damage_rows(snap, ctx, nil, show)
        if wanted(show, "damage") then
            m.damage = { title = i18n.t("setting_section_damage"), rows = party, total = i18n.num(dealt) }
        end
        if grey_wanted then m.allies = { title = i18n.t("allies"), rows = grey } end
    end
    if wanted(show, "heal") then
        local heal, healed = heal_rows(snap, ctx, nil, show)
        m.heal = { title = i18n.t("setting_section_heal"), rows = heal, total = i18n.num(healed) }
    end
    if wanted(show, "armor") then m.armor = armor_rows(snap, ctx) end
    return m
end

-- Breakdown of one character (actor key); nil when the fight has no such character. Its kind, order, job and shade
-- colour it as in the lists.
function View.details(snap, key, ctx)
    local s = snap.actors[key]
    if not s then return nil end
    local d = { name = actor_name(s.actor, ctx), rows = skill_rows(s, ctx), extra = extra_rows(s, ctx) }
    d.key, d.kind, d.order, d.job = key, s.actor.kind, s.actor.order, s.actor.job
    d.shade = PARTY[s.actor.kind] and shades(snap)[tostring(key)] or nil
    return d
end

return View
