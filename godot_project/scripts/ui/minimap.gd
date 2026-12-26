extends Control
## Round map that turns with the camera: roads, buildings, rooms, people, goals and the qibla.

const Style := preload("res://scripts/ui/style.gd")
const R := 72.0

var world: Node3D
var player: CharacterBody3D
var people: Dictionary = {}
var goals: Callable
var reach := 30.0
var disc := PackedVector2Array()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2.ONE * (R * 2 + 12)
	for i in 40:
		disc.append(Vector2.from_angle(TAU * i / 40.0) * R)

func _process(delta: float) -> void:
	if player and is_visible_in_tree():
		reach = lerpf(reach, 11.0 if player.indoors else 30.0, minf(1.0, delta * 5.0))
		queue_redraw()

func _draw() -> void:
	if player == null:
		return
	var here := Vector2(player.global_position.x, player.global_position.z)
	var k := R / reach
	var turn: float = player.yaw
	draw_set_transform(size / 2.0)
	draw_circle(Vector2.ZERO, R + 3.0, Color(Style.INK, 0.75), true, -1.0, true)
	draw_colored_polygon(disc, Color(0.42, 0.41, 0.39, 0.8))
	for s: Dictionary in world.map_shapes:
		var middle: Vector2 = (s["at"] - here).rotated(turn) * k
		var extent: float = s["size"].length() / 2.0 * k
		if middle.length() - extent > R:
			continue
		var half: Vector2 = s["size"] / 2.0
		var poly := PackedVector2Array()
		for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			poly.append((s["at"] + half * c - here).rotated(turn) * k)
		if middle.length() + extent <= R:
			draw_colored_polygon(poly, s["color"])
		else:
			for part in Geometry2D.intersect_polygons(poly, disc):
				if part.size() >= 3 and not Geometry2D.triangulate_polygon(part).is_empty():
					draw_colored_polygon(part, s["color"])
	for id: String in people:
		var p: Vector3 = people[id].global_position
		var at := (Vector2(p.x, p.z) - here).rotated(turn) * k
		if at.length() < R - 3.0:
			draw_circle(at, 2.6, Style.CREAM, true, -1.0, true)
	for id: String in world.landmarks:
		_landmark(id, (world.landmarks[id] - here).rotated(turn) * k)
	for id: String in goals.call():
		if world.places.has(id):
			var p: Vector3 = world.places[id]["pos"]
			var at := ((Vector2(p.x, p.z) - here).rotated(turn) * k).limit_length(R - 5.0)
			draw_colored_polygon(PackedVector2Array([at + Vector2(0, -6), at + Vector2(5, 0), at + Vector2(0, 6), at + Vector2(-5, 0)]), Style.INK)
			draw_colored_polygon(PackedVector2Array([at + Vector2(0, -4.4), at + Vector2(3.6, 0), at + Vector2(0, 4.4), at + Vector2(-3.6, 0)]), Style.BRASS)
	draw_arc(Vector2.ZERO, R + 1.0, 0, TAU, 64, Color(Style.CREAM, 0.55), 1.5, true)
	# The qibla is north. A small Kaaba marks it on the rim.
	var q := Vector2(0, -1).rotated(turn) * (R + 1.0)
	draw_rect(Rect2(q - Vector2(5, 5), Vector2(10, 10)), Color("17181a"))
	draw_rect(Rect2(q - Vector2(5, 2.5), Vector2(10, 2)), Style.BRASS)
	var face: float = player.model.global_rotation.y
	var ahead := Vector2(sin(face), cos(face)).rotated(turn)
	var side := ahead.orthogonal()
	draw_colored_polygon(PackedVector2Array([ahead * 9.0, -ahead * 6.0 + side * 6.0, -ahead * 3.0, -ahead * 6.0 - side * 6.0]), Color.WHITE)

func _landmark(id: String, at: Vector2) -> void:
	if at.length() > R - 8.0:
		return
	draw_circle(at, 7.5, Color(Style.INK, 0.85), true, -1.0, true)
	match id:
		"masjid":
			draw_circle(at, 4.6, Style.TILE, true, -1.0, true)
			draw_circle(at + Vector2(1.9, -0.9), 3.6, Color("241a1f"), true, -1.0, true)
		"home":
			draw_colored_polygon(PackedVector2Array([at + Vector2(0, -5), at + Vector2(5, -0.5), at + Vector2(-5, -0.5)]), Style.CREAM)
			draw_rect(Rect2(at + Vector2(-3.2, -0.5), Vector2(6.4, 4.5)), Style.CREAM)
		"shop":
			draw_rect(Rect2(at + Vector2(-3.8, -1.5), Vector2(7.6, 5.5)), Color("8fce9f"))
			draw_arc(at + Vector2(0, -1.5), 2.2, PI, TAU, 10, Color("8fce9f"), 1.3, true)
		"water":
			draw_circle(at + Vector2(0, 1.2), 3.2, Color("7fc4dd"), true, -1.0, true)
			draw_colored_polygon(PackedVector2Array([at + Vector2(0, -5), at + Vector2(2.8, 0.3), at + Vector2(-2.8, 0.3)]), Color("7fc4dd"))
