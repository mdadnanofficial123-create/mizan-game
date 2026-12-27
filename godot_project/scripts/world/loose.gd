extends RigidBody3D
## A thing with weight: cones, boxes, balls and floats. People and cars push it, wind and water move it.

const Kit := preload("res://scripts/world/kit.gd")
const Afloat := preload("res://scripts/world/afloat.gd")
const Ground := preload("res://scripts/world/ground.gd")
const Things := preload("res://scripts/world/things.gd")

signal dipped(force: float)

var world: Node3D
var start := Transform3D.IDENTITY
var floats := 0.0  # How many times its weight the water can lift. Less than 1 sinks.
var wet := false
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
	var w: Dictionary = world.water_at(global_position) if global_position.y < 1.0 else {}
	var under := Afloat.carry(self, w, floats, tall, delta) if not w.is_empty() else 0.0
	if under > 0.0 and not wet:
		dipped.emit(mass * maxf(0.5, was.length()))
	wet = under > 0.0 or (wet and not w.is_empty() and global_position.y - tall < float(w["level"]) + 0.2)
	if global_position.y < -8.0 or absf(global_position.x) > 480.0:
		reset()

func reset() -> void:
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_transform = start

## `tight` is the share of its room that water does not fill, see afloat.gd.
static func make(w: Node3D, at: Vector3, shape: Shape3D, kilos: float, tight := 0.0, height := 0.5) -> RigidBody3D:
	var b: RigidBody3D = load("res://scripts/world/loose.gd").new()
	b.world = w
	b.mass = kilos
	b.floats = Afloat.lift(shape, kilos, tight)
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

## A thing from Blender: weight, balance, grip and sound follow from the parts that it is made of.
static func thing(w: Node3D, id: String, middle: Vector3, shape: Shape3D, tight: float, high: float, own := Color.WHITE, size := 1.0, kilos := 0.0) -> RigidBody3D:
	var b := make(w, middle, shape, kilos if kilos > 0.0 else Things.kilos(id, size), tight, high)
	b.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	b.center_of_mass = Things.balance(id, size)
	b.of = Things.of(id)
	b.set_meta("thing", id)
	b.add_child(Things.whole(id, own, size))
	return b

static func cone(w: Node3D, at: Vector3) -> RigidBody3D:
	return thing(w, "cone", at + Vector3(0, 0.33, 0), Things.hull("cone"), 0.67, 0.6)

## A box of boards. The model is pine, `color` tints it.
static func crate(w: Node3D, at: Vector3, size := 0.5, color := Color.WHITE, kilos := 0.0) -> RigidBody3D:
	var shape := BoxShape3D.new()
	shape.size = Vector3.ONE * size
	return thing(w, "crate", at + Vector3(0, size / 2.0 + 0.02, 0), shape, 0.3, size, color, size, kilos)

static func ball(w: Node3D, at: Vector3, r: float, color: Color) -> RigidBody3D:
	var shape := SphereShape3D.new()
	shape.radius = r
	var b := thing(w, "ball", at + Vector3(0, r + 0.02, 0), shape, 1.0, r * 2.0, color, r)
	b.angular_damp = 0.8
	b.linear_damp = 0.25
	return b

static func tyre(w: Node3D, at: Vector3) -> RigidBody3D:
	var shape := CylinderShape3D.new()
	shape.radius = 0.315
	shape.height = 0.212
	var b := thing(w, "tyre", at + Vector3(0, 0.116, 0), shape, 0.1, 0.3)
	b.angular_damp = 0.8
	b.set_meta("name", "the tyre")
	return b

static func barrel(w: Node3D, at: Vector3) -> RigidBody3D:
	var shape := CylinderShape3D.new()
	shape.radius = 0.29
	shape.height = 0.88
	var b := thing(w, "barrel", at + Vector3(0, 0.45, 0), shape, 0.26, 0.88, Color("2f5f7a"))
	b.angular_damp = 0.4
	b.set_meta("name", "the barrel")
	return b
