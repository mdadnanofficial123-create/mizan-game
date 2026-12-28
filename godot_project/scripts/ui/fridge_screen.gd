extends "res://scripts/ui/shelf_screen.gd"
## The open fridge and the cupboard: glass shelves with pictures of what is there, how many, and a bar for how long it keeps.
## Rows: {text, item, many, note, bad, fresh (0 to 1, or -1 for what keeps), group}, and {text, act: true} for what else can be done.

const GROUPS := ["Ready to eat", "Fruit and vegetables", "To cook with", "Cupboard"]
var kept: Array = []

func _init() -> void:
	high = 690.0

func fill(from: Control, heading: String, about: String, list: Array, layout: String) -> Control:
	sheet = from
	var one := int(layout.trim_prefix("item:")) if layout.begins_with("item:") else -1
	if one < 0:
		kept = list
	_clear(heading if one < 0 else "The kitchen", about if one < 0 else "")
	var first: Control
	var v := _scroll()
	for g: String in GROUPS:
		var on_it := range(kept.size()).filter(func(i: int) -> bool: return kept[i].get("group", "") == g)
		if on_it.is_empty():
			continue
		v.add_child(_ink(g, 12, Style.SOFT))
		var shelf := HFlowContainer.new()
		shelf.add_theme_constant_override("h_separation", 6)
		shelf.add_theme_constant_override("v_separation", 10)
		shelf.draw.connect(func() -> void:  # The glass under each row, lit from the front.
			var y := 80.0
			while y <= shelf.size.y + 1.0:
				shelf.draw_rect(Rect2(-4, y - 1, shelf.size.x + 8, 4), Color(0.72, 0.88, 0.95, 0.28))
				shelf.draw_rect(Rect2(-4, y + 2, shelf.size.x + 8, 1), Color(0.9, 0.97, 1.0, 0.5))
				y += 90.0)
		v.add_child(shelf)
		for i: int in on_it:
			var b := _thing(kept[i], i, one)
			shelf.add_child(b)
			if one < 0 and first == null:
				first = b
	if one < 0:
		if kept.all(func(r: Dictionary) -> bool: return r.has("act")):
			v.add_child(_ink("The shelves are empty. Shops, stalls and the market fill them.", 14, Style.SOFT, true))
		_foot("Mouse or arrows, Enter takes. Esc closes the door.")
	else:
		_foot("Esc goes back to the shelves.")
		_say(kept[one])
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	page.add_child(line)
	for i in list.size():
		if one >= 0 or list[i].has("act"):
			var b := _button(list[i], i)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			line.add_child(b)
			if first == null:
				first = b
	return first

func _thing(r: Dictionary, i: int, one: int) -> Button:
	var picture: Texture2D = sheet.pictures.of(r["item"])
	var b := _tile(r, i, Vector2(76, 80), func(on: Button, lit: bool) -> void:
		var mine := i == one
		if lit or mine:
			_edge(on, Rect2(Vector2.ZERO, on.size), true)
		var tone := Color(0.6, 0.7, 0.45) if r.get("bad", false) else Color.WHITE
		if one >= 0 and not mine:
			tone.a = 0.35
		var grow := 3.0 if lit else 0.0
		on.draw_texture_rect(picture, Rect2(8 - grow, 6 - grow, 60 + grow * 2, 60 + grow * 2), false, tone)
		var fresh := float(r.get("fresh", -1.0))
		if fresh >= 0.0:
			on.draw_rect(Rect2(12, 71, 52, 3), Color(0, 0, 0, 0.5))
			on.draw_rect(Rect2(12, 71, 52 * maxf(fresh, 0.06), 3), Style.ROSE.lerp(GOOD, clampf(fresh * 1.6, 0.0, 1.0)))
		if int(r.get("many", 1)) > 1:
			Glyphs.bent(on, Rect2(46, 2, 27, 17), Color(Style.INK, 0.85), 8)
			on.draw_string(get_theme_default_font(), Vector2(46, 15), "x%d" % int(r["many"]), HORIZONTAL_ALIGNMENT_CENTER, 27, 12, Style.CREAM))
	if one >= 0:
		b.disabled = true
		b.focus_mode = Control.FOCUS_NONE
	return b
