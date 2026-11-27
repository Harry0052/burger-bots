extends Screen
## The counter. A robot shows the burger it wants on its order card. Drag
## ingredients from the big tray onto the bun - a drop anywhere above the tray
## lands on the burger, and a drag that ends on the tray or barely moves goes
## back (T03). Each right ingredient makes the robot's face light up with
## steam hearts; a wrong one gets a puzzled look straight away. Swipe the
## burger up to the robot, or tap Serve. A wrong burger gets a funny reaction
## and the exact reason, and stays on the plate to fix (T05); Undo takes the
## last ingredient off (T04). Five orders make a shift. Everything is saved as
## it happens, so a shift carries on after the app is closed.

var book: KitchenBook
var shift: Shift
var lay: Dictionary = {}
var face: String = "wait"
var face_left: float = 0.0
var busy: bool = false
var bad_index: int = -1
var help_card: String = ""
var idle: float = 0.0

var drag_id: String = ""
var drag_pos: Vector2 = Vector2.ZERO
var drag_start: Vector2 = Vector2.ZERO
var ghost_back: Dictionary = {}      # {"id", "from", "to", "t"}: a dropped-off ingredient flying home
var drop_t: float = 0.0              # the newest layer's fall, 1 -> 0
var serve_t: float = -1.0            # the served burger's flight, 0 -> 1
var shake_t: float = 0.0
var hearts: Array = []

var _t: float = 0.0
var _leaving: bool = false
var _stage: Stage
var _plate: PlateArea
var _ghost: Ghost
var _cards: Dictionary = {}
var _pause: KitButton
var _undo: KitButton
var _fix: KitButton
var _serve: KitButton
var _progress: Label
var _stars: Label
var _speech_box: PanelContainer
var _speech: Label
var _coach: Coach
var _lookup: Callable
var _k: float = 1.0
var _layer_rects: Array = []


# ---- drawn parts -------------------------------------------------------------------------------------------

## Everything that is painted: the kitchen, the robot, its order card, the plate and the burger.
class Stage extends Control:
	var screen: Variant

	func _init(p: Variant) -> void:
		screen = p
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		screen.draw_stage(self)


## The plate: a swipe up from it serves the burger.
class PlateArea extends Control:
	var screen: Variant
	var _from: Vector2 = Vector2.INF

	func _init(p: Variant) -> void:
		screen = p
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var e := event as InputEventMouseButton
			var g := get_global_rect().position + e.position
			if e.pressed:
				_from = g
			elif _from != Vector2.INF:
				screen.plate_swipe(_from, g)
				_from = Vector2.INF
			accept_event()


## A tray card: press and drag it to the burger.
class Card extends Control:
	var screen: Variant
	var g: Dictionary
	var _held: bool = false

	func _init(p: Variant, ingredient: Dictionary) -> void:
		screen = p
		g = ingredient
		mouse_filter = Control.MOUSE_FILTER_STOP
		tooltip_text = str(g["name"])

	func _gui_input(event: InputEvent) -> void:
		var at := Vector2.ZERO
		if event is InputEventMouse:
			at = get_global_rect().position + (event as InputEventMouse).position
		if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			if (event as InputEventMouseButton).pressed:
				_held = true
				screen.drag_begin(str(g["id"]), at)
			elif _held:
				_held = false
				screen.drag_end(at)
			accept_event()
		elif event is InputEventMouseMotion and _held:
			screen.drag_move(at)
			accept_event()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var lit: bool = screen.help_card == str(g["id"])
		Draw.rounded_rect(self, r, Pal.WHITE, 16.0)
		Draw.rounded_outline(self, r, Pal.BUN_DEEP if lit else Color(0, 0, 0, 0.12), 16.0, 4.0 if lit else 2.0)
		if lit and not App.reduced_motion():
			Draw.glow(self, r.get_center(), size.x * 0.5, Draw.alpha(Pal.BUN, 0.18 + 0.12 * sin(float(screen._t) * 6.0)), 16)
		if screen.drag_id == str(g["id"]):
			Draw.rounded_rect(self, r.grow(-3), Draw.alpha(Pal.COUNTER, 0.9), 14.0)
			return
		var w := size.x * 0.78
		var k := clampf(size.y * 0.5 / maxf(FoodArt.thickness(g, w), 1.0), 1.0, 3.0)
		FoodArt.layer(self, g, Vector2(size.x * 0.5, size.y * 0.5 + FoodArt.thickness(g, w, k) * 0.5), w, k, float(screen._t))


