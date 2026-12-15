extends Node
## Debug autopilot. Set CT_TEST to a scenario; screenshots go to CT_OUT and
## saves to CT_DIR (never the player's own files).
##   story            play from CT_SCENE (default P1) to an ending with
##                    CT_AUTOPLAY on; CT_CHOICES / CT_ACT / CT_SWORD /
##                    CT_EXPLORE steer it. CT_STATE="var=n,flag,!flag,..." presets (!flag clears).
##   battle:<kind>    a sample battle (jackals, hunters, factor, bridge = the S9 lineup), screenshots through its animations
##                    (CT_MENUS=1 without CT_AUTOPLAY: screenshots of its menus)
##   shell            title, endings, settings, records, achievements
##   slots            save slots: the old single save moving into slot 1,
##                    Load Game and New Game's slot lists (needs CT_DIR)
##   talk:<gate|factor>  that persuade fight; ACT > Talk opened and screenshot
##   minigame:<kind>  one minigame (real logic, random presses)
##   s9after:<branch> the Gorge Bridge aftermath alone (protect, payroll, pursue)
##   stealth          S2: walk into a lantern, fight, then check Rook isn't
##                    re-spotted while he hides (CT_HIDE_SECS, default 6);
##                    walk into one again and check the second catch is the
##                    dragged-out scene, not another fight. Prints PASS/FAIL.
## The story runner also watches transitions: a field frame shown for under
## CT_FLASH_MAX seconds (default 0.8) between a battle, minigame or cutscene
## and the next cutscene is printed as "[auto] FLASH" (a field flash).
##   flashcheck       self-test: stages one field flash; the watcher must catch it
##   cine:<name>      a backdrop, screenshot
##   shop             S5 Dosha's stall: greeting, then the shop window by keys
##                    (buy, can't afford, sell) and by taps (tab, row twice,
##                    Leave); prints PASS or FAIL lines
##   touch            by touch: the field layout, the lock watchdog, drag
##                    scrolling in Settings/Achievements, a tap-the-screen minigame
##   fullscreen       F11, Alt+Enter (over an open choice), the Settings row and
##                    the title corner button; window vs. setting vs. file
##   markers          every story marker centres on the whole thing it marks
##                    (door run, exit, prop, NPC; godot-jrpg-style 7b3):
##                    World.marker_x and the placed sprite vs. the map data,
##                    a screenshot each; prints PASS/FAIL
##   glasses          a glasses wearer (light and dark skin) front, side and
##                    back in every mood and blink, as a 3x sheet in CT_OUT
##                    (glasses.png); checks the lens hides the eye (no INK),
##                    the frame is a square (not a bar) and never pure INK;
##                    prints PASS/FAIL
##   notebattle       a stat note up as a battle opens moves below the
##                    battle's turn order and help line (y 40), and back
##   resume           (with CT_AUTOPLAY=1) saves resume on the spot: in each
##                    free-walking phase, walk off the entry tile, save (P1
##                    through the real pause menu), quit to title, load, and
##                    check map, position, facing and that no intro replayed;
##                    a save while busy keeps the old spot; a slot with its
##                    location removed starts the scene over; each resumed
##                    scene then plays on (autoplay) to the next scene
##   access           Settings > Accessibility: every option's effect measured
##                    (shake per level, flash alpha, toggle run, auto-advance,
##                    colour assist, assist damage / pace / achievements), the
##                    help lines fitting, old on/off settings migrating
##   rebind           Settings > Controls: rebind a key and a pad button by real
##                    presses, a conflict swapping, F11 / Alt refused, the
##                    prompts following, reset; CT_PHASE=2 checks a saved
##                    binding comes back at start
##   display          Settings > Display: every row by real Left/Right/OK, its
##                    effect on the window, the frame and the settings file;
##                    run again with CT_PHASE=2 to check they come back at
##                    start. CT_WEB=1: no Display page, a Fullscreen row.
##   errnotice        (with CT_CRASH_UI=1) a deliberate script error: a fading
##                    notice with the script and line, the game not paused,
##                    a report in CT_DIR/logs, one notice per session
##   build            build-dependent text (godot-jrpg-style platform text
##                    rule 4): with CT_WEB=1 the slot picker and Settings say
##                    saves stay in the browser; without it they don't
##   padplay          gamepad events only: held directions repeat on lists and
##                    stop at the end; a fresh press wraps (Settings, a choice,
##                    the shop, Achievements); B closes
##   prompts          settings and minigame cards under keys, each pad family
##                    and touch; real events switch the scheme; a rebind shows

var out := ""
var main: Node
var shooting := false
var shot_n := 0
var prefix := "shot"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	out = OS.get_environment("CT_OUT")
	main = Game.main
	_run.call_deferred(OS.get_environment("CT_TEST"))


func shot(name: String) -> void:
	if out == "":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name])


func _shoot_loop(every: float) -> void:
	shooting = true
	while shooting:
		await get_tree().create_timer(every, true, false, true).timeout
		if not shooting:
			break
		shot_n += 1
		await shot("%s_%03d" % [prefix, shot_n])


func wait(t: float) -> void:
	await get_tree().create_timer(t, true, false, true).timeout


func _send(action: String, pressed: bool) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = pressed
	Input.parse_input_event(e)


func tap(action: String, t: float = 0.25) -> void:
	_send(action, true)
	await get_tree().process_frame
	await get_tree().process_frame
	_send(action, false)
	await wait(t)


# ------------------------------------------------------------ transitions --

var flashes: Array = []


func _cover() -> String:
	## What is hiding the field this frame ("" = the field is on screen).
	if main.fade_rect.color.a >= 0.5:
		return "fade"
	var wipe_mat := main.wipe.material as ShaderMaterial
	if wipe_mat:
		var pv = wipe_mat.get_shader_parameter("progress")
		if pv != null and float(pv) >= 0.5:
			return "wipe"
	for b in main.battle_layer.get_children():
		if b is Battle:
			return "battle"
	for c in main.cine_layer.get_children():
		if c is CanvasItem and (c as CanvasItem).visible and (c as CanvasItem).modulate.a >= 0.5:
			if c is Minigame:
				return "minigame"
			if c is Cinema:
				return "cine"
			return "card"
	if main.world == null or not is_instance_valid(main.world) or not main.world.visible:
		return "noworld"
	return ""


func _watch_transitions() -> void:
	## Flags field flashes: the field on screen for a moment between a battle,
	## minigame or cutscene and the next cutscene.
	var limit := float(OS.get_environment("CT_FLASH_MAX")) if OS.get_environment("CT_FLASH_MAX") != "" else 0.8
	var last := "noworld"
	var shown_at := -1.0
	var before := ""
	while true:
		await get_tree().process_frame
		var now := Time.get_ticks_msec() / 1000.0
		var c := _cover()
		if c == "" and last != "":
			shown_at = now
			before = last
		elif c != "" and last == "":
			var dur := now - shown_at
			if dur < limit and before in ["battle", "minigame", "cine", "wipe"] and c == "cine":
				var msg := "%s: field shown %.2fs between %s and %s" % [Game.run.get("scene", "?"), dur, before, c]
				flashes.append(msg)
				print("[auto] FLASH ", msg)
				if out != "":
					shot("flash_%02d" % flashes.size())
		last = c


# ---------------------------------------------------------------- stealth --

func _stealth_test() -> void:
	## Plays S2's caught paths and checks them (see the header).
	var hide_secs := float(OS.get_environment("CT_HIDE_SECS")) if OS.get_environment("CT_HIDE_SECS") != "" else 6.0
	var fails := []
	Game.new_run()
	Game.run.scene = "S2"
	main.story.prepare_jump("S2")
	Game.set_flag("ct_hold")
	_preset()
	var done := [false]
	var runner := func() -> void:
		await main.play_story()
		done[0] = true
	runner.call()
	# wait for the camp, with Rook free to move
	var w: World = null
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 60000:
		await get_tree().process_frame
		w = main.world
		if w and is_instance_valid(w) and w.def.get("id", "") == "camp" and main.story.roaming and not w.busy:
			break
	if w == null or w.def.get("id", "") != "camp":
		print("[auto] stealth FAIL: never reached the camp")
		return
	# 1. into the first guard's light
	var g: Actor = w.actor("g1")
	var battles := [0]
	var count_battles := func() -> void:
		var seen := false
		while not done[0] and is_instance_valid(w):
			var inb := false
			for b in main.battle_layer.get_children():
				if b is Battle:
					inb = true
			if inb and not seen:
				battles[0] += 1
			seen = inb
			await get_tree().process_frame
	count_battles.call()
	t0 = Time.get_ticks_msec()
	while w.spotted_count == 0 and Time.get_ticks_msec() - t0 < 15000:
		if not w.busy:
			w.player.position = g.position + Actor.DIRS[g.dir] * 24.0
		await get_tree().process_frame
	if w.spotted_count == 0:
		fails.append("not spotted standing in a lantern")
	# let the fight and the hiding beat play out
	t0 = Time.get_ticks_msec()
	while (w.busy or battles[0] == 0 or main.dialog.visible) and Time.get_ticks_msec() - t0 < 120000:
		await get_tree().process_frame
	await shot("stealth_hidden")
	if battles[0] != 1:
		fails.append("expected one fight after the first catch, saw %d" % battles[0])
	# 2. stay hidden: nobody may spot him
	var spots := w.spotted_count
	await wait(hide_secs)
	if w.spotted_count != spots:
		fails.append("re-spotted within %.0fs of hiding (%d more)" % [hide_secs, w.spotted_count - spots])
	print("[auto] stealth: hid %.0fs, spotted %d time(s) so far" % [hide_secs, w.spotted_count])
	# 3. the second catch: the dragged-out scene, not another fight
	t0 = Time.get_ticks_msec()
	while not Game.flag("in_wagon") and Time.get_ticks_msec() - t0 < 120000 and is_instance_valid(w):
		if not w.busy and is_instance_valid(g):
			w.player.position = g.position + Actor.DIRS[g.dir] * 24.0
		await get_tree().process_frame
	if not Game.flag("in_wagon"):
		fails.append("the second catch never got Rook into the wagon")
	if battles[0] != 1:
		fails.append("the second catch started a fight (%d fights in all)" % battles[0])
	for f in ["noise", "injured"]:
		if not Game.flag(f):
			fails.append("flag %s not set after the second catch" % f)
	if fails.is_empty():
		print("[auto] stealth PASS")
	else:
		for f in fails:
			print("[auto] stealth FAIL: ", f)


func _preset() -> void:
	for kv in OS.get_environment("CT_STATE").split(",", false):
		if kv.contains(":"):
			var q := kv.split(":")
			match q[0]:
				"lore":
					Game.run.lore.append(q[1])
				"clue":
					Game.run.clues.append(q[1])
				"item":
					Game.run.items.append(q[1])
				"returned":
					Game.run.returned.append(q[1])
		elif kv.contains("="):
			var p := kv.split("=")
			if Game.VARS.has(p[0]):
				Game.run.vars[p[0]] = int(p[1])
			else:
				Game.set_flag(p[0], p[1])
		elif kv.begins_with("!"):
			Game.run.flags.erase(kv.substr(1))
		else:
			Game.set_flag(kv)


