extends TestCase
## Boots the real main scene headless and walks the whole flow: BOOT -> HOME
## -> PLAY (the first shift starts straight away, guided: TUTORIAL) -> an
## ingredient -> the app closed and reopened mid-burger (the burger is still
## there: CONTINUE) -> a wrong serve, fixed -> pause and resume -> the whole
## shift -> RESULTS -> another shift -> the kitchens -> the recipe book -> the
## settings, behind the grown-ups gate -> reset.

var _main: Node


func _wait(cond: Callable, max_frames: int = 1800) -> bool:
	for i in max_frames:
		if cond.call():
			return true
		await tree.process_frame
	return bool(cond.call())


func _button(node_name: String) -> BaseButton:
	for n in tree.root.find_children(node_name, "BaseButton", true, false):
		if (n as BaseButton).is_visible_in_tree():
			return n
	return null


func _press(node_name: String) -> bool:
	var b := _button(node_name)
	if b == null or b.disabled:
		return false
	b.pressed.emit()
	await tree.process_frame
	return true


func _disk() -> Dictionary:
	var store := SaveStore.new(Save.path_override, Save.store.defaults, Progress.SAVE_VERSION)
	store.sanitize_fn = Progress.sanitize
	store.load_data()
	return store.data


func _boot() -> void:
	App.reset_for_tests()
	_main = (load("res://main.tscn") as PackedScene).instantiate()
	add(_main)


func _close_app() -> void:
	Save.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	_main.queue_free()
	await tree.process_frame
	await tree.process_frame
	App.reset_for_tests()


func _on(screen: String) -> bool:
	return await _wait(func() -> bool: return App.screen_name == screen and not App.transitioning)


func _shift() -> Shift:
	return App.current.get("shift")


## Drops an ingredient the way a finger does: pressed on its card, released over the plate.
func _drop(id: String) -> void:
	var lay: Dictionary = App.current.get("lay")
	var card: Control = (App.current.get("_cards") as Dictionary)[id]
	App.current.call("drag_begin", id, card.get_global_rect().get_center())
	App.current.call("drag_end", (lay["plate"] as Rect2).get_center())


func _cook_right() -> void:
	for id in _shift().want():
		_drop(str(id))


