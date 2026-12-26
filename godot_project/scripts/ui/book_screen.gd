extends Control
## The journal: an open book with paper, ink and a ribbon. Rows say on which page they stand and how they look.
## A row is {text, note, page: 0 or 1, kind}: "head" a heading, "task" with a box to tick, "level" with dots, "plain".
## The rows with kind "turn" are the only ones that can be chosen: they stand below as tabs.

const Style := preload("res://scripts/ui/style.gd")
const Glyphs := preload("res://scripts/ui/glyphs.gd")
const INK := Color("33261f")
const FAINT := Color("7a6553")
const RED := Color("9a3b2e")
const PAPER := Color("f1e6cd")

var sheet: Control
var body: Control
var pages: Array[VBoxContainer] = []
var tabs: HBoxContainer
var hand: Font

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Segoe Print", "Ink Free", "Bradley Hand", "Georgia", "serif"])
	hand = f
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.35)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	body = Control.new()
	add_child(body)
	body.draw.connect(_draw_body)
	for i in 2:
		var s := ScrollContainer.new()
		s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		body.add_child(s)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_theme_constant_override("separation", 5)
		s.add_child(v)
		pages.append(v)
	tabs = HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 8)
	body.add_child(tabs)
	resized.connect(_place)
	_place()
	hide()

func _place() -> void:
	var wide := minf(940.0, size.x - 80.0)
	var high := minf(590.0, size.y - 80.0)
	body.size = Vector2(wide, high)
	body.position = (size - body.size) / 2.0
	for i in 2:
		var s := pages[i].get_parent() as ScrollContainer
		s.position = Vector2(44 + i * (wide / 2.0 - 8), 38)
		s.size = Vector2(wide / 2.0 - 80, high - 104)
	tabs.position = Vector2(0, high - 56)
	tabs.size = Vector2(wide, 32)

func frame() -> Rect2:
	return body.get_global_rect()

func _write(text: String, size_of: int, color := INK, own_hand := false) -> Label:
	var l := Style.label(text, size_of, color, true)
	l.add_theme_font_override("font", hand if own_hand else Style.serif())
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func fill(from: Control, heading: String, about: String, list: Array, _layout: String) -> Control:
	sheet = from
	for v: Node in pages + [tabs]:
		for c in v.get_children():
			v.remove_child(c)
			c.queue_free()
	var t := _write(heading, 27)
	pages[0].add_child(t)
	pages[0].add_child(_write(about, 13, FAINT))
	pages[0].add_child(_rule())
	var first: Control
	for i in list.size():
		var r: Dictionary = list[i]
		if r.get("kind", "") == "turn":
			var b := _tab(r["text"], i)
			tabs.add_child(b)
			first = b if first == null or r["text"] == heading else first
		else:
			pages[int(r.get("page", 0))].add_child(_entry(r))
	body.queue_redraw()
	if not visible:
		body.modulate.a = 0.0
		var y := body.position.y
		body.position.y = y + 26
		var tw := create_tween().set_parallel()
		tw.tween_property(body, "modulate:a", 1.0, 0.18)
		tw.tween_property(body, "position:y", y, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	return first

func _rule() -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = 8
	c.draw.connect(func() -> void: c.draw_line(Vector2(0, 3), Vector2(c.size.x, 3), Color(RED, 0.5), 1.5))
	return c

func _entry(r: Dictionary) -> Control:
	var kind := str(r.get("kind", "plain"))
	if kind == "head":
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		var gap := Control.new()
		gap.custom_minimum_size.y = 6
		v.add_child(gap)
		v.add_child(_write(r["text"], 18, RED))
		return v
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	if kind in ["task", "good", "slip"]:
		var mark := Control.new()
		mark.custom_minimum_size = Vector2(14, 22)
		mark.draw.connect(func() -> void:
			if kind == "task":
				mark.draw_rect(Rect2(0, 6, 13, 13), INK, false, 1.6)
				if r.get("done", false):
					Glyphs.draw(mark, "check", Vector2(7, 11), 9.0, RED)
			else:
				mark.draw_circle(Vector2(6, 13), 4.0, Color("2f7a5c") if kind == "good" else RED, kind == "good", -1.0 if kind == "good" else 1.6, true))
		line.add_child(mark)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 0)
	line.add_child(v)
	v.add_child(_write(str(r["text"]), 14, INK, true))
	if str(r.get("note", "")) != "":
		v.add_child(_write(str(r["note"]), 12, RED if r.get("late", false) else FAINT))
	if kind == "level":
		var dots := Control.new()
		dots.custom_minimum_size = Vector2(112, 22)
		dots.draw.connect(func() -> void:
			for i in 10:
				dots.draw_circle(Vector2(6 + i * 11, 13), 4.0, RED if i < int(r["level"]) else Color(FAINT, 0.45), i < int(r["level"]), -1.0 if i < int(r["level"]) else 1.0, true))
		line.add_child(dots)
	if kind == "gauge":
		var g := Control.new()
		g.custom_minimum_size = Vector2(150, 22)
		g.draw.connect(func() -> void:
			g.draw_rect(Rect2(0, 9, 150, 8), Color(FAINT, 0.6), false, 1.0)
			g.draw_rect(Rect2(1, 10, 148.0 * clampf(float(r["share"]), 0.0, 1.0), 6), Color(r["color"])))
		line.add_child(g)
	return line

