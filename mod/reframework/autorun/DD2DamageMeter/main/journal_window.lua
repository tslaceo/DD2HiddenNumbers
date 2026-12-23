-- The journal's window, a part of the entry file (DD2DamageMeter.lua, whose header tells when it opens and what its
-- keys do): its opening and closing, its keys, its models (journal.lua, journal_tabs.lua) built when something
-- changed, and its window (ui/journal.lua) with its actions. The functions work on the entry file's state S
-- (S.journal) and settings, as when they were in that file.
--
--   JournalWindow.init(env)   at each load of the entry file, before anything else here is called. env = { S,
--     settings, ctx (the entry file's: { names, i18n, badge } for the models), guard (the entry file's: guard(where,
--     fn, ...)), close_settings, open_settings and keep_ended (the entry file's: close_settings(t) closes the settings
--     window, open_settings(from_journal) opens it, keep_ended() puts a fight whose end is pending into the history) }
--   JournalWindow.open_journal(), JournalWindow.close_journal(t), JournalWindow.journal_frame(t)   below
--   JournalWindow.fight_kept(snap, continued)   a fight's snapshot is in the history: as the newest one, or in the
--     place of `continued`, the entry it had there. With the setting `journal` on it goes into the session's sum too
--     (S.session, session.lua)
--   JournalWindow.sign(vk) -> tag | nil, letters   what is drawn for a key at the bottom of either window: while the
--     gamepad is in use the sign of its button that does the same (main/pad_keys.lua), else the key's own
local Journal = require("DD2DamageMeter/journal")
local JournalTabs = require("DD2DamageMeter/journal_tabs")
local JournalUI = require("DD2DamageMeter/ui/journal")
local Session = require("DD2DamageMeter/session")
local actors = require("DD2DamageMeter/game/actors")
local KeySigns = require("DD2DamageMeter/game/key_signs")
local PadKeys = require("DD2DamageMeter/main/pad_keys")
local Menu = require("DD2DamageMeter/ui/menu")
local draw_failed = require("DD2DamageMeter/main/draw_failed")

local JournalWindow = {}

-- The tabs whose model has a selection (sel), each with the rows of its body the selection picks from; the others take
-- no select action.
local SELECTS = {
    enemies = function(body) return body.rows end,
    skills = function(body) return body.choices end,
}

-- The keys of the journal in letters, where the game has no sign of them or does not draw.
local KEY_NAMES = {
    [0x21] = "PgUp", [0x22] = "PgDn", [0x25] = "Left", [0x26] = "Up", [0x27] = "Right", [0x28] = "Down",
}

-- The entry file's, set by JournalWindow.init: its state, its settings, its models' ctx, its guard and its closing of
-- the settings window, its opening, and the keeping of a fight that just ended.
local S, settings, ctx, guard, close_settings, open_settings, keep_ended

local function sign(vk)
    local tag, letters = PadKeys.sign(vk)
    if tag ~= nil then return tag, letters end
    return KeySigns.tag(vk), KEY_NAMES[vk] or Menu.key_name(vk)
end

-- On the fight the summary shows, or the one that just ended (the selections of another fight are forgotten); the
-- settings window closes, the damage numbers live are forgotten.
local function open_journal()
    if S.settings_window.open then close_settings(S.t) end
    guard("fight that ended", keep_ended)
    S.numbers:clear()
    local J = S.journal
    if J.index ~= S.history_index then J.sel = {} end
    J.open, J.index, J.dirty, J.keys = true, S.history_index, true, {}
end

local function close_journal(t)
    local J = S.journal
    J.open, J.keys = false, {}
    S.summary_at = t                          -- the summary's auto-hide counts from here
end

-- The journal stays on the newest fight (index 1) or on the one it showed: the same place when the fight took its own
-- entry's, else one further down (the oldest left when that one fell out of the history). When that is another fight
-- (index 1, or the one shown fell out), the selections of the one shown before are forgotten.
local function fight_kept(snap, continued)
    local J = S.journal
    J.dirty = true
    if continued == nil then
        local count = S.history:count()
        local index = J.index > 1 and J.index + 1 or 1
        if index == 1 or index > count then J.sel = {} end
        J.index = math.min(index, count)
    end
    if settings.values.journal then S.session:keep(snap, continued, actors.party()) end
end