## The ingredient under the finger while it is dragged (or flying back to the tray), with its name.
class Ghost extends Control:
	var screen: Variant

	func _init(p: Variant) -> void:
		screen = p
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		screen.draw_ghost(self)


# ---- setup -------------------------------------------------------------------------------------------------

func _enter() -> void:
	book = Progress.book(Save.data)
	shift = book.shift()
	if shift == null:
		book.start_shift(str(screen_args.get("kitchen", "diner")))
		shift = book.shift()
	Save.flush()
	_lookup = func(id: String) -> Dictionary: return book.ingredient(id)
	App.set_state("TUTORIAL" if not bool(Save.data["tutorial_complete"]) else "PLAYING")
	Audio.play_music("theme")
	_stage = Stage.new(self)
	_stage.name = "Stage"
	add_child(_stage)
	_plate = PlateArea.new(self)
	_plate.name = "Plate"
	add_child(_plate)
	_pause = UI.icon_button("pause", 56.0, "secondary")
	_pause.name = "PauseButton"
	_pause.pressed.connect(func() -> void: App.pause())
	add_child(_pause)
	var chip := UI.card(8.0, Pal.WHITE, false)
	chip.name = "ProgressChip"
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progress = UI.label("", 20, Pal.INK, true)
	_progress.name = "ProgressLabel"
	chip.add_child(_progress)
	add_child(chip)
	var stars := UI.card(8.0, Pal.WHITE, false)
	stars.name = "StarsChip"
	stars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stars = UI.label("", 20, Pal.INK, true)
	_stars.name = "StarsLabel"
	stars.add_child(_stars)
	add_child(stars)
	_undo = UI.button("Undo", "secondary", "undo")
	_undo.name = "UndoButton"
	_undo.pressed.connect(do_undo)
	add_child(_undo)
	_fix = UI.button("Fix it", "secondary", "bulb")
	_fix.name = "FixButton"
	_fix.pressed.connect(do_fix)
	add_child(_fix)
	_serve = UI.button("Serve", "primary", "arrow_up")
	_serve.name = "ServeButton"
	_serve.pressed.connect(do_serve)
	add_child(_serve)
	for g in shift.tray():
		var c := Card.new(self, g)
		c.name = "Card%sButton" % str(g["id"]).to_pascal_case()
		add_child(c)
		_cards[str(g["id"])] = c
	_speech_box = UI.card(10.0, Pal.WHITE, true)
	_speech_box.name = "SpeechBubble"
	_speech_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speech = UI.label("", 20, Pal.INK, true)
	_speech.name = "SpeechLabel"
	_speech.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_speech_box.add_child(_speech)
	add_child(_speech_box)
	_ghost = Ghost.new(self)
	_ghost.name = "Ghost"
	add_child(_ghost)
	_coach = Coach.new()
	_coach.max_width = 250.0
	_coach.font_size = 20.0
	_coach.bubble_color = Pal.WHITE
	_coach.text_color = Pal.INK
	add_child(_coach)
	resized.connect(_layout)
	_layout()
	if shift.finished():
		_show_results.call_deferred()
	else:
		_greet()
	_refresh()


func _layout() -> void:
	if shift == null or shift.s.is_empty():
		return
	lay = CounterLayout.rects(size, App.safe_margins(), shift.tray().size())
	_place(_pause, lay["pause"])
	_place(get_node("ProgressChip"), lay["progress"])
	_place(get_node("StarsChip"), lay["book"])
	_place(_undo, lay["undo"])
	_place(_fix, lay["fix"])
	_place(_serve, lay["serve"])
	var cards: Array = lay["cards"]
	var i := 0
	for g in shift.tray():
		_place(_cards[str(g["id"])], cards[i])
		i += 1
	_place(_plate, lay["plate"])
	var plate: Rect2 = lay["plate"]
	_speech_box.position = Vector2(plate.position.x + 8, plate.position.y)
	_speech_box.size = Vector2(plate.size.x - 16, 0)
	_speech_box.custom_minimum_size = Vector2(plate.size.x - 16, 0)
	# the burger's scale is fixed for the shift (so it doesn't shrink as it grows): room for the kitchen's
	# tallest order and one more layer; only a taller burger than that is drawn smaller
	var tallest: Array = []
	for r in book.recipes(shift.kitchen_id()):
		var st: Array = (r["stack"] as Array) + ["patty"]
		if FoodArt.burger_height(st, _lookup, 100.0, 1.0, true) > FoodArt.burger_height(tallest, _lookup, 100.0, 1.0, true):
			tallest = st
	_k = clampf(_fit_k(tallest), 0.35, 1.3)


