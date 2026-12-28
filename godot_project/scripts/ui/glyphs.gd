extends RefCounted
## Small drawn signs for apps and lists. Every one is drawn around a point, `s` is half its size.

const APPS := {"Messages": ["bubble", "38b26b"], "Map": ["pin", "3f8fd6"], "Navigate": ["arrow", "2f7de0"], "Camera": ["camera", "5b6270"], "Weather": ["sun", "4aa7e0"], "Prayer times and calendar": ["moon", "1f7a78"], "Scroll for a while": ["play", "d8527a"],
	"Taxi": ["car", "e0a52e"], "Fines": ["paper", "c9553f"], "Tow truck": ["hook", "d9772b"], "People": ["people", "7a62c9"], "News of the street": ["news", "b3563a"]}
const SHORT := {"Prayer times and calendar": "Prayer", "Scroll for a while": "Reels", "News of the street": "News"}

static func bent(on: CanvasItem, box: Rect2, color: Color, round := 4, edge := Color.TRANSPARENT, wide := 0) -> void:
	var b := StyleBoxFlat.new()
	b.bg_color = color
	b.set_corner_radius_all(round)
	b.corner_detail = 8
	if wide > 0:
		b.set_border_width_all(wide)
		b.border_color = edge
	b.draw(on.get_canvas_item(), box)

## A rounded box that goes smoothly from one colour at the top to another at the bottom.
static func shaded(on: CanvasItem, box: Rect2, top: Color, low: Color, round: float) -> void:
	round = minf(round, minf(box.size.x, box.size.y) / 2.0)
	if round < 0.5:  # Not laid out yet, or too thin to see.
		return
	var pts := PackedVector2Array()
	var tones := PackedColorArray()
	for corner in 4:
		var c := box.position + Vector2(box.size.x - round if corner in [1, 2] else round, box.size.y - round if corner >= 2 else round)
		for i in 9:
			var p := c + Vector2.from_angle(PI + corner * PI / 2 + i * PI / 16) * round
			pts.append(p)
			tones.append(top.lerp(low, (p.y - box.position.y) / box.size.y))
	on.draw_polygon(pts, tones)
	pts.append(pts[0])
	tones.append(tones[0])
	on.draw_polyline_colors(pts, tones, 1.0, true)

