extends Node3D
## Title screen on the pavement across from the masjid at dusk, with the new-life form.

const World := preload("res://scripts/world/city_world.gd")
const DayLight := preload("res://scripts/world/day_light.gd")
const Look := preload("res://scripts/world/character_look.gd")
const Kit := preload("res://scripts/world/kit.gd")
const Loading := preload("res://scripts/ui/loading.gd")
const Style := preload("res://scripts/ui/style.gd")

var choice := {"gender": "boy", "ruleset": "strict", "ironman": false}
var pages := {}
var hero: Node3D
var name_edit: LineEdit
var rules_text: Label
var custom_box: VBoxContainer
var note: Label
var settings: Control
var checks := {}
var looks: Dictionary = GameState.load_json("res://data/looks.json")
var looks_page: VBoxContainer
var chosen := {}  # What was picked on the look page.
var grown := false  # The look page was opened from Explore, so the figure is an adult.
var close := 0.0  # Camera: 0 at the street, 1 at the face.

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	PrayerClock.running = false
	PrayerClock.hour = 17.75
	var world := World.new()
	add_child(world)
	world.build()
	var light := DayLight.new()
	add_child(light)
	light.setup($Sun, $WorldEnvironment)
	var nature: Node3D = load("res://scripts/world/nature.gd").new()
	add_child(nature)
	nature.setup(world, null)
	_hero()
	var ui := Control.new()
	ui.theme = Style.theme()
	$UI.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(_side_shade())
	_home_page(ui)
	_form_page(ui)
	_explore_page(ui)
	looks_page = _page(ui, "look", 430)
	settings = load("res://scripts/ui/settings.gd").new()
	$UI.add_child(settings)
	load("res://scripts/controls.gd").add()
	load("res://scripts/options.gd").load_all()
	load("res://scripts/options.gd").apply(self)
	_show("home")

func _process(delta: float) -> void:
	var near: bool = pages["look"].visible
	close = move_toward(close, 1.0 if near else 0.0, delta * 1.6)
	var k := smoothstep(0.0, 1.0, close)
	var face := (1.62 if grown else 1.18) + 0.14
	var away := Vector3(5.2 + sin(Time.get_ticks_msec() * 0.00012) * 0.2, 1.45, 7.6)
	$Camera3D.position = away.lerp(Vector3(6.35, face + 0.05, 5.95), k)
	$Camera3D.look_at(Vector3(8.4, 2.0, -9.0).lerp(Vector3(6.08, face - 0.12, 4.4), k))
	$Camera3D.fov = lerpf(55.0, 38.0, k)

## The figure on the pavement. On the look page the cap or scarf is off while hair is being chosen.
func _hero(bare := false) -> void:
	if hero:
		hero.queue_free()
	var girl: bool = choice["gender"] == "girl"
	var look := {"female": true, "top": "#b5476a", "scarf": "#f2e3cf"} if girl else ({"top": "#3f5d7a", "trim": "#e9dcc6", "pants": "#2f3640", "beard": "short", "kufi": "#f4efe4"} if grown else {"kufi": "#f4efe4"})
	look.merge(chosen, true)
	if bare:
		look["bare"] = true
		look.erase("kufi")
	hero = Look.person(("young_adult" if girl else "adult") if grown else "child", look)
	hero.position = Vector3(6.6, 0.14, 4.4)
	hero.rotation.y = -0.35
	add_child(hero)
	Look.idle(hero)

