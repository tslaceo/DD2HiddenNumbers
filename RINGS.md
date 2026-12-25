# Rings, augments, weapons, armor and food

Every ring and augment Hidden Numbers knows (90 rings, 52 augments), the 68 weapons and pieces of armor whose card in the game leaves a number out, the 115 kinds of food, potions, extracts and forgeries that do something in numbers, the camp meals, and what each of them gives. In the game the mod shows only short rows, a name and a number ("Max Health +200"), because the game's description above them already says what the thing does; here it is in whole sentences. The names are the game's, in English and Russian. The numbers are the game's own, at game version 4.2.0.0. The mod reads almost all of them from the game's tables while you play; a few are written into it instead, because the game keeps them in its code or in a place the mod does not read: Detection's distances, Enlightenment's one extra item, the attention and the distance of the Ring of Disfavor, the 1 damage of the Ring of Derision, the 1 health of the Ring of Contingency, the one level of Weight Carried of the Ring of Levity, the 100% of the Ring of Reversal's healing, the enemies the Rings of Exorcism, Dragonsbane and Demonsbane work on, how much faster a pawn is revived with the Rings of Master and Myrmidon, the name of the enemies a weapon is made against, which meal a meat makes, what a piece of food turns into, and that a counterfeit is one. Where something adds a share of a base stat, the row in the game says what that comes to for the character on the screen ("Defense +159" at the guild, "Strength without Pawns +84" on a ring's card); here the line points to the number in brackets on the status screen instead. A ring whose numbers depend on the vocation shows them for each vocation; a Warfarer counts as the vocation of the weapon in hand.

