extends Screen
## Home: Bolt waving with a burger, one big PLAY button (CONTINUE when a shift
## is waiting), the recipe book, and a stars badge. The settings button asks a
## grown-up first.


class Hello extends Control:
	var _t: float = 0.0
	var robot: Dictionary
	var lookup: Callable

	func _init(r: Dictionary, p_lookup: Callable) -> void:
		robot = r
		lookup = p_lookup
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_EXPAND_FILL

	func _process(dt: float) -> void:
		_t += dt
		queue_redraw()

	func _draw() -> void:
		var s := minf(size.x, size.y)
		var r := Rect2(Vector2(size.x * 0.5 - s * 0.62, size.y - s), Vector2(s, s))
		RobotArt.draw(self, robot, r, "happy" if fmod(_t, 4.0) < 2.0 else "wait", _t, App.reduced_motion())
		# a big burger beside it
		var w := s * 0.42
		var base := Vector2(size.x * 0.5 + s * 0.3, size.y - s * 0.06)
		Draw.ellipse(self, base + Vector2(0, 4), Vector2(w * 0.62, w * 0.06), Draw.darken(Pal.PLATE, 0.1), 28)
		FoodArt.burger(self, ["patty", "cheese", "tomato", "lettuce"], lookup, base, w, 1.2, true, _t)


func _enter() -> void:
	App.set_state("HOME")
	Audio.play_music("theme")
	var book := Progress.book(Save.data)
	var bg := ColorRect.new()
	bg.color = Pal.CREAM
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var safe := UI.safe_area(16.0, 560.0)
	add_child(safe)
	var col := UI.vbox(12)
	safe.add_child(col)
	var top := UI.hbox(8)
	col.add_child(top)
	var badge := UI.badge("%d of %d ★" % [book.total_stars(), book.max_stars()], Pal.WHITE, Pal.INK, 18)
	badge.name = "ProgressBadge"
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(badge)
	top.add_child(UI.spacer(true))
	var settings := UI.icon_button("gear", 56.0, "secondary")
	settings.name = "SettingsButton"
	settings.pressed.connect(func() -> void: Panels.open_settings())
	top.add_child(settings)
	var logo := UI.vbox(0)
	logo.name = "Logo"
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(logo)
	logo.add_child(UI.snug(UI.fit(UI.title("BURGER", 56.0 / UI.text_scale, Pal.TOMATO_DEEP)), 0.8))
	logo.add_child(UI.snug(UI.fit(UI.title("BOTS", 56.0 / UI.text_scale, Pal.NAVY)), 0.8))
	col.add_child(Hello.new(book.robot("bolt"), func(id: String) -> Dictionary: return book.ingredient(id)))
	var cont := book.has_shift()
	var play := UI.button("CONTINUE" if cont else "PLAY", "primary", "play")
	play.name = "PlayButton"
	play.custom_minimum_size.y = 80
	play.pressed.connect(_play)
	col.add_child(play)
	Fx.rise_in(play, 0.05)
	var bk := UI.button("Recipe book", "secondary", "list")
	bk.name = "BookButton"
	bk.custom_minimum_size.y = 72
	bk.pressed.connect(func() -> void: App.go("book", {}))
	col.add_child(bk)


func _play() -> void:
	var book := Progress.book(Save.data)
	if book.has_shift():
		App.go("counter", {})
	elif book.open_kitchens().size() == 1 and not bool(Save.data["tutorial_complete"]):
		# the very first time: straight to the counter, no choices
		book.start_shift("diner")
		Save.flush()
		App.go("counter", {})
	else:
		App.go("kitchens", {})


func on_back() -> bool:
	return false
