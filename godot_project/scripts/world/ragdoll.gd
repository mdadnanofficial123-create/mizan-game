extends Node3D
## A body that has let go: fifteen solid parts with the weights of a person, held together by joints that go only as far as ours
## do. The physics engine moves them, and the skeleton is laid over them, bone on bone, so that nothing comes apart and no joint
## is ever shown past its end. tumble.gd uses it for every fall. tests/ragdoll.gd measures it.

const Rig := preload("res://scripts/world/rig.gd")
const MOST := 7  # So many at once. Whoever falls after that falls the older, simpler way.
const LIMB := 1 << 20  # Loose bodies meet each other and themselves: an arm does not go through the chest.
# Bone: [the part it hangs from, where it ends, kilograms, thickness as a share of the height]
const PARTS := {
	"hips": ["", "spine", 13.0, 0.075], "chest": ["hips", "neck", 27.0, 0.080], "head": ["chest", "", 5.0, 0.058],
	"upper_arm.L": ["chest", "forearm.L", 2.3, 0.027], "forearm.L": ["upper_arm.L", "hand.L", 1.5, 0.023], "hand.L": ["forearm.L", "", 0.6, 0.018],
	"upper_arm.R": ["chest", "forearm.R", 2.3, 0.027], "forearm.R": ["upper_arm.R", "hand.R", 1.5, 0.023], "hand.R": ["forearm.R", "", 0.6, 0.018],
	"thigh.L": ["hips", "shin.L", 9.0, 0.043], "shin.L": ["thigh.L", "foot.L", 3.7, 0.032], "foot.L": ["shin.L", "toes.L", 1.2, 0.022],
	"thigh.R": ["hips", "shin.R", 9.0, 0.043], "shin.R": ["thigh.R", "foot.R", 3.7, 0.032], "foot.R": ["shin.R", "toes.R", 1.2, 0.022]}
# How far each joint goes, in degrees: [bending least, most, sideways, twist]. Bending is counted the way the joint folds:
# knees to the back, toes down, everything else to the front.
const LIMITS := {"chest": [-25, 55, 25, 30], "head": [-45, 45, 35, 60], "upper_arm": [-45, 150, 75, 50], "forearm": [0, 140, 3, 40],
	"hand": [-25, 25, 55, 8], "thigh": [-18, 110, 35, 30], "shin": [0, 135, 3, 6], "foot": [-18, 42, 14, 10]}
# Parts that touch in any pose.
const CLOSE := [["thigh.L", "thigh.R"], ["chest", "thigh.L"], ["chest", "thigh.R"], ["head", "upper_arm.L"], ["head", "upper_arm.R"],
	["chest", "forearm.L"], ["chest", "forearm.R"], ["hips", "upper_arm.L"], ["hips", "upper_arm.R"]]

## A person who falls is not a sack: the muscles hold on, the legs stay nearly straight, the arms come forward and the chin goes
## down. That fades while they fall. How far each joint wants to fold, in degrees, and how fast it can fold at most, in rad/s.
const BRACE := {"chest": 14.0, "head": 20.0, "upper_arm": 42.0, "forearm": 50.0, "hand": 0.0, "thigh": 20.0, "shin": 16.0, "foot": 12.0}
const FASTEST := {"chest": 4.0, "head": 5.5, "upper_arm": 8.0, "forearm": 9.0, "hand": 9.0, "thigh": 5.0, "shin": 5.0, "foot": 6.0}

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
var frames := {}  # Bone: how its joint lies in the part it hangs from, and in itself, against the upright body.
var _rest := {}  # Bone: how it is turned in the upright body.
var _joints := {}
var _seen := {}  # Bone: how its joint is shown, and how it was in the last picture.
var _last := {}
var _picture := -1
var _wide := {}  # Bone: how much further than its limit it was when the fall began. That goes back within a moment.

