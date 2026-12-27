extends Node3D
## A body that has let go: eleven solid parts with the weights of a person, held together by joints that bend only as
## far as ours do. The physics engine moves them, and the skeleton is laid over them. tumble.gd uses it for every fall.

const Rig := preload("res://scripts/world/rig.gd")
const MOST := 7  # So many at once. Whoever falls after that falls the older, simpler way.
# Bone: [the part it hangs from, where it ends, kilograms, thickness as a share of the height]
const PARTS := {
	"hips": ["", "spine", 13.0, 0.075], "chest": ["hips", "neck", 27.0, 0.080], "head": ["chest", "", 5.0, 0.058],
	"upper_arm.L": ["chest", "forearm.L", 2.3, 0.027], "forearm.L": ["upper_arm.L", "hand.L", 1.9, 0.023],
	"upper_arm.R": ["chest", "forearm.R", 2.3, 0.027], "forearm.R": ["upper_arm.R", "hand.R", 1.9, 0.023],
	"thigh.L": ["hips", "shin.L", 9.0, 0.043], "shin.L": ["thigh.L", "foot.L", 4.6, 0.032],
	"thigh.R": ["hips", "shin.R", 9.0, 0.043], "shin.R": ["thigh.R", "foot.R", 4.6, 0.032]}
# How far each joint goes, in degrees: [bending least, most, sideways, twist]. Bending is counted the way the joint folds.
const LIMITS := {"chest": [-25, 50, 25, 25], "head": [-45, 40, 32, 40], "upper_arm": [-55, 150, 80, 50], "forearm": [-2, 140, 4, 30],
	"thigh": [-20, 110, 38, 25], "shin": [-2, 135, 4, 8]}

## A person who falls is not a sack: the muscles hold on, the legs stay nearly straight, the arms come forward and the chin goes
## down. That fades while they fall. How far each joint wants to fold, in degrees, and how fast it can fold at most, in rad/s.
const BRACE := {"chest": 14.0, "head": 20.0, "upper_arm": 42.0, "forearm": 50.0, "thigh": 20.0, "shin": 16.0}
const FASTEST := {"chest": 5.0, "head": 7.0, "upper_arm": 11.0, "forearm": 12.0, "thigh": 5.5, "shin": 5.0}

static var count := 0

var sk: Skeleton3D
var bodies := {}  # Bone: RigidBody3D
var offset := {}  # Bone: from its body to the bone.
var order: Array[int] = []
var still := 0.0
var frozen := false
var hits: Array = []  # [how hard], since they were last asked for.
var age := 0.0
var _speeds := {}
var _holds := {}  # Bone: how it lies to the part it hangs from when it is braced.

static func room() -> bool:
	return count < MOST

func setup(skeleton: Skeleton3D, push: Vector3, own: Array[RID]) -> void:
	count += 1
	sk = skeleton
	top_level = true
	global_transform = Transform3D.IDENTITY
	var d := Rig.info(sk)
	var ix: Dictionary = d["ix"]
	var H: float = d["H"]
	var world := sk.global_transform
	var rest: Array = d["rest"]
	# The joints learn how far they may go from the upright body. After that every part goes where it is now.
	for bone: String in PARTS:
		var p: Array = PARTS[bone]
		var r: Transform3D = rest[ix[bone]]
		var end: Vector3 = (rest[ix[p[1]]] as Transform3D).origin if p[1] != "" else r.origin + Vector3(0, 0.125 * H, 0)
		var way := end - r.origin
		var b := RigidBody3D.new()
		b.mass = p[2]
		b.collision_layer = 0
		b.collision_mask = 1
		b.linear_damp = 0.05
		b.angular_damp = 2.6
		b.continuous_cd = true
		b.can_sleep = true
		b.contact_monitor = bone in ["hips", "chest", "head"]
		b.max_contacts_reported = 2 if b.contact_monitor else 0
		var stuff := PhysicsMaterial.new()
		stuff.friction = 0.75
		stuff.bounce = 0.04
		b.physics_material_override = stuff
		var cs := CollisionShape3D.new()
		var round := CapsuleShape3D.new()
		round.radius = p[3] * H
		round.height = maxf(way.length() * (1.0 if bone in ["hips", "chest", "head"] else 1.04) + round.radius * 0.6, round.radius * 2.02)
		cs.shape = round
		b.add_child(cs)
		var turned := Basis(Quaternion(Vector3.UP, way.normalized()))
		if bone in ["hips", "chest"]:  # The trunk is wider than deep: a capsule that lies across.
			round.height = (0.20 if bone == "hips" else 0.23) * H
			cs.basis = turned.inverse() * Basis(Vector3.BACK, PI / 2)
		add_child(b)
		b.global_transform = world * Transform3D(turned, r.origin + way * 0.5)
		offset[bone] = b.global_transform.affine_inverse() * (world * r)
		bodies[bone] = b
		for other in own:
			PhysicsServer3D.body_add_collision_exception(b.get_rid(), other)
	for bone: String in PARTS:
		var p: Array = PARTS[bone]
		if p[0] == "":
			continue
		var r: Transform3D = rest[ix[bone]]
		var end: Vector3 = (rest[ix[p[1]]] as Transform3D).origin if p[1] != "" else r.origin + Vector3(0, 0.125 * H, 0)
		var a := (end - r.origin).normalized()
		# The way it folds: knees back, everything else forward.
		var fold := a.cross(Vector3.BACK * (-1.0 if bone.begins_with("shin") else 1.0)).normalized()
		var j := Generic6DOFJoint3D.new()
		add_child(j)
		j.global_transform = world * Transform3D(Basis(fold, a, fold.cross(a)), r.origin)
		var on: Basis = (bodies[p[0]] as RigidBody3D).global_basis.inverse()
		_holds[bone] = (Basis((on * world.basis.orthonormalized() * fold).normalized(), deg_to_rad(float(BRACE[bone.get_slice(".", 0)]))) * on * (bodies[bone] as RigidBody3D).global_basis).get_rotation_quaternion()
		var most: Array = LIMITS[bone.get_slice(".", 0)]
		for axis: String in ["x", "y", "z"]:
			var low: float = [most[0], -most[3], -most[2]][["x", "y", "z"].find(axis)]
			var high: float = [most[1], most[3], most[2]][["x", "y", "z"].find(axis)]
			j.set("angular_limit_%s/enabled" % axis, true)
			j.set("angular_limit_%s/lower_angle" % axis, deg_to_rad(-high if SIGN < 0.0 else low))
			j.set("angular_limit_%s/upper_angle" % axis, deg_to_rad(-low if SIGN < 0.0 else high))
		j.node_a = j.get_path_to(bodies[p[0]])
		j.node_b = j.get_path_to(bodies[bone])
	for bone: String in PARTS:
		var b: RigidBody3D = bodies[bone]
		b.global_transform = world * sk.get_bone_global_pose(ix[bone]) * (offset[bone] as Transform3D).affine_inverse()
		b.reset_physics_interpolation()
		# The blow takes the trunk, the limbs follow. A little turning, so that nobody falls like a plank.
		b.linear_velocity = push * (1.0 if bone in ["hips", "chest", "head"] else 0.82)
		b.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-0.6, 0.6), randf_range(-1, 1)) * minf(2.5, 0.4 + push.length() * 0.22)
		_speeds[bone] = b.linear_velocity
	for i in sk.get_bone_count():
		if not d["face"][i]:
			order.append(i)

