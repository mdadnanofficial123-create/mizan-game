extends Control
## The bag, open in front of you: leather, stitches, and a pocket for each kind of thing, with its picture.

const Style := preload("res://scripts/ui/style.gd")
const Glyphs := preload("res://scripts/ui/glyphs.gd")
const LEATHER := Color("5a3622")
const DARK := Color("2c1a12")
const THREAD := Color("d9b07a")
const PLACES := 16  # Pockets that are always drawn, so that an empty bag still looks like one.

var sheet: Control
var body: Control
var page: VBoxContainer
var about_text: Label
var name_text: Label
var load_share := 0.0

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
	page.offset_left = 26
	page.offset_right = -26
	page.offset_top = 74
	page.offset_bottom = -22
	resized.connect(_place)
	_place()
	hide()

func _place() -> void:
	var high := minf(640.0, size.y - 56.0)
	body.size = Vector2(420, high)
	body.position = Vector2(30, (size.y - high) / 2.0)

func frame() -> Rect2:
	return body.get_global_rect()

func fill(from: Control, heading: String, about: String, list: Array, layout: String) -> Control:
	sheet = from
	for c in page.get_children():
		page.remove_child(c)
		c.queue_free()
	var first: Control = _one(layout.trim_prefix("item:"), heading, about, list) if layout.begins_with("item:") else _all(heading, about, list)
	body.queue_redraw()
	if not visible:
		body.pivot_offset = Vector2(body.size.x / 2.0, body.size.y)
		body.scale = Vector2(0.96, 0.86)
		create_tween().tween_property(body, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return first

func _ink(text: String, size_of: int, color := Style.CREAM, wrap := false) -> Label:
	var l := Style.label(text, size_of, color, wrap)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _head(heading: String) -> void:
	var t := Style.title(heading, 24)
	t.autowrap_mode = TextServer.AUTOWRAP_OFF
	page.add_child(t)

func _all(heading: String, about: String, list: Array) -> Control:
	_head(heading)
	var weigh := Control.new()
	weigh.custom_minimum_size.y = 24
	weigh.draw.connect(func() -> void:
		weigh.draw_string(get_theme_default_font(), Vector2(0, 12), about.get_slice("\n", 0), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Style.SOFT)
		Style.gauge(weigh, Rect2(0, 18, weigh.size.x, 4), load_share, Style.TILE if load_share < 0.8 else Style.ROSE))
	page.add_child(weigh)
	var s := ScrollContainer.new()
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.follow_focus = true
	page.add_child(s)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	s.add_child(grid)
	name_text = _ink("The bag is empty." if list.is_empty() else "", 16)
	about_text = _ink("" if not list.is_empty() else "Shops, stalls and other people fill it.", 12, Style.SOFT, true)
	about_text.custom_minimum_size.y = 34
	var first: Control
	for i in list.size():
		var b := _pocket(list[i], i)
		grid.add_child(b)
		first = b if first == null else first
	for i in maxi(0, PLACES - list.size()):
		var e := Control.new()
		e.custom_minimum_size = Vector2(86, 86)
		e.mouse_filter = Control.MOUSE_FILTER_IGNORE
		e.draw.connect(func() -> void: _hole(e, false))
		grid.add_child(e)
	page.add_child(name_text)
	page.add_child(about_text)
	return first

func _hole(on: Control, lit: bool) -> void:
	var box := Rect2(Vector2.ZERO, on.size)
	Glyphs.shaded(on, box, DARK.darkened(0.25), DARK.lightened(0.07), 12)
	Glyphs.bent(on, box, Color(THREAD, 0.14) if lit else Color.TRANSPARENT, 12, Style.BRASS if lit else Color(THREAD, 0.2), 2 if lit else 1)

func _pocket(r: Dictionary, i: int) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(86, 86)
	for st: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.pressed.connect(func() -> void: sheet.choose(i))
	b.mouse_entered.connect(b.grab_focus)
	b.focus_entered.connect(func() -> void:
		b.queue_redraw()
		name_text.text = str(r["text"])
		about_text.text = "%s%s" % [r.get("right", ""), ("   " + str(r["note"])) if str(r.get("note", "")) != "" else ""])
	b.focus_exited.connect(b.queue_redraw)
	var picture: Texture2D = sheet.pictures.of(r["item"])
	b.draw.connect(func() -> void:
		_hole(b, b.has_focus())
		var grow := 3.0 if b.has_focus() else 0.0
		b.draw_texture_rect(picture, Rect2(11 - grow, 8 - grow, 64 + grow * 2, 64 + grow * 2), false, Color(0.6, 0.7, 0.45) if r.get("bad", false) else Color.WHITE)
		var n := int(r.get("many", 1))
		if n > 1:
			Glyphs.bent(b, Rect2(54, 64, 27, 17), Color(Style.INK, 0.85), 8)
			b.draw_string(get_theme_default_font(), Vector2(54, 77), "x%d" % n, HORIZONTAL_ALIGNMENT_CENTER, 27, 12, Style.CREAM)
		if r.get("bad", false):
			b.draw_string(get_theme_default_font(), Vector2(6, 78), "Spoiled", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Style.ROSE))
	return b

## One thing taken out and looked at, with what can be done with it.
func _one(id: String, heading: String, about: String, list: Array) -> Control:
	_head(heading)
	page.add_child(_ink(about, 13, Style.SOFT, true))
	var picture: Texture2D = sheet.pictures.of(id)
	var show_it := Control.new()
	show_it.size_flags_vertical = Control.SIZE_EXPAND_FILL
	show_it.mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_it.draw.connect(func() -> void:
		_hole(show_it, false)
		var side := minf(210.0, show_it.size.y - 24.0)
		show_it.draw_texture_rect(picture, Rect2((show_it.size - Vector2(side, side)) / 2.0, Vector2(side, side)), false))
	page.add_child(show_it)
	var first: Control
	for i in list.size():
		var b := Button.new()
		Style.choice(b)
		b.text = str(list[i]["text"])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y = 34
		b.pressed.connect(func() -> void: sheet.choose(i))
		b.mouse_entered.connect(b.grab_focus)
		page.add_child(b)
		first = b if first == null else first
	return first

func _draw_body() -> void:
	var all := Rect2(Vector2.ZERO, body.size)
	# The handle, the bag, and the flap folded back behind the title.
	body.draw_arc(Vector2(all.size.x / 2.0, 34), 62.0, PI, TAU, 24, LEATHER.darkened(0.45), 15.0, true)
	body.draw_arc(Vector2(all.size.x / 2.0, 34), 62.0, PI, TAU, 24, LEATHER.lightened(0.05), 10.0, true)
	Glyphs.bent(body, Rect2(-6, 26, all.size.x + 12, all.size.y - 20), Color(0, 0, 0, 0.32), 34)
	Glyphs.shaded(body, Rect2(0, 28, all.size.x, all.size.y - 28), LEATHER.lightened(0.10), LEATHER.darkened(0.32), 30)
	Glyphs.bent(body, Rect2(12, 62, all.size.x - 24, all.size.y - 74), Color(DARK, 0.62), 20)
	Glyphs.shaded(body, Rect2(0, 28, all.size.x, 26), LEATHER.lightened(0.24), LEATHER, 13)
	for side: float in [0.0, 1.0]:
		var x := 7.0 if side == 0.0 else all.size.x - 7.0
		body.draw_dashed_line(Vector2(x, 66), Vector2(x, all.size.y - 34), Color(THREAD, 0.7), 2.0, 7.0)
	body.draw_dashed_line(Vector2(34, all.size.y - 6), Vector2(all.size.x - 34, all.size.y - 6), Color(THREAD, 0.7), 2.0, 7.0)
	body.draw_dashed_line(Vector2(18, 48), Vector2(all.size.x - 18, 48), Color(THREAD, 0.7), 2.0, 7.0)
	for x: float in [86.0, all.size.x - 86.0]:
		Glyphs.shaded(body, Rect2(x - 13, 28, 26, 38), LEATHER.lightened(0.3), LEATHER.darkened(0.1), 6)
		Glyphs.bent(body, Rect2(x - 9, 46, 18, 14), Color.TRANSPARENT, 3, Style.BRASS, 3)
