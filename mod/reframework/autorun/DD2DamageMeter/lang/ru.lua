-- Russian texts: key -> string, the same keys and format arguments as lang/en.lua.
return {
    -- window blocks and header
    damage_to_enemies = "Урон по врагам",
    damage_to_party = "Урон по группе",
    healing = "Лечение",
    per_sec = "/с",
    allies = "Союзники",
    other = "Прочее",
    env = "Падения и среда",
    -- a party member's own damage and heals, by source
    own_blood_pact = "Пакт крови",
    own_self = "Сам себе",
    own_lifesteal = "Вампиризм",
    own_regen = "Восстановление",

    -- summary (with the journal's texts, see lang/en.lua)
    fight_over = "Бой окончен",
    victory = "Победа",
    enemies = "Враги",
    killed = "убит",
    dealt = "Нанесено",
    healed = "Вылечено",
    armor = "Поглощено",
    absorbed_enemies = "Враги",
    absorbed_party = "Группа",
    history = "История",
    unnamed_enemy = "Безымянный враг",

    example_title = "Пример",
    example_enemy = "Враг",
    example_ally = "Союзник",
    arisen = "Восставший",
    pawn = "Пешка",

    -- skills and items
    normal_attacks = "Обычные атаки",
    skill = "Навык",
    unknown_skill = "Неизвестный навык",
    item = "Предмет",
    dot_burn = "Горение",
    dot_poison = "Яд",
    dot_shock = "Ток",
    dot_frost = "Холод",
    dot = "Урон от состояния",

    -- character details
    details_hits = "Ударов",
    details_total = "Всего",
    details_max = "Макс.",
    details_perfect = "Идеальных",
    details_full_damage = "Полный урон (с перебором)",
    details_armor_saved = "Поглощено бронёй",
    details_guard = "Заблокировано щитом",

    -- damage types (the game's DamageType names)
    type_Slash = "Режущий",
    type_Blow = "Дробящий",
    type_Shoot = "Стрелковый",
    type_Magic = "Магия",
    type_Enchant = "Зачарование",
    type_NonMagicElement = "Стихийный",
    type_Fixed = "Фиксированный",

    -- the settings: their title, their sections, the names of the rows
    settings_title = "Настройки",
    sgroup_general = "Общее",
    setting_scale = "Размер всего мода",
    setting_language = "Язык",
    setting_fight_journal = "Журнал боёв",
    setting_debug = "Отладочный лог",
    sgroup_meter = "Метр урона",
    setting_when_shown = "Показывать метр",
    setting_summary_autohide = "Убирать сводку через",
    setting_backdrop = "Тёмный фон",
    setting_bar_size = "Толщина полос",
    setting_move_meter = "Передвинуть метр",
    sgroup_sections = "Что в метре",
    scol_live = "В бою",
    scol_summary = "После боя",
    setting_section_enemies = "Враги",
    setting_section_damage = "Нанесённый урон",
    setting_section_taken = "Полученный урон",
    setting_section_heal = "Лечение",
    setting_section_armor = "Поглощено бронёй",
    setting_section_allies = "Союзники вне группы",
    setting_section_other = "Падения и прочее",
    sgroup_numbers = "Цифры на экране",
    setting_hit_numbers = "Цифры урона",
    setting_damage_numbers_size = "Размер цифр урона",
    setting_boss_hp_numbers = "Здоровье босса",
    setting_enemy_hp_numbers = "Здоровье врагов",
    setting_player_numbers = "Твои здоровье и выносливость",
    setting_enemy_hp_size = "Размер цифр здоровья",
    sgroup_enemy = "Слабости врагов",
    setting_enemy_info = "Подсказки",
    setting_signs_weak = "Слабое место и слабости",
    setting_signs_resist = "Устойчивость",
    setting_signs_status = "Недуг",
    setting_enemy_plate = "Таблица врагов рядом",
    setting_buildup_bars = "Накопление недугов",
    setting_enemy_plate_size = "Размер подсказок",
    sgroup_hidden_stats = "Скрытые числа",
    setting_hidden_augments = "Усилители",
    setting_hidden_rings = "Кольца",
    setting_hidden_gear = "Оружие и броня",
    setting_hidden_food = "Еда и зелья",
    setting_hidden_camp = "Походная еда",
    setting_meal_time = "Таймер еды",
    sgroup_keys = "Клавиши",
    setting_toggle_key = "Показать или скрыть метр",
    setting_journal_key = "Открыть журнал",
    setting_settings_key = "Открыть настройки",
    setting_pad_open = "Журнал с геймпада",

    -- the settings: the values as text
    lang_auto = "Авто",
    lang_en = "English",
    lang_ru = "Русский",
    keep_off = "Выключен",
    keep_game = "До выхода из игры",
    keep_disk = "Сохранять на диск",
    shown_both = "В бою и после",
    shown_fight = "Только в бою",
    shown_after = "Только после боя",
    shown_key = "Только по клавише",
    dnum_rise = "Цветные",
    dnum_plates = "Подчёркнутые",
    pad_open_l1_r3 = "L1 + R3",
    pad_open_off = "Выключено",
    enemy_info_signs = "Кратко",
    enemy_info_full = "Подробно",
    enemy_info_off = "Выключено",
    meal_time_picture = "Значок",
    meal_time_number = "Число",
    meal_time_both = "Значок и число",
    meal_time_off = "Выключено",
    switch_on = "Включено",
    switch_off = "Выключено",
    svalue_pct = "%d %%",
    svalue_sec = "%d с",
    svalue_never = "Никогда",
    press_a_key = "Нажми клавишу (Esc: отмена)",
    press_a_key_pad = "Нажми клавишу на клавиатуре",
    reset_sure = "Точно? Нажми ещё раз",

    -- the HP numbers: each format as it looks, and in words
    hpnum_current = "12 340",
    hpnum_current_max = "12 340 / 18 000",
    hpnum_percent = "69%",
    hpnum_current_percent = "12 340 · 69%",
    hpnum_all = "12 340 / 18 000 · 69%",
    mynum_current_max = "1 240 / 1 500",
    mynum_current_max_full = "1 240 / 1 500 (1 800)",
    hpfmt_off = "выключены",
    hpfmt_current = "текущее здоровье",
    hpfmt_current_max = "текущее и максимальное здоровье",
    hpfmt_percent = "здоровье в процентах",
    hpfmt_current_percent = "текущее здоровье числом и в процентах",
    hpfmt_all = "текущее и максимальное здоровье и процент",
    myfmt_off = "выключены",
    myfmt_current_max = "сколько есть и максимум",
    myfmt_current_max_full = "сколько есть и максимум, а в скобках полный максимум, если часть его потеряна",

    -- the settings: the help of the chosen row
    setting_help_scale = "Размер всего, что рисует мод, кроме этого экрана, подсказок под полосой здоровья босса, "
        .. "скрытых чисел и значка таймера еды.",
    setting_help_language = "Язык мода. Авто: мод старается говорить на языке игры. Если перевода на него нет, будет "
        .. "английский.",
    setting_help_fight_journal = "Хранит до 100 последних боёв. До выхода из игры: пока не закроешь игру. Сохранять на "
        .. "диск: и после её перезапуска.",
    setting_help_debug = "Проблема с модом? Включи это, попробуй сделать то же самое, что сломало его в прошлый раз, и "
        .. "отправь логи разработчику. Как это сделать, написано на странице мода на Nexus. В остальное время можно "
        .. "держать выключенным.",
    setting_help_when_shown = "Когда метр появляется сам: в бою, после боя со сводкой или никогда. Клавиша %s покажет "
        .. "и скроет его в любой момент.",
    setting_help_summary_autohide = "Сколько сводка остаётся на экране после боя.",
    setting_help_backdrop = "Мягкое тёмное пятно за метром, чтобы он читался на фоне снега и неба. Чем больше, тем "
        .. "темнее.",
    setting_help_bar_size = "Толщина цветных полос в метре.",
    setting_help_move_meter = "Поставь метр в любое место экрана.",
    setting_help_section_enemies = "Кого из врагов убили, кто остался жив и сколько у кого было здоровья. Только после "
        .. "боя.",
    setting_help_section_damage = "Сколько урона нанёс врагам каждый в группе.",
    setting_help_section_taken = "Сколько урона от врагов получил каждый в группе. Только в бою, после него это есть в "
        .. "журнале.",
    setting_help_section_heal = "Сколько вылечил каждый в группе.",
    setting_help_section_armor = "Сколько урона поглотила броня, у врагов и у группы. Только после боя.",
    setting_help_section_allies = "Те, кто дерётся рядом, но не состоит в твоей группе, например стражники.",
    setting_help_section_other = "Урон врагов от падений, а ещё урон и лечение, про которые неизвестно, чьи они.",
    setting_help_hit_numbers = "Урон каждого удара там, куда он попал. Цвет того, кто бьёт, как в метре. Цветные: "
        .. "цветное само число. Подчёркнутые: белое число, под ним цветная черта.",
    setting_help_damage_numbers_size = "Размер цифр урона на врагах.",
    setting_help_boss_hp_numbers = "Цифры справа от полосы здоровья босса. Сейчас: %s.",
    setting_help_enemy_hp_numbers = "Цифры над головами врагов. Сейчас: %s.",
    setting_help_player_numbers = "Цифры у твоих полос здоровья и выносливости. Сейчас: %s.",
    setting_help_enemy_hp_size = "Размер цифр здоровья, накопления недугов и числа в таймере еды.",
    setting_help_enemy_info = "Кратко: одна строка под полосой здоровья босса. Подробно: таблица врагов рядом и "
        .. "накопление недугов у босса.",
    setting_help_signs_weak = "Слабое место босса и во сколько раз удар вблизи туда сильнее, чем по телу. Зелёным: "
        .. "стихии и оружие, которые действуют на него лучше всего.",
    setting_help_signs_resist = "Красным: стихии и оружие, которые действуют на босса хуже всего.",
    setting_help_signs_status = "Недуг, который сейчас действует на босса или вот-вот сработает.",
    setting_help_enemy_plate = "Как действует на врагов рядом каждый вид урона и твоё оружие и к каким недугам они "
        .. "неуязвимы.",
    setting_help_buildup_bars = "Под полосой здоровья босса: сколько осталось до каждого недуга и до того, чтобы он "
        .. "пошатнулся или упал.",
    setting_help_enemy_plate_size = "Размер строки под полосой здоровья босса.",
    setting_help_enemy_plate_size_full = "Размер таблицы врагов. Для накопления недугов есть «Размер цифр здоровья» на "
        .. "вкладке «Цифры на экране».",
    setting_help_hidden_augments = "Показывает, что на самом деле даёт выбранный усилитель в гильдии.",
    setting_help_hidden_rings = "Показывает, что на самом деле даёт выбранное кольцо.",
    setting_help_hidden_gear = "Показывает, чего игра не говорит об оружии и броне.",
    setting_help_hidden_food = "Показывает, сколько восстанавливают и насколько усиливают еда, зелья и экстракты.",
    setting_help_hidden_camp = "Показывает, что даёт походная еда и на сколько её хватит.",
    setting_help_meal_time = "Сколько ещё действует походная еда: слева от значков состояния над твоей полосой "
        .. "здоровья. Значок сереет по часовой стрелке.",
    setting_help_toggle_key = "Показывает и скрывает метр. Чтобы сменить клавишу, подтверди и нажми новую.",
    setting_help_journal_key = "Открывает и закрывает журнал боёв, если он не выключен. Чтобы сменить клавишу, "
        .. "подтверди и нажми новую.",
    setting_help_settings_key = "Открывает и закрывает настройки. Чтобы сменить клавишу, подтверди и нажми новую.",
    setting_help_pad_open = "L1 и R3 вместе открывают журнал и закрывают этот экран. На геймпаде Xbox это "
        .. "LB\u{A0}и\u{A0}RS.",
    -- the mod's screen: what the keys at its bottom do
    hint_details = "Подробнее",
    hint_select = "Выбрать",
    hint_reset_all = "Сбросить всё",
    hint_reset_selected = "Сбросить выбранное",
    hint_start_over = "Начать заново",
    -- its questions before a reset, and their answers
    dialog_reset = "Сбросить все настройки? Клавиши и место метра тоже вернутся к начальным. Язык и журнал боёв "
        .. "останутся как есть.",
    dialog_start_over = "Начать сессию заново? «Вся сессия» начнёт считать с нуля. Бои в журнале останутся.",
    dialog_yes = "Да",
    dialog_no = "Нет",
    -- its journal: without a fight, and when it is switched off
    journal_empty = "Боёв пока нет",
    journal_off_where = "Журнал боёв выключен. Включить его можно в настройках: раздел «Общее», строка «Журнал боёв».",
    -- what the keys at the bottom of the settings window do
    hint_confirm = "Подтвердить",
    hint_change = "Изменить",
    hint_column = "Столбец",
    hint_assign = "Назначить",
    hint_cancel = "Отмена",
    hint_back = "Назад",
    hint_move = "Двигать",
    hint_done = "Готово",
    hint_turn_on = "Включить",
    hint_turn_off = "Выключить",
    -- REFramework's menu
    settings_in_window = "Настройки — в окне мода, клавиша %s",
    open_settings = "Открыть настройки",
    menu_settings_key = "Клавиша окна настроек",
    menu_part_off = "Часть мода выключилась из-за повторных ошибок и заработает снова, когда загрузишь сохранение; "
        .. "причина записана в логе.",
    menu_drawer_waiting = "Мод пока не может рисовать на экране и пробует снова, а бои всё равно считает.",

    missing_methods = "Обновление игры? Нет методов: %d",

    -- numbers: the decimal mark of a multiplier (×1,5)
    decimal_sep = ",",

    -- the journal: the elements (the game has no word for them)
    element_Fire = "Огонь",
    element_Ice = "Лёд",
    element_Thunder = "Молния",
    element_Light = "Свет",
    element_Dark = "Тьма",

    -- the statuses in the row of signs, the buildup bars and the enemy plate, and in the journal when the game's
    -- message is missing: the game's own words, as the titles of its tutorial pages have them. It has none for
    -- Electric, Blind and WetElectric (a wet enemy's shock, the buildup bars' alone)
    status_Poison = "Отравление",
    status_VirulentPoison = "Быстродействующий яд",
    status_Sleep = "Сон",
    status_Faint = "Обморок",
    status_Frostbite = "Обморожение",
    status_Freeze = "Ледяные оковы",
    status_Electric = "Электричество",
    status_Wet = "Намокание",
    status_Oil = "Осмоление",
    status_FireSpread = "Воспламенение",
    status_OilSpread = "Сожжение",
    status_Silence = "Немота",
    status_Stone = "Окаменение",
    status_Blind = "Ослепление",
    status_WetElectric = "Электричество (мокрый)",

    -- the enemy plate in the fight (ui/enemy_plate.lua): the kinds not listed, a kind's statuses that do not work on
    -- it (its name, then the list), the "you" line (what the player hits with and what it gets), the part rows'
    -- labels, an enchant's element; a row with no table read, the "you" line's other kinds at the mult ×1; the
    -- table's column headers, short; an enemy's state next to its name (the game's ids)
    plate_more = "+%d ещё",
    plate_immune = "%s: не действует %s",
    plate_you = "ты: %s",
    plate_head = "голова",
    plate_weak = "слабое место",
    plate_enchant = "%s (зачарование)",
    plate_no_data = "нет данных",
    plate_others = "остальные %s",
    plate_col_Slash = "Реж",
    plate_col_Blow = "Дроб",
    plate_col_Shoot = "Стрел",
    plate_col_Fire = "Огонь",
    plate_col_Ice = "Лёд",
    plate_col_Thunder = "Молн",
    plate_col_Light = "Свет",
    plate_col_Magic = "Маг",
    plate_state_Angry = "в ярости",
    plate_state_Injured = "ранен",
    plate_state_Down = "повален",
    plate_state_Flight = "в полёте",
    plate_state_HeartExposure = "сердце открыто",
    plate_state_Rampage = "в бешенстве",
    plate_state_Possess = "вселился",
    plate_state_GhostWrapped = "в призрачном покрове",

    -- the status buildup bars under the boss bar (ui/buildup_bars.lua): about how many more hits set a status off;
    -- the boss's poise rows, how far it is from a stagger and from a knock-down
    buildup_lean = "Пошатнуть",
    buildup_blown = "Опрокинуть",
    buildup_hits_one = "≈ %s удар",
    buildup_hits_few = "≈ %s удара",
    buildup_hits_many = "≈ %s ударов",
    buildup_hits_other = "≈ %s удара",
    -- a status set off: how long it still lasts; the resistance earlier triggers raised
    buildup_left = "ещё %s с",
    buildup_resist = "сопротивление %s %%",

    -- the row of signs under the boss bar (ui/boss_signs.lua): the boss's weak part, before how many times as much a
    -- hit there does ("Голова ×1,5"): a head, the open heart of a dragon, any other part
    signs_place_head = "Голова",
    signs_place_heart = "Сердце",
    signs_place_spot = "Слабое место",

    -- the hidden-stats panel on the augments and item screens (hidden_stats_model.lua; the names of its other rows are
    -- in hidden_stats_rows.lua): the line of a thing whose number was not found in the game; a share of a stat as what
    -- it comes to now (%s: "+159"), and with the most it adds up to; the change of the damage taken by the player or
    -- the pawn; what a fixed amount is of all of the attack now, in a row of its own and beside it ("+30", "+3,8%")
    hs_none = "числа в игре не нашлось",
    hs_now = "сейчас %s",
    hs_most = "%s (макс. %s)",
    hs_to_you = "по тебе",
    hs_to_pawn = "по пешке",
    hs_damage_phys = "Физ. урон %s",
    hs_damage_magic = "Маг. урон %s",
    hs_attack = "К атаке сейчас",
    hs_of_attack = "%s (%s к атаке)",
    -- food that turns into another thing ("спелым яблоком", "2 дня 5 ч"): all of a stack, some of it (its first part to
    -- turn)
    hs_becomes = "Станет %s через %s",
    hs_becomes_some_one = "Станет {name} через {left} ({count} из {of})",
    hs_becomes_some_few = "Станет {name} через {left} ({count} из {of})",
    hs_becomes_some_many = "Станет {name} через {left} ({count} из {of})",
    hs_becomes_some_other = "Станет {name} через {left} ({count} из {of})",
    hs_hours = "%s ч",
    -- how long a boost lasts (hidden_stats_model.lua's length); one day after "after"
    hs_minutes = "%s мин",
    hs_minutes_seconds = "%s мин %s с",
    hs_seconds = "%s с",
    hs_one_day = "день",
    -- a camp meal's numbers in the game's own rows (camp_model.lua): less stamina spent, less max health lost
    camp_use = "расход %s",
    camp_loss = "потеря %s",
    camp_length = "Длительность",
    -- counts in the whole sentences of the same numbers (RINGS.md); the days also in the row of food that turns
    count_points_one = "%s процентный пункт",
    count_points_few = "%s процентных пункта",
    count_points_many = "%s процентных пунктов",
    count_points_other = "%s процентных пунктов",
    count_wins_one = "%s победа",
    count_wins_few = "%s победы",
    count_wins_many = "%s побед",
    count_wins_other = "%s побед",
    count_days_one = "%s день",
    count_days_few = "%s дня",
    count_days_many = "%s дней",
    count_days_other = "%s дней",

    -- the journal: vocations (the game's JobEnum order)
    job_1 = "Боец",
    job_2 = "Лучник",
    job_3 = "Маг",
    job_4 = "Вор",
    job_5 = "Воин",
    job_6 = "Чародей",
    job_7 = "Мистический копейщик",
    job_8 = "Маг-лучник",
    job_9 = "Иллюзионист",
    job_10 = "Ратник",

    -- the journal: tabs, header and the hints beside the keys
    jtab_summary = "Сводка",
    jtab_enemies = "Враги",
    jtab_skills = "Навыки",
    jtab_defense = "Защита",
    jfight_of = "Бой %d из %d",
    jno_fights = "Боёв пока нет",
    jmore_kinds = "ещё %d",
    jselect = "Выбрать",
    jclose = "Закрыть",

    jsession = "Вся сессия",
    jno_session = "В этой сессии боёв пока нет",
    jfights_one = "%s бой",
    jfights_few = "%s боя",
    jfights_many = "%s боёв",
    jfights_other = "%s боя",
    jfights_kinds = "с боссами %s, остальных %s",
    jcol_fought = "В бою",
    jcol_share = "Доля",
    jcol_boss = "С боссами",
    jcol_rest = "С остальными",
    jcol_total = "Всего урона",
    jbosses = "Боссы",
    jstart_over = "Начать заново",
    jsure = "Точно? Ещё раз",

    -- the journal: the last row of a list that is longer than its place (I18n.tn: one 1, 21, 101; few 2-4, 22-24;
    -- many 0, 5-20, 111; other is for fractions, never shown)
    jmore = "Ещё %d",
    jmore_skills_one = "Ещё %s навык",
    jmore_skills_few = "Ещё %s навыка",
    jmore_skills_many = "Ещё %s навыков",
    jmore_skills_other = "Ещё %s навыка",

    -- the journal: the headings of the tables
    jparty = "Группа",
    jcol_per_sec = "В секунду",
    jcol_taken = "Получено",
    jcol_armor = "Поглощено",
    jcol_hits = "Ударов",
    jcol_damage = "Урон",
    jcol_avg = "Средний",
    jcol_max = "Макс.",
    jparty_all = "Вся группа",

    -- the journal: the enemies
    jof = "%d из %d",
    jkilled_count = "убито %d из %d",
    jalive = "жив",
    jalive_left = "жив, %s",
    jalive_all = "живы",
    jalive_hp = "жив, %s из %s HP",
    jkilled_at = "убит на %s",
    jkilled_by = "добил %s",
    jkilled_at_by = "убит на %s, добил %s",
    jupto = "до %s",
    jimmune = "Не действует",
    jother_enemies = "Другие враги",
    jattacks = "Сам нанёс",
    no_data = "Нет данных",
    jno_hits = "Ударов не было",
    jno_damage = "Урона не было",

    -- the journal: the summary's highlights
    jtop = "Главное",
    jtop_hit = "Самый сильный удар",
    jtop_skill = "Больше всего урона",
    jtop_taken = "Больше всего получено",
    jtop_armor = "Поглощено группой",
    jtop_defence = "Поглощено врагами",
}
