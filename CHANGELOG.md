# Hidden Numbers - Changelog

## Unreleased

- The game itself now draws the mod: its own font, frames, crests and bars, for the meter, the journal, the settings
  window and every number over the scene. The look before is one setting away: "Look" under "General" in the settings
  (F8), set to "Old". If the game's look cannot start, for example after a game update, the mod goes back to the old one
  by itself.
- In the game's look the numbers stay in place while they change: totals, damage per second and percent stand in
  columns, and the last two are updated twice a second (totals and bars at once). The titles of the meter's blocks are
  orange for damage to enemies, light purple for damage to the party and green for healing.
- In the game's look the health numbers are as large as the game's own button hints: yours, those over enemies and the
  boss's. Your health and stamina are as see-through as the hints, too. "Health Number Size" still makes them
  larger or smaller; yours stop growing where they would reach the subtitles.
- Your own health and stamina numbers can do without the part in brackets. "Your Health and Stamina" under "On-Screen
  Numbers" is a choice now: Off, "1 240 / 1 500", or "1 240 / 1 500 (1 800)" with the full maximum in brackets while a
  part of it is lost, as they were. The one you have set stays.
- In the game's look a damage number stays where the hit landed instead of rising. "Damage Numbers" under "On-Screen
  Numbers" is a choice of Colored, the number in the attacker's colour, Underlined, a white number with a line of that
  colour under it, or Off. The one you have set stays: Colored used to be called Rise, Underlined Plates. A hit with a
  bonus for the enemy's state has a gold diamond before it instead of the "!" after it, a weak-point hit a white one.
- The journal (F7) is redrawn, with four tabs instead of seven: Summary, Enemies, Skills and Defense. Each is one page
  in a window that keeps its size; nothing has pages to turn any more.
  - Summary has the highlights of the fight: the strongest hit, the skill with the most damage, the most damage taken,
    and what armor absorbed.
  - Enemies shows one bar of an enemy's health, split by who took it, and the signs of the fight: where to hit it, what
    works on it and what does not. Fights saved before do not have the signs.
  - Defense brings damage taken and healing together for each party member. Damage to party, Healing, Chart and Record
    are gone as tabs.
  - Most large enemies have a picture, taken from the game's pawn badges; the others have none.
- The summary after a fight has everything in columns, and its lines are no longer cut short: an enemy's name, its full
  health and what became of it: the time it was killed at, the health a single living one had left ("alive, 21 982 HP"),
  or for several of a kind how many were killed ("20 of 23"). The header says which of the kept fights it is
  ("Fight 1 of 28").
- The journal has new keys: Left and Right for the tabs, Up and Down to choose in the list, PgUp and PgDn for a newer or
  an older fight. Home and End do nothing there any more. The window shows the keys as the game draws them.
- The journal has a page for the whole session: PgUp from the newest fight (L2 on a gamepad). It counts every fight
  since you started the game and shows for the party and each member the time in a fight, the damage per second, also
  apart for the fights with bosses and the others, the share and the total damage; below are the bosses and the
  highlights. Skills and Defense add up the session too. It starts over when you leave the game, or when you press R
  (Square on a gamepad) twice on that page. To compare two setups with it, fight similar enemies with both: the damage
  per second depends on the enemy.
- The journal keeps the last 100 fights. The setting "Fights kept" is gone.
- "Show Meter" under "Damage Meter" says when the meter comes up by itself: in a fight and after it with the summary,
  only in a fight, only after a fight, or only by its key. Set to "During Fights" it hides as the fight ends, and F6
  shows the summary. If you had "Meter opens in a fight" off, it is set to "By Key Only" after the update, and nothing
  changes: the window shows only when you press F6.
- While the journal or the settings window is open the game is paused and its HUD is hidden. Close the window and the
  game goes on.
- The journal and the settings work with a gamepad. L1 + R3 (LB + RS on an Xbox one) opens and closes the journal;
  "Journal on Controller" under "Key Bindings" switches that off. In the journal L1 and R1 turn the tabs, L2 and R2 the
  fights, the D-pad chooses, Circle closes and Triangle opens the settings. The signs in the windows are the gamepad's
  after you press a button on it, the keyboard's after a key.
- The two windows fade in and out.
- Time spent in a pause no longer counts into a fight, so the damage per second does not drop after one. Nor does it cut
  short the healing of a mage's area any more.
- The settings window (F8) works like the game's own Options now: seven pages at the left, the settings of the chosen
  one beside them, and once you go into a page, a few words at the right on what the chosen setting does. Enter goes in,
  Backspace goes back; PgUp and PgDn do nothing there any more. The window opens in the middle of the screen, wherever
  the meter is. Opened from the journal, it leads back there.
