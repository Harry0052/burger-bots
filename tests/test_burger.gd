extends TestCase
## The rules: the blueprint tests (T01 the validator respects order and
## quantity, T02 duplicate ingredients, T03 an accidental drag goes back to the
## tray, T04 Undo restores the list, T05 wrong orders recover, T06 touch
## targets of at least 48 dp) plus stars and unlocks once, challenge patience,
## save repair and random stress.

const SCREENS := [Vector2(360, 640), Vector2(390, 844), Vector2(430, 932), Vector2(768, 1024), Vector2(1024, 1366), Vector2(375, 667)]
const INSETS := [{}, {"top": 59.0, "bottom": 34.0}, {"top": 24.0, "bottom": 48.0, "left": 0.0, "right": 0.0}]


func _book(state: Dictionary = {}) -> KitchenBook:
	return KitchenBook.new(GameData.db(), state)


func _all_open() -> KitchenBook:
	var b := _book()
	for r in b.recipes():
		b.record(str(r["id"]), 2)
	return b


## Plays one order right: every ingredient, then serve.
func _cook(sh: Shift) -> Dictionary:
	for id in sh.want():
		sh.add(str(id))
	return sh.serve()


# ---- T01 ----------------------------------------------------------------------------------------------------

func test_t01_the_validator_respects_order_and_quantity() -> void:
	var want := ["patty", "cheese", "lettuce"]
	ok(RecipeValidator.compare(["patty", "cheese", "lettuce"], want)["ok"], "the exact burger is right")
	var cases := [
		[["patty", "lettuce", "cheese"], "order", 1, "cheese"],
		[["cheese", "patty", "lettuce"], "order", 0, "patty"],
		[["patty", "cheese"], "missing", 2, "lettuce"],
		[["patty", "cheese", "lettuce", "tomato"], "extra", 3, "tomato"],
		[["patty", "cheese", "cheese", "lettuce"], "too_many", 2, "cheese"],
		[["patty", "onion", "lettuce"], "extra", 1, "onion"],
		[[], "empty", 0, ""],
	]
	for c in cases:
		var r := RecipeValidator.compare(c[0], want)
		no(bool(r["ok"]), "%s is not %s" % [str(c[0]), str(want)])
		eq(str(r["kind"]), str(c[1]), "%s: the reason is '%s'" % [str(c[0]), str(c[1])])
		eq(int(r["index"]), int(c[2]), "%s: it points at layer %d" % [str(c[0]), int(c[2])])
		eq(str(r["item"]), str(c[3]), "%s: about the %s" % [str(c[0]), str(c[3])])
	# every authored recipe accepts itself and rejects every reordering of itself
	for rec in _book().recipes():
		var st: Array = rec["stack"]
		ok(RecipeValidator.compare(st.duplicate(), st)["ok"], "%s: its own stack is right" % str(rec["id"]))
		var rev := st.duplicate()
		rev.reverse()
		if rev != st:
			no(bool(RecipeValidator.compare(rev, st)["ok"]), "%s: upside down is wrong" % str(rec["id"]))
		no(bool(RecipeValidator.compare(st.slice(0, st.size() - 1), st)["ok"]), "%s: one short is wrong" % str(rec["id"]))


func test_t01_every_reason_is_said_plainly() -> void:
	var b := _book()
	var want := ["patty", "cheese", "cheese"]
	var msgs := {}
	for st in [["patty", "cheese"], ["patty", "cheese", "cheese", "cheese"], ["patty", "tomato", "cheese", "cheese"], ["cheese", "patty", "cheese"], [], ["cheese", "cheese"]]:
		var r := RecipeValidator.compare(st, want)
		var m := RecipeValidator.message(r, b.names(), b.plurals())
		ok(not m.is_empty() and m.length() <= 48, "a short, specific reason: '%s'" % m)
		msgs[str(r["kind"])] = m
	eq(msgs.get("too_few", ""), "I need two Cheeses!", "too few cheeses")
	eq(msgs.get("too_many", ""), "Just two Cheeses, please!", "too many cheeses")
	eq(msgs.get("extra", ""), "No Tomato in mine!", "an extra tomato")
	eq(msgs.get("order", ""), "The Patty goes first, on the bun!", "the patty first")
	eq(msgs.get("missing", ""), "I'm missing the Patty!", "a missing patty")