## How a joint lies in the upright body: x is the axis it folds around, y runs along the bone.
static func frame(d: Dictionary, bone: String) -> Basis:
	var p: Array = PARTS[bone]
	var r: Vector3 = (d["rest"][d["ix"][bone]] as Transform3D).origin
	var end: Vector3 = (d["rest"][d["ix"][p[1]]] as Transform3D).origin if p[1] != "" else r + Vector3(0, 0.125 * float(d["H"]), 0)
	var a := (end - r).normalized()
	var fold := a.cross(Vector3.BACK * (-1.0 if bone.begins_with("shin") else 1.0))
	if bone.begins_with("foot"):
		fold = Vector3.RIGHT.slide(a)
	fold = fold.normalized()
	return Basis(fold, a, fold.cross(a))

static func _limit(v: Vector3, bone: String, more: float) -> Vector3:
	var most: Array = LIMITS[bone.get_slice(".", 0)]
	var middle_ := deg_to_rad(float(most[0]) + float(most[1])) * 0.5
	v.x = wrapf(v.x, middle_ - PI, middle_ + PI)  # Right round is the same place: the nearer end counts.
	return Vector3(clampf(v.x, deg_to_rad(most[0]) - more, deg_to_rad(most[1]) + more), clampf(v.y, -deg_to_rad(most[3]) - more, deg_to_rad(most[3]) + more),
		clampf(v.z, -deg_to_rad(most[2]) - more, deg_to_rad(most[2]) + more))

## And puts it together again.
static func turn_of(v: Vector3) -> Quaternion:
	var s := Vector2(tan(v.y * 0.5), tan(v.z * 0.5))
	return Quaternion(0.0, s.x, s.y, 1.0).normalized() * Quaternion(Vector3.RIGHT, v.x)

## Takes a turn apart: bending, twist and sideways.
static func parts_of(q: Quaternion) -> Vector3:
	if q.w < 0.0:
		q = -q
	var bend := 2.0 * atan2(q.x, q.w)
	var rest_ := q * Quaternion(Vector3.RIGHT, bend).inverse()
	return Vector3(wrapf(bend, -PI, PI), 2.0 * atan2(rest_.y, rest_.w), 2.0 * atan2(rest_.z, rest_.w))

static func room() -> bool:
	return count < MOST

