class_name RecipeValidator
extends RefCounted
## Compares a stacked burger with an order (blueprint T01, T02). Both are lists
## of ingredient ids, bottom to top, between the buns. A burger is right only
## when it has exactly the order's ingredients, as many of each, in the same
## order. When it isn't, the result says what is wrong in the way a child can
## act on: one ingredient that shouldn't be there, one that's missing, too many
## or too few of one, or one in the wrong place - with the stack position to
## point at.

## {"ok": true} or {"ok": false, "kind": extra|missing|too_many|too_few|order|empty, "item": id, "n": int, "index": int, "after": id}
static func compare(stack: Array, want: Array) -> Dictionary:
	if stack.is_empty():
		return {"ok": false, "kind": "empty", "item": "", "n": 0, "index": 0, "after": ""}
	if _same(stack, want):
		return {"ok": true}
	var have := counts(stack)
	var need := counts(want)
	# something that isn't in the order at all
	for i in stack.size():
		var id := str(stack[i])
		if int(need.get(id, 0)) == 0:
			return {"ok": false, "kind": "extra", "item": id, "n": 0, "index": i, "after": ""}
	# something the order has that the burger doesn't
	for i in want.size():
		var id := str(want[i])
		if int(have.get(id, 0)) == 0:
			return {"ok": false, "kind": "missing", "item": id, "n": int(need[id]), "index": mini(i, stack.size()), "after": str(want[i - 1]) if i > 0 else ""}
	# the right things, but too many or too few of one (duplicates count: T02)
	for i in stack.size():
		var id := str(stack[i])
		if int(have[id]) > int(need[id]):
			return {"ok": false, "kind": "too_many", "item": id, "n": int(need[id]), "index": nth(stack, id, int(need[id])), "after": ""}
	for i in want.size():
		var id := str(want[i])
		if int(have[id]) < int(need[id]):
			return {"ok": false, "kind": "too_few", "item": id, "n": int(need[id]), "index": stack.size(), "after": ""}
	# all there, as many as asked: only the order is wrong
	var at := correct_prefix(stack, want)
	return {"ok": false, "kind": "order", "item": str(want[at]), "n": 0, "index": at, "after": str(want[at - 1]) if at > 0 else ""}


## How many ingredients from the bottom already match the order.
static func correct_prefix(stack: Array, want: Array) -> int:
	var n := 0
	while n < stack.size() and n < want.size() and str(stack[n]) == str(want[n]):
		n += 1
	return n


static func counts(list: Array) -> Dictionary:
	var out := {}
	for id in list:
		out[str(id)] = int(out.get(str(id), 0)) + 1
	return out


## The position of the (k+1)-th copy of id in list (k counts from 0).
static func nth(list: Array, id: String, k: int) -> int:
	var seen := 0
	for i in list.size():
		if str(list[i]) == id:
			if seen == k:
				return i
			seen += 1
	return list.size()


static func _same(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		if str(a[i]) != str(b[i]):
			return false
	return true


const WORDS := ["no", "one", "two", "three", "four", "five", "six", "seven", "eight"]


## What the robot says about a wrong burger: short, specific, never scolding.
static func message(r: Dictionary, names: Dictionary, plurals: Dictionary) -> String:
	var item := str(r.get("item", ""))
	var nm := str(names.get(item, item))
	var n := int(r.get("n", 0))
	var many := str(plurals.get(item, nm)) if n != 1 else nm
	match str(r.get("kind", "")):
		"empty":
			return "My burger is empty! Add some food first."
		"extra":
			return "No %s in mine!" % nm
		"missing":
			return "I'm missing the %s!" % nm
		"too_many":
			return "Just %s %s, please!" % [WORDS[clampi(n, 0, 8)], many]
		"too_few":
			return "I need %s %s!" % [WORDS[clampi(n, 0, 8)], many]
		"order":
			var after := str(r.get("after", ""))
			if after.is_empty():
				return "The %s goes first, on the bun!" % nm
			return "The %s goes on the %s!" % [nm, str(names.get(after, after))]
	return ""
