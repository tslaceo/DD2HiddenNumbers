# Hidden Numbers - Damage Meter, Boss and Enemy HP, Weaknesses, Augment Stats

Shows the numbers Dragon's Dogma 2 keeps to itself: enemy HP, what each enemy is weak to, boss stagger and
debilitation buildup, a damage meter for your party, what your weapon skills cost, and what augments, rings, weapons,
armor and food really give. It does not touch damage, healing or your saves.

A REFramework Lua mod. It watches what the game reports and reads the game's own tables. To draw itself, it adds a
screen of its own to the game's interface. It does one thing to the game itself: while the mod's screen, with the fight
journal and the settings, is open, the game is paused and its HUD is hidden. The amounts of damage, healing and health
are the game's own numbers for every hit and heal, and so are the multipliers the game applied to your hits. Who gets
the credit for a heal area, an item or a status condition is the mod's own attribution, and the health that armor
absorbed is a recalculation.

## What it shows

### Damage meter and journal

- During a fight, a window over the game with two blocks: Damage Dealt (total, per second, and a bar for everyone who
  hit an enemy: damage, per second, share) and Healing (total, per second, a bar for everyone who healed). A third,
  Damage Taken (the same for each party member who was hurt; who did it is in the journal, under Defense), can be
  switched on under "Meter Sections" in the settings. The header shows the biggest enemy that is still alive with its
  health ("31 200 / 80 000"), a boss in his second phase too, and the fight timer. The window stands at the right of the
  screen until you move it.
- After a fight the window turns into a summary: how much each character dealt and healed, with healing by items counted
  for whoever used the item; and under "Absorbed" what the enemies' armor took off your hits and your party's off
  theirs: the health it saved ("≈ 1 032") and its share of the damage. The enemies, with their full health and what
  became of them (killed, or alive and with how much health, and of several alike how many were killed), can be switched
  on under "Meter Sections" too. The summary hides itself after 10 seconds, or when you choose (see Settings), and F6
  hides it at once.
- Character details. With REFramework's menu open, click a character in the window: a table of its skills, standard
  attacks (one row) and debilitation damage (burning, poison, shock, frost) with hits, total, max, share and
  perfect-timing hits, then the full damage with overkill, what the enemies absorbed of it, what the character's own
  armor absorbed and what the shield blocked. At the edge of the screen the table moves over, so that all of it is seen.
- The fight journal (F7): the list of your last fights on the mod's own full screen, and four tabs about each of them:
  the summary with its highlights, every enemy with where to hit it and who took how much of its health with which
  skill, the skills of the whole party, and what each of you took and was healed by. See "The journal" below.
- Damage numbers where a hit lands on an enemy: the damage the meter counts for it, shown there for a second and a
  half. Quick hits of one attacker's skill add up into one number. "Damage Numbers" in the settings is a choice of
  Colored (the default), the number in the attacker's colour, Underlined, a white number with a line of that colour
  under it, or Off. A hit is marked when the game adds a bonus for the enemy's state (it is down, off balance or not
  expecting the attack): bigger, with two crossed gold swords before it. Buffs such as the Trickster's incense or a jump
  attack are not marked. A weak-point hit has one white sword; a hit that is both has both marks. "Damage Number Size"
  sets their size.
- History. The last 100 fights can be paged with the arrows in the summary's header and in the journal. If you want,
  they are kept in a file and are still there after a restart of the game.
- The whole session. A page of the journal adds up every fight of your character since you started the game: who did how
  much a second, against bosses and against the rest.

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

- Over enemies: above the game's health bar over an enemy's head, the health it has left, "12 340 · 69%". At a boss: to
  the right of the boss's health bar at the top of the screen. "Enemy Health" and "Boss Health" pick what each shows or
  switch it off, and "Health Number Size" sets the size of both. At 100% they are as large as the game's own button
  hints.
- Your own health and stamina: above the right end of your health bar at the bottom of the screen (where the whole bar
  ends, so the numbers stay put while it empties), your health and its max ("3 031 / 3 031"). The same for your stamina
  under the right end of its bar ("1 202 / 1 300"). Only yours, not your pawns', and only while the game shows its own
  bars. They are hidden while the screen is black or fading (when you wake up after sleeping, for one) and fade in with
  the bars. They are as large as the game's button hints. "Your Health and Stamina" can add the full max in brackets
  while damage has cut it ("3 031 / 3 031 (3 100)"), or switches them off; "Health Number Size" sets their size. They
  stop growing where they would reach the subtitles, at about 150%. They are smaller while the game's row of signs over
  your health bar is so long that it would reach them, and beside a very long one the brackets are left out.

### Weaknesses and buildup

A boss fight shows one row of signs under the boss's health bar. From the left:

- where to hit it: a word and a number. "Head ×1.5" means that a melee hit on its head does one and a half times the
  damage of the same hit on its body. The word is Head, Heart (the open heart of a dragon) or Weak Point: the game
  marks such a part but has no name for it, so the mod cannot tell you where it is. If slash and strike differ, the
  number is the smaller one. With several such parts under one word, the number is the smallest of them. A boss without
  a part worth at least ×1.2 has none of this;
