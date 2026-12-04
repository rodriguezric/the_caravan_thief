class_name TitleScreen
extends Control
## Title: the Saltway at dusk, a caravan crossing the horizon. The letters
## surface one by one over a low hum. Now and then Rook walks along the road
## below with the crow circling him. Continue and Load Game (when there's a
## save), New Game, Endings, Achievements, Records, Settings, Quit. New Game
## and Load Game open the save-slot list.

var t := 0.0
var bg: TextureRect
var drawer: Node2D
var letters: Array = []
var menu: Menu
var walker: Sprite2D
var walk_x := -60.0
## The caravan drives slowly along the horizon and wraps round off-screen.
var caravan: Sprite2D
var caravan_x := 18.0
const CARAVAN_SPEED := 3.0
var save_line: Label


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	bg = TextureRect.new()
	bg.texture = Art.cine("title", 0)
	add_child(bg)
	caravan = Sprite2D.new()
	caravan.centered = false
	caravan.texture = Art.cine("title_caravan")
	caravan.position = Vector2(caravan_x, 100)
	add_child(caravan)
	drawer = Node2D.new()
	drawer.draw.connect(_draw_fx)
	add_child(drawer)
	walker = Sprite2D.new()
	walker.centered = false
	walker.offset = -ArtPeople.FOOT
	add_child(walker)
	var word := "THE CARAVAN THIEF"
	var x := 160.0 - Art.text_width(word, 2) / 2.0 - 16
	for i in word.length():
		var l := Art.shadow_label(word[i], Pal.CANDLE.lerp(Pal.LEMON, 0.35), 2)
		l.position = Vector2(x, 20)
		l.modulate.a = 0.0
		add_child(l)
		letters.append(l)
		x += Art.text_width(word[i], 2) + (2 if word[i] != " " else 0)
	var sub := Art.shadow_label("~  SWORD STORIES  ~", Pal.OMEN.lerp(Pal.WHITE, 0.4))
	sub.position = Vector2(160 - Art.text_width(sub.text) / 2.0, 6)
	sub.modulate.a = 0.0
	sub.name = "sub"
	add_child(sub)
	var v := Art.label("v" + str(ProjectSettings.get_setting("application/config/version", "0.0.0")), Pal.TEXT_DIM)
	v.position = Vector2(6, 168)
	add_child(v)
	if Fullscreen.available():
		var fs := Fullscreen.CornerButton.new()
		fs.position = Vector2(305, 4)
		add_child(fs)


func _process(delta: float) -> void:
	t += delta
	bg.texture = Art.cine("title", int(t * 2.0) % 4)
	caravan_x += delta * CARAVAN_SPEED
	if caravan_x > 320.0:
		caravan_x = -140.0
	caravan.position = Vector2(roundf(caravan_x), 100)
	# Rook walks the road now and then, the crow wheeling above him
	walk_x += delta * 30.0
	if walk_x > 700.0:
		walk_x = -60.0
	walker.position = Vector2(walk_x, 150)
	walker.texture = Art.person(Data.spec("rook_sword"), 2, int(t * 8.0) % 4, "", "walk")
	drawer.queue_redraw()


func _draw_fx() -> void:
	# the crow circling over Rook
	if walk_x > -40 and walk_x < 360:
		var cp := Vector2(walk_x + cos(t * 1.4) * 22.0, 104 + sin(t * 2.8) * 5.0)
		var up := fmod(t, 0.3) < 0.15
		drawer.draw_rect(Rect2(cp.round(), Vector2(3, 1)), Pal.INK)
		drawer.draw_rect(Rect2(cp.round() + Vector2(-2, -1 if up else 1), Vector2(2, 1)), Pal.INK)
		drawer.draw_rect(Rect2(cp.round() + Vector2(3, -1 if up else 1), Vector2(2, 1)), Pal.INK)
	# dust drifting across the road
	for i in 16:
		var p := Vector2(fmod(Pal.hash2(i, 3) * 320 + t * (8.0 + Pal.hash2(i, 4) * 10.0), 330.0) - 5, 130 + Pal.hash2(i, 5) * 45)
		drawer.draw_rect(Rect2(p.round(), Vector2.ONE), Color(Pal.SAND, 0.4))


