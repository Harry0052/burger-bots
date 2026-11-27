extends Screen
## Kitchen selection: the three kitchens (open ones bright, locked ones saying
## how many stars open them), and Junior (no timer) or Challenge mode.


class Preview extends Control:
	var k: Dictionary
	var open: bool
	var bots: Array
	var _t: float = 0.0

	func _init(p_k: Dictionary, p_open: bool, p_bots: Array) -> void:
		k = p_k
		open = p_open
		bots = p_bots
		custom_minimum_size = Vector2(110, 96)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(dt: float) -> void:
		_t += dt
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		Draw.rounded_rect(self, r, Color(str(k["wall"])) if open else Color("D8D2C6"), 14.0)
		ci_floor(r)
		if not open:
			draw_set_transform(r.get_center() - Vector2(18, 18), 0.0, Vector2(1.5, 1.5))
			KitIcon.paint(self, "lock", Pal.INK_SOFT)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			return
		var n := bots.size()
		for i in n:
			var s := minf(r.size.y * 0.9, r.size.x / maxf(n, 1) * 1.1)
			var rr := Rect2(Vector2(r.position.x + r.size.x * (i + 0.5) / n - s * 0.5, r.end.y - s), Vector2(s, s))
			RobotArt.draw(self, bots[i], rr, "wait", _t + i, App.reduced_motion())

	func ci_floor(r: Rect2) -> void:
		draw_rect(Rect2(r.position.x + 6, r.end.y - 16, r.size.x - 12, 10), Color(str(k["floor"])) if open else Color("C6BFB2"))


func _enter() -> void:
	App.set_state("HOME")
	var book := Progress.book(Save.data)
	var bg := ColorRect.new()
	bg.color = Pal.CREAM
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var safe := UI.safe_area(12.0, 640.0)
	add_child(safe)
	var col := UI.vbox(10)
	safe.add_child(col)
	var head := UI.hbox(10)
	col.add_child(head)
	var back := UI.icon_button("home", 64.0, "secondary")
	back.name = "HomeButton"
	back.sound = "back"
	back.pressed.connect(func() -> void: App.go("home", {}))
	head.add_child(back)
	var title := UI.fit(UI.title("Kitchens", 32, Pal.INK))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var body := UI.vbox(12)
	col.add_child(UI.scroll(body))
	# mode: two big buttons, the chosen one bright
	var modes := UI.hbox(10)
	modes.name = "Modes"
	body.add_child(modes)
	for m in [["junior", "Junior", "heart"], ["challenge", "Challenge", "clock"]]:
		var b := UI.button(str(m[1]), "primary" if book.mode() == str(m[0]) else "secondary", str(m[2]))
		b.name = "%sButton" % str(m[1])
		b.custom_minimum_size.y = 64
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var mid := str(m[0])
		b.pressed.connect(func() -> void:
			book.set_mode(mid)
			Save.flush()
			App.go("kitchens", {}, true))
		modes.add_child(b)
	var hint := UI.body("No timer. Take your time!" if book.mode() == "junior" else "Robots' batteries run down. Be quick for two stars!", 18, Pal.INK_SOFT)
	hint.name = "ModeHint"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(hint)
	for k in book.kitchens():
		var kid := str(k["id"])
		var open := book.kitchen_open(kid)
		var card := UI.card(12.0, Pal.WHITE, true)
		body.add_child(card)
		var row := UI.hbox(12)
		card.add_child(row)
		row.add_child(Preview.new(k, open, book.robots_for(kid) if open else []))
		var info := UI.vbox(6)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		info.add_child(UI.fit(UI.label(str(k["name"]), 22, Pal.INK, true, HORIZONTAL_ALIGNMENT_LEFT)))
		var got := 0
		for r in book.recipes(kid):
			got += book.best(str(r["id"]))
		var sub := UI.label("%d of %d ★" % [got, book.recipes(kid).size() * 2] if open else "Needs %d ★" % int(k["stars"]), 18, Pal.INK_SOFT, false, HORIZONTAL_ALIGNMENT_LEFT)
		info.add_child(sub)
		var go := UI.button("Cook!" if open else "Locked", "primary" if open else "secondary", "play" if open else "lock")
		go.name = "Kitchen%sButton" % kid.to_pascal_case()
		go.custom_minimum_size.y = 56
		go.disabled = not open
		go.pressed.connect(func() -> void: _start(kid))
		info.add_child(go)


func _start(kid: String) -> void:
	var book := Progress.book(Save.data)
	if book.has_shift() and book.shift().kitchen_id() != kid:
		var sure: bool = await App.confirm("A new shift?", "The shift in the %s ends. Stars you've earned stay." % str(book.kitchen(book.shift().kitchen_id())["name"]), "New shift", "Keep it")
		if not sure:
			return
	if not book.has_shift() or book.shift().kitchen_id() != kid or book.shift().mode() != book.mode():
		book.start_shift(kid)
	Save.flush()
	App.go("counter", {"kitchen": kid})


func on_back() -> bool:
	App.go("home", {})
	return true
