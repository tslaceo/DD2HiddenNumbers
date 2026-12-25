-- English texts: key -> string. Keys must match lang/ru.lua; a text with %s/%d takes the
-- arguments listed next to it, already formatted (numbers through i18n.num).
return {
    -- window blocks and header
    damage_to_enemies = "Damage Dealt",
    damage_to_party = "Damage Taken",
    healing = "Healing",
    per_sec = "/s", -- unit suffix after a number: 325/s
    allies = "Allies",
    other = "Other",
    env = "Falls and Environment", -- the grey row of the damage enemies did to themselves (a fall)
    -- a party member's own damage and heals, by source: a line among those who hurt or healed him
    own_blood_pact = "Blood Pact",
    own_self = "Self",
    own_lifesteal = "Lifesteal",
    own_regen = "Regeneration",

    -- summary (what became of its enemies, and "Fight 1 of 28" are the journal's texts: jof, jalive,
    -- jalive_left, jalive_all, jupto, jmore, jfight_of)
    fight_over = "Fight Over",
    victory = "Victory",
    enemies = "Enemies",
    killed = "killed",
    dealt = "Dealt",
    healed = "Healed",
    armor = "Absorbed", -- the damage armor took off, by whose armor: the two lines after it
    absorbed_enemies = "Enemies",
    absorbed_party = "Party",
    unnamed_enemy = "Unnamed Enemy", -- an enemy kind the game has no name for

    -- the example that the meter shows while it is moved without a fight (example_fight.lua): its title, its enemy, an
    -- ally, and the party where a name cannot be read, as the game calls them
    example_title = "Example",
    example_enemy = "Enemy",
    example_ally = "Ally",
    arisen = "Arisen",
    pawn = "Pawn",

    -- skills and items
    normal_attacks = "Standard Attacks",
    skill = "Skill",
    unknown_skill = "Unknown Skill", -- a skill the game gave nothing to name it by
    item = "Item",
    -- damage-over-time rows in a character's details, by status family
    dot_burn = "Caught Fire",
    dot_poison = "Blighted",
    dot_shock = "Shock",
    dot_frost = "Frost",
    dot = "Debilitation Damage", -- a status of no known family: "Debilitation Damage (<its name>)"

    -- character details
    details_hits = "Hits",
    details_total = "Total",
    details_max = "Max",
    details_perfect = "Perfect",
    details_full_damage = "Full Damage (with Overkill)",
    details_enemies_saved = "Absorbed by Enemies", -- what their armor took off the character's hits
    details_armor_saved = "Absorbed by Armor", -- the character's own
    details_guard = "Blocked by Shield",

    -- damage types (the game's DamageType names)
    type_Slash = "Slash",
    type_Blow = "Strike",
    type_Shoot = "Ranged",
    type_Magic = "Magick",

    -- the settings: their title, their sections, the names of the rows, each saying by itself what it sets
    settings_title = "Settings",
    sgroup_general = "General",
    setting_language = "Language",
    setting_fight_journal = "Fight Journal", -- whether there is one, and whether it is kept on the disk
    setting_debug = "Debug Log",
    sgroup_meter = "Damage Meter",
    setting_when_shown = "Show Meter", -- when the meter comes up by itself
    setting_summary_autohide = "Hide Summary After",
    setting_backdrop = "Background Opacity", -- a soft dark patch behind the meter's text: off, or how dark
    setting_meter_size = "Meter Size", -- a percent
    setting_bar_size = "Bar Thickness", -- a percent
    setting_move_meter = "Move Meter", -- a confirm on it: by hand, over the game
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
    setting_signs_weak = "Weak Point/Weaknesses",
    setting_signs_resist = "Resistances",
    setting_signs_status = "Debilitation",
    setting_enemy_plate = "Table of Nearby Enemies",
    setting_buildup_bars = "Debilitation Buildup",
    setting_enemy_plate_size = "Hint Size",
    sgroup_hidden_stats = "Hidden Stats",
    setting_hidden_augments = "Augments",
    setting_hidden_skills = "Skills",
    setting_hidden_rings = "Rings",
    setting_hidden_gear = "Weapons and Armor",
    setting_hidden_food = "Food and Potions",
    setting_hidden_camp = "Camp Meal",
    setting_meal_time = "Camp Meal Timer",
    sgroup_keys = "Key Bindings",
    setting_toggle_key = "Toggle Meter",
    setting_journal_key = "Open Journal",
    setting_settings_key = "Open Settings",
    setting_pad_open = "Journal on Controller",

    -- the settings: the values as text (svalue_*: %d a whole number of percent or seconds)
    lang_auto = "Auto",
    lang_en = "English",
    lang_ru = "Russian",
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
    svalue_sec = "%d s",
    svalue_never = "Never",
    press_a_key = "Press a Key (Esc to Cancel)", -- on the key's row while it waits, and on REFramework's button
    press_a_key_pad = "Press a Key on the Keyboard", -- there when the wait was asked for with the gamepad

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
    hpfmt_current_max = "current and maximum Health",
    hpfmt_percent = "Health in percent",
    hpfmt_current_percent = "current Health, also in percent",
    hpfmt_all = "current and maximum Health, and percent",
    myfmt_off = "off",
    myfmt_current_max = "current and maximum",
    myfmt_current_max_full = "current and maximum; in parentheses, the full maximum if part of it is lost",

    -- the settings: the help of the chosen row
    setting_help_language = "Select the mod's language. Auto: the same as the game's, or English if the mod has not "
        .. "been translated into it.",
    setting_help_fight_journal = "Select how long your last 100 fights are kept. Until You Quit: until the game is "
        .. "closed. Saved to Disk: even after it is restarted.",
    setting_help_debug = "Turn this on if you have a problem with the mod, cause it again, and send the logs to the "
        .. "developer. The mod's Nexus page explains how.",
    -- %s: the key's name
    setting_help_when_shown = "Select when the meter is displayed automatically: during a fight, afterward as a "
        .. "summary, or never. It can be shown or hidden at any time with the %s key.",
    setting_help_summary_autohide = "Adjust how long the summary stays on the screen after a fight.",
    setting_help_backdrop = "Adjust the opacity of the dark background behind the meter.",
    setting_help_meter_size = "Adjust the size of the meter and the summary after a fight.",
    setting_help_bar_size = "Adjust the thickness of the meter's bars.",
    setting_help_move_meter = "Adjust the position of the meter on the screen.",
    setting_help_section_enemies = "Toggle the display of which enemies were killed, which were not, and how much "
        .. "Health each had. (Displayed only after a fight.)",
    setting_help_section_damage = "Toggle the display of damage dealt to enemies by each party member.",
    setting_help_section_taken = "Toggle the display of damage taken by each party member. (Displayed only during a "
        .. "fight; afterward, see the journal.)",
    setting_help_section_heal = "Toggle the display of how much each party member healed.",
    setting_help_section_armor = "Toggle the display of damage absorbed by the armor of enemies and the party. "
        .. "(Displayed only after a fight.)",
    setting_help_section_allies = "Toggle the display of those who fight by your side but are not in your party, such "
        .. "as guards.",
    setting_help_section_other = "Toggle the display of damage enemies take from falls, and of damage or healing that "
        .. "cannot be credited to anyone. (Displayed only from 1% of the party's damage or healing.)",
    setting_help_hit_numbers = "Select how the damage of each hit is displayed. Colored: a number in the attacker's "
        .. "color, as in the meter. Underlined: a white number with a line of that color under it.",
    setting_help_damage_numbers_size = "Adjust the size of damage numbers.",
    -- %s: what the numbers are, in words
    setting_help_boss_hp_numbers = "Select the numbers displayed to the right of the boss's Health gauge. Now: %s.",
    setting_help_enemy_hp_numbers = "Select the numbers displayed above enemies' heads. Now: %s.",
    setting_help_player_numbers = "Select the numbers displayed at your Health and Stamina gauges. Now: %s.",
    setting_help_enemy_hp_size = "Adjust the size of Health numbers and the camp meal timer's number.",
    setting_help_enemy_info = "Select how enemy weaknesses are displayed. Short: one row under the boss's Health "
        .. "gauge. Full: a table of nearby enemies and the boss's debilitation buildup.",
    setting_help_signs_weak = "Toggle the display of the boss's weak point and how many times more damage a melee hit "
        .. "deals to it than to the body. Green: the elements and weapons that work best.",
    setting_help_signs_resist = "Toggle the display of the elements and weapons that work worst on the boss, in red.",
    setting_help_signs_status = "Toggle the display of the debilitation the boss has, or the one closest to setting "
        .. "in.",
    setting_help_enemy_plate = "Toggle the display of a table of nearby enemies: how effective each type of damage and "
        .. "your own weapon are, and which debilitations they are immune to.",
    setting_help_buildup_bars = "Toggle the display of gauges under the boss's Health gauge that show how close it is "
        .. "to each debilitation, to a stagger, and to being knocked down.",
    setting_help_enemy_plate_size = "Adjust the size of the row under the boss's Health gauge.",
    -- the same row when the hints are the full ones
    setting_help_enemy_plate_size_full = "Adjust the size of the enemy table and the boss's debilitation buildup.",
    setting_help_hidden_augments = "Toggle the display of an augment's exact values by its description at the guild.",
    setting_help_hidden_skills = "Toggle the display of how much Stamina the selected skill takes and what the "
        .. "game leaves out about it at the guild.",
    setting_help_hidden_rings = "Toggle the display of a ring's exact values under its description in the Items and "
        .. "Equipment menus.",
    setting_help_hidden_gear = "Toggle the display of hidden values of weapons and armor under their description in "
        .. "the Items and Equipment menus.",
    setting_help_hidden_food = "Toggle the display of how much food, potions, and extracts restore and boost, under "
        .. "their description in the Items menu.",
    setting_help_hidden_camp = "Toggle the display of a meal's exact values and duration when selecting ingredients at "
        .. "camp.",
    setting_help_meal_time = "Select how the time left on a camp meal is displayed beside the status icons. The icon "
        .. "turns gray clockwise.",
    setting_help_toggle_key = "Change the key that shows and hides the meter. Press Confirm, then the new key.",
    setting_help_journal_key = "Change the key that opens and closes the fight journal. Press Confirm, then the new "
        .. "key.",
    setting_help_settings_key = "Change the key that opens and closes the settings. Press Confirm, then the new key.",
    setting_help_pad_open = "L1 and R3 together open the journal and close this screen. (LB\u{A0}and\u{A0}RS on an "
        .. "Xbox controller.)",
    -- the mod's screen: what the keys at its bottom do
    hint_details = "Details", -- into a fight
    hint_select = "Select", -- with the arrows
    hint_reset_all = "Reset All",
    hint_reset_selected = "Reset Selected", -- one row, or one cell of a table
    hint_start_over = "Start Over", -- the whole session
    -- its questions before a reset, and their answers
    dialog_reset = "This will restore all settings to their defaults, including keys and the meter's position. The "
        .. "language and the fight journal will not change. Proceed?",
    dialog_start_over = "Start “Whole Session” over? It will hold only new fights. The earlier ones stay in the list.",
    dialog_yes = "Yes",
    dialog_no = "No",
    -- its journal: in place of the summary without a fight, in place of the list when it is switched off
    journal_empty = "No fights yet",
    journal_off_where = "The fight journal is off. You can turn it on in the settings: “General” → “Fight Journal”.",
    -- what the keys at the bottom of the mod's screen do
    hint_confirm = "Confirm",
    hint_cancel = "Cancel", -- the wait for one, or the moving of the meter
    hint_back = "Back",
    -- while the meter is being moved: what the arrows do, and a confirm
    hint_move = "Move",
    hint_done = "Done",
    -- REFramework's menu: where the settings are (%s: the settings key's name), the button that opens them, the label
    -- of the settings key's button; what is wrong: a part of the mod is off, the game's drawing is not to be had yet
    settings_in_window = "Settings: the %s key",
    open_settings = "Open Settings",
    menu_settings_key = "Settings Key",
    menu_part_off = "Part of the mod is off after errors. Reload your save.",
    menu_drawer_waiting = "The mod broke and is trying to start again.",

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
    -- message is missing: the game's own words, as the titles of its tutorial pages have them. Electric is
    -- "benumbed" there; it has no word for Blind and WetElectric (a wet enemy's shock, the buildup bars' alone)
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
    status_WetElectric = "Shock (Wet)",

    -- the enemy plate in the fight (ui/enemy_plate.lua): the kinds not listed, a kind's statuses that do not work on
    -- it (its name, then the list), the "you" line (what the player hits with and what it gets), the part rows'
    -- labels, an enchant's element; a row with no table read, the "you" line's other kinds at the mult ×1; the
    -- table's column headers, short; an enemy's state next to its name (the game's ids)
    plate_more = "+%d more",
    plate_immune = "%s: immune to %s",
    plate_you = "you: %s",
    plate_head = "Head",
    plate_weak = "Weak Point",
    plate_enchant = "%s (enchant)",
    plate_no_data = "No Data",
    plate_others = "others %s",
    plate_col_Slash = "Slash",
    plate_col_Blow = "Strike",
    plate_col_Shoot = "Rngd",
    plate_col_Fire = "Fire",
    plate_col_Ice = "Ice",
    plate_col_Thunder = "Ltng",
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
    buildup_blown = "Knockdown",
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
    signs_place_spot = "Weak Point",

    -- the hidden-stats panel on the augments and item screens (hidden_stats_model.lua; the names of its other rows are
    -- in hidden_stats_rows.lua): the line of a thing whose number was not found in the game; what a share of a stat
    -- comes to with the most it adds up to ("+18", "+356"); a fixed amount and what it is of all of the attack ("+30",
    -- "+3.8%")
    hs_none = "no number found in the game",
    hs_most = "%s (max %s)",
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
    camp_use = "cost %s",
    camp_loss = "loss gauge %s",
    camp_length = "Duration",
    -- about so many enemies of a hundred, in the row of more loot
    count_in_hundred_one = "≈ %s in 100 enemies",
    count_in_hundred_few = "≈ %s in 100 enemies",
    count_in_hundred_many = "≈ %s in 100 enemies",
    count_in_hundred_other = "≈ %s in 100 enemies",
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
    jmore_kinds = "%d more", -- names that the line does not have

    -- the journal: the page of the whole session, in the row of the fights before the newest
    jsession = "Whole Session", -- where a fight has jfight_of
    jno_session = "No fights in this session yet",
    jfights_one = "%s fight",
    jfights_few = "%s fights",
    jfights_many = "%s fights",
    jfights_other = "%s fights",
    jfights_kinds = "with bosses %s, without %s", -- how many of them, after their number and time
    jcol_fought = "In Fight", -- the time
    jcol_share = "Share",
    jcol_boss = "With Bosses", -- the damage a second in those fights
    jcol_rest = "Without", -- and in the others
    jcol_total = "Total Damage",
    jbosses = "Bosses",

    -- the journal: the last row of a list that is longer than its place (%s: the count, I18n.tn picks the form; few
    -- and many are Russian forms)
    jmore = "%d more",
    jmore_skills_one = "%s more skill",
    jmore_skills_few = "%s more skills",
    jmore_skills_many = "%s more skills",
    jmore_skills_other = "%s more skills",

    -- the journal: the headings of the tables
    jparty = "Party", -- the row of the totals
    jcol_per_sec = "Per Second",
    jcol_taken = "Taken",
    jcol_armor = "Absorbed", -- by the party's armor, a percent
    jcol_hits = "Hits",
    jcol_damage = "Damage",
    jcol_avg = "Average",
    jcol_max = "Max",
    jparty_all = "Whole Party", -- the choice that shows every party member's skills

    -- the journal: the enemies
    jof = "%d of %d", -- killed, all of the row
    jkilled_count = "killed %d of %d",
    jalive = "alive",
    jalive_left = "alive, %s", -- in the summary after a fight: the HP it has left
    jalive_all = "alive", -- several in one row, none killed
    jalive_hp = "alive, %s of %s HP",
    jkilled_at = "killed at %s", -- fight time, e.g. "4:12"
    jkilled_by = "killed by %s", -- who dealt the killing blow, the time not known
    jkilled_at_by = "killed at %s, by %s",
    jfull_hp = "%s HP", -- under an enemy's name in the list of the Enemies tab: its full HP, a number or jupto
    jupto = "up to %s", -- the full HP of the largest of several enemies
    jimmune = "No Effect", -- before the statuses that cannot work on it
    jplace_body = "Body", -- the rows of the table of its weaknesses, beside signs_place_*: what takes a hit
    jplace_hard = "Toughest Part", -- the part of it that takes the least
    jplace_in = "%s, %s", -- the place, the state the enemy is in: "Head, enraged"
    jstate_Angry = "enraged", -- app.RegionStatusCtrl's states
    jstate_Injured = "injured",
    jstate_HeartExposure = "heart exposed",
    jstate_Rampage = "rampaging",
    jstate_Serious = "2nd phase", -- of the last boss of the expansion
    jother_enemies = "Other Enemies", -- the damage enemies did to it
    jattacks = "Dealt by It", -- the damage it did, before its amount
    no_data = "No Data",
    jno_hits = "No Hits",
    jno_damage = "No Damage", -- hits that took no HP

    -- the journal: the summary's highlights
    jtop = "Highlights",
    jtop_hit = "Strongest Hit",
    jtop_skill = "Most Damage Dealt", -- of one skill
    jtop_taken = "Most Damage Taken", -- by one member from one source
    jtop_armor = "Absorbed by the Party's Armor",
    jtop_defence = "Absorbed by the Enemies' Armor",
}
