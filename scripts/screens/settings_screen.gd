class_name SettingsScreen
extends Control
## Settings: Audio (master, music, effects, voices), Accessibility and pacing
## (reduced motion, screen shake, text speed, battle speed), Controls (the
## bindings, read-only, shown for the keys, pad or touch in use) and Data (reset settings, clear progress, clear
## everything; each names its scope and asks first).
## Changes apply immediately; destructive rows are never the default focus.

var rows: Array = []
var sel := 0
var t := 0.0
var labels: Array = []
var values: Array = []
var bars: Array = []
var cursor: TextureRect
var note: Label
var panel: NinePatchRect
var confirm_open := false
## How far the rows have scrolled, in pixels (keys follow the selection,
## touch drags it freely).
var scroll := 0.0
const VIEW_H := 128.0
## "main", or a page opened from it: "display" (desktop), "controls",
## "access".
var page := "main"
## Controls page: the action waiting for a new key or button, and the
## seconds left before it gives up.
var capturing := ""
## Accessibility page: the selected row's help line.
var help_l: Label
var capture_left := 0.0
const CAPTURE_SECS := 5.0


static func page_rows(p: String) -> Array:
	## The rows of each page. The platform decides what the main page offers:
	## a Display page on desktop, a Fullscreen row on web, no Controls page on
	## a phone with no pad.
	match p:
		"display":
			return [
				{"kind": "header", "text": "DISPLAY"},
				{"kind": "fn", "key": "mode", "text": "Display mode"},
				{"kind": "fn", "key": "window", "text": "Window size"},
				{"kind": "fn", "key": "scaling", "text": "Scaling"},
				{"kind": "fn", "key": "borders", "text": "Borders"},
				{"kind": "fn", "key": "vsync", "text": "VSync"},
				{"kind": "fn", "key": "fps", "text": "Frame cap"},
				{"kind": "fn", "key": "unfocused", "text": "When in background"},
			]
		"controls":
			# each action's first key and first pad button can be rebound;
			# the alternates (WASD, Enter, Space...) and the stick stay
			var out: Array = [{"kind": "header", "text": "CONTROLS"}]
			for a in Controls.ACTIONS:
				out.append({"kind": "bind", "key": a, "text": Controls.NAMES[a]})
			out.append({"kind": "action", "key": "reset_controls", "text": "Reset controls to defaults"})
			out.append({"kind": "header", "text": "TOUCH"})
			out.append({"kind": "info", "text": "Move, run", "value": "Stick on the left, far to run"})
			out.append({"kind": "info", "text": "OK, back", "value": "Tap the picture, B top right"})
			return out
		"access":
			return [
				{"kind": "header", "text": "ACCESSIBILITY"},
				{"kind": "toggle", "key": "reduced_motion", "text": "Reduced motion", "help": "No slides, bobs, camera punches or pops."},
				{"kind": "choice", "key": "shake", "text": "Screen shake", "opts": Access.SHAKES, "help": "How hard the screen shakes on hits and impacts."},
				{"kind": "choice", "key": "flashes", "text": "Flashes", "opts": Access.FLASHES, "help": "Reduced: dimmer flashes, no jittering meters."},
				{"kind": "toggle", "key": "run_toggle", "text": "Toggle run", "help": "On: press Run once to run, again to walk."},
				{"kind": "toggle", "key": "auto_advance", "text": "Auto-advance text", "help": "Text moves on by itself. Choices still wait."},
				{"kind": "toggle", "key": "colour_assist", "text": "Colour assist", "help": "Danger shows orange on blue, not red on yellow."},
				{"kind": "toggle", "key": "assist", "text": "Assist mode", "help": "Half damage, slower minigames. No skill medals."},
				{"kind": "choice", "key": "text_speed", "text": "Text speed", "opts": ["Slow", "Normal", "Fast"], "help": "How fast dialog types out."},
				{"kind": "choice", "key": "battle_speed", "text": "Battle speed", "opts": ["Normal", "Fast"], "help": "How fast battle animations play."},
			]
	var more: Array = []
	if Display.available():
		more.append({"kind": "page", "key": "display", "text": "Display..."})
	elif Fullscreen.available():
		more.append({"kind": "toggle", "key": "fullscreen", "text": "Fullscreen"})
	if not Build.is_mobile() or not Input.get_connected_joypads().is_empty():
		more.append({"kind": "page", "key": "controls", "text": "Controls..."})
	more.append({"kind": "page", "key": "access", "text": "Accessibility..."})
	return [
		{"kind": "header", "text": "AUDIO"},
		{"kind": "slider", "key": "master", "text": "Master volume"},
		{"kind": "slider", "key": "music", "text": "Music"},
		{"kind": "slider", "key": "sfx", "text": "Sound effects"},
		{"kind": "slider", "key": "voice", "text": "Voices (text blips)"},
		{"kind": "header", "text": "GAME"},
	] + more + [
		{"kind": "header", "text": "STORED DATA"},
	] + ([{"kind": "info", "text": Build.saves_note(), "value": ""}] if Build.saves_note() != "" else []) + [
		{"kind": "action", "key": "reset_settings", "text": "Reset settings to defaults"},
		{"kind": "action", "key": "clear_progress", "text": "Clear progress", "danger": true},
		{"kind": "action", "key": "clear_all", "text": "Clear all stored data", "danger": true},
	]


