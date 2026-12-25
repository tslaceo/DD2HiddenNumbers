# Hidden Numbers - Damage Meter, Boss and Enemy HP, Weaknesses, Augment Stats

Shows the numbers Dragon's Dogma 2 keeps to itself: enemy HP, what each enemy is weak to, boss stagger and
debilitation buildup, a damage meter for your party, and what augments, rings, weapons, armor and food really give. It
does not touch damage, healing or your saves.

A REFramework Lua mod. It watches what the game reports and reads the game's own tables. To draw itself, it adds a
screen of its own to the game's interface. It does one thing to the game itself: while the journal or the settings
window is open, the game is paused and its HUD is hidden. The amounts of damage, healing and health are the game's own
numbers for every hit and heal, and so are the multipliers the game applied to your hits. Who gets the credit for a
heal area, an item or a status condition is the mod's own attribution, and the health that armor absorbed is a
recalculation.

## What it shows

### Damage meter and journal

- During a fight, a window over the game with three blocks: Damage to enemies (total, per second, and a bar for
  everyone who hit an enemy: damage, per second, share), Damage to party (who hurt whom: "Goblin ×4 → Guts"; the same
  enemies are added up) and Healing (total, per second, a bar for everyone who healed). The header shows the biggest
  enemy that is still alive with its health ("31 200 / 80 000") and the fight timer.
- After a fight the window turns into a summary: the enemies with their full health and what became of them (when in
  the fight a single one was killed or how much health it had left, how many of a kind were killed, or that they are
  alive); how much each character dealt and healed, with healing by items counted for whoever used the item; and under
  "Absorbed" what the enemies' armor took off your hits and your party's off theirs: the health it saved ("≈ 1 032")
  and its share of the damage. The summary stays until you hide it, or until it hides itself (see Settings).
- Character details. With REFramework's menu open, click a character in the window: a table of its skills, normal
  attacks (one row) and status damage (burning, poison, shock, frost) with hits, total, max, share and perfect-timing
  hits, then the full damage with overkill, what the enemies absorbed of it, what the character's own armor absorbed
  and what the shield blocked.
- The fight journal (F7): a large window with four tabs about a finished fight: the summary with its highlights, every
  enemy with where to hit it and who took how much of its health with which skill, the skills of the whole party, and
  what each of you took and was healed by. See "The journal" below.
- Damage numbers where a hit lands on an enemy: the damage the meter counts for it, shown there for a second and a
  half. Quick hits of one attacker's skill add up into one number. "Damage Numbers" in the settings is a choice of
  Colored (the default), the number in the attacker's colour, Underlined, a white number with a line of that colour
  under it, or Off. A hit is marked when the game adds a bonus for the enemy's state (a downed enemy, for example):
  bigger, with a gold diamond before it. Buffs such as the Trickster's incense or a jump attack are not marked. A
  weak-point hit has a small white diamond. "Damage Number Size" sets their size (50 to 300 %). With the old look
  (Look: Old) Colored numbers rise and fade within a second and Underlined ones are on small plates of the attacker's
  colour; there a marked hit has a "!" after it, or a gold border on its plate, instead of the gold diamond, and the
  diamond of a weak-point hit has the colour of its number.
- History. The last 100 fights can be paged with the arrows in the summary's header and in the journal. If you want,
  they are kept in a file and are still there after a restart of the game.
- The whole session. A page of the journal adds up every fight since you started the game: who did how much a second,
  against bosses and against the rest.

How a fight is counted:

- A fight starts with the game's own battle mode, the one the battle music follows, and ends 3 seconds after the
  game's battle ends. If the battle comes back within those 3 seconds, or your party hits an enemy of that fight, the
  fight goes on; a hit on another enemy starts a new fight. When an enemy the last fight left alive comes back within
  30 seconds with the health it had left, and is hit, that fight goes on too, and the time between is not counted. A
  fight also starts at the first blow between your party and an enemy, so an ambush counts from the first blow. Hits
  between enemies and other people do not start a fight.
- Only enemies that fought your party are counted. An enemy joins a fight when your party hits it or it hits your
  party. From then on what allies (people on your side who are not in your party, such as a guard) do to it counts
  too, and they are shown as grey rows. A guard's own fight with a monster your party never touches is not counted.

### Health numbers

- Over enemies: above the game's health bar over an enemy's head, "12 340 / 18 000 · 69%". At a boss: to the right of
  the boss's health bar at the top of the screen. `enemy_hp_numbers` and `boss_hp_numbers` pick what each shows or
  switch it off, and `enemy_hp_size` sets the size of both (50 to 300 %). At 100 % they are as large as the game's own
  button hints; in the old look those over enemies are a little smaller than the boss's.
- Your own health and stamina: above the right end of your health bar at the bottom of the screen (where the whole
  bar ends, so the numbers stay put while it empties), your health and its max ("3 031 / 3 031"); while damage has cut
  the max, the full max follows in brackets ("3 031 / 3 031 (3 100)"). The same for your stamina under the right end
  of its bar ("1 202 / 1 300"). Only yours, not your pawns', and only while the game shows its own bars. They are
  hidden while the screen is black or fading (when you wake up after sleeping, for one) and fade in with the bars.
  In the game's look they are as large and as see-through as the game's button hints. `player_numbers` leaves out the
  part in brackets or switches them off; `enemy_hp_size` sets their size. In the game's look they stop growing where
  they would reach the subtitles: at about 150 % with "Overall Size" at 100 %, sooner with a larger one (at about 100 %
  with it at 150 %). They are smaller while the game's row of signs over your health bar is so long that it would reach
  them, and beside a very long one without the part in brackets.

### Weaknesses and buildup

By default a boss fight shows one row of signs under the boss's health bar. From the left:

- where to hit it: a white diamond (the one a weak-point hit has in the damage numbers), a word and a number. "Head
  ×1.5" means that a melee hit on its head does one and a half times the damage of the same hit on its body. The word is
  Head, Heart (the open heart of a dragon) or Weak spot: the game marks such a part but has no name for it, so the mod
  cannot tell you where it is. If slash and blunt differ, the number is the smaller one. With several such parts under
  one word, the number is the smallest of them. A boss without a part worth at least ×1.2 has none of this;
- green swords: the elements that work best on it, at most two. Red swords: the elements that work worst, at most two.
  Fire, ice, lightning and holy are compared with each other, on its body and on that weak part: against a boss that
  takes all four alike there are no swords;
- Slash, Blunt or Ranged in green or red, only when that weapon type does far more or far less than the other two;
- on the right, one status with a small bar: the one in effect on the boss (the bar drains until it is over), or else
  the one closest to setting off (the bar fills up), from 30 % on: one that has only begun to build is not shown. A
  status that lasts less than a second in all, such as Shock, is left out.

