class_name RobotArt
extends RefCounted
## The robot customers: a head with a screen for a face, an antenna, a body
## and two arms, in four head shapes (box, round, tall, wide). The face on the
## screen tells the story: waiting, happy, love (heart eyes), hmm, oops,
## chomp and sleepy (battery low). Faces are shapes, not only colours.


static func draw(ci: CanvasItem, robot: Dictionary, rect: Rect2, face: String, t: float, calm: bool, battery: float = -1.0) -> void:
	var col := Color(str(robot.get("color", "4E617B")))
	var dark := Draw.darken(col, 0.3)
	var light := Draw.lighten(col, 0.25)
	var s := minf(rect.size.x, rect.size.y)
	var c := Vector2(rect.get_center().x, rect.position.y + rect.size.y * 0.5)
	var bob := 0.0 if calm else sin(t * 2.2) * s * 0.012
	if face in ["happy", "love"] and not calm:
		bob = -absf(sin(t * 7.0)) * s * 0.03
	if face == "oops" and not calm:
		c.x += sin(t * 30.0) * s * 0.012
	# body
	var body := Rect2(c.x - s * 0.24, c.y + s * 0.12 + bob * 0.5, s * 0.48, s * 0.34)
	Draw.ellipse(ci, Vector2(c.x, rect.end.y - s * 0.03), Vector2(s * 0.3, s * 0.035), Color(0, 0, 0, 0.12), 20)
	Draw.rounded_rect(ci, body, dark, s * 0.06)
	Draw.rounded_rect(ci, body.grow(-s * 0.025), col, s * 0.05)
	# arms, waving when happy
	var wave := 0.0 if calm else (sin(t * 8.0) * 0.5 if face in ["happy", "love", "chomp"] else sin(t * 1.5) * 0.08)
	for sd in [-1.0, 1.0]:
		var sh := Vector2(c.x + sd * s * 0.24, body.position.y + s * 0.08)
		var hand := sh + Vector2(sd * s * 0.14, s * 0.12).rotated(-sd * (0.4 + wave))
		Draw.capsule(ci, sh, hand, s * 0.05, dark)
		ci.draw_circle(hand, s * 0.045, light)
	# chest light / battery
	if battery >= 0.0:
		var br := Rect2(c.x - s * 0.1, body.position.y + s * 0.09, s * 0.2, s * 0.09)
		Draw.rounded_rect(ci, br, Color("1E2633"), 3.0)
		ci.draw_rect(Rect2(br.end.x, br.position.y + br.size.y * 0.3, s * 0.015, br.size.y * 0.4), Color("1E2633"))
		var fill := clampf(battery, 0.0, 1.0)
		var bc := Pal.LETTUCE if fill > 0.5 else (Pal.BUN if fill > 0.2 else Pal.TOMATO)
		for i in 4:
			if fill > i * 0.25 + 0.01:
				ci.draw_rect(Rect2(br.position.x + 3 + i * (br.size.x - 6) / 4.0, br.position.y + 3, (br.size.x - 6) / 4.0 - 2, br.size.y - 6), bc)
	else:
		ci.draw_circle(Vector2(c.x, body.position.y + s * 0.14), s * 0.035, Pal.BUN)
	# head
	var head := _head_rect(str(robot.get("head", "box")), c + Vector2(0, bob), s)
	var antenna_base := Vector2(head.get_center().x, head.position.y)
	var tip := antenna_base + Vector2(sin(t * 3.0) * s * 0.02 if not calm else 0.0, -s * 0.12)
	ci.draw_line(antenna_base, tip, dark, maxf(2.0, s * 0.02), true)
	ci.draw_circle(tip, s * 0.035, Pal.HEART if face == "love" else Pal.BUN)
	match str(robot.get("head", "box")):
		"round":
			Draw.ellipse(ci, head.get_center(), head.size * 0.5, dark, 36)
			Draw.ellipse(ci, head.get_center(), head.size * 0.5 - Vector2(s, s) * 0.02, col, 36)
		_:
			Draw.rounded_rect(ci, head, dark, s * 0.07)
			Draw.rounded_rect(ci, head.grow(-s * 0.02), col, s * 0.06)
	# ears
	for sd in [-1.0, 1.0]:
		Draw.rounded_rect(ci, Rect2(head.get_center().x + sd * head.size.x * 0.5 - s * 0.025, head.get_center().y - s * 0.05, s * 0.05, s * 0.1), dark, 3.0)
	# the screen face
	var scr := head.grow(-s * 0.06)
	Draw.rounded_rect(ci, scr, Color("1E2633"), s * 0.05)
	_face(ci, scr, face, t, calm, s)