# ---- T02 ----------------------------------------------------------------------------------------------------

func test_t02_duplicate_ingredients_are_counted() -> void:
	var dup := ["patty", "cheese", "patty", "cheese", "pickles", "tomato"]
	ok(RecipeValidator.compare(dup.duplicate(), dup)["ok"], "two patties and two cheeses, interleaved, are right")
	var r := RecipeValidator.compare(["patty", "patty", "cheese", "cheese", "pickles", "tomato"], dup)
	eq(str(r["kind"]), "order", "the same things in the wrong order")
	eq(int(r["index"]), 1, "...from the second layer")
	r = RecipeValidator.compare(["patty", "cheese", "cheese", "pickles", "tomato"], dup)
	eq(str(r["kind"]), "too_few", "one patty short")
	eq(int(r["n"]), 2, "needs two")
	r = RecipeValidator.compare(["patty", "cheese", "patty", "cheese", "patty", "pickles", "tomato"], dup)
	eq(str(r["kind"]), "too_many", "one patty too many")
	eq(int(r["index"]), 4, "points at the third patty")
	# the shift's live "good so far" check counts duplicates too
	var b := _all_open()
	var sh := b.start_shift("rocket", 3)
	while str(sh.recipe()["id"]) != "pickle_rocket":
		_cook(sh)
		sh.next_order()
	sh.add("patty")
	ok(bool(sh.add("pickles")["good"]), "the first pickles are right")
	ok(bool(sh.add("pickles")["good"]), "and so are the second")
	no(bool(sh.add("pickles")["good"]), "a third is not")


# ---- T03 ----------------------------------------------------------------------------------------------------

func test_t03_an_accidental_drag_goes_back_to_the_tray() -> void:
	for v in SCREENS:
		var l := CounterLayout.rects(v, {}, 12)
		var drop: Rect2 = l["drop"]
		var card: Rect2 = (l["cards"] as Array)[0]
		var plate: Rect2 = l["plate"]
		var s := card.get_center()
		eq(CounterLayout.resolve_drag(s, plate.get_center(), drop, v, 24.0), "drop", "%s: dragged onto the burger: it lands" % str(v))
		eq(CounterLayout.resolve_drag(s, (l["robot"] as Rect2).get_center(), drop, v, 24.0), "drop", "%s: dropped on the robot: it still lands (the target is big)" % str(v))
		eq(CounterLayout.resolve_drag(s, s + Vector2(10, -12), drop, v, 24.0), "return", "%s: a wobble on the card goes back" % str(v))
		eq(CounterLayout.resolve_drag(s, (l["cards"] as Array)[5].get_center(), drop, v, 24.0), "return", "%s: dropped on the tray: back to the tray" % str(v))
		eq(CounterLayout.resolve_drag(s, Vector2(-30, plate.get_center().y), drop, v, 24.0), "return", "%s: off the screen: back to the tray" % str(v))
		eq(CounterLayout.resolve_drag(s, Vector2(v.x * 0.5, 10.0), drop, v, 24.0), "return", "%s: up on the status bar: back to the tray" % str(v))
	# a returned drag changes nothing: only "drop" ever adds
	var b := _book()
	var sh := b.start_shift("diner", 1)
	eq(sh.stack(), [], "nothing on the bun until something is dropped")


# ---- T04 ----------------------------------------------------------------------------------------------------

