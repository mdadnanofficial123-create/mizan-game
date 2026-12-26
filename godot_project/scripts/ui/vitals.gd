extends Control
## Health, stamina, food, water, energy and calm, right under the small map and as wide as it needs. Never wider than WIDE, so
## that it cannot reach the dialogue in the middle. A blow leaves a pale trace, and what runs low glows.

const Style := preload("res://scripts/ui/style.gd")
const WIDE := 236.0
const ROWS := [["health", Color("ee5f57")], ["stamina", Color("8fd676")], ["food", Color("f0b152")], ["water", Color("63b8ea")], ["energy", Color("b9a0f0")], ["calm", Color("6fd3bf")]]
const HIGH := 63.0

var game: Node3D
var shown := {}
var trace := 100.0
var time := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(WIDE, HIGH)

func value(id: String) -> float:
	match id:
		"health": return game.city.body.health
		"calm": return 100.0 - float(GameState.city.get("stress", 0.0))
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
	Style.pane(self, Rect2(0, 0, WIDE, HIGH), 0.46, 9)
	for i in ROWS.size():
		var id: String = ROWS[i][0]
		var tone: Color = ROWS[i][1]
		var v: float = shown.get(id, 0.0)
		if v < 25.0:
			tone = tone.lerp(Color.WHITE, 0.3 + 0.3 * sin(time * 6.0))
		if i < 2:
			var y := 7.0 + i * 13.0
			_icon(id, Vector2(14, y + 4), tone)
			Style.gauge(self, Rect2(26, y, WIDE - 62, 8), v / 100.0, tone, trace / 100.0 if i == 0 else 0.0)
			if i == 1:  # What tiredness has taken away.
				var most: float = game.city.physique.breath_most()
				if most < 0.99:
					draw_rect(Rect2(26 + (WIDE - 62) * most, y, (WIDE - 62) * (1.0 - most), 8), Color(ROWS[4][1], 0.35))
			draw_string(font, Vector2(WIDE - 32, y + 8.5), str(roundi(v)), HORIZONTAL_ALIGNMENT_RIGHT, 24, 11, Style.CREAM)
		else:
			var x := (i % 2) * (WIDE - 16) / 2.0
			var y := 38.0 + 15.0 * int(i / 2 - 1)
			_icon(id, Vector2(14 + x, y), tone)
			Style.gauge(self, Rect2(26 + x, y - 2.0, (WIDE - 16) / 2.0 - 24, 4), v / 100.0, tone)

func _icon(id: String, at: Vector2, tone: Color) -> void:
	match id:
		"health":
			draw_circle(at + Vector2(-1.9, -1.2), 2.4, tone, true, -1.0, true)
			draw_circle(at + Vector2(1.9, -1.2), 2.4, tone, true, -1.0, true)
			draw_colored_polygon(PackedVector2Array([at + Vector2(-4.1, -0.2), at + Vector2(4.1, -0.2), at + Vector2(0, 4.6)]), tone)
		"stamina":
			draw_colored_polygon(PackedVector2Array([at + Vector2(1.6, -5), at + Vector2(-3.4, 0.9), at + Vector2(-0.4, 0.9)]), tone)
			draw_colored_polygon(PackedVector2Array([at + Vector2(-1.6, 5), at + Vector2(3.4, -0.9), at + Vector2(0.4, -0.9)]), tone)
		"energy":  # A moon: the need for sleep.
			draw_arc(at + Vector2(0.6, 0), 3.4, PI * 0.35, PI * 1.65, 12, tone, 2.4, true)
		"calm":  # A leaf.
			draw_colored_polygon(PackedVector2Array([at + Vector2(-4, 3.6), at + Vector2(-3.4, -1.4), at + Vector2(0.4, -4.2), at + Vector2(4.4, -4.4), at + Vector2(4.0, -0.2), at + Vector2(1.2, 3.2)]), tone)
			draw_line(at + Vector2(-4.6, 4.6), at + Vector2(1.6, -1.6), Color("0d1216"), 1.0, true)
		"food":
			draw_arc(at + Vector2(0, -0.5), 3.6, 0, PI, 10, tone, 2.6, true)
			draw_line(at + Vector2(-4.6, -1), at + Vector2(4.6, -1), tone, 1.4, true)
		"water":
			draw_circle(at + Vector2(0, 1.2), 2.9, tone, true, -1.0, true)
			draw_colored_polygon(PackedVector2Array([at + Vector2(-2.6, 0.2), at + Vector2(0, -4.8), at + Vector2(2.6, 0.2)]), tone)
