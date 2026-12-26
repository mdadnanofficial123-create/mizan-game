extends Control
## The phone as you see it when it is in your hand: glass, status bar, home screen with apps, messages, weather.
## The sheet hands every list to it while the phone is out, so new apps look right without doing anything.

const Style := preload("res://scripts/ui/style.gd")
const Glyphs := preload("res://scripts/ui/glyphs.gd")
const WIDE := 330.0
const TINT := Color("5fd0c0")
const WHITE := Color("f4f7f8")
const GREY := Color("9fb0b8")

var sheet: Control
var home := false
var body: Control
var page: VBoxContainer
var hint: Label
var weather := "clear"

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	body = Control.new()
	add_child(body)
	body.draw.connect(_draw_body)
	page = VBoxContainer.new()
	page.add_theme_constant_override("separation", 6)
	body.add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.offset_left = 24
	page.offset_right = -24
	page.offset_top = 50
	page.offset_bottom = -30
	resized.connect(_place)
	_place()
	hide()

func _place() -> void:
	var high := minf(660.0, size.y - 44.0)
	body.size = Vector2(WIDE, high)
	body.position = Vector2(72, (size.y - high) / 2.0)

func frame() -> Rect2:
	return body.get_global_rect()

## Builds the screen for a list. Returns what gets the focus first.
func fill(from: Control, heading: String, about: String, list: Array, layout: String) -> Control:
	sheet = from
	home = layout == "home"
	for c in page.get_children():
		page.remove_child(c)
		c.queue_free()
	hint = null
	var first: Control
	match layout:
		"home": first = _home(about, list)
		"chat": first = _chat(heading, about, list)
		"weather": first = _weather(heading, about, list)
		_: first = _list(heading, about, list, layout)
	body.queue_redraw()
	if not visible:
		_place()
		var y := body.position.y
		body.position.y = size.y
		create_tween().tween_property(body, "position:y", y, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	return first

# --- Pages -------------------------------------------------------------------

func _home(about: String, list: Array) -> Control:
	var hour := _text(PrayerClock.clock_text(), 40, WHITE)
	hour.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page.add_child(hour)
	var day := _text(about, 13, Color(WHITE, 0.8))
	day.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page.add_child(day)
	page.add_child(_gap(10))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(grid)
	hint = _text("", 12, Color(WHITE, 0.92), true)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.custom_minimum_size.y = 34
	page.add_child(hint)
	var first: Control
	for i in list.size():
		var b := _app(list[i], i)
		grid.add_child(b)
		first = b if first == null else first
	return first

func _app(r: Dictionary, i: int) -> Button:
	var id: String = r["text"]
	var look: Array = Glyphs.APPS.get(id, ["", "4b5a66"])
	var b := _bare(i)
	b.custom_minimum_size = Vector2(66, 82)
	b.focus_entered.connect(func() -> void:
		if hint:
			hint.text = id + ("\n" + str(r["note"]) if r.has("note") else ""))
	b.draw.connect(func() -> void:
		var box := Rect2(6, 2, 54, 54)
		var color := Color(look[1])
		if b.has_focus():
			Glyphs.bent(b, box.grow(4), Color(1, 1, 1, 0.28), 18)
		Glyphs.shaded(b, box, color.lightened(0.12), color.darkened(0.18), 15)
		if look[0] == "":
			b.draw_string(get_theme_default_font(), Vector2(6, 38), id.left(1), HORIZONTAL_ALIGNMENT_CENTER, 54, 26, WHITE)
		else:
			Glyphs.draw(b, look[0], box.get_center(), 16.0, WHITE, color.darkened(0.12))
		b.draw_string(get_theme_default_font(), Vector2(-6, 74), Glyphs.SHORT.get(id, id), HORIZONTAL_ALIGNMENT_CENTER, 78, 11, WHITE)
		var n := int(r.get("badge", 0))
		if n > 0:
			b.draw_circle(Vector2(58, 5), 9.0, Color("e8453c"), true, -1, true)
			b.draw_string(get_theme_default_font(), Vector2(49, 9), str(n), HORIZONTAL_ALIGNMENT_CENTER, 18, 11, WHITE))
	return b

func _head(heading: String, about: String) -> void:
	var top := HBoxContainer.new()
	var back := _bare(-1)
	back.custom_minimum_size = Vector2(24, 30)
	back.focus_mode = Control.FOCUS_NONE
	back.draw.connect(func() -> void: Glyphs.draw(back, "back", Vector2(9, 16), 9.0, TINT))
	top.add_child(back)
	top.add_child(_text(heading, 21, WHITE))
	page.add_child(top)
	if about != "":
		page.add_child(_text(about, 12, GREY, true))

func _list(heading: String, about: String, list: Array, layout: String) -> Control:
	_head(heading, about)
	var rows := _scroll()
	var first: Control
	for i in list.size():
		var r: Dictionary = list[i]
		var off := str(r.get("off", "")) != ""
		var b := _card(i, off)
		var line := _inside(b)
		if layout == "messages":
			var who := str(r["text"])
			var face := Control.new()
			face.custom_minimum_size = Vector2(38, 38)
			face.mouse_filter = Control.MOUSE_FILTER_IGNORE
			face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			face.draw.connect(func() -> void:
				face.draw_circle(Vector2(19, 19), 18.0, Color.from_hsv(float(hash(who) % 100) / 100.0, 0.45, 0.62), true, -1, true)
				face.draw_string(get_theme_default_font(), Vector2(0, 25), who.left(1), HORIZONTAL_ALIGNMENT_CENTER, 38, 17, WHITE)
				if r.get("new", false):
					face.draw_circle(Vector2(33, 6), 5.5, Color("4fb3ff"), true, -1, true))
			line.add_child(face)
		var v := VBoxContainer.new()
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", 0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(v)
		v.add_child(_text(str(r["text"]), 14, Color(WHITE, 0.45) if off else WHITE, true))
		var note := str(r["off"]) if off else str(r.get("note", ""))
		if note != "":
			v.add_child(_text(note, 11, GREY, true))
		if r.has("right"):
			var right := _text(str(r["right"]), 13, TINT)
			right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			line.add_child(right)
		rows.add_child(b)
		_grow(b, line)
		if first == null and not off:
			first = b
	return first

## `about` holds the older messages, one on each line, marked < or > for theirs and yours.
func _chat(heading: String, about: String, list: Array) -> Control:
	_head(heading, "")
	var rows := _scroll()
	for part: String in about.split("\n", false):
		var mine := part.begins_with(">")
		var bubble := PanelContainer.new()
		bubble.add_theme_stylebox_override("panel", _box(Color("1f7a6c") if mine else Color("2a353d"), 14, 10))
		bubble.size_flags_horizontal = Control.SIZE_SHRINK_END if mine else Control.SIZE_SHRINK_BEGIN
		var t := _text(part.substr(1), 13, WHITE, true)
		t.custom_minimum_size.x = minf(212.0, get_theme_default_font().get_string_size(part.substr(1), 0, -1, 13).x + 4.0)
		bubble.add_child(t)
		rows.add_child(bubble)
	var down := rows.get_parent() as ScrollContainer
	down.get_v_scroll_bar().changed.connect(func() -> void: down.scroll_vertical = int(down.get_v_scroll_bar().max_value))
	var first: Control
	for i in list.size():
		var b := _card(i, false)
		b.add_theme_stylebox_override("normal", _box(Color("1f7a6c", 0.45), 16, 0))
		var line := _inside(b)
		var t := _text(str(list[i]["text"]), 13, WHITE, true)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(t)
		page.add_child(b)
		_grow(b, line, 34)
		first = b if first == null else first
	return first

func _weather(heading: String, about: String, list: Array) -> Control:
	_head(heading, "")
	var sky := Control.new()
	sky.custom_minimum_size.y = 170
	sky.draw.connect(func() -> void: Glyphs.draw(sky, weather, Vector2(sky.size.x / 2.0, 84), 52.0, Color("e9f1f5"), Color("1c2a36")))
	page.add_child(sky)
	var lines := about.split("\n")
	for i in lines.size():
		var t := _text(lines[i], 17 if i == 0 else 13, WHITE if i == 0 else GREY, true)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		page.add_child(t)
	page.add_child(_gap(0, true))
	var b := _card(0, false)
	var close := _text(str(list[0]["text"]), 14, WHITE)
	close.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	close.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inside(b).add_child(close)
	b.custom_minimum_size.y = 40
	page.add_child(b)
	return b

# --- Pieces ------------------------------------------------------------------

func _text(text: String, size_of: int, color: Color, wrap := false) -> Label:
	var l := Style.label(text, size_of, color, wrap)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _gap(high: float, wide := false) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = high
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wide:
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c

func _scroll() -> VBoxContainer:
	var s := ScrollContainer.new()
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.follow_focus = true
	page.add_child(s)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 6)
	s.add_child(rows)
	return rows

