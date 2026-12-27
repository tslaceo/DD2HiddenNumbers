-- The journal's models: a Snapshot with its detail (ledger.lua) turned into ready-to-draw strings for the list of the
-- fights, the header of one and the Enemies tab (the list of the fight's enemies and the card of the chosen one), plus
-- the names of the tabs, damage types and the game's statuses. Pure functions like view.lua, no game and no drawing.
-- ctx = { names = Names, i18n = i18n, badge = function(chara_id) -> integer | nil (game/badges.lua) | nil,
--   history = function() -> History (history.lua) | nil }.
--
--   Journal.TABS       { "summary", "enemies", "skills", "defense" } (titles: jtab_<id>)
--   Journal.STATUSES   { { bit, name, message|nil, unclear|nil } } the StatusConditionFlag flags in display order;
--                      message = the game's message naming the status, lang key status_<name> as the fallback; the
--                      name shown starts with a capital (I18n.upper_first); unclear = true for a status the game
--                      keeps a flag for that nothing seen in game builds up (Blind): the journal leaves it out, and
--                      wherever else the mod names it, its name is followed by " ?" (Journal.mark_unclear)
--   Journal.mark_unclear(name, text) -> text   `text` (a status's name as shown) with " ?" after it when the
--     Journal.STATUSES entry named `name` is unclear; `text` as it is for any other name, or one that is no entry's
--   Journal.type_label(jt) -> string   a Ledger.TYPES entry named
--   Journal.shows_zero(v) -> boolean   true when I18n.num(v) is "0": a row of that value is not shown (a blocked blow,
--     a grab); the totals and shares around it still count it
--   Journal.header(snap|nil, ctx, index, count) -> { outcome, time|nil, names|nil, fight|nil }
--     outcome "Победа" (Fight.victory: the biggest enemy killed) or "Бой окончен"; time "4:15"; names = the enemies by
--     name, the biggest first, as a list from the fullest line to the shortest: { "Огр, Ящер ×2, Волк, ещё 1",
--     "Огр, Ящер ×2, ещё 2", "Огр, ещё 3" } (at most MAX_NAMES named; the game has several kinds of one name, which
--     are one here); fight = jfight_of(index, count) when there are any: also the only one has the whole session
--     before it.
--     nil snap: outcome jno_fights alone.
--   Journal.list(history, session|nil, ctx) -> { { name, times|nil, outcome|nil, time, badge|nil } }   a line for each
--     fight of the history (history.lua), the newest first: the enemy its header names first, as "Огр", "×2" (all of
--     that name), how it ended, how long it took and that enemy's medallion, as in its Journal.row. A fight without an
--     enemy has its outcome for a name. [0], beside them and not counted by #: the whole session (session.lua: "Вся
--     сессия", "21 бой", "52:29"), nil without a fight in it.
--     A fight's line is built once and kept as long as its snapshot is, the medallion asked for each time; only the
--     language builds it anew, or another name of one of its enemies: one the game had not told yet, or the one in a
--     new language of the game. A damaged fight (a history.json that a hand has been in) has a line like one without an
--     enemy, a session that cannot be summed up has none: the others are there
--   Journal.groups(snap, ctx, apart|nil) -> { Group }   the fight's enemies, those that look the same together
--     (View.look, and one medallion or none), whatever their kinds, in the order of View.foes; apart(kind key, kind
--     key) -> boolean: two kinds that may not be together for all that, each is in the first group of its look where it
--     may. Group = { key, chara_id = its first one's, kinds = { their kind keys }, members = { { key, e =
--     snap.enemies entry, phases = View.foes' | nil } } (Journal.by_death), max_hp (0 unknown), killed = how many }
--   Journal.row(group, ctx) -> Row = View.enemies_row of the group and { badge }   badge = the number of its
--     medallion, nil without a picture
--   Journal.rest(groups, ctx) -> { Row }   rest[i] is the row that stands for groups[i] and all after it: "Ещё 4",
--     "до 22 400" (the plain number when all have the same), "3 из 4"
--   Journal.enemies(snap|nil, ctx, sel, key|nil) -> { rows = { Row, under and key }, sel, card|nil }
--     rows: of Journal.groups, kinds of which other weaknesses are known apart: other statuses that cannot work on
--     them, another table (WeaknessRows.differ), or other signs where one of them has no table. What is not known of a
--     kind (one that was never hit) tells it from no other;
--     under = the row's full health in words, for a line of its own: "до 22 400 здоровья", "" when it is not known;
--     key = the key of its first enemy, by which the row is found again when the names, and so the rows, are others
--     (a boss also by those of his earlier phases);
--     sel = the row that has the enemy `key`, else sel clamped to 1..#rows (1 when there are none); card = the card of
--     rows[sel]
--     Card = { name, times, badge, status = "убит на 3:48" | "убито 20 из 23" | "жив, 21 982 из 22 400 здоровья" | nil
--                (the only enemy of the fight, killed: its row and the fight's line say all there is to say),
--              takes | nil = { heads = { the names of the types }, rows = { { label, weak = true | nil, cells = { {
--                text = "×1,2", tone = "bad" | "good" | "none" (takes nothing) | nil (as it is), best = true | nil (the
--                most of its row, unless more than half of it is that) } } } } }: how much of each type its places take
--                (weakness_rows.lua), by this fight or the one in ctx.history that has the most rows of a kind of the
--                row (WeaknessRows.fullest). With it neither signs nor mults,
--              signs | nil = { place = { kind, times } | nil, weak = { jt }, weak_weapon, resist = { jt },
--                resist_weapon } (what a fight kept by an older version has in its detail's `signs`),
--              immune = { status name } | nil (the statuses that cannot work on it, by the game; nil for none or not
--                known), mults = { { label, mult = "×0,5", tone = "bad" | "good" | nil } } | nil (the measured
--                multipliers, the type with the most damage first; empty without any), empty | nil,
--              bar = { { share = 0..1, grey | kind, job, shade } }, people = { Person }, others = { Line },
--              attacks | nil = { total, rows = { { name, value } } } }
--     Every share is of the health of all the card's enemies together: of the damage they took when that is more (they
--     healed, or a boss had more than one phase) or when their health is not known. bar: the party members' shares,
--     the largest first, then one grey part for everybody else and for the health that is gone without the mod having
--     seen how; what is left of 1 is the health they still have.
--     Person = { key, name, kind, job, order, shade, hits, value, share, skills = { Line }, rest }: a party member who
--       took health off, the most first; rest[n] = the Line "Ещё 3" that stands for skills[n] and those after it
--       (n >= 1)
--     Line = { name, hits, value, share, avg|nil, max|nil }
--     others: the allies (one by name, several in one line), Falls and Environment, Other (also the health gone unseen,
--       from half a percent on), other enemies
--     attacks: the damage they did to the party, by member, the most first; nil when none. What an ally outside the
--       party took is not told
--     empty: the one line in place of bar and table: no_data without the detail, jno_hits when nothing hit it,
--       jno_damage when hits did but took nothing
--     No line shows a value of 0 (Journal.shows_zero), except a multiplier of a type that does not work at all.
--   Journal.who_of(snap, key, ctx, cache|nil) -> { name, kind, job, order, shade }   an actor key of the snapshot to
--     draw in its colour: its name (Other for nil, "other" and a key the snapshot does not know, kind "other"), its
--     kind, job and, for a party member, its shade; `cache` (a table kept over one model's build) holds View.shades
--     once
--   Journal.by_death(a, b) -> boolean   the order of a group's members ({ key, e = snap.enemies entry }): the killed
--     ones by when they died (the first first; one with no time after those with one), then the living by key
local Fight = require("DD2DamageMeter/fight")
local Ledger = require("DD2DamageMeter/ledger")
local View = require("DD2DamageMeter/view")
local I18n = require("DD2DamageMeter/i18n")
local WeaknessRows = require("DD2DamageMeter/weakness_rows")

local Journal = {}

Journal.TABS = { "summary", "enemies", "skills", "defense" }

-- Messages: the titles of the game's tutorial pages.
Journal.STATUSES = {
    { bit = 2, name = "Poison", message = "ui080101_40" },
    { bit = 128, name = "VirulentPoison", message = "ui080101_41" },
    { bit = 4, name = "Sleep", message = "ui080101_42" },
    { bit = 8, name = "Faint", message = "ui080101_43" },
    { bit = 256, name = "Frostbite", message = "ui080101_37" },
    { bit = 512, name = "Freeze", message = "ui080101_38" },
    { bit = 8192, name = "Electric" },
    { bit = 16, name = "Wet", message = "ui080101_47" },
    { bit = 1024, name = "Oil", message = "ui080101_46" },
    { bit = 32, name = "FireSpread", message = "ui080101_35" },
    { bit = 64, name = "OilSpread", message = "ui080101_36" },
    { bit = 2048, name = "Silence", message = "ui080101_45" },
    { bit = 4096, name = "Stone", message = "ui080101_44" },
    -- the game keeps the flag, but no attack, skill, item, pawn or enemy seen built it up (checked 2026-11-08)
    { bit = 8388608, name = "Blind", unclear = true },
}

local UNCLEAR = " ?" -- after an unclear status's name
local STATUS_BY_NAME = {}
for _, s in ipairs(Journal.STATUSES) do STATUS_BY_NAME[s.name] = s end

function Journal.mark_unclear(name, text)
    local s = name ~= nil and STATUS_BY_NAME[name] or nil
    if s and s.unclear then return text .. UNCLEAR end
    return text
end

local PARTY = { player = true, pawn = true }
local PLAIN = { Slash = true, Blow = true, Shoot = true, Magic = true }
local ELEMENTS = { Fire = true, Ice = true, Thunder = true, Light = true, Dark = true }
local MAX_NAMES = 3       -- enemies named in the fight's line
local BAD, GOOD = 0.5, 1.2 -- a multiplier up to the one is told as bad, from the other on as good
local UNSEEN = 0.005      -- health gone unseen that shows as a percent is a line of its own

local TYPE_RANK = {}
for i, jt in ipairs(Ledger.TYPES) do TYPE_RANK[jt] = i end

function Journal.type_label(jt)
    if PLAIN[jt] then return I18n.t("type_" .. jt) end
    if ELEMENTS[jt] then return I18n.t("element_" .. jt) end
    if jt == "Status" then return I18n.t("dot") end
    return I18n.t("other")
end

function Journal.shows_zero(v)
    return I18n.num(v) == "0"
end
local shows_zero = Journal.shows_zero

-- Journal types in Ledger.TYPES order (anything else after them).
local function type_before(a, b)
    local ra, rb = TYPE_RANK[a] or math.huge, TYPE_RANK[b] or math.huge
    if ra ~= rb then return ra < rb end
    return tostring(a) < tostring(b)
end

-- A whole number (a flag mask, a vocation; a loaded history may give it as a float), else nil.
local function whole(x)
    return type(x) == "number" and math.tointeger(x) or nil
end

local function finite(x)
    return type(x) == "number" and x == x and x ~= math.huge and x ~= -math.huge
end

-- The multiplier the game applied: the damage after / before the region step; nil without a step.
local function ratio(before, after)
    if type(before) ~= "number" or type(after) ~= "number" or not (before > 0) then return nil end
    local r = after / before
    if not finite(r) then return nil end
    return r
end

-- The name of an actor key of the snapshot; Other for "other" and for a key it does not know.
local function name_of(snap, key, ctx)
    local s = snap.actors and snap.actors[key]
    if not s then return ctx.i18n.t("other") end
    return View.actor_name(s.actor, ctx)
end

local function by_key(a, b)
    return tostring(a.key) < tostring(b.key)
end

-- When a killed enemy entry died: its time, or math.huge when it was not kept.
local function died_at(e)
    local t = e.killed_at
    if type(t) == "number" and t == t then return t end
    return math.huge
end

function Journal.by_death(a, b)
    local ka, kb = a.e.killed == true, b.e.killed == true
    if ka ~= kb then return ka end
    if ka then
        local ta, tb = died_at(a.e), died_at(b.e)
        if ta ~= tb then return ta < tb end
    end
    return by_key(a, b)
end

-- The shades of the snapshot's party (View.shades), built once per model.
local function shades_of(snap, cache)
    if cache.shades == nil then cache.shades = View.shades(snap) end
    return cache.shades
end

function Journal.who_of(snap, key, ctx, cache)
    local s = key ~= nil and snap.actors and snap.actors[key] or nil
    local a = s and s.actor
    local kind = a and a.kind or "other"
    local shade = PARTY[kind] and shades_of(snap, cache or {})[tostring(key)] or nil
    return { name = key ~= nil and name_of(snap, key, ctx) or ctx.i18n.t("other"), kind = kind, job = a and a.job,
             order = a and a.order, shade = shade }
end

-- The enemies -------------------------------------------------------------------------------------------------------

-- The number of the medallion of a kind of enemy, by its CharaID; nil without one.
local function badge_of(chara_id, ctx)
    return ctx.badge and chara_id and ctx.badge(chara_id) or nil
end

-- A kind key into the first list of `groups` with none that it is apart from, or into a new one; which one that is.
local function group_of(groups, kind, apart)
    for i, kinds in ipairs(groups) do
        local fits = true
        for _, other in ipairs(kinds) do
            if other == kind then return i end
            fits = fits and not apart(kind, other)
        end
        if fits then
            kinds[#kinds + 1] = kind
            return i
        end
    end
    groups[#groups + 1] = { kind }
    return #groups
end

function Journal.groups(snap, ctx, apart)
    local groups, by_look = {}, {}
    local function look(e)
        local seen = View.look(e, ctx) .. "\0" .. tostring(badge_of(whole(e.actor.chara_id), ctx))
        if not apart then return seen end
        by_look[seen] = by_look[seen] or {}
        return seen .. "\0" .. group_of(by_look[seen], Fight.kind_key(e.actor), apart)
    end
    for i, list in ipairs(View.alike(View.foes(snap), look)) do
        local first, has = list[1], {}
        local g = { key = first.key, kinds = {}, chara_id = whole(first.actor.chara_id), members = {},
            max_hp = first.max_hp, killed = 0 }
        for n, e in ipairs(list) do
            local kind = Fight.kind_key(e.actor)
            if not has[kind] then g.kinds[#g.kinds + 1], has[kind] = kind, true end
            g.members[n] = { key = e.key, e = snap.enemies[e.key], phases = e.phases }
            if e.killed then g.killed = g.killed + 1 end
        end
        table.sort(g.members, Journal.by_death)
        groups[i] = g
    end
    return groups
end

function Journal.row(g, ctx)
    local row = View.enemies_row({ n = #g.members, killed = g.killed, lo = g.max_hp, hi = g.max_hp,
        first = g.members[1].e }, ctx)
    row.badge = badge_of(g.chara_id, ctx)
    return row
end

function Journal.rest(groups, ctx)
    local rest, some = {}, { n = 0, killed = 0, lo = math.huge, hi = 0 }
    for i = #groups, 1, -1 do
        local g = groups[i]
        some.n, some.killed = some.n + #g.members, some.killed + g.killed
        some.lo, some.hi = math.min(some.lo, g.max_hp), math.max(some.hi, g.max_hp)
        rest[i] = View.enemies_row(some, ctx)
    end
    return rest
end

-- The header ---------------------------------------------------------------------------------------------------------

-- The enemies of a fight by name, the biggest first: { { name, chara_id = the biggest one's, n = how many } }.
local function names_of(snap, ctx)
    local names = {}
    for i, list in ipairs(View.alike(View.foes(snap), function(e) return View.actor_name(e.actor, ctx) end)) do
        local first = list[1].actor
        names[i] = { name = View.actor_name(first, ctx), chara_id = whole(first.chara_id), n = #list }
    end
    return names
end

local function outcome_of(snap, i18n)
    return i18n.t(Fight.victory(snap) and "victory" or "fight_over")
end

function Journal.header(snap, ctx, index, count)
    local i18n = ctx.i18n
    local h = {}
    if count and count > 0 then h.fight = i18n.t("jfight_of", index or 1, count) end
    if snap == nil then
        h.outcome = i18n.t("jno_fights")
        return h
    end
    h.outcome = outcome_of(snap, i18n)
    h.time = i18n.time(snap.duration or 0)
    local all = names_of(snap, ctx)
    if #all == 0 then return h end
    h.names = {}
    for named = math.min(MAX_NAMES, #all), 1, -1 do
        local names = {}
        for i = 1, named do
            local times = View.times(all[i].n, i18n)
            names[i] = times and all[i].name .. " " .. times or all[i].name
        end
        if named < #all then names[named + 1] = i18n.t("jmore_kinds", #all - named) end
        h.names[#h.names + 1] = table.concat(names, ", ")
    end
    return h
end

-- The fights' lines -------------------------------------------------------------------------------------------------

-- By the snapshot, which nobody changes: { lang, line, chara_id = that of the enemy it is named after | nil, met = {
-- { actor, name } } the names its enemies had }. A snapshot that is gone takes its line along.
local kept_lines = setmetatable({}, { __mode = "k" })

-- The fight's enemies with their names, one of those that Names:enemy cannot tell apart.
local function met_in(snap, ctx)
    local met, seen = {}, {}
    for _, e in pairs(snap.enemies or {}) do
        local a = e.actor
        local asked = table.concat({ tostring(a.base_id or a.key), tostring(a.chara_id), tostring(a.name) }, "\0")
        if not seen[asked] then
            seen[asked], met[#met + 1] = true, { actor = a, name = View.actor_name(a, ctx) }
        end
    end
    return met
end

local function called_so(met, ctx)
    for _, one in ipairs(met) do
        if View.actor_name(one.actor, ctx) ~= one.name then return false end
    end
    return true
end

local function line_of_fight(snap, ctx)
    local i18n = ctx.i18n
    local lang, kept = i18n.lang(), kept_lines[snap]
    if not (kept and kept.lang == lang and called_so(kept.met, ctx)) then
        local outcome, first = outcome_of(snap, i18n), names_of(snap, ctx)[1]
        kept = { lang = lang, chara_id = first and first.chara_id, met = met_in(snap, ctx), line = {
            name = first and first.name or outcome, times = first and View.times(first.n, i18n) or nil,
            outcome = first and outcome or nil, time = i18n.time(snap.duration or 0) } }
        kept_lines[snap] = kept
    end
    kept.line.badge = badge_of(kept.chara_id, ctx)
    return kept.line
end

local function line_of_damaged(snap, ctx)
    local ok, outcome = pcall(outcome_of, snap, ctx.i18n)
    return { name = ok and outcome or ctx.i18n.t("fight_over"), time = ctx.i18n.time(snap.duration or 0) }
end

function Journal.list(history, session, ctx)
    local i18n, list = ctx.i18n, {}
    for i = 1, history:count() do
        local snap = history:get(i)
        local ok, line = pcall(line_of_fight, snap, ctx)
        list[i] = ok and line or line_of_damaged(snap, ctx)
    end
    local summed, total = false, nil
    if session then summed, total = pcall(session.total, session) end
    if summed and total then
        list[0] = { name = i18n.t("jsession"), outcome = i18n.tn("jfights", total.session.fights),
                    time = i18n.long_time(total.session.time) }
    end
    return list
end

-- The card -----------------------------------------------------------------------------------------------------------

local hp_of = View.health -- of an enemy entry

-- When it was killed, or the health it has left; of several how many are killed. Nothing of the fight's only enemy
-- (`alone`) once it is killed: the row beside the card says that it is, the fight's line how long it took.
local function status_text(g, alone, ctx)
    local i18n, n, e = ctx.i18n, #g.members, g.members[1].e
    if n > 1 then
        return g.killed > 0 and i18n.t("jkilled_count", g.killed, n) or i18n.t("jalive_all")
    end
    if not e.killed then
        local left, max = hp_of(e)
        return max > 0 and i18n.t("jalive_hp", i18n.num(left), i18n.num(max)) or i18n.t("jalive")
    end
    if alone then return nil end
    return finite(e.killed_at) and i18n.t("jkilled_at", i18n.time(e.killed_at)) or i18n.t("killed")
end

-- A status by the game's message (a tutorial page title, «Недуг: отравление»: the part after the first ": "),
-- else by the mod's word; with a capital, as the game's messages differ in case («осмоление», «Быстродействующий яд»).
local function status_name(s, ctx)
    local text = s.message and ctx.names:message(s.message)
    if text then
        local cut = text:find(": ", 1, true)
        if cut then text = text:sub(cut + 2) end
    end
    if text == nil or text == "" then text = ctx.i18n.t("status_" .. s.name) end
    return I18n.upper_first(text)
end

local function detail_of(snap)
    return type(snap.detail) == "table" and snap.detail or nil
end

-- t[key] when t is a table and that is one too (a damaged or older history may lack it or hold something else).
local function table_at(t, key)
    local v = type(t) == "table" and key ~= nil and t[key] or nil
    return type(v) == "table" and v or nil
end

-- The statuses that cannot work on the kind (its EnemyData's mask), without the unclear ones; nil when the mask was not
-- read.
local function immune_of(detail, kind, ctx)
    local rec = table_at(table_at(detail, "kinds"), kind)
    local enabled = rec and whole(rec.enabled)
    if enabled == nil then return nil end
    local list = {}
    for _, s in ipairs(Journal.STATUSES) do
        if not s.unclear and (enabled & s.bit) == 0 then list[#list + 1] = status_name(s, ctx) end
    end
    return list
end

local PLACES = { head = true, heart = true, spot = true }

-- The signs of a kind key kept with the fight, checked: a history may be damaged.
local function signs_of(detail, kind)
    local kept = table_at(table_at(detail, "signs"), kind)
    if kept == nil then return nil end
    local function types(list)
        local out = {}
        for _, jt in ipairs(type(list) == "table" and list or {}) do
            if TYPE_RANK[jt] then out[#out + 1] = jt end
        end
        return out
    end
    local place = table_at(kept, "place")
    if place and not (PLACES[place.kind] and finite(place.times)) then place = nil end
    local signs = {
        place = place and { kind = place.kind, times = place.times } or nil,
        weak = types(kept.weak), weak_weapon = TYPE_RANK[kept.weak_weapon or 0] and kept.weak_weapon or nil,
        resist = types(kept.resist), resist_weapon = TYPE_RANK[kept.resist_weapon or 0] and kept.resist_weapon or nil,
    }
    if signs.place or signs.weak_weapon or signs.resist_weapon or #signs.weak > 0 or #signs.resist > 0 then
        return signs
    end
    return nil
end

-- What the card can say of the weaknesses of a kind, each nil when it is not known: the statuses that cannot work on
-- it and the signs, as this fight has them, and the longest table that this fight or another one has.
local function weaknesses(snap, kind, ctx)
    local detail = detail_of(snap)
    return { immune = immune_of(detail, kind, ctx), signs = signs_of(detail, kind),
        rows = WeaknessRows.fullest(snap, kind, ctx.history and ctx.history()) }
end

-- The same of a row's kinds, which are not known otherwise: of each thing what the first of them has of which it is
-- known, but of the tables the longest.
local function weaknesses_of(kinds, known)
    local all = {}
    for _, kind in ipairs(kinds) do
        local k = known(kind)
        all.immune, all.signs = all.immune or k.immune, all.signs or k.signs
        if k.rows and (all.rows == nil or #k.rows > #all.rows) then all.rows = k.rows end
    end
    return all
end

-- The signs as the card says them, to compare them.
local function signs_text(s, i18n)
    return table.concat({ s.place and s.place.kind .. i18n.dec(s.place.times) or "", s.weak_weapon or "",
        table.concat(s.weak, " "), table.concat(s.resist, " "), s.resist_weapon or "" }, "\0")
end

-- Whether the weaknesses known of two kinds are not the same. What is known of one of them alone tells nothing; the
-- signs count only while one of the tables is not known, for they are made of it.
local function told_apart(a, b, i18n)
    if a.immune and b.immune and table.concat(a.immune, "\0") ~= table.concat(b.immune, "\0") then return true end
    if a.rows and b.rows then return WeaknessRows.differ(a.rows, b.rows) end
    return a.signs ~= nil and b.signs ~= nil and signs_text(a.signs, i18n) ~= signs_text(b.signs, i18n)
end

-- What a row of the table is of. The heart is only there while it is open.
local function place_label(row, i18n)
    local plain = row.place == "body" or row.place == "hard"
    local place = plain and i18n.t("jplace_" .. row.place) or i18n.t("signs_place_" .. row.place)
    if row.state == nil or row.place == "heart" then return place end
    return i18n.t("jplace_in", place, i18n.t("jstate_" .. row.state))
end

local function table_row(row, i18n)
    local hi, n = math.max(table.unpack(row.mult)), 0
    for _, v in ipairs(row.mult) do n = n + (v == hi and 1 or 0) end
    local stands_out = 2 * n <= #row.mult
    local cells = {}
    for i, v in ipairs(row.mult) do
        cells[i] = { text = i18n.mult(v), best = stands_out and v == hi or nil,
            tone = v == 0 and "none" or v < 1 and "bad" or v > 1 and "good" or nil }
    end
    return { label = place_label(row, i18n), weak = row.weak or nil, cells = cells }
end

-- The card's table of these rows.
local function takes_of(rows, i18n)
    local takes = { heads = {}, rows = {} }
    for i, jt in ipairs(WeaknessRows.COLUMNS) do takes.heads[i] = Journal.type_label(jt) end
    for i, row in ipairs(rows) do takes.rows[i] = table_row(row, i18n) end
    return takes
end

-- The actor keys of what the members did and took: their own, and those of a boss's earlier phases.
local function keys_of(members)
    local keys = {}
    for _, m in ipairs(members) do
        keys[#keys + 1] = m.key
        for _, key in ipairs(m.phases or {}) do keys[#keys + 1] = key end
    end
    return keys
end

-- The Foes (ledger.lua) of the members that the detail has.
local function foes_of(snap, members)
    local foes = type(snap.detail) == "table" and snap.detail.foes
    local list = {}
    if type(foes) ~= "table" then return list end
    for _, key in ipairs(keys_of(members)) do
        if type(foes[key]) == "table" then list[#list + 1] = foes[key] end
    end
    return list
end

local function fresh(t, key, new)
    local v = t[key]
    if v == nil then
        v = new()
        t[key] = v
    end
    return v
end

local function new_type() return { dealt = 0, before = 0, after = 0, hits = 0 } end
local function new_by() return { dealt = 0, hits = 0, skills = {} } end
local function new_skill() return { hits = 0, total = 0, max = 0, before = 0, after = 0, types = {} } end
local function new_attack() return { dealt = 0, hits = 0, types = {} } end

-- One Foe for several: their counters summed; a skill entry keeps the ref of its part with the most hits.
local function merge_foes(list)
    if #list <= 1 then return list[1] end
    local out = { types = {}, by = {}, attacks = {} }
    local ref_hits = {}
    for _, foe in ipairs(list) do
        for jt, t in pairs(foe.types or {}) do
            local o = fresh(out.types, jt, new_type)
            o.dealt, o.before, o.after, o.hits = o.dealt + t.dealt, o.before + t.before, o.after + t.after, o.hits + t.hits
        end
        for key, by in pairs(foe.by or {}) do
            local o = fresh(out.by, key, new_by)
            o.dealt, o.hits = o.dealt + by.dealt, o.hits + by.hits
            for raw, sk in pairs(by.skills or {}) do
                local s = fresh(o.skills, raw, new_skill)
                if ref_hits[s] == nil or sk.hits > ref_hits[s] then s.ref, ref_hits[s] = sk.ref, sk.hits end
                s.hits, s.total, s.max = s.hits + sk.hits, s.total + sk.total, math.max(s.max, sk.max)
                s.before, s.after = s.before + (sk.before or 0), s.after + (sk.after or 0)
                for jt, v in pairs(sk.types or {}) do s.types[jt] = (s.types[jt] or 0) + v end
            end
        end
        for key, a in pairs(foe.attacks or {}) do
            local o = fresh(out.attacks, key, new_attack)
            o.dealt, o.hits = o.dealt + a.dealt, o.hits + a.hits
            for jt, n in pairs(a.types or {}) do o.types[jt] = (o.types[jt] or 0) + n end
        end
    end
    return out
end

-- The multipliers the game applied to what hit it, by damage type, the most damage first. A type whose damage shows as
-- 0 is told only when it does not work at all.
local function mults_of(foe, ctx)
    local list = {}
    for jt, t in pairs(foe and foe.types or {}) do
        local r = ratio(t.before, t.after)
        local x = r and Ledger.round_mult(r)
        if x and (x <= 0 or not shows_zero(t.dealt)) then list[#list + 1] = { jt = jt, dealt = t.dealt, x = x } end
    end
    table.sort(list, function(a, b)
        if a.dealt ~= b.dealt then return a.dealt > b.dealt end
        return type_before(a.jt, b.jt)
    end)
    local out = {}
    for i, e in ipairs(list) do
        out[i] = { label = Journal.type_label(e.jt), mult = ctx.i18n.mult(e.x),
                   tone = e.x <= BAD and "bad" or e.x >= GOOD and "good" or nil }
    end
    return out
end

-- Best first: larger value, then the player before pawns (by slot), then key.
local function best_first(a, b)
    if a.value ~= b.value then return a.value > b.value end
    local oa, ob = a.order or 0, b.order or 0
    if oa ~= ob then return oa < ob end
    return tostring(a.key) < tostring(b.key)
end

-- A line of the table from its numbers; hits nil: not known.
local function line_of(name, hits, value, whole_hp, i18n)
    return { name = name, hits = hits and i18n.num(hits) or "", value = i18n.num(value),
             share = i18n.pct(whole_hp > 0 and value / whole_hp or 0) }
end

-- The lines of a member's skills and what stands for the last of them.
local function skills_of(by, whole_hp, ctx)
    local i18n, groups, lines = ctx.i18n, {}, {}
    for _, g in ipairs(View.skill_groups(by.skills or {}, ctx)) do
        if not shows_zero(g.value) then
            local line = line_of(ctx.names:skill(g.ref), g.hits, g.value, whole_hp, i18n)
            line.avg, line.max = i18n.num(g.hits > 0 and g.value / g.hits or 0), i18n.num(g.max)
            groups[#groups + 1], lines[#lines + 1] = g, line
        end
    end
    local rest, hits, value = {}, 0, 0
    for n = #groups, 1, -1 do
        hits, value = hits + groups[n].hits, value + groups[n].value
        rest[n] = line_of(i18n.t("jmore", #groups - n + 1), hits, value, whole_hp, i18n)
    end
    return lines, rest
end

-- What the group's enemies did to one another and to it is in the ledger of nobody: it is told by what they lost.
local function from_enemies(snap, g)
    local sum = 0
    for _, of in ipairs(keys_of(g.members)) do
        local s = snap.actors and snap.actors[of]
        for key, amount in pairs(s and s.taken_from or {}) do
            local by = snap.actors[key]
            if by and by.actor.kind == "enemy" then sum = sum + amount end
        end
    end
    return sum
end

-- Who took the enemies' health: the party members, the allies, the fall, Other and the other enemies, and the whole
-- the shares are of.
local function damage_of(snap, g, foe)
    local party, allies, env, other, sum, hits = {}, {}, nil, { hits = 0, value = 0 }, 0, 0
    for key, by in pairs(foe and foe.by or {}) do
        local s = snap.actors and snap.actors[key]
        local kind = s and s.actor.kind
        sum, hits = sum + by.dealt, hits + by.hits
        if PARTY[kind] then
            party[#party + 1] = { key = key, order = s.actor.order, by = by, value = by.dealt }
        elseif kind == "ally" then
            allies[#allies + 1] = { key = key, hits = by.hits, value = by.dealt }
        elseif key == "env" then
            env = { hits = by.hits, value = by.dealt }
        else
            other.hits, other.value = other.hits + by.hits, other.value + by.dealt
        end
    end
    table.sort(party, best_first)
    local enemies = from_enemies(snap, g)
    sum = sum + enemies
    local health, gone, known = 0, 0, g.max_hp > 0
    for _, m in ipairs(g.members) do
        local left, max = hp_of(m.e)
        health, gone = health + max, gone + math.max(0, max - left)
    end
    if not known or sum > health then health, gone = sum, sum end
    local unseen = math.max(0, gone - sum)
    if health > 0 and unseen / health >= UNSEEN and sum > 0 then
        other.value = other.value + unseen
        if other.hits == 0 then other.hits = nil end
    end
    return { party = party, allies = allies, env = env, other = other, enemies = enemies, sum = sum, hits = hits,
             health = health, gone = math.max(gone, sum) }
end

local function people_of(snap, d, ctx, cache)
    local people, shares = {}, {}
    for _, e in ipairs(d.party) do
        if not shows_zero(e.value) then
            local p = Journal.who_of(snap, e.key, ctx, cache)
            local line = line_of(p.name, e.by.hits, e.value, d.health, ctx.i18n)
            p.key, p.hits, p.value, p.share = e.key, line.hits, line.value, line.share
            p.skills, p.rest = skills_of(e.by, d.health, ctx)
            people[#people + 1] = p
            shares[#shares + 1] = { share = e.value / d.health, kind = p.kind, job = p.job, shade = p.shade }
        end
    end
    local shown = 0
    for _, s in ipairs(shares) do shown = shown + s.share end
    local grey = math.min(1, d.gone / d.health) - shown
    if grey > 1e-6 then shares[#shares + 1] = { share = grey, grey = true } end
    return people, shares
end

local function others_of(snap, d, ctx)
    local i18n, lines = ctx.i18n, {}
    local function add(name, hits, value)
        if not shows_zero(value) then lines[#lines + 1] = line_of(name, hits, value, d.health, i18n) end
    end
    local hits, value = 0, 0
    for _, a in ipairs(d.allies) do hits, value = hits + a.hits, value + a.value end
    add(#d.allies == 1 and name_of(snap, d.allies[1].key, ctx) or i18n.t("allies"), hits, value)
    if d.env then add(i18n.t("env"), d.env.hits, d.env.value) end
    add(i18n.t("other"), d.other.hits, d.other.value)
    add(i18n.t("jother_enemies"), nil, d.enemies)
    return lines
end

-- What the enemies did to each of the party, the most first; nil when nothing. The fight keeps what the allies took too.
local function attacks_of(snap, foe, ctx)
    local list, total = {}, 0
    for key, a in pairs(foe and foe.attacks or {}) do
        local s = snap.actors and snap.actors[key]
        if s and PARTY[s.actor.kind] then
            total = total + a.dealt
            if not shows_zero(a.dealt) then
                list[#list + 1] = { key = key, name = name_of(snap, key, ctx), value = a.dealt }
            end
        end
    end
    if #list == 0 then return nil end
    table.sort(list, best_first)
    local rows = {}
    for i, e in ipairs(list) do rows[i] = { name = e.name, value = ctx.i18n.num(e.value) } end
    return { total = ctx.i18n.num(total), rows = rows }
end

-- `weak` = what weaknesses_of gives of the row's kinds; `alone`: the fight has no other enemy.
local function card_of(snap, g, row, weak, alone, ctx)
    local i18n = ctx.i18n
    local foe = merge_foes(foes_of(snap, g.members))
    local card = {
        name = row.name, times = row.times, badge = row.badge, status = status_text(g, alone, ctx),
        takes = weak.rows and takes_of(weak.rows, i18n), attacks = attacks_of(snap, foe, ctx),
        immune = weak.immune and #weak.immune > 0 and weak.immune or nil,
    }
    if card.takes == nil then card.signs, card.mults = weak.signs, mults_of(foe, ctx) end
    if detail_of(snap) == nil then
        card.empty = i18n.t("no_data")
        return card
    end
    local d = damage_of(snap, g, foe)
    if shows_zero(d.sum) then
        card.empty = i18n.t(d.hits > 0 and "jno_damage" or "jno_hits")
        return card
    end
    card.people, card.bar = people_of(snap, d, ctx, {})
    card.others = others_of(snap, d, ctx)
    return card
end

function Journal.enemies(snap, ctx, sel, key)
    local by_kind = {}
    local function known(kind)
        by_kind[kind] = by_kind[kind] or weaknesses(snap, kind, ctx)
        return by_kind[kind]
    end
    local function apart(a, b) return told_apart(known(a), known(b), ctx.i18n) end
    local groups, rows = snap and Journal.groups(snap, ctx, apart) or {}, {}
    for i, g in ipairs(groups) do
        local row = Journal.row(g, ctx)
        row.under, row.key = row.hp ~= "" and ctx.i18n.t("jfull_hp", row.hp) or "", g.key
        rows[i] = row
        for _, one in ipairs(keys_of(g.members)) do
            if one == key then sel = i end
        end
    end
    local i = type(sel) == "number" and math.tointeger(sel) or 1
    i = math.max(1, math.min(i, #rows))
    local g = groups[i]
    return { rows = rows, sel = i,
        card = g and card_of(snap, g, rows[i], weaknesses_of(g.kinds, known), #groups == 1, ctx) or nil }
end

return Journal