- green swords: the elements that work best on it, at most two. Red swords: the elements that work worst, at most two.
  Fire, ice, lightning and holy are compared with each other, on its body and on that weak part: against a boss that
  takes all four alike there are no swords;
- Slash, Strike or Ranged in green or red, only when that weapon type does far more or far less than the other two;
- on the right, one status with a small bar: the one in effect on the boss (the bar drains until it is over), or else
  the one closest to setting off (the bar fills up), from 30% on: one that has only begun to build is not shown.

The signs are the game's own: a sword with the element beside it in the element's own colour. A status the game has no
sign for (Tarred, Blindness...) is written as a word. When the bar is too narrow for the whole row, the second swords of
each colour go first, then the weapon types, then the red ones; the weak part goes last. A status that comes or goes
does not change the rest of the row. The row shows only with the boss's health bar, so ordinary enemies have none, and
a boss whose table the mod could not read shows only its status. Under "Enemy Weaknesses" (F8), "Weak Point/Weaknesses"
switches off the weak part and what is green, "Resistances" what is red. "Hint Size" sets the size.

Set "Debilitations" there to All to see everything that builds up on the boss, as gauges under the row in place of the
one status at its end. First how far the boss is from a stagger and from a knock-down (Stagger "41 841 / 65 000",
Knockdown), then a row for each status building on it (Blighted, Caught Fire, Unconscious...): its name, the one the game
uses, and how far it is ("1 800 / 5 000"), over a thin bar in its colour as wide as the boss's bar. Once a status sets off, its row shows how long it still lasts ("8 s
left") on a bar that drains. Each trigger makes the boss resist that status more, and its row then says how much
("resistance 20%", then 50% and 80%). A row goes when it is back to 0 (the boss staggered, the status worn off or over).

Neither One nor All shows an enemy's own elemental aura, a status it is immune to, or one that lasts less than a second,
such as Shock: every lightning hit sets that off.

What each type of damage does to an enemy, ordinary ones too, is in the journal after the fight: a table on its page under
Enemies.

### Hidden stats of augments, rings, weapons, armor and food

On the vocation guild's augments screen, the item screen and the equipment screen, the game's description of an augment
or a ring has a few more rows: what it gives, in the game's own numbers ("Max Health +200"). So has the card of a weapon
or a piece of armor that leaves a number out, and the card of food, a potion or an extract. At the campfire the game's
list of effects says how much a meal gives and how long it lasts. See "Hidden stats" below. Each part has a switch of
its own in the settings.

### Everywhere

- While the game is paused in a menu (the pause menu, the map...), everything the mod draws is hidden until it closes,
  and F7 and F8 open nothing until then. Nor do they, or L1 + R3, while you choose the meat at a campfire or while the
  game loads.
- While you talk to an innkeeper, a merchant or somebody else for whom the game takes the camera and hides its HUD, what
  the mod draws over the scene is hidden too, and so it is while a Ferrystone takes you away. The time after which the
  summary hides itself stands still meanwhile. When a boss speaks in the middle of a fight, everything stays.
- Nothing of the mod stays on the black screen on the way to the title, after a load or when you wake up at an inn: the
  meter, the summary and the numbers come back with the picture.
- The journal and the settings are one full screen, made like the game's own System screen. While it is open the mod
  pauses the game and hides its HUD, so you can read in the middle of a fight; close the screen and the game goes on.
  The screen is never open over a game that runs: if the pause cannot be had, or something takes it away, it closes.
  For the same reason it does not open on the title screen, where there is nothing to pause.
- A pause, the game's or the mod's, is no part of a fight: its time and the damage per second stand still.
- Each part has a switch in the settings (F8). F6 hides the meter (a new fight brings it back, unless you set it not to
  show in fights), and each block of it during a fight and of the summary has its own switch: a block that is off is not
  built or drawn, and the data are still collected for the journal.
- If a part of the mod keeps failing, for example after a game update, only that part is switched off, until you load a
  save. A line in REFramework's menu says so, and the reason is in REFramework's log.
- English and Russian, following the game's language by default.

## Requirements