func test_t04_undo_restores_the_list() -> void:
	var b := _all_open()
	var sh := b.start_shift("toy", 5)
	var seen: Array = [[]]
	for id in ["patty", "jelly", "gear", "gear", "avocado"]:
		sh.add(id)
		seen.append(sh.stack().duplicate())
	# take everything back, one step at a time: each step is exactly the list before it
	for i in range(seen.size() - 1, 0, -1):
		ok(sh.undo(), "undo %d" % i)
		eq(sh.stack(), seen[i - 1], "after undo %d the burger is exactly as it was" % i)
	no(sh.undo(), "nothing left to undo")
	# a wrong serve doesn't change the burger, so Undo after it takes off the last ingredient
	sh.add("onion")
	var r := sh.serve()
	eq(str(r["result"]), "wrong", "an onion alone is wrong")
	eq(sh.stack(), ["onion"], "the wrong burger stays on the plate")
	ok(sh.undo(), "undo after a wrong serve")
	eq(sh.stack(), [], "and the plate is clear again")
	# Fix it is undoable too
	sh.add("patty")
	sh.add("onion")
	sh.add("tomato")
	var before := sh.stack().duplicate()
	sh.s["tries"] = 2
	ok(sh.fix_it(), "Fix it")
	eq(sh.stack(), sh.want().slice(0, sh.stack().size()), "Fix it keeps only the part that's right")
	ok(sh.undo(), "undo the fix")
	eq(sh.stack(), before, "and the burger is back as it was")


# ---- T05 ----------------------------------------------------------------------------------------------------

func test_t05_wrong_orders_recover() -> void:
	var b := _book()
	var sh := b.start_shift("diner", 1)
	eq(sh.mode(), "junior", "a new player starts in junior mode")
	# the wrong burger, served three times: never a lock-out
	for i in 3:
		sh.add("tomato")
		var r := sh.serve()
		eq(str(r["result"]), "wrong", "wrong burger %d" % (i + 1))
		eq(sh.phase(), "order", "still the same order, still open")
		sh.undo()
	ok(sh.tries() == 3, "three tries counted")
	ok(sh.next_needed() != "", "and the next ingredient to add is known (for the hint)")
	var r2 := _cook(sh)
	eq(str(r2["result"]), "fixed", "then the right burger is accepted")
	eq(int(r2["stars"]), 1, "for one star")
	eq(b.best(str(sh.recipe()["id"])), 1, "recorded in the recipe book")
	ok(sh.next_order(), "and the shift moves on")
	# perfect is right first time
	var r3 := _cook(sh)
	eq(str(r3["result"]), "perfect", "right first time")
	eq(int(r3["stars"]), 2, "for two stars")
	# an empty serve isn't a wrong try
	sh.next_order()
	eq(str(sh.serve()["result"]), "empty", "an empty plate isn't served")
	eq(sh.tries(), 0, "and isn't counted as a wrong try")
	# help appears after two wrong tries with something to take off
	sh.add("onion")
	sh.serve()
	no(sh.help_ready(), "no help after one try")
	sh.serve()
	ok(sh.help_ready(), "Fix it is offered after two")
	ok(sh.fix_it(), "Fix it takes the wrong part off")
	no(sh.help_ready(), "and there's nothing left to fix")


func test_t05_every_order_of_every_kitchen_can_be_finished_after_mistakes() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2020
	var b := _book()
	for k in b.kitchens():
		for mode in ["junior", "challenge"]:
			var bb := _all_open()
			bb.set_mode(mode)
			var sh := bb.start_shift(str(k["id"]), rng.randi())
			var orders := 0
			while not sh.finished():
				# a few random wrong drops and serves first
				for j in rng.randi_range(0, 4):
					sh.add(str(sh.tray()[rng.randi_range(0, sh.tray().size() - 1)]["id"]))
					if rng.randf() < 0.4:
						sh.serve()
				# then fix it the way a child would: undo back to the good part, then add the rest
				while sh.good_layers() < sh.stack().size():
					sh.undo()
				var guard := 0
				while sh.next_needed() != "" and guard < 20:
					sh.add(sh.next_needed())
					guard += 1
				var r := sh.serve()
				ok(str(r["result"]) in ["perfect", "fixed"], "%s %s order %d is served" % [str(k["id"]), mode, orders + 1])
				orders += 1
				sh.next_order()
			eq(orders, 5, "%s %s: five orders" % [str(k["id"]), mode])


# ---- T06 ----------------------------------------------------------------------------------------------------

