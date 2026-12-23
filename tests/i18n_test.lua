package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq = T.test, T.eq
local i18n = require("DD2DamageMeter/i18n")
local en = require("DD2DamageMeter/lang/en")
local ru = require("DD2DamageMeter/lang/ru")

-- Keys the mod relies on, plus the settings labels.
local KEYS = {
    "damage_to_enemies", "damage_to_party", "healing", "per_sec", "fight_over", "victory", "enemies",
    "dealt", "healed", "armor", "absorbed_enemies", "absorbed_party",
    "allies", "other", "normal_attacks", "skill", "item", "killed", "history", "details_hits",
    "details_total", "details_max", "type_Slash", "type_Blow", "type_Shoot", "type_Magic", "type_Enchant",
    "type_NonMagicElement", "type_Fixed",
    "setting_language", "setting_toggle_key", "setting_summary_autohide",
    "setting_window_x", "setting_window_y", "setting_opacity", "setting_scale", "setting_show_allies",
    "setting_debug", "lang_auto", "lang_en", "lang_ru",
    -- the character details
    "details_perfect", "details_full_damage", "details_armor_saved", "details_guard",
    -- DoT rows in the character details
    "dot_burn", "dot_poison", "dot_shock", "dot_frost", "dot",
    -- the look of the window: its settings
    "setting_halo", "setting_bar_px", "setting_bar_size", "setting_outline", "setting_shadow",
    -- 0.2: the block switches and the journal's settings; the settings window and the menu's line about it
    "settings_title", "sgroup_journal",
    "switch_on", "switch_off", "settings_in_window", "open_settings", "setting_settings_key",
    "setting_live_damage", "setting_live_taken", "setting_live_heal", "setting_live_other",
    "setting_summary_enemies", "setting_summary_damage", "setting_summary_armor", "setting_summary_heal",
    "setting_summary_allies", "setting_summary_other",
    "setting_journal", "setting_journal_key", "setting_history_file",
    -- the numbers over the enemies' HP bars: their setting and its six choices as they look
    "setting_enemy_hp_numbers", "hpnum_off", "hpnum_current", "hpnum_current_max",
    "hpnum_percent", "hpnum_current_percent", "hpnum_all", "setting_enemy_hp_size", "setting_boss_hp_numbers",
    -- the damage numbers at the hit point: their settings and the two styles
    "setting_damage_numbers", "setting_damage_numbers_style", "setting_damage_numbers_size",
    "dnum_rise", "dnum_plates",
    -- the settings window: pages, the table, values with units, the HP formats by name, the menu's label
    "sgroup_general", "sgroup_meter", "sgroup_sections", "sgroup_numbers", "sgroup_enemy", "sgroup_keys", "scol_live",
    "scol_summary", "settings_no_effect",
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
    -- the enemy plate's settings
    "setting_enemy_plate", "setting_enemy_plate_size", "setting_help_enemy_plate",
    "setting_help_enemy_plate_size",
    -- the hidden-stats panel's own texts
    "hs_none", "hs_now", "hs_to_you", "hs_to_pawn", "hs_damage_phys", "hs_damage_magic", "hs_attack", "hs_lasts",
    "hs_lasts_value", "hs_minutes", "hs_minutes_seconds", "hs_seconds", "hs_one_day",
    "camp_use", "camp_loss", "camp_length",
    -- the hidden-stats panel's settings group
    "sgroup_hidden_stats", "setting_hidden_augments", "setting_hidden_rings", "setting_hidden_gear",
    "setting_hidden_food", "setting_hidden_camp", "setting_hidden_stats_size", "setting_meal_time",
    "setting_help_meal_time", "meal_time_picture", "meal_time_number", "meal_time_both", "meal_time_off",
    "setting_help_hidden_augments",
    "setting_help_hidden_rings", "setting_help_hidden_gear", "setting_help_hidden_food", "setting_help_hidden_camp",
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
    hs_now = { "сейчас %s", "now %s" },
    hs_to_you = { "по тебе", "to you" },
    hs_to_pawn = { "по пешке", "to the pawn" },
    hs_damage_phys = { "Физ. урон %s", "Physical damage %s" },
    hs_damage_magic = { "Маг. урон %s", "Magick damage %s" },
    hs_attack = { "К атаке сейчас", "To attack now" },
    hs_lasts = { "Хватит сейчас", "Lasts now" },
    hs_lasts_value = { "на %s с", "%s s" },
    hs_minutes = { "%s мин", "%s min" },
    hs_minutes_seconds = { "%s мин %s с", "%s min %s s" },
    hs_seconds = { "%s с", "%s s" },
    hs_one_day = { "день", "1 day" },
    camp_use = { "расход %s", "use %s" },
    camp_loss = { "потеря %s", "loss %s" },
    camp_length = { "Длительность", "Duration" },
    count_days_one = { "%s день", "%s day" },
    count_days_few = { "%s дня", "%s days" },
    count_days_many = { "%s дней", "%s days" },
    -- counts within a line
    count_points_one = { "%s процентный пункт", "%s percentage point" },
    count_points_few = { "%s процентных пункта", "%s percentage points" },
    count_points_many = { "%s процентных пунктов", "%s percentage points" },
    count_wins_one = { "%s победа", "%s win" },
    count_wins_few = { "%s победы", "%s wins" },
    count_wins_many = { "%s побед", "%s wins" },
}