static func bind_text(action: String) -> String:
	## The action's first key and first pad button, as glyphs, in columns.
	var t := Controls.table()
	var key := "-"
	if not (t[action].keys as Array).is_empty():
		var e := InputEventKey.new()
		e.physical_keycode = t[action].keys[0]
		key = Prompts.key_glyph(e)
	var pad := "-" if (t[action].pads as Array).is_empty() else Prompts.pad_glyph(t[action].pads[0])
	return key + " ".repeat(maxi(1, int((40 - Art.text_width(key)) / Art.text_width(" ")))) + pad


static func fn_value(key: String) -> String:
	## Display page values, read from the real window where there is one.
	match key:
		"mode":
			return Display.MODES[Display.mode_index()]
		"window":
			var k := mini(int(Game.settings.window_scale), Display.max_scale())
			return "%dx  %dx%d" % [k, 320 * k, 180 * k]
		"scaling":
			return Display.SCALINGS[int(Game.settings.scaling)]
		"borders":
			return Display.BORDERS[int(Game.settings.borders)]
		"vsync":
			return "On" if bool(Game.settings.vsync) else "Off"
		"fps":
			var cap: int = Display.FPS_CAPS[int(Game.settings.fps_cap)]
			return "Off" if cap == 0 else str(cap)
		"unfocused":
			return Display.UNFOCUSED[int(Game.settings.unfocused)]
	return ""


static func fn_step(key: String, d: int, wrap: bool) -> void:
	## Change a Display row by d (Left/Right stop at the ends; OK wraps).
	var step := func(v: int, n: int) -> int:
		return posmod(v + d, n) if wrap else clampi(v + d, 0, n - 1)
	match key:
		"mode":
			Display.set_mode_index(step.call(Display.mode_index(), Display.MODES.size()))
		"window":
			var top := Display.max_scale()
			var k := mini(int(Game.settings.window_scale), top)
			Game.settings.window_scale = (2 + posmod(k - 2 + d, top - 1)) if wrap else clampi(k + d, 2, top)
			Display.apply_window_size()
		"scaling":
			Game.settings.scaling = step.call(int(Game.settings.scaling), Display.SCALINGS.size())
			Display.relayout()
		"borders":
			Game.settings.borders = step.call(int(Game.settings.borders), Display.BORDERS.size())
			Display.relayout()
		"vsync":
			Game.settings.vsync = not bool(Game.settings.vsync)
			Display.apply_vsync()
		"fps":
			Game.settings.fps_cap = step.call(int(Game.settings.fps_cap), Display.FPS_CAPS.size())
			Display.apply_fps()
		"unfocused":
			Game.settings.unfocused = step.call(int(Game.settings.unfocused), Display.UNFOCUSED.size())
	Game.save_settings()


