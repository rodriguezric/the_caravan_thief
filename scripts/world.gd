class_name World
extends Node2D
## The field: generated ground, y-sorted props and characters, tile collision,
## talking, examining, step triggers and exits. Guards can patrol with lantern
## cones: step into the light with a clear line of sight and they see you
## (handler.spotted). Story scripts drive cutscenes through the helpers at the
## bottom (actor lookup, camera pans, tint, markers).

const TILE := 16
const SPEED := 62.0

var def: Dictionary
var rows: Array
var tw := 0
var th := 0
var solid := {}
var events := {}
var ents: Node2D
var decals: Node2D
var lights: Node2D
var player: Actor
var npcs: Array = []
var by_id := {}
var props := {}
## Every placed prop's {tile, area, sprite}, for marker_x (godot-jrpg-style 7b3).
var prop_spans := []
var cam: Camera2D
## Who is keeping the player still, by reason ("event", "story", "fade",
## "menu", "battle", "minigame", "autoplay"). Each owner holds and releases
## only its own reason, so overlapping owners can't undo each other.
var locks := {}
var busy: bool:
	get:
		return not locks.is_empty()
var _event_end_frame := -10
## How long the player has been locked while nothing on screen explains it.
var _stuck_t := 0.0
## Locks owned by code that always awaits its own release (never leaked).
const SCOPED_LOCKS := ["fade", "menu", "battle", "minigame"]
## A lock with no visible reason this long, while the story says the player
## should be roaming, is a leak: the watchdog frees the player.
const STUCK_LIMIT := 4.0
var animated: Array = []
var hud: CanvasLayer
var tint: CanvasModulate
var handler: Object
var cam_follow := true
var cam_focus := Vector2.ZERO
var marker: Sprite2D
var fired := {}
var step_t := 0.0
var cam_bias := 0.0
var cam_shot := false
var water: Sprite2D
var water_frame := -1
var hint: Sprite2D
## Stealth: guards with patrols and cones; how close the player came to being
## seen (0..1, drawn as an eye meter), and whether stealth is switched on.
var guards: Array = []
var stealth := false
var alert := 0.0
## Seconds after being caught during which guards can't raise the alert, so
## a fight that ends in their sight doesn't start straight over again.
var stealth_grace := 0.0
var alert_bar: Control
var spotted_once := false
## How many times the guards have raised the alarm on this map (tests read it).
var spotted_count := 0
## How fast the alert drains when nobody's looking (per second).
var alert_decay := 0.5


func setup(map_def: Dictionary, tile: Vector2i, facing: int, p_handler: Object) -> void:
	# own copies: literal map definitions can be read-only, and scenes edit them
	def = map_def.duplicate(true)
	handler = p_handler
	rows = def.rows
	tw = (rows[0] as String).length()
	th = rows.size()
	tint = CanvasModulate.new()
	tint.color = def.get("tint", Color.WHITE)
	add_child(tint)
	var ground := Sprite2D.new()
	ground.centered = false
	ground.texture = Art.ground(def.id, rows, def.get("theme", "road"))
	add_child(ground)
	water = Sprite2D.new()
	water.centered = false
	water.texture = Art.water_overlay(def.id, rows, def.get("theme", "road"), 0)
	add_child(water)
	decals = Node2D.new()
	add_child(decals)
	ents = Node2D.new()
	ents.y_sort_enabled = true
	add_child(ents)
	lights = Node2D.new()
	add_child(lights)
	_build_tiles()
	_build_props()
	_build_npcs()
	player = Actor.new(Data.spec(def.get("player", "rook")))
	player.position = tile_center(tile)
	player.face(facing)
	player.visible = not def.get("no_player", false)
	ents.add_child(player)
	cam = Camera2D.new()
	add_child(cam)
	cam.position = _clamp_cam(player.position)
	cam.make_current()
	hud = CanvasLayer.new()
	hud.layer = 3
	add_child(hud)
	hint = Sprite2D.new()
	hint.texture = Art.ui("emote_!")
	# tail tip at the node's position, like Actor.emote's bubbles
	hint.centered = false
	hint.offset = Vector2(-6, -13)
	hint.z_index = 30
	hint.visible = false
	hint.modulate.a = 0.85
	add_child(hint)
	stealth = def.get("stealth", false)
	if stealth:
		_build_alert_bar()
	if def.has("music"):
		Sfx.music(def.music)


