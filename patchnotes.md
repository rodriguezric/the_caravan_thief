# Patch Notes

## 2026-12-15 12:48 EST — `bugfix_glasses_square_frame_standard` (v0.15.4)

Glasses are drawn as real glasses: a square frame round white glass.

- Anyone wearing glasses gets a square frame round each eye with opaque
  white glass, a bridge over the nose and arms back to the ears; the frame is
  dark on light skin and light steel on dark skin. Before, glasses were a bar
  over each eye with the eye still showing (jrpg_art_style v1.4.0,
  godot-jrpg-style v1.22.0). No one in the current cast wears glasses yet.
- `art_people.gd`: new `_glasses()` and `_frame_col()` (a spec's `frame`
  colour overrides), drawn after the blush, freckles and scar so nothing cuts
  into the frame; the old bar in the eye loop is gone.
- `tools/autotest.gd`: `CT_TEST=glasses` renders a wearer on light and dark
  skin, front / side / back, in every mood and blink, checks the pixels, and
  saves `glasses.png` and `glasses_zoom.png`.

## 2026-12-15 12:46 EST — `bugfix_marker_centre_on_whole_target` (v0.15.3)

Objective markers now sit centred over the thing they point at.

- The marker leading Rook to the cream wagon in the camp sat over the wagon's
  left wheel; it now sits in the middle of the wagon. Markers on doors, exits,
  props and people all centre on the whole thing, not one tile of it
  (godot-jrpg-style v1.21.0, rule 7b3).
- `world.gd`: new `marker_x(tile)` (someone standing there, a prop on the tile
  or just above it, a door run on the row or the row above, an exit rect,
  else the tile centre); `show_marker` uses it and keeps the requested tile as
  metadata; props record `{tile, area, sprite}` in `prop_spans`.
- `story.gd`: saves the marker's requested tile instead of reading it back
  from the sprite's position, so a centred marker can't save the next tile.
- `tools/autotest.gd`: `CT_TEST=markers` checks all 10 story markers against
  the map data, with a screenshot each.

## 2026-12-04 10:15 EST — `bugfix_stat_note_over_battle_header` (v0.15.2)

A stat note still on screen as a battle opens no longer covers the battle's help line.

- Notes like 'LOYALTY ++' from a choice just before a fight (the Gorge
  Bridge ambush) used to stay at the top of the screen over the battle's
  turn order and help bar; they now slide down below them when the battle
  opens, and back up after.
- `main.gd`: `_notes_y()`; `_place_notes()` moves the stack's y as well as
  its x every frame (before, y was set only when a note was added).
- New autotest `CT_TEST=notebattle` (fails on the old code: y 22 in
  battle).

## 2026-12-04 10:14 EST — `bugfix_s3_fen_pops_into_wagon` (v0.15.1)

In the wagon (S3, "Get Fen"), Fen and the hunter now climb in through the slit canvas instead of popping into view.

- Fen fades in standing in the cut canvas at the bottom of the wagon and
  walks up beside Rook (around wherever Rook is standing), then turns to
  him; the hunter comes in the same way a moment later. No more
  'spawned in plain view' warnings on that branch.
- `Story.enter()` takes `extra.gap` (a world point): an opening that isn't a
  door tile; the arrival fades in there like a doorway, then walks on.
  `story_act1.gd`: `_s3_fen` uses it via `_wagon_gap()` and
  `_wagon_free_col()`.

## 2026-12-04 10:01 EST — `feature_save_resume_exact_spot` (v0.15.0)

Save & quit while walking around now puts you back on the exact spot when you load, with nobody replaying the scene's intro.

- In any free-walking stretch (the waystation, the ridge, the Dry Well camp,
  the wagon, the Rookery, Kesh Crossing, the shrine terrace, the Pass of
  Teeth), Save & quit records the map, your exact position and facing, where
  everyone stood, the marker, music and light. Continue brings it all back
  and fades in with the area name; the scene carries on from there.
- The quit question says which you'll get: "Loading puts you back right
  here." or, mid-cutscene, "Loading starts this scene over." The title's
  slot line names where you stood.
- A save that can't be rebuilt falls back to the scene's start, using the
  run as it was when the scene began, so nothing the scene gave is given
  twice.
- Fixed: quitting to the title while walking could let the old scene run on
  for a frame, saving the next scene over your slot (and logging a script
  error). Also no more 'size_changed already connected' and missing-logs
  errors after quitting to the title, and an achievement toast still on
  screen no longer logs a script error when you quit.
- `Story`: `set_phase`, `idle`, `snapshot`, `save_here`, `resume_phase`,
  `resume_explore`, `restore_marker`; `play()` resumes `Game.run.location`
  or restores `Game.run.scene_start`. Each act lists `phases()`, and each
  scene's intro moved into `_<scene>_intro()`. `main.field_menu` records the
  spot as the menu opens; `pause_menu.gd` saves it; `Game.slot_info` uses
  the spot's name. `crash_guard.gd` tolerates a missing log folder;
  `shell.gd` connects `Fullscreen.sync` once.
- New autotest `CT_TEST=resume` (with `CT_AUTOPLAY=1`): for each of the 8
  stretches, walk off the entry spot, save (P1 through the real pause menu),
  quit, Continue from the title, check map, position and facing, that no
  cutscene played, and that the scene plays on; plus a save while busy
  refused and a slot without its spot starting the scene over.

## 2026-12-04 09:37 EST — `feature_accessibility_options` (v0.14.0)

The full accessibility set: screen shake levels, fewer flashes, toggle run, auto-advancing text, colour assist and assist mode.

- Settings > Accessibility now has, each with a help line under the list:
  - Reduced motion (as before).
  - Screen shake Off / Low / Full (an old on/off setting carries over).
  - Flashes Full / Reduced: screen flashes at about a third, and the
    stealth meter no longer jitters.
  - Toggle run: press Run once to run, again to walk (touch keeps pushing
    the stick far to run).
  - Auto-advance text: each page moves on by itself after a reading pause;
    choices still wait for you.
  - Colour assist: danger cues (the stealth meter, a mark's eye, slips and
    twitches) go orange on blue instead of red on yellow, and the minigame
    help says so.
  - Assist mode: your crew takes half damage and minigames run at 80% pace.
    Story, choice and ending achievements still unlock; the five that
    measure doing it unaided (Untouchable, Ghost of the Dry Well,
    Locksmith, Featherlight, Greedy Hands) don't while it's on.
  - Text speed and battle speed (as before).
