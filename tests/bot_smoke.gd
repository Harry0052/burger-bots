extends Bot
## Play-test bot: plays Burger Bots with real touch events - ingredients
## dragged with a finger from the tray to the burger, a wobble, a drop on the
## tray and a drag off the screen that all go back (T03), the app sent to the
## background mid-burger, a wrong burger served and the robot's reason, Undo
## (T04), the fix (T05), a swipe up to serve, pause, a whole shift with its
## new kitchen, the results, the recipe book, challenge mode in the Rocket
## Galley, and the grown-ups gate in front of the settings, then "All sound
## off". On every screen, every piece of text is checked for size and
## contrast, every button is checked for size (T06), and no button anywhere
## leads out.
##   tools/run_bot.sh bot_smoke.gd <shots dir> 390x844

const MIN_PX := 16


func _shift() -> Shift:
	return App.current.get("shift")


func _lay() -> Dictionary:
	return App.current.get("lay")


func _card(id: String) -> Vector2:
	return ((App.current.get("_cards") as Dictionary)[id] as Control).get_global_rect().get_center()


func _plate() -> Vector2:
	return (_lay()["plate"] as Rect2).get_center()


func _text(node_name: String) -> String:
	var n := find(node_name)
	if n is Label:
		return (n as Label).text
	if n is Button:
		return (n as Button).text
	return ""


func _disk() -> Dictionary:
	var store := SaveStore.new(Save.store.path, Save.store.defaults, Progress.SAVE_VERSION)
	store.sanitize_fn = Progress.sanitize
	store.load_data()
	return store.data


func _audit_text(where: String) -> void:
	var small: PackedStringArray = []
	var faint: PackedStringArray = []
	var outward: PackedStringArray = []
	for n in App.get_tree().root.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or c.modulate.a < 0.5 or c.get_global_rect().size.x < 1.0:
			continue
		var text := ""
		if c is Label:
			text = (c as Label).text
		elif c is Button:
			text = (c as Button).text
		if text.strip_edges().is_empty():
			continue
		for w in ["www", "http", "Rate", "Buy", "Shop", "Share", "Website", "More games"]:
			if text.contains(w):
				outward.append(text.left(24))
		var px := c.get_theme_font_size("font_size")
		# the grown-ups' screens (behind the gate) may use ordinary sizes; the child's never go below 16 px
		var least := 13 if where in ["SettingsModal", "ParentGate"] else MIN_PX
		if px < least:
			small.append("'%s' %d px" % [text.left(24), px])
		var fg := c.get_theme_color("font_color")
		var ratio := _contrast(fg, _background(c))
		var need := 3.0 if px >= 19 else 4.5
		if ratio < need:
			faint.append("'%s' %.1f:1" % [text.left(24), ratio])
	expect(small.is_empty(), "%s: no text smaller than %d px %s" % [where, MIN_PX, ", ".join(small)])
	expect(faint.is_empty(), "%s: every text has enough contrast %s" % [where, ", ".join(faint)])
	expect(outward.is_empty(), "%s: nothing leads outside the game %s" % [where, ", ".join(outward)])


func _background(c: Control) -> Color:
	var node: Node = c
	while node != null:
		if node is Button:
			var sb := (node as Button).get_theme_stylebox("normal")
			if sb is StyleBoxFlat and (sb as StyleBoxFlat).bg_color.a > 0.5:
				return (sb as StyleBoxFlat).bg_color
		if node is PanelContainer:
			var sb := (node as PanelContainer).get_theme_stylebox("panel")
			if sb is StyleBoxFlat and (sb as StyleBoxFlat).bg_color.a > 0.5:
				return (sb as StyleBoxFlat).bg_color
		node = node.get_parent()
	return Pal.CREAM


static func _lum(c: Color) -> float:
	var f := func(v: float) -> float: return v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4)
	return 0.2126 * float(f.call(c.r)) + 0.7152 * float(f.call(c.g)) + 0.0722 * float(f.call(c.b))