func test_t06_touch_targets_are_at_least_48_dp_and_never_overlap() -> void:
	for v in SCREENS:
		for inset in INSETS:
			for n in [5, 9, 12]:
				var l := CounterLayout.rects(v, inset, n)
				var t := CounterLayout.targets(l)
				var safe := Rect2(float(inset.get("left", 0.0)), float(inset.get("top", 0.0)), v.x - float(inset.get("left", 0.0)) - float(inset.get("right", 0.0)), v.y - float(inset.get("top", 0.0)) - float(inset.get("bottom", 0.0)))
				var small := 0
				var overlap := 0
				var outside := 0
				for i in t.size():
					var a: Rect2 = t[i]
					if a.size.x < 48.0 or a.size.y < 48.0:
						small += 1
					if not safe.encloses(a):
						outside += 1
					for j in range(i + 1, t.size()):
						if a.intersects(t[j]):
							overlap += 1
				var tag := "%dx%d %s %d foods" % [int(v.x), int(v.y), str(inset), n]
				eq(small, 0, "%s: every button and card is at least 48 x 48" % tag)
				eq(overlap, 0, "%s: none overlap" % tag)
				eq(outside, 0, "%s: all inside the safe area" % tag)
				ok((l["plate"] as Rect2).size.y >= 120.0, "%s: room for the burger (%d px)" % [tag, int((l["plate"] as Rect2).size.y)])
				ok(not (l["drop"] as Rect2).intersects(l["tray"]), "%s: the drop zone stops at the tray" % tag)


# ---- progress ----------------------------------------------------------------------------------------------

func test_stars_count_once_and_kitchens_open_once() -> void:
	var b := _book()
	eq(b.open_kitchens().size(), 1, "one kitchen at the start")
	eq(b.open_ingredients().size(), 5, "five ingredients")
	eq(b.open_robots().size(), 2, "two robots")
	var r := b.record("first_bite", 1)
	eq(int(r["new_stars"]), 1, "first serve: a star")
	r = b.record("first_bite", 1)
	eq(int(r["new_stars"]), 0, "the same again: nothing new")
	r = b.record("first_bite", 2)
	eq(int(r["new_stars"]), 1, "perfect later: one more")
	eq(b.total_stars(), 2, "two stars in all")
	var opened: Array = []
	for id in ["tomato_town", "double_cheese"]:
		opened.append_array(b.record(id, 2)["opened"])
	eq(opened, ["rocket"], "six stars open the Rocket Galley, once")
	eq(b.open_ingredients().size(), 9, "nine ingredients")
	eq(b.open_robots().size(), 3, "three robots")
	opened.clear()
	for rec in b.recipes():
		opened.append_array(b.record(str(rec["id"]), 2)["opened"])
	eq(opened, ["toy"], "and the Toy Factory opens later, once")
	eq(b.total_stars(), b.max_stars(), "every recipe perfect: every star")
	eq(b.open_ingredients().size(), 12, "all twelve ingredients")
	eq(b.open_robots().size(), 4, "all four robots")
	ok(b.recipes().size() >= 10, "at least ten recipes")


## Regression: the save repair (run on every save) dropped the last order's stars once a shift was done.
func test_a_finished_shift_keeps_every_star_through_a_save() -> void:
	var b := _book()
	var sh := b.start_shift("diner", 1)
	while not sh.finished():
		_cook(sh)
		sh.next_order()
	eq(sh.stars().size(), 5, "five orders, five star entries")
	Progress.sanitize({"kitchen": b.s})
	eq(sh.stars().size(), 5, "still five after the save repair")
	eq(sh.shift_stars(), 10, "ten stars this shift")


func test_a_served_order_rewards_once() -> void:
	var b := _book()
	var sh := b.start_shift("diner", 1)
	var r := _cook(sh)
	eq(str(r["result"]), "perfect", "served")
	var r2 := sh.serve()
	eq(str(r2["result"]), "ignored", "serving again in the same frame does nothing")
	eq(sh.stars().size(), 1, "one entry")
	eq(b.total_stars(), 2, "two stars, not four")
	no(bool(sh.add("cheese")["ok"]), "nothing can be added to a served burger")
	no(sh.undo(), "or undone")


