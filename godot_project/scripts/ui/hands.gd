extends Control
## Short tasks done with the hands: repairing, cooking, fishing, first aid. play() returns how well it went, 0 to 1.
## timing: press E while the mark is in the bright zone. steady: hold the mark in the middle with A and D.
## order: press the arrows or WASD in the order shown. fill: hold E and let go in the zone.

signal ended

const Style := preload("res://scripts/ui/style.gd")
const HOW := {"timing": "E when the mark is in the light", "steady": "A and D to keep it in the middle", "order": "Press the keys in order", "fill": "Hold E, and let go in the light"}
const KEYS := {"W": KEY_W, "A": KEY_A, "S": KEY_S, "D": KEY_D}

var kind := ""
var title := ""
var at := 0.0
var speed := 1.0
var zone := Vector2(0.4, 0.6)
var rounds := 3
var turn := 0
var good := 0.0
var left := 0.0
var drift := 0.0
var word := ""
var holding := false
var flash := 0.0
var clip := ""
var auto := -1.0  # Set by tests: the result to give at once.
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	theme = Style.theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rng.randomize()
	hide()

func play(what: String, heading: String, skill := 0, act := "tidy") -> float:
	kind = what
	title = heading
	clip = act
	turn = 0
	good = 0.0
	flash = 0.0
	holding = false
	rounds = 1 if kind == "steady" else 3
	var player := get_tree().get_first_node_in_group("player")
	var was: bool = player.frozen
	player.set_frozen(true)
	if clip != "":
		player.act(clip)
	if auto >= 0.0:
		await get_tree().create_timer(0.2, false).timeout
		player.set_frozen(was)
		return auto
	var ease_by := minf(skill * 0.02, 0.1)
	speed = 0.8 - ease_by * 2.0
	zone.y = 0.16 + ease_by
	_next()
	show()
	await ended
	hide()
	player.set_frozen(was)
	return clampf(good / rounds, 0.0, 1.0)

func _next() -> void:
	at = 0.0
	left = 6.0
	if kind in ["timing", "fill"]:
		var wide := 0.16 + zone.y - zone.x if zone.y < zone.x else zone.y
		wide = clampf(wide, 0.14, 0.3)
		zone = Vector2(rng.randf_range(0.35, 0.9 - wide), 0.0)
		zone.y = zone.x + wide
	elif kind == "steady":
		at = 0.5
		drift = 0.0
	else:
		word = ""
		for i in 4 + turn:
			word += "WASD"[rng.randi() % 4]

func _score(points: float) -> void:
	good += points
	flash = 0.35 if points > 0.5 else -0.35
	turn += 1
	if clip != "":
		get_tree().get_first_node_in_group("player").act(clip)
	if turn >= rounds:
		ended.emit()
	else:
		_next()

func _process(delta: float) -> void:
	if not visible:
		return
	flash = move_toward(flash, 0.0, delta)
	match kind:
		"timing":
			at += delta * speed * 0.8
			if at >= 1.0:
				_score(0.0)
		"fill":
			if holding:
				at += delta * speed * 0.7
			if at >= 1.0 or (holding and not Input.is_action_pressed("interact")):
				holding = false
				_score(_hit())
		"steady":
			left -= delta
			drift = clampf(drift + rng.randf_range(-1.0, 1.0) * delta * 5.0, -0.7, 0.7)
			at = clampf(at + (drift + (at - 0.5) * 0.9 + 1.3 * Input.get_axis("move_left", "move_right")) * delta * speed * 0.8, 0.0, 1.0)
			good += delta / 6.0 * (1.0 if absf(at - 0.5) < 0.17 else 0.25 if absf(at - 0.5) < 0.32 else 0.0)
			if left <= 0.0:
				ended.emit()
		"order":
			left -= delta
			if left <= 0.0:
				_score(0.0)
	queue_redraw()

func _hit() -> float:
	if at >= zone.x and at <= zone.y:
		return 1.0
	return 0.4 if absf(at - (zone.x + zone.y) / 2.0) < (zone.y - zone.x) else 0.0

func _unhandled_input(event: InputEvent) -> void:
	if not visible or event.is_echo():
		return
	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		if kind == "timing" and at > 0.05:
			_score(_hit())
		elif kind == "fill":
			holding = true
	elif kind == "order" and (event is InputEventKey or event is InputEventAction) and event.is_pressed() and word != "":
		for k: String in KEYS:
			if (event is InputEventKey and event.physical_keycode == KEYS[k]) or event.is_action_pressed({"W": "move_forward", "A": "move_left", "S": "move_back", "D": "move_right"}[k]) or event.is_action_pressed({"W": "ui_up", "A": "ui_left", "S": "ui_down", "D": "ui_right"}[k]):
				get_viewport().set_input_as_handled()
				if word[0] == k:
					word = word.substr(1)
					if word == "":
						_score(1.0)
				else:
					_score(0.3)
				return
	elif event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		ended.emit()

func _draw() -> void:
	var c := Vector2(size.x / 2.0, size.y - 120.0)
	var w := 320.0
	var font := get_theme_default_font()
	var put := func(text: String, y: float, s: int, color: Color) -> void:
		var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
		draw_string_outline(font, Vector2(c.x - wide / 2.0, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, s, 6, Style.INK)
		draw_string(font, Vector2(c.x - wide / 2.0, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, s, color)
	put.call(title, c.y - 24.0, 16, Style.CREAM)
	put.call(HOW[kind] + ("" if rounds == 1 else "    %d of %d" % [mini(turn + 1, rounds), rounds]), c.y + 40.0, 12, Style.SOFT)
	var edge := Style.CREAM if absf(flash) < 0.02 else (Style.TILE if flash > 0.0 else Style.ROSE)
	if kind == "order":
		put.call("   ".join(word.split("")), c.y + 12.0, 26, edge)
		draw_rect(Rect2(c.x - w / 2.0, c.y + 20.0, w * clampf(left / 6.0, 0.0, 1.0), 3), Style.BRASS)
		return
	draw_rect(Rect2(c.x - w / 2.0, c.y - 7, w, 14), Color(Style.INK, 0.85))
	var z := Vector2(0.33, 0.67) if kind == "steady" else zone
	draw_rect(Rect2(c.x - w / 2.0 + w * z.x, c.y - 7, w * (z.y - z.x), 14), Color(Style.BRASS, 0.75))
	draw_rect(Rect2(c.x - w / 2.0 + w * at - 2, c.y - 12, 4, 24), edge)
	if kind == "steady":
		draw_rect(Rect2(c.x - w / 2.0, c.y + 20.0, w * clampf(left / 6.0, 0.0, 1.0), 3), Style.BRASS)
