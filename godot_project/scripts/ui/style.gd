extends RefCounted
## Shared look for every screen: dark madder panels, cream text, brass and tile accents.

const INK := Color("10171d")
const CREAM := Color("f3f1ea")
const SOFT := Color("bcc6cc")
const BRASS := Color("ecb552")
const TILE := Color("45b5ab")
const ROSE := Color("f0685f")

static var _theme: Theme
static var _panes := {}
static var _plain := {}
static var _solid: StyleBoxFlat

static func serif() -> SystemFont:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Georgia", "Noto Serif", "serif"])
	return f

## The letters of the whole screen: clear and a little narrow. `weight` 300 is light, 700 is bold.
static func plain(weight := 400) -> SystemFont:
	if not _plain.has(weight):
		var f := SystemFont.new()
		f.font_names = PackedStringArray(["Bahnschrift", "Segoe UI", "Noto Sans", "sans-serif"])
		f.font_weight = weight
		_plain[weight] = f
	return _plain[weight]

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
	t.default_font = plain()
	t.default_font_size = 17
	t.set_color("font_color", "Label", CREAM)
	t.set_stylebox("panel", "PanelContainer", panel())
	for c: String in ["Button", "OptionButton"]:
		for st: Array in [["normal", Color("222d36")], ["hover", Color("31404c")], ["pressed", Color("3f5362")], ["disabled", Color("1a2229")]]:
			t.set_stylebox(st[0], c, panel(1.0, 11, st[1]))
		var ring := panel(0.0, 11)
		ring.set_border_width_all(2)
		ring.border_color = BRASS
		t.set_stylebox("focus", c, ring)
		t.set_color("font_color", c, CREAM)
		t.set_color("font_hover_color", c, Color.WHITE)
		t.set_color("font_focus_color", c, CREAM)
		t.set_color("font_disabled_color", c, Color(SOFT, 0.45))
	t.set_stylebox("normal", "LineEdit", panel(1.0, 11, Color("1b242c")))
	t.set_color("font_color", "LineEdit", CREAM)
	for st: String in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		t.set_stylebox(st, "CheckBox", panel(1.0 if st == "hover" else 0.0, 6, Color("222d36")))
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

## Keeps light text readable over any scene without a box behind it.
static func outline(l: Label) -> void:
	l.add_theme_color_override("font_outline_color", Color(INK, 0.6))
	l.add_theme_constant_override("outline_size", 3)
	l.add_theme_color_override("font_shadow_color", Color(INK, 0.6))
	l.add_theme_constant_override("shadow_offset_y", 1)

## A dark, rounded pane drawn by hand on any control.
static func pane(on: CanvasItem, box: Rect2, alpha := 0.5, round := 8, color := Color("0d1216")) -> void:
	var key := "%s|%.2f|%d" % [color.to_html(), alpha, round]
	if not _panes.has(key):
		var s := StyleBoxFlat.new()
		s.bg_color = Color(color, alpha)
		s.set_corner_radius_all(round)
		_panes[key] = s
	on.draw_style_box(_panes[key], box)

## Puts a dark card behind a container, without a change to what is in it.
static func card(c: Container, wide := 11.0, high := 8.0, alpha := 0.56, round := 11) -> void:
	c.draw.connect(func() -> void:
		if c.size.y > 4.0:
			pane(c, Rect2(-wide, -high, c.size.x + wide * 2.0, c.size.y + high * 2.0), alpha, round))
	c.resized.connect(c.queue_redraw)

## A rounded bar from 0 to 1. `trace` shows where it stood a moment ago.
static func gauge(on: CanvasItem, box: Rect2, share: float, color: Color, trace := 0.0) -> void:
	var round := int(box.size.y / 2.0)
	pane(on, box.grow(1.5), 0.5 * color.a, round + 1)
	for part: Array in [[trace, Color("ffe6cf"), 0.7], [share, color, color.a]]:
		var wide: float = box.size.x * clampf(part[0], 0.0, 1.0)
		if wide >= 1.0:
			on.draw_rect(Rect2(box.position, Vector2(wide, box.size.y)), Color(part[1], part[2])) if wide < box.size.y else _fill(on, Rect2(box.position, Vector2(wide, box.size.y)), Color(part[1], part[2]), round)

