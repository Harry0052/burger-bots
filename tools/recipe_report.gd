extends SceneTree
## Content report: checks every authored recipe, kitchen, robot and ingredient.
##  - every recipe has 3 to 6 layers, all on its kitchen's tray, and is cooked
##    right by the real rules (serve: perfect);
##  - no two recipes are the same burger;
##  - every ingredient has its own shape and is used in at least one recipe;
##  - every kitchen can be opened with the stars from the kitchens before it;
##  - every robot has lines, and every reason a burger can be wrong, for every
##    recipe, is short enough for one line of the speech bubble.
##   godot --headless --path . --script res://tools/recipe_report.gd
## Writes docs/recipe_report.txt.

var _out: PackedStringArray = []


func _initialize() -> void:
	GameData.load_all()
	var ok := true
	var b := KitchenBook.new(GameData.db(), {})
	_say("Burger Bots content report: %d recipes, %d ingredients, %d robots, %d kitchens." % [b.recipes().size(), (b.db["kitchen"]["ingredients"] as Array).size(), (b.db["kitchen"]["robots"] as Array).size(), b.kitchens().size()])
	_say("")
	# recipes
	var seen := {}
	var used := {}
	var longest_msg := 0
	for r in b.recipes():
		var problems: PackedStringArray = []
		var st: Array = r["stack"]
		if st.size() < 3 or st.size() > 6:
			problems.append("%d layers (want 3 to 6)" % st.size())
		var tray: Array = b.ingredients_for(str(r["kitchen"])).map(func(g: Dictionary) -> String: return str(g["id"]))
		for id in st:
			used[str(id)] = true
			if not tray.has(str(id)):
				problems.append("%s isn't on the %s tray" % [str(id), str(r["kitchen"])])
		var key := ",".join(st.map(func(v: Variant) -> String: return str(v)))
		if seen.has(key):
			problems.append("the same burger as %s" % str(seen[key]))
		seen[key] = str(r["id"])
		# cooked by the real rules
		var bb := KitchenBook.new(GameData.db(), {})
		for rr in bb.recipes():
			bb.record(str(rr["id"]), 2)
		var sh := bb.start_shift(str(r["kitchen"]), 1)
		while str(sh.recipe()["id"]) != str(r["id"]) and not sh.finished():
			for id in sh.want():
				sh.add(str(id))
			sh.serve()
			sh.next_order()
		if sh.finished():
			problems.append("never ordered in a shift")
		else:
			for id in st:
				sh.add(str(id))
			if str(sh.serve()["result"]) != "perfect":
				problems.append("cooking it right isn't accepted")
		# every way to get it wrong by one layer gets a short, specific reason
		for i in st.size() + 1:
			for g in tray:
				var wrong := st.duplicate()
				wrong.insert(i, g)
				var c := RecipeValidator.compare(wrong, st)
				var m := RecipeValidator.message(c, b.names(), b.plurals())
				longest_msg = maxi(longest_msg, m.length())
				if bool(c.get("ok", false)) or m.is_empty() or m.length() > 48:
					problems.append("an extra %s at %d: '%s'" % [str(g), i, m])
		for i in st.size():
			var short := st.duplicate()
			short.remove_at(i)
			var m := RecipeValidator.message(RecipeValidator.compare(short, st), b.names(), b.plurals())
			longest_msg = maxi(longest_msg, m.length())
			if m.is_empty() or m.length() > 48:
				problems.append("layer %d missing: '%s'" % [i, m])
		if not problems.is_empty():
			ok = false
		_say("  %-16s %-7s %d layers  %s%s" % [str(r["name"]), str(r["kitchen"]), st.size(), "OK" if problems.is_empty() else "FAIL",
			"" if problems.is_empty() else "\n      " + "\n      ".join(problems.slice(0, 5))])
	_say("")
	# ingredients
	var shapes := {}
	for g in b.db["kitchen"]["ingredients"]:
		var bad: PackedStringArray = []
		if shapes.has(str(g["shape"])):
			bad.append("same shape as %s" % str(shapes[str(g["shape"])]))
		shapes[str(g["shape"])] = str(g["id"])
		if not used.has(str(g["id"])):
			bad.append("never used in a recipe")
		if not bad.is_empty():
			ok = false
		_say("  ingredient %-12s %-8s %s" % [str(g["name"]), str(g["shape"]), "OK" if bad.is_empty() else "FAIL: " + ", ".join(bad)])
	_say("")
	# kitchens: reachable with the stars of the kitchens before
	var before := 0
	for k in b.kitchens():
		var reach := int(k["stars"]) <= before
		if not reach:
			ok = false
		_say("  kitchen %-14s needs %2d stars; %2d can be earned before it  %s" % [str(k["name"]), int(k["stars"]), before, "OK" if reach else "FAIL"])
		before += b.recipes(str(k["id"])).size() * 2
	# robots
	for rb in b.db["kitchen"]["robots"]:
		var lines: Dictionary = b.db["kitchen"]["lines"].get(str(rb["kind"]), {})
		var good := not lines.is_empty() and (lines.get("greet", []) as Array).size() > 0 and (lines.get("perfect", []) as Array).size() > 0 and (lines.get("fixed", []) as Array).size() > 0
		if not good:
			ok = false
		_say("  robot %-6s (%s) in the %s  %s" % [str(rb["name"]), str(rb["kind"]), str(rb["kitchen"]), "OK" if good else "FAIL: lines missing"])
	_say("")
	_say("Longest reason a robot gives: %d characters." % longest_msg)
	_say("RESULT: %s" % ("every recipe can be cooked from its tray and is unique, every ingredient is used and looks different, every kitchen can be reached, and every mistake has a short reason" if ok else "content needs work"))
	var f := FileAccess.open("res://docs/recipe_report.txt", FileAccess.WRITE)
	f.store_string("\n".join(_out) + "\n")
	f.close()
	quit(0 if ok else 1)


func _say(line: String) -> void:
	_out.append(line)
	print(line)
