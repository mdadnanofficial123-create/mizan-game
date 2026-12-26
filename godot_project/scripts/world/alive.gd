extends SkeletonModifier3D
## The last touch on every body, on top of clips and poses:
## changes of pose flow from what was shown before, the head turns to what matters, the body leans
## into its movement, and a hand reaches for the very thing it uses.

const Rig := preload("res://scripts/world/rig.gd")

var d: Dictionary
var sk: Skeleton3D
var ix: Dictionary
var body_bones: Array[int] = []
var from: Array[Quaternion] = []
var from_hips := Vector3.ZERO
var blend_time := 0.0
var blend_left := 0.0
var look_at: Variant = null  # A point in the world.
var gaze := Vector2.ZERO
var lean_goal := Vector2.ZERO  # Forward and sideways, in radians.
var lean := Vector2.ZERO
var hand_at := Vector3.ZERO
var hand_side := ".R"
var hand_time := -1.0
var hand_in := 0.28
var hand_hold := 0.2

static func of(model: Node3D) -> Node:
	return model.get_meta("alive") if model.has_meta("alive") else null

func setup(skeleton: Skeleton3D) -> void:
	sk = skeleton
	d = Rig.info(sk)
	ix = d["ix"]
	for i in sk.get_bone_count():
		from.append(Quaternion.IDENTITY)
		if not d["face"][i]:
			body_bones.append(i)

## The next `seconds` lead over from the pose of this moment, whatever comes after it.
func flow(seconds := 0.3) -> void:
	var k := _share()
	var hips: int = ix["hips"]
	from_hips = from_hips.lerp(sk.get_bone_pose_position(hips), k)
	for i in body_bones:
		var now := sk.get_bone_pose_rotation(i)
		from[i] = from[i].slerp(now, k) if k < 1.0 else now
	blend_time = seconds
	blend_left = seconds

func _share() -> float:
	return 1.0 if blend_left <= 0.0 else smoothstep(0.0, 1.0, 1.0 - blend_left / blend_time)

## The nearer hand goes to a point in the world and comes back.
func touch(point: Vector3, hold := 0.2, reach_in := 0.28) -> void:
	var here := sk.global_transform.affine_inverse() * point
	hand_side = ".L" if here.x > 0.16 else ".R"
	hand_at = point
	hand_time = 0.0
	hand_in = reach_in
	hand_hold = hold

func _process_modification_with_delta(delta: float) -> void:
	if sk == null:
		return
	if blend_left > 0.0:
		blend_left -= delta
		var k := _share()
		if k < 1.0:
			for i in body_bones:
				sk.set_bone_pose_rotation(i, from[i].slerp(sk.get_bone_pose_rotation(i), k))
			var hips: int = ix["hips"]
			sk.set_bone_pose_position(hips, from_hips.lerp(sk.get_bone_pose_position(hips), k))
	lean = lean.lerp(lean_goal, 1.0 - exp(-delta * 7.0))
	if lean.length_squared() > 0.00003:
		_turn("spine", Basis(Vector3.RIGHT, lean.x) * Basis(Vector3.BACK, lean.y))
	_look(delta)
	if hand_time >= 0.0:
		_reach(delta)

func _turn(bone: String, by: Basis) -> void:
	var i: int = ix[bone]
	var g := sk.get_bone_global_pose(i)
	g.basis = by * g.basis
	sk.set_bone_global_pose(i, g)

func _look(delta: float) -> void:
	var want := Vector2.ZERO
	if look_at != null:
		var head := sk.get_bone_global_pose(ix["head"]).origin
		var to: Vector3 = sk.global_transform.affine_inverse() * (look_at as Vector3) - head
		var side := atan2(to.x, to.z)
		if absf(side) < 1.9 and to.length() > 0.25:
			want = Vector2(clampf(side, -1.05, 1.05), clampf(-atan2(to.y, Vector2(to.x, to.z).length()), -0.4, 0.5))
	gaze = gaze.lerp(want, 1.0 - exp(-delta * 5.5))
	if gaze.length_squared() < 0.0002:
		return
	_turn("neck", Basis(Vector3.UP, gaze.x * 0.4) * Basis(Vector3.RIGHT, gaze.y * 0.4))
	_turn("head", Basis(Vector3.UP, gaze.x * 0.5) * Basis(Vector3.RIGHT, gaze.y * 0.5))

func _reach(delta: float) -> void:
	hand_time += delta
	var out := hand_time - hand_in - hand_hold
	if out > 0.36:
		hand_time = -1.0
		return
	var w := smoothstep(0.0, hand_in, hand_time) * (1.0 - smoothstep(0.0, 0.36, out))
	var up: int = ix["upper_arm" + hand_side]
	var fore: int = ix["forearm" + hand_side]
	var a := sk.get_bone_global_pose(up)
	var b := sk.get_bone_global_pose(fore)
	var l1: float = (d["local"][fore] as Transform3D).origin.length()
	var l2: float = (d["local"][ix["hand" + hand_side]] as Transform3D).origin.length()
	var goal := sk.global_transform.affine_inverse() * hand_at
	goal -= (goal - a.origin).normalized() * 0.05 * float(d["H"])  # The fingers touch it, not the wrist.
	var m := 1.0 if hand_side == ".L" else -1.0
	var ways := Rig.reach(a.origin, goal, l1, l2, Vector3(m * 0.6, -1.0, -0.35))
	a.basis = Basis(a.basis.get_rotation_quaternion().slerp(_aimed(a.basis, ways[0]).get_rotation_quaternion(), w))
	sk.set_bone_global_pose(up, a)
	b.origin = sk.get_bone_global_pose(fore).origin
	b.basis = Basis(b.basis.get_rotation_quaternion().slerp(_aimed(b.basis, ways[1]).get_rotation_quaternion(), w))
	sk.set_bone_global_pose(fore, b)

static func _aimed(now: Basis, dir: Vector3) -> Basis:
	return Basis(Quaternion(now.y.normalized(), dir)) * now
