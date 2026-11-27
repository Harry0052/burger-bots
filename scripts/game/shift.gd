class_name Shift
extends RefCounted
## One shift at the counter: five orders, each from a robot (OrderGenerator).
## The burger is a list of ingredient ids, bottom to top (IngredientStack). An
## ingredient dropped on goes on top; Undo takes the last change back,
## restoring the list exactly (T04). Serving compares the burger with the order
## (RecipeValidator). A wrong burger stays on the plate with the reason, ready
## to fix - there is no limit and no lock-out (T05) - and after two wrong
## tries a "Fix it" help takes it back to the part that was right. A right
## burger earns 2 stars if it was right first time (and, in challenge mode,
## before the robot's battery ran down), else 1; the stars are recorded in the
## scrapbook exactly once per order. Everything lives in `s`, the "shift"
## dictionary in the save, so a shift carries on after the app is closed.

var book: KitchenBook
var s: Dictionary
var events: Array[Dictionary] = []


func _init(p_book: KitchenBook, state: Dictionary) -> void:
	book = p_book
	s = state


## A new shift's state: the kitchen's recipes, gentlest first in junior mode, shuffled in challenge mode.
static func plan(b: KitchenBook, kitchen_id: String, mode: String, seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var pool: Array = b.recipes(kitchen_id).duplicate()
	if mode == "challenge":
		for i in range(pool.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tmp: Variant = pool[i]
			pool[i] = pool[j]
			pool[j] = tmp
	else:
		# stable sort by length: the shortest orders first
		var idx := range(pool.size())
		idx.sort_custom(func(x: int, y: int) -> bool:
			var lx := (pool[x]["stack"] as Array).size()
			var ly := (pool[y]["stack"] as Array).size()
			return lx < ly or (lx == ly and x < y))
		pool = idx.map(func(i: int) -> Dictionary: return pool[i])
	var n := mini(int(b.t.get("orders_per_shift", 5)), pool.size())
	var orders: Array = []
	for i in n:
		orders.append(str(pool[i % pool.size()]["id"]))
	var bots: Array = b.robots_for(kitchen_id).map(func(r: Dictionary) -> String: return str(r["id"]))
	var start := rng.randi_range(0, bots.size() - 1)
	var robots: Array = []
	for i in n:
		robots.append(str(bots[(start + i) % bots.size()]))
	var st := {"kitchen": kitchen_id, "mode": mode, "orders": orders, "robots": robots, "index": 0,
		"stack": [], "history": [], "tries": 0, "patience": 0.0, "stars": [], "phase": "order"}
	st["patience"] = _patience_for(b, str(orders[0]))
	return st


static func _patience_for(b: KitchenBook, recipe_id: String) -> float:
	return float(b.t.get("patience_base", 30)) + float(b.t.get("patience_per_item", 7)) * (b.recipe(recipe_id).get("stack", []) as Array).size()


## Is a loaded shift usable? Repairs what it can (in place); false if it can't be trusted.
static func valid(b: KitchenBook, st: Dictionary) -> bool:
	if not b.kitchen_open(str(st.get("kitchen", ""))):
		return false
	var orders: Variant = st.get("orders")
	var robots: Variant = st.get("robots")
	if typeof(orders) != TYPE_ARRAY or typeof(robots) != TYPE_ARRAY or (orders as Array).is_empty() or (orders as Array).size() != (robots as Array).size():
		return false
	for id in orders:
		if b.recipe(str(id)).is_empty() or str(b.recipe(str(id))["kitchen"]) != str(st["kitchen"]):
			return false
	var allowed: Array = b.robots_for(str(st["kitchen"])).map(func(r: Dictionary) -> String: return str(r["id"]))
	for id in robots:
		if not allowed.has(str(id)):
			return false
	if not (st.get("mode") in ["junior", "challenge"]):
		st["mode"] = "junior"
	if not (typeof(st.get("index")) in [TYPE_INT, TYPE_FLOAT]) or not is_finite(float(st["index"])):
		return false
	st["index"] = clampi(int(st["index"]), 0, (orders as Array).size())
	var tray: Array = b.ingredients_for(str(st["kitchen"])).map(func(g: Dictionary) -> String: return str(g["id"]))
	var max_n := int(b.t.get("max_stack", 8))
	if typeof(st.get("stack")) != TYPE_ARRAY:
		st["stack"] = []
	var clean: Array = []
	for id in st["stack"]:
		if tray.has(str(id)) and clean.size() < max_n:
			clean.append(str(id))
	(st["stack"] as Array).assign(clean)
	if typeof(st.get("history")) != TYPE_ARRAY:
		st["history"] = []
	var hist: Array = []
	for h in st["history"]:
		if typeof(h) == TYPE_ARRAY and (h as Array).all(func(id: Variant) -> bool: return tray.has(str(id))) and (h as Array).size() <= max_n:
			hist.append((h as Array).map(func(id: Variant) -> String: return str(id)))
	(st["history"] as Array).assign(hist.slice(maxi(0, hist.size() - int(b.t.get("undo_depth", 20)))))
	if not (typeof(st.get("tries")) in [TYPE_INT, TYPE_FLOAT]) or not is_finite(float(st["tries"])):
		st["tries"] = 0
	st["tries"] = clampi(int(st["tries"]), 0, 99)
	if not (typeof(st.get("patience")) in [TYPE_INT, TYPE_FLOAT]) or not is_finite(float(st["patience"])):
		st["patience"] = 0.0
	st["patience"] = clampf(float(st["patience"]), 0.0, 600.0)
	if typeof(st.get("stars")) != TYPE_ARRAY:
		st["stars"] = []
	var stars: Array = []
	for v in st["stars"]:
		stars.append(clampi(int(v) if typeof(v) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(v)) else 1, 1, 2))
	# one entry per order already served, no more
	var served := int(st["index"]) + (1 if st.get("phase") in ["served", "done"] else 0)
	while stars.size() < mini(served, (orders as Array).size()):
		stars.append(1)
	(st["stars"] as Array).assign(stars.slice(0, mini(served, (orders as Array).size())))
	if not (st.get("phase") in ["order", "served", "done"]):
		st["phase"] = "order"
	if int(st["index"]) >= (orders as Array).size():
		st["index"] = (orders as Array).size() - 1
		st["phase"] = "done"
	return true


# ---- reading ---------------------------------------------------------------------------------

func kitchen_id() -> String:
	return str(s["kitchen"])


func mode() -> String:
	return str(s["mode"])


func index() -> int:
	return int(s["index"])


func count() -> int:
	return (s["orders"] as Array).size()


func phase() -> String:
	return str(s["phase"])


func recipe() -> Dictionary:
	return book.recipe(str(s["orders"][index()]))


func robot() -> Dictionary:
	return book.robot(str(s["robots"][index()]))


func want() -> Array:
	return recipe()["stack"]


func stack() -> Array:
	return s["stack"]


func tries() -> int:
	return int(s["tries"])


func stars() -> Array:
	return s["stars"]


func patience() -> float:
	return float(s["patience"])


func patience_full() -> float:
	return _patience_for(book, str(s["orders"][index()]))


func challenge() -> bool:
	return mode() == "challenge"


func finished() -> bool:
	return phase() == "done"


func tray() -> Array:
	return book.ingredients_for(kitchen_id())


## How many layers from the bottom are right so far.
func good_layers() -> int:
	return RecipeValidator.correct_prefix(stack(), want())


## The ingredient that should go on next, while everything so far is right ("" otherwise).
func next_needed() -> String:
	var n := good_layers()
	if n == stack().size() and n < want().size():
		return str(want()[n])
	return ""


func can_undo() -> bool:
	return phase() == "order" and not (s["history"] as Array).is_empty()


func help_ready() -> bool:
	return phase() == "order" and tries() >= int(book.t.get("help_after_wrong", 2)) and good_layers() < stack().size()


# ---- acting ----------------------------------------------------------------------------------

func _remember() -> void:
	var h: Array = s["history"]
	h.append(stack().duplicate())
	while h.size() > int(book.t.get("undo_depth", 20)):
		h.pop_front()


## Drops an ingredient on top. Returns {"ok": bool, "why": "" | full | phase | unknown, "good": bool}.
func add(id: String) -> Dictionary:
	if phase() != "order":
		return {"ok": false, "why": "phase", "good": false}
	if not tray().any(func(g: Dictionary) -> bool: return str(g["id"]) == id):
		return {"ok": false, "why": "unknown", "good": false}
	if stack().size() >= int(book.t.get("max_stack", 8)):
		return {"ok": false, "why": "full", "good": false}
	_remember()
	stack().append(id)
	# a "good" drop is the next one the order asks for, on a burger that's right so far
	var good := good_layers() == stack().size()
	events.append({"type": "add", "item": id, "good": good})
	return {"ok": true, "why": "", "good": good}


## Takes the last change back: the burger is exactly as it was before it (T04).
func undo() -> bool:
	if not can_undo():
		return false
	var prev: Array = (s["history"] as Array).pop_back()
	stack().assign(prev)
	events.append({"type": "undo"})
	return true


## "Fix it": takes the burger back to the part that matches the order (undoable).
func fix_it() -> bool:
	if phase() != "order" or good_layers() >= stack().size():
		return false
	_remember()
	stack().assign(stack().slice(0, good_layers()))
	events.append({"type": "fixed"})
	return true


## Patience runs down in challenge mode only (and only while the scene tree runs: pause freezes it).
## Returns true on the frame it runs out.
func tick(delta: float) -> bool:
	if not challenge() or phase() != "order" or patience() <= 0.0:
		return false
	s["patience"] = maxf(0.0, patience() - delta)
	if patience() <= 0.0:
		events.append({"type": "battery_low"})
		return true
	return false


## Serves the burger. Returns {"result": empty|wrong|perfect|fixed|ignored, "check": {...}, "stars": n,
## "new_stars": n, "opened": [kitchen ids], "message": text}.
func serve() -> Dictionary:
	if phase() != "order":
		return {"result": "ignored", "check": {}, "stars": 0, "new_stars": 0, "opened": [], "message": ""}
	var check := RecipeValidator.compare(stack(), want())
	if not bool(check.get("ok", false)):
		var msg := RecipeValidator.message(check, book.names(), book.plurals())
		if str(check["kind"]) == "empty":
			return {"result": "empty", "check": check, "stars": 0, "new_stars": 0, "opened": [], "message": msg}
		s["tries"] = tries() + 1
		events.append({"type": "wrong", "kind": str(check["kind"])})
		return {"result": "wrong", "check": check, "stars": 0, "new_stars": 0, "opened": [], "message": msg}
	var perfect := tries() == 0 and (not challenge() or patience() > 0.0)
	var n := 2 if perfect else 1
	# phase first, then the reward: a second serve in the same frame finds the order already served (T04-style)
	s["phase"] = "served"
	stars().append(n)
	var rec := book.record(str(recipe()["id"]), n)
	events.append({"type": "served", "stars": n, "perfect": perfect})
	return {"result": "perfect" if perfect else "fixed", "check": check, "stars": n, "new_stars": int(rec["new_stars"]),
		"opened": rec["opened"], "message": ""}


## Moves on to the next order (after a served one). Returns false when the shift is over.
func next_order() -> bool:
	if phase() != "served":
		return phase() != "done"
	if index() + 1 >= count():
		s["phase"] = "done"
		events.append({"type": "shift_done"})
		return false
	s["index"] = index() + 1
	stack().clear()
	(s["history"] as Array).clear()
	s["tries"] = 0
	s["patience"] = patience_full()
	s["phase"] = "order"
	return true


## Starts the current order again: an empty plate and fresh patience (the stars already earned stay).
func restart_order() -> void:
	if phase() != "order":
		return
	stack().clear()
	(s["history"] as Array).clear()
	s["patience"] = patience_full()


func shift_stars() -> int:
	var n := 0
	for v in stars():
		n += int(v)
	return n