- Dragon's Dogma 2 on PC (tested on `DD2.exe` 4.2.0.0).
- [REFramework](https://www.nexusmods.com/dragonsdogma2/mods/8) from its Nexus page. Tested on build 01422, the one on
  that page. Nothing else is needed.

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
| F6 | Show / hide the meter; a new fight brings it back, if "Show Meter" is set so |
| F7 | Open the mod's screen on the fight journal, on the newest fight; close it |
| F8 | Open the mod's screen on the settings; close it |
| L1 + R3 (LB + RS) on a gamepad | Open the journal, close the mod's screen (see "Journal on Controller" under Settings) |
| Insert | REFramework's own menu; while it is open the meter takes the mouse |

F6, F7 and F8 can be changed in the settings. In the mod's screen:

| Key | Gamepad | What it does |
|---|---|---|
| Up / Down | D-pad | Choose |
| F or Enter | Cross (A) | Go in; on a setting: turn it on or off, or give it a new key |
| Esc, Backspace or the right mouse button | Circle (B) | Go back; from the first column, close the screen |
| Left / Right | D-pad, for the tabs also L1 / R1 (LB / RB) | Change the setting; the other column of a table; the previous or next tab of a fight |
| PgUp / PgDn | L2 / R2 (LT / RT) | In the journal: a newer or an older fight |
| R | Square (X) | Inside a section of the settings: the chosen setting goes back to its default. On "Whole Session": start it over |
| Del | Square (X) | In the list of sections: reset all settings |
| F7 or F8 | L1 + R3 (LB + RS) | Close the screen. The key of the other half goes there without closing |

The mouse works as in the game's menus: pointing at a line chooses it, the left button goes in, the wheel moves the
choice. Held arrows repeat. The bottom of the screen shows the keys that do something at the moment, with the game's
own signs: the gamepad's after you press a button on it, the keyboard's after a key. If your game confirms with
Circle, Circle and Cross trade places here too. "Reset All" and "Start Over" ask first.

The meter does not take the mouse or the keyboard while you play. Only while REFramework's menu is open (Insert) does it
react to the mouse:

- click a character's name or bar: that character's details; the ‹ at the top left goes back;
- the arrows ‹ › in the summary's header page through the last fights (they show once there are two);
- the × at the top right hides the window (F6 shows it again; a new fight brings it back by itself, if
  "Show Meter" is set so);
- drag the window to move it; the place is saved. Without the mouse: "Move Meter" in the settings.

## The journal

F7 opens the mod's screen on the journal. At the left are its two halves, "Fight Journal" and "Settings"; beside them
the fights, the newest first, up to 100: the biggest enemy, how the fight ended and how long it took. Over them is
"Whole Session". At the right you see the summary of the fight you stand on. F opens that fight over the whole width,
with its tabs; go back, and you are in the list again.

The screen remembers where you were while the game runs, but F7 always opens on the newest fight. Only finished fights
are there; open it right after a battle and that battle is in it already. A fight the game never made a battle of
(blows, but no battle music) comes there 10 seconds after its last blow, and those seconds do not pass while the
screen has the game paused.

Over an open fight you read how it ended, how long it took and its enemies ("Ogre, Saurian ×2"). A fight is a
"Victory" when its biggest enemy, the one with the most full health, was killed; otherwise, or when loading a save or
going back to the title cut it short, it is "Fight Over". Animals such as deer and oxen do not count: a hunt is a
"Fight Over", and beside other enemies the biggest of those decides.

The tabs:

1. Summary - for each party member the damage dealt, its share, the damage per second, the damage taken and the
   healing done, with a bar against the best of you, and the party's totals above. Below on the left the enemies, the
   largest first: their health and whether they were killed. Below on the right the highlights: the strongest hit,
   the skill with the most damage, the most damage one of you took from enemies of one name (or from yourself: Blood
   Pact counts too), and how much the party's and the enemies' armor absorbed.
2. Enemies - on the left the fight's enemies, one row each; enemies with the same name, health and weaknesses share a row
   ("Goblin ×5"). On the right the chosen one:
   - when it was killed, if it was not the only enemy, or how much health it had left;
   - a table of how much of each type of damage it takes, from the game's own numbers: "×1.2" is a fifth more than
     usual, "×0.5" half, "×0.0" nothing. A row for its weak point (or its head), the best of them when it has several,
     one for its body, and "Toughest Part" when some part of it takes clearly less than the body; the game does not say
     which part that is. More rows follow for an enemy whose numbers change in the fight: "Weak Point, Enraged", "Head,
     Wounded", "Head, 2nd Phase". What stands out as best in a row is underlined. A fight saved by an earlier version
     shows the table once you have fought that enemy again;
   - "No Effect": the status conditions that do not work on it;
   - one bar: its whole health, split by who took it, each in the colour of their vocation. Grey is what others took,
     and what is dark was left. The percentages on this page are of that health. If it healed and took more damage
     than it has health, or if its health is not known, they are of the damage it took;
   - under the bar each party member with hits, damage and share, and their skills with the average and the largest hit;
     then allies, falls and the rest;
   - at the bottom the damage it did to your party, and to whom.
3. Skills - the skills of the whole party, or of the member you choose on the left: hits, damage, share, average and
   largest hit, with a bar against the best one.
4. Defense - for each of you, the one who took the most first: on the left what your armor absorbed, the damage taken
   and from which enemies, with what a character did to itself (Blood Pact) as a line of its own; on the right the
   healing received, by what, and with the crest of who healed.

Most large enemies have a picture, taken from the game's pawn badges; the others have none. A long list on the left
goes along with your choice; any other that does not fit ends in a line such as "5 more", with the rest added up. When
an enemy's page has room for only one skill of a party member, it shows the strongest one, without such a line.

"Whole Session", the first line of the list, adds up every fight of the character you play since you started the game,
also those the journal no longer keeps, and starts anew when you leave the game. If you load a save of another
character, that one has a session of its own; the list below it has the fights of both. Its Summary has the
number of fights, how many of them were with a boss (an enemy the game shows its boss health bar for), and the time you
fought. For the party and for each member it shows the time in a fight, the damage per second in all of them, in those
with bosses and in those without, the share and the total damage. The damage per second is all the damage over all the
time, so a short fight weighs less than a long one. A pawn counts only the fights it was in, and its share is of the
party's damage in those; after a change of vocation a character has a second row. Below are the bosses, with the time
and the party's damage per second against each, and the highlights. Skills and Defense show the sums of the session;
Enemies is only there for a single fight.

To compare two setups, play some fights with one, start the session over with R and play with the other. The comparison
is fair only against similar enemies: the same party does more damage per second to one enemy than to another.

## Hidden stats

The vocation guild tells what a weapon skill does, but not what it costs. The mod writes the price at the end of the
line with the skill's name, for the form you look at: "130 Stamina", "30 Stamina, then 60 per second", "20 Stamina per
volley", "80% Stamina, at least 700". It is the plain price, without your augments and rings. Three skills have none
(Ensnare, Inspirit and Ladder Launch): the game's table has two amounts for each of them. Where the description keeps a
number to itself that matters, there are rows for it under the text: how long an effect lasts, how much more damage a
pawn does, how much damage the sphere of Prescient Flare has to take for each explosion.

The game says what an augment or a ring raises, but not by how much. On the guild's augments screen, the item screen and
the equipment screen, the mod adds the numbers for the one under the cursor: a few short rows, a name at the left and a
number at the right, as the game has them for a weapon. "Max Health +200". "Defense +50", and under it "Physical Damage
Taken -3%". The mod only shows the numbers; which rings and augments to use is up to you. One of the Wicked rings also
says how many wins are left until it turns into the next one ("Wins to Upgrade 57 of 100 left").

A weapon or a piece of armor gets up to three rows too, if its card leaves a number out: "Damage to Dragons +150%",
"Unconscious Buildup +150", "Strength per Hit +21 (max +420)". The abilities of appraised pieces are not covered.

Food, potions and extracts say how much health or stamina they give, how much the poison of rotten food takes and for
how long at most, and what an extract or a drink boosts and for how long ("Strength and Magick +20%, 5 min").
The numbers are the thing's own, without what a ring or an augment adds to healing. Food that turns says into what,
and how long the very piece under the cursor has left, in days and hours of the game ("Becomes Ripened Apple in 2 days
5 h"), with the augment Stasis counted in; in the cold it does not age at all. When the pieces of a stack do not turn
together, it says how many are first ("1 of 5 becomes Rotten Apple in 5 h"). In the storage chest food does not age,
and there the rows say so.

At the campfire, where you choose the meat, the numbers of the meal stand at the right end of the game's own rows,
beside its pluses: "+15%", "cost -15%" for stamina, "loss gauge -15%" for the max health a hit takes. How long the meal
lasts is in the empty row under them. With an Orienteer among your pawns they are the stronger numbers the meal then
gives; the game's pluses stay the same.

While your meal works, the picture of the meat stands to the left of the game's signs over your health bar, as large as
they are, on a dark disc with a ragged white circle around it. The circle runs out and the picture turns grey clockwise
as the time passes, and above it are the minutes left, in the last one the seconds. "Camp Meal Timer" in the settings
leaves only the icon (it still counts the seconds of the last minute), only the number, or nothing.

The same circle runs out around the game's own signs there while you suffer from a debilitation or your weapon is
enchanted: the sign darkens with it, and above it are the seconds left, from 100 seconds on the minutes. Signs of other
effects, such as more attack or defense, have no time: the mod does not know when those end. "Debilitation Timer" leaves
only the circle, only the number, or nothing.

The rows are one more part of the game's own block, with its lines and letters: under the last line of the thing's card
on the item and equipment screens, and at the guild a table of their own right above the header of the augments in use,
like the game's table below it.

Almost all the numbers come from the game's own tables while you play, so a patch that changes them changes the rows
too. A few are written into the mod as they are in game version 4.2.0.0, because the game keeps them in its code or in a
place the mod does not read: Detection's distances, Enlightenment's one extra item, the attention and the distance of
the Ring of Disfavor, the 1 damage of the Ring of Derision, the 1 health of the Ring of Contingency, the one weight
class of the Ring of Levity, the 100% of the Ring of Reversal's healing, how much faster a pawn is up with the Rings of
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

- A share of a base stat is shown as what it comes to: "Defense +159" for an augment, "Strength without Pawns +84"
  for a ring. When the mod cannot read that character's base, the row says "+45 and +30%", and the base is the number in
  brackets on the status screen. The same goes for a pawn and a ring that works only without pawns. A weapon that adds
  such a share has no row while the base is unknown.
- Defense and magick defense: how much less damage the character takes with the bonus. That is the game's own damage
  formula with this character's defense in it, and it is the same against every enemy.
- Strength and magick: in brackets, how much a fixed bonus adds to all of the character's attack ("Strength +30
  (+1.8% attack)"). With two weapons of different attack, such as a sword and a shield, this is left out.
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
refilled about 12% faster: a percentage on the refill speed, not 10 a second), the Ring of Reversal's drain (120
health a second in battle) and the Ring of Enervation's return (20% of a weapon skill's stamina cost, about a second
after the skill). The poison of rotten food was timed by the clock: a hit every 3 seconds. Fortuity's chances of extra
gold and meat, the steps of the rings of Brawn and Proximity, the Ring of Disfavor's attention and Detection's distances
were read in the running game.