func test_challenge_patience_runs_down_and_still_waits() -> void:
	var b := _book()
	b.set_mode("challenge")
	var sh := b.start_shift("diner", 9)
	ok(sh.challenge(), "challenge mode")
	var full := sh.patience()
	gt(full, 20.0, "time enough for a small child")
	var ran_out := false
	for i in int(full * 10.0) + 20:
		if sh.tick(0.1):
			ran_out = true
	ok(ran_out, "the battery runs down")
	eq(sh.phase(), "order", "the robot still waits")
	var r := _cook(sh)
	eq(str(r["result"]), "fixed", "served after the battery ran down")
	eq(int(r["stars"]), 1, "one star, not two")
	sh.next_order()
	near(sh.patience(), sh.patience_full(), 0.001, "the next robot has a full battery")
	# junior mode: no timer at all
	var j := _book().start_shift("diner", 9)
	for i in 10000:
		j.tick(1.0)
	eq(j.patience(), j.patience_full(), "junior mode never runs down")
	eq(str(_cook(j)["result"]), "perfect", "and right first time is always perfect")


func test_shifts_are_planned_fairly() -> void:
	var b := _all_open()
	for k in b.kitchens():
		for mode in ["junior", "challenge"]:
			b.set_mode(mode)
			var sh := b.start_shift(str(k["id"]), 77)
			eq(sh.count(), 5, "%s %s: five orders" % [str(k["id"]), mode])
			var ids: Array = sh.s["orders"]
			var uniq := {}
			for id in ids:
				uniq[id] = true
			eq(uniq.size(), 5, "%s %s: five different recipes" % [str(k["id"]), mode])
			var bots: Array = sh.s["robots"]
			for i in range(1, bots.size()):
				ne(bots[i], bots[i - 1], "%s %s: a different robot each time" % [str(k["id"]), mode])
			for id in ids:
				for g in b.recipe(str(id))["stack"]:
					ok(sh.tray().any(func(t: Dictionary) -> bool: return str(t["id"]) == str(g)), "%s: every ingredient is on the tray" % str(id))
	var j := _book().start_shift("diner", 1)
	eq(str(j.recipe()["id"]), "first_bite", "the very first order is the gentlest")


# ---- save --------------------------------------------------------------------------------------------------

func test_a_damaged_save_is_repaired() -> void:
	var junk := {"best": {"first_bite": 7, "nope": 2, "tomato_town": "x", "double_cheese": NAN},
		"served": {"first_bite": -3, "garden_stack": 2},
		"mode": "turbo", "shifts_started": -5,
		"shift": {"kitchen": "diner", "mode": "junior", "orders": ["first_bite", "tomato_town", "double_cheese", "garden_stack", "diner_classic"],
			"robots": ["bolt", "dotty", "bolt", "dotty", "bolt"], "index": 2.0, "stack": ["patty", "jelly", 4, "cheese"],
			"history": "x", "tries": NAN, "patience": -4, "stars": [2, 9], "phase": "boiling"}}
	var b := KitchenBook.new(GameData.db(), junk)
	eq(b.best("first_bite"), 2, "stars clamped to 2")
	eq(b.s["best"].has("nope"), false, "unknown recipes dropped")
	eq(b.s["best"].has("tomato_town"), false, "a non-number dropped")
	eq(b.s["best"].has("double_cheese"), false, "NaN dropped")
	eq(b.s["served"].has("first_bite"), false, "negative counts dropped")
	eq(b.mode(), "junior", "an unknown mode becomes junior")
	eq(int(b.s["shifts_started"]), 0, "negative counter reset")
	ok(b.has_shift(), "a mostly-good shift is kept")
	var sh := b.shift()
	eq(sh.index(), 2, "at the third order")
	eq(sh.stack(), ["patty", "cheese"], "only real tray ingredients stay on the burger")
	eq(sh.phase(), "order", "a nonsense phase becomes 'order'")
	eq(sh.tries(), 0, "a NaN try count becomes 0")
	eq(sh.stars(), [2, 2], "one star entry per order already served, each 1 or 2")
	# a shift in a locked kitchen, or with unknown recipes, is dropped
	var bad := KitchenBook.new(GameData.db(), {"shift": {"kitchen": "toy", "orders": ["wobble_burger"], "robots": ["chomp"], "index": 0}})
	no(bad.has_shift(), "a shift in a locked kitchen is dropped")
	var bad2 := KitchenBook.new(GameData.db(), {"shift": {"kitchen": "diner", "orders": ["moon_egg"], "robots": ["bolt"], "index": 0}})
	no(bad2.has_shift(), "a shift with another kitchen's recipe is dropped")
	# repair is in place: a live shift keeps working on the same dictionary
	var live := _book()
	var s2 := live.start_shift("diner", 1)
	s2.add("patty")
	Progress.sanitize({"kitchen": live.s})
	s2.add("cheese")
	eq(live.s["shift"]["stack"], ["patty", "cheese"], "the save still sees the live burger after a repair")