const SIGN := 1.0

## Extra push on one part: a blow that lands there.
func strike(bone: String, push: Vector3) -> void:
	var on := bone if bodies.has(bone) else "chest"
	(bodies[on] as RigidBody3D).apply_central_impulse(push * (bodies[on] as RigidBody3D).mass)

func middle() -> Vector3:
	return (bodies["hips"] as Node3D).global_position

func speed() -> float:
	return (bodies["hips"] as RigidBody3D).linear_velocity.length()

## Face down?
func prone() -> bool:
	var c: Transform3D = (bodies["chest"] as Node3D).global_transform * (offset["chest"] as Transform3D)
	return (c.basis * (Rig.info(sk)["rest"][Rig.info(sk)["ix"]["chest"]] as Transform3D).basis.inverse()).z.y < 0.0

## Which way the head points, over the ground.
func along() -> Vector3:
	return ((bodies["chest"] as Node3D).global_position - middle()).slide(Vector3.UP).normalized()

func _physics_process(delta: float) -> void:
	if frozen:
		return
	age += delta
	_muscles(delta)
	var fast := 0.0
	for bone: String in bodies:
		var b: RigidBody3D = bodies[bone]
		var v := b.linear_velocity
		if v.length() > 60.0:
			b.linear_velocity = v.normalized() * 60.0
		if b.angular_velocity.length() > 14.0:
			b.angular_velocity = b.angular_velocity.normalized() * 14.0
		if b.contact_monitor and b.get_contact_count() > 0:
			var lost: float = ((_speeds[bone] as Vector3) - v).length()
			if lost > 1.4:
				hits.append(lost)
		_speeds[bone] = v
		fast = maxf(fast, v.length())
	still = still + delta if fast < 0.35 else 0.0

func _muscles(delta: float) -> void:
	var tone := lerpf(1.0, 0.0, smoothstep(0.25, 1.5, age))
	for bone: String in _holds:
		var a: RigidBody3D = bodies[PARTS[bone][0]]
		var b: RigidBody3D = bodies[bone]
		var turning := b.angular_velocity - a.angular_velocity
		var want := turning
		if tone > 0.0:
			var q := (a.global_basis.get_rotation_quaternion() * (_holds[bone] as Quaternion)) * b.global_basis.get_rotation_quaternion().inverse()
			if q.w < 0.0:
				q = -q
			var angle := q.get_angle()
			var pull := q.get_axis() * angle * 7.0 if angle > 0.01 else Vector3.ZERO
			want = turning.lerp(pull, 1.0 - exp(-delta * 26.0 * tone))
		want = want.lerp(Vector3.ZERO, 1.0 - exp(-delta * 1.5)).limit_length(FASTEST[bone.get_slice(".", 0)])
		var by := want - turning
		var share := a.mass / (a.mass + b.mass)
		b.angular_velocity += by * share
		a.angular_velocity -= by * (1.0 - share)

## Nobody needs to be worked out who lies still for good.
func freeze() -> void:
	frozen = true
	for bone: String in bodies:
		(bodies[bone] as RigidBody3D).freeze = true

## Lays the skeleton over the parts. Bones in between keep their place to the bone they hang from.
func carry(on: Skeleton3D) -> void:
	var into := on.get_global_transform_interpolated().affine_inverse()
	for i in order:
		var bone := on.get_bone_name(i)
		if bodies.has(bone):
			on.set_bone_global_pose(i, into * (bodies[bone] as Node3D).get_global_transform_interpolated() * (offset[bone] as Transform3D))

func _exit_tree() -> void:
	if sk:
		count -= 1
		sk = null