func setup(skeleton: Skeleton3D, push: Vector3, own: Array[RID]) -> void:
	add_to_group("limp")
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
		b.collision_layer = LIMB
		b.collision_mask = 1 | LIMB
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
		b.global_transform = (world * Transform3D(turned, r.origin + way * 0.5)).orthonormalized()
		offset[bone] = b.global_transform.affine_inverse() * (world * r)
		bodies[bone] = b
		for other in own:
			PhysicsServer3D.body_add_collision_exception(b.get_rid(), other)
	var flat := world.basis.orthonormalized()
	var zero := {"hips": Basis.IDENTITY}
	var place := {"hips": (rest[ix["hips"]] as Transform3D).origin}
	for bone: String in PARTS:
		var up: String = PARTS[bone][0]
		var own_rest: Transform3D = rest[ix[bone]]
		_rest[bone] = own_rest.basis.orthonormalized()
		if up == "":
			continue
		# An elbow or a knee that is bent already goes on folding the way it does now.
		var now := sk.get_bone_global_pose(ix[up]).basis.orthonormalized() * (_rest[up] as Basis).inverse()
		var here := sk.get_bone_global_pose(ix[bone]).basis.orthonormalized() * (_rest[bone] as Basis).inverse()
		var J := frame(d, bone)
		var K := J
		if bone.begins_with("forearm") or bone.begins_with("shin"):
			var c := now.inverse() * here * J.y
			var bent := J.y.angle_to(c)
			var fold := J.y.cross(c).normalized()
			if bent > 0.3 and (bone.begins_with("forearm") or fold.dot(J.x) > 0.75):
				J = Basis(fold, J.y, fold.cross(J.y))
				K = here.inverse() * now * J * Basis(Vector3.RIGHT, bent)
		frames[bone] = [J, K]
		var is_ := parts_of(((now * J).inverse() * here * K).get_rotation_quaternion())
		_wide[bone] = (is_ - _limit(is_, bone, 0.0)).abs()[(is_ - _limit(is_, bone, 0.0)).abs().max_axis_index()]
		# The joint is made while all its parts stand as if nothing were bent.
		var from: Vector3 = (rest[ix[up]] as Transform3D).origin
		place[bone] = (place[up] as Vector3) + (zero[up] as Basis) * (own_rest.origin - from)
		zero[bone] = (zero[up] as Basis) * J * K.inverse()
		(bodies[bone] as RigidBody3D).global_transform = world * Transform3D((zero[bone] as Basis) * own_rest.basis, place[bone]) * (offset[bone] as Transform3D).affine_inverse()
		(bodies[bone] as RigidBody3D).orthonormalize()
		var j := Generic6DOFJoint3D.new()
		add_child(j)
		j.global_transform = Transform3D(flat * (zero[up] as Basis) * J, world * (place[bone] as Vector3))
		_joints[bone] = j
		for axis: String in ["x", "y", "z"]:
			j.set("angular_limit_%s/enabled" % axis, true)
		_ends(bone, _wide[bone])
		j.node_a = j.get_path_to(bodies[up])
		j.node_b = j.get_path_to(bodies[bone])
	for pair: Array in CLOSE:
		(bodies[pair[0]] as RigidBody3D).add_collision_exception_with(bodies[pair[1]])
	for bone: String in PARTS:
		var b: RigidBody3D = bodies[bone]
		b.global_transform = world * sk.get_bone_global_pose(ix[bone]) * (offset[bone] as Transform3D).affine_inverse()
		b.orthonormalize()
		b.reset_physics_interpolation()
		# The blow takes the trunk, the limbs follow. A little turning, so that nobody falls like a plank.
		b.linear_velocity = push * (1.0 if bone in ["hips", "chest", "head"] else 0.82)
		b.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-0.6, 0.6), randf_range(-1, 1)) * minf(2.5, 0.4 + push.length() * 0.22)
		_speeds[bone] = b.linear_velocity
	for i in sk.get_bone_count():
		if not d["face"][i]:
			order.append(i)

## How far a joint may go now. The engine counts turns the other way round, so a knee would fold to the front otherwise.
func _ends(bone: String, more: float) -> void:
	var most: Array = LIMITS[bone.get_slice(".", 0)]
	var low := Vector3(deg_to_rad(most[0]) - more, -deg_to_rad(most[3]) - more, -deg_to_rad(most[2]) - more)
	var high := Vector3(deg_to_rad(most[1]) + more, deg_to_rad(most[3]) + more, deg_to_rad(most[2]) + more)
	var j: Generic6DOFJoint3D = _joints[bone]
	for n in 3:
		j.set("angular_limit_%s/lower_angle" % ["x", "y", "z"][n], -high[n])
		j.set("angular_limit_%s/upper_angle" % ["x", "y", "z"][n], -low[n])