static func _fill(on: CanvasItem, box: Rect2, color: Color, round: int) -> void:
	if _solid == null:
		_solid = StyleBoxFlat.new()
	_solid = StyleBoxFlat.new() if _solid.bg_color != color or _solid.corner_radius_top_left != round else _solid
	_solid.bg_color = color
	_solid.set_corner_radius_all(round)
	on.draw_style_box(_solid, box)

## A soft dark gradient behind the subtitle area.
static func shade() -> TextureRect:
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.set_color(0, Color(INK, 0.0))
	g.gradient.set_color(1, Color(INK, 0.72))
	g.fill_to = Vector2(0, 1)
	var t := TextureRect.new()
	t.texture = g
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	t.anchor_top = 0.62
	return t

## A round shadow that fades out from a screen corner, so small HUD text stays readable.
static func corner(right: bool) -> TextureRect:
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.set_color(0, Color(INK, 0.34))
	g.gradient.set_color(1, Color(INK, 0.0))
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(1 if right else 0, 0)
	g.fill_to = Vector2(0 if right else 1, 0)
	var t := TextureRect.new()
	t.texture = g
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT if right else Control.PRESET_TOP_LEFT)
	var wide := 420.0 if right else 300.0
	t.offset_left = -wide if right else 0.0
	t.offset_right = 0.0 if right else wide
	t.offset_bottom = 300.0 if right else 220.0
	return t

## A frame of shadow that leaves the middle of the view clear.
static func edges() -> TextureRect:
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.set_color(0, Color(INK, 0.0))
	g.gradient.set_color(1, Color(INK, 0.85))
	g.gradient.set_offset(0, 0.45)
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.1, 0.5)
	var t := TextureRect.new()
	t.texture = g
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return t

## A see-through answer. The one in focus gets a brass edge as well as a lighter fill.
static func choice(b: Button) -> void:
	b.add_theme_font_size_override("font_size", 14)
	for st: Array in [["normal", INK, 0.34, 0], ["hover", CREAM, 0.12, 0], ["pressed", CREAM, 0.22, 3], ["focus", CREAM, 0.12, 3]]:
		var s := panel(st[2], 7, st[1])
		s.set_corner_radius_all(8)
		s.content_margin_left = 14
		s.border_width_left = st[3]
		s.border_color = BRASS
		b.add_theme_stylebox_override(st[0], s)

## One short answer among others in a row.
static func pill(b: Button) -> void:
	for st: Array in [["normal", Color("0d1216"), 0.72, 0], ["hover", BRASS, 0.32, 1], ["pressed", BRASS, 0.5, 1], ["focus", BRASS, 0.3, 1]]:
		var s := panel(st[2], 0, st[1])
		s.set_corner_radius_all(7)
		s.set_border_width_all(st[3])
		s.border_color = BRASS
		b.add_theme_stylebox_override(st[0], s)

## A key of the keyboard.
static func cap(key: String) -> PanelContainer:
	var box := PanelContainer.new()
	var s := panel(0.92, 0, CREAM)
	s.set_corner_radius_all(4)
	s.content_margin_left = 6
	s.content_margin_right = 6
	box.add_theme_stylebox_override("panel", s)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(label(key, 12, INK))
	return box

static func title(text: String, size := 30) -> Label:
	var l := label(text, size, CREAM, true)
	l.add_theme_font_override("font", serif())
	return l

static func bar(color: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, 4)
	var bg := panel(0.6, 0, INK)
	bg.set_corner_radius_all(2)
	var fg := panel(1.0, 0, color)
	fg.set_corner_radius_all(2)
	b.add_theme_stylebox_override("background", bg)
	b.add_theme_stylebox_override("fill", fg)
	return b
