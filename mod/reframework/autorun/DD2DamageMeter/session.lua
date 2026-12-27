-- The sum of every fight kept since the game was started, for the journal's page of the whole session: each finished
-- fight's Snapshot (fight.lua) is added once and need not be kept for it, so the sum has them all although the history
-- has the last ones only. Pure Lua, no game. Nothing of it is saved: a new Lua state starts a new session.
-- Each character the player plays has a page of his own: another save can be loaded without quitting. In a page the
-- newest fight is held apart from the sum of those before it: a fight that goes on after a break takes its place.
--
--   Session.new() -> session
--   session:play(party)   who plays now, by the Actors of the party: total and clear are about his page from here on.
--                       Without a player in it they stay with the page used last
--   session:keep(snap, continued, party)   a finished fight, for the page of the player who fought it, from here on the
--                       one used last; continued = the snapshot it takes the place of (the same fight before it went
--                       on), on the page that has that one, nil for a new one; party = { Actor }: the party as it
--                       ended, also those who neither did nor took anything: it was their fight as well
--   session:has(snap) -> boolean   whether this snapshot is the newest fight of a page
--   session:clear()     the page starts over. The fight kept last does not come back with its real end, only when it
--                       went on after this
--   session:total() -> Total | nil   of the page; nil without a fight. Built when asked for after a change, the same
--                       table until the next one: only to be read
--
-- A page is known by the player's real name (Actor.real_name), for the shown one is another in another language of the
-- game. While the real one is not known, by the names he was shown under: the page used last of those with this one.
-- Such a page is his whose real name is read with that shown name later; when he has one already, its fights go there.
-- With neither name it is the page used last, and a page that has had no name yet is the first one's to come.
--
-- An actor's key is an address and says nothing in another fight, so what was one in the fights is one here by its row
-- id: the player by his vocation (a new one is a row of its own), a pawn by the name and the vocation, an enemy by its
-- kind (Fight.kind_key), anybody else by kind and name; "other" and "env" (fight.lua) stay. A pawn's name is the
-- constant one (pawn_name) where it is known, and a row shows the name the game showed last.
--
--   Total = a Snapshot as the journal's models of the skills and the defense read it (journal_tabs.lua):
--     { actors = table<row id, Row>, enemies = {} (none), duration = session.time, detail = { heals }, session = Sums }
--     detail.heals as ledger.lua's, by row ids
--   Row = { actor (its key the row id) } of anybody but a party member; a member's has also the sums of the Stats'
--     numbers, skills (ref: of the fight with the most hits of it), taken_from (by row ids; "self:<own>" stays),
--     taken_by = table<row id, how many of them took health, each fight's counted, a boss of several phases as one
--     (Fight.phases)>, and
--     session = { time, party, boss = { time, dealt }, rest = { time, dealt } }: the seconds of the fights he was in
--       and the whole party's damage in those; of the fights with a boss and of the rest his time and his damage
--   Sums = { fights, time, dealt, boss = { fights, time, dealt }, rest = { fights, time, dealt },
--            bosses = table<kind key, { actor, fights, time, dealt }> }, dealt: the party's damage
--   A fight is one with a boss when the game showed its boss bar for one of its enemies (snap.enemies[key].boss); with
--   several it is the one's with the most health.
--   A fight counts for LEAST_TIME s at least, as in its own damage per second: otherwise two fights of one blow each
--   would give more per second together than either did.
local Fight = require("DD2DamageMeter/fight")
local Names = require("DD2DamageMeter/names")

local Session = {}
Session.__index = Session

local LEAST_TIME = 1
local PARTY = { player = true, pawn = true }
local MOST = { max = true, lead = true }  -- the numbers of a sum that are the largest of the fights'

local function deep_copy(v)
    if type(v) ~= "table" then return v end
    local c = {}
    for k, x in pairs(v) do c[k] = deep_copy(x) end
    return c
end

local function table_in(t, key)
    local v = t[key]
    if v == nil then
        v = {}
        t[key] = v
    end
    return v
end

local function add_to(t, key, amount)
    t[key] = (t[key] or 0) + amount
end

local function part() return { fights = 0, time = 0, dealt = 0 } end

local function empty_sum()
    return { actors = {}, enemies = {}, duration = 0, detail = { heals = {} },
        session = { fights = 0, time = 0, dealt = 0, boss = part(), rest = part(), bosses = {} } }
end

local function new_page()
    return {
        real = nil,          -- the real name of the character it is of, nil while it is not known
        shown = {},          -- name the game has shown him under -> true
        sum = empty_sum(),   -- the fights before the last one
        last = nil,          -- { snap, party }: the newest one
        emptied = nil,       -- the snapshot that was the newest one as the page started over
        whole = nil,         -- total()'s answer, until something changes
    }
