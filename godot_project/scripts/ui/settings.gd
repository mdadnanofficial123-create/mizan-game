extends Control
## The settings, on pages of their own: sound, picture, keys, game, content and credits. Opened from the pause menu and from
## the title screen. `await open(game)` returns when it is closed.

signal closed

const Style := preload("res://scripts/ui/style.gd")
const Options := preload("res://scripts/options.gd")
const Controls := preload("res://scripts/controls.gd")
const PAGES := ["Sound", "Picture", "Keys", "Game", "Content", "Credits"]

var game: Node3D  # Null on the title screen.
var page := "Sound"
var tabs := {}
var body: VBoxContainer
var scroll: ScrollContainer
var foot: Label
var waiting := ""  # The action whose new key is awaited.
var key_buttons := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = Style.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dark := ColorRect.new()
	dark.color = Color(Style.INK, 0.72)
	dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dark)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(860, 540)
	card.add_theme_stylebox_override("panel", Style.panel(0.96, 26))
	centre.add_child(card)
	var across := HBoxContainer.new()
	across.add_theme_constant_override("separation", 26)
	card.add_child(across)
	var side := VBoxContainer.new()
	side.custom_minimum_size.x = 170
	side.add_theme_constant_override("separation", 4)
	across.add_child(side)
	side.add_child(Style.title("Settings", 28))
	var gap := Control.new()
	gap.custom_minimum_size.y = 10
	side.add_child(gap)
	var group := ButtonGroup.new()
	for p: String in PAGES:
		var b := _button(p, show_page.bind(p))
		b.toggle_mode = true
		b.button_group = group
		side.add_child(b)
		tabs[p] = b
	var push := Control.new()
	push.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(push)
	side.add_child(_button("Done", close))
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 10)
	across.add_child(right)
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(scroll)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 7)
	var room := MarginContainer.new()
	room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room.add_theme_constant_override("margin_right", 16)
	room.add_child(body)
	scroll.add_child(room)
	foot = Style.label("", 13, Style.SOFT, true)
	right.add_child(foot)
	hide()

func open(g: Node3D = null, first := "Sound") -> void:
	game = g
	var was_paused := get_tree().paused
	var mouse := Input.mouse_mode
	get_tree().paused = g != null
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show()
	show_page(first)
	await closed
	hide()
	get_tree().paused = was_paused
	Input.mouse_mode = mouse
	Options.apply(self)

func close() -> void:
	waiting = ""
	closed.emit()

func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	Style.choice(b)
	b.pressed.connect(func() -> void:
		get_tree().call_group("sound", "play", "click")
		action.call())
	return b

func show_page(p: String) -> void:
	page = p
	waiting = ""
	key_buttons.clear()
	for t: String in tabs:
		(tabs[t] as Button).set_pressed_no_signal(t == p)
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()
	scroll.scroll_vertical = 0
	foot.text = "Everything here is kept on this computer and counts for every life."
	match p:
		"Sound":
			for bus: String in Options.BUSES:
				_slider(Options.BUSES[bus], 0.0, 1.0, Options.volumes.get(bus, 0.8), func(x: float) -> void: Options.set_volume(bus, x), func(x: float) -> String: return "%d%%" % roundi(x * 100))
			_flags("voice")
			_value("voice", func(x: float) -> String: return "%d%%" % roundi(x * 100))
		"Picture":
			_flags("picture")
			_value("wide", func(x: float) -> String: return "%d°" % roundi(x))
			_value("distance", func(x: float) -> String: return "%d%%" % roundi(x * 100.0))
			_value("sharp", func(x: float) -> String: return "All" if x > 0.99 else "%d %%" % roundi(x * 100.0))
		"Keys":
			_keys()
		"Game":
			_game()
		"Content":
			_flags("content")
			_flags("view")
			foot.text = "Children are never hurt, whatever is chosen here. Wrongs still count: the game does not hide what a deed costs."
		"Credits":
			_credits()

## Whose work is in the game: `data/credits.json`. A row marked "waits" is agreed but not used in the game yet.
func _credits() -> void:
	foot.text = "With thanks to everybody whose work is in this game."
	for part: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/credits.json")):
		_heading(part["title"])
		for r: Array in part["rows"]:
			if r.size() < 3:
				_row(r[0], r[1])
	_heading("Game engine")
	_row("Godot Engine", Engine.get_license_text().strip_edges())
	_row("Parts of the engine", ", ".join(Engine.get_copyright_info().map(func(c: Dictionary) -> String: return c["name"])))

func _heading(text: String) -> void:
	body.add_child(Style.label(text, 13, Style.BRASS))

func _row(text: String, note := "") -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.custom_minimum_size.y = 34
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", -2)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_child(Style.label(text, 16))
	if note != "":
		words.add_child(Style.label(note, 12, Style.SOFT, true))
	row.add_child(words)
	body.add_child(row)
	return row

