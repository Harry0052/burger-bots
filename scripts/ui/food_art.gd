class_name FoodArt
extends RefCounted
## Oversized toy food, drawn side-on as burger layers. Every ingredient has its
## own silhouette as well as its own colour (drips for cheese, a wavy edge for
## lettuce, rings for onion, coins for pickles, a yolk for egg, caps for
## mushrooms, teeth for the gear cookie...), so no two can be told apart only
## by colour. `layer` draws one with its bottom centre at `base`, `w` wide;
## it returns how tall it was.

const BUN_BOTTOM_H := 22.0
const BUN_TOP_H := 38.0


static func thickness(g: Dictionary, w: float, k: float = 1.0) -> float:
	return float(g.get("h", 10)) * w / 100.0 * k


static func layer(ci: CanvasItem, g: Dictionary, base: Vector2, w: float, k: float = 1.0, t: float = 0.0, alpha: float = 1.0, grey: bool = false) -> float:
	var h := thickness(g, w, k)
	var col := Color(str(g.get("color", "CCCCCC")))
	if grey:
		col = Color("C9C2B6")
	col.a = alpha
	var dark := Draw.alpha(Draw.darken(col, 0.28), alpha)
	var light := Draw.alpha(Draw.lighten(col, 0.3), alpha)
	var r := Rect2(base.x - w * 0.5, base.y - h, w, h)
	match str(g.get("shape", "")) if not grey else "plain":
		"patty":
			var pr := r.grow_individual(-w * 0.02, 0, -w * 0.02, 0)
			Draw.rounded_rect(ci, pr, col, h * 0.45)
			# a bumpy, grilled top and grill marks
			for i in 7:
				ci.draw_circle(Vector2(pr.position.x + pr.size.x * (0.1 + i * 0.133), pr.position.y + h * 0.18), h * 0.2, col)
			for i in 4:
				var x := pr.position.x + pr.size.x * (0.2 + i * 0.2)
				ci.draw_line(Vector2(x - h * 0.3, pr.position.y + h * 0.35), Vector2(x + h * 0.3, pr.position.y + h * 0.65), dark, maxf(1.5, h * 0.12), true)
		"cheese":
			var cr := r.grow_individual(w * 0.03, 0, w * 0.03, 0)
			Draw.rounded_rect(ci, cr, col, 2.0)
			# triangular drips hanging over the edge
			for fx in [0.12, 0.5, 0.84]:
				var x: float = cr.position.x + cr.size.x * fx
				ci.draw_colored_polygon(PackedVector2Array([Vector2(x - h * 0.9, cr.end.y - 1), Vector2(x + h * 0.9, cr.end.y - 1), Vector2(x, cr.end.y + h * 1.4)]), col)
			ci.draw_circle(Vector2(cr.position.x + cr.size.x * 0.3, cr.position.y + h * 0.5), h * 0.22, dark)
			ci.draw_circle(Vector2(cr.position.x + cr.size.x * 0.68, cr.position.y + h * 0.45), h * 0.16, dark)
		"lettuce":
			var pts := PackedVector2Array()
			var lw := w * 1.1
			var x0 := base.x - lw * 0.5
			var n := 16
			for i in n + 1:
				pts.append(Vector2(x0 + lw * i / n, r.position.y + (h * 0.22 if i % 2 == 0 else 0.0) + sin(t * 3.0 + i) * h * 0.04))
			for i in range(n, -1, -1):
				pts.append(Vector2(x0 + lw * i / n, r.end.y - (h * 0.3 if i % 2 == 1 else 0.0)))
			ci.draw_colored_polygon(pts, col)
			for i in 5:
				var x := x0 + lw * (0.12 + i * 0.19)
				ci.draw_line(Vector2(x, r.position.y + h * 0.35), Vector2(x + h * 0.6, r.end.y - h * 0.25), light, maxf(1.0, h * 0.1), true)
		"tomato":
			# one big slice, seen a little from above: red skin, lighter flesh, seed pockets
			var c := Vector2(base.x, r.position.y + h * 0.5)
			Draw.ellipse(ci, c + Vector2(0, h * 0.12), Vector2(w * 0.5, h * 0.55), dark, 28)
			Draw.ellipse(ci, c, Vector2(w * 0.5, h * 0.55), col, 28)
			Draw.ellipse(ci, c, Vector2(w * 0.42, h * 0.4), light, 24)
			for k2 in 4:
				var pc := c + Vector2(w * (-0.27 + k2 * 0.18), 0)
				Draw.ellipse(ci, pc, Vector2(w * 0.07, h * 0.26), col, 14)
				ci.draw_circle(pc + Vector2(-w * 0.02, 0), maxf(1.0, h * 0.07), Draw.alpha(Color("F6E7A1"), alpha))
				ci.draw_circle(pc + Vector2(w * 0.02, 0), maxf(1.0, h * 0.07), Draw.alpha(Color("F6E7A1"), alpha))
		"onion":
			Draw.rounded_rect(ci, r, Draw.alpha(Color("F6EEF8"), alpha), h * 0.5)
			for i in 4:
				var cx := r.position.x + r.size.x * (0.14 + i * 0.24)
				Draw.ring(ci, Vector2(cx, r.position.y + h * 0.5), h * 0.42, col, maxf(1.5, h * 0.22), 18)
		"pickles":
			for i in 4:
				var cx := r.position.x + r.size.x * (0.14 + i * 0.24)
				Draw.ellipse(ci, Vector2(cx, r.position.y + h * 0.5), Vector2(w * 0.12, h * 0.5), col, 18)
				Draw.ellipse(ci, Vector2(cx, r.position.y + h * 0.5), Vector2(w * 0.08, h * 0.28), light, 14)
				for k2 in 3:
					ci.draw_circle(Vector2(cx - w * 0.05 + k2 * w * 0.05, r.position.y + h * 0.5), maxf(1.0, h * 0.09), dark)
		"egg":
			var pts := PackedVector2Array()
			for i in 24:
				var a := TAU * i / 24.0
				var wob := 1.0 + 0.08 * sin(a * 5.0)
				pts.append(Vector2(base.x + cos(a) * w * 0.52 * wob, r.position.y + h * 0.55 + sin(a) * h * 0.5 * wob))
			ci.draw_colored_polygon(pts, Draw.alpha(Pal.WHITE, alpha))
			Draw.ellipse(ci, Vector2(base.x, r.position.y + h * 0.35), Vector2(w * 0.17, h * 0.55), Draw.alpha(Color("F7B21B"), alpha), 20)
			ci.draw_circle(Vector2(base.x - w * 0.05, r.position.y + h * 0.18), maxf(1.5, h * 0.14), Draw.alpha(Color("FDE08A"), alpha))
			ci.draw_polyline(pts + PackedVector2Array([pts[0]]), Draw.alpha(Color("D9D2C3"), alpha), maxf(1.0, h * 0.08), true)
		"mushroom":
			for i in 3:
				var cx := r.position.x + r.size.x * (0.18 + i * 0.32)
				Draw.rounded_rect(ci, Rect2(cx - w * 0.04, r.position.y + h * 0.45, w * 0.08, h * 0.55), Draw.alpha(Color("F2E3CF"), alpha), 3.0)
				var cap := PackedVector2Array()
				for k2 in 17:
					var a := PI + PI * k2 / 16.0
					cap.append(Vector2(cx + cos(a) * w * 0.15, r.position.y + h * 0.55 + sin(a) * h * 0.55))
				ci.draw_colored_polygon(cap, col)
				ci.draw_circle(Vector2(cx - w * 0.05, r.position.y + h * 0.25), maxf(1.0, h * 0.09), light)
		"pancake":
			Draw.rounded_rect(ci, r, col, h * 0.4)
			Draw.rounded_rect(ci, Rect2(r.position.x + w * 0.04, r.position.y, w * 0.92, h * 0.38), light, h * 0.2)
			# syrup running down the side
			var syrup := Draw.alpha(Color("8A4B1E"), alpha)
			Draw.rounded_rect(ci, Rect2(r.position.x + w * 0.2, r.position.y - 1, w * 0.45, h * 0.3), syrup, h * 0.15)
			Draw.capsule(ci, Vector2(r.position.x + w * 0.3, r.position.y + h * 0.2), Vector2(r.position.x + w * 0.3, r.position.y + h * 0.85), h * 0.22, syrup)
			Draw.capsule(ci, Vector2(r.position.x + w * 0.56, r.position.y + h * 0.2), Vector2(r.position.x + w * 0.56, r.position.y + h * 0.6), h * 0.22, syrup)
		"jelly":
			var sk := sin(t * 6.0) * h * 0.12
			var pts := PackedVector2Array([Vector2(r.position.x + w * 0.04 + sk, r.position.y), Vector2(r.end.x - w * 0.04 + sk, r.position.y),
				Vector2(r.end.x, r.end.y), Vector2(r.position.x, r.end.y)])
			ci.draw_colored_polygon(pts, Draw.alpha(col, 0.88 * alpha))
			ci.draw_line(Vector2(r.position.x + w * 0.12 + sk, r.position.y + h * 0.25), Vector2(r.position.x + w * 0.4 + sk * 0.8, r.position.y + h * 0.25), Draw.alpha(Pal.WHITE, 0.7 * alpha), maxf(1.5, h * 0.14), true)
			for i in 3:
				ci.draw_circle(Vector2(r.position.x + w * (0.6 + i * 0.1) + sk * 0.5, r.position.y + h * (0.45 + 0.12 * i)), maxf(1.0, h * 0.08), Draw.alpha(Pal.WHITE, 0.55 * alpha))
		"gear":
			var gr := r.grow_individual(-w * 0.03, -h * 0.18, -w * 0.03, -h * 0.18)
			Draw.rounded_rect(ci, gr, col, 3.0)
			# teeth along the top and bottom
			for i in 8:
				var x := gr.position.x + gr.size.x * (0.06 + i * 0.125)
				ci.draw_rect(Rect2(x, r.position.y, w * 0.06, h * 0.2), col)
				ci.draw_rect(Rect2(x, gr.end.y, w * 0.06, h * 0.2), col)
			Draw.ellipse(ci, Vector2(base.x, gr.get_center().y), Vector2(w * 0.1, gr.size.y * 0.3), dark, 16)
			Draw.ellipse(ci, Vector2(base.x - w * 0.3, gr.get_center().y), Vector2(w * 0.04, gr.size.y * 0.2), light, 10)
			Draw.ellipse(ci, Vector2(base.x + w * 0.3, gr.get_center().y), Vector2(w * 0.04, gr.size.y * 0.2), light, 10)
		"avocado":
			for i in 3:
				var cx := r.position.x + r.size.x * (0.2 + i * 0.3)
				Draw.ellipse(ci, Vector2(cx, r.position.y + h * 0.5), Vector2(w * 0.17, h * 0.55), Draw.alpha(Color("2F5E25"), alpha), 20)
				Draw.ellipse(ci, Vector2(cx, r.position.y + h * 0.5), Vector2(w * 0.145, h * 0.42), col, 20)
				Draw.ellipse(ci, Vector2(cx + w * 0.02, r.position.y + h * 0.42), Vector2(w * 0.07, h * 0.22), Draw.alpha(Color("E4F0A8"), alpha), 14)
		"bun_bottom":
			Draw.rounded_rect(ci, r, col, h * 0.45)
			ci.draw_rect(Rect2(r.position.x + h * 0.3, r.position.y, w - h * 0.6, h * 0.3), light)
		"bun_top":
			var dome := PackedVector2Array()
			for i in 25:
				var a := PI + PI * i / 24.0
				dome.append(Vector2(base.x + cos(a) * w * 0.5, r.end.y - h * 0.18 + sin(a) * h * 0.82))
			dome.append(Vector2(r.end.x, r.end.y))
			dome.append(Vector2(r.position.x, r.end.y))
			ci.draw_colored_polygon(dome, col)
			Draw.ellipse(ci, Vector2(base.x - w * 0.18, r.position.y + h * 0.3), Vector2(w * 0.12, h * 0.1), light, 14)
			for p in [Vector2(-0.22, 0.42), Vector2(-0.05, 0.28), Vector2(0.12, 0.36), Vector2(0.26, 0.5), Vector2(0.02, 0.55), Vector2(-0.32, 0.62)]:
				Draw.ellipse(ci, Vector2(base.x + p.x * w, r.position.y + p.y * h), Vector2(w * 0.022, h * 0.06), Draw.alpha(Color("FFF6DC"), alpha), 8)
		_:
			Draw.rounded_rect(ci, r, col, h * 0.4)
	return h