-- The settings window's texts, key -> { ru, en }.
local SETTINGS_TEXTS = {
    settings_title = { "Настройки", "Settings" },
    switch_on = { "Включено", "On" },
    switch_off = { "Выключено", "Off" },
    settings_in_window = { "Настройки — в окне мода, клавиша %s",
        "The settings are in the mod's own window, key %s" },
    open_settings = { "Открыть окно настроек", "Open the settings window" },
    menu_settings_key = { "Клавиша окна настроек", "Settings window key" },
    press_a_key = { "Нажми клавишу (Esc: отмена)", "Press a key (Esc cancels)" },
    -- the pages and their rows
    sgroup_general = { "Общее", "General" },
    setting_scale = { "Размер", "Size" },
    setting_language = { "Язык", "Language" },
    setting_renderer = { "Чем рисовать", "Drawn by" },
    setting_debug = { "Отладка", "Debug" },
    sgroup_meter = { "Метр", "Meter" },
    setting_meter_in_fight = { "Открывать в бою", "Opens in a fight" },
    setting_summary_after_fight = { "Сводка после боя", "Summary after a fight" },
    setting_summary_autohide = { "Сводка гаснет через", "Summary hides after" },
    setting_bar_px = { "Полосы", "Bars" },
    setting_bar_size = { "Полосы", "Bars" },
    setting_shadow = { "Тень", "Shadow" },
    setting_outline = { "Обводка", "Outline" },
    setting_halo = { "Подложка", "Backdrop" },
    setting_opacity = { "Плотность", "Opacity" },
    setting_window_x = { "Слева", "Left" },
    setting_window_y = { "Сверху", "Top" },
    sgroup_sections = { "Разделы метра", "Meter sections" },
    scol_live = { "В бою", "In a fight" },
    scol_summary = { "После боя", "After it" },
    setting_section_enemies = { "Враги", "Enemies" },
    setting_section_damage = { "Нанесено", "Dealt" },
    setting_section_taken = { "Получено", "Taken" },
    setting_section_heal = { "Лечение", "Healing" },
    setting_section_armor = { "Поглощено", "Absorbed" },
    setting_section_allies = { "Союзники", "Allies" },
    setting_section_other = { "Прочее", "Other" },
    sgroup_numbers = { "Цифры", "Numbers" },
    setting_damage_numbers = { "Урон по врагам", "Damage to enemies" },
    setting_damage_numbers_style = { "Вид", "Style" },
    setting_damage_numbers_size = { "Размер", "Size" },
    setting_boss_hp_numbers = { "Здоровье босса", "Boss health" },
    setting_enemy_hp_numbers = { "Здоровье врагов", "Enemy health" },
    setting_enemy_hp_size = { "Размер", "Size" },
    setting_player_numbers = { "Моё здоровье", "My health" },
    sgroup_enemy = { "Враг в бою", "Enemy in a fight" },
    setting_enemy_info = { "Показывать", "Show" },
    setting_signs_weak = { "Слабости", "Weaknesses" },
    setting_signs_resist = { "Стойкость", "Resistances" },
    setting_signs_status = { "Статус", "Status" },
    setting_enemy_plate = { "Плашка врагов", "Enemy plate" },
    setting_buildup_bars = { "Накопление статусов", "Status buildup" },
    setting_enemy_plate_size = { "Размер", "Size" },
    sgroup_hidden_stats = { "Скрытые числа", "Hidden stats" },
    setting_hidden_augments = { "Усилители", "Augments" },
    setting_hidden_rings = { "Кольца", "Rings" },
    setting_hidden_gear = { "Оружие и броня", "Weapons and armor" },
    setting_hidden_food = { "Еда и зелья", "Food and potions" },
    setting_hidden_camp = { "Ужин у костра", "Campfire meal" },
    setting_meal_time = { "Таймер еды", "Food buff timer" },
    setting_hidden_stats_size = { "Размер", "Size" },
    sgroup_journal = { "Журнал", "Journal" },
    setting_journal = { "Вести журнал", "Keep a journal" },
    setting_history_file = { "Сохранять в файл", "Save to a file" },
    sgroup_keys = { "Клавиши", "Keys" },
    setting_toggle_key = { "Метр", "Meter" },
    setting_journal_key = { "Журнал", "Journal" },
    setting_settings_key = { "Настройки", "Settings" },
    -- the switches of the sections keep their own names
    setting_summary_enemies = { "Враги", "Enemies" },
    setting_live_damage = { "Урон по врагам", "Damage to enemies" },
    setting_summary_damage = { "Нанесено", "Dealt" },
    setting_live_taken = { "Урон по группе", "Damage to party" },
    setting_live_heal = { "Лечение", "Healing" },
    setting_summary_heal = { "Лечение", "Healing" },
    setting_summary_armor = { "Поглощено", "Absorbed" },
    setting_show_allies = { "Союзники", "Allies" },
    setting_summary_allies = { "Союзники", "Allies" },
    setting_live_other = { "Прочее", "Other" },
    setting_summary_other = { "Прочее", "Other" },
    -- the values
    renderer_native = { "Игра", "The game" },
    renderer_imgui = { "REFramework", "REFramework" },
    enemy_info_signs = { "Знаки", "Signs" },
    enemy_info_full = { "Подробно", "Details" },
    enemy_info_off = { "Выключено", "Off" },
    meal_time_picture = { "Значок", "Picture" },
    meal_time_number = { "Число", "Number" },
    meal_time_both = { "Значок и число", "Both" },
    meal_time_off = { "Не показывать", "Off" },
    lang_auto = { "Как в игре", "Same as game" },
    dnum_rise = { "Цифры", "Numbers" },
    dnum_plates = { "Плашки", "Plates" },
    hpfmt_off = { "Выключено", "Off" },
    hpfmt_current = { "HP", "HP" },
    hpfmt_current_max = { "HP и макс.", "HP and max" },
    hpfmt_percent = { "%", "%" },
    hpfmt_current_percent = { "HP и %", "HP and %" },
    hpfmt_all = { "HP, макс. и %", "HP, max and %" },
    svalue_pct = { "%d %%", "%d%%" },
    svalue_px = { "%d px", "%d px" },
    svalue_sec = { "%d с", "%d s" },
    svalue_never = { "Никогда", "Never" },
    -- each HP format as it looks (the help of the HP rows shows it)
    hpnum_off = { "выключено", "off" },
    hpnum_current = { "12 340", "12 340" },
    hpnum_current_max = { "12 340 / 18 000", "12 340 / 18 000" },
    hpnum_percent = { "69%", "69%" },
    hpnum_current_percent = { "12 340 · 69%", "12 340 · 69%" },
    hpnum_all = { "12 340 / 18 000 · 69%", "12 340 / 18 000 · 69%" },
    -- the help of the rows
    setting_help_scale = { "Размер всего, что рисует мод. Не меняет знаки у босса и, когда рисует игра, скрытые числа. "
        .. "На любом экране выглядит одинаково.",
        "The size of everything the mod draws, except the signs at the boss and, when the game draws, the hidden "
        .. "stats. Looks the same at any resolution." },
    setting_help_language = { "Язык мода. «Как в игре»: тот же, что выбран в игре.",
        "The mod's language. “Same as game”: the one the game is in." },
    setting_help_renderer = { "Игра рисует мод своим шрифтом и рамками. REFramework: прежний вид, он же запасной.",
        "The game draws the mod in its own font and frames. REFramework: the look before 2.0, also the fallback." },
    setting_help_debug = { "Записывать отладочный лог для разработчика. Обычно не нужно.",
        "Write a debug log for the developer. Usually not needed." },
    setting_help_meter_in_fight = { "Если выключить, бой сам не открывает метр, показать его можно клавишей.",
        "When off, a fight does not open the meter by itself, its key shows it." },
    setting_help_summary_after_fight = {
        "Если выключить, метр прячется с концом боя, сводку можно показать клавишей.",
        "When off, the meter hides as the fight ends, its key shows the summary." },
    setting_help_summary_autohide = { "Через сколько секунд после боя прятать сводку.",
        "How many seconds after a fight the summary hides." },
    setting_help_bar_px = { "Толщина полос в метре.", "How thick the meter's bars are." },
    setting_help_bar_size = { "Толщина полос в метре.", "How thick the meter's bars are." },
    setting_help_shadow = { "Тень под текстом и цифрами.", "A shadow under the text and the numbers." },
    setting_help_outline = { "Тёмная обводка вокруг цифр, чтобы читались на светлом фоне.",
        "A dark outline around the numbers, so they read on a bright background." },
    setting_help_halo = { "Мягкое тёмное пятно за текстом.", "A soft dark patch behind the text." },
    setting_help_opacity = { "Насколько тёмная подложка.", "How dark the backdrop is." },
    setting_help_window_x = { "Левый край метра от левого края экрана.",
        "The meter's left edge from the left of the screen." },
    setting_help_window_y = { "Верхний край метра от верха экрана.",
        "The meter's top edge from the top of the screen." },
    setting_help_section_enemies = { "Кого убили и сколько у кого было здоровья. В бою этого раздела нет.",
        "Who was killed and how much health each had. There is no such section in a fight." },
    setting_help_section_damage = { "Урон группы по врагам.", "The party's damage to enemies." },
    setting_help_section_taken = { "Урон врагов по группе. После боя он в журнале.",
        "The enemies' damage to the party. After a fight it is in the journal." },
    setting_help_section_heal = { "Кто сколько вылечил.", "How much each one healed." },
    setting_help_section_armor = { "Сколько урона поглотила броня. В бою этого раздела нет.",
        "How much damage the armor absorbed. There is no such section in a fight." },
    setting_help_section_allies = { "Урон тех, кто дрался рядом, но не в группе.",
        "The damage of those who fought nearby but are not in the party." },
    setting_help_section_other = { "Сюда же входят падения и среда.", "Falls and the environment count here too." },
    setting_help_damage_numbers = { "Числа урона в точке удара по врагу.",
        "Damage numbers where a hit lands on an enemy." },
    setting_help_damage_numbers_style = { "Цифры или плашки цвета того, кто бьёт.",
        "Numbers or plates in the color of whoever hits." },
    setting_help_damage_numbers_size = { "Размер чисел урона.", "The size of the damage numbers." },
    setting_help_boss_hp_numbers = { "Числа на полосе босса. Сейчас: %s.", "Numbers at the boss's bar. Now: %s." },
    setting_help_enemy_hp_numbers = { "Числа над врагами. Сейчас: %s.", "Numbers over enemies. Now: %s." },
    setting_help_enemy_hp_size = { "Размер всех цифр здоровья, накопления статусов и числа в таймере еды.",
        "The size of all the health numbers, of the status buildup and of the food buff timer's number." },
    setting_help_player_numbers = {
        "Числа у твоих полос здоровья и выносливости: сейчас и предел, в скобках полный предел, когда он "
            .. "урезан.",
        "Numbers by your health and stamina bars: now and max, with the full max in brackets when it is "
            .. "cut." },
    setting_help_enemy_info = {
        "Знаки: одна строка под полосой босса. Подробно: плашка врагов и накопление статусов.",
        "Signs: one row under the boss's bar. Details: the enemy plate and the status buildup." },
    setting_help_signs_weak = {
        "Слабое место босса и во сколько раз удар в ближнем бою туда сильнее, чем по телу. Зелёные: "
            .. "стихии и оружие, которые бьют лучше прочих.",
        "The boss's weak part and how many times more a melee hit does there than on the body. Green: "
            .. "the elements and weapons that work better than the rest." },
    setting_help_signs_resist = { "Красные: стихии и оружие, которые бьют по боссу заметно хуже прочих.",
        "Red: the elements and weapons that work clearly worse on the boss than the rest." },
    setting_help_signs_status = { "Статус, который действует на босса или скоро сработает.",
        "The status that is on the boss or will set off soon." },
    setting_help_enemy_plate = {
        "К чему уязвимы враги рядом, что их не берёт и как по ним проходит твой урон. Только в виде "
            .. "«Подробно».",
        "What the enemies near you are weak to, what does not work on them and how your damage fares. "
            .. "Only with “Details”." },
    setting_help_buildup_bars = { "Сколько до каждого статуса и сколько ещё ударов. Только в виде «Подробно».",
        "How far each status is from setting off and how many more hits it takes. Only with “Details”." },
    setting_help_enemy_plate_size = { "Размер знаков у босса и плашки врагов.",
        "The size of the signs at the boss and of the enemy plate." },
    setting_help_hidden_augments = {
        "Сколько на деле даёт усилитель под курсором: в гильдии, под его описанием.",
        "What the augment under the cursor really gives: at the guild, under its description." },
    setting_help_hidden_rings = {
        "Сколько на деле даёт кольцо под курсором: под его описанием в предметах и при смене снаряжения.",
        "What the ring under the cursor really gives: under its description in your items and when changing "
            .. "equipment." },
    setting_help_hidden_gear = {
        "Чего игра не пишет об оружии и броне: под их описанием в предметах и при смене снаряжения.",
        "What the game leaves out about weapons and armor: under their description in your items and when changing "
            .. "equipment." },
    setting_help_hidden_food = {
        "Сколько лечат и что усиливают еда, зелья и экстракты: под их описанием в предметах.",
        "What food, potions and extracts heal and boost: under their description in your items." },
    setting_help_hidden_camp = {
        "Сколько даёт ужин и на сколько его хватит: в окне эффектов, где выбирают мясо.",
        "What the meal gives and how long it lasts: in the window of effects where you choose the meat." },
    setting_help_meal_time = { "Сколько ещё действует ужин у костра: справа от значков над твоей полосой здоровья.",
        "How much longer the campfire meal works: to the right of the signs over your health bar." },
    setting_help_hidden_stats_size = { "Размер панели, когда рисует REFramework. Когда рисует игра, буквы такие же, "
        .. "как у неё.",
        "The size of the panel when REFramework draws. When the game does, the letters are as large as its own." },
    setting_help_journal = { "Запоминать бои для журнала.", "Remember fights for the journal." },
    setting_help_history_file = { "Чтобы бои не пропадали после выхода из игры.",
        "So that the fights are still there after you quit the game." },
    setting_help_toggle_key = { "Показать или скрыть метр.", "Show or hide the meter." },
    setting_help_journal_key = { "Открыть журнал боёв.", "Open the fight journal." },
    setting_help_settings_key = { "Открыть это окно.", "Open this window." },
    settings_no_effect = { "Сейчас не действует.", "Has no effect now." },
    -- what the keys do
    hint_confirm = { "Подтвердить", "Confirm" },
    hint_change = { "Изменить", "Change" },
    hint_column = { "Столбец", "Column" },
    hint_assign = { "Назначить", "Assign" },
    hint_cancel = { "Отмена", "Cancel" },
    hint_back = { "Назад", "Back" },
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
    -- the page of the whole session
    jsession = { "Вся сессия", "Whole session" },
    jno_session = { "В этой сессии боёв пока нет", "No fights in this session yet" },
    jfights_one = { "%s бой", "%s fight" }, jfights_few = { "%s боя", "%s fights" },
    jfights_many = { "%s боёв", "%s fights" }, jfights_other = { "%s боя", "%s fights" },
    jfights_kinds = { "с боссами %s, остальных %s", "with bosses %s, without %s" },
    jcol_fought = { "В бою", "In fight" }, jcol_share = { "Доля", "Share" },
    jcol_boss = { "С боссами", "With bosses" }, jcol_rest = { "С остальными", "Without" },
    jcol_total = { "Всего урона", "Total damage" }, jbosses = { "Боссы", "Bosses" },
    jstart_over = { "Начать заново", "Start over" }, jsure = { "Точно? Ещё раз", "Sure? Press again" },
    -- rows that did not fit
    jmore = { "Ещё %d", "%d more" },
    jmore_skills_one = { "Ещё %s навык", "%s more skill" }, jmore_skills_few = { "Ещё %s навыка", "%s more skills" },
    jmore_skills_many = { "Ещё %s навыков", "%s more skills" },
    jmore_skills_other = { "Ещё %s навыка", "%s more skills" },
    -- the party's tables
    jparty = { "Группа", "Party" }, jcol_per_sec = { "В секунду", "Per second" }, jcol_taken = { "Получено", "Taken" },
    jcol_armor = { "Поглощено", "Absorbed" },
    jcol_hits = { "Ударов", "Hits" }, jcol_damage = { "Урон", "Damage" },
    jcol_avg = { "Средний", "Average" }, jcol_max = { "Макс.", "Max" }, jparty_all = { "Вся группа", "Whole party" },
    -- the enemies
    jof = { "%d из %d", "%d of %d" }, jkilled_count = { "убито %d из %d", "killed %d of %d" },
    jalive = { "жив", "alive" }, jalive_all = { "живы", "alive" },
    jalive_left = { "жив, %s", "alive, %s" },
    jalive_hp = { "жив, %s из %s HP", "alive, %s of %s HP" },
    jkilled_at = { "убит на %s", "killed at %s" }, jkilled_by = { "добил %s", "killed by %s" },
    jkilled_at_by = { "убит на %s, добил %s", "killed at %s, by %s" }, jupto = { "до %s", "up to %s" },
    jimmune = { "Не действует", "No effect" }, jother_enemies = { "Другие враги", "Other enemies" },
    jattacks = { "Сам нанёс", "Dealt by it" }, no_data = { "Нет данных", "No data" },
    jno_hits = { "Ударов не было", "No hits" }, jno_damage = { "Урона не было", "No damage" },
    -- the highlights
    jtop = { "Главное", "Highlights" }, jtop_hit = { "Самый сильный удар", "Strongest hit" },
    jtop_skill = { "Больше всего урона", "Most damage" }, jtop_taken = { "Больше всего получено", "Most taken" },
    jtop_armor = { "Поглощено группой", "Absorbed by the party" },
    jtop_defence = { "Поглощено врагами", "Absorbed by enemies" },
}

