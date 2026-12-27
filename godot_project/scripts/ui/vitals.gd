extends Control
## Health and stamina, right under the small map and as wide as it needs. Never wider than WIDE, so
## that it cannot reach the dialogue in the middle. A blow leaves a pale trace, and what runs low glows.

const Style := preload("res://scripts/ui/style.gd")
const WIDE := 190.0
const ROWS := [["health", Color("f0685f")], ["stamina", Color("7fd6a0")]]
const HIGH := 27.0
const PAD := 10.0

var game: Node3D
var shown := {}
var trace := 100.0
var time := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(196, HIGH + 10)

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
	Style.pane(self, Rect2(1, 0, size.x - 2, HIGH + 10), 0.56, 11)
	for i in ROWS.size():
		var id: String = ROWS[i][0]
		var tone: Color = ROWS[i][1]
		var v: float = shown.get(id, 0.0)
		var spent: bool = i == 1 and game.player.winded
		if spent:  # No running before it is back above the mark.
			tone = Color("c9b458").lerp(Color("e8736a"), 0.5 + 0.5 * sin(time * 7.0))
		elif v < 25.0:
			tone = tone.lerp(Color.WHITE, 0.3 + 0.3 * sin(time * 6.0))
		var y := 7.0 + i * 13.0
		_icon(id, Vector2(6 + PAD, y + 4), tone)
		Style.gauge(self, Rect2(18 + PAD, y + 1, WIDE - 34, 5), v / 100.0, tone, trace / 100.0 if i == 0 else 0.0)
		if spent:
			draw_rect(Rect2(18 + PAD + (WIDE - 34) * 0.2, y - 1, 1.5, 9), Style.CREAM)
		if i == 1 and game.city.needs.rested() > 0.0:  # Well rested: a gold edge above the bar, as long as it lasts.
			draw_rect(Rect2(18 + PAD, y + 8.5, (WIDE - 34) * minf(1.0, game.city.needs.rested() / 8.0), 1.5), Style.BRASS)

func _icon(id: String, at: Vector2, tone: Color) -> void:
	match id:
		"health":
			draw_circle(at + Vector2(-1.9, -1.2), 2.4, tone, true, -1.0, true)
			draw_circle(at + Vector2(1.9, -1.2), 2.4, tone, true, -1.0, true)
			draw_colored_polygon(PackedVector2Array([at + Vector2(-4.1, -0.2), at + Vector2(4.1, -0.2), at + Vector2(0, 4.6)]), tone)
		"stamina":
			draw_colored_polygon(PackedVector2Array([at + Vector2(1.6, -5), at + Vector2(-3.4, 0.9), at + Vector2(-0.4, 0.9)]), tone)
			draw_colored_polygon(PackedVector2Array([at + Vector2(-1.6, 5), at + Vector2(3.4, -0.9), at + Vector2(0.4, -0.9)]), tone)