- The settings are put together by what you see on the screen, and their names say what they change, in the game's own
  words where it has them. The words on the chosen setting also say what its value gives, for example which health
  numbers you get. Everything you have set is kept. Where to find what has a new name:
  - General: "Overall Size" was "Size", "Debug Log" was "Debug", and "Fight Journal" (Off, Until You Quit, Saved to
    Disk) is "Keep a journal" and "Save between sessions" in one.
  - Damage Meter: "Show Meter" was "Meter opens in a fight", "Bar Thickness" was "Bars", "Dark Backdrop" is "Halo" and
    "Background" in one, and "Move Meter" stands for "Position X" and "Position Y".
  - Meter Sections: this was "What to show". "Damage Dealt" was "Dealt", "Damage Taken" was "Taken".
  - On-Screen Numbers: "Damage Numbers" is "Show" and "Style" of the damage numbers in one, "Boss Health" was "At the
    boss", "Enemy Health" was "Over enemies".
  - Enemy Weaknesses: "Table of Nearby Enemies" was the enemy plate's "Show", "Debilitation Buildup" was "Status
    buildup".
- "Move Meter": the settings step aside, and you move the meter over the paused game with the arrows, the D-pad or the
  mouse. Without a fight you see an example of it. Enter keeps the place, Backspace puts the meter back.
- "Reset Settings" under "General": press it twice, and every setting, the keys and the meter's place are as in a new
  install. The language, the fight journal and its fights stay.
- The meter no longer has a dark panel to choose, and its setting "Style" is gone. If you had the panel, the soft dark
  backdrop behind the text is on after the update; "Dark Backdrop" under "Damage Meter" switches it off.
- The summary's "Armor" is called "Absorbed", with two lines: "Enemies", what their armor took off your hits, and
  "Party", what yours took off theirs. In a character's details they are "Absorbed by enemies" and "Absorbed by armor".
- In the game's own menus F7 and F8 no longer open anything, and an open journal or settings window is hidden until
  you are back in the game. Nor do they open anything while you choose the meat at a campfire.
- The meter's header names the biggest enemy that is still alive. It used to stay on a dead boss while the rest of the
  fight went on.
- A cleaner fight. By default a boss now has one row of signs under its health bar. A white diamond with "Head ×1.5"
  says where to hit it and how many times more a melee hit does there than on the body. A green sword is an element that
  works best on it, a red sword one that works worst; the sign beside the sword is the element. At the right end is the
  status in effect or closest to setting off (from 30 % on). The enemy plate and the status buildup rows are no longer
  shown by default: set "Hints" under "Enemy Weaknesses" to "Full" to get them back. This also applies if you update
  from an earlier version.
