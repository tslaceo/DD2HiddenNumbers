package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq = T.test, T.eq
local i18n = require("DD2DamageMeter/i18n")
local en = require("DD2DamageMeter/lang/en")
local ru = require("DD2DamageMeter/lang/ru")

-- Keys the mod relies on, plus the settings labels.
local KEYS = {
    "damage_to_enemies", "damage_to_party", "healing", "per_sec", "fight_over", "victory", "enemies",
    "more_enemies", "dealt", "healed", "armor", "enemy_defence_saved", "party_armor_saved",
    "allies", "other", "normal_attacks", "skill", "item", "killed", "history", "details_hits",
    "details_total", "details_max", "type_Slash", "type_Blow", "type_Shoot", "type_Magic", "type_Enchant",
    "type_NonMagicElement", "type_Fixed",
    "setting_language", "setting_toggle_key", "setting_summary_autohide", "setting_history_size",
    "setting_window_x", "setting_window_y", "setting_opacity", "setting_scale", "setting_show_allies",
    "setting_debug", "lang_auto", "lang_en", "lang_ru",
    -- summary enemy rows and the character details
    "enemy_group_hp", "killed_count", "more_enemies_same_hp", "details_perfect", "details_full_damage", "details_armor_saved",
    "details_guard",
    -- DoT rows in the character details
    "dot_burn", "dot_poison", "dot_shock", "dot_frost", "dot",
    -- the look of the window: its settings and the names of the styles
    "setting_style", "setting_halo", "setting_bar_px", "setting_bar_size", "setting_outline", "setting_shadow",
    "style_frameless", "style_panel",
    -- 0.2: the block switches and the journal's settings; the settings window and the menu's line about it
    "settings_title", "sgroup_journal",
    "switch_on", "switch_off", "settings_hint", "settings_in_window", "open_settings", "setting_settings_key",
    "setting_live_damage", "setting_live_taken", "setting_live_heal", "setting_live_other",
    "setting_summary_enemies", "setting_summary_damage", "setting_summary_armor", "setting_summary_heal",
    "setting_summary_allies", "setting_summary_other",
    "setting_journal", "setting_journal_key", "setting_history_file",
    -- the numbers over the enemies' HP bars: their setting and its six choices as they look
    "setting_enemy_hp_numbers", "hpnum_off", "hpnum_current", "hpnum_current_max",
    "hpnum_percent", "hpnum_current_percent", "hpnum_all", "setting_enemy_hp_size", "setting_boss_hp_numbers",
    -- the damage numbers at the hit point: their group, their settings and the two styles
    "sgroup_damage_numbers", "setting_damage_numbers", "setting_damage_numbers_style", "setting_damage_numbers_size",
    "dnum_rise", "dnum_plates",
    -- the settings window's new look: groups, the table, values with units, the HP formats by name, the menu's label
    "sgroup_look", "sgroup_show", "sgroup_hp_numbers", "sgroup_keys", "sgroup_other", "scol_live", "scol_summary",
    "svalue_pct", "svalue_px", "svalue_sec", "svalue_never", "hpfmt_off", "hpfmt_current", "hpfmt_current_max",
    "hpfmt_percent", "hpfmt_current_percent", "hpfmt_all", "menu_settings_key",
    -- the enemies' own damage, a party member's own damage and heals by source
    "env", "own_blood_pact", "own_self", "own_lifesteal", "own_regen", "setting_help_section_other",
    -- the enemy plate's texts, and its table's column headers
    "plate_more", "plate_immune", "plate_you", "plate_head", "plate_weak", "plate_enchant", "plate_no_data",
    "plate_others", "plate_col_Slash", "plate_col_Blow", "plate_col_Shoot", "plate_col_Fire", "plate_col_Ice",
    "plate_col_Thunder", "plate_col_Light", "plate_col_Magic",
    -- the enemy's state next to its name
    "plate_state_Angry", "plate_state_Injured", "plate_state_Down", "plate_state_Flight", "plate_state_HeartExposure",
    "plate_state_Rampage", "plate_state_Possess", "plate_state_GhostWrapped",   -- seen by the collector
    -- the status buildup bars under the boss bar: their switch, and the hits left in every plural form
    "setting_buildup_bars", "setting_help_buildup_bars", "buildup_hits_one", "buildup_hits_few", "buildup_hits_many",
    "buildup_hits_other", "status_WetElectric", "buildup_lean", "buildup_blown",
    -- an active status's time left and the resistance
    "buildup_left", "buildup_resist",
    -- the player's own numbers by the HUD's bars: their switch
    "setting_player_numbers", "setting_help_player_numbers",
    -- the enemy plate's settings group
    "sgroup_enemy_plate", "setting_enemy_plate", "setting_enemy_plate_size", "setting_help_enemy_plate",
    "setting_help_enemy_plate_size",
    -- the hidden-stats panel's own texts
    "hs_none", "hs_legend", "hs_yours", "hs_pawns", "hs_base_hint",
    -- whose base in English, the total line, the most damage taken it can cut
    "hs_whose_yours", "hs_whose_pawns", "hs_whose_none", "hs_total_phys", "hs_total_magic", "hs_damage_phys_yours",
    "hs_damage_phys_pawns", "hs_damage_magic_yours", "hs_damage_magic_pawns",
    -- the hidden-stats panel's settings group
    "sgroup_hidden_stats", "setting_hidden_stats", "setting_hidden_stats_size", "setting_help_hidden_stats",
    "setting_help_hidden_stats_size",
    -- who draws the mod, and what a fight says of an enemy: the clean view's signs or the full view
    "setting_renderer", "renderer_native", "renderer_imgui", "setting_help_renderer", "setting_enemy_info",
    "enemy_info_signs", "enemy_info_full", "enemy_info_off", "setting_help_enemy_info", "setting_signs_weak",
    "setting_signs_resist", "setting_signs_status", "setting_help_signs_weak", "setting_help_signs_resist",
    "setting_help_signs_status",
}

