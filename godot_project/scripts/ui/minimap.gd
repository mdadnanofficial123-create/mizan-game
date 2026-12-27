extends Control
## Small map with rounded corners that turns with the camera: the same drawing as the big map, with shops, people, goals and the qibla. It shows more at speed.

const Art := preload("res://scripts/ui/map_art.gd")
const Style := preload("res://scripts/ui/style.gd")
const R := 72.0  # Half its height, the measure for how much is seen.
const HALF := Vector2(95, 66)

var world: Node3D
var player: CharacterBody3D
var people: Dictionary = {}
var goals: Callable
var reach := 30.0
var tile := StyleBoxFlat.new()
var plate: Control  # A round window. The ground below it is drawn once and then only moved.
var ground: Node2D
var way: Node2D  # The line of the guide.
var guide: Node
var flying := false
var marks: Control
var drawn := ""
var ahead_of := 0.0  # At speed the arrow sits lower, so that more of the road ahead is seen.

## Where the arrow stands, from the middle of the disc.
func foot() -> Vector2:
	return Vector2(0, HALF.y * 0.45 * ahead_of)

## Where they are drawn just now, not where the last step of the world left them.
func spot() -> Vector2:
	var game: Node3D = player.get_parent()
	var n: Node3D = game.rides.car if game.rides and game.rides.mode == "drive" else player
	var p := n.get_global_transform_interpolated().origin
	return Vector2(p.x, p.z)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = HALF * 2.0 + Vector2(6, 8)
	tile.bg_color = Color("dcdcb4")
	tile.set_corner_radius_all(12)
	tile.corner_detail = 6
	plate = Control.new()
	plate.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.draw.connect(func() -> void: plate.draw_style_box(tile, Rect2(-HALF, HALF * 2.0)))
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
		ahead_of = move_toward(ahead_of, clampf(speed / 9.0, 0.0, 1.0) if how == "drive" else 0.0, delta * 1.5)
		var here := spot()
		var art := Art.of(world)
		var state := "%s %d" % [art.ready, art.shapes]
		if state != drawn:
			drawn = state
			ground.queue_redraw()
		plate.position = size / 2.0
		marks.position = size / 2.0
		ground.transform = Transform2D(player.yaw, foot()).scaled_local(Vector2.ONE * R / reach).translated_local(-here)
		way.transform = ground.transform
		way.visible = guide != null and guide.on
		if way.visible:
			way.queue_redraw()
		marks.queue_redraw()

func _draw() -> void:
	var box := Rect2(size / 2.0 - HALF, HALF * 2.0)
	Style.pane(self, box.grow(4.0), 0.26, 16)
	Style.pane(self, box.grow(2.0), 0.85, 14, Color("10161b"))

## Inside the map, this far from its edge?
func _inside(at: Vector2, edge: float) -> bool:
	return absf(at.x) < HALF.x - edge and absf(at.y) < HALF.y - edge

## Where the line from the arrow to a far place leaves the map.
func _to_rim(at: Vector2, edge: float) -> Vector2:
	var from := foot()
	var off := at - from
	var room := HALF - Vector2.ONE * edge
	var k := 1.0
	if absf(off.x) > 0.01:
		k = minf(k, (signf(off.x) * room.x - from.x) / off.x)
	if absf(off.y) > 0.01:
		k = minf(k, (signf(off.y) * room.y - from.y) / off.y)
	return from + off * maxf(k, 0.0)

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
	var here := spot()
	var base := foot()
	var k := R / reach
	var turn: float = player.yaw
	_signs(here, turn, k)
	for id: String in people:
		var p: Vector3 = people[id].global_position
		var at := base + (Vector2(p.x, p.z) - here).rotated(turn) * k
		if _inside(at, 5.0):
			marks.draw_circle(at, 3.6, Style.INK, true, -1.0, true)
			marks.draw_circle(at, 2.4, Style.CREAM, true, -1.0, true)
	for id: String in world.landmarks:
		_landmark(id, base + (world.landmarks[id] - here).rotated(turn) * k)
	for id: String in goals.call():
		if world.places.has(id):
			var p: Vector3 = world.places[id]["pos"]
			var at := _to_rim(base + (Vector2(p.x, p.z) - here).rotated(turn) * k, 8.0)
			marks.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -6), at + Vector2(5, 0), at + Vector2(0, 6), at + Vector2(-5, 0)]), Style.INK)
			marks.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -4.4), at + Vector2(3.6, 0), at + Vector2(0, 4.4), at + Vector2(-3.6, 0)]), Style.BRASS)
	# The qibla is north. A small Kaaba marks it on the rim.
	var q := _to_rim(base + Vector2(0, -400).rotated(turn), 1.0)
	marks.draw_rect(Rect2(q - Vector2(5, 5), Vector2(10, 10)), Color("17181a"))
	marks.draw_rect(Rect2(q - Vector2(5, 2.5), Vector2(10, 2)), Style.BRASS)
	var face: float = guide.facing() if guide else player.model.global_rotation.y
	var ahead := Vector2(sin(face), cos(face)).rotated(turn)
	var side := ahead.orthogonal()
	# What they see lies in a pale cone, and the arrow stands in a disc of its own.
	var cone := PackedVector2Array([base])
	var tones := PackedColorArray([Color(0.29, 0.65, 0.94, 0.42)])
	for i in 9:
		cone.append((base + ahead.rotated((i - 4) * 0.13) * 34.0))
		tones.append(Color(0.29, 0.65, 0.94, 0.0))
	marks.draw_polygon(cone, tones)
	marks.draw_circle(base, 9.6, Color(0, 0, 0, 0.25), true, -1.0, true)
	marks.draw_circle(base, 8.4, Color.WHITE, true, -1.0, true)
	marks.draw_colored_polygon(PackedVector2Array([base + ahead * 6.4, base - ahead * 4.6 + side * 4.4, base - ahead * 2.2, base - ahead * 4.6 - side * 4.4]), Color("2478c8"))

## Shops and services stay upright while the map turns. They come in at the rim and grow, so that nobody drives past before
## seeing them. What one looks for from a car is drawn larger at speed, everything else smaller.
func _signs(here: Vector2, turn: float, k: float) -> void:
	var art := Art.of(world)
	if not art.ready or not world.wide or player.indoors:
		return
	var fast := smoothstep(50.0, 75.0, reach)
	for one: Array in art.near(here, reach * 1.75):
		if one[3]:
			_sign(art, one[1], one[0] - here, turn, k, fast)
	var known: Dictionary = GameState.city.get("known", {})
	for id: String in known:
		if world.venues.has(id):
			var v: Dictionary = world.venues[id]
			_sign(art, Art.SIGN_OF.get(v["kind"], "grocer"), Vector2(v["door"].x, v["door"].z) - here, turn, k, fast)

func _sign(art: RefCounted, what: String, off: Vector2, turn: float, k: float, fast: float) -> void:
	var at := foot() + off.rotated(turn) * k
	var rim := minf(HALF.x - absf(at.x), HALF.y - absf(at.y))
	if rim < 5.0:
		return
	var big := lerpf(6.5, 7.0 if what in Art.VITAL else 4.4, fast)
	art.sign_at(marks, what, at, big * lerpf(0.7, 1.0, clampf((rim - 5.0) / 8.0, 0.0, 1.0)))

func _landmark(id: String, at: Vector2) -> void:
	if not _inside(at, 9.0):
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
