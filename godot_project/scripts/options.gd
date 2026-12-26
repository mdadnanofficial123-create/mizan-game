extends RefCounted
## Volumes the player has chosen. They belong to this computer, not to a life, so they have their own file.

const FILE := "user://options.cfg"
const BUSES := {"Master": "Everything", "World": "Actions and objects", "Steps": "Footsteps", "Ambience": "City, weather and nature", "Interface": "Menus and signals"}

static var volumes := {}

static func load_all() -> void:
	var f := ConfigFile.new()
	f.load(FILE)
	for bus: String in BUSES:
		set_volume(bus, float(f.get_value("sound", bus, 0.8)), false)

static func set_volume(bus: String, v: float, keep := true) -> void:
	volumes[bus] = clampf(v, 0.0, 1.0)
	var i := AudioServer.get_bus_index(bus)
	if i >= 0:
		AudioServer.set_bus_mute(i, v < 0.01)
		# 80 percent is the level the sounds were made for.
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.01) / 0.8) * 1.4)
	if keep:
		var f := ConfigFile.new()
		f.load(FILE)
		f.set_value("sound", bus, volumes[bus])
		f.save(FILE)

## One slider for each kind of sound.
static func panel(theme_text: Callable) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	for bus: String in BUSES:
		var row := HBoxContainer.new()
		var l: Label = theme_text.call(BUSES[bus])
		l.custom_minimum_size.x = 210
		row.add_child(l)
		var s := HSlider.new()
		s.max_value = 1.0
		s.step = 0.05
		s.value = volumes.get(bus, 0.8)
		s.custom_minimum_size = Vector2(200, 24)
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.value_changed.connect(func(x: float) -> void: set_volume(bus, x))
		row.add_child(s)
		v.add_child(row)
	return v
