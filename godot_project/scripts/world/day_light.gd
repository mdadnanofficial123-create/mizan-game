extends Node
## Moves the sun, tints the sky and fog, and lights the city from PrayerClock.hour.

const Kit := preload("res://scripts/world/kit.gd")
const Lens := preload("res://scripts/world/lens.gd")

# hour, sky top, horizon, sun colour, sun energy, ambient energy, night amount
const KEYS := [
	[0.0, "0a1024", "2a2c40", "8ea6e0", 0.2, 0.42, 1.0],
	[4.8, "0f1a36", "3f3d56", "8ea6e0", 0.2, 0.45, 0.95],
	[5.7, "30476f", "c99683", "ffb890", 0.3, 0.55, 0.45],
	[6.6, "4f80b4", "e3c8b0", "ffd6a8", 0.9, 0.62, 0.0],
	[9.0, "3a76b4", "c8d5dc", "fff1dc", 1.0, 0.6, 0.0],
	[15.0, "3a76b4", "c8d5dc", "fff1dc", 1.05, 0.6, 0.0],
	[17.3, "456f9f", "e6c3a0", "ffcb90", 0.95, 0.58, 0.0],
	[18.3, "3b4468", "dd8a66", "ff9458", 0.5, 0.52, 0.3],
	[19.2, "161d3c", "5c4458", "8ea6e0", 0.16, 0.45, 0.85],
	[20.2, "0a1024", "2a2c40", "8ea6e0", 0.2, 0.42, 1.0],
	[24.0, "0a1024", "2a2c40", "8ea6e0", 0.2, 0.42, 1.0],
]

var sun: DirectionalLight3D
var env: Environment
var sky: ShaderMaterial
var gloom := 0.0  # Cloud, from the weather.
var mist := 0.0
var flash := 0.0  # Lightning.
var shown := Vector4(-9, 0, 0, 0)
var lit_shown := -1.0
var tints := []  # KEYS with real colours.

func setup(light: DirectionalLight3D, world_env: WorldEnvironment) -> void:
	sun = light
	env = world_env.environment
	world = world_env
	sky = ShaderMaterial.new()
	sky.shader = load("res://assets/shaders/city_sky.gdshader")
	sky.set_shader_parameter("cloud", Kit._noise(0.006))
	var s := Sky.new()
	s.sky_material = sky
	s.radiance_size = Sky.RADIANCE_SIZE_128
	s.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.sky = s
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.fog_enabled = true
	env.fog_density = 0.003
	env.fog_sky_affect = 0.0
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.ssao_enabled = true
	var o: GDScript = load("res://scripts/options.gd")
	rich(o.on("light"))
	lens(o.on("fog"), o.on("motion"), o.on("grain"), o.on("bloom"))
	sun.add_to_group("sun")
	sun.set_meta("day", self)
	sun.shadow_enabled = load("res://scripts/options.gd").on("shadows")
	# One reach at all times: when it changes, all shadows swim. An angular size above zero makes edges that breathe while you walk.
	sun.light_angular_distance = 0.0
	sun.shadow_blur = 1.8
	sun.directional_shadow_max_distance = 170.0
	sun.directional_shadow_split_1 = 0.07
	sun.directional_shadow_split_2 = 0.2
	sun.directional_shadow_split_3 = 0.46
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_fade_start = 0.75
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.6
	apply(PrayerClock.hour)

## Light that bounces from sunlit ground and walls, reflections, and the tone of a camera. LIGHT_TEST leaves parts out.
func rich(yes: bool) -> void:
	var without := OS.get_environment("LIGHT_TEST")
	yes = yes and not without.contains("old")
	env.tonemap_mode = Environment.TONE_MAPPER_AGX if yes else Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.15 if yes else 1.0
	env.adjustment_enabled = yes
	env.adjustment_contrast = 1.16
	env.adjustment_saturation = 1.18
	env.ssil_enabled = yes and not without.contains("ssil")
	env.ssil_radius = 4.0
	env.ssil_intensity = 0.9
	env.ssr_enabled = yes and not without.contains("ssr")
	env.ssr_max_steps = 48
	env.sdfgi_enabled = yes and without.contains("+sdfgi")
	env.sdfgi_cascades = 4
	env.sdfgi_min_cell_size = 0.3
	env.sdfgi_use_occlusion = true
	env.glow_intensity = 1.1 if yes else 1.3
	env.glow_bloom = 0.03 if yes else 0.0

## How strong they are. The user found the first ones (haze 1, bloom 1.1, blur 0.45, grain 0.055) worse than nothing, 28 December 2026.
static var haze_share := 0.3  # Close by the air is clear; the far houses are softened by the fog of the distance.
static var bloom_share := 0.65