func _init(p_page: String = "main") -> void:
	page = p_page
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := TextureRect.new()
	bg.texture = Art.cine("rookery", 0)
	bg.modulate = Color(0.55, 0.55, 0.65)
	add_child(bg)
	var title: String = {"main": "SETTINGS", "display": "SETTINGS: DISPLAY", "controls": "SETTINGS: CONTROLS", "access": "SETTINGS: ACCESSIBILITY"}[page]
	var head := Art.make_box("bar_box")
	head.position = Vector2(6, 4)
	head.size = Vector2(Art.text_width(title) + 16, 16)
	add_child(head)
	var hl := Art.label(title, Pal.LEMON)
	hl.position = Vector2(7, 3)
	head.add_child(hl)
	rows = page_rows(page)
	panel = Art.make_box("box")
	panel.position = Vector2(6, 24)
	# the Accessibility page keeps a line under the list for the row's help
	panel.size = Vector2(308, 136 if page != "access" else 124)
	panel.clip_contents = true
	add_child(panel)
	for i in rows.size():
		var r: Dictionary = rows[i]
		var l := Art.label(r.text, Pal.CANDLE if r.kind == "header" else (Pal.BLOOD.lerp(Pal.WHITE, 0.3) if r.get("danger", false) else Pal.TEXT))
		l.position = Vector2(14 if r.kind != "header" else 6, 0)
		panel.add_child(l)
		labels.append(l)
		var v := Art.label("", Pal.TEXT_DIM if r.kind == "info" else Pal.LEMON)
		panel.add_child(v)
		values.append(v)
		var bar: ColorRect = null
		if r.kind == "slider":
			var back := ColorRect.new()
			back.color = Pal.INK
			back.size = Vector2(102, 5)
			panel.add_child(back)
			bar = ColorRect.new()
			bar.color = Pal.CANDLE
			bar.size = Vector2(0, 3)
			bar.position = Vector2(1, 1)
			back.add_child(bar)
			bars.append(back)
		else:
			bars.append(null)
	cursor = TextureRect.new()
	cursor.texture = Art.ui("cursor")
	panel.add_child(cursor)
	note = Art.label("", Pal.TEXT_DIM)
	note.position = Vector2(6, 166)
	help_l = Art.label("", Pal.CREAM)
	help_l.position = Vector2(8, 151)
	add_child(help_l)
	_set_note()
	add_child(note)
	sel = 1
	_follow_sel()
	_refresh()
	add_to_group("tap_targets")


func _row_y(i: int) -> float:
	return 4 + i * 10 - roundf(scroll)


func _max_scroll() -> float:
	return maxf(0.0, rows.size() * 10 + 4 - VIEW_H)


func _follow_sel() -> void:
	## Keys: scroll so the selection sits about mid-panel, as far as rows allow.
	scroll = clampf((sel - 6) * 10.0, 0.0, _max_scroll())


func scroll_by(dy: float) -> void:
	## Touch drag: slide the rows with the finger.
	if confirm_open:
		return
	scroll = clampf(scroll + dy, 0.0, _max_scroll())
	_refresh()


func _refresh() -> void:
	for i in rows.size():
		var r: Dictionary = rows[i]
		var y := _row_y(i)
		var l: Label = labels[i]
		l.position.y = y
		l.visible = y > -10 and y < VIEW_H + 4
		var v: Label = values[i]
		v.position = Vector2(180, y)
		v.visible = l.visible
		match r.kind:
			"slider":
				var val: float = Game.settings[r.key]
				v.text = "%d%%" % int(round(val * 100))
				v.position.x = 286
				var back: ColorRect = bars[i]
				back.position = Vector2(180, y + 3)
				back.visible = l.visible
				(back.get_child(0) as ColorRect).size.x = 100.0 * val
			"toggle":
				var on: bool = Fullscreen.shown_on() if r.key == "fullscreen" else Game.settings[r.key]
				v.text = "On" if on else "Off"
			"choice":
				v.text = "< %s >" % r.opts[int(Game.settings[r.key])]
			"info":
				v.text = Prompts.text(r.value, r.get("touch", ""))
			"fn":
				v.text = fn_value(r.key)
			"bind":
				v.text = bind_text(r.key)
				v.position.x = 140
			_:
				v.text = ""
	cursor.position = Vector2(4 - (1 if fmod(t, 0.5) < 0.25 else 0), _row_y(sel))
	cursor.visible = (labels[sel] as Label).visible
	help_l.text = str(rows[sel].get("help", ""))


