class_name ShopWindow
extends Control
## A shop: the items window in buy mode (same boxes, rows and detail pane).
## Tabs: Buy (the stall's stock) and Sell (Rook's goods, at what they're
## worth). Left/Right tab, Up/Down row, Z buy/sell, X leave.
## Touch: tap a tab, tap a row to pick it, tap it again to buy or sell,
## or tap Leave. Supplies are never sold out; goods leave the bag when sold.
## After run(), `sold` lists the goods sold this visit, in order.

const ROW_H := 14
const ROWS := 9
const LIST := Rect2(6, 22, 132, 141)
const DETAIL := Rect2(142, 22, 172, 141)
const TABS := [["buy", "Buy"], ["sell", "Sell"]]

## [[supply id, price], ...], in the order shown.
var stock: Array
var keeper := ""
var sold: Array = []

var cat := 0
var index := 0
var top := 0
var scroll_acc := 0.0
var rows: Array = []  # [{id, price}] for the open tab
var tabs: Array = []
var list_body: Control
var detail_body: Control
var cursor: ColorRect
var money_l: Label
var money_icon: TextureRect
var hint_l: Label
var leave_box: NinePatchRect
var toasts: Control
var _leave := false
var money_col: Color = Pal.BRASS.lerp(Pal.LEMON, 0.3)  # the purse colour, as in the items window


func _init(stock_list: Array, keeper_id: String = "") -> void:
	stock = stock_list
	keeper = keeper_id
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(Pal.INK, 0.94)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var head := Art.make_box("bar_box")
	head.position = Vector2(6, 4)
	head.size = Vector2(44, 16)
	add_child(head)
	var hl := Art.label("SHOP", Pal.LEMON)
	hl.position = Vector2(7, 3)
	head.add_child(hl)
	var x := 60.0
	for t in TABS:
		var l := Art.label(t[1], Pal.TEXT_DIM)
		l.position = Vector2(x, 7)
		add_child(l)
		tabs.append(l)
		x += Art.text_width(t[1]) + 14
	money_l = Art.label("", money_col)
	money_l.position.y = 7
	add_child(money_l)
	money_icon = ItemsWindow._icon_at(self, "stat_coin", Vector2(0, 7))
	var lp := Art.make_box("box")
	lp.position = LIST.position
	lp.size = LIST.size
	add_child(lp)
	cursor = ColorRect.new()
	cursor.color = Color(Pal.CANDLE, 0.16)
	cursor.size = Vector2(LIST.size.x - 8, ROW_H)
	lp.add_child(cursor)
	list_body = Control.new()
	list_body.position = Vector2(4, 4)
	lp.add_child(list_body)
	var dp := Art.make_box("box")
	dp.position = DETAIL.position
	dp.size = DETAIL.size
	add_child(dp)
	detail_body = Control.new()
	detail_body.position = Vector2(6, 5)
	dp.add_child(detail_body)
	hint_l = Art.label("", Pal.TEXT_DIM)
	hint_l.position = Vector2(8, 166)
	add_child(hint_l)
	Prompts.changed.connect(_on_scheme)
	leave_box = Art.make_box("box")
	leave_box.position = Vector2(274, 164)
	leave_box.size = Vector2(40, 15)
	add_child(leave_box)
	var ll := Art.label("Leave", Pal.TEXT)
	ll.position = Vector2(20 - Art.text_width("Leave") / 2.0, 2)
	leave_box.add_child(ll)
	toasts = Control.new()
	add_child(toasts)
	_fill()
	add_to_group("tap_targets")


func _rows_for(c: int) -> Array:
	var out := []
	if TABS[c][0] == "buy":
		for s in stock:
			out.append({"id": s[0], "price": int(s[1])})
	else:
		for id in Game.run.get("items", []):
			var v := int(Data.item(id).get("value", 0))
			if v > 0 and id != "ledger":
				out.append({"id": id, "price": v})
	return out


func _selling() -> bool:
	return TABS[cat][0] == "sell"


func _can(r: Dictionary) -> bool:
	return _selling() or Game.v("coin") >= int(r.price)


func _top() -> int:
	top = clampi(top, maxi(0, index - ROWS + 1), index)
	top = clampi(top, 0, maxi(0, rows.size() - ROWS))
	return top