-- The journal's new look (the redesign): renamed and new texts, key -> { ru, en }.
local REDESIGN_TEXTS = {
    details_armor_saved = { "Поглощено бронёй", "Absorbed by armor" },
    -- the summary's heading says what it is, its lines only whose armor
    armor = { "Поглощено", "Absorbed" }, absorbed_enemies = { "Враги", "Enemies" }, absorbed_party = { "Группа", "Party" },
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

test("a long time has its hours", function()
    eq(i18n.long_time(3149.4), "52:29", "less than one"); eq(i18n.long_time(3599.9), "59:59", "to the last second")
    eq(i18n.long_time(3600), "1:00:00", "one"); eq(i18n.long_time(4350), "1:12:30", "and some minutes")
    eq(i18n.long_time(36000 + 61), "10:01:01", "ten"); eq(i18n.long_time(0 / 0), "0:00", "nan")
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
    eq(i18n.t("jkilled_at_by", "3:48", "Alex"), "killed at 3:48, by Alex", "en")
    i18n.set("ru")
    eq(i18n.t("jkilled_at_by", "3:48", "Alex"), "убит на 3:48, добил Alex", "ru")
    i18n.set("en")
end)

test("t without arguments returns the text untouched", function()
    i18n.set("en")
    eq(i18n.t("jof"), en.jof, "template kept, no format error")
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
    local rows, groups, statuses = {}, {}, { "WetElectric" }
    for _, row in ipairs(SettingsView.ROWS) do rows[#rows + 1] = row.key end
    for _, g in ipairs(SettingsView.GROUPS) do groups[#groups + 1] = g.id end
    for _, s in ipairs(Journal.STATUSES) do statuses[#statuses + 1] = s.name end
    return {
        dot_ = { "burn", "poison", "shock", "frost" },
        element_ = { "Fire", "Ice", "Thunder", "Light", "Dark" },
        type_ = { "Slash", "Blow", "Shoot", "Magic" },
        hpnum_ = { "off", "current", "current_max", "percent", "current_percent", "all" },
        hs_damage_ = { "phys", "magic" },
        job_ = { "1", "2", "3", "4", "5", "6", "7", "8", "9", "10" },
        jtab_ = Journal.TABS,
        plate_col_ = require("DD2DamageMeter/ui/enemy_plate").COLUMNS,
        -- a state or a status without a text is shown by the game's id: those known
        plate_state_ = { "Angry", "Injured", "Down", "Flight", "HeartExposure", "Rampage", "Possess", "GhostWrapped" },
        status_ = statuses,
        setting_ = rows, setting_help_ = rows, sgroup_ = groups,
        signs_place_ = { "head", "heart", "spot" },
    }
end

-- Keys that reach i18n.t in a variable, from a table or a parameter: all the texts in quotes that begin so.
local HELD = { "jcol_", "jtop_", "own_", "hpfmt_", "lang_", "renderer_", "enemy_info_", "dnum_", "hs_",
    "pad_open_" }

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

test("the settings' texts, word for word", function()
    for key, text in pairs(SETTINGS_TEXTS) do
        eq(ru[key], text[1], "ru." .. key)
        eq(en[key], text[2], "en." .. key)
    end
    -- what the window no longer says is gone
    for _, key in ipairs({ "sgroup_look", "sgroup_show", "sgroup_damage_numbers", "sgroup_hp_numbers",
        "sgroup_enemy_plate", "sgroup_other", "style_frameless", "style_panel", "setting_style", "setting_help_style", "settings_hint", "setting_help_key",
        "setting_help_section", "setting_help_hp_numbers", "jpage" }) do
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
    eq(specs(en.jupto), "s", "jupto takes the HP")
    eq(specs(en.jof), "dd", "jof takes killed and total")
    eq(specs(en.settings_in_window), "s", "settings_in_window takes the settings key's name")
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

test("the meter's own words for what the journal says too are gone", function()
    for _, key in ipairs({ "more_enemies", "more_enemies_same_hp", "enemy_group_hp", "killed_count",
        "enemy_defence_saved", "party_armor_saved" }) do
        eq(ru[key], nil, "ru." .. key); eq(en[key], nil, "en." .. key)
    end
end)

T.finish()