func _box(color: Color, round: int, pad: int, edge := false) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = color
	b.set_corner_radius_all(round)
	b.set_content_margin_all(pad)
	if edge:
		b.set_border_width_all(2)
		b.border_color = TINT
	return b

func _bare(i: int) -> Button:
	var b := Button.new()
	for st: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.pressed.connect(func() -> void: sheet.choose(i))
	b.mouse_entered.connect(func() -> void:
		if b.focus_mode != Control.FOCUS_NONE:
			b.grab_focus())
	b.focus_entered.connect(b.queue_redraw)
	b.focus_exited.connect(b.queue_redraw)
	return b

func _card(i: int, off: bool) -> Button:
	var b := _bare(i)
	b.disabled = off
	b.add_theme_stylebox_override("normal", _box(Color(1, 1, 1, 0.07), 14, 0))
	b.add_theme_stylebox_override("disabled", _box(Color(1, 1, 1, 0.03), 14, 0))
	b.add_theme_stylebox_override("hover", _box(Color(1, 1, 1, 0.12), 14, 0))
	b.add_theme_stylebox_override("pressed", _box(Color(1, 1, 1, 0.2), 14, 0))
	b.add_theme_stylebox_override("focus", _box(Color(TINT, 0.10), 14, 0, true))
	return b

