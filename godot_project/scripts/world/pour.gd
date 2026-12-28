extends Node3D
## Water out of a tap: a thin clear stream that ends where something is held under it, with the splash there. Tap, sink and stall use it.
## Whoever washes says so with `who`; without them it falls to the bottom.

const Kit := preload("res://scripts/world/kit.gd")
const Look := preload("res://scripts/world/character_look.gd")
const HANDS := ["hand.R", "hand.L", "fingers1.R", "fingers1.L"]
const REACH := 0.075  # Metres round the stream in which a hand catches it.

static var _clear: ShaderMaterial
var drop := 0.5
var who: Node3D  # The model whose hands are looked at.
var fall: Node3D
var splash: Node3D
var ends := 1.0  # The part of the way that it falls.
var bones := []
var sk: Skeleton3D

static func clear() -> ShaderMaterial:
	if _clear == null:
		_clear = ShaderMaterial.new()
		_clear.shader = preload("res://assets/shaders/pour.gdshader")
	return _clear

func setup(deep: float) -> void:
	drop = deep
	fall = Node3D.new()
	add_child(fall)
	Kit.limb(fall, Vector3.ZERO, Vector3(-0.012, -drop, 0), 0.0075, 0.0045, clear(), 10)
	splash = Node3D.new()
	splash.position = Vector3(-0.012, -drop, 0)
	add_child(splash)
	splash.add_child(spray(16))

## Fine drops that are thrown up. Small, and drawn out along their way, as the eye sees them.
static func spray(many: int) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = many
	p.lifetime = 0.26
	p.direction = Vector3.UP
	p.spread = 68.0
	p.initial_velocity_min = 0.35
	p.initial_velocity_max = 0.95
	p.scale_amount_min = 0.5
	p.particle_flag_align_y = true
	var ball := SphereMesh.new()
	ball.radius = 0.0028
	ball.height = 0.011
	ball.radial_segments = 6
	ball.rings = 4
	ball.material = clear()
	p.mesh = ball
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var to := 1.0
	if is_instance_valid(who):
		if sk == null or not is_instance_valid(sk) or not who.is_ancestor_of(sk):
			sk = Look.skeleton_of(who)
			bones = HANDS.map(func(b: String) -> int: return sk.find_bone(b)).filter(func(i: int) -> bool: return i >= 0)
		for i: int in bones:
			var at := to_local(sk.global_transform * sk.get_bone_global_pose(i).origin)
			if Vector2(at.x, at.z).length() < REACH / maxf(0.2, global_basis.x.length()) and at.y < -0.01 and at.y > -drop:
				to = minf(to, (-at.y - 0.012) / drop)
	ends = move_toward(ends, clampf(to, 0.05, 1.0), delta * (9.0 if to < ends else 5.0))
	fall.scale.y = ends
	splash.position.y = -drop * ends + 0.006
