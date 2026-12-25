-- The skill whose card the guild's screen shows (ui040101_00, an app.ui040101_00; its tabs of weapon skills and of core
-- skills), its form and whose it is, and where the parts of that card are. game/hidden_screens.lua finds this screen
-- for the augments too, asks each frame whether it is still there and drawn, and only then hands it over. Read-only:
-- every game access under Safe, no hooks, no setters.
--
--   GuildSkills.current(s, t, chara) -> Hover | nil
--     s: the screen as hidden_screens.lua keeps it, { gui, comp, skills }; t: seconds; chara(s) -> the CharacterID
--     chosen in the screen's row of characters, nil when it cannot be read
--     Hover = { kind, id, form, chara_id, screen = "augments", place = Place }
--       kind "skill": a weapon skill, id its app.HumanCustomSkillID, form 1, 2 or 3 as it is leafed to. By what the
--         game filled the card with (MovieSkillId, MovieSkillLv), not by the list beside it: among the skills in the
--         slots the card is that of the slot under the cursor, and the list stays where it was. Nor by the form it
--         leafs from (DispLvIndex, from 0): with the question whether to buy that one goes back to the row's own form,
--         and the card keeps the text of the form leafed to. It tells the third form alone: the game's data give that
--         one the level 1 or 2, and no skill shown with a third form is still to be bought.
--       kind "core": a core skill, id its app.HumanNormalSkillID, form 1. By the list's chosen row, which the card is
--         filled from; the row's own Id is -1 there, the skill's is in its NormalSkill.
--     Place: in GUI space (1920 x 1080, across stretched with the display), read anew on every call; a part that
--       cannot be read is nil:
--       x, y: the top left of the hint of the keys, the last text of the card; lines: how many lines it has. The game
--         breaks it only where its text says so, and squeezes a line too long, so the lines are the text's own; without
--         their number, by the height it is laid out to;
--       line = { x, w }: where the line over that hint begins and how long it is drawn;
--       bottom: the y of what comes next under the hint, the header of the skills in the slots, at the core skills the
--         card's last line;
--       name = { x, y, w }: the middle of the skill's name and its width.
--     nil in the steps of the screen without such a card (FlowNow: its tabs are chosen, a vocation or an augment is, a
--     menu lies over it, it comes or goes): the card is empty then or keeps its last text. nil too for an empty slot,
--     and when the step, the skill or its form cannot be read.
--
-- The line and what is under the hint stay where they are from it: they are looked for once for each of the two cards
-- while the screen stays drawn, and again every RETRY seconds while one of them is missing. s.skills holds their
-- distances from the hint, numbers alone; the caller drops it when the screen is drawn again.
local Safe = require("DD2DamageMeter/game/safe")
local Elements = require("DD2DamageMeter/game/elements")

local GuildSkills = {}

local RETRY = 0.5
local LINE_H = 30                      -- of the hint, in its font of 20
local THIRD = 2                        -- DispLvIndex at a third form
local CORE_ROW = 2                     -- app.ui040101_00.ContentsType NormalSkill

local WEAPON = { kind = "skill", name = "_TxtCustomInfoName", hint = "_TxtCustomKeyInfo",
    line = { "PNL_Main", "PNL_Control", "PNL_CustomSet", "mat_Line01" },
    under = { "PNL_Main", "PNL_Control", "PNL_CustomSet", "PNL_TitleBG" } }
local CORE = { kind = "core", name = "_TxtNormalInfoName", hint = "_TxtNormalKeyInfo",
    line = { "PNL_Main", "PNL_Control", "PNL_NormalSet", "mat_Line01" },
    under = { "PNL_Main", "PNL_Control", "PNL_NormalSet", "mat_Line02" } }
-- By the screen's step (app.ui040101_00.FlowId): the list, the question whether to buy, the wait for what was bought;
-- and for weapon skills the question whether to set it, and the slots.
local CARDS = { [8] = CORE, [9] = CORE, [19] = CORE,
    [10] = WEAPON, [11] = WEAPON, [12] = WEAPON, [20] = WEAPON, [22] = WEAPON }

local function above_0(v) return type(v) == "number" and v > 0 and v < math.huge end

local function v_w(v) return v.w end
local function v_h(v) return v.h end

-- How large a text is laid out: w, h, each nil unless a number above 0.
local function text_size(el)
    local size = Safe.call(el, "get_DisplaySize")
    if size == nil then return nil, nil end
    local w, h = Safe.try(v_w, size), Safe.try(v_h, size)
    return above_0(w) and w or nil, above_0(h) and h or nil
end

local function lines_of(hint)
    local n = Safe.call(hint, "get_LineCount")
    if math.type(n) == "integer" and n > 0 then return n end
    local _, h = text_size(hint)
    return h and math.max(1, math.floor(h / LINE_H + 0.5)) or nil
end

local function skill_of(comp, card)
    local id, form
    if card == WEAPON then
        local index = Safe.enum(Safe.field(comp, "DispLvIndex"))
        id = Safe.enum(Safe.field(comp, "MovieSkillId"))
        if index == THIRD then
            form = 3
        elseif index == 0 or index == 1 then
            form = Safe.enum(Safe.field(comp, "MovieSkillLv"))
            if form ~= 1 and form ~= 2 then return nil end
        end
    else
        local row = Safe.call(Safe.field(comp, "_Main_ContentsListCtrl"), "get_SelectedInfo")
        if Safe.enum(Safe.field(row, "ContenstsType")) ~= CORE_ROW then return nil end
        id, form = Safe.enum(Safe.field(Safe.field(row, "NormalSkill"), "SkillID")), 1
    end
    if id == nil or id <= 0 or form == nil then return nil end
    return id, form
end

-- What hangs on the hint at x, y: { line = { x, w }, under }, the line's distance across and the other's down from it.
local function distances(s, t, card, x, y)
    s.skills = s.skills or {}
    local d = s.skills[card.kind]
    if d ~= nil and (d.line and d.under or t >= d.tried_at and t - d.tried_at < RETRY) then return d end
    d = { tried_at = t }
    local view = Safe.call(s.gui, "get_View")
    local line, _, under = Elements.path(view, card.line), nil, nil
    local line_x, line_w = Elements.position(line), Elements.size(line)
    if line_x ~= nil and line_w ~= nil then d.line = { x = line_x - x, w = line_w } end
    _, under = Elements.position(Elements.path(view, card.under))
    if under ~= nil then d.under = under - y end
    s.skills[card.kind] = d
    return d
end

local function place_of(s, t, card, hint)
    local x, y = Elements.position(hint)
    local name = Safe.field(s.comp, card.name)
    local name_x, name_y = Elements.position(name)
    local place = { x = x, y = y, lines = lines_of(hint), name = { x = name_x, y = name_y, w = (text_size(name)) } }
    if x ~= nil then
        local d = distances(s, t, card, x, y)
        if d.line then place.line = { x = x + d.line.x, w = d.line.w } end
        if d.under then place.bottom = y + d.under end
    end
    return place
end

function GuildSkills.current(s, t, chara)
    local card = CARDS[Safe.enum(Safe.field(s.comp, "_FlowNow"))]
    if card == nil then return nil end
    local id, form = skill_of(s.comp, card)
    if id == nil then return nil end
    local hint = Safe.field(s.comp, card.hint)
    if not Elements.shown(hint) then return nil end
    return { kind = card.kind, id = id, form = form, chara_id = chara(s), screen = s.screen,
             place = place_of(s, t, card, hint) }
end

return GuildSkills
