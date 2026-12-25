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
    "allies", "other", "normal_attacks", "skill", "item", "killed", "details_hits",
    "details_total", "details_max", "type_Slash", "type_Blow", "type_Shoot", "type_Magic",
    "lang_auto", "lang_en", "lang_ru",
    -- the character details
    "details_perfect", "details_full_damage", "details_enemies_saved", "details_armor_saved", "details_guard",
    -- DoT rows in the character details
    "dot_burn", "dot_poison", "dot_shock", "dot_frost", "dot",
    -- the settings (their pages, rows, values and help: "every text the code asks for") and the menu's line on them
    "settings_title", "settings_in_window", "open_settings", "menu_settings_key", "menu_part_off",
    "menu_drawer_waiting",
    -- the mod's screen: the questions, the journal without a fight and switched off
    "dialog_reset", "dialog_start_over", "dialog_yes", "dialog_no", "journal_empty", "journal_off_where",
    -- the enemies' own damage, a party member's own damage and heals by source
    "env", "own_blood_pact", "own_self", "own_lifesteal", "own_regen",
    -- the enemy plate's texts, and its table's column headers
    "plate_more", "plate_immune", "plate_you", "plate_head", "plate_weak", "plate_enchant", "plate_no_data",
    "plate_others", "plate_col_Slash", "plate_col_Blow", "plate_col_Shoot", "plate_col_Fire", "plate_col_Ice",
    "plate_col_Thunder", "plate_col_Light", "plate_col_Magic",
    -- the enemy's state next to its name
    "plate_state_Angry", "plate_state_Injured", "plate_state_Down", "plate_state_Flight", "plate_state_HeartExposure",
    "plate_state_Rampage", "plate_state_Possess", "plate_state_GhostWrapped",   -- seen by the collector
    -- the status buildup bars under the boss bar: the hits left in every plural form
    "buildup_hits_one", "buildup_hits_few", "buildup_hits_many", "buildup_hits_other", "status_WetElectric",
    "buildup_lean", "buildup_blown",
    -- an active status's time left and the resistance
    "buildup_left", "buildup_resist",
    -- the hidden-stats panel's own texts
    "hs_none", "hs_most", "hs_of_attack", "hs_becomes", "hs_becomes_some_one", "hs_becomes_some_few",
    "hs_becomes_some_many", "hs_becomes_some_other", "hs_hours", "hs_minutes", "hs_minutes_seconds", "hs_seconds", "hs_one_day",
    "camp_use", "camp_loss", "camp_length",
}

-- The hidden-stats panel's texts, key -> { ru, en }.
local HS_TEXTS = {
    hs_none = { "числа в игре не нашлось", "no number found in the game" },
    hs_most = { "%s (макс. %s)", "%s (max %s)" },
    hs_of_attack = { "%s (%s к атаке)", "%s (%s attack)" },
    hs_becomes = { "Станет %s через %s", "Becomes %s in %s" },
    hs_becomes_some_one = { "Станет {name} через {left} ({count} из {of})", "{count} of {of} becomes {name} in {left}" },
    hs_becomes_some_few = { "Станет {name} через {left} ({count} из {of})", "{count} of {of} become {name} in {left}" },
    hs_becomes_some_many = { "Станет {name} через {left} ({count} из {of})", "{count} of {of} become {name} in {left}" },
    hs_becomes_some_other = { "Станет {name} через {left} ({count} из {of})", "{count} of {of} become {name} in {left}" },
    hs_hours = { "%s ч", "%s h" },
    hs_minutes = { "%s мин", "%s min" },
    hs_minutes_seconds = { "%s мин %s с", "%s min %s s" },
    hs_seconds = { "%s с", "%s s" },
    hs_one_day = { "день", "1 day" },
    camp_use = { "расход %s", "cost %s" },
    camp_loss = { "потеря %s", "loss gauge %s" },
    camp_length = { "Длительность", "Duration" },
    count_days_one = { "%s день", "%s day" },
    count_days_few = { "%s дня", "%s days" },
    count_days_many = { "%s дней", "%s days" },
    count_in_hundred_one = { "≈ с %s врага из 100", "≈ %s in 100 enemies" },
    count_in_hundred_few = { "≈ с %s врагов из 100", "≈ %s in 100 enemies" },
    count_in_hundred_many = { "≈ с %s врагов из 100", "≈ %s in 100 enemies" },
    -- counts within a line
    count_points_one = { "%s процентный пункт", "%s percentage point" },
    count_points_few = { "%s процентных пункта", "%s percentage points" },
    count_points_many = { "%s процентных пунктов", "%s percentage points" },
    count_wins_one = { "%s победа", "%s win" },
    count_wins_few = { "%s победы", "%s wins" },
    count_wins_many = { "%s побед", "%s wins" },
}