func _run(scenario: String) -> void:
	var every := float(OS.get_environment("CT_SHOT_EVERY")) if OS.get_environment("CT_SHOT_EVERY") != "" else 0.0
	if scenario == "flashcheck":
		# self-test for the transition watcher: a deliberate field flash
		# between two cutscenes must be caught
		Game.new_run()
		main.load_map(main.story.acts.act3.gorge_map(), Vector2i(6, 7), 2)
		main.fade_rect.color.a = 0.0
		_watch_transitions()
		var a := Cinema.open()
		a.show_bg("gorge", 0, 0.0)
		await wait(0.5)
		a.queue_free()
		await wait(0.25)
		var b := Cinema.open()
		b.show_bg("bridge_near", 0, 0.0)
		await wait(0.5)
		print("[auto] flashcheck %s (%d flash(es) caught)" % ["PASS" if flashes.size() == 1 else "FAIL", flashes.size()])
		get_tree().quit()
		return
	if scenario == "stealth":
		await _stealth_test()
		get_tree().quit()
		return
	if scenario == "story":
		prefix = "story"
		_watch_transitions()
		Game.new_run()
		var sc := OS.get_environment("CT_SCENE")
		if sc != "":
			Game.run.scene = sc
			main.story.prepare_jump(sc)
		_preset()
		if every > 0.0:
			_shoot_loop(every)
		var t0 := Time.get_ticks_msec()
		await main.play_story()
		shooting = false
		print("[auto] story done in %.1fs; endings: %s" % [(Time.get_ticks_msec() - t0) / 1000.0, ", ".join(Game.profile.endings.keys())])
		print("[auto] vars: ", Game.profile.last_route.get("vars", {}), "  achievements: ", Game.achieved.size())
		print("[auto] transitions: %d field flash(es)" % flashes.size())
		get_tree().quit()
		return
	if scenario.begins_with("talk:"):
		Game.new_run()
		Game.run.scene = "S11" if scenario == "talk:factor" else "S4"
		Game.set_flag("has_sword")
		Game.set_flag("found_door")
		Game.set_flag("wick_captured")
		Game.run.items.append("purse")
		Game.run.lore.append_array(["factor_who", "factor_bearer", "factor_keep"])
		Game.add("loyalty", 3)
		var tdef: Dictionary = main.story.acts.act3._factor_battle() if scenario == "talk:factor" else main.story.acts.act2._gate_battle()
		var peek := func() -> void:
			await wait(4.0)
			# Rook's commands: ATTACK SKILL / SWORD ITEM / GUARD ACT; Talk is second in ACT
			for k in ["down", "down", "right", "accept", "down", "accept"]:
				await tap(k, 0.5)
			await wait(0.5)
			await shot("talk_menu")
			await tap("accept")
			await wait(1.2)
			await shot("talk_said")
			get_tree().quit()
		peek.call()
		await main.battle(tdef)
		return
	if scenario.begins_with("battle:"):
		var kind := scenario.substr(7)
		prefix = "battle_" + kind
		Game.new_run()
		Game.run.scene = OS.get_environment("CT_SCENE") if OS.get_environment("CT_SCENE") != "" else "S5"
		Game.set_flag("has_sword")
		Game.set_flag("mara_joined")
		Game.set_flag("fen_fights")
		_preset()
		var enemies := []
		match kind:
			"jackals":
				enemies = [BattleDefs.enemy("jackal"), BattleDefs.enemy("jackal"), BattleDefs.enemy("jackal")]
			"hunters":
				enemies = [BattleDefs.enemy("hunter"), BattleDefs.enemy("hunter_captain"), BattleDefs.enemy("guard")]
			"factor":
				enemies = [BattleDefs.enemy("factor")]
			"bridge":
				# the S9 lineup: three fighters, AI Wick and Bracken, three hunters
				enemies = [BattleDefs.enemy("hunter"), BattleDefs.enemy("hunter_captain"), BattleDefs.enemy("hunter", {"spd": 13})]
		if every > 0.0:
			_shoot_loop(every)
		if OS.get_environment("CT_MENUS") != "":
			# without the autopilot: open each sub-menu of the first turn and
			# screenshot it (skills, then sword or item, then item)
			var peek := func() -> void:
				await wait(4.0)
				await shot("menu_cmd")
				for i in 3:
					for k in [["right"], ["down"], ["down", "right"]][i]:
						await tap(k)
					await tap("accept")
					await wait(0.4)
					await shot("menu_sub_%d" % i)
					await tap("cancel")
					await wait(0.3)
					await tap("up")
					await tap("left")
				get_tree().quit()
			peek.call()
		var plist: Array = main.story.party()
		if kind == "bridge":
			if not plist.has("fen"):
				plist.append("fen")
			plist.append_array(main.story.acts.act3._crew_units())
		var r: Dictionary = await main.battle({"id": "test", "title": "A test of steel", "bg": OS.get_environment("CT_BG") if OS.get_environment("CT_BG") != "" else ("bridge" if kind == "bridge" else "road"),
			"party": plist, "enemies": enemies})
		shooting = false
		print("[auto] battle result: ", r.outcome, " turns ", r.turns)
		get_tree().quit()
		return
	if scenario.begins_with("s9after:"):
		# just the Gorge Bridge aftermath for one branch (protect, payroll, pursue)
		prefix = "s9after"
		Game.new_run()
		Game.run.scene = "S9"
		for f in ["has_sword", "mara_joined", "fen_fights"]:
			Game.set_flag(f)
		_preset()
		Game.set_flag("bridge", scenario.substr(8))
		var a3 = main.story.acts.act3
		a3.scene = "S9"
		await main.story.explore(a3.gorge_map(), Vector2i(6, 7), 2)
		if every > 0.0:
			_shoot_loop(every)
		await a3._s9_after({})
		shooting = false
		print("[auto] s9after done")
		get_tree().quit()
		return
	if scenario.begins_with("cine:"):
		for nm in scenario.substr(5).split(","):
			var c := Cinema.open()
			c.show_bg(nm, 0, 0.0)
			main.fade_rect.color.a = 0.0
			await wait(0.2)
			await shot("cine_" + nm)
			c.queue_free()
		get_tree().quit()
		return
	if scenario.begins_with("bbg:"):
		for nm in scenario.substr(4).split(","):
			var r := TextureRect.new()
			r.texture = Art.battle_bg(nm, 0)
			main.cine_layer.add_child(r)
			main.fade_rect.color.a = 0.0
			await wait(0.2)
			await shot("bbg_" + nm)
			r.queue_free()
		get_tree().quit()
		return
	if scenario.begins_with("minigame:"):
		var kind := scenario.substr(9)
		Game.new_run()
		var mashing := true
		var masher := func() -> void:
			while mashing:
				await tap(["accept", "left", "right", "up", "down", "accept"][randi() % 6], randf_range(0.05, 0.3))
		masher.call()
		if out != "":
			prefix = "mg_" + kind
			_shoot_loop(1.0)
		var r: Dictionary = await main.minigame(kind, {})
		mashing = false
		shooting = false
		print("[auto] minigame %s: %s" % [kind, r])
		get_tree().quit()
		return
	if scenario.begins_with("map:"):
		# load a field map from an act and screenshot it
		var parts := scenario.substr(4).split(".")
		Game.new_run()
		var act: Node = main.story.acts[parts[0]]
		var def: Dictionary = act.call(parts[1] + "_map")
		main.story.part = act
		main.load_map(def, Vector2i(int(OS.get_environment("CT_X")) if OS.get_environment("CT_X") != "" else 2, int(OS.get_environment("CT_Y")) if OS.get_environment("CT_Y") != "" else 3), 0)
		main.fade_rect.color.a = 0.0
		await wait(0.6)
		await shot("map_" + parts[1])
		get_tree().quit()
		return
	match scenario:
		"check":
			var n := 0
			for p in load("res://tools/check.gd").scan("res://scripts") + load("res://tools/check.gd").scan("res://tools"):
				var sc = load(p)
				n += 1
				if sc == null or not sc.can_instantiate():
					print("FAILED ", p)
			print("checked ", n, " scripts")
			get_tree().quit()
		"shell":
			main.fade_rect.color.a = 0.0
			main.title()
			await wait(3.5)
			await shot("shell_title")
			for scr in [EndingsScreen.new(), SettingsScreen.new(), RecordsScreen.new(), AchievementsScreen.new()]:
				main.cine_layer.add_child(scr)
				await wait(0.5)
				await shot("shell_" + scr.get_class() + str(shot_n))
				shot_n += 1
				scr.queue_free()
			get_tree().quit()
		"slots":
			# an old single-file save, as written before slots existed
			for i in Game.SLOTS:
				Game.clear_save(i)
			Game.new_run()
			Game.run.scene = "S2"
			Game.run.time = 1234.0
			Game._write_json(Game._path(Game.OLD_SAVE_PATH), Game.run)
			Game._migrate_old_save()
			print("slots after migration: ", range(Game.SLOTS).map(func(i): return Game.has_slot(i)),
				" old file left: ", FileAccess.file_exists(Game._path(Game.OLD_SAVE_PATH)), " summary: ", Game.save_summary())
			main.fade_rect.color.a = 0.0
			main.title()
			await wait(5.0)
			await shot("slots_title")
			for a in ["down", "accept"]:
				await tap(a)
			await wait(0.4)
			await shot("slots_load")
			await tap("cancel")
			await wait(0.3)
			for a in ["down", "accept"]:
				await tap(a)
			await wait(0.4)
			await shot("slots_new")
			await tap("accept")  # the first free slot (2) is preselected
			await wait(4.0)
			print("slot picked: ", Game.slot + 1, " slots now: ", range(Game.SLOTS).map(func(i): return Game.has_slot(i)),
				" latest: ", Game.latest_slot() + 1)
			print("load slot 1: ", Game.load_run(0), " -> slot ", Game.slot + 1, " scene ", Game.run.scene, " time ", Game.clock(Game.run.time))
			get_tree().quit()
		"pause":
			Game.new_run()
			_preset()
			Game.run.scene = "S5"
			var act: Node = main.story.acts.act2
			main.story.part = act
			main.load_map(act.kesh_map(), Vector2i(10, 9), 0)
			main.fade_rect.color.a = 0.0
			main.in_story = true
			await wait(0.4)
			main.dialog.backlog = [["Rook", "Ladies. Gentlemen. Wick."], ["", "The Saltway runs four hundred miles."]]
			main.world.run(main.field_menu)
			await wait(0.6)
			await shot("pause_status")
			# the other crew members' pages
			await tap("right")
			await wait(0.3)
			await shot("pause_status_2")
			await tap("right")
			await wait(0.3)
			await shot("pause_status_3")
			await tap("right")
			# the items window, every category
			await tap("down")
			await tap("accept")
			await wait(0.3)
			await shot("items_1")
			await tap("right")
			await wait(0.2)
			await shot("items_2")
			await tap("down")
			await wait(0.2)
			await shot("items_2b")
			await tap("right")
			await wait(0.2)
			await shot("items_3")
			await tap("cancel")
			await wait(0.3)
			# the skills window, every tab
			await tap("down")
			await tap("accept")
			await wait(0.3)
			await shot("skills_1")
			await tap("down")
			await tap("down")
			await tap("down")
			await wait(0.2)
			await shot("skills_1_locked")
			for i in 3:
				await tap("right")
				await wait(0.2)
				await shot("skills_%d" % (i + 2))
			await tap("down")
			await wait(0.2)
			await shot("skills_last_row2")
			await tap("cancel")
			await wait(0.3)
			await tap("down")
			await wait(0.3)
			await shot("pause_log")
			get_tree().quit()
		"touch":
			await _touch_test()
			get_tree().quit()
		"shop":
			await _shop_test()
			get_tree().quit()
		"maps":
			await _maps_test()
		"markers":
			await _markers_test()
		"glasses":
			_glasses_test()
			get_tree().quit()
		"touch_targets":
			await _touch_targets_test()
			get_tree().quit()
		"choices":
			_choices_test()
			get_tree().quit()
		"touch_screens":
			await _touch_screens_test()
			get_tree().quit()
		"fullscreen":
			await _fullscreen_test()
			get_tree().quit()
		"prompts":
			await _prompts_test()
			get_tree().quit()
		"padplay":
			await _padplay_test()
			get_tree().quit()
		"build":
			await _build_test()
			get_tree().quit()
		"errnotice":
			await _errnotice_test()
			get_tree().quit()
		"display":
			await _display_test()
			get_tree().quit()
		"rebind":
			await _rebind_test()
			get_tree().quit()
		"access":
			await _access_test()
			get_tree().quit()
		"resume":
			await _resume_test()
			get_tree().quit()
		"notebattle":
			await _note_battle_test()
			get_tree().quit()
		"help":
			# every line the battle help bar can show, measured against its width
			Game.new_run()
			_preset()
			var bad := 0
			var all: Array = Battle.help_samples()
			for t in all:
				if not Battle.help_fits(t):
					bad += 1
					print("[auto] help overflows (%d px): %s" % [int(Art.text_width(t)), t])
			print("[auto] help %s: %d lines, %d overflow" % ["PASS" if bad == 0 else "FAIL", all.size(), bad])
			get_tree().quit()
		"balance":
			# each key fight several times with a sensible autopilot
			var cases := [
				["S1", "", "act1", "_jackal_battle", []],
				["S1", "", "act1", "_ridge_battle", []],
				["S1", "", "act1", "_rob_battle", []],
				["S3", "has_sword", "act1", "_hunter_battle", [["rook"]]],
				["S4", "has_sword,fen_fights", "act2", "_gate_battle", []],
				["S11", "has_sword,mara_joined,fen_fights", "act3", "_factor_battle", []],
			]
			var only := OS.get_environment("CT_ONLY")
			for c in cases:
				if only != "" and not str(c[3]).contains(only):
					continue
				var wins := 0
				var notes := []
				for k in int(OS.get_environment("CT_N")) if OS.get_environment("CT_N") != "" else 3:
					Game.new_run()
					Game.run.scene = c[0]
					for f in str(c[1]).split(",", false):
						Game.set_flag(f)
					_preset()
					var act: Node = main.story.acts[c[2]]
					main.story.part = act
					var def: Dictionary = act.callv(c[3], c[4])
					var r: Dictionary = await main.battle(def)
					if r.outcome != "defeat":
						wins += 1
					notes.append("%s/%dt/-%d" % [r.outcome, r.turns, r.taken])
				print("[balance] %s %s: %d wins  %s" % [c[0], c[3], wins, ", ".join(notes)])
			get_tree().quit()
		"icon":
			var img: Image = ArtUI.app_icon().img
			img.resize(256, 256, Image.INTERPOLATE_NEAREST)
			img.save_png(ProjectSettings.globalize_path("res://icon.png"))
			print("[auto] wrote icon.png")
			get_tree().quit()
		"opening":
			if every > 0.0:
				prefix = "opening"
				_shoot_loop(every)
			await main.opening()
			get_tree().quit()
		_:
			print("[auto] unknown scenario ", scenario)
			get_tree().quit()


