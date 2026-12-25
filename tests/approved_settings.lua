-- The help of every row of the settings as it was approved, in English and in Russian, and the words of the hints at
-- the bottom of the mod's screen and of its questions: what the mod has to show, to the letter
-- (approved_settings_test.lua).
--
--   help = { { row, value, en, ru }, ... }   row: the key of the row (SettingsView.ROWS); value: where the help hangs
--     on one, the value it is for: the row's own, for "enemy_plate_size" that of enemy_info; without it the help is the
--     same whatever the value. The meter's help names the key it is shown by: here F6, the default
--   texts = { [key] = { en, ru }, ... }   by their keys in lang/en.lua and lang/ru.lua
return {
    help = {
        { row = "scale",
          en = "Scales everything the mod draws, except this screen, the hints under the boss's Health gauge, the "
            .. "hidden stats and the icon of the food buff timer.",
          ru = "Размер всего, что рисует мод, кроме этого экрана, подсказок под полосой здоровья босса, скрытых чисел "
            .. "и значка таймера еды." },
        { row = "language",
          en = "The language of the mod. Auto tries to follow the game's language. If the mod isn't translated into "
            .. "it, you get English.",
          ru = "Язык мода. Авто: мод старается говорить на языке игры. Если перевода на него нет, будет английский." },
        { row = "fight_journal",
          en = "Keeps up to 100 of your latest fights. Until You Quit: until you close the game. Saved to Disk: even "
            .. "after you restart it.",
          ru = "Хранит до 100 последних боёв. До выхода из игры: пока не закроешь игру. Сохранять на диск: и после её "
            .. "перезапуска." },
        { row = "debug",
          en = "Having a problem with the mod? Turn this on, make it happen again and send the logs to the developer. "
            .. "The mod's Nexus page explains how. Otherwise, leave it off.",
          ru = "Проблема с модом? Включи это, попробуй сделать то же самое, что сломало его в прошлый раз, и отправь "
            .. "логи разработчику. Как это сделать, написано на странице мода на Nexus. В остальное время можно "
            .. "держать выключенным." },
        { row = "when_shown",
          en = "When the meter appears on its own: during a fight, after it as a summary, or never. The F6 key shows "
            .. "and hides it at any time.",
          ru = "Когда метр появляется сам: в бою, после боя со сводкой или никогда. Клавиша F6 покажет и скроет его в "
            .. "любой момент." },
        { row = "summary_autohide",
          en = "How long the summary stays on screen after a fight.",
          ru = "Сколько сводка остаётся на экране после боя." },
        { row = "backdrop",
          en = "A soft dark patch behind the meter that keeps it readable against snow and sky. The higher, the "
            .. "darker.",
          ru = "Мягкое тёмное пятно за метром, чтобы он читался на фоне снега и неба. Чем больше, тем темнее." },
        { row = "bar_size",
          en = "How thick the meter's colored bars are.",
          ru = "Толщина цветных полос в метре." },
        { row = "move_meter",
          en = "Lets you move the meter around the screen.",
          ru = "Поставь метр в любое место экрана." },
        { row = "section_enemies",
          en = "Which enemies were killed, which were not, and how much Health each had. Only after a fight.",
          ru = "Кого из врагов убили, кто остался жив и сколько у кого было здоровья. Только после боя." },
        { row = "section_damage",
          en = "How much damage each party member dealt to enemies.",
          ru = "Сколько урона нанёс врагам каждый в группе." },
        { row = "section_taken",
          en = "How much damage each party member took from enemies. Only during a fight; afterwards it is in the "
            .. "journal.",
          ru = "Сколько урона от врагов получил каждый в группе. Только в бою, после него это есть в журнале." },
        { row = "section_heal",
          en = "How much each party member healed.",
          ru = "Сколько вылечил каждый в группе." },
        { row = "section_armor",
          en = "How much damage armor absorbed, the enemies' and the party's. Only after a fight.",
          ru = "Сколько урона поглотила броня, у врагов и у группы. Только после боя." },
        { row = "section_allies",
          en = "Those who fight beside you but are not in your party, such as guards.",
          ru = "Те, кто дерётся рядом, но не состоит в твоей группе, например стражники." },
        { row = "section_other",
          en = "Damage enemies took from falls, and damage or healing that cannot be credited to anyone.",
          ru = "Урон врагов от падений, а ещё урон и лечение, про которые неизвестно, чьи они." },
        { row = "hit_numbers",
          en = "The damage of each hit, where it landed. The color is the attacker's, as in the meter. Colored: the "
            .. "number itself. Underlined: a white number with a colored line under it.",
          ru = "Урон каждого удара там, куда он попал. Цвет того, кто бьёт, как в метре. Цветные: цветное само число. "
            .. "Подчёркнутые: белое число, под ним цветная черта." },
        { row = "damage_numbers_size",
          en = "The size of the damage numbers.",
          ru = "Размер цифр урона на врагах." },
        { row = "boss_hp_numbers", value = "off",
          en = "Numbers to the right of the boss's Health gauge. Now: off.",
          ru = "Цифры справа от полосы здоровья босса. Сейчас: выключены." },
        { row = "boss_hp_numbers", value = "current",
          en = "Numbers to the right of the boss's Health gauge. Now: current Health.",
          ru = "Цифры справа от полосы здоровья босса. Сейчас: текущее здоровье." },
        { row = "boss_hp_numbers", value = "current_max",
          en = "Numbers to the right of the boss's Health gauge. Now: current Health and Max Health.",
          ru = "Цифры справа от полосы здоровья босса. Сейчас: текущее и максимальное здоровье." },
        { row = "boss_hp_numbers", value = "percent",
          en = "Numbers to the right of the boss's Health gauge. Now: Health in percent.",
          ru = "Цифры справа от полосы здоровья босса. Сейчас: здоровье в процентах." },
        { row = "boss_hp_numbers", value = "current_percent",
          en = "Numbers to the right of the boss's Health gauge. Now: current Health, also in percent.",
          ru = "Цифры справа от полосы здоровья босса. Сейчас: текущее здоровье числом и в процентах." },
        { row = "boss_hp_numbers", value = "all",
          en = "Numbers to the right of the boss's Health gauge. Now: current Health, Max Health and percent.",
          ru = "Цифры справа от полосы здоровья босса. Сейчас: текущее и максимальное здоровье и процент." },
        { row = "enemy_hp_numbers", value = "off",
          en = "Numbers above enemies' heads. Now: off.",
          ru = "Цифры над головами врагов. Сейчас: выключены." },
        { row = "enemy_hp_numbers", value = "current",
          en = "Numbers above enemies' heads. Now: current Health.",
          ru = "Цифры над головами врагов. Сейчас: текущее здоровье." },
        { row = "enemy_hp_numbers", value = "current_max",
          en = "Numbers above enemies' heads. Now: current Health and Max Health.",
          ru = "Цифры над головами врагов. Сейчас: текущее и максимальное здоровье." },
        { row = "enemy_hp_numbers", value = "percent",
          en = "Numbers above enemies' heads. Now: Health in percent.",
          ru = "Цифры над головами врагов. Сейчас: здоровье в процентах." },
        { row = "enemy_hp_numbers", value = "current_percent",
          en = "Numbers above enemies' heads. Now: current Health, also in percent.",
          ru = "Цифры над головами врагов. Сейчас: текущее здоровье числом и в процентах." },
        { row = "enemy_hp_numbers", value = "all",
          en = "Numbers above enemies' heads. Now: current Health, Max Health and percent.",
          ru = "Цифры над головами врагов. Сейчас: текущее и максимальное здоровье и процент." },
        { row = "player_numbers", value = "off",
          en = "Numbers at your Health and Stamina gauges. Now: off.",
          ru = "Цифры у твоих полос здоровья и выносливости. Сейчас: выключены." },
        { row = "player_numbers", value = "current_max",
          en = "Numbers at your Health and Stamina gauges. Now: current and maximum.",
          ru = "Цифры у твоих полос здоровья и выносливости. Сейчас: сколько есть и максимум." },
        { row = "player_numbers", value = "current_max_full",
          en = "Numbers at your Health and Stamina gauges. Now: current and maximum; in brackets, the full maximum "
            .. "when you have a loss gauge.",
          ru = "Цифры у твоих полос здоровья и выносливости. Сейчас: сколько есть и максимум, а в скобках полный "
            .. "максимум, если часть его потеряна." },
        { row = "enemy_hp_size",
          en = "The size of the Health numbers, the debilitation buildup and the food buff timer's number.",
          ru = "Размер цифр здоровья, накопления недугов и числа в таймере еды." },
        { row = "enemy_info",
          en = "Short: one row under the boss's Health gauge. Full: a table of nearby enemies and the debilitation "
            .. "buildup on the boss.",
          ru = "Кратко: одна строка под полосой здоровья босса. Подробно: таблица врагов рядом и накопление недугов у "
            .. "босса." },
        { row = "signs_weak",
          en = "The boss's weak spot and how many times more damage a melee hit does there than on the body. Green: "
            .. "the elements and weapons that work best.",
          ru = "Слабое место босса и во сколько раз удар вблизи туда сильнее, чем по телу. Зелёным: стихии и оружие, "
            .. "которые действуют на него лучше всего." },
        { row = "signs_resist",
          en = "Red: the elements and weapons that work worst on the boss.",
          ru = "Красным: стихии и оружие, которые действуют на босса хуже всего." },
        { row = "signs_status",
          en = "The debilitation the boss has now, or the one closest to setting in.",
          ru = "Недуг, который сейчас действует на босса или вот-вот сработает." },
        { row = "enemy_plate_size", value = "signs",
          en = "The size of the row under the boss's Health gauge.",
          ru = "Размер строки под полосой здоровья босса." },
        { row = "enemy_plate_size", value = "full",
          en = "The size of the table of enemies. For the debilitation buildup, use “Health Number Size” under "
            .. "“On-Screen Numbers”.",
          ru = "Размер таблицы врагов. Для накопления недугов есть «Размер цифр здоровья» на вкладке «Цифры на "
            .. "экране»." },
        { row = "enemy_plate",
          en = "How well each type of damage works on nearby enemies, which debilitations they are immune to, and how "
            .. "well your own weapon works.",
          ru = "Как действует на врагов рядом каждый вид урона и твоё оружие и к каким недугам они неуязвимы." },
        { row = "buildup_bars",
          en = "Under the boss's Health gauge: how close it is to each debilitation, to a stagger and to being knocked "
            .. "down.",
          ru = "Под полосой здоровья босса: сколько осталось до каждого недуга и до того, чтобы он пошатнулся или "
            .. "упал." },
        { row = "hidden_augments",
          en = "What the selected augment really gives. Shown at the guild, by its description.",
          ru = "Показывает, что на самом деле даёт выбранный усилитель в гильдии." },
        { row = "hidden_skills",
          en = "How much Stamina the selected skill takes and what the game leaves out about it. Shown at the guild.",
          ru = "Показывает, сколько выносливости берёт выбранный навык и чего игра о нём не говорит." },
        { row = "hidden_rings",
          en = "What the selected ring really gives. Shown under its description in your items and when changing "
            .. "equipment.",
          ru = "Показывает, что на самом деле даёт выбранное кольцо." },
        { row = "hidden_gear",
          en = "What the game leaves out about weapons and armor. Shown under their description in your items and when "
            .. "changing equipment.",
          ru = "Показывает, чего игра не говорит об оружии и броне." },
        { row = "hidden_food",
          en = "What food, potions and extracts restore and boost. Shown under their description in your items.",
          ru = "Показывает, сколько восстанавливают и насколько усиливают еда, зелья и экстракты." },
        { row = "hidden_camp",
          en = "What the meal gives and how long it lasts. Shown where you choose the meat at a camp.",
          ru = "Показывает, что даёт походная еда и на сколько её хватит." },
        { row = "meal_time",
          en = "Time left on the camp meal, to the left of the status icons over your Health gauge. The icon turns "
            .. "gray clockwise.",
          ru = "Сколько ещё действует походная еда: слева от значков состояния над твоей полосой здоровья. Значок "
            .. "сереет по часовой стрелке." },
        { row = "toggle_key",
          en = "Shows and hides the meter. To change the key, press Confirm, then the new key.",
          ru = "Показывает и скрывает метр. Чтобы сменить клавишу, подтверди и нажми новую." },
        { row = "journal_key",
          en = "Opens and closes the fight journal, unless it is turned off. To change the key, press Confirm, then "
            .. "the new key.",
          ru = "Открывает и закрывает журнал боёв, если он не выключен. Чтобы сменить клавишу, подтверди и нажми "
            .. "новую." },
        { row = "settings_key",
          en = "Opens and closes the settings. To change the key, press Confirm, then the new key.",
          ru = "Открывает и закрывает настройки. Чтобы сменить клавишу, подтверди и нажми новую." },
        { row = "pad_open",
          en = "L1 and R3 together open the journal and close this screen. On an Xbox controller, LB and RS.",
          ru = "L1 и R3 вместе открывают журнал и закрывают этот экран. На геймпаде Xbox это LB и RS." },
    },
    texts = {
        hint_confirm = { en = "Confirm", ru = "Подтвердить" },
        hint_back = { en = "Back", ru = "Назад" },
        hint_details = { en = "Details", ru = "Подробнее" },
        hint_select = { en = "Select", ru = "Выбрать" },
        hint_reset_all = { en = "Reset All", ru = "Сбросить всё" },
        hint_reset_selected = { en = "Reset Selected", ru = "Сбросить выбранное" },
        hint_start_over = { en = "Start Over", ru = "Начать заново" },
        dialog_yes = { en = "Yes", ru = "Да" },
        dialog_no = { en = "No", ru = "Нет" },
        dialog_reset = {
          en = "Reset all settings? Keys and the meter's place go back to the defaults. The language and the fight "
            .. "journal stay as they are.",
          ru = "Сбросить все настройки? Клавиши и место метра вернутся к начальным. Язык и журнал боёв останутся как "
            .. "есть." },
        dialog_start_over = {
          en = "Start “Whole Session” over? It will hold only new fights. The earlier ones stay in the list.",
          ru = "Начать «Всю сессию» заново? В ней будут только новые бои. Прежние останутся в списке." },
    },
}
