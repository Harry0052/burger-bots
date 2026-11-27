extends Screen
## The recipe scrapbook: every recipe served, as a picture with its stars (the
## rest wait as grey shapes), then the ingredients and robot customers found
## so far.


class RecipeCard extends Control:
	var r: Dictionary
	var stars: int
	var lookup: Callable
	var title: String

	func _init(p_r: Dictionary, p_stars: int, p_lookup: Callable) -> void:
		r = p_r
		stars = p_stars
		lookup = p_lookup
		custom_minimum_size = Vector2(150, 170)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var rr := Rect2(Vector2.ZERO, size)
		var got := stars > 0
		Draw.rounded_rect(self, rr, Pal.WHITE if got else Pal.COUNTER, 18.0)
		var w := minf(size.x * 0.62, 120.0)
		var h := FoodArt.burger_height(r["stack"], lookup, w, 1.0, true)
		var k := clampf((size.y - 64.0) / maxf(h, 1.0), 0.3, 1.4)
		FoodArt.burger(self, r["stack"], lookup, Vector2(size.x * 0.5, size.y - 46.0), w, k, true, 0.0, not got)
		for i in 2:
			var c := Vector2(size.x * 0.5 + (i - 0.5) * 30.0, size.y - 22.0)
			if i < stars:
				Draw.star(self, c, 12.0, Pal.BUN_DEEP)
			else:
				Draw.star(self, c, 12.0, Color(0, 0, 0, 0.15))


func _enter() -> void:
	App.set_state("HOME")
	var book := Progress.book(Save.data)
	var lookup := func(id: String) -> Dictionary: return book.ingredient(id)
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
	var title := UI.fit(UI.title("Recipe book", 30, Pal.INK))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var body := UI.vbox(10)
	col.add_child(UI.scroll(body))
	var count := UI.label("%d of %d ★" % [book.total_stars(), book.max_stars()], 22, Pal.INK, true)
	count.name = "BookCount"
	body.add_child(count)
	for k in book.kitchens():
		var kid := str(k["id"])
		var open := book.kitchen_open(kid)
		var hl := UI.label(str(k["name"]) if open else "%s (needs %d ★)" % [str(k["name"]), int(k["stars"])], 22, Pal.INK, true)
		hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(hl)
		var grid := GridContainer.new()
		grid.name = "Recipes%s" % kid.to_pascal_case()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 10)
		grid.add_theme_constant_override("v_separation", 10)
		for r in book.recipes(kid):
			var box := UI.vbox(4)
			box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var got := book.best(str(r["id"]))
			var card := RecipeCard.new(r, got, lookup)
			card.name = "Recipe%s" % str(r["id"]).to_pascal_case()
			box.add_child(card)
			var nm := UI.label(str(r["name"]) if got > 0 else "? ? ?", 18, Pal.INK if got > 0 else Pal.INK_SOFT, true)
			nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			box.add_child(nm)
			grid.add_child(box)
		body.add_child(grid)
	var found := book.open_ingredients().size()
	body.add_child(UI.label("Food found: %d of %d" % [found, (book.db["kitchen"]["ingredients"] as Array).size()], 22, Pal.INK, true))
	var foods := GridContainer.new()
	foods.name = "Foods"
	foods.columns = 4
	foods.add_theme_constant_override("h_separation", 8)
	foods.add_theme_constant_override("v_separation", 8)
	var opened := book.open_ingredients()
	for g in book.db["kitchen"]["ingredients"]:
		foods.add_child(_food(g, opened.has(g)))
	body.add_child(foods)
	body.add_child(UI.label("Customers: %d of %d" % [book.open_robots().size(), (book.db["kitchen"]["robots"] as Array).size()], 22, Pal.INK, true))
	var bots := GridContainer.new()
	bots.name = "Robots"
	bots.columns = 2
	bots.add_theme_constant_override("h_separation", 8)
	bots.add_theme_constant_override("v_separation", 8)
	var met := book.open_robots()
	for rb in book.db["kitchen"]["robots"]:
		bots.add_child(_robot(rb, met.has(rb)))
	body.add_child(bots)


func _food(g: Dictionary, got: bool) -> Control:
	var c := FoodTile.new(g, got)
	c.name = "Food%s" % str(g["id"]).to_pascal_case()
	return c


func _robot(rb: Dictionary, got: bool) -> Control:
	var box := UI.vbox(2)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var t := RobotTile.new(rb, got)
	t.name = "Robot%s" % str(rb["id"]).to_pascal_case()
	box.add_child(t)
	box.add_child(UI.label(str(rb["name"]) if got else "? ? ?", 18, Pal.INK if got else Pal.INK_SOFT, true))
	return box


class FoodTile extends Control:
	var g: Dictionary
	var got: bool

	func _init(p_g: Dictionary, p_got: bool) -> void:
		g = p_g
		got = p_got
		custom_minimum_size = Vector2(70, 64)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		Draw.rounded_rect(self, Rect2(Vector2.ZERO, size), Pal.WHITE if got else Pal.COUNTER, 14.0)
		var w := size.x * 0.76
		var k := clampf(size.y * 0.45 / maxf(FoodArt.thickness(g, w), 1.0), 1.0, 3.0)
		FoodArt.layer(self, g, Vector2(size.x * 0.5, size.y * 0.5 + FoodArt.thickness(g, w, k) * 0.5), w, k, 0.0, 1.0, not got)


class RobotTile extends Control:
	var rb: Dictionary
	var got: bool
	var _t: float = 0.0

	func _init(p_rb: Dictionary, p_got: bool) -> void:
		rb = p_rb
		got = p_got
		custom_minimum_size = Vector2(120, 120)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(dt: float) -> void:
		_t += dt
		queue_redraw()

	func _draw() -> void:
		Draw.rounded_rect(self, Rect2(Vector2.ZERO, size), Pal.WHITE if got else Pal.COUNTER, 16.0)
		var s := minf(size.x, size.y) - 8.0
		var r := Rect2((size - Vector2(s, s)) * 0.5, Vector2(s, s))
		var shown := rb if got else {"color": "C9C2B6", "head": rb["head"]}
		RobotArt.draw(self, shown, r, "wait" if got else "sleepy", _t, App.reduced_motion() or not got)


func on_back() -> bool:
	App.go("home", {})
	return true
