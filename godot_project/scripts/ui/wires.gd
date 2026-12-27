extends Control
## Under the wheel of a vehicle that is not yours. Not how it is done in the world, only watching and timing:
## first the two ends that flicker together are found among all the loose ones, then they are brushed against each other at the
## right moment until the engine catches. While it takes, whoever is about may notice. play() returns whether it runs.

signal ended

const Style := preload("res://scripts/ui/style.gd")
const COLORS: Array[Color] = [Color("d8574c"), Color("e3ab4a"), Color("45b5ab"), Color("8f7bd6"), Color("e6d5bd"), Color("7fae5b")]
const SIZE := Vector2(460, 210)
const CATCHES := 3  # So often the engine has to turn before it runs.

var stage := ""  # "find", "touch", "runs"
var ends: Array[Dictionary] = []  # {color, beat, shift}: two of them share both.
var pick := 0
var first := -1
var time := 0.0
var swing := 0.0  # Where the spark is, 0 to 1 and back.
var pace := 0.9
var zone := Vector2(0.4, 0.6)
var wide := 0.2
var turned := 0  # How often it has turned over.
var shake := 0.0
var spark := 0.0
var wrong := 0.0
var slips := 0
var auto := -1.0  # Set by tests: 1 it runs, 0 it is given up.
var on_turn := Callable()  # Called with 0 to 1 each time the engine turns over, and with -1 for a mistake.
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	theme = Style.theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rng.randomize()
	hide()

## `skill` 0 to about 10: fewer ends, a wider moment.
func play(skill := 0.0) -> bool:
	if auto >= 0.0:
		await get_tree().create_timer(0.2, false).timeout
		return auto > 0.5
	_deal(clampi(6 - int(skill / 4.0), 4, 6))
	wide = 0.17 + minf(skill * 0.012, 0.12)
	pace = 0.95 - minf(skill * 0.03, 0.3)
	turned = 0
	slips = 0
	first = -1
	pick = 0
	stage = "find"
	show()
	await ended
	hide()
	return stage == "runs"

func _deal(count: int) -> void:
	ends.clear()
	var hues := COLORS.duplicate()
	hues.shuffle()
	for i in count:
		ends.append({"color": hues[i], "beat": 0.55 + 0.17 * i, "shift": rng.randf()})
	var a := rng.randi() % count
	var b := (a + 1 + rng.randi() % (count - 1)) % count
	ends[b]["beat"] = ends[a]["beat"]
	ends[b]["shift"] = ends[a]["shift"]

## How bright an end glows now: a short flicker once in every beat.
func glow(i: int) -> float:
	var k := fposmod(time / float(ends[i]["beat"]) + float(ends[i]["shift"]), 1.0)
	return maxf(0.0, 1.0 - k * 3.2)

func twins(a: int, b: int) -> bool:
	return a != b and ends[a]["beat"] == ends[b]["beat"]

func _process(delta: float) -> void:
	if not visible:
		return
	time += delta
	shake = move_toward(shake, 0.0, delta * 2.0)
	spark = move_toward(spark, 0.0, delta * 3.0)
	wrong = move_toward(wrong, 0.0, delta * 2.0)
	if stage == "touch":
		swing = pingpong(time * pace, 1.0)
	queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if not visible or event.is_echo():
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		ended.emit()
	elif stage == "find" and (event.is_action_pressed("move_left") or event.is_action_pressed("ui_left")):
		get_viewport().set_input_as_handled()
		pick = posmod(pick - 1, ends.size())
	elif stage == "find" and (event.is_action_pressed("move_right") or event.is_action_pressed("ui_right")):
		get_viewport().set_input_as_handled()
		pick = posmod(pick + 1, ends.size())
	elif event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		act()

func act() -> void:
	if stage == "find":
		if first < 0:
			first = pick
		elif first == pick:
			first = -1
		elif twins(first, pick):
			stage = "touch"
			time = 0.0
			spark = 1.0
			_place()
		else:
			first = -1
			_slip()
	elif stage == "touch":
		if swing >= zone.x and swing <= zone.y:
			turned += 1
			shake = 1.0
			spark = 1.0
			if on_turn.is_valid():
				on_turn.call(float(turned) / CATCHES)
			if turned >= CATCHES:
				stage = "runs"
				ended.emit()
			else:
				pace *= 1.18
				_place()
		else:
			_slip()

func _place() -> void:
	zone.x = rng.randf_range(0.1, 0.88 - wide)
	zone.y = zone.x + wide

func _slip() -> void:
	wrong = 1.0
	slips += 1
	if on_turn.is_valid():
		on_turn.call(-1.0)

