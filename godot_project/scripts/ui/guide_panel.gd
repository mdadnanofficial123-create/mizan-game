extends Control
## The next turn, large, and how far it still is. Stands above the small map while a way is shown.

const Style := preload("res://scripts/ui/style.gd")
const Glyphs := preload("res://scripts/ui/glyphs.gd")
const BLUE := Color("4aa7f0")

var guide: Node

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(236, 44)
	hide()

func _process(_delta: float) -> void:
	visible = guide != null and guide.on
	if visible:
		queue_redraw()

func _draw() -> void:
	var font := get_theme_default_font()
	Style.pane(self, Rect2(0, 0, size.x, 44), 0.6, 9)
	Glyphs.shaded(self, Rect2(4, 4, 36, 36), BLUE.lightened(0.1), BLUE.darkened(0.25), 8)
	arrow(self, guide.turn, Vector2(22, 22), 11.0)
	var big: String = guide.words() if guide.turn in ["back", "there"] else ("%s in %d m" % [guide.words(), _round(guide.turn_in)] if guide.turn != "straight" else "Straight on, %d m" % _round(guide.left))
	draw_string(font, Vector2(48, 19), big, HORIZONTAL_ALIGNMENT_LEFT, size.x - 54, 14, Style.CREAM)
	draw_string(font, Vector2(48, 35), "%s, %d m" % [guide.name_text, _round(guide.left)], HORIZONTAL_ALIGNMENT_LEFT, size.x - 54, 11, Style.SOFT)

static func _round(m: float) -> int:
	return int(m / 10.0) * 10 if m >= 30.0 else int(m)

static func arrow(on: CanvasItem, way: String, c: Vector2, s: float) -> void:
	var line := PackedVector2Array()
	var head := Vector2.UP
	match way:
		"straight": line = [Vector2(0, 0.95), Vector2(0, -0.4)]
		"left", "right":
			line = [Vector2(0.5, 0.95), Vector2(0.5, -0.1), Vector2(0.35, -0.35), Vector2(-0.2, -0.35)]
			head = Vector2.LEFT
		"back":
			line = [Vector2(0.55, 0.9), Vector2(0.55, -0.35), Vector2(0.3, -0.75), Vector2(-0.2, -0.75), Vector2(-0.45, -0.35), Vector2(-0.45, 0.25)]
			head = Vector2.DOWN
		_:
			Glyphs.draw(on, "check", c, s)
			return
	var tip := line[line.size() - 1]
	var tri := PackedVector2Array([tip + head * 0.75, tip + head.orthogonal() * 0.5, tip - head.orthogonal() * 0.5])
	var flip := Vector2(-1 if way == "right" else 1, 1)
	for i in line.size():
		line[i] = c + line[i] * flip * s
	for i in 3:
		tri[i] = c + tri[i] * flip * s
	on.draw_polyline(line, Color.WHITE, s * 0.32, true)
	on.draw_colored_polygon(tri, Color.WHITE)