The signs are the game's own: a sword with the element beside it in the element's own colour. A status the game has no
sign for (Tarred, Blind...) is written as a word, and with the old look (Look: Old) the swords are words
too. When the bar is too narrow for the whole row, the second swords of each colour go first, then the weapon types,
then the red ones; the weak part goes last. A status that comes or goes does not change the rest of the row. The row
shows only with the boss's health bar, so ordinary enemies have none, and a boss whose table the mod could not read
shows only its status. `signs_weak` switches off the weak part and what is green, `signs_resist` what is red and
`signs_status` the status; `enemy_plate_size` sets the size.

For the whole tables, set "Hints" under "Enemy Weaknesses" (F8) to Full (`enemy_info`). In place of the row you then
get two parts:

- The table of nearby enemies, the enemy plate. In a fight, a small plate left of the boss's health bar, or at the top
  of the screen without a boss, tells what the enemies near you are weak to and shrug off. It is a table with a column
  per damage type (slash, blunt, ranged, fire, ice, lightning, holy, magic) and a row per kind of enemy with how many
  there are ("Goblin ×5") and what each type does to its body in the game's table in use ("0.8", "1.0"). A row for its
  weak spot and one for its head follow when they take clearly more or less than the body ("·" where the part takes what
  the body takes). The best value of each row is underlined; "no data" stands across a row whose table could not be
  read. Below the table: the status conditions that do not work on each kind (under a boss, on the boss; Blind is marked
  ?, see "Help check the hidden stats"), then a "you:" line with what you hit with now and what it gets there (your hits
  of the last 10 seconds, or before your first hit your weapon and its enchant). A table too wide for its place is drawn
  with a smaller font, so the plate stays clear of the boss's bar. It shows while a fight is open or an enemy's health
  bar is drawn, and for 3 seconds after. `enemy_plate` switches it off, `enemy_plate_size` sets its size (50 to 300 %).