- New settings under "Enemy Weaknesses": "Hints" (Short, Full, Off) and a switch for each part of the row ("Weak Spot
  and Weaknesses", "Resistances", "Debilitation"). "Hint Size" sets the row and the enemy plate.
- Debilitations are called what the game calls them, everywhere: Caught Fire, Torched, Tarred, Blighted, Unconscious,
  Ice-Bound and so on. The status buildup and the enemy plate had words of the mod's own for them.
- "Shadow" and "Outline" are listed only when REFramework draws the mod: the game's own text does not use them.
- "Bar Thickness" under "Damage Meter" is now a percent in the game's look (50 to 300 %, 100 % to start with). The
  thickness in pixels you may have set before counts only when REFramework draws.
- The size of everything the mod draws now goes with the screen, so that 100 % looks the same at 720p, 1080p, 1440p and
  4K; until now the text was small at 1440p and tiny at 4K. The size you have set is converted once, the next time you
  load into the world: nothing gets larger or smaller for you, only the number in the settings changes (for example, 145
  % at 1440p becomes 110 %). The exceptions are sizes outside of what the setting now holds, 50 to 200 %: a very large
  one on a screen smaller than 1080p (at 720p more than 130 %) becomes 200 % and is smaller than it was, a small one at
  4K (less than 100 %) or 1440p (less than 65 %) becomes 50 % and is larger.
- Black bars around the game's picture no longer put the mod out of place, for example at 2560x1440 in borderless mode
  on an ultrawide screen: the numbers are at their health bars, everything has its right shape, and the meter stays in
  the picture. The place you gave the meter now counts from the picture's edge, not from the screen's. When REFramework
  draws the mod, you can also put the meter on the black bars, out of the way.
- A new install on a screen smaller than 1080p starts with a larger "Overall Size" (150 % at 720p), so that the text is
  as large there as at 1080p.
- If the place you gave the meter is off the screen, for example after a switch to a smaller resolution, the meter is
  now shown at the edge. The place is kept: back on the larger screen the meter is where it was.
- Saved fights take much less room in `history.json`: it holds the last 100 now, fewer only if many of them had dozens of
  enemies. It used to hold about 25. A file from before shrinks with the next fight.
- A slam or a part breaking off an enemy that burns, is poisoned or frozen goes to whoever hit it last, as it should,
  and no longer to whoever set the status.
- A burning enemy that only touches a pawn no longer starts a fight of 0:00.
- A pawn who leaves the party in the middle of a fight stays in that fight's party with all she did. Once she was hit
  again she used to turn into an ally, and her damage left the party's total.
- An enemy that burned to death just after the battle is not told as killed later than the fight was long.
- Townsfolk who fight on your side are all among the allies now. The game gives some of them only 10 health, and the
  mod took those for critters: their damage was nowhere.
- "Absorbed by armor" (it was "Armor absorbed") no longer shows "≈ 0" with a large percentage for a character whose
  hits all ended at 0 for another reason, such as Blood Pact.
- Hiding the meter with F6 or × during battle music now lasts: it used to come back when the music ended without a hit.
- An enemy of two bodies (the Evil Eye) is one enemy on the enemy plate.
- "Victory" now means that the biggest enemy of the fight was killed. A boss that left alive used to count as one, and a
  kill the game did not mark as a won battle did not. Hunting deer or oxen is not a victory. Fights saved before get
  the right title too.
- A fight that started with a hit and was cut short by a load or a return to the title ends at its last hit.
- The hidden stats of augments and rings are a part of the game's own block now. There is no panel with sentences any
  more, but a few short rows in the game's lines and letters, a name and a number, as it has them for a weapon. A share
  of a base stat is shown as what it comes to for the character on the screen: "Defense now +159", and under it how much
  less damage that is. The whole sentences are in RINGS.md. In the old look the same rows are in a small panel, and
  "Panel size" is for that look only.
- Hidden stats: weapons and armor have them too, where the game's card leaves a number out: how much more a weapon does
  to the enemies it is made against, how much it adds to the unconscious buildup, what the Dragon's Dogma adds with each
  hit, how much less armor lets through in the Lost Rites. Up to three rows under the card, on the item and equipment
  screens.
- Hidden stats: food, potions and extracts have them too: how much health or stamina they give, how much the poison of
  rotten food takes and for how long, what an extract or a drink boosts and for how long. Food that turns into something
  else says how long the very piece you look at has left ("Becomes Ripened Apple in 2 days 5 h").
- Hidden stats: the rows are worded anew, with the game's own names for debilitations and resistances. A Wicked ring
  says how many wins are left until it turns into the next one, and the Rings of Exorcism, Dragonsbane and Demonsbane
  list all the enemies they work against.
- At the campfire the game's list of effects now says how much a meal gives, beside the game's pluses, and how long it
  lasts. With an Orienteer in the party these are the stronger numbers.
- After the campfire you see how much longer the meal works, to the left of the signs over your health bar: the picture
  of the meat, on a dark disc with a thin light rim, turns grey as the time runs out, and beside it are the minutes
  left. "Food Buff Timer" under "Hidden Stats" leaves only the icon, only the number, or nothing.
- The hidden stats have a switch for each part instead of one for all: Augments, Rings, Weapons and Armor, Food and
  Potions, Camp Meal. If you had them off, all five are off.
- Hidden stats: the lines that were guesses were settled by reading the game's code, and none of them is marked any
  more.
  Several were wrong. The Ring of Reassurance gives a pawn +50 % of all its defense, not +50 points; the Ring of
  Requital and the Ring of Preservation also count weapon and armor, not only the base stat. The Ring of Contingency
  leaves you 1 health and 5 seconds when nothing hits you, not 5 health. The Ring of Imperception does not hide you:
  at 30 % health or less an enemy's hit deals no damage, and for 5 seconds after it enemies can't hurt you. The Ring
  of Benevolence heals 3 % a second whenever you are at a quarter of your health or less. The Ring of Gallantry works
  against every hit from the front, not only ranged ones. Prolificity is +1 percentage point of loot chance, not
  +20 %. The rings of Levity, Derision, Master and Myrmidon and the augment Detection have numbers now. RINGS.md
  lists them all.
- Hidden stats: for a Warfarer, the Rings of Plunderage and Rejuvenescence now show the numbers of the weapon in hand,
  as the game counts them. They used to show those of bare hands.
- Hidden stats: how much less damage a defense bonus means is exact now, without "up to". It is worked out by the game's
  own damage formula from the defense of the character shown, and it is the same against every enemy.
- Fixed a way the mod could crash the game with REFramework builds from before 21 November 2026.
- Debug Log: errors that keep happening are written to `debug.log` even if they began before it was switched on, and
  nothing is lost when it is the first setting you ever change.
- The first error of each part of the mod that fails is now in REFramework's log too (`re2_framework_log.txt` in the
  game folder), without "Debug Log". If the settings window does not open, that file is enough to report the bug.