-- The hidden-stats panel's texts, key -> { ru, en }.
local HS_TEXTS = {
    hs_none = { "числа в игре не нашлось", "no number found in the game" },
    hs_legend = { "≈ другие моды не подтверждают · ? догадка", "≈ not confirmed by other mods · ? a guess" },
    -- the base in brackets, then what it gives now; English says whose base before the stat
    hs_yours = { "(у тебя %s) — сейчас %s", "(%s) — %s now" },
    hs_pawns = { "(у пешки %s) — сейчас %s", "(%s) — %s now" },
    hs_base_hint = { "(число в скобках на экране статуса)", "(the number in brackets on the status screen)" },
    hs_whose_yours = { "", "your" },
    hs_whose_pawns = { "", "the pawn's" },
    hs_whose_none = { "", "the" },
    -- the total before → after; the most damage taken it can cut
    hs_total_phys = { "защита %s → %s (%s)", "defense %s → %s (%s)" },
    hs_total_magic = { "маг. защита %s → %s (%s)", "magick defense %s → %s (%s)" },
    hs_damage_phys_yours = { "до %s физ. урона по тебе", "up to %s physical damage taken" },
    hs_damage_phys_pawns = { "до %s физ. урона по пешке", "up to %s physical damage the pawn takes" },
    hs_damage_magic_yours = { "до %s маг. урона по тебе", "up to %s magick damage taken" },
    hs_damage_magic_pawns = { "до %s маг. урона по пешке", "up to %s magick damage the pawn takes" },
}

