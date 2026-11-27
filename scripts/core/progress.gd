class_name Progress
extends RefCounted
## SaveV1 (kid-safe: nothing personal, nothing typed): the recipe scrapbook's
## best stars, what is open, the chosen mode, and the shift in progress.

const SAVE_VERSION := 1

const DEFAULTS := {
	"settings": {},
	# empty on purpose: the save store keeps an empty-default dictionary whole, and KitchenBook.repair()
	# checks every field of it (a listed key here would make the store drop every unlisted one)
	"kitchen": {},
}


static func sanitize(d: Dictionary) -> void:
	if typeof(d.get("kitchen")) != TYPE_DICTIONARY:
		d["kitchen"] = {}
	var b := KitchenBook.new(GameData.db(), d["kitchen"])
	# the kit's generic progress fields mirror the scrapbook
	if typeof(d.get("completed_level_ids")) == TYPE_ARRAY:
		for id in b.s["best"]:
			if not (d["completed_level_ids"] as Array).has(str(id)):
				(d["completed_level_ids"] as Array).append(str(id))
	if typeof(d.get("unlocked_content_ids")) == TYPE_ARRAY:
		for k in b.open_kitchens():
			if not (d["unlocked_content_ids"] as Array).has(str(k["id"])):
				(d["unlocked_content_ids"] as Array).append(str(k["id"]))


static func book(d: Dictionary) -> KitchenBook:
	return KitchenBook.new(GameData.db(), d["kitchen"])


static func has_played(d: Dictionary) -> bool:
	var b := book(d)
	return b.total_stars() > 0 or b.has_shift()