-- The place of the current tab in Journal.TABS; the first one's for a tab there is no more (an older load's).
local function tab_index(tab)
    for i, id in ipairs(Journal.TABS) do
        if id == tab then return i end
    end
    return 1
end

-- The current tab's model of `snap` (nil without a fight).
local function journal_body(tab, snap, sel)
    if snap == nil then return nil end
    if tab == "enemies" then return Journal.enemies(snap, ctx, sel) end
    return JournalTabs[tab](snap, ctx, sel)
end

-- How many rows the selection of a tab's body can take (SELECTS); nil for a tab without a selection or a body without
-- its rows.
local function selectable(tab, body)
    local rows_of = SELECTS[tab]
    if rows_of == nil or type(body) ~= "table" then return nil end
    local rows = rows_of(body)
    if type(rows) ~= "table" then return nil end
    return #rows
end

-- The models of the open journal. Noted as built first, so a build that raises is not tried again on every frame
-- (the window then shows its tabs over an empty page).
local function build_journal()
    local J = S.journal
    J.dirty, J.model, J.rows = false, nil, nil
    J.tab = Journal.TABS[tab_index(J.tab)]
    local count = S.history:count()
    J.index = math.max(1, math.min(J.index, count))
    local snap = S.history:get(J.index)
    local tab = J.tab
    J.model = { header = Journal.header(snap, ctx, J.index, count) }
    local body = journal_body(tab, snap, J.sel[tab])
    -- the selection as the model clamped it, so that presses past the last row do not build up
    if type(body) == "table" and math.type(body.sel) == "integer" then J.sel[tab] = body.sel end
    local n = selectable(tab, body)
    if n then J.rows = { tab = tab, index = J.index, n = n } end
    J.model.body = body
end

-- The actions of the journal's window or keys (ui/journal.lua). A step stops at the first and the last tab, fight and
-- row: a new selection is clamped to the rows of the last built body of this tab and fight first, so that Down on the
-- last row changes nothing (a body not built yet clamps it itself).
-- One that is going takes none.
local function apply_journal(a, t)
    local J = S.journal
    if not J.open then return end
    local changed = false
    local tab = a.tab
    if tab == nil and a.tab_step ~= nil and a.tab_step ~= 0 then
        local tabs = Journal.TABS
        tab = tabs[math.max(1, math.min(#tabs, tab_index(J.tab) + a.tab_step))]
    end
    if tab ~= nil and tab ~= J.tab then J.tab, changed = tab, true end
    if a.history ~= nil and a.history ~= 0 then
        local index = math.max(1, math.min(S.history:count(), J.index + a.history))
        if index ~= J.index then J.index, J.sel, changed = index, {}, true end
    end
    tab = J.tab
    if SELECTS[tab] then
        local old = J.sel[tab] or 1
        local sel = math.tointeger(a.select) or old
        if a.select_step ~= nil and a.select_step ~= 0 then sel = sel + a.select_step end
        local rows = J.rows
        local n = rows and rows.tab == tab and rows.index == J.index and rows.n or math.huge
        sel = math.max(1, math.min(sel, n))
        if sel ~= old then J.sel[tab], changed = sel, true end
    end
    if changed then J.dirty = true end
    if a.settings then open_settings(true) elseif a.close then close_journal(t) end
end

-- The journal in place of the overlay: its keys on their press edges (a key held when it opened counts once it was seen
-- up; none while a key wait holds them back, and none while it is going), its models when something changed, its
-- window.
local function journal_frame(t)
    local J = S.journal
    local pressed = J.open and PadKeys.pressed(JournalUI.KEYS, J.keys) or {}
    if J.dirty then guard("journal models", build_journal) end
    local m = J.model or {}
    local actions, err = JournalUI.draw({ tab = J.tab, header = m.header, body = m.body, sign = sign }, settings)
    if err then draw_failed("journal", err) end
    if type(actions) == "table" then apply_journal(actions, t) end
    apply_journal(JournalUI.key_actions(pressed), t)
end

function JournalWindow.init(env)
    S, settings, ctx, guard = env.S, env.settings, env.ctx, env.guard
    close_settings, open_settings, keep_ended = env.close_settings, env.open_settings, env.keep_ended
    S.session = S.session or Session.new()
end

JournalWindow.open_journal, JournalWindow.close_journal, JournalWindow.journal_frame = open_journal, close_journal,
    journal_frame
JournalWindow.fight_kept, JournalWindow.sign = fight_kept, sign

return JournalWindow