## The scale at which a burger with these layers (and its lid) fits on the plate, below the speech bubble.
func _fit_k(layers: Array) -> float:
	var plate: Rect2 = lay["plate"]
	var h := FoodArt.burger_height(layers, _lookup, _burger_w(), 1.0, true)
	return (plate.size.y - 56.0) / maxf(h, 1.0)


func _place(c: Control, r: Rect2) -> void:
	c.position = r.position
	c.size = r.size
	c.custom_minimum_size = r.size


func _burger_w() -> float:
	var plate: Rect2 = lay["plate"]
	return minf(plate.size.x * 0.62, 280.0)


func _refresh() -> void:
	if shift == null or shift.s.is_empty():
		return
	_progress.text = "Order %d of %d" % [mini(shift.index() + 1, shift.count()), shift.count()]
	_stars.text = "%d ★" % book.total_stars()
	_undo.disabled = not shift.can_undo() or busy
	_fix.visible = shift.help_ready() and not busy
	_serve.disabled = busy or shift.phase() != "order"
	_speech_box.visible = not _speech.text.is_empty()
	if App.state == "TUTORIAL":
		help_card = shift.next_needed()
	for c in _cards.values():
		(c as Control).queue_redraw()


func _greet() -> void:
	var lines: Dictionary = book.db["kitchen"]["lines"][str(shift.robot()["kind"])]
	var greet: Array = lines["greet"]
	say(str(greet[(shift.index() + book.total_stars()) % greet.size()]), "wait")


var speech_left: float = 0.0


## The robot speaks. `stay` keeps the words up until the next action (a wrong burger's reason);
## anything else fades after a few seconds, so a growing burger is never hidden for long.
func say(text: String, p_face: String = "", secs: float = 1.6, stay: bool = false) -> void:
	speech_left = -1.0 if stay else 3.5
	_speech.text = text
	_speech_box.visible = not text.is_empty()
	if not p_face.is_empty():
		face = p_face
		face_left = secs


# ---- dragging ----------------------------------------------------------------------------------------------

func drag_begin(id: String, at: Vector2) -> void:
	if busy or _leaving or shift.phase() != "order" or App.is_paused():
		return
	drag_id = id
	drag_start = at
	drag_pos = at
	idle = 0.0
	Audio.play("tap", -4.0)
	_refresh()


func drag_move(at: Vector2) -> void:
	if drag_id.is_empty():
		return
	drag_pos = at


func drag_end(at: Vector2) -> void:
	if drag_id.is_empty():
		return
	var id := drag_id
	drag_id = ""
	var tn: Dictionary = GameData.db()["tuning"]
	var where := CounterLayout.resolve_drag(drag_start, at, lay["drop"], size, float(tn["drag_min"]))
	if where == "drop":
		var r := shift.add(id)
		if bool(r["ok"]):
			_dropped(id, bool(r["good"]))
		else:
			if str(r["why"]) == "full":
				say("That's tall enough! Serve it, or take one off.", "hmm")
				Audio.play("boing", -6.0)
			_fly_home(id, at)
	else:
		_fly_home(id, at)
	_refresh()


## A drag that's cancelled (the app goes to the background, two fingers...) goes back to the tray.
func drag_cancel() -> void:
	if drag_id.is_empty():
		return
	_fly_home(drag_id, drag_pos)
	drag_id = ""
	_refresh()


func _fly_home(id: String, from: Vector2) -> void:
	if not _cards.has(id):
		return
	ghost_back = {"id": id, "from": from, "to": (_cards[id] as Control).get_global_rect().get_center(), "t": 0.0}
	Audio.play("back", -8.0)


