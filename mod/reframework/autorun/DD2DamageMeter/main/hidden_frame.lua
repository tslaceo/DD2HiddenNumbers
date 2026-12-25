-- The hidden-stats panel's frame, a part of the entry file (DD2DamageMeter.lua, whose header tells what the panel
-- shows and when): what is hovered on the panel's screens, its meaning and the game's numbers for it, the panel built
-- (hidden_stats_model.lua) and drawn (ui/hidden_stats.lua), and with `debug` on its cost and the line about an anchor
-- that fell back; at the campfire the numbers of the meal under the cursor in the game's own rows (camp_model.lua); and
-- at the guild the price and the rows of the skill chosen (skill_rows.lua) in its card (ui/skill_card.lua).
-- The functions work on the entry file's state S and settings, and what they keep is kept in S
-- (S.hidden_view, S.hidden_cost, S.anchor_told), as when they were in that file.
--
--   HiddenFrame.init(env)   at each load of the entry file, before anything else here is called. env = { S,
--     settings, log_line (the entry file's debug.log line) }. Starts the panel kept and its cost afresh.
--   HiddenFrame.reset()     a new world: the screens found, the game's numbers read and the panel kept are forgotten
--   HiddenFrame.SWITCHES = { [setting] = Hover.kind }   the setting of each part of the hidden stats ("skill" for
--     both kinds of skills)
--   HiddenFrame.wanted() -> boolean   whether any part is on, by the settings now; asked before each frame here
--   HiddenFrame.switched()  a part was switched: the screens found are looked for anew, for the parts on now, and the
--     panel kept is forgotten
--   HiddenFrame.forget_hidden(), HiddenFrame.measured_hidden_stats_frame(t)   below
local i18n = require("DD2DamageMeter/i18n")
local HiddenStatsData = require("DD2DamageMeter/hidden_stats_data")
local HiddenStatsModel = require("DD2DamageMeter/hidden_stats_model")
local CampModel = require("DD2DamageMeter/camp_model")
local SkillRows = require("DD2DamageMeter/skill_rows")
local HiddenStatsGame = require("DD2DamageMeter/game/hidden_stats")
local HiddenFood = require("DD2DamageMeter/game/hidden_food")
local HiddenScreens = require("DD2DamageMeter/game/hidden_screens")
local SkillNumbers = require("DD2DamageMeter/game/skill_numbers")
local HiddenStatsUI = require("DD2DamageMeter/ui/hidden_stats")
local SkillCard = require("DD2DamageMeter/ui/skill_card")
local draw_failed = require("DD2DamageMeter/main/draw_failed")

local HiddenFrame = {}

-- The entry file's, set by HiddenFrame.init: its state, its settings and its debug.log line.
local S, settings, log_line

HiddenFrame.SWITCHES = { hidden_augments = "augment", hidden_skills = "skill", hidden_rings = "ring",
    hidden_gear = "gear", hidden_food = "food", hidden_camp = "camp" }
local parts = {} -- HiddenScreens.current's: the parts on, as of the last HiddenFrame.wanted

-- The hidden-stats panel kept (hidden_stats_frame): what it was built from (kind; id: the augment's name or the item's
-- id; lang; who; raw: the game's numbers as read, the same table while they are; shown: HiddenStatsModel.panel's
-- `shown`, of the character the screen shows) and panel, the Panel built (nil: none for it); of a camp meal kind, id,
-- lang, raw (the Meal) and rows; of a skill kind, id, form, chara_id, lang, read_at and card, SkillRows.card's (nil:
-- none for it); empty while nothing is hovered. forget_hidden starts it afresh.
local function forget_hidden()
    S.hidden_view = {}
end

-- With `debug` on, the hidden-stats panel's cost since it was last logged (log_hidden_cost).
local function hidden_cost()
    return { frames = 0, builds = 0, ms = 0, max = 0, idle = 0, idle_ms = 0, idle_max = 0 }
end

-- "hidden stats frames=212 builds=3 avg=0.041ms max=0.300ms idle=31000 idle_avg=0.004ms idle_max=1.200ms": the
-- frames something was hovered on the panel's screens since the last such line, the panel's builds among them, and
-- hidden_stats_frame's average and largest time on them by os.clock (HiddenScreens.current's included); then the
-- frames before with the setting on and nothing hovered, and their average and largest time (HiddenScreens.current's
-- alone: in play its look through the scene's GUIs every 0.5 s; on one of the screens its reads with
-- nothing to show, such as a sword under the cursor on the item screen). Measured only with `debug` on (see
-- measured_hidden_stats_frame); there are no fights in the menus, so it is written in the first frame nothing is
-- hovered after one or more that had something.
local function log_hidden_cost()
    local c = S.hidden_cost
    local idle_avg = c.idle > 0 and c.idle_ms / c.idle or 0
    log_line(string.format("hidden stats frames=%d builds=%d avg=%.3fms max=%.3fms idle=%d idle_avg=%.3fms "
        .. "idle_max=%.3fms", c.frames, c.builds, c.ms / c.frames, c.max, c.idle, idle_avg, c.idle_max))
    S.hidden_cost = hidden_cost()
