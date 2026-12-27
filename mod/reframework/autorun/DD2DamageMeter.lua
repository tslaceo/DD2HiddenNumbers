-- DD2DamageMeter: a damage meter for Dragon's Dogma 2 (REFramework). This file wires the parts together:
--   at load    settings (reframework/data/DD2DamageMeter/settings.json), language, the hooks (game/hits.lua,
--              game/heals.lua, game/mouse.lua, the scene change) and the self-check: game methods that cannot be found
--              (hooked, or only called: the battle mode, the party, a hit's HP, victim and element, names, an enemy's
--              data) are listed in DD2DM.info().missing and in a one-line notice, and everything else keeps working;
--   each frame battle mode -> fight clock -> Fight -> history, the party's HP poll, who holds the game paused, the
--              mod's screen (its keys, the gamepad, the mouse), the toggle key; then what is drawn: the numbers by the
--              game's bars, the hidden-stats panel and the meter, or the screen in their place, or the meter while it
--              is moved; last, whether the game is held as the screen needs it;
--   menu       in REFramework's own window a line that says where the settings are, a button that opens them and the
--              settings key's button (ui/menu.lua).
-- Some of this file's own code is in main/, each part given this file's state and settings at load (its init):
-- debug_log.lua (debug.log, collect.jsonl), settings_json.lua (settings.json), history_json.lua (history.json),
-- bars_frame.lua (the numbers by the game's bars, the hints under the boss's), hidden_frame.lua (the hidden-stats
-- panel), screen_frame.lua (the mod's screen, the journal and the settings: what opens it, its keys, its models),
-- windows.lua (that screen as it comes and goes, and the hold on the game meanwhile), pad_keys.lua (the gamepad on it),
-- move_meter.lua (the meter moved by hand); draw_failed.lua is what they and this file do with an error of the drawing,
-- unreadable.lua what becomes of a settings.json or history.json that cannot be read. Lua compiles a chunk with at most
-- 200 local variables active at once, and each top-level local here keeps its place to the end of the file
-- (tests/main_locals_test.lua fails past 160), so new code goes into a part rather than into more top-level locals.
-- The mod is drawn by the game itself, with its own font and frames (ui/gfx.lua over native/): what the ui files draw
-- between begin_frame and end_frame of a frame is recorded, and shown right before the game's next LateUpdateBehavior
-- (on_late_update), the only place its GUI may be written but for one: the game moves the bars over heads in it, so
-- right after it the numbers over them are put where the bars are then (on_late_updated). While the game's GUI cannot
-- be had nothing of the mod is seen, the fights are counted all the same, and REFramework's log and its menu say so; it
-- is tried again by itself three times, then as a save is loaded and as the scripts are reset (Gfx.tick; one that was
-- only not ready in time is tried on, now and then and at a scene-type change). A part whose drawing raises in three
-- frames running is switched off until a save is loaded or the scripts are reset (main/draw_failed.lua); the others go
-- on. A script reset hides what the game shows of the mod, and the next start destroys it. REFramework's own menu
-- (ui/menu.lua) is drawn by its imgui, and so are, unseen, the windows the mouse finds the meter and the screen by
-- while that menu is open.
-- Hits and heals reach only the open fight, which counts the ones that involve the party or an enemy the party fought
-- (fight.lua); a fight ends 3 s after the game's battle mode drops, and a battle that comes back inside that time, or
-- a party hit on one of its enemies, keeps it going; a hit on any other enemy starts a new fight (clock.lua). A fight
-- that a party hit started and the battle mode never confirmed ends at its last hit (the last hit between the party
-- and an enemy, or a later hit with an enemy in it that the fight counted: a status tick, an ally's blow); that end is
-- decided 10 s after the last hit between the party and an enemy, and those 10 s are not in its length.
-- A new fight that opens at most RETURN_WINDOW (30) s after the last kept fight ended (for one the battle mode never
-- confirmed, after its end was decided) may be that fight going on (the game can end a battle when the player falls
-- and is put back, and make the enemy anew): its first friend's blow on a living enemy decides, if it lands inside
-- those 30 s. When that enemy has the CharaID of an enemy the kept fight left alive after a counted hit on it, and an
-- HP before the blow at most RETURN_HP_BELOW (2 %) of that enemy's max HP below the HP that hit left (not the HP its
-- bar showed later: an enemy only seen at full HP is none) and at most RETURN_HP_ABOVE (0.1 %, at least 1 HP) above
-- it (an enemy does not come back healed, but it can come back a little lower: damage after the finish, DoT ticks),
-- the kept fight goes on in place of the new one:
-- the new object counts as that enemy (fight.lua's alias), the hits and heals the new fight took before the blow (at
-- most RETURN_KEEP) are counted in it, the time from its end to the new fight's start is no fighting time, and when
-- it ends again its snapshot takes its own history entry's place (the choice in the journal stays on what it was on;
-- history.json is written as after any kept fight). Only the newest kept fight can be continued, and only a kept one;
-- the clock knows nothing of it, and a new world keeps it (reset_world).
-- While a fight is open each party member's skill state is read once per frame (one field each): a heal with no other
-- source just after a member's Argent Tonic is hers (game/heals.lua).
-- A heal on a party member or an ally that the game gave no source for (game/heals.lua: no healer, source
-- "other") is his own: lifesteal when the game asked for at least 10 HP and it comes at most 3 frames after a hit of
-- his on an enemy began (its damageProc started, game/hits.lua: the game can heal him inside it, before the hit is
-- counted), else regeneration (attrib.lua).
-- An enemy's own damage (a slam after being blown away) at most 3 s after a friend's hit on it comes from game/hits.lua
-- as that friend's hit (Hit.knock): counted, drawn and kept as the friend's.
-- A finished fight is kept (history, summary) only when it has a hit
-- between the party and an enemy that is not a DoT tick and whose victim still had HP; such ticks and blows
-- on a corpse do not start a fight either (game/hits.lua). The last History.KEPT kept ones are there with their detail;
-- with the setting `journal` on each one also goes into the sum of the session (session.lua), which has all of them
-- since the game was started, those of each character played apart, and is never saved. Everything read from the game
-- is reset when the player character is gone at a scene change, or when a party read finds another player character (a
-- loaded save).
-- The meter's models are built with the switches in the settings (live_*, show_allies, summary_*): a block that is off
-- is not built, and a change of a switch has them built anew.
-- Each new fight shows the meter, unless the setting `meter_in_fight` is off: then the fight starts with it hidden (the
-- data are collected all the same), and the toggle key shows it. Switched off, the setting hides the meter as the mod's
-- screen closes, but for a summary while `summary_after_fight` is on; switched on, it waits for the next fight.
-- What the end of a kept fight does to the meter:
--   `summary_after_fight` on: it shows the summary, unless the player hid the meter during the fight (S.unopened: it is
--     hidden only because the fight did not open it);
--   off, `meter_in_fight` on: it hides the meter, and a summary the toggle key shows then knows no auto-hide;
--   both off: nothing, the meter is the toggle key's alone: shown it goes on to the summary, hidden it stays hidden.
-- With the setting `debug` on, reframework/data/DD2DamageMeter/debug.log gets one line per finished fight, per resume
-- after a short break of the battle, per fight continued by a returning enemy, per caught error and per address the
-- game gave to another character (tell_reuse in main/debug_log.lua, at most 20 of each kind a game session); it starts
-- afresh in each game session and stops at 5 MB. The first error of each place is in REFramework's log too, whatever
-- `debug` says. With `debug` on, and never while the game is paused, by a menu or by the mod, the debug collector
-- (game/collector.lua) also writes what the mod meets in the game to reframework/data/DD2DamageMeter/collect.jsonl:
-- each enemy kind's table in each state, the first time a hit on a living one meets it; the player's weapons and
-- enchants (looked at once a second); the enemy step's bonuses, the sourceless hits on enemies, the knock hits and the
-- bones a party member's blows on a weak part or a head land on, from the hit sink (game/hits.lua reads their fields
-- only then); a party member's new character object (game/actors.lua); and the hidden-stats evidence: a snapshot of the
-- player's numbers and equipment (game/stat_check.lua) every 2 s and 1 s after a pause's end, a record each time his
-- augments or gear changed together with his numbers (a new world, or what changed while `debug` was off, is no
-- change). The file is appended to, kept across game sessions, and stops at 200 MB with one debug.log line; debug.log
-- also gets its size at the session's first record, after each fight's line one with the cost of the meets and of the
-- evidence's snapshots, and once a game session one when the player's augments cannot be read for the evidence
-- (stat_sample in main/debug_log.lua). One line after each fight, and one each time the mod's screen has closed, tells
-- how many elements the game holds for the mod (log_elements there). Each time the hidden-stats panel stops being shown
-- (nothing hovered on its screens any more), debug.log gets one line with its cost since the last such line
-- (log_hidden_cost in main/hidden_frame.lua); the first time in a game session it is placed on a screen by an anchor
-- with a part that fell back to its measured place, one line naming the parts (tell_anchor, there too). Each state read
-- of an enemy kind's table for the journal is one line with its time (table_read in main/debug_log.lua).
-- With the setting `history_file` on, the kept fights (with their detail) are read from
-- reframework/data/DD2DamageMeter/history.json once per Lua state (when it first loads this file, or else when the
-- setting is switched on), and the whole history is written there (history_file.lua, at most 4 MB) after each kept
-- fight, in the frame callback (a fight can end inside a hook: its write waits for the next frame), and when the
-- setting is switched on; off, the file is never read, written or touched.
-- The journal and the settings are one full screen (main/screen_frame.lua, screen_view.lua, ui/screen.lua) over the
-- game, which stands paused behind it with its HUD hidden, the meter and everything else of the mod's not drawn. The
-- press of `journal_key` (with the setting `journal` on) or the gamepad's (`pad_open`) opens it on the newest fight,
-- that of `settings_key` on the settings where they were left, and so does the button in REFramework's menu; the same
-- key closes it, the other one goes to its half, Esc goes a step back and at last out of it. Not while a key wait
-- holds the keys back, and never over a menu of the game: the campfire's choice of meat and the guild's screens, which
-- do not pause the game, are looked for at such a press alone. The keys of the screen are its own while it is there,
-- also one that is the toggle key too. Closed, it costs one key read a frame for each of its two keys. Its models are
-- built when something of them changed. Before the newest fight in the journal stands the whole session (S.session) of
-- the character in the world now, which can be started over; the fights in the list are of all characters.
-- How much of each damage type the places of an enemy take is kept with the fight for the journal (weakness_rows.lua):
-- with the setting `journal` on, a kind's tables are read when an enemy of it is hit, one of its states a hit, until all
-- of them are known (EnemyTable.learn). The journal shows the most rows that any kept fight has of the kind.
-- A change of a setting, on the screen or in REFramework's menu, goes through settings:set, then apply_changes (the
-- language, history.json, the models). The settings are saved when the screen and REFramework's menu are both closed
-- again, every 5 s while one of them is open, at once when `debug` or `history_file` is switched on (saving them makes
-- the folder of its files), and at a script reset. A key wait ends when REFramework's menu opens or closes. The reset
-- of all gives every setting its default, but not the language nor the two of the fight journal (Settings:reset), with
-- the same side effects as a change by hand; the fights kept and their file stay.
-- The place of the meter is no number there but a row that lets the player move it (main/move_meter.lua): the screen
-- goes, the world is there still paused, with the game's HUD as far as it shows it then, the meter and a line of the
-- keys, until the place is kept or given up; then the screen is there again. Without an open fight the meter shows an
-- example of its live window meanwhile (example_fight.lua).
-- The enemy HP numbers (ui/enemy_bars.lua; the settings `enemy_hp_numbers` and `boss_hp_numbers`, each "off" or a
-- format, and `enemy_hp_size`, the size of both): over each HP bar the game draws now above a hostile character's head,
-- and right of the boss bar it draws at the top of the screen (game/gauges.lua), that character's HP as the meter reads
-- it (game/actors.lua), drawn first in the frame on the background list, so that the meter is in front; none while the
-- mod's screen is open. Each one off is neither read nor drawn, and a
-- setting switched off forgets the bars found. The HP they read in a frame is also the open fight's enemy's under
-- that bar (Fight:note_hp) and, when the live window's enemy line is about that enemy, that line's in the same frame
-- (meter_hp in main/bars_frame.lua); with both off the line goes by the counted hits alone, built every LIVE_EVERY s.
-- That line is about the biggest enemy alive; of several as big, about the one the game's boss bar was on when it was
-- last read (S.bar_enemy, note_boss there), whichever of the numbers, the hints and the journal it is read for. With
-- all of these off it is not read, and the line stays with the one it is about. Once the boss of the bar is killed the
-- line stays at his 0, or goes to a smaller enemy, but not to a character of an earlier phase of his that was never
-- killed (view.lua).
-- The damage numbers (damage_numbers.lua, ui/damage_numbers.lua; the settings `damage_numbers`, `damage_numbers_style`,
-- `damage_numbers_size`): each hit on an enemy that the open fight counts becomes the HP it counted, at the hit's point
-- (read by game/hits.lua only while they are on, the mod's screen is closed, the game is not paused and a fight is
-- open), in the attacker's colour as in the meter, or over a line of it; drawn after the enemy HP numbers, before the
-- meter, none while the screen is open. Off, nothing is read or drawn, and the numbers live are forgotten (also when
-- the style changes, the screen opens, the game pauses or the world is new).
-- The hints under the boss bar (sized by `enemy_plate_size`; main/bars_frame.lua), of the boss of the bar the game
-- draws now, while it is drawn and a second after, none while the mod's screen is open:
--   the row of signs (ui/boss_signs.lua, their model signs_model.lua; the settings `signs_weak`, `signs_resist` and
--     `signs_status` at "one"): his weak part, what works best and worst on him, from his table in the state he is
--     in (game/enemy_table.lua), and the one status in effect on him or nearest to setting off;
--   with `signs_status` at "all", under that row or in its place the status buildup bars (ui/buildup_bars.lua, their
--     reader game/buildup.lua): how far he is from a stagger and from a knock-down (from the bar's hit controller), and
--     for each status building on him how far it is from setting the status off.
-- Read (his table once a second, his statuses at most 10 times a second) only while the bar is drawn, from the frame's
-- one boss bar read; drawn after the HP numbers and the player's. What the settings do not ask for is neither read nor
-- drawn, and what it held is forgotten when one is switched off, all of it when the world is new. All that these
-- enemies take of each kind of damage is in the journal.
-- The player's own numbers (ui/player_numbers.lua, their reader game/player_vitals.lua; the setting `player_numbers`,
-- "off" or one of two formats, sized by `enemy_hp_size`): by the player's HP and stamina bars the game draws now at the
-- bottom of the screen (gauges.player: each bar's full length, not its fill), the HP now / its max as cut by damage
-- (with "current_max_full" the full max in brackets while it is cut) above the HP bar's right end, the same for the
-- stamina under its bar's right end; only the player's own character, no pawn's. The player's numbers are read only in
-- a frame the game draws its HUD and its screen fade is not up (camera_taken; on waking from a sleep the HUD is drawn
-- again on the black), and drawn at the HUD's alpha (its view's, gauges.player), so that they fade in with its bars;
-- after the enemies' HP numbers and before the hints; none while the mod's screen is open. Off, neither the HUD, the
-- fade nor the numbers are read for them, nothing is drawn, and the bars found are forgotten.
-- The time left of the player's meal from the campfire (ui/meal_time.lua, its reader game/meal_time.lua; the setting
-- `meal_time`: the picture of the meat in a ring, both fading clockwise, a number over it, both or nothing): the first
-- in the row of the game's signs over the same HP bar (gauges.signs), in the same frames as those numbers and after
-- them. The meal is read first, at most 4 times a second, and the HUD for it only while there is one. Off, nothing is
-- read for it and what was found is forgotten.
-- The time left of the debilitations on the player and of the enchantment on his weapon (ui/ailment_time.lua, its
-- reader game/ailment_time.lua; the setting `ailment_time`: a ring about the game's sign of it that fades clockwise,
-- the sign going dark with it, a number over it, both or nothing), at those signs themselves (gauges.icons), in the
-- same frames and after the meal. The statuses are read first, at most 10 times a second, and the HUD for them only
-- while one of them has a time. Off, as the meal.
-- The hidden-stats panel (ui/hidden_stats.lua; its model hidden_stats_model.lua, its rows hidden_stats_rows.lua,
-- its reads game/hidden_screens.lua, game/hidden_stats.lua and game/hidden_food.lua; a switch for each part,
-- Settings.HIDDEN_PARTS): on the guild's augments screen, the item screen and the equipment screen, by the game's
-- description, what the hovered augment, ring, weapon, armour, food or potion gives in the game's own numbers, in short
-- rows of a name and a number.
-- Read and drawn in each frame one of its parts is on, the mod's screen is not open and the player character is there,
-- paused or not (the item and equipment screens pause the game); its screens are looked for at most every 0.5 s while
-- none of them is drawn. A ring's numbers are read by the vocation of the character the screen shows (by none on the
-- item screen while whose it is is unknown), a share of a stat as what it comes to by that character's base (the share
-- itself while whose it is is unknown).
-- The panel is built again only when the thing hovered, whose it is, the game's numbers, that character's or the
-- language changed; drawn after the damage numbers, under the meter. With a part off its
-- screen is not read for it and nothing of it is drawn; when one is switched, the panel and the screens found are
-- forgotten (also when the world is new, with the game's numbers read).
-- At the campfire, where the meat for the meal is chosen (it does not pause the game), the same frame puts the meal's
-- numbers and its length into the game's own rows of effects (game/camp_screen.lua, camp_model.lua, ui/camp_rows.lua).
-- At the guild, while a skill's card is shown, it puts the skill's price and what the game leaves out about it into that
-- card (game/guild_skills.lua, game/skill_numbers.lua, skill_rows.lua, ui/skill_card.lua).
-- While the screen is there the game is held (main/windows.lua, game/hold.lua): the world goes black, its HUD hidden,
-- and in the black, when that has faded out, it is paused in the mod's name; then the screen comes. That pause is
-- nobody's menu (game/pause.lua tells them apart), and the keys and buttons pressed for the screen do nothing in the
-- game, which gets them too (in the moment before the pause they do). The numbers and the hints in the world are
-- neither read nor drawn while the HUD is hidden, nor does the debug collector go on in the pause. Both are given back
-- when the screen has gone and every key and button that can have closed it is up; in the same frame when a menu of the
-- game opened, the pause is not there any more, the player character is gone, the game cannot draw the mod, the screen
-- failed or the scripts are reset: it is closed then; and by the game's own update when no frame of the mod's comes any
-- more. Without the player character (at the title) it does not open. The gamepad (main/pad_keys.lua) is read only
-- while the screen is there or it may open it, never over a menu of the game; the signs beside the hints are the pad's
-- while it was the last thing touched.
-- There are two times (world_time). S.now is the clock's: the screen, the keys, saving, the language. S.t, the `t`
-- handed to nearly everything here, is the world's: it stands while the game is paused, by a menu or by the mod, so a
-- fight's length, its end after quiet and its damage per second, the heals' sources and the summary's auto-hide know
-- nothing of a pause.
-- While the game is paused in a menu (game/pause.lua: the pause menu, the map...; read once per frame, before the
-- keys), the menu has the screen to itself: the meter is hidden, the enemy HP numbers, the player's numbers, the hints
-- and the damage numbers are neither read nor drawn (the hidden-stats panel is), and the keys of the mod's screen open
-- nothing. The hidden state of the toggle key and the fight go on unchanged, and the summary's auto-hide counts from
-- the pause's end.
-- While the player is in a talk for which the game takes the camera (an innkeeper, a merchant, a quest; game/talk.lua),
-- it hides its whole HUD, and nothing of the mod is drawn over the scene either (camera_taken): neither the meter,
-- live, the summary or opened by the toggle key, nor the enemy HP numbers, the player's numbers and the timers there,
-- the hints and the damage numbers; the game's bars are not read for them. The lines a boss says in a fight are a talk
-- to the game too, but the player fights on and the HUD stays, and so does all of the mod: in a talk it goes only when
-- the player's HUD (gauges.player) has gone, and is back with it or at the end of the talk, whichever is first. The HUD
-- gone without a talk hides nothing but what stands at its bars. Unlike a cutscene and a menu a talk is no pause: the
-- pause tells nothing of it, and the world goes on: the fight and its time are counted, and the toggle key does what it
-- does, seen when the talk is over. Only the summary's auto-hide stands still while the talk hides it
-- (S.camera_taken_at, summary_waits), so that one somebody talked over is there afterwards for the time it had left.
-- The hidden-stats panel and the rows on the game's own screens (a talk leads to the shop, the storage and the guild)
-- and the mod's screen, the moving of the meter with it, know nothing of the talk. It is read after the pause, at most
-- once a frame, and only while the meter is open or the settings want some of the rest, and the HUD for it only in a
-- talk; a game that does not say it is taken for one without talks, with one debug.log line (note_talk in
-- main/debug_log.lua).
-- While a ferrystone takes the player away (game/warp.lua), from its use until the game fades in at the new place with
-- its HUD, all of that is so as well, with two differences. The HUD is not asked for. And on the way there may be no
-- player character: the meter, which is there without him too, is hidden all the same, for this is asked whether he is
-- there or not, a talk only with him. What the change of the world does (a fight ends, the bars are dropped) and what a
-- pause on the way does (from its end the summary's auto-hide counts anew) stays as it is. A game that does not say it:
-- note_warp there.
-- Nor is anything of the mod's drawn over the scene on the black of the way to the title, of a load and of a sleep
-- (camera_taken too). The meter, live, the summary or opened by the toggle key, goes with the player character: between
-- the pause menu and the title the screen is black for a second with neither a pause nor a fade to tell it. With him
-- there all of it goes while the game's screen fade is up (game/fade.lua): after a load the pause is over a second
-- before the picture is back. The summary's auto-hide stands still under the fade, as in a talk, but goes on while he
-- is gone, so that one whose time runs out at the title is not there again in the save loaded next. One that has time
-- left then, or never goes by itself, is: a new world ends the fight, but leaves the meter to its summary.
-- No game object kept from one frame to a later one is used once a scene change may have destroyed it (a game
-- method called on such an object can fault inside the game and leave it hung). The objects kept are the
-- hidden-stats panel's screens with their elements and the game's bars (the overhead ones, the boss bar, the player's
-- HUD with its view); the pause manager, the GUI manager (the screen fade), the talk manager and the ferrystone's
-- controller are looked up by name in each frame they are read and never kept into the next one.
-- Each frame first reads the party listing anew
-- (world_frame: the player character and the pawns, once a frame for everything that needs it): without a player
-- character (a title screen, a load, a save being quit) the world is going, the objects kept are dropped in the first
-- such frame, and while it lasts neither screens nor bars are read (nor the debug evidence taken); with him back they
-- are looked for again, and the evidence waits a second. Each scene-type change drops them too, whatever the player.
-- A kept screen or bar the game destroyed before either told (a menu closed, an enemy gone) is still caught by its
-- own read: its GameObject's get_Valid gives false and it is dropped before its get_DrawSelf is called, or, the last
-- guard, its get_Valid or get_DrawSelf raises and it is dropped. The party's HP poll and skill states read the
-- characters of that frame's listing, never ones kept from an earlier one (game/actors.lua, game/heals.lua); a party
-- read without a player reads no pawn. With `debug` on, debug.log tells each of these by frame (world_frame,
-- on_scene_change, and note_gone, note_bars_gone in main/debug_log.lua), so that an exit to the title shows which came
-- first.
--
-- Reload-safe: the state lives in the global DD2DM (DD2DM.state) and survives a
-- reload of this file; every method is hooked once per Lua state (game/hook.lua), the frame and menu callbacks are
-- registered once, from BeginRendering, those of LateUpdateBehavior and of a script reset once, at load, and all of them
-- find the handlers of the latest load. The parts
-- in main/ keep nothing of their own from one load to the next: each load's init gives them its state and settings
-- anew and starts what they hold per load afresh. Their code is kept in package.loaded like every other module's, so a
-- reload of this file in the same Lua state does not load an edited main/*.lua again; a new Lua state (Reset scripts)
-- does.
--
--   DD2DM.info() -> { version, hooks, missing = { "Type.method(...)" }, fighting, history, frame, loads, errors,
--                     last_error, language, screen, renderer }
--                   screen: the phase the mod's screen is in ("dark", "wait", "come", "open", "go", "light", "move"),
--                   nil while it is closed; renderer: how it stands with the game's GUI the mod is drawn on,
--                   Gfx.status of ui/gfx.lua
local VERSION = "2.0.0"

local Fight = require("DD2DamageMeter/fight")
local Clock = require("DD2DamageMeter/clock")
local History = require("DD2DamageMeter/history")
local Attrib = require("DD2DamageMeter/attrib")
local i18n = require("DD2DamageMeter/i18n")
local Names = require("DD2DamageMeter/names")
local View = require("DD2DamageMeter/view")
local Settings = require("DD2DamageMeter/settings")
local WeaknessRows = require("DD2DamageMeter/weakness_rows")
local Safe = require("DD2DamageMeter/game/safe")
local Hook = require("DD2DamageMeter/game/hook")
local actors = require("DD2DamageMeter/game/actors")
local enemies = require("DD2DamageMeter/game/enemies")
local battle = require("DD2DamageMeter/game/battle")
local names_game = require("DD2DamageMeter/game/names_game")
local hits = require("DD2DamageMeter/game/hits")
local heals = require("DD2DamageMeter/game/heals")
local Mouse = require("DD2DamageMeter/game/mouse")
local gauges = require("DD2DamageMeter/game/gauges")
local Hold = require("DD2DamageMeter/game/hold")
local KeySigns = require("DD2DamageMeter/game/key_signs")
local EnemyTable = require("DD2DamageMeter/game/enemy_table")
local Badges = require("DD2DamageMeter/game/badges")
local Talk = require("DD2DamageMeter/game/talk")
local Warp = require("DD2DamageMeter/game/warp")
local Fade = require("DD2DamageMeter/game/fade")
local Buildup = require("DD2DamageMeter/game/buildup")
local Gfx = require("DD2DamageMeter/ui/gfx")
local Overlay = require("DD2DamageMeter/ui/overlay")
local Menu = require("DD2DamageMeter/ui/menu")
local DamageNumbers = require("DD2DamageMeter/damage_numbers")
local DamageNumbersUI = require("DD2DamageMeter/ui/damage_numbers")
local Collector = require("DD2DamageMeter/game/collector")
local HiddenScreens = require("DD2DamageMeter/game/hidden_screens")
-- This file's own parts (main/): each takes its state and settings at load (its init, below).
local DebugLog = require("DD2DamageMeter/main/debug_log")
local SettingsJson = require("DD2DamageMeter/main/settings_json")
local HistoryJson = require("DD2DamageMeter/main/history_json")
local BarsFrame = require("DD2DamageMeter/main/bars_frame")
local HiddenFrame = require("DD2DamageMeter/main/hidden_frame")
local PadKeys = require("DD2DamageMeter/main/pad_keys")
local Windows = require("DD2DamageMeter/main/windows")
local MoveMeter = require("DD2DamageMeter/main/move_meter")
local ScreenFrame = require("DD2DamageMeter/main/screen_frame")
local draw_failed = require("DD2DamageMeter/main/draw_failed")

local DATA = "DD2DamageMeter/"   -- relative to reframework/data
local SETTINGS_FILE = DATA .. "settings.json"
local LIVE_EVERY = 0.1           -- seconds between two builds of the live window (each build looks names up)
local REFRESH_EVERY = 1          -- seconds between two reads of the party (the game flips pawn names)
local LANGUAGE_EVERY = 2         -- seconds between two looks at the game's language
local FLUSH_EVERY = 5            -- seconds between two settings saves while the menu or the screen is open
local RETURN_WINDOW = 30         -- seconds after a kept fight ended in which a returning enemy continues it; for a
                                 -- fight the battle mode never confirmed, after its end was decided (S.last_kept)
local RETURN_HP_BELOW = 0.02     -- how far below the HP it was left with a returning enemy may come back, and
local RETURN_HP_ABOVE = 0.001    -- how far above (at least 1 HP), each a share of its max HP
local RETURN_KEEP = 1000         -- the most hits and heals a new fight keeps while it may still continue one
local STAT_AFTER_PAUSE = 1       -- seconds after a pause's end before its snapshot (none in between)
local SCENE_TYPE, SCENE_METHOD = "app.GuiManager", "OnChangeSceneType"  -- by name: its parameters are not read
local BATTLE_TYPE, BATTLE_METHOD = "app.BattleManager", "get_BattleMode"
-- Not hooked, only called; without them there is no party, no HP or victim of a hit, no character name, no
-- element of a hit, no data of an enemy.
local CALLED = {
    { "app.CharacterManager", "get_ManualPlayer" }, { "app.PawnManager", "get_PawnCharacterList" },
    { "app.HitController", "get_Hp" }, { "app.HitController", "get_CachedCharacter" },
    { "app.GUIBase", "getName(app.Character)" },
    -- a hit's element, an enemy's flags, the type of a hit part
    { "app.HitController.DamageInfo", "get_ElementType" },
    { "app.ExceptPlayerDamageCalculator", "get_WeakPointSettings" },
    { "app.RegionStatusCtrl", "getActiveRegionParam(System.Int32)" },
}
local PARTY = { player = true, pawn = true }
local FRIEND = { player = true, pawn = true, ally = true }
-- The settings that decide which blocks and rows the models hold: a change rebuilds them at once.
local SWITCHES = {}
for _, key in ipairs({ "live_damage", "live_taken", "live_heal", "show_allies", "live_other", "summary_enemies",
                       "summary_damage", "summary_armor", "summary_heal", "summary_allies", "summary_other" }) do
    SWITCHES[key] = true
end

-- State ---------------------------------------------------------------------------------------------

local M = rawget(_G, "DD2DM")
if type(M) ~= "table" then
    M = {}
    rawset(_G, "DD2DM", M)
end
local S = M.state
if type(S) ~= "table" then
    S = {}
    M.state = S
end

-- The one clock: seconds, read once per frame (DD2DM.clock replaces os.clock in the tests).
local function now()
    local clock = M.clock
    if type(clock) == "function" then
        local t = clock()
        if type(t) == "number" then return t end
    end
    return os.clock()
end

S.loads = (S.loads or 0) + 1
S.settings = S.settings or Settings.load(SettingsJson.store(DATA))
local settings = S.settings
-- an older load's settings without this key: as Settings.load gives it to a file without it
if settings.values.summary_after_fight == nil then
    settings.values.summary_after_fight = settings.values.meter_in_fight ~= false
end
-- defaults; also fills fields that a newer version adds to the state of an older load. Two times: S.now is the clock's,
-- S.t the world's, which stands while the game is paused (stood: the seconds it has stood so far; world_time below)
for k, v in pairs({ frame = 0, now = now(), t = now(), stood = 0, mode = "idle", hidden = false, paused = false,
                    history_index = 1, hooks_n = 0, missing = {} }) do
    if S[k] == nil then S[k] = v end
end
S.clock = S.clock or Clock.new()
-- an older load kept its last fight without the time its return window counts from: its end, as it was then
if type(S.last_kept) == "table" and S.last_kept.since == nil then S.last_kept.since = S.last_kept.t1 end
S.history = S.history or History.new(History.KEPT)
S.history:resize(History.KEPT)
S.attrib = S.attrib or Attrib.new()
-- The damage numbers live: made anew by each load (they last a second or so).
S.numbers = DamageNumbers.new()
-- What the hints under the boss bar hold (S.signs), the hidden-stats panel kept (S.hidden_view), the costs debug.log
-- tells (S.hidden_cost, S.collect_cost) and what it has told (S.anchor_told, S.full_told, S.reuse_told, the drop
-- counts): set up at each load by the parts that use them (their init, below).

Gfx.clock, KeySigns.clock = now, now

local ctx = { names = Names.new(names_game.lookup()), i18n = i18n,
    badge = function(chara_id) return Badges.number(chara_id, S.frame) end,
    history = function() return S.history end }

-- Debug log -----------------------------------------------------------------------------------------

local function guard(where, fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then Hook.fail(where, err) end
    return ok
end

-- The game held for the mod's screen, from the hiding of its HUD on, or no longer (main/windows.lua). As for a
-- menu's pause (set_paused): the damage numbers live are forgotten (what the mod draws in the world goes with the HUD,
-- not with the pause a moment later), the summary's auto-hide counts from its end, and the hidden-stats evidence waits.
local function held(on)
    if on then
        S.numbers:clear()
    else
        S.summary_at, S.stat_due = S.t, S.t + STAT_AFTER_PAUSE
    end
end

-- How the screen comes and goes and the hold on the game meanwhile (main/windows.lua), and its keys on a gamepad
-- (main/pad_keys.lua). The log's functions work from DebugLog.init on, below.
Windows.init({ S = S, guard = guard, held = held, log_line = DebugLog.log_line, tell = DebugLog.tell })
PadKeys.init({ S = S, settings = settings })

-- debug.log and collect.jsonl, the debug collector's meets and the hidden-stats evidence's snapshots, and the
-- debug.log lines of each frame (main/debug_log.lua).
DebugLog.init({ S = S, settings = settings, guard = guard, data = DATA, stat_after_pause = STAT_AFTER_PAUSE })
local log_line, collecting = DebugLog.log_line, DebugLog.collecting

Collector.output(DebugLog.write_collect)

-- Every caught error comes here through Hook.fail: the first ones of each place, then every 1000th, counted again from
-- each time `debug` is switched on (DebugLog.tell_afresh). They go to debug.log (only with `debug` on), and the first
-- one of a count to REFramework's log as well, whatever `debug` says: a player whose settings do not open cannot switch
-- it on.
Hook.on_error(function(where, err, count)
    local text = "error " .. tostring(where) .. ": " .. tostring(err)
    if type(count) == "number" and count > 1 then text = text .. " (" .. count .. " so far)" end
    log_line(text)
    if count == 1 and log then pcall(log.warn, "[DD2DamageMeter] " .. text) end
end)

-- "fight end 12.3s dealt=..." for a kept fight, "dropped end ..." for one that was not kept; held = hits that waited
-- for an enemy the party never fought and were not counted.
local function fight_line(word, snap, held)
    local dealt, taken, healed, ally_dealt, hit_count = 0, 0, 0, 0, 0
    for _, s in pairs(snap.actors) do
        local kind = s.actor.kind
        if PARTY[kind] then
            dealt, taken, healed = dealt + s.dealt, taken + s.taken, healed + s.heal_done
            hit_count = hit_count + s.hits
        elseif kind == "ally" then
            ally_dealt = ally_dealt + s.dealt
        end
    end
    local n_enemies, killed = 0, 0
    for _, e in pairs(snap.enemies) do
        n_enemies = n_enemies + 1
        if e.killed then killed = killed + 1 end
    end
    return string.format("%s %s %.1fs dealt=%.0f taken=%.0f healed=%.0f allies=%.0f hits=%d enemies=%d killed=%d held=%d",
        word, tostring(snap.outcome), snap.duration, dealt, taken, healed, ally_dealt, hit_count, n_enemies, killed, held)
end

-- history.json ---------------------------------------------------------------------------------------

-- Read once per Lua state, and written after each kept fight (main/history_json.lua).
HistoryJson.init({ S = S, log_line = log_line, data = DATA })

-- Fights --------------------------------------------------------------------------------------------

local function drop_details()
    S.details_key, S.details_model = nil, nil
    S.models_dirty = true
end

-- A hit between the party and an enemy, either way, that is no status hit (a DoT tick, the touch of a burning body),
-- nor a blow on a corpse.
local function real_hit(h)
    local a, v = h.attacker, h.victim
    if h.status ~= nil or a == nil or v == nil then return false end
    if not (type(h.hp0) == "number" and h.hp0 > 0) then return false end
    return (PARTY[a.kind] == true and v.kind == "enemy") or (PARTY[v.kind] == true and a.kind == "enemy")
end

-- A heal on a party member or an ally with no healer and no known source is his own (Attrib: lifesteal or
-- regeneration).
local function own_heal(h)
    local target, source = h.target, h.source
    if h.healer ~= nil or type(source) ~= "table" or source.kind ~= "other" then return end
    if not (type(target) == "table" and (PARTY[target.kind] or target.kind == "ally")) then return end
    h.healer = target
    h.source = { kind = "self", name = S.attrib:own_heal(S.frame, target.key, h.amount or h.effective) }
end

-- A returning enemy continues the fight --------------------------------------------------------------
-- S.last_kept = { fight, snap, t1, since }: the newest kept fight (its Fight, its history entry, its end, and the time
-- RETURN_WINDOW counts from: its end, or for a fight the battle mode never confirmed, which ends at its last hit, the
-- moment that end was decided, 10 s after the last hit between the party and an enemy, so that such a fight keeps the
-- whole 30 s), only while it left an enemy alive that can come back (returnable). S.returning: the open fight may
-- still be that one going on; it keeps what the open fight took so far (R[1..n] = { item = Hit or Heal, heal = true |
-- nil }). S.continued: the open fight's own entry in the history, which it takes the place of when it ends: a continued
-- fight's, or one whose end was pending as the journal opened (keep_ended).

-- An enemy a returning one can be: left alive, with a CharaID and an HP a counted hit on it left (hit_hp: the HP its
-- bar's numbers read, Fight:note_hp, is not taken, so an enemy only seen at full HP is none).
local function returnable(e)
    return not e.killed and type(e.hit_hp) == "number" and math.type(e.actor.chara_id) == "integer"
end

local function continuable(fight)
    for _, e in pairs(fight.enemies) do
        if returnable(e) then return true end
    end
    return false
end

-- A friend's blow on a living enemy (no status hit, no mirror): the hit that decides.
local function friend_blow(h)
    local a, v = h.attacker, h.victim
    return a ~= nil and FRIEND[a.kind] == true and v ~= nil and v.kind == "enemy" and h.status == nil and not h.mirror
        and type(h.hp0) == "number" and h.hp0 > 0
end

-- The enemy of `fight` that the victim of `h` is, back: left alive, of the victim's CharaID, with the hit's hp0 at most
-- RETURN_HP_BELOW below the HP its last counted hit left (hit_hp) and at most RETURN_HP_ABOVE above it; the closest
-- (then the lowest key) when there are more; nil when none.
local function returning_enemy(fight, h)
    local id = h.victim.chara_id
    if math.type(id) ~= "integer" then return nil end
    local best, best_d = nil, nil
    for key, e in pairs(fight.enemies) do
        if returnable(e) and e.actor.chara_id == id then
            local max, left = e.max_hp or 0, e.hit_hp
            local d = math.abs(h.hp0 - left)
            if h.hp0 >= left - RETURN_HP_BELOW * max and h.hp0 <= left + math.max(1, RETURN_HP_ABOVE * max)
                    and (best == nil or d < best_d or (d == best_d and key < best)) then
                best, best_d = key, d
            end
        end
    end
    return best
end

-- Whether the open fight may still be the last kept one at `t` (RETURN_WINDOW after `since`); when not, it is a
-- fight of its own from now on.
local function still_returning(t)
    local last = S.last_kept
    if last ~= nil and type(t) == "number" and t - last.since <= RETURN_WINDOW then return true end
    S.returning = nil
    return false
end

-- A hit or heal of the open fight, kept to be counted again if it turns out to be the last kept one; past RETURN_KEEP
-- it is a fight of its own.
local function keep_for_return(item, heal)
    local R = S.returning
    if R.n >= RETURN_KEEP then
        S.returning = nil
        return
    end
    R.n = R.n + 1
    R[R.n] = { item = item, heal = heal }
end

-- The open fight is the last kept one going on: that Fight is reopened at the open one's start (the time between is
-- paused), the victim's key is aliased to its enemy, and what the open fight took so far is counted in it, in order.
-- Its history entry stays until it ends again (finish_fight).
local function continue_fight(last, R, victim, enemy_key)
    local fight, opened = last.fight, S.fight
    local gap = math.max(0, opened.t0 - last.t1)
    fight:reopen(opened.t0)
    fight:alias(victim.key, enemy_key)
    S.fight, S.fight_real, S.continued, S.last_kept = fight, true, last.snap, nil
    S.live_model, S.live_at, S.bar_enemy = nil, nil, nil
    log_line(string.format("fight continued after %.1fs by a returning %s", gap, tostring(victim.name)))
    for i = 1, R.n do
        local x = R[i]
        if x.heal then fight:add_heal(x.item) else fight:add_hit(x.item) end
    end
end

-- A hit of the open fight while it may be the last kept one going on: the first friend's blow on a living enemy
-- decides (on the last kept fight's enemy back: it goes on; else the open fight is one of its own); the hits before it
-- are kept.
local function returning_hit(h)
    if not still_returning(h.t or S.t) then return end
    if not friend_blow(h) then return keep_for_return(h, nil) end
    local R = S.returning
    S.returning = nil
    local last = S.last_kept
    local key = returning_enemy(last.fight, h)
    if key ~= nil then continue_fight(last, R, h.victim, key) end
end

local function start_fight(t)
    -- opened at most RETURN_WINDOW s after the last kept fight ended (its `since`), it may be that one going on
    local last = S.last_kept
    if last ~= nil and t - last.since > RETURN_WINDOW then S.last_kept, last = nil, nil end
    S.returning = last ~= nil and { n = 0 } or nil
    S.fight, S.fight_real, S.hit_resume_logged = Fight.new(t), false, nil
    S.attrib:new_fight(S.frame)       -- heals in this fight go to no heal area of the one before
    S.before_fight = { mode = S.mode, hidden = S.hidden }  -- what the window goes back to if the fight is not kept
    -- the window comes back with every new fight, unless the player keeps it out of fights (meter_in_fight off):
    -- then the fight starts hidden and only the toggle key shows it. Only false is
    -- off: an update loaded in the same Lua state keeps the older load's settings, which have no such key
    S.mode, S.hidden = "live", settings.values.meter_in_fight == false
    S.unopened = S.hidden
    S.live_model, S.live_at = nil, nil
    drop_details()
    S.refresh_due = true              -- the party is read again at once (or on the next frame from a hook)
end

-- A fight's full snapshot into the history: in place of the entry the fight has there already (`continued`), and the
-- journal stays where it was, or as the newest one. history.json is written by the next frame callback: a fight can end
-- inside a hook (a party hit on a new enemy in the end grace), and the file is up to 4 MB written at once.
local function keep_fight(snap, continued)
    -- while the enemies' tables are still there (a new world forgets them once its fight is finished)
    guard("weaknesses", WeaknessRows.keep, snap, EnemyTable.usual, continued)
    if continued ~= nil and S.history:get(1) == continued then
        S.history:replace_newest(snap)
    else
        S.history:push(snap)
        continued = nil
    end
    guard("journal fight", ScreenFrame.fight_kept, snap, continued)
    S.history_index = 1
    if settings.values.history_file then S.history_write_due = true end
end

-- The journal opens over a fight whose end is pending: the clock's wait for the battle to come back stands still with
-- the world while the journal is open, so the fight is put into it now, with the end it has if nothing comes back. It
-- stays the open one: the battle that comes back goes on with it as ever, and its real end takes this entry's place.
local function keep_ended()
    local fight, ended = S.fight, S.clock.pending
    if fight == nil or ended == nil or not S.fight_real then return end
    S.returning = nil                 -- with an entry of its own it is no other fight going on
    fight:finish(ended.t, ended.outcome)
    local snap = fight:snapshot(ended.t, true)
    fight:reopen(ended.t)
    keep_fight(snap, S.continued)
    S.continued = snap
end

local function finish_fight(ev)
    local fight, continued = S.fight, S.continued
    S.fight = nil                     -- from here on hits and heals have nowhere to go
    S.continued, S.returning, S.bar_enemy = nil, nil, nil
    if fight == nil then return end
    -- a fight the battle mode never confirmed (ev.at: when its end was decided) ends at its last hit: the last hit
    -- between the party and an enemy (ev.t), or a later hit with an enemy in it that the fight counted (fight.last_hit:
    -- a status tick, an ally's blow)
    local t1 = ev.t
    if ev.at ~= nil and fight.last_hit ~= nil and fight.last_hit > t1 then t1 = fight.last_hit end
    fight:finish(t1, ev.outcome)
    -- the full snapshot (with the journal's detail) costs a deep copy: only a kept fight gets one, and only here
    local snap = fight:snapshot(t1, S.fight_real == true)
    S.live_model = nil
    drop_details()
    if not S.fight_real then
        -- battle music with no blow exchanged (only burn ticks, only blows on corpses): dropped, and the window
        -- shows again what it showed before (the last summary, or nothing), hidden or shown as before, or as the
        -- player left it since (set_hidden)
        local before = S.before_fight or {}
        S.mode, S.hidden, S.summary_at = before.mode or "idle", before.hidden == true, S.t
        log_line(fight_line("dropped", snap, fight:held()))
        DebugLog.log_collect_cost()
        DebugLog.log_elements()
        return
    end
    keep_fight(snap, continued)
    S.last_kept = continuable(fight) and { fight = fight, snap = snap, t1 = t1, since = ev.at or t1 } or nil
    S.mode, S.summary_at = "summary", S.t
    if Settings.hides_after_fight(settings.values) then
        S.hidden = true
    elseif settings.values.summary_after_fight and S.unopened then
        S.hidden = false
    end
    log_line(fight_line("fight", snap, fight:held()))
    DebugLog.log_collect_cost()
    DebugLog.log_elements()
end

-- The game's battle broke off for a moment and the fight goes on. A hit can resume a fight again and again while the
-- mode stays Normal, so only the first resume by a hit is logged per fight.
local function log_resume(ev)
    if ev.by == "hit" then
        if S.hit_resume_logged then return end
        S.hit_resume_logged = true
    end
    log_line(string.format("fight resumed after %.1fs by %s", ev.gap, tostring(ev.by)))
end

local function handle_one(ev)
    if ev == nil then return end
    if ev.kind == "start" then
        start_fight(ev.t)
    elseif ev.kind == "finish" then
        finish_fight(ev)
    elseif ev.kind == "resume" then
        log_resume(ev)
    end
end

-- The clock's answer: one event, nothing, or (a hit on a new enemy in the end grace) a finish and a start.
local function handle(...)
    for i = 1, select("#", ...) do handle_one((select(i, ...))) end
end

-- Hooks and the self-check ---------------------------------------------------------------------------

local function frame_time() return S.t end
local function frame_no() return S.frame end

-- A party attacker's shade as the meter has it: its rank in its vocation among the open fight's party members (a
-- Fight's actors are shaped as a snapshot's). Asked only when its hit makes a new damage number.
local function party_shade(h)
    local fight = S.fight
    if fight == nil then return nil end
    return View.shades(fight)[tostring(h.attacker.key)]
end

-- A hit the fight counted, with a point, becomes a damage number (or joins one).
local function add_number(h, amount)
    S.numbers:add(h, amount, h.t or S.t, party_shade)
end

local hit_sink = {
    now = frame_time, frame = frame_no,
    -- the damage numbers' reads of a hit on an enemy: only while they are on, the mod's screen is not wanted, the game
    -- is neither paused nor held and a fight is open (a party hit opens it before its own hit comes)
    points = function()
        return settings.values.damage_numbers == true and not ScreenFrame.on() and not S.paused
            and not Hold.on(S.hold) and S.fight ~= nil
    end,
    -- the debug collector's reads of a hit on an enemy, the enemy it meets and the part a party member's blow lands on
    debug = collecting,
    met = function(character, actor, t)
        if collecting() then DebugLog.collector_meet(character, actor, t) end
    end,
    -- what the journal tells of an enemy after the fight is known only while the enemy is there
    enemy = function(character, actor, t)
        if not settings.values.journal then return end
        local note = settings.values.debug and DebugLog.table_read or nil
        guard("enemy table", EnemyTable.learn, character, actor.chara_id, t, note)
    end,
    landed = function(character, actor, no, di)
        if collecting() then guard("collector", Collector.landed, character, actor, no, di) end
    end,
    hit = function(h)
        if collecting() then guard("collector", Collector.hit, h) end
        if S.fight == nil then return end
        -- it may make the open fight the last kept one, going on
        if S.returning then guard("returning enemy", returning_hit, h) end
        local fight = S.fight
        local counted = fight:add_hit(h)
        if not S.fight_real and real_hit(h) then S.fight_real = true end
        if counted and h.point then guard("damage numbers", add_number, h, counted) end
    end,
    touch = function(frame, healer, target_key, ref, t) S.attrib:touch(frame, healer, target_key, ref, t) end,
    -- a party member's or an ally's hit on an enemy starts (in or out of a fight): the lifesteal can follow it
    strike = function(frame, attacker_key) S.attrib:struck(frame, attacker_key) end,
    status = function(t, victim_key, status, applier) S.attrib:status_applied(t, victim_key, status, applier) end,
    -- the hit is on an enemy of the open fight, or on another one (then it is another fight: see the clock)
    party_hit = function(t, enemy_key)
        local fight, joins = S.fight, nil
        if fight ~= nil and enemy_key ~= nil then joins = fight:is_engaged(enemy_key) end
        handle(S.clock:on_party_hit(t, joins))
    end,
}

local heal_sink = {
    now = frame_time, frame = frame_no,
    heal = function(h)
        local fight = S.fight
        if fight == nil then return end
        own_heal(h)
        -- kept, in case the open fight turns out to be the last kept one going on
        if S.returning and still_returning(h.t or S.t) then keep_for_return(h, true) end
        fight:add_heal(h)
    end,
}

local function player_character()
    return Safe.call(Safe.singleton("app.CharacterManager"), "get_ManualPlayer")
end

local function player_address()
    return Safe.address(player_character())
end

-- A new world (a loaded save, or the player gone at a scene change): the open fight is abandoned and nothing read from
-- the old world is kept, except the last kept fight a returning enemy may continue (S.last_kept): the game can put
-- the player back after a fall through a scene change and make the enemy anew, and that must still continue the fight
-- (a loaded save is told apart by none of it; the CharaID and HP match guard it).
local function reset_world()
    handle(S.clock:reset(S.t))
    hits.reset()
    heals.reset()
    S.attrib:reset()
    actors.reset()
    enemies.reset()
    names_game.reset()
    gauges.reset()
    EnemyTable.reset()
    Buildup.reset()
    S.numbers:clear()
    BarsFrame.forget_signs()
    BarsFrame.forget_meal()
    BarsFrame.forget_ailments()
    HiddenFrame.reset()
    -- what failed three frames running may well go in the new world
    draw_failed.reset()
    Gfx.loaded()
    -- a loaded save's equipment is no change of the player's (the hidden-stats evidence)
    Collector.stat_forget()
    S.full_told, S.full_told_n = {}, 0
    S.refresh_due = true
end

-- The game objects kept from one frame to a later one that a scene change destroys: the hidden-stats panel's
-- screens and their elements, the bars over heads, the boss bar and the player's HUD (they are only read in a frame
-- the world is there, and read anew after this). The pause manager is not kept (game/pause.lua looks it up by name
-- at each read). The bars are forgotten, not reset: the next look takes all of them at once (one look, not one a
-- kind).
local function drop_kept()
    HiddenScreens.forget()
    gauges.forget()
end

-- The game changes its scene type without a load too, and on a load the new player may not be there yet. The hook
-- resets only when the player is gone (and forgets it); else it asks for a party read on the next frame, and that read
-- resets when it finds another player (see refresh_party). Whatever the player, the screens and bars kept are
-- dropped first (debug.log: "scene type changed after frame N (player here|no player)").
local function on_scene_change()
    drop_kept()
    Gfx.scene_changed()
    local here = player_address() ~= nil
    log_line(string.format("scene type changed after frame %d (%s)", S.frame, here and "player here" or "no player"))
    if not here then
        reset_world()
        S.player_addr = nil
    else
        S.refresh_due = true
    end
end

-- This frame's party listing (Actors.listed: the player character and the pawns), read once by world_frame and
-- handed to the HP poll and the skill states; nil outside on_frame (never kept to a later frame).
local frame_party = nil

-- The world this frame, read before anything else in it: the party listing, read anew each frame (once,
-- for the HP poll and the skill states too), and with it the player character as the game has him now
-- (app.CharacterManager:get_ManualPlayer()). Without one the world is going or gone (the title screen, a load, a save
-- being quit): in the first such frame the objects kept are dropped (drop_kept), and while it lasts they are not read
-- (window_frame), nor is the debug evidence taken; when he is back they are looked for again, the party is read in
-- that frame, and the evidence waits STAT_AFTER_PAUSE s (a load is setting the new world up). S.player_seen: he was
-- there at least once, so the game does tell when he is gone (camera_taken). With `debug` on, each change after the
-- first frame is one debug.log line: "world: no player character at frame N: the screens and bars kept dropped" /
-- "world: player character back at frame N".
local function world_frame(t)
    local now = actors.listed()
    frame_party = now
    local here = next(now) ~= nil
    local was = S.world
    S.world = here
    if here then S.player_seen = true end
    if here == was then return end
    if not here then drop_kept() end
    if was == nil then return end -- the first frame of this Lua state: nothing changed
    if here then
        -- the party is read in this very frame (game_frame), not up to a second later: the read without him
        -- left the roster empty, and a pawn's hit before the next read would be «other» or an ally's
        S.refresh_due = true
        local due = type(S.stat_due) == "number" and S.stat_due or t
        S.stat_due = math.max(due, t + STAT_AFTER_PAUSE)
        log_line(string.format("world: player character back at frame %d", S.frame))
    else
        log_line(string.format("world: no player character at frame %d: the screens and bars kept dropped", S.frame))
    end
end

local function method_found(type_name, name)
    return Safe.method(type_name, name) ~= nil
end

local function install()
    local n, missing = 0, {}
    local function add(count, list)
        n = n + count
        for _, name in ipairs(list) do missing[#missing + 1] = name end
    end
    add(hits.install(hit_sink, S.attrib))
    add(heals.install(heal_sink, S.attrib))
    if Hook.install(SCENE_TYPE, SCENE_METHOD, nil, function() on_scene_change() end) then
        n = n + 1
    else
        missing[#missing + 1] = SCENE_TYPE .. "." .. SCENE_METHOD
    end
    add(Mouse.install())
    -- not hooked, polled every frame: without it no fight starts with the battle music
    if not method_found(BATTLE_TYPE, BATTLE_METHOD) then missing[#missing + 1] = BATTLE_TYPE .. "." .. BATTLE_METHOD end
    for _, m in ipairs(CALLED) do
        if not method_found(m[1], m[2]) then missing[#missing + 1] = m[1] .. "." .. m[2] end
    end
    S.hooks_n, S.missing = n, missing
end

-- Language ------------------------------------------------------------------------------------------

-- "auto": the game's language (`game`) when it is one the mod has (en, ru), else the last such answer, else English.
local function wanted_language(game)
    if game then S.game_lang = game end
    local lang = settings.values.language
    return lang ~= "auto" and lang or S.game_lang or "en"
end

-- The mod's words in the language wanted now, and the game's names in the game's: when either has changed, all that is
-- built of them is built anew.
local function apply_language()
    S.language_at = S.now
    local renamed, game = names_game.follow()
    local lang = wanted_language(game)
    if renamed or lang ~= i18n.lang() then
        i18n.set(lang)
        S.models_dirty = true
        ScreenFrame.changed()
    end
    local n = #S.missing
    S.notice = n > 0 and i18n.t("missing_methods", n) or nil
end

-- Window --------------------------------------------------------------------------------------------

local function details_of(snap)
    if S.details_key == nil then return nil end
    local d = View.details(snap, S.details_key, ctx)
    if d == nil then S.details_key = nil end
    return d
end

-- The switches of the blocks and rows, as the view takes them (a block or rows that are off are not built).
local function live_show()
    local v = settings.values
    return { damage = v.live_damage, taken = v.live_taken, heal = v.live_heal, allies = v.show_allies, other = v.live_other }
end

local function summary_show()
    local v = settings.values
    return { enemies = v.summary_enemies, damage = v.summary_damage, allies = v.summary_allies, other = v.summary_other,
        heal = v.summary_heal, armor = v.summary_armor }
end

-- The live model at most every LIVE_EVERY seconds (the first one of a fight at once: start_fight forgets live_at); the
-- summary and details only when something changed. The time and the dirty flag are noted before building, so a build
-- that raises is not tried again on every frame, the first one included: the live window keeps its last good model
-- (the same fight), a summary that failed is not drawn (it would be another fight's).
local function build_models(t, mode)
    if mode == "live" then
        local fight = S.fight
        if fight and (S.models_dirty or t - (S.live_at or -math.huge) >= LIVE_EVERY) then
            S.live_at, S.models_dirty = t, false
            local snap = fight:snapshot(t)
            S.live_model = View.live(snap, t, ctx, live_show(), S.live_model, S.bar_enemy)
            S.details_model = details_of(snap)
        end
    elseif mode == "summary" and S.models_dirty then
        S.models_dirty = false
        S.summary_model, S.details_model = nil, nil
        local snap = S.history:get(S.history_index)
        if snap then
            S.summary_model = View.summary(snap, ctx, summary_show())
            S.details_model = details_of(snap)
        end
    end
end

local function overlay_state(mode, hidden)
    if hidden or (mode ~= "live" and mode ~= "summary") then mode = "hidden" end
    return {
        mode = mode, live = S.live_model, fight = S.fight and S.fight.t0, summary = S.summary_model,
        details = S.details_model, history_index = S.history_index, history_count = S.history:count(),
        notice = S.notice,
    }
end

-- The player hides or shows the window (the toggle key, the ×, a setting switched off). What a fight that is not kept
-- goes back to takes it too, or the end of battle music with no blow in it would undo what he chose during it.
local function set_hidden(hidden)
    S.hidden, S.unopened = hidden, false
    if S.before_fight ~= nil then S.before_fight.hidden = hidden end
end

local function apply_actions(a, t)
    if MoveMeter.take(a) then return end
    if a.select_actor ~= nil then
        S.details_key = a.select_actor
        S.models_dirty = true
    end
    if a.back then drop_details() end
    if a.history ~= nil and a.history ~= 0 then
        local index = math.max(1, math.min(S.history:count(), S.history_index + a.history))
        if index ~= S.history_index then
            S.history_index = index
            drop_details()
        end
    end
    if a.select_actor ~= nil or (a.history ~= nil and a.history ~= 0) then S.summary_at = t end
    if a.hide then set_hidden(true) end
    if type(a.moved) == "table" then
        settings:set("window_x", a.moved.x)
        settings:set("window_y", a.moved.y)
    end
end

local function save_settings()
    if settings.dirty and not settings:flush() then log_line("settings: could not write " .. SETTINGS_FILE) end
end

-- The settings are told the display's size, now and whenever it changes: once, in the first frame that the player stands
-- in the world, the sizes of an older file are made for it, and where that has the meter in the default place of then it
-- has none (Settings.follow_display); before that the game may still be setting its window up.
local function follow_display()
    if S.world ~= true and not settings.followed then return end
    local f, known = Gfx.factor()
    if not known or f == settings.factor then return end
    if settings:follow_display(f) then save_settings() end
    ScreenFrame.changed()
end

-- Saved when the REFramework menu and the mod's screen are both closed again, and at most every FLUSH_EVERY seconds
-- while either of them is open.
local function save_while_editing(t, editing)
    if editing and not S.editing then
        S.flushed_at = t
    elseif editing then
        if t - (S.flushed_at or t) >= FLUSH_EVERY then
            save_settings()
            S.flushed_at = t
        end
    elseif S.editing then
        save_settings()
    end
    S.editing = editing
end

-- A wait for a key press ends when the REFramework menu opens or closes: one started there or by a click has nothing
-- left to wait with, and the Insert that opens or closes the menu must not become the key. So a wait that runs holds
-- the other keys back (Menu.capturing()). The moving of the meter ends likewise.
local function menu_open_or_closed(t, open)
    if open ~= (S.ui_open == true) then
        Menu.cancel()
        MoveMeter.cancel()
    end
    if not open and S.ui_open then
        S.summary_at = t                      -- the summary's auto-hide counts from here
        if S.details_key ~= nil then drop_details() end
    end
    S.ui_open = open
end

-- What another choice of when the meter shows itself does to the meter as it is, by the two settings as they were when
-- the screen opened.
-- Not in fights any more: the window hides (but no summary, while those are wanted), and so does what a fight that is
-- not kept goes back to (else a summary shown before the fight would come back by itself); in them again: nothing until
-- the next fight or the toggle key. No summary any more: a summary shown hides, and none comes back after a fight that
-- is not kept; nothing hides while the window is the toggle key's alone.
local function show_by_settings(in_fight, after)
    local v = settings.values
    if in_fight and not v.meter_in_fight and not (S.mode == "summary" and v.summary_after_fight) then
        local unopened = not S.hidden or S.unopened -- in a fight: its summary may still come
        set_hidden(true)
        S.unopened = unopened
    end
    if after and Settings.hides_after_fight(v) then
        if S.mode == "summary" then set_hidden(true) end
        if S.before_fight ~= nil then S.before_fight.hidden = true end
    end
end

-- The game paused by somebody else than the mod: in a menu, or no longer. The damage numbers live are forgotten, so
-- that none comes back stale (and none is made while it lasts: see hit_sink.points); the summary's auto-hide counts from
-- its end, and the hidden-stats evidence takes its snapshot STAT_AFTER_PAUSE s after it (stat_sample in
-- main/debug_log.lua). The mod's own screen closes over it (main/windows.lua).
local function set_paused(t, paused)
    if paused == S.paused then return end
    S.paused = paused
    if paused then
        S.numbers:clear()
    else
        S.summary_at, S.stat_due = t, t + STAT_AFTER_PAUSE
    end
end

-- Enemy HP numbers ----------------------------------------------------------------------------------

-- The enemy HP numbers, the boss bar's, the HP they read to the open fight, the hints under the boss bar and the
-- player's numbers, by the game's bars as read once a frame (main/bars_frame.lua).
BarsFrame.init({ S = S, settings = settings, log_line = log_line, player_character = player_character })

-- Damage numbers ------------------------------------------------------------------------------------

-- An error of the projection alone (the game's camera gave no answer) is told like any other, but is no fault of the
-- drawing: the game goes on drawing.
local function damage_numbers_frame(t)
    if draw_failed.off("damage numbers") then return end
    local err, where = DamageNumbersUI.draw(S.numbers, settings, t)
    if where == "projection" then Hook.fail("damage numbers", err) else draw_failed.note("damage numbers", err) end
end

-- Hidden stats --------------------------------------------------------------------------------------

-- The panel by the game's description on its screens (main/hidden_frame.lua).
HiddenFrame.init({ S = S, settings = settings, log_line = log_line })

-- Settings that change ----------------------------------------------------------------------------------

-- The side effects of settings that changed (each one through settings:set), on the mod's screen or in the REFramework
-- menu: the language, history.json, the models of the switches, the hidden-stats evidence's last snapshot
-- (Debug switched) and what debug.log has told (Debug switched on). When the meter shows itself has its effect as the
-- screen closes (show_by_settings).
local function apply_changes(changed)
    if #changed == 0 then return end
    ScreenFrame.changed()                 -- it shows the values, and the journal goes by some
    for _, key in ipairs(changed) do
        if key == "language" then
            apply_language()
        elseif key == "history_file" then
            if settings.values.history_file then
                save_settings()           -- first: the data folder is made by the settings file, not by io.open
                -- off at the start: the file is read now, or the write would drop its fights
                if not S.history_read then guard("history", HistoryJson.load_history) end
                HistoryJson.write_history()
            end
        elseif key == "enemy_hp_numbers" or key == "boss_hp_numbers" then
            if settings.values[key] == "off" then gauges.reset() end
        elseif key:find("^signs_") then
            -- what is under the boss bar is made anew; one part off: the bars found are forgotten, as when the HP
            -- numbers go off, and with no statuses what was read of them
            BarsFrame.forget_signs()
            if settings.values[key] == false or settings.values[key] == "off" then gauges.reset() end
            if settings.values.signs_status == "off" then Buildup.reset() end
        elseif key == "player_numbers" then
            -- off: the bars found are forgotten, as when the HP numbers go off
            if settings.values.player_numbers == "off" then gauges.reset() end
        elseif key == "meal_time" or key == "ailment_time" then
            if settings.values[key] == "off" then
                if key == "meal_time" then BarsFrame.forget_meal() else BarsFrame.forget_ailments() end
                gauges.reset()
            end
        elseif HiddenFrame.SWITCHES[key] then
            HiddenFrame.switched()
        elseif key == "damage_numbers" or key == "damage_numbers_style" then
            S.numbers:clear()
        elseif key == "debug" then
            if settings.values.debug then
                save_settings()           -- first, as for history_file: the data folder may not be there yet
                DebugLog.tell_afresh()
            end
            -- the evidence starts afresh: what changed while Debug was off (level ups, meals) is no record
            Collector.stat_forget()
        elseif SWITCHES[key] then
            S.models_dirty = true
        end
    end
end

-- The mod's screen, and the meter moved from it (main/screen_frame.lua, main/move_meter.lua).
MoveMeter.init({ S = S, settings = settings, guard = guard, ctx = ctx, live_show = live_show,
    summary_show = summary_show, sign = ScreenFrame.sign })
ScreenFrame.init({ S = S, settings = settings, ctx = ctx, guard = guard, keep_ended = keep_ended,
    apply_changes = apply_changes, show_by_settings = show_by_settings })

-- Who holds the game now, read before the keys, which open nothing over a menu, and whatever is open: a pause stops the
-- debug collector and gives the evidence its second after it (set_paused), or a snapshot could be taken in the pause
-- menu or as quitting from it starts tearing the world down.
local function pause_frame(t)
    local others, ours = Hold.look(S.hold)
    S.pause_ours = ours
    set_paused(t, others)
end

-- The numbers and the hints in the world. The enemy numbers first, then the player's numbers, then the hints under the
-- boss bar, then the damage numbers over them: the background list draws in call order, so the meter's backdrop, drawn
-- after all this, is in front of them. The game's bars are read once for the HP numbers, the hints and (the boss bar,
-- in a fight) the journal, only when one wants them, and what the boss bar is on is then the meter's to know too; the
-- player's HUD only for his numbers and while he has a meal or a sign with a time (in a talk camera_taken has asked for
-- it before).
local function world_parts(t)
    local v, hints = settings.values, BarsFrame.hints_on()
    local over, at_boss = v.enemy_hp_numbers ~= "off", v.boss_hp_numbers ~= "off"
    local bars = over and BarsFrame.read_gauge("enemy bars", gauges.shown, t) or nil
    local noted = v.journal and S.fight ~= nil  -- which fights are with a boss, for the journal's session
    local boss = (at_boss or hints or noted) and BarsFrame.read_gauge("boss bar", gauges.boss, t) or nil
    local meal = BarsFrame.read_gauge("meal time", BarsFrame.meal, t)
    local ailments = BarsFrame.read_gauge("ailment time", BarsFrame.ailments, t)
    local hud = (v.player_numbers ~= "off" or meal or ailments)
        and BarsFrame.read_gauge("player bars", gauges.player, t) or nil
    DebugLog.note_bars_gone()
    if bars then guard("enemy bars", BarsFrame.enemy_bars_frame, bars) end
    if at_boss and boss then guard("boss bar", BarsFrame.boss_bar_frame, boss) end
    -- the HP those numbers read, to the open fight and the meter's enemy line (built below)
    if S.fight ~= nil and (bars or (at_boss and boss)) then
        guard("meter hp", BarsFrame.meter_hp, bars, at_boss and boss or nil)
    end
    if boss and S.fight ~= nil then guard("boss of the fight", BarsFrame.note_boss, boss, v.journal) end
    if hud then guard("player numbers", BarsFrame.player_frame, t, hud, meal, ailments) end
    if hints then
        guard("boss signs", BarsFrame.signs_frame, t, boss)
        guard("buildup bars", BarsFrame.buildup_frame, t)
    end
    if v.damage_numbers then guard("damage numbers", damage_numbers_frame, t) end
end

-- Whether the scene is the game's alone in this frame, and whether the time a summary has left stands still meanwhile:
--   a ferrystone takes the player away (game/warp.lua; he may be gone meanwhile): it does;
--   he is not there (`world`) for another reason, on the way to the title, at it or in a load: it goes on. A game that
--     never said who he is (S.player_seen) does not tell this either, and has the meter all the same;
--   he is in a talk (game/talk.lua) and nothing is left of the game's own HUD: it stands still. A boss's lines in a
--     fight are a talk as well, but the fight and the HUD go on. The HUD is asked for here in a talk alone, whatever
--     the settings want of it. It is gone when it is not drawn or has faded out to nothing (till then what the mod
--     draws at its bars fades with it), and one that cannot be found or read counts as gone;
--   the game's screen fade is up (game/fade.lua), with him there: it stands still, for the player sees nothing of it.
-- They are asked in this order, none after the first that holds, and only while the meter would be there or, with
-- `parts`, something of world_parts may be: what the settings want by the game's bars, or a damage number that is live.
-- The meter that is being moved is the mod's screen's, whatever he does.
local function camera_taken(t, parts, world)
    local v = settings.values
    local meter = S.move == nil and not S.hidden and S.mode ~= "idle"
    if not meter and not (parts and (v.enemy_hp_numbers ~= "off" or v.boss_hp_numbers ~= "off"
            or v.player_numbers ~= "off" or v.meal_time ~= "off" or v.ailment_time ~= "off" or BarsFrame.hints_on()
            or v.damage_numbers and next(S.numbers.items) ~= nil)) then
        return false
    end
    local on, why = Warp.look()
    DebugLog.note_warp(why)
    if on then return true, true end
    if not world then return S.player_seen == true, false end
    on, why = Talk.look()
    DebugLog.note_talk(why)
    if on then
        local hud = BarsFrame.read_gauge("player bars", gauges.player, t)
        if hud == nil or hud.alpha <= 0 then return true, true end
    end
    on = Fade.up()
    return on, on
end

-- The hidden-stats panel, paused or not (the item and equipment screens pause the game): over those, under the meter's
-- backdrop; while the world is not there, nothing.
local function hidden_stats_frame(world)
    if not HiddenFrame.wanted() then return end
    if world then
        guard("hidden stats", HiddenFrame.measured_hidden_stats_frame, S.now)
        DebugLog.note_gone()
    elseif next(S.hidden_view) ~= nil then
        HiddenFrame.forget_hidden()
    end
end

-- The meter: hidden by the player, while the game is paused in a menu or has the scene to itself (`taken`), but always
-- there while it is moved, with the line of the keys over it. An error of its own ends the moving, for its place could
-- not be seen.
local function meter_frame(t, taken)
    local mode, hidden = S.mode, S.move == nil and (S.hidden or S.paused or taken)
    if not hidden then guard("models", build_models, t, mode) end
    local state = overlay_state(mode, hidden)
    MoveMeter.show(state)
    if draw_failed.off("overlay") then
        MoveMeter.cancel()
    else
        local actions, err = Overlay.draw(state, settings)
        draw_failed.note("overlay", err)
        if err then MoveMeter.cancel() end
        if type(actions) == "table" then apply_actions(actions, t) end
    end
    if not MoveMeter.on() then return end
    local err = MoveMeter.hints()
    if err then
        Hook.fail("moving the meter", err)
        MoveMeter.cancel()
    end
end

-- The toggle key, on the press edge; not while a key wait holds the keys back, not for the press that chose the key,
-- and not on the mod's screen, where the meter is not seen.
local function toggle_key(t, waiting)
    local vk = settings.values.toggle_key
    local down = reframework:is_key_down(vk) == true
    if down and not S.key_down and vk == S.key_vk and not waiting and not ScreenFrame.on() then
        set_hidden(not S.hidden)
        if not S.hidden then S.summary_at = t end
    end
    S.key_vk, S.key_down = vk, down
end

-- The time a summary has left stands still from one frame to the next when a talk, a ferrystone or the game's screen
-- fade hid it in the first (S.camera_taken_at, that frame's time); one that came since, or was opened, has all of its
-- own.
local function summary_waits(t)
    if S.camera_taken_at ~= nil and S.summary_at ~= nil then
        S.summary_at = math.min(t, S.summary_at + math.max(0, t - S.camera_taken_at))
    end
    S.camera_taken_at = nil
end

-- A summary that was seen long enough goes.
local function hide_summary(t)
    local after = Settings.hides_after_fight(settings.values) and 0 or settings.values.summary_autohide
    if S.mode == "summary" and not S.hidden and after > 0 and t - (S.summary_at or t) >= after then S.hidden = true end
end

local function window_frame(t)
    local open = reframework:is_drawing_ui() == true
    menu_open_or_closed(t, open)
    local waiting = Menu.capturing()
    S.fighting = S.clock:fighting()
    -- the screen's keys come before anything is drawn: a change they make is in the same frame
    local phase = ScreenFrame.step()
    local paused, on_hold = S.paused, Hold.on(S.hold)
    -- the player character there this frame (world_frame); without him nothing kept is read
    local world = S.world == true
    -- the debug collector's look at the player's weapons (at most once a second) and the hidden-stats evidence (every
    -- 2 s, and 1 s after a pause's end), after this frame's pause read; none while the world is not there
    if collecting() and world then
        guard("collector", Collector.weapons, S.now, player_character)
        guard("collector", DebugLog.stat_sample, t)
    end
    toggle_key(t, waiting)
    summary_waits(t)
    if not open and phase == nil and not paused and not on_hold then hide_summary(t) end

    if phase == "move" then
        Windows.draw("moving the meter", meter_frame, t)
    elseif phase == nil or phase == "dark" or phase == "light" then
        -- what is over the scene goes in a menu, a talk without the game's HUD, a ferrystone's scene, under the game's
        -- fade and without the player, what is on the game's screens stays
        local parts = world and not paused and not on_hold
        local taken, waits = false, false
        if not paused then taken, waits = camera_taken(t, parts, world) end
        if waits then S.camera_taken_at = t end
        if parts and not taken then world_parts(t) end
        hidden_stats_frame(world)
        meter_frame(t, taken)
    else
        ScreenFrame.draw()
    end
    save_while_editing(S.now, open or ScreenFrame.on())
end

-- Frame and menu ------------------------------------------------------------------------------------

-- The party read; another player character than the one remembered is a new world. A moment without a player
-- keeps the one remembered.
local function refresh_party()
    local addr = player_address()
    if addr ~= nil and S.player_addr ~= nil and addr ~= S.player_addr then reset_world() end
    if addr ~= nil then S.player_addr = addr end
    S.refresh_due = false
    actors.refresh()
end

local function poll_battle(t)
    local b = battle.poll()
    if b then handle(S.clock:on_mode(t, b.mode, b.ending)) end
end

local function tick_clock(t)
    handle(S.clock:tick(t))
end

-- Each step on its own: one that raises does not stop the others. The party read comes first, so that a new world
-- abandons the open fight before its battle mode is read.
local function game_frame(t)
    if S.refresh_due or S.refreshed_at == nil or S.now - S.refreshed_at >= REFRESH_EVERY then
        S.refresh_due, S.refreshed_at = false, S.now  -- a read that raises is not tried again on every frame
        guard("refresh", refresh_party)
    end
    guard("battle", poll_battle, t)
    guard("tick", tick_clock, t)
    -- the party's skill states, for the heal skills that tell nothing else (game/heals.lua): only in a fight
    if S.fight ~= nil then guard("heal skills", heals.sample, S.frame, frame_party) end
    guard("heals", heals.poll, S.frame, t, frame_party)
    guard("prune", S.attrib.prune, S.attrib, S.frame, t)
    -- the fights kept since the last frame, also inside a hook (off since then: not written)
    if S.history_write_due then
        if settings.values.history_file then HistoryJson.write_history() else S.history_write_due = nil end
    end
end

-- The world's time: what passes between two frames counts unless the game stood paused in the first of them, by a menu
-- or by the mod. So a fight's time and its end after quiet, the summary's auto-hide and all that goes by the clock in
-- the world stand still in a pause.
local function world_time(clock)
    if S.paused or S.hold.paused then S.stood = S.stood + math.max(0, clock - S.now) end
    S.now = clock
    return clock - S.stood
end

function M.on_frame()
    local t = world_time(now())
    S.t, S.frame = t, S.frame + 1
    frame_party = nil
    guard("world", world_frame, t)
    guard("frame", game_frame, t)
    guard("pause", pause_frame, t)
    if S.now - (S.language_at or -math.huge) >= LANGUAGE_EVERY then guard("language", apply_language) end
    guard("renderer", Gfx.begin_frame)
    guard("display", follow_display)
    guard("window", window_frame, t)
    guard("windows", Windows.hold, S.now) -- whatever became of them above
    guard("renderer", Gfx.end_frame) -- also after an error: the frame as far as it came
    guard("renderer", DebugLog.note_renderer)
    guard("picture", DebugLog.note_picture)
    frame_party = nil
end

-- Right before the game's LateUpdateBehavior. The game's GUI is written here, and in on_late_updated alone; and a pause
-- of the mod's is given back when no frame comes any more.
function M.on_late_update()
    guard("windows", Windows.tick)
    Gfx.tick()
end

-- Right after it: the game has moved its bars.
function M.on_late_updated()
    BarsFrame.follow_bars()
end

-- The game is given back first; then what the next start would miss is written: settings changed on the open screen, a
-- fight that ended in this very frame.
function M.on_script_reset()
    guard("windows", Windows.let_go)
    guard("settings", save_settings)
    if S.history_write_due and settings.values.history_file then guard("history", HistoryJson.write_history) end
    Gfx.on_reset()
end

function M.on_draw_ui()
    local actions, err = Menu.draw(settings, i18n)
    if err then Hook.fail("menu", err) end
    if type(actions) ~= "table" then actions = {} end
    apply_changes(type(actions.changed) == "table" and actions.changed or {})
    if actions.open_settings then ScreenFrame.open_settings() end
    if S.notice then imgui.text(S.notice) end
end

-- A party member's new character object joining his actor (actors.on_join), for the debug collector.
actors.on_join(function(actor, old, new)
    if collecting() then guard("collector", Collector.party_join, actor, old, new) end
end)

-- An address the game gave to another character (actors.on_reuse), for debug.log.
actors.on_reuse(function(old, new, old_go, new_go)
    guard("reuse", DebugLog.tell_reuse, old, new, old_go, new_go)
end)

function M.info()
    local h = Hook.info()
    return {
        version = VERSION, hooks = S.hooks_n, missing = table.move(S.missing, 1, #S.missing, 1, {}),
        fighting = S.clock:fighting(), history = S.history:count(), frame = S.frame, loads = S.loads,
        errors = h.errors, last_error = h.last_error, language = i18n.lang(), screen = Windows.phase(),
        renderer = Gfx.status(),
    }
end

M.version = VERSION

-- Start ---------------------------------------------------------------------------------------------

guard("install", install)
guard("language", apply_language)
if S.loads == 1 and settings.values.history_file then guard("history", HistoryJson.load_history) end

-- The callbacks of the first load call the handlers of the latest one.
local function run(name)
    local m = rawget(_G, "DD2DM")
    local fn = type(m) == "table" and m[name] or nil
    if type(fn) ~= "function" then return end
    local ok, err = pcall(fn)
    if not ok then pcall(Hook.fail, name, err) end
end

if not S.callbacks_requested then
    S.callbacks_requested = true
    -- registered from BeginRendering, so that a reload from inside a frame callback is safe
    re.on_pre_application_entry("BeginRendering", function()
        if not S.callbacks_registered then
            S.callbacks_registered = true
            local ok, err = pcall(function()
                re.on_frame(function() run("on_frame") end)
                re.on_draw_ui(function() run("on_draw_ui") end)
            end)
            if not ok then pcall(Hook.fail, "callbacks", err) end
        end
        -- REFramework builds since 2026-08 remove a callback that returns STOP; older ones ignore it
        return re.CallbackNextAction and re.CallbackNextAction.STOP
    end)
end

-- At load, not from BeginRendering: a callback of an application entry is not added from inside another one's.
if not S.native_requested then
    S.native_requested = true
    for _, add in ipairs({
        function() if re.on_script_reset then re.on_script_reset(function() run("on_script_reset") end) end end,
        function() re.on_pre_application_entry("LateUpdateBehavior", function() run("on_late_update") end) end,
        function() re.on_application_entry("LateUpdateBehavior", function() run("on_late_updated") end) end,
    }) do
        local ok, err = pcall(add)
        if not ok then pcall(Hook.fail, "callbacks", err) end
    end
end

if log then
    if #S.missing > 0 then
        pcall(log.warn, "[DD2DamageMeter] game methods not found: " .. table.concat(S.missing, ", "))
    end
    -- "[DD2DamageMeter] Hidden Numbers 2.0.0 loaded (load 1), hooks: 12, missing: 0": the README tells a player who
    -- reports a bug to look for "Hidden Numbers" in REFramework's log; the tag is the files' name, as in the line above
    pcall(log.info, string.format("[DD2DamageMeter] %s %s loaded (load %d), hooks: %d, missing: %d", Menu.TITLE,
        VERSION, S.loads, S.hooks_n, #S.missing))
end
return M