-- The settings' texts, key -> { ru, en }; the help of their rows, the hints and the questions of the mod's screen are in
-- approved_settings.lua.
local SETTINGS_TEXTS = {
    settings_title = { "Настройки", "Settings" },
    switch_on = { "Включено", "On" },
    switch_off = { "Выключено", "Off" },
    settings_in_window = { "Настройки: клавиша %s", "Settings: the %s key" },
    open_settings = { "Открыть настройки", "Open Settings" },
    menu_settings_key = { "Клавиша настроек", "Settings Key" },
    menu_part_off = { "Часть мода выключилась из-за ошибок. Загрузите сохранение.",
        "Part of the mod is off after errors. Reload your save." },
    menu_drawer_waiting = { "Мод сломался и пробует включиться снова.", "The mod broke and is trying to start again." },
    press_a_key = { "Нажмите клавишу (Esc: отмена)", "Press a Key (Esc to Cancel)" },
    -- the pages and their rows
    sgroup_general = { "Общее", "General" },
    setting_language = { "Язык", "Language" },
    setting_fight_journal = { "Журнал боёв", "Fight Journal" },
    setting_debug = { "Отладочный лог", "Debug Log" },
    sgroup_meter = { "Метр урона", "Damage Meter" },
    setting_when_shown = { "Показывать метр", "Show Meter" },
    setting_summary_autohide = { "Убирать сводку через", "Hide Summary After" },
    setting_backdrop = { "Тёмный фон", "Background Opacity" },
    setting_meter_size = { "Размер метра", "Meter Size" },
    setting_bar_size = { "Толщина полос", "Bar Thickness" },
    setting_move_meter = { "Передвинуть метр", "Move Meter" },
    hint_move = { "Двигать", "Move" },
    hint_done = { "Готово", "Done" },
    hint_cancel = { "Отмена", "Cancel" },
    sgroup_sections = { "Что в метре", "Meter Sections" },
    scol_live = { "В бою", "During Fight" },
    scol_summary = { "После боя", "After Fight" },
    setting_section_enemies = { "Враги", "Enemies" },
    setting_section_damage = { "Нанесённый урон", "Damage Dealt" },
    setting_section_taken = { "Полученный урон", "Damage Taken" },
    setting_section_heal = { "Лечение", "Healing" },
    setting_section_armor = { "Поглощено бронёй", "Absorbed by Armor" },
    setting_section_allies = { "Союзники вне отряда", "Allies Outside the Party" },
    setting_section_other = { "Падения и прочее", "Falls and Other" },
    sgroup_numbers = { "Цифры на экране", "On-Screen Numbers" },
    setting_hit_numbers = { "Цифры урона", "Damage Numbers" },
    setting_damage_numbers_size = { "Размер цифр урона", "Damage Number Size" },
    setting_boss_hp_numbers = { "Здоровье босса", "Boss Health" },
    setting_enemy_hp_numbers = { "Здоровье врагов", "Enemy Health" },
    setting_player_numbers = { "Ваши здоровье и выносливость", "Your Health and Stamina" },
    setting_enemy_hp_size = { "Размер цифр здоровья", "Health Number Size" },
    sgroup_enemy = { "Слабости врагов", "Enemy Weaknesses" },
    setting_enemy_info = { "Подсказки", "Hints" },
    setting_signs_weak = { "Слабое место и слабости", "Weak Point/Weaknesses" },
    setting_signs_resist = { "Устойчивость", "Resistances" },
    setting_signs_status = { "Недуг", "Debilitation" },
    setting_enemy_plate = { "Таблица врагов рядом", "Table of Nearby Enemies" },
    setting_buildup_bars = { "Накопление недугов", "Debilitation Buildup" },
    setting_enemy_plate_size = { "Размер подсказок", "Hint Size" },
    sgroup_hidden_stats = { "Скрытые числа", "Hidden Stats" },
    setting_hidden_augments = { "Усилители", "Augments" },
    setting_hidden_skills = { "Навыки", "Skills" },
    setting_hidden_rings = { "Кольца", "Rings" },
    setting_hidden_gear = { "Оружие и броня", "Weapons and Armor" },
    setting_hidden_food = { "Еда и зелья", "Food and Potions" },
    setting_hidden_camp = { "Походная еда", "Camp Meal" },
    setting_meal_time = { "Таймер еды", "Camp Meal Timer" },
    sgroup_keys = { "Управление", "Key Bindings" },
    setting_toggle_key = { "Показать или скрыть метр", "Toggle Meter" },
    setting_journal_key = { "Открыть журнал", "Open Journal" },
    setting_settings_key = { "Открыть настройки", "Open Settings" },
    setting_pad_open = { "Журнал с геймпада", "Journal on Controller" },
    -- the values
    lang_auto = { "Автоматически", "Auto" },
    keep_off = { "Выключен", "Off" },
    keep_game = { "До выхода из игры", "Until You Quit" },
    keep_disk = { "Сохранять на диск", "Saved to Disk" },
    shown_both = { "В бою и после", "During and After Fights" },
    shown_fight = { "Только в бою", "During Fights" },
    shown_after = { "Только после боя", "After Fights" },
    shown_key = { "Только по клавише", "By Key Only" },
    dnum_rise = { "Цветные", "Colored" },
    dnum_plates = { "Подчёркнутые", "Underlined" },
    enemy_info_signs = { "Кратко", "Short" },
    enemy_info_full = { "Подробно", "Full" },
    enemy_info_off = { "Выключено", "Off" },
    meal_time_picture = { "Значок", "Icon" },
    meal_time_number = { "Число", "Number" },
    meal_time_both = { "Значок и число", "Both" },
    meal_time_off = { "Выключено", "Off" },
    svalue_pct = { "%d%%", "%d%%" },
    svalue_sec = { "%d с", "%d s" },
    svalue_never = { "Никогда", "Never" },
    -- each HP format as it looks, and in words
    hpnum_current = { "12 340", "12 340" },
    hpnum_current_max = { "12 340 / 18 000", "12 340 / 18 000" },
    hpnum_percent = { "69%", "69%" },
    hpnum_current_percent = { "12 340 · 69%", "12 340 · 69%" },
    hpnum_all = { "12 340 / 18 000 · 69%", "12 340 / 18 000 · 69%" },
    mynum_current_max = { "1 240 / 1 500", "1 240 / 1 500" },
    mynum_current_max_full = { "1 240 / 1 500 (1 800)", "1 240 / 1 500 (1 800)" },
    hpfmt_off = { "выключены", "off" },
    hpfmt_current = { "текущее здоровье", "current Health" },
    hpfmt_current_max = { "текущее и максимальное здоровье", "current and maximum Health" },
    hpfmt_percent = { "здоровье в процентах", "Health in percent" },
    hpfmt_current_percent = { "текущее здоровье числом и в процентах", "current Health, also in percent" },
    hpfmt_all = { "текущее и максимальное здоровье и процент", "current and maximum Health, and percent" },
    myfmt_off = { "выключены", "off" },
    myfmt_current_max = { "сколько есть и максимум", "current and maximum" },
    myfmt_current_max_full = { "сколько есть и максимум, а в скобках полный максимум, если часть его потеряна",
        "current and maximum; in parentheses, the full maximum if part of it is lost" },
    journal_empty = { "Боёв пока нет", "No fights yet" },
    journal_off_where = { "Журнал боёв выключен. Включить его можно в настройках: «Общее» → «Журнал боёв».",
        "The fight journal is off. You can turn it on in the settings: “General” → “Fight Journal”." },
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
    status_Electric = { "Оцепенение", "Shock" }, status_Wet = { "Намокание", "Drenched" },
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
    jmore_kinds = { "ещё %d", "%d more" },
    -- the page of the whole session
    jsession = { "Вся сессия", "Whole Session" },
    jno_session = { "В этой сессии боёв пока нет", "No fights in this session yet" },
    jfights_one = { "%s бой", "%s fight" }, jfights_few = { "%s боя", "%s fights" },
    jfights_many = { "%s боёв", "%s fights" }, jfights_other = { "%s боя", "%s fights" },
    jfights_kinds = { "с боссами %s, остальных %s", "with bosses %s, without %s" },
    jcol_fought = { "В бою", "In Fight" }, jcol_share = { "Доля", "Share" },
    jcol_boss = { "С боссами", "With Bosses" }, jcol_rest = { "С остальными", "Without" },
    jcol_total = { "Всего урона", "Total Damage" }, jbosses = { "Боссы", "Bosses" },
    -- rows that did not fit
    jmore = { "Ещё %d", "%d more" },
    jmore_skills_one = { "Ещё %s навык", "%s more skill" }, jmore_skills_few = { "Ещё %s навыка", "%s more skills" },
    jmore_skills_many = { "Ещё %s навыков", "%s more skills" },
    jmore_skills_other = { "Ещё %s навыка", "%s more skills" },
    -- the party's tables
    jparty = { "Отряд", "Party" }, jcol_per_sec = { "В секунду", "Per Second" }, jcol_taken = { "Получено", "Taken" },
    jcol_armor = { "Поглощено", "Absorbed" },
    jcol_hits = { "Ударов", "Hits" }, jcol_damage = { "Урон", "Damage" },
    jcol_avg = { "Средний", "Average" }, jcol_max = { "Макс.", "Max" }, jparty_all = { "Весь отряд", "Whole Party" },
    -- the enemies
    jof = { "%d из %d", "%d of %d" }, jkilled_count = { "убито %d из %d", "killed %d of %d" },
    jalive = { "жив", "alive" }, jalive_all = { "живы", "alive" },
    jalive_left = { "жив, %s", "alive, %s" },
    jalive_hp = { "жив, %s из %s здоровья", "alive, %s of %s HP" },
    jfull_hp = { "%s здоровья", "%s HP" },
    jkilled_at = { "убит на %s", "killed at %s" }, jkilled_by = { "добил %s", "killed by %s" },
    jkilled_at_by = { "убит на %s, добил %s", "killed at %s, by %s" }, jupto = { "до %s", "up to %s" },
    jimmune = { "Не действует", "No Effect" }, jother_enemies = { "Другие враги", "Other Enemies" },
    jattacks = { "Сам нанёс", "Dealt by It" }, no_data = { "Нет данных", "No Data" },
    jno_hits = { "Ударов не было", "No Hits" }, jno_damage = { "Урона не было", "No Damage" },
    -- the highlights
    jtop = { "Главное", "Highlights" }, jtop_hit = { "Самый сильный удар", "Strongest Hit" },
    jtop_skill = { "Больше всего урона", "Most Damage Dealt" },
    jtop_taken = { "Больше всех получил", "Most Damage Taken" },
    jtop_armor = { "Броня отряда сняла", "Absorbed by the Party's Armor" },
    jtop_defence = { "Броня врагов сняла", "Absorbed by the Enemies' Armor" },
}