func run() -> String:
	# The title surfaces slowly, letter by letter, over a low hum.
	Sfx.play("hum", 1.0, -4.0)
	var step := 0.0 if Access.reduced_motion() else 0.09
	for i in letters.size():
		var l: Label = letters[i]
		var tw := create_tween()
		tw.tween_interval(step * i)
		tw.tween_property(l, "modulate:a", 1.0, 0.7 if step > 0.0 else 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await get_tree().create_timer(step * letters.size() + 0.4).timeout
	var sub: Label = get_node("sub")
	create_tween().tween_property(sub, "modulate:a", 1.0, 0.6)
	var keys := []
	var opts := []
	if Game.has_save():
		keys.append_array(["continue", "load"])
		opts.append_array(["Continue", "Load Game"])
	keys.append_array(["new", "endings", "achievements", "records", "settings", "quit"])
	opts.append_array(["New Game", "Endings", "Achievements", "Records", "Settings", "Quit"])
	menu = Menu.make(self, opts, Vector2(118, 186), Vector2(84, opts.size() * 10 + 7))
	menu.cancellable = false
	menu.index = 0
	menu.set_entries(opts)
	var mt := create_tween()
	mt.tween_property(menu, "position:y", 48.0, 0.35 if step > 0.0 else 0.01).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await mt.finished
	save_line = Art.shadow_label("", Pal.TEXT_DIM)
	add_child(save_line)
	menu.moved.connect(func(i: int) -> void:
		save_line.text = Game.save_summary() if keys[i] == "continue" else ""
		save_line.position = Vector2(160 - Art.text_width(save_line.text) / 2.0, menu.position.y + menu.size.y + 3))
	menu.moved.emit(menu.index)
	var kl := Art.label("", Pal.TEXT_DIM)
	kl.position.y = 168
	Prompts.watch(kl, "{updown} move   {accept} ok   {cancel} back", "Tap a choice", NAN, 314)
	add_child(kl)
	while true:
		var r := await menu.ask()
		if r < 0:
			continue
		match keys[r]:
			"continue":
				Game.slot = Game.latest_slot()
			"load":
				var i := await pick_slot("Load which journey?", false)
				if i < 0:
					continue
				Game.slot = i
				return "continue"
			"new":
				if Game.has_save():
					var i := await pick_slot("Start the new journey in which slot?", true)
					if i < 0:
						continue
					if Game.has_slot(i):
						var c: int = await Game.main.dialog.ask("Start over in slot %d? The journey saved there will be overwritten when you reach the first scene." % (i + 1), ["Keep my journey", "Start over"])
						if c != 1:
							continue
					Game.slot = i
				else:
					Game.slot = 0
		return keys[r]
	return "quit"


func pick_slot(heading: String, for_new: bool) -> int:
	## The save-slot list. Returns the slot, or -1 when backed out of. Empty
	## slots can be picked only for a new journey.
	var box := Control.new()
	add_child(box)
	var shade := ColorRect.new()
	shade.color = Color(Pal.INK, 0.55)
	shade.size = Vector2(320, 180)
	box.add_child(shade)
	var head := Art.shadow_label(heading, Pal.CANDLE)
	head.position = Vector2(160 - Art.text_width(heading) / 2.0, 44)
	box.add_child(head)
	var infos := []
	var opts := []
	for i in Game.SLOTS:
		var info := Game.slot_info(i)
		infos.append(info)
		if info.is_empty():
			opts.append({"text": "%d  - empty -" % (i + 1), "enabled": for_new})
		else:
			opts.append({"text": "%d  %s" % [i + 1, info.title], "right": Game.clock(info.time)})
	var m := Menu.make(box, opts, Vector2(70, 56), Vector2(180, Game.SLOTS * 10 + 7))
	m.index = maxi(0, Game.latest_slot()) if not for_new else maxi(0, Game.first_free_slot())
	m.set_entries(opts)
	var detail := Art.shadow_label("", Pal.TEXT_DIM)
	box.add_child(detail)
	m.moved.connect(func(i: int) -> void:
		var info: Dictionary = infos[i]
		detail.text = "A new journey starts here" if info.is_empty() else "%s - %s - saved %s" % [info.act.split(":")[0], info.place, Game.date(info.saved)]
		detail.position = Vector2(160 - Art.text_width(detail.text) / 2.0, m.position.y + m.size.y + 3))
	m.moved.emit(m.index)
	if Build.saves_note() != "":
		var where := Art.shadow_label(Build.saves_note(), Pal.TEXT_DIM)
		where.position = Vector2(160 - Art.text_width(where.text) / 2.0, m.position.y + m.size.y + 15)
		box.add_child(where)
	# the title's own menu (absent when the list is opened on its own, as the
	# touch_screens test does) steps aside while the slots are up
	for n in [menu, save_line]:
		if n:
			n.visible = false
	var r := await m.ask()
	box.queue_free()
	for n in [menu, save_line]:
		if is_instance_valid(n):
			n.visible = true
	return r