A row that changes your own numbers takes a minute to check:

1. Turn on "Debug Log" in the settings (F8, under General).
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
- The Ring of Imperception: whether the hit that finds you below 30% deals nothing.
- The Ring of Reversal: how much an enemy's hit heals you.

The hints at the boss mark Blindness with ? too, and the journal leaves it out. The game keeps a
flag for it with each enemy, but nothing I tried builds it up: a censer, Warfarer skills, items, pawns, enemies. If you
play a Trickster and see Blindness rising under a boss's bar, tell me.

## Settings

F8 opens the mod's screen on the settings, laid out like the game's own. The sections are General, Damage Meter, Meter
Sections, On-Screen Numbers, Enemy Weaknesses, Hidden Stats and Key Bindings, with the settings of the chosen one
beside them. Go into a section, and at the right you read what the chosen setting does and see a live example of it,
drawn by the same code as in a fight and in its real size: the meter, the damage numbers, a boss's bar with its signs,
the rows of a ring. It changes with the setting. A setting that has no effect as the others are set now, such as the
size of numbers that are off, is not listed. The keys are under "Keys and mouse" above.

Sizes and the backdrop are on a slider: a press is one mark, 10%. Sizes go from 50 to 150% there, with 100% in the
middle. Each size changes one thing: the meter, the damage numbers, the health numbers, the hints about enemies. They
go with the screen: 100% looks the same at 1080p, 1440p and 4K. On a screen smaller than 1080p the text stays as large
as at 1080p, or it would be too small to read; only the meter gets smaller there, by a fifth at most. A meter set above
100% grows no higher than the screen.