-- The settings window's texts (its new look: short names, a table, units, help lines), key -> { ru, en }.
local SETTINGS_TEXTS = {
    settings_title = { "Настройки", "Settings" },
    switch_on = { "вкл", "on" },
    switch_off = { "выкл", "off" },
    settings_in_window = { "Настройки — в окне мода, клавиша %s", "The settings are in the mod's own window, key %s" },
    open_settings = { "Открыть окно настроек", "Open the settings window" },
    menu_settings_key = { "Клавиша окна настроек", "Settings window key" },
    -- the groups
    sgroup_look = { "Вид метра", "Meter look" },
    sgroup_show = { "Что показывать", "What to show" },
    sgroup_damage_numbers = { "Цифры урона", "Damage numbers" },
    sgroup_hp_numbers = { "Цифры здоровья", "Health numbers" },
    sgroup_enemy_plate = { "Враг в бою", "Enemy in a fight" },
    sgroup_hidden_stats = { "Скрытые числа", "Hidden stats" },
    sgroup_journal = { "Журнал", "Journal" },
    sgroup_keys = { "Клавиши", "Keys" },
    sgroup_other = { "Прочее", "Other" },
    -- the rows
    setting_renderer = { "Отрисовка", "Drawn by" },
    setting_style = { "Стиль", "Style" },
    setting_scale = { "Размер", "Size" },
    setting_opacity = { "Фон", "Background" },
    setting_shadow = { "Тень", "Shadow" },
    setting_outline = { "Обводка", "Outline" },
    setting_halo = { "Ореол", "Halo" },
    setting_bar_px = { "Полосы", "Bars" },
    setting_bar_size = { "Полосы", "Bars" },
    setting_window_x = { "Позиция X", "Position X" },
    setting_window_y = { "Позиция Y", "Position Y" },
    scol_live = { "Бой", "Fight" },
    scol_summary = { "Сводка", "Summary" },
    setting_section_enemies = { "Враги", "Enemies" },
    setting_section_damage = { "Нанесено", "Dealt" },
    setting_section_taken = { "Получено", "Taken" },
    setting_section_heal = { "Лечение", "Healing" },
    setting_section_armor = { "Броня", "Armor" },
    setting_section_allies = { "Союзники", "Allies" },
    setting_section_other = { "Прочее", "Other" },
    setting_meter_in_fight = { "Метр открывается в бою", "Meter opens in a fight" },
    setting_summary_autohide = { "Сводка гаснет через", "Summary hides after" },
    setting_damage_numbers = { "Показывать", "Show" },
    setting_damage_numbers_style = { "Вид", "Style" },
    setting_damage_numbers_size = { "Размер", "Size" },
    setting_boss_hp_numbers = { "У босса", "At the boss" },
    setting_enemy_hp_numbers = { "Над врагами", "Over enemies" },
    setting_enemy_hp_size = { "Размер", "Size" },
    setting_player_numbers = { "Моё здоровье и выносливость", "My health and stamina" },
    setting_enemy_info = { "Показывать", "Show" },
    setting_signs_weak = { "Слабости", "Weaknesses" },
    setting_signs_resist = { "Стойкость", "Resistances" },
    setting_signs_status = { "Статус", "Status" },
    setting_enemy_plate = { "Плашка врагов", "Enemy plate" },
    setting_enemy_plate_size = { "Размер", "Size" },
    setting_hidden_stats = { "Показывать", "Show" },
    setting_hidden_stats_size = { "Размер", "Size" },
    setting_journal = { "Вести журнал", "Keep a journal" },
    setting_history_size = { "Хранить боёв", "Fights kept" },
    setting_history_file = { "Сохранять между запусками", "Save between sessions" },
    setting_toggle_key = { "Метр", "Meter" },
    setting_journal_key = { "Журнал", "Journal" },
    setting_settings_key = { "Настройки", "Settings" },
    setting_language = { "Язык", "Language" },
    setting_debug = { "Отладка", "Debug" },
    -- the switches of the sections keep their own names
    setting_live_damage = { "Урон по врагам", "Damage to enemies" },
    setting_live_taken = { "Урон по группе", "Damage to party" },
    setting_live_heal = { "Лечение", "Healing" },
    setting_show_allies = { "Союзники", "Allies" },
    setting_live_other = { "Прочее", "Other" },
    setting_summary_enemies = { "Враги", "Enemies" },
    setting_summary_damage = { "Нанесено", "Dealt" },
    setting_summary_armor = { "Броня", "Armor" },
    setting_summary_heal = { "Лечение", "Healing" },
    setting_summary_allies = { "Союзники", "Allies" },
    setting_summary_other = { "Прочее", "Other" },
    -- the values
    style_frameless = { "Без панели", "No panel" },
    style_panel = { "Панель", "Panel" },
    renderer_native = { "Игра", "The game" },
    renderer_imgui = { "REFramework", "REFramework" },
    enemy_info_signs = { "Знаки", "Signs" },
    enemy_info_full = { "Подробно", "Details" },
    enemy_info_off = { "Ничего", "Nothing" },
    lang_auto = { "Как в игре", "Same as game" },
    dnum_rise = { "Цифры", "Numbers" },
    dnum_plates = { "Плашки", "Plates" },
    hpfmt_off = { "выкл", "off" },
    hpfmt_current = { "HP", "HP" },
    hpfmt_current_max = { "HP / макс.", "HP / max" },
    hpfmt_percent = { "%", "%" },
    hpfmt_current_percent = { "HP и %", "HP and %" },
    hpfmt_all = { "HP / макс. и %", "HP / max and %" },
    svalue_pct = { "%d %%", "%d%%" },
    svalue_px = { "%d px", "%d px" },
    svalue_sec = { "%d с", "%d s" },
    svalue_never = { "никогда", "never" },
    -- each HP format as it looks (the help line of the HP rows shows it)
    hpnum_off = { "выкл", "off" },
    hpnum_current = { "12 340", "12 340" },
    hpnum_current_max = { "12 340 / 18 000", "12 340 / 18 000" },
    hpnum_percent = { "69%", "69%" },
    hpnum_current_percent = { "12 340 · 69%", "12 340 · 69%" },
    hpnum_all = { "12 340 / 18 000 · 69%", "12 340 / 18 000 · 69%" },
    -- the help lines (the table's line without «этот», to fit two lines)
    setting_help_renderer = { "Игра рисует мод своим шрифтом и рамками. REFramework — прежний вид, он же запасной.",
        "The game: its own font and frames. REFramework: the look before 2.0, also used if the game's cannot start." },
    setting_help_style = { "Панель — тёмная подложка под метром. Без панели — только текст и полосы.",
        "Panel: a dark backing under the meter. No panel: only the text and the bars." },
    setting_help_scale = { "Размер всего, что рисует мод, кроме знаков у босса. На любом экране выглядит одинаково.",
        "The size of everything the mod draws except the signs at the boss. Looks the same at any resolution." },
    setting_help_opacity = { "Насколько тёмная подложка: больше — темнее. Без панели — плотность ореола.",
        "How dark the backing is: more is darker. Without the panel, how dense the halo is." },
    setting_help_shadow = { "Тень под текстом и цифрами.", "A shadow under the text and the numbers." },
    setting_help_outline = { "Тёмная обводка вокруг цифр, чтобы читались на светлом фоне.",
        "A dark outline around the numbers, so they read on a bright background." },
    setting_help_halo = { "Мягкое тёмное пятно за текстом. Работает только без панели.",
        "A soft dark patch behind the text. Only without the panel." },
    setting_help_bar_px = { "Толщина полос урона. Работает только без панели.",
        "How thick the damage bars are. Only without the panel." },
    setting_help_bar_size = { "Толщина полос в метре. Тоньше некоторого предела полоса игры не бывает, поэтому малые "
        .. "значения могут выглядеть одинаково. Работает только без панели.",
        "How thick the meter's bars are. The game's bar gets no thinner than a certain limit, so low values may look "
        .. "the same. Only without the panel." },
    setting_help_window_x = { "Левый край метра от левого края экрана.",
        "The meter's left edge from the left of the screen." },
    setting_help_window_y = { "Верхний край метра от верха экрана.", "The meter's top edge from the top of the screen." },
    setting_help_section = {
        "„%s“ — показывать ли раздел в метре во время боя и в сводке после боя. — значит, такого раздела там нет.",
        "“%s”: whether the meter shows this section in a fight and in the summary after it. — means none there." },
    setting_help_meter_in_fight = { "Выкл. — бой сам не открывает метр, показать его можно клавишей «Метр».",
        "Off: a fight does not open the meter. The “Meter” key shows it." },
    setting_help_summary_autohide = { "Через сколько секунд после боя прятать сводку. 0 — никогда не прятать.",
        "How many seconds after a fight the summary hides. 0: never." },
    setting_help_damage_numbers = { "Числа урона в точке удара по врагу.",
        "Damage numbers where a hit lands on an enemy." },
    setting_help_damage_numbers_style = { "Цифры или плашки цвета того, кто бьёт.",
        "Numbers or plates in the color of whoever hits." },
    setting_help_damage_numbers_size = { "Размер чисел урона.", "The size of the damage numbers." },
    setting_help_hp_numbers = { "Как показывать здоровье. Сейчас: «%s».", "How health is shown. Now: “%s”." },
    setting_help_enemy_hp_size = { "Размер цифр здоровья у босса и над врагами.",
        "The size of the health numbers at the boss and over enemies." },
    setting_help_player_numbers = {
        "Числа у твоих полос здоровья и выносливости: сейчас / предел, в скобках полный предел, когда он урезан.",
        "Numbers by your health and stamina bars: now / max, with the full max in brackets when it is cut." },
    setting_help_enemy_plate = { "В бою: к чему уязвимы враги рядом, что их не берёт и как по ним проходит твой урон.",
        "In a fight: what the enemies near you are weak to, what does not work on them and how your damage fares." },
    setting_help_enemy_info = {
        "Знаки — одна строка под полосой босса. Подробно — плашка врагов и накопление статусов.",
        "Signs: one row under the boss's bar. Details: the enemy plate and the status buildup." },
    setting_help_signs_weak = {
        "Слабое место босса и во сколько раз удар в ближнем бою туда сильнее, чем по телу. Зелёные — стихии и оружие, "
        .. "которые бьют по боссу лучше прочих.",
        "The boss's weak part and how many times more a melee hit does there than on the body. Green: the elements "
        .. "and weapons that work best on him." },
    setting_help_signs_resist = { "Красные — стихии и оружие, которые бьют по боссу заметно хуже прочих.",
        "Red: the elements and weapons that work worst on the boss." },
    setting_help_signs_status = { "Статус, который действует на босса или скоро сработает: накопился примерно на "
        .. "треть и больше.",
        "The status in effect on the boss, or the one closest to setting off, once it is about a third of the way "
        .. "there." },
    setting_help_enemy_plate_size = { "Размер знаков у босса и плашки врагов.",
        "The size of the signs at the boss and of the enemy plate." },
    setting_help_hidden_stats = {
        "Сколько на деле даёт усилитель или кольцо под курсором: в гильдии, в предметах и при смене снаряжения.",
        "What the augment or ring under the cursor really gives, in numbers: at the guild, in your items and when "
            .. "changing equipment." },
    setting_help_hidden_stats_size = { "Размер панели скрытых чисел.", "The size of the hidden stats panel." },
    setting_help_journal = { "Запоминать бои для журнала (%s).", "Remember fights for the journal (%s)." },
    setting_help_history_size = { "Сколько последних боёв помнить, до %d.",
        "How many recent fights to remember, up to %d." },
    setting_help_history_file = { "Хранить бои в файле history.json, чтобы они не пропадали после выхода из игры.",
        "Keep the fights in history.json, so they are still there after you quit the game." },
    setting_help_toggle_key = { "Показать или скрыть метр.", "Show or hide the meter." },
    setting_help_journal_key = { "Открыть журнал боёв.", "Open the fight journal." },
    setting_help_settings_key = { "Открыть это окно.", "Open this window." },
    setting_help_key = { "%s Enter — назначить другую клавишу.", "%s Enter: choose another key." },
    setting_help_language = { "Язык мода. «Как в игре» — тот же, что выбран в игре.",
        "The mod's language. “Same as game”: the one the game is in." },
    setting_help_debug = { "Записывать отладочный лог для разработчика. Обычно не нужно.",
        "Write a debug log for the developer. Usually not needed." },
    -- the hint: two lines of text in three, to fit the narrower window
    settings_hint = {
        "Вверх/Вниз — выбор · Влево/Вправо — изменить\nEnter — вкл/выкл · PgUp/PgDn — группы\n"
            .. "%s — закрыть · мышь — с меню REFramework",
        "Up/Down — select · Left/Right — change\nEnter — on/off · PgUp/PgDn — groups\n"
            .. "%s — close · mouse — with the REFramework menu" },
}

-- The journal's texts, key -> { ru, en }.
local JOURNAL_TEXTS = {
    decimal_sep = { ",", "." },
    element_Fire = { "Огонь", "Fire" }, element_Ice = { "Лёд", "Ice" }, element_Thunder = { "Молния", "Lightning" },
    element_Light = { "Свет", "Holy" }, element_Dark = { "Тьма", "Dark" },
    -- (the statuses by the game's own words; it has none for a shock and Blind)
    status_Poison = { "Отравление", "Blighted" },
    status_VirulentPoison = { "Быстродействующий яд", "Fulminant Poison" },
    status_Sleep = { "Сон", "Sleep" }, status_Faint = { "Обморок", "Unconscious" },
    status_Frostbite = { "Обморожение", "Frostbite" }, status_Freeze = { "Ледяные оковы", "Ice-Bound" },
    status_Electric = { "Электричество", "Shock" }, status_Wet = { "Намокание", "Drenched" },
    status_Oil = { "Осмоление", "Tarred" }, status_FireSpread = { "Воспламенение", "Caught Fire" },
    status_OilSpread = { "Сожжение", "Torched" }, status_Silence = { "Немота", "Silence" },
    status_Stone = { "Окаменение", "Petrification" }, status_Blind = { "Ослепление", "Blindness" },
    job_1 = { "Боец", "Fighter" }, job_2 = { "Лучник", "Archer" }, job_3 = { "Маг", "Mage" },
    job_4 = { "Вор", "Thief" }, job_5 = { "Воин", "Warrior" }, job_6 = { "Чародей", "Sorcerer" },
    job_7 = { "Мистический копейщик", "Mystic Spearhand" }, job_8 = { "Маг-лучник", "Magick Archer" },
    job_9 = { "Иллюзионист", "Trickster" }, job_10 = { "Ратник", "Warfarer" },
    -- the tabs, the header, the hints
    jtab_summary = { "Сводка", "Summary" }, jtab_enemies = { "Враги", "Enemies" }, jtab_skills = { "Навыки", "Skills" },
    jtab_defense = { "Защита", "Defense" },
    jfight_of = { "Бой %d из %d", "Fight %d of %d" }, jno_fights = { "Боёв пока нет", "No fights yet" },
    jmore_kinds = { "ещё %d", "%d more" }, jselect = { "Выбрать", "Select" }, jclose = { "Закрыть", "Close" },
    -- rows that did not fit
    jmore = { "Ещё %d", "%d more" },
    jmore_skills_one = { "Ещё %s навык", "%s more skill" }, jmore_skills_few = { "Ещё %s навыка", "%s more skills" },
    jmore_skills_many = { "Ещё %s навыков", "%s more skills" },
    jmore_skills_other = { "Ещё %s навыка", "%s more skills" },
    -- the party's tables
    jparty = { "Группа", "Party" }, jcol_per_sec = { "В секунду", "Per second" }, jcol_taken = { "Получено", "Taken" },
    jcol_armor = { "Броня сняла", "Armor took off" },
    jcol_hits = { "Ударов", "Hits" }, jcol_damage = { "Урон", "Damage" },
    jcol_avg = { "Средний", "Average" }, jcol_max = { "Макс.", "Max" }, jparty_all = { "Вся группа", "Whole party" },
    -- the enemies
    jof = { "%d из %d", "%d of %d" }, jkilled_count = { "убито %d из %d", "killed %d of %d" },
    jalive = { "жив", "alive" }, jalive_all = { "живы", "alive" },
    jalive_hp = { "жив, %s из %s HP", "alive, %s of %s HP" },
    jkilled_at = { "убит на %s", "killed at %s" }, jkilled_by = { "добил %s", "killed by %s" },
    jkilled_at_by = { "убит на %s, добил %s", "killed at %s, by %s" }, jhp_upto = { "до %s HP", "up to %s HP" },
    jimmune = { "Не действует", "No effect" }, jother_enemies = { "Другие враги", "Other enemies" },
    jattacks = { "Сам нанёс", "Dealt by it" }, no_data = { "Нет данных", "No data" },
    jno_hits = { "Ударов не было", "No hits" }, jno_damage = { "Урона не было", "No damage" },
    -- the highlights
    jtop = { "Главное", "Highlights" }, jtop_hit = { "Самый сильный удар", "Strongest hit" },
    jtop_skill = { "Больше всего урона", "Most damage" }, jtop_taken = { "Больше всех получил", "Most taken" },
    jtop_armor = { "Броня группы сняла", "Party armor took off" },
    jtop_defence = { "Броня врагов сняла", "Enemy defense took off" },
}

-- The journal's new look (the redesign): renamed and new texts, key -> { ru, en }.
local REDESIGN_TEXTS = {
    enemy_defence_saved = { "Срезано защитой врагов", "Cut by enemy defense" },
    party_armor_saved = { "Поглотила броня группы", "Absorbed by party armor" },
    details_armor_saved = { "Броня поглотила", "Armor absorbed" },
    unknown_skill = { "Неизвестный навык", "Unknown skill" },
    -- the meter keeps its own words for the damage to the party
    damage_to_party = { "Урон по группе", "Damage to party" }, setting_live_taken = { "Урон по группе", "Damage to party" },
}

-- The enemy plate's table, key -> { ru, en }: the short column headers, the immunity line with its kind's name.
local PLATE_TEXTS = {
    plate_col_Slash = { "Реж", "Slash" }, plate_col_Blow = { "Дроб", "Blunt" }, plate_col_Shoot = { "Стрел", "Rngd" },
    plate_col_Fire = { "Огонь", "Fire" }, plate_col_Ice = { "Лёд", "Ice" }, plate_col_Thunder = { "Молн", "Thndr" },
    plate_col_Light = { "Свет", "Holy" }, plate_col_Magic = { "Маг", "Mag" },
    plate_immune = { "%s: не действует %s", "%s: immune to %s" },
    -- the enemy's state next to its name
    plate_state_Angry = { "в ярости", "enraged" }, plate_state_Injured = { "ранен", "injured" },
    plate_state_Down = { "повален", "downed" }, plate_state_Flight = { "в полёте", "flying" },
    plate_state_HeartExposure = { "сердце открыто", "heart exposed" }, -- Fimbul's second state
    -- three more states the collector saw: Rampage (Низший демон), Possess (Блуждающий огонь),
    -- GhostWrapped (Дуллахан)
    plate_state_Rampage = { "в бешенстве", "rampaging" }, plate_state_Possess = { "вселился", "possessing" },
    plate_state_GhostWrapped = { "в призрачном покрове", "ghost-shrouded" },
    -- the status buildup bars' hits left: ru «удар / удара / ударов», en "hit / hits"
    buildup_hits_one = { "≈ %s удар", "≈ %s hit" }, buildup_hits_few = { "≈ %s удара", "≈ %s hits" },
    buildup_hits_many = { "≈ %s ударов", "≈ %s hits" }, buildup_hits_other = { "≈ %s удара", "≈ %s hits" },
    -- a wet enemy's shock, built up as a status of its own
    status_WetElectric = { "Электричество (мокрый)", "Shock (wet)" },
    -- the poise rows
    buildup_lean = { "Пошатнуть", "Stagger" }, buildup_blown = { "Опрокинуть", "Knock down" },
    -- an active status's time left and the resistance earlier triggers raised
    buildup_left = { "ещё %s с", "%s s left" }, buildup_resist = { "сопротивление %s %%", "resistance %s%%" },
    -- and the switch's help names both
    setting_help_buildup_bars = {
        "Под полосой босса: сколько до каждого статуса, примерно сколько ещё ударов, а у сработавшего — сколько он ещё "
            .. "длится и сопротивление к нему.",
        "Under the boss's bar: how far each status is from setting off and about how many more hits; once set off, how "
            .. "long it still lasts and the resistance." },
}

-- The string.format conversions of a text in order, e.g. "dss"; "%%" is a literal percent.
local function specs(text)
    text = text:gsub("%%%%", "")
    local out = {}
    for conv in text:gmatch("%%[%-%d%.]*(%a)") do out[#out + 1] = conv end
    return table.concat(out)
end

test("num groups thousands", function()
    eq(i18n.num(52898), "52 898", "52898")
    eq(i18n.num(908), "908", "908")
    eq(i18n.num(130642.4), "130 642", "130642.4")
    eq(i18n.num(0), "0", "0")
    eq(i18n.num(1000), "1 000", "1000")
    eq(i18n.num(1234567), "1 234 567", "1234567")
    eq(i18n.num(999.5), "1 000", "rounds before grouping")
    eq(i18n.num(-52898), "-52 898", "negative")
    eq(i18n.num(-0.2), "0", "no minus on a rounded zero")
end)

test("num, time and pct survive nil and non-finite input", function()
    eq(i18n.num(0 / 0), "0", "nan")
    eq(i18n.num(math.huge), "0", "inf")
    eq(i18n.num(nil), "0", "nil")
    eq(i18n.time(0 / 0), "0:00", "time nan")
    eq(i18n.pct(0 / 0), "0%", "pct nan")
    eq(i18n.pct(nil), "0%", "pct nil")
end)

test("time", function()
    eq(i18n.time(318.5), "5:18", "318.5")
    eq(i18n.time(0), "0:00", "0")
    eq(i18n.time(5), "0:05", "5")
    eq(i18n.time(59.99), "0:59", "truncates, never shows 0:60")
    eq(i18n.time(600), "10:00", "600")
    eq(i18n.time(3725), "62:05", "minutes keep growing past an hour")
    eq(i18n.time(-3), "0:00", "negative")
end)

test("pct is a whole percent of a 0..1 share", function()
    eq(i18n.pct(0.43), "43%", "0.43")
    eq(i18n.pct(44463 / 103428), "43%", "Guts share in the chimera fight")
    eq(i18n.pct(1), "100%", "1")
    eq(i18n.pct(0), "0%", "0")
    eq(i18n.pct(0.004), "0%", "rounds down")
    eq(i18n.pct(0.006), "1%", "rounds up")
end)

test("language defaults to English and set switches it", function()
    i18n.set("en")
    eq(i18n.lang(), "en", "en")
    i18n.set("ru")
    eq(i18n.lang(), "ru", "ru")
    eq(i18n.t("healing"), ru.healing, "ru text")
    i18n.set("en")
    eq(i18n.t("healing"), en.healing, "en text")
end)

test("an unknown language falls back to English", function()
    i18n.set("ru")
    i18n.set("de")
    eq(i18n.lang(), "en", "unknown code")
    i18n.set("ru")
    i18n.set(nil)
    eq(i18n.lang(), "en", "nil")
end)

test("t formats its arguments", function()
    i18n.set("en")
    eq(i18n.t("more_enemies", 9, "3 000", "4 000"), "More enemies: 9 (HP 3 000 to 4 000)", "en")
    i18n.set("ru")
    eq(i18n.t("more_enemies", 9, "3 000", "4 000"), "Ещё врагов: 9 (HP от 3 000 до 4 000)", "ru")
    i18n.set("en")
end)

test("t without arguments returns the text untouched", function()
    i18n.set("en")
    eq(i18n.t("more_enemies"), en.more_enemies, "template kept, no format error")
end)

test("missing key returns the key", function()
    i18n.set("en")
    eq(i18n.t("no_such_key"), "no_such_key", "en")
    i18n.set("ru")
    eq(i18n.t("no_such_key"), "no_such_key", "ru")
    i18n.set("en")
end)

test("missing ru key falls back to en", function()
    local saved = ru.fight_over
    ru.fight_over = nil
    i18n.set("ru")
    local ok, text = pcall(i18n.t, "fight_over")
    ru.fight_over = saved
    i18n.set("en")
    eq(ok, true, "t must not raise")
    eq(text, en.fight_over, "English text")
end)

test("every required key is in both language files", function()
    for _, key in ipairs(KEYS) do
        eq(type(en[key]), "string", "en." .. key)
        eq(type(ru[key]), "string", "ru." .. key)
    end
end)

-- Every module of the mod by its name, without its comments: from the entry file along the requires.
local function sources()
    local found, queue = {}, { "DD2DamageMeter" }
    while #queue > 0 do
        local name = table.remove(queue)
        if found[name] == nil then
            local f = assert(io.open("mod/reframework/autorun/" .. name .. ".lua", "rb"), name)
            local text = f:read("a")
            f:close()
            found[name] = ("\n" .. text):gsub("\n%s*%-%-[^\n]*", "\n"):gsub("%s%-%- [^\n]*", "")
            for other in found[name]:gmatch('require%("(DD2DamageMeter/[%w_/]+)"%)') do queue[#queue + 1] = other end
        end
    end
    return found
end

-- The first argument of a call, `args` with its brackets.
local function first_arg(args)
    local depth, quoted = 0, false
    for i = 2, #args - 1 do
        local c = args:sub(i, i)
        if c == '"' then quoted = not quoted end
        if not quoted then
            if c == "(" or c == "{" or c == "[" then depth = depth + 1 end
            if c == ")" or c == "}" or c == "]" then depth = depth - 1 end
            if c == "," and depth == 0 then return args:sub(2, i - 1) end
        end
    end
    return args:sub(2, -2)
end

-- The families of keys the code puts together from a prefix and a name, by the prefix: the names there are.
local function families()
    local SettingsView = require("DD2DamageMeter/settings_view")
    local Journal = require("DD2DamageMeter/journal")
    local rows, helped, groups, statuses = {}, {}, {}, { "WetElectric" }
    for _, row in ipairs(SettingsView.ROWS) do
        rows[#rows + 1] = row.key
        -- the table's rows have one help line for all, the health numbers' rows another
        if row.kind ~= "pair" and not row.key:find("_hp_numbers$") then helped[#helped + 1] = row.key end
    end
    for _, g in ipairs(SettingsView.GROUPS) do groups[#groups + 1] = g.id end
    for _, s in ipairs(Journal.STATUSES) do statuses[#statuses + 1] = s.name end
    return {
        dot_ = { "burn", "poison", "shock", "frost" },
        element_ = { "Fire", "Ice", "Thunder", "Light", "Dark" },
        type_ = { "Slash", "Blow", "Shoot", "Magic" },
        hpnum_ = { "off", "current", "current_max", "percent", "current_percent", "all" },
        hs_damage_ = { "phys_yours", "phys_pawns", "magic_yours", "magic_pawns" },
        job_ = { "1", "2", "3", "4", "5", "6", "7", "8", "9", "10" },
        jtab_ = Journal.TABS,
        plate_col_ = require("DD2DamageMeter/ui/enemy_plate").COLUMNS,
        -- a state or a status without a text is shown by the game's id: those known
        plate_state_ = { "Angry", "Injured", "Down", "Flight", "HeartExposure", "Rampage", "Possess", "GhostWrapped" },
        status_ = statuses,
        setting_ = rows, setting_help_ = helped, sgroup_ = groups,
        signs_place_ = { "head", "heart", "spot" },
    }
end

-- Keys that reach i18n.t in a variable, from a table or a parameter: all the texts in quotes that begin so.
local HELD = { "jcol_", "jtop_", "own_", "hpfmt_", "lang_", "style_", "renderer_", "enemy_info_", "dnum_", "hs_" }

test("every text the code asks for is there in both languages", function()
    local asked, prefixes, n = {}, {}, 0
    for name, text in pairs(sources()) do
        if not name:find("/lang/", 1, true) then
            for fn, args in text:gmatch("[iI]18n%.(tn?)(%b())") do
                for key, after in first_arg(args):gmatch('"(%l[%w_]*)"%s*(%.?%.?)') do
                    if after == ".." then
                        prefixes[key] = name
                    elseif fn == "tn" then
                        for _, form in ipairs({ "_one", "_few", "_many", "_other" }) do asked[key .. form] = name end
                    else
                        asked[key] = name
                    end
                end
            end
            for key in text:gmatch('"(%l[%w_]*)"') do
                for _, start in ipairs(HELD) do
                    if key:sub(1, #start) == start and key:sub(-1) ~= "_" then asked[key] = asked[key] or name end
                end
            end
        end
    end
    local listed = families()
    for prefix, name in pairs(prefixes) do
        eq(type(listed[prefix]), "table", name .. ' puts "' .. prefix .. '" before a name: list its names above')
        for _, ending in ipairs(listed[prefix] or {}) do asked[prefix .. ending] = name end
    end
    local missing = {}
    for key, name in pairs(asked) do
        n = n + 1
        if type(en[key]) ~= "string" or type(ru[key]) ~= "string" then
            missing[#missing + 1] = key .. " (" .. name .. ")"
        end
    end
    table.sort(missing)
    eq(table.concat(missing, ", "), "", "no text for")
    -- the code was read: a key of a call, of a count, of a family and of a table are among them
    eq(asked.no_data and asked.jmore_skills_few and asked.setting_help_debug and asked.jtop_hit and n > 200, true,
        "keys found: " .. n)
end)

test("the 0.2 settings texts, word for word", function()
    for key, text in pairs(SETTINGS_TEXTS) do
        eq(ru[key], text[1], "ru." .. key)
        eq(en[key], text[2], "en." .. key)
    end
    -- the old groups are gone
    for _, key in ipairs({ "sgroup_general", "sgroup_window", "sgroup_live", "sgroup_summary", "sgroup_enemy_bars" }) do
        eq(ru[key], nil, "ru." .. key .. " gone"); eq(en[key], nil, "en." .. key .. " gone")
    end
    -- a label for every setting of the file but the mark that is no choice
    local Settings = require("DD2DamageMeter/settings")
    for key in pairs(Settings.DEFAULTS) do
        local want = key ~= "scale_by_display" and "string" or "nil"
        eq(type(en["setting_" .. key]), want, "en.setting_" .. key)
        eq(type(ru["setting_" .. key]), want, "ru.setting_" .. key)
    end
end)

test("the journal's texts, word for word", function()
    for key, text in pairs(JOURNAL_TEXTS) do
        eq(ru[key], text[1], "ru." .. key)
        eq(en[key], text[2], "en." .. key)
    end
end)

test("the redesign's texts, word for word; «Эффект» is gone", function()
    for key, text in pairs(REDESIGN_TEXTS) do
        eq(ru[key], text[1], "ru." .. key)
        eq(en[key], text[2], "en." .. key)
    end
    eq(ru.jcol_effect, nil, "ru: no effect column"); eq(en.jcol_effect, nil, "en: no effect column")
end)

test("the enemy plate's table texts, word for word; «все типы ×1,0» is gone", function()
    for key, text in pairs(PLATE_TEXTS) do
        eq(ru[key], text[1], "ru." .. key)
        eq(en[key], text[2], "en." .. key)
    end
    eq(ru.plate_all_normal, nil, "ru: every cell shows its ×1,0"); eq(en.plate_all_normal, nil, "en too")
end)

test("the self-effects texts, word for word", function()
    local want = {
        env = { "Падения и среда", "Falls and environment" },
        own_blood_pact = { "Пакт крови", "Blood Pact" }, own_self = { "Сам себе", "Self" },
        own_lifesteal = { "Вампиризм", "Lifesteal" }, own_regen = { "Восстановление", "Regeneration" },
        setting_help_section_other = { "Сюда же входят «Падения и среда».", "It also covers “Falls and environment”." },
    }
    for key, text in pairs(want) do
        eq(ru[key], text[1], "ru." .. key)
        eq(en[key], text[2], "en." .. key)
    end
end)

test("plural forms: Russian one, few and many; English one and other", function()
    local want = {
        [0] = "many", [1] = "one", [2] = "few", [3] = "few", [4] = "few", [5] = "many", [11] = "many", [12] = "many",
        [14] = "many", [20] = "many", [21] = "one", [22] = "few", [24] = "few", [25] = "many", [30] = "many",
        [101] = "one", [111] = "many", [112] = "many", [114] = "many", [862] = "few", [1001] = "one",
    }
    for n, form in pairs(want) do eq(i18n.plural(n, "ru"), form, "ru " .. n) end
    eq(i18n.plural(1, "en"), "one", "en 1")
    for _, n in ipairs({ 0, 2, 5, 11, 21, 101, 862 }) do eq(i18n.plural(n, "en"), "other", "en " .. n) end
    -- the form of the number shown: a float count from history.json, a rounded one, nothing usable
    eq(i18n.plural(2.0, "ru"), "few", "a whole float"); eq(i18n.plural(0.6, "ru"), "one", "shown as 1")
    eq(i18n.plural(-3, "ru"), "few", "the sign does not count")
    eq(i18n.plural(0 / 0, "ru"), "many", "NaN as 0"); eq(i18n.plural(nil, "en"), "other", "nil as 0")
    -- the current language by default; an unknown one counts as English
    i18n.set("ru")
    eq(i18n.plural(3), "few", "current: ru")
    i18n.set("en")
    eq(i18n.plural(3), "other", "current: en")
    eq(i18n.plural(1, "de"), "one", "unknown language: English rule"); eq(i18n.plural(3, "de"), "other", "other")
end)

test("tn: a counted text in its plural form, the count as num shows it", function()
    i18n.set("ru")
    for n, text in pairs({ [1] = "1 навык", [21] = "21 навык", [101] = "101 навык", [2] = "2 навыка",
                           [4] = "4 навыка", [22] = "22 навыка", [24] = "24 навыка", [0] = "0 навыков",
                           [5] = "5 навыков", [20] = "20 навыков", [25] = "25 навыков", [111] = "111 навыков",
                           [114] = "114 навыков", [862] = "862 навыка", [1234] = "1 234 навыка" }) do
        eq(i18n.tn("jmore_skills", n), "Ещё " .. text, "ru " .. n)
    end
    i18n.set("en")
    eq(i18n.tn("jmore_skills", 1), "1 more skill", "en 1")
    eq(i18n.tn("jmore_skills", 862), "862 more skills", "en 862")
    eq(i18n.tn("jmore_skills", 0), "0 more skills", "en 0")
    eq(i18n.tn("no_such_key", 3), "no_such_key_other", "a missing text: its key")
end)

test("upper_first: the first letter a capital, Latin a-z and Cyrillic а-я, ё", function()
    local up = i18n.upper_first
    eq(up("осмоление"), "Осмоление", "а..п"); eq(up("пар"), "Пар", "п")
    eq(up("рана"), "Рана", "р..я"); eq(up("яд"), "Яд", "я"); eq(up("а"), "А", "one letter")
    eq(up("ёж"), "Ёж", "ё"); eq(up("poison"), "Poison", "Latin"); eq(up("z"), "Z", "z"); eq(up("a"), "A", "a")
    eq(up("Быстродействующий яд"), "Быстродействующий яд", "already a capital"); eq(up("Ё"), "Ё", "Ё")
    eq(up("Poison"), "Poison", "Latin capital")
    eq(up("«яд»"), "«яд»", "another first character"); eq(up("1 яд"), "1 яд", "a digit"); eq(up(" яд"), " яд", "a space")
    eq(up("éclair"), "éclair", "a letter outside a..z and а..я"); eq(up("ӑ"), "ӑ", "Cyrillic outside а..я and ё")
    eq(up("ъ"), "Ъ", "ъ"); eq(up("ѐ"), "ѐ", "U+0450 is not ё")
    eq(up(""), "", "empty"); eq(up(nil), nil, "nil"); eq(up(5), 5, "not a string")
    eq(up("\208"), "\208", "a cut UTF-8 sequence"); eq(up("я\255"), "Я\255", "the rest as it is")
end)

test("mult formats by language", function()
    i18n.set("ru")
    eq(i18n.mult(1), "×1,0", "ru 1"); eq(i18n.mult(0.75), "×0,75", "ru 0.75"); eq(i18n.mult(1.2), "×1,2", "ru 1.2")
    eq(i18n.mult(0), "×0,0", "ru 0"); eq(i18n.mult(0.4), "×0,4", "ru 0.4"); eq(i18n.mult(2.5), "×2,5", "ru 2.5")
    eq(i18n.mult(0.7549), "×0,75", "two decimals"); eq(i18n.mult(1.0049), "×1,0", "rounded to 1")
    eq(i18n.mult(12.34), "×12,34", "two digits before the comma")
    i18n.set("en")
    eq(i18n.mult(1.5), "×1.5", "en 1.5"); eq(i18n.mult(0.75), "×0.75", "en 0.75")
    eq(i18n.mult(nil), "", "nil"); eq(i18n.mult(0 / 0), "", "NaN"); eq(i18n.mult(math.huge), "", "inf")
    eq(i18n.mult("1.5"), "", "not a number")
end)

test("the hidden-stats texts, word for word", function()
    for key, text in pairs(HS_TEXTS) do
        eq(ru[key], text[1], "ru." .. key)
        eq(en[key], text[2], "en." .. key)
    end
end)

test("dec: up to 2 decimals, grouped, by language", function()
    i18n.set("ru")
    eq(i18n.dec(1.5), "1,5", "ru 1.5"); eq(i18n.dec(62.7), "62,7", "62.7"); eq(i18n.dec(3), "3", "3")
    eq(i18n.dec(0.3), "0,3", "0.3"); eq(i18n.dec(1.05), "1,05", "1.05"); eq(i18n.dec(0.66), "0,66", "0.66")
    eq(i18n.dec(373.8), "373,8", "373.8"); eq(i18n.dec(157.14), "157,14", "157.14")
    eq(i18n.dec(1.004), "1", "rounds to 2 decimals"); eq(i18n.dec(1.996), "2", "carries into the whole part")
    eq(i18n.dec(2.10), "2,1", "trailing zero dropped"); eq(i18n.dec(0), "0", "0")
    eq(i18n.dec(1234.5), "1 234,5", "grouped as num"); eq(i18n.dec(2000), "2 000", "a whole thousand")
    eq(i18n.dec(-1.5), "-1,5", "minus"); eq(i18n.dec(-0.001), "0", "no minus on a rounded zero")
    i18n.set("en")
    eq(i18n.dec(1.5), "1.5", "en 1.5"); eq(i18n.dec(1234.5), "1 234.5", "en grouped")
    eq(i18n.dec(nil), "", "nil"); eq(i18n.dec(0 / 0), "", "NaN"); eq(i18n.dec(math.huge), "", "inf")
    eq(i18n.dec(-math.huge), "", "-inf"); eq(i18n.dec("1.5"), "", "not a number")
end)

-- Every entry of a language file is a text (no skill names ship with the mod: the game names them).
test("both language files have the same keys", function()
    for key, value in pairs(en) do
        eq(type(ru[key]), type(value), "ru is missing " .. key)
        eq(type(value), "string", "kind of en." .. key)
    end
    for key, value in pairs(ru) do
        eq(type(en[key]), type(value), "en is missing " .. key)
    end
end)

test("both language files take the same arguments", function()
    for key, text in pairs(en) do
        if type(text) == "string" then eq(specs(ru[key]), specs(text), "format conversions of " .. key) end
    end
    eq(specs(en.enemy_group_hp), "s", "enemy_group_hp takes the HP text")
    eq(specs(en.killed_count), "dd", "killed_count takes killed and total")
    eq(specs(en.more_enemies_same_hp), "ds", "more_enemies_same_hp takes the count and one HP")
    eq(specs(en.settings_hint), "s", "settings_hint takes the settings key's name")
    eq(specs(en.settings_in_window), "s", "settings_in_window too")
    -- the hint of the settings window is three lines in both languages
    for _, lang in ipairs({ en, ru }) do
        local _, breaks = lang.settings_hint:gsub("\n", "")
        eq(breaks, 2, "three hint lines")
    end
end)

test("Russian text lives only in lang/ru.lua", function()
    for key, text in pairs(en) do
        if type(text) == "string" then eq(text:find("[\208\209]") == nil, true, "Cyrillic in en." .. key) end
    end
    eq(ru.healing:find("[\208\209]") ~= nil, true, "ru.healing is Russian")
end)

test("each language names itself in its own script", function()
    eq(ru.lang_en, "English", "ru.lang_en")
    eq(ru.lang_ru, "Русский", "ru.lang_ru")
    eq(en.lang_en, "English", "en.lang_en")
end)

test("enemy_group_hp and killed_count format", function()
    i18n.set("en")
    eq(i18n.t("more_enemies_same_hp", 4, "900"), "More enemies: 4 (HP 900)", "en same HP")
    i18n.set("ru")
    eq(i18n.t("more_enemies_same_hp", 4, "900"), "Ещё врагов: 4 (HP 900)", "ru same HP")
    i18n.set("en")
    eq(i18n.t("enemy_group_hp", "3 700"), "3 700 HP each", "en group HP")
    eq(i18n.t("killed_count", 2, 3), "killed: 2 of 3", "en killed")
    i18n.set("ru")
    eq(i18n.t("enemy_group_hp", "3 700"), "по 3 700 HP", "ru group HP")
    eq(i18n.t("killed_count", 2, 3), "убито: 2 из 3", "ru killed")
    i18n.set("en")
end)

T.finish()
