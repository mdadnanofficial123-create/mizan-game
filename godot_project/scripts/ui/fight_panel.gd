extends Control
## Shown only in a fight: who stands there, how much fight is left in them, and the keys.

const Style := preload("res://scripts/ui/style.gd")
const KEYS := [["LMB", "Strike"], ["RMB", "Block"], ["Space", "Step aside"], ["X", "Push"], ["V", "Hold back"], ["E", "Calm"]]

var fight: Node
var shown := 1.0
var trace := 1.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false

func _process(delta: float) -> void:
	visible = fight.foe != null and not fight.game.busy
	if not visible:
		shown = 1.0
		trace = 1.0
		return
	var goal: float = clampf(fight.game.city.harm.health(fight.foe) / 100.0, 0.0, 1.0) if GameState.explore else clampf((fight.heat - fight.bruise * 0.5) / maxf(1.0, fight.most), 0.0, 1.0)
	shown = lerpf(shown, goal, 1.0 - exp(-delta * 12.0))
	trace = maxf(shown, move_toward(trace, shown, delta * 0.35))
	queue_redraw()

func _draw() -> void:
	var font := get_theme_default_font()
	var wide := 300.0
	var x := (size.x - wide) / 2.0
	var y := 34.0
	var who: String = fight.game.actions.name_of(fight.foe).get_slice(",", 0) + ("   sparring" if fight.sparring else "")
	draw_string_outline(font, Vector2(x, y - 5), who, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 5, Color(0, 0, 0, 0.7))
	draw_string(font, Vector2(x, y - 5), who, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Style.CREAM)
	draw_rect(Rect2(x - 2, y - 2, wide + 4, 13), Color(0.04, 0.06, 0.08, 0.7))
	draw_rect(Rect2(x, y, wide * trace, 9), Color(1, 0.9, 0.8, 0.7))
	draw_rect(Rect2(x, y, wide * shown, 9), Style.ROSE if fight.opening <= 0.0 else Color("e6c33a"))
	# How much anger is left: one mark for each step.
	for i in fight.most:
		draw_circle(Vector2(x + wide - 6 - i * 13, y - 10), 4.0, Color("e08a2e") if i < fight.heat else Color(0, 0, 0, 0.45), true, -1.0, true)
	var total := 0.0
	for k: Array in KEYS:
		total += font.get_string_size(k[0], 0, -1, 12).x + font.get_string_size(k[1], 0, -1, 12).x + 30
	var at := (size.x - total) / 2.0
	for k: Array in KEYS:
		var a: float = font.get_string_size(k[0], 0, -1, 12).x
		draw_rect(Rect2(at, y + 18, a + 10, 18), Color(0.95, 0.92, 0.85, 0.9))
		draw_string(font, Vector2(at + 5, y + 31), k[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("22252a"))
		draw_string_outline(font, Vector2(at + a + 14, y + 31), k[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, Color(0, 0, 0, 0.7))
		draw_string(font, Vector2(at + a + 14, y + 31), k[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Style.CREAM)
		at += a + font.get_string_size(k[1], 0, -1, 12).x + 30