Changes apply at once and are saved to `reframework\data\DD2DamageMeter\settings.json` when the screen closes (and
REFramework's menu, if it is open), or every 5 seconds while it is open; switching on "Debug Log" or "Saved to Disk"
saves them at once.

The file takes more than the sliders do: `meter_size` from 0.5 to 2, the other sizes from 0.5 to 3, `opacity` from 0.1 to
1. A number outside of that counts as the nearest end, and the slider shows the number as it is ("105%"). Beyond 150%
less is tested, and a part may not have the room it needs. Edit the file while the game is closed: the mod writes it
while it runs.

In REFramework's menu (Script Generated UI -> Hidden Numbers) there are a button that opens the settings and one that
changes their key, in case F8 is taken.

General:

| Setting | Key in settings.json | Default | What it does |
|---|---|---|---|
| Language | `language` | `auto` | `auto` (Auto) follows the game's language (English or Russian; any other game language gives English), or `en`, `ru` |
| Fight Journal | `journal`, `history_file` | `true`, `false` | Until You Quit: the last 100 finished fights are kept for the summary and the journal while the game runs. Saved to Disk: also in `history.json`, so that they are still there after a restart of the game, see "Files the mod writes". Off: the journal key does nothing, and the fights do not count for the whole session. The whole session is never saved. An older settings file with the journal off and saving on goes on saving until you change this row |
| Debug Log | `debug` | `false` | Writes `debug.log` and `collect.jsonl`, see below |

Damage Meter (more in "The look of the meter" below):

| Setting | Key in settings.json | Default | What it does |
|---|---|---|---|
| Show Meter | `meter_in_fight`, `summary_after_fight` | `true`, `true` | When the window comes up by itself. During and After Fights: in a fight and, with the summary, after it. During Fights: it hides as the fight ends, and F6 shows the summary. After Fights: only the summary. By Key Only: never (the end of a fight leaves it as F6 left it). F6 shows and hides it at any time; the next fight goes by this setting again. If you hid it with F6 during a fight, no summary comes up after that one. The data are collected either way |
| Hide Summary After | `summary_autohide` | `10` | The summary hides itself this many seconds after it appears or after you last used it (0 to 600, 0 is Never); it waits while REFramework's menu or the mod's screen is open, and while you talk to somebody |
| Background Opacity | `halo`, `opacity` | `true`, `0.6` | A soft dark patch behind the text that fades out at its edges, for bright scenes: off, or how dark it is (10 to 100%, which is nearly black) |
| Meter Size | `meter_size` | `1.0` | Size of the meter and of the summary after a fight |
| Bar Thickness | `bar_size` | `1.0` | How thick the meter's bars are ("Meter Size" makes them thicker too). The game's bar has a least thickness, so low values may look the same |
| Move Meter | `window_x`, `window_y` | none | See below. In the file: pixels from the left and the top edge of the game's picture. The file has them only once you have moved the meter |

Until you move it, the meter stands at the right of the screen, whatever the size of the screen is. "Reset Selected" on
"Move Meter" puts it back there.

"Move Meter" leads out of the screen and back to the game, which stays paused, with its HUD or frames in the places of
it, so that you see where the map, your bars, the button hints and the lines of what you picked up are. One more frame
goes with the meter: the room it takes when it is at its largest, with four in the party and every block you have on.
It can go on under the lower edge; then a long meter will too. You move the meter of the fight going on, or an example
of it when there is none, with the arrows or the D-pad, the longer you hold the faster, two at once go diagonally. F or
Enter (Cross) keeps the place, Backspace or the right mouse button (Circle) puts the meter back where it was, and
either way you are back in the settings. While you move it, the meter you see cannot leave the game's picture. A place
of yours that is off the screen later, for example after you switch to a smaller resolution, is kept, but the meter is
shown at the edge until you move it or go back to the larger one.

Meter Sections: a table with a row per block of the meter and two columns, "During Fight" and "After Fight" (the
summary); "—" means that there is no such block then. A block or rows that are off are not built or drawn; the mod
still collects everything, and the journal shows it.

| Row | During Fight (key, default) | After Fight (key, default) | What it shows |
|---|---|---|---|
| Enemies | — | `summary_enemies`, `false` | The enemies of the fight with their health |
| Damage Dealt | `live_damage`, `true` | `summary_damage`, `true` | How much each party member dealt |
| Damage Taken | `live_taken`, `false` | — | How much each party member took, their own damage to themselves too |
| Healing | `live_heal`, `true` | `summary_heal`, `true` | Who healed how much |
| Absorbed by Armor | — | `summary_armor`, `true` | How much damage armor absorbed: the enemies' and the party's |
| Allies Outside the Party | `show_allies`, `true` | `summary_allies`, `true` | Grey rows for people on your side who are not in your party, such as a guard. They are not in the totals or shares |
| Falls and Other | `live_other`, `false` | `summary_other`, `false` | The grey "Other" rows (status damage and healing with no known source) and "Falls and Environment" (damage enemies did to themselves that nobody on your side caused in the 3 seconds before). Each of them is there only when it comes to 1% or more of the party's damage (or healing); the journal always has them |

On-Screen Numbers, described at the top of this page:

| Setting | Key in settings.json | Default | What it does |
|---|---|---|---|
| Damage Numbers | `damage_numbers`, `damage_numbers_style` | `true`, `rise` | The damage of each hit where it landed: Off, Colored (`rise`) or Underlined (`plates`) |
| Damage Number Size | `damage_numbers_size` | `1.0` | Their size |
| Boss Health | `boss_hp_numbers` | `current_percent` | The numbers to the right of the boss's bar, by an example of what they show: "12 340" (`current`), "12 340 / 18 000" (`current_max`), "69%" (`percent`), "12 340 · 69%" (`current_percent`), "12 340 / 18 000 · 69%" (`all`), or Off (`off`) |
| Enemy Health | `enemy_hp_numbers` | `current_percent` | The same above the enemies' heads |
| Your Health and Stamina | `player_numbers` | `current_max` | The numbers at your own bars, by an example of what they show: "1 240 / 1 500" (`current_max`), "1 240 / 1 500 (1 800)" (`current_max_full`), with the full maximum in brackets while a part of it is lost, or Off (`off`). `true` and `false` from an older version count as `current_max_full` and `off` |
| Health Number Size | `enemy_hp_size` | `1.0` | The size of the three above; also of the two timers' numbers, but no larger than there is room for over the signs |

Enemy Weaknesses, what the mod tells about the enemies while you fight them (see "Weaknesses and buildup" above):

| Setting | Key in settings.json | Default | What it does |
|---|---|---|---|
| Weak Point/Weaknesses | `signs_weak` | `true` | The boss's weak part and how many times more a melee hit does there, and in green what works best on it |
| Resistances | `signs_resist` | `true` | In red, what works worst on the boss |
| Debilitations | `signs_status` | `one` | `one` (One): the debilitation in effect on the boss, or the one closest to setting off, from 30% on; `all` (All): gauges for each that builds up, for a stagger and for a knock-down; `off` (Off): none |
| Hint Size | `enemy_plate_size` | `1.0` | Size of the row of signs and of the gauges |

Hidden Stats (see "Hidden stats" above):

| Setting | Key in settings.json | Default | What it does |
|---|---|---|---|
| Augments | `hidden_augments` | `true` | The numbers of the augment under the cursor on the guild's augments screen. This one and the five below: off, nothing is read from the game for it and nothing is drawn |
| Skills | `hidden_skills` | `true` | The price of the skill under the cursor on the guild's skills screen, and what its description leaves out |
| Rings | `hidden_rings` | `true` | The numbers of a ring, on the item screen and the equipment screen |
| Weapons and Armor | `hidden_gear` | `true` | What the card of a weapon or a piece of armor leaves out, on the same two screens |
| Food and Potions | `hidden_food` | `true` | The numbers of food, potions and extracts, on the item screen |
| Camp Meal | `hidden_camp` | `true` | What a meal gives and how long it lasts, where you choose the meat at a campfire |
| Camp Meal Timer | `meal_time` | `both` | How much longer your camp meal works, by the signs over your health bar: `picture` (Icon), `number` (Number), `both` (Both), `off` (Off). "Health Number Size" makes the number smaller, but not larger |
| Debilitation Timer | `ailment_time` | `both` | How much longer your debilitations and weapon enchantments last, on their signs over your health bar: `picture` (Circle), `number` (Number), `both` (Both), `off` (Off) |

Key Bindings:

| Setting | Key in settings.json | Default | What it does |
|---|---|---|---|
| Toggle Meter | `toggle_key` | `117` (F6) | A Windows virtual-key code: choose it, press F or Enter, then the key you want on the keyboard. Esc or Circle cancels; a key another setting has is not taken |
| Open Journal | `journal_key` | `118` (F7) | The same. No two of the three keys can be one key (a show/hide key of F7 gives the journal F8 and the settings F9) |
| Open Settings | `settings_key` | `119` (F8) | The same |
| Journal on Controller | `pad_open` | `l1_r3` | What opens the journal on a gamepad and closes the mod's screen: `l1_r3` (L1 + R3, on an Xbox gamepad LB + RS) or `off` |

Settings of an older version are read as before. If the enemy plate and the status buildup were both off there, the three
hints under the boss's bar are off. What is gone since then, such as the choice of the old look, is left out of the file the next time it is
written.

## The look of the meter

The game itself draws the mod: the texts are in the game's own font, and the crests, bars and key signs are the
pictures of its own menus and HUD, read from your game files. If that cannot start, for example after a game update,
the mod goes on trying and says so in REFramework's menu; your fights are counted and kept in the journal meanwhile.

A row's bar is the one the game draws by a pawn's name, in the colour of the character's vocation. Numbers stay in
place while they change: the totals, the damage per second and the percent stand in columns, the same ones for all blocks
of the meter, a block's own total and rate over those of its rows. The per-second numbers and the percent are updated
twice a second, the totals and the bars at once. Each block has a title of its own colour: orange for damage to
enemies, light purple for damage to the party, green for healing.

Everything the mod writes over the scene, here and by the health bars, is as see-through as the game's own button hints;
only the damage numbers, which are there for a moment, are more solid.
Behind the text of the meter is a soft dark patch that fades out at its edges, for bright scenes (snow, the sky).
"Background Opacity" under "Damage Meter" in the settings makes it darker or lighter, or switches it off.

The colour of a bar tells who it is. Your party's bars, for damage and for healing, have the colour of each
character's vocation, like its crest: Fighter red, Archer gold, Mage light blue, Thief green, Warrior dark red,
Sorcerer blue, Mystic Spearhand red-brown, Magick Archer steel blue, Trickster purple, Warfarer bronze. When two or
three party members have the same vocation, the second is a lighter and the third a darker shade of it (by their
place in the party: you, then the main pawn, then the support pawns). A party member whose vocation the mod could
not read is grey. Allies are a warm grey, "Other" a darker grey, and the rows of "Damage Taken" purple like the
game's enemy health bars. The mod reads the vocations with the party, so a fight in the history keeps the colours
it had. The journal uses the same colours.

## Files the mod writes

The mod's own files are only under `reframework\data\DD2DamageMeter\`. It also writes a few lines to REFramework's
log, `re2_framework_log.txt` in the game folder, such as its name and version when it loads, and the first error of each
part of the mod that fails.

- `settings.json` - your settings. A file that cannot be read (a comma too few after a change by hand) is kept as
  `settings.unreadable.json`, and the mod starts with its defaults; REFramework's log says so.
- `debug.log` - only with "Debug Log" on: notes for the developer. A line for every finished or dropped fight,
  followed by the cost of the boss's table for the signs (frames, builds, average and largest time per frame in ms),
  and the time the reads for `collect.jsonl` took; once for each state of each kind of enemy, how long reading its
  table for the journal took; what the hidden stats cost each time they stop being shown; a fight that
  goes on after a short break of the battle; once a game session, each screen whose panel was placed at a spot
  measured beforehand because a part of the game's layout could not be read, and augments that cannot be read for
  `collect.jsonl`; when the player character goes or comes back and when the scene changes (a load, a return to the
  title); whether the game draws the mod, and why when that could not start; a part that was switched off; a file the
  mod could not write, and a `history.json` it could not read; and the errors it caught (a handler that fails again
  and again is reported now and then, not every time; switching the log on starts that count again). It starts afresh
  in each game session (each start of the game, or REFramework's "Reset Scripts"), replacing the previous session's
  log, and stops growing at 5 MB.
- `collect.jsonl` - only with "Debug Log" on, and never while the game is paused: what the mod meets in the game, so
  that the developer can check the enemy tables, the damage figures and the hidden stats against it. One line of JSON for
  each new thing: the damage table of each kind of enemy your party hit, in each of its states, each weapon in each hand and every change of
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

- The table of an enemy in the journal is the game's own: what one hit takes is also a matter of the enemy's defense, of
  its state (a downed enemy takes more) and of the difficulty. It fills up a hit at a time, so an enemy you hit once or
  twice in all your fights can have fewer rows.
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
  when the game tells it. Otherwise such a tick on an enemy is a grey "Other" row in the "Damage Dealt" block
  and in the summary, and damage to your party with no known source is "Other" in the journal's Defense tab. Grey
  rows are not in the totals or shares.
- What a character does to itself is not "Other". A party member's own health cost counts as damage they took, in the
  journal's Defense tab under "Blood Pact" (the Warrior's skill equipped; else "Self"), never as damage dealt. The
  healing of a party member or an ally with no known source is that character's own: "Lifesteal" when it is at least 10
  health and comes from the start of a hit of theirs on an enemy to 3 frames after it (whether or not the hit took any
  health), else "Regeneration".
- A hit on an enemy with no attacker that is no status tick (a fall, a slam after being blown away, a part breaking
  off) is the damage of whoever on your side (party or ally) hit that enemy last, if that was at most 3 seconds
  before: it counts in the skill of that hit, and its damage number has that character's colour. Otherwise it is
  the grey "Falls and Environment" row, shown and hidden with "Other"; on enemies "Other" keeps only the status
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
- "Absorbed", in the summary, the journal and a character's details ("Absorbed by Enemies", "Absorbed by Armor"), shows
  the percentage the game's calculation took off, and the health it saved is recalculated from it, hence the "≈". It
  covers armor and defence only, not the body-part multiplier or a shield block (the shield has its own line in the
  details, "Blocked by Shield"). A hit that took no health although the armor let some of it through (Blood Pact, a
  block) is left out of it.
- Enemy names come in the game's language, not the mod's. Skill and item names follow the mod's language, whatever
  language the game runs in (the game has them in every language).
- An enemy the game has no name for shows as "Unnamed Enemy".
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
- The mod uses the game's own font; there is no font setting.
  Japanese, Chinese and Korean text is not a goal of this version.
- Health numbers appear only where the game shows its own health bar: over an enemy's head or at the boss bar at
  the top of the screen. An enemy whose bar the game does not show gets none.
- At the boss bar the numbers are the boss's whole health, not the 50 000-health segments of the game's bar (each
  diamond under the bar is one more segment): a boss with 150 000 health can show "120 000 / 150 000 · 80%" beside
  a bar that looks full.

## Report a bug

1. In the settings (F8) turn on "Debug Log" (under General). If they do not open, go on without it:
   `re2_framework_log.txt` is then enough, the mod's first error is in it.
2. Repeat what went wrong.
3. Report it in the Bugs tab of the mod's Nexus page or in the [Issues of its GitHub
   repository](https://github.com/tslaceo/DD2HiddenNumbers/issues), and attach
   `reframework\data\DD2DamageMeter\debug.log` (before the next game session, which replaces it) and REFramework's log,
   `re2_framework_log.txt` in the game folder. If it is about the hints at the boss or the table in the journal (a weakness
   that is wrong or missing), attach `reframework\data\DD2DamageMeter\collect.jsonl` too: it holds every enemy table the mod
   read while the log was on. Say what you saw and what you expected, and give the game version, the REFramework version
   and the mod's version. The mod's version is in the name of the archive (`HiddenNumbers-<version>.zip`) and in
   REFramework's log: look for "Hidden Numbers", the line `[DD2DamageMeter] Hidden Numbers <version> loaded ...`.

## Build from source

- Tests: Lua 5.4 - `for f in tests/*_test.lua; do lua "$f" || exit 1; done` (Git Bash, from the repository root).
- Deploy into the game: `powershell -NoProfile -ExecutionPolicy Bypass -File scripts\deploy.ps1 -GameDir "<game
  folder>"` (keeps your settings).
- Release archive: `powershell -NoProfile -ExecutionPolicy Bypass -File scripts\package.ps1` ->
  `out\HiddenNumbers-<version>.zip`.

## Credits

- praydog and the REFramework contributors.
- The public sources of the [Damage Number](https://www.nexusmods.com/dragonsdogma2/mods/148) mod by xyzkljl1
  ([xyzkljl1/MyDD2Mod](https://github.com/xyzkljl1/MyDD2Mod) on GitHub) and gigvit's public DD2 modding notes (in
  [docs/archive](https://github.com/gigvit/Pawn-Hybrid-Vocations-AI/tree/main/docs/archive) of his Pawn Hybrid
  Vocations AI repository on GitHub) were read to learn which game methods report a hit and a status condition. No
  code of theirs is used.
- The hidden stats were checked against [Clear Effect Descriptions
  2.0](https://www.nexusmods.com/dragonsdogma2/mods/314) by Filipe Ramos and [Better Better Item
  Description](https://www.nexusmods.com/dragonsdogma2/mods/338) by xyzkljl1. Where the game's code did not settle it
  and both read a number the same way, the mod takes their reading. No code or text of theirs is used.

## AI disclosure

The code, tests and documentation of this mod were written by Claude (Anthropic's AI model) under the direction
of tslaceo, who chose what it does, tested it in the game and decided what ships.

## License

MIT - see [LICENSE](LICENSE). The mod ships no extracted game data or assets, and the names of characters, enemies,
skills and items it shows are read from the running game. Written into it are the names of the debilitations, the
vocations, the food that other food turns into, the enemies some rings and weapons work on, and Blood Pact. The code
holds a few fragments of the game's internal Japanese attack names, used only to recognise attacks (in `names.lua`,
`game\hits.lua`, `view.lua` and `journal_tabs.lua` in `reframework\autorun\DD2DamageMeter`).