- New `scripts/access.gd` (`Access`, with its own `DEFAULTS` and
  `clean_settings()`); every motion, shake, flash, run, auto-advance,
  colour, damage, pace and achievement check reads `Access`, never the
  settings dictionary (`main.gd`, `world.gd`, `dialog.gd`, `battle.gd`,
  `minigame.gd`, `mg_lockpick.gd`, `mg_pickpocket.gd`, `achievements.gd`,
  `game.gd`, and the 20 reduced-motion checks).
- New autotest `CT_TEST=access` measures each effect (shake offsets per
  level, flash alpha, walking distance with toggle run, an unpressed page
  moving on, colours, damage taken 10 vs 5, minigame pace, a skill medal
  held back while a choice one unlocks, help lines fitting, migration).

## 2026-12-04 09:26 EST — `feature_key_rebinding` (v0.13.0)

Keys and gamepad buttons can be rebound in Settings > Controls.

- The Controls page lists each action (OK, Back, Run, the four directions)
  with its key and its gamepad button. Pick one and press the new key or
  button. The alternates (WASD, Enter and Space, the stick) stay as they
  are. A key already used by another action swaps places with your old one,
  so nothing is ever unbound or doubled up. F11 and Alt combinations (used
  for fullscreen) are refused, and the capture gives up after 5 seconds.
  "Reset controls to defaults" puts them all back. Bindings are saved per
  machine and every on-screen prompt shows the new key or button at once.