func scroll_by(dy: float) -> void:
	scroll_acc += dy
	var steps := int(scroll_acc / ROW_H)
	if steps == 0:
		return
	scroll_acc -= steps * ROW_H
	var to := clampi(top + steps, 0, maxi(0, rows.size() - ROWS))
	if to == top:
		scroll_acc = 0.0
		return
	top = to
	index = clampi(index, top, top + ROWS - 1)
	_fill()


func _fill() -> void:
	rows = _rows_for(cat)
	index = clampi(index, 0, maxi(0, rows.size() - 1))
	for i in tabs.size():
		(tabs[i] as Label).add_theme_color_override("font_color", Pal.LEMON if i == cat else Pal.TEXT_DIM)
	var coin := "%d" % Game.v("coin")
	money_l.text = coin
	# by touch the B button sits in the top-right corner: the purse steps left of it
	money_l.position.x = (282 if Game.touch_active else 314) - Art.text_width(coin)
	money_icon.position.x = money_l.position.x - 12
	for c in list_body.get_children():
		c.queue_free()
	if rows.is_empty():
		var l := Art.label("Nothing to sell." if _selling() else "Sold out.", Pal.TEXT_DIM)
		l.position = Vector2(4, 2)
		list_body.add_child(l)
	_top()
	for i in range(top, mini(top + ROWS, rows.size())):
		var r: Dictionary = rows[i]
		var y := (i - top) * ROW_H
		ItemsWindow._icon_at(list_body, "item_" + str(r.id), Vector2(0, y))
		var l := Art.label(str(ItemsWindow.info(r.id).name), Pal.TEXT)
		l.position = Vector2(16, y + 2)
		l.size = Vector2(LIST.size.x - 44, 10)
		l.clip_text = true
		list_body.add_child(l)
		var p := "%d" % r.price
		var pl := Art.label(p, money_col if _can(r) else Pal.TEXT_DIM)
		pl.position = Vector2(LIST.size.x - 10 - Art.text_width(p), y + 2)
		list_body.add_child(pl)
	cursor.visible = not rows.is_empty()
	cursor.position = Vector2(4, 4 + (index - top) * ROW_H)
	_hint()
	_detail()


func _on_scheme(_s: String) -> void:
	_hint()


func _hint() -> void:
	## Follows the control scheme (Prompts.changed is connected in _ready).
	var verb := "sell" if _selling() else "buy"
	hint_l.text = Prompts.text("{accept} " + verb + "   {cancel} leave", "Tap a row twice to " + verb)


func _tagged(icon: String, text: String, pos: Vector2, col: Color = Pal.CREAM) -> float:
	ItemsWindow._icon_at(detail_body, icon, pos + Vector2(0, 1))
	var l := Art.label(text, col)
	l.position = pos + Vector2(12, 0)
	detail_body.add_child(l)
	return pos.x + 12 + Art.text_width(text)


func _detail() -> void:
	for c in detail_body.get_children():
		c.queue_free()
	if rows.is_empty():
		var l := Art.label("Dosha wants nothing you carry." if _selling() else "Nothing left.", Pal.TEXT_DIM)
		detail_body.add_child(l)
		return
	var r: Dictionary = rows[index]
	var id: String = r.id
	var d := ItemsWindow.info(id)
	var big := ItemsWindow._icon_at(detail_body, "item_" + id, Vector2.ZERO)
	big.scale = Vector2(2, 2)
	var nm := Art.label(str(d.name), Pal.CANDLE)
	nm.position = Vector2(34, 3)
	detail_body.add_child(nm)
	var sub := "Supply   you have x%d" % Game.supply(id) if Data.SUPPLIES.has(id) else "Goods"
	var sl := Art.label(sub, Pal.TEXT_DIM)
	sl.position = Vector2(34, 14)
	detail_body.add_child(sl)
	var y := 34.0
	# the numbers a deal turns on: the price, and for goods what they weigh
	# and how badly they'd give Rook away
	var x := _tagged("stat_coin", "%d" % r.price, Vector2(0, y), money_col if _can(r) else Pal.TEXT_DIM) + 10
	if not Data.SUPPLIES.has(id):
		x = _tagged("stat_weight", "%d" % int(d.get("weight", 0)), Vector2(x, y)) + 10
		var ev := int(d.get("evidence", 0))
		_tagged("stat_evidence", ["harmless", "suspicious", "telling", "damning"][clampi(ev, 0, 3)], Vector2(x, y),
			Pal.BLOOD.lerp(Pal.WHITE, 0.3) if ev >= 3 else (Pal.CREAM if ev > 0 else Pal.TEXT_DIM))
	y += 13
	for line in Art.wrap(str(d.desc), 158):
		var l := Art.label(line, Pal.CREAM)
		l.position = Vector2(0, y)
		detail_body.add_child(l)
		y += 10
	var how := ""
	var col := Pal.LEMON
	if _selling():
		how = "Sell for %d coin" % r.price
	elif _can(r):
		how = "Buy for %d coin" % r.price
	else:
		how = "Not enough coin"
		col = Pal.TEXT_DIM
	var hl := Art.label(how, col)
	hl.position = Vector2(0, 120)
	detail_body.add_child(hl)


