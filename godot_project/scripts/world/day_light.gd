extends Node
## Moves the sun, tints the sky and fog, and lights the city from PrayerClock.hour.

const Kit := preload("res://scripts/world/kit.gd")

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
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_density = 0.003
	env.fog_sky_affect = 0.0
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.ssao_enabled = true
	sun.add_to_group("sun")
	sun.shadow_enabled = load("res://scripts/options.gd").on("shadows")
	sun.directional_shadow_max_distance = 60.0
	sun.light_angular_distance = 0.6
	apply(PrayerClock.hour)

var fog := 0.003

func _process(_delta: float) -> void:
	# The sun moves in steps too small to see. Rain clouds and lightning count at once.
	var now := Vector4(PrayerClock.hour, gloom, mist, flash)
	if sun and (absf(now.x - shown.x) > 0.004 or absf(now.y - shown.y) + absf(now.z - shown.z) > 0.002 or now.w != shown.w):
		shown = now
		apply(PrayerClock.hour)
	# High up the air is thin, and the city lies clear below, with its shadows.
	var cam := get_viewport().get_camera_3d()
	var high := clampf((cam.global_position.y - 15.0) / 60.0, 0.0, 1.0) if cam else 0.0
	env.fog_density = fog * lerpf(1.0, 0.35, high)
	if sun and absf(sun.directional_shadow_max_distance - lerpf(60.0, 260.0, high)) > 4.0:
		sun.directional_shadow_max_distance = lerpf(60.0, 260.0, high)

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
	var up := (h - 6.0) / 12.4 * PI
	var dir := Vector3(cos(up) * 0.9, sin(up), 0.45).normalized()
	var moon := Vector3(-0.35, 0.36, -0.8).normalized()
	sky.set_shader_parameter("top", top)
	sky.set_shader_parameter("horizon", hor)
	sky.set_shader_parameter("sun_glow", mix_c.call(3))
	sky.set_shader_parameter("sun_dir", dir)
	sky.set_shader_parameter("moon_dir", moon)
	sky.set_shader_parameter("night", night)
	var source := moon if night > 0.5 else Vector3(dir.x, maxf(dir.y, 0.12), dir.z).normalized()
	sun.look_at_from_position(source * 40.0, Vector3.ZERO, Vector3.UP if absf(source.y) < 0.99 else Vector3.RIGHT)
	sun.light_color = mix_c.call(3)
	sun.light_energy = lerpf(a[4], b[4], k)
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
	env.ambient_light_energy += flash * 1.6
	var lit := smoothstep(0.1, 0.6, night)
	if is_equal_approx(lit, lit_shown):
		return
	lit_shown = lit
	Kit.set_night(lit)
	for l: Node in get_tree().get_nodes_in_group("lantern"):
		(l as OmniLight3D).light_energy = lit * float(l.get_meta("power", 1.6))