- New `scripts/controls.gd` (`Controls`: table, apply, rebind, reset);
  `main.gd` builds the input map through it; `settings_screen.gd` Controls
  page (`bind` rows, `_capture`, `bind_text`); `input_prompts.gd`
  `raw_press` signal (the game's screens get no `_input` of their own);
  `game.gd` `bindings` setting (kept by "Reset settings").
- New autotest `CT_TEST=rebind` (rebinding by real key and pad presses, the
  swap, F11 / Alt refused, prompts following, nothing unbound or doubled,
  reset; `CT_PHASE=2` checks a saved binding at start).

## 2026-12-04 09:23 EST — `feature_display_settings_page` (v0.12.0)

Settings has pages, and desktop builds get a Display page: window mode, window size, scaling, borders, VSync, frame cap and what happens in the background.

- Settings is now a main page (volume, then Display... / Controls... /
  Accessibility..., then stored data) with a page for each; Back returns to
  the main page. The platform decides what shows: desktop gets Display...,
  a browser gets a plain Fullscreen row, and a phone with no gamepad has no
  Controls page.
- Display page (desktop): Windowed / Borderless / Fullscreen (exclusive);
  window size 2x-6x (as big as the screen allows), centred; Sharp
  (whole-pixel steps) or Fill scaling; Ink or Black borders; VSync; a frame
  cap (off, 30, 60, 120, 144); and in the background keep playing, pause, or
  pause and mute (back on the field, the pause menu opens so you pick up
  when ready). Everything applies at once and is remembered per machine.
  Browsers and phones keep whole-pixel scaling.
- New `scripts/display.gd` (`Display`, with its own `DEFAULTS` and
  `clean_settings()` merged into the one settings file via
  `Game.defaults()`); `settings_screen.gd` pages (`page_rows`, `fn_value`,
  `fn_step`, `_open_page`); `shell.gd` scaling and border colour,
  `relayout()`; `fullscreen.gd` uses the chosen fullscreen kind and restores
  the window size; `game.gd` focus notifications.
- New autotest `CT_TEST=display` (every row by real presses, its effect, the
  file; `CT_PHASE=2` checks it all comes back at start; `CT_WEB=1` checks
  the browser layout); the fullscreen test uses the Display page on desktop.

## 2026-12-04 09:16 EST — `bugfix_script_error_notice` (v0.11.23)

A script error now shows a small notice that fades away, and saves a report, instead of failing silently.

- On the first script error of a session, a strip at the top of the screen
  says something went wrong, that the game carries on, where the report is,
  and the script and line, for about six seconds. It never pauses the game
  or takes input. The report (version, platform, error, backtrace; later
  errors appended) goes to the logs folder, keeping the last ten.
- If the game was closed by a hard crash, the next launch saves a report
  with the end of that session's log and says so once after the company
  card (desktop and Android; not in a browser).
- New `scripts/crash_guard.gd` (`CrashGuard`, a Logger; test runs write
  under CT_DIR/logs and show the notice only with CT_CRASH_UI=1);
  `game.gd` installs it and clears the crash marker on a clean exit or in
  the background; `main.gd` shows the previous-crash notice.
- New autotest `CT_TEST=errnotice` (with CT_CRASH_UI=1): a deliberate
  error, the notice naming the script and line, the game not paused, the
  player still moving, one report with a backtrace, one notice, and the
  notice fading away.

## 2026-12-04 09:15 EST — `bugfix_build_text_via_build` (v0.11.22)

The web version says your saves are kept in the browser; developer switches are ignored in release builds.

- In the browser build, the Load / New Game slot list and Settings > STORED
  DATA now say "Saves are kept in this browser only.", and Clear progress
  mentions that clearing the site's data deletes them too.
- The CT_* test switches and ./run_scene / ./faces arguments now only work
  in debug builds; a release export ignores them. The window title is set
  in code (the save folder keeps its name).
- New `scripts/build.gd` (`Build`: is_web, is_mobile, saves_note,
  window_title, dev_env, dev_args; CT_WEB=1 makes a debug run answer as
  web); every environment / argument read in `game.gd`, `main.gd`,
  `battle.gd`, `minigame.gd`, `sfx.gd`, `story_part.gd` goes through it;
  `title_screen.gd` and `settings_screen.gd` show the note.
- New autotest `CT_TEST=build` (with and without CT_WEB=1).

## 2026-12-04 09:10 EST — `bugfix_held_direction_repeat` (v0.11.21)

Holding a direction scrolls through lists, so the whole game plays on a gamepad.

- Holding Up/Down (or Left/Right) on a list used to move one row and stop.
  Now every list repeats while the direction is held (after 0.35 s, then
  every 0.08 s): menus and choices, Settings, the shop, Items, Skills,
  Achievements, Records and Endings pages, the pause menu's crew pages and
  battle targets. A held direction stops at the end of a list; a fresh press
  wraps round. Toggles and choices in Settings step once per press; volume
  sliders slide while held.
- New `scripts/nav.gd` (`Nav` autoload: `pressed`, `is_repeat`, `step`);
  `menu.gd`, `battle.gd` target pick, `settings_screen.gd` (`_next_row`),
  `shop_window.gd`, `items_window.gd`, `skills_window.gd`,
  `achievements_screen.gd`, `records_screen.gd`, `endings_screen.gd`,
  `pause_menu.gd`.
- New autotest `CT_TEST=padplay`: gamepad events only; holds and presses
  on Settings, a choice, the shop and Achievements, and B to close.

## 2026-12-04 09:01 EST — `bugfix_literal_key_prompts` (v0.11.20)

Control prompts match how you're playing: keyboard keys, your gamepad's own buttons, or touch wording.

- Every on-screen prompt used to name keyboard keys ("Z continue", "Z grab
  X go", "Press Z when the pin...", "Arrows move   Z ok   X back"), which
  was wrong on a gamepad and on touch. Prompts now show the bound key as a
  small keycap, or the pad's own button for Xbox, PlayStation, Switch and
  Steam Deck, and touch players get touch wording ("Tap to continue", "Hold
  the screen..."). They switch as soon as you use a different input, follow
  the actual bindings, and lines that stay on screen rewrite themselves.
- Covered: battle results, the ending card, the opening's skip line, the
  title, Records and Endings, the shop, Settings (the CONTROLS rows and the
  hint line), every minigame card (help text and keys), Mara's pack, and
  the first "how to move" tip.
- New `scripts/input_prompts.gd` (`Prompts` autoload: text, press, watch,
  scheme tracking) and `scripts/glyphs.gd` (key and pad glyphs packed into
  the pixel font); `pixfont.gd` build packs wider glyphs; `Minigame`
  `help_touch` / `keys_touch`.
- New autotest `CT_TEST=prompts`: Settings and the lockpick and loot cards
  under keys, each pad family and touch, no prompt too wide, real key / pad
  / touch events switching the scheme, and a rebind showing in the prompt.

## 2026-12-04 08:50 EST — `bugfix_fullscreen_switch` (v0.11.19)

Fullscreen is one remembered switch: F11, Alt+Enter, Settings, or the title's corner button.

- Desktop had no fullscreen at all, and the web build forced it on the first
  touch every visit. Now F11 and Alt+Enter toggle it anywhere, Settings has a
  DISPLAY > Fullscreen row, and the title screen has a small corner button
  for mouse players (with a "Fullscreen (F11)" hint on hover). The choice is
  saved per machine and applied at start; on web it comes back on the first
  key, click or tap (phones in a browser default to fullscreen, as before).
  Leaving fullscreen another way (the OS, Esc in the browser) turns the
  setting off too. Native phone builds don't show the switch.
- Alt+Enter never confirms an open menu or choice (Enter is taken off
  "accept" while Alt is held).
- Resetting settings keeps the current fullscreen state.
- New `scripts/fullscreen.gd` (`Fullscreen`: set_on/toggle/sync/
  apply_startup/on_user_input/guard_alt_enter, `CornerButton`);
  `shell.gd` `_input` (F11, Alt+Enter, mouse clicks/hover for the
  "mouse_buttons" group) and `_process`; `game.gd` `fullscreen` setting,
  `reset_settings()`; `settings_screen.gd` Display row; `title_screen.gd`
  corner button; `touch_controls.gd` `_web_unlock` uses `on_user_input()`.
- New autotest `CT_TEST=fullscreen`: every path, window vs. setting vs. file,
  a window change made elsewhere, and Alt+Enter over an open choice.

## 2026-12-03 20:43 EST — `bugfix_export_web_upload` (v0.11.18)

`./export_web` now builds the web version and uploads it, printing its URL.

- The old script only built into `exports/`. It's now the house export-web
  script: it checks for a "web" export preset, builds into `exports/web/`,
  checks the build is complete, makes the game's folder on the server and
  uploads it, then prints https://rodriguezric.com/01_the_caravan_thief/.
  `./export_web --no-upload` only builds.
- `export_web` (from the export-web skill template), `README.md` Running
  section.

## 2026-12-03 20:42 EST — `bugfix_emote_replace_on_pose_change` (v0.11.17)

Emote bubbles stay on the head when someone moves, kneels or hops.

- A bubble ("!", "?", a music note, sweat) was placed once when it popped up,
  so a pose change (kneel, sit, hurt, a gesture), a walk frame or a hop while
  it was up left it floating in the air or sunk into the head. It now
  follows the top of the head on every frame, with its tail tip 2 px above
  it (it was 1 px).
- `scripts/actor.gd`: `_process()` re-places the bubble at `head_top()`;
  `emote()` offset (-6, -13) -> (-6, -14).

## 2026-12-03 20:41 EST — `bugfix_eyebrows_on_every_face` (v0.11.16)

Every face now has eyebrows, shaped by the mood.

- Brows used to appear only in a few moods, as single skin-shade pixels.
  Every face now has a three-pixel brow flush on each eye, with a tail past
  the outer edge, coloured from the hair (darkened so light hair still
  reads; bald faces get a soft dark brow). Mood shapes it: level when calm,
  inner ends up when sad, worried or scared, slanted down when angry or
  determined, lifted a row in shock.
- Two brow types: straight, and arched (the tail a pixel lower) for Mara,
  Dosha and the townswomen and pilgrims. A spec's own `brows` key wins.
- `scripts/art_people.gd`: `BROW_SHAPES`, `BROW_MOOD`, `_brow()`,
  `_brow_type()`, called from `_face()` for every eye.
  `scripts/data.gd`: `fem` on Mara and Dosha.

## 2026-12-03 20:40 EST — `bugfix_choice_option_overflow_warning` (v0.11.15)

Choice options are now checked to fit on one line.

- Every choice option must fit one line of the choice box. `ask()` now warns
  "Choice overflows" in the log for any option that's too wide, and a new
  `CT_TEST=choices` measures every option list in the scripts (inline arrays,
  arrays in variables plus what's appended to them, {"text": ...} entries,
  item names) with the real font: 83 options, 0 overflow. Both full routes
  log no overflows. (No option needed shortening.)
- `scripts/dialog.gd`: `CHOICE_W`, `choice_fits()`, warning in `ask()`.
  `tools/autotest.gd`: `_choices_test()`, `_option_strings()`.

## 2026-12-03 19:16 EST — `bugfix_endings_screen_touch_closable` (v0.11.14)

The Endings screen can be paged, scrolled and closed by touch.

- On a phone the Endings screen showed no B button and ignored taps, so it
  couldn't be closed. It now shows B while open, its page tabs (Endings,
  Last Route, Legacy) turn by tap, and a finger drag scrolls the list.
- New `CT_TEST=touch_screens` autotest: opens Endings, Achievements, Records,
  Settings, Items, Skills and the Load list, checks each is tappable with B
  showing, closes it with a real finger on B, then reopens it and closes it
  with a real cancel press. 7 screens, 0 problems.
- `scripts/screens/endings_screen.gd`: `tap()`, `scroll_by()`, joins
  `tap_targets` in `run()` and leaves on close.
  `scripts/screens/title_screen.gd`: `pick_slot()` works without the title
  menu built. `tools/autotest.gd`: `_touch_screens_test()`.

## 2026-12-03 19:14 EST — `bugfix_foes_leave_no_trace` (v0.11.13)

A foe that's out of the fight leaves no trace on the field.

- A beaten-but-spared foe (the Factor, Mara, Old Fen) used to stay kneeling
  on the field for the rest of the fight; they now take their kneel beat and
  then fade away. Struck-down foes fade out completely (they were only made
  transparent before), bolting beasts are hidden once off-screen, and any
  intent mark over a foe goes with them.
- Every enemy exit (struck down, kneel, bolt, removed by the story) ends in
  one `vanish(u)` helper.
- `scripts/battle/battle.gd`: new `vanish()`; `knock_out()` and `remove()`
  use it; `_update_intent_marks()` skips hidden foes.

## 2026-12-03 19:11 EST — `bugfix_battle_help_line_setter` (v0.11.12)

Every line on the battle help bar now fits; nothing is cut off mid-word.

- The Factor's moves ("...Someone's strength leav"), several skill and blade
  art descriptions, Foreknowledge and Smoke were too long for the one-line
  help bar and got clipped. They now have terse help lines of their own; the
  full descriptions are kept for everywhere else.
- Foreknowledge's summary of what every foe will do now picks the longest
  form that fits (names, moves and targets; then moves and targets; then
  just moves) instead of running off the bar with three foes.
- All help-bar text goes through one setter, `_help()`, which warns "help
  overflows" in debug builds. New `CT_TEST=help` measures every line the bar
  can show, templates filled with the longest names: 69 lines, 0 overflow.
- `scripts/battle/battle.gd`: `_help()`, `help_fits()`, `sub_help()`,
  `foresight_line()`, `help_samples()`, `COMMAND_HELP`, `HELP_W`; enemy move
  messages use a move's `help`. `scripts/battle/battle_defs.gd`,
  `scripts/data.gd`: `help` keys. `tools/autotest.gd`: `help` scenario.

## 2026-12-03 19:07 EST — `bugfix_battle_target_tap_nearest_centre` (v0.11.11)

Tapping a foe in battle picks that foe, even when it stands close to another.

- Each fighter's touch box is now centred on its body (about 12 px x size
  each side of the feet, from the top of the head to the feet), and where
  two boxes overlap the fighter whose body is nearest the finger wins.
  Before, the first fighter in the list whose box held the point won, so a
  tap on a jackal or hunter standing near another could pick its neighbour.
- New `CT_TEST=touch_targets` autotest: in every multi-foe fight it taps each
  foe's body twice and head twice through `choose_target()` (which every
  targeting command uses). Now 38 taps, 0 wrong (the old code got 6 wrong).