func _move(d: int) -> void:
	if rows.is_empty():
		return
	var old := index
	index = clampi(index + d, 0, rows.size() - 1)
	if index != old:
		Sfx.play("blip")
		_fill()


func _switch(c: int) -> void:
	if c != cat:
		cat = c
		for t in toasts.get_children():
			t.queue_free()
		index = 0
		top = 0
		Sfx.play("blip")
		_fill()


func _deal() -> void:
	## Z / the second tap: buy or sell the picked row.
	if rows.is_empty():
		Sfx.play("cancel")
		return
	var r: Dictionary = rows[index]
	if _selling():
		var got := Game.sell_item(r.id)
		sold.append(r.id)
		Sfx.play("coins", 1.0, -4.0)
		_fill()
		_toast(r.id, "Sold for %d" % got)
	elif not _can(r):
		Sfx.play("cancel")
		_toast("", "Not enough coin")
	else:
		Game.add("coin", -int(r.price), true)
		Game.add_supply(r.id, 1)
		Sfx.play("coin", 1.0, -6.0)
		_fill()
		_toast(r.id, "Bought " + str(ItemsWindow.info(r.id).name))
	Game.buzz(12)


func _toast(id: String, text: String) -> void:
	## A short note over the list, with the thing's icon.
	for t in toasts.get_children():
		t.queue_free()
	var w := Art.text_width(text) + (30 if id != "" else 12)
	var b := Art.make_box("gold_box" if id != "" else "box")
	b.size = Vector2(w, 18)
	b.position = Vector2(LIST.position.x + LIST.size.x / 2.0 - w / 2.0, LIST.end.y - 24)
	var tx := 6.0
	if id != "":
		ItemsWindow._icon_at(b, "item_" + id, Vector2(4, 2))
		tx = 22.0
	var l := Art.label(text, Pal.CREAM if id != "" else Pal.TEXT_DIM)
	l.position = Vector2(tx, 3)
	b.add_child(l)
	toasts.add_child(b)
	b.modulate.a = 0.0
	var tw := b.create_tween()
	tw.tween_property(b, "modulate:a", 1.0, 0.1)
	tw.tween_interval(1.1)
	tw.tween_property(b, "modulate:a", 0.0, 0.25)
	tw.tween_callback(b.queue_free)


func tap(p: Vector2) -> bool:
	for i in tabs.size():
		var l: Label = tabs[i]
		if Rect2(l.position - Vector2(3, 3), Vector2(Art.text_width(l.text) + 6, 14)).has_point(p):
			_switch(i)
			return true
	if Rect2(leave_box.position - Vector2(2, 2), leave_box.size + Vector2(4, 4)).has_point(p):
		_leave = true
		return true
	var r := Rect2(LIST.position + Vector2(4, 4), Vector2(LIST.size.x - 8, ROWS * ROW_H))
	if r.has_point(p) and not rows.is_empty():
		var i := _top() + int((p.y - r.position.y) / ROW_H)
		if i < rows.size():
			if i == index:
				TouchControls.confirm()
			else:
				index = i
				Sfx.play("blip")
				_fill()
	return true


func run() -> void:
	await get_tree().process_frame
	while is_inside_tree():
		await get_tree().process_frame
		if _leave or Input.is_action_just_pressed("cancel"):
			Sfx.play("cancel")
			break
		if Input.is_action_just_pressed("accept"):
			_deal()
		elif Input.is_action_just_pressed("left"):
			_switch((cat + TABS.size() - 1) % TABS.size())
		elif Input.is_action_just_pressed("right"):
			_switch((cat + 1) % TABS.size())
		elif Input.is_action_just_pressed("up"):
			_move(-1)
		elif Input.is_action_just_pressed("down"):
			_move(1)
	remove_from_group("tap_targets")
