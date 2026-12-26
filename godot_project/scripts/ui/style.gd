extends RefCounted
## Shared look for every screen: dark madder panels, cream text, brass and tile accents.

const INK := Color("24121a")
const CREAM := Color("fbeed6")
const SOFT := Color("d9c2a6")
const BRASS := Color("e3ab4a")
const TILE := Color("45b5ab")
const ROSE := Color("e8736a")

static var _theme: Theme

static func serif() -> SystemFont:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Georgia", "Noto Serif", "serif"])
	return f

static func panel(alpha := 0.86, pad := 16, color := INK) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(color, alpha)
	s.set_corner_radius_all(10)
	s.set_content_margin_all(pad)
	return s

static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font_size = 17
	t.set_color("font_color", "Label", CREAM)
	t.set_stylebox("panel", "PanelContainer", panel())
	for c: String in ["Button", "OptionButton"]:
		for st: Array in [["normal", Color("4b2531")], ["hover", Color("6a3543")], ["pressed", Color("8a4352")], ["disabled", Color("35202a")]]:
			t.set_stylebox(st[0], c, panel(1.0, 11, st[1]))
		var ring := panel(0.0, 11)
		ring.set_border_width_all(2)
		ring.border_color = BRASS
		t.set_stylebox("focus", c, ring)
		t.set_color("font_color", c, CREAM)
		t.set_color("font_hover_color", c, Color.WHITE)
		t.set_color("font_focus_color", c, CREAM)
		t.set_color("font_disabled_color", c, Color(SOFT, 0.45))
	t.set_stylebox("normal", "LineEdit", panel(1.0, 11, Color("381c26")))
	t.set_color("font_color", "LineEdit", CREAM)
	for st: String in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		t.set_stylebox(st, "CheckBox", panel(1.0 if st == "hover" else 0.0, 6, Color("4b2531")))
	t.set_icon("unchecked", "CheckBox", _box_icon(false))
	t.set_icon("checked", "CheckBox", _box_icon(true))
	t.set_color("font_color", "CheckBox", CREAM)
	_theme = t
	return t

static func _box_icon(on: bool) -> ImageTexture:
	var img := Image.create(20, 20, false, Image.FORMAT_RGBA8)
	img.fill(SOFT)
	img.fill_rect(Rect2i(2, 2, 16, 16), INK)
	if on:
		img.fill_rect(Rect2i(5, 5, 10, 10), BRASS)
	return ImageTexture.create_from_image(img)

static func label(text: String, size := 17, color := CREAM, wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

static func title(text: String, size := 30) -> Label:
	var l := label(text, size, CREAM, true)
	l.add_theme_font_override("font", serif())
	return l

static func bar(color: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, 9)
	var bg := panel(1.0, 0, Color("4a2c36"))
	bg.set_corner_radius_all(4)
	var fg := panel(1.0, 0, color)
	fg.set_corner_radius_all(4)
	b.add_theme_stylebox_override("background", bg)
	b.add_theme_stylebox_override("fill", fg)
	return b