func _finger(pos: Vector2, pressed: bool, index: int = 0) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = pos
	e.pressed = pressed
	Input.parse_input_event(e)


func _drag_to(pos: Vector2, index: int = 0) -> void:
	var e := InputEventScreenDrag.new()
	e.index = index
	e.position = pos
	Input.parse_input_event(e)


func _to_window(p: Vector2) -> Vector2:
	return Game.shell.game_rect.position + p * Game.shell.game_scale


func _swipe(from: Vector2, to: Vector2, steps: int = 8) -> void:
	## A finger drag in game pixels, then let go.
	_finger(_to_window(from), true)
	await get_tree().process_frame
	for i in steps:
		_drag_to(_to_window(from.lerp(to, (i + 1) / float(steps))))
		await get_tree().process_frame
	_finger(_to_window(to), false)
	await wait(0.4)


func _shop_window() -> ShopWindow:
	for c in main.cine_layer.get_children():
		if c is ShopWindow and not c.is_queued_for_deletion():
			return c
	return null


func _tap_game(p: Vector2) -> void:
	## One finger tap at a point in game pixels.
	_finger(_to_window(p), true)
	await get_tree().process_frame
	await get_tree().process_frame
	_finger(_to_window(p), false)
	await wait(0.25)


func _choices_test() -> void:
	## CT_TEST=choices: every option of every choice in the story scripts fits
	## one line of the choice box. Pulls inline arrays, arrays held in a
	## variable of the same script, and {"text": ...} dicts. PASS/FAIL line.
	var strs := RegEx.create_from_string("\"((?:[^\"\\\\]|\\\\.)*)\"")
	var texts := RegEx.create_from_string("\"text\":\\s*\"((?:[^\"\\\\]|\\\\.)*)\"")
	var calls := RegEx.create_from_string("(?:choose|\\.ask)\\(")
	var n := 0
	var bad := []
	var files := []
	for d in ["res://scripts/story/", "res://scripts/screens/", "res://scripts/"]:
		for f in DirAccess.get_files_at(d):
			if f.ends_with(".gd"):
				files.append(d + f)
	for path in files:
		var src := FileAccess.get_file_as_string(path)
		for m in calls.search_all(src):
			# the call's arguments, by bracket counting
			var i := m.get_end()
			var depth := 1
			var args := []
			var cur := ""
			var in_str := false
			while i < src.length() and depth > 0:
				var ch := src[i]
				if in_str:
					cur += ch
					if ch == "\\":
						i += 1
						cur += src[i]
					elif ch == "\"":
						in_str = false
				else:
					if ch == "\"":
						in_str = true
						cur += ch
					elif ch in "([{":
						depth += 1
						cur += ch
					elif ch in ")]}":
						depth -= 1
						if depth > 0:
							cur += ch
					elif ch == "," and depth == 1:
						args.append(cur.strip_edges())
						cur = ""
					else:
						cur += ch
				i += 1
			args.append(cur.strip_edges())
			if args.size() < 2:
				continue
			var opt: String = args[1]
			if not opt.begins_with("["):
				if not opt.is_valid_identifier():
					continue
				# a variable: its array literal in the same script, plus
				# whatever gets appended to it
				var vr := RegEx.create_from_string("var " + opt + "\\s*:?=\\s*(\\[[^\\n]*(?:\\n\\t+[^\\n]*)*?\\])")
				var vm := vr.search(src)
				var parts := [vm.get_string(1) if vm else ""]
				for am in RegEx.create_from_string(opt + "\\.append\\(([^\\n]*)\\)").search_all(src):
					parts.append(am.get_string(1))
				opt = " ".join(parts)
			for t in _option_strings(opt, strs, texts):
				n += 1
				if not DialogBox.choice_fits(t):
					bad.append("%s: %s (%d px)" % [path.get_file(), t, int(Art.text_width(t))])
	# options built from item names ("Give back what?")
	for id in Data.ITEMS:
		n += 1
		if not DialogBox.choice_fits(str(Data.ITEMS[id].name)):
			bad.append("item name %s" % Data.ITEMS[id].name)
	for b in bad:
		print("[auto] choices overflow ", b)
	print("[auto] choices %s: %d options, %d overflow" % ["PASS" if bad.is_empty() else "FAIL", n, bad.size()])


func _option_strings(opt: String, strs: RegEx, texts: RegEx) -> Array:
	## The option texts in an options expression: the "text" of each
	## {"text": ...} dict, and every other string literal outside the dicts.
	var out := []
	var dicts := RegEx.create_from_string("\\{[^{}]*\\}")
	for d in dicts.search_all(opt):
		var tm := texts.search(d.get_string())
		if tm:
			out.append(tm.get_string(1).replace("\\\"", "\""))
	for sm in strs.search_all(dicts.sub(opt, "", true)):
		out.append(sm.get_string(1).replace("\\\"", "\""))
	return out


func _key(code: Key, pressed: bool, alt: bool = false) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = pressed
	e.alt_pressed = alt
	Input.parse_input_event(e)


func _press_action(a: String) -> void:
	_send(a, true)
	await wait(0.06)
	_send(a, false)
	await wait(0.25)


func _max_shake(level: int) -> int:
	Game.settings.shake = level
	main.shake(4.0, 0.6)
	var most := 0
	for i in 30:
		await get_tree().process_frame
		most = maxi(most, int(maxf(absf(main.world_root.position.x), absf(main.world_root.position.y))))
	await wait(0.4)
	return most


func _access_test() -> void:
	var fails := []
	var fail := func(m: String) -> void:
		fails.append(m)
		print("[auto] access: " + m)
	Game.new_run()
	_preset()
	# old files: shake on/off, reduced motion, migrate
	var old := {"shake": false, "reduced_motion": true}
	Access.clean_settings(old)
	if old.shake != 0 or old.flashes != 0 or not old.reduced_motion:
		fail.call("migration from shake=false: %s" % [old])
	old = {"shake": true}
	Access.clean_settings(old)
	if old.shake != 2:
		fail.call("migration from shake=true: %s" % [old])
	Game.run.scene = "S1"
	var act: Node = main.story.acts.act1
	main.story.part = act
	main.load_map(act.waystation_map(), Vector2i(5, 5), 0)
	main.fade_rect.color.a = 0.0
	await wait(0.6)
	# screen shake: Off / Low / Full
	var sh := [await _max_shake(0), await _max_shake(1), await _max_shake(2)]
	print("[auto] access shake off/low/full: %s" % [sh])
	if sh[0] != 0 or sh[1] < 1 or sh[1] > 2 or sh[2] < 3:
		fail.call("shake offsets %s" % [sh])
	# flashes
	var al := []
	for lv in [0, 1]:
		Game.settings.flashes = lv
		main.flash(Pal.WHITE, 0.4, 0.85)
		al.append(main.fade_rect.color.a)
		await wait(0.5)
	print("[auto] access flash alpha full/reduced: %s" % [al])
	if absf(al[0] - 0.85) > 0.01 or absf(al[1] - 0.85 * 0.35) > 0.01:
		fail.call("flash alpha %s" % [al])
	Game.settings.flashes = 0
	# toggle run: one press runs, the next walks
	Game.settings.run_toggle = true
	Access.running_on = false
	var dir_box := {"d": "down"}
	var walk_d := func() -> float:
		var p0: Vector2 = main.world.player.position
		# short enough that a run stays clear of walls in the open direction
		_send(dir_box.d, true)
		await wait(0.3)
		_send(dir_box.d, false)
		await wait(0.2)
		var dd: float = main.world.player.position.distance_to(p0)
		main.world.player.position = p0
		return dd
	# the field must be free to walk (nothing holding it, no text up)
	for i in 30:
		if not main.world.busy and not main.dialog.visible:
			break
		await wait(0.1)
	# the most open way from here
	var best := 0.0
	for dn in ["down", "up", "left", "right"]:
		dir_box.d = dn
		var dd: float = await walk_d.call()
		if dd > best:
			best = dd
			dir_box.best = dn
	dir_box.d = dir_box.get("best", "down")
	var d_walk: float = await walk_d.call()
	await _press_action("run")
	var d_run: float = await walk_d.call()
	await _press_action("run")
	var d_walk2: float = await walk_d.call()
	print("[auto] access toggle run walk/run/walk: %.1f %.1f %.1f" % [d_walk, d_run, d_walk2])
	if d_walk < 8.0:
		fail.call("Rook couldn't walk (%.1f px; locks %s, dialog %s)" % [d_walk, main.world.locks.keys(), main.dialog.visible])
	elif d_run < d_walk * 1.3 or d_walk2 > d_walk * 1.15:
		fail.call("toggle run distances %.1f %.1f %.1f" % [d_walk, d_run, d_walk2])
	Game.settings.run_toggle = false
	# auto-advance: an unpressed page moves on by itself
	var d: DialogBox = main.dialog
	for on in [false, true]:
		Game.settings.auto_advance = on
		var done := {}
		var sayer := func() -> void:
			await d.say(["A short page for the reading pause."], "", {})
			done.ok = true
		sayer.call()
		await wait(4.0)
		if done.get("ok", false) != on:
			fail.call("auto-advance %s: page done %s after 4 s" % [on, done.get("ok", false)])
		if not done.get("ok", false):
			await _press_action("accept")
			await wait(0.5)
	Game.settings.auto_advance = false
	# colour assist: danger cues change colour
	Game.settings.colour_assist = true
	if Access.danger() != Access.ASSIST_DANGER or Access.calm(Pal.CANDLE) != Access.ASSIST_CALM:
		fail.call("colour assist colours")
	var pick := Minigame.create("pickpocket", {})
	main.cine_layer.add_child(pick)
	pick.set("att", 0.95)
	await wait(0.3)
	await shot("access_colour_pickpocket")
	pick.queue_free()
	Game.settings.colour_assist = false
	if Access.danger() != Pal.BLOOD:
		fail.call("colour assist off: danger %s" % Access.danger())
	# assist mode: half damage to the crew, 80% minigame pace, skill medals locked
	var taken := []
	for on in [false, true]:
		Game.settings.assist = on
		var b := Battle.new()
		main.battle_layer.add_child(b)
		b.setup(act._jackal_battle())
		await wait(0.3)
		var rook: BattleUnit = b.unit("rook")
		var hp0 := rook.hp
		await b.hit(rook, 10, {"sure": true, "no_counter": true})
		taken.append(hp0 - rook.hp)
		rook.hp = hp0
		b.queue_free()
		Engine.time_scale = 1.0
		await wait(0.5)
	print("[auto] access damage taken normal/assist: %s" % [taken])
	if taken[0] != 10 or taken[1] != 5:
		fail.call("damage %s" % [taken])
	Game.settings.assist = true
	var g := Minigame.create("lockpick", {})
	main.cine_layer.add_child(g)
	var dt: float = await g.frame()
	var real := get_process_delta_time()
	g.queue_free()
	if absf(dt - real * 0.8) > 0.002:
		fail.call("minigame pace %.4f vs %.4f" % [dt, real])
	Game.unlock_achievement("lock_perfect")
	Game.unlock_achievement("searched")
	if Game.has_achievement("lock_perfect") or not Game.has_achievement("searched"):
		fail.call("assist achievements: lock_perfect %s, searched %s" % [Game.has_achievement("lock_perfect"), Game.has_achievement("searched")])
	Game.settings.assist = false
	# the page: help lines fit
	var scr := SettingsScreen.new("access")
	main.cine_layer.add_child(scr)
	await wait(0.2)
	for i in scr.rows.size():
		var h := str(scr.rows[i].get("help", ""))
		if Art.text_width(h) > 300:
			fail.call("help too wide (%d px): %s" % [Art.text_width(h), h])
	scr.sel = 6
	scr._refresh()
	await wait(0.2)
	await shot("access_page")
	scr.queue_free()
	print("[auto] access %s%s" % ["PASS" if fails.is_empty() else "FAIL", "" if fails.is_empty() else ": " + "; ".join(fails)])


