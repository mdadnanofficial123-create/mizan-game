extends RigidBody3D
## A thing with weight: cones, boxes, balls and floats. People and cars push it, wind and water move it.

const Kit := preload("res://scripts/world/kit.gd")
const Ground := preload("res://scripts/world/ground.gd")

var world: Node3D
var start := Transform3D.IDENTITY
var floats := 0.0  # How strongly water lifts it. 0 sinks.
var tall := 0.5
var was := Vector3.ZERO  # How it moved before this step.
var of := "wood":  # Its material in data/materials.json: friction, bounce, sound, how hard it hits.
	set(id):
		of = id
		physics_material_override = Ground.physics(id)

func _physics_process(delta: float) -> void:
	if sleeping:
		return
	was = linear_velocity
	for w: Dictionary in world.waters:
		if (w["rect"] as Rect2).has_point(Vector2(global_position.x, global_position.z)):
			var deep: float = float(w["level"]) + sin(global_position.x * 0.55 - Time.get_ticks_msec() * 0.0011) * 0.05 - global_position.y + tall * 0.3
			if deep > 0.0:
				apply_central_force(Vector3.UP * mass * 9.8 * minf(deep / tall, 1.0) * floats)
				linear_velocity *= 1.0 - minf(1.0, delta * 1.8)
				angular_velocity *= 1.0 - minf(1.0, delta * 1.5)
				var flow: Vector2 = w.get("flow", Vector2.ZERO)
				apply_central_force(Vector3(flow.x, 0, flow.y) * mass)
	if global_position.y < -8.0 or absf(global_position.x) > 480.0:
		reset()

func reset() -> void:
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_transform = start

static func make(w: Node3D, at: Vector3, shape: Shape3D, kilos: float, lift := 0.0, height := 0.5) -> RigidBody3D:
	var b: RigidBody3D = load("res://scripts/world/loose.gd").new()
	b.world = w
	b.mass = kilos
	b.floats = lift
	b.tall = height
	b.position = at
	b.start = Transform3D(Basis.IDENTITY, at)
	b.can_sleep = true
	b.of = "wood"
	b.continuous_cd = true
	var cs := CollisionShape3D.new()
	cs.shape = shape
	b.add_child(cs)
	w.add_child(b)
	_thin.call_deferred(b)
	w.loose.append(b)
	return b

## Small things are not seen from the next street, and one piece of each is enough for its shadow.
static func _thin(b: Variant) -> void:
	if not is_instance_valid(b):
		return
	var first := true
	for m: Node in (b as Node).get_children():
		if m is GeometryInstance3D:
			Kit.fade_far(m, 110.0, 15.0)
			if not first:
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			first = false

static func cone(w: Node3D, at: Vector3) -> RigidBody3D:
	var shape := ConvexPolygonShape3D.new()
	var pts := PackedVector3Array([Vector3(0, 0.3, 0)])
	for i in 8:
		pts.append(Vector3(cos(TAU * i / 8.0) * 0.24, -0.3, sin(TAU * i / 8.0) * 0.24))
	shape.points = pts
	var b := make(w, at + Vector3(0, 0.33, 0), shape, 2.0, 2.0, 0.6)
	b.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	b.center_of_mass = Vector3(0, -0.2, 0)
	b.of = "plastic"
	Kit.put(b, Kit.lathe([Vector2(0.24, -0.3), Vector2(0.24, -0.26), Vector2(0.17, -0.25), Vector2(0.035, 0.3), Vector2(0, 0.3)], 12), Kit.mat(Color("e8762c")))
	Kit.put(b, Kit.lathe([Vector2(0.128, -0.09), Vector2(0.093, 0.05)], 12), Kit.mat(Color("f4f1ea")))
	return b

## A box of boards. Without a weight of its own it weighs what its boards do.
static func crate(w: Node3D, at: Vector3, size := 0.5, color := Color("a9814f"), kilos := 0.0) -> RigidBody3D:
	var shape := BoxShape3D.new()
	shape.size = Vector3.ONE * size
	if kilos == 0.0:
		kilos = 6.0 * size * size * 0.0085 * float(Ground.material("wood")["density"])
	var b := make(w, at + Vector3(0, size / 2.0 + 0.02, 0), shape, kilos, 1.7, size)
	Kit.box(b, Vector3.ONE * size * 0.96, Vector3.ZERO, Kit.mat(color))
	for y: float in [-1.0, 1.0]:
		for s: float in [-1.0, 1.0]:
			Kit.box(b, Vector3(size, size * 0.12, 0.03), Vector3(0, y * size * 0.43, s * size * 0.485), Kit.mat(color.darkened(0.2)))
			Kit.box(b, Vector3(0.03, size * 0.12, size), Vector3(s * size * 0.485, y * size * 0.43, 0), Kit.mat(color.darkened(0.2)))
	return b

static func ball(w: Node3D, at: Vector3, r: float, color: Color) -> RigidBody3D:
	var shape := SphereShape3D.new()
	shape.radius = r
	var b := make(w, at + Vector3(0, r + 0.02, 0), shape, 0.4, 3.5, r * 2.0)
	b.angular_damp = 0.8
	b.of = "rubber"
	b.linear_damp = 0.25
	Kit.blob(b, Vector3.ZERO, Vector3.ONE * r, Kit.mat(color, 0.5), 14)
	Kit.put(b, Kit.lathe([Vector2(r * 1.01, -r * 0.14), Vector2(r * 1.01, r * 0.14)], 14), Kit.mat(Color("f4f1ea"), 0.5))
	return b

static func tyre(w: Node3D, at: Vector3) -> RigidBody3D:
	var shape := CylinderShape3D.new()
	shape.radius = 0.31
	shape.height = 0.2
	var b := make(w, at + Vector3(0, 0.11, 0), shape, 9.0, 0.6, 0.3)
	b.of = "rubber"
	b.angular_damp = 0.8
	b.set_meta("name", "the tyre")
	Kit.put(b, Kit.lathe([Vector2(0.18, -0.07), Vector2(0.21, -0.1), Vector2(0.285, -0.1), Vector2(0.31, -0.07), Vector2(0.31, 0.07), Vector2(0.285, 0.1), Vector2(0.21, 0.1), Vector2(0.18, 0.07), Vector2(0.18, -0.07)], 20), Kit.mat(Color("26282b"), 0.95))
	return b

static func barrel(w: Node3D, at: Vector3) -> RigidBody3D:
	var shape := CylinderShape3D.new()
	shape.radius = 0.29
	shape.height = 0.88
	var b := make(w, at + Vector3(0, 0.45, 0), shape, 18.0, 5.0, 0.88)
	b.of = "steel"
	b.angular_damp = 0.4
	b.set_meta("name", "the barrel")
	var ring := [Vector2(0, -0.42), Vector2(0.27, -0.42), Vector2(0.285, -0.44), Vector2(0.285, -0.42)]
	for y: float in [-0.15, 0.15]:
		ring.append_array([Vector2(0.278, y - 0.03), Vector2(0.292, y), Vector2(0.278, y + 0.03)])
	Kit.put(b, Kit.lathe(ring + [Vector2(0.285, 0.42), Vector2(0.285, 0.44), Vector2(0.27, 0.42), Vector2(0, 0.42)], 20), Kit.mat(Color("2f5f7a"), 0.5))
	return b