end

local BASE_KEYS = { "who", "phys_defence", "magic_defence", "strength", "magic" }
local TOTAL_KEYS = { "phys", "magic", "phys_base", "magic_base", "phys_factor", "magic_factor", "attack", "magic_attack",
    "equipped" }
local CLOCK_KEYS = { "hours", "count", "of", "stored" }

-- Whether two tables (or nils) hold the same values at `keys`.
local function same_values(a, b, keys)
    if a == nil or b == nil then return a == b end
    for _, key in ipairs(keys) do
        if a[key] ~= b[key] then return false end
    end
    return true
end

-- HiddenStatsModel.panel's `shown.total`: the shown character's totals (HiddenScreens.totals(chara_id)) and whether the
-- hovered augment or item is on that character (by HiddenScreens.equipped(chara_id): unknown when that part cannot be
-- read); nil when the totals cannot be read (what is on is not read then).
local function hidden_total(hover)
    local sums = HiddenScreens.totals(hover.chara_id)
    if type(sums) ~= "table" then return nil end
    local on = HiddenScreens.equipped(hover.chara_id)
    local set, key = nil, nil
    if type(on) == "table" then
        if hover.kind == "augment" then set, key = on.augments, hover.name else set, key = on.items, hover.id end
    end
    local equipped = nil
    if type(set) == "table" then equipped = set[key] == true end
    return {
        phys = sums.phys, magic = sums.magic, phys_base = sums.phys_base, magic_base = sums.magic_base,
        phys_factor = sums.phys_factor, magic_factor = sums.magic_factor, attack = sums.attack,
        magic_attack = sums.magic_attack, equipped = equipped,
    }
end

-- HiddenStatsModel.panel's `shown.clock`: the time the hovered food has left where it lies. What is in the bag of one
-- of the party has a clock: one that is not found is unknown (a table without hours). nil for food that lies with
-- nobody of the party: that one may be fresh and have none yet.
local UNREAD = {}
local function clock_of(hover, t)
    local found = HiddenFood.clock(hover.id, hover.owner, t, HiddenScreens.worn)
    if found == nil and hover.owner ~= nil and hover.owner == hover.chara_id then return UNREAD end
    return found
end

-- HiddenStatsModel.panel's `shown`: whose augments or items the screen shows, and of that character's numbers and of
-- the hovered thing's own those the entry's rows take (HiddenStatsModel.needs); nothing else is read.
local function shown_of(hover, entry, t)
    local base, total, health, clock, won = HiddenStatsModel.needs(entry)
    return {
        who = hover.who,
        base = base and hover.who ~= nil and HiddenScreens.base(hover.chara_id) or nil,
        total = total and hidden_total(hover) or nil,
        health = health and HiddenScreens.max_health(hover.chara_id) or nil,
        clock = clock and clock_of(hover, t) or nil,
        won = won and HiddenStatsGame.won() or nil,
    }
end

local function same_shown(a, b)
    return a.who == b.who and a.health == b.health and a.won == b.won and same_values(a.base, b.base, BASE_KEYS)
        and same_values(a.total, b.total, TOTAL_KEYS) and same_values(a.clock, b.clock, CLOCK_KEYS)
end

