extends Bot
## Captures the store-listing screenshots at full device resolution (portrait).
##   tools/run_bot.sh bot_store_shots.gd store/screenshots 430x932
## (Helpers here must not be named _start or _finish: those belong to Bot.)

const SIZE := Vector2i(1290, 2796)


func _shift() -> Shift:
	return App.current.get("shift")


func _card(id: String) -> Vector2:
	return ((App.current.get("_cards") as Dictionary)[id] as Control).get_global_rect().get_center()


func _plate() -> Vector2:
	return ((App.current.get("lay") as Dictionary)["plate"] as Rect2).get_center()


func _drag_food(id: String, to: Vector2) -> void:
	var from := _card(id)
	touch_down(from)
	await wait_frames(2)
	for k in 10:
		touch_move(from.lerp(to, (k + 1) / 10.0))
		await wait_frames(1)
	touch_up(to)
	await wait(0.25)


func run() -> void:
	await wait_state("HOME")
	await wait(1.5)
	await shot_hires("01_burgers_for_robots", SIZE)
	await tap_node("PlayButton")
	await wait_screen("counter")
	await wait(1.0)
	await shot_hires("02_read_the_picture_order", SIZE)
	await _drag_food("patty", _plate())
	# mid-drag: the cheese in the finger, with its name
	var from := _card("cheese")
	touch_down(from)
	await wait_frames(2)
	for k in 6:
		touch_move(from.lerp(_plate() + Vector2(0, -40), (k + 1) / 8.0))
		await wait_frames(1)
	await wait(0.2)
	await shot_hires("03_drag_and_stack", SIZE)
	touch_up(_plate())
	await wait(0.6)
	# a right ingredient: heart eyes and steam hearts
	await _drag_food("lettuce", _plate())
	await wait(0.15)
	await shot_hires("04_happy_steam_hearts", SIZE)
	await tap_node("ServeButton")
	await wait_until(func() -> bool: return _shift().index() == 1, 8.0)
	await wait(0.6)
	# a wrong burger: the robot says exactly what's wrong
	await _drag_food("patty", _plate())
	await _drag_food("lettuce", _plate())
	await _drag_food("lettuce", _plate())
	await tap_node("ServeButton")
	await wait(0.7)
	await shot_hires("05_mistakes_are_funny", SIZE)
	# a recipe book with a few pages, and a new kitchen
	var book := Progress.book(Save.data)
	for id in ["first_bite", "tomato_town", "double_cheese", "garden_stack", "diner_classic", "moon_egg", "pickle_rocket"]:
		book.record(id, 2)
	book.record("mushroom_orbit", 1)
	book.end_shift()
	Save.data["tutorial_complete"] = true
	Save.flush()
	App.go("book", {})
	await wait_screen("book")
	await wait(0.8)
	await shot_hires("06_a_recipe_scrapbook", SIZE)
	App.go("kitchens", {})
	await wait_screen("kitchens")
	await wait(0.8)
	await shot_hires("07_three_kitchens", SIZE)
	book.set_mode("challenge")
	book.start_shift("rocket", 11)
	Save.flush()
	App.go("counter", {})
	await wait_screen("counter")
	await wait(1.2)
	var want: Array = _shift().want()
	for i in mini(2, want.size()):
		await _drag_food(str(want[i]), _plate())
	await wait(2.0)
	await shot_hires("08_rocket_galley_challenge", SIZE)