func _dropped(id: String, good: bool) -> void:
	drop_t = 0.0 if App.reduced_motion() else 1.0
	bad_index = -1
	Audio.play("drop", -2.0)
	App.haptic(12)
	if good:
		# the signature: a happy face and steam hearts for every right ingredient
		face = "love"
		face_left = 1.1
		_hearts(3)
		Audio.play("chime", -6.0, 1.0 + 0.06 * shift.stack().size())
		_speech.text = ""
	else:
		face = "hmm"
		face_left = 1.4
		var g := book.ingredient(id)
		var lines: Dictionary = book.db["kitchen"]["lines"][str(shift.robot()["kind"])]
		var check := RecipeValidator.compare(shift.stack(), shift.want())
		# say what's wrong only when it's already certain (something extra, or too many)
		if str(check.get("kind", "")) in ["extra", "too_many"]:
			say("%s %s" % [str(lines["oops"]), RecipeValidator.message(check, book.names(), book.plurals())], "hmm")
		else:
			say("Hmm? Not the %s yet..." % str(g["name"]), "hmm")
	Save.flush()


func _hearts(n: int) -> void:
	var at := RobotArt.mouth_point(shift.robot(), lay["robot"]) - Vector2(0, (lay["robot"] as Rect2).size.y * 0.35)
	for i in (1 if App.reduced_motion() else n):
		hearts.append({"p": at + Vector2(randf_range(-20, 20), 0), "v": Vector2(randf_range(-18, 18), -randf_range(50, 80)), "life": 1.2, "s": randf_range(12, 18)})


# ---- buttons -----------------------------------------------------------------------------------------------

func do_undo() -> void:
	if busy or not shift.undo():
		return
	bad_index = -1
	idle = 0.0
	Audio.play("back")
	face = "wait"
	_speech.text = ""
	Save.flush()
	_refresh()


func do_fix() -> void:
	if busy or not shift.fix_it():
		return
	bad_index = -1
	Audio.play("unlock", -4.0)
	say("There! Now what's next?", "happy")
	Save.flush()
	_refresh()


func plate_swipe(from: Vector2, to: Vector2) -> void:
	if CounterLayout.is_serve_swipe(from, to, lay["plate"], float(GameData.db()["tuning"]["serve_swipe"])):
		do_serve()


func do_serve() -> void:
	if busy or _leaving or shift.phase() != "order":
		return
	idle = 0.0
	var r := shift.serve()
	match str(r["result"]):
		"empty":
			say(str(r["message"]), "hmm")
			Audio.play("boing", -6.0)
		"wrong":
			var lines: Dictionary = book.db["kitchen"]["lines"][str(shift.robot()["kind"])]
			say("%s %s" % [str(lines["oops"]), str(r["message"])], "oops", 1.6, true)
			bad_index = int(r["check"]["index"])
			shake_t = 0.0 if App.reduced_motion() else 0.5
			Audio.play("boing")
			App.haptic(30)
			# show what to do next: take the wrong part off, or add the missing one
			help_card = shift.next_needed()
			if help_card.is_empty():
				Fx.punch(_fix if shift.help_ready() else _undo, 0.15)
			Save.flush()
		"perfect", "fixed":
			_served(r)
	_refresh()


func _served(r: Dictionary) -> void:
	busy = true
	bad_index = -1
	help_card = ""
	_coach.hide_hint()
	if App.state == "TUTORIAL":
		Save.data["tutorial_complete"] = true
		App.set_state("PLAYING")
	Save.flush()
	var lines: Dictionary = book.db["kitchen"]["lines"][str(shift.robot()["kind"])]
	var pick: Array = lines["perfect" if str(r["result"]) == "perfect" else "fixed"]
	serve_t = 0.0
	Audio.play("zip", -4.0)
	var fly := 0.05 if App.reduced_motion() else 0.7
	await get_tree().create_timer(fly).timeout
	if not is_inside_tree():
		return
	face = "chomp"
	face_left = 0.7
	Audio.play("pop")
	await get_tree().create_timer(0.0 if App.reduced_motion() else 0.6).timeout
	if not is_inside_tree():
		return
	serve_t = -1.0
	var perfect := str(r["result"]) == "perfect"
	say(str(pick[shift.index() % pick.size()]), "love" if perfect else "happy", 1.6)
	_hearts(8 if perfect else 3)
	Audio.play("win" if perfect else "coin")
	App.haptic(40)
	var star_at := (lay["robot"] as Rect2).get_center()
	Fx.float_text(self, star_at, "+%d ★" % int(r["stars"]), Pal.BUN_DEEP, 34.0, 60.0, Pal.WHITE)
	_refresh()
	if not (r["opened"] as Array).is_empty():
		await get_tree().create_timer(0.9).timeout
		if not is_inside_tree():
			return
		await _announce(r["opened"])
	await get_tree().create_timer(float(GameData.db()["tuning"]["next_order_delay"])).timeout
	if not is_inside_tree() or _leaving:
		return
	_next()