static func bun(top: bool) -> Dictionary:
	return {"id": "bun_top" if top else "bun_bottom", "shape": "bun_top" if top else "bun_bottom", "color": "F3C267", "h": BUN_TOP_H if top else BUN_BOTTOM_H}


## A whole burger: bottom bun, the layers (ids), and the top bun if `lid`. Returns the top y.
static func burger(ci: CanvasItem, layers: Array, lookup: Callable, base: Vector2, w: float, k: float, lid: bool, t: float = 0.0, grey: bool = false) -> float:
	var y := base.y
	y -= layer(ci, bun(false), Vector2(base.x, y), w, k, t, 1.0, grey)
	for id in layers:
		y -= layer(ci, lookup.call(str(id)), Vector2(base.x, y), w, k, t, 1.0, grey) * 0.92
	if lid:
		y -= layer(ci, bun(true), Vector2(base.x, y + 2.0), w * 1.02, k, t, 1.0, grey)
	return y


## The whole burger's height for given layers (to fit it in a box).
static func burger_height(layers: Array, lookup: Callable, w: float, k: float, lid: bool) -> float:
	var y := BUN_BOTTOM_H * w / 100.0 * k
	for id in layers:
		y += thickness(lookup.call(str(id)), w, k) * 0.92
	if lid:
		y += BUN_TOP_H * w * 1.02 / 100.0 * k
	return y
