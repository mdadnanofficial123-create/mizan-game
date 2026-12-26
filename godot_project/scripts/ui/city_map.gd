extends Control
## The whole city, north up. M opens and closes it.

const Style := preload("res://scripts/ui/style.gd")

var world: Node3D
var player: CharacterBody3D
var goals: Callable

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()

func _process(_delta: float) -> void:
	if visible:
		queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(Style.INK, 0.82))
	var k := (size.y - 70.0) / 206.0
	draw_set_transform(size / 2.0 - Vector2(0, 2.0 * k))
	var frame := Rect2(Vector2(-103, -101) * k, Vector2(206, 206) * k)
	draw_rect(frame, Color("77736b"))
	for s: Dictionary in world.map_shapes:
		var r := Rect2((s["at"] - s["size"] / 2.0) * k, s["size"] * k).intersection(frame)
		if r.has_area():
			draw_rect(r, Color(s["color"], 1.0))
	var font := get_theme_default_font()
	for n: String in world.names:
		var at: Vector2 = world.names[n] * k
		var wide := font.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		draw_string_outline(font, at - Vector2(wide / 2.0, -4), n, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 6, Style.INK)
		draw_string(font, at - Vector2(wide / 2.0, -4), n, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Style.CREAM)
	for s: Dictionary in world.Streets.STOPS:
		var p: Vector3 = world.Streets.stop_place(s)
		draw_rect(Rect2(Vector2(p.x, p.z) * k - Vector2(5, 5), Vector2(10, 10)), Color("2f7d6b"))
		draw_string(font, Vector2(p.x, p.z) * k + Vector2(-3.5, 4), "B", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)
	for id: String in goals.call():
		if world.places.has(id):
			var p: Vector3 = world.places[id]["pos"]
			var at := Vector2(p.x, p.z) * k
			draw_colored_polygon(PackedVector2Array([at + Vector2(0, -8), at + Vector2(6, 0), at + Vector2(0, 8), at + Vector2(-6, 0)]), Style.INK)
			draw_colored_polygon(PackedVector2Array([at + Vector2(0, -6), at + Vector2(4.6, 0), at + Vector2(0, 6), at + Vector2(-4.6, 0)]), Style.BRASS)
	var here := Vector2(player.global_position.x, player.global_position.z) * k
	var face: float = player.model.global_rotation.y
	var ahead := Vector2(sin(face), cos(face))
	draw_circle(here, 10.0, Color(Style.INK, 0.8), true, -1.0, true)
	draw_colored_polygon(PackedVector2Array([here + ahead * 9.0, here - ahead * 6.0 + ahead.orthogonal() * 6.0, here - ahead * 3.0, here - ahead * 6.0 - ahead.orthogonal() * 6.0]), Color.WHITE)
	draw_string(font, Vector2(frame.position.x, frame.position.y - 8), "The city    North is up, towards the qibla    B is a bus stop    M closes", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Style.SOFT)
