extends Control
## Health, stamina, food and water, always in view beside the small map. Bars slide, a blow leaves a pale trace,
## and what runs low glows.

const Style := preload("res://scripts/ui/style.gd")
const ROWS := [["health", "Health", Color("d0584e")], ["stamina", "Stamina", Color("7fc06a")], ["food", "Food", Color("d9a04a")], ["water", "Water", Color("5aa7d6")]]

var game: Node3D
var shown := {}
var trace := 100.0
var time := 0.0
var red: ColorRect

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(176, 66)
	size = custom_minimum_size

func value(id: String) -> float:
	match id:
		"health": return game.city.body.health
		"stamina": return game.city.body.stamina * 100.0
	return float(GameState.city.get(id, 0.0))

func _process(delta: float) -> void:
	visible = GameState.explore and game != null and game.city != null and game.city.on
	if not visible:
		return
	time += delta
	for r: Array in ROWS:
		var goal := value(r[0])
		shown[r[0]] = lerpf(float(shown.get(r[0], goal)), goal, 1.0 - exp(-delta * 9.0))
	trace = maxf(shown["health"], move_toward(trace, shown["health"], delta * 22.0))
	queue_redraw()

func _draw() -> void:
	var font := get_theme_default_font()
	var y := 0.0
	for r: Array in ROWS:
		var big: bool = r[0] in ["health", "stamina"]
		var tall := 9.0 if big else 5.0
		var wide := 176.0 if big else 118.0
		var v: float = shown.get(r[0], 0.0)
		var tone: Color = r[2]
		var low := v < 25.0
		if low:
			tone = tone.lerp(Color.WHITE, 0.25 + 0.25 * sin(time * 6.0))
		var box := Rect2(0, y, wide, tall)
		draw_rect(box.grow(1.5), Color(0.04, 0.06, 0.08, 0.62))
		if r[0] == "health" and trace > v + 0.5:
			draw_rect(Rect2(0, y, wide * trace / 100.0, tall), Color(1, 0.9, 0.8, 0.65))
		draw_rect(Rect2(0, y, wide * v / 100.0, tall), tone)
		draw_rect(Rect2(0, y, wide * v / 100.0, tall * 0.35), Color(1, 1, 1, 0.16))
		if big:
			draw_string_outline(font, Vector2(wide + 6, y + tall), "%s %d" % [r[1], roundi(v)], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 4, Color(0, 0, 0, 0.7))
			draw_string(font, Vector2(wide + 6, y + tall), "%s %d" % [r[1], roundi(v)], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Style.CREAM)
		else:
			draw_string_outline(font, Vector2(wide + 6, y + tall + 2), r[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, 4, Color(0, 0, 0, 0.7))
			draw_string(font, Vector2(wide + 6, y + tall + 2), r[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Style.SOFT if not low else Style.CREAM)
		y += tall + (8.0 if big else 9.0)