func _next() -> void:
	busy = false
	if shift.next_order():
		Save.flush()
		face = "wait"
		_greet()
		Audio.play("bellring", -6.0)
		_refresh()
	else:
		Save.flush()
		_refresh()
		_show_results()


## A kitchen opened: who and what came with it.
func _announce(opened: Array) -> void:
	for kid in opened:
		var k := book.kitchen(str(kid))
		var m := KitModal.new("A new kitchen!", false, 380.0)
		m.name = "KitchenModal"
		m.add(UI.title(str(k["name"]), 30, Pal.INK))
		var news: PackedStringArray = []
		for g in book.ingredients_for(str(kid)):
			if str(g["kitchen"]) == str(kid):
				news.append(str(g["name"]))
		var bots: PackedStringArray = []
		for rb in book.robots_for(str(kid)):
			if str(rb["kitchen"]) == str(kid):
				bots.append(str(rb["name"]))
		var l := UI.body("New food: %s.\nNew customer: %s!" % [", ".join(news), ", ".join(bots)], 19, Pal.INK)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		m.add(l)
		m.add_button("Yay!", "primary", "ok", Callable(), "star")
		Audio.play("unlock")
		App.push_modal(m)
		await m.closed


func _show_results() -> void:
	if not is_inside_tree() or App.modal_count() > 0 and App.top_modal().name == "ResultsModal":
		return
	App.set_state("RESULTS")
	var m := KitModal.new("Shift done!", false, 380.0)
	m.name = "ResultsModal"
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	for v in shift.stars():
		var cell := UI.badge("★".repeat(int(v)), Pal.COUNTER, Pal.INK, 20)
		row.add_child(cell)
	m.add(row)
	var total := UI.label("%d stars this shift" % shift.shift_stars(), 22, Pal.INK, true)
	total.name = "ShiftStars"
	m.add(total)
	var all := UI.body("Your recipe book has %d of %d stars." % [book.total_stars(), book.max_stars()], 18, Pal.INK_SOFT)
	all.name = "BookStars"
	all.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	m.add(all)
	var nxt := _next_goal()
	if not nxt.is_empty():
		var g := UI.body(nxt, 18, Pal.INK_SOFT)
		g.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		m.add(g)
	m.add_button("Another shift", "primary", "again", Callable(), "retry")
	m.add_button("Recipe book", "secondary", "book", Callable(), "list")
	m.add_button("Home", "ghost", "home", Callable(), "home")
	Audio.play("win", -4.0)
	App.push_modal(m)
	var res: String = await m.closed
	var kid := shift.kitchen_id()
	# from here the shift may end: stop drawing and ticking it while the screen fades out
	_leaving = true
	match res:
		"again":
			book.start_shift(kid)
			Save.flush()
			App.go("counter", {"kitchen": kid})
		"book":
			book.end_shift()
			Save.flush()
			App.go("book", {})
		_:
			book.end_shift()
			Save.flush()
			App.go("home", {})


func _next_goal() -> String:
	for k in book.kitchens():
		if not book.kitchen_open(str(k["id"])):
			return "%d more stars open the %s." % [int(k["stars"]) - book.total_stars(), str(k["name"])]
	return ""


# ---- pause / leave -----------------------------------------------------------------------------------------

func restart() -> void:
	drag_cancel()
	shift.restart_order()
	bad_index = -1
	help_card = ""
	face = "wait"
	_greet()
	Save.flush()
	_refresh()


func leave_to_home() -> void:
	if _leaving:
		return
	_leaving = true
	drag_cancel()
	Save.flush()
	App.go("home", {})