func _note_battle_test() -> void:
	var fails := []
	Game.new_run()
	Game.run.scene = "S9"
	var act: Node = main.story.acts.act3
	main.story.part = act
	main.load_map(act.gorge_map(), Vector2i(6, 7), 2)
	main.fade_rect.color.a = 0.0
	await wait(0.5)
	Game.add("loyalty", 2)
	await wait(0.2)
	if main.notes.get_child_count() == 0:
		fails.append("no note on the field")
	var y_field: float = main.notes.position.y
	var fight := func() -> void:
		await main.battle(main.story.acts.act1._jackal_battle())
	fight.call()
	var seen := false
	for i in 40:
		await wait(0.05)
		if main.story.current_battle() != null and main.fade_rect.color.a < 0.05 and main.notes.get_child_count() > 0:
			seen = true
			# past the battle's wipe, while the note is still up
			await wait(0.6)
			seen = main.notes.get_child_count() > 0
			break
	await shot("notebattle")
	var y_battle: float = main.notes.position.y
	print("[auto] notebattle: note y field %.0f, in battle %.0f (note still up: %s)" % [y_field, y_battle, seen])
	if y_field != 22.0:
		fails.append("field y %.0f" % y_field)
	if not seen:
		fails.append("the note was gone before the battle showed (test timing)")
	elif y_battle < 39.0:
		fails.append("in battle the note sits at y %.0f, over the help line" % y_battle)
	print("[auto] notebattle %s%s" % ["PASS" if fails.is_empty() else "FAIL", "" if fails.is_empty() else ": " + "; ".join(fails)])


func _await_phase(ph: String, secs: float = 90.0) -> bool:
	var t := 0.0
	while t < secs:
		await get_tree().process_frame
		t += get_process_delta_time()
		var st: Story = Game.main.story
		if st.phase == ph and st.idle():
			return true
	return false


func _title_continue() -> bool:
	## Wait for the title menu, check Continue is first, press it.
	main = Game.main
	main.story.hands_off = true
	for i in 100:
		await wait(0.1)
		for c in main.cine_layer.get_children():
			if c is TitleScreen and c.menu and c.menu.position.y <= 48.5:
				await wait(0.3)
				if c.save_line.text.is_empty():
					return false
				await _press_action("accept")
				return true
	return false


func _cinema_seen() -> bool:
	for c in Game.main.cine_layer.get_children():
		if c is Cinema:
			return true
	return false


func _resume_test() -> void:
	var fails := []
	var fail := func(m: String) -> void:
		fails.append(m)
		print("[auto] resume: " + m)
	# [scene, phase, choices]
	var cases := [["P1", "p1_walk", []], ["S1", "s1_listen", [1]], ["S2", "s2_sneak", []], ["S3", "s3_wagon", []],
		["S4", "s4_rookery", []], ["S5", "s5_kesh", []], ["S7", "s7_shrine", []], ["S10", "s10_pass", []]]
	var only := Build.dev_env("CT_SCENE")
	for cs in cases:
		if only != "" and cs[0] != only:
			continue
		main = Game.main
		Engine.set_meta("ct_choices", cs[2].duplicate())
		Game.new_run()
		Game.slot = 0
		Game.run.scene = cs[0]
		main.story.prepare_jump(cs[0])
		main.story.hands_off = true
		main.play_story()
		if not await _await_phase(cs[1]):
			fail.call("%s: never reached %s" % cs.slice(0, 2))
			main.story.abort()
			await wait(1.0)
			continue
		var w: World = main.world
		var p0: Vector2 = w.player.position
		# walk somewhere off the entry tile, whichever way is open
		for dn in ["left", "up", "right", "down"]:
			_send(dn, true)
			await wait(0.35)
			_send(dn, false)
			await wait(0.15)
			if w.player.position.distance_to(p0) >= 8.0:
				break
		if w.player.position.distance_to(p0) < 4.0:
			fail.call("%s: couldn't walk off the entry spot" % cs[0])
		await _await_phase(cs[1], 5.0)
		var want := {"map": str(w.def.get("id", "")), "pos": w.player.position, "dir": w.player.dir}
		# a save while something holds the field keeps the old spot
		w.hold("event")
		if main.story.save_here():
			fail.call("%s: saved while busy" % cs[0])
		w.release("event")
		if cs[0] == "P1":
			# the real thing: Esc, Save & quit, confirm
			w.run(main.field_menu)
			await wait(0.5)
			await _press_action("up")
			await wait(0.2)
			await shot("resume_menu")
			var st: Story = main.story
			print("[auto] resume menu: idle %s in_menu %s roaming %s locks %s dialog %s fade %.2f" % [st.idle(), st.in_menu, st.roaming, w.locks.keys(), main.dialog.visible, main.fade_rect.color.a])
			Engine.set_meta("ct_choices", [1])
			await _press_action("accept")
			await wait(0.6)
			await shot("resume_question")
			for i in 40:
				await wait(0.1)
				if Game.main != main:
					break
			if Game.main == main:
				fail.call("P1: Save & quit didn't quit")
		else:
			if not main.story.save_here():
				fail.call("%s: save_here refused while idle" % cs[0])
			main.story.abort()
		await wait(1.0)
		main = Game.main
		var d = JSON.parse_string(FileAccess.get_file_as_string(Game.slot_path(0)))
		if not (d is Dictionary and d.get("location", {}) is Dictionary and str(d.get("location", {}).get("phase", "")) == cs[1]):
			fail.call("%s: slot has no %s location" % cs.slice(0, 2))
			continue
		# load the way a player does: Continue on the title
		if not await _title_continue():
			fail.call("%s: no Continue on the title" % cs[0])
			continue
		var cine := false
		var t := 0.0
		var ok := false
		while t < 20.0:
			await get_tree().process_frame
			t += get_process_delta_time()
			cine = cine or _cinema_seen()
			if main.story.phase == cs[1] and main.story.idle():
				ok = true
				break
		w = main.world
		if not ok:
			fail.call("%s: load didn't come back to %s" % cs.slice(0, 2))
		else:
			var got := {"map": str(w.def.get("id", "")), "pos": w.player.position, "dir": w.player.dir}
			print("[auto] resume %s: saved %s at %s dir %d, back %.1fs later at %s dir %d%s" % [cs[0], want.map, want.pos, want.dir, t, got.pos, got.dir, " (an intro played!)" if cine else ""])
			if got.map != want.map or got.pos.distance_to(want.pos) > 0.5 or got.dir != want.dir:
				fail.call("%s: wanted %s, got %s" % [cs[0], want, got])
			if cine:
				fail.call("%s: a cutscene played on resume" % cs[0])
			await shot("resume_" + cs[0].to_lower())
			# and the scene still plays on from there to the next one
			main.story.hands_off = false
			var t2 := 0.0
			while Game.run.scene == cs[0] and t2 < 120.0:
				await wait(0.5)
				t2 += 0.5
			if Game.run.scene == cs[0]:
				fail.call("%s: resumed scene never finished" % cs[0])
			else:
				print("[auto] resume %s: played on to %s in %.0fs" % [cs[0], Game.run.scene, t2])
		main.story.abort()
		await wait(1.0)
	# a slot without its location starts the scene over
	if only == "" or only == "S4":
		main = Game.main
		var d = JSON.parse_string(FileAccess.get_file_as_string(Game.slot_path(0)))
		d.erase("location")
		var f := FileAccess.open(Game.slot_path(0), FileAccess.WRITE)
		f.store_string(JSON.stringify(d))
		f.close()
		main.story.abort()
		await wait(1.0)
		main = Game.main
		if not await _title_continue():
			fail.call("no location: no Continue on the title")
		var cine := false
		for i in 200:
			await wait(0.05)
			cine = cine or _cinema_seen()
		if not cine:
			fail.call("no location: the scene didn't start over")
		main.story.abort()
		await wait(1.0)
	print("[auto] resume %s%s" % ["PASS" if fails.is_empty() else "FAIL", "" if fails.is_empty() else ": " + "; ".join(fails)])


func _raw_key(code: Key, alt: bool = false) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.alt_pressed = alt
	e.pressed = true
	Input.parse_input_event(e)
	await wait(0.05)
	e = e.duplicate()
	e.pressed = false
	Input.parse_input_event(e)
	await wait(0.1)


func _bindings_sound(fails: Array, when: String) -> void:
	## No action unbound, no key or button on two actions.
	var t := Controls.table()
	for kind in ["keys", "pads"]:
		var seen := {}
		for a in Controls.ACTIONS:
			if (t[a][kind] as Array).is_empty():
				fails.append("%s: %s has no %s" % [when, a, kind])
			for c in t[a][kind]:
				if seen.has(c):
					fails.append("%s: %s %d on both %s and %s" % [when, kind, c, seen[c], a])
				seen[c] = a


func _rebind_test() -> void:
	var fails := []
	main.fade_rect.color.a = 0.0
	if Build.dev_env("CT_PHASE") == "2":
		await wait(0.5)
		var first: InputEvent = InputMap.action_get_events("accept")[0]
		if not (first is InputEventKey and first.physical_keycode == KEY_C):
			fails.append("accept's first binding at start: %s" % first)
		print("[auto] rebind restart %s%s" % ["PASS" if fails.is_empty() else "FAIL", "" if fails.is_empty() else ": " + "; ".join(fails)])
		return
	Prompts.set_scheme_for_test("keys")
	var scr := SettingsScreen.new("controls")
	main.cine_layer.add_child(scr)
	var runner := func() -> void:
		await scr.run()
	runner.call()
	await wait(0.3)
	var row := func(key: String) -> int:
		return scr.rows.find_custom(func(r: Dictionary) -> bool: return r.get("key", "") == key)
	await shot("rebind_page")
	# accept -> C, by OK then a real key press
	scr.sel = row.call("accept")
	await _press_action("accept")
	if scr.capturing != "accept":
		fails.append("OK on the accept row didn't start capturing")
	await shot("rebind_capturing")
	await _raw_key(KEY_C)
	await wait(0.3)
	if int(Controls.table().accept.keys[0]) != KEY_C:
		fails.append("accept's key is %s, not C" % Controls.table().accept.keys[0])
	if Prompts.text("{accept}") != Glyphs.char_for("key_C"):
		fails.append("the accept prompt didn't follow the rebind")
	_bindings_sound(fails, "after accept=C")
	# cancel -> C: a swap, accept gets cancel's old X
	scr.sel = row.call("cancel")
	await _raw_key(KEY_C)   # C is OK now
	await wait(0.2)
	if scr.capturing != "cancel":
		fails.append("the new OK key didn't start capturing")
	await _raw_key(KEY_C)
	await wait(0.3)
	var t := Controls.table()
	if int(t.cancel.keys[0]) != KEY_C or int(t.accept.keys[0]) != KEY_X:
		fails.append("swap: cancel %s, accept %s" % [t.cancel.keys[0], t.accept.keys[0]])
	_bindings_sound(fails, "after the swap")
	# run: F11 and Alt+R are refused, then a pad button
	scr.sel = row.call("run")
	await _raw_key(KEY_X)   # X is OK now
	await wait(0.2)
	await _raw_key(KEY_F11)
	await _raw_key(KEY_R, true)
	if scr.capturing != "run":
		fails.append("F11 or Alt+R ended the capture")
	if int(Controls.table().run.keys[0]) != KEY_SHIFT:
		fails.append("F11/Alt+R were bound to run")
	_pad(JOY_BUTTON_Y, true)
	await wait(0.05)
	_pad(JOY_BUTTON_Y, false)
	await wait(0.4)
	if int(Controls.table().run.pads[0]) != JOY_BUTTON_Y:
		fails.append("run's pad button is %s, not Y" % Controls.table().run.pads[0])
	Prompts.set_scheme_for_test("pad", "xbox")
	if Prompts.text("{run}") != Glyphs.char_for("pad_Y"):
		fails.append("the run prompt on a pad didn't follow the rebind")
	await shot("rebind_pad")
	Prompts.set_scheme_for_test("keys")
	_bindings_sound(fails, "after run=Y")
	var f = Game._read_json(Game._path(Game.SETTINGS_PATH))
	if not (f is Dictionary and f.get("bindings") is Dictionary and int(f.bindings.accept.keys[0]) == KEY_X):
		fails.append("bindings not in the settings file")
	# leave Controls with accept on C for the restart check
	scr.sel = row.call("accept")
	await _raw_key(KEY_X)
	await wait(0.2)
	await _raw_key(KEY_C)
	await wait(0.3)
	await shot("rebind_after")
	# reset to defaults, then put C back for phase 2
	scr.sel = row.call("reset_controls")
	await _raw_key(KEY_C)
	await wait(0.3)
	if not Controls.is_default():
		fails.append("Reset didn't restore the defaults")
	Controls.rebind("accept", "keys", KEY_C)
	await _raw_key(KEY_X)  # back
	print("[auto] rebind %s%s" % ["PASS" if fails.is_empty() else "FAIL", "" if fails.is_empty() else ": " + "; ".join(fails)])