func _clamp_cam(p: Vector2, k: float = -1.0, bias: float = -1.0) -> Vector2:
	## Keeps the view inside the map, at zoom k (default: the current zoom).
	if k <= 0.0:
		k = cam.zoom.x
	if bias < 0.0:
		bias = cam_bias
	var mw := tw * TILE
	var mh := th * TILE
	# half the view, which shrinks when the camera pushes in
	var hw := 160.0 / k
	var hh := 90.0 / k
	var x := mw / 2.0 if mw <= hw * 2.0 else clampf(p.x, hw, mw - hw)
	var y := mh / 2.0 + minf(bias * 0.5, maxf(0.0, (hh * 2.0 - mh) / 2.0)) if mh <= hh * 2.0 else clampf(p.y, hh, mh - hh)
	return Vector2(x, y)


func tile_char(p: Vector2) -> String:
	var t := Vector2i(floori(p.x / TILE), floori((p.y - 3) / TILE))
	if t.x < 0 or t.y < 0 or t.x >= tw or t.y >= th:
		return " "
	return (rows[t.y] as String)[t.x]


func tile_center(t: Vector2i) -> Vector2:
	return Vector2(t.x * TILE + 8, t.y * TILE + 12)


static func event_tiles(map_rows: Array, t: Vector2i) -> Array:
	## The tiles an event at t answers on. A door "D" sits up in a wall face,
	## so a player below it faces the wall under the door, never the door:
	## the event is on those wall tiles too, down to the floor
	## (godot-jrpg-style 7b2).
	var out := [t]
	if t.y < 0 or t.y >= map_rows.size() or t.x < 0 or t.x >= (map_rows[t.y] as String).length():
		return out
	if (map_rows[t.y] as String)[t.x] == "D":
		var y := t.y + 1
		while y < map_rows.size() and ArtTiles.is_wall((map_rows[y] as String)[t.x]):
			out.append(Vector2i(t.x, y))
			y += 1
	return out


## Facing index per step, matching Actor.DIRS (down, up, right, left).
const STEPS := [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]


func approach(id: String, start: Vector2i) -> Dictionary:
	## Breadth-first over open floor from start to the nearest tile with the
	## event `id` right in front of it. {goal, face, path} or {} if none.
	var targets := {}
	for t in events:
		if str((events[t] as Dictionary).get("id", "")) == id:
			targets[t] = true
	if targets.is_empty():
		return {}
	var from := {start: start}
	var q := [start]
	while not q.is_empty():
		var c: Vector2i = q.pop_front()
		for k in 4:
			if targets.has(c + STEPS[k]):
				var path := []
				var c2 := c
				while c2 != start:
					path.push_front(tile_center(c2))
					c2 = from[c2]
				return {"goal": c, "face": k, "path": path}
		for dv in STEPS:
			var nt: Vector2i = c + dv
			if nt.x >= 0 and nt.y >= 0 and nt.x < tw and nt.y < th and not solid.has(nt) and not from.has(nt):
				from[nt] = c
				q.append(nt)
	return {}


func tile_of(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / TILE), floori((p.y - 3) / TILE))


func _place(tex: Texture2D, pos: Vector2, parent: Node = null) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.offset = -Vector2(tex.get_width() * 0.5, tex.get_height()).floor()
	s.position = pos
	(parent if parent else ents).add_child(s)
	return s


func _shadow(pos: Vector2, w: int, h: int) -> void:
	var s := Sprite2D.new()
	s.texture = Art.shadow(w, h)
	s.modulate = Color(1, 1, 1, 0.25)
	s.position = pos
	decals.add_child(s)


func add_light(pos: Vector2, r: int, c: Color, pulse: float = 0.0) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = Art.light(r, c)
	s.position = pos
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	s.material = m
	lights.add_child(s)
	if pulse > 0.0:
		s.set_meta("pulse", pulse)
		s.set_meta("phase", randf() * TAU)
		animated.append(s)
	return s


func _build_tiles() -> void:
	for y in th:
		for x in tw:
			var ch: String = (rows[y] as String)[x]
			if ArtTiles.is_solid(ch):
				solid[Vector2i(x, y)] = true


func _build_props() -> void:
	for p in def.get("props", []):
		add_prop(p)
	for e in def.get("events", []):
		for et in event_tiles(rows, e.tile):
			events[et] = e


