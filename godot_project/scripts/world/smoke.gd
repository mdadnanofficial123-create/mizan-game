extends RefCounted
## The look of smoke and fire: moving pictures worked out in Blender (tools/blender/smoke.py), lit by whatever light is near.
## "puff" rolls up once and thins out, "fire" burns on and on, "blast" is one great cloud with embers in it,
## "wisp" is a thin puff close to the ground, such as exhaust.

const LOOK := preload("res://assets/shaders/smoke.gdshader")
const SHEETS := {
	"puff": [preload("res://assets/textures/fx/puff_a.png"), preload("res://assets/textures/fx/puff_b.png")],
	"fire": [preload("res://assets/textures/fx/fire_a.png"), preload("res://assets/textures/fx/fire_b.png")],
	"blast": [preload("res://assets/textures/fx/blast_a.png"), preload("res://assets/textures/fx/blast_b.png")]}

static var _looks := {}
static var _air: NoiseTexture3D

## Uneven air, the same for all smoke. Worked out once, beside the game.
static func air() -> NoiseTexture3D:
	if _air == null:
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = 0.045
		n.fractal_octaves = 4
		_air = NoiseTexture3D.new()
		_air.width = 64
		_air.height = 64
		_air.depth = 64
		_air.seamless = true
		_air.noise = n
	return _air

## Smoke from something that moves: each puff reaches to the next one.
static func trails(p: CPUParticles3D, v: Vector3) -> void:
	p.set_instance_shader_parameter("drag", v * p.lifetime / maxf(1.0, p.amount) * 1.3)

static func look(kind: String) -> ShaderMaterial:
	if not _looks.has(kind):
		var m := ShaderMaterial.new()
		m.shader = LOOK
		var sheet: Array = SHEETS["puff" if kind == "wisp" else kind]
		m.set_shader_parameter("light_a", sheet[0])
		m.set_shader_parameter("light_b", sheet[1])
		m.set_shader_parameter("loop", kind == "fire")
		m.set_shader_parameter("heat", {"fire": 3.2, "blast": 2.6}.get(kind, 0.0))
		m.set_shader_parameter("ember", 1.0 if kind == "blast" else 0.0)
		m.set_shader_parameter("round_edge", {"fire": 0.12, "wisp": 0.06}.get(kind, 0.35))
		m.set_shader_parameter("dense", 0.0 if kind == "wisp" else 1.0)
		m.set_shader_parameter("plume", {"puff": 1.0, "wisp": 1.0}.get(kind, 0.0))
		if kind in ["puff", "wisp"]:
			m.set_shader_parameter("air", air())
		_looks[kind] = m
	return _looks[kind]

## Gives particles their pictures. `size` in metres.
static func dress(p: CPUParticles3D, kind: String, size: float) -> void:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	if kind == "fire":  # Stands on its foot.
		q.center_offset = Vector3(0, size * 0.36, 0)
	q.material = look(kind)
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.anim_speed_min = 1.0
	p.anim_speed_max = 1.0
	if kind == "fire":
		p.anim_offset_max = 1.0
	else:
		p.angle_min = -35.0
		p.angle_max = 35.0