func _display_test() -> void:
	var fails := []
	main.fade_rect.color.a = 0.0
	var phase := Build.dev_env("CT_PHASE")
	var sh: Shell = Game.shell
	if phase == "2":
		# a fresh start with the file the first run left
		await wait(0.8)
		var want := {"fps": 60, "size": Vector2i(960, 540), "border": Display.BORDER_COLORS[1], "unfocused": 2}
		if Engine.max_fps != want.fps:
			fails.append("frame cap %d at start, not %d" % [Engine.max_fps, want.fps])
		if get_tree().root.size != want.size:
			fails.append("window %s at start, not %s" % [get_tree().root.size, want.size])
		if sh.bg.color != want.border:
			fails.append("border %s at start" % sh.bg.color)
		if int(Game.settings.unfocused) != want.unfocused:
			fails.append("unfocused %d at start" % int(Game.settings.unfocused))
		if bool(Game.settings.vsync):
			fails.append("vsync back on at start")
		print("[auto] display restart %s%s" % ["PASS" if fails.is_empty() else "FAIL", "" if fails.is_empty() else ": " + "; ".join(fails)])
		return
	var main_rows: Array = SettingsScreen.page_rows("main").map(func(r: Dictionary) -> String: return str(r.get("key", "")))
	if Build.is_web():
		if main_rows.has("display") or not main_rows.has("fullscreen"):
			fails.append("web: main page rows %s" % [main_rows])
		print("[auto] display web %s%s" % ["PASS" if fails.is_empty() else "FAIL", "" if fails.is_empty() else ": " + "; ".join(fails)])
		return
	if not main_rows.has("display") or main_rows.has("fullscreen"):
		fails.append("desktop: main page rows %s" % [main_rows])
	# open Display... from the main page by OK
	var scr := SettingsScreen.new()
	main.cine_layer.add_child(scr)
	var runner := func() -> void:
		await scr.run()
	runner.call()
	await wait(0.3)
	scr.sel = main_rows.find("display")
	await _press_action("accept")
	await wait(0.2)
	var pg: SettingsScreen = null
	for c in scr.get_children():
		if c is SettingsScreen:
			pg = c
	if pg == null or pg.page != "display":
		fails.append("Display... didn't open the Display page")
		print("[auto] display FAIL: " + "; ".join(fails))
		return
	await shot("display_page")
	var row := func(key: String) -> int:
		return pg.rows.find_custom(func(r: Dictionary) -> bool: return r.get("key", "") == key)
	# window size: Left to the smallest, then Right once
	pg.sel = row.call("window")
	for i in 5:
		await _press_action("left")
	await wait(0.4)
	if get_tree().root.size != Vector2i(640, 360):
		fails.append("window 2x: %s" % get_tree().root.size)
	await _press_action("right")
	await wait(0.4)
	if get_tree().root.size != Vector2i(960, 540):
		fails.append("window 3x: %s" % get_tree().root.size)
	# scaling: Fill uses the whole window, Sharp whole steps
	get_tree().root.size = Vector2i(1000, 562)
	await wait(0.4)
	if sh.game_scale != 3.0:
		fails.append("sharp scale %.3f in a 1000x562 window" % sh.game_scale)
	pg.sel = row.call("scaling")
	await _press_action("right")
	await wait(0.2)
	if absf(sh.game_scale - 3.122) > 0.01:
		fails.append("fill scale %.3f" % sh.game_scale)
	await shot("display_fill")
	await _press_action("left")
	get_tree().root.size = Vector2i(960, 540)
	await wait(0.3)
	# borders
	pg.sel = row.call("borders")
	await _press_action("right")
	if sh.bg.color != Display.BORDER_COLORS[1]:
		fails.append("borders: %s" % sh.bg.color)
	# vsync by OK
	pg.sel = row.call("vsync")
	await _press_action("accept")
	if DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED or bool(Game.settings.vsync):
		fails.append("vsync off: mode %d" % DisplayServer.window_get_vsync_mode())
	# frame cap: 30 then 60
	pg.sel = row.call("fps")
	await _press_action("right")
	await _press_action("right")
	if Engine.max_fps != 60:
		fails.append("frame cap %d" % Engine.max_fps)
	# unfocused: Pause + mute
	pg.sel = row.call("unfocused")
	await _press_action("right")
	if int(Game.settings.unfocused) != 2:
		fails.append("unfocused %d" % int(Game.settings.unfocused))
	OS.set_environment("CT_FOCUS", "1")
	Display.focus_changed(false)
	if not get_tree().paused or not AudioServer.is_bus_mute(0):
		fails.append("background: paused %s, muted %s" % [get_tree().paused, AudioServer.is_bus_mute(0)])
	Display.focus_changed(true)
	if get_tree().paused or AudioServer.is_bus_mute(0):
		fails.append("back: paused %s, muted %s" % [get_tree().paused, AudioServer.is_bus_mute(0)])
	OS.set_environment("CT_FOCUS", "")
	# display mode: Borderless, Fullscreen (exclusive), back to Windowed
	pg.sel = row.call("mode")
	await _press_action("right")
	await wait(0.5)
	if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN:
		fails.append("borderless: mode %d" % DisplayServer.window_get_mode())
	await _press_action("right")
	await wait(0.5)
	if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
		fails.append("exclusive: mode %d" % DisplayServer.window_get_mode())
	await shot("display_exclusive")
	await _press_action("left")
	await _press_action("left")
	await wait(0.8)
	if Fullscreen.is_on() or get_tree().root.size != Vector2i(960, 540):
		fails.append("windowed again: fullscreen %s, size %s" % [Fullscreen.is_on(), get_tree().root.size])
	await shot("display_after")
	# Back to the main page, and out (saves)
	await _press_action("cancel")
	await wait(0.2)
	if is_instance_valid(pg) and pg.is_inside_tree() and not pg.is_queued_for_deletion():
		fails.append("Back didn't close the Display page")
	await _press_action("cancel")
	var f = Game._read_json(Game._path(Game.SETTINGS_PATH))
	if not (f is Dictionary and int(f.get("fps_cap", -1)) == 2 and int(f.get("window_scale", -1)) == 3 and int(f.get("borders", -1)) == 1):
		fails.append("settings file: %s" % [f])
	print("[auto] display %s%s" % ["PASS" if fails.is_empty() else "FAIL", "" if fails.is_empty() else ": " + "; ".join(fails)])


func _broken() -> void:
	## A deliberate script error for CT_TEST=errnotice.
	var n: Variant = null
	n.call("explode")


func _errnotice_test() -> void:
	var fails := []
	Game.new_run()
	_preset()
	Game.run.scene = "S1"
	var act: Node = main.story.acts.act1
	main.story.part = act
	main.load_map(act.waystation_map(), Vector2i(5, 5), 0)
	main.fade_rect.color.a = 0.0
	await wait(0.6)
	var f0 := Engine.get_process_frames()
	_broken()
	await wait(0.8)
	await shot("err_notice")
	var box: Control = CrashGuard.notice
	if box == null or not is_instance_valid(box):
		fails.append("no notice shown")
	else:
		if box.modulate.a < 0.9:
			fails.append("notice alpha %.2f" % box.modulate.a)
		var texts := box.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
		if not texts.any(func(t: String) -> bool: return t.contains("autotest.gd:")):
			fails.append("notice doesn't name the script and line: %s" % [texts])
		if box.get_children().any(func(c) -> bool: return c is Control and c.mouse_filter != Control.MOUSE_FILTER_IGNORE):
			fails.append("notice blocks input")
	if get_tree().paused:
		fails.append("the game paused")
	if Engine.get_process_frames() - f0 < 10:
		fails.append("frames stopped")
	# the player can still move under it
	var p0: Vector2 = main.world.player.position
	_send("right", true)
	await wait(0.5)
	_send("right", false)
	if main.world.player.position.distance_to(p0) < 4.0:
		fails.append("the player couldn't move with the notice up")
	var reports := Array(DirAccess.get_files_at(CrashGuard.log_dir())).filter(func(x: String) -> bool: return x.begins_with("crash_"))
	if reports.size() != 1:
		fails.append("%d crash reports in %s" % [reports.size(), CrashGuard.log_dir()])
	elif not FileAccess.get_file_as_string(CrashGuard.log_dir() + reports[0]).contains("_broken"):
		fails.append("the report has no backtrace")
	# a second error: added to the same report, no second notice
	var first := box
	_broken()
	await wait(0.3)
	if CrashGuard.notice != first:
		fails.append("a second notice")
	await wait(CrashGuard.NOTICE_SECS + 1.2)
	await shot("err_notice_gone")
	if is_instance_valid(first) and first.is_inside_tree():
		fails.append("the notice didn't fade away")
	print("[auto] errnotice %s%s" % ["PASS" if fails.is_empty() else "FAIL", "" if fails.is_empty() else ": " + "; ".join(fails)])


func _build_test() -> void:
	var fails := []
	var web := Build.dev_env("CT_WEB") != ""
	main.fade_rect.color.a = 0.0
	if Build.is_web() != web:
		fails.append("Build.is_web() is %s with CT_WEB=%s" % [Build.is_web(), web])
	if (Build.saves_note() != "") != web:
		fails.append("saves note '%s' on %s" % [Build.saves_note(), Build.describe()])
	if get_tree().root.title != Build.window_title():
		fails.append("window title '%s'" % get_tree().root.title)
	var tag := "web" if web else "desktop"
	var title := TitleScreen.new()
	main.cine_layer.add_child(title)
	var picker := func() -> void:
		await title.pick_slot("Load which journey?", false)
	picker.call()
	await wait(0.4)
	await shot("build_slots_" + tag)
	var shown := title.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text == Build.saves_note() and l.text != "")
	if shown != web:
		fails.append("slot picker shows the browser note: %s" % shown)
	title.queue_free()
	var scr := SettingsScreen.new()
	main.cine_layer.add_child(scr)
	scr.sel = scr.rows.size() - 1
	scr._follow_sel()
	scr._refresh()
	await wait(0.3)
	await shot("build_settings_" + tag)
	var row := scr.rows.any(func(r: Dictionary) -> bool: return r.get("text", "") == Build.saves_note() and r.text != "")
	if row != web:
		fails.append("Settings shows the browser note: %s" % row)
	scr.queue_free()
	print("[auto] build %s (%s)%s" % ["PASS" if fails.is_empty() else "FAIL", Build.describe(), "" if fails.is_empty() else ": " + "; ".join(fails)])