end

function Session.new()
    return setmetatable({ pages = { new_page() } }, Session)  -- the one used last first
end

local function row_id(actor)
    if actor.kind == "enemy" then return Fight.kind_key(actor) end
    if actor.key == "other" or actor.key == "env" then return actor.key end
    local job = ":" .. tostring(actor.job or "?")
    if actor.kind == "player" then return "player" .. job end
    local id = actor.kind .. ":" .. tostring(actor.pawn_name or actor.name or actor.key)
    return PARTY[actor.kind] and id .. job or id
end

-- The name the game showed the character under, nil when it gave none.
local function shown_name(actor)
    return Names.met_as(actor, actor.base_id or actor.key)
end

-- The Actor as the sum has it: with the row's id for a key, and still with a name when it had none.
local function named(actor, id)
    local a = {}
    for k, v in pairs(actor) do a[k] = v end
    a.name, a.key = actor.name or actor.key, id
    return a
end

-- The boss the fight goes to: of the enemies under the game's boss bar the one with the most health.
local function boss_of(snap)
    local best, best_hp, best_kind
    for _, e in pairs(snap.enemies) do
        if e.boss == true then
            local hp, kind = e.max_hp or 0, Fight.kind_key(e.actor)
            if best == nil or hp > best_hp or (hp == best_hp and kind < best_kind) then
                best, best_hp, best_kind = e.actor, hp, kind
            end
        end
    end
    return best, best_kind
end

local function add_part(p, time, dealt)
    add_to(p, "time", time)
    add_to(p, "dealt", dealt)
end

local function add_fight(p, time, dealt)
    p.fights = p.fights + 1
    add_part(p, time, dealt)
end

local function member_row(sum, id, actor)
    local r = sum.actors[id]
    if r == nil then
        r = { skills = {}, taken_from = {}, taken_by = {},
            session = { time = 0, party = 0, boss = { time = 0, dealt = 0 }, rest = { time = 0, dealt = 0 } } }
        sum.actors[id] = r
    end
    local before = r.actor
    r.actor = named(actor, id)
    if before ~= nil and shown_name(actor) == nil then r.actor.name = before.name end
    return r
end

local function says_what(ref)
    return ref ~= nil and (ref.id ~= nil or ref.normal == true)
end

local function add_skill(skills, raw, sk)
    local s = skills[raw]
    if s == nil then
        s = { hits = 0, total = 0, max = 0, lead = 0 }
        skills[raw] = s
    end
    local known, had = says_what(sk.ref), says_what(s.ref)
    if (known and not had) or (known == had and sk.hits > s.lead) then s.ref, s.lead = sk.ref, sk.hits end
    s.hits, s.total, s.max = s.hits + sk.hits, s.total + sk.total, math.max(s.max, sk.max)
end

-- What a member did and took in one fight; ids: actor key of the fight -> row id; phases: the fight's Fight.phases.
local function add_stats(r, stats, ids, phases)
    for k, v in pairs(stats) do
        if type(v) == "number" then add_to(r, k, v) end
    end
    for raw, sk in pairs(stats.skills) do add_skill(r.skills, raw, sk) end
    local met = {}
    for key, amount in pairs(stats.taken_from) do
        local id, one = ids[key] or key, phases[key] or key
        add_to(r.taken_from, id, amount)
        if amount > 0 and not met[one] then
            met[one] = true
            add_to(r.taken_by, id, 1)
        end
    end
end

local function add_heals(into, heals, ids)
    for healer, by_target in pairs(heals or {}) do
        for target, by_source in pairs(by_target) do
            local cells = table_in(table_in(into, ids[healer] or healer), ids[target] or target)
            for source, cell in pairs(by_source) do
                local c = table_in(cells, source)
                add_to(c, "amount", cell.amount)
                add_to(c, "n", cell.n)
            end
        end
    end
end