func test_full_screen_flow_and_state_machine() -> void:
	Save.path_override = temp_path("flow")
	App.clock.synthetic = true
	App.clock.reset()
	_boot()
	ok(await _wait(func() -> bool: return App.state == "HOME" and not App.transitioning), "boots to HOME")
	ok(App.state_log.has("BOOT>HOME"), "BOOT>HOME transition recorded")
	eq((_button("PlayButton") as Button).text, "PLAY", "a new player is offered PLAY")
	ok(await _press("PlayButton"), "PLAY")
	ok(await _on("counter"), "straight to the counter the first time")
	eq(App.state, "TUTORIAL", "the first shift is guided")
	eq(str(_shift().recipe()["id"]), "first_bite", "the gentlest order first")
	_drop("patty")
	eq(_shift().stack(), ["patty"], "a patty on the bun")
	eq(_disk()["kitchen"]["shift"]["stack"], ["patty"], "saved at once")

	# ---- closed mid-burger, reopened: CONTINUE
	await _close_app()
	_boot()
	ok(await _wait(func() -> bool: return App.state == "HOME" and not App.transitioning), "reopened")
	eq((_button("PlayButton") as Button).text, "CONTINUE", "the shift is waiting")
	ok(await _press("PlayButton"), "CONTINUE")
	ok(await _on("counter"), "back at the counter")
	eq(_shift().stack(), ["patty"], "the patty is still on the bun")

	# ---- a wrong burger, then fixed (T05)
	_drop("lettuce")
	App.current.call("do_serve")
	eq(_shift().tries(), 1, "a wrong serve")
	eq(_shift().phase(), "order", "the order is still open")
	ok(not (App.current.get("_speech") as Label).text.is_empty(), "the robot says what's wrong: '%s'" % (App.current.get("_speech") as Label).text)
	ok(await _press("UndoButton"), "Undo")
	eq(_shift().stack(), ["patty"], "the lettuce is off")
	_drop("cheese")
	_drop("lettuce")
	App.current.call("do_serve")
	ok(await _wait(func() -> bool: return _shift().index() == 1 or _shift().finished()), "served, and the next robot comes")
	eq(App.state, "PLAYING", "the guide is done after the first burger")
	eq(_disk()["kitchen"]["best"].get("first_bite", 0), 1, "one star (it was fixed), saved")

	# ---- pause freezes; resume
	App.pause()
	eq(App.state, "PAUSED", "paused")
	ok(tree.paused, "the scene tree is frozen")
	App.resume()
	ok(await _wait(func() -> bool: return App.state == "PLAYING"), "resumed")

	# ---- the rest of the shift, right first time
	var announced := false
	for guard in 8:
		if _shift().finished():
			break
		var at := _shift().index()
		_cook_right()
		App.current.call("do_serve")
		# the sixth star opens a kitchen mid-shift: its card waits for a tap
		await _wait(func() -> bool: return _shift().index() != at or _shift().finished() or (App.modal_count() > 0 and App.top_modal().name == "KitchenModal"), 2400)
		if App.modal_count() > 0 and App.top_modal().name == "KitchenModal":
			announced = true
			ok(await _press("OkButton"), "Yay! A new kitchen")
		ok(await _wait(func() -> bool: return _shift().index() != at or _shift().finished(), 2400), "order %d served" % (at + 1))
	ok(announced, "the new kitchen was announced, once")
	ok(await _wait(func() -> bool: return App.modal_count() > 0 and App.top_modal().name == "ResultsModal"), "the shift's results")
	eq(App.state, "RESULTS", "RESULTS state")
	eq(_shift().stars(), [1, 2, 2, 2, 2], "one star for the fixed burger, two for each perfect one")
	var book := Progress.book(Save.data)
	eq(book.total_stars(), 9, "nine stars in the book")
	ok(book.kitchen_open("rocket"), "the Rocket Galley opened")
	ok(await _press("AgainButton"), "another shift")
	ok(await _on("counter"), "a new shift")
	eq(_shift().index(), 0, "from the first order")

	# ---- the kitchens and the recipe book
	App.go("home", {})
	ok(await _on("home"), "home")
	ok(await _press("PlayButton"), "CONTINUE")
	ok(await _on("counter"), "the shift waits")
	App.go("kitchens", {})
	ok(await _on("kitchens"), "the kitchens")
	ok(_button("KitchenRocketButton") != null and not _button("KitchenRocketButton").disabled, "the Rocket Galley can be chosen")
	ok(_button("KitchenToyButton").disabled, "the Toy Factory is still locked")
	ok(await _press("ChallengeButton"), "challenge mode")
	ok(await _on("kitchens"), "kitchens again")
	eq(Progress.book(Save.data).mode(), "challenge", "challenge mode is saved")
	ok(await _press("KitchenRocketButton"), "the Rocket Galley")
	ok(await _wait(func() -> bool: return App.modal_count() > 0), "asks before ending the Diner shift")
	ok(await _press("ConfirmButton") or await _press("YesButton") or await _press("OkButton"), "yes, a new shift")
	ok(await _on("counter"), "the counter")
	eq(_shift().kitchen_id(), "rocket", "in the Rocket Galley")
	ok(_shift().challenge(), "in challenge mode")
	eq(_shift().tray().size(), 9, "nine ingredients on the tray")
	App.go("book", {})
	ok(await _on("book"), "the recipe book")
	ok((tree.root.find_children("BookCount", "Label", true, false)[0] as Label).text.begins_with("9 of 30"), "nine of thirty stars")

	# ---- settings ask a grown-up first
	App.go("home", {})
	ok(await _on("home"), "home")
	ok(await _press("SettingsButton"), "the gear")
	ok(await _wait(func() -> bool: return App.modal_count() > 0 and App.top_modal().name == "ParentGate"), "the grown-ups question comes first")
	ok(await _press("CancelButton"), "a child taps cancel")
	await _wait(func() -> bool: return App.modal_count() == 0)
	no(tree.root.find_children("SettingsModal", "", true, false).any(func(n: Node) -> bool: return (n as Control).is_visible_in_tree()), "and the settings never open")

	# ---- reset
	Save.reset_progress()
	book = Progress.book(Save.data)
	eq(book.total_stars(), 0, "no stars after a reset")
	no(book.has_shift(), "no shift after a reset")

	App.reset_for_tests()
	App.clock.synthetic = false
	App.clock.reset()
	Save.path_override = ""