func _pad(button: JoyButton, pressed: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	e.pressed = pressed
	Input.parse_input_event(e)


func _pad_tap(button: JoyButton) -> void:
	_pad(button, true)
	await wait(0.06)
	_pad(button, false)
	await wait(0.12)


func _pad_hold(button: JoyButton, secs: float) -> void:
	_pad(button, true)
	await wait(secs)
	_pad(button, false)
	await wait(0.12)


func _padplay_test() -> void:
	## CT_TEST=padplay (godot-jrpg-style options rule 6): holding a direction
	## repeats on every list (0.35 s, then every 0.08 s) and stops at the end;
	## a fresh press wraps. Gamepad events only. PASS/FAIL line.
	var fails := []
	Game.new_run()
	_preset()
	main.fade_rect.color.a = 0.0
	# Settings: a 2 s hold reaches the last row and stays; a press wraps
	var scr := SettingsScreen.new()
	main.cine_layer.add_child(scr)
	var runner := func() -> void:
		await scr.run()
	runner.call()
	await wait(0.3)
	var last := -1
	for i in scr.rows.size():
		if scr._selectable(i):
			last = i
	var first := scr.sel
	await _pad_hold(JOY_BUTTON_DPAD_DOWN, 0.2)
	if scr.sel == first:
		fails.append("settings: one press didn't move")
	await _pad_hold(JOY_BUTTON_DPAD_DOWN, 2.5)
	await shot("pad_settings_end")
	if scr.sel != last:
		fails.append("settings: holding Down ended on row %d, not the last (%d)" % [scr.sel, last])
	await _pad_tap(JOY_BUTTON_DPAD_DOWN)
	if scr.sel != first:
		fails.append("settings: a fresh Down at the end went to %d, not back to %d" % [scr.sel, first])
	await _pad_tap(JOY_BUTTON_DPAD_UP)
	if scr.sel != last:
		fails.append("settings: a fresh Up at the top went to %d, not the last row (%d)" % [scr.sel, last])
	await _pad_hold(JOY_BUTTON_DPAD_UP, 0.25)
	if scr.sel >= last:
		fails.append("settings: a short Up from the last row didn't move (%d)" % scr.sel)
	await _pad_tap(JOY_BUTTON_B)
	await wait(0.3)
	if is_instance_valid(scr) and scr.is_inside_tree() and not scr.is_queued_for_deletion():
		scr.queue_free()
	# a choice (Menu): hold Down to the last option, press wraps to the first
	var d: DialogBox = main.dialog
	var picked := {"v": -2}
	var asker := func() -> void:
		picked.v = await d.ask("Which?", ["One", "Two", "Three", "Four", "Five"])
	asker.call()
	await wait(1.2)
	var m: Menu = null
	for n in d.find_children("*", "Menu", true, false):
		m = n
	if m == null:
		fails.append("choice: no Menu found")
	else:
		await _pad_hold(JOY_BUTTON_DPAD_DOWN, 1.2)
		if m.index != 4:
			fails.append("choice: holding Down ended on %d, not 4" % m.index)
		await shot("pad_choice_end")
		await _pad_tap(JOY_BUTTON_DPAD_DOWN)
		if m.index != 0:
			fails.append("choice: a fresh Down at the end went to %d, not 0" % m.index)
		await _pad_tap(JOY_BUTTON_DPAD_UP)
		if m.index != 4:
			fails.append("choice: a fresh Up at the top went to %d, not 4" % m.index)
		await _pad_tap(JOY_BUTTON_A)
		await wait(0.4)
		if picked.v != 4:
			fails.append("choice: A picked %d, not 4" % picked.v)
	# the shop's list
	Game.run.vars["coin"] = 30
	var shop := ShopWindow.new(main.story.acts.act2.DOSHA_STOCK, "dosha")
	main.cine_layer.add_child(shop)
	var shop_done := {}
	var shopper := func() -> void:
		await shop.run()
		shop_done.ok = true
	shopper.call()
	await wait(0.4)
	await _pad_hold(JOY_BUTTON_DPAD_DOWN, 1.5)
	if shop.index != shop.rows.size() - 1:
		fails.append("shop: holding Down ended on %d of %d" % [shop.index, shop.rows.size()])
	await shot("pad_shop_end")
	var cat0: int = shop.cat
	await _pad_hold(JOY_BUTTON_DPAD_RIGHT, 1.5)
	if shop.cat != shop.TABS.size() - 1:
		fails.append("shop: holding Right ended on tab %d" % shop.cat)
	await _pad_tap(JOY_BUTTON_DPAD_RIGHT)
	if shop.cat != cat0:
		fails.append("shop: a fresh Right on the last tab went to %d, not %d" % [shop.cat, cat0])
	await _pad_tap(JOY_BUTTON_B)
	await wait(0.4)
	if not shop_done.get("ok", false):
		fails.append("shop: B didn't close it")
	shop.queue_free()
	# Achievements grid
	var ach := AchievementsScreen.new()
	main.cine_layer.add_child(ach)
	var achr := func() -> void:
		await ach.run()
	achr.call()
	await wait(0.4)
	if ach.on_tabs:
		await _pad_tap(JOY_BUTTON_DPAD_DOWN)
	await _pad_hold(JOY_BUTTON_DPAD_DOWN, 2.0)
	var bottom: int = ach.sel
	await _pad_hold(JOY_BUTTON_DPAD_UP, 2.0)
	if ach.on_tabs or ach.sel >= ach.COLS:
		fails.append("achievements: holding Up ended on tabs=%s sel=%d (should stop on the top row)" % [ach.on_tabs, ach.sel])
	if bottom < ach.COLS and ach.list.size() > ach.COLS:
		fails.append("achievements: holding Down didn't leave the top row (%d)" % bottom)
	await _pad_tap(JOY_BUTTON_DPAD_UP)
	if not ach.on_tabs:
		fails.append("achievements: a fresh Up on the top row didn't go to the tabs")
	await _pad_tap(JOY_BUTTON_B)
	await wait(0.3)
	if is_instance_valid(ach) and ach.is_inside_tree():
		ach.queue_free()
	print("[auto] padplay %s%s" % ["PASS" if fails.is_empty() else "FAIL", "" if fails.is_empty() else ": " + "; ".join(fails)])


func _prompts_test() -> void:
	## CT_TEST=prompts (godot-jrpg-style platform text rules 1-3): the same
	## screens under keys, each pad family and touch (screenshots), every
	## watched prompt rewritten on a scheme change and fitting the screen,
	## real key / pad / touch events switching the scheme, and a rebind
	## showing up in the prompt. PASS/FAIL line.
	var fails := []
	Game.new_run()
	_preset()
	main.fade_rect.color.a = 0.0
	var scr := SettingsScreen.new()
	main.cine_layer.add_child(scr)
	scr.sel = scr.rows.size() - 4
	scr._follow_sel()
	var mg := Minigame.create("lockpick", {})
	var schemes := [["keys", "xbox"], ["pad", "xbox"], ["pad", "ps"], ["pad", "switch"], ["pad", "deck"], ["touch", "xbox"]]
	var seen := {}
	for sc in schemes:
		Prompts.set_scheme_for_test(sc[0], sc[1])
		await wait(0.4)
		var tag := "%s_%s" % sc if sc[0] == "pad" else str(sc[0])
		await shot("prompts_settings_" + tag)
		# every watched prompt fits the 320 px screen (the minigame card's
		# box is 240 wide, centred on 160)
		for w in Prompts._watched:
			var l = (w[0] as WeakRef).get_ref()
			if l == null or not is_instance_valid(l) or not (l as Label).is_visible_in_tree():
				continue
			var wpx := Art.text_width((l as Label).text)
			if wpx > 300:
				fails.append("%s: '%s' is %d px" % [tag, (l as Label).text, wpx])
				print("[auto] help overflows (%d px, %s): %s" % [wpx, tag, (l as Label).text])
		seen[tag] = scr.note.text
	scr.queue_free()
	await wait(0.2)
	mg.queue_free()
	for sc in schemes:
		Prompts.set_scheme_for_test(sc[0], sc[1])
		for kind in ["lockpick", "loot"]:
			var g := Minigame.create(kind, {})
			main.cine_layer.add_child(g)
			var show := func() -> void:
				await g._title_card()
			show.call()
			await wait(0.3)
			await shot("prompts_%s_%s" % [kind, "%s_%s" % sc if sc[0] == "pad" else str(sc[0])])
			g.queue_free()
			await wait(0.05)
	# the same note differs between keys, pad families and touch
	for a in ["pad_xbox", "pad_ps", "touch"]:
		if seen.get(a, "") == seen.get("keys", "") or seen.get(a, "") == "":
			fails.append("settings note didn't change for %s: '%s'" % [a, seen.get(a, "")])
	if seen.get("pad_xbox", "") == seen.get("pad_ps", ""):
		fails.append("xbox and playstation prompts are the same")
	# literal key names never come out of a prompt
	for t in ["{accept}", "{cancel}", "{run}", "{move}", "{leftright}", "{updown}"]:
		for sc in schemes:
			Prompts.set_scheme_for_test(sc[0], sc[1])
			var out := Prompts.text(t)
			if out.contains("{") or out == t.trim_prefix("{").trim_suffix("}"):
				fails.append("%s in %s came out as '%s'" % [t, sc, out])
	# real events switch the scheme
	Prompts.set_scheme_for_test("keys")
	var jb := InputEventJoypadButton.new()
	jb.button_index = JOY_BUTTON_A
	jb.pressed = true
	Input.parse_input_event(jb)
	await wait(0.1)
	if Prompts.scheme != "pad":
		fails.append("a pad button didn't switch to pad (%s)" % Prompts.scheme)
	jb = jb.duplicate()
	jb.pressed = false
	Input.parse_input_event(jb)
	_finger(_to_window(Vector2(160, 90)), true)
	await wait(0.1)
	_finger(_to_window(Vector2(160, 90)), false)
	if Prompts.scheme != "touch":
		fails.append("a touch didn't switch to touch (%s)" % Prompts.scheme)
	_key(KEY_DOWN, true)
	await wait(0.1)
	_key(KEY_DOWN, false)
	if Prompts.scheme != "keys":
		fails.append("a key didn't switch to keys (%s)" % Prompts.scheme)
	# a rebind shows up in the prompt
	var before := Prompts.text("{accept}")
	var first: InputEvent = null
	for e in InputMap.action_get_events("accept"):
		if e is InputEventKey:
			first = e
			break
	var evs := InputMap.action_get_events("accept")
	InputMap.action_erase_events("accept")
	var c := InputEventKey.new()
	c.physical_keycode = KEY_C
	InputMap.action_add_event("accept", c)
	for e in evs:
		if e != first:
			InputMap.action_add_event("accept", e)
	var after := Prompts.text("{accept}")
	if after == before or after != Glyphs.char_for("key_C"):
		fails.append("rebinding accept to C: prompt '%s' -> '%s'" % [before, after])
	InputMap.action_erase_events("accept")
	for e in evs:
		InputMap.action_add_event("accept", e)
	print("[auto] prompts %s%s" % ["PASS" if fails.is_empty() else "FAIL", "" if fails.is_empty() else ": " + "; ".join(fails)])


func _fullscreen_test() -> void:
	## CT_TEST=fullscreen (godot-jrpg-style options rule 3): fullscreen by
	## every path (F11, Alt+Enter, the Settings row, the title corner button),
	## the setting matching the real window after each, the setting following
	## a window change made some other way, and Alt+Enter never confirming an
	## open menu. Windowed run, CT_DIR in the scratchpad. PASS/FAIL line.
	var fails := []
	var check := func(label: String, want: bool) -> void:
		await wait(0.6)
		var real := Fullscreen.is_on()
		var saved: bool = Game.settings.fullscreen
		var f = Game._read_json(Game._path(Game.SETTINGS_PATH))
		var on_disk: bool = f is Dictionary and bool(f.get("fullscreen", false))
		print("[auto] fullscreen %s: window %s, setting %s, file %s" % [label, real, saved, on_disk])
		if real != want or saved != want or on_disk != want:
			fails.append("%s: want %s, window %s, setting %s, file %s" % [label, want, real, saved, on_disk])
	main.fade_rect.color.a = 0.0
	await check.call("start", false)
	# F11
	_key(KEY_F11, true)
	_key(KEY_F11, false)
	await check.call("F11 on", true)
	_key(KEY_F11, true)
	_key(KEY_F11, false)
	await check.call("F11 off", false)
	# Alt+Enter with a choice open: toggles, and the choice stays open
	var d: DialogBox = main.dialog
	var picked := {"v": -2}
	var asker := func() -> void:
		picked.v = await d.ask("Alt+Enter must not pick this.", ["Keep", "Picked"])
	asker.call()
	await wait(1.2)
	_key(KEY_ALT, true)
	await wait(0.1)
	_key(KEY_ENTER, true, true)
	await wait(0.1)
	await shot("fs_alt_enter")
	_key(KEY_ENTER, false, true)
	await wait(0.1)
	_key(KEY_ALT, false)
	await check.call("Alt+Enter on", true)
	if picked.v != -2:
		fails.append("Alt+Enter confirmed the open choice (%d)" % picked.v)
	if not InputMap.action_get_events("accept").any(func(e) -> bool: return e is InputEventKey and (e.keycode == KEY_ENTER or e.physical_keycode == KEY_ENTER)):
		fails.append("Enter not back on accept after Alt was released")
	_send("accept", true)
	await wait(0.05)
	_send("accept", false)
	await wait(0.6)
	if picked.v == -2:
		fails.append("plain Enter/accept didn't close the choice afterwards")
	# Settings row
	# desktop: Settings > Display > Display mode; web: the Fullscreen row
	var scr := SettingsScreen.new("display" if Display.available() else "main")
	main.cine_layer.add_child(scr)
	var key := "mode" if Display.available() else "fullscreen"
	var row := scr.rows.find_custom(func(r: Dictionary) -> bool: return r.get("key", "") == key)
	if row < 0:
		fails.append("no %s row in Settings" % key)
	else:
		var runner := func() -> void:
			await scr.run()
		runner.call()
		await wait(0.3)
		scr.sel = row
		scr._follow_sel()
		scr._refresh()
		await shot("fs_settings_on")
		var a := "left" if key == "mode" else "accept"
		for i in (2 if key == "mode" else 1):
			_send(a, true)
			await wait(0.05)
			_send(a, false)
			await wait(0.2)
		await check.call("Settings row off", false)
		await wait(0.3)
		await shot("fs_settings_off")
		_send("cancel", true)
		await wait(0.05)
		_send("cancel", false)
		await wait(0.3)
	if is_instance_valid(scr):
		scr.queue_free()
	# title corner button, with a real mouse click
	var title := TitleScreen.new()
	main.cine_layer.add_child(title)
	await wait(0.5)
	var mv := InputEventMouseMotion.new()
	mv.position = _to_window(Vector2(310, 9))
	Input.parse_input_event(mv)
	await wait(0.2)
	await shot("fs_title_hover")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = mv.position
	click.pressed = true
	Input.parse_input_event(click)
	click = click.duplicate()
	click.pressed = false
	Input.parse_input_event(click)
	await check.call("corner button on", true)
	await shot("fs_title_on")
	# leaving fullscreen some other way (the OS, the browser) turns it off
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	await check.call("window left fullscreen", false)
	title.queue_free()
	print("[auto] fullscreen %s%s" % ["PASS" if fails.is_empty() else "FAIL", "" if fails.is_empty() else ": " + "; ".join(fails)])


func _touch_screens_test() -> void:
	## CT_TEST=touch_screens: every screen opened from the title or pause
	## menu is a tap target while open (so B shows), closes with a real
	## finger on B, and closes with a real cancel action. PASS/FAIL line.
	var sh: Shell = Game.shell
	Game.new_run()
	_preset()
	main.fade_rect.color.a = 0.0
	# a thumb on the picture turns touch on
	_finger(_to_window(Vector2(160, 90)), true)
	await wait(0.15)
	_finger(_to_window(Vector2(160, 90)), false)
	await wait(0.5)
	var makers := {
		"endings": func() -> Control: return EndingsScreen.new(),
		"achievements": func() -> Control: return AchievementsScreen.new(),
		"records": func() -> Control: return RecordsScreen.new(),
		"settings": func() -> Control: return SettingsScreen.new(),
		"items": func() -> Control: return ItemsWindow.new(),
		"skills": func() -> Control: return SkillsWindow.new("rook"),
		"load": func() -> Control: return TitleScreen.new(),
	}
	var fails := []
	for name in makers:
		for how in ["B", "X"]:
			var scr: Control = makers[name].call()
			main.cine_layer.add_child(scr)
			var done := {}
			var runner := func() -> void:
				if name == "load":
					await scr.pick_slot("Load which journey?", false)
				else:
					await scr.run()
				done.ok = true
			runner.call()
			await wait(0.5)
			var tapping := get_tree().get_nodes_in_group("tap_targets").any(func(n: Node) -> bool:
				return is_instance_valid(n) and (n == scr or scr.is_ancestor_of(n)))
			if not tapping:
				fails.append("%s: not a tap target while open" % name)
			var b: Dictionary = {}
			for c in sh.touch.controls:
				if c.id == "b":
					b = c
			if how == "B":
				if b.is_empty():
					fails.append("%s: no B button while open" % name)
				else:
					await shot("touch_screens_" + name)
					var at: Vector2 = (b.rect as Rect2).get_center()
					_finger(at, true)
					await wait(0.12)
					_finger(at, false)
			else:
				var e := InputEventAction.new()
				e.action = "cancel"
				e.pressed = true
				Input.parse_input_event(e)
				await get_tree().process_frame
				await get_tree().process_frame
				var e2 := InputEventAction.new()
				e2.action = "cancel"
				e2.pressed = false
				Input.parse_input_event(e2)
			for i in 40:
				if done.has("ok"):
					break
				await wait(0.05)
			if not done.has("ok"):
				fails.append("%s: didn't close with %s" % [name, how])
			scr.queue_free()
			await wait(0.3)
	for f in fails:
		print("[auto] touch_screens BAD ", f)
	print("[auto] touch_screens %s: %d screens, %d problems" % ["PASS" if fails.is_empty() else "FAIL", makers.size(), fails.size()])


func _touch_targets_test() -> void:
	## CT_TEST=touch_targets: in every multi-foe fight, tapping a foe's body
	## twice, or its head twice, must pick exactly that foe (every targeting
	## command goes through choose_target). Prints a PASS/FAIL line.
	var cases := [
		["S5", "has_sword,mara_joined,fen_fights", "", "jackals"],
		["S5", "has_sword,mara_joined,fen_fights", "", "hunters"],
		["S9", "has_sword,mara_joined,fen_fights", "", "bridge"],
		["S1", "", "act1", "_jackal_battle", []],
		["S1", "", "act1", "_ridge_battle", []],
		["S1", "", "act1", "_rob_battle", []],
		["S3", "has_sword", "act1", "_hunter_battle", [["rook"]]],
		["S4", "has_sword,fen_fights", "act2", "_gate_battle", []],
	]
	var fails := []
	var n := 0
	for c in cases:
		Game.new_run()
		Game.run.scene = c[0]
		for f in str(c[1]).split(",", false):
			Game.set_flag(f)
		_preset()
		var def: Dictionary
		if c[2] == "":
			var en := {"jackals": [BattleDefs.enemy("jackal"), BattleDefs.enemy("jackal"), BattleDefs.enemy("jackal")],
				"hunters": [BattleDefs.enemy("hunter"), BattleDefs.enemy("hunter_captain"), BattleDefs.enemy("guard")],
				"bridge": [BattleDefs.enemy("hunter"), BattleDefs.enemy("hunter_captain"), BattleDefs.enemy("hunter", {"spd": 13})]}
			def = {"id": "test", "title": "Touch targets", "bg": "bridge" if c[3] == "bridge" else "road", "party": main.story.party(), "enemies": en[c[3]]}
		else:
			var act: Node = main.story.acts[c[2]]
			main.story.part = act
			def = act.callv(c[3], c[4])
		main.battle(def)
		var b: Battle = null
		for i in 60:
			await wait(0.1)
			b = main.story.current_battle()
			if b and b.enemies.size() > 0 and b.enemies[0].position != Vector2.ZERO:
				break
		await wait(2.0)
		if b == null:
			fails.append("%s: no battle" % str(c[3]))
			continue
		var foes: Array = b.enemies.filter(func(x: BattleUnit) -> bool: return x.alive)
		if foes.size() < 2:
			print("[auto] touch_targets skip %s: %d foe(s)" % [str(c[3]), foes.size()])
		for u: BattleUnit in foes:
			for where in ["body", "head"]:
				var p: Vector2 = u.center() if where == "body" else u.head() + Vector2(0, -1.0 * u.k)
				var res := {}
				var pick := func() -> void:
					res.u = await b.choose_target(foes)
				pick.call()
				await get_tree().process_frame
				for k in 2:
					b.tap(p)
					await get_tree().process_frame
					await get_tree().process_frame
				for k in 10:
					if res.has("u"):
						break
					await get_tree().process_frame
				n += 1
				if not res.has("u") or res.u != u:
					fails.append("%s: tapped %s's %s at %s, got %s" % [str(c[3]), u.uname, where, p, res.get("u").uname if res.get("u") else "nothing"])
		await shot("touch_targets_" + str(c[3]))
		b.queue_free()
		await wait(0.3)
	for f in fails:
		print("[auto] touch_targets BAD ", f)
	print("[auto] touch_targets %s: %d taps, %d wrong" % ["PASS" if fails.is_empty() else "FAIL", n, fails.size()])


func _maps_test() -> void:
	## CT_TEST=maps (godot-jrpg-style 7b2): every event and prop event on
	## every field map has a walkable floor tile beside it, in the map's main
	## walkable area, from which facing it finds it. Prints a PASS/FAIL line.
	Game.new_run()
	_preset()
	var maps := [["act1", "waystation_map", "P1", []], ["act1", "saltway_map", "S1", []], ["act1", "camp_map", "S2", []],
		["act1", "wagon_map", "S3", []], ["act2", "rookery_map", "S4", [true]], ["act2", "rookery_map", "S8", [false]],
		["act2", "kesh_map", "S5", []], ["act2", "hillcamp_map", "S6", []], ["act2", "shrine_map", "S7", []],
		["act3", "gorge_map", "S9", []], ["act3", "pass_map", "S10", []]]
	var bad := []
	var n_events := 0
	for m in maps:
		Game.run.scene = m[2]
		var act: Node = main.story.acts[m[0]]
		main.story.part = act
		var def: Dictionary = act.callv(m[1], m[3])
		var w: World = main.load_map(def, Vector2i(1, 1), 0)
		await get_tree().process_frame
		# the main walkable area: the largest connected run of open floor
		var region := {}
		var seen := {}
		for y in w.th:
			for x in w.tw:
				var t := Vector2i(x, y)
				if w.solid.has(t) or seen.has(t):
					continue
				var comp := {t: true}
				var q := [t]
				seen[t] = true
				while not q.is_empty():
					var c: Vector2i = q.pop_front()
					for dv in World.STEPS:
						var nt: Vector2i = c + dv
						if nt.x >= 0 and nt.y >= 0 and nt.x < w.tw and nt.y < w.th and not w.solid.has(nt) and not seen.has(nt):
							seen[nt] = true
							comp[nt] = true
							q.append(nt)
				if comp.size() > region.size():
					region = comp
		var ids := {}
		for t in w.events:
			ids[str((w.events[t] as Dictionary).get("id", "?"))] = true
		for id in ids:
			n_events += 1
			var start: Vector2i = region.keys()[0]
			var r := w.approach(id, start)
			if r.is_empty():
				bad.append("%s: event %s can't be faced from the walkable floor" % [def.id, id])
				continue
			w.player.position = w.tile_center(r.goal)
			w.player.face(r.face)
			var tgt = w._target_in_front()
			if not (tgt is Dictionary and str(tgt.get("id", "")) == id):
				bad.append("%s: event %s at %s facing %d isn't what OK finds" % [def.id, id, r.goal, r.face])
	for b in bad:
		print("[auto] maps BAD ", b)
	print("[auto] maps %s: %d maps, %d events, %d unreachable" % ["PASS" if bad.is_empty() else "FAIL", maps.size(), n_events, bad.size()])


func _glasses_test() -> void:
	## CT_TEST=glasses (jrpg_art_style Glasses, godot-jrpg-style v1.22.0).
	## Renders each spec with and without glasses and looks only at the
	## pixels the glasses change: no pure INK there (the glass hides the eye
	## and the frame is never INK), white glass present, the frame colour
	## present and the changed block at least 5 rows tall (a square frame,
	## not a bar over the eye). The sheet is for eyeballing.
	var moods: Array = ["", "smile", "smirk", "grin", "laugh", "sly", "sad", "cry", "worried", "shock", "scared",
		"angry", "determined", "hurt", "closed", "sleep", "omen", "hollow", "+blink", "smile+blink", "sad+open"]
	var dark := Data.spec("rook").duplicate()
	dark.skin = Color("6a4632")
	dark.id = "dark"
	var specs: Array = [Data.spec("rook").duplicate(), dark]
	var dirs := [0, 2, 1]
	var cell := Vector2i(ArtPeople.W, ArtPeople.H)
	var k := 3
	var sheet := Image.create_empty(moods.size() * cell.x * k, specs.size() * dirs.size() * cell.y * k, false, Image.FORMAT_RGBA8)
	sheet.fill(Pal.SAND if "SAND" in Pal else Color("c8b08c"))
	var bad := []
	var n := 0
	for si in specs.size():
		var plain: Dictionary = specs[si]
		var worn: Dictionary = plain.duplicate()
		worn.glasses = true
		var fr: Color = ArtPeople._frame_col(worn, plain.skin)
		for di in dirs.size():
			for mi in moods.size():
				var mood: String = moods[mi]
				var a: Image = ArtPeople.render(plain, dirs[di], 4, mood).img
				var g: Image = ArtPeople.render(worn, dirs[di], 4, mood).img
				var r0 := Rect2i()
				var inks := 0
				var whites := 0
				var frames := 0
				for y in g.get_height():
					for x in g.get_width():
						var c := g.get_pixel(x, y)
						if c.is_equal_approx(a.get_pixel(x, y)):
							continue
						r0 = Rect2i(x, y, 1, 1) if r0.size == Vector2i.ZERO else r0.expand(Vector2i(x, y)).expand(Vector2i(x + 1, y + 1))
						if c.is_equal_approx(Pal.INK):
							inks += 1
						elif absf(c.r - fr.r) + absf(c.g - fr.g) + absf(c.b - fr.b) < 0.02:
							frames += 1
				# the glass: white over both eyes in the glasses render
				for y in range(r0.position.y, r0.end.y):
					for x in range(r0.position.x, r0.end.x):
						if g.get_pixel(x, y).is_equal_approx(Pal.WHITE):
							whites += 1
				var tag := "%s dir %d mood '%s'" % [plain.id, dirs[di], mood]
				n += 1
				if dirs[di] == 1:
					if r0.size != Vector2i.ZERO:
						bad.append("%s: back view changed %s" % [tag, r0])
				elif inks > 0 or whites < 12 or frames < 20 or r0.size.y < 5:
					bad.append("%s: ink %d white %d frame %d block %s" % [tag, inks, whites, frames, r0])
				var big := g.duplicate()
				big.resize(cell.x * k, cell.y * k, Image.INTERPOLATE_NEAREST)
				sheet.blend_rect(big, Rect2i(Vector2i.ZERO, big.get_size()), Vector2i(mi * cell.x * k, (si * dirs.size() + di) * cell.y * k))
	if out != "":
		sheet.save_png(out.path_join("glasses.png"))
		# close-ups of the face: neutral, shock, blink, laugh; front and side
		var zm := ["", "shock", "+blink", "laugh"]
		var face := Rect2i(12, 12, 24, 20)
		var z := 8
		var zoom := Image.create_empty(zm.size() * 2 * face.size.x * z, specs.size() * face.size.y * z, false, Image.FORMAT_RGBA8)
		zoom.fill(Color("c8b08c"))
		for si in specs.size():
			var worn: Dictionary = (specs[si] as Dictionary).duplicate()
			worn.glasses = true
			for mi in zm.size():
				for di in 2:
					var im: Image = ArtPeople.render(worn, [0, 2][di], 4, zm[mi]).img.get_region(face)
					im.resize(face.size.x * z, face.size.y * z, Image.INTERPOLATE_NEAREST)
					zoom.blend_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i((mi * 2 + di) * face.size.x * z, si * face.size.y * z))
		zoom.save_png(out.path_join("glasses_zoom.png"))
	for b in bad:
		print("[auto] glasses BAD ", b)
	print("[auto] glasses %s: %d renders, %d bad" % ["PASS" if bad.is_empty() else "FAIL", n, bad.size()])
	get_tree().quit()