local function add(sum, fight)
    local snap = fight.snap
    local time, ids, here, dealt = math.max(LEAST_TIME, snap.duration), {}, {}, 0
    local phases = Fight.phases(snap)
    for key, stats in pairs(snap.actors) do ids[key] = row_id(stats.actor) end
    for key, stats in pairs(snap.actors) do
        local actor, id = stats.actor, ids[key]
        if PARTY[actor.kind] then
            add_stats(member_row(sum, id, actor), stats, ids, phases)
            here[id], dealt = (here[id] or 0) + stats.dealt, dealt + stats.dealt
        elseif sum.actors[id] == nil then
            sum.actors[id] = { actor = named(actor, id) }
        end
    end
    for _, actor in ipairs(fight.party) do
        local id = row_id(actor)
        if snap.actors[actor.key] == nil and here[id] == nil then
            member_row(sum, id, actor)
            here[id] = 0
        end
    end
    add_heals(sum.detail.heals, snap.detail and snap.detail.heals, ids)
    local boss, kind = boss_of(snap)
    local side = boss and "boss" or "rest"
    for id, own in pairs(here) do
        local s = sum.actors[id].session
        s.time, s.party = s.time + time, s.party + dealt
        add_part(s[side], time, own)
    end
    local all = sum.session
    add_fight(all, time, dealt)
    add_fight(all[side], time, dealt)
    if boss then
        local b = all.bosses[kind]
        if b == nil then
            b = part()
            b.actor = named(boss, kind)
            all.bosses[kind] = b
        end
        add_fight(b, time, dealt)
    end
    sum.duration = all.time
end

-- Adds the sum `from` to `into`; `from` is of no use after it.
local function add_sum(into, from)
    for k, v in pairs(from) do
        local had = into[k]
        if had == nil or k == "actor" or (k == "ref" and not says_what(had)) then
            into[k] = v
        elseif type(v) == "number" then
            into[k] = MOST[k] and math.max(had, v) or had + v
        elseif k ~= "ref" then
            add_sum(had, v)
        end
    end
end

-- Two pages turned out to be one character's: `into` gets the fights of `from`.
local function join(into, from)
    local older, newer = into.last, from.last
    if older ~= nil and (newer == nil or older.snap.t1 > newer.snap.t1) then older, newer = newer, older end
    if older ~= nil then add(into.sum, older) end
    add_sum(into.sum, from.sum)
    into.last, into.emptied, into.whole = newer, from.emptied or into.emptied, nil
end

local function drop(pages, page)
    for i, p in ipairs(pages) do
        if p == page then return table.remove(pages, i) end
    end
end

-- The page of this player, the one used last from here on.
local function page_of(self, player)
    local pages = self.pages
    local real, shown = player and player.real_name, player and shown_name(player)
    if real == nil and shown == nil then return pages[1] end
    local his, unsure
    for _, p in ipairs(pages) do
        if real ~= nil and p.real == real then
            his = p
        elseif unsure == nil and (real == nil or p.real == nil) then
            local nameless = p.real == nil and next(p.shown) == nil
            if nameless or (shown ~= nil and p.shown[shown]) then unsure = p end
        end
    end
    if his ~= nil and unsure ~= nil then join(his, drop(pages, unsure)) end
    local page = his or unsure or new_page()
    drop(pages, page)
    table.insert(pages, 1, page)
    page.real = page.real or real
    if shown ~= nil then page.shown[shown] = true end
    return page
end

-- The player's Actor in a party. nil without one
local function player_in(party)
    for _, actor in ipairs(party or {}) do
        if actor.kind == "player" then return actor end
    end
    return nil
end

-- The one who fought it. A fight that went on in a world made anew can have two Actors of his: the one that has a real
-- name.
local function player_of(snap, party)
    local found
    for _, stats in pairs(snap.actors) do
        local actor = stats.actor
        if actor.kind == "player" and (found == nil or found.real_name == nil) then found = actor end
    end
    return found or player_in(party)
end

-- The page this snapshot is the newest fight of, or was as it started over.
local function page_with(self, snap)
    if snap == nil then return nil end
    for _, p in ipairs(self.pages) do
        if p.emptied == snap or (p.last ~= nil and p.last.snap == snap) then return p end
    end
    return nil
end

function Session:play(party)
    page_of(self, player_in(party))
end

function Session:keep(snap, continued, party)
    local page = page_of(self, player_of(snap, party))
    page = page_with(self, continued) or page
    if continued ~= nil and continued == page.emptied and snap.duration <= continued.duration then
        page.emptied = snap
        return
    end
    local last = page.last
    if last ~= nil and last.snap ~= continued then add(page.sum, last) end
    local there = {}
    -- copied: an Actor changes with the game, and this fight is summed up later
    for i, actor in ipairs(party or {}) do there[i] = named(actor, actor.key) end
    page.last, page.emptied, page.whole = { snap = snap, party = there }, nil, nil
end

function Session:has(snap)
    local page = page_with(self, snap)
    return page ~= nil and page.emptied ~= snap
end

function Session:clear()
    local page = self.pages[1]
    if page.last ~= nil then page.emptied = page.last.snap end
    page.sum, page.last, page.whole = empty_sum(), nil, nil
end

function Session:total()
    local page = self.pages[1]
    if page.last == nil then return nil end
    if page.whole == nil then
        local whole = deep_copy(page.sum)
        add(whole, page.last)
        page.whole = whole
    end
    return page.whole
end

return Session