static func _contrast(a: Color, b: Color) -> float:
	var la := _lum(a)
	var lb := _lum(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


func _screen() -> void:
	audit_layout(48.0)
	var where := App.screen_name if App.modal_count() == 0 else str(App.top_modal().name)
	_audit_text(where)
	_audit_targets(where)


## T06 on the real screen: every button and tray card a finger can press is at least 48 x 48.
func _audit_targets(where: String) -> void:
	var small: PackedStringArray = []
	var count := 0
	for n in App.get_tree().root.find_children("*Button", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or c.mouse_filter == Control.MOUSE_FILTER_IGNORE:
			continue
		if c is BaseButton and (c as BaseButton).disabled:
			continue
		count += 1
		var sz := c.get_global_rect().size
		if sz.x < 47.5 or sz.y < 47.5:
			small.append("%s %dx%d" % [c.name, int(sz.x), int(sz.y)])
	expect(small.is_empty() and count > 0, "%s: every button and card is at least 48 px (%d checked) %s" % [where, count, ", ".join(small)])


## A finger drags an ingredient from its card along to `to`, and lets go.
func _drag_food(id: String, to: Vector2, steps: int = 10) -> void:
	var from := _card(id)
	touch_down(from)
	await wait_frames(2)
	for k in steps:
		touch_move(from.lerp(to, (k + 1) / float(steps)))
		await wait_frames(1)
	touch_up(to)
	await wait(0.25)


func _swipe_serve() -> void:
	var p := _plate() + Vector2(0, 20)
	touch_down(p)
	await wait_frames(2)
	for k in 8:
		touch_move(p + Vector2(0, -15.0 * (k + 1)))
		await wait_frames(1)
	touch_up(p + Vector2(0, -120))
	await wait(0.2)


## Cooks the current order right, with real drags, and serves it with the button.
func _cook_and_serve() -> void:
	for id in _shift().want():
		await _drag_food(str(id), _plate())
	await tap_node("ServeButton")


func _wait_next(at: int) -> void:
	await wait_until(func() -> bool: return _shift().index() != at or _shift().finished() or find("KitchenModal") != null, 8.0)
	if find("KitchenModal") != null:
		await wait(0.5)
		_screen()
		await shot("new_kitchen")
		await tap_node("OkButton")
		await wait_until(func() -> bool: return _shift().index() != at or _shift().finished(), 8.0)
	await wait(0.4)


func run() -> void:
	step("cold start: home")
	await wait_state("HOME")
	await wait(0.8)
	_screen()
	expect(_text("PlayButton") == "PLAY", "a new player is offered PLAY")
	await shot("home")

	step("the first order, guided")
	await tap_node("PlayButton")
	await wait_screen("counter")
	await wait(0.8)
	_screen()
	expect(App.state == "TUTORIAL", "the first shift is guided")
	expect(not (App.current.get("_speech") as Label).text.is_empty(), "the robot says hello")
	await shot("first_order")
	await _drag_food("patty", _plate())
	expect(_shift().stack() == ["patty"], "a patty dragged onto the bun lands on it")
	await wait(0.1)
	await shot("patty_on")

	step("T03: accidental drags go back to the tray")
	var c0 := _card("cheese")
	touch_down(c0)
	await wait_frames(2)
	touch_move(c0 + Vector2(8, -10))
	await wait_frames(2)
	touch_up(c0 + Vector2(8, -10))
	await wait(0.3)
	expect(_shift().stack() == ["patty"], "a wobble on a card adds nothing")
	await _drag_food("cheese", _card("onion"))
	expect(_shift().stack() == ["patty"], "dropped back on the tray: nothing added")
	await _drag_food("cheese", Vector2(-40, _plate().y))
	expect(_shift().stack() == ["patty"], "dragged off the screen: nothing added")
	await _drag_food("cheese", (_lay()["robot"] as Rect2).get_center())
	expect(_shift().stack() == ["patty", "cheese"], "dropped on the robot: it still lands on the burger")

	step("the app goes to the background mid-burger")
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await wait(0.2)
	expect(_disk()["kitchen"]["shift"]["stack"] == ["patty", "cheese"], "the burger is on disk")

	step("T05: a wrong burger, and its reason")
	await _drag_food("tomato", _plate())
	await wait(0.3)
	await tap_node("ServeButton")
	await wait(0.5)
	expect(_shift().tries() == 1, "served wrong")
	expect(_shift().phase() == "order", "the order stays open")
	expect(_text("SpeechLabel").contains("Tomato"), "the robot says what's wrong: '%s'" % _text("SpeechLabel"))
	_screen()
	await shot("wrong_burger")

	step("T04: Undo takes it off")
	await tap_node("UndoButton")
	await wait(0.3)
	expect(_shift().stack() == ["patty", "cheese"], "Undo restores the burger exactly as it was")
	await _drag_food("lettuce", _plate())
	await wait(0.2)
	await _swipe_serve()
	expect(_shift().phase() == "served", "a swipe up serves the burger (T05: fixed)")
	await _wait_next(0)
	expect(App.state == "PLAYING", "the guide is done after the first burger")
	expect(Progress.book(Save.data).best("first_bite") == 1, "a fixed burger: one star")

	step("pause")
	await tap_node("PauseButton")
	expect(await wait_for("PauseModal") != null, "the pause menu")
	expect(get_tree().paused, "everything is frozen")
	await wait(0.3)
	_screen()
	await shot("pause")
	await tap_node("ResumeButton")
	await wait_until(func() -> bool: return App.state == "PLAYING", 3.0)
	await wait(0.3)

	step("the rest of the shift")
	for guard in 6:
		if _shift().finished():
			break
		var at := _shift().index()
		if at == 2:
			await _drag_food(str(_shift().want()[0]), _plate())
			await wait(0.6)
			_screen()
			await shot("steam_hearts")
			for id in _shift().want().slice(1):
				await _drag_food(str(id), _plate())
			await tap_node("ServeButton")
		else:
			await _cook_and_serve()
		await wait(0.9)
		if at == 3:
			await shot("served")
		await _wait_next(at)
	var res := await wait_for("ResultsModal", 8.0)
	expect(res != null, "the shift's results")
	await wait(0.5)
	_screen()
	await shot("results")
	var book := Progress.book(Save.data)
	expect(book.total_stars() == 9, "nine stars: one fixed burger, four perfect ones")
	expect(book.kitchen_open("rocket"), "the Rocket Galley opened")
	await tap_node("BookButton")
	await wait_screen("book")
	await wait(0.5)
	_screen()
	await shot("recipe_book")

	step("challenge mode in the Rocket Galley")
	await tap_node("HomeButton")
	await wait_screen("home")
	await wait(0.3)
	await tap_node("PlayButton")
	await wait_screen("kitchens")
	await wait(0.4)
	await tap_node("ChallengeButton")
	await wait_screen("kitchens")
	await wait(0.5)
	_screen()
	await shot("kitchens")
	await tap_node("KitchenRocketButton")
	await wait_screen("counter")
	await wait(0.8)
	expect(_shift().challenge() and _shift().kitchen_id() == "rocket", "a challenge shift in the Rocket Galley")
	expect(_shift().tray().size() == 9, "nine ingredients on the tray")
	await wait(2.0)
	expect(_shift().patience() < _shift().patience_full(), "the robot's battery runs down")
	_screen()
	await shot("rocket_challenge")
	await _cook_and_serve()
	await wait(0.4)
	expect(_shift().stars().size() == 1 and int(_shift().stars()[0]) == 2, "quick and right: two stars")

	step("the grown-ups gate, then all sound off")
	await tap_node("PauseButton")
	await wait_for("PauseModal")
	await wait(0.3)
	await tap_node("HomeButton")
	await wait_screen("home")
	await wait(0.4)
	expect(_text("PlayButton") == "CONTINUE", "the shift waits on the home screen")
	await tap_node("SettingsButton")
	var gate := await wait_for("ParentGate")
	expect(gate != null, "the settings ask a grown-up first")
	await wait(0.3)
	_screen()
	await tap_node("RightButton")
	expect(await wait_for("SettingsModal") != null, "the right answer opens the settings")
	await wait(0.4)
	var t := await wait_for("MuteAllToggle")
	if t != null:
		var sc := _scroll_parent(t)
		if sc != null:
			sc.ensure_control_visible(t)
			await wait(0.2)
		await tap(t.get_global_rect().get_center())
		await wait(0.2)
	expect(AudioServer.is_bus_mute(0), "'All sound off' silences everything")
	_screen()
	await shot("settings")