-- With `debug` on, the first time in a game session a screen's panel is placed by an anchor with a part that fell back
-- to its measured place (Hover.anchor.read), one debug.log line names the parts and the place taken:
-- "hidden stats: items anchor fell back: width (x=1212 y=423 width=470)". Once per screen (S.anchor_told); with
-- `debug` off nothing is written or noted.
local ANCHOR_PARTS = { "x", "y", "width", "line" }
local function tell_anchor(hover)
    local anchor = hover.anchor
    local read = type(anchor) == "table" and anchor.read or nil
    local screen = tostring(hover.screen)
    if not settings.values.debug or type(read) ~= "table" or S.anchor_told[screen] then return end
    local parts = {}
    for _, part in ipairs(ANCHOR_PARTS) do
        if read[part] == false then parts[#parts + 1] = part end
    end
    if #parts == 0 then return end
    S.anchor_told[screen] = true
    local function g(v) return type(v) == "number" and string.format("%g", v) or tostring(v) end
    log_line(string.format("hidden stats: %s anchor fell back: %s (x=%s y=%s width=%s)", screen,
        table.concat(parts, ", "), g(anchor.x), g(anchor.y), g(anchor.width)))
end

-- The meal under the cursor at the campfire (HiddenScreens.current's kind "camp"): its rows built when the meal or the
-- language changed, drawn every frame where the game's window is. Gives what hidden_stats_frame does.
local function camp_frame(hover)
    local V, built, lang = S.hidden_view, false, i18n.lang()
    if V.kind ~= "camp" or V.raw ~= hover.meal or V.lang ~= lang then
        V = { kind = "camp", id = hover.id, lang = lang, raw = hover.meal }
        S.hidden_view, built = V, true
        V.rows = CampModel.rows(hover.meal)
    end
    if not draw_failed.off("campfire") then
        draw_failed.note("campfire", HiddenStatsUI.draw_camp(V.rows, hover.anchor))
    end
    return true, built
end

-- The same line for the place of a skill's card (GuildSkills.current's Place), once for each of the two:
-- "hidden stats: skill place fell back: lines, name".
local PLACE_PARTS = { "x", "y", "lines", "line", "bottom" }
local function tell_place(hover)
    if not settings.values.debug or S.anchor_told[hover.kind] then return end
    local place, missing = hover.place, {}
    for _, part in ipairs(PLACE_PARTS) do
        if place[part] == nil then missing[#missing + 1] = part end
    end
    if not (place.name.x and place.name.y and place.name.w) then missing[#missing + 1] = "name" end
    if #missing == 0 then return end
    S.anchor_told[hover.kind] = true
    log_line("hidden stats: " .. hover.kind .. " place fell back: " .. table.concat(missing, ", "))
end

-- The skill whose card the guild shows (HiddenScreens.current's kinds "skill" and "core"): its price and its rows, by
-- the game's numbers read when another skill, form or character is shown and every REREAD seconds after that, and built
-- anew then or when the language changed; drawn every frame where that card is. Gives what hidden_stats_frame does.
local REREAD = 0.5
local function skill_frame(hover, t)
    local V, built, lang = S.hidden_view, false, i18n.lang()
    if V.kind ~= hover.kind or V.id ~= hover.id or V.form ~= hover.form or V.chara_id ~= hover.chara_id
            or V.lang ~= lang or t < V.read_at or t - V.read_at >= REREAD then
        -- noted first: a build that raises is not tried again on every frame
        V = { kind = hover.kind, id = hover.id, form = hover.form, chara_id = hover.chara_id, lang = lang, read_at = t }
        S.hidden_view, built = V, true
        V.card = SkillRows.card(V.kind, V.id, V.form, SkillNumbers.read(V.kind, V.id, V.form, V.chara_id))
    end
    if V.card ~= nil and not draw_failed.off("skills") then
        draw_failed.note("skills", SkillCard.draw(V.card, hover.place))
        tell_place(hover)
    end
    return true, built
end

-- The hidden-stats panel this frame, paused or not: what is hovered on the guild's augments screen, the item screen or
-- the equipment screen (HiddenScreens.current, for the parts that are on), its meaning (HiddenStatsData), the game's
-- numbers for it (HiddenStatsGame; a ring's by the vocation of the character the screen shows, a Warfarer's by the
-- weapon in hand (HiddenScreens.ring_job), by none on the item screen while whose it is is unknown; a weapon's, an
-- armour's and food's (HiddenFood) are the same for all) and what the entry's rows take of that character's numbers and
-- of the very thing's: the time that food has left, the wins with a ring (shown_of; a base is not read while whose it
-- is is unknown). The Panel is built again only when one of them (what shown_of gives by its values) or the language
-- changed, and drawn every frame by the game's description (Hover.anchor), not while the card there has no place for
-- it (no anchor).
-- Gives whether something was hovered and whether the panel was built.
local function hidden_stats_frame(t)
    local hover = HiddenScreens.current(t, parts)
    if hover == nil then
        if next(S.hidden_view) ~= nil then forget_hidden() end
        return false, false
    end
    local kind, id, entry, raw = hover.kind, nil, nil, nil
    if kind == "camp" then return camp_frame(hover) end
    if kind == "skill" or kind == "core" then return skill_frame(hover, t) end
    if kind == "augment" then
        id = hover.name
        entry = HiddenStatsData.augment(id)
        if entry and entry.lines then raw = HiddenStatsGame.augment(id) end
    elseif kind == "ring" then
        id = hover.id
        entry = HiddenStatsData.ring(id)
        if entry and entry.lines then
            -- a ring of no one known on the item screen gets no vocation: its per-vocation rows are left out
            -- rather than the player's shown, and a ring whose only rows hang on the vocation (Special 58, ring
            -- 10232) then shows no panel at all. Elsewhere an unknown character still falls back to his, as before;
            -- and a character known whose vocation cannot be read (its calculator has no Human) falls back to his
            -- through HiddenScreens.ring_job on every screen, the item screen now too (older behaviour, left as it is)
            local job = nil
            if hover.chara_id ~= nil or hover.screen ~= "items" then
                job = HiddenScreens.ring_job(hover.chara_id)
            end
            raw = HiddenStatsGame.ring(id, job)
        end
    elseif kind == "gear" then
        id = hover.id
        entry = HiddenStatsData.gear(id)
        if entry and entry.rows then raw = HiddenStatsGame.gear(id) end
    elseif kind == "food" then
        id = hover.id
        entry = HiddenStatsData.food(id)
        if entry then raw = HiddenFood.food(id) end
    end
    local shown, lang = shown_of(hover, entry, t), i18n.lang()
    local V, built = S.hidden_view, false
    if V.kind ~= kind or V.id ~= id or V.lang ~= lang or V.raw ~= raw or not same_shown(V.shown, shown) then
        -- noted first: a build that raises is not tried again on every frame
        V = { kind = kind, id = id, lang = lang, raw = raw, shown = shown }
        S.hidden_view, built = V, true
        V.panel = HiddenStatsModel.panel(entry, raw, shown)
    end
    if V.panel ~= nil and not draw_failed.off("hidden stats") then
        draw_failed.note("hidden stats", HiddenStatsUI.draw(V.panel, hover.anchor))
        tell_anchor(hover)
    end
    return true, built
end

-- hidden_stats_frame; with `debug` on, its time by os.clock in every frame, for log_hidden_cost: on the frames
-- something is hovered, else on the idle ones; the first idle frame after one or more hovered ones writes the line.
local function measured_hidden_stats_frame(t)
    if not settings.values.debug then
        hidden_stats_frame(t)
        return
    end
    local c0 = os.clock()
    local shown, built = hidden_stats_frame(t)
    local ms, c = (os.clock() - c0) * 1000, S.hidden_cost
    if shown then
        c.frames, c.ms, c.max = c.frames + 1, c.ms + ms, math.max(c.max, ms)
        if built then c.builds = c.builds + 1 end
        return
    end
    if c.frames > 0 then
        log_hidden_cost()
        c = S.hidden_cost
    end
    c.idle, c.idle_ms, c.idle_max = c.idle + 1, c.idle_ms + ms, math.max(c.idle_max, ms)
end

function HiddenFrame.init(env)
    S, settings, log_line = env.S, env.settings, env.log_line
    forget_hidden()
    S.hidden_cost = hidden_cost()
    -- With `debug` on, the screens whose fallen-back anchor debug.log has told in this game session (tell_anchor).
    S.anchor_told = S.anchor_told or {}
end

function HiddenFrame.wanted()
    local any = false
    for key, kind in pairs(HiddenFrame.SWITCHES) do
        parts[kind] = settings.values[key]
        any = any or parts[kind]
    end
    return any
end

function HiddenFrame.switched()
    HiddenScreens.forget()
    forget_hidden()
end

function HiddenFrame.reset()
    HiddenScreens.reset()
    HiddenStatsGame.reset()
    HiddenFood.reset()
    SkillNumbers.reset()
    forget_hidden()
end

HiddenFrame.forget_hidden, HiddenFrame.measured_hidden_stats_frame = forget_hidden, measured_hidden_stats_frame

return HiddenFrame
