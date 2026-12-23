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

    -- the settings window: its title, its pages, the names of their rows, short (the page's name says what they are
    -- about; an indented one belongs to the one above it)
    settings_title = "Settings",
    sgroup_general = "General",
    setting_scale = "Size", -- of everything the mod draws, a percent
    setting_language = "Language",
    setting_renderer = "Drawn by", -- who draws the mod: the game itself or REFramework
    setting_debug = "Debug",
    sgroup_meter = "Meter",
    setting_meter_in_fight = "Opens in a fight", -- whether a new fight shows the meter by itself
    setting_summary_after_fight = "Summary after a fight", -- whether the end of a fight shows it by itself
    setting_summary_autohide = "Summary hides after",
    setting_bar_px = "Bars", -- their thickness in px, when REFramework draws
    setting_bar_size = "Bars", -- their thickness as a percent, when the game draws
    setting_shadow = "Shadow",
    setting_outline = "Outline",
    setting_halo = "Backdrop", -- a soft dark patch behind the meter's text, a switch
    setting_opacity = "Opacity", -- how dark the backdrop is, a percent
    setting_window_x = "Left", -- where the meter is, in px
    setting_window_y = "Top",
    sgroup_sections = "Meter sections", -- a table: a section of the meter, whether it is there in a fight and after it
    scol_live = "In a fight",
    scol_summary = "After it",
    setting_section_enemies = "Enemies",
    setting_section_damage = "Dealt",
    setting_section_taken = "Taken",
    setting_section_heal = "Healing",
    setting_section_armor = "Absorbed",
    setting_section_allies = "Allies",
    setting_section_other = "Other",
    sgroup_numbers = "Numbers",
    setting_damage_numbers = "Damage to enemies",
    setting_damage_numbers_style = "Style",
    setting_damage_numbers_size = "Size",
    setting_boss_hp_numbers = "Boss health",
    setting_enemy_hp_numbers = "Enemy health",
    setting_enemy_hp_size = "Size",
    setting_player_numbers = "My health",
    sgroup_enemy = "Enemy in a fight",
    setting_enemy_info = "Show", -- what a fight tells of the enemies
    setting_signs_weak = "Weaknesses",
    setting_signs_resist = "Resistances",
    setting_signs_status = "Status",
    setting_enemy_plate = "Enemy plate",
    setting_buildup_bars = "Status buildup",
    setting_enemy_plate_size = "Size",
    sgroup_hidden_stats = "Hidden stats",
    setting_hidden_augments = "Augments",
    setting_hidden_rings = "Rings",
    setting_hidden_gear = "Weapons and armor",
    setting_hidden_food = "Food and potions",
    setting_hidden_camp = "Campfire meal",
    setting_meal_time = "Food buff timer",
    setting_hidden_stats_size = "Size",
    sgroup_journal = "Journal",
    setting_journal = "Keep a journal",
    setting_history_file = "Save to a file",
    sgroup_keys = "Keys",
    setting_toggle_key = "Meter", -- the key that shows / hides the meter
    setting_journal_key = "Journal",
    setting_pad_open = "Journal, gamepad", -- under "Keys" too: what opens the journal on a gamepad
    setting_settings_key = "Settings",
    -- the switches of the meter's sections by their own names (the window shows them as the cells of its table)
    setting_live_damage = "Damage to enemies",
    setting_live_taken = "Damage to party",
    setting_live_heal = "Healing",
    setting_show_allies = "Allies",
    setting_live_other = "Other",
    setting_summary_enemies = "Enemies",
    setting_summary_damage = "Dealt",
    setting_summary_armor = "Absorbed",
    setting_summary_heal = "Healing",
    setting_summary_allies = "Allies",
    setting_summary_other = "Other",

    -- the settings window: the values as text (svalue_*: %d a whole number of percent, pixels or seconds; the HP
    -- formats by name: what the numbers show)
    lang_auto = "Same as game",
    lang_en = "English",
    lang_ru = "Russian",
    renderer_native = "The game",
    renderer_imgui = "REFramework",
    dnum_rise = "Numbers",
    dnum_plates = "Plates",
    pad_open_l1_r3 = "L1 + R3",
    pad_open_off = "Off",
    enemy_info_signs = "Signs",
    enemy_info_full = "Details",
    enemy_info_off = "Off",
    meal_time_picture = "Picture",
    meal_time_number = "Number",
    meal_time_both = "Both",
    meal_time_off = "Off",
    hpfmt_off = "Off",
    hpfmt_current = "HP",
    hpfmt_current_max = "HP and max",
    hpfmt_percent = "%",
    hpfmt_current_percent = "HP and %",
    hpfmt_all = "HP, max and %",
    switch_on = "On",
    switch_off = "Off",
    svalue_pct = "%d%%",
    svalue_px = "%d px",
    svalue_sec = "%d s",
    svalue_never = "Never",
    press_a_key = "Press a key (Esc cancels)", -- on the key's row while it waits, and on REFramework's button
    press_a_key_pad = "Press a key on the keyboard", -- there when the wait was asked for with the gamepad

    -- the HP numbers, each format as it looks (in the help of its rows; an example: 12 340 HP of 18 000)
    hpnum_off = "off",
    hpnum_current = "12 340",
    hpnum_current_max = "12 340 / 18 000",
    hpnum_percent = "69%",
    hpnum_current_percent = "12 340 · 69%",
    hpnum_all = "12 340 / 18 000 · 69%",

    -- the settings window: the help of the chosen row (%s: the HP numbers' format as it looks); settings_no_effect
    -- comes after it on a row that does nothing as the other settings are
    setting_help_scale = "The size of everything the mod draws, except the signs at the boss and, when the game "
        .. "draws, the hidden stats. Looks the same at any resolution.",
    setting_help_language = "The mod's language. “Same as game”: the one the game is in.",
    setting_help_renderer = "The game draws the mod in its own font and frames. REFramework: the look before 2.0, also "
        .. "the fallback.",
    setting_help_debug = "Write a debug log for the developer. Usually not needed.",
    setting_help_meter_in_fight = "When off, a fight does not open the meter by itself, its key shows it.",
    setting_help_summary_after_fight = "When off, the meter hides as the fight ends, its key shows the summary.",
    setting_help_summary_autohide = "How many seconds after a fight the summary hides.",
    setting_help_bar_px = "How thick the meter's bars are.",
    setting_help_bar_size = "How thick the meter's bars are.",
    setting_help_shadow = "A shadow under the text and the numbers.",
    setting_help_outline = "A dark outline around the numbers, so they read on a bright background.",
    setting_help_halo = "A soft dark patch behind the text.",
    setting_help_opacity = "How dark the backdrop is.",
    setting_help_window_x = "The meter's left edge from the left of the screen.",
    setting_help_window_y = "The meter's top edge from the top of the screen.",
    setting_help_section_enemies = "Who was killed and how much health each had. There is no such section in a fight.",
    setting_help_section_damage = "The party's damage to enemies.",
    setting_help_section_taken = "The enemies' damage to the party. After a fight it is in the journal.",
    setting_help_section_heal = "How much each one healed.",
    setting_help_section_armor = "How much damage the armor absorbed. There is no such section in a fight.",
    setting_help_section_allies = "The damage of those who fought nearby but are not in the party.",
    setting_help_section_other = "Falls and the environment count here too.",
    setting_help_damage_numbers = "Damage numbers where a hit lands on an enemy.",
    setting_help_damage_numbers_style = "Numbers or plates in the color of whoever hits.",
    setting_help_damage_numbers_size = "The size of the damage numbers.",
    setting_help_boss_hp_numbers = "Numbers at the boss's bar. Now: %s.",
    setting_help_enemy_hp_numbers = "Numbers over enemies. Now: %s.",
    setting_help_enemy_hp_size = "The size of all the health numbers, of the status buildup and of the food buff "
        .. "timer's number.",
    setting_help_player_numbers = "Numbers by your health and stamina bars: now and max, with the full max in brackets "
        .. "when it is cut.",
    setting_help_enemy_info = "Signs: one row under the boss's bar. Details: the enemy plate and the status buildup.",
    setting_help_signs_weak = "The boss's weak part and how many times more a melee hit does there than on the body. "
        .. "Green: the elements and weapons that work better than the rest.",
    setting_help_signs_resist = "Red: the elements and weapons that work clearly worse on the boss than the rest.",
    setting_help_signs_status = "The status that is on the boss or will set off soon.",
    setting_help_enemy_plate = "What the enemies near you are weak to, what does not work on them and how your damage "
        .. "fares. Only with “Details”.",
    setting_help_buildup_bars = "How far each status is from setting off and how many more hits it takes. Only with "
        .. "“Details”.",
    setting_help_enemy_plate_size = "The size of the signs at the boss and of the enemy plate.",
    setting_help_hidden_augments = "What the augment under the cursor really gives: at the guild, under its "
        .. "description.",
    setting_help_hidden_rings = "What the ring under the cursor really gives: under its description in your items and "
        .. "when changing equipment.",
    setting_help_hidden_gear = "What the game leaves out about weapons and armor: under their description in your "
        .. "items and when changing equipment.",
    setting_help_hidden_food = "What food, potions and extracts heal and boost: under their description in your items.",
    setting_help_hidden_camp = "What the meal gives and how long it lasts: in the window of effects where you choose "
        .. "the meat.",
    setting_help_meal_time = "How much longer the campfire meal works: to the right of the signs over your health bar.",
    setting_help_hidden_stats_size = "The size of the panel when REFramework draws. When the game does, the letters are "
        .. "as large as its own.",
    setting_help_journal = "Remember fights for the journal.",
    setting_help_history_file = "So that the fights are still there after you quit the game.",
    setting_help_toggle_key = "Show or hide the meter.",
    setting_help_journal_key = "Open the fight journal.",
    setting_help_pad_open = "Opens and closes the fight journal on a gamepad. On an Xbox one it is LB + RS.",
    setting_help_settings_key = "Open this window.",
    settings_no_effect = "Has no effect now.",
    -- what the keys at the bottom of the settings window do (with "Select" and "Close", as in the journal)
    hint_confirm = "Confirm",
    hint_change = "Change",
    hint_column = "Column", -- of the table of the meter's sections
    hint_assign = "Assign", -- another key
    hint_cancel = "Cancel", -- the wait for one
    hint_back = "Back",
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
    -- it comes to now (%s: "+159"); the change of the damage taken by the player or the pawn; what a fixed amount is of
    -- all of the attack now; how long the health lasts (%s: "26")
    hs_none = "no number found in the game",
    hs_now = "now %s",
    hs_to_you = "to you",
    hs_to_pawn = "to the pawn",
    hs_damage_phys = "Physical damage %s",
    hs_damage_magic = "Magick damage %s",
    hs_attack = "To attack now",
    hs_lasts = "Lasts now",
    hs_lasts_value = "%s s",
    -- how long a boost lasts (hidden_stats_model.lua's length); one day after "after"
    hs_minutes = "%s min",
    hs_minutes_seconds = "%s min %s s",
    hs_seconds = "%s s",
    hs_one_day = "1 day",
    -- a camp meal's numbers in the game's own rows (camp_model.lua): less stamina spent, less max health lost
    camp_use = "use %s",
    camp_loss = "loss %s",
    camp_length = "Duration",
    -- counts in the whole sentences of the same numbers (RINGS.md); the days also in a row's name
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
    jsure = "Sure? Press again", -- the same key's hint for a moment after the first press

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
