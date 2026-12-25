-- English texts: key -> string. Keys must match lang/ru.lua; a text with %s/%d takes the
-- arguments listed next to it, already formatted (numbers through i18n.num).
return {
    -- window blocks and header
    damage_to_enemies = "Damage to enemies",
    damage_to_party = "Damage to party",
    healing = "Healing",
    per_sec = "/s", -- unit suffix after a number: 325/s
    allies = "Allies",
    other = "Other",
    env = "Falls and environment", -- the grey row of the damage enemies did to themselves (a fall)
    -- a party member's own damage and heals, by source: "Blood Pact → Guts", "→ Guts · Lifesteal"
    own_blood_pact = "Blood Pact",
    own_self = "Self",
    own_lifesteal = "Lifesteal",
    own_regen = "Regeneration",

    -- summary (what became of its enemies, and "Fight 1 of 28" are the journal's texts: jof, jalive,
    -- jalive_left, jalive_all, jupto, jmore, jfight_of)
    fight_over = "Fight over",
    victory = "Victory",
    enemies = "Enemies",
    killed = "killed",
    dealt = "Dealt",
    healed = "Healed",
    armor = "Absorbed", -- the damage armor took off, by whose armor: the two lines after it
    absorbed_enemies = "Enemies",
    absorbed_party = "Party",
    history = "History",
    unnamed_enemy = "Unnamed enemy", -- an enemy kind the game has no name for

    -- the example that the meter shows while it is moved without a fight (example_fight.lua): its title, its enemy, an
    -- ally, and the party where a name cannot be read, as the game calls them
    example_title = "Example",
    example_enemy = "Enemy",
    example_ally = "Ally",
    arisen = "Arisen",
    pawn = "Pawn",

    -- skills and items
    normal_attacks = "Normal attacks",
    skill = "Skill",
    unknown_skill = "Unknown skill", -- a skill the game gave nothing to name it by
    item = "Item",
    -- damage-over-time rows in a character's details, by status family
    dot_burn = "Burning",
    dot_poison = "Poison",
    dot_shock = "Shock",
    dot_frost = "Frost",
    dot = "Status damage", -- a status of no known family: "Status damage (<the game's status name>)"

    -- character details
    details_hits = "Hits",
    details_total = "Total",
    details_max = "Max",
    details_perfect = "Perfect",
    details_full_damage = "Full damage (with overkill)",
    details_armor_saved = "Absorbed by armor", -- the enemies' is jtop_defence
    details_guard = "Blocked by shield",

    -- damage types (the game's DamageType names)
    type_Slash = "Slash",
    type_Blow = "Blunt",
    type_Shoot = "Ranged",
    type_Magic = "Magic",
    type_Enchant = "Enchantment",
    type_NonMagicElement = "Elemental",
    type_Fixed = "Fixed",

    -- the settings window: its title, its pages, the names of their rows, each saying by itself what it sets
    settings_title = "Settings",
    sgroup_general = "General",
    setting_scale = "Overall Size", -- of everything the mod draws, a percent
    setting_language = "Language",
    setting_renderer = "Look", -- who draws the mod: the game itself or REFramework
    setting_fight_journal = "Fight Journal", -- whether there is one, and whether it is kept on the disk
    setting_debug = "Debug Log",
    setting_reset = "Reset Settings", -- a confirm on it asks "reset_sure", a second one does it
    sgroup_meter = "Damage Meter",
    setting_when_shown = "Show Meter", -- when the meter comes up by itself
    setting_summary_autohide = "Hide Summary After",
    setting_backdrop = "Dark Backdrop", -- a soft dark patch behind the meter's text: off, or how dark
    setting_bar_size = "Bar Thickness", -- a percent, when the game draws
    setting_bar_px = "Bar thickness", -- in px, when REFramework draws
    setting_move_meter = "Move Meter", -- a confirm on it: by hand, over the game
    setting_shadow = "Shadow",
    setting_outline = "Outline",
    sgroup_sections = "Meter Sections", -- a table: a section of it, whether it is there in a fight and after it
    scol_live = "During Fight",
    scol_summary = "After Fight",
    setting_section_enemies = "Enemies",
    setting_section_damage = "Damage Dealt",
    setting_section_taken = "Damage Taken",
    setting_section_heal = "Healing",
    setting_section_armor = "Absorbed by Armor",
    setting_section_allies = "Allies Outside the Party",
    setting_section_other = "Falls and Other",
    sgroup_numbers = "On-Screen Numbers",
    setting_hit_numbers = "Damage Numbers", -- the damage numbers: off, or which of their two looks
    setting_damage_numbers_size = "Damage Number Size",
    setting_boss_hp_numbers = "Boss Health",
    setting_enemy_hp_numbers = "Enemy Health",
    setting_player_numbers = "Your Health and Stamina",
    setting_enemy_hp_size = "Health Number Size",
    sgroup_enemy = "Enemy Weaknesses",
    setting_enemy_info = "Hints", -- what a fight tells of the enemies
    setting_signs_weak = "Weak Spot and Weaknesses",
    setting_signs_resist = "Resistances",
    setting_signs_status = "Debilitation",
    setting_enemy_plate = "Table of Nearby Enemies",
    setting_buildup_bars = "Debilitation Buildup",
    setting_enemy_plate_size = "Hint Size",
    sgroup_hidden_stats = "Hidden Stats",
    setting_hidden_augments = "Augments",
    setting_hidden_rings = "Rings",
    setting_hidden_gear = "Weapons and Armor",
    setting_hidden_food = "Food and Potions",
    setting_hidden_camp = "Camp Meal",
    setting_meal_time = "Food Buff Timer",
    setting_hidden_stats_size = "Panel size", -- when REFramework draws
    sgroup_keys = "Key Bindings",
    setting_toggle_key = "Show/Hide Meter",
    setting_journal_key = "Open Journal",
    setting_settings_key = "Open Settings",
    setting_pad_open = "Journal on Controller",

    -- the settings window: the values as text (svalue_*: %d a whole number of percent, pixels or seconds)
    lang_auto = "Auto",
    lang_en = "English",
    lang_ru = "Russian",
    renderer_native = "Like the game",
    renderer_imgui = "Old",
    keep_off = "Off", -- the fight journal's
    keep_game = "Until You Quit",
    keep_disk = "Saved to Disk",
    shown_both = "During and After Fights", -- when the meter shows itself
    shown_fight = "During Fights",
    shown_after = "After Fights",
    shown_key = "By Key Only",
    dnum_rise = "Colored",
    dnum_plates = "Underlined",
    pad_open_l1_r3 = "L1 + R3",
    pad_open_off = "Off",
    enemy_info_signs = "Short",
    enemy_info_full = "Full",
    enemy_info_off = "Off",
    meal_time_picture = "Icon",
    meal_time_number = "Number",
    meal_time_both = "Both",
    meal_time_off = "Off",
    switch_on = "On",
    switch_off = "Off",
    svalue_pct = "%d%%",
    svalue_px = "%d px",
    svalue_sec = "%d s",
    svalue_never = "Never",
    press_a_key = "Press a Key (Esc to Cancel)", -- on the key's row while it waits, and on REFramework's button
    press_a_key_pad = "Press a Key on the Keyboard", -- there when the wait was asked for with the gamepad
    reset_sure = "Sure? Press Again",

    -- the HP numbers: each format as it looks (its rows' value; an example: 12 340 HP of 18 000), and what it is, in
    -- words (in the help of its rows); mynum_ and myfmt_: the player's own, of the health as of the stamina
    hpnum_current = "12 340",
    hpnum_current_max = "12 340 / 18 000",
    hpnum_percent = "69%",
    hpnum_current_percent = "12 340 · 69%",
    hpnum_all = "12 340 / 18 000 · 69%",
    mynum_current_max = "1 240 / 1 500",
    mynum_current_max_full = "1 240 / 1 500 (1 800)",
    hpfmt_off = "off",
    hpfmt_current = "current Health",
    hpfmt_current_max = "current Health and Max Health",
    hpfmt_percent = "Health in percent",
    hpfmt_current_percent = "current Health, also in percent",
    hpfmt_all = "current Health, Max Health and percent",
    myfmt_off = "off",
    myfmt_current_max = "current and maximum",
    myfmt_current_max_full = "current and maximum; in brackets, the full maximum when you have a loss gauge",

    -- the settings window: the help of the chosen row; _old: when REFramework draws, where that is not the same
    setting_help_scale = "Scales everything the mod draws, except this screen, the hints under the boss's Health "
        .. "gauge, the hidden stats and the icon of the food buff timer.",
    setting_help_scale_old = "Scales everything the mod draws, except the hints under the boss's Health gauge.",
    setting_help_language = "The language of the mod. Auto tries to follow the game's language. If the mod isn't "
        .. "translated into it, you get English.",
    setting_help_renderer = "Like the game: in the game's own font, frames and bars. Old: as the mod looked before "
        .. "version 2.0.",
    setting_help_fight_journal = "Keeps up to 100 of your latest fights. Until You Quit: until you close the game. "
        .. "Saved to Disk: even after you restart it.",
    setting_help_debug = "Having a problem with the mod? Turn this on, make it happen again and send the logs to the "
        .. "developer. The mod's Nexus page explains how. Otherwise, leave it off.",
    setting_help_reset = "Returns all settings, keys and the meter's position to default. The language and the fight "
        .. "journal stay as they are.",
    -- %s: the key's name
    setting_help_when_shown = "When the meter appears on its own: during a fight, after it as a summary, or never. The "
        .. "%s key shows and hides it at any time.",
    setting_help_summary_autohide = "How long the summary stays on screen after a fight.",
    setting_help_backdrop = "A soft dark patch behind the meter that keeps it readable against snow and sky. The "
        .. "higher, the darker.",
    setting_help_bar_size = "How thick the meter's colored bars are.",
    setting_help_bar_px = "How thick the colored bars of the meter are.",
    setting_help_move_meter = "Lets you move the meter around the screen.",
    setting_help_shadow = "A shadow under the meter's text and numbers.",
    setting_help_outline = "A dark outline around the meter's numbers, so that they read on a bright background.",
    setting_help_section_enemies = "Which enemies were killed, which were not, and how much Health each had. Only "
        .. "after a fight.",
    setting_help_section_damage = "How much damage each party member dealt to enemies.",
    setting_help_section_taken = "How much damage each party member took from enemies. Only during a fight; afterwards "
        .. "it is in the journal.",
    setting_help_section_heal = "How much each party member healed.",
    setting_help_section_armor = "How much damage armor absorbed, the enemies' and the party's. Only after a fight.",
    setting_help_section_allies = "Those who fight beside you but are not in your party, such as guards.",
    setting_help_section_other = "Damage enemies took from falls, and damage or healing that cannot be credited to "
        .. "anyone.",
    setting_help_hit_numbers = "The damage of each hit, where it landed. The color is the attacker's, as in the meter. "
        .. "Colored: the number itself. Underlined: a white number with a colored line under it.",
    setting_help_hit_numbers_old = "The damage of each hit, where it landed. The color is the attacker's, as in the "
        .. "meter. Colored: the number itself. Underlined: a number on a small plate of that color.",
    setting_help_damage_numbers_size = "The size of the damage numbers.",
    -- %s: what the numbers are, in words
    setting_help_boss_hp_numbers = "Numbers to the right of the boss's Health gauge. Now: %s.",
    setting_help_enemy_hp_numbers = "Numbers above enemies' heads. Now: %s.",
    setting_help_player_numbers = "Numbers at your Health and Stamina gauges. Now: %s.",
    setting_help_enemy_hp_size = "The size of the Health numbers, the debilitation buildup and the food buff timer's "
        .. "number.",
    setting_help_enemy_info = "Short: one row under the boss's Health gauge. Full: a table of nearby enemies and the "
        .. "debilitation buildup on the boss.",
    setting_help_signs_weak = "The boss's weak spot and how many times more damage a melee hit does there than on the "
        .. "body. Green: the elements and weapons that work best.",
    setting_help_signs_resist = "Red: the elements and weapons that work worst on the boss.",
    setting_help_signs_status = "The debilitation the boss has now, or the one closest to setting in.",
    setting_help_enemy_plate = "How well each type of damage works on nearby enemies, which debilitations they are "
        .. "immune to, and how well your own weapon works.",
    setting_help_buildup_bars = "Under the boss's Health gauge: how close it is to each debilitation, to a stagger and "
        .. "to being knocked down.",
    setting_help_enemy_plate_size = "The size of the row under the boss's Health gauge.",
    -- the same row when the hints are the full ones
    setting_help_enemy_plate_size_full = "The size of the table of enemies. For the debilitation buildup, use “Health "
        .. "Number Size” under “On-Screen Numbers”.",
    setting_help_hidden_augments = "What the selected augment really gives. Shown at the guild, by its description.",
    setting_help_hidden_rings = "What the selected ring really gives. Shown under its description in your items and "
        .. "when changing equipment.",
    setting_help_hidden_gear = "What the game leaves out about weapons and armor. Shown under their description in "
        .. "your items and when changing equipment.",
    setting_help_hidden_food = "What food, potions and extracts restore and boost. Shown under their description in "
        .. "your items.",
    setting_help_hidden_camp = "What the meal gives and how long it lasts. Shown where you choose the meat at a camp.",
    setting_help_meal_time = "Time left on the camp meal, to the left of the status icons over your Health gauge. The "
        .. "icon turns gray clockwise.",
    setting_help_meal_time_old = "Time left on the camp meal, to the left of the status icons over your Health gauge.",
    setting_help_hidden_stats_size = "The size of the panel with the numbers of augments, rings, gear and food.",
    setting_help_toggle_key = "Shows and hides the meter. To change the key, press Confirm, then the new key.",
    setting_help_journal_key = "Opens and closes the fight journal, unless it is turned off. To change the key, press "
        .. "Confirm, then the new key.",
    setting_help_settings_key = "Opens and closes the settings. To change the key, press Confirm, then the new key.",
    setting_help_pad_open = "L1 and R3 together open the journal and close this screen. On an Xbox controller, "
        .. "LB\u{A0}and\u{A0}RS.",
    -- what the keys at the bottom of the settings window do (with "Select" and "Close", as in the journal)
    hint_confirm = "Confirm",
    hint_change = "Change",
    hint_column = "Column", -- of the table of the meter's sections
    hint_assign = "Assign", -- another key
    hint_cancel = "Cancel", -- the wait for one, or the moving of the meter
    hint_back = "Back",
    -- while the meter is being moved: what the arrows do, and a confirm
    hint_move = "Move",
    hint_done = "Done",
    hint_turn_on = "Turn on", -- the backdrop, as dark as it was
    hint_turn_off = "Turn off",
    -- REFramework's menu: where the settings are (%s: the settings key's name), the button that opens the window, the
    -- label of the settings key's button
    settings_in_window = "The settings are in the mod's own window, key %s",
    open_settings = "Open the settings window",
    menu_settings_key = "Settings window key",

    -- self-check at load: how many game methods the mod needs and could not find; one short line in the window
    missing_methods = "Game update? Methods not found: %d",

    -- numbers: the decimal mark of a multiplier (×1.5)
    decimal_sep = ".",

    -- the journal: the elements (the game has no word for them)
    element_Fire = "Fire",
    element_Ice = "Ice",
    element_Thunder = "Lightning",
    element_Light = "Holy",
    element_Dark = "Dark",

    -- the statuses in the row of signs, the buildup bars and the enemy plate, and in the journal when the game's
    -- message is missing: the game's own words, as the titles of its tutorial pages have them. It has none for
    -- Electric, Blind and WetElectric (a wet enemy's shock, the buildup bars' alone)
    status_Poison = "Blighted",
    status_VirulentPoison = "Fulminant Poison",
    status_Sleep = "Sleep",
    status_Faint = "Unconscious",
    status_Frostbite = "Frostbite",
    status_Freeze = "Ice-Bound",
    status_Electric = "Shock",
    status_Wet = "Drenched",
    status_Oil = "Tarred",
    status_FireSpread = "Caught Fire",
    status_OilSpread = "Torched",
    status_Silence = "Silence",
    status_Stone = "Petrification",
    status_Blind = "Blindness",
    status_WetElectric = "Shock (wet)",

    -- the enemy plate in the fight (ui/enemy_plate.lua): the kinds not listed, a kind's statuses that do not work on
    -- it (its name, then the list), the "you" line (what the player hits with and what it gets), the part rows'
    -- labels, an enchant's element; a row with no table read, the "you" line's other kinds at the mult ×1; the
    -- table's column headers, short; an enemy's state next to its name (the game's ids)
    plate_more = "+%d more",
    plate_immune = "%s: immune to %s",
    plate_you = "you: %s",
    plate_head = "head",
    plate_weak = "weak spot",
    plate_enchant = "%s (enchant)",
    plate_no_data = "no data",
    plate_others = "others %s",
    plate_col_Slash = "Slash",
    plate_col_Blow = "Blunt",
    plate_col_Shoot = "Rngd",
    plate_col_Fire = "Fire",
    plate_col_Ice = "Ice",
    plate_col_Thunder = "Thndr",
    plate_col_Light = "Holy",
    plate_col_Magic = "Mag",
    plate_state_Angry = "enraged",
    plate_state_Injured = "injured",
    plate_state_Down = "downed",
    plate_state_Flight = "flying",
    plate_state_HeartExposure = "heart exposed",
    plate_state_Rampage = "rampaging",
    plate_state_Possess = "possessing",
    plate_state_GhostWrapped = "ghost-shrouded",

    -- the status buildup bars under the boss bar (ui/buildup_bars.lua): about how many more hits set a status off;
    -- the boss's poise rows, how far it is from a stagger and from a knock-down
    buildup_lean = "Stagger",
    buildup_blown = "Knock down",
    buildup_hits_one = "≈ %s hit",
    buildup_hits_few = "≈ %s hits",
    buildup_hits_many = "≈ %s hits",
    buildup_hits_other = "≈ %s hits",
    -- a status set off: how long it still lasts; the resistance earlier triggers raised
    buildup_left = "%s s left",
    buildup_resist = "resistance %s%%",

    -- the row of signs under the boss bar (ui/boss_signs.lua): the boss's weak part, before how many times as much a
    -- hit there does ("Head ×1.5"): a head, the open heart of a dragon, any other part
    signs_place_head = "Head",
    signs_place_heart = "Heart",
    signs_place_spot = "Weak spot",

    -- the hidden-stats panel on the augments and item screens (hidden_stats_model.lua; the names of its other rows are
    -- in hidden_stats_rows.lua): the line of a thing whose number was not found in the game; a share of a stat as what
    -- it comes to now (%s: "+159"), and with the most it adds up to; the change of the damage taken by the player or
    -- the pawn; what a fixed amount is of all of the attack now, in a row of its own and beside it ("+30", "+3.8%")
    hs_none = "no number found in the game",
    hs_now = "now %s",
    hs_most = "%s (max %s)",
    hs_to_you = "to you",
    hs_to_pawn = "to the pawn",
    hs_damage_phys = "Physical damage %s",
    hs_damage_magic = "Magick damage %s",
    hs_attack = "To attack now",
    hs_of_attack = "%s (%s attack)",
    -- food that turns into another thing ("Ripened Apple", "2 days 5 h"): all of a stack, some of it (its first part to
    -- turn)
    hs_becomes = "Becomes %s in %s",
    hs_becomes_some_one = "{count} of {of} becomes {name} in {left}",
    hs_becomes_some_few = "{count} of {of} become {name} in {left}",
    hs_becomes_some_many = "{count} of {of} become {name} in {left}",
    hs_becomes_some_other = "{count} of {of} become {name} in {left}",
    hs_hours = "%s h",
    -- how long a boost lasts (hidden_stats_model.lua's length); one day after "after"
    hs_minutes = "%s min",
    hs_minutes_seconds = "%s min %s s",
    hs_seconds = "%s s",
    hs_one_day = "1 day",
    -- a camp meal's numbers in the game's own rows (camp_model.lua): less stamina spent, less max health lost
    camp_use = "use %s",
    camp_loss = "loss gauge %s",
    camp_length = "Duration",
    -- counts in the whole sentences of the same numbers (RINGS.md); the days also in the row of food that turns
    count_points_one = "%s percentage point",
    count_points_few = "%s percentage points",
    count_points_many = "%s percentage points",
    count_points_other = "%s percentage points",
    count_wins_one = "%s win",
    count_wins_few = "%s wins",
    count_wins_many = "%s wins",
    count_wins_other = "%s wins",
    count_days_one = "%s day",
    count_days_few = "%s days",
    count_days_many = "%s days",
    count_days_other = "%s days",

    -- the journal: vocations (the game's JobEnum order)
    job_1 = "Fighter",
    job_2 = "Archer",
    job_3 = "Mage",
    job_4 = "Thief",
    job_5 = "Warrior",
    job_6 = "Sorcerer",
    job_7 = "Mystic Spearhand",
    job_8 = "Magick Archer",
    job_9 = "Trickster",
    job_10 = "Warfarer",

    -- the journal: tabs, header and the hints beside the keys
    jtab_summary = "Summary",
    jtab_enemies = "Enemies",
    jtab_skills = "Skills",
    jtab_defense = "Defense",
    jfight_of = "Fight %d of %d", -- this fight's place in the history (1 = newest), fights kept
    jno_fights = "No fights yet",
    jmore_kinds = "%d more", -- kinds of enemy not named in the fight's line
    jselect = "Select",
    jclose = "Close",

    -- the journal: the page of the whole session, in the row of the fights before the newest
    jsession = "Whole session", -- where a fight has jfight_of
    jno_session = "No fights in this session yet",
    jfights_one = "%s fight",
    jfights_few = "%s fights",
    jfights_many = "%s fights",
    jfights_other = "%s fights",
    jfights_kinds = "with bosses %s, without %s", -- how many of them, after their number and time
    jcol_fought = "In fight", -- the time
    jcol_share = "Share",
    jcol_boss = "With bosses", -- the damage a second in those fights
    jcol_rest = "Without", -- and in the others
    jcol_total = "Total damage",
    jbosses = "Bosses",
    jstart_over = "Start over",
    jsure = "Sure? Press again", -- instead of its name for a moment after the first press

    -- the journal: the last row of a list that is longer than its place (%s: the count, I18n.tn picks the form; few
    -- and many are Russian forms)
    jmore = "%d more",
    jmore_skills_one = "%s more skill",
    jmore_skills_few = "%s more skills",
    jmore_skills_many = "%s more skills",
    jmore_skills_other = "%s more skills",

    -- the journal: the headings of the tables
    jparty = "Party", -- the row of the totals
    jcol_per_sec = "Per second",
    jcol_taken = "Taken",
    jcol_armor = "Absorbed", -- by the party's armor, a percent
    jcol_hits = "Hits",
    jcol_damage = "Damage",
    jcol_avg = "Average",
    jcol_max = "Max",
    jparty_all = "Whole party", -- the choice that shows every party member's skills

    -- the journal: the enemies
    jof = "%d of %d", -- killed, all of that kind
    jkilled_count = "killed %d of %d",
    jalive = "alive",
    jalive_left = "alive, %s", -- in the summary after a fight: the HP it has left, " HP" follows where there is room
    jalive_all = "alive", -- several of a kind, none killed
    jalive_hp = "alive, %s of %s HP",
    jkilled_at = "killed at %s", -- fight time, e.g. "4:12"
    jkilled_by = "killed by %s", -- who dealt the killing blow, the time not known
    jkilled_at_by = "killed at %s, by %s",
    jupto = "up to %s", -- the full HP of the largest of several enemies, " HP" after it where there is room
    jimmune = "No effect", -- before the statuses that cannot work on it
    jother_enemies = "Other enemies", -- the damage enemies did to it
    jattacks = "Dealt by it", -- the damage it did, before its amount
    no_data = "No data",
    jno_hits = "No hits",
    jno_damage = "No damage", -- hits that took no HP

    -- the journal: the summary's highlights
    jtop = "Highlights",
    jtop_hit = "Strongest hit",
    jtop_skill = "Most damage", -- of one skill
    jtop_taken = "Most taken", -- by one member from one source
    jtop_armor = "Absorbed by the party",
    jtop_defence = "Absorbed by enemies",
}