- Debilitation buildup at the boss. Under the boss's health bar, first how far the boss is from a stagger and from a
  knock-down (Stagger "41 841 / 65 000", Knock down), then a row for each status building on it (Blighted, Caught Fire,
  Unconscious...; not an enemy's own elemental aura, nor a status it is immune to): its name, the one the game uses, how
  far it is ("1 800 / 5 000") and about how many more hits set it off ("≈ 7 hits", from its last rises), over a thin bar
  in its colour as wide as the boss's bar. Once a status sets off, its row shows how long it still lasts ("8 s left") on
  a bar that drains. Each trigger makes the boss resist that status more, and its row then says how much ("resistance
  20%", then 50% and 80%); the hits estimate starts anew. A row goes when it is back to 0 (the boss staggered, the
  status worn off or over). `buildup_bars` switches them off; `enemy_hp_size` sets their size.

"Hints" set to Off hides all of these: the row of signs, the enemy plate and the buildup. The meter, the damage
numbers and the health numbers stay; they have settings of their own.

### Hidden stats of augments, rings, weapons, armor and food

On the vocation guild's augments screen, the item screen and the equipment screen, the game's description of an augment
or a ring has a few more rows: what it gives, in the game's own numbers ("Max Health +200"). So has the card of a weapon
or a piece of armor that leaves a number out, and the card of food, a potion or an extract. At the campfire the game's
list of effects says how much a meal gives and how long it lasts. See "Hidden stats" below. Each part has a switch of
its own in the settings.

### Everywhere

- While the game is paused in a menu (the pause menu, the map...), the window, the health numbers, the signs at the
  boss, the status buildup, your health and stamina numbers, the enemy plate and the damage numbers are hidden until it
  closes. So are an open journal and settings window: they come back with the game, and F7 and F8 open nothing until
  then. Nor do they, or L1 + R3, while you choose the meat at a campfire.
- While the journal or the settings window is open the mod pauses the game and hides its HUD, so you can read in the
  middle of a fight; close the window and the game goes on. The numbers in the world are hidden meanwhile too. On the
  title screen and while the game loads the windows open without a pause, and a window open then has none until you
  close it.
- A pause, the game's or the mod's, is no part of a fight: its time and the damage per second stand still.
- Each part has a switch and a size in the settings window (F8). F6 hides the meter window (a new fight brings it
  back, unless you set it not to show in fights), and each block of it during a fight and of the summary has its own
  switch: a block that is off is not built or drawn, and the data are still collected for the journal.
- English and Russian, following the game's language by default.

## Requirements

- Dragon's Dogma 2 on PC (tested on `DD2.exe` 4.2.0.0).
- [REFramework](https://www.nexusmods.com/dragonsdogma2/mods/8) from its Nexus page. Tested on build 01422, the one on
  that page, and on nightly 01433; you do not need a nightly. Nothing else is needed.

## Install

1. Install REFramework in the game folder (the one that contains `DD2.exe`).
2. Extract the release archive (`HiddenNumbers-<version>.zip`) into the game folder. The mod's script files are named
   DD2DamageMeter, the name it had while it was being made: you get `reframework\autorun\DD2DamageMeter.lua` and the
   folder `reframework\autorun\DD2DamageMeter\`, which also holds this README and the LICENSE. The archive puts nothing
   else into the game folder.
3. Start the game. Your settings are saved to `reframework\data\DD2DamageMeter\settings.json` (see Settings).

Uninstall: delete `reframework\autorun\DD2DamageMeter.lua` and the folder `reframework\autorun\DD2DamageMeter\`
(the README and LICENSE are in it) and, if you want your settings (and `history.json`) gone too, the folder
`reframework\data\DD2DamageMeter\`.

## Compatibility

The mod has not been tested together with Better Better Item Description or Clear Effect Descriptions.

- Better Better Item Description adds text to augment descriptions. At the guild the mod finds the augment under the
  cursor by its description, so with that mod the numbers may not show on the guild's augments screen. The item and
  equipment screens find a ring by its id and are not affected.
- Clear Effect Descriptions changes the game's text files. It has not been tested with this mod either.

## Keys and mouse

| Key | What it does |
|---|---|
| F6 | Show / hide the window; a new fight brings it back, if "Show Meter" is set so (the key can be changed, see Settings) |
| F7 | Open / close the fight journal (the key can be changed, see Settings); its own keys are under "The journal" |
| F8 | Open / close the settings window (the key can be changed in it); its own keys are under "Settings" |
| L1 + R3 (LB + RS) on a gamepad | Open the fight journal, close the journal or the settings window (see "Journal on Controller" under Settings) |
| Insert | REFramework's own menu; while it is open the mod's windows take the mouse |

The window does not take the mouse or the keyboard while you play. Only while REFramework's menu is open (Insert)
does the window react to the mouse:

- click a character's name or bar: that character's details; the ‹ at the top left goes back;
- the arrows ‹ › in the summary's header page through the last fights (they show once there are two);
- the × at the top right hides the window (F6 shows it again; a new fight brings it back by itself, if
  "Show Meter" is set so);
- drag the window to move it; the place is saved. Without the mouse: "Move Meter" in the settings.

## The journal

F7 opens a large window in the middle of the screen on the fight the summary shows, and F7 closes it again. It has one
size for all its tabs, and at any "Overall Size" it is no larger than the screen. While it is open the fight window and
the summary are not drawn; they come back when it closes. A fight that starts or ends while it is open does not close
it: the journal stays on the fight it shows, or, if it showed the newest fight, goes on to the one just finished. It
shows finished fights only; with no finished fight yet it says "No fights yet". Open it right after a battle and that
battle is in it already. A fight the game never made a battle of (blows, but no battle music) comes there 10 seconds
after its last blow, and those seconds do not pass while the journal has the game paused.

At the top are the tabs, and under them the fight: how it ended, how long it took, its enemies ("Ogre, Saurian ×2") and
which of the kept fights it is ("Fight 2 of 28"). A fight is a "Victory" when its biggest enemy, the one with the most
full health, was killed; otherwise, or when loading a save or going back to the title cut it short, it is "Fight over".
Animals such as deer and oxen do not count: a hunt is a "Fight over", and beside other enemies the biggest of those
decides.

The tabs:

1. Summary - for each party member the damage dealt, its share, the damage per second, the damage taken and the
   healing done, with a bar against the best of you, and the party's totals above. Below on the left the enemies, the
   largest first: their health and when each was killed. Below on the right the highlights: the strongest hit, the
   skill with the most damage, the most damage one of you took from one kind of enemy (or from yourself: Blood Pact
   counts too), and how much the party and the enemies absorbed.
2. Enemies - on the left the fight's enemies, one row each; enemies of one kind and health share a row ("Goblin ×5"). On
   the right the chosen one:
   - when it was killed and by whom, or how much health it had left;
   - the same signs as under a boss's health bar in a fight: where to hit it, what works best on it in green and worst
     in red. Fights saved by an earlier version of the mod do not have them;
   - "No effect": the status conditions that do not work on it;
   - the multiplier the game really applied to each type of damage it took, the type with the most damage first: green
     from ×1.2 on, red at ×0.5 and less;
   - one bar: its whole health, split by who took it, each in the colour of their vocation. Grey is what others took,
     and what is dark was left. The percentages on this page are of that health. If it healed and took more damage
     than it has health, or if its health is not known, they are of the damage it took;
   - under the bar each party member with hits, damage and share, and their skills with the average and the largest hit;
     then allies, falls and the rest;
   - at the bottom what the enemy itself dealt, and to whom.
3. Skills - the skills of the whole party, or of the member you choose on the left: hits, damage, share, average and
   largest hit, with a bar against the best one.
4. Defense - for each of you, the one who took the most first: on the left what your armor absorbed, the damage taken
   and from which enemies, with what a character did to itself (Blood Pact) as a line of its own; on the right the
   healing received, by what, and with the crest of who healed.

Most large enemies have a picture, taken from the game's pawn badges; the others have none. A long list on the left
goes along with your choice; any other that does not fit ends in a line such as "5 more", with the rest added up. When
an enemy's page has room for only one skill of a party member, it shows the strongest one, without such a line.

Before the newest fight, one PgUp from it, is the page of the whole session. It adds up every fight since you started
the game, also those the journal no longer keeps, and is empty again when you leave the game. Its Summary has the
number of fights, how many of them were with a boss (an enemy the game shows its boss health bar for), and the time you
fought. For the party and for each member it shows the time in a fight, the damage per second in all of them, in those
with bosses and in those without, the share and the total damage. The damage per second is all the damage over all the
time, so a short fight weighs less than a long one. A pawn counts only the fights it was in, and its share is of the
party's damage in those; after a change of vocation a character has a second row. Below are the bosses, with the time
and the party's damage per second against each, and the highlights. Skills and Defense show the sums of the session;
Enemies is only there for a single fight.

To compare two setups, play some fights with one, start the session over with R and play with the other. The comparison
is fair only against similar enemies: the same party does more damage per second to one enemy than to another.

While the journal is open:

| Key | Gamepad | What it does |
|---|---|---|
| F7 | Circle (B) | Close the journal |
| F8 | Triangle (Y) | Open the settings |
| Left / Right | L1 / R1 (LB / RB) | The previous / next tab |
| Up / Down | D-pad up / down | Choose an enemy in Enemies, the whole party or one member in Skills |
| PgUp / PgDn | L2 / R2 (LT / RT) | A newer / an older fight; before the newest one is the whole session |
| R | Square (X) | On the page of the whole session: start it over, when you press it twice within 3 seconds. The fights in the journal stay. A fight that goes on after that counts whole |

The window shows these keys where they work, with the game's own signs: the gamepad's after you press a button on it,
the keyboard's after a key. If your game confirms with Circle, Cross closes. With REFramework's menu open (Insert) the
journal also takes the mouse: click a tab, a row of the list on the left, or a key's sign to do what the key does.
Without the menu the mouse goes to the game.

## Hidden stats

The game says what an augment or a ring raises, but not by how much. On the vocation guild's augments screen, the
item screen and the equipment screen, the mod adds the numbers for the one under the cursor: a few short rows, a name
at the left and a number at the right, as the game has them for a weapon. "Max Health +200". "Defense +50", and under
it "Physical Damage Taken -3%". The mod only shows the numbers; which rings and augments to use is up to you. One of the
Wicked rings also says how many wins are left until it turns into the next one ("Wins to Upgrade 57 of 100 left").

A weapon or a piece of armor gets up to three rows too, if its card leaves a number out: "Damage to Dragons +150%",
"Unconscious Buildup +150", "Strength per Hit +21 (max +420)". The abilities of appraised pieces are not covered.

Food, potions and extracts say how much health or stamina they give, how much the poison of rotten food takes and for
how long at most, and what an extract or a drink boosts and for how long ("Strength and Magick Attack +20%, 5 min").
The numbers are the thing's own, without what a ring or an augment adds to healing. Food that turns says into what, and
how long the very piece under the cursor has left, in days and hours of the game ("Becomes Ripened Apple in 2 days
5 h"). When the pieces of a stack do not turn together, it says how many are first ("1 of 5 becomes Rotten Apple in
5 h"). In the storage chest food does not age, and there the rows say so.

At the campfire, where you choose the meat, the numbers of the meal stand at the right end of the game's own rows,
beside its pluses: "+15%", "use -15%" for stamina, "loss gauge -15%" for the max health a hit takes. How long the meal lasts
is in the empty row under them. With an Orienteer among your pawns they are the stronger numbers the meal then gives;
the game's pluses stay the same.

While your meal works, the picture of the meat stands to the left of the game's signs over your health bar, as large as
they are, on a dark disc with a thin light rim. It turns grey clockwise as the time runs out, and to the left of it are
the minutes left, in the last one the seconds. "Food Buff Timer" in the settings leaves only the icon (it still counts
the seconds of the last minute), only the number, or nothing.

The rows are one more part of the game's own block, with its lines and letters: under the last line of the thing's card
on the item and equipment screens, and at the guild a table of their own right above the header of the augments in use,
like the game's table below it. When REFramework draws the mod ("Look: Old" under General), they are in a small dark
panel in the same place instead.

Almost all the numbers come from the game's own tables while you play, so a patch that changes them changes the rows
too. A few are written into the mod as they are in game version 4.2.0.0, because the game keeps them in its code or in
a place the mod does not read: Detection's distances, Enlightenment's one extra item, the threat and the distance of the
Ring of Disfavor, the 1 damage of the Ring of Derision, the 1 health of the Ring of Contingency, the one weight class of
the Ring of Levity, the 9 debilitations of the Ring of Alleviation, how much faster a pawn is up with the Rings of
Master and Myrmidon, which enemies a weapon or the Rings of Exorcism, Dragonsbane and Demonsbane work on, which meal a
meat makes, what a piece of food turns into, and which things are counterfeits. A patch that changes one of these makes
its row wrong until the mod is updated.

What each number does comes from the developers' notes and field names in the game's data, from checks in the game and
from the game's own code, read to see what it does with the number. The readings were cross-checked against two other
mods that show these numbers: [Clear Effect Descriptions 2.0](https://www.nexusmods.com/dragonsdogma2/mods/314) by
Filipe Ramos and [Better Better Item Description](https://www.nexusmods.com/dragonsdogma2/mods/338) by xyzkljl1. Where
the code says something else than they do, the mod says what the code does. "no number found in the game" means the
effect has numbers and the mod could not read them.

Some rows depend on the character the screen shows, you or a pawn. On the item screen that is whoever's bag the thing
is in; for one in the storage chest, the character selected on the left.

- A share of a base stat is shown as what it comes to: "Defense now +159" for an augment, "Strength without Pawns +84"
  for a ring. When the mod cannot read that character's base, the row says "+45 and +30%", and the base is the number in
  brackets on the status screen. The same goes for a pawn and a ring that works only without pawns. A weapon that adds
  such a share has no row while the base is unknown.
- Defense and magick defense: how much less damage the character takes with the bonus. That is the game's own damage
  formula with this character's defense in it, and it is the same against every enemy.
- Strength and magick: how much a fixed bonus adds to all of the character's attack ("To attack now +1.8%", for a ring
  "+30 (+1.8% attack)"). With two weapons of different attack, such as a sword and a shield, this is left out.
- Rotten food: how much health its poison takes a second.
- A ring whose numbers depend on the vocation is read for that character's vocation; for a Warfarer the game goes by the
  weapon in hand, and so do the rows.

## Help check the hidden stats

Every number is settled now, the last ones by reading the game's code. Reading is not the same as trying: only a few
were also checked in the game.
If you see a ring, an augment, a weapon, a piece of armor, food or a meal do something else than its rows say, tell me.

[RINGS.md](https://github.com/tslaceo/DD2HiddenNumbers/blob/main/RINGS.md) lists every ring and augment and
the weapons, armor and food that get rows, with what each does in whole sentences, the camp meals, and the details the
short rows leave out.

Checked in the game so far: the Ring of Quickening (its row says +10%, and timed with and without it, stamina
refilled about 12 % faster: a percentage on the refill speed, not 10 a second), the Ring of Reversal's drain (120
health a second in battle) and the Ring of Enervation's return (20 % of a weapon skill's stamina cost, about a second
after the skill). The poison of rotten food was timed by the clock: a hit every 3 seconds. Fortuity's chances of extra
gold and meat, the steps of the rings of Brawn and Proximity, the Ring of Disfavor's threat and Detection's distances
were read in the running game.

A row that changes your own numbers takes a minute to check:

1. Turn on "Debug Log" in the settings window (F8, under General).
2. Change one augment at a vocation guild, or one ring on the equipment screen.
3. Go back to the game for a couple of seconds.
4. Zip `reframework\data\DD2DamageMeter\collect.jsonl` (GitHub does not take a .jsonl file as it is) and attach the
   zip to a [Hidden stats check](https://github.com/tslaceo/DD2HiddenNumbers/issues/new?template=hidden_stats_check.yml)
   on GitHub, or post a link to it in the Bugs tab of the mod's Nexus page. Its `stat_check` lines are enough.

You do not need to open the status screen. While that log is on and the game is not paused, the mod notes your numbers
every two seconds: strength, defense, magick, magick defense, knockdown power and knockdown resistance with every part
the game keeps of them (the number in brackets and what is added to it), max health, stamina and carry weight, and
your gear's resistances. When your augments or equipment change and your numbers change with them, it writes one
`stat_check` line with what came in, what went out and every number that changed. Change one thing at a time: two
changes in one visit to a menu end up in one line. A level up or a meal changes your numbers but not your equipment,
so it writes nothing.

Other rows change nothing the status screen shows and need a fight or a stopwatch. If you try one of these, tell me
what you saw:

- The Ring of Gallantry: the damage you take from hits from the front and from behind. Take the same enemy's attack
  both ways, each in a fight of its own; the journal's Defense tab says how much you took from it.
- The Ring of Derision: whether every hit of yours really deals 1.
- The Ring of Benevolence: whether your health climbs by itself below a quarter, and how fast.
- The Ring of Imperception: whether the hit that finds you below 30 % deals nothing.
- The Ring of Reversal: how much an enemy's hit heals you.

The signs at the boss and the enemy plate mark Blind with ? too, and the journal leaves it out. The game keeps a Blind
flag for each enemy, but nothing I tried builds it up: a censer, Warfarer skills, items, pawns, enemies. If you play a
Trickster and see Blind rising under a boss's bar, tell me.

## Settings

F8 opens the mod's settings window in the middle of the screen, laid out like the game's own Options, and F8 closes it.
The pages are at the left: General, Damage Meter, Meter Sections, On-Screen Numbers, Enemy Weaknesses, Hidden Stats, Key
Bindings. The settings of the chosen one are beside them. Go into a page and its settings move to the left, with a few
words at the right on what the chosen one does. A setting that has no effect as the others are set now, such as the size
of numbers that are off, is not listed. The keys at the bottom are the ones that work at the moment.

The settings window and the journal are never open together. Opened from the journal, the settings window leads back
there.
While it is open the fight window is shown even if you hid it (the fight going on, else the last fight's summary),
so each change is seen at once; it is hidden again when the settings window closes, if it was. Changes apply at
once and are saved to `reframework\data\DD2DamageMeter\settings.json` when the settings window closes (and
REFramework's menu, if it is open), or every 5 seconds while it is open; switching on "Debug Log" or "Saved to
Disk" saves them at once.

| Key | Gamepad | What it does |
|---|---|---|
| Up / Down | D-pad up / down | Choose a page or a setting |
| Enter or Right | Cross (A) or D-pad right | From the pages: into the chosen one |
| Left / Right | D-pad left / right | Change the chosen setting: a switch flips, a choice goes to the previous / next one, a number goes down / up by a step (1 for seconds and pixels, 5 % for the overall size and the backdrop, 10 % for the rest). In the table of "Meter Sections": the other column |
| Enter | Cross (A) | Flip the chosen switch, or turn the backdrop off and on again as dark as it was; "Move Meter" and "Reset Settings" do what they say; on a key, wait for the key you press next on the keyboard (Esc or Circle cancels, so does opening or closing REFramework's menu; a key another setting has is not taken) |
| Backspace | Circle (B) | Back to the pages; from the pages out of the window |
| F8 | L1 + R3 (LB + RS) | Close the window |

With REFramework's menu open (Insert) the window also takes the mouse: click a page
(once more to go into it), a setting (a switch flips, a key waits for a key; from the pages the first click only goes
in), the arrows at the value of the chosen setting, or the keys at the bottom. In REFramework's menu (Script Generated
UI -> Hidden Numbers) there are a button that opens the settings window and the settings window key's button, in case
F8 is taken.

General:

| Setting | Key in settings.json | Default | What it does |
|---|---|---|---|
| Overall Size | `scale` | `1.0` | Size of everything the mod draws, except the signs at the boss and, when the game draws, the hidden stats and the icon of the food buff timer (50 to 200 %). It goes with the screen: 100 % looks the same at 1080p, 1440p and 4K. On a screen smaller than 1080p a new install starts with more (150 % at 720p), so that the text is as large as at 1080p |
| Language | `language` | `auto` | `auto` (Auto) follows the game's language (English or Russian; any other game language gives English), or `en`, `ru` |
| Look | `renderer` | `native` | `native` (Like the game): the game itself draws the mod, with its own font and frames; `imgui` (Old): REFramework draws it, as before 2.0. It covers the whole mod, not only the meter |
| Fight Journal | `journal`, `history_file` | `true`, `false` | Until You Quit: the last 100 finished fights are kept for the summary and the journal while the game runs. Saved to Disk: also in `history.json`, so that they are still there after a restart of the game, see "Files the mod writes". Off: the journal key does nothing, and the fights do not count for the whole session. The whole session is never saved. An older settings file with the journal off and saving on goes on saving until you change this row |
| Debug Log | `debug` | `false` | Writes `debug.log` and `collect.jsonl`, see below |
| Reset Settings | | | Puts every setting back to its default, the keys and the meter's place too, when you press Enter twice within 3 seconds. The language, the fight journal and its fights stay |

`scale_by_display` in the file is not a setting: it marks that `scale` already goes with the screen, so that a size from
an older version is converted only once.

Damage Meter (more in "The look of the window" below):

| Setting | Key in settings.json | Default | What it does |
|---|---|---|---|
| Show Meter | `meter_in_fight`, `summary_after_fight` | `true`, `true` | When the window comes up by itself. During and After Fights: in a fight and, with the summary, after it. During Fights: it hides as the fight ends, and F6 shows the summary. After Fights: only the summary. By Key Only: never (the end of a fight leaves it as F6 left it). F6 shows and hides it at any time; the next fight goes by this setting again. The settings window shows it while it is open. If you hid it with F6 during a fight, no summary comes up after that one. The data are collected either way |
| Hide Summary After | `summary_autohide` | `0` (Never) | The summary hides itself this many seconds after it appears or after you last used it (0 to 600); it waits while REFramework's menu, the journal or the settings window is open |
| Dark Backdrop | `halo`, `opacity` | `false`, `0.78` | A soft dark patch behind the text that fades out at its edges, for bright scenes: off, or how dark it is (20 to 100 %) |
| Bar Thickness | `bar_size` | `1.0` | How thick the meter's bars are in the game's look (50 to 300 %; "Overall Size" makes them thicker too). The game's bar has a least thickness, so low values may look the same |
| Bar thickness | `bar_px` | `3` | The same in the old look, in pixels (1 to 8 px) |
| Move Meter | `window_x`, `window_y` | `40`, `300` | See below. In the file: pixels from the left and the top edge of the game's picture, less than 0 on a black bar beside it (the defaults are those at 1920x1080, in proportion at other resolutions) |
| Shadow | `shadow` | `0.8` | Only in the old look: how strong the dark shadow under the text is (0 = none, up to 100 %) |
| Outline | `outline` | `true` | Only in the old look: a thin dark outline around the numbers |

"Move Meter" puts the settings window aside while the game stays paused, and you see the meter alone: the one of
the fight going on, or an example of it when there is none. Move it with the arrows or the D-pad, the longer you hold
the faster, two at once go diagonally; with REFramework's menu open before you start, also by dragging it with the
mouse. Enter (Cross) keeps the place, Backspace (Circle) or F8 puts the meter back where it was, and either way you are
back in the settings. The meter cannot leave the game's picture. Only in the old look it can also stand on the black
bars beside it, if your resolution gives you some. A place that is off the screen later, for example after you switch to
a smaller resolution, is kept, but the window is shown at the edge until you move it or go back to the larger one.

Meter Sections: a table with a row per block of the window and two columns, "During Fight" and "After Fight" (the
summary); "—" means that there is no such block then. A block or rows that are off are not built or drawn; the mod
still collects everything, and the journal shows it.

| Row | During Fight (key, default) | After Fight (key, default) | What it shows |
|---|---|---|---|
| Enemies | — | `summary_enemies`, `true` | The enemies of the fight with their health |
| Damage Dealt | `live_damage`, `true` | `summary_damage`, `true` | How much each party member dealt |
| Damage Taken | `live_taken`, `true` | — | Who hurt whom |
| Healing | `live_heal`, `true` | `summary_heal`, `true` | Who healed how much |
| Absorbed by Armor | — | `summary_armor`, `true` | How much damage armor absorbed: the enemies' and the party's |
| Allies Outside the Party | `show_allies`, `true` | `summary_allies`, `true` | Grey rows for people on your side who are not in your party, such as a guard. They are not in the totals or shares |
| Falls and Other | `live_other`, `true` | `summary_other`, `true` | The grey "Other" rows (status damage and healing with no known source) and "Falls and environment" (damage enemies did to themselves that nobody on your side caused in the 3 seconds before) |

On-Screen Numbers, described at the top of this page:

| Setting | Key in settings.json | Default | What it does |
|---|---|---|---|
| Damage Numbers | `damage_numbers`, `damage_numbers_style` | `true`, `rise` | The damage of each hit where it landed: Off, Colored (`rise`) or Underlined (`plates`) |
| Damage Number Size | `damage_numbers_size` | `1.0` | 50 to 300 % |
| Boss Health | `boss_hp_numbers` | `all` | The numbers to the right of the boss's bar, by an example of what they show: "12 340" (`current`), "12 340 / 18 000" (`current_max`), "69%" (`percent`), "12 340 · 69%" (`current_percent`), "12 340 / 18 000 · 69%" (`all`), or Off (`off`) |
| Enemy Health | `enemy_hp_numbers` | `all` | The same above the enemies' heads |
| Your Health and Stamina | `player_numbers` | `current_max_full` | The numbers at your own bars, by an example of what they show: "1 240 / 1 500" (`current_max`), "1 240 / 1 500 (1 800)" (`current_max_full`), with the full maximum in brackets while a part of it is lost, or Off (`off`). `true` and `false` from an older version count as `current_max_full` and `off` |
| Health Number Size | `enemy_hp_size` | `1.0` | The size of the three above, of the debilitation buildup and of the food buff timer's number (50 to 300 %) |

Enemy Weaknesses, what the mod tells about the enemies while you fight them (see "Weaknesses and buildup" above):

| Setting | Key in settings.json | Default | What it does |
|---|---|---|---|
| Hints | `enemy_info` | `signs` | `signs` (Short): one row under the boss's health bar; `full` (Full): the enemy plate and the debilitation buildup; `off` (Off): neither, and nothing of it is read from the game |
| Weak Spot and Weaknesses | `signs_weak` | `true` | With Short: the boss's weak part and how many times more a melee hit does there, and in green what works best on it |
| Resistances | `signs_resist` | `true` | With Short: in red, what works worst on the boss |
| Debilitation | `signs_status` | `true` | With Short: the debilitation in effect on the boss, or the one closest to setting off, from 30 % on |
| Table of Nearby Enemies | `enemy_plate` | `true` | With Full: the enemy plate |
| Debilitation Buildup | `buildup_bars` | `true` | With Full: the rows under the boss's health bar. "Health Number Size" sets their size |
| Hint Size | `enemy_plate_size` | `1.0` | Size of the row of signs and of the enemy plate (50 to 300 %) |

Hidden Stats (see "Hidden stats" above):

| Setting | Key in settings.json | Default | What it does |
|---|---|---|---|
| Augments | `hidden_augments` | `true` | The numbers of the augment under the cursor on the guild's augments screen. This one and the four below: off, nothing is read from the game for it and nothing is drawn |
| Rings | `hidden_rings` | `true` | The numbers of a ring, on the item screen and the equipment screen |
| Weapons and Armor | `hidden_gear` | `true` | What the card of a weapon or a piece of armor leaves out, on the same two screens |
| Food and Potions | `hidden_food` | `true` | The numbers of food, potions and extracts, on the item screen |
| Camp Meal | `hidden_camp` | `true` | What a meal gives and how long it lasts, where you choose the meat at a campfire |
| Food Buff Timer | `meal_time` | `both` | How much longer your camp meal works, by the signs over your health bar: `picture` (Icon), `number` (Number), `both` (Both), `off` (Off). In the old look there is no icon, only the number. "Health Number Size" sets the size of the number |
| Panel size | `hidden_stats_size` | `1.0` | Only in the old look: size of the panel's text (50 to 300 %), on top of "Overall Size" |

Key Bindings:

| Setting | Key in settings.json | Default | What it does |
|---|---|---|---|
| Show/Hide Meter | `toggle_key` | `117` (F6) | A Windows virtual-key code: choose it, press Enter, then the key you want |
| Open Journal | `journal_key` | `118` (F7) | The same. No two of the three keys can be one key (a show/hide key of F7 gives the journal F8 and the settings window F9) |
| Open Settings | `settings_key` | `119` (F8) | The same |
| Journal on Controller | `pad_open` | `l1_r3` | What opens the journal on a gamepad, and closes it and the settings window: `l1_r3` (L1 + R3, on an Xbox gamepad LB + RS) or `off` |

## The look of the window

The game itself draws the mod: the texts are in the game's own font, and the crests, frames and bars are the pictures
of its own menus and HUD, read from your game files. If that cannot start, for example after a game update, REFramework
draws the mod the way it did before 2.0 (with "Debug Log" on, `debug.log` says why). You can also choose that look
yourself: "Look" under "General" in the settings.

In the game's look a row's bar is the one the game draws by a pawn's name, in the colour of the character's vocation.
Numbers stay in place while they change: in each block of the meter the totals, the damage per second and the percent
stand in columns, the block's own total and rate over those of its rows. The per-second numbers and the percent are
updated twice a second, the totals and the bars at once. Each block has a title of its own colour: orange for damage to
enemies, light purple for damage to the party, green for healing.

The meter stands straight over the scene, without a background. For bright scenes (snow, the sky) you can turn on a
soft dark backdrop behind the text, whoever draws: "Dark Backdrop" under "Damage Meter" in the settings.

What follows describes the look REFramework draws. The window is drawn in the colours of the game's own menus and
HUD, like the game's control hints: light warm text, a header with a larger title and a thin bronze line under it, and
under each character's name a thin bar on a dark track. Each block (damage, damage to the party, healing, and in the
summary the enemies, the allies and what was absorbed) starts on a dark band that fades out to the right, with a short
coloured mark at its left and the block's title in its colour (gold for damage, light purple for the damage to the party
and the enemies, light green for healing, dim for the rest). The damage, damage to the party and healing blocks also
show their total at the right of the band. Who hit your party ("Goblin → Guts") is written in light purple. In the
summary each enemy has a purple diamond, an empty one once it (or every enemy of its row) was killed. In a character's
details the column headings sit on such a band and every second row is faintly darker. The text has a dark shadow and
the numbers a thin dark outline, so they stay readable on any scene.

The colour of a bar tells who it is. Your party's bars, for damage and for healing, have the colour of each
character's vocation, like its crest: Fighter red, Archer gold, Mage light blue, Thief green, Warrior dark red,
Sorcerer blue, Mystic Spearhand red-brown, Magick Archer steel blue, Trickster purple, Warfarer bronze. When two or
three party members have the same vocation, the second is a lighter and the third a darker shade of it (by their
place in the party: you, then the main pawn, then the support pawns). A party member whose vocation the mod could
not read is grey. Allies are a warm grey, "Other" a darker grey, and the rows of "Damage to party" purple like the
game's enemy health bars. The mod reads the vocations with the party, so a fight in the history keeps the colours
it had. The journal uses the same colours on its own dark panel; there this look has no pictures of enemies, crests or
key signs, and a member's name is written in the member's colour instead.

The mouse works the same whoever draws: with REFramework's menu open, click a name or its bar to see the details,
use the ‹, the arrows and the ×, and drag the window by its header or a block's title to move it.

## Files the mod writes

The mod's own files are only under `reframework\data\DD2DamageMeter\`. It also writes a few lines to REFramework's
log, `re2_framework_log.txt` in the game folder, such as its name and version when it loads, and the first error of each
part of the mod that fails.

- `settings.json` - your settings.
- `debug.log` - only with "Debug Log" on: notes for the developer. A line for every finished or dropped fight,
  followed by the cost of the enemy plate, or of the boss's table for the signs (frames, builds, average and largest
  time per frame in ms), and the time the reads for `collect.jsonl` took; once for each kind of enemy, how long reading
  its table for the journal took; the hidden stats panel's cost each time it stops being shown; a fight that goes on
  after a short break of the battle; once a game session, each screen whose panel was placed at a spot measured
  beforehand because a part of the game's layout could not be read, and augments that cannot be read for
  `collect.jsonl`; when the player character goes or comes back and when the scene changes (a load, a return to the
  title); who draws the mod, the game or REFramework, and why when the game's look could not start; a file the mod could
  not write, and a `history.json` it could not read; and the errors it caught (a handler that fails again and again is
  reported now and then, not every time; switching the log on starts that count again). It starts afresh in each game
  session (each start of the game, or REFramework's "Reset Scripts"), replacing the previous session's log, and stops
  growing at 5 MB.
- `collect.jsonl` - only with "Debug Log" on, and never while the game is paused: what the mod meets in the game, so
  that the developer can check the enemy plate, the damage figures and the hidden stats against it. One line of JSON for
  each new thing: each kind of enemy's damage table in each of its states, each weapon in each hand and every change of
  its enchant, each attack that got the game's bonus for the enemy's state, each kind of hit on an enemy that had no
  source (a fall, a slam, a burn nobody can be blamed for), each bone of a weak part or a head your party hit (the game
  has no names for the weak parts), every time the game recreates a party member's character, and every change of your
  augments or equipment that changed your numbers (a `stat_check` line, at most 300 a game session; see "Help check the
  hidden stats"). A thing already written comes again only in a later game session. It is kept across game sessions: new
  lines go at the end, and it stops growing at 200 MB (`debug.log` then says so). You can delete it at any time.
- `history.json` - only with "Fight Journal" set to "Saved to Disk": the kept fights, newest first, with everything the
  journal shows. It is written again after every kept fight and when you switch the setting on, and read once per
  game session (when the game starts, or when you switch the setting on); its fights come after the ones of this
  session, 100 in all at most. It never grows past 4 MB. That is enough for the 100, unless many of them had dozens of
  enemies: a fight with a few enemies takes up to 30 KB, one with thirty about 130 KB. The oldest fights that do not fit
  are left out, and so is a fight larger than 4 MB by itself.
  A file that cannot be read (cut off because the game stopped in the middle of a write, or of another format) is
  kept as `history.unreadable.json`, and the mod starts a new `history.json`; REFramework's log says so. If that copy
  cannot be written either, the mod leaves `history.json` as it is and saves no fights to it in that game session;
  the next game session tries again. If it keeps happening, move or delete `history.json` yourself, and the next kept
  fight starts a new one. With the setting off the mod never reads, writes or deletes it.
- `history.unreadable.json` - only after a `history.json` could not be read: that file as it was, kept before the mod
  started a new one. A later unreadable `history.json` replaces it. The mod never reads it; you can delete it at any
  time.

## Known limits

- The multipliers in the journal are measured on the hits of your party and its allies: a damage type none of them hit
  with has none. They are averages over the parts that were hit, so they can differ from the signs above them, which
  come from the game's table.
- Arrows to the head show ×1.0: that is what the game applies to them, whatever its own tables say.
- The names of the elements (fire, ice, lightning, holy, dark) are the mod's own words; the game has none of its
  own for them. The status names and the defense labels are the game's.
- Enemy attacks have no names in the journal: the game has only internal names for them, so damage taken is listed by
  enemy.
- Of the heal skills only the mage's healing spot and Argent Tonic are recognised (a heal with no other source up to
  10 frames after a party member's Argent Tonic ends is hers): healing of a party member or an ally by any other
  skill is that character's own "Regeneration" (see below), in the window and in the journal's Defense tab.
- The damage that counts is the health actually taken off: a hit of 4694 on an enemy with 28 health counts as 28.
  The full damage with overkill is in a character's details.
- Burning, poison, shock and other status conditions: their damage is credited to whoever applied the condition
  when the game tells it. Otherwise such a tick on an enemy is a grey "Other" row in the "Damage to enemies" block
  and in the summary, and damage to your party with no known source is an `Other → <member>` row. Grey rows are
  not in the totals or shares.
- What a character does to itself is not "Other". A party member's own health cost is a `Blood Pact → <member>` row
  (the Warrior's Blood Pact equipped; else `Self → <member>`), never damage dealt. The healing of a party member or an
  ally with no known source is that character's own: "Lifesteal" when it is at least 10 health and comes from the
  start of a hit of theirs on an enemy to 3 frames after it (whether or not the hit took any health), else
  "Regeneration".
- A hit on an enemy with no attacker that is no status tick (a fall, a slam after being blown away, a part breaking
  off) is the damage of whoever on your side (party or ally) hit that enemy last, if that was at most 3 seconds
  before: it counts in the skill of that hit, and its damage number has that character's colour. Otherwise it is
  the grey "Falls and environment" row, shown and hidden with "Other"; on enemies "Other" keeps only the status
  ticks nobody can be found for. An enemy of two bodies with one health pool (the Evil Eye) loses on its other body
  what the hit body lost: that copy is not counted at all, and the two bodies are one enemy.
- Healing goes to whoever used the item, or to the mage whose healing area touches the character. The game goes on
  healing for about 4 seconds after the area stops touching someone, so a small heal (up to 50 health at a time) up
  to 6 seconds after the area last touched that character is still the mage's (the mage whose area touched last, if
  two mages heal). Anything else that heals a character a little at a time in those 6 seconds is counted for the
  mage too. The 6 seconds do not reach into a new fight, unless the area touched the character just as the fight began.
  Healing the mod cannot link to a mage or an item, such as a heal that
  starts long after the area is gone, or more than 50 health at once after the area stopped touching (a sudden jump
  to full health), is the character's own "Regeneration".
- "Absorbed", in the summary, the journal and a character's details ("Absorbed by enemies", "Absorbed by armor"), shows
  the percentage the game's calculation took off, and the health it saved is recalculated from it, hence the "≈". It
  covers armor and defence only, not the body-part multiplier or a shield block (the shield has its own line in the
  details, "Blocked by shield"). A hit that took no health although the armor let some of it through (Blood Pact, a
  block) is left out of it.
- Enemy names come in the game's language, not the mod's. Skill and item names follow the mod's language, whatever
  language the game runs in (the game has them in every language).
- An enemy the game has no name for shows as "Unnamed enemy".
- A pawn's name in the window can switch between its name and its nickname, exactly as the game does.
- If a game update changes something the mod needs, "Game update? Methods not found: N" shows as the last line of
  the window during a fight (and under the summary), and always in the mod's part of REFramework's menu; the mod
  keeps doing what it still can. REFramework's log (`re2_framework_log.txt` in the game folder) lists the missing
  methods.
- REFramework's log can now and then show an "Internal game exception" error that names get_DrawSelf or
  get_GameObject when a menu closes or an enemy dies or disappears. That is the game reporting that a screen or
  health bar the mod was watching is gone. The mod checks for that before it looks, so the line should be rare; when
  it does show up, the mod catches it and goes on, and it does no harm.
- Loading a save ends the fight in progress.
- The summary appears 3 seconds after the battle music stops, since a fight ends 3 seconds after the game's battle
  does. Those 3 seconds are not in the fight's length.
- A fight that started with a hit, and that the battle mode never confirmed, ends after 10 seconds without a hit
  between your party and an enemy (burn, poison and other status ticks do not count as hits). Those 10 seconds are
  not in the fight's length: it ends at its last hit, or later if an enemy was still taking damage (a status tick, an
  ally's or another enemy's blow) or still hitting an ally.
- A creature with less than 100 health, such as a chicken, is never an enemy, even when the game calls it hostile:
  hitting it starts no fight and it is not listed (a deer, 250 health, is an enemy). People are not meant by this: some
  townsfolk have 10 health and fight along all the same.
- The journal leaves out rows of 0 (a blocked blow, a grab); the totals are the same either way. A damage type the enemy
  fully absorbed is still among its multipliers (×0).
- Fire, poison and other status damage that your party's characters apply counts as their damage and makes the enemy
  part of the fight; a blow on a corpse does not. What others did to an enemy before your party fought it is added
  once it does (in the debug log, `held=` is the number of hits that waited and never got counted).
- A fight in which no direct hit passed between your party and a living enemy (only battle music, or only
  burn/poison ticks) is not kept.
- The mod uses the game's own font, or REFramework's default one when REFramework draws; there is no font setting.
  Japanese, Chinese and Korean text is not a goal of this version.
- Health numbers appear only where the game shows its own health bar: over an enemy's head or at the boss bar at
  the top of the screen. An enemy whose bar the game does not show gets none.
- At the boss bar the numbers are the boss's whole health, not the 50 000-health segments of the game's bar (each
  diamond under the bar is one more segment): a boss with 150 000 health can show "120 000 / 150 000 · 80%" beside
  a bar that looks full.

## Report a bug

1. In the settings window (F8) turn on "Debug Log" (under General). If that window does not open, go on without it:
   `re2_framework_log.txt` is then enough, the mod's first error is in it.
2. Repeat what went wrong.
3. Report it in the Bugs tab of the mod's Nexus page or in the [Issues of its GitHub
   repository](https://github.com/tslaceo/DD2HiddenNumbers/issues), and attach
   `reframework\data\DD2DamageMeter\debug.log` (before the next game session, which replaces it) and REFramework's log,
   `re2_framework_log.txt` in the game folder. If it is about the signs at the boss or the enemy plate (a weakness that
   is wrong or missing), attach `reframework\data\DD2DamageMeter\collect.jsonl` too: it holds every enemy table the mod
   read while the log was on. Say what you saw and what you expected, and give the game version, the REFramework version
   and the mod's version. The mod's version is in the name of the archive (`HiddenNumbers-<version>.zip`) and in
   REFramework's log: look for "Hidden Numbers", the line `[DD2DamageMeter] Hidden Numbers <version> loaded ...`.

## Build from source

- Tests: Lua 5.4 - `for f in tests/*_test.lua; do lua "$f" || exit 1; done` (Git Bash, from the repository root).
- Deploy into the game: `powershell -NoProfile -ExecutionPolicy Bypass -File scripts\deploy.ps1 -GameDir "<game folder>"`
  (keeps your settings).
- Release archive: `powershell -NoProfile -ExecutionPolicy Bypass -File scripts\package.ps1` ->
  `out\HiddenNumbers-<version>.zip`.

## Credits

- praydog and the REFramework contributors.
- The public sources of the [Damage Number](https://www.nexusmods.com/dragonsdogma2/mods/148) mod by xyzkljl1
  ([xyzkljl1/MyDD2Mod](https://github.com/xyzkljl1/MyDD2Mod) on GitHub) and gigvit's public DD2 modding notes (in
  [docs/archive](https://github.com/gigvit/Pawn-Hybrid-Vocations-AI/tree/main/docs/archive) of his Pawn Hybrid
  Vocations AI repository on GitHub) were read to learn which game methods report a hit and a status condition. No
  code of theirs is used.
- The hidden stats were checked against
  [Clear Effect Descriptions 2.0](https://www.nexusmods.com/dragonsdogma2/mods/314) by Filipe Ramos and
  [Better Better Item Description](https://www.nexusmods.com/dragonsdogma2/mods/338) by xyzkljl1. Where both read a
  number the same way and I read it differently, the mod takes their reading. No code or text of theirs is used.

## AI disclosure

The code, tests and documentation of this mod were written by Claude (Anthropic's AI model) under the direction
of tslaceo, who chose what it does, tested it in the game and decided what ships.

## License

MIT - see [LICENSE](LICENSE). The mod ships no extracted game data, assets or game text: every name it shows is read
from the running game. The code holds a few fragments of the game's internal Japanese attack names, used only to
recognise attacks (in `names.lua`, `game\hits.lua`, `view.lua` and `journal_tabs.lua` in
`reframework\autorun\DD2DamageMeter`).