func on_back() -> bool:
	if not drag_id.is_empty():
		drag_cancel()
		return true
	return false


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		drag_cancel()
		if Save != null and shift != null:
			Save.flush()


# ---- every frame -------------------------------------------------------------------------------------------

func _live() -> bool:
	return shift != null and not shift.s.is_empty() and not _leaving


func _process(delta: float) -> void:
	_t += delta
	if not _live():
		return
	if speech_left > 0.0:
		speech_left -= delta
		if speech_left <= 0.0:
			_speech.text = ""
			_speech_box.visible = false
	if face_left > 0.0:
		face_left -= delta
		if face_left <= 0.0:
			face = "wait"
	if shift != null and shift.tick(delta):
		say("My battery is low... I'll still wait!", "sleepy", 2.0)
		Audio.play("warning", -10.0)
	if shift != null and shift.challenge() and shift.patience() <= 0.0 and face == "wait":
		face = "sleepy"
	drop_t = maxf(0.0, drop_t - delta * 5.0)
	shake_t = maxf(0.0, shake_t - delta)
	if serve_t >= 0.0:
		serve_t = minf(1.0, serve_t + delta / 0.7)
	if not ghost_back.is_empty():
		ghost_back["t"] = float(ghost_back["t"]) + delta / 0.18
		if float(ghost_back["t"]) >= 1.0:
			ghost_back = {}
	for h in hearts:
		h["p"] = (h["p"] as Vector2) + (h["v"] as Vector2) * delta + Vector2(sin(_t * 4.0 + float(h["s"])) * 0.6, 0)
		h["life"] = float(h["life"]) - delta
	hearts = hearts.filter(func(h: Dictionary) -> bool: return float(h["life"]) > 0.0)
	# a gentle nudge in junior mode: after a while with nothing happening, the next card glows
	if shift != null and shift.phase() == "order" and drag_id.is_empty() and not busy:
		idle += delta
		if App.state != "TUTORIAL" and not shift.challenge() and idle > float(GameData.db()["tuning"]["hint_after"]) and help_card.is_empty():
			help_card = shift.next_needed()
			_refresh()
	_update_coach()
	_stage.queue_redraw()
	_ghost.queue_redraw()
	if not help_card.is_empty() and _cards.has(help_card):
		(_cards[help_card] as Control).queue_redraw()


func _update_coach() -> void:
	if App.state != "TUTORIAL" or busy or App.modal_count() > 0 or shift.phase() != "order" or not drag_id.is_empty():
		_coach.hide_hint()
		return
	var need := shift.next_needed()
	var plate_c := (lay["plate"] as Rect2).get_center()
	if not need.is_empty() and _cards.has(need):
		var card_c := (_cards[need] as Control).get_global_rect().get_center()
		_coach.gap = maxf(40.0, card_c.y - (lay["plate"] as Rect2).position.y - 40.0)
		_speech_box.visible = false
		_coach.path_to = plate_c
		_coach.show_hint("Drag the %s onto the bun!" % str(book.ingredient(need)["name"]), (_cards[need] as Control).get_global_rect().get_center(), "path", "above")
	elif shift.good_layers() == shift.want().size() and shift.stack().size() == shift.want().size():
		_coach.gap = 40.0
		_coach.path_to = RobotArt.mouth_point(shift.robot(), lay["robot"])
		_coach.show_hint("Swipe it up to %s!" % str(shift.robot()["name"]), plate_c + Vector2(0, 30), "path", "below")
	else:
		_coach.hide_hint()


# ---- drawing -----------------------------------------------------------------------------------------------

func _kitchen() -> Dictionary:
	return book.kitchen(shift.kitchen_id())


