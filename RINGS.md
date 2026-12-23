# Rings and augments

Every ring and augment Hidden Numbers knows (90 rings, 52 augments) and what each of them gives. In the game the mod shows only short rows, a name and a number ("Max health +200"), because the game's description above them already says what the thing does; here it is in whole sentences. The names are the game's, in English and Russian. The numbers are the game's own, at game version 4.2.0.0. The mod reads almost all of them from the game's tables while you play; a few are written into it instead, because the game keeps them in its code or in a place the mod does not read: Detection's distances, Enlightenment's one extra item, the threat and the distance of the Ring of Disfavor, the 1 damage of the Ring of Derision, the 1 health of the Ring of Contingency, the one weight class of the Ring of Levity, the 9 debilitations of the Ring of Alleviation, and how much faster a pawn is up with the Rings of Master and Myrmidon. Where something adds a share of a base stat, the row in the game says what that comes to for the character on the screen ("now +159"); here the line points to the number in brackets on the status screen instead. A ring whose numbers depend on the vocation shows them for each vocation; a Warfarer counts as the vocation of the weapon in hand.

The last column says how long a ring or an augment is worth its place. In the game it is the last row, "Useful"; what is situational has no such row. The word is my estimate, not a number of the game's. It goes by what a character has of its own at the end: about 2600 health, 1200 stamina and a limit of 50 kg, and an attack and a defense of 1500 to 1700 with the gear of then. A fixed bonus of less than 5% of that is for the early game. A larger one, or a percentage, is for the whole game. Situational is what works only in some fights or for some ways to play.