func add_prop(p: Dictionary) -> Sprite2D:
	var t: Vector2i = p.tile
	var pos: Vector2 = Vector2(t.x * TILE + 8, (t.y + 1) * TILE) + p.get("offset", Vector2.ZERO)
	var tex := Art.prop(p.kind, p.get("v", 0))
	var s: Sprite2D
	if p.get("decal", false):
		s = _place(tex, pos, decals)
	else:
		s = _place(tex, pos)
		if p.get("shadow", true) and tex.get_width() > 12 and p.get("wall", false) == false:
			_shadow(pos + Vector2(0, -1), int(tex.get_width() * 0.8), 5)
	if p.has("lift"):
		s.offset.y -= p.lift
	if p.get("flip", false):
		s.flip_h = true
	if p.has("id"):
		props[p.id] = s
	if p.has("anim"):
		s.set_meta("kind", p.kind)
		s.set_meta("frames", p.anim)
		s.set_meta("fps", p.get("fps", 3.0))
		animated.append(s)
	if p.has("light"):
		var lp: Vector2 = pos + p.get("light_off", Vector2(0, -tex.get_height() * 0.6))
		var l := add_light(lp, p.get("lr", 18), p.light, p.get("pulse", 0.0))
		if p.has("id"):
			s.set_meta("light", l)
	var area: Rect2i = p.get("area", Rect2i(t.x, t.y, 1, 1) if not p.get("decal", false) and not p.get("wall", false) else Rect2i())
	for yy in range(area.position.y, area.end.y):
		for xx in range(area.position.x, area.end.x):
			solid[Vector2i(xx, yy)] = true
			if p.has("event"):
				events[Vector2i(xx, yy)] = p.event
	if p.has("event") and area.size == Vector2i.ZERO:
		for et in event_tiles(rows, t):
			events[et] = p.event
	prop_spans.append({"tile": t, "area": area, "sprite": s})
	return s


func remove_prop(id: String) -> void:
	if props.has(id):
		var s: Sprite2D = props[id]
		if s.has_meta("light"):
			(s.get_meta("light") as Node).queue_free()
		s.queue_free()
		props.erase(id)


func _build_npcs() -> void:
	for n in def.get("npcs", []):
		add_npc(n)


func add_npc(n: Dictionary) -> Actor:
	var spec: Dictionary = n.spec if n.has("spec") else Data.spec(n.who)
	var a := Actor.new(spec)
	a.info = n.duplicate(true)
	a.home_tile = n.tile
	a.position = tile_center(n.tile) + n.get("offset", Vector2.ZERO)
	a.face(n.get("dir", 0))
	if n.has("mood"):
		a.mood = n.mood
	if n.has("pose"):
		a.set_pose(n.pose)
	a.refresh()
	a.visible = not n.get("hidden", false)
	ents.add_child(a)
	npcs.append(a)
	if n.has("id"):
		by_id[n.id] = a
	elif n.has("who"):
		by_id[n.who] = a
	if n.has("patrol"):
		_make_guard(a, n)
	return a


func view_rect() -> Rect2:
	## What the camera shows right now, in world pixels.
	var size := Vector2(320, 180) / cam.zoom
	return Rect2(cam.get_screen_center_position() - size / 2.0, size)


func door_at(t: Vector2i) -> Rect2:
	## The doorway a "D" tile belongs to (the whole run of D tiles side by
	## side, so a two-tile door is one opening), as a world rect from the top
	## of the wall face down to its foot. Empty when t isn't a door.
	if t.x < 0 or t.y < 0 or t.x >= tw or t.y >= th or (def.rows[t.y] as String)[t.x] != "D":
		return Rect2()
	var row: String = def.rows[t.y]
	var x0 := t.x
	while x0 > 0 and row[x0 - 1] == "D":
		x0 -= 1
	var x1 := t.x
	while x1 < tw - 1 and row[x1 + 1] == "D":
		x1 += 1
	# the face is two tiles tall and ends on the last wall row below the door
	var y1 := t.y
	while y1 + 1 < th and ArtTiles.is_wall((def.rows[y1 + 1] as String)[x0]):
		y1 += 1
	return Rect2(x0 * TILE, (y1 - 1) * TILE, (x1 - x0 + 1) * TILE, 2 * TILE)


