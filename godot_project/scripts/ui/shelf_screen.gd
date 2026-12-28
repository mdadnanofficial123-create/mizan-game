extends Control
## What the wardrobe, the fridge and the stove have in common: a dark panel on the left, so that the room and the person stay in view, a heading,
## tiles with a picture of a thing, and a line at the bottom about what is looked at. sheet.gd fills it, see its `skins`.

const Style := preload("res://scripts/ui/style.gd")
const Glyphs := preload("res://scripts/ui/glyphs.gd")
const GOOD := Color("7fb58a")

var wide := 470.0
var high := 660.0
var sheet: Control
var body: Control
var page: VBoxContainer
var name_text: Label
var about_text: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	body = Control.new()
	add_child(body)
	body.draw.connect(_draw_body)
	page = VBoxContainer.new()
	page.add_theme_constant_override("separation", 8)
	body.add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "top"]:
		page.set("offset_" + side, 22)
	for side: String in ["right", "bottom"]:
		page.set("offset_" + side, -18)
	resized.connect(_place)
	_place()
	hide()

func _place() -> void:
	body.size = Vector2(minf(wide, size.x - 48.0), minf(high, size.y - 48.0))
	body.position = Vector2(28, (size.y - body.size.y) / 2.0)

func frame() -> Rect2:
	return body.get_global_rect()

func _draw_body() -> void:
	var all := Rect2(Vector2.ZERO, body.size)
	Glyphs.shaded(body, all, Color(0.085, 0.10, 0.12, 0.93), Color(0.045, 0.055, 0.07, 0.95), 20)
	Glyphs.bent(body, all, Color.TRANSPARENT, 20, Color(Style.BRASS, 0.35), 1)

func _clear(heading: String, about: String) -> void:
	for c in page.get_children():
		page.remove_child(c)
		c.queue_free()
	page.add_child(Style.title(heading, 24))
	if about != "":
		page.add_child(_ink(about, 13, Style.SOFT, true))

func _ink(text: String, size_of: int, color := Style.CREAM, wrap := false) -> Label:
	var l := Style.label(text, size_of, color, wrap)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

## A part of the page that scrolls when it is too long.
func _scroll() -> VBoxContainer:
	var s := ScrollContainer.new()
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.follow_focus = true
	page.add_child(s)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)
	s.add_child(v)
	return v

## The two lines at the bottom about what is looked at, and the keys.
func _foot(keys: String) -> void:
	name_text = _ink("", 17)
	about_text = _ink("", 12, Style.SOFT, true)
	about_text.custom_minimum_size.y = 32
	page.add_child(name_text)
	page.add_child(about_text)
	page.add_child(_ink(keys, 11, Color(Style.SOFT, 0.75)))

func _say(r: Dictionary) -> void:
	if name_text:
		name_text.text = str(r["text"])
		about_text.text = str(r.get("off", "")) if str(r.get("off", "")) != "" else str(r.get("note", ""))

## A button that draws itself. `look` is told whether it is chosen.
func _tile(r: Dictionary, i: int, large: Vector2, look: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = large
	for st: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.pressed.connect(func() -> void: sheet.choose(i))
	b.mouse_entered.connect(b.grab_focus)
	b.focus_entered.connect(func() -> void:
		b.queue_redraw()
		_say(r)
		_looked_at(r, i))
	b.focus_exited.connect(b.queue_redraw)
	b.draw.connect(func() -> void: look.call(b, b.has_focus()))
	return b

func _looked_at(_r: Dictionary, _i: int) -> void:
	pass

## An ordinary button with words.
func _button(r: Dictionary, i: int) -> Button:
	var b := Button.new()
	Style.choice(b)
	b.text = str(r["text"])
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size.y = 34
	b.pressed.connect(func() -> void: sheet.choose(i))
	b.mouse_entered.connect(b.grab_focus)
	b.focus_entered.connect(func() -> void: _looked_at(r, i))
	return b

func _edge(on: Control, box: Rect2, lit: bool, on_ := false) -> void:
	Glyphs.bent(on, box, Color(1, 1, 1, 0.10 if lit else 0.035), 10, Style.BRASS if lit else (Color(GOOD, 0.8) if on_ else Color(1, 1, 1, 0.08)), 2 if lit or on_ else 1)