func _draw() -> void:
	if ends.is_empty():
		return
	var jog := Vector2(sin(time * 71.0), cos(time * 57.0)) * shake * 3.0
	var o := Vector2((size.x - SIZE.x) / 2.0, size.y - SIZE.y - 100.0) + jog
	# The open cover below the wheel: a rim, the dark hollow, two screws.
	var rim := StyleBoxFlat.new()
	rim.bg_color = Color("33363c")
	rim.set_corner_radius_all(20)
	rim.border_color = Color("565b63")
	rim.set_border_width_all(3)
	rim.shadow_color = Color(0, 0, 0, 0.35)
	rim.shadow_size = 10
	draw_style_box(rim, Rect2(o, SIZE))
	var hollow := StyleBoxFlat.new()
	hollow.bg_color = Color("111215")
	hollow.set_corner_radius_all(12)
	draw_style_box(hollow, Rect2(o + Vector2(20, 20), SIZE - Vector2(40, 40)))
	for s in 2:
		var c := o + Vector2(10 if s == 0 else SIZE.x - 10, SIZE.y / 2.0)
		draw_circle(c, 5.0, Color("8b9098"), true, -1.0, true)
		draw_line(c - Vector2(3, 2), c + Vector2(3, 2), Color("33363c"), 1.5, true)
	if stage == "find":
		_draw_ends(o)
	else:
		_draw_touch(o)
	var say := "A and D to choose, E to take: which two flicker together?" if stage == "find" else "E when the ends meet in the light    %d of %d" % [mini(turned + 1, CATCHES), CATCHES]
	var font := get_theme_default_font()
	var length := font.get_string_size(say, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	var at := Vector2(size.x / 2.0 - length / 2.0, o.y - jog.y + SIZE.y + 22.0)
	draw_string_outline(font, at, say, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 6, Style.INK)
	draw_string(font, at, say, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Style.SOFT.lerp(Style.ROSE, wrong))

func _wire(from: Vector2, to: Vector2, color: Color, sag: float) -> void:
	var line := PackedVector2Array()
	for i in 21:
		var k := i / 20.0
		line.append(from.lerp(to, smoothstep(0.0, 1.0, k)) * Vector2(1, 0) + Vector2(0, lerpf(from.y, to.y, k)) + Vector2(sin(k * PI) * sag, 0))
	draw_polyline(line, color.darkened(0.55), 9.0, true)
	draw_polyline(line, color, 6.0, true)
	var light := PackedVector2Array()
	for p in line:
		light.append(p + Vector2(-1.4, -0.8))
	draw_polyline(light, color.lightened(0.35), 1.4, true)

func _tip(at: Vector2, bright: float, way := Vector2.DOWN) -> void:
	draw_line(at, at + way * 15.0, Color("b8763f").lightened(0.2 + 0.5 * bright), 3.2, true)
	if bright > 0.01:
		for r: float in [16.0, 10.0, 5.0]:
			draw_circle(at + way * 15.0, r * (0.5 + 0.5 * bright), Color(1.0, 0.86, 0.5, 0.22 * bright if r > 5.0 else bright), true, -1.0, true)

func _draw_ends(o: Vector2) -> void:
	var n := ends.size()
	for i in n:
		var x := o.x + 58.0 + (SIZE.x - 116.0) * i / float(n - 1)
		var held := i == first
		var low := 128.0 if held else (112.0 if i == pick else 100.0) + sin(i * 2.3) * 8.0
		var tip := Vector2(x, o.y + low)
		_wire(Vector2(o.x + SIZE.x / 2.0 + (x - o.x - SIZE.x / 2.0) * 0.72, o.y + 21.0), tip, ends[i]["color"], sin(i * 1.7) * 12.0)
		_tip(tip, glow(i))
		if i == pick or held:
			draw_arc(tip + Vector2(0, 9), 19.0, 0.0, TAU, 32, Style.CREAM if i == pick else Style.TILE, 2.0, true)

func _draw_touch(o: Vector2) -> void:
	var a: Dictionary = ends[first]
	var b: Dictionary = ends[pick]
	var mid := o + Vector2(SIZE.x / 2.0, 92.0)
	var gap := 10.0 + 46.0 * absf(swing - (zone.x + zone.y) / 2.0) * 1.6
	_wire(Vector2(o.x + 110.0, o.y + 21.0), mid + Vector2(-gap - 15.0, 0), a["color"], -18.0)
	_wire(Vector2(o.x + SIZE.x - 110.0, o.y + 21.0), mid + Vector2(gap + 15.0, 0), b["color"], 18.0)
	_tip(mid + Vector2(-gap - 15.0, 0), spark, Vector2.RIGHT)
	_tip(mid + Vector2(gap + 15.0, 0), spark, Vector2.LEFT)
	if spark > 0.02:
		for i in 9:
			var way := Vector2.from_angle(i * 0.7 + turned * 1.3) * (14.0 + 26.0 * fposmod(sin(i * 12.9) * 43.7, 1.0)) * (1.2 - spark * 0.5)
			draw_line(mid + way * 0.4, mid + way, Color(1.0, 0.9, 0.6, spark), 1.8, true)
	# The strip along which the ends move, and the place where they catch.
	var left := o + Vector2(50, 158)
	var long := SIZE.x - 100.0
	draw_line(left, left + Vector2(long, 0), Color("565b63"), 4.0, true)
	draw_line(left + Vector2(long * zone.x, 0), left + Vector2(long * zone.y, 0), Style.BRASS, 8.0, true)
	draw_circle(left + Vector2(long * swing, 0), 8.0, Style.ROSE if wrong > 0.1 else Style.CREAM, true, -1.0, true)
	for i in CATCHES:
		draw_circle(o + Vector2(SIZE.x / 2.0 + (i - 1) * 18.0, 37.0), 4.5, Style.TILE if i < turned else Color("3a3d44"), true, -1.0, true)