func field_showing() -> bool:
	## Whether the player can see the field right now: not under a fade, a
	## vignette or a battle.
	var mn = Game.main
	if mn == null or not is_visible_in_tree():
		return false
	if mn.fade_rect.color.a > 0.5:
		return false
	for c in mn.cine_layer.get_children():
		if c is CanvasItem and c.visible and c.modulate.a > 0.5 and not c.is_queued_for_deletion():
			return false
	for c in mn.battle_layer.get_children():
		if not c.is_queued_for_deletion():
			return false
	return true


func in_view(p: Vector2) -> bool:
	## Whether any of a character standing at p would be seen.
	return field_showing() and Rect2(p + Vector2(-12, -36), Vector2(24, 40)).intersects(view_rect())


func audit_pop(a: Node2D, what: String) -> void:
	## Nobody pops into or out of view (godot-jrpg-style: entrances): a
	## spawn, hide or removal of someone the camera can see is a bug.
	if a and a.visible and a.modulate.a > 0.1 and in_view(a.position):
		push_warning("World %s: %s %s at %s in plain view" % [def.get("id", "?"), str(a.info.get("id", a.info.get("who", "?"))) if a is Actor else a.name, what, a.position])


func remove_npc(id: String) -> void:
	if by_id.has(id):
		var a: Actor = by_id[id]
		audit_pop(a, "removed")
		npcs.erase(a)
		by_id.erase(id)
		for g in guards:
			if g.actor == a:
				(g.cone as Node).queue_free()
				guards.erase(g)
				break
		a.queue_free()