func _slider(text: String, from: float, to: float, now: float, action: Callable, says: Callable) -> void:
	var row := _row(text)
	var s := HSlider.new()
	s.min_value = from
	s.max_value = to
	s.step = (to - from) / 40.0
	s.value = now
	s.custom_minimum_size = Vector2(230, 24)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var l := Style.label(says.call(now), 14, Style.BRASS)
	l.custom_minimum_size.x = 48
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	s.value_changed.connect(func(x: float) -> void:
		action.call(x)
		l.text = says.call(x))
	row.add_child(s)
	row.add_child(l)

func _value(id: String, says: Callable) -> void:
	var d: Array = Options.SLIDERS[id]
	_slider(d[1], d[2], d[3], Options.value(id), func(x: float) -> void:
		Options.set_value(id, x)
		Options.apply(self), says)

func _switch(text: String, note: String, now: bool, action: Callable) -> void:
	var row := _row(text, note)
	var b := Button.new()
	Style.choice(b)
	b.toggle_mode = true
	b.button_pressed = now
	b.text = "On" if now else "Off"
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size = Vector2(76, 30)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.toggled.connect(func(yes: bool) -> void:
		b.text = "On" if yes else "Off"
		get_tree().call_group("sound", "play", "click")
		action.call(yes))
	_framed(b)
	row.add_child(b)

## Buttons that show a value have a frame, so it is clear that they can be clicked.
func _framed(b: Button) -> void:
	var s := Style.panel(0.07, 7, Style.CREAM)
	s.set_corner_radius_all(4)
	b.add_theme_stylebox_override("normal", s)

func _flags(section: String) -> void:
	for id: String in Options.FLAGS:
		var d: Array = Options.FLAGS[id]
		if d[0] == section:
			_switch(d[1], d[2], Options.on(id), func(yes: bool) -> void:
				Options.set_flag(id, yes)
				Options.apply(self)
				if id == "blood":
					load("res://scripts/world/wounds.gd").blood = yes
					if game and game.city.on:
						game.city.harm._heal())

func _choice(text: String, note: String, names: Array, now: int, action: Callable) -> void:
	var row := _row(text, note)
	var pick := OptionButton.new()
	Style.choice(pick)
	for n: String in names:
		pick.add_item(n)
	_framed(pick)
	pick.select(now)
	pick.custom_minimum_size.x = 190
	pick.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pick.item_selected.connect(func(i: int) -> void: action.call(i))
	row.add_child(pick)

func _game() -> void:
	if game == null:
		body.add_child(Style.label("These belong to one life. Open them from the pause menu while you play.", 15, Style.SOFT, true))
		return
	foot.text = "This page belongs to the life you are playing."
	_choice("Prayers are shown", "All of them are always prayed", ["Every rak'ah", "Shorter view"], 1 if GameState.steps.get("short_salah", false) else 0, func(i: int) -> void: GameState.steps["short_salah"] = i == 1)
	if game.city.on:
		_choice("Blows and falls", "How much health they cost", ["Normal", "Less", "Little"], int(GameState.city.get("ease", 0)), func(i: int) -> void: GameState.city["ease"] = i)

func _keys() -> void:
	_value("look", func(x: float) -> String: return "%.1f" % x)
	_flags("mouse")
	var last := ""
	for id: String in Controls.LIST:
		var d: Array = Controls.LIST[id]
		if d[2] != last:
			last = d[2]
			_heading(last)
		var row := _row(d[0])
		var b := _button("", _ask_key.bind(id))
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.custom_minimum_size = Vector2(150, 28)
		_framed(b)
		row.add_child(b)
		key_buttons[id] = b
	_heading("In and on things")
	for i in Controls.WAYS.size():
		_row(Controls.WAYS[i][0], Controls.words(Controls.WAYS[i][1], Controls.SPOTS[i] if Controls.on_pad else ""))
	body.add_child(_button("Back to the usual keys", func() -> void:
		Controls.reset()
		_name_keys()))
	foot.text = "Click a key, then press the new one. Esc leaves it as it was. The arrow keys always move you as well."
	_name_keys()

func _name_keys() -> void:
	for id: String in key_buttons:
		key_buttons[id].text = "Press a key" if id == waiting else Controls.name_of(Controls.code(id))
	if game:
		game.hud.name_keys()

func _ask_key(id: String) -> void:
	waiting = id
	_name_keys()
	(key_buttons[id] as Button).release_focus()

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if waiting != "":
		var c := Controls.pressed(event)
		if c == 0:
			return
		get_viewport().set_input_as_handled()
		var id := waiting
		waiting = ""
		if c != KEY_ESCAPE:
			var other := Controls.change(id, c)
			foot.text = "%s is now %s." % [Controls.LIST[id][0], Controls.named(id)] + (" %s moved to %s." % [Controls.LIST[other][0], Controls.named(other)] if other != "" else "")
		_name_keys()
	elif event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()

## Nothing behind the settings hears a key.
func _unhandled_key_input(_event: InputEvent) -> void:
	if visible:
		get_viewport().set_input_as_handled()
