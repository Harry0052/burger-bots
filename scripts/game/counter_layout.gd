class_name CounterLayout
extends RefCounted
## Where everything goes on the counter screen, as plain rectangles, so the
## layout can be tested at any screen size (blueprint T06: touch targets of at
## least 48 dp, none overlapping, all inside the safe area). And the drag
## rules (DragDropSnap): an ingredient dropped anywhere above the tray lands
## on the burger - the drop target is most of the screen, never a small
## plate - while a drag that ends on the tray, off the screen, or barely moves
## goes back to the tray (T03).

const MARGIN := 12.0
const GAP := 8.0
const HUD_H := 56.0
const ACTION_H := 56.0
const MIN_TARGET := 48.0


## view: screen size; safe: {"top","bottom","left","right"}; n_tray: how many ingredients are on the tray.
static func rects(view: Vector2, safe: Dictionary, n_tray: int) -> Dictionary:
	var left := MARGIN + float(safe.get("left", 0.0))
	var right := view.x - MARGIN - float(safe.get("right", 0.0))
	var top := 8.0 + float(safe.get("top", 0.0))
	var bottom := view.y - 10.0 - float(safe.get("bottom", 0.0))
	var w := right - left
	# a wide screen (tablet) keeps the counter at a comfortable width, centred
	var max_w := 620.0
	if w > max_w:
		left += (w - max_w) * 0.5
		w = max_w
		right = left + w
	var out := {}
	out["pause"] = Rect2(left, top, HUD_H, HUD_H)
	out["progress"] = Rect2(left + HUD_H + GAP, top, w - 2.0 * (HUD_H + GAP), HUD_H)
	out["book"] = Rect2(right - HUD_H, top, HUD_H, HUD_H)
	# the tray: two rows, as many columns as it takes
	var cols := maxi(1, ceili(float(maxi(n_tray, 1)) / 2.0))
	var rows := 2 if n_tray > 1 else 1
	var cw := (w - GAP * (cols - 1)) / cols
	# cards shrink on short screens (never under 56 px), so the burger always has room
	var ch := clampf(cw * 0.9, 56.0, maxf(56.0, minf(96.0, view.y * 0.11)))
	var tray_h := rows * ch + (rows - 1) * GAP
	var tray := Rect2(left, bottom - tray_h, w, tray_h)
	out["tray"] = tray
	var cards: Array = []
	for i in n_tray:
		var r := i / cols
		var c := i % cols
		# the second row is centred when it is shorter
		var in_row := mini(cols, n_tray - r * cols)
		var x0 := left + (w - (in_row * cw + (in_row - 1) * GAP)) * 0.5
		cards.append(Rect2(x0 + c * (cw + GAP), tray.position.y + r * (ch + GAP), cw, ch))
	out["cards"] = cards
	# Undo, Fix it and Serve, just above the tray
	var ay := tray.position.y - GAP - ACTION_H
	var bw := (w - 2.0 * GAP)
	out["undo"] = Rect2(left, ay, bw * 0.3, ACTION_H)
	out["fix"] = Rect2(left + bw * 0.3 + GAP, ay, bw * 0.3, ACTION_H)
	out["serve"] = Rect2(left + bw * 0.6 + 2.0 * GAP, ay, bw * 0.4, ACTION_H)
	# the robot and its order card, then the plate
	var mid_top := top + HUD_H + GAP
	var mid_h := ay - GAP - mid_top
	var robot_h := mid_h * 0.44
	out["robot"] = Rect2(left, mid_top, w * 0.46, robot_h)
	out["order"] = Rect2(left + w * 0.46 + GAP, mid_top, w * 0.54 - GAP, robot_h)
	out["plate"] = Rect2(left, mid_top + robot_h + GAP, w, mid_h - robot_h - GAP)
	# dropping anywhere above the tray's top edge (and below the HUD) puts the ingredient on the burger
	out["drop"] = Rect2(0.0, mid_top, view.x, ay + ACTION_H - mid_top)
	return out


## The interactive rectangles (for the T06 checks).
static func targets(l: Dictionary) -> Array:
	var out: Array = [l["pause"], l["undo"], l["fix"], l["serve"]]
	out.append_array(l["cards"])
	return out


## Where a dragged ingredient goes: "drop" onto the burger, or "return" to the tray (T03).
static func resolve_drag(start: Vector2, end: Vector2, drop: Rect2, view: Vector2, min_dist: float) -> String:
	if not Rect2(Vector2.ZERO, view).has_point(end):
		return "return"
	if start.distance_to(end) < min_dist:
		return "return"
	return "drop" if drop.has_point(end) else "return"


## A swipe that serves: it starts on the plate and moves up towards the robot by at least `dist`.
static func is_serve_swipe(start: Vector2, end: Vector2, plate: Rect2, dist: float) -> bool:
	return plate.has_point(start) and start.y - end.y >= dist and absf(end.x - start.x) < (start.y - end.y) * 1.5