-- The journal's new look (the redesign): renamed and new texts, key -> { ru, en }.
local REDESIGN_TEXTS = {
    details_armor_saved = { "Поглощено бронёй", "Absorbed by Armor" },
    details_enemies_saved = { "Поглощено врагами", "Absorbed by Enemies" },
    -- the summary's heading says what it is, its lines only whose armor
    armor = { "Поглощено", "Absorbed" }, absorbed_enemies = { "Враги", "Enemies" },
    absorbed_party = { "Отряд", "Party" },
    unknown_skill = { "Неизвестный навык", "Unknown Skill" },
    -- the meter keeps its own words for the damage to the party
    damage_to_party = { "Урон по отряду", "Damage Taken" },
}

-- The enemy plate's table, key -> { ru, en }: the short column headers, the immunity line with its kind's name.
local PLATE_TEXTS = {
    plate_col_Slash = { "Реж", "Slash" }, plate_col_Blow = { "Дроб", "Strike" }, plate_col_Shoot = { "Стрел", "Rngd" },
    plate_col_Fire = { "Огонь", "Fire" }, plate_col_Ice = { "Лёд", "Ice" }, plate_col_Thunder = { "Молн", "Ltng" },
    plate_col_Light = { "Свет", "Holy" }, plate_col_Magic = { "Маг", "Mag" },
    plate_immune = { "%s: не действует %s", "%s: immune to %s" },
    -- the enemy's state next to its name
    plate_state_Angry = { "в ярости", "enraged" }, plate_state_Injured = { "ранен", "injured" },
    plate_state_Down = { "сбит с ног", "downed" }, plate_state_Flight = { "в полёте", "flying" },
    plate_state_HeartExposure = { "сердце открыто", "heart exposed" }, -- Fimbul's second state
    -- three more states the collector saw: Rampage (Низший демон), Possess (Блуждающий огонь),
    -- GhostWrapped (Дуллахан)
    plate_state_Rampage = { "в бешенстве", "rampaging" }, plate_state_Possess = { "вселился", "possessing" },
    plate_state_GhostWrapped = { "в призрачном покрове", "ghost-shrouded" },
    -- the status buildup bars' hits left: ru «удар / удара / ударов», en "hit / hits"
    buildup_hits_one = { "≈ %s удар", "≈ %s hit" }, buildup_hits_few = { "≈ %s удара", "≈ %s hits" },
    buildup_hits_many = { "≈ %s ударов", "≈ %s hits" }, buildup_hits_other = { "≈ %s удара", "≈ %s hits" },
    -- a wet enemy's shock, built up as a status of its own
    status_WetElectric = { "Оцепенение (мокрый)", "Shock (Wet)" },
    -- the poise rows
    buildup_lean = { "Пошатнуть", "Stagger" }, buildup_blown = { "Сбить с ног", "Knockdown" },
    -- an active status's time left and the resistance earlier triggers raised
    buildup_left = { "ещё %s с", "%s s left" }, buildup_resist = { "устойчивость %s%%", "resistance %s%%" },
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
    local states = {}
    for id in pairs(require("DD2DamageMeter/weakness_rows").STATES) do states[#states + 1] = id end
    return {
        dialog_ = { "reset", "start_over", "yes", "no" },
        dot_ = { "burn", "poison", "shock", "frost" },
        -- what screen_view.lua puts under a place of the screen
        hint_ = { "confirm", "back", "select", "details", "reset_all", "reset_selected", "start_over" },
        element_ = { "Fire", "Ice", "Thunder", "Light", "Dark" },
        type_ = { "Slash", "Blow", "Shoot", "Magic" },
        hpfmt_ = { "off", "current", "current_max", "percent", "current_percent", "all" },
        myfmt_ = { "off", "current_max", "current_max_full" },
        hs_becomes_some_ = { "one", "few", "many", "other" },
        job_ = { "1", "2", "3", "4", "5", "6", "7", "8", "9", "10" },
        jplace_ = { "body", "hard" },
        jstate_ = states,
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
local HELD = { "jcol_", "jtop_", "own_", "hpnum_", "mynum_", "lang_", "enemy_info_", "dnum_", "hs_",
    "pad_open_", "keep_", "shown_", "meal_time_", "setting_help_" }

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
    -- and none is left that the code neither asks for nor names: the name under which a part's errors are caught is none
    for _, text in pairs(sources()) do
        for _, call in ipairs({ "guard", "Hook%.fail", "draw_failed%.%a+" }) do
            text = text:gsub(call .. '%("[^"]*"', "")
        end
        for key in text:gmatch('"(%l[%w_]*)"') do
            asked[key] = true
            for _, ending in ipairs(listed[key] or {}) do asked[key .. ending] = true end
        end
    end
    local left = {}
    for lang, texts in pairs({ en = en, ru = ru }) do
        for key in pairs(texts) do
            if not asked[key] then left[#left + 1] = lang .. "." .. key end
        end
    end
    table.sort(left)
    eq(table.concat(left, ", "), "", "nobody asks for")
    -- the code was read: a key of a call, of a count, of a family and of a table are among them
    eq(asked.no_data and asked.jmore_skills_few and asked.setting_help_debug and asked.jtop_hit and n > 200, true,
        "keys found: " .. n)
end)

test("the settings' texts, word for word", function()
    for key, text in pairs(SETTINGS_TEXTS) do
        eq(ru[key], text[1], "ru." .. key)
        eq(en[key], text[2], "en." .. key)
    end
end)

test("the settings' texts are those of their rows and pages alone: none is left of a row that went", function()
    local SettingsView = require("DD2DamageMeter/settings_view")
    local known = {}
    for _, row in ipairs(SettingsView.ROWS) do
        known["setting_" .. row.key], known["setting_help_" .. row.key] = true, true
    end
    for _, g in ipairs(SettingsView.GROUPS) do known["sgroup_" .. g.id] = true end
    for lang, texts in pairs({ ru = ru, en = en }) do
        for key in pairs(texts) do
            if key:find("^setting_") or key:find("^sgroup_") then
                eq(known[key] or known[key:match("^(setting_help_.+)_full$")], true, lang .. "." .. key)
            end
        end
    end
end)

test("where the journal is switched on: by the names the settings have", function()
    for _, lang in ipairs({ "ru", "en" }) do
        i18n.set(lang)
        local text = i18n.t("journal_off_where")
        for _, key in ipairs({ "sgroup_general", "setting_fight_journal" }) do
            local name = (lang == "ru" and "«%s»" or "“%s”"):format(i18n.t(key))
            eq(text:find(name, 1, true) ~= nil, true, lang .. " " .. key)
        end
    end
    i18n.set("en")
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
        env = { "Падения и среда", "Falls and Environment" },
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
