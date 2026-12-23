-- The campfire's screen where the meat for the meal is chosen (the GUI ui041901, an app.ui041901; read in the game on
-- 2026-12-23): which meat is under the cursor, what its meal will give, and where the window with the game's own rows
-- of effects is. game/hidden_screens.lua finds this screen with its others, asks each frame whether it is still there
-- and drawn, and only then hands it over. Read-only: every game access under Safe, no hooks, no setters. The game makes
-- its list of effects (Buff_list, BuffListCtrl) anew every frame: it is never touched. The screen does not pause the
-- game.
--
--   CampScreen.hover(s, t, worn) -> Hover | nil
--     s: the screen as hidden_screens.lua keeps it, { gui, comp, els, camp }; t: seconds;
--     worn() -> { [augment's name] = true } | nil   what the player has equipped, nil when it cannot be read
--     Hover = { kind = "camp", screen = "camp", id = the meat's, meal = Meal, anchor = { x, y } }
--       anchor: the top left of the window of effects (PNL_BuffWin) in GUI space, read anew on every call.
--       Meal: the same table while nothing of it changes (not to be changed by the caller):
--         usual: the meal's numbers without an Orienteer (HiddenFood.meal), by which the game shows its rows and their
--           pluses, whoever is in the party;
--         set: the numbers that will be in force, with an Orienteer in the party the stronger ones; nil while the party
--           cannot be read;
--         seconds: how long it lasts, by the player's augment Job03_03 longer; nil while that cannot be read;
--         words = { attack, defence, stamina, max_health }: the game's own text of each row as it shows it, with the
--           pluses; of a number the game has no row for («usual» has 0, `set` not) its word without them; nil for one
--           that cannot be read.
--     nil when the tent is chosen here and not the meat (CampMode 1), while the screen comes and goes and its question
--     is asked over it (FlowNow other than 2, choosing, and 3, on the cancel button), without a meat (Id 0), and when
--     the window or the meal cannot be read. On the cancel button the meat chosen last stays, as the game's card of it
--     does; the list is not asked for its meat then, nor while the number of its row is below 0, as it may be a moment
--     before that step.
--   CampScreen.up(s) -> boolean   whether that screen is there for the player now, for the meat or for the tent: it
--     comes, he chooses, or its question is asked (FlowNow 1 to 4); it can still be drawn once it is closed. false when
--     that cannot be read.
--
-- The party and the augments are asked once when the screen opens, and again every RETRY seconds while one of them
-- cannot be read; a meat's meal and its texts once for each time the screen is opened (the language can change between
-- two). s.camp holds numbers and texts only; the caller drops it when the screen is drawn again.
local Safe = require("DD2DamageMeter/game/safe")
local Elements = require("DD2DamageMeter/game/elements")
local HiddenFood = require("DD2DamageMeter/game/hidden_food")
local HiddenStatsGame = require("DD2DamageMeter/game/hidden_stats")

local CampScreen = {}

local MEAT = 0                         -- CampMode
local COMING, CHOOSING, CANCEL, QUESTION = 1, 2, 3, 4 -- FlowNow
local WINDOW_PATH = { "PNL_Main", "PNL_Control", "PNL_BuffWin" }
local RETRY = 0.5
local MAX_PAWNS = 8
local ORIENTEER = 8                    -- the pawn specialization (PawnDataContext._SubSkill)
local LONGER = "Job03_03"              -- the augment of longer enchantments and boons, a camp meal's too
-- The game's rows in its order, getBuffMessage's kinds 0..3, each with the numbers from which it shows one plus more.
local ROWS = {
    { key = "attack", steps = { 2, 4, 5, 10, 15 } }, { key = "defence", steps = { 2, 3, 5, 10, 15 } },
    { key = "stamina", steps = { 2, 3, 5, 10, 15 } }, { key = "max_health", steps = { 2, 3, 5, 10, 15 } },
}

local function due(last, t)
    return last == nil or t < last or t - last >= RETRY
end

-- Whether one of the living pawns (health above 0) is an Orienteer; nil when that cannot be told. The game's own
-- question (PawnManager.isSubskillEquippedInParty) makes a list, so the pawns are asked one by one.
local function orienteer()
    local pawns = Safe.call(Safe.singleton("app.PawnManager"), "get_PawnCharacterList")
    if math.type(Safe.call(pawns, "get_Count")) ~= "integer" then return nil end
    local all = true
    for _, pawn in ipairs(Safe.list(pawns, MAX_PAWNS)) do
        local hp = pawn and Safe.call(Safe.call(pawn, "get_Hit"), "get_Hp") or nil
        if type(hp) ~= "number" then hp = nil end
        if pawn and (hp == nil or hp > 0) then
            local context = Safe.call(Safe.call(pawn, "get_Human"), "get_PawnDataContext")
            local skill = Safe.enum(Safe.field(context, "_SubSkill"))
            if skill == ORIENTEER and hp ~= nil then return true end
            all = all and skill ~= nil and skill ~= ORIENTEER
        end
    end
    if all then return false end
    return nil
end

-- What the length is multiplied by for this player, nil when it cannot be told.
local function longer(worn)
    local augments = worn()
    if augments == nil then return nil end
    if not augments[LONGER] then return 1 end
    local raw = HiddenStatsGame.augment(LONGER)
    return raw and raw.v1 or nil
end

-- What is known since the screen was opened: { orienteer, longer, tried_at, id, meals }.
local function opened(s, t, worn)
    local c = s.camp
    if c == nil then
        c = { meals = {} }
        s.camp = c
    end
    if (c.orienteer == nil or c.longer == nil) and due(c.tried_at, t) then
        c.tried_at = t
        if c.orienteer == nil then c.orienteer = orienteer() end
        if c.longer == nil then c.longer = longer(worn) end
        c.meals = {}
    end
    return c
end

-- The game's text of the effect `kind` (0..3) with `pluses` of them.
local function text_of(comp, kind, pluses)
    local guid = Safe.call(comp, "getBuffMessage", kind, pluses)
    local text = guid ~= nil and Safe.static("via.gui.message", "get(System.Guid)", guid) or nil
    if type(text) ~= "string" or not text:find("%S") or text:find("^<REF") then return nil end
    return text
end

local function without_pluses(text)
    return text and text:gsub("＋", "+"):gsub("[%s+]+$", ""):match("%S.*") or nil
end

local function words_of(comp, usual)
    local words = {}
    for i, row in ipairs(ROWS) do
        local pluses = 0
        for n, from in ipairs(row.steps) do
            if usual[row.key] >= from then pluses = n end
        end
        words[row.key] = pluses > 0 and text_of(comp, i - 1, pluses) or without_pluses(text_of(comp, i - 1, 1))
    end
    return words
end

local function meal_of(comp, c, id)
    local kept = c.meals[id]
    if kept ~= nil then return kept end
    local meal = HiddenFood.meal(id)
    if meal == nil then return nil end
    local set = nil
    if c.orienteer ~= nil then set = c.orienteer and meal.orienteer or meal.usual end
    kept = { usual = meal.usual, set = set, seconds = c.longer and meal.seconds * c.longer or nil,
             words = words_of(comp, meal.usual) }
    c.meals[id] = kept
    return kept
end

-- The window of effects, looked for again at most every RETRY seconds while it cannot be placed.
local function window_at(s, t)
    local els = s.els
    local x, y = Elements.position(els.window)
    if x == nil and due(els.tried_at, t) then
        local window = Elements.path(Safe.call(s.gui, "get_View"), WINDOW_PATH)
        els = { window = window, tried_at = t }
        s.els = els
        x, y = Elements.position(window)
    end
    if x == nil or not Elements.shown(els.window) then return nil end
    return { x = x, y = y }
end

function CampScreen.up(s)
    local flow = Safe.enum(Safe.field(s.comp, "FlowNow"))
    return flow ~= nil and flow >= COMING and flow <= QUESTION
end

function CampScreen.hover(s, t, worn)
    local flow = Safe.enum(Safe.field(s.comp, "FlowNow"))
    if flow == COMING then s.camp = nil end
    if flow ~= CHOOSING and flow ~= CANCEL or Safe.enum(Safe.field(s.comp, "CampMode")) ~= MEAT then return nil end
    local c = opened(s, t, worn)
    if flow == CHOOSING then
        local list = Safe.field(s.comp, "ListCtrl")
        local row = Safe.enum(Safe.call(list, "get_SelectedIndex"))
        if row == nil or row >= 0 then
            c.id = row and Safe.enum(Safe.field(Safe.call(list, "get_SelectedInfo"), "Id"))
        end
    end
    local meal = c.id and meal_of(s.comp, c, c.id)
    local anchor = meal and window_at(s, t)
    if not anchor then return nil end
    return { kind = "camp", screen = "camp", id = c.id, meal = meal, anchor = anchor }
end

return CampScreen
