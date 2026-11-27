class_name KitchenBook
extends RefCounted
## The player's progress: the recipe scrapbook (each recipe's best stars, and
## how often it was served), the kitchens, ingredients and robots that are
## open, the chosen mode, and the shift in progress. A recipe's stars count
## once - its best - so replaying never inflates progress, and a kitchen
## opens exactly once. `s` is the "kitchen" dictionary inside the save,
## edited in place.

var db: Dictionary
var t: Dictionary
var s: Dictionary
var events: Array[Dictionary] = []


func _init(p_db: Dictionary, state: Dictionary) -> void:
	db = p_db
	t = p_db.get("tuning", {})
	s = state
	repair()


# ---- content ---------------------------------------------------------------------------------

func kitchens() -> Array:
	return db["kitchen"]["kitchens"]


func kitchen(id: String) -> Dictionary:
	for k in kitchens():
		if str(k["id"]) == id:
			return k
	return {}


func kitchen_index(id: String) -> int:
	for i in kitchens().size():
		if str(kitchens()[i]["id"]) == id:
			return i
	return -1


func recipes(kitchen_id: String = "") -> Array:
	var out: Array = []
	for r in db["kitchen"]["recipes"]:
		if kitchen_id.is_empty() or str(r["kitchen"]) == kitchen_id:
			out.append(r)
	return out


func recipe(id: String) -> Dictionary:
	for r in db["kitchen"]["recipes"]:
		if str(r["id"]) == id:
			return r
	return {}


func ingredient(id: String) -> Dictionary:
	for g in db["kitchen"]["ingredients"]:
		if str(g["id"]) == id:
			return g
	return {}


func robot(id: String) -> Dictionary:
	for r in db["kitchen"]["robots"]:
		if str(r["id"]) == id:
			return r
	return {}


## The ingredients on the tray in a kitchen: its own, and every earlier kitchen's.
func ingredients_for(kitchen_id: String) -> Array:
	var k := kitchen_index(kitchen_id)
	return (db["kitchen"]["ingredients"] as Array).filter(func(g: Dictionary) -> bool: return kitchen_index(str(g["kitchen"])) <= k)


func robots_for(kitchen_id: String) -> Array:
	var k := kitchen_index(kitchen_id)
	return (db["kitchen"]["robots"] as Array).filter(func(r: Dictionary) -> bool: return kitchen_index(str(r["kitchen"])) <= k)


func names() -> Dictionary:
	var out := {}
	for g in db["kitchen"]["ingredients"]:
		out[str(g["id"])] = str(g["name"])
	return out


func plurals() -> Dictionary:
	var out := {}
	for g in db["kitchen"]["ingredients"]:
		out[str(g["id"])] = str(g.get("plural", g["name"]))
	return out


# ---- progress --------------------------------------------------------------------------------

func best(recipe_id: String) -> int:
	return int(s["best"].get(recipe_id, 0))


func total_stars() -> int:
	var n := 0
	for id in s["best"]:
		n += int(s["best"][id])
	return n


func max_stars() -> int:
	return (db["kitchen"]["recipes"] as Array).size() * 2


func kitchen_open(id: String) -> bool:
	var k := kitchen(id)
	return not k.is_empty() and total_stars() >= int(k["stars"])


func open_kitchens() -> Array:
	return kitchens().filter(func(k: Dictionary) -> bool: return kitchen_open(str(k["id"])))


## Every unlocked ingredient (the scrapbook shows how many of the 12 are open).
func open_ingredients() -> Array:
	var out: Array = []
	for k in open_kitchens():
		for g in ingredients_for(str(k["id"])):
			if not out.has(g):
				out.append(g)
	return out


func open_robots() -> Array:
	var out: Array = []
	for k in open_kitchens():
		for r in robots_for(str(k["id"])):
			if not out.has(r):
				out.append(r)
	return out


## A recipe served: keeps its best stars. Returns {"new_stars": n, "opened": [kitchen ids]}.
func record(recipe_id: String, stars: int) -> Dictionary:
	var out := {"new_stars": 0, "opened": []}
	if recipe(recipe_id).is_empty():
		return out
	stars = clampi(stars, 1, 2)
	var before := open_kitchens().size()
	var had := best(recipe_id)
	s["served"][recipe_id] = int(s["served"].get(recipe_id, 0)) + 1
	if stars > had:
		s["best"][recipe_id] = stars
		out["new_stars"] = stars - had
		events.append({"type": "stars", "recipe": recipe_id, "stars": stars})
	var now := open_kitchens()
	for i in range(before, now.size()):
		(out["opened"] as Array).append(str(now[i]["id"]))
		events.append({"type": "kitchen", "kitchen": str(now[i]["id"])})
	return out


func mode() -> String:
	return str(s["mode"])


func set_mode(m: String) -> void:
	if m in ["junior", "challenge"]:
		s["mode"] = m


# ---- the shift in progress -------------------------------------------------------------------

func has_shift() -> bool:
	return not (s["shift"] as Dictionary).is_empty()


func shift() -> Shift:
	return Shift.new(self, s["shift"]) if has_shift() else null


## Starts a new shift in a kitchen (replacing any shift in progress).
func start_shift(kitchen_id: String, seed_value: int = -1) -> Shift:
	if not kitchen_open(kitchen_id):
		return null
	var st := Shift.plan(self, kitchen_id, mode(), seed_value if seed_value >= 0 else int(s["shifts_started"]) * 7919 + 13)
	s["shifts_started"] = int(s["shifts_started"]) + 1
	# in place: a live Shift may hold the old dictionary
	(s["shift"] as Dictionary).clear()
	(s["shift"] as Dictionary).merge(st)
	return shift()


func end_shift() -> void:
	(s["shift"] as Dictionary).clear()


# ---- repair ----------------------------------------------------------------------------------

## Makes any loaded state valid, field by field, in place.
func repair() -> void:
	for key in ["best", "served", "shift"]:
		if typeof(s.get(key)) != TYPE_DICTIONARY:
			s[key] = {}
	for id in (s["best"] as Dictionary).keys():
		var v: Variant = s["best"][id]
		if recipe(str(id)).is_empty() or not (typeof(v) in [TYPE_INT, TYPE_FLOAT]) or not is_finite(float(v)) or int(v) < 1:
			s["best"].erase(id)
		else:
			s["best"][id] = clampi(int(v), 1, 2)
	for id in (s["served"] as Dictionary).keys():
		var v: Variant = s["served"][id]
		if recipe(str(id)).is_empty() or not (typeof(v) in [TYPE_INT, TYPE_FLOAT]) or not is_finite(float(v)) or int(v) < 0:
			s["served"].erase(id)
		else:
			s["served"][id] = int(v)
	if not (s.get("mode") in ["junior", "challenge"]):
		s["mode"] = "junior"
	if not (typeof(s.get("shifts_started")) in [TYPE_INT, TYPE_FLOAT]) or not is_finite(float(s["shifts_started"])) or int(s["shifts_started"]) < 0:
		s["shifts_started"] = 0
	s["shifts_started"] = int(s["shifts_started"])
	if not (s["shift"] as Dictionary).is_empty() and not Shift.valid(self, s["shift"]):
		(s["shift"] as Dictionary).clear()