func draw_stage(ci: CanvasItem) -> void:
	if lay.is_empty() or shift == null or shift.s.is_empty():
		return
	var k := _kitchen()
	var wall := Color(str(k["wall"]))
	var floor_c := Color(str(k["floor"]))
	var trim := Color(str(k["trim"]))
	var plate: Rect2 = lay["plate"]
	var tray: Rect2 = lay["tray"]
	ci.draw_rect(Rect2(Vector2.ZERO, size), wall)
	_decor(ci, str(k["id"]), wall, trim, plate.position.y)
	# the counter top behind the plate, and the tray shelf
	var counter_y := plate.position.y + plate.size.y * 0.72
	ci.draw_rect(Rect2(0, counter_y, size.x, size.y - counter_y), floor_c)
	ci.draw_rect(Rect2(0, counter_y, size.x, 8), Draw.darken(floor_c, 0.15))
	Draw.rounded_rect(ci, tray.grow(8.0), Draw.alpha(Pal.WHITE, 0.35), 20.0)
	# the robot, waiting, and its order card
	var robot := shift.robot()
	var battery := shift.patience() / maxf(shift.patience_full(), 0.01) if shift.challenge() else -1.0
	RobotArt.draw(ci, robot, lay["robot"], face, _t, App.reduced_motion(), battery)
	_order_card(ci, lay["order"])
	# the plate and the burger
	var w := _burger_w()
	var base := Vector2(plate.get_center().x, plate.end.y - 22.0)
	if shake_t > 0.0:
		base.x += sin(_t * 50.0) * 6.0 * shake_t
	Draw.ellipse(ci, base + Vector2(0, 6), Vector2(w * 0.66, 16), Draw.darken(Pal.PLATE, 0.12), 32)
	Draw.ellipse(ci, base + Vector2(0, 2), Vector2(w * 0.62, 13), Pal.PLATE, 32)
	if serve_t >= 0.0:
		# the lid goes on, then the burger flies to the robot
		var mouth := RobotArt.mouth_point(robot, lay["robot"])
		var f := clampf((serve_t - 0.25) / 0.75, 0.0, 1.0)
		var p := base.lerp(mouth + Vector2(0, 30), f * f)
		var sc := lerpf(1.0, 0.35, f)
		if f < 1.0:
			FoodArt.burger(ci, shift.stack(), _lookup, p, w * sc, minf(_k, _fit_k(shift.stack())), true, _t)
	else:
		_draw_burger(ci, base, w)
	for h in hearts:
		Draw.heart(ci, h["p"], float(h["s"]), Draw.alpha(Pal.HEART, clampf(float(h["life"]), 0.0, 1.0)))
	# Undo glows after a wrong burger whose top must come off
	if bad_index >= 0 and shift.next_needed().is_empty() and not busy:
		var ur: Rect2 = lay["fix"] if shift.help_ready() else lay["undo"]
		Draw.rounded_outline(ci, ur.grow(5.0), Draw.alpha(Pal.BUN_DEEP, 0.6 + 0.4 * sin(_t * 6.0)), 20.0, 4.0)


func _draw_burger(ci: CanvasItem, base: Vector2, w: float) -> void:
	_layer_rects.clear()
	var y := base.y
	var k := minf(_k, _fit_k(shift.stack()))
	y -= FoodArt.layer(ci, FoodArt.bun(false), Vector2(base.x, y), w, k, _t)
	var st := shift.stack()
	for i in st.size():
		var g := book.ingredient(str(st[i]))
		var at := Vector2(base.x, y)
		if i == st.size() - 1 and drop_t > 0.0:
			at.y -= drop_t * drop_t * 120.0
		var h := FoodArt.layer(ci, g, at, w, k, _t)
		_layer_rects.append(Rect2(base.x - w * 0.55, at.y - h, w * 1.1, h))
		y -= h * 0.92
	# after a wrong serve: point at the layer that's wrong (or where something is missing)
	if bad_index >= 0:
		var r: Rect2
		if bad_index < _layer_rects.size():
			r = _layer_rects[bad_index]
		else:
			r = Rect2(base.x - w * 0.55, y - 14, w * 1.1, 14)
		Draw.rounded_outline(ci, r.grow(4.0), Pal.TOMATO_DEEP, 8.0, 3.0)
		var q := Vector2(r.end.x + 22, r.get_center().y)
		ci.draw_circle(q, 16.0, Pal.TOMATO_DEEP)
		if UI.font_bold != null:
			Draw.text(ci, UI.font_bold, q + Vector2(0, 1), "?", 22, Pal.WHITE)