func _markers_test() -> void:
	## CT_TEST=markers (godot-jrpg-style 7b3): every story marker centres on
	## the whole thing it marks. For each s.marker() tile, on its map, the
	## expected x is worked out here from the map data (the midpoint of the
	## door run on that row or the row above, of the exit rect, of the prop
	## sprite, or the NPC standing there; else the tile centre) and compared
	## with World.marker_x and with the marker sprite show_marker places.
	Game.new_run()
	_preset()
	# [act, map func, scene, args, tile, where in the story]
	var marks := [["act1", "waystation_map", "P1", [], Vector2i(20, 8), "act1:160 road east"],
		["act1", "saltway_map", "S1", [], Vector2i(10, 6), "act1:545 listen guards"],
		["act1", "saltway_map", "S1", [], Vector2i(18, 5), "act1:566 listen ollo"],
		["act1", "saltway_map", "S1", [], Vector2i(26, 5), "act1:570 listen factor"],
		["act1", "camp_map", "S2", [], Vector2i(28, 10), "act1:770 cream wagon"],
		["act1", "camp_map", "S2", [], Vector2i(30, 9), "act1:828 cream wagon"],
		["act1", "wagon_map", "S3", [], Vector2i(6, 4), "act1:1067 the box"],
		["act2", "rookery_map", "S4", [true], Vector2i(18, 4), "act2:108 rookery"],
		["act2", "shrine_map", "S7", [], Vector2i(13, 5), "act2:1076 terrace"],
		["act3", "pass_map", "S10", [], Vector2i(11, 2), "act3:493 cliff face"]]
	var bad := []
	for m in marks:
		Game.run.scene = m[2]
		var act: Node = main.story.acts[m[0]]
		main.story.part = act
		var def: Dictionary = act.callv(m[1], m[3])
		var w: World = main.load_map(def, Vector2i(1, 1), 0)
		await get_tree().process_frame
		var t: Vector2i = m[4]
		var want := w.tile_center(t).x
		var what := "tile"
		var found := false
		for id in w.by_id:
			var a: Actor = w.by_id[id]
			if is_instance_valid(a) and a.visible and w.tile_of(a.position) == t:
				want = a.position.x
				what = "npc " + str(id)
				found = true
				break
		for front in [false, true]:
			if found:
				break
			for ps in w.prop_spans:
				var sp: Sprite2D = ps.sprite
				var area: Rect2i = ps.area
				if (area.has_point(t + Vector2i(0, -1)) if front else (ps.tile == t or area.has_point(t))):
					var tex_w := sp.texture.get_width()
					var l := sp.position.x + sp.offset.x
					want = l + tex_w * 0.5
					what = "%sprop %dpx wide at x %d..%d" % ["step in front of " if front else "", tex_w, l, l + tex_w]
					found = true
					break
		if not found:
			for y in [t.y, t.y - 1]:
				if y < 0 or (def.rows[y] as String)[t.x] != "D":
					continue
				var row: String = def.rows[y]
				var x0 := t.x
				while x0 > 0 and row[x0 - 1] == "D":
					x0 -= 1
				var x1 := t.x
				while x1 + 1 < row.length() and row[x1 + 1] == "D":
					x1 += 1
				want = (x0 + x1 + 1) * World.TILE * 0.5
				what = "door tiles %d..%d" % [x0, x1]
				found = true
				break
		if not found:
			for e in def.get("exits", []):
				var r: Rect2i = e.rect
				if r.has_point(t):
					want = (r.position.x * 2 + r.size.x) * World.TILE * 0.5
					what = "exit %s" % r
					break
		w.player.position = w.tile_center(t + Vector2i(0, 2))
		main.fade_rect.color.a = 0.0
		var got := w.marker_x(t)
		w.show_marker(t)
		var shown := w.marker.position.x
		var ok := absf(got - want) < 0.01 and absf(shown - want) < 0.01
		print("[auto] marker %s %s %s on %s at %s: x %.1f (want %.1f, tile centre %.1f)" % ["ok" if ok else "BAD", m[5], def.id, what, t, got, want, w.tile_center(t).x])
		if not ok:
			bad.append(m[5])
		w.shot(w.tile_center(t), 2.0, 0.05)
		await wait(0.8)
		shot("marker_" + str(m[5]).replace(":", "_").replace(" ", "_"))
		await wait(0.3)
	print("[auto] markers %s: %d markers, %d off-centre" % ["PASS" if bad.is_empty() else "FAIL", marks.size(), bad.size()])


