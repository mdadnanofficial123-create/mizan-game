extends Control
## The action wheel. Point with the mouse or press a number. Holding Q and letting go also picks.

signal picked(id: String)

const Style := preload("res://scripts/ui/style.gd")
const OUT := 178.0
const IN := 74.0

var slots: Array = []  # {id, name, off}: `off` says why it cannot be used now.
var heading := ""
var on := -1
var held := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	hide()
	add_to_group("wheel")  # A controller points at its fields (pad.gd).

func choose(list: Array, title: String) -> String:
	slots = list
	heading = title
	on = -1
	held = 0.0
	show()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.1)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Input.warp_mouse(get_viewport().get_screen_transform() * (size / 2.0))
	queue_redraw()
	var id: String = await picked
	hide()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	return id

func _process(delta: float) -> void:
	if visible:
		held += delta

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseMotion:
		_point(event.position)
	elif event is InputEventMouseButton and event.pressed:
		get_viewport().set_input_as_handled()
		if event.button_index == MOUSE_BUTTON_LEFT:
			_pick(on)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			picked.emit("")
	elif event is InputEventAction:
		get_viewport().set_input_as_handled()
		if event.action == "wheel" and not event.pressed and held > 0.3:
			_pick(on)
		elif event.action == "ui_cancel" and event.pressed:
			picked.emit("")
	elif event is InputEventKey:
		get_viewport().set_input_as_handled()
		if event.is_action_released("wheel") and held > 0.3:
			_pick(on)
		elif event.pressed and not event.echo:
			var n: int = event.keycode - KEY_1
			if event.keycode == KEY_0:
				n = 9
			if n >= 0 and n < slots.size():
				_pick(n)
			elif event.is_action_pressed("wheel") or event.is_action_pressed("ui_cancel"):
				picked.emit("")

func _point(at: Vector2) -> void:
	var to := at - size / 2.0
	var was := on
	on = -1 if to.length() < 28.0 else posmod(roundi((to.angle() + PI / 2.0) / TAU * slots.size()), slots.size())
	if on != was:
		queue_redraw()

func _pick(i: int) -> void:
	if i < 0:
		picked.emit("")
	elif slots[i]["off"] == "":
		picked.emit(slots[i]["id"])
	else:
		on = i
		queue_redraw()

func _draw() -> void:
	var c := size / 2.0
	var font := get_theme_default_font()
	draw_circle(c, OUT + 8.0, Color(Style.INK, 0.55), true, -1.0, true)
	var each := TAU / slots.size()
	for i in slots.size():
		var mid := i * each - PI / 2.0
		var ok: bool = slots[i]["off"] == ""
		if i == on:
			var ring := PackedVector2Array()
			for k in 13:
				ring.append(c + Vector2.from_angle(mid - each / 2.0 + each * k / 12.0) * OUT)
			for k in 13:
				ring.append(c + Vector2.from_angle(mid + each / 2.0 - each * k / 12.0) * IN)
			draw_colored_polygon(ring, Color(Style.BRASS, 0.32) if ok else Color(Style.CREAM, 0.08))
			draw_arc(c, OUT, mid - each / 2.0, mid + each / 2.0, 16, Style.BRASS if ok else Style.SOFT, 3.0, true)
		var edge := Vector2.from_angle(mid - each / 2.0)
		draw_line(c + edge * IN, c + edge * OUT, Color(Style.CREAM, 0.12), 1.0, true)
		var at := c + Vector2.from_angle(mid) * (IN + OUT) / 2.0
		var color := Style.CREAM if ok else Color(Style.SOFT, 0.4)
		_words(font, slots[i]["name"], at + Vector2(0, 2), 13, color, 92.0)
		_words(font, str((i + 1) % 10), at + Vector2(0, -15), 10, Color(Style.BRASS, 0.9 if ok else 0.35), 40.0)
	draw_arc(c, IN, 0, TAU, 48, Color(Style.CREAM, 0.2), 1.0, true)
	var text: String = heading
	if on >= 0:
		text = slots[on]["off"] if slots[on]["off"] != "" else slots[on]["name"]
	_words(font, text, c + Vector2(0, 4), 12, Style.CREAM, IN * 1.7)

func _words(font: Font, text: String, at: Vector2, px: int, color: Color, wide: float) -> void:
	var tall := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, wide, px).y
	draw_multiline_string(font, at + Vector2(-wide / 2.0, font.get_ascent(px) - tall / 2.0), text, HORIZONTAL_ALIGNMENT_CENTER, wide, px, -1, color)
