extends Control
## The whole city, north up. M opens and closes it.

const Style := preload("res://scripts/ui/style.gd")

signal clicked(at: Variant)

var world: Node3D
var player: CharacterBody3D
var goals: Callable
var guide: Node
var freed := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()

func _process(_delta: float) -> void:
	if visible:
		queue_redraw()
		if world.wide and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			freed = true
	elif freed:
		freed = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func scale_now() -> float:
	return (size.y - 70.0) / (578.0 if world.wide else 206.0)

func middle() -> Vector2:
	return size / 2.0 - (Vector2(-62.0, 60.0) if world.wide else Vector2(0, 2)) * scale_now()

func _input(event: InputEvent) -> void:
	if not visible or world == null or not world.wide:
		return
	if event is InputEventMouseButton and event.pressed:
		get_viewport().set_input_as_handled()
		if event.button_index == MOUSE_BUTTON_LEFT:
			clicked.emit((event.position - middle()) / scale_now())
			get_tree().call_group("sound", "play", "click")
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			clicked.emit(null)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(Style.INK, 0.82))
	var area := Rect2(-352, -228, 580, 576) if world.wide else Rect2(-103, -101, 206, 206)
	var k := scale_now()
	draw_set_transform(middle())
	var frame := Rect2(area.position * k, area.size * k)
	draw_rect(frame, Color("77736b"))
	for s: Dictionary in world.map_shapes:
		var r := Rect2((s["at"] - s["size"] / 2.0) * k, s["size"] * k).intersection(frame)
		if r.has_area():
			draw_rect(r, Color(s["color"], 1.0))
	var font := get_theme_default_font()
	for n: String in world.names:
		var at: Vector2 = world.names[n] * k
		if world.wide and not world.Outskirts.NAMES.has(n) and not n in ["Home", "Market", "City Park"]:
			continue
		var wide := font.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		draw_string_outline(font, at - Vector2(wide / 2.0, -4), n, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 6, Style.INK)
		draw_string(font, at - Vector2(wide / 2.0, -4), n, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Style.CREAM)
	for s: Dictionary in world.Streets.STOPS:
		var p: Vector3 = world.Streets.stop_place(s)
		draw_rect(Rect2(Vector2(p.x, p.z) * k - Vector2(5, 5), Vector2(10, 10)), Color("2f7d6b"))
		draw_string(font, Vector2(p.x, p.z) * k + Vector2(-3.5, 4), "B", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)
	if world.wide:
		var known: Dictionary = GameState.city.get("known", {})
		for id: String in world.venues:
			var v: Dictionary = world.venues[id]
			var p := Vector2(v["door"].x, v["door"].z) * k
			draw_circle(p, 3.6, Style.INK, true, -1.0, true)
			draw_circle(p, 2.6, Style.TILE if known.has(id) else Color(Style.CREAM, 0.35), true, -1.0, true)
			if known.has(id) and p.distance_to(get_local_mouse_position() - middle()) < 12.0:
				draw_string_outline(font, p + Vector2(8, 4), v["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 6, Style.INK)
				draw_string(font, p + Vector2(8, 4), v["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Style.BRASS)
		for s: Dictionary in GameState.city.get("vehicles", []):
			if s["at"].size() == 4:
				draw_rect(Rect2(Vector2(s["at"][0], s["at"][2]) * k - Vector2(3, 3), Vector2(6, 6)), Color("7fc4dd"))
	if guide and guide.on and guide.path.size() > 1:
		var line := PackedVector2Array()
		for q: Vector2 in guide.path:
			line.append(q * k)
		draw_polyline(line, Color("123a5c"), 6.0, true)
		draw_polyline(line, Color("4aa7f0"), 3.6, true)
		draw_string_outline(font, Vector2(frame.position.x + 12, frame.end.y - 12), "To %s, %d m    Right click takes the mark away" % [guide.name_text, int(guide.left)], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 6, Style.INK)
		draw_string(font, Vector2(frame.position.x + 12, frame.end.y - 12), "To %s, %d m    Right click takes the mark away" % [guide.name_text, int(guide.left)], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("9fd0f7"))
	for id: String in goals.call():
		if world.places.has(id):
			var p: Vector3 = world.places[id]["pos"]
			var at := Vector2(p.x, p.z) * k
			draw_colored_polygon(PackedVector2Array([at + Vector2(0, -8), at + Vector2(6, 0), at + Vector2(0, 8), at + Vector2(-6, 0)]), Style.INK)
			draw_colored_polygon(PackedVector2Array([at + Vector2(0, -6), at + Vector2(4.6, 0), at + Vector2(0, 6), at + Vector2(-4.6, 0)]), Style.BRASS)
	var here := Vector2(player.global_position.x, player.global_position.z) * k
	var face: float = guide.facing() if guide else player.model.global_rotation.y
	var ahead := Vector2(sin(face), cos(face))
	draw_circle(here, 10.0, Color(Style.INK, 0.8), true, -1.0, true)
	draw_colored_polygon(PackedVector2Array([here + ahead * 9.0, here - ahead * 6.0 + ahead.orthogonal() * 6.0, here - ahead * 3.0, here - ahead * 6.0 - ahead.orthogonal() * 6.0]), Color.WHITE)
	draw_string(font, Vector2(frame.position.x, frame.position.y - 8), "The city    North is up, towards the qibla    B is a bus stop    " + ("Click to set your mark    " if world.wide else "") + "M closes", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Style.SOFT)