func tap(p: Vector2) -> bool:
	## Tap a row to select it; tap again to toggle or act. Tap along a volume
	## bar to set it directly; tap a choice's value to step through it.
	if confirm_open:
		return false
	var local := p - panel.position
	if not Rect2(Vector2.ZERO, panel.size).has_point(local):
		return false
	for i in rows.size():
		if not _selectable(i) or not Rect2(0, _row_y(i) - 1, panel.size.x, 10).has_point(local):
			continue
		var r: Dictionary = rows[i]
		var changed := false
		if r.kind == "slider" and local.x >= 176:
			Game.settings[r.key] = clampf(snappedf((local.x - 181.0) / 100.0, 0.1), 0.0, 1.0)
			Game.apply_settings()
			changed = true
		elif r.kind == "choice" and local.x >= 176:
			Game.settings[r.key] = (int(Game.settings[r.key]) + 1) % r.opts.size()
			changed = true
		elif i == sel:
			TouchControls.confirm()
		sel = i
		Sfx.play("blip")
		if changed:
			Game.save_settings()
		_refresh()
		return true
	return true


func _process(delta: float) -> void:
	t += delta
	# F11, Alt+Enter or the browser can change fullscreen while this is open
	if Engine.get_process_frames() % 15 == 0:
		_refresh()
	cursor.position.x = 4 - (1 if fmod(t, 0.5) < 0.25 else 0)


func _next_row(from: int, d: int, held: bool) -> int:
	## The next selectable row that way; wraps unless the direction is held.
	var i := from
	while true:
		i += d
		if i < 0 or i >= rows.size():
			if held:
				return from
			i = posmod(i, rows.size())
		if _selectable(i):
			return i
	return from


func _capture(action: String) -> void:
	## Wait for a key or pad button (or give up after CAPTURE_SECS), then for
	## it to be released, so the press doesn't also act on the list. F11 and
	## Alt combinations (fullscreen) are refused; a key already used by
	## another action swaps with this one's old key (Controls.rebind).
	confirm_open = true
	capturing = action
	capture_left = CAPTURE_SECS
	Sfx.play("confirm")
	Prompts.raw_press.connect(_on_raw_press)
	while capturing != "" and capture_left > 0.0:
		note.text = "Press a key or button for %s  (%d)" % [Controls.NAMES[action], ceili(capture_left)]
		await get_tree().process_frame
		capture_left -= get_process_delta_time()
	Prompts.raw_press.disconnect(_on_raw_press)
	capturing = ""
	for i in 120:
		if not Input.is_anything_pressed():
			break
		await get_tree().process_frame
	await get_tree().process_frame
	_set_note()
	_refresh()
	confirm_open = false


func _on_raw_press(e: InputEvent) -> void:
	if capturing == "":
		return
	if e is InputEventKey:
		var code: int = e.physical_keycode
		# F11 and Alt+Enter are fullscreen; keys with no physical code can't
		# be saved reliably
		if code == KEY_NONE or code == KEY_F11 or e.alt_pressed or code == KEY_ALT:
			Sfx.play("miss")
			return
		Controls.rebind(capturing, "keys", code)
	elif e is InputEventJoypadButton:
		Controls.rebind(capturing, "pads", e.button_index)
	else:
		return
	capturing = ""
	Sfx.play("score", 1.2, -6.0)


func _set_note() -> void:
	Prompts.watch(note, "{accept} rebind   {cancel} back" if page == "controls" else "{leftright} change   {cancel} back",
		"Tap a row, then tap it again to rebind it" if page == "controls" else "Tap a row, then tap it again to change it")


