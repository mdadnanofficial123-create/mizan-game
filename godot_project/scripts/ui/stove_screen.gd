extends "res://scripts/ui/shelf_screen.gd"
## What can be cooked. On the left the dishes, those one has everything for first and lit; on the right the dish that is looked at, with a picture
## of every ingredient: how many there are, how many it takes, and in red what is missing.
## Rows: {text, item, note, right, off, needs: [[item, there are, it takes, name]]}

var dish: Control

func _init() -> void:
	wide = 780.0
	high = 600.0

func fill(from: Control, heading: String, about: String, list: Array, _layout: String) -> Control:
	sheet = from
	_clear(heading, about)
	var both := HBoxContainer.new()
	both.size_flags_vertical = Control.SIZE_EXPAND_FILL
	both.add_theme_constant_override("separation", 18)
	page.add_child(both)
	var s := ScrollContainer.new()
	s.custom_minimum_size.x = 316
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.follow_focus = true
	both.add_child(s)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 5)
	s.add_child(v)
	dish = VBoxContainer.new()
	dish.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dish.add_theme_constant_override("separation", 8)
	both.add_child(dish)
	name_text = null
	var first: Control
	for i in list.size():
		var b := _one(list[i], i)
		v.add_child(b)
		first = b if first == null else first
	page.add_child(_ink("Mouse or arrows, Enter cooks. Esc leaves the stove.", 11, Color(Style.SOFT, 0.75)))
	return first

func _one(r: Dictionary, i: int) -> Button:
	var picture: Texture2D = sheet.pictures.of(r["item"])
	var can: bool = str(r.get("off", "")) == ""
	var needs: Array = r["needs"]
	var there := needs.filter(func(n: Array) -> bool: return int(n[1]) >= int(n[2])).size()
	return _tile(r, i, Vector2(300, 58), func(on: Button, lit: bool) -> void:
		_edge(on, Rect2(Vector2.ZERO, on.size), lit, can)
		var tone := Color.WHITE if can else Color(0.55, 0.55, 0.6, 0.75)
		on.draw_texture_rect(picture, Rect2(6, 4, 50, 50), false, tone)
		var font := get_theme_default_font()
		on.draw_string(font, Vector2(66, 25), str(r["text"]), HORIZONTAL_ALIGNMENT_LEFT, 160, 15, Style.CREAM if can else Color(Style.CREAM, 0.6))
		on.draw_string(font, Vector2(66, 44), "Everything is there" if can else ("%d of %d ingredients" % [there, needs.size()] if there < needs.size() else str(r["off"])), HORIZONTAL_ALIGNMENT_LEFT, 215, 11, GOOD if can else Style.SOFT)
		on.draw_string(font, Vector2(on.size.x - 84, 25), str(r["right"]), HORIZONTAL_ALIGNMENT_RIGHT, 74, 12, Style.BRASS))

func _looked_at(r: Dictionary, i: int) -> void:
	for c in dish.get_children():
		dish.remove_child(c)
		c.queue_free()
	var picture: Texture2D = sheet.pictures.of(r["item"])
	var show_it := Control.new()
	show_it.size_flags_vertical = Control.SIZE_EXPAND_FILL
	show_it.mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_it.draw.connect(func() -> void:
		Glyphs.shaded(show_it, Rect2(Vector2.ZERO, show_it.size), Color(0.20, 0.15, 0.11, 0.9), Color(0.10, 0.075, 0.06, 0.9), 14)
		var side := minf(200.0, show_it.size.y - 16.0)
		show_it.draw_texture_rect(picture, Rect2((show_it.size - Vector2(side, side)) / 2.0, Vector2(side, side)), false))
	dish.add_child(show_it)
	dish.add_child(_ink(str(r["text"]), 20))
	dish.add_child(_ink("%s, %s" % [r["right"], r["note"]] if str(r["note"]) != "" else str(r["right"]), 13, Style.SOFT, true))
	var line := HFlowContainer.new()
	line.add_theme_constant_override("h_separation", 8)
	line.add_theme_constant_override("v_separation", 8)
	dish.add_child(line)
	for n: Array in r["needs"]:
		line.add_child(_need(n))
	var off := str(r.get("off", ""))
	var go := _button({"text": "Cook it" if off == "" else off}, i)
	go.disabled = off != ""
	go.focus_mode = Control.FOCUS_NONE
	dish.add_child(go)

func _need(n: Array) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(92, 96)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var picture: Texture2D = sheet.pictures.of(n[0])
	var ok := int(n[1]) >= int(n[2])
	c.draw.connect(func() -> void:
		Glyphs.bent(c, Rect2(Vector2.ZERO, c.size), Color(1, 1, 1, 0.05) if ok else Color(Style.ROSE, 0.14), 10, Color(GOOD, 0.6) if ok else Style.ROSE, 1)
		c.draw_texture_rect(picture, Rect2(20, 5, 52, 52), false, Color.WHITE if ok else Color(1, 1, 1, 0.45))
		var font := get_theme_default_font()
		c.draw_string(font, Vector2(4, 72), str(n[3]), HORIZONTAL_ALIGNMENT_CENTER, 84, 11, Style.CREAM)
		c.draw_string(font, Vector2(4, 88), "%d of %d" % [mini(int(n[1]), int(n[2])), int(n[2])] if ok or int(n[1]) > 0 else "missing", HORIZONTAL_ALIGNMENT_CENTER, 84, 12, GOOD if ok else Style.ROSE))
	return c