- `scripts/battle/battle.gd`: new static `tap_rect()`; `tap()` picks the
  nearest body centre. `tools/autotest.gd`: `_touch_targets_test()`.

## 2026-12-03 19:05 EST — `bugfix_door_and_event_reachability_checks` (v0.11.10)

Every door and examinable spot is now checked to be reachable, and autoplay uses them the way a player does.

- Events on a door tile now answer on the wall below the door too, so a
  door up in a wall face can always be used from the floor in front of it.
- Autoplay walks Rook up to the desk, the chest, the stores, the poster, the
  altar and the cliff and checks that pressing OK there finds them, instead
  of jumping straight into their scenes; a spot the player couldn't use now
  fails the playthrough with an `auto_use` error.
- New `CT_TEST=maps` autotest: every event on all 11 field maps must be
  faceable from the map's main walkable floor (now: 33 events, 0
  unreachable).
- `scripts/world.gd`: `event_tiles()`, `approach()`, `STEPS`; events and prop
  events register through `event_tiles()`. `scripts/story/story.gd`:
  `auto_use()`. `scripts/story/story_act1/2/3.gd`: autoplay uses
  `auto_use()`. `tools/autotest.gd`: `_maps_test()`.

## 2026-12-03 18:55 EST — `bugfix_scene_entrances_and_exits` (v0.11.9)

Nobody pops into or out of view any more: arrivals walk in, departures walk out.

- Mara comes up the road and in through the Rookery's gate instead of
  appearing beside it; the Factor walks up to the Shrine from the south road
  and back down it instead of appearing and vanishing on the path; at Kesh
  Crossing the ox cart rolls in from the west edge and across the square
  (the Factor slips away behind it, as the narration says) and on out of
  the square, instead of appearing mid-square and vanishing later.
- The bridge hunters' vault over the rail now fades them in across the whole
  vault, not in a blink.
- New story helpers `enter()` / `leave()` (from a door: fade in the doorway
  and step out; from anywhere else: start just beyond the camera's view and
  walk in) per godot-jrpg-style v1.4.0 / jrpg_art_style entrances.md.
- New pop audit: `spawn()`, `hide()`, `show()` and `remove_npc()` warn
  ("... in plain view") when they happen to someone the camera can see on a
  visible field. Both full routes now run with no such warnings.
- `scripts/story/story.gd`: `enter()`, `leave()`, `_offstage()`, audited
  `spawn()`/`hide()`/`show()` (`fade_in` option). `scripts/world.gd`:
  `view_rect()`, `door_at()`, `field_showing()`, `in_view()`, `audit_pop()`.
  `scripts/story/story_act2.gd`: `_s4` Mara, `_s5_factor()`, `_s7_factor()`.
  `scripts/story/story_act3.gd`: bridge ambush vault.

## 2026-12-03 18:43 EST — `bugfix_player_spawns_inside_wall` (v0.11.8)

Rook no longer ends up inside walls and snaps a tile.

- In the Factor's wagon (S3), Rook's startled hop away from the hunter's hook
  landed him inside the wagon's back wall, and the field watchdog then
  snapped him a tile over. A startled hop (`jump_back`) on a field map now
  stops short of any wall.
- The S1 autoplay step that overhears Ollo placed Rook on the sacks at the
  Saltway instead of the listening spot beside them; it now uses the same
  tile as the listen event.