static func _head_rect(kind: String, c: Vector2, s: float) -> Rect2:
	match kind:
		"round":
			return Rect2(c.x - s * 0.27, c.y - s * 0.42, s * 0.54, s * 0.5)
		"tall":
			return Rect2(c.x - s * 0.21, c.y - s * 0.46, s * 0.42, s * 0.54)
		"wide":
			return Rect2(c.x - s * 0.33, c.y - s * 0.36, s * 0.66, s * 0.44)
	return Rect2(c.x - s * 0.27, c.y - s * 0.4, s * 0.54, s * 0.48)


## Where the robot's head is, for the hearts and the burger flying in.
static func mouth_point(robot: Dictionary, rect: Rect2) -> Vector2:
	var s := minf(rect.size.x, rect.size.y)
	var c := Vector2(rect.get_center().x, rect.position.y + rect.size.y * 0.5)
	var head := _head_rect(str(robot.get("head", "box")), c, s)
	return Vector2(head.get_center().x, head.position.y + head.size.y * 0.72)


static func _face(ci: CanvasItem, scr: Rect2, face: String, t: float, calm: bool, s: float) -> void:
	var glow := Color("8FF0E6")
	var ex := scr.size.x * 0.24
	var ey := scr.position.y + scr.size.y * 0.4
	var cx := scr.get_center().x
	var lw := maxf(2.0, s * 0.025)
	var blink := not calm and fmod(t, 3.3) < 0.12
	match face:
		"happy":
			for sd in [-1.0, 1.0]:
				Draw.arc(ci, Vector2(cx + sd * ex, ey + s * 0.02), s * 0.05, PI, TAU, glow, lw)
			Draw.arc(ci, Vector2(cx, ey + s * 0.06), s * 0.1, 0.2, PI - 0.2, glow, lw)
		"love":
			for sd in [-1.0, 1.0]:
				Draw.heart(ci, Vector2(cx + sd * ex, ey), s * 0.1 * (1.0 if calm else 1.0 + 0.1 * sin(t * 9.0)), Pal.HEART)
			Draw.arc(ci, Vector2(cx, ey + s * 0.07), s * 0.09, 0.2, PI - 0.2, glow, lw)
		"hmm":
			ci.draw_circle(Vector2(cx - ex, ey), s * 0.035, glow)
			ci.draw_circle(Vector2(cx + ex, ey), s * 0.035, glow)
			ci.draw_line(Vector2(cx + ex - s * 0.05, ey - s * 0.08), Vector2(cx + ex + s * 0.05, ey - s * 0.1), glow, lw, true)
			var pts := PackedVector2Array()
			for i in 9:
				pts.append(Vector2(cx - s * 0.08 + i * s * 0.02, ey + s * 0.12 + sin(i * 1.4) * s * 0.012))
			ci.draw_polyline(pts, glow, lw, true)
		"oops":
			for sd in [-1.0, 1.0]:
				Draw.ring(ci, Vector2(cx + sd * ex, ey), s * 0.045, glow, lw, 16)
			Draw.ellipse(ci, Vector2(cx, ey + s * 0.12), Vector2(s * 0.035, s * 0.045), glow, 14)
		"chomp":
			for sd in [-1.0, 1.0]:
				Draw.arc(ci, Vector2(cx + sd * ex, ey + s * 0.02), s * 0.05, PI, TAU, glow, lw)
			var open := 0.5 + 0.5 * sin(t * 14.0) if not calm else 0.6
			Draw.ellipse(ci, Vector2(cx, ey + s * 0.11), Vector2(s * 0.08, s * 0.06 * open + 1.0), glow, 18)
		"sleepy":
			for sd in [-1.0, 1.0]:
				ci.draw_line(Vector2(cx + sd * ex - s * 0.045, ey), Vector2(cx + sd * ex + s * 0.045, ey), glow, lw, true)
			ci.draw_line(Vector2(cx - s * 0.05, ey + s * 0.11), Vector2(cx + s * 0.05, ey + s * 0.11), glow, lw, true)
		_:
			for sd in [-1.0, 1.0]:
				if blink:
					ci.draw_line(Vector2(cx + sd * ex - s * 0.04, ey), Vector2(cx + sd * ex + s * 0.04, ey), glow, lw, true)
				else:
					Draw.ellipse(ci, Vector2(cx + sd * ex, ey), Vector2(s * 0.035, s * 0.05), glow, 14)
			Draw.arc(ci, Vector2(cx, ey + s * 0.07), s * 0.07, 0.35, PI - 0.35, glow, lw)
