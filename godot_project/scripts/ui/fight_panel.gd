extends Control
## Shown only in a fight: who stands there, how much fight is left in them, and the keys.

const Style := preload("res://scripts/ui/style.gd")

var fight: Node
var shown := 1.0
var trace := 1.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false

func _process(delta: float) -> void:
	visible = fight.foe != null and is_instance_valid(fight.foe) and not fight.game.busy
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
	var wide := 320.0
	var x := (size.x - wide) / 2.0
	var y := 40.0
	Style.pane(self, Rect2(x - 14, 12, wide + 28, 46), 0.6, 13)
	var who: String = fight.game.actions.name_of(fight.foe).get_slice(",", 0) + ("   sparring" if fight.sparring else "")
	draw_string(font, Vector2(x, y - 9), who, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Style.CREAM)
	Style.gauge(self, Rect2(x, y + 1, wide, 6), shown, Color("f0685f") if fight.opening <= 0.0 else Color("f0c04a"), trace)
	# How much anger is left: one mark for each step.
	for i in fight.most:
		draw_circle(Vector2(x + wide - 5 - i * 13, y - 14), 4.0, Color("f0954a") if i < fight.heat else Color(1, 1, 1, 0.16), true, -1.0, true)
	var keys: Array = fight.keys()
	var total := 0.0
	for k: Array in keys:
		total += font.get_string_size(k[0], 0, -1, 11).x + font.get_string_size(k[1], 0, -1, 11).x + 28
	var at := (size.x - total) / 2.0
	Style.pane(self, Rect2(at - 10, 64, total + 6, 24), 0.36, 9)
	for k: Array in keys:
		var a: float = font.get_string_size(k[0], 0, -1, 11).x
		Style.pane(self, Rect2(at, 68, a + 10, 16), 0.92, 4, Style.CREAM)
		draw_string(font, Vector2(at + 5, 80), k[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("22252a"))
		draw_string(font, Vector2(at + a + 14, 80), k[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Style.CREAM)
		at += a + font.get_string_size(k[1], 0, -1, 11).x + 28