## What air and camera add, each with a switch in the settings.
func lens(haze: bool, blur: bool, grain: bool, bloom: bool) -> void:
	hazy = haze
	# Only what is brighter than white glows, near and wide at once, so that lamps shine and pale walls stay clear.
	env.glow_enabled = bloom
	env.glow_intensity = (1.1 if env.adjustment_enabled else 1.3) * bloom_share
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.glow_hdr_threshold = 0.85
	env.glow_hdr_luminance_cap = 10.0
	for level: int in 7:
		env.set_glow_level(level, [0.0, 0.6, 1.0, 1.0, 0.7, 0.35, 0.0][level])
	env.glow_normalized = true
	env.volumetric_fog_enabled = haze
	env.volumetric_fog_length = 110.0
	env.volumetric_fog_detail_spread = 1.6
	env.volumetric_fog_anisotropy = 0.55  # Brighter towards the sun.
	env.volumetric_fog_sky_affect = 0.0
	env.volumetric_fog_gi_inject = 0.0
	env.volumetric_fog_ambient_inject = 0.35
	env.fog_aerial_perspective = 0.35 if haze else 0.0
	if DisplayServer.get_name() != "headless":
		if world.compositor == null:
			world.compositor = Compositor.new()
			world.compositor.compositor_effects = [Lens.new()]
		(world.compositor.compositor_effects[0] as Lens).choose(blur, grain)
	shown.x = -9.0

var hazy := true
var world: WorldEnvironment
var fog := 0.003
var is_room := Callable()  # Tells whether a point is indoors.
var room := 0.0
var room_shown := 0.0

var eye := Transform3D.IDENTITY

## The picture is drawn out only when one rushes along, and not while the look turns: then every edge would smear.
func _pace(cam: Camera3D, delta: float) -> void:
	var now := cam.global_transform
	var speed := now.origin.distance_to(eye.origin) / maxf(delta, 0.001)
	var turned := now.basis.z.angle_to(eye.basis.z) / maxf(delta, 0.001)
	eye = now
	var goal := smoothstep(10.0, 28.0, speed) * (1.0 - smoothstep(0.4, 1.3, turned)) if speed < 120.0 else 0.0
	Lens.pace = move_toward(Lens.pace, goal, delta * (6.0 if goal < Lens.pace else 1.5))

func _process(delta: float) -> void:
	# The colours change in steps too small to see. Rain clouds and lightning count at once.
	var now := Vector4(PrayerClock.hour, gloom, mist, flash)
	var cam := get_viewport().get_camera_3d()
	if cam:
		_pace(cam, delta)
	if cam and is_room.is_valid():
		room = move_toward(room, 1.0 if env.adjustment_enabled and is_room.call(cam.global_position) and cam.global_position.y < 4.5 else 0.0, delta * 2.0)
	if absf(room - room_shown) > 0.02 or (room != room_shown and room in [0.0, 1.0]):
		room_shown = room
		shown.x = -9.0
	if sun and (absf(now.x - shown.x) > 0.004 or absf(now.y - shown.y) + absf(now.z - shown.z) > 0.002 or now.w != shown.w):
		shown = now
		apply(PrayerClock.hour)
	elif sun:
		_turn(PrayerClock.hour)
	# High up the air is thin, and the city lies clear below.
	var high := clampf((cam.global_position.y - 15.0) / 60.0, 0.0, 1.0) if cam else 0.0
	env.fog_density = fog * lerpf(1.0, 0.35, high)

var by_moon := false

static func _sun_at(h: float) -> Vector3:
	var up := (h - 6.0) / 12.4 * PI
	return Vector3(cos(up) * 0.9, sin(up), 0.45).normalized()

## The moon rises when the sun goes down, and takes the same way over the city.
static func _moon_at(h: float) -> Vector3:
	var up := fposmod(h - 17.8, 24.0) / 12.6 * PI
	return Vector3(cos(up) * 0.9, sin(up), 0.55).normalized()

## Turns the light. It happens in every frame, a hair at a time: in steps, all shadows would jerk three times a second.
func _turn(h: float) -> void:
	var dir := _sun_at(h)
	var moon := _moon_at(h)
	sky.set_shader_parameter("sun_dir", dir)
	sky.set_shader_parameter("moon_dir", moon)
	var source := Vector3(moon.x, maxf(moon.y, 0.2), moon.z).normalized() if by_moon else Vector3(dir.x, maxf(dir.y, 0.12), dir.z).normalized()
	sun.look_at_from_position(source * 40.0, Vector3.ZERO, Vector3.UP if absf(source.y) < 0.99 else Vector3.RIGHT)