## Skin, face, eyes, hair and everyday colour. Opened from a new life or from Explore.
func _open_looks(adult: bool, back: String) -> void:
	grown = adult
	var v := looks_page
	for c in v.get_children():
		v.remove_child(c)
		c.queue_free()
	v.add_child(Style.title("How you look", 34))
	var kind: String = choice["gender"]
	for id: String in looks:
		var d: Dictionary = looks[id]
		v.add_child(Style.label(d["name"], 14, Style.SOFT))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		v.add_child(row)
		var group := ButtonGroup.new()
		var colors: Array = d.get("colors", d.get(kind + "_colors", []))
		var names: Dictionary = d.get("options", d.get(kind, {}))
		for value: String in (colors if colors.size() > 0 else names.keys()):
			var b := _button(row, names.get(value, ""), _pick_look.bind(id, value))
			b.toggle_mode = true
			b.button_group = group
			b.set_meta("look", [id, value])
			b.set_pressed_no_signal(chosen.get(id, "") == value)
			if colors.size() > 0:
				_swatch(b, Color(value))
	_button(v, "Surprise me", func() -> void:
		for id: String in looks:
			var d: Dictionary = looks[id]
			var from: Array = d.get("colors", d.get(kind + "_colors", d.get("options", d.get(kind, {})).keys() if not d.has("colors") and not d.has(kind + "_colors") else []))
			chosen[id] = from[randi() % from.size()]
		for b: Button in v.find_children("*", "Button", true, false):
			if b.has_meta("look"):
				b.set_pressed_no_signal(chosen[b.get_meta("look")[0]] == b.get_meta("look")[1])
		_hero(true))
	_button(v, "Done", func() -> void:
		_show(back)
		_hero())
	_hero()
	_show("look")

func _pick_look(id: String, value: String) -> void:
	chosen[id] = value
	_hero(id in ["hair", "hairstyle"])

## A round-cornered patch of colour, with a brass edge when it is picked.
func _swatch(b: Button, color: Color) -> void:
	b.custom_minimum_size = Vector2(40, 30)
	for st: Array in [["normal", 0, 1.0], ["hover", 1, 1.1], ["pressed", 3, 1.0], ["focus", 1, 1.0], ["hover_pressed", 3, 1.1]]:
		var s := Style.panel(1.0, 0, color.lightened(st[2] - 1.0))
		s.set_corner_radius_all(6)
		s.set_border_width_all(st[1])
		s.border_color = Style.BRASS if st[1] == 3 else Style.CREAM
		b.add_theme_stylebox_override(st[0], s)

func _page(ui: Control, id: String, width: float) -> VBoxContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size.x = width
	p.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	ui.add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	p.offset_left = 56
	p.offset_right = 56 + width
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	pages[id] = p
	return v

## Dark on the left where the text is, clear on the right where the city is.
func _side_shade() -> TextureRect:
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.set_color(0, Color(Style.INK, 0.88))
	g.gradient.set_color(1, Color(Style.INK, 0.0))
	g.fill_to = Vector2(1, 0)
	var t := TextureRect.new()
	t.texture = g
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	t.anchor_right = 0.55
	return t

func _show(id: String) -> void:
	for k: String in pages:
		pages[k].visible = k == id
	var first: Array = pages[id].find_children("*", "Button", true, false)
	if first.size() > 0:
		(first[0] as Button).grab_focus()

