-- The three screens the hidden-stats panel stands by (the guild's augments screen, the item screen and the
-- equipment screen; read in the game on 2026-11-06, whose on the item screen on 2026-11-08, the card of a weapon and of
-- armour on both on 2026-12-23): which one is shown, what is hovered there, whose it is and where the panel goes; and a
-- character's base stats. The campfire's screen is found and watched here with them, and read by game/camp_screen.lua;
-- so is the guild's while it shows a skill, by game/guild_skills.lua.
-- Read-only: every game access under Safe or pcall, no hooks, no setters; never raises.
--
-- Each screen is a via.gui.GUI whose GameObject has the screen's name, shown while its get_DrawSelf() is true, with an
-- app.<name> component:
--   ui060301_00 "items"      the item screen, the party's bags (one tab each), and the storage chest's too (the
--                            component's DispType, an app.ui060301_00.SelectType, is 0 Inventry for the bags and
--                            3 Warehouse_Out for taking from the chest; not read). Whose: the owner of the bag the
--                            hovered item is in, its Storage's _CharaId (app.CharacterID: 2891076981, the player, in
--                            his bag; 2283028347, a pawn, in hers); else, for an item of no one's (in the chest its
--                            _CharaId is 65535, the chest's own, as is the component's CharaList[4].CharaId), the
--                            character selected on the left, the one the item would go to: the component's CharaTab
--                            (app.GUIBase.CharaChangeRef) get_SelectedCharaID() (Z / C switch; 2891076981 with the
--                            player selected, 2283028347 after C); each taken only when it has a calculator (a party
--                            member's: see base);
--   ui060401_00 "equipment"  the equipment-change screen: the component's DispCharaId (app.CharacterID) is the one
--                            shown (Z / C switch);
--     on both, the hovered item is the component's ItemGrid._ItemCtrl:get_SelectedInfo().Storage:get_ItemId();
--   ui040101_00 "augments"   the guild's augments screen: the hovered augment is told by its description only:
--     _TxtAbilityInfo's get_Message(), whitespace normalised (every run of it one space, none at the ends), matched
--     against the static app.GUIBase.getAbilityDetail(id) of the 52 augments Job01_00 .. Job09_04, Job10_00 ..
--     Job10_06 (app.HumanAbilityID), normalised the same way; whose: _CharaTab:get_SelectedCharaID(). Only while the
--     Augments panel is shown: _PnlAbilityRoot (PNL_AbilitySet) and _TxtAbilityInfo each answer
--     get_ActualVisible(), else get_Visible(), not false (one that cannot be read counts as shown); on the other tabs
--     the description keeps its last text. In its steps with a skill's card it is GuildSkills.current's;
--   ui041901 "camp"          the campfire's choice of meat.
--
--   HiddenScreens.current(t, parts) -> Hover | nil   (t: seconds)
--     parts = { [Hover.kind] = true }: the kinds wanted (nil: all). A screen that has none of them is neither looked
--     for nor asked, and a thing of another kind is told by its id alone. When they change the caller calls forget.
--     At the campfire CampScreen.hover's, { kind = "camp", ... }; for a skill at the guild GuildSkills.current's,
--     { kind = "skill" | "core", ... }, wanted as the part "skill" both; on the three for anything else
--     Hover = { kind = "augment", name = "Job05_00" } | { kind = "ring", id = 3502 } | { kind = "gear", id = 1010 }
--       (a weapon or armour with an entry in hidden_stats_data.lua) | { kind = "food", id = 1 } (food, a potion or an
--       extract with one), each with
--       screen = "augments" | "items" | "equipment";
--       chara_id: the shown character's app.CharacterID as a non-negative integer (the item screen: the bag's
--         owner, else the character selected), nil when it cannot be read; on the item screen also when neither
--         is a party member's: never the player's unless one of the two says so;
--       owner: of food, whose bag it lies in, its Storage's _CharaId as such an integer: 65535 in the storage chest;
--         nil when it cannot be read;
--       who = "player" when chara_id is the player's (app.CharacterManager:get_ManualPlayer()'s get_CharaID(), else
--         its <CharaID>k__BackingField), "pawn" when it is another's; nil when either id cannot be read (on the item
--         screen also when chara_id is nil);
--       anchor = { x, y, width, up, bottom, section, read } in GUI space (1920 x 1080), where the panel goes, each part
--         read anew on every call, but a part read from a scroll list's row (the item screens' y, the guild's width:
--         see below) and from the card's last line; nil while the game's card has no place for it (see section):
--         the item screens: x = /PNL_Main/PNL_Control/PNL_ItemInfo/PNL_Control/txt_Name's global x, y = the
--           first storage row's (PNL_ItemInfo/PNL_Control/SCL_PartyList/PNL_Party00/txt_StorageNum) global y + 40, for
--           a weapon or armour section.y; width = PNL_ItemInfo's get_Size().w; up nil: the panel goes under y, and
--           ends above bottom = 974, where the hints of the keys begin;
--         the guild: x = _TxtAbilityInfo's global x; y = the top of the «Используемые усилители» header's bar:
--           /PNL_Main/PNL_Control/PNL_AbilitySet/PNL_TitleBG/s9g_Bg's global y less half its get_Size().h, else
--           PNL_TitleBG's global y; width = the right edge of the table of equipped augments less x (x as
--           given, a fallback one too): the table's first row's HitArea
--           /PNL_Main/PNL_Control/PNL_AbilitySet/SCL_AbList/ITM_List/hit_List, its global x + get_Size().w, the
--           panel's right edge thus the table's; up = true: the panel's bottom goes above y and it grows upwards;
--         a part that cannot be read takes the place measured in the game: x 1212, the row's
--           y 383 and width 470 on the item screens; x 967.4, y 567 and width 523 at the guild (the guild's width
--           too when it is not a positive finite number);
--         section = { x, y, line }: where the panel goes as one more section of the game's own block
--             (ui/hidden_section.lua):
--           the item screens: the block's left end, its panel's global x (1193.7), and the y of its last line, under
--             which the section hangs: the lowest of the lines across it (via.gui.Material mat_Line.., ACROSS wide at
--             least, not turned, shown) among the children of the panel and of the panels shown under it. A ring's card
--             and food's is PNL_ItemInfo. A weapon's and an armour's goes on under it in a second panel, a sibling of
--             that one (LOWER: PNL_EQinfo on the item screen, PNL_Info on the equipment screen; its last line at 888,
--             at 950 under special skills): theirs is that panel, and while it is hidden (the card is still another
--             thing's) they have no anchor. The line is read when the hover changes and for half a second after
--             (LINE_READS), only its numbers kept; else y is the storage row's y + 25 (408), for the lower part 888;
--             line = { x, w }: where that line begins and how long it is drawn, nil when not read. x goes with the
--             card, which slides to the left for its page of skills: the panel's own on every call and the line's
--             kept distance from it;
--           the guild: _TxtAbilityInfo's global x and the y of the line the header of the equipped augments begins
--             with, over which the section stands: PNL_TitleBG's global y (567);
--         read = { x, y, width, line }: each true when that part was read by its rule, false when it fell back
--           (the guild's y from PNL_TitleBG is a fallback too); line: section.y's;
--         the two scroll lists' rows (the first storage row, the equipped table's first row) are not kept, as the
--           game can rebuild a list's rows while its screen stays drawn: the number taken from one (the row's y, the
--           table's right edge) is read from the drawn screen when the hover changes (the screen, the thing, whose)
--           or the screen is drawn again, and again at most every SCAN_EVERY seconds while it cannot be read; the
--           number is kept for that hover, the row is not.
--     nil when none of the screens wanted is drawn, when nothing is hovered (no item, an id of 0 or less, an empty or
--     unmatched description), when the guild's Augments panel or its description is not shown, when the hovered item
--     has no entry as a weapon or armour (HiddenStatsData.gear) or as food (HiddenStatsData.food) and is no ring
--     (HiddenStatsGame.ring(id, HiddenScreens.job()) gives nil for it), or for a t that is not a finite number.
--   HiddenScreens.base(chara_id) -> Base | nil
--     Base = { who, phys_defence, magic_defence, strength, magic }: the numbers in brackets on the status screen of
--     that character, read anew on each call from app.CharacterManager:get_PlayerStatusCalculatorHolder()'s
--     Calculators (a Dictionary<app.CharacterID, app.PlayerStatusCalculator>: the player and the pawns), the entry
--     whose key is chara_id, found by its enumerator (KeyValuePair key / value, else get_Key / get_Value), else by
--     ContainsKey / get_Item: calcBasicAttackDefence()'s <BasicDefence>, <BasicMagicDefence>, <BasicAttack> and
--     <BasicMagicAttack> k__BackingFields (a calc* method computes and returns; it sets nothing). who as Hover's.
--     nil when chara_id is not a number, has no calculator, or any of the four is not a finite number: never another
--     character's numbers.
--   HiddenScreens.calculator(chara_id) -> app.PlayerStatusCalculator | nil   the calculator base() reads for that
--     character, found as base() finds it (game/stat_check.lua reads the player's); nil when chara_id is not a number
--     or has none.
--   HiddenScreens.player_id() -> integer | nil   the player's app.CharacterID as Hover's chara_id gives it.
--   HiddenScreens.totals(chara_id) -> { phys, magic, phys_base, magic_base, phys_factor, magic_factor, attack,
--       magic_attack } | nil
--     phys, magic: that character's defence and magick defence as the status screen shows them before its floor, read
--     anew on each call from the calculator base() reads for it:
--     calcAttackDefenceWithEquipmentAndBuff()'s <BasicDefence> + <AdditionalDefence> + <ArmorDefence> and the same
--     three of MagicDefence (k__BackingFields; in the game 380 + 159 + 1106 = 1645, the screen's «1645 (380)»); each
--     nil when one of its three is not a finite number; nil when chara_id is not a number, has no calculator or no
--     struct, or nothing below can be read: never another character's. What else the game's damage step takes from that
--     struct, each nil when it is not a finite number: phys_base, magic_base: the <BasicDefence> and
--     <BasicMagicDefence> in the totals; phys_factor, magic_factor: <PhysicalDefenceMultipleFactor> and
--     <MagicalDefenceMultipleFactor>, 1 without a buff or armour that changes it. attack, magic_attack: the two attacks
--     as the status screen shows them with the weapon in hand: <BasicAttack> + <AdditionalAttack> + the weapon's
--     (<RightWeaponAttack>, the left hand's when the right has none; a pair's once; in the game 420 + 0 + 1261, the
--     screen's «1681 (420)»), the same of MagicAttack; nil when a part is not a finite number, and when the two hands
--     have different attacks: which of them the screen counts is not known.
--   HiddenScreens.max_health(chara_id) -> number | nil   that character's max health with the gear and the buffs
--     (calcMaxHPWithEquipmentAndBuff of the same calculator); nil as for base.
--   HiddenScreens.equipped(chara_id) -> { augments, items } | nil   what that character has on, read anew; a
--     part is nil, unknown, unless it was read whole (what is not read is never taken as "not on"):
--     augments = { [name] = true }: HiddenScreens.augments of its Human's <AbilityContext>k__BackingField for its
--       Human's vocation (get_JobContext().CurrentJob); the Human is the player's get_ManualPlayer():get_Human() when
--       chara_id is the player's (as game/stat_check.lua reads it), else (and when that gives none) the calculator's
--       Human field, never another character's; nil when the Human, its vocation (None too) or its
--       AbilityContext cannot be read, or the read is not whole: a slot gives no number, or an id other than 0 has
--       no name in app.HumanAbilityID;
--     items = { [id] = true }: HiddenScreens.equips of the calculator's getEquipData().Data.Equips; nil when it
--       cannot be read or the read is not whole: an entry cannot be had or gives no id, or the array is longer than
--       MAX_EQUIPS;
--     nil when chara_id is not a number.
--   HiddenScreens.worn(chara_id) -> { [name] = true } | nil   that part `augments` alone
--   HiddenScreens.player_augments() -> { [name] = true } | nil   the player's
--   HiddenScreens.augments(context, job) -> { name... } | nil, whole, all_read   the app.HumanAbilityID names
--     ("Job05_00"; an id without a name, its number as text) of an app.AbilityContext's getAbility(job, slot) for
--     slots No0..No6 (app.AbilityContext.AbilitySlot's seven; in the game each answers a number, 0 for an empty one),
--     an empty slot (0) left out, sorted; a slot that gives nothing is left out while another slot can be read; nil
--     when none can be read. whole: every slot gave a number and every id other than 0 has a name; all_read: every
--     slot gave a number (game/stat_check.lua takes the player's only then); both false with nil.
--   HiddenScreens.equips(equips) -> { id... } | nil, whole   the item ids above 0 of an Equips array
--     (app.ItemDefine.StorageData[], a game array: read by get_elements, its get_Item gives nil), in its order, at most
--     MAX_EQUIPS entries; a null entry is an empty slot, an entry that cannot be had or gives no id is left out; nil
--     when the array cannot be read. whole: no entry was left out and the array has at most MAX_EQUIPS entries (false
--     with nil, and when its length cannot be read: then its entries are walked as Safe.items walks them).
--   HiddenScreens.job(chara_id) -> integer | nil   a current vocation (app.Character.JobEnum 1..10):
--     with chara_id, that character's: the Human field of the calculator base() reads for it, get_JobContext()
--     .CurrentJob; without chara_id, or when that cannot be read (no calculator, no Human, None), the player's:
--     get_ManualPlayer():get_Human():get_JobContext().CurrentJob; nil when that is unreadable or None (0) too.
--   HiddenScreens.ring_job(chara_id) -> integer | nil   the vocation the game takes a ring's per-vocation numbers by
--     (HiddenStatsGame.ring's `job`), for the character job() answers for: its vocation, and for a Warfarer (10) that
--     of the weapon in hand, 0 with none: the WeaponJob of the Human's <Chara>k__BackingField (app.Character). The
--     game reads WeaponJob for everyone; the others hold the weapons of their own vocation only. nil when job() gives
--     nil, and for a Warfarer whose WeaponJob cannot be read.
--   HiddenScreens.menu_up() -> boolean   whether one of the two that do not pause the game is there for the player now:
--     the campfire's (CampScreen.up) or the guild's. One look through the scene's GUIs at each call, for those alone,
--     whatever parts current is asked for; nothing is kept, and the screens kept stay as they are. false when it cannot
--     be read.
--   HiddenScreens.reset()   forgets the screens found and the texts read (a new game session)
--   HiddenScreens.forget()  forgets the screens found and their elements, not the texts read; the next call looks at
--     once (the world may be going, a scene change, no player character)
--   HiddenScreens.kept() -> the number of screens kept
--   HiddenScreens.gone() -> the number of screens kept that were dropped because their get_Valid or get_DrawSelf
--     raised (the game destroyed them under the mod), since the mod was loaded; forget and reset leave it
--   HiddenScreens.invalid() -> the number of screens kept that were dropped because their get_Valid gave false (the
--     game destroyed them: a menu closed), since the mod was loaded; forget and reset leave it
--
-- Cost. While none of the screens kept is drawn, the scene's GUIs (via.SceneManager get_CurrentScene,
-- findComponents(via.gui.GUI), at most MAX_GUIS) are looked through at most once every SCAN_EVERY seconds; a look keeps
-- each of the four it finds (of two of one name, the drawn one), and a screen found again at the same address keeps
-- what was found under it. A look asks each GUI its get_Valid (via.Component's, looked up once) before its GameObject,
-- one call more a GUI, and passes over one the game is destroying (without a get_Valid in the game, none); the mod's
-- own GUIs ("HiddenNumbers...") have none of these names and are passed over too. The campfire's screen comes after the
-- other three, and the looks go on while it is drawn.
-- A kept screen stays while it exists: it is forgotten with everything under it when the
-- world may be going (the mod calls forget at each scene-type change and in the first frame without a player
-- character, and does not call current in a frame without one), and dropped when a look does not find it, when its
-- GameObject's get_Valid (via.GameObject's, looked up once: Safe.valid; asked right before its get_DrawSelf, so one
-- call more a kept screen read) gives false (the game destroyed it: counted by invalid, get_DrawSelf not called), or
-- when its get_Valid or get_DrawSelf raises (the game destroyed it under the mod: the last guard, counted by gone).
-- Without a get_Valid in the game, get_DrawSelf alone, as before. Its elements are read only in a frame its
-- get_DrawSelf said it is drawn. The hovered thing, whose and the anchor are read on every call (on the item screen,
-- whose with one or two looks through the calculators, as base looks).
-- The item screens' description elements and the guild's header are found under the GUI's get_View by their names
-- as direct children, the first time the screen is read, and again at most every SCAN_EVERY seconds while one is
-- missing or its position cannot be read; the scroll lists' rows are found the same way each time they are read
-- (at a hover change). The 52 descriptions are read on the first non-empty description, and again
-- when a description matches none of the texts read so far, at most every REREAD_EVERY seconds (the game's language
-- can change); the texts of every language read are kept, so a language read once matches without a read.
local Safe = require("DD2DamageMeter/game/safe")
local Hook = require("DD2DamageMeter/game/hook")
local NamesGame = require("DD2DamageMeter/game/names_game")
local Elements = require("DD2DamageMeter/game/elements")
local HiddenStatsGame = require("DD2DamageMeter/game/hidden_stats")
local CampScreen = require("DD2DamageMeter/game/camp_screen")
local GuildSkills = require("DD2DamageMeter/game/guild_skills")
local HiddenStatsData = require("DD2DamageMeter/hidden_stats_data")

local HiddenScreens = {}

local SCAN_EVERY = 0.5     -- seconds between two looks through the scene's GUIs while no screen kept is drawn
local REREAD_EVERY = 3     -- seconds between two reads of the 52 descriptions on a description that matches none
local MAX_GUIS = 512       -- the scene's first GUIs looked at in one look (game/gauges.lua: the game had 30 to 80)
local MAX_CALCULATORS = 16 -- calculator entries looked at (the game had 4: the player and three pawns)
local MAX_EQUIPS = 32      -- equipment slots looked at
local SLOTS = 6            -- augment slots 0..SLOTS: app.AbilityContext.AbilitySlot No0..No6

local GET_COMPONENT = "getComponent(System.Type)"
local ABILITY_ID = "app.HumanAbilityID"
local GET_DETAIL = "getAbilityDetail(app.HumanAbilityID)"
local GET_ABILITY = "getAbility(app.Character.JobEnum, app.AbilityContext.AbilitySlot)"
local WARFARER = 10              -- app.Character.JobEnum Job10
local ABILITY_CONTEXT = "<AbilityContext>k__BackingField"

local SCREENS = { ui040101_00 = "augments", ui060301_00 = "items", ui060401_00 = "equipment", ui041901 = "camp" }
local ORDER = { "ui040101_00", "ui060301_00", "ui060401_00", "ui041901" }
-- The kinds of things each screen has.
local KINDS = { augments = { "augment", "skill" }, items = { "ring", "gear", "food" }, equipment = { "ring", "gear" },
    camp = { "camp" } }
local ALL = { augment = true, skill = true, ring = true, gear = true, food = true, camp = true }

-- The item screens' elements, each name a direct child of the one before (as read in the game): PNL_ItemInfo under the
-- view, then the description's name and the first storage row under PNL_ItemInfo.
local INFO_PATH = { "PNL_Main", "PNL_Control", "PNL_ItemInfo" }
local NAME_PATH = { "PNL_Control", "txt_Name" }
local ROW_PATH = { "PNL_Control", "SCL_PartyList", "PNL_Party00", "txt_StorageNum" }
local ROW_GAP = 40
-- The lower part of a weapon's or an armour's card, a sibling of PNL_ItemInfo, by the screen.
local LOWER = { items = { "PNL_Main", "PNL_Control", "PNL_EQinfo" },
    equipment = { "PNL_Main", "PNL_Control", "PNL_Info" } }
-- The guild's «Используемые усилители» header (as read in the game): PNL_TitleBG under the view, its bar s9g_Bg
-- (a Scale9Grid, its global position its centre) a direct child of it.
local TITLE_PATH = { "PNL_Main", "PNL_Control", "PNL_AbilitySet", "PNL_TitleBG" }
local BAR = "s9g_Bg"
-- The first row of the guild's table of equipped augments: its via.gui.HitArea, under the view; its global x
-- the table's left edge, x + get_Size().w its right edge (the rows item1 .. item7 have one at the same x and width).
local EQUIPPED_PATH = { "PNL_Main", "PNL_Control", "PNL_AbilitySet", "SCL_AbList", "ITM_List", "hit_List" }
-- Where they were measured in the game (GUI space), for a part that cannot be read
local ITEM_X, ITEM_ROW_Y, ITEM_WIDTH = 1212, 383, 470
local GUILD_X, GUILD_HEADER_Y, GUILD_WIDTH = 967.4, 567, 523
local BLOCK_X = 1193.7     -- the item block's left end
local LOWER_LINE_Y = 888   -- the last line of its lower part
local HINTS_Y = 974        -- where the backing of the key hints at the bottom of the item screens begins
local ROW_TO_LINE = 25     -- from the storage row's y down to the block's last line
-- The item block's lines: via.gui.Material mat_Line00.. of 530 x 3 across it, direct children of its panels (a turned
-- one stands, a shorter one is part of a row).
local LINE, ACROSS = "^mat_Line", 400
local PANEL, PANELS_DEEP = "^PNL_", 3
-- Seconds after the hover changed at which the last line is read: the block is filled for the new thing a little later.
local LINE_READS = { 0, 0.05, 0.2, 0.5 }

local BASE_FIELDS = {
    phys_defence = "<BasicDefence>k__BackingField", magic_defence = "<BasicMagicDefence>k__BackingField",
    strength = "<BasicAttack>k__BackingField", magic = "<BasicMagicAttack>k__BackingField",
}

-- The three parts of each total the status screen shows, of calcAttackDefenceWithEquipmentAndBuff.
local TOTAL_PARTS = {
    phys = { "<BasicDefence>k__BackingField", "<AdditionalDefence>k__BackingField", "<ArmorDefence>k__BackingField" },
    magic = { "<BasicMagicDefence>k__BackingField", "<AdditionalMagicDefence>k__BackingField",
              "<ArmorMagicDefence>k__BackingField" },
}
-- What else of that struct the damage step takes, by totals()'s key.
local DAMAGE_FIELDS = {
    phys_base = "<BasicDefence>k__BackingField", magic_base = "<BasicMagicDefence>k__BackingField",
    phys_factor = "<PhysicalDefenceMultipleFactor>k__BackingField",
    magic_factor = "<MagicalDefenceMultipleFactor>k__BackingField",
}
-- The parts of each attack in that struct but the weapon's, and the attack of the weapon in each hand.
local ATTACK_PARTS = {
    attack = { base = "<BasicAttack>k__BackingField", bonus = "<AdditionalAttack>k__BackingField",
               right = "<RightWeaponAttack>k__BackingField", left = "<LeftWeaponAttack>k__BackingField" },
    magic_attack = { base = "<BasicMagicAttack>k__BackingField", bonus = "<AdditionalMagicAttack>k__BackingField",
                     right = "<RightWeaponMagicAttack>k__BackingField",
                     left = "<LeftWeaponMagicAttack>k__BackingField" },
}

-- The 52 augments: five a vocation, seven the Warfarer's.
local AUGMENTS = {}
for job = 1, 10 do
    for slot = 0, job == 10 and 6 or 4 do AUGMENTS[#AUGMENTS + 1] = string.format("Job%02d_%02d", job, slot) end
end

local screens = {}   -- GUI name -> { screen, gui, go, comp, addr, els, row } of each screen kept; els: the elements
                     -- found, the item screens' { info, name, lower, complete, tried_at }, the guild's { title, bar,
                     -- complete, tried_at }; line: { key, since, reads, tried_at, y, from, w }, the item block's last
                     -- line for the hover `key`: its y, how far from the block's x it begins, its length; row: { key,
                     -- value, tried_at }, the number read from its scroll list's row for the hover `key` (row_value);
                     -- camp: what camp_screen.lua knows since that screen was opened; skills: what guild_skills.lua
                     -- has measured of the cards since it was
local looked_at = nil -- t of the last look through the GUIs
local by_text = {}   -- normalised description -> augment name, false when two augments of one language share it;
                     -- every language read
local read_at = nil  -- t of the last read of the descriptions
local gone = 0       -- screens kept that were dropped because their get_Valid or get_DrawSelf raised, since the mod
                     -- was loaded
local invalid = 0    -- screens kept that were dropped because their get_Valid gave false, since the mod was loaded
local drawn_last = nil -- the screen kept that the last call found drawn (its scroll-list numbers are read anew
                       -- when another one, or none, was)

function HiddenScreens.reset()
    screens, looked_at, by_text, read_at, drawn_last = {}, nil, {}, nil, nil
end

function HiddenScreens.forget()
    screens, looked_at, drawn_last = {}, nil, nil
end

function HiddenScreens.kept()
    local n = 0
    for _ in pairs(screens) do n = n + 1 end
    return n
end

function HiddenScreens.gone()
    return gone
end

function HiddenScreens.invalid()
    return invalid
end

local function finite(v)
    return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
end

local function due(last, t, every)
    return last == nil or t < last or t - last >= every
end

-- whose ---------------------------------------------------------------------------------------------------------------

-- A CharacterID as a non-negative integer: the game's ids pass 2^31 (2891076981), so one given as a signed 32-bit
-- number is turned back. nil for anything else.
local function chara(v)
    local id = Safe.enum(v)
    if id ~= nil and id < 0 and id >= -0x80000000 then id = id + 0x100000000 end
    return id
end

local function manual_player()
    return Safe.call(Safe.singleton("app.CharacterManager"), "get_ManualPlayer")
end

local function player_id()
    local player = manual_player()
    if player == nil then return nil end
    local id = chara(Safe.call(player, "get_CharaID"))
    if id == nil then id = chara(Safe.field(player, "<CharaID>k__BackingField")) end
    return id
end

local function who_of(id)
    if id == nil then return nil end
    local mine = player_id()
    if mine == nil then return nil end
    return id == mine and "player" or "pawn"
end

-- The calculator whose key is `id`: by the dictionary's enumerator, else by ContainsKey / get_Item.
local function calculator_of(dict, id)
    local en = Safe.call(dict, "GetEnumerator")
    if en ~= nil then
        for _ = 1, MAX_CALCULATORS do
            if Safe.call(en, "MoveNext") ~= true then break end
            local kv = Safe.call(en, "get_Current")
            local key = Safe.field(kv, "key")
            if key == nil then key = Safe.call(kv, "get_Key") end
            if chara(key) == id then
                local value = Safe.field(kv, "value")
                if value == nil then value = Safe.call(kv, "get_Value") end
                if value ~= nil then return value end
            end
        end
    end
    if Safe.call(dict, "ContainsKey", id) ~= true then return nil end
    return Safe.call(dict, "get_Item", id)
end

-- The status calculator of the character `id` (a CharacterID as chara() gives it), nil when it has none.
local function calculator(id)
    local holder = Safe.call(Safe.singleton("app.CharacterManager"), "get_PlayerStatusCalculatorHolder")
    local dict = Safe.field(holder, "Calculators")
    if dict == nil then return nil end
    return calculator_of(dict, id)
end

-- A CharacterID read (as chara() takes it) when it is a party member's (one with a calculator), else nil.
local function party(v)
    local id = chara(v)
    if id == nil or calculator(id) == nil then return nil end
    return id
end

-- Whose the item screen's hovered item is: the owner of the bag it is in (its Storage's _CharaId), else, for an item
-- of no one's (the storage chest's), the character selected on the left (CharaTab:get_SelectedCharaID()); each only
-- when it is a party member's; nil when neither is.
local function item_owner(comp, storage)
    local id = party(Safe.field(storage, "_CharaId"))
    if id ~= nil then return id end
    return party(Safe.call(Safe.field(comp, "CharaTab"), "get_SelectedCharaID"))
end

-- the screens ---------------------------------------------------------------------------------------------------------

local function current_scene()
    local manager = Safe.try(sdk.get_native_singleton, "via.SceneManager")
    local td = Safe.type("via.SceneManager")
    if manager == nil or td == nil then return nil end
    return Safe.try(sdk.call_native_func, manager, td, "get_CurrentScene")
end

local function m_elements(arr) return arr:get_elements() end

local function wanted(screen, parts)
    for _, kind in ipairs(KINDS[screen]) do
        if parts[kind] then return true end
    end
    return false
end

-- The screens wanted among the scene's GUIs, by the GUI's name (of two of one name, the first drawn one, else the
-- first), each as `screens` keeps it.
local function in_scene(parts)
    local found = {}
    local gui_type = Safe.try(sdk.typeof, "via.gui.GUI")
    local scene = gui_type ~= nil and current_scene() or nil
    local guis = scene ~= nil and Safe.call(scene, "findComponents(System.Type)", gui_type) or nil
    for _, gui in ipairs(Safe.items(guis ~= nil and Safe.try(m_elements, guis) or nil, MAX_GUIS)) do
        local go = gui and Safe.game_object(gui) or nil
        local name = go ~= nil and Safe.call(go, "get_Name") or nil
        local screen = type(name) == "string" and SCREENS[name] or nil
        if screen and wanted(screen, parts) and not (found[name] and found[name].drawn) then
            local drawn = Safe.call(go, "get_DrawSelf") == true
            if found[name] == nil or drawn then
                local comp_type = Safe.try(sdk.typeof, "app." .. name)
                local comp = comp_type ~= nil and Safe.call(go, GET_COMPONENT, comp_type) or nil
                if comp ~= nil then
                    found[name] = { screen = screen, gui = gui, go = go, comp = comp, addr = Safe.address(go),
                                    drawn = drawn, els = {} }
                end
            end
        end
    end
    return found
end

-- One found again at the address of the one kept stays the one kept.
local function look(t, parts)
    looked_at = t
    local found = in_scene(parts)
    for _, name in ipairs(ORDER) do
        local new, kept = found[name], screens[name]
        if new and kept and new.addr ~= nil and new.addr == kept.addr then new = kept end
        screens[name] = new
    end
end

local function m_call(obj, name) return obj:call(name) end

-- The first kept screen drawn now. Its GameObject is asked get_Valid first (Safe.valid): one no longer valid is
-- dropped without a read (counted by invalid), one whose get_Valid or get_DrawSelf raises is gone and dropped (the last
-- guard, counted by gone).
local function drawn_screen()
    for _, name in ipairs(ORDER) do
        local s = screens[name]
        if s then
            local valid = Safe.valid(s.go)
            if valid == false then
                screens[name] = nil
                invalid = invalid + 1
            else
                local ok, drawn = false, nil
                if valid then ok, drawn = pcall(m_call, s.go, "get_DrawSelf") end
                if not ok then
                    screens[name] = nil
                    gone = gone + 1
                elseif drawn == true then
                    return s
                end
            end
        end
    end
    return nil
end

-- elements ------------------------------------------------------------------------------------------------------------

local child, path, position, size, shown = Elements.child, Elements.path, Elements.position, Elements.size,
    Elements.shown

-- The item screen's elements, looked for when one is missing and the last try is SCAN_EVERY old; what is found goes
-- into a new table, never into the one kept (game/safe.lua says why).
local function item_elements(s, t)
    local els = s.els
    if els.complete or not due(els.tried_at, t, SCAN_EVERY) then return els end
    els.tried_at = t
    local info, name, lower = els.info, els.name, els.lower
    if info == nil then info = path(Safe.call(s.gui, "get_View"), INFO_PATH) end
    if name == nil then name = path(info, NAME_PATH) end
    if lower == nil then lower = path(Safe.call(s.gui, "get_View"), LOWER[s.screen]) end
    s.els = { info = info, name = name, lower = lower, tried_at = t,
              complete = info ~= nil and name ~= nil and lower ~= nil }
    return s.els
end

-- The number `read(arg)` takes from a scroll list's row of the drawn screen `s`, for the hover `key`: read when
-- the hover changes (or the screen was drawn again: current forgets s.row then), and again at most every SCAN_EVERY
-- seconds while it gives nil; kept for that hover in between. The row itself is never kept.
local function row_value(s, key, t, read, arg)
    local r = s.row
    if r == nil or r.key ~= key then
        r = { key = key }
        s.row = r
    elseif r.value ~= nil or not due(r.tried_at, t, SCAN_EVERY) then
        return r.value
    end
    r.tried_at = t
    r.value = read(arg)
    return r.value
end

-- The first storage row's global y, found anew under PNL_ItemInfo; nil when it cannot be read.
local function storage_row_y(els)
    local _, y = position(path(els.info, ROW_PATH))
    return y
end

-- A line across the block: its global y and x and its length; nil for another element of a line's name.
local function line_across(el)
    local w = size(el)
    if w == nil or w < ACROSS or math.abs(Elements.turn(el) or 0) > 1 or not shown(el) then return nil end
    local x, y = position(el)
    return y, x, w
end

-- The lowest line across the block among the children of `el` and of the panels shown under it, `deep` levels down: as
-- line_across gives it.
local function lowest_line(el, deep)
    local lowest, from, long = nil, nil, nil
    local c = Safe.call(el, "get_Child")
    for _ = 1, Elements.MAX_CHILDREN do
        if c == nil then break end
        local name, y, x, w = Safe.call(c, "get_Name"), nil, nil, nil
        if type(name) == "string" then
            if name:find(LINE) then
                y, x, w = line_across(c)
            elseif deep > 0 and name:find(PANEL) and shown(c) then
                y, x, w = lowest_line(c, deep - 1)
            end
        end
        if y ~= nil and (lowest == nil or y > lowest) then lowest, from, long = y, x, w end
        c = Safe.call(c, "get_Next")
    end
    return lowest, from, long
end

-- The last line of the block's panel `part`, whose global x is `left` now, for the hover `key`: read at LINE_READS
-- after the hover changed (or the screen was drawn again), then kept; one that cannot be read is tried again every
-- SCAN_EVERY seconds. Its y, and { x, w } for the section (nil without `left`); no element is kept.
local function last_line(s, t, key, part, left)
    local l = s.line
    if l == nil or l.key ~= key then
        l = { key = key, since = t, reads = 0 }
        s.line = l
    end
    local at = LINE_READS[l.reads + 1]
    local planned = at ~= nil and t - l.since >= at
    if planned then l.reads = l.reads + 1 end
    if planned or l.y == nil and due(l.tried_at, t, SCAN_EVERY) then
        l.tried_at = t
        local y, x, w = lowest_line(part, PANELS_DEEP)
        if y ~= nil then l.y, l.from, l.w = y, left and x - left, w end
    end
    return l.y, left and l.from and { x = left + l.from, w = l.w } or nil
end

-- Of the item block's upper part, or with `lower` its lower one (nil while that is hidden: the card is not this
-- thing's yet). An element kept whose position cannot be read is looked for again.
local function item_anchor(s, t, key, lower)
    local els = item_elements(s, t)
    local x = position(els.name)
    if x == nil and els.name ~= nil then els.name, els.complete = nil, false end
    local part, left = els.info, nil
    if lower then
        part = els.lower
        if part ~= nil and not shown(part) then return nil end
        left = position(part)
        if left == nil and part ~= nil then els.lower, els.complete = nil, false end
    end
    left = left or position(els.info)
    local line_y, line = last_line(s, t, key, part, left)
    local y, y_read, section_y
    if lower then
        section_y = line_y or LOWER_LINE_Y
        y, y_read = section_y, line_y ~= nil
    else
        local row_y = row_value(s, key, t, storage_row_y, els)
        y, y_read = (row_y or ITEM_ROW_Y) + ROW_GAP, row_y ~= nil
        section_y = line_y or (row_y or ITEM_ROW_Y) + ROW_TO_LINE
    end
    local width = size(els.info)
    return { x = x or ITEM_X, y = y, width = width or ITEM_WIDTH, bottom = HINTS_Y,
             section = { x = left or BLOCK_X, y = section_y, line = line },
             read = { x = x ~= nil, y = y_read, width = width ~= nil, line = line_y ~= nil } }
end

-- The guild screen's header, looked for when a part of it is missing and the last try is SCAN_EVERY old.
local function guild_elements(s, t)
    local els = s.els
    if els.complete or not due(els.tried_at, t, SCAN_EVERY) then return els end
    els.tried_at = t
    local title, bar = els.title, els.bar
    if title == nil then title = path(Safe.call(s.gui, "get_View"), TITLE_PATH) end
    if bar == nil then bar = child(title, BAR) end
    s.els = { title = title, bar = bar, complete = title ~= nil and bar ~= nil, tried_at = t }
    return s.els
end

-- The header bar's top: the bar's centre less half its height, and true; else the header panel's y (nil when it is
-- not read either), and false. An element kept whose position cannot be read is looked for again.
local function header_top(els)
    local _, bar_y = position(els.bar)
    if bar_y == nil and els.bar ~= nil then els.bar, els.complete = nil, false end
    local _, bar_h = size(els.bar)
    if bar_y ~= nil and bar_h ~= nil then return bar_y - bar_h / 2, true end
    local _, title_y = position(els.title)
    if title_y == nil and els.title ~= nil then els.title, els.complete = nil, false end
    return title_y, false
end

-- The equipped table's right edge: its first row's global x + get_Size().w, the row found anew under the
-- screen's view; nil when either cannot be read or the sum is not finite.
local function table_edge(s)
    local row = path(Safe.call(s.gui, "get_View"), EQUIPPED_PATH)
    local x, w = position(row), size(row)
    if x == nil or w == nil then return nil end
    local edge = x + w
    if finite(edge) then return edge end
    return nil
end

-- From the anchor's x to the equipped table's right edge (the edge read for the hover `key`, row_value), and
-- true; nil, false when the edge cannot be read or the width is not a positive finite number.
local function table_width(s, t, key, x)
    local edge = row_value(s, key, t, table_edge, s)
    if edge == nil then return nil, false end
    local width = edge - x
    if finite(width) and width > 0 then return width, true end
    return nil, false
end

local function guild_anchor(s, t, text, key)
    local x = position(text)
    local els = guild_elements(s, t)
    local y, y_read = header_top(els)
    local width, width_read = table_width(s, t, key, x or GUILD_X)
    local _, line = position(els.title)
    if line == nil and els.title ~= nil then els.title, els.complete = nil, false end
    return { x = x or GUILD_X, y = y or GUILD_HEADER_Y, width = width or GUILD_WIDTH, up = true,
             section = { x = x or GUILD_X, y = line or GUILD_HEADER_Y },
             read = { x = x ~= nil, y = y_read, width = width_read, line = line ~= nil } }
end

-- what is hovered -----------------------------------------------------------------------------------------------------

-- Every run of whitespace one space, none at the ends; nil for an empty text or not a string.
local function normal(text)
    if type(text) ~= "string" then return nil end
    text = text:gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
    if text == "" then return nil end
    return text
end

-- The 52 descriptions in the game's language now, added to those of the languages read before.
local function read_texts(t)
    read_at = t
    local now = {}
    for _, name in ipairs(AUGMENTS) do
        local id = NamesGame.enum_value(ABILITY_ID, name)
        local text = id ~= nil and normal(Safe.static("app.GUIBase", GET_DETAIL, id)) or nil
        if text then
            if now[text] == nil then now[text] = name else now[text] = false end
        end
    end
    for text, name in pairs(now) do by_text[text] = name end
end

local function augment_of(message, t)
    local text = normal(message)
    if text == nil then return nil end
    local name = by_text[text]
    if name == nil and due(read_at, t, REREAD_EVERY) then
        read_texts(t)
        name = by_text[text]
    end
    return name or nil
end

-- The character selected on the guild's screen.
local function guild_chara(s)
    return chara(Safe.call(Safe.field(s.comp, "_CharaTab"), "get_SelectedCharaID"))
end

-- Only while the Augments panel is shown: the description keeps its last text on the other tabs.
local function augment_hover(s, t)
    local text = Safe.field(s.comp, "_TxtAbilityInfo")
    if not (shown(Safe.field(s.comp, "_PnlAbilityRoot")) and shown(text)) then return nil end
    local name = augment_of(Safe.call(text, "get_Message"), t)
    if name == nil then return nil end
    local chara_id = guild_chara(s)
    local key = s.screen .. "|" .. name .. "|" .. tostring(chara_id)
    return { kind = "augment", name = name, screen = s.screen, who = who_of(chara_id), chara_id = chara_id,
             anchor = guild_anchor(s, t, text, key) }
end

local function guild_hover(s, t, parts)
    local skill = parts.skill and GuildSkills.current(s, t, guild_chara) or nil
    return skill or parts.augment and augment_hover(s, t) or nil
end

-- The hovered item's id and its Storage, nil when there is none.
local function hovered_item(comp)
    local ctrl = Safe.field(Safe.field(comp, "ItemGrid"), "_ItemCtrl")
    local storage = Safe.field(Safe.call(ctrl, "get_SelectedInfo"), "Storage")
    local id = Safe.enum(Safe.call(storage, "get_ItemId"))
    if id == nil or id <= 0 then return nil end
    return id, storage
end

-- What the hovered item is: "gear" for a weapon or armour the data knows, "food" for food or a potion it knows, "ring",
-- nil for anything else and for a kind not wanted.
local function kind_of(id, parts)
    if HiddenStatsData.gear(id) then return parts.gear and "gear" or nil end
    if HiddenStatsData.food(id) then return parts.food and "food" or nil end
    if not parts.ring then return nil end
    -- whether it is a ring does not hang on the vocation: the player's, the one the panel reads the player's rings by
    -- (a pawn's are read by the pawn's), so his ring is read once
    if HiddenStatsGame.ring(id, HiddenScreens.job()) then return "ring" end
    return nil
end

local function item_hover(s, t, parts)
    local id, storage = hovered_item(s.comp)
    local kind = id and kind_of(id, parts)
    if kind == nil then return nil end
    local chara_id
    if s.screen == "items" then
        chara_id = item_owner(s.comp, storage)
    else
        chara_id = chara(Safe.field(s.comp, "DispCharaId"))
    end
    local who = who_of(chara_id)
    local key = s.screen .. "|" .. id .. "|" .. tostring(chara_id)
    return { kind = kind, id = id, screen = s.screen, who = who, chara_id = chara_id,
             owner = kind == "food" and chara(Safe.field(storage, "_CharaId")) or nil,
             anchor = item_anchor(s, t, key, kind == "gear") }
end

function HiddenScreens.worn(chara_id)
    local on = HiddenScreens.equipped(chara_id)
    return on and on.augments
end

function HiddenScreens.player_augments() return HiddenScreens.worn(player_id()) end

local function current(t, parts)
    local s = drawn_screen()
    if (s == nil or s.screen == "camp") and due(looked_at, t, SCAN_EVERY) then
        look(t, parts)
        s = drawn_screen()
    end
    -- a screen drawn again (or after another) reads its scroll list's row and its block's last line anew
    if s ~= drawn_last then
        if s ~= nil then s.row, s.line, s.camp, s.skills = nil, nil, nil, nil end
        drawn_last = s
    end
    if s == nil then return nil end
    if s.screen == "camp" then return CampScreen.hover(s, t, HiddenScreens.player_augments) end
    if s.screen == "augments" then return guild_hover(s, t, parts) end
    return item_hover(s, t, parts)
end

function HiddenScreens.current(t, parts)
    if not finite(t) then return nil end
    local ok, hover = pcall(current, t, parts or ALL)
    if ok then return hover end
    Hook.fail("hidden_screens", hover)
    return nil
end

local function menu_up()
    local found = in_scene({ camp = true, augment = true })
    local camp, guild = found.ui041901, found.ui040101_00
    return guild ~= nil and guild.drawn or camp ~= nil and camp.drawn and CampScreen.up(camp)
end

function HiddenScreens.menu_up()
    local ok, up = pcall(menu_up)
    if ok then return up end
    Hook.fail("hidden_screens", up)
    return false
end

-- the base ------------------------------------------------------------------------------------------------------------

local function read_base(chara_id)
    local id = chara(chara_id)
    if id == nil then return nil end
    local status = Safe.call(calculator(id), "calcBasicAttackDefence")
    if status == nil then return nil end
    local base = {}
    for key, field in pairs(BASE_FIELDS) do
        local v = Safe.field(status, field)
        if not finite(v) then return nil end
        base[key] = v
    end
    base.who = who_of(id)
    return base
end

function HiddenScreens.base(chara_id)
    local ok, base = pcall(read_base, chara_id)
    if ok then return base end
    Hook.fail("hidden_screens", base)
    return nil
end

local function calculator_by(chara_id)
    local id = chara(chara_id)
    if id == nil then return nil end
    return calculator(id)
end

function HiddenScreens.calculator(chara_id)
    local ok, calc = pcall(calculator_by, chara_id)
    if ok then return calc end
    Hook.fail("hidden_screens", calc)
    return nil
end

function HiddenScreens.player_id()
    local ok, id = pcall(player_id)
    if ok then return id end
    Hook.fail("hidden_screens", id)
    return nil
end

-- the vocation ------------------------------------------------------------------------------------------------------

-- An app.Human's current vocation, nil when it cannot be read or is None (0).
local function job_of(human)
    local context = Safe.call(human, "get_JobContext")
    local job = Safe.enum(Safe.field(context, "CurrentJob"))
    if job == nil or job < 1 then return nil end
    return job
end

-- The vocation of the character `chara_id` by its calculator's Human, nil when it cannot be read.
local function chara_job(chara_id)
    local id = chara(chara_id)
    if id == nil then return nil end
    local human = Safe.field(calculator(id), "Human")
    return job_of(human), human
end

-- The vocation job() gives and the Human it was read from.
local function job_and_human(chara_id)
    if chara_id ~= nil then
        local ok, job, human = pcall(chara_job, chara_id)
        if not ok then Hook.fail("hidden_screens", job) end
        if ok and job ~= nil then return job, human end
    end
    local human = Safe.call(manual_player(), "get_Human")
    return job_of(human), human
end

function HiddenScreens.job(chara_id) return (job_and_human(chara_id)) end

function HiddenScreens.ring_job(chara_id)
    local job, human = job_and_human(chara_id)
    if job ~= WARFARER then return job end
    return Safe.enum(Safe.field(Safe.field(human, "<Chara>k__BackingField"), "WeaponJob"))
end

-- the totals and what is on ---------------------------------------------------------------------------------------

-- The attack of the weapon in hand as the status screen counts it: the right hand's, the left's when that one has
-- none, a pair's once; nil when it cannot be read, and with a different attack in each hand (which of them the screen
-- counts is not known).
local function weapon_attack(status, parts)
    local right, left = Safe.field(status, parts.right), Safe.field(status, parts.left)
    if not finite(right) then return nil end
    if not finite(left) or left == 0 or left == right then return right end
    if right == 0 then return left end
    return nil
end

local function attack_of(status, parts)
    local base, bonus = Safe.field(status, parts.base), Safe.field(status, parts.bonus)
    local weapon = weapon_attack(status, parts)
    return finite(base) and finite(bonus) and weapon and base + bonus + weapon or nil
end

local function read_totals(chara_id)
    local id = chara(chara_id)
    if id == nil then return nil end
    local status = Safe.call(calculator(id), "calcAttackDefenceWithEquipmentAndBuff")
    if status == nil then return nil end
    local out = {}
    for key, parts in pairs(TOTAL_PARTS) do
        local sum = 0
        for _, field in ipairs(parts) do
            local v = Safe.field(status, field)
            if not finite(v) then
                sum = nil
                break
            end
            sum = sum + v
        end
        out[key] = sum
    end
    for key, parts in pairs(ATTACK_PARTS) do out[key] = attack_of(status, parts) end
    if next(out) == nil then return nil end
    for key, field in pairs(DAMAGE_FIELDS) do
        local v = Safe.field(status, field)
        if finite(v) then out[key] = v end
    end
    return out
end

function HiddenScreens.totals(chara_id)
    local ok, totals = pcall(read_totals, chara_id)
    if ok then return totals end
    Hook.fail("hidden_screens", totals)
    return nil
end

local function read_max_health(chara_id)
    local id = chara(chara_id)
    if id == nil then return nil end
    local health = Safe.call(calculator(id), "calcMaxHPWithEquipmentAndBuff")
    return finite(health) and health or nil
end

function HiddenScreens.max_health(chara_id)
    local ok, health = pcall(read_max_health, chara_id)
    if ok then return health end
    Hook.fail("hidden_screens", health)
    return nil
end

-- The augments' names, sorted, whether the read is whole and whether every slot gave a number; nil, false, false
-- when no slot can be read (an empty slot reads 0: a slot that gives nothing is not read, and with none read the
-- augments are unknown, not empty).
local function augments_of(context, job)
    if context == nil then return nil, false, false end
    local out, read, whole, all_read = {}, 0, true, true
    for slot = 0, SLOTS do
        local id = Safe.enum(Safe.call(context, GET_ABILITY, job, slot))
        if id == nil then
            whole, all_read = false, false
        else
            read = read + 1
            if id ~= 0 then
                local name = NamesGame.enum_name(ABILITY_ID, id)
                if name == nil then whole = false end
                out[#out + 1] = name or tostring(id)
            end
        end
    end
    if read == 0 then return nil, false, false end
    table.sort(out)
    return out, whole, all_read
end

function HiddenScreens.augments(context, job)
    local ok, list, whole, all_read = pcall(augments_of, context, job)
    if ok then return list, whole, all_read end
    Hook.fail("hidden_screens", list)
    return nil, false, false
end

local function c_len(c) return #c end
local function c_at(c, i) return c[i] end

-- An entry's item id: 0 for a null entry (an empty slot), nil when it cannot be had or gives no id.
local function entry_id(elements, i)
    local ok, entry = pcall(c_at, elements, i)
    if not ok then return nil end
    if not entry then return 0 end
    return Safe.enum(Safe.call(entry, "get_ItemId"))
end

-- The item ids above 0 of the Equips array, in its order, and whether the read is whole; nil, false when it cannot
-- be read.
local function equips_of(equips)
    if equips == nil then return nil, false end
    local elements = Safe.try(m_elements, equips)
    if elements == nil then return nil, false end
    local ids, whole = {}, true
    local n = Safe.try(c_len, elements)
    if math.type(n) ~= "integer" then
        -- no length: walked as Safe.items walks it, a null entry and one that cannot be had alike, so not whole
        for _, entry in ipairs(Safe.items(elements, MAX_EQUIPS)) do
            local id = entry and Safe.enum(Safe.call(entry, "get_ItemId")) or nil
            if id ~= nil and id > 0 then ids[#ids + 1] = id end
        end
        return ids, false
    end
    if n > MAX_EQUIPS then whole = false end
    for i = 1, math.min(n, MAX_EQUIPS) do
        local id = entry_id(elements, i)
        if id == nil then
            whole = false
        elseif id > 0 then
            ids[#ids + 1] = id
        end
    end
    return ids, whole
end

function HiddenScreens.equips(equips)
    local ok, ids, whole = pcall(equips_of, equips)
    if ok then return ids, whole end
    Hook.fail("hidden_screens", ids)
    return nil, false
end

-- A list read whole as a set; nil for nil or a read that is not whole.
local function set_of(list, whole)
    if list == nil or whole ~= true then return nil end
    local set = {}
    for _, v in ipairs(list) do set[v] = true end
    return set
end

local function read_equipped(chara_id)
    local id = chara(chara_id)
    if id == nil then return nil end
    local calc = calculator(id)
    local human = nil
    if id == player_id() then human = Safe.call(manual_player(), "get_Human") end
    if human == nil then human = Safe.field(calc, "Human") end
    local job = job_of(human)
    local augments = nil
    if job ~= nil then augments = set_of(augments_of(Safe.field(human, ABILITY_CONTEXT), job)) end
    local equips = Safe.field(Safe.field(Safe.call(calc, "getEquipData"), "Data"), "Equips")
    return { augments = augments, items = set_of(equips_of(equips)) }
end

function HiddenScreens.equipped(chara_id)
    local ok, on = pcall(read_equipped, chara_id)
    if ok then return on end
    Hook.fail("hidden_screens", on)
    return nil
end

return HiddenScreens