## The order card: the burger the robot wants, as a picture, with a tick beside each layer already right.
func _order_card(ci: CanvasItem, r: Rect2) -> void:
	Draw.shadow(ci, r, 18.0)
	Draw.rounded_rect(ci, r, Pal.WHITE, 18.0)
	Draw.rounded_outline(ci, r, Pal.NAVY, 18.0, 3.0)
	# the bubble's tail, pointing at the robot
	var tail_y := r.position.y + r.size.y * 0.35
	ci.draw_colored_polygon(PackedVector2Array([Vector2(r.position.x + 2, tail_y - 10), Vector2(r.position.x - 12, tail_y), Vector2(r.position.x + 2, tail_y + 10)]), Pal.NAVY)
	var want := shift.want()
	var w := minf(r.size.x * 0.62, 150.0)
	var full := FoodArt.burger_height(want, _lookup, w, 1.0, true)
	var k := clampf((r.size.y - 28.0) / maxf(full, 1.0), 0.3, 1.6)
	var base := Vector2(r.position.x + r.size.x * 0.42, r.end.y - 14.0)
	var y := base.y
	y -= FoodArt.layer(ci, FoodArt.bun(false), Vector2(base.x, y), w, k, _t)
	var good := shift.good_layers()
	for i in want.size():
		var g := book.ingredient(str(want[i]))
		var h := FoodArt.layer(ci, g, Vector2(base.x, y), w, k, _t)
		var mid := Vector2(base.x + w * 0.5 + 18.0, y - h * 0.5)
		if i < good:
			ci.draw_circle(mid, 11.0, Pal.LETTUCE_DEEP)
			ci.draw_polyline(PackedVector2Array([mid + Vector2(-5, 0), mid + Vector2(-1, 4), mid + Vector2(5, -4)]), Pal.WHITE, 2.5, true)
		elif i == good and good == shift.stack().size():
			Draw.triangle(ci, mid + Vector2(-7, 0), mid + Vector2(5, -7), mid + Vector2(5, 7), Pal.BUN_DEEP)
		y -= h * 0.92
	FoodArt.layer(ci, FoodArt.bun(true), Vector2(base.x, y + 2.0), w * 1.02, k, _t)


func _decor(ci: CanvasItem, kid: String, wall: Color, trim: Color, below: float) -> void:
	match kid:
		"diner":
			# a checkered band and a sunny window
			var sq := 22.0
			for i in int(size.x / sq) + 1:
				ci.draw_rect(Rect2(i * sq, below - sq * 1.5, sq, sq * 0.5), trim if i % 2 == 0 else Pal.WHITE)
		"rocket":
			for i in 3:
				var c := Vector2(size.x * (0.2 + i * 0.3), below - 40.0)
				ci.draw_circle(c, 18.0, Draw.lighten(wall, 0.15))
				ci.draw_circle(c, 13.0, Color("101827"))
				ci.draw_circle(c + Vector2(-4, -3), 2.0, Pal.WHITE)
				ci.draw_circle(c + Vector2(5, 4), 1.5, trim)
		"toy":
			for i in 5:
				var c := Vector2(size.x * (0.1 + i * 0.2), below - 34.0)
				Draw.regular_polygon(ci, c, 14.0, 8, Draw.alpha(trim, 0.35), _t * 0.3 * (1 if i % 2 == 0 else -1))
				ci.draw_circle(c, 6.0, wall)


func draw_ghost(ci: CanvasItem) -> void:
	if lay.is_empty() or not _live():
		return
	var id := drag_id
	var at := drag_pos
	if id.is_empty() and not ghost_back.is_empty():
		id = str(ghost_back["id"])
		var f := clampf(float(ghost_back["t"]), 0.0, 1.0)
		at = (ghost_back["from"] as Vector2).lerp(ghost_back["to"], f)
	if id.is_empty():
		return
	var g := book.ingredient(id)
	var w := _burger_w() * 0.8
	var k := maxf(_k, 0.8)
	# held a little above the finger, so the finger doesn't hide it
	var p := at + Vector2(0, -36)
	FoodArt.layer(ci, g, p, w, k, _t, 0.95)
	if drag_id == id and UI.font_bold != null:
		var lbl := str(g["name"])
		var tw := UI.font_bold.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		var br := Rect2(p.x - tw * 0.5 - 10, p.y - FoodArt.thickness(g, w, k) - 40, tw + 20, 30)
		Draw.rounded_rect(ci, br, Pal.NAVY, 12.0)
		Draw.text(ci, UI.font_bold, br.get_center() + Vector2(0, 1), lbl, 18, Pal.WHITE)