func _button(parent: Control, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	Style.choice(b)
	b.add_theme_font_size_override("font_size", 16)
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func _home_page(ui: Control) -> void:
	var v := _page(ui, "home", 380)
	v.add_child(Style.title("Mizan", 64))
	v.add_child(Style.label("A Muslim life, from the adhan at your birth to the Book of Deeds.", 16, Style.SOFT, true))
	if GameState.has_save():
		_button(v, "Continue your life", _continue)
	_button(v, "Begin a new life", _show.bind("form"))
	if GameState.has_city():
		_button(v, "Go back to the open city", func() -> void:
			if GameState.load_game(true):
				Loading.go(get_tree(), "res://scenes/courtyard.tscn")
			else:
				note.visible = true
				note.text = "That save could not be read.")
	_button(v, "Open city" if not GameState.has_city() else "A new life in the open city", _show.bind("explore"))
	_button(v, "Settings", func() -> void:
		await settings.open()
		_show("home"))
	_button(v, "Quit", func() -> void: get_tree().quit())
	note = Style.label("", 15, Style.ROSE, true)
	note.visible = false
	v.add_child(note)

func _form_page(ui: Control) -> void:
	var v := _page(ui, "form", 430)
	v.add_child(Style.title("A new life", 34))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	var group := ButtonGroup.new()
	for g: String in ["boy", "girl"]:
		var b := _button(row, "Born a " + g, _pick_gender.bind(g))
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = g == "boy"
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(Style.label("Name", 16, Style.SOFT))
	name_edit = LineEdit.new()
	name_edit.text = "Musa"
	name_edit.max_length = 16
	v.add_child(name_edit)
	_button(v, "Choose how you look", func() -> void: _open_looks(false, "form"))
	v.add_child(Style.label("Fiqh ruleset, for matters scholars differ on", 16, Style.SOFT, true))
	var pick := OptionButton.new()
	Style.choice(pick)
	var sets: Dictionary = GameState.fiqh["rulesets"]
	for id: String in sets:
		pick.add_item(sets[id]["name"])
	pick.item_selected.connect(func(i: int) -> void: _pick_rules(sets.keys()[i]))
	v.add_child(pick)
	rules_text = Style.label("", 15, Style.SOFT, true)
	v.add_child(rules_text)
	custom_box = VBoxContainer.new()
	for id: String in GameState.fiqh["rules"]:
		var c := CheckBox.new()
		var r: Dictionary = GameState.fiqh["rules"][id]
		c.text = r["name"] + ("" if int(r["active_from_phase"]) == 1 else " (applies from youth)")
		c.button_pressed = true
		c.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		c.add_theme_font_size_override("font_size", 15)
		custom_box.add_child(c)
		checks[id] = c
	v.add_child(custom_box)
	var iron := CheckBox.new()
	iron.text = "Single life: no replaying a day"
	iron.toggled.connect(func(on: bool) -> void: choice["ironman"] = on)
	v.add_child(iron)
	if GameState.has_save():
		v.add_child(Style.label("This replaces your saved life.", 15, Style.ROSE))
	_button(v, "Be born", begin)
	_button(v, "Back", _show.bind("home"))
	_pick_rules("strict")

func _explore_page(ui: Control) -> void:
	var v := _page(ui, "explore", 380)
	v.add_child(Style.title("Open city", 34))
	v.add_child(Style.label("An adult life of your own: work, food, friends, a vehicle and the whole city. It has its own save, and your story stays as it is." + (" Starting again replaces the open city you have." if GameState.has_city() else ""), 16, Style.SOFT, true))
	_button(v, "As a man", explore.bind("boy"))
	_button(v, "As a woman", explore.bind("girl"))
	_button(v, "Choose how the man looks", _explore_look.bind("boy"))
	_button(v, "Choose how the woman looks", _explore_look.bind("girl"))
	_button(v, "Back", _show.bind("home"))

func _explore_look(gender: String) -> void:
	if gender != choice["gender"]:
		chosen = {}
	choice["gender"] = gender
	_open_looks(true, "explore")

func explore(gender: String) -> void:
	GameState.start_exploring(gender, chosen if gender == choice["gender"] else {})
	Loading.go(get_tree(), "res://scenes/courtyard.tscn")

func _pick_gender(g: String) -> void:
	if choice["gender"] != g:
		chosen.erase("top")
		chosen.erase("hairstyle")
	choice["gender"] = g
	grown = false
	if name_edit.text in ["Musa", "Maryam"]:
		name_edit.text = "Musa" if g == "boy" else "Maryam"
	_hero()

func _pick_rules(id: String) -> void:
	choice["ruleset"] = id
	rules_text.text = GameState.fiqh["rulesets"][id]["text"]
	custom_box.visible = id == "custom"

func _continue() -> void:
	if GameState.load_game():
		Loading.go(get_tree(), "res://scenes/courtyard.tscn")
	else:
		note.visible = true
		note.text = "That save could not be read. Please begin a new life."

func begin() -> void:
	choice["name"] = name_edit.text.strip_edges() if name_edit.text.strip_edges() != "" else ("Musa" if choice["gender"] == "boy" else "Maryam")
	choice["custom"] = {}
	choice["body"] = chosen
	for id: String in checks:
		choice["custom"][id] = (checks[id] as CheckBox).button_pressed
	var homes: Array = GameState.stages["households"]
	choice["household"] = homes[randi() % homes.size()]["id"]
	GameState.new_life(choice)
	Loading.go(get_tree(), "res://scenes/birth.tscn")
