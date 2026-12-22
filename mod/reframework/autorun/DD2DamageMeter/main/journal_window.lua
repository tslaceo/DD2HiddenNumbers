-- The journal's window, a part of the entry file (DD2DamageMeter.lua, whose header tells when it opens and what its
-- keys do): its opening and closing, its keys, its models (journal.lua, journal_tabs.lua, view.lua) built when
-- something changed, and its window (ui/journal.lua) with its actions. The functions work on the entry file's state S
-- (S.journal) and settings, as when they were in that file.
--
--   JournalWindow.init(env)   at each load of the entry file, before anything else here is called. env = { S,
--     settings, ctx (the entry file's: { names, i18n } for the models), guard (the entry file's: guard(where, fn,
--     ...)), close_settings (the entry file's: close_settings(t) closes the settings window) }
--   JournalWindow.open_journal(), JournalWindow.close_journal(t), JournalWindow.journal_frame(t)   below
local i18n = require("DD2DamageMeter/i18n")
local View = require("DD2DamageMeter/view")
local Journal = require("DD2DamageMeter/journal")
local JournalTabs = require("DD2DamageMeter/journal_tabs")
local JournalUI = require("DD2DamageMeter/ui/journal")
local Menu = require("DD2DamageMeter/ui/menu")
local draw_failed = require("DD2DamageMeter/main/draw_failed")

local JournalWindow = {}

-- The journal's tabs whose model has a selection (sel), each with the rows of its body the selection picks from (the
-- enemy list's rows, the Skills choices, the chart's bars); the others take no select action.
local SELECTS = {
    enemies = function(body) return type(body.list) == "table" and body.list.rows or nil end,
    skills = function(body) return body.choices end,
    chart = function(body) return body.bars end,
}

-- The entry file's, set by JournalWindow.init: its state, its settings, its models' ctx, its guard and its closing of
-- the settings window.
local S, settings, ctx, guard, close_settings

-- On the fight the summary shows (the selections and pages of another fight are forgotten); the settings window closes,
-- the damage numbers live are forgotten.
local function open_journal()
    if S.settings_window.open then close_settings(S.t) end
    S.numbers:clear()
    local J = S.journal
    if J.index ~= S.history_index then J.sel, J.page = {}, {} end
    J.open, J.index, J.dirty, J.keys = true, S.history_index, true, {}
end

local function close_journal(t)
    local J = S.journal
    J.open, J.keys = false, {}
    S.summary_at = t                          -- the summary's auto-hide counts from here
end

-- The current tab's model of `snap` (nil without a fight).
local function journal_body(tab, snap, sel)
    if snap == nil then return nil end
    if tab == "summary" then return View.summary(snap, ctx) end
    if tab == "enemies" then return Journal.enemies(snap, ctx, sel) end
    local build = JournalTabs[tab]
    if type(build) == "function" then return build(snap, ctx, sel) end
    return nil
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
-- (the window then shows its tabs over an empty header and body).
local function build_journal()
    local J = S.journal
    J.dirty, J.model, J.rows = false, nil, nil
    local count = S.history:count()
    J.index = math.max(1, math.min(J.index, count))
    local snap = S.history:get(J.index)
    local tab = J.tab
    local body = journal_body(tab, snap, J.sel[tab])
    -- the selection as the model clamped it, so that presses past the last row do not build up
    if type(body) == "table" and math.type(body.sel) == "integer" then J.sel[tab] = body.sel end
    local n = selectable(tab, body)
    if n then J.rows = { tab = tab, index = J.index, n = n } end
    J.model = {
        header = Journal.header(snap, ctx, J.index, count),
        body = body,
        hint = i18n.t("journal_hint", Menu.key_name(settings.values.journal_key)),
    }
end

-- The actions of the journal's window or keys (ui/journal.lua); pages = the pages its body took. A new selection is
-- clamped to the rows of the last built body of this tab and fight first, so that Down on the last row changes nothing
-- (a body not built yet clamps it itself). A page change only redraws: no model reads the page.
local function apply_journal(a, pages, t)
    local J = S.journal
    local changed = false
    local tab = J.tab
    if a.tab ~= nil then
        tab = a.tab
    elseif a.tab_step ~= nil and a.tab_step ~= 0 then
        local tabs, at = Journal.TABS, 1
        for i, id in ipairs(tabs) do
            if id == J.tab then at = i end
        end
        tab = tabs[(at - 1 + a.tab_step) % #tabs + 1]
    end
    if tab ~= J.tab then J.tab, J.page[tab], changed = tab, 1, true end
    if a.history ~= nil and a.history ~= 0 then
        local index = math.max(1, math.min(S.history:count(), J.index + a.history))
        if index ~= J.index then J.index, J.page, changed = index, {}, true end
    end
    tab = J.tab
    if SELECTS[tab] then
        local old = J.sel[tab] or 1
        local sel = math.tointeger(a.select) or old
        if a.select_step ~= nil and a.select_step ~= 0 then sel = sel + a.select_step end
        local rows = J.rows
        local n = rows and rows.tab == tab and rows.index == J.index and rows.n or math.huge
        sel = math.max(1, math.min(sel, n))
        if sel ~= old then J.sel[tab], J.page[tab], changed = sel, 1, true end
    end
    if a.page ~= nil and a.page ~= 0 then
        local old = J.page[tab] or 1
        J.page[tab] = math.max(1, math.min(pages, old + a.page))
    end
    if changed then J.dirty = true end
    if a.close then close_journal(t) end
end

-- The open journal in place of the overlay: its keys on their press edges (a key held when it opened counts once it
-- was seen up; none while a key wait holds them back), its models when something changed, its window.
local function journal_frame(t)
    local J = S.journal
    local pressed = {}
    for vk in pairs(JournalUI.KEYS) do
        local down = reframework:is_key_down(vk) == true
        if down and J.keys[vk] == false then pressed[vk] = true end
        J.keys[vk] = down
    end
    if Menu.capturing() then pressed = {} end

    if J.dirty then guard("journal models", build_journal) end
    local m = J.model or {}
    local actions, err = JournalUI.draw({ tab = J.tab, header = m.header, body = m.body, page = J.page[J.tab] or 1,
        hint = m.hint }, settings)
    if err then draw_failed("journal", err) end
    if type(actions) ~= "table" then actions = {} end
    if not err then J.pages = math.max(1, math.tointeger(actions.pages) or 1) end
    -- a smaller window or a larger scale can leave fewer pages than the one kept
    if (J.page[J.tab] or 1) > J.pages then J.page[J.tab] = J.pages end
    apply_journal(actions, J.pages, t)
    apply_journal(JournalUI.key_actions(pressed), J.pages, t)
end

function JournalWindow.init(env)
    S, settings, ctx, guard, close_settings = env.S, env.settings, env.ctx, env.guard, env.close_settings
end

JournalWindow.open_journal, JournalWindow.close_journal, JournalWindow.journal_frame = open_journal, close_journal,
    journal_frame

return JournalWindow