func apply(h: float) -> void:
	var i := 0
	while i < KEYS.size() - 2 and h >= KEYS[i + 1][0]:
		i += 1
	if tints.is_empty():
		for row: Array in KEYS:
			tints.append(row.map(func(v: Variant) -> Variant: return Color(v) if v is String else v))
	var a: Array = tints[i]
	var b: Array = tints[i + 1]
	var k := smoothstep(0.0, 1.0, inverse_lerp(a[0], b[0], h))
	var mix_c := func(n: int) -> Color: return (a[n] as Color).lerp(b[n], k)
	var top: Color = mix_c.call(1)
	var hor: Color = mix_c.call(2)
	var night: float = lerpf(a[6], b[6], k)
	sky.set_shader_parameter("top", top)
	sky.set_shader_parameter("horizon", hor)
	sky.set_shader_parameter("sun_glow", mix_c.call(3))
	sky.set_shader_parameter("night", night)
	by_moon = night > 0.5
	_turn(h)
	sun.light_color = mix_c.call(3)
	# Between sun and moon the light goes out softly and comes back from the other side.
	sun.light_energy = lerpf(a[4], b[4], k) * smoothstep(0.0, 0.22, absf(night - 0.5))
	env.ambient_light_color = top.lerp(hor, 0.55).lightened(0.12)
	env.ambient_light_energy = lerpf(a[5], b[5], k)
	env.fog_light_color = hor
	if gloom > 0.0 or mist > 0.0:
		var grey := Color(0.56, 0.6, 0.64) * (1.0 - night * 0.88)
		sky.set_shader_parameter("horizon", hor.lerp(grey, maxf(gloom, mist) * 0.75))
		sky.set_shader_parameter("top", top.lerp(grey.darkened(0.25), gloom * 0.8))
		sun.light_energy *= 1.0 - 0.72 * gloom
		env.ambient_light_color = env.ambient_light_color.lerp(grey, gloom * 0.6)
		env.fog_light_color = hor.lerp(grey, maxf(gloom, mist) * 0.8)
	sky.set_shader_parameter("gloom", gloom)
	fog = 0.003 + 0.004 * gloom + 0.028 * mist
	if hazy:  # Cool air over warm ground: most just after sunrise, a little at dusk, nearly none at noon.
		var dawn := exp(-pow((h - 6.6) / 1.3, 2.0)) + 0.45 * exp(-pow((h - 18.6) / 1.2, 2.0))
		env.volumetric_fog_density = haze_share * (0.0035 + 0.009 * dawn + 0.003 * night + 0.004 * gloom) * (1.0 - 0.85 * room) * (1.0 - 0.95 * mist)  # Real fog has the colour of its sky; haze on top would make dark shapes of far houses.
		env.volumetric_fog_albedo = Color(0.92, 0.94, 0.97)
	env.ambient_light_color = env.ambient_light_color.lerp(Color("e9dcc8"), room * 0.65)
	if env.adjustment_enabled:  # Outside by day the sun is much stronger than the light of the sky.
		var day := (1.0 - night) * (1.0 - gloom * 0.7)
		sun.light_energy *= 1.0 + 1.05 * day
		env.ambient_light_energy *= 1.0 - 0.30 * day * (1.0 - room)
		env.tonemap_exposure = lerpf(1.15, 0.98, day * (1.0 - room))
		fog *= 1.0 - 0.45 * day * (1.0 - mist)
	env.ambient_light_energy *= (1.0 - 0.32 * room) * (1.0 + (0.45 * night if env.adjustment_enabled else 0.0))
	# A city is never black at night: its lamps shine back from the sky, bluish when it is clear and warm grey and brighter under low clouds.
	var late := smoothstep(0.6, 1.0, night) * (1.0 - room)
	if late > 0.0:
		env.ambient_light_color = env.ambient_light_color.lerp(Color("7d7f92").lerp(Color("8c8478"), gloom), late)
		env.ambient_light_energy = lerpf(env.ambient_light_energy, lerpf(0.58, 0.74, gloom), late)
		sun.light_energy = lerpf(sun.light_energy, 0.38 * (1.0 - 0.70 * gloom), late)
	env.ambient_light_energy += flash * 1.6 * (1.0 - 0.6 * room)
	var lit := smoothstep(0.1, 0.6, night)
	if is_equal_approx(lit, lit_shown):
		return
	lit_shown = lit
	Kit.set_night(lit)
	for l: Node in get_tree().get_nodes_in_group("lantern"):
		(l as OmniLight3D).light_energy = lit * float(l.get_meta("power", 1.6))