func _inside(b: Button) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 9)
	b.add_child(line)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	line.offset_left = 12
	line.offset_right = -12
	line.offset_top = 6
	line.offset_bottom = -6
	return line

## A button does not know how high its text is, so the text tells it.
func _grow(b: Button, line: Control, least := 44.0) -> void:
	b.custom_minimum_size.y = least
	line.minimum_size_changed.connect(func() -> void: b.custom_minimum_size.y = maxf(least, line.get_combined_minimum_size().y + 12.0))

func _draw_body() -> void:
	var all := Rect2(Vector2.ZERO, body.size)
	Glyphs.bent(body, all.grow(7), Color(0, 0, 0, 0.28), 48)
	Glyphs.bent(body, all, Color("101215"), 42, Color("565d66"), 2)
	body.draw_rect(Rect2(all.size.x - 1, 150, 4, 62), Color("3a4048"))
	for y: float in [130.0, 186.0]:
		body.draw_rect(Rect2(-3, y, 4, 42), Color("3a4048"))
	var glass := all.grow(-10)
	if home:
		# The sky over the city at this hour.
		var h := PrayerClock.hour
		var day := clampf(minf(h - 4.5, 20.0 - h) / 3.0, 0.0, 1.0)
		Glyphs.shaded(body, glass, Color("17233d").lerp(Color("2673a3"), day), Color("6b3a58").lerp(Color("d9b98a"), day), 33)
		_star(glass.position + Vector2(glass.size.x * 0.5, glass.size.y * 0.52), 128.0, Color(1, 1, 1, 0.05))
		_star(glass.position + Vector2(glass.size.x * 0.5, glass.size.y * 0.52), 78.0, Color(1, 1, 1, 0.05))
	else:
		Glyphs.bent(body, glass, Color("11181e"), 33)
	var font := get_theme_default_font()
	body.draw_string(font, Vector2(34, 34), PrayerClock.clock_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, WHITE)
	Glyphs.bent(body, Rect2(all.size.x / 2.0 - 34, 18, 68, 20), Color("050607"), 10)
	body.draw_circle(Vector2(all.size.x / 2.0 + 20, 28), 4.0, Color("1c2b3f"), true, -1, true)
	for i in 4:
		body.draw_rect(Rect2(all.size.x - 86 + i * 5, 34 - (3 + i * 2.4), 3, 3 + i * 2.4), WHITE)
	# The battery runs down through the day.
	var full := clampf(1.0 - (PrayerClock.hour - 5.0) / 20.0, 0.08, 1.0)
	Glyphs.bent(body, Rect2(all.size.x - 60, 24, 22, 11), Color.TRANSPARENT, 3, Color(WHITE, 0.7), 1)
	Glyphs.bent(body, Rect2(all.size.x - 58, 26, 18.0 * full, 7), Color("e8453c") if full < 0.2 else WHITE, 2)
	body.draw_rect(Rect2(all.size.x - 37, 27, 2, 5), Color(WHITE, 0.7))
	Glyphs.bent(body, Rect2(all.size.x / 2.0 - 52, all.size.y - 21, 104, 4), Color(WHITE, 0.75), 2)

## Two squares, one turned: the eight-pointed star.
func _star(at: Vector2, r: float, color: Color) -> void:
	for turn: float in [0.0, PI / 4]:
		var pts := PackedVector2Array()
		for i in 5:
			pts.append(at + Vector2.from_angle(turn + i * PI / 2) * r)
		body.draw_polyline(pts, color, 3.0, true)