What each number does was settled one of four ways: a developers' note or a field name in the game's data; a check in the game; [Clear Effect Descriptions](https://www.nexusmods.com/dragonsdogma2/mods/314) and [Better Better Item Description](https://www.nexusmods.com/dragonsdogma2/mods/338) both reading it the same way; or, for the lines that used to carry ≈ or ? here and for several that turned out wrong, the game's own code, read at the same version to see what it does with the number. Read from the code is not the same as tried in a fight. Checked in the game: the Ring of Quickening, the Ring of Reversal's drain, the Ring of Enervation's return and, by the clock, the poison of rotten food. Fortuity's chances of extra gold and meat, the steps of the Ring of Brawn and the Ring of Proximity, the Ring of Disfavor's attention, Detection's distances and the numbers of the weapons, the armor and the food were read in the running game. An Aged Beast-Steak was cooked: the game then had its +15% attack and defense, -15% stamina cost and +30 chilled resistance, and its time ran by the clock.

If the game does something else than a line here says, [tell me](https://github.com/tslaceo/DD2HiddenNumbers#help-check-the-hidden-stats).

## What the lines leave out

- Ring of Requital and Ring of Reassurance: they multiply all of the attack or defense, weapon and armor included, not only the base stat. A character holds one of the two bonuses at a time, the last one given. A Fighter's perfect block starts the Ring of Requital too, not only a deflect.
- Ring of Preservation: the same, all of the defense. Only for the Arisen, and only without pawns.
- Ring of Contingency: it answers an enemy's blow, not a fall or the weather.
- Ring of Imperception: the 30% are of the full max health, the grey part included; the hit that sets it off already deals nothing. The 180 seconds start when the 5 seconds are over. It does not hide anyone.
- Ring of Benevolence: the 25% and the 3% are of the max health as it is now, without the grey part. It heals for as long as you are that low, and no big hit is needed.
- Ring of Gallantry: it counts every hit, near or far; the front is the half circle before you.
- Ring of Disfavor: for comparison, the Warrior's Bellow draws 300 attention at once and the Fighter's Shield Summons 50.
- Mettle, Apotropaism and the Rings of Resiliency, Conservation and Assurance: in the game a second row says how much less damage you take with the bonus. That cut depends on your whole defense, with the base in it counted by half, and not on the enemy: the more you already have, the less the same bonus cuts.
- Rings of Articulacy, Recitation and Soliloquy: a spell cast 15, 25 or 20% faster takes 13, 20 or 17% less time.
- Ring of Serenity: it works from the moment your stamina runs out until you have your breath back, not on every refill.
- Ring of Virtue and the Wicked rings: the bonus goes to the weight of the rarest material in an enemy's table, so it is not added to the chance: 5% becomes 5.4% with the Ring of Virtue and 9.5% with the Ring of Wicked Gore. One such ring works for the whole party. A Wicked ring turns into the next one by wins over Satanachia while it is worn, counted anew for each; the stronger Satanachia counts as 3 wins. The row in the game says how many are left.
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
- Unconscious buildup: the number is the weapon's own, and each move multiplies it by a factor of its own.
- Armor against the Lost Rites: it counts for every enemy there, and the pieces add up: body, legs and head together -20%. The Russian game calls the place by two names, the mod by one of them.
- Triumpher's Guerdon, Lex Talionis and Circumventor's Burthen: they raise knockdown resistance by 200, 170 and 90 too. The card has that in its own number already.
- Food heals points, not a share of your health; only the Regeneration Elixir gives a share. The numbers are the thing's own: healing bonuses, such as Beatitude's +10%, are not in them.
- Food that turns: a day is 48 minutes of play, and time slept through counts too. The days here are a fresh piece's. The row in the game says how long the very piece under the cursor has left, in days and hours of the game, and how many of a stack turn first when they were not picked up together. In the storage chest and in the cold food does not age. With Stasis it lasts a third longer, and the row counts that in.
- Poison of rotten food: it takes 1.5% every 180 frames, which is every 3 seconds. The row in the game says what that comes to in a second for the character on the screen, 0.5% of the full max health. It goes on for up to 54,000 frames, 15 minutes, unless it is cured.
- Extracts, Fruit Wine and Newt Liqueur: one of them works at a time, the next one takes the place of the one before. A camp meal adds to them. Perpetuation makes them last 20% longer.
- Medicine that only cures, such as the Detoxifying Decoction, has no row: its card says all of it.

## Augments

### Fighter

| English name | Russian name | What it gives |
|---|---|---|
| Provocation | Провокация | +100% constant enemy attention |
| Mettle | Стойкость | +45 and +30% of the base defense (the number in brackets on the status screen) |
| Thew | Мускулатура | +10 kg max carry weight |
| Dominion | Господство | +2 s holding a lifted enemy<br>+2 s holding a pinned enemy |
| Diligence | Упорство | -0.3 s recovery time when downed<br>-1 s recovery time when crawling |

### Archer

| English name | Russian name | What it gives |
|---|---|---|
| Ambuscade | Засада | +10% damage to enemies not in a combat stance |
| Endurance | Закалка | +150 max stamina |
| Radiance | Яркость | -34% lantern oil use<br>lantern light ×2 |
| Lethality | Летальность | +5% damage to weak points |
| Avidity | Резвость | +10% climbing speed on cliffs<br>+10% climbing speed on enemies |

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
| Subtlety | Хитрость | -15% constant enemy attention |
| Gratification | Благодарность | +4% health per kill |
| Poise | Равновесие | -20% stamina cost while grabbed by an enemy |
| Vigor | Бодрость | -15% stamina cost while clinging to or pinning an enemy |
| Verve | Пылкость | +30 strength |

### Warrior

| English name | Russian name | What it gives |
|---|---|---|
| Vitality | Жизненная сила | +200 max health |
| Impact | Импульс | +50% push and pull power while grappling |
| Pertinacity | Упрямство | +30% guard-breaking power |
| Dominance | Доминирование | +15% knockdown power |
| Intrepidity | Бесстрашие | -5% loss gauge buildup (the max health lost to damage, the grey part of the gauge) |

### Sorcerer

| English name | Russian name | What it gives |
|---|---|---|
| Asperity | Грубость | +20% debilitation buildup on enemies from your attacks |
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
| Athleticism | Атлетизм | -10% stamina cost when dashing |

### Magick Archer

| English name | Russian name | What it gives |
|---|---|---|
| Sustainment | Устойчивость | +30 defense and magick defense for pawns |
| Voracity | Ненасытность | +10% stamina per kill |
| Prolificity | Рог изобилия | +1 percentage point of loot chance from smaller enemies |
| Ascendancy | Господство | +30 strength and magick for pawns |
| Amelioration | Реанимация | -1 s to revive a fallen pawn |

### Trickster

| English name | Russian name | What it gives |
|---|---|---|
| Detection | Обнаружение | signals the nearest rare item from 60 m, faster from 30, 15 and 4 m |
| Enlightenment | Просветление | 15% chance of +1 item when combining |
| Fugacity | Мимолётность | -65% chance of an ambush at camp or on an oxcart |
| Obfuscation | Затемнение | -15% enemy sight while you are not in a combat stance |
| Allure | Очарование | +10% affinity gain |

### Warfarer

| English name | Russian name | What it gives |
|---|---|---|
| Zeal | Энтузиазм | -5% stamina cost of weapon skills |
| Dynamism | Динамизм | Weight Carried status when moving: -1 |
| Advertence | Внимательность | no number (the mod shows nothing) |
| Fortuity | Везение | 50% chance of extra gold from chests and the like: 100 to 10 000<br>20% chance of meat from certain monsters and animals |
| Lupinity | Волчья суть | with a hound nearby: -60% stamina cost of dashing, and of jumps out of a dash when not in battle |
| Generosity | Щедрость | pawns within 10 m get 30% of a restorative's effect |
| Proficiency | Мастерство | -15% stamina cost of Dark Arisen skills, the third form that some appraised gear gives a weapon skill |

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
| Ring of Indifference | Кольцо безразличия | -15% strike damage taken |
| Ring of Cooling | Кольцо хлада | -25% fire damage taken |
| Ring of Tepidity | Кольцо тепла | -25% ice damage taken |
| Ring of Purification | Кольцо очищения | +100% blighted resistance |
| Ring of Awareness | Кольцо настороженности | +40% sleep resistance |
| Ring of Insomnolence | Кольцо бессонницы | +100% sleep resistance |
| Ring of Desiccation | Кольцо иссушения | +100% drenched resistance |
| Ring of Repellency | Кольцо чистоты | +100% tarred resistance |
| Ring of Loquacity | Кольцо болтливости | +100% silence resistance |
| Ring of Pliancy | Кольцо податливости | +40% petrification resistance |
| Ring of Motility | Кольцо подвижности | +100% petrification resistance |
| Ring of Quenching | Кольцо закалки | +100% caught fire resistance |
| Ring of Thawing | Кольцо оттепели | +100% ice-bound resistance |
| Ring of Ambition | Кольцо устремлённости | +50% experience from enemies |
| Ring of Endeavor | Кольцо стараний | +50% discipline from enemies |
| Ring of Regeneration | Кольцо восстановления | +50 health per kill |
| Ring of Articulacy | Кольцо оратора | +15% spell casting speed |
| Ring of Recitation | Кольцо декламации | +25% spell casting speed<br>-20% max health |
| Ring of Resolution | Кольцо решимости | +100 knockdown and stagger resistance |
| Ring of Grit | Кольцо мужества | -25% stamina cost of shield blocks |
| Ring of Requital | Кольцо воздаяния | +15% to all your attack, physical and magick, for 10 s after a deflect |
| Ring of Brawn | Кольцо атлетичности | +20% of the base strength with a load of up to 10 kg, +10% up to 20 kg |
| Ring of Benevolence | Кольцо благодати | at 25% health or less: heals 3% of max health per second |
| Ring of Recompense | Кольцо вознаграждения | at 25% health or less: +100% of the base strength (the number in brackets on the status screen) |
| Ring of Predominance | Кольцо превосходства | at full health: +100% of the base strength (the number in brackets on the status screen) |
| Ring of Disfavor | Кольцо немилости | in battle, up to +8 attention from enemies within 20 m every 1 s |
| Ring of Quickening | Кольцо проворства | +10% stamina recovery speed |
| Ring of Vehemence | Кольцо бешенства | +100 knockdown power |
| Ring of Proximity | Кольцо близости | +30% bow attack strength within 5 m of the target, +20% within 10 m, +10% within 15 m |
| Ring of Gallantry | Кольцо отваги | -25% damage taken from the front<br>+25% damage taken from behind |
| Ring of Skullduggery | Кольцо надувательства | +20% damage dealt when attacking from behind |
| Ring of Reassurance | Кольцо уверенности | +50% to all of a pawn's defense for 20 s after you revive it |
| Ring of Amplification | Кольцо преувеличения | +10% healing from items |
| Turquoise Ring | Бирюзовое кольцо | no number (the mod shows nothing) |
| Ring of Derision | Кольцо насмешки | every hit you land deals exactly 1 damage |
| Eternal Bond | Вечные узы | +10% affinity gain while worn |
| Ring of Assurance | Кольцо спокойствия | +10 defense<br>+10 magick defense |
| Ring of Insulation | Кольцо громостойкости | -30% lightning damage taken |
| Ring of Exorcism | Кольцо экзорцизма | +60% damage to: Undead, Skeletons, Ghouls, Phantoms, Phantasms, Specters, Wisps, Dullahans, Liches, Wights, Death |
| Ring of Dragonsbane | Кольцо драконьей погибели | +50% damage to: Drakes, Lesser Dragons, Dragons, Fimbl, Nex, all Purgeners |
| Ring of Projection | Кольцо метательности | +50% damage with thrown objects<br>+100% damage with thrown explosives<br>+50% damage with thrown creatures |
| Ring of Imperception | Кольцо невидимости | at 30% health or less: an enemy's hit deals no damage, then enemies can't hurt you for 5 s<br>cooldown 180 s after that |
| Ring of Alleviation | Кольцо освобождения | +40% resistance to all 9 debilitations |
| Frostbright Ring | Морозное кольцо | +100% ice-bound resistance<br>+100% chilled resistance (stamina loss) |
| Ring of Retaliation | Кольцо воздаяния | 10% chance when you are hit with a strike attack: the attacker is 35% slower for 4 s |
| Ring of Inversion | Кольцо преобразования | -50% base max stamina<br>+100% base max health |
| Ring of Reversal | Кольцо отмены | -120 health per second in battle; enemy hits heal you |
| Ring of Nocturnality | Кольцо лунатика | -5 health per second by day, +10 per second at night |
| Ring of Cunicular Curiosity | Кольцо любопытства | 20% chance of rabbits when you gather outdoors, out of battle |
| Ring of Master | Кольцо хозяина | with the Ring of Myrmidon on the pawn: your main pawn is revived at once, a support pawn twice as fast |
| Ring of Rearrival | Кольцо возвращения | no number (the mod shows nothing) |
| Ring of Audacity | Кольцо храбрости | -120 health per second in battle while you land no hits<br>a hit stops the drain for 1 s, 0.3 s during Formless Feint<br>in battle weapon skills and blocks cost no stamina |
| Ring of Enervation | Кольцо бессилия | 20% of the stamina spent on a weapon skill comes back when its first hit lands |
| Ring of Serenity | Кольцо безмятежности | without pawns: +20% stamina recovery speed after you run out of it |
| Ring of Soliloquy | Кольцо монолога | without pawns: +20% spell casting speed |
| Ring of Offense | Кольцо нападения | without pawns: +20% of the base strength (the number in brackets on the status screen) |
| Ring of Spellcraft | Кольцо колдовства | without pawns: +20% of the base magick (the number in brackets on the status screen) |
| Ring of Sprinting | Кольцо бега | -20% stamina cost of dashing without pawns |
| Ring of Preservation | Кольцо сохранности | without pawns: +20% to all your defense, physical and magick |
| Ring of Avarice | Кольцо алчности | +100% gold from enemies<br>-33% experience |
| Ring of Virtue | Кольцо бескорыстия | rare materials drop more often: a 5% chance becomes 5.4% |
| Ring of Brawling | Кольцо раздора | bare-handed: +50% of the base strength (the number in brackets on the status screen) |
| Ring of Toppling | Кольцо опрокидывания | bare-handed: +100% knockdown power |
| Ring of Evasion | Кольцо уклонения | no number (the mod shows nothing) |
| Ring of Demonsbane | Кольцо погибели демонов | +20% damage to: Barbatos, Satanachia, Lesser Demons |
| Ring of Gliding | Кольцо воздушного планирования | jumping with the wind: up to +7% speed<br>throwing with the wind: up to +5% speed and power |
| Ring of Contingency | Кольцо возвращения | an enemy's fatal blow: 1 health is left, nothing hits you for 5 s, the ring breaks |
| Ring of Levity | Кольцо лёгкости | Weight Carried status -1, even when overburdened |
| Ring of Plunderage | Кольцо ограбления | Fighter, Mage, Sorcerer: 1.5% chance per standard attack hit to take spoils, once per enemy<br>Archer: 1.35% chance per standard attack hit to take spoils, once per enemy<br>Thief: 0.6% chance per standard attack hit to take spoils, once per enemy<br>Warrior: 2.7% chance per standard attack hit to take spoils, once per enemy<br>Mystic Spearhand: 1.2% chance per standard attack hit to take spoils, once per enemy<br>Magick Archer: 1.05% chance per standard attack hit to take spoils, once per enemy<br>Trickster: 3% chance per standard attack hit to take spoils, once per enemy<br>Warfarer: as the vocation of the weapon in hand |
| Ring of Rejuvenescence | Кольцо омоложения | Fighter: stamina per standard attack hit: the move's power × 20, at most 150 per melee combo, arrow or spell<br>Archer, Warrior: stamina per standard attack hit: the move's power × 10, at most 150 per melee combo, arrow or spell<br>Mage, Sorcerer: stamina per standard attack hit: the move's power × 50, at most 150 per melee combo, arrow or spell<br>Thief: stamina per standard attack hit: the move's power × 15, at most 100 per melee combo, arrow or spell<br>Mystic Spearhand: stamina per standard attack hit: the move's power × 15, at most 150 per melee combo, arrow or spell<br>Magick Archer: stamina per standard attack hit: the move's power × 20, at most 100 per melee combo, arrow or spell<br>Trickster: stamina per standard attack hit: the move's power × 2 000, at most 150 per melee combo, arrow or spell<br>Warfarer: as the vocation of the weapon in hand |
| Ring of Clarity | Кольцо ясности сознания | +100% unconsciousness resistance |
| Ring of Wicked Appetite | Кольцо нечестивой жажды | rare materials drop more often: a 5% chance becomes 5.6%<br>becomes the Ring of Wicked Fare after 3 wins over Satanachia with it on |
| Ring of Wicked Fare | Кольцо нечестивой выгоды | rare materials drop more often: a 5% chance becomes 5.6%<br>extra loot rolls per enemy that leaves any: 1<br>becomes the Ring of Wicked Feed after 6 wins over Satanachia with it on |
| Ring of Wicked Feed | Кольцо нечестивой ненасытности | rare materials drop more often: a 5% chance becomes 6.2%<br>extra loot rolls per enemy that leaves any: 2<br>becomes the Ring of Wicked Feast after 15 wins over Satanachia with it on |
| Ring of Wicked Feast | Кольцо нечестивого пира | rare materials drop more often: a 5% chance becomes 6.6%<br>extra loot rolls per enemy that leaves any: 3<br>becomes the Ring of Wicked Glut after 50 wins over Satanachia with it on |
| Ring of Wicked Glut | Кольцо нечестивой жадности | rare materials drop more often: a 5% chance becomes 7.3%<br>extra loot rolls per enemy that leaves any: 4<br>becomes the Ring of Wicked Gore after 100 wins over Satanachia with it on |
| Ring of Wicked Gore | Кольцо нечестивой крови | rare materials drop more often: a 5% chance becomes 9.5%<br>extra loot rolls per enemy that leaves any: 5 |
| Ring of Myrmidon | Кольцо наёмника | with the Ring of Master on you: your main pawn is revived at once, a support pawn twice as fast |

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
| Medusan Spellbow | Магический лук Горгоны | +300% experience from enemies the wielder defeats<br>stamina cost ×5, except for running, climbing, carrying and a drawn bow |
| Militant Dove | Голубь войны | +150 health per second while you stand still<br>+150% damage taken |
| Lindworm Fang | Змееклык | each hit on a living enemy: +3.4% of the base strength (the number in brackets on the status screen)<br>at most +100% in one run of hits; any damage you take ends the run |
| Whimsical Daydream | Причудливый сон | a hit gives 100 gold with a 15% chance, 1 000 with 2%, 50 000 with 0.1%<br>after 3 000 gold from one enemy: 10 at a time |
| Daughter of the Evening | Дочь заката | blocking a petrifying hit: +200 petrification buildup on the attacker |

### Weapons against one kind of enemy

| English name | Russian name | What it gives |
|---|---|---|
| Bane of Bones | Костолом | +150% damage to skeletons<br>a hit adds 100 × the move's factor to the enemy's unconscious buildup |
| Labyrinthus | Лабиринт | +150% damage to minotaurs<br>a hit adds 100 × the move's factor to the enemy's unconscious buildup |
| Ogresbane | Погибель огров | +150% damage to ogres |
| Eyecrusher | Глазодавилка | +150% damage to cyclopes<br>a hit adds 200 × the move's factor to the enemy's unconscious buildup |
| Dragon's Flight | Полёт дракона | +150% damage to dragons<br>a hit adds 150 × the move's factor to the enemy's unconscious buildup |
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

### Maces and hammers that knock out

Bane of Bones, Labyrinthus, Eyecrusher and Dragon's Flight above do too.

| English name | Russian name | What it gives |
|---|---|---|
| Molten Fury | Кипящая ярость | a hit adds 100 × the move's factor to the enemy's unconscious buildup |
| The Exalted | Величие | a hit adds 100 × the move's factor to the enemy's unconscious buildup |
| Threaded Cudgel | Дубина с резьбой | a hit adds 100 × the move's factor to the enemy's unconscious buildup |
| Steel Urchin | Стальной ёж | a hit adds 150 × the move's factor to the enemy's unconscious buildup |
| Cinderspine | Пепельный хребет | a hit adds 150 × the move's factor to the enemy's unconscious buildup |
| Black Matter | Чёрная материя | a hit adds 150 × the move's factor to the enemy's unconscious buildup |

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

## Food, potions and extracts

### Fruit, vegetables, fish and meat

| English name | Russian name | What it gives |
|---|---|---|
| Apple | Яблоко | +80 health<br>after 3 days it gives +200 health |
| Ripened Apple | Спелое яблоко | +200 health<br>after 2 days it gives +40 health and poison |
| Rotten Apple | Гнилое яблоко | +40 health<br>poisons: -1.5% of the full max health every 3 s, up to 15 min |
| Grapes | Виноград | +80 health<br>after 3 days it gives +200 health |
| Ripened Grapes | Спелый виноград | +200 health<br>after 2 days it gives +40 health and poison |
| Rotten Grapes | Гнилой виноград | +40 health<br>poisons: -1.5% of the full max health every 3 s, up to 15 min |
| Quince | Айва | +80 health<br>after 3 days it gives +200 health |
| Ripened Quince | Спелая айва | +200 health<br>after 2 days it gives +40 health and poison |
| Rotten Quince | Гнилая айва | +40 health<br>poisons: -1.5% of the full max health every 3 s, up to 15 min |
| Fig | Инжир | +90 health<br>after 3 days it gives +210 health |
| Ripened Fig | Спелый инжир | +210 health<br>after 2 days it gives +45 health and poison |
| Rotten Fig | Гнилой инжир | +45 health<br>poisons: -1.5% of the full max health every 3 s, up to 15 min |
| Raspberry | Малина | +70 health<br>after 3 days it gives +160 health |
| Ripened Raspberry | Спелая малина | +160 health<br>after 2 days it gives +35 health and poison |
| Rotten Raspberry | Гнилая малина | +35 health<br>poisons: -1.5% of the full max health every 3 s, up to 15 min |
| Cranberry | Клюква | +70 health<br>after 3 days it gives +160 health |
| Ripened Cranberry | Спелая клюква | +160 health<br>after 2 days it gives +35 health and poison |
| Rotten Cranberry | Гнилая клюква | +35 health<br>poisons: -1.5% of the full max health every 3 s, up to 15 min |
| Blueberry | Голубика | +70 health<br>after 3 days it gives +160 health |
| Ripened Blueberry | Спелая голубика | +160 health<br>after 2 days it gives +35 health and poison |
| Rotten Blueberry | Гнилая голубика | +35 health<br>poisons: -1.5% of the full max health every 3 s, up to 15 min |
| Strawberry | Земляника | +70 health<br>after 3 days it gives +160 health |
| Ripened Strawberry | Спелая земляника | +160 health<br>after 2 days it gives +35 health and poison |
| Rotten Strawberry | Гнилая земляника | +35 health<br>poisons: -1.5% of the full max health every 3 s, up to 15 min |
| Scrag of Beast | Ошеек животного | +110 health<br>after 2 days it gives +230 health<br>as a camp meal: +5% to all attack and defense |
| Aged Scrag of Beast | Выдержанный ошеек животного | +230 health<br>after 1 day it gives +55 health and poison<br>as a camp meal: +10% to all attack and defense |
| Rotten Scrag of Beast | Гнилой ошеек дикого животного | +55 health<br>poisons: -1.5% of the full max health every 3 s, up to 15 min<br>as a camp meal: +2% to all attack and defense |
| Beast-Steak | Вырезка зверя | +160 health<br>after 2 days it gives +300 health<br>as a camp meal: +10% to all attack and defense |
| Aged Beast-Steak | Выдержанная вырезка зверя | +300 health<br>after 1 day it gives +55 health and poison<br>as a camp meal: +15% to all attack and defense |
| Rotten Beast-Steak | Гнилая вырезка зверя | +55 health<br>poisons: -1.5% of the full max health every 3 s, up to 15 min<br>as a camp meal: +2% to all attack and defense |
| Shorefish | Окунь | +110 health<br>after 2 days it gives +210 health |
| Aged Shorefish | Выдержанный окунь | +210 health<br>after 1 day it gives +55 health and poison |
| Rotten Shorefish | Гнилой окунь | +55 health<br>poisons: -1.5% of the full max health every 3 s, up to 15 min |
| Tideswimmer | Приливник | +120 health<br>after 2 days it gives +230 health |
| Aged Tideswimmer | Выдержанный приливник | +230 health<br>after 1 day it gives +55 health and poison |
| Rotten Tideswimmer | Гнилой приливник | +55 health<br>poisons: -1.5% of the full max health every 3 s, up to 15 min |
| Norgan Salmon | Норганский лосось | +200 health<br>after 3 days it gives +400 health |
| Aged Norgan Salmon | Выдержанный норганский лосось | +400 health<br>after 2 days it gives +50 health and poison |
| Rotten Norgan Salmon | Тухлый норганский лосось | +50 health<br>poisons: -1.5% of the full max health every 3 s, up to 15 min |
| Alpine Hare Meat | Мясо зайца-беляка | +50 health<br>after 3 days it gives +100 health<br>as a camp meal: +5% to all attack and defense |
| Aged Alpine Hare Meat | Выдержанное мясо зайца-беляка | +100 health<br>after 2 days it gives +25 health and poison<br>as a camp meal: +10% to all attack and defense |
| Rotten Alpine Hare Meat | Тухлое мясо зайца-беляка | +25 health<br>poisons: -1.5% of the full max health every 3 s, up to 15 min<br>as a camp meal: +2% to all attack and defense |
| Harspud | Картофель | +150 stamina<br>after 3 days it gives +300 stamina |
| Ripened Harspud | Спелый картофель | +300 stamina<br>after 2 days it gives +70 stamina and poison |
| Rotten Harspud | Гнилой картофель | +70 stamina<br>poisons: -1.5% of the full max health every 3 s, up to 15 min |
| Princess Harspud | Королевский картофель | +200 stamina<br>after 3 days it gives +350 stamina |
| Ripened Princess Harspud | Спелый королевский картофель | +350 stamina<br>after 2 days it gives +70 stamina and poison |
| Rotten Princess Harspud | Гнилой королевский картофель | +70 stamina<br>poisons: -1.5% of the full max health every 3 s, up to 15 min |
| Boreal Tuber | Северный клубень | +100 stamina<br>after 3 days it gives +300 stamina |
| Ripened Boreal Tuber | Спелый северный клубень | +300 stamina<br>after 2 days it gives +70 stamina and poison |
| Rotten Boreal Tuber | Гнилой северный клубень | +70 stamina<br>poisons: -1.5% of the full max health every 3 s, up to 15 min |
| Rotten Soft-Boiled Egg | Тухлое яйцо всмятку | +10 health<br>poisons: -1.5% of the full max health every 3 s, up to 15 min<br>-10% stamina recovery speed for 5 min |

### Dried food and roborants

| English name | Russian name | What it gives |
|---|---|---|
| Dried Fruit | Сухофрукт | +250 health |
| Nomad's Dried Fruit | Сухофрукт кочевника | +500 health |
| Fruit Roborant | Фруктовые пилюли | +550 health |
| Fine Fruit Roborant | Хорошие фруктовые пилюли | +900 health |
| Dried Meat | Вяленое мясо | +300 health<br>as a camp meal: +5% to all attack and defense |
| Exquisite Dried Meat | Изысканное вяленое мясо | +400 health<br>as a camp meal: +10% to all attack and defense |
| Dried Hare Meat | Вяленое мясо зайца-беляка | +150 health<br>as a camp meal: +5% to all attack and defense |
| Mincemeat Roborant | Пилюли из фарша | +650 health |
| Fine Mincemeat Roborant | Пилюли из хорошего фарша | +850 health |
| Dried Fish | Вяленая рыба | +270 health |
| Exquisite Dried Fish | Изысканная вяленая рыба | +350 health |
| Roe Roborant | Пилюли из икры | +600 health |
| Fine Roe Roborant | Пилюли из хорошей икры | +800 health |
| Dried Spud | Вяленый картофель | +400 stamina |
| Exquisite Dried Spud | Изысканный вяленый картофель | +500 stamina |
| Harspud Roborant | Картофельные пилюли | +600 stamina |
| Fine Harspud Roborant | Отличные картофельные пилюли | +900 stamina |
| Mighty Roborant | Сильнодействующие пилюли | +900 health<br>+250 stamina |
| Exquisite Roborant | Совершенная пилюля | +1 200 health<br>+600 stamina |
| Miracle Roborant | Чудотворные пилюли | +1 500 health<br>+1 000 stamina |

### Medicine, herbs, extracts and drinks

| English name | Russian name | What it gives |
|---|---|---|
| Greenwarish | Зеленушка | +200 health |
| Winterweed | Зимнецвет | +200 health |
| Norgan Maple Sap | Норганский кленовый сок | +200 health |
| Salubrious Draught | Целебное снадобье | +300 health |
| Panacea | Панацея | +1 000 health<br>+1 000 stamina |
| Vitalic Drench | Жизнетворная микстура | +200 stamina<br>+200 of the max stamina lost |
| Fine Vitalic Drench | Отличная жизнетворная микстура | +400 stamina<br>+400 of the max stamina lost |
| Allheal Elixir | Всеисцеляющий эликсир | health in full<br>stamina in full<br>the max health lost, in full<br>the max stamina lost, in full |
| Regeneration Elixir | Восстанавливающий эликсир | +40% of the max health for everyone<br>as much of the max health lost: +40% |
| Fungal Cure-All | Грибная панацея | +200 health<br>+200 of the max health lost |
| Stability Extract | Экстракт стабильности | +75% resistance to all debilitations for 5 min |
| Savagery Extract | Экстракт свирепости | +20% to all your attack, physical and magick, for 5 min |
| Stoutness Extract | Экстракт отваги | +25% to all your defense, armor included, for 5 min |
| Fruit Wine | Фруктовое вино | +15% to all your attack, physical and magick, for 3 min<br>+15% to all your defense, armor included, for 3 min |
| Newt Liqueur | Тритоновая настойка | +35% to all your attack, physical and magick, for 1 min<br>+35% to all your defense, armor included, for 1 min<br>then -30% stamina recovery speed for 5 min |
| Liquid Vim | Жидкость прыти | nothing costs stamina for 1 min |
| Coldstool | Северная поганка | a 25% chance of poison, else it works as one of the extracts: Stability, Savagery or Stoutness |
| Heatstone | Жар-камень | +100 chilled resistance for 3 min<br>works on the whole party |

### Forgeries

Counterfeits of other things; the card in the game says so, and the mod's first row that they work all the same. The real things have no row.

| English name | Russian name | What it gives |
|---|---|---|
| Partcrystal | Кристалл разлада | health in full<br>stamina in full<br>the max health lost, in full<br>the max stamina lost, in full |
| Norgan Partcrystal | Норганский кристалл разлада | +100 chilled resistance for 3 min<br>works on the whole party |
| Seeder's Token | Жетон собирателя | +80 health |
| Golden Stove Beetle | Жук-золотарь | +80 health |
| Soldier's Cord | Солдатский кодекс | +150 stamina |
| Enchanter's Alarm | Аль-монах заклинателя | +150 stamina |
| Paladin's Energizer | Засадка паладина | +150 stamina |
| Pesterer's Handbook | Справочник жора | +150 stamina |
| Legend's Hocus | Легендарный корпус | +150 stamina |
| Hunter's Sonnet | Охотничьи приметы | +150 stamina |
| Champion's Foible | Побасёнка о победителе | +150 stamina |
| Myrddin's Cubicle | Летопись Мурддина | +150 stamina |
| Conjurer's Jabberings | Пометки фокусника | +150 stamina |
| Spellbow's Parabola | Парадокс магического люка | +150 stamina |
| Theurgist's Rote | Отряды чудотворца | +150 stamina |
| Grandmother's Path | Путь великого мастера | +150 stamina |
| Wooden Wordsmith's Tome | Свиток «Поток лесной речи» | +50 health<br>+50 of the max health lost |
| Surgeon's Tome | Свиток «Пекарь» | +50 health<br>+50 of the max health lost |
| Logician's Tome | Свиток «Саженец» | +50 health<br>+50 of the max health lost |
| Gawker's Tome | Свиток «Глупец» | +50 health<br>+50 of the max health lost |
| Forayer's Tome | Свиток «Созерцатель» | +50 health<br>+50 of the max health lost |
| Aphony's Tome | Свиток «Ворчун» | +50 health<br>+50 of the max health lost |
| Arkanist's Tome | Свиток «Органист» | +50 health<br>+50 of the max health lost |
| Orienter's Tome | Свиток «Слепопыт» | +50 health<br>+50 of the max health lost |
| Gourdian's Tome | Свиток «Зачинщик» | +50 health<br>+50 of the max health lost |

## Camp meals

Only meat can be cooked at a campfire, these twelve kinds. Where you choose it, the game shows pluses, and the mod puts the numbers at the right end of the same rows: "+15%" for attack and for defense, "cost -15%" for stamina and "loss gauge -15%" for the last one, which means that a hit takes less of your max health. The fifth row says how long the meal lasts.

- In brackets: with an Orienteer among your pawns. The mod then shows these numbers; the game's pluses stay as they are.
- Attack is all of it, physical and magick; defense is all of it, armor included.
- Every meal also gives +30 chilled resistance, which the game does not show.
- A meal lasts 24 minutes, with Perpetuation 28 minutes 48 seconds, and does not run out while you are in camp. It works on you and your pawns, and a new one takes the place of the one before.
- By the game's code, rotten meat does not poison you when it is cooked.

| English name | Russian name | Attack and defense | Stamina cost | Max health lost to hits |
|---|---|---|---|---|
| Scrag of Beast | Ошеек животного | +5% (+10%) | -5% (-10%) | — |
| Aged Scrag of Beast | Выдержанный ошеек животного | +10% (+15%) | -10% (-15%) | -10% (-15%) |
| Rotten Scrag of Beast | Гнилой ошеек дикого животного | +2% (+5%) | — | — |
| Beast-Steak | Вырезка зверя | +10% (+15%) | -10% (-15%) | — |
| Aged Beast-Steak | Выдержанная вырезка зверя | +15% (+20%) | -15% (-20%) | -15% (-20%) |
| Rotten Beast-Steak | Гнилая вырезка зверя | +2% (+5%) | — | — |
| Dried Meat | Вяленое мясо | +5% (+10%) | -5% (-10%) | — |
| Exquisite Dried Meat | Изысканное вяленое мясо | +10% (+15%) | -10% (-15%) | — |
| Dried Hare Meat | Вяленое мясо зайца-беляка | +5% (+10%) | -5% (-10%) | — |
| Alpine Hare Meat | Мясо зайца-беляка | +5% (+10%) | -5% (-10%) | — (-10%) |
| Aged Alpine Hare Meat | Выдержанное мясо зайца-беляка | +10% (+15%) | -10% (-15%) | -10% (-15%) |
| Rotten Alpine Hare Meat | Тухлое мясо зайца-беляка | +2% (+5%) | — | — |