## How a part is turned now against the upright body.
func _turned(bone: String, shown := false) -> Basis:
	var b: RigidBody3D = bodies[bone]
	var at := b.get_global_transform_interpolated().basis if shown else b.global_basis
	return at.orthonormalized() * (offset[bone] as Transform3D).basis.orthonormalized() * (_rest[bone] as Basis).inverse()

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
	var more := 1.0 - smoothstep(0.0, 0.35, age)
	for bone: String in frames:
		var kind := bone.get_slice(".", 0)
		var a: RigidBody3D = bodies[PARTS[bone][0]]
		var b: RigidBody3D = bodies[bone]
		if float(_wide[bone]) > 0.0 and age < 0.5:
			_ends(bone, float(_wide[bone]) * more)
		var turning := b.angular_velocity - a.angular_velocity
		var joint: Basis = _turned(PARTS[bone][0]) * (frames[bone][0] as Basis)
		var is_ := parts_of((joint.inverse() * _turned(bone) * (frames[bone][1] as Basis)).get_rotation_quaternion())
		var want := turning
		if tone > 0.0:
			var pull := _between(is_, Vector3(deg_to_rad(float(BRACE[kind])), 0, 0), joint) * 7.0
			want = turning.lerp(pull, 1.0 - exp(-delta * 26.0 * tone))
		# Flesh and tendons slow every turn, and near the end of its way a joint gets stiff.
		want = want.lerp(Vector3.ZERO, 1.0 - exp(-delta * 5.0)).limit_length(FASTEST[kind])
		var good := _limit(is_, bone, float(_wide[bone]) * more - 0.05)
		if not good.is_equal_approx(is_):
			var back := _between(is_, good, joint)
			var way := back.normalized()
			var speed_ := minf(back.length() * 14.0, 8.0)
			want += way * maxf(0.0, speed_ - want.dot(way))
		var by := want - turning
		var share := a.mass / (a.mass + b.mass)
		b.angular_velocity += by * share
		a.angular_velocity -= by * (1.0 - share)

## The turn that leads from one bend of a joint to another, in the world.
func _between(is_: Vector3, goal: Vector3, joint: Basis) -> Vector3:
	var q := turn_of(goal) * turn_of(is_).inverse()
	if q.w < 0.0:
		q = -q
	var angle := q.get_angle()
	return joint * q.get_axis() * angle if angle > 0.001 else Vector3.ZERO

## Nobody needs to be worked out who lies still for good.
func freeze() -> void:
	frozen = true
	for bone: String in bodies:
		(bodies[bone] as RigidBody3D).freeze = true

## Lays the skeleton over the parts: the hips where they are, everything else by how it is turned, never further than its joint
## goes. The back and the neck bend along their length and not in one place.
func carry(on: Skeleton3D) -> void:
	var world := on.get_global_transform_interpolated()
	var into := world.basis.orthonormalized().inverse()
	var more := 1.0 - smoothstep(0.0, 0.35, age)
	var turned := {}
	if Engine.get_process_frames() != _picture:
		_picture = Engine.get_process_frames()
		_last = _seen.duplicate()
	var most_now := 17.0 * minf(get_process_delta_time(), 0.05)
	for bone: String in PARTS:
		var up: String = PARTS[bone][0]
		if up == "":
			turned[bone] = into * _turned(bone, true)
			continue
		var J: Basis = frames[bone][0]
		var K: Basis = frames[bone][1]
		var q := ((_turned(up, true) * J).inverse() * _turned(bone, true) * K).get_rotation_quaternion()
		var goes := _limit(parts_of(q), bone, float(_wide[bone]) * more)
		if _last.has(bone):  # The hardest blow turns a joint fast, but not from one picture to the next, and always within its range.
			goes = (_last[bone] as Vector3).move_toward(goes, most_now)
		_seen[bone] = goes
		var bend := turn_of(goes)
		turned[bone] = (turned[up] as Basis) * J * Basis(bend) * K.inverse()
	turned["spine"] = (turned["hips"] as Basis).slerp(turned["chest"], 0.5)
	turned["neck"] = (turned["chest"] as Basis).slerp(turned["head"], 0.5)
	for i in order:
		var bone := on.get_bone_name(i)
		if not turned.has(bone):
			continue
		var at := Transform3D((turned[bone] as Basis) * (Rig.info(on)["rest"][i] as Transform3D).basis, Vector3.ZERO)
		if bone == "hips":
			at.origin = world.affine_inverse() * ((bodies["hips"] as Node3D).get_global_transform_interpolated() * (offset["hips"] as Transform3D)).origin
		else:
			at.origin = on.get_bone_global_pose(on.get_bone_parent(i)) * on.get_bone_pose_position(i)
		on.set_bone_global_pose(i, at)

func _exit_tree() -> void:
	if sk:
		count -= 1
		sk = null
