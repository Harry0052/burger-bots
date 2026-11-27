class_name GameData
extends RefCounted
## Loads the authored JSON content: ingredients, kitchens, robots, recipes, and tuning.

static var _db: Dictionary = {}


static func load_all() -> void:
	_db = {"kitchen": read_json("res://data/kitchen.json"), "tuning": read_json("res://data/tuning.json")}


static func db() -> Dictionary:
	if _db.is_empty():
		load_all()
	return _db


static func read_json(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("GameData: %s is missing or not a JSON object" % path)
		return {}
	return parsed
