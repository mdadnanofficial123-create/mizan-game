extends Control
## Round map that turns with the camera: the same drawing as the big map, with shops, people, goals and the qibla. It shows more at speed.

const Art := preload("res://scripts/ui/map_art.gd")
const Style := preload("res://scripts/ui/style.gd")
const R := 72.0

var world: Node3D
var player: CharacterBody3D
var people: Dictionary = {}
var goals: Callable
var reach := 30.0
var disc := PackedVector2Array()
var plate: Control  # A round window. The ground below it is drawn once and then only moved.
var ground: Node2D
var way: Node2D  # The line of the guide.
var guide: Node
var flying := false
var marks: Control
var drawn := ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2.ONE * (R * 2 + 12)
	for i in 40:
		disc.append(Vector2.from_angle(TAU * i / 40.0) * R)
	plate = Control.new()
	plate.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.draw.connect(func() -> void: plate.draw_colored_polygon(disc, Color("dcdcb4")))
	add_child(plate)
	ground = Node2D.new()
	ground.draw.connect(_draw_ground)
	plate.add_child(ground)
	way = Node2D.new()
	way.draw.connect(_draw_way)
	plate.add_child(way)
	marks = Control.new()
	marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marks.draw.connect(_draw_marks)
	add_child(marks)

func _process(delta: float) -> void:
	if player and is_visible_in_tree():
		var how: String = player.get_parent().rides.mode if player.get_parent().rides else ""
		if (how in ["fly", "pilot", "chute"]) != flying:
			flying = not flying
		var speed := absf(player.get_parent().rides.car.speed) if how == "drive" else 9.0
		reach = lerpf(reach, 11.0 if player.indoors else (130.0 if flying else (34.0 if how in ["", "bike"] else 44.0 + 2.6 * speed)), minf(1.0, delta * 2.5))
		var here := Vector2(player.global_position.x, player.global_position.z)
		var art := Art.of(world)
		var state := "%s %d" % [art.ready, art.shapes]
		if state != drawn:
			drawn = state
			ground.queue_redraw()
		plate.position = size / 2.0
		marks.position = size / 2.0
		ground.transform = Transform2D(player.yaw, Vector2.ZERO).scaled_local(Vector2.ONE * R / reach).translated_local(-here)
		way.transform = ground.transform
		way.visible = guide != null and guide.on
		if way.visible:
			way.queue_redraw()
		marks.queue_redraw()

func _draw() -> void:
	draw_circle(size / 2.0, R + 3.0, Color(Style.INK, 0.75), true, -1.0, true)

## Drawn once, then only moved and turned.
func _draw_ground() -> void:
	Art.of(world).draw_on(ground, true)

func _draw_way() -> void:
	if guide == null or not guide.on:
		return
	var line: PackedVector2Array = guide.path
	if line.size() > 1:
		line[0] = Vector2(player.global_position.x, player.global_position.z)
		way.draw_polyline(line, Color("123a5c"), 7.0 * reach / R)
		way.draw_polyline(line, Color("4aa7f0"), 4.4 * reach / R)

func _draw_marks() -> void:
	if player == null:
		return
	var here := Vector2(player.global_position.x, player.global_position.z)
	var k := R / reach
	var turn: float = player.yaw
	_signs(here, turn, k)
	for id: String in people:
		var p: Vector3 = people[id].global_position
		var at := (Vector2(p.x, p.z) - here).rotated(turn) * k
		if at.length() < R - 3.0:
			marks.draw_circle(at, 3.6, Style.INK, true, -1.0, true)
			marks.draw_circle(at, 2.4, Style.CREAM, true, -1.0, true)
	for id: String in world.landmarks:
		_landmark(id, (world.landmarks[id] - here).rotated(turn) * k)
	for id: String in goals.call():
		if world.places.has(id):
			var p: Vector3 = world.places[id]["pos"]
			var at := ((Vector2(p.x, p.z) - here).rotated(turn) * k).limit_length(R - 5.0)
			marks.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -6), at + Vector2(5, 0), at + Vector2(0, 6), at + Vector2(-5, 0)]), Style.INK)
			marks.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -4.4), at + Vector2(3.6, 0), at + Vector2(0, 4.4), at + Vector2(-3.6, 0)]), Style.BRASS)
	marks.draw_arc(Vector2.ZERO, R + 1.0, 0, TAU, 64, Color(Style.CREAM, 0.55), 1.5, true)
	# The qibla is north. A small Kaaba marks it on the rim.
	var q := Vector2(0, -1).rotated(turn) * (R + 1.0)
	marks.draw_rect(Rect2(q - Vector2(5, 5), Vector2(10, 10)), Color("17181a"))
	marks.draw_rect(Rect2(q - Vector2(5, 2.5), Vector2(10, 2)), Style.BRASS)
	var face: float = guide.facing() if guide else player.model.global_rotation.y
	var ahead := Vector2(sin(face), cos(face)).rotated(turn)
	var side := ahead.orthogonal()
	marks.draw_circle(Vector2.ZERO, 10.5, Color(Style.INK, 0.85), true, -1.0, true)
	marks.draw_colored_polygon(PackedVector2Array([ahead * 9.0, -ahead * 6.0 + side * 6.0, -ahead * 3.0, -ahead * 6.0 - side * 6.0]), Color.WHITE)

## Shops and services stay upright while the map turns. At speed only what one looks for from a car.
func _signs(here: Vector2, turn: float, k: float) -> void:
	var art := Art.of(world)
	if not art.ready or not world.wide or player.indoors:
		return
	var fast := reach > 60.0
	for one: Array in art.near(here, reach * 0.9):
		if one[3] and (not fast or one[1] in Art.VITAL):
			art.sign_at(marks, one[1], (one[0] - here).rotated(turn) * k, 6.5)
	var known: Dictionary = GameState.city.get("known", {})
	for id: String in known:
		if world.venues.has(id):
			var v: Dictionary = world.venues[id]
			var at := Vector2(v["door"].x, v["door"].z) - here
			var what: String = Art.SIGN_OF.get(v["kind"], "grocer")
			if at.length() < reach * 0.9 and (not fast or what in Art.VITAL):
				art.sign_at(marks, what, at.rotated(turn) * k, 6.5)

func _landmark(id: String, at: Vector2) -> void:
	if at.length() > R - 8.0:
		return
	marks.draw_circle(at, 7.5, Color(Style.INK, 0.85), true, -1.0, true)
	match id:
		"masjid":
			marks.draw_circle(at, 4.6, Style.TILE, true, -1.0, true)
			marks.draw_circle(at + Vector2(1.9, -0.9), 3.6, Color("241a1f"), true, -1.0, true)
		"home":
			marks.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -5), at + Vector2(5, -0.5), at + Vector2(-5, -0.5)]), Style.CREAM)
			marks.draw_rect(Rect2(at + Vector2(-3.2, -0.5), Vector2(6.4, 4.5)), Style.CREAM)
		"shop":
			marks.draw_rect(Rect2(at + Vector2(-3.8, -1.5), Vector2(7.6, 5.5)), Color("8fce9f"))
			marks.draw_arc(at + Vector2(0, -1.5), 2.2, PI, TAU, 10, Color("8fce9f"), 1.3, true)
		"water":
			marks.draw_circle(at + Vector2(0, 1.2), 3.2, Color("7fc4dd"), true, -1.0, true)
			marks.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -5), at + Vector2(2.8, 0.3), at + Vector2(-2.8, 0.3)]), Color("7fc4dd"))