What each number does was settled one of four ways: a developers' note or a field name in the game's data; a check in the game; [Clear Effect Descriptions](https://www.nexusmods.com/dragonsdogma2/mods/314) and [Better Better Item Description](https://www.nexusmods.com/dragonsdogma2/mods/338) both reading it the same way; or, for the lines that used to carry ≈ or ? here and for several that turned out wrong, the game's own code, read at the same version to see what it does with the number. Read from the code is not the same as tried in a fight. Checked in the game: the Ring of Quickening, the Ring of Reversal's drain and the Ring of Enervation's return. Fortuity's chances of extra gold and meat, the steps of the Ring of Brawn and the Ring of Proximity, the Ring of Disfavor's threat and Detection's distances were read in the running game.

No line is marked ≈ or ? at the moment. If the game does something else than a line here says, [tell me](https://github.com/tslaceo/DD2HiddenNumbers#help-check-the-hidden-stats).

## What the lines leave out

- Ring of Requital and Ring of Reassurance: they multiply all of the attack or defense, weapon and armor included, not only the base stat. A character holds one of the two bonuses at a time, the last one given. A Fighter's perfect block starts the Ring of Requital too, not only a parry.
- Ring of Preservation: the same, all of the defense. Only for the Arisen, and only without pawns.
- Ring of Contingency: it answers an enemy's blow, not a fall or the weather.
- Ring of Imperception: the 30% are of the full max health, the grey part included; the hit that sets it off already deals nothing. The 180 seconds start when the 5 seconds are over. It does not hide anyone.
- Ring of Benevolence: the 25% and the 3% are of the max health as it is now, without the grey part. It heals for as long as you are that low, and no big hit is needed.
- Ring of Gallantry: it counts every hit, near or far; the front is the half circle before you.
- Ring of Disfavor: for comparison, the Warrior's Bellow gives 300 threat at once and the Fighter's Shield Summons 50.
- Mettle, Apotropaism and the Rings of Resiliency, Conservation and Assurance: in the game a second row says how much less damage you take with the bonus. That cut depends on your whole defense, with the base in it counted by half, and not on the enemy: the more you already have, the less the same bonus cuts.
- Rings of Articulacy, Recitation and Soliloquy: a spell cast 15, 25 or 20% faster takes 13, 20 or 17% less time.
- Ring of Serenity: it works from the moment your stamina runs out until you have your breath back, not on every refill.
- Ring of Virtue and the Wicked rings: the bonus goes to the weight of the rarest loot in an enemy's table, so it is not added to the chance: 5% becomes 5.4% with the Ring of Virtue and 9.5% with the Ring of Wicked Gore. One such ring works for the whole party. A Wicked ring turns into the next one by wins over Satanakia while it is worn, counted anew for each; the stronger Satanakia counts as 3 wins.
- Ring of Rejuvenescence: the limit is for one run of melee attacks together, but for each arrow or spell alone. While you climb an enemy or pin it down, the game multiplies the stamina once more, by another number of the vocation's.
- Ring of Audacity: the drain starts again when your hits stop landing, not when you stop swinging.
- Ring of Derision: it goes for arrows and spells too.
- Rings of Master and Myrmidon: each does nothing without the other.
- Two of the same ring add up as a rule. A second one adds nothing with the Rings of Requital, Reassurance, Benevolence, Disfavor, Derision, Reversal, Nocturnality, Master, Myrmidon, Audacity, Avarice, Plunderage and Rejuvenescence, nor with Virtue and the Wicked rings. Two Rings of Imperception give 10 seconds instead of 5, with the same cooldown.
- Prolificity: the game drops the fraction of its 1.2 and moves one weight in a hundred from "nothing" to the loot: a goblin's 60% becomes 61%.
- Detection: the game gives it the number 1.5 and does not use it.

## Augments

### Fighter

| English name | Russian name | What it gives | How long it is useful |
|---|---|---|---|
| Provocation | Провокация | +100% constant threat | situational: only for whoever is meant to draw the enemies |
| Mettle | Стойкость | +45 and +30% of the base defense (the number in brackets on the status screen) | whole game: a share of a stat that grows with your level never falls behind |
| Thew | Мускулатура | +10 kg max carry weight | whole game: 10 kg is about a fifth of a character's own limit even at the end |
| Dominion | Господство | +2 s holding a lifted enemy<br>+2 s pinning an enemy down | situational: only when you lift enemies or pin them down |
| Diligence | Упорство | -0.3 s getting up after a fall<br>-1 s crawling | situational: only after you have been knocked down |

### Archer

| English name | Russian name | What it gives | How long it is useful |
|---|---|---|---|
| Ambuscade | Засада | +10% damage to enemies not in a combat stance | situational: only for the hits that open a fight |
| Endurance | Закалка | +150 max stamina | whole game: 150 is an eighth of the stamina you have at the end |
| Radiance | Яркость | -34% lantern oil use<br>light ×2 | situational: only in the dark |
| Lethality | Летальность | +5% damage to weak points | whole game: a share of your damage, so it grows with you |
| Avidity | Резвость | +10% speed climbing ledges<br>+10% speed climbing an enemy | situational: only while you climb |

### Mage

| English name | Russian name | What it gives | How long it is useful |
|---|---|---|---|
| Apotropaism | Изгнание | +45 and +30% of the base magick defense (the number in brackets on the status screen) | whole game: a share of a stat that grows with your level never falls behind |
| Beatitude | Блаженство | +10% healing from items and magick | whole game: a share of whatever heals you, early or late |
| Intervention | Вмешательство | -30% duration of debilitations on you | situational: only against enemies that inflict debilitations |
| Perpetuation | Увековечение | +20% duration of enchantments and boons | situational: only with enchantments and boons in the party |
| Exaltation | Возвышение | +10% stamina recovery speed | whole game: a share of the recovery, and stamina runs out at any level |

### Thief

| English name | Russian name | What it gives | How long it is useful |
|---|---|---|---|
| Subtlety | Хитрость | -15% constant threat | situational: only for whoever wants the enemies to go for somebody else |
| Gratification | Благодарность | +4% health per finishing blow | situational: only when you deal the finishing blows |
| Poise | Равновесие | -20% stamina use while held by an enemy | situational: only while an enemy holds you |
| Vigor | Бодрость | -15% stamina use while clinging to or pinning an enemy | situational: only while you cling to an enemy or pin it down |
| Verve | Пылкость | +30 strength | early game: 30 is about 2% of the attack you have at the end |

### Warrior

| English name | Russian name | What it gives | How long it is useful |
|---|---|---|---|
| Vitality | Жизненная сила | +200 max health | whole game: 200 is almost 8% of the health you have at the end |
| Impact | Импульс | +50% push and pull power while grappling | situational: only when you grapple |
| Pertinacity | Упрямство | +30% guard-breaking power | situational: only against enemies that guard |
| Dominance | Доминирование | +15% knockdown power | situational: only if you fight by knocking enemies down |
| Intrepidity | Бесстрашие | -5% max health lost to damage (the grey part of the bar) | situational: only far from a rest, where the lost health adds up |

### Sorcerer

| English name | Russian name | What it gives | How long it is useful |
|---|---|---|---|
| Asperity | Грубость | +20% debilitation buildup from your attacks | situational: only if your attacks inflict debilitations |
| Stasis | Стаз | carried items spoil at 75% of the normal speed<br>a Medusa head spoils at 90% | situational: only for what spoils in the bag |
| Constancy | Стабильность | +30% knockdown resistance | situational: only against hits that would knock you down |
| Catalysis | Катализ | +5% damage with the element the enemy is weak to | whole game: a share of your damage, so it grows with you, as long as you bring the right element |
| Sagacity | Проницательность | +30 magick | early game: 30 is about 2% of the magick attack you have at the end |

### Mystic Spearhand

| English name | Russian name | What it gives | How long it is useful |
|---|---|---|---|
| Conveyance | Транспортировка | +10% speed while carrying or lifting | situational: only while you carry something or somebody |
| Opulence | Богатство | +5% gold from pouches | situational: only for gold that comes in pouches |
| Polarity | Полярность | +5% of the base strength by day (the number in brackets on the status screen)<br>+5% of the base magick at night (the number in brackets on the status screen) | situational: strength only by day, magick only at night |
| Refulgence | Сияние | +5% Rift Crystals | situational: only if you are short of Rift Crystals |
| Athleticism | Атлетизм | -10% stamina use when sprinting | situational: only while you sprint |

### Magick Archer

| English name | Russian name | What it gives | How long it is useful |
|---|---|---|---|
| Sustainment | Устойчивость | +30 defense and magick defense for pawns | early game: 30 is about 2% of the defense a pawn has at the end |
| Voracity | Ненасытность | +10% stamina per finishing blow | situational: only when you deal the finishing blows |
| Prolificity | Рог изобилия | +1 percentage point of loot chance from smaller enemies | situational: one enemy in a hundred more leaves something, which shows only over a long hunt |
| Ascendancy | Господство | +30 strength and magick for pawns | early game: 30 is about 2% of the attack a pawn has at the end |
| Amelioration | Реанимация | -1 s to revive a fallen pawn | situational: only when a pawn is down |

### Trickster

| English name | Russian name | What it gives | How long it is useful |
|---|---|---|---|
| Detection | Обнаружение | signals the nearest find from 60 m, faster from 30, 15 and 4 m | situational: only when you look for hidden things |
| Enlightenment | Просветление | 15% chance of +1 item when combining | situational: only when you combine items |
| Fugacity | Мимолётность | -65% chance of an ambush at camp or on an oxcart | situational: only when you camp or ride an oxcart |
| Obfuscation | Затемнение | -15% enemy sight while you are not in a combat stance | situational: only while you sneak up on enemies |
| Allure | Очарование | +10% affinity gain | situational: only while you are winning somebody's affection |

### Warfarer

| English name | Russian name | What it gives | How long it is useful |
|---|---|---|---|
| Zeal | Энтузиазм | -5% stamina use of weapon skills | whole game: a share of what every weapon skill costs, at any level |
| Dynamism | Динамизм | weight class when moving: -1 | situational: only if your load puts you in a heavier class than you want |
| Advertence | Внимательность | no number (the mod shows nothing) | situational: the game gives it no number |
| Fortuity | Везение | 50% chance of extra gold from chests and the like: 100 to 10 000<br>20% chance of meat from certain monsters and animals | situational: only for gold and for meat |
| Lupinity | Волчья суть | with a hound nearby: -60% stamina for sprints, and for sprint jumps out of battle | situational: only with a hound nearby |
| Generosity | Щедрость | pawns within 10 m get 30% of a restorative's effect | situational: only when you use restoratives with the pawns close by |
| Proficiency | Мастерство | -15% stamina use of the top weapon skill | whole game: a share of what the top weapon skill costs, at any level |

## Rings

| English name | Russian name | What it gives | How long it is useful |
|---|---|---|---|
| Ring of Exultation | Кольцо ликования | +100 max health | early game: 100 is under 4% of the health you have at the end |
| Ring of Acclamation | Кольцо признания | +200 max health | whole game: 200 is almost 8% of the health you have at the end |
| Ring of Tenacity | Кольцо упорства | +90 max stamina | whole game: 90 is over 7% of the stamina you have at the end |
| Ring of Momentum | Кольцо побуждения | +150 max stamina | whole game: 150 is an eighth of the stamina you have at the end |
| Ring of Accrual | Кольцо накопления | +5 kg max carry weight | whole game: 5 kg is about a tenth of a character's own limit even at the end |
| Ring of Profusion | Кольцо изобилия | +10 kg max carry weight | whole game: 10 kg is about a fifth of a character's own limit even at the end |
| Ring of Triumph | Кольцо победы | +100 max health<br>+100 max stamina<br>+5 kg max carry weight | whole game: the health is little at the end, the stamina and the weight are not |
| Ring of Aggression | Кольцо агрессии | +30 strength | early game: 30 is about 2% of the attack you have at the end |
| Ring of Resiliency | Кольцо стойкости | +50 defense | early game: 50 is about 3% of the defense you have at the end |
| Ring of Percipience | Кольцо восприятия | +30 magick | early game: 30 is about 2% of the magick attack you have at the end |
| Ring of Conservation | Кольцо сохранения | +50 magick defense | early game: 50 is about 3% of the magick defense you have at the end |
| Ring of Deflection | Кольцо отражения | -15% slash damage taken | whole game: a share of the damage, so it cuts as much at the end |
| Ring of Indifference | Кольцо безразличия | -15% blunt damage taken | whole game: a share of the damage, so it cuts as much at the end |
| Ring of Cooling | Кольцо хлада | -25% fire damage taken | situational: only against fire |
| Ring of Tepidity | Кольцо тепла | -25% ice damage taken | situational: only against ice |
| Ring of Purification | Кольцо очищения | +100% poison resistance | situational: only against enemies that poison you |
| Ring of Awareness | Кольцо настороженности | +40% sleep resistance | situational: only against what puts you to sleep |
| Ring of Insomnolence | Кольцо бессонницы | +100% sleep resistance | situational: only against what puts you to sleep |
| Ring of Desiccation | Кольцо иссушения | +100% drenched resistance | situational: only against what drenches you |
| Ring of Repellency | Кольцо чистоты | +100% tarred resistance | situational: only against what covers you in tar |
| Ring of Loquacity | Кольцо болтливости | +100% silence resistance | situational: only against what silences you, so for casters |
| Ring of Pliancy | Кольцо податливости | +40% petrification resistance | situational: only against enemies that petrify |
| Ring of Motility | Кольцо подвижности | +100% petrification resistance | situational: only against enemies that petrify |
| Ring of Quenching | Кольцо закалки | +100% burning resistance | situational: only against what sets you on fire |
| Ring of Thawing | Кольцо оттепели | +100% frozen resistance | situational: only against what freezes you |
| Ring of Ambition | Кольцо устремлённости | +50% experience from enemies | early game: only while you still need levels |
| Ring of Endeavor | Кольцо стараний | +50% discipline from enemies | early game: only until you have learned the skills you want |
| Ring of Regeneration | Кольцо восстановления | +50 health per enemy defeated | early game: 50 is under 2% of the health you have at the end |
| Ring of Articulacy | Кольцо оратора | +15% spell casting speed | whole game: a share of the casting time, for a caster of any level |
| Ring of Recitation | Кольцо декламации | +25% spell casting speed<br>-20% max health | whole game: a share of the casting time, for a caster who can spare a fifth of the health |
| Ring of Resolution | Кольцо решимости | +100 knockdown and stagger resistance | situational: only against hits that would knock you down |
| Ring of Grit | Кольцо мужества | -25% stamina for shield blocks | situational: only if you block with a shield |
| Ring of Requital | Кольцо воздаяния | +15% to all your attack, physical and magick, for 10 s after a parry | situational: only if you parry |
| Ring of Brawn | Кольцо атлетичности | +20% of the base strength with a load of up to 10, +10% up to 20 | situational: only with a light load |
| Ring of Benevolence | Кольцо благодати | at 25% health or less: heals 3% of max health per second | situational: only at a quarter of your health or less |
| Ring of Recompense | Кольцо вознаграждения | at 25% health or less: +100% of the base strength (the number in brackets on the status screen) | situational: only at a quarter of your health or less |
| Ring of Predominance | Кольцо превосходства | at full health: +100% of the base strength (the number in brackets on the status screen) | situational: only until the first hit you take |
| Ring of Disfavor | Кольцо немилости | in battle, enemies within 20 m gain up to +8 threat every 1 s | situational: only for whoever is meant to draw the enemies |
| Ring of Quickening | Кольцо проворства | +10% stamina recovery speed | whole game: a share of the recovery, and stamina runs out at any level |
| Ring of Vehemence | Кольцо бешенства | +100 knockdown power | situational: only if you fight by knocking enemies down |
| Ring of Proximity | Кольцо близости | +30% bow attack strength within 5 of the target, +20% within 10, +10% within 15 | situational: only for an archer who shoots from close by |
| Ring of Gallantry | Кольцо отваги | -25% damage from hits from the front<br>+25% damage from hits from behind | situational: only if you keep the enemies in front of you |
| Ring of Skullduggery | Кольцо надувательства | +20% damage when attacking from behind | situational: only if you get behind the enemy |
| Ring of Reassurance | Кольцо уверенности | +50% to all of a pawn's defense for 20 s after you help it up | situational: only after you have helped a pawn up |
| Ring of Amplification | Кольцо преувеличения | +10% healing from items | whole game: a share of whatever an item heals, early or late |
| Turquoise Ring | Бирюзовое кольцо | no number (the mod shows nothing) | situational: the game gives it no number |
| Ring of Derision | Кольцо насмешки | every hit you land deals exactly 1 damage | situational: only as a challenge, as it takes your damage away |
| Eternal Bond | Вечные узы | +10% affinity gain while worn | situational: only while you are winning somebody's affection |
| Ring of Assurance | Кольцо спокойствия | +10 defense<br>+10 magick defense | early game: 10 is under 1% of the defense you have at the end |
| Ring of Insulation | Кольцо громостойкости | -30% lightning damage taken | situational: only against lightning |
| Ring of Exorcism | Кольцо экзорцизма | +60% damage to: Lich, Wight, Death and 5 more | situational: only against the enemies it is for |
| Ring of Dragonsbane | Кольцо драконьей погибели | +50% damage to: Lesser Dragon, Nex, Sacred Arbor Purgener, Volcanic Island Purgener, Vermund Purgener, Island Encampment Purgener and 3 more | situational: only against the enemies it is for |
| Ring of Projection | Кольцо метательности | +50% damage with thrown objects<br>+100% damage with thrown explosives<br>+50% damage with thrown creatures | situational: only if you throw things |
| Ring of Imperception | Кольцо невидимости | at 30% health or less: an enemy's hit deals no damage, then enemies can't hurt you for 5 s<br>cooldown 180 s after that | situational: only at 30% of your health or less, about once in three minutes |
| Ring of Alleviation | Кольцо освобождения | +40% resistance to all 9 debilitations | situational: only against enemies that inflict debilitations |
| Frostbright Ring | Морозное кольцо | +100% frozen resistance<br>+100% cold resistance (stamina loss) | situational: only where it is cold and against what freezes you |
| Ring of Retaliation | Кольцо воздаяния | 10% chance when a blunt hit lands on you: the attacker is 35% slower for 4 s | situational: only when a blunt hit lands on you, and then one time in ten |
| Ring of Inversion | Кольцо преобразования | -50% base max stamina<br>+100% base max health | whole game: both are shares of your own base, so the trade stays the same |
| Ring of Reversal | Кольцо отмены | -120 health per second in battle; enemy hits heal you | late game: 120 a second empties a small health bar in no time; with 2600 health it takes over 20 seconds |
| Ring of Nocturnality | Кольцо лунатика | -5 health per second by day, +10 per second at night | early game: 10 a second is little against the 2600 health you have at the end |
| Ring of Cunicular Curiosity | Кольцо любопытства | 20% chance of rabbits when you gather outdoors, out of battle | situational: only while you gather outdoors |
| Ring of Master | Кольцо хозяина | with the Ring of Myrmidon on the pawn: your pawn is up at once, a hired one twice as fast | situational: only with the Ring of Myrmidon on the pawn |
| Ring of Rearrival | Кольцо возвращения | no number (the mod shows nothing) | situational: the game gives it no number |
| Ring of Audacity | Кольцо храбрости | -120 health per second in battle while you land no hits<br>a hit stops the drain for 1 s, 0.3 s during Formless Feint<br>in battle weapon skills and blocks cost no stamina | late game: as with the Ring of Reversal, the drain asks for a large health bar |
| Ring of Enervation | Кольцо бессилия | 20% of the stamina spent on a weapon skill comes back when its first hit lands | whole game: a share of what every weapon skill costs, at any level |
| Ring of Serenity | Кольцо безмятежности | without pawns: +20% stamina recovery speed after you run out of it | situational: only without pawns |
| Ring of Soliloquy | Кольцо монолога | without pawns: +20% spell casting speed | situational: only without pawns |
| Ring of Offense | Кольцо нападения | without pawns: +20% of the base strength (the number in brackets on the status screen) | situational: only without pawns |
| Ring of Spellcraft | Кольцо колдовства | without pawns: +20% of the base magick (the number in brackets on the status screen) | situational: only without pawns |
| Ring of Sprinting | Кольцо бега | -20% stamina for sprinting without pawns | situational: only without pawns |
| Ring of Preservation | Кольцо сохранности | without pawns: +20% to all your defense, physical and magick | situational: only without pawns |
| Ring of Avarice | Кольцо алчности | +100% gold from enemies<br>-33% experience | situational: only while you need gold more than experience |
| Ring of Virtue | Кольцо бескорыстия | the rarest loot drops more often: a 5% chance becomes 5.4% | situational: only when you hunt for rare loot |
| Ring of Brawling | Кольцо раздора | bare-handed: +50% of the base strength (the number in brackets on the status screen) | situational: only with bare hands |
| Ring of Toppling | Кольцо опрокидывания | bare-handed: +100% knockdown power | situational: only with bare hands |
| Ring of Evasion | Кольцо уклонения | no number (the mod shows nothing) | situational: the game gives it no number |
| Ring of Demonsbane | Кольцо погибели демонов | +20% damage to: Barbatos and 1 more | situational: only against the enemies it is for |
| Ring of Gliding | Кольцо воздушного планирования | jumping with the wind: up to +7% speed<br>throwing with the wind: up to +5% speed and power | situational: only with the wind behind you |
| Ring of Contingency | Кольцо возвращения | an enemy's fatal blow: 1 health is left, nothing hits you for 5 s, the ring breaks | situational: only for one fatal blow, then the ring is gone |
| Ring of Levity | Кольцо лёгкости | weight class -1, even when overburdened | whole game: one weight class less, whatever you carry |
| Ring of Plunderage | Кольцо ограбления | Fighter, Mage, Sorcerer: 1.5% chance per normal hit to take a relic, once per enemy<br>Archer: 1.35% chance per normal hit to take a relic, once per enemy<br>Thief: 0.6% chance per normal hit to take a relic, once per enemy<br>Warrior: 2.7% chance per normal hit to take a relic, once per enemy<br>Mystic Spearhand: 1.2% chance per normal hit to take a relic, once per enemy<br>Magick Archer: 1.05% chance per normal hit to take a relic, once per enemy<br>Trickster: 3% chance per normal hit to take a relic, once per enemy<br>Warfarer: as the vocation of the weapon in hand | situational: only when you are after an enemy's relic |
| Ring of Rejuvenescence | Кольцо омоложения | Fighter: stamina per normal hit: the move's power × 20, at most 150 per melee combo, arrow or spell<br>Archer, Warrior: stamina per normal hit: the move's power × 10, at most 150 per melee combo, arrow or spell<br>Mage, Sorcerer: stamina per normal hit: the move's power × 50, at most 150 per melee combo, arrow or spell<br>Thief: stamina per normal hit: the move's power × 15, at most 100 per melee combo, arrow or spell<br>Mystic Spearhand: stamina per normal hit: the move's power × 15, at most 150 per melee combo, arrow or spell<br>Magick Archer: stamina per normal hit: the move's power × 20, at most 100 per melee combo, arrow or spell<br>Trickster: stamina per normal hit: the move's power × 2 000, at most 150 per melee combo, arrow or spell<br>Warfarer: as the vocation of the weapon in hand | situational: only if you fight with normal attacks |
| Ring of Clarity | Кольцо ясности сознания | +100% fainting resistance | situational: only against what makes you faint |
| Ring of Wicked Appetite | Кольцо нечестивой жажды | the rarest loot drops more often: a 5% chance becomes 5.6%<br>to earn it: 1 win over Satanakia wearing the ring before it | situational: only when you hunt for rare loot |
| Ring of Wicked Fare | Кольцо нечестивой выгоды | the rarest loot drops more often: a 5% chance becomes 5.6%<br>extra loot tries per enemy that leaves any: 1<br>to earn it: 3 wins over Satanakia wearing the ring before it | situational: only when you hunt for rare loot |
| Ring of Wicked Feed | Кольцо нечестивой ненасытности | the rarest loot drops more often: a 5% chance becomes 6.2%<br>extra loot tries per enemy that leaves any: 2<br>to earn it: 6 wins over Satanakia wearing the ring before it | situational: only when you hunt for rare loot |
| Ring of Wicked Feast | Кольцо нечестивого пира | the rarest loot drops more often: a 5% chance becomes 6.6%<br>extra loot tries per enemy that leaves any: 3<br>to earn it: 15 wins over Satanakia wearing the ring before it | late game: 15 wins over Satanakia come before it |
| Ring of Wicked Glut | Кольцо нечестивой жадности | the rarest loot drops more often: a 5% chance becomes 7.3%<br>extra loot tries per enemy that leaves any: 4<br>to earn it: 50 wins over Satanakia wearing the ring before it | late game: 50 wins over Satanakia come before it |
| Ring of Wicked Gore | Кольцо нечестивой крови | the rarest loot drops more often: a 5% chance becomes 9.5%<br>extra loot tries per enemy that leaves any: 5<br>to earn it: 100 wins over Satanakia wearing the ring before it | late game: 100 wins over Satanakia come before it |
| Ring of Myrmidon | Кольцо наёмника | with the Ring of Master on you: your pawn is up at once, a hired one twice as fast | situational: only with the Ring of Master on you |