func show_area_name(text: String = "") -> void:
	if text == "":
		text = def.get("name", "")
	if text == "":
		return
	var b := Art.make_box("bar_box")
	var l := Label.new()
	l.text = text
	l.position = Vector2(6, 3)
	b.add_child(l)
	b.size = Vector2(Art.text_width(text) + 14, 15)
	b.position = Vector2(-b.size.x, 6)
	hud.add_child(b)
	var tw_ := b.create_tween()
	tw_.tween_property(b, "position:x", 6.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw_.tween_interval(2.0)
	tw_.tween_property(b, "position:x", -b.size.x - 4, 0.3)
	tw_.tween_callback(b.queue_free)


# ---------------------------------------------------------------- update ---

func _process(delta: float) -> void:
	_animate(delta)
	_update_npcs(delta)
	if stealth:
		_update_guards(delta)
	var want := 34.0 if Game.main.dialog.visible else 0.0
	if Game.main.dialog.visible and Access.reduced_motion():
		cam_bias = want
	cam_bias = move_toward(cam_bias, want, delta * 120.0)
	# a scripted shot (shot/shot_back) moves the camera itself, and holds it
	# still afterwards: the dialog lift only applies while following you
	if not cam_shot:
		cam.position = _clamp_cam(player.position + Vector2(0, cam_bias))
	# whole pixels only at 1x: pushed in, rounding makes slow moves stutter
	if is_equal_approx(cam.zoom.x, 1.0):
		cam.position = cam.position.round()
	_update_hint()
	if busy or Game.main.dialog.visible or not player.visible:
		_watch_locks(delta)
		if not player.scripted:
			player.moving = false
		return
	_stuck_t = 0.0
	if _solid_corners(player.position) > 0:
		_unstick()
	# read every frame, so a Run press while standing still toggles too
	var run_on := Access.running()
	var v := Input.get_vector("left", "right", "up", "down")
	if v.length() > 0.2:
		var d: int
		if absf(v.x) > absf(v.y):
			d = 2 if v.x > 0 else 3
		else:
			d = 0 if v.y > 0 else 1
		player.face(d)
		var running := run_on
		var spd := SPEED * (1.6 if running else 1.0)
		if def.get("sneak", false) and not running:
			spd *= 0.8
		var step := v.normalized() * spd * delta
		var before := player.position
		_try_move(Vector2(step.x, 0))
		_try_move(Vector2(0, step.y))
		var moved := player.position.distance_to(before)
		player.moving = moved > 0.01
		var want_pose := "run" if running else ("sneak" if def.get("sneak", false) else "walk")
		if player.pose != want_pose and player.pose in ["walk", "run", "sneak"]:
			player.set_pose(want_pose)
		if moved > 0.01:
			step_t += moved
			if step_t > 18.0:
				step_t = 0.0
				var tch := tile_char(player.position)
				Sfx.play("step", randf_range(0.85, 1.1) * (1.15 if tch in ":xb" else 1.0), -20.0 if not def.get("sneak", false) or running else -28.0)
				if running:
					player.dust()
			_after_step()
	else:
		player.moving = false
		if player.pose == "run":
			player.set_pose("sneak" if def.get("sneak", false) else "walk")
	if busy or Engine.get_process_frames() - _event_end_frame <= 1:
		return
	if Input.is_action_just_pressed("accept"):
		_interact()
	elif Input.is_action_just_pressed("cancel"):
		run(Game.main.field_menu)


func _try_move(d: Vector2) -> void:
	var p := player.position + d
	if not blocked(p, player):
		player.position = p


func blocked(p: Vector2, who: Node2D) -> bool:
	if _solid_corners(p) > 0:
		return true
	for n: Actor in npcs:
		if n == who or not n.visible or n.info.get("ghost", false):
			continue
		if absf(n.position.x - p.x) < 11 and absf(n.position.y - p.y) < 7:
			return true
	if who != player and player.visible and absf(player.position.x - p.x) < 11 and absf(player.position.y - p.y) < 7:
		return true
	return false


func _solid_corners(p: Vector2) -> int:
	## How many corners of a body's feet at p sit in a wall (or off the map).
	var n := 0
	for c in [Vector2(-5, -5), Vector2(5, -5), Vector2(-5, -1), Vector2(5, -1)]:
		var q: Vector2 = p + c
		var t := Vector2i(floori(q.x / TILE), floori(q.y / TILE))
		if t.x < 0 or t.y < 0 or t.x >= tw or t.y >= th or solid.has(t):
			n += 1
	return n


func _unstick() -> void:
	## Rook is inside a wall (a scripted walk, placement or spawn left him
	## there), where every step would be refused: pop him to the nearest
	## free tile.
	var here := tile_of(player.position)
	var best := player.position
	var bd := INF
	for r in 8:
		for y in range(here.y - r, here.y + r + 1):
			for x in range(here.x - r, here.x + r + 1):
				if maxi(absi(x - here.x), absi(y - here.y)) != r:
					continue
				var c := tile_center(Vector2i(x, y))
				if blocked(c, player):
					continue
				var dd := c.distance_squared_to(player.position)
				if dd < bd:
					bd = dd
					best = c
		if bd < INF:
			break
	if bd < INF:
		push_warning("World %s: player was inside a wall at %s, moved to %s" % [def.get("id", "?"), player.position, best])
		player.position = best


func _after_step() -> void:
	var t := tile_of(player.position)
	for e in def.get("exits", []):
		if (e.rect as Rect2i).has_point(t):
			run(handler.exit.bind(e))
			return
	for tr in def.get("triggers", []):
		if (tr.rect as Rect2i).has_point(t) and not fired.has(tr.id):
			if tr.get("once", true):
				fired[tr.id] = true
			run(handler.trigger.bind(tr.id))
			return


func run(co: Callable) -> void:
	## Runs an async event with player control locked until it finishes.
	if busy:
		return
	hold("event")
	await co.call()
	if is_instance_valid(self):
		release("event")
		_event_end_frame = Engine.get_process_frames()


func hold(reason: String) -> void:
	## Keeps the player still until release(reason). Holding twice is fine.
	locks[reason] = true
	if player and not player.scripted:
		player.moving = false


func release(reason: String) -> void:
	locks.erase(reason)


func _watch_locks(delta: float) -> void:
	## Safety net: while the story has handed the player control (roaming),
	## a lock that outlives everything on screen that could explain it has
	## leaked. Say who held it and free the player.
	if locks.is_empty() or not handler or not handler.get("roaming") or _lock_explained():
		_stuck_t = 0.0
		return
	_stuck_t += delta
	if _stuck_t >= STUCK_LIMIT:
		push_warning("World %s: player locked %.0fs with nothing happening; releasing %s" % [def.get("id", "?"), STUCK_LIMIT, locks.keys()])
		locks.clear()
		_stuck_t = 0.0


func _lock_explained() -> bool:
	## Whether something is visibly going on that should keep the player still.
	for r in SCOPED_LOCKS:
		if locks.has(r):
			return true
	var m: Node = Game.main
	if m.dialog.visible or m.fade_rect.color.a > 0.5 or cam_shot or player.scripted:
		return true
	if m.battle_layer.get_child_count() > 0:
		return true
	for c in m.cine_layer.get_children():
		if c is Cinema or c is Minigame:
			return true
	for n in get_tree().get_nodes_in_group("tap_targets"):
		if is_instance_valid(n) and n.is_inside_tree() and (not n is CanvasItem or n.is_visible_in_tree()):
			return true
	for n: Actor in npcs:
		if n.scripted:
			return true
	return false


func _update_npcs(delta: float) -> void:
	for n: Actor in npcs:
		if n.scripted or n.info.has("patrol"):
			continue
		if not n.info.get("wander", false) or busy:
			if n.walk_target == null:
				n.moving = false
			continue
		if n.walk_target == null:
			n.moving = false
			n.wander_t -= delta
			if n.wander_t <= 0:
				n.wander_t = randf_range(1.5, 4.0)
				var d := randi() % 4
				var target: Vector2 = n.position + Actor.DIRS[d] * TILE
				var home := tile_center(n.home_tile)
				if target.distance_to(home) <= TILE * n.info.get("range", 2.5) and not blocked(target, n):
					n.face(d)
					n.walk_target = target
		else:
			var tgt: Vector2 = n.walk_target
			var step := (tgt - n.position).limit_length(28.0 * delta)
			if blocked(n.position + step, n):
				n.walk_target = null
				continue
			n.position += step
			n.moving = true
			if n.position.distance_to(tgt) < 0.5:
				n.position = tgt
				n.walk_target = null


func _animate(_delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	for s in animated:
		if not is_instance_valid(s):
			continue
		if s.has_meta("pulse"):
			s.modulate.a = 0.75 + 0.25 * sin(t * s.get_meta("pulse") + s.get_meta("phase"))
		elif s.has_meta("frames"):
			s.texture = Art.prop(s.get_meta("kind"), int(t * s.get_meta("fps")) % int(s.get_meta("frames")))
	if marker:
		marker.position.y = marker.get_meta("y") + (1.0 if fmod(t, 0.6) < 0.3 else -1.0)
	var wf := int(t * 3.0) % 4
	if wf != water_frame:
		water_frame = wf
		water.texture = Art.water_overlay(def.id, rows, def.get("theme", "road"), wf)


# ---------------------------------------------------------------- stealth --

func _make_guard(a: Actor, n: Dictionary) -> void:
	var cone := Sprite2D.new()
	var r: int = n.get("vision", 58)
	cone.texture = Art.cone(r, Pal.CANDLE.lerp(Pal.LEMON, 0.3))
	cone.centered = false
	cone.offset = Vector2(0, -r / 2.0)
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	cone.material = m
	cone.z_index = 1
	lights.add_child(cone)
	var pts := []
	for t in n.get("patrol", []):
		pts.append(tile_center(t))
	guards.append({"actor": a, "cone": cone, "pts": pts, "i": 0, "wait": n.get("pause", 1.2), "r": float(r), "speed": n.get("speed", 26.0)})


func _update_guards(delta: float) -> void:
	var seen := false
	for g in guards:
		var a: Actor = g.actor
		if not is_instance_valid(a) or not a.visible:
			continue
		var cone: Sprite2D = g.cone
		if not busy and not Game.main.dialog.visible and not a.scripted:
			if g.wait > 0.0:
				g.wait -= delta
				a.moving = false
			elif not g.pts.is_empty():
				var target: Vector2 = g.pts[g.i]
				var v: Vector2 = target - a.position
				if v.length() < 0.6:
					a.position = target
					g.i = (g.i + 1) % g.pts.size()
					g.wait = a.info.get("pause", 1.2)
					var nxt: Vector2 = g.pts[g.i]
					a.face_toward(nxt)
				else:
					a.face_toward(target)
					a.position += v.limit_length(float(g.speed) * delta)
					a.moving = true
		var fwd: Vector2 = Actor.DIRS[a.dir]
		cone.position = a.position + Vector2(0, -8) + fwd * 4
		cone.rotation = fwd.angle()
		if _sees(a, fwd, g.r) and player.visible and not busy:
			seen = true
	if stealth_grace > 0.0:
		stealth_grace -= delta
		seen = false
	if seen:
		alert = minf(1.0, alert + delta * 1.6)
	else:
		alert = maxf(0.0, alert - delta * alert_decay)
	_draw_alert()
	if alert >= 1.0 and not busy:
		alert = 0.0
		spotted_once = true
		spotted_count += 1
		var who: Actor = null
		for g in guards:
			if _sees(g.actor, Actor.DIRS[(g.actor as Actor).dir], g.r):
				who = g.actor
		if handler.has_method("spotted"):
			run(handler.spotted.bind(who))


func raise_alertness(speed_k: float = 1.35, vision_k: float = 1.15, decay: float = 0.3) -> void:
	## The camp is awake: every patrol walks faster, sees further, and the
	## alert drains more slowly.
	alert_decay = decay
	for g in guards:
		g.speed = float(g.speed) * speed_k
		g.r = float(g.r) * vision_k
		(g.cone as Sprite2D).texture = Art.cone(int(g.r), Pal.CANDLE.lerp(Pal.LEMON, 0.3))
		(g.cone as Sprite2D).offset = Vector2(0, -g.r / 2.0)
		g.wait = minf(float(g.wait), 0.6)


func reset_guard(a: Actor) -> void:
	## Puts a patrolling guard back at the start of its round.
	for g in guards:
		if g.actor == a:
			a.position = tile_center(a.home_tile)
			g.i = 0
			g.wait = a.info.get("pause", 1.2)
			if g.pts.size() > 1:
				a.face_toward(g.pts[1])
			return


func _sees(a: Actor, fwd: Vector2, r: float) -> bool:
	var to := player.position - a.position
	var d := to.length()
	if d > r or d < 1.0:
		return false
	if absf(fwd.angle_to(to)) > 0.55:
		return false
	# solid tiles (walls, crates, wagons) block the light
	var steps := int(d / 6.0)
	for i in range(1, steps):
		var p := a.position + to * (float(i) / steps) + Vector2(0, -4)
		if solid.has(Vector2i(floori(p.x / TILE), floori(p.y / TILE))):
			return false
	return true


func _build_alert_bar() -> void:
	alert_bar = Control.new()
	alert_bar.position = Vector2(296, 6)
	hud.add_child(alert_bar)
	var eye := TextureRect.new()
	eye.texture = Art.ui("eye")
	eye.name = "eye"
	alert_bar.add_child(eye)
	var back := ColorRect.new()
	back.color = Pal.INK
	back.position = Vector2(0, 11)
	back.size = Vector2(11, 3)
	alert_bar.add_child(back)
	var fill := ColorRect.new()
	fill.name = "fill"
	fill.color = Pal.CANDLE
	fill.position = Vector2(0, 11)
	fill.size = Vector2(0, 3)
	alert_bar.add_child(fill)


func _draw_alert() -> void:
	if alert_bar == null:
		return
	var fill: ColorRect = alert_bar.get_node("fill")
	fill.size.x = 11.0 * alert
	fill.color = Access.calm(Pal.CANDLE) if alert < 0.6 else Access.danger()
	var eye: TextureRect = alert_bar.get_node("eye")
	eye.modulate.a = 0.4 + alert * 0.6
	alert_bar.position.x = 296 + (randf_range(-1, 1) if alert > 0.6 and Access.jitter() else 0.0)


# ------------------------------------------------------------- interact ----

func _front() -> Vector2:
	return player.position + Actor.DIRS[player.dir] * 12 + Vector2(0, -3)


func _target_in_front() -> Variant:
	var front := _front()
	for n: Actor in npcs:
		if n.visible and not n.info.get("silent", false) and n.position.distance_to(front + Vector2(0, 3)) < 13:
			return n
	var t := Vector2i(floori(front.x / TILE), floori(front.y / TILE))
	if events.has(t):
		return events[t]
	return null


func _update_hint() -> void:
	## A small "!" over Rook's head when there's something to talk to or look at.
	var show: bool = player.visible and not busy and not Game.main.dialog.visible
	if show:
		var tgt = _target_in_front()
		show = tgt != null and not (tgt is Dictionary and tgt.get("quiet", false))
	hint.visible = show
	if show:
		var t := Time.get_ticks_msec() / 1000.0
		hint.position = player.position + player.head_top() + Vector2(0, -1 if fmod(t, 0.6) < 0.3 else 0)


func _interact() -> void:
	var tgt = _target_in_front()
	if tgt is Actor:
		run(_talk.bind(tgt))
	elif tgt is Dictionary:
		run(handler.examine.bind(tgt))


func _talk(n: Actor) -> void:
	n.walk_target = null
	n.moving = false
	var was := n.dir
	if not n.info.get("no_turn", false) and n.pose in ["walk", "idle"]:
		n.face_toward(player.position)
	player.face_toward(n.position)
	await handler.talk(n)
	if is_instance_valid(n) and n.info.get("turn_back", true) and n.info.get("wander", false) == false:
		n.face(was)


# --------------------------------------------------------------- helpers ---

func actor(id: String) -> Actor:
	if id == "player" or id == "rook":
		return player
	return by_id.get(id, null)


func shot(focus: Vector2, k: float = -1.0, t: float = 0.8) -> void:
	## A scripted camera move: one tween takes the view from where it is to
	## focus (kept inside the map at the end zoom), zooming to k on the way.
	## It holds there until shot_back.
	if k <= 0.0:
		k = cam.zoom.x
	var to := _clamp_cam(focus, k, 0.0)
	cam_focus = to
	await _cam_move(func() -> Vector2: return to, k, t)


func shot_back(k: float = 1.0, t: float = 0.6) -> void:
	## Back to Rook, ending exactly where following him puts the camera (so
	## there's no jump when it takes over again), zooming back to k.
	await _cam_move(func() -> Vector2: return _clamp_cam(player.position + Vector2(0, cam_bias), k), k, t)
	cam_shot = false
	cam_follow = true


func _cam_move(dest: Callable, k: float, t: float) -> void:
	cam_shot = true
	cam_follow = false
	var from := cam.position
	var k0 := cam.zoom.x
	if Access.reduced_motion() or t <= 0.0:
		cam.zoom = Vector2(k, k)
		cam.position = dest.call()
		return
	var tw_ := create_tween()
	tw_.tween_method(func(e: float) -> void:
		var z := lerpf(k0, k, e)
		cam.zoom = Vector2(z, z)
		cam.position = from.lerp(dest.call(), e), 0.0, 1.0, t).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await tw_.finished


func pan_to(p: Vector2, t: float = 0.8) -> void:
	await shot(p, -1.0, t)


func pan_back(t: float = 0.6) -> void:
	await shot_back(cam.zoom.x, t)


func zoom(k: float, t: float = 0.5) -> void:
	## Push the camera in for a dramatic beat (and back out with zoom(1)),
	## on whatever it's looking at.
	if cam_shot:
		await shot(cam_focus, k, t)
	else:
		await _cam_move(func() -> Vector2: return _clamp_cam(player.position + Vector2(0, cam_bias), k), k, t)
		cam_shot = false
		cam_follow = true


func set_tint(c: Color, t: float = 0.6) -> void:
	var tw_ := create_tween()
	tw_.tween_property(tint, "color", c, t)
	await tw_.finished


func show_marker(tile: Vector2i) -> void:
	if marker == null:
		marker = Sprite2D.new()
		marker.texture = Art.ui("marker")
		marker.z_index = 30
		add_child(marker)
	marker.position = Vector2(marker_x(tile), tile_center(tile).y - 22)
	marker.set_meta("y", marker.position.y)
	marker.set_meta("tile", tile)
	marker.visible = true


func marker_x(t: Vector2i) -> float:
	## Where a marker on tile t centres horizontally (godot-jrpg-style 7b3):
	## over the whole thing it marks, not the one tile the story names. In
	## order: someone standing on t (never Rook); a prop whose footprint or
	## anchor is t, then one whose footprint is just above t (t is the step in
	## front of it), at its sprite's centre; a run of door tiles on t's row or
	## the row just above (the step in front of a wall door); an exit rect
	## holding t; else the tile's centre.
	for a in by_id.values():
		if is_instance_valid(a) and a.visible and tile_of(a.position) == t:
			return a.position.x
	# a prop on t, then one whose footprint is on the row just above (t is
	# the step in front of it, as with a wall door)
	for front in [false, true]:
		for ps in prop_spans:
			var sp: Sprite2D = ps.sprite
			if not is_instance_valid(sp):
				continue
			var area: Rect2i = ps.area
			var hit: bool = area.has_point(t + Vector2i(0, -1)) if front else (ps.tile == t or area.has_point(t))
			if hit:
				return sp.position.x + sp.offset.x + sp.texture.get_width() * 0.5
	for y in [t.y, t.y - 1]:
		var d := door_at(Vector2i(t.x, y))
		if d.size.x > 0:
			return d.position.x + d.size.x * 0.5
	for e in def.get("exits", []):
		var r: Rect2i = e.rect
		if r.has_point(t):
			return (r.position.x + r.size.x * 0.5) * TILE
	return tile_center(t).x


func hide_marker() -> void:
	if marker:
		marker.visible = false


func prop_sprite(id: String) -> Sprite2D:
	return props.get(id, null)
