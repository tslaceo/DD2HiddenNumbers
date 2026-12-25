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
          en = "Adjust the overall size of the mod's display. Does not affect this screen, hints under the boss's "
            .. "Health gauge, hidden stats, or the camp meal timer's icon.",
          ru = "Размер всего, что рисует мод, кроме этого экрана, подсказок под шкалой здоровья босса, скрытых чисел и "
            .. "значка таймера еды." },
        { row = "language",
          en = "Select the mod's language. Auto: the same as the game's, or English if the mod has not been translated "
            .. "into it.",
          ru = "Язык мода. Автоматически: мод старается говорить на языке игры. Если перевода на него нет, будет "
            .. "английский." },
        { row = "fight_journal",
          en = "Select how long your last 100 fights are kept. Until You Quit: until the game is closed. Saved to "
            .. "Disk: even after it is restarted.",
          ru = "Хранит до 100 последних боёв. До выхода из игры: пока не закроете игру. Сохранять на диск: и после её "
            .. "перезапуска." },
        { row = "debug",
          en = "Turn this on if you have a problem with the mod, cause it again, and send the logs to the developer. "
            .. "The mod's Nexus page explains how.",
          ru = "Проблема с модом? Включите это, попробуйте сделать то же самое, что сломало его в прошлый раз, и "
            .. "отправьте логи разработчику. Как это сделать, написано на странице мода на Nexus. В остальное время "
            .. "можно держать выключенным." },
        { row = "when_shown",
          en = "Select when the meter is displayed automatically: during a fight, afterward as a summary, or never. It "
            .. "can be shown or hidden at any time with the F6 key.",
          ru = "Когда метр появляется сам: в бою, после боя со сводкой или никогда. Клавиша F6 покажет и скроет его в "
            .. "любой момент." },
        { row = "summary_autohide",
          en = "Adjust how long the summary stays on the screen after a fight.",
          ru = "Сколько сводка остаётся на экране после боя." },
        { row = "backdrop",
          en = "Adjust the opacity of the dark background behind the meter.",
          ru = "Мягкое тёмное пятно за метром, чтобы он читался на фоне снега и неба. Чем больше, тем темнее." },
        { row = "bar_size",
          en = "Adjust the thickness of the meter's bars.",
          ru = "Толщина цветных полос в метре." },
        { row = "move_meter",
          en = "Adjust the position of the meter on the screen.",
          ru = "Поставьте метр в любое место экрана." },
        { row = "section_enemies",
          en = "Toggle the display of which enemies were killed, which were not, and how much Health each had. "
            .. "(Displayed only after a fight.)",
          ru = "Кого из врагов убили, кто остался жив и сколько у кого было здоровья. Только после боя." },
        { row = "section_damage",
          en = "Toggle the display of damage dealt to enemies by each party member.",
          ru = "Сколько урона нанёс врагам каждый в отряде." },
        { row = "section_taken",
          en = "Toggle the display of damage taken by each party member. (Displayed only during a fight; afterward, "
            .. "see the journal.)",
          ru = "Сколько урона получил каждый в отряде. Только в бою, после него это есть в журнале." },
        { row = "section_heal",
          en = "Toggle the display of how much each party member healed.",
          ru = "Сколько вылечил каждый в отряде." },
        { row = "section_armor",
          en = "Toggle the display of damage absorbed by the armor of enemies and the party. (Displayed only after a "
            .. "fight.)",
          ru = "Сколько урона поглотила броня, у врагов и у отряда. Только после боя." },
        { row = "section_allies",
          en = "Toggle the display of those who fight by your side but are not in your party, such as guards.",
          ru = "Те, кто дерётся рядом, но не состоит в вашем отряде, например стражники." },
        { row = "section_other",
          en = "Toggle the display of damage enemies take from falls, and of damage or healing that cannot be credited "
            .. "to anyone. (Displayed only from 1% of the party's damage or healing.)",
          ru = "Урон врагов от падений, а ещё урон и лечение, про которые неизвестно, чьи они. Видно, когда "
            .. "набралось хотя бы 1% от урона или лечения отряда." },
        { row = "hit_numbers",
          en = "Select how the damage of each hit is displayed. Colored: a number in the attacker's color, as in the "
            .. "meter. Underlined: a white number with a line of that color under it.",
          ru = "Урон каждого удара там, куда он попал. Цвет того, кто бьёт, как в метре. Цветные: цветное само число. "
            .. "Подчёркнутые: белое число, под ним цветная черта." },
        { row = "damage_numbers_size",
          en = "Adjust the size of damage numbers.",
          ru = "Размер цифр урона на врагах." },
        { row = "boss_hp_numbers", value = "off",
          en = "Select the numbers displayed to the right of the boss's Health gauge. Now: off.",
          ru = "Цифры справа от шкалы здоровья босса. Сейчас: выключены." },
        { row = "boss_hp_numbers", value = "current",
          en = "Select the numbers displayed to the right of the boss's Health gauge. Now: current Health.",
          ru = "Цифры справа от шкалы здоровья босса. Сейчас: текущее здоровье." },
        { row = "boss_hp_numbers", value = "current_max",
          en = "Select the numbers displayed to the right of the boss's Health gauge. Now: current and maximum Health.",
          ru = "Цифры справа от шкалы здоровья босса. Сейчас: текущее и максимальное здоровье." },
        { row = "boss_hp_numbers", value = "percent",
          en = "Select the numbers displayed to the right of the boss's Health gauge. Now: Health in percent.",
          ru = "Цифры справа от шкалы здоровья босса. Сейчас: здоровье в процентах." },
        { row = "boss_hp_numbers", value = "current_percent",
          en = "Select the numbers displayed to the right of the boss's Health gauge. Now: current Health, also in "
            .. "percent.",
          ru = "Цифры справа от шкалы здоровья босса. Сейчас: текущее здоровье числом и в процентах." },
        { row = "boss_hp_numbers", value = "all",
          en = "Select the numbers displayed to the right of the boss's Health gauge. Now: current and maximum Health, "
            .. "and percent.",
          ru = "Цифры справа от шкалы здоровья босса. Сейчас: текущее и максимальное здоровье и процент." },
        { row = "enemy_hp_numbers", value = "off",
          en = "Select the numbers displayed above enemies' heads. Now: off.",
          ru = "Цифры над головами врагов. Сейчас: выключены." },
        { row = "enemy_hp_numbers", value = "current",
          en = "Select the numbers displayed above enemies' heads. Now: current Health.",
          ru = "Цифры над головами врагов. Сейчас: текущее здоровье." },
        { row = "enemy_hp_numbers", value = "current_max",
          en = "Select the numbers displayed above enemies' heads. Now: current and maximum Health.",
          ru = "Цифры над головами врагов. Сейчас: текущее и максимальное здоровье." },
        { row = "enemy_hp_numbers", value = "percent",
          en = "Select the numbers displayed above enemies' heads. Now: Health in percent.",
          ru = "Цифры над головами врагов. Сейчас: здоровье в процентах." },
        { row = "enemy_hp_numbers", value = "current_percent",
          en = "Select the numbers displayed above enemies' heads. Now: current Health, also in percent.",
          ru = "Цифры над головами врагов. Сейчас: текущее здоровье числом и в процентах." },
        { row = "enemy_hp_numbers", value = "all",
          en = "Select the numbers displayed above enemies' heads. Now: current and maximum Health, and percent.",
          ru = "Цифры над головами врагов. Сейчас: текущее и максимальное здоровье и процент." },
        { row = "player_numbers", value = "off",
          en = "Select the numbers displayed at your Health and Stamina gauges. Now: off.",
          ru = "Цифры у ваших шкал здоровья и выносливости. Сейчас: выключены." },
        { row = "player_numbers", value = "current_max",
          en = "Select the numbers displayed at your Health and Stamina gauges. Now: current and maximum.",
          ru = "Цифры у ваших шкал здоровья и выносливости. Сейчас: сколько есть и максимум." },
        { row = "player_numbers", value = "current_max_full",
          en = "Select the numbers displayed at your Health and Stamina gauges. Now: current and maximum; in "
            .. "parentheses, the full maximum if part of it is lost.",
          ru = "Цифры у ваших шкал здоровья и выносливости. Сейчас: сколько есть и максимум, а в скобках полный "
            .. "максимум, если часть его потеряна." },
        { row = "enemy_hp_size",
          en = "Adjust the size of Health numbers, debilitation buildup, and the camp meal timer's number.",
          ru = "Размер цифр здоровья, накопления недугов и числа в таймере еды." },
        { row = "enemy_info",
          en = "Select how enemy weaknesses are displayed. Short: one row under the boss's Health gauge. Full: a table "
            .. "of nearby enemies and the boss's debilitation buildup.",
          ru = "Кратко: одна строка под шкалой здоровья босса. Подробно: таблица врагов рядом и накопление недугов у "
            .. "босса." },
        { row = "signs_weak",
          en = "Toggle the display of the boss's weak point and how many times more damage a melee hit deals to it "
            .. "than to the body. Green: the elements and weapons that work best.",
          ru = "Слабое место босса и во сколько раз удар вблизи туда сильнее, чем по телу. Зелёным: стихии и оружие, "
            .. "которые действуют на него лучше всего." },
        { row = "signs_resist",
          en = "Toggle the display of the elements and weapons that work worst on the boss, in red.",
          ru = "Красным: стихии и оружие, которые действуют на босса хуже всего." },
        { row = "signs_status",
          en = "Toggle the display of the debilitation the boss has, or the one closest to setting in.",
          ru = "Недуг, который сейчас действует на босса или вот-вот сработает." },
        { row = "enemy_plate_size", value = "signs",
          en = "Adjust the size of the row under the boss's Health gauge.",
          ru = "Размер строки под шкалой здоровья босса." },
        { row = "enemy_plate_size", value = "full",
          en = "Adjust the size of the enemy table. To adjust the debilitation buildup, go to “On-Screen Numbers,” "
            .. "then select “Health Number Size.”",
          ru = "Размер таблицы врагов. Для накопления недугов есть «Размер цифр здоровья» на вкладке «Цифры на "
            .. "экране»." },
        { row = "enemy_plate",
          en = "Toggle the display of a table of nearby enemies: how effective each type of damage and your own weapon "
            .. "are, and which debilitations they are immune to.",
          ru = "Как действует на врагов рядом каждый вид урона и ваше оружие и к каким недугам они невосприимчивы." },
        { row = "buildup_bars",
          en = "Toggle the display of gauges under the boss's Health gauge that show how close it is to each "
            .. "debilitation, to a stagger, and to being knocked down.",
          ru = "Под шкалой здоровья босса: сколько осталось до каждого недуга и до того, чтобы его пошатнуть или сбить "
            .. "с ног." },
        { row = "hidden_augments",
          en = "Toggle the display of an augment's exact values by its description at the guild.",
          ru = "Показывает, что на самом деле даёт выбранный усилитель в гильдии." },
        { row = "hidden_skills",
          en = "Toggle the display of how much Stamina the selected skill takes and what the game leaves out about it "
            .. "at the guild.",
          ru = "Показывает, сколько выносливости берёт выбранный навык и чего игра о нём не говорит." },
        { row = "hidden_rings",
          en = "Toggle the display of a ring's exact values under its description in the Items and Equipment menus.",
          ru = "Показывает, что на самом деле даёт выбранное кольцо." },
        { row = "hidden_gear",
          en = "Toggle the display of hidden values of weapons and armor under their description in the Items and "
            .. "Equipment menus.",
          ru = "Показывает, чего игра не говорит об оружии и броне." },
        { row = "hidden_food",
          en = "Toggle the display of how much food, potions, and extracts restore and boost, under their description "
            .. "in the Items menu.",
          ru = "Показывает, сколько восстанавливают и насколько усиливают еда, зелья и экстракты." },
        { row = "hidden_camp",
          en = "Toggle the display of a meal's exact values and duration when selecting ingredients at camp.",
          ru = "Показывает, что даёт походная еда и на сколько её хватит." },
        { row = "meal_time",
          en = "Select how the time left on a camp meal is displayed beside the status icons. The icon turns gray "
            .. "clockwise.",
          ru = "Сколько ещё действует походная еда: слева от значков состояния над вашей шкалой здоровья. Значок "
            .. "сереет по часовой стрелке." },
        { row = "toggle_key",
          en = "Change the key that shows and hides the meter. Press Confirm, then the new key.",
          ru = "Показывает и скрывает метр. Чтобы сменить клавишу, подтвердите и нажмите новую." },
        { row = "journal_key",
          en = "Change the key that opens and closes the fight journal. Press Confirm, then the new key.",
          ru = "Открывает и закрывает журнал боёв, если он не выключен. Чтобы сменить клавишу, подтвердите и нажмите "
            .. "новую." },
        { row = "settings_key",
          en = "Change the key that opens and closes the settings. Press Confirm, then the new key.",
          ru = "Открывает и закрывает настройки. Чтобы сменить клавишу, подтвердите и нажмите новую." },
        { row = "pad_open",
          en = "L1 and R3 together open the journal and close this screen. (LB and RS on an Xbox controller.)",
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
          en = "This will restore all settings to their defaults, including keys and the meter's position. The "
            .. "language and the fight journal will not change. Proceed?",
          ru = "Сбросить все настройки? Клавиши и место метра вернутся к настройкам по умолчанию. Язык и журнал боёв "
            .. "останутся как есть." },
        dialog_start_over = {
          en = "Start “Whole Session” over? It will hold only new fights. The earlier ones stay in the list.",
          ru = "Начать «Всю сессию» заново? В ней будут только новые бои. Прежние останутся в списке." },
    },
}