## 1.0.2

Released 2026-11-30.

- New setting "Meter opens in a fight" under "What to show", on by default. Off, a new fight no longer brings the
  meter back: F6 shows it until the next fight, and the data are collected either way.
- The enemy plate's "you:" line now shows your weapon's enchant, such as "Fire (enchant)", before your first hit.
  The mod could not read it from the game, so it only appeared once a hit carried it.
- Your health and stamina numbers no longer show on the black screen when you wake up after a rest: they stay
  hidden while the screen is black or fading and come back with the game's bars.
- A fight that started with a hit, and that the game never treated as a battle, no longer counts the 10 seconds the
  mod waits after the last hit: five hits over 4 seconds now make a fight of 0:04, not 0:14, and its DPS is right.
- With "Save between sessions" on, a `history.json` that can't be read (for example, the game closed while writing
  it) is kept as `history.unreadable.json` instead of being written over by the next fight.
- A hit the game reports in two parts is no longer lost when the damage of the second part can't be read.

## 1.0.1

Released 2026-11-08.

- Blind now has a ? after it on the enemy plate, in the journal and under a boss's bar: the game keeps a Blind flag
  for each enemy, but nothing found in the game builds it up yet.
- The enemy's health at the top of the meter now matches the number by the boss's bar (or over the enemy's head)
  frame for frame. It used to lag a hit or more behind. The fight summary and the journal show the health that
  number last showed.
- Hidden stats: on the item screen, a ring in a pawn's bag is now counted for that pawn (its base stats, defense,
  vocation and whether it has the ring on) instead of for you; a ring in the storage chest is counted for the
  character selected on the left.
- Hidden stats: the rings that only work without pawns no longer give a pawn the status-screen hint when that pawn's
  stats can't be read.
- Hidden stats: the line under a defense total now reads "up to -10% physical damage taken" instead of "≈ -10%
  physical damage taken": the number is the most the extra defense can cut, and its ≈ looked like the legend's "not
  confirmed by other mods". Mettle, Apotropaism and the defense rings no longer end with the grey legend line. Below
  1%, the percent on the defense total and on the damage line under it now has one decimal: Ring of Assurance's +10
  shows, for example, "(+0.6%)" and "up to -0.6% physical damage taken" instead of a rounded 0% or 1%.
- Fewer "Internal game exception ... get_DrawSelf" lines in REFramework's log: the mod now checks whether a closed
  menu or a vanished health bar is still there before it reads it.

## 1.0.0

Released 2026-11-07. The first public release.

- Damage meter and journal: a window over the game with the damage your party deals and takes and the healing, for
  each character and per second, and a summary when the fight is over. The fight journal (F7) goes into a finished
  fight: what each enemy is weak to and resists, the multiplier the game applied to each damage type, every skill's
  hits and damage, a chart and the record of the hits. Damage numbers show where your party's hits land. The last
  fights are kept, and can be saved between sessions.
- Health numbers: an enemy's health over its health bar, a boss's beside the boss bar, and your own health and
  stamina by your bars.
- Weaknesses and buildup: in a fight, a small plate says what the enemies near you are weak to and shrug off, and
  what your current attack does to them. Under a boss's health bar, how close it is to a stagger and a knock-down and
  how far each debilitation has built up.
- Hidden stats of augments and rings: on the vocation guild's augments screen, the item screen and the equipment
  screen, what the augment or ring under the cursor gives, in the game's own numbers. A share of a base stat also
  shows what it comes to for that character, and a defense line shows the total before and after. A line that is not
  settled is marked ≈ (not confirmed by other mods) or ? (a guess).
- Settings window (F8): each part can be switched off and sized, the meter's blocks one by one. F6 hides the meter
  window. English and Russian.
- Read-only: the mod changes nothing in the game and does not touch your saves.
