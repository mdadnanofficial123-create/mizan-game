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
# Feet. Whoever moves the body says that it stands or walks, how fast, and (for the player) what it stands on.
var feet_on := false
var feet_speed := 0.0
var feet_rays := false
var feet_not: Array[RID] = []
var _feet := 0.0
var _drop := 0.0
var _foot := {".L": {}, ".R": {}}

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
	_plant(delta)
	_look(delta)
	if hand_time >= 0.0:
		_reach(delta)

## A foot that is down stays where it is, on whatever is under it. Standing still, a foot that is out of place
## takes a small step of its own, one foot at a time.
func _plant(delta: float) -> void:
	_feet = move_toward(_feet, 1.0 if feet_on else 0.0, delta * 6.0)
	if _feet <= 0.0:
		_foot[".L"].clear()
		_foot[".R"].clear()
		_drop = 0.0
		return
	var H: float = d["H"]
	var world := sk.get_global_transform_interpolated()
	var into := world.affine_inverse()
	var least := 0.0
	for side: String in [".L", ".R"]:
		var f: Dictionary = _foot[side]
		var toe: int = ix["toes" + side]
		var ball := sk.get_bone_global_pose(toe).origin
		var at := world * ball
		var down := ball.y < (d["rest"][toe] as Transform3D).origin.y + 0.011 * H
		if f.is_empty():
			f.merge({"off": Vector3.ZERO, "held": false, "spot": at, "step": 0.0, "rise": 0.0, "up": world.basis.y})
		var off: Vector3 = f["off"]
		if f["held"]:
			off = f["spot"] - at
			off.y = 0.0
			var other: Dictionary = _foot[".R" if side == ".L" else ".L"]
			var still := feet_speed < 0.15
			if not down or off.length() > (0.16 if still else 0.10) * H or (still and off.length() > 0.022 * H and other.get("step", 0.0) <= 0.0 and other.get("held", true)):
				f["held"] = false
				f["step"] = 0.30 if still and down else 0.0
		else:
			if f["step"] > 0.0:
				f["step"] = maxf(0.0, f["step"] - delta)
				off *= exp(-delta * 12.0)
			else:
				off *= exp(-delta * 16.0)
			if down and f["step"] <= 0.0:
				f["held"] = true
				f["spot"] = at + off
		f["off"] = off
		if feet_rays:
			var above := at + off
			above.y = world.origin.y + 0.42
			var q := PhysicsRayQueryParameters3D.create(above, above - Vector3(0, 0.84, 0), 1, feet_not)
			var hit := sk.get_world_3d().direct_space_state.intersect_ray(q)
			var want := 0.0
			var up := Vector3.UP
			if hit and (hit["normal"] as Vector3).y > 0.6:
				want = clampf(hit["position"].y - world.origin.y, -0.34, 0.34)
				up = hit["normal"]
			var quick := 1.0 - exp(-delta * 16.0)
			f["rise"] = lerpf(f["rise"], want if absf(want) > 0.012 else 0.0, quick)
			f["up"] = (f["up"] as Vector3).lerp(up, quick).normalized()
			least = minf(least, f["rise"])
	_drop = lerpf(_drop, least, 1.0 - exp(-delta * 14.0))
	var big: bool = absf(_drop) > 0.002
	for side: String in [".L", ".R"]:
		big = big or (_foot[side]["off"] as Vector3).length() > 0.002 or absf(_foot[side]["rise"]) > 0.002 or _foot[side]["step"] > 0.0
	if not big:
		return
	var ankles := {}
	for side: String in [".L", ".R"]:
		ankles[side] = sk.get_bone_global_pose(ix["foot" + side])
	if absf(_drop) > 0.002:
		var hips: int = ix["hips"]
		var h := sk.get_bone_global_pose(hips)
		h.origin.y += _drop * _feet
		sk.set_bone_global_pose(hips, h)
	for side: String in [".L", ".R"]:
		var f: Dictionary = _foot[side]
		var foot: Transform3D = ankles[side]
		var off: Vector3 = into.basis * (f["off"] as Vector3)
		var lift: float = f["rise"] + sin(PI * clampf(f["step"] / 0.30, 0.0, 1.0)) * 0.030 * H
		var goal := foot.origin + (off + Vector3(0, lift, 0)) * _feet
		var th: int = ix["thigh" + side]
		var sh: int = ix["shin" + side]
		var a := sk.get_bone_global_pose(th)
		var b := sk.get_bone_global_pose(sh)
		var l1 := a.origin.distance_to(b.origin)
		var l2 := b.origin.distance_to(sk.get_bone_global_pose(ix["foot" + side]).origin)
		# The knee keeps pointing where it pointed.
		var ways := Rig.reach(a.origin, goal, l1, l2, a.basis.z.normalized() + a.basis.y.normalized() * 0.05)
		a.basis = _aimed(a.basis, ways[0])
		sk.set_bone_global_pose(th, a)
		b = sk.get_bone_global_pose(sh)
		b.basis = _aimed(b.basis, ways[1])
		sk.set_bone_global_pose(sh, b)
		var up: Vector3 = (into.basis * (f["up"] as Vector3)).normalized()
		if up.y < 0.999 and up.y > 0.5:
			foot.basis = Basis(Basis(Quaternion(Vector3.UP, up)).get_rotation_quaternion().slerp(Quaternion.IDENTITY, 1.0 - _feet)) * foot.basis
		foot.origin = sk.get_bone_global_pose(ix["foot" + side]).origin
		sk.set_bone_global_pose(ix["foot" + side], foot)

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
