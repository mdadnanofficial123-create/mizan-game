extends Node3D
## Title screen on the pavement across from the masjid at dusk, with the new-life form.

const World := preload("res://scripts/world/city_world.gd")
const DayLight := preload("res://scripts/world/day_light.gd")
const Look := preload("res://scripts/world/character_look.gd")
const Kit := preload("res://scripts/world/kit.gd")
const Style := preload("res://scripts/ui/style.gd")

var choice := {"gender": "boy", "ruleset": "strict", "ironman": false}
var pages := {}
var hero: Node3D
var name_edit: LineEdit
var rules_text: Label
var custom_box: VBoxContainer
var note: Label
var checks := {}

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
	_hero()
	var ui := Control.new()
	ui.theme = Style.theme()
	$UI.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(_side_shade())
	_home_page(ui)
	_form_page(ui)
	_explore_page(ui)
	_show("home")

func _process(_delta: float) -> void:
	$Camera3D.position = Vector3(5.2 + sin(Time.get_ticks_msec() * 0.00012) * 0.2, 1.45, 7.6)
	$Camera3D.look_at(Vector3(8.4, 2.0, -9.0))

func _hero() -> void:
	if hero:
		hero.queue_free()
	hero = (load("res://assets/ready/characters/child.glb") as PackedScene).instantiate()
	hero.position = Vector3(6.6, 0.14, 4.4)
	hero.rotation.y = -0.35
	add_child(hero)
	if choice["gender"] == "girl":
		Look.apply(hero, "child", {"female": true, "top": "#b5476a", "scarf": "#f2e3cf"})
	else:
		Look.apply(hero, "child", {"kufi": "#f4efe4"})
	Look.idle(hero)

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
	_button(v, "Explore the city", _show.bind("explore"))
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
	v.add_child(Style.title("Explore the city", 34))
	v.add_child(Style.label("Walk, cycle, drive or take the bus as an adult. There are no missions, and your saved life stays as it is.", 16, Style.SOFT, true))
	_button(v, "As a man", explore.bind("boy"))
	_button(v, "As a woman", explore.bind("girl"))
	_button(v, "Back", _show.bind("home"))

func explore(gender: String) -> void:
	GameState.start_exploring(gender)
	get_tree().change_scene_to_file("res://scenes/courtyard.tscn")

func _pick_gender(g: String) -> void:
	choice["gender"] = g
	if name_edit.text in ["Musa", "Maryam"]:
		name_edit.text = "Musa" if g == "boy" else "Maryam"
	_hero()

func _pick_rules(id: String) -> void:
	choice["ruleset"] = id
	rules_text.text = GameState.fiqh["rulesets"][id]["text"]
	custom_box.visible = id == "custom"

func _continue() -> void:
	if GameState.load_game():
		get_tree().change_scene_to_file("res://scenes/courtyard.tscn")
	else:
		note.visible = true
		note.text = "That save could not be read. Please begin a new life."

func begin() -> void:
	choice["name"] = name_edit.text.strip_edges() if name_edit.text.strip_edges() != "" else ("Musa" if choice["gender"] == "boy" else "Maryam")
	choice["custom"] = {}
	for id: String in checks:
		choice["custom"][id] = (checks[id] as CheckBox).button_pressed
	var homes: Array = GameState.stages["households"]
	choice["household"] = homes[randi() % homes.size()]["id"]
	GameState.new_life(choice)
	get_tree().change_scene_to_file("res://scenes/birth.tscn")
