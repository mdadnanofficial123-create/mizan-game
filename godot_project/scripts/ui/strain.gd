extends Control
## What a worn-out body does to the eyes: heavy lids when tired, a swimming edge when thirsty, a beating frame under stress.

var game: Node3D
var lid := 0.0  # 0 open, 1 closed.
var next := 6.0
var hold := 0.0
var nod := false  # Asleep for a second. Whoever drives now is in trouble.
var time := 0.0
var edge := 0.0
var tone := Color.BLACK

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _process(delta: float) -> void:
	var on: bool = GameState.explore and game != null and game.city != null and game.city.on and not game.sheet.visible
	var c := GameState.city
	var tired := clampf((22.0 - float(c.get("energy", 100.0))) / 22.0, 0.0, 1.0) if on else 0.0
	var dry := clampf((16.0 - float(c.get("water", 100.0))) / 16.0, 0.0, 1.0) if on else 0.0
	var tense := clampf((float(c.get("stress", 0.0)) - 70.0) / 30.0, 0.0, 1.0) if on else 0.0
	time += delta
	var goal := tired * 0.22
	if tired > 0.0 and not game.busy:
		next -= delta
		if next <= 0.0:
			nod = tired > 0.55
			hold = 0.95 if nod else 0.16
			next = randf_range(5.0, 9.0) + (1.0 - tired) * 8.0
			if nod and game.rides.mode == "drive":
				game.hud.show_toast("Your head drops. Stop the car and sleep before somebody pays for it.", 3.0)
	if hold > 0.0:
		hold -= delta
		goal = 1.0
	else:
		nod = false
	lid = move_toward(lid, goal, delta * (6.0 if goal > lid else 2.4))
	var beat := pow(maxf(0.0, sin(time * 7.5)), 6.0)
	edge = lerpf(edge, maxf(dry * (0.55 + 0.2 * sin(time * 1.7)), tense * (0.35 + 0.4 * beat)), minf(1.0, delta * 8.0))
	tone = Color("6b4a1c") if dry > tense else Color("4a1018")
	visible = lid > 0.01 or edge > 0.01
	if visible:
		queue_redraw()

func _draw() -> void:
	if edge > 0.01:
		for q: Array in [[Vector2.ZERO, Vector2(size.x, 0), Vector2(0, 150)], [Vector2(size.x, size.y), Vector2(0, size.y), Vector2(0, -150)], [Vector2(0, size.y), Vector2.ZERO, Vector2(190, 0)], [Vector2(size.x, 0), size, Vector2(-190, 0)]]:
			draw_polygon([q[0], q[1], q[1] + q[2], q[0] + q[2]], [Color(tone, edge * 0.75), Color(tone, edge * 0.75), Color(tone, 0), Color(tone, 0)])
	if lid > 0.01:
		var deep := size.y * 0.56 * lid
		for s: float in [0.0, 1.0]:
			var pts := PackedVector2Array([Vector2(0, size.y * s), Vector2(size.x, size.y * s)])
			var tones := PackedColorArray([Color("0a0507"), Color("0a0507")])
			for i in range(24, -1, -1):
				var x := i / 24.0
				var y := deep * (1.0 - 0.32 * lid * sin(x * PI) * (1.0 - lid * 0.9))
				pts.append(Vector2(size.x * x, y if s == 0.0 else size.y - y))
				tones.append(Color("0a0507", lid * lid))
			draw_polygon(pts, tones)
