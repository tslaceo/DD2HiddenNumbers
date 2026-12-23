# Rings, augments, weapons and armor

Every ring and augment Hidden Numbers knows (90 rings, 52 augments), the 68 weapons and pieces of armor whose card in the game leaves a number out, and what each of them gives. In the game the mod shows only short rows, a name and a number ("Max health +200"), because the game's description above them already says what the thing does; here it is in whole sentences. The names are the game's, in English and Russian. The numbers are the game's own, at game version 4.2.0.0. The mod reads almost all of them from the game's tables while you play; a few are written into it instead, because the game keeps them in its code or in a place the mod does not read: Detection's distances, Enlightenment's one extra item, the threat and the distance of the Ring of Disfavor, the 1 damage of the Ring of Derision, the 1 health of the Ring of Contingency, the one weight class of the Ring of Levity, the 9 debilitations of the Ring of Alleviation, how much faster a pawn is up with the Rings of Master and Myrmidon, and the name of the enemies a weapon is made against. Where something adds a share of a base stat, the row in the game says what that comes to for the character on the screen ("now +159"); here the line points to the number in brackets on the status screen instead. A ring whose numbers depend on the vocation shows them for each vocation; a Warfarer counts as the vocation of the weapon in hand.

What each number does was settled one of four ways: a developers' note or a field name in the game's data; a check in the game; [Clear Effect Descriptions](https://www.nexusmods.com/dragonsdogma2/mods/314) and [Better Better Item Description](https://www.nexusmods.com/dragonsdogma2/mods/338) both reading it the same way; or, for the lines that used to carry ≈ or ? here and for several that turned out wrong, the game's own code, read at the same version to see what it does with the number. Read from the code is not the same as tried in a fight. Checked in the game: the Ring of Quickening, the Ring of Reversal's drain and the Ring of Enervation's return. Fortuity's chances of extra gold and meat, the steps of the Ring of Brawn and the Ring of Proximity, the Ring of Disfavor's threat, Detection's distances and the numbers of the weapons and armor were read in the running game.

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
- Dragon's Dogma, Lindworm Fang, Dragon's Bite and Caged Fury: the share is of the base strength or magick alone, without the weapon's own, so +100% does not double your attack. In the game the row says what it comes to for the character on the screen, and there is no row while the mod does not know whose bag it is.
- Dragon's Bite: above 25% health a little is left, +10% at 26% and less and less up to full health. Caged Fury: below 90% it gives at most +5%. The rows leave that out.
- Medusan Spellbow: the experience adds up with the Ring of Ambition's +50%. Discipline is not raised.
- Militant Dove, and the weapons against one kind of enemy: +150% damage is two and a half times as much.
- Weapons against one kind of enemy: a ring's bonus against the same enemies is added to the weapon's, +200% against dragons with the Ring of Dragonsbane. For Bardiche Daggers and Metered Catharsis the humanoids are people: bandits, townsfolk, travelers.
- Stun: the number is the weapon's own, and each move multiplies it by a factor of its own.
- Armor against the Lost Rites: it counts for every enemy there, and the pieces add up: body, legs and head together -20%. The Russian game calls the place by two names, the number is the same.
- Triumpher's Guerdon, Lex Talionis and Circumventor's Burthen: they raise knockdown resistance by 200, 170 and 90 too. The card has that in its own number already.

## Augments

### Fighter

| English name | Russian name | What it gives |
|---|---|---|
| Provocation | Провокация | +100% constant threat |
| Mettle | Стойкость | +45 and +30% of the base defense (the number in brackets on the status screen) |
| Thew | Мускулатура | +10 kg max carry weight |
| Dominion | Господство | +2 s holding a lifted enemy<br>+2 s pinning an enemy down |
| Diligence | Упорство | -0.3 s getting up after a fall<br>-1 s crawling |

### Archer

| English name | Russian name | What it gives |
|---|---|---|
| Ambuscade | Засада | +10% damage to enemies not in a combat stance |
| Endurance | Закалка | +150 max stamina |
| Radiance | Яркость | -34% lantern oil use<br>light ×2 |
| Lethality | Летальность | +5% damage to weak points |
| Avidity | Резвость | +10% speed climbing ledges<br>+10% speed climbing an enemy |

### Mage

| English name | Russian name | What it gives |
|---|---|---|
| Apotropaism | Изгнание | +45 and +30% of the base magick defense (the number in brackets on the status screen) |
| Beatitude | Блаженство | +10% healing from items and magick |
| Intervention | Вмешательство | -30% duration of debilitations on you |
| Perpetuation | Увековечение | +20% duration of enchantments and boons |
| Exaltation | Возвышение | +10% stamina recovery speed |

### Thief

| English name | Russian name | What it gives |
|---|---|---|
| Subtlety | Хитрость | -15% constant threat |
| Gratification | Благодарность | +4% health per finishing blow |
| Poise | Равновесие | -20% stamina use while held by an enemy |
| Vigor | Бодрость | -15% stamina use while clinging to or pinning an enemy |
| Verve | Пылкость | +30 strength |

### Warrior

| English name | Russian name | What it gives |
|---|---|---|
| Vitality | Жизненная сила | +200 max health |
| Impact | Импульс | +50% push and pull power while grappling |
| Pertinacity | Упрямство | +30% guard-breaking power |
| Dominance | Доминирование | +15% knockdown power |
| Intrepidity | Бесстрашие | -5% max health lost to damage (the grey part of the bar) |

### Sorcerer

| English name | Russian name | What it gives |
|---|---|---|
| Asperity | Грубость | +20% debilitation buildup from your attacks |
| Stasis | Стаз | carried items spoil at 75% of the normal speed<br>a Medusa head spoils at 90% |
| Constancy | Стабильность | +30% knockdown resistance |
| Catalysis | Катализ | +5% damage with the element the enemy is weak to |
| Sagacity | Проницательность | +30 magick |

### Mystic Spearhand

| English name | Russian name | What it gives |
|---|---|---|
| Conveyance | Транспортировка | +10% speed while carrying or lifting |
| Opulence | Богатство | +5% gold from pouches |
| Polarity | Полярность | +5% of the base strength by day (the number in brackets on the status screen)<br>+5% of the base magick at night (the number in brackets on the status screen) |
| Refulgence | Сияние | +5% Rift Crystals |
| Athleticism | Атлетизм | -10% stamina use when sprinting |

### Magick Archer

| English name | Russian name | What it gives |
|---|---|---|
| Sustainment | Устойчивость | +30 defense and magick defense for pawns |
| Voracity | Ненасытность | +10% stamina per finishing blow |
| Prolificity | Рог изобилия | +1 percentage point of loot chance from smaller enemies |
| Ascendancy | Господство | +30 strength and magick for pawns |
| Amelioration | Реанимация | -1 s to revive a fallen pawn |

### Trickster

| English name | Russian name | What it gives |
|---|---|---|
| Detection | Обнаружение | signals the nearest find from 60 m, faster from 30, 15 and 4 m |
| Enlightenment | Просветление | 15% chance of +1 item when combining |
| Fugacity | Мимолётность | -65% chance of an ambush at camp or on an oxcart |
| Obfuscation | Затемнение | -15% enemy sight while you are not in a combat stance |
| Allure | Очарование | +10% affinity gain |

### Warfarer

| English name | Russian name | What it gives |
|---|---|---|
| Zeal | Энтузиазм | -5% stamina use of weapon skills |
| Dynamism | Динамизм | weight class when moving: -1 |
| Advertence | Внимательность | no number (the mod shows nothing) |
| Fortuity | Везение | 50% chance of extra gold from chests and the like: 100 to 10 000<br>20% chance of meat from certain monsters and animals |
| Lupinity | Волчья суть | with a hound nearby: -60% stamina for sprints, and for sprint jumps out of battle |
| Generosity | Щедрость | pawns within 10 m get 30% of a restorative's effect |
| Proficiency | Мастерство | -15% stamina use of the top weapon skill |

## Rings

| English name | Russian name | What it gives |
|---|---|---|
| Ring of Exultation | Кольцо ликования | +100 max health |
| Ring of Acclamation | Кольцо признания | +200 max health |
| Ring of Tenacity | Кольцо упорства | +90 max stamina |
| Ring of Momentum | Кольцо побуждения | +150 max stamina |
| Ring of Accrual | Кольцо накопления | +5 kg max carry weight |
| Ring of Profusion | Кольцо изобилия | +10 kg max carry weight |
| Ring of Triumph | Кольцо победы | +100 max health<br>+100 max stamina<br>+5 kg max carry weight |
| Ring of Aggression | Кольцо агрессии | +30 strength |
| Ring of Resiliency | Кольцо стойкости | +50 defense |
| Ring of Percipience | Кольцо восприятия | +30 magick |
| Ring of Conservation | Кольцо сохранения | +50 magick defense |
| Ring of Deflection | Кольцо отражения | -15% slash damage taken |
| Ring of Indifference | Кольцо безразличия | -15% blunt damage taken |
| Ring of Cooling | Кольцо хлада | -25% fire damage taken |
| Ring of Tepidity | Кольцо тепла | -25% ice damage taken |
| Ring of Purification | Кольцо очищения | +100% poison resistance |
| Ring of Awareness | Кольцо настороженности | +40% sleep resistance |
| Ring of Insomnolence | Кольцо бессонницы | +100% sleep resistance |
| Ring of Desiccation | Кольцо иссушения | +100% drenched resistance |
| Ring of Repellency | Кольцо чистоты | +100% tarred resistance |
| Ring of Loquacity | Кольцо болтливости | +100% silence resistance |
| Ring of Pliancy | Кольцо податливости | +40% petrification resistance |
| Ring of Motility | Кольцо подвижности | +100% petrification resistance |
| Ring of Quenching | Кольцо закалки | +100% burning resistance |
| Ring of Thawing | Кольцо оттепели | +100% frozen resistance |
| Ring of Ambition | Кольцо устремлённости | +50% experience from enemies |
| Ring of Endeavor | Кольцо стараний | +50% discipline from enemies |
| Ring of Regeneration | Кольцо восстановления | +50 health per enemy defeated |
| Ring of Articulacy | Кольцо оратора | +15% spell casting speed |
| Ring of Recitation | Кольцо декламации | +25% spell casting speed<br>-20% max health |
| Ring of Resolution | Кольцо решимости | +100 knockdown and stagger resistance |
| Ring of Grit | Кольцо мужества | -25% stamina for shield blocks |
| Ring of Requital | Кольцо воздаяния | +15% to all your attack, physical and magick, for 10 s after a parry |
| Ring of Brawn | Кольцо атлетичности | +20% of the base strength with a load of up to 10 kg, +10% up to 20 kg |
| Ring of Benevolence | Кольцо благодати | at 25% health or less: heals 3% of max health per second |
| Ring of Recompense | Кольцо вознаграждения | at 25% health or less: +100% of the base strength (the number in brackets on the status screen) |
| Ring of Predominance | Кольцо превосходства | at full health: +100% of the base strength (the number in brackets on the status screen) |
| Ring of Disfavor | Кольцо немилости | in battle, enemies within 20 m gain up to +8 threat every 1 s |
| Ring of Quickening | Кольцо проворства | +10% stamina recovery speed |
| Ring of Vehemence | Кольцо бешенства | +100 knockdown power |
| Ring of Proximity | Кольцо близости | +30% bow attack strength within 5 m of the target, +20% within 10 m, +10% within 15 m |
| Ring of Gallantry | Кольцо отваги | -25% damage from hits from the front<br>+25% damage from hits from behind |
| Ring of Skullduggery | Кольцо надувательства | +20% damage when attacking from behind |
| Ring of Reassurance | Кольцо уверенности | +50% to all of a pawn's defense for 20 s after you help it up |
| Ring of Amplification | Кольцо преувеличения | +10% healing from items |
| Turquoise Ring | Бирюзовое кольцо | no number (the mod shows nothing) |
| Ring of Derision | Кольцо насмешки | every hit you land deals exactly 1 damage |
| Eternal Bond | Вечные узы | +10% affinity gain while worn |
| Ring of Assurance | Кольцо спокойствия | +10 defense<br>+10 magick defense |
| Ring of Insulation | Кольцо громостойкости | -30% lightning damage taken |
| Ring of Exorcism | Кольцо экзорцизма | +60% damage to: Lich, Wight, Death and 5 more |
| Ring of Dragonsbane | Кольцо драконьей погибели | +50% damage to: Lesser Dragon, Nex, Sacred Arbor Purgener, Volcanic Island Purgener, Vermund Purgener, Island Encampment Purgener and 3 more |
| Ring of Projection | Кольцо метательности | +50% damage with thrown objects<br>+100% damage with thrown explosives<br>+50% damage with thrown creatures |
| Ring of Imperception | Кольцо невидимости | at 30% health or less: an enemy's hit deals no damage, then enemies can't hurt you for 5 s<br>cooldown 180 s after that |
| Ring of Alleviation | Кольцо освобождения | +40% resistance to all 9 debilitations |
| Frostbright Ring | Морозное кольцо | +100% frozen resistance<br>+100% cold resistance (stamina loss) |
| Ring of Retaliation | Кольцо воздаяния | 10% chance when a blunt hit lands on you: the attacker is 35% slower for 4 s |
| Ring of Inversion | Кольцо преобразования | -50% base max stamina<br>+100% base max health |
| Ring of Reversal | Кольцо отмены | -120 health per second in battle; enemy hits heal you |
| Ring of Nocturnality | Кольцо лунатика | -5 health per second by day, +10 per second at night |
| Ring of Cunicular Curiosity | Кольцо любопытства | 20% chance of rabbits when you gather outdoors, out of battle |
| Ring of Master | Кольцо хозяина | with the Ring of Myrmidon on the pawn: your pawn is up at once, a hired one twice as fast |
| Ring of Rearrival | Кольцо возвращения | no number (the mod shows nothing) |
| Ring of Audacity | Кольцо храбрости | -120 health per second in battle while you land no hits<br>a hit stops the drain for 1 s, 0.3 s during Formless Feint<br>in battle weapon skills and blocks cost no stamina |
| Ring of Enervation | Кольцо бессилия | 20% of the stamina spent on a weapon skill comes back when its first hit lands |
| Ring of Serenity | Кольцо безмятежности | without pawns: +20% stamina recovery speed after you run out of it |
| Ring of Soliloquy | Кольцо монолога | without pawns: +20% spell casting speed |
| Ring of Offense | Кольцо нападения | without pawns: +20% of the base strength (the number in brackets on the status screen) |
| Ring of Spellcraft | Кольцо колдовства | without pawns: +20% of the base magick (the number in brackets on the status screen) |
| Ring of Sprinting | Кольцо бега | -20% stamina for sprinting without pawns |
| Ring of Preservation | Кольцо сохранности | without pawns: +20% to all your defense, physical and magick |
| Ring of Avarice | Кольцо алчности | +100% gold from enemies<br>-33% experience |
| Ring of Virtue | Кольцо бескорыстия | the rarest loot drops more often: a 5% chance becomes 5.4% |
| Ring of Brawling | Кольцо раздора | bare-handed: +50% of the base strength (the number in brackets on the status screen) |
| Ring of Toppling | Кольцо опрокидывания | bare-handed: +100% knockdown power |
| Ring of Evasion | Кольцо уклонения | no number (the mod shows nothing) |
| Ring of Demonsbane | Кольцо погибели демонов | +20% damage to: Barbatos and 1 more |
| Ring of Gliding | Кольцо воздушного планирования | jumping with the wind: up to +7% speed<br>throwing with the wind: up to +5% speed and power |
| Ring of Contingency | Кольцо возвращения | an enemy's fatal blow: 1 health is left, nothing hits you for 5 s, the ring breaks |
| Ring of Levity | Кольцо лёгкости | weight class -1, even when overburdened |
| Ring of Plunderage | Кольцо ограбления | Fighter, Mage, Sorcerer: 1.5% chance per normal hit to take a relic, once per enemy<br>Archer: 1.35% chance per normal hit to take a relic, once per enemy<br>Thief: 0.6% chance per normal hit to take a relic, once per enemy<br>Warrior: 2.7% chance per normal hit to take a relic, once per enemy<br>Mystic Spearhand: 1.2% chance per normal hit to take a relic, once per enemy<br>Magick Archer: 1.05% chance per normal hit to take a relic, once per enemy<br>Trickster: 3% chance per normal hit to take a relic, once per enemy<br>Warfarer: as the vocation of the weapon in hand |
| Ring of Rejuvenescence | Кольцо омоложения | Fighter: stamina per normal hit: the move's power × 20, at most 150 per melee combo, arrow or spell<br>Archer, Warrior: stamina per normal hit: the move's power × 10, at most 150 per melee combo, arrow or spell<br>Mage, Sorcerer: stamina per normal hit: the move's power × 50, at most 150 per melee combo, arrow or spell<br>Thief: stamina per normal hit: the move's power × 15, at most 100 per melee combo, arrow or spell<br>Mystic Spearhand: stamina per normal hit: the move's power × 15, at most 150 per melee combo, arrow or spell<br>Magick Archer: stamina per normal hit: the move's power × 20, at most 100 per melee combo, arrow or spell<br>Trickster: stamina per normal hit: the move's power × 2 000, at most 150 per melee combo, arrow or spell<br>Warfarer: as the vocation of the weapon in hand |
| Ring of Clarity | Кольцо ясности сознания | +100% fainting resistance |
| Ring of Wicked Appetite | Кольцо нечестивой жажды | the rarest loot drops more often: a 5% chance becomes 5.6%<br>becomes the Ring of Wicked Fare after 3 wins over Satanakia with it on |
| Ring of Wicked Fare | Кольцо нечестивой выгоды | the rarest loot drops more often: a 5% chance becomes 5.6%<br>extra loot tries per enemy that leaves any: 1<br>becomes the Ring of Wicked Feed after 6 wins over Satanakia with it on |
| Ring of Wicked Feed | Кольцо нечестивой ненасытности | the rarest loot drops more often: a 5% chance becomes 6.2%<br>extra loot tries per enemy that leaves any: 2<br>becomes the Ring of Wicked Feast after 15 wins over Satanakia with it on |
| Ring of Wicked Feast | Кольцо нечестивого пира | the rarest loot drops more often: a 5% chance becomes 6.6%<br>extra loot tries per enemy that leaves any: 3<br>becomes the Ring of Wicked Glut after 50 wins over Satanakia with it on |
| Ring of Wicked Glut | Кольцо нечестивой жадности | the rarest loot drops more often: a 5% chance becomes 7.3%<br>extra loot tries per enemy that leaves any: 4<br>becomes the Ring of Wicked Gore after 100 wins over Satanakia with it on |
| Ring of Wicked Gore | Кольцо нечестивой крови | the rarest loot drops more often: a 5% chance becomes 9.5%<br>extra loot tries per enemy that leaves any: 5 |
| Ring of Myrmidon | Кольцо наёмника | with the Ring of Master on you: your pawn is up at once, a hired one twice as fast |

## Weapons and armor

Only the pieces whose card in the game leaves a number out; what the card shows is not repeated here. The abilities of appraised pieces are not covered.

### Weapons with a rule of their own

| English name | Russian name | What it gives |
|---|---|---|
| Dragon's Dogma | Драконья догма | each hit on a living enemy: +5% of the base strength (the number in brackets on the status screen)<br>at most +100% in one run of hits; any damage you take ends the run |
| Dragon's Bite | Укус дракона | at 25% health or less: +300% of the base strength (the number in brackets on the status screen) |
| Dowsing Spikes | Шипы кладоискателя | glow within 20 m of treasure, faster the closer it is |
| Legion's Might | Мощь легиона | no number (the mod shows nothing) |
| Caged Fury | Пленённая ярость | at 90% health or more: +50% of the base magick (the number in brackets on the status screen) |
| Medusan Spellbow | Магический лук Горгоны | +300% experience from enemies the wielder defeats<br>stamina use ×5, except for running, climbing, carrying and a drawn bow |
| Militant Dove | Голубь войны | +150 health per second while you stand still<br>+150% damage to you |
| Lindworm Fang | Змееклык | each hit on a living enemy: +3.4% of the base strength (the number in brackets on the status screen)<br>at most +100% in one run of hits; any damage you take ends the run |
| Whimsical Daydream | Причудливый сон | a hit gives 100 gold with a 15% chance, 1 000 with 2%, 50 000 with 0.1%<br>after 3 000 gold from one enemy: 10 at a time |
| Daughter of the Evening | Дочь заката | blocking a petrifying hit: +200 petrification buildup on the attacker |

### Weapons against one kind of enemy

| English name | Russian name | What it gives |
|---|---|---|
| Bane of Bones | Костолом | +150% damage to skeletons<br>a hit adds 100 × the move's factor to the enemy's stun buildup |
| Labyrinthus | Лабиринт | +150% damage to minotaurs<br>a hit adds 100 × the move's factor to the enemy's stun buildup |
| Ogresbane | Погибель огров | +150% damage to ogres |
| Eyecrusher | Глазодавилка | +150% damage to cyclopes<br>a hit adds 200 × the move's factor to the enemy's stun buildup |
| Dragon's Flight | Полёт дракона | +150% damage to dragons<br>a hit adds 150 × the move's factor to the enemy's stun buildup |
| Peltflayers | Свежеватели | +150% damage to wolves |
| Bardiche Daggers | Кинжалы-бердыши | +150% damage to humanoids |
| Goblin Bane | Погибель гоблинов | +150% damage to goblins |
| Darkening Storm | Темнеющий шторм | +150% damage to griffins |
| Repeller Bow | Отражающий лук | +150% damage to chimeras |
| Predator | Хищник | +150% damage to harpies |
| Metered Catharsis | Меритель веков | +150% damage to humanoids |
| Grianmhar | Солнцепёк | +150% damage to dragons |
| Fool's Prize | Трофей глупца | +150% damage to goblins |
| Tail Trimmer | Хвосторез | +150% damage to saurians |

### Maces and hammers that stun

Bane of Bones, Labyrinthus, Eyecrusher and Dragon's Flight above stun too.

| English name | Russian name | What it gives |
|---|---|---|
| Molten Fury | Кипящая ярость | a hit adds 100 × the move's factor to the enemy's stun buildup |
| The Exalted | Величие | a hit adds 100 × the move's factor to the enemy's stun buildup |
| Threaded Cudgel | Дубина с резьбой | a hit adds 100 × the move's factor to the enemy's stun buildup |
| Steel Urchin | Стальной ёж | a hit adds 150 × the move's factor to the enemy's stun buildup |
| Cinderspine | Пепельный хребет | a hit adds 150 × the move's factor to the enemy's stun buildup |
| Black Matter | Чёрная материя | a hit adds 150 × the move's factor to the enemy's stun buildup |

### Armor

| English name | Russian name | What it gives |
|---|---|---|
| Glory Laurel | Лавры славы | -5% damage taken from the enemies of the Lost Rites |
| Thorns of Agony | Шипы агонии | -5% damage taken from the enemies of the Lost Rites |
| Wyrmhorne Helm | Змиерогий шлем | -5% damage taken from the enemies of the Lost Rites |
| Horns of Moloch | Рога Молоха | -5% damage taken from the enemies of the Lost Rites |
| Ophidian Diadem | Офидианская диадема | -5% damage taken from the enemies of the Lost Rites |
| Crown of Blades | Корона клинков | -5% damage taken from the enemies of the Lost Rites |
| Azurequill Circlet | Перистая лазурная диадема | -5% damage taken from the enemies of the Lost Rites |
| Glasrew Galea | Шелом измороси | -5% damage taken from the enemies of the Lost Rites |
| Canopy of Plenty | Крона изобилия | -5% damage taken from the enemies of the Lost Rites |
| Geirolul's Helm | Шлем Гейрорул | -5% damage taken from the enemies of the Lost Rites |
| Band of Dunscaith | Обруч Данскейта | -5% damage taken from the enemies of the Lost Rites |
| Mystic Eye | Мистическое око | -5% damage taken from the enemies of the Lost Rites |
| Crown of the Mad Sovran | Корона Владыки Безумного | -5% damage taken from the enemies of the Lost Rites |
| Triumpher's Guerdon | Награда победителя | -10% damage taken from the enemies of the Lost Rites |
| Allegoric Plate | Латы иноречия | -10% damage taken from the enemies of the Lost Rites |
| Kibisis Coat | Плащ из кожи горгоны | -10% damage taken from the enemies of the Lost Rites |
| Lex Talionis | Око за око | -10% damage taken from the enemies of the Lost Rites |
| Catamount Jacket | Дублет пумы | -10% damage taken from the enemies of the Lost Rites |
| Wyrmscale Cuirass | Змиечешуйчатая кираса | -10% damage taken from the enemies of the Lost Rites |
| Circumventor's Burthen | Бремя защитника | -10% damage taken from the enemies of the Lost Rites |
| Eldritch Threnody | Жуткий плач | -10% damage taken from the enemies of the Lost Rites |
| Dragonscoil Harness | Драконья сбруя | -10% damage taken from the enemies of the Lost Rites |
| Sovran's Plate | Латы Владыки | +5 kg max carry weight |
| Plate of the Mad Sovran | Латы Владыки Безумного | +200 max health<br>-10% damage taken from the enemies of the Lost Rites |
| Meteoric Cuisses | Метеоритные набедренники | -5% damage taken from the enemies of the Lost Rites |
| Steelsilk Sabatons | Сталешёлковые сабатоны | -5% damage taken from the enemies of the Lost Rites |
| Sanctified Boots | Освящённые сапоги | -5% damage taken from the enemies of the Lost Rites |
| Wildskirl Breeches | Штаны дикого воя | -5% damage taken from the enemies of the Lost Rites |
| Reaper's Tread | Поступь жнеца | -5% damage taken from the enemies of the Lost Rites |
| Insidiator's Boots | Сапоги предателя | -5% damage taken from the enemies of the Lost Rites |
| Pyrolytic Cloth | Антрацитовая ткань | -5% damage taken from the enemies of the Lost Rites |
| Greaves of the Mad Sovran | Наголенники Владыки Безумного | +90 max stamina<br>-5% damage taken from the enemies of the Lost Rites |
| Padarn's Wrap | Двуслойный саронг | -5% damage taken from the enemies of the Lost Rites |
| Fleetstride Cuisses | Набедренник стремительного шага | -5% damage taken from the enemies of the Lost Rites |
| Archaic Boots | Древние ботинки | -5% damage taken from the enemies of the Lost Rites |
| Staunch Sabatons | Сабатоны наступления | -5% damage taken from the enemies of the Lost Rites |
| Sovran's Greaves | Наголенники Владыки | +5 kg max carry weight |
