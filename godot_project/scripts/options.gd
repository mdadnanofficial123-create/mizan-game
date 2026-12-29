extends RefCounted
## What the player has chosen in the settings. It belongs to this computer, not to a life, so it has its own file.

static var file := "user://options.cfg"  # Tests use one of their own.
const BUSES := {"Master": "Everything", "World": "Actions and objects", "Steps": "Footsteps", "Ambience": "City, weather and nature", "Interface": "Menus and signals"}
## Switches: id: [section, name, note, on at first]
const FLAGS := {
	"fullscreen": ["picture", "Full screen", "", false], "vsync": ["picture", "Smooth picture (V-Sync)", "Turn it off if the mouse feels slow", true],
	"shadows": ["picture", "Shadows", "Turning them off helps a slow computer", true], "light": ["picture", "Rich light", "Bounced light, reflections and the tone of a camera. Off helps a slow computer", true],
	"fog": ["picture", "Haze and fog in the light", "Morning haze, beams in the mist and round the lamps. Off helps a slow computer", true],
	"motion": ["picture", "Light motion blur", "Only what moves fast is drawn out a little", true],
	"grain": ["picture", "Film grain", "", true],
	"bloom": ["picture", "Soft glow of bright light", "Round lamps, headlights, fire and the sun on glass", true],
	"shake": ["picture", "The view shakes", "After a blow or a crash", true],
	"centre": ["mouse", "The view comes back behind vehicles", "By itself, a moment after you let go of the mouse", true],
	"left_side": ["mouse", "Look over the left shoulder", "Off: over the right one", false],
	"lean": ["mouse", "The view leans with motorbikes", "Very little", true],
	"rumble": ["mouse", "The controller shakes", "After a blow or a crash", true],
	"voices": ["voice", "People speak", "With the voices of this computer. Qur'an and prayers are never spoken by it", true],
	"invert": ["mouse", "Mouse up looks down", "", false],
	"easy_flying": ["mouse", "Easy flying", "The aeroplane levels itself when you let go. Off: it stays as you leave it, and you fly every bit of it", true],
	"deaths": ["content", "People can die", "Off: people who are badly hurt still live", true],
	"mortal": ["content", "You can die", "Off: you faint and wake up in the hospital, whatever happens", true],
	"run_over": ["content", "Vehicles hit people", "Off: everybody jumps clear in time", true],
	"fights": ["content", "You can hit and grab people", "Off: your hand stops before it lands. Others can still start trouble", true],
	"animals": ["content", "Animals can be hurt", "Off: cats always get away from your wheels", true],
	"remarks": ["view", "Small remarks", "A line of text for little things that happen. Speech, goals and warnings are always shown", false],
	"blood": ["view", "Blood", "Off: only bruises are shown", true]}
const SLIDERS := {"look": ["mouse", "Speed of the mouse", 0.3, 2.5, 1.0], "voice": ["voice", "Voices of people", 0.0, 1.0, 0.8], "wide": ["picture", "Width of the view", 48.0, 80.0, 58.0],
	"distance": ["picture", "Distance of the camera", 0.7, 1.4, 1.0],
	"sharp": ["picture", "Points worked out", 0.5, 1.0, 1.0]}

static var volumes := {}
static var flags := {}
static var values := {}

static func load_all() -> void:
	var f := ConfigFile.new()
	f.load(file)
	for bus: String in BUSES:
		set_volume(bus, float(f.get_value("sound", bus, 0.8)), false)
	for id: String in FLAGS:
		flags[id] = bool(f.get_value(FLAGS[id][0], id, FLAGS[id][3]))
	for id: String in SLIDERS:
		values[id] = clampf(float(f.get_value(SLIDERS[id][0], id, SLIDERS[id][4])), SLIDERS[id][2], SLIDERS[id][3])

static func on(id: String) -> bool:
	if flags.is_empty():
		load_all()
	return flags[id]

static func value(id: String) -> float:
	if values.is_empty():
		load_all()
	return values[id]

static func set_flag(id: String, yes: bool) -> void:
	on(id)
	flags[id] = yes
	_keep(FLAGS[id][0], id, yes)

static func set_value(id: String, v: float) -> void:
	value(id)
	values[id] = clampf(v, SLIDERS[id][2], SLIDERS[id][3])
	_keep(SLIDERS[id][0], id, values[id])

static func _keep(section: String, id: String, v: Variant) -> void:
	var f := ConfigFile.new()
	f.load(file)
	f.set_value(section, id, v)
	f.save(file)

## Window and view. `at` is any node of the running scene.
static func apply(at: Node) -> void:
	if DisplayServer.get_name() != "headless":
		var full := on("fullscreen")
		var now := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		if full != now:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if full else DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if on("vsync") else DisplayServer.VSYNC_DISABLED)
	for l: Node in at.get_tree().get_nodes_in_group("sun"):
		(l as DirectionalLight3D).shadow_enabled = on("shadows")
		if l.has_meta("day"):
			l.get_meta("day").rich(on("light"))
			l.get_meta("day").lens(on("fog"), on("motion"), on("grain"), on("bloom"))
	# Below the full number the picture is worked out smaller and put together again (FSR 2). Only for a slow graphics card.
	var v := at.get_viewport()
	var full_size := value("sharp") > 0.99
	v.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if full_size else Viewport.SCALING_3D_MODE_FSR2
	v.scaling_3d_scale = 1.0 if full_size else value("sharp")
	v.msaa_3d = ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d") if full_size else Viewport.MSAA_DISABLED

static func set_volume(bus: String, v: float, keep := true) -> void:
	volumes[bus] = clampf(v, 0.0, 1.0)
	var i := AudioServer.get_bus_index(bus)
	if i >= 0:
		AudioServer.set_bus_mute(i, v < 0.01)
		# 80 percent is the level the sounds were made for.
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.01) / 0.8) * 1.4)
	if keep:
		_keep("sound", bus, volumes[bus])
