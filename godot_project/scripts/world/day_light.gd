extends Node
## Moves the sun, tints the sky and fog, and lights the lanterns from PrayerClock.hour.

# hour, sky top, horizon, sun colour, sun energy, ambient energy, night amount
const KEYS := [
	[0.0, "070d24", "1b2446", "8ea6e0", 0.28, 0.42, 1.0],
	[4.8, "0c1735", "3b3a5e", "8ea6e0", 0.28, 0.45, 0.95],
	[5.7, "2c4374", "d98c6b", "ffb27a", 0.35, 0.55, 0.35],
	[6.6, "4a7fb8", "f0c59a", "ffcf98", 1.0, 0.7, 0.0],
	[9.0, "2f6fb5", "e2cfae", "fff0d6", 1.0, 0.68, 0.0],
	[15.0, "2f6fb5", "e2cfae", "fff0d6", 1.05, 0.68, 0.0],
	[17.3, "3f6da6", "f2bd80", "ffc37d", 0.95, 0.62, 0.0],
	[18.3, "35416f", "ea7f4f", "ff8c4a", 0.55, 0.55, 0.15],
	[19.2, "131b41", "5e3f5f", "8ea6e0", 0.22, 0.45, 0.8],
	[20.2, "070d24", "1b2446", "8ea6e0", 0.28, 0.42, 1.0],
	[24.0, "070d24", "1b2446", "8ea6e0", 0.28, 0.42, 1.0],
]

var sun: DirectionalLight3D
var env: Environment
var sky: ShaderMaterial

func setup(light: DirectionalLight3D, world_env: WorldEnvironment) -> void:
	sun = light
	env = world_env.environment
	sky = ShaderMaterial.new()
	sky.shader = load("res://assets/shaders/desert_sky.gdshader")
	var s := Sky.new()
	s.sky_material = sky
	s.radiance_size = Sky.RADIANCE_SIZE_128
	s.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.sky = s
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_density = 0.0045
	env.fog_sky_affect = 0.0
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.ssao_enabled = true
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	sun.light_angular_distance = 0.6
	apply(PrayerClock.hour)

func _process(_delta: float) -> void:
	if sun:
		apply(PrayerClock.hour)

func apply(h: float) -> void:
	var i := 0
	while i < KEYS.size() - 2 and h >= KEYS[i + 1][0]:
		i += 1
	var a: Array = KEYS[i]
	var b: Array = KEYS[i + 1]
	var k := smoothstep(0.0, 1.0, inverse_lerp(a[0], b[0], h))
	var mix_c := func(n: int) -> Color: return Color(a[n]).lerp(Color(b[n]), k)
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
	var lit := smoothstep(0.1, 0.6, night)
	for l: Node in get_tree().get_nodes_in_group("lantern"):
		(l as OmniLight3D).light_energy = lit * float(l.get_meta("power", 1.6))