func _tab(text: String, i: int) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_override("font", Style.serif())
	b.add_theme_font_size_override("font_size", 14)
	for st: Array in [["normal", Color("d9c49c")], ["hover", Color("e9d8b4")], ["pressed", Color("c9b088")], ["focus", Color("e9d8b4")]]:
		var s := StyleBoxFlat.new()
		s.bg_color = st[1]
		s.set_corner_radius_all(5)
		s.content_margin_left = 16
		s.content_margin_right = 16
		s.content_margin_top = 5
		s.content_margin_bottom = 5
		if st[0] == "focus":
			s.set_border_width_all(2)
			s.border_color = RED
		b.add_theme_stylebox_override(st[0], s)
	for c: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		b.add_theme_color_override(c, INK)
	b.pressed.connect(func() -> void: sheet.choose(i))
	b.mouse_entered.connect(b.grab_focus)
	return b

func _draw_body() -> void:
	var w := body.size.x
	var h := body.size.y
	Glyphs.bent(body, Rect2(-10, -2, w + 20, h + 16), Color(0, 0, 0, 0.35), 16)
	Glyphs.shaded(body, Rect2(0, 0, w, h), Color("6a2f3a"), Color("43202a"), 12)
	for i in 4:  # The edges of the other pages.
		Glyphs.bent(body, Rect2(10 + i * 1.5, 12 + i, w - 20 - i * 3, h - 22 - i), PAPER.darkened(0.22 - i * 0.05), 5)
	var mid := w / 2.0
	for side in 2:
		var x0 := 16.0 if side == 0 else mid
		var x1 := mid if side == 0 else w - 16.0
		# Paper is darker where it bends into the middle.
		var outer := PAPER
		var fold := PAPER.darkened(0.26)
		var bend := lerpf(x0, x1, 0.82 if side == 0 else 0.18)
		body.draw_polygon([Vector2(x0, 15), Vector2(bend, 15), Vector2(bend, h - 14), Vector2(x0, h - 14)] if side == 0 else [Vector2(bend, 15), Vector2(x1, 15), Vector2(x1, h - 14), Vector2(bend, h - 14)], [outer])
		body.draw_polygon([Vector2(bend, 15), Vector2(mid, 15), Vector2(mid, h - 14), Vector2(bend, h - 14)], [outer, fold, fold, outer])
	for y in range(64, int(h) - 70, 26):
		body.draw_line(Vector2(34, y), Vector2(mid - 26, y), Color("8fb0c0", 0.20), 1.0)
		body.draw_line(Vector2(mid + 26, y), Vector2(w - 34, y), Color("8fb0c0", 0.20), 1.0)
	body.draw_colored_polygon([Vector2(w - 92, 8), Vector2(w - 72, 8), Vector2(w - 72, 60), Vector2(w - 82, 50), Vector2(w - 92, 60)], Color("b03a3a"))