- `scripts/actor.gd`: `jump_back()` shortens the hop against solid tiles; new
  `_world()`. `scripts/story/story_act1.gd`: S1 autoplay "ollo" tile
  (18,6) -> (18,5).

## 2026-12-03 18:38 EST — `bugfix_battle_results_suspicion_total` (v0.11.7)

The results card shows one summed Suspicion line instead of one per blade art.

- A sword-heavy fight used to stack "Suspicion +1" / "Suspicion +2" once for
  every blade art, filling the card and pushing lines like "The Factor was
  spared." off the bottom. Repeated "<name> +N" changes now add up into one
  line ("Suspicion +6"), so the rest of the card fits again.
- `scripts/battle/battle_results.gd`: new static `merge_changes()`, used when
  the card lists the battle's changes.

## 2026-12-03 18:37 EST — `bugfix_achievement_toast_covers_battle_objective` (v0.11.6)

Achievement toasts wait until a battle is over instead of covering its objective.

- An achievement earned mid-fight (Thousand Hands, Dominion, Everyone Is a
  Thief...) used to slide its gold card over the objective badge ("DEFEAT
  THEM", "HOLD THE BRIDGE: 3") and the end of the help line. Toasts now
  queue while a battle is on screen and the results card is up, then show
  once the fight has closed.
- `scripts/main.gd`: new `_toasts_held()` (hold_toasts or a live battle);
  `_show_toasts()` waits on it and tucks away a toast if a battle starts
  mid-slide.

## 2026-12-03 18:35 EST — `bugfix_battle_status_words_over_help_line` (v0.11.5)

Status words and numbers in battle no longer pop up on top of the help line.

- PINNED, EXPOSED, MARKED, SHOTS and damage numbers over a fighter standing
  high on the stage used to rise straight onto the one-line help bar and
  cover the action name. They now start low enough that even the top of
  their hop stays below it.
- `scripts/battle/battle.gd`: `popup()` clamps its start height; new
  `HELP_BOTTOM`.

## 2026-12-03 18:34 EST — `bugfix_loot_names_and_desc_clipped` (v0.11.4)

Loot cards show their whole names, and descriptions are no longer cut off.

- In the loot grab, a name too long for its card ("Bolt of Dyed Silk")
  now wraps onto a second line, centred, instead of being chopped to
  "Bolt of Dyed".
- The description under the cards wraps onto two lines beside the bag
  instead of stopping mid-word ("...in case anyon"). A debug warning fires
  if one ever needs three.
- `scripts/minigames/mg_loot.gd`: `_draw_game()`.

## 2026-12-03 18:33 EST — `bugfix_dialog_name_tag_before_box` (v0.11.3)

The speaker's name tag and portrait no longer show up before the dialog box does.

- The name tag now rides on the top edge of the dialog box, so it slides up
  with the box instead of hanging in mid-air while the box is still below
  the screen.
- The first portrait of a conversation waits for the box to finish sliding
  in before it fades and slides into place, so a face never sits alone over
  the picture, a battle or a dark screen.
- `scripts/dialog.gd`: `_process()` keeps `name_box` at the box's top edge;
  `_set_portrait()` delays the slide-in while the box is still rising;
  `_prepare()` places the tag from the box position.

## 2026-12-03 18:31 EST — `bugfix_stat_notes_behind_portrait` (v0.11.2)

Stat and lore notes no longer slide under the dialog portrait.

- When a speaker's portrait is up on the left, the stack of notes ("FEN'S
  TRUST ++", "LOYALTY +", "YOU REFUSED THE BLADE"...) sits just to the right
  of the portrait frame instead of behind it, and glides back to the corner
  when the portrait goes away. With a right-side portrait or none, nothing
  changes.
- `scripts/main.gd`: new `_notes_x()` / `_place_notes()` (called from
  `_process`); `_note()` places the stack with them.

## 2026-12-03 18:29 EST — `bugfix_s9_factor_missing_from_far_cliff` (v0.11.1)

The Factor is now actually on the far cliff when S9's narration says he watches from it.

- After the crew make it across Gorge Bridge (the "protect" ending of S9),
  the Factor walks along the far canyon rim from the edge of the shot, small
  with distance. When the narration says he watches, the crew turn to look
  back at him, he raises a hand, then turns and walks back the way he came.
- The close bridge shot now lifts less while the narration box is up, so
  both the rim and the crew on the deck stay in view.
- `scripts/story/story_act3.gd`: `_s9_after()` protect branch, new `_rim()`
  / `_rim_path()`. `scripts/cinema.gd`: new `max_lift` (default 30, as
  before).

## 2026-12-03 18:15 EST — `feature_dosha_shop_items_window` (v0.11.0)

Dosha's stall is now a proper shop window instead of a list of text lines.

- Talk to Dosha: she greets Rook first ("Back again, darling?" on later
  visits), then offers Trade / Ask about the map / Leave. Trade opens the
  shop over the stall.
- The shop is the items window in buy mode: a SHOP header, Buy and Sell
  tabs, the purse top right, rows with each thing's icon, name and price
  (dimmed when Rook can't afford it), and a detail pane with the big icon,
  price, weight and how telling it is (for goods), the description, and a
  "Buy for N coin" / "Sell for N coin" / "Not enough coin" line.
- Z buys or sells, X leaves, Left/Right switch tabs. By touch: tap a tab,
  tap a row to pick it and again to buy or sell, or tap Leave. Each deal
  shows a short note with the thing's icon. By touch the purse steps left
  of the B button.
- Dosha still won't touch the Factor's ledger (said once now), still
  drops a sold icon into her bucket of saints, and every sale is still
  recorded for the route summary.
- New `CT_TEST=shop` autotest: greeting, buying by keys until broke,
  selling, buying by double tap, Leave and X. Prints PASS or FAIL lines.
- `scripts/screens/shop_window.gd` (new `ShopWindow`, reuses
  `ItemsWindow._icon_at` / `info`). `scripts/story/story_act2.gd`:
  `_s5_dosha()`, `_dosha_trade()`, `DOSHA_STOCK` (replaces `_dosha_buy` /
  `_dosha_sell`). `tools/autotest.gd`: `_shop_test()`, `_tap_game()`.

## 2026-11-12 20:28 EST — `feature_stealth_and_transition_autotests` (v0.10.0)

Automated tests for stealth catches and field flashes between scenes.

- New `CT_TEST=stealth` scenario: in S2, walks Rook into a lantern and checks
  that exactly one fight happens and that he isn't re-spotted while hiding
  (`CT_HIDE_SECS`, default 6). It then walks him into a lantern again and
  checks the second catch is the dragged-out scene, not a second fight, and
  that it gets him into the cream wagon with `noise` and `injured` set.
  Prints `[auto] stealth PASS` or one FAIL line per problem.
- The `story` runner now watches transitions every frame. If the field shows
  for less than `CT_FLASH_MAX` seconds (default 0.8) between a battle,
  minigame or cutscene and the next cutscene, it prints `[auto] FLASH`, takes
  a screenshot (with `CT_OUT`) and counts the flash in a closing
  `[auto] transitions:` line. A full autoplay run currently reports 0.
- `CT_TEST=flashcheck` stages one such flash to prove the watcher catches it.
- `tools/autotest.gd`: `_stealth_test()`, `_watch_transitions()`, `_cover()`.
  `scripts/world.gd`: `spotted_count`. `scripts/story/story_act1.gd`: the S2
  autoplay steps aside when the `ct_hold` flag is preset.

## 2026-11-12 20:14 EST — `feature_close_bridge_backdrop_for_character_shots` (v0.9.0)

A close-up Gorge Bridge backdrop, so the S9 aftermath happens on the bridge
itself.

- New `bridge_near` cine: planks across the lower third with a breathing sag,
  rope rails and hangers, and the canyon's far wall falling away into shadow
  behind. `bridge_near_fall` is the same shot with the middle gone and rope
  ends and a plank swinging over the drop.
- Protect: the crew run across the deck at full size and finish spaced out
  along it, then hop. Payroll: Rook runs off with the strongbox while Bracken
  kneels mid-bridge against three hunters; the ropes go and he falls with the
  nearest one. Pursue: Rook runs at the Factor, the bridge snaps under him,
  and he ends up hanging from a rope end in the gap.
- The wide `gorge` picture stays as S9's establishing shot.
- `scripts/art_cine.gd`: `bridge_near()`, `bridge_near_fall()`,
  `_bridge_deck_y()`. `scripts/story/story_act3.gd`: `_s9_after()`, `_deck()`.
  `tools/autotest.gd`: `s9after:<branch>` plays one aftermath alone.

## 2026-11-12 20:03 EST — `feature_battle_formation_for_large_party` (v0.8.0)

Big parties line up in a readable two-row formation instead of a pile.

- In a battle with four or more party units, or any protected AI units (S9's
  "Ambush on Gorge Bridge!": Rook, Mara, Fen plus Wick and Bracken), the
  fighters stand in a staggered front row nearest the enemy. The protected
  units stand in the back row, in the gaps behind them, and everyone shrinks
  a little as the party grows (1.8x for four, 1.6x for five, 1.45x for six or
  more), so no one is cut off at the screen edge and every head stays visible.
- Parties of up to three fighters keep the classic slots and full size.
- `scripts/battle/battle.gd`: new `Battle.formation()`, used by `_ready()`'s
  party setup. `tools/autotest.gd`: `battle:bridge` plays the S9 lineup.

## 2026-11-12 19:59 EST — `feature_s6_vision_pacing_and_props` (v0.7.0)

S6's vision moves while it's narrated, the waterskin is real, and Wick walks
over in S8.

- S6 vision: Mara starts closer and crosses at 48 px/s while the narration
  line types, instead of about four silent seconds before it. The heartbeat
  and her reach land when she arrives.
- S6 confront: Mara steps back and lobs a small leather waterskin (new
  `waterskin` prop). It arcs into Rook's chest with a thud and drops at his
  feet before "It is, in fact, his waterskin."
- S8 night: Wick walks across the Rookery to sit by Rook at the stairs
  instead of appearing there.
- `scripts/story/story_act2.gd`: `scene_s6()`, new `_s6_throw_waterskin()`,
  `_s8_night()`. `scripts/art_props.gd`: `waterskin()`.

## 2026-11-12 19:46 EST — `feature_stealth_caught_consequence` (v0.6.0)

Getting caught at the Dry Well now has consequences instead of repeating the
same fight.

- First catch: the escape fight as before, then Rook comes to hidden behind
  the west wagon and the camp is awake: a fourth lantern guard walks the
  middle of the camp, every patrol walks faster and sees further, and the eye
  meter drains more slowly.
- Second catch: no second fight. The guards drag Rook to the fire, Wick
  stampedes the oxen from the dark, and in the chaos Rook cuts his way into
  the cream wagon: flags `injured` and `noise`, then on to S3. This also ends
  any chance of a caught-fight loop.
- `scripts/world.gd`: `alert_decay`, `raise_alertness()`.
  `scripts/story/story_act1.gd`: `_s2_spotted()` split into a first catch
  and `_s2_dragged_out()`; S2 autoplay with `CT_STATE=ct_caught` walks Rook
  into a lantern so test runs play both catches.

## 2026-11-12 19:35 EST — `feature_dont_show_sword_portrait` (v0.5.0)

The blade's lines no longer show a portrait.

- When the sword talks, the dialog box keeps its violet "omen" frame, its
  name tag and its voice, but no portrait frame, so it reads as a voice
  rather than a face on screen.
- `scripts/story/story.gd` `speaker("blade")`: dropped the `portrait` and
  `side` opts.

## 2026-11-12 03:28 EST — `feature_chipwave_songs` (v0.4.0)

A composed soundtrack: every music cue is now an ambient spaghetti-western
song instead of the generated chiptune.

- 16 cues, each written for its moment: a whistled version of the Sword
  Stories theme on the title (and in D major for the ending), a harmonica and
  hoof gallop on the road, a border-town trumpet waltz, harmonica and crickets
  by the camp fire, pizzicato twang for heists, a pocket-watch tick for
  tension, a whole-tone whistle and mission bell for the cursed blade, a
  harmonica waltz for loss, a twang-and-trumpet gallop for battles, an
  E Phrygian-dominant boss theme with choir, anvil and whips, a quick
  minigame tune, a victory fanfare that plays once before its loop, and
  buzzards on defeat.
- Shipped as Ogg Vorbis (about 7.3 MB for all 16, against roughly 60 MB
  as WAV).
- Code: `music/<cue>.py` builds `music/<cue>.chipwave` with `mt` and renders
  `music/<cue>.ogg` (`western_kit.py`, `story_kit.py`, `measure.py`,
  `music/README.md`). `Sfx.music()` loads `res://music/<cue>.ogg`, loops it
  (`LOOP_FROM` gives victory's loop point after the fanfare) and falls back to
  the songs.gd generator for a cue without one; `prerender()` skips composed
  cues. The recipe is `midi_maker/recipes/western_ambient.md`.

## 2026-11-11 12:30 EST — `bugfix_stealth_caught_fight_loop` (v0.3.16)

Getting caught sneaking through the S2 camp no longer traps you in a loop of
the same fight.

- After the "Caught in the lanterns!" battle, Rook was left standing exactly
  where he'd been seen, with the alert meter reset to zero; a guard still
  looking his way spotted him again in about half a second and the same
  battle started over, again and again. Now, after the fight:
  - Rook slips back to the dark west edge of the camp where he came in ("Back
    to the edge of the camp, where the lantern light gives out. Slower, this
    time.");
  - the guard who spotted him goes back to the start of his patrol round
    (position, route and facing — before, only his position jumped);
  - the guards can't raise the alert for 4 seconds, so nothing can re-trigger
    the fight immediately.
- `scripts/world.gd`: new `stealth_grace` timer (pauses alert build-up in
  `_update_guards()`), new `reset_guard(actor)`.
- `scripts/story/story_act1.gd`: `_s2_spotted()` uses them and moves Rook to
  tile (1, 9).

## 2026-11-11 12:26 EST — `bugfix_s3_leave_sword_wick_bracken_battle_unstaged` (v0.3.15)

The S3 "Leave it" route now shows how Wick ends up with the blade and how the
fight with Bracken starts, instead of jump-cutting to a battle.

- Before: Wick vanished the instant his hands touched the box, a hunter
  shouted from nowhere, and the battle cut in with Rook and Bracken outdoors
  although Bracken was never shown arriving.
- Now: the blade takes to Wick on screen (violet flash, his sword look and
  "omen" face); a hunter bursts into the wagon doorway and shouts; Rook yells
  "Out. OUT!" and the two of them bowl past him and out; outside in the
  lantern-lit camp, Rook and Wick run in, two hunters and a guard close from
  the other side, and Bracken charges in ("Nobody lays a hook on the boy.")
  before the battle starts. Rook tells Wick to stay behind them, which is why
  Wick only joins the fight on turn 2.
- `scripts/story/story_act1.gd`: `_s3_leave()` restaged (field beats in the
  wagon, then a `night_camp` cutscene leading into the `s3_wick` battle).

## 2026-11-11 12:20 EST — `bugfix_field_flash_between_battle_and_cutscene` (v0.3.14)

No more flashes of the old field map between a battle and a cutscene, between
two cutscenes, or between a cutscene and the next scene's title card.

- After a battle or minigame the game always faded back to the field, and
  closing a cutscene always dissolved to the field underneath — even when the
  very next thing was another cutscene or a scene change. You'd glimpse the
  previous map in between (e.g. S3's wagon interior three times during the
  escape, S1/S9's field with enemies still standing). Now:
  - after a battle/minigame the screen stays dark for a moment; if a cutscene
    or scene card follows, it comes straight up out of the dark; otherwise the
    field fades in as before;
  - a closing cutscene stays on screen if another cutscene is fading in over
    it or the screen is fading to ink, and only dissolves to the field when
    play actually returns to the field.
- `scripts/main.gd`: `screen_claim` / `claim_screen()` (bumped by `fade_out()`
  and `Cinema.open()`), `reveal_soon()` used by `battle()` and `minigame()`
  instead of an unconditional `fade_in()`.
- `scripts/cinema.gd`: `close()` returns at once and `_leave()` decides between
  staying under whatever claimed the screen and dissolving to the field.
- `scripts/story/story.gd`: `cine()` brings a cutscene up out of a dark screen
  instead of fading it in over the field.

## 2026-11-11 12:13 EST — `bugfix_bridge_cutscene_actors_below_bridge` (v0.3.13)

After holding the bridge in S9, the crew now actually run across the bridge.

- In the "Get the crew across" aftermath the runners were placed at the
  bottom of the picture, so they ran along the canyon floor far below the
  bridge. They now start at the near anchor and run along the deck itself,
  following its sag down to mid-span and back up, then step off onto the far
  cliff. Since the bridge is far off in that picture, they're drawn at half
  the usual size.
- `scripts/story/story_act3.gd`: `_s9_after()` "protect" builds each runner's
  path from the gorge bridge's deck curve (x 40-280, y 71-83) and spawns them
  at 1x scale.

## 2026-11-11 12:11 EST — `bugfix_gorge_fall_backdrop_solid_rectangle` (v0.3.12)

The snapped-bridge picture no longer has a flat dark rectangle in the middle.

- When the Gorge Bridge falls (S9 "pursue" route), the missing middle of the
  bridge was painted over with a single row's colour, leaving a solid block
  that stood out against the textured canyon behind Rook. The gap is now
  repainted with the canyon itself, and the far end of the bridge gets a few
  snapped ropes hanging into the drop to match the near end.
- `scripts/art_cine.gd`: the canyon pixel rule moved into `_gorge_px(x, y)`
  (used by `gorge()`, whose picture is unchanged); `gorge_fall()` repaints the
  gap with it and draws the far-end ropes.

## 2026-11-11 12:09 EST — `bugfix_ambush_hunters_spawn_over_chasm` (v0.3.11)

The S9 bridge ambush hunters now land on the bridge instead of hovering over
the canyon.

- The three hunters used to pop into existence on the open-canyon rows above
  and below the deck, floating in mid-air. They now vault up over the rail
  from the drop — starting just off the edge, fading in and hopping onto the
  planks — and land on the deck: one behind the crew, one in front of Rook,
  and one between Rook and the Factor.
- `scripts/story/story_act3.gd`: `scene_s9()` spawns the hunters on deck tiles
  (rows 6-7) and tweens each in from 16px over the edge.

## 2026-11-11 12:06 EST — `bugfix_keystone_defeat_staging_mismatch` (v0.3.10)

The S11 keystone scene after a lost Factor fight now shows what the narration
says, and the crew no longer pop in mid-scene.

- After a defeat, "Rook is on his knees in the road" used to play over Rook
  standing with the blade held high. He now kneels, hurt, for that line, then
  gets back up with the blade raised before the Blade says "Choose."
- Mara, Fen, Wick and Bracken (whoever is still with him) are now in place
  from the first line, spread out behind Rook, instead of appearing all at
  once after the narration, bunched on top of each other.
- `scripts/story/story_act3.gd`: `_keystone()` places the crew before the
  narration (30px apart) and stages Rook kneel → hold_up on defeat.

## 2026-11-11 11:59 EST — `bugfix_factor_kneels_but_fight_continues` (v0.3.9)

"DEFEAT THE FACTOR" now ends when the Factor kneels.

- In the S11 fight (without enough lore to talk him down), the Factor's
  knockout puts him on one knee, but the battle only ended once every enemy
  was down — so it carried on against his two hunters, and a loss after that
  had the Factor "standing over" Rook seconds after kneeling. A defeat
  objective that names its target now ends in victory the moment that target
  is down (fallen or kneeling), even with others still standing.
- `scripts/battle/battle.gd`: new `_objective_enemy()` (the unit an objective
  names with `who`); `_check_end()` returns victory when it is down on a
  `defeat` objective.
- `scripts/story/story_act3.gd`: the Factor's unit now has the id `factor`
  (it was `e0`, so the objective's `who: "factor"` never matched); his
  half-health threshold line uses the new id.

## 2026-11-11 11:51 EST — `bugfix_defeat_results_lists_spared_enemies` (v0.3.8)

Losing a fight no longer says an enemy "was spared".

- An enemy that kneels instead of falling (the Factor) was listed as
  "The Factor was spared." on the results card whatever the outcome, so losing
  the S11 fight showed "DEFEATED ... The Factor was spared." as if Rook had
  won and chosen mercy. Spared lines now appear only after a victory or a
  completed objective.
- `scripts/battle/battle_results.gd`: the spared lines are gated on
  `outcome in ["victory", "objective"]`.

## 2026-11-11 11:50 EST — `bugfix_bearer_moves_when_nobody_holds_blade` (v0.3.7)

Enemies no longer use "bearer" moves when nobody in the fight is carrying the
blade.

- Hunters' "Mark the Bearer" ("points a hook at the blade's bearer") and the
  Factor's bearer moves (Appraise, Seal, Claim) could be picked even when Rook
  didn't have the sword (e.g. the S3 "Leave it" fight, with Wick carrying it),
  landing on a random party member under a name and text that claimed a
  bearer. Those moves are now left out of an enemy's choices unless Rook is in
  the fight, standing, and holding the blade; an enemy with only bearer moves
  falls back to a plain Attack.
- `scripts/battle/battle.gd`: new `_bearer_present()`; `_choose_intent()`
  filters `target: "bearer"` moves when it's false; `_enemy_target()` uses the
  same check.

## 2026-11-11 11:40 EST — `bugfix_bridge_rollcall_names_absent_crew` (v0.3.6)

The S9 "All of them. Every one." line after the bridge crossing now names only
the crew who are actually there.

- When the crew all make it across the gorge, the narration used to list
  "Bracken, Wick, Fen, Mara, Rook" no matter what — naming Wick after he was
  gone, Fen after he was killed, or Mara after she left. It now names exactly
  the people running across on screen, in the same order (two names read
  "X and Y").
- `scripts/story/story_act3.gd`: new `_roll_call(people)` builds the names from
  the same `people` list `_s9_after()` uses to spawn the runners.

## 2026-11-11 11:21 EST — `bugfix_tower_top_carving_scene_on_ground` (v0.3.5)

The S4 blade-carving scene ("The top of the tower...") now actually takes
place on top of the Rookery instead of on the dirt at the tower's foot.

- New tower-top backdrop: stone flagstones and a crenellated parapet in the
  foreground, and beyond it the badlands laid out far below — hazy mesas on
  the horizon, buttes and moonlit gullies on the plain, a pale dry riverbed
  winding off under a big moon. Rook sits on the flagstones with his back to
  the parapet; the crow perches on a merlon beside him.
- At the end of the scene the crow takes off from the parapet and flies off
  into the night; the narration now reads "On the parapet, the crow takes
  off, all at once, into the dark." (it used to refer to a crow "down below
  on the stairs" while the crow was sitting next to Rook).
- `scripts/art_cine.gd`: new `ArtCine.rookery_top(frame)` (`rookery_top` cine,
  4 frames of twinkling stars).
- `scripts/story/story_act2.gd`: `_s4_carve()` uses `rookery_top`, re-places
  Rook and the crow, and flies the crow off at the end.

## 2026-11-11 10:58 EST — `bugfix_alley_battle_uses_town_gate_backdrop` (v0.3.4)

The S5 "alley of hooks" fight now happens in an actual alley instead of in
front of the Kesh Crossing border gate.

- New backdrop: a narrow back alley seen down its length — tall plastered
  walls closing in on either side, a slit of sky between the rooflines,
  doorways and shuttered windows, washing strung wall to wall (it stirs in a
  2-frame loop), and the next street over in full sun at the far end. The
  battle floor's cobbles run straight down the alley.
- `scripts/art_cine.gd`: new `ArtCine.alley(frame)` (one-point perspective onto
  the battle horizon), also available as the `alley` cine.
- `scripts/art_battle.gd`: the `alley` battle backdrop blits `ArtCine.alley()`
  instead of `ArtCine.town()`; 2 animation frames.

## 2026-11-11 10:48 EST — `bugfix_achievement_toast_covers_ending_title` (v0.3.3)

Achievement toasts no longer cover the big title on the ending card.

- Achievements earned at the end of a run (e.g. Clean Hands, The Bearer
  Claimed) used to slide in at the top right over the ending's name while it
  faded in. They now wait until the ending card closes and play afterwards.
  A toast that is already on screen when the card comes up slides away at
  once and replays in full later, so nothing is lost.
- `scripts/main.gd`: `play_story()` holds toasts (`hold_toasts`) from
  `record_ending()` until the card is freed; `_show_toasts()` now tucks away
  and re-queues an in-flight toast when a hold starts (this also applies to
  the battle results screen, which already used the hold).

## 2026-11-11 09:29 EST — `bugfix_s9_choice_text_vs_field_staging` (v0.3.2)

S9 The Bridge Ambush: the field staging now matches the choice prompt
("Hunters on the ropes, the crew on the planks, the payroll on the far side,
and the Factor walking calmly away").

- No-trade path: Rook and the crew (Bracken, Wick, Mara, Fen) now walk out onto
  the bridge deck, and the Factor walks to meet them mid-bridge, so his
  "You came. Good." / "Return what is kept..." lines are spoken on screen
  instead of from ~20 tiles off camera. Previously the crew never left the
  west cliff.
- Trade path: the rest of the crew follows Rook and Fen out onto the planks
  instead of staying on the cliff.
- Both paths: after the ambush, the Factor turns his back and strolls off
  toward the payroll wagon while the choice is on screen, instead of standing
  still.
- New helper `_s9_crew_onto_deck()` in `scripts/story/story_act3.gd`.