static func draw(on: CanvasItem, id: String, c: Vector2, s: float, ink := Color.WHITE, back := Color.TRANSPARENT) -> void:
	var p := func(x: float, y: float) -> Vector2: return c + Vector2(x, y) * s
	var line := maxf(1.5, s * 0.17)
	match id:
		"bubble":
			bent(on, Rect2(p.call(-0.95, -0.8), Vector2(1.9, 1.35) * s), ink, int(s * 0.6))
			on.draw_colored_polygon([p.call(-0.6, 0.35), p.call(-0.05, 0.5), p.call(-0.75, 0.95)], ink)
			for i in 3:
				on.draw_circle(p.call(-0.45 + i * 0.45, -0.12), s * 0.13, back, true, -1, true)
		"pin":
			on.draw_circle(p.call(0, -0.3), s * 0.62, ink, true, -1, true)
			on.draw_colored_polygon([p.call(-0.57, -0.06), p.call(0.57, -0.06), p.call(0, 1.0)], ink)
			on.draw_circle(p.call(0, -0.3), s * 0.25, back, true, -1, true)
		"camera":
			bent(on, Rect2(p.call(-0.95, -0.5), Vector2(1.9, 1.25) * s), ink, int(s * 0.28))
			bent(on, Rect2(p.call(-0.4, -0.78), Vector2(0.8, 0.4) * s), ink, int(s * 0.14))
			on.draw_circle(p.call(0, 0.12), s * 0.42, back, true, -1, true)
			on.draw_circle(p.call(0, 0.12), s * 0.24, ink, true, -1, true)
		"sun":
			on.draw_circle(p.call(0.3, -0.35), s * 0.42, Color("ffd75e"), true, -1, true)
			_cloud(on, c + Vector2(-0.1, 0.25) * s, s * 0.8, ink)
		"clear", "hot":
			on.draw_circle(c, s * 0.5, Color("ffd75e") if id == "clear" else Color("ff9d45"), true, -1, true)
			for i in 8:
				var d := Vector2.from_angle(i * TAU / 8.0)
				on.draw_line(c + d * s * 0.68, c + d * s * 0.95, Color("ffd75e") if id == "clear" else Color("ff9d45"), line, true)
		"cloudy":
			_cloud(on, c, s, ink)
		"rain", "storm":
			_cloud(on, c - Vector2(0, 0.25) * s, s * 0.9, ink)
			for i in 3:
				on.draw_line(p.call(-0.4 + i * 0.45, 0.4), p.call(-0.55 + i * 0.45, 0.85), Color("7cc6ff"), line, true)
			if id == "storm":
				on.draw_polyline([p.call(0.15, 0.2), p.call(-0.12, 0.55), p.call(0.16, 0.55), p.call(-0.08, 1.0)], Color("ffd75e"), line * 1.2, true)
		"windy", "fog":
			for i in 4:
				var y := -0.5 + i * 0.35
				on.draw_line(p.call(-0.8 + (i % 2) * 0.3, y), p.call(0.85 - (i % 3) * 0.25, y), ink, line, true)
		"moon":
			on.draw_circle(p.call(-0.05, 0), s * 0.82, ink, true, -1, true)
			on.draw_circle(p.call(0.3, -0.2), s * 0.68, back, true, -1, true)
			var star := PackedVector2Array()
			for i in 10:
				star.append(p.call(0.45, -0.25) + Vector2.from_angle(-PI / 2 + i * TAU / 10.0) * s * (0.3 if i % 2 == 0 else 0.12))
			on.draw_colored_polygon(star, ink)
		"play":
			bent(on, Rect2(p.call(-0.6, -0.95), Vector2(1.2, 1.9) * s), ink, int(s * 0.25))
			on.draw_colored_polygon([p.call(-0.22, -0.38), p.call(0.38, 0), p.call(-0.22, 0.38)], back)
		"car", "hook":
			var low := 0.0 if id == "car" else 0.15
			bent(on, Rect2(p.call(-0.95, -0.1 + low), Vector2(1.9 if id == "car" else 1.5, 0.6) * s), ink, int(s * 0.2))
			on.draw_colored_polygon([p.call(-0.6, -0.08 + low), p.call(-0.35, -0.6 + low), p.call(0.3, -0.6 + low), p.call(0.55, -0.08 + low)] if id == "car" else [p.call(-0.95, 0.1), p.call(-0.95, -0.35), p.call(-0.5, -0.35), p.call(-0.25, 0.1)], ink)
			for x: float in [-0.5, 0.5 if id == "car" else 0.2]:
				on.draw_circle(p.call(x, 0.52 + low), s * 0.24, back, true, -1, true)
				on.draw_circle(p.call(x, 0.52 + low), s * 0.15, ink, true, -1, true)
			if id == "hook":
				on.draw_polyline([p.call(-0.1, 0.1), p.call(0.8, -0.75), p.call(0.8, -0.35)], ink, line, true)
				on.draw_arc(p.call(0.68, -0.25), s * 0.15, -0.4, PI, 10, ink, line, true)
		"paper", "news":
			bent(on, Rect2(p.call(-0.7, -0.9), Vector2(1.4, 1.8) * s), ink, int(s * 0.14))
			for i in 4:
				on.draw_line(p.call(-0.42, -0.42 + i * 0.32), p.call(0.42 if i < 3 else 0.05, -0.42 + i * 0.32), back, line * 0.8)
			if id == "news":
				on.draw_rect(Rect2(p.call(-0.42, -0.62), Vector2(0.84, 0.32) * s), back)
		"people":
			for q: Array in [[0.4, -0.2, 0.75], [-0.25, -0.1, 1.0]]:
				var m: Vector2 = p.call(q[0], q[1])
				on.draw_circle(m + Vector2(0, -0.28) * s, s * 0.36 * q[2], back, true, -1, true)
				on.draw_circle(m + Vector2(0, -0.28) * s, s * 0.29 * q[2], ink, true, -1, true)
				bent(on, Rect2(m + Vector2(-0.52 * q[2], 0.12) * s, Vector2(1.04 * q[2], 0.72) * s), ink, int(s * 0.35))
		"arrow":
			on.draw_colored_polygon([p.call(0, -0.95), p.call(0.75, 0.85), p.call(0, 0.45)], ink)
			on.draw_colored_polygon([p.call(0, -0.95), p.call(0, 0.45), p.call(-0.75, 0.85)], ink)
		"check":
			on.draw_polyline([p.call(-0.6, 0.0), p.call(-0.15, 0.45), p.call(0.65, -0.5)], ink, line * 1.3, true)
		"back":
			on.draw_polyline([p.call(0.3, -0.7), p.call(-0.4, 0), p.call(0.3, 0.7)], ink, line * 1.2, true)

static func _cloud(on: CanvasItem, c: Vector2, s: float, ink: Color) -> void:
	on.draw_circle(c + Vector2(-0.45, 0.12) * s, s * 0.36, ink, true, -1, true)
	on.draw_circle(c + Vector2(0.05, -0.15) * s, s * 0.5, ink, true, -1, true)
	on.draw_circle(c + Vector2(0.52, 0.14) * s, s * 0.34, ink, true, -1, true)
	on.draw_rect(Rect2(c + Vector2(-0.45, 0.1) * s, Vector2(0.97, 0.38) * s), ink)