func test_random_stress_never_breaks_a_shift() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for round in 6:
		var b := _all_open()
		b.set_mode("challenge" if round % 2 == 1 else "junior")
		var k: Dictionary = b.kitchens()[round % 3]
		var sh := b.start_shift(str(k["id"]), rng.randi())
		var stars_before := b.total_stars()
		for step in 3000:
			match rng.randi_range(0, 6):
				0, 1, 2:
					sh.add(str(sh.tray()[rng.randi_range(0, sh.tray().size() - 1)]["id"]))
				3:
					sh.undo()
				4:
					sh.serve()
				5:
					sh.next_order()
				6:
					if rng.randf() < 0.3:
						sh.fix_it()
					sh.tick(rng.randf_range(0.0, 3.0))
			if sh.stack().size() > int(GameData.db()["tuning"]["max_stack"]):
				fail("the burger grew past the limit")
				break
			if sh.index() >= sh.count() or sh.index() < 0:
				fail("the order index left the shift")
				break
			if sh.finished():
				break
		ok(Shift.valid(b, sh.s), "round %d: the shift state is still valid" % round)
		le(sh.stars().size(), sh.count(), "round %d: at most one star entry per order" % round)
		eq(b.total_stars(), stars_before, "round %d: stars never exceed each recipe's best" % round)


func test_nothing_in_the_game_leads_outside_it() -> void:
	var banned := ["shell_open", "OS.execute", "create_process", "HTTPRequest", "HTTPClient", "http://", "https://", "JavaScriptBridge", "request_permission", "StreamPeerTCP", "WebSocket"]
	var found: PackedStringArray = []
	for dir in ["res://scripts", "res://kit"]:
		for f in _scripts(dir):
			var text := FileAccess.get_file_as_string(f)
			for w in banned:
				if text.contains(w):
					found.append("%s: %s" % [f, w])
	eq(found, PackedStringArray(), "no script opens links, other apps, the network or permissions")
	ok(FileAccess.get_file_as_string("res://scripts/core/main.gd").contains("\"gate_settings\": true"), "settings sit behind the grown-ups gate")
	no(FileAccess.get_file_as_string("res://export_presets.cfg").contains("permissions/internet=true"), "the Android build asks for no internet permission")


func _scripts(dir: String) -> Array:
	var out: Array = []
	var d := DirAccess.open(dir)
	if d == null:
		return out
	for f in d.get_files():
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for sub in d.get_directories():
		out += _scripts(dir.path_join(sub))
	return out


func test_every_sound_can_be_switched_off() -> void:
	Save.path_override = temp_path("mute")
	Save.setup(Progress.DEFAULTS, Progress.SAVE_VERSION, Callable(), Progress.sanitize)
	Save.set_setting("mute_all", true)
	load("res://scripts/core/main.gd").call("apply_mute")
	ok(AudioServer.is_bus_mute(0), "'All sound off' mutes the master bus")
	Save.set_setting("mute_all", false)
	load("res://scripts/core/main.gd").call("apply_mute")
	no(AudioServer.is_bus_mute(0), "and back on")