func _open_page(key: String) -> void:
	## A sub-page on top of this one; Back returns here.
	confirm_open = true
	var sub := SettingsScreen.new(key)
	add_child(sub)
	await sub.run()
	sub.queue_free()
	await get_tree().process_frame
	confirm_open = false


func _flip(key: String) -> void:
	if key == "fullscreen":
		Fullscreen.toggle()
	else:
		Game.settings[key] = not Game.settings[key]
	if key == "run_toggle":
		# start walking whichever way it went
		Access.running_on = false


func _selectable(i: int) -> bool:
	return rows[i].kind in ["slider", "toggle", "choice", "action", "fn", "page", "bind"]


func run() -> void:
	await get_tree().process_frame
	while true:
		await get_tree().process_frame
		if confirm_open:
			continue
		if Input.is_action_just_pressed("cancel"):
			Sfx.play("cancel")
			Game.save_settings()
			return
		var old := sel
		# held directions repeat (Nav); a repeat stops at the last row, a
		# fresh press wraps round
		if Nav.pressed("down"):
			sel = _next_row(sel, 1, Nav.is_repeat("down"))
		elif Nav.pressed("up"):
			sel = _next_row(sel, -1, Nav.is_repeat("up"))
		var r: Dictionary = rows[sel]
		var dx := int(Nav.pressed("right")) - int(Nav.pressed("left"))
		# toggles and choices step once per press; sliders slide while held
		if dx != 0 and r.kind != "slider" and (Nav.is_repeat("right") or Nav.is_repeat("left")):
			dx = 0
		if dx != 0:
			match r.kind:
				"slider":
					Game.settings[r.key] = clampf(snappedf(float(Game.settings[r.key]) + dx * 0.1, 0.1), 0.0, 1.0)
					Game.apply_settings()
					# preview on the bus that changed
					if r.key == "voice":
						Sfx.voice("rook", 1)
					else:
						Sfx.play("blip")
				"toggle":
					_flip(r.key)
					Sfx.play("blip")
				"choice":
					Game.settings[r.key] = clampi(int(Game.settings[r.key]) + dx, 0, r.opts.size() - 1)
					Sfx.play("blip")
				"fn":
					fn_step(r.key, dx, false)
					Sfx.play("blip")
			_refresh()
		elif Input.is_action_just_pressed("accept"):
			match r.kind:
				"toggle":
					_flip(r.key)
					Sfx.play("confirm")
				"action":
					if r.key == "reset_controls":
						Controls.reset()
						Sfx.play("confirm")
					else:
						await _do_action(r.key)
				"bind":
					await _capture(r.key)
				"fn":
					fn_step(r.key, 1, true)
					Sfx.play("confirm")
				"page":
					Sfx.play("confirm")
					await _open_page(r.key)
			_refresh()
		if old != sel:
			Sfx.play("blip")
			_follow_sel()
			_refresh()


func _do_action(key: String) -> void:
	confirm_open = true
	var d: DialogBox = Game.main.dialog
	var q := ""
	match key:
		"reset_settings":
			q = "Reset volume, display and accessibility settings to their defaults? Your progress and key bindings are not touched."
		"clear_progress":
			q = "Clear progress? This deletes every saved journey, every ending, legacy record, record and achievement. Settings stay."
			if Build.is_web():
				q += " (Clearing this site's data in the browser deletes them too.)"
		"clear_all":
			q = "Clear ALL stored data? Progress, achievements, records AND settings will be deleted."
	var c: int = await d.ask(q, ["No, keep it", "Yes, delete"], "", {"box": "red_box" if key != "reset_settings" else "box"})
	if c == 1:
		match key:
			"reset_settings":
				Game.reset_settings()
			"clear_progress":
				Game.clear_progress()
			"clear_all":
				Game.clear_all()
		Sfx.play("confirm")
		await d.say(["Done."], "", {})
	else:
		Sfx.play("cancel")
	confirm_open = false