func _shop_test() -> void:
	var fails := []
	Game.new_run()
	_preset()
	Game.run.scene = "S5"
	var act: Node = main.story.acts.act2
	main.story.part = act
	main.load_map(act.kesh_map(), Vector2i(5, 5), 1)
	main.fade_rect.color.a = 0.0
	main.in_story = true
	Game.run.vars["coin"] = 30
	Game.run.items.append_array(["icon", "silk"])
	await wait(0.5)
	act._s5_dosha()
	await wait(1.2)
	await shot("shop_greeting")
	# through the greeting and the Trade choice by OK
	for i in 30:
		if _shop_window() != null:
			break
		await tap("accept", 0.35)
	var w := _shop_window()
	if w == null:
		print("[auto] shop FAIL: the window never opened")
		return
	await wait(0.4)
	await shot("shop_buy")
	if not w.is_in_group("tap_targets"):
		fails.append("window isn't a tap target")
	var salve0 := Game.supply("salve")
	await tap("accept")  # salve, 15
	await shot("shop_bought")
	await tap("accept")  # salve again: 0 left
	if Game.v("coin") != 0 or Game.supply("salve") != salve0 + 2:
		fails.append("keys: two salves should leave 0 coin, got %d coin, %d salves" % [Game.v("coin"), Game.supply("salve")])
	await tap("accept")  # can't afford
	await shot("shop_unaffordable")
	if Game.v("coin") != 0:
		fails.append("bought with no coin")
	await tap("right")
	await shot("shop_sell")
	await tap("accept")  # the icon (8)
	await tap("accept")  # the silk (50)
	if Game.v("coin") != 58 or Game.has_item("icon") or Game.has_item("silk"):
		fails.append("keys: selling icon+silk should give 58 coin, got %d, items %s" % [Game.v("coin"), Game.run.items])
	await shot("shop_sold_all")
	# by touch: wake the controls, tap the Buy tab, tonic (row 2) twice
	_finger(_to_window(Vector2(40, 120)), true)
	await wait(0.1)
	_finger(_to_window(Vector2(40, 120)), false)
	await wait(0.4)
	await _tap_game(Vector2(66, 10))
	if w.cat != 0:
		fails.append("tapping the Buy tab didn't switch")
	var tonic0 := Game.supply("tonic")
	var row2 := Vector2(40, 22 + 4 + 4 + 2 * 14 + 7)
	await _tap_game(row2)
	await shot("shop_touch_picked")
	if Game.supply("tonic") != tonic0:
		fails.append("first tap on a row bought it")
	await _tap_game(row2)
	await wait(0.2)
	if Game.supply("tonic") != tonic0 + 1 or Game.v("coin") != 48:
		fails.append("second tap didn't buy the tonic (%d tonic, %d coin)" % [Game.supply("tonic"), Game.v("coin")])
	await shot("shop_touch_bought")
	await _tap_game(Vector2(294, 172))  # Leave
	await wait(0.5)
	if _shop_window() != null:
		fails.append("Leave didn't close the window")
	await wait(0.5)
	await shot("shop_after")
	if not Game.run.get("choices", []).any(func(c) -> bool: return str(c.get("text", "")) == "Sold Pilgrim's Icon to Dosha."):
		fails.append("sale not recorded in the route choices")
	# X closes it too
	var w2 := ShopWindow.new([["bread", 4]], "dosha")
	main.cine_layer.add_child(w2)
	var closed := [false]
	var runner := func() -> void:
		await w2.run()
		closed[0] = true
	runner.call()
	await wait(0.2)
	await tap("cancel")
	if not closed[0] or w2.is_in_group("tap_targets"):
		fails.append("X didn't close the window (or it stayed a tap target)")
	w2.queue_free()
	print("[auto] shop: coin %d, supplies %s" % [Game.v("coin"), Game.run.supplies])
	if fails.is_empty():
		print("[auto] shop PASS")
	for f in fails:
		print("[auto] shop FAIL: ", f)


func _touch_test() -> void:
	var sh: Shell = Game.shell
	Game.new_run()
	_preset()
	Game.run.scene = "S5"
	var act: Node = main.story.acts.act2
	main.story.part = act
	main.load_map(act.kesh_map(), Vector2i(10, 9), 0)
	main.fade_rect.color.a = 0.0
	main.in_story = true
	await wait(0.4)
	# a thumb on the stick turns touch on; let go and the stick is gone
	_finger(_to_window(Vector2(40, 120)), true)
	await wait(0.2)
	_finger(_to_window(Vector2(40, 120)), false)
	await wait(0.8)
	print("[auto] touch on: ", Game.touch_active, " controls: ", sh.touch.controls.map(func(c): return c.id))
	await shot("touch_field")
	# the watchdog: a leaked lock while roaming frees Rook after a few seconds
	var w: World = main.world
	main.story.roaming = true
	w.hold("event")
	await wait(World.STUCK_LIMIT + 0.6)
	print("[auto] leaked lock after %.0fs: %s (busy=%s)" % [World.STUCK_LIMIT + 0.6, w.locks.keys(), w.busy])
	w.hold("menu")
	await wait(World.STUCK_LIMIT + 0.6)
	print("[auto] menu lock (explained) kept: ", w.locks.keys())
	w.release("menu")
	main.story.roaming = false
	# drag scrolling
	var ss := SettingsScreen.new()
	main.cine_layer.add_child(ss)
	await wait(0.4)
	var sel0 := ss.sel
	await _swipe(Vector2(150, 140), Vector2(150, 50))
	print("[auto] settings: dragged up -> scroll %.0f of %.0f, sel %d -> %d" % [ss.scroll, ss._max_scroll(), sel0, ss.sel])
	await shot("touch_settings_scrolled")
	await _swipe(Vector2(150, 50), Vector2(150, 160))
	print("[auto] settings: dragged back -> scroll %.0f" % ss.scroll)
	ss.queue_free()
	var acs := AchievementsScreen.new()
	main.cine_layer.add_child(acs)
	await wait(0.4)
	await _swipe(Vector2(150, 130), Vector2(150, 50))
	await wait(0.6)
	print("[auto] achievements: dragged up -> scroll %.0f" % acs.scroll)
	await shot("touch_achievements_scrolled")
	acs.queue_free()
	# items: a tap on a row still picks it
	Game.run.items = ["ledger", "map", "poster", "letter"]
	var iw := ItemsWindow.new()
	main.cine_layer.add_child(iw)
	iw.cat = 2
	iw._fill()
	await wait(0.3)
	var row := ItemsWindow.LIST.position + Vector2(30, 4 + 2 * ItemsWindow.ROW_H + 6)
	_finger(_to_window(row), true)
	await get_tree().process_frame
	_finger(_to_window(row), false)
	await wait(0.3)
	print("[auto] items: tapped row 3 -> index ", iw.index)
	await _swipe(row, row + Vector2(0, -40))
	print("[auto] items: short list ignores a drag -> top ", iw.top, " index ", iw.index)
	iw.queue_free()
	# a tap-the-screen minigame: the title card, and a touch on the black bar
	main.clear_world()
	main.in_story = false
	main.minigame("lockpick")
	await wait(0.8)   # (test runs skip the card after 0.6s of the game)
	await shot("touch_lockpick_card")
	print("[auto] lockpick layout: ", sh.touch.layout, " controls: ", sh.touch.controls.map(func(c): return c.id))
	var bar := Vector2(sh.game_rect.position.x * 0.5, sh.game_rect.get_center().y)
	_finger(bar, true)
	await get_tree().process_frame
	_finger(bar, false)
	await wait(4.0)
	print("[auto] playing: ", Game.touch_running)
	_finger(bar, true, 1)
	await get_tree().process_frame
	await get_tree().process_frame
	print("[auto] touch on the side bar holds OK: ", Input.is_action_pressed("accept"))
	await shot("touch_lockpick_play")
	_finger(bar, false, 1)
	await wait(0.3)
	await wait(6.0)
	# the loot grab: stick on the left, a tap anywhere else grabs
	var done := [false]
	var run_loot := func():
		await main.minigame("loot", {"time": 30.0})
		done[0] = true
	run_loot.call()
	await wait(3.0)
	var lg: Array = main.cine_layer.find_children("*", "MgLoot", true, false)
	if lg.is_empty():
		print("[auto] loot: no game found")
		return
	var right := _to_window(Vector2(250, 90))
	_finger(right, true)
	await get_tree().process_frame
	_finger(right, false)
	await wait(0.3)
	print("[auto] loot: tapped the picture -> taken ", lg[0].taken)
	await shot("touch_loot")

