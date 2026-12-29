extends SkeletonModifier3D
## The last touch on every body, on top of clips and poses:
## changes of pose flow from what was shown before, the head turns to what matters, the body leans
## into its movement, and a hand reaches for the very thing it uses.

const Rig := preload("res://scripts/world/rig.gd")
const Moves := preload("res://scripts/world/moves.gd")
const Kit := preload("res://scripts/world/kit.gd")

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
var limp: Node = null  # The loose body that carries this one, while it falls. See ragdoll.gd.
var solid := {}  # {face, ahead, top, thick}: something that is being climbed. Feet and knees stay out of it.
var _seen: Array[Quaternion] = []  # The pose as it was shown, with everything put right.
var _seen_hips := Vector3.ZERO
var _seen_fresh := false
const LEANS := ["idle", "walk", "stroll", "brisk", "talk", "talk_open", "talk_count", "listen", "wave"]  # On the stick, while there is one.
var stick: MeshInstance3D
var shaft: Node3D  # An umbrella: the right hand holds it where its origin is.
var _holds := 0.0
var _tilt := 0.0
var _lean_on := 0.0
var _clips: AnimationPlayer
var _sides := {}  # Which way elbows and knees point: [direction, frame].
var _kept := {}
var _knees := {}
var _dt := 0.0
var grips := {}  # {".L": point, ".R": point}: hands that hold on to something in the world.
var grips_on := Transform3D()  # What the points belong to, and where the skeleton was with it: so both move as one.
var grips_by := Transform3D()
var grip := 0.0  # How firmly, 0 to 1.
var grip_of := {}  # A share of that for one hand, where the two do not take hold together.
var _rolls := {}
var swings := false  # A leg is led far from where the recording has it, such as over a saddle: the knee is turned along with it.
var shown := {}  # Where the ankles of the player were in the last picture, in the world, with everything put right.
var _held_world := Transform3D()
var _held := 0.0
var _last := {}
# Feet. Whoever moves the body says that it stands or walks, how fast, and (for the player) what it stands on.
var feet_on := false
var tread := Callable()  # (side, ankle in the world) -> where the ankle has to be. For steps, sills and floors that a recording knows nothing of.
var palm := Callable()  # (side, wrist in the world) -> [what the fingers close round, how firmly]. For rungs and rails.
var feet_speed := 0.0
var feet_rays := false
var feet_not: Array[RID] = []
var stairs := false
var edge := false  # There are steps under the feet, also before the gait for stairs has begun.
var _feet := 0.0
var _was_y := 0.0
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
	if _seen_fresh:  # While climbing hands and feet are put right, and that was on the screen too.
		_seen_fresh = false
		from_hips = _seen_hips
		for i in body_bones:
			from[i] = _seen[i]
		_kept.clear()
		_knees.clear()
		blend_time = seconds
		blend_left = seconds
		return
	from_hips = from_hips.lerp(sk.get_bone_pose_position(hips), k)
	for i in body_bones:
		var now := sk.get_bone_pose_rotation(i)
		from[i] = from[i].slerp(now, k) if k < 1.0 else now
	blend_time = seconds
	blend_left = seconds

## The model was put somewhere else just after flow(): what the pose leads over from stays where it was in the world.
func rebase(before: Transform3D) -> void:
	var by := sk.global_transform.affine_inverse() * before
	var hips: int = ix["hips"]
	from_hips = by * from_hips
	from[hips] = by.basis.get_rotation_quaternion() * from[hips]
	_lean_on = 0.0  # The arm on the stick is part of the pose it leads over from. Laid over it again it would swing round with the model.
	turned(by.basis)

## The skeleton was turned under the limbs that are led: they keep pointing where they pointed.
func turned(by: Basis) -> void:
	by = by.orthonormalized()
	for key: String in _rolls:
		_rolls[key][0] = by * (_rolls[key][0] as Basis)
	for key: String in _sides:
		_sides[key][0] = by * (_sides[key][0] as Vector3)

## The next moments lead over from how the loose body lies.
func settle(loose: Node, seconds := 0.55) -> void:
	loose.carry(sk)
	from_hips = sk.get_bone_pose_position(ix["hips"])
	for i in body_bones:
		from[i] = sk.get_bone_pose_rotation(i)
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
	if limp:
		limp.carry(sk)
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
	_dt = delta
	_plant(delta)
	if tread.is_valid():
		var there := sk.get_global_transform_interpolated()
		for side: String in [".L", ".R"]:
			var ankle := there * sk.get_bone_global_pose(ix["foot" + side]).origin
			var goal: Vector3 = tread.call(side, ankle)
			if goal.distance_squared_to(ankle) > 0.000004:
				_leg_to(side, there.affine_inverse() * goal)
			elif _sides.has("knee" + side) and Engine.get_process_frames() - int(_sides["knee" + side][1]) < 3:
				_leg_home(side)
	if palm.is_valid():
		var here_ := sk.get_global_transform_interpolated()
		for side: String in [".L", ".R"]:
			var held: Array = palm.call(side, here_ * sk.get_bone_global_pose(ix["hand" + side]).origin)
			if held[1] > 0.0:
				_hand(side, held[0], held[1])
	if not solid.is_empty():
		for side: String in [".L", ".R"]:
			_clear(side)
	elif not _kept.is_empty():
		_kept.clear()
		_knees.clear()
	if stick:
		_stick(delta)
	if shaft:
		_brolly(delta)
	_look(delta)
	if hand_time >= 0.0:
		_reach(delta)
	if not grips.is_empty():
		_last = grips
	if grips_by != Transform3D():  # A step of the picture lies between two steps of the car.
		_held_world = sk.global_transform * grips_by.affine_inverse()
	_held = move_toward(_held, grip if not grips.is_empty() else 0.0, delta * 9.0)
	if _held > 0.0:
		for side: String in _last:
			_hand(side, _last[side] if grips_by == Transform3D() else _held_world * (grips_on * (_last[side] as Vector3)), _held * float(grip_of.get(side, 1.0)))
	if _held <= 0.0 and grips.is_empty():
		grip_of = {}
	if feet_rays:
		var at_ := sk.get_global_transform_interpolated()
		for side: String in [".L", ".R"]:
			shown[side] = at_ * sk.get_bone_global_pose(ix["foot" + side]).origin
	_seen_fresh = _held > 0.0 or _lean_on > 0.0 or _holds > 0.0 or not solid.is_empty() or tread.is_valid() or palm.is_valid()
	if _seen_fresh:
		_seen.resize(sk.get_bone_count())
		_seen_hips = sk.get_bone_pose_position(ix["hips"])
		for i in body_bones:
			_seen[i] = sk.get_bone_pose_rotation(i)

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
	var dt := clampf(delta, 0.001, 0.025)
	var rose := world.origin.y - _was_y  # A foot that stands does not go up and down with the body.
	_was_y = world.origin.y
	if absf(rose) > 0.1:
		rose = 0.0
	for side: String in [".L", ".R"]:
		var f: Dictionary = _foot[side]
		var toe: int = ix["toes" + side]
		var ball := sk.get_bone_global_pose(toe).origin
		var at := world * ball
		var down := ball.y < (d["rest"][toe] as Transform3D).origin.y + 0.011 * H
		if f.is_empty():
			f.merge({"yaw": 0.0, "turn": 0.0, "spin": 0.0, "off": Vector3.ZERO, "goes": Vector3.ZERO, "back": Vector3.ZERO, "held": false, "spot": at, "step": 0.0, "rise": 0.0, "up": world.basis.y})
		var off: Vector3 = f["off"]
		# Low is not standing: a foot that is faster than the body swings, however near the ground it is.
		var went := at - (f.get("was", at) as Vector3)
		f["was"] = at
		f["fast"] = float(f.get("fast", 0.0)) + dt if edge and went.dot(world.basis.z.normalized()) / dt > 1.2 * feet_speed + 0.6 else 0.0
		# Walking on the flat too: while one gait takes over from another a foot can be low and already on its way forward.
		if not edge and feet_speed > 1.0 and went.dot(world.basis.z.normalized()) / dt > 0.6 * feet_speed + 0.4:
			f["fast"] = float(f.get("quick", 0.0)) + dt
		f["quick"] = f["fast"]
		var swings: bool = f["fast"] > 0.03  # Not at once: where one clip takes over from another it jumps for a moment.
		down = down and not swings
		var points := world.basis * sk.get_bone_global_pose(toe).origin - world.basis * sk.get_bone_global_pose(ix["foot" + side]).origin
		var yaw := atan2(points.x, points.z)
		# A foot that carries does not turn with the body either, as far as the leg allows.
		var turned: float = f["turn"]
		if f["held"]:
			if absf(points.y) < 0.35 * Vector2(points.x, points.z).length() + 0.04 * H:  # One that rolls off its toes says nothing about where it points.
				var twist := angle_difference(yaw, f["yaw"])
				if absf(twist) > 0.8:  # The body has turned further than a leg can: the foot comes along.
					f["held"] = false
				else:
					f["turn"] = twist
		else:
			f["spin"] = float(f["spin"]) - (324.0 * float(f["turn"]) + 36.0 * float(f["spin"])) * dt
			f["turn"] = float(f["turn"]) + float(f["spin"]) * dt
		if f["held"]:
			var set_back: Vector3 = (f["back"] as Vector3) * (1.0 - exp(-delta * 16.0))
			f["spot"] -= set_back
			f["back"] -= set_back
			off = f["spot"] - at
			off.y = 0.0
			if off.length() > 0.5 * H:  # Put somewhere else: nothing holds the foot to where it was.
				off = Vector3.ZERO
			var other: Dictionary = _foot[".R" if side == ".L" else ".L"]
			var still := feet_speed < 0.15
			if not down or off.length() > (0.16 if still else 0.10) * H or (still and off.length() > 0.022 * H and other.get("step", 0.0) <= 0.0 and other.get("held", true)):
				f["held"] = false
				f["step"] = 0.30 if still and down else 0.0
				f["spent"] = down and not still  # Out of reach: it has to be lifted before the ground may hold it again, or it is dragged on and on (29 December 2026).
		else:
			# It lets go softly: what it was put right by goes on for a moment as it went, and comes to nothing without a jerk.
			var stiff := 14.0 if f["step"] > 0.0 else 20.0
			f["step"] = maxf(0.0, f["step"] - delta)
			f["goes"] = (f["goes"] as Vector3) - (off * stiff * stiff + (f["goes"] as Vector3) * 2.0 * stiff) * dt
			off += (f["goes"] as Vector3) * dt
			if not down or feet_speed < 0.15:
				f["spent"] = false
			if down and f["step"] <= 0.0 and not f.get("spent", false):
				f["held"] = true
				f["spot"] = at + off
				f["yaw"] = yaw + f["turn"]
				if stairs and feet_rays:
					f["back"] = _before_riser(f["spot"], world)
		if f["held"]:
			f["goes"] = ((off - (f["off"] as Vector3)) / dt).limit_length(4.0)
			f["spin"] = clampf((float(f["turn"]) - turned) / dt, -8.0, 8.0)
		f["off"] = off
		f["deep"] = maxf(0.0, (d["rest"][toe] as Transform3D).origin.y - ball.y)  # Where two clips meet a foot may come out under the ground.
		if feet_rays:
			var above := at + off
			above.y = world.origin.y + 0.42
			var q := PhysicsRayQueryParameters3D.create(above, above - Vector3(0, 0.84, 0), 1, feet_not)
			var hit := sk.get_world_3d().direct_space_state.intersect_ray(q)
			var want := 0.0
			var up := Vector3.UP
			var clear := -9.0
			if not f["held"] and stairs:  # On its way it keeps clear of the step it leaves and of the one it comes to.
				var by := world.basis.z.normalized() * 0.075 * H
				for k: float in [-1.0, 1.0]:
					q.from = above + by * k
					q.to = q.from - Vector3(0, 0.84, 0)
					var other := sk.get_world_3d().direct_space_state.intersect_ray(q)
					if other:  # Its own lift counts towards that.
						clear = maxf(clear, Kit.tread(other) - world.origin.y - maxf(0.0, ball.y - (d["rest"][toe] as Transform3D).origin.y) + 0.02)
			var pull := Vector3.ZERO
			if hit.is_empty() and feet_speed < 0.5:  # Over an edge: the foot is set where there is something to stand on.
				for k: float in [0.35, 0.7, 1.0]:
					var to := (world.origin - at).slide(Vector3.UP) * k
					q.from = above + to
					q.to = q.from - Vector3(0, 0.84, 0)
					hit = sk.get_world_3d().direct_space_state.intersect_ray(q)
					if hit:
						pull = to + to.normalized() * 0.03 * H
						break
			f["pull"] = (f.get("pull", Vector3.ZERO) as Vector3).lerp(pull, 1.0 - exp(-delta * 12.0))
			if hit and (hit["normal"] as Vector3).y > 0.6:
				want = clampf(maxf(Kit.tread(hit) - world.origin.y, clear), -0.34, 0.34)
				up = hit["normal"]
			var quick := 1.0 - exp(-delta * (30.0 if stairs or up.y < 0.995 else 16.0))
			f["rise"] = lerpf(f["rise"] - rose if want != 0.0 or stairs else f["rise"], want if absf(want) > 0.012 else 0.0, quick)
			if swings and not stairs:  # Beside a step it is lifted clear.
				f["rise"] = maxf(f["rise"], minf(f["rise"] + dt * 0.8, want + 0.02 - maxf(0.0, ball.y - (d["rest"][toe] as Transform3D).origin.y)))
			if not stairs and up.y < 0.995 and not f["held"]:  # Uphill the ground comes faster than the foot is lifted: it never goes in.
				f["rise"] = maxf(f["rise"], want + 0.004 - maxf(0.0, ball.y - (d["rest"][toe] as Transform3D).origin.y))
			f["up"] = (f["up"] as Vector3).lerp(up, quick).normalized()
			least = minf(least, f["rise"])
	if stairs:  # There the recorded legs already reach for the lower step.
		least = lerpf(least, (float(_foot[".L"]["rise"]) + float(_foot[".R"]["rise"])) / 2.0, 0.8)
	_drop = lerpf(_drop, least, 1.0 - exp(-delta * 14.0))
	var big: bool = absf(_drop) > 0.002
	for side: String in [".L", ".R"]:
		big = big or (_foot[side].get("pull", Vector3.ZERO) as Vector3).length() > 0.002 or (_foot[side]["off"] as Vector3).length() > 0.002 or absf(_foot[side]["rise"]) > 0.002 or _foot[side]["step"] > 0.0 or float(_foot[side].get("deep", 0.0)) > 0.004 or absf(_foot[side]["turn"]) > 0.02
	if not big:
		return
	var ankles := {}
	var balls := {}
	for side: String in [".L", ".R"]:
		ankles[side] = sk.get_bone_global_pose(ix["foot" + side])
		balls[side] = sk.get_bone_global_pose(ix["toes" + side]).origin
	if absf(_drop) > 0.002:
		var hips: int = ix["hips"]
		var h := sk.get_bone_global_pose(hips)
		h.origin.y += _drop * _feet
		sk.set_bone_global_pose(hips, h)
	for side: String in [".L", ".R"]:
		var f: Dictionary = _foot[side]
		var foot: Transform3D = ankles[side]
		var off: Vector3 = into.basis * ((f["off"] as Vector3) + (f.get("pull", Vector3.ZERO) as Vector3))
		var lift: float = f["rise"] + sin(PI * clampf(f["step"] / 0.30, 0.0, 1.0)) * 0.030 * H + float(f.get("deep", 0.0))
		var up: Vector3 = (into.basis * (f["up"] as Vector3)).normalized()
		var set_ := Basis(Vector3.UP, float(f["turn"]) * _feet)
		if up.y < 0.999 and up.y > 0.5:
			set_ = Basis(Basis(Quaternion(Vector3.UP, up)).get_rotation_quaternion().slerp(Quaternion.IDENTITY, 1.0 - _feet)) * set_
		var ball: Vector3 = balls[side]  # Turned and tilted about the ball, which stays where it stands.
		var goal := ball + set_ * (foot.origin - ball) + (off + Vector3(0, lift, 0)) * _feet
		var th: int = ix["thigh" + side]
		var sh: int = ix["shin" + side]
		var a := sk.get_bone_global_pose(th)
		var b := sk.get_bone_global_pose(sh)
		var l1 := a.origin.distance_to(b.origin)
		var l2 := b.origin.distance_to(sk.get_bone_global_pose(ix["foot" + side]).origin)
		# A leg never quite locks, or the knee would snap as it bends again.
		var far := goal.distance_to(a.origin)
		var most := (l1 + l2) * 0.997
		var soft := (l1 + l2) * 0.03
		if far > most - soft:
			goal = a.origin + (goal - a.origin) / far * (most - soft * exp(-(far - most + soft) / soft))
		# The knee keeps pointing where it pointed.
		var ways := Rig.reach(a.origin, goal, l1, l2, a.basis.z.normalized() + a.basis.y.normalized() * 0.05)
		a.basis = _aimed(a.basis, ways[0])
		sk.set_bone_global_pose(th, a)
		b = sk.get_bone_global_pose(sh)
		b.basis = _aimed(b.basis, ways[1])
		sk.set_bone_global_pose(sh, b)
		foot.basis = set_ * foot.basis
		foot.origin = sk.get_bone_global_pose(ix["foot" + side]).origin
		sk.set_bone_global_pose(ix["foot" + side], foot)

## How far a foot has to be set back so that its toes do not end up inside the next step.
func _before_riser(spot: Vector3, world: Transform3D) -> Vector3:
	var ahead := world.basis.z.normalized()
	var space := sk.get_world_3d().direct_space_state
	var high := -999.0
	for k: float in [0.0, 0.03, 0.06, 0.09, 0.12]:
		var from_ := Vector3(spot.x, world.origin.y + 0.42, spot.z) + ahead * k
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from_, from_ - Vector3(0, 0.84, 0), 1, feet_not))
		if hit.is_empty():
			break
		if k == 0.0:
			high = Kit.tread(hit)
		elif Kit.tread(hit) > high + 0.05:
			return ahead * (0.12 - k + 0.03)
	return Vector3.ZERO

## The left arm leans on the walking stick, which goes with the other foot. The stick is a thing of its own: where it is
## put away, or where a hand is needed for something else, the arm is free.
func _stick(delta: float) -> void:
	if _clips == null:
		_clips = sk.owner.get_node_or_null("AnimationPlayer") if sk.owner else sk.get_parent().find_child("AnimationPlayer", false, false)
		if _clips == null:
			return
	var on := stick.visible and _clips.is_playing() and String(_clips.current_animation) in LEANS and _held <= 0.0
	_lean_on = move_toward(_lean_on, 1.0 if on else 0.0, delta * 4.0)
	stick.layers = 1 if _lean_on > 0.05 else 0
	if _lean_on <= 0.0:
		return
	var w := smoothstep(0.0, 1.0, _lean_on)
	var H: float = d["H"]
	# Its end stands beside the toes of the right foot, is lifted and set down with it, and stays where it stands while the body goes on.
	var foot := sk.get_bone_global_pose(ix["foot.R"]).origin
	var lift := foot.y - sk.get_bone_global_rest(ix["foot.R"]).origin.y
	var tip := Vector3(0.175 * H, lift * 0.7 if lift > 0.0 else lift, foot.z + 0.08 * H)
	var top := Vector3(0.165 * H, 0.0, lerpf(0.11 * H, tip.z, 0.3))
	top.y = tip.y + sqrt(maxf(0.1, _long * _long - Vector2(top.x - tip.x, top.z - tip.z).length_squared()))
	var arm := {"elbow": Vector3(0.5, -0.4, -1), "hand": Vector3(0.05, -0.9, 0.42), "palm": Vector3(-0.97, -0.12, 0), "curl": 0.9}
	var in_palm := Vector3(0, 0.05, 0.016) * H
	_grasp(".L", top - Rig.facing(arm["hand"], arm["palm"]) * in_palm, arm, w)
	var held := sk.get_bone_global_pose(ix["hand.L"]) * in_palm  # The hand has it, also where the arm does not reach quite that far.
	var turned := Basis(Quaternion((_crook - _end).normalized(), (held - tip).normalized()))
	sk.set_bone_global_pose(_prop, Transform3D(turned, held - turned * _crook))

## The stick was modelled as a part of the hand. It gets a bone of its own, so that it can stand on the ground while the hand moves over it.
var _prop := -1
var _crook := Vector3.ZERO  # Where the hand has it, and its end, as it was modelled.
var _end := Vector3.ZERO
var _long := 0.8

func take_stick(mesh: MeshInstance3D) -> void:
	stick = mesh
	if stick == null:
		return
	var points: PackedVector3Array = stick.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var low := INF
	var high := -INF
	for v in points:
		low = minf(low, v.y)
		high = maxf(high, v.y)
	var mean := func(from: float, to: float) -> Vector3:
		var box := AABB()
		for v in points:
			if v.y >= from and v.y <= to:
				box = AABB(v, Vector3.ZERO) if box == AABB() else box.expand(v)
		return box.get_center()
	_end = mean.call(low, low + 0.02)
	_end.y = low
	_crook = mean.call(high - 0.015, high)
	_long = _crook.distance_to(_end)
	_prop = sk.add_bone("walking_stick")
	sk.set_bone_parent(_prop, ix["root"])
	while d["face"].size() <= _prop:  # Shared by all bodies of this kind: no pose or loose body turns this bone, as with those of the face.
		d["face"].append(true)
		d["parent"].append(ix["root"])
		d["rest"].append(d["rest"][ix["root"]])
		d["local"].append(Transform3D.IDENTITY)
	var own: Skin = stick.skin.duplicate()
	for k in own.get_bind_count():
		if own.get_bind_name(k) == "hand.L" or own.get_bind_bone(k) == ix["hand.L"]:
			own.set_bind_name(k, "walking_stick")
			own.set_bind_bone(k, _prop)
			own.set_bind_pose(k, Transform3D.IDENTITY)
	stick.skin = own

## The umbrella is in the hand, see brolly.gd. The arm brings it up before the body, the other hand pushes the canopy open, and then it
## goes up. The place of the hand belongs to the chest, so it breathes and swings with every step.
func _brolly(delta: float) -> void:
	if not is_instance_valid(shaft) or not shaft.is_visible_in_tree() or shaft.go <= 0.0:
		_holds = 0.0
		return
	_holds = shaft.raised()
	var H: float = d["H"]
	var up_: float = shaft.lifted()
	var chest: int = ix["chest"]
	var moved := sk.get_bone_global_pose(chest) * sk.get_bone_global_rest(chest).affine_inverse()
	var turn := Basis.IDENTITY.slerp(moved.basis.orthonormalized(), 0.6)
	_tilt = lerpf(_tilt, clampf(feet_speed * 0.05, 0.0, 0.3), 1.0 - exp(-delta * 4.0))  # Into the rain that comes from ahead.
	var axis := (turn * Vector3(0.05, 0.50, 0.86).lerp(Vector3(0.13, 1.0, -0.10 + _tilt), up_)).normalized()
	var ahead := turn * Vector3(0.96, 0.05, -0.10).lerp(Vector3(0.15, 0.1, 0.95), up_)
	ahead = (ahead - axis * ahead.dot(axis)).normalized()
	var palm_ := axis.cross(ahead)
	var grip_ := moved * (Vector3(-0.05, 0.615, 0.215).lerp(Vector3(-0.115, 0.69, 0.16), up_) * H)
	_grasp(".R", grip_ - ahead * 0.048 * H - palm_ * 0.014 * H, {"elbow": Vector3(-0.45, -1, -0.25), "hand": ahead, "palm": palm_, "curl": 1.0}, _holds)
	var other: float = shaft.helped()
	if other > 0.0 and stick == null:
		var way := (turn * Vector3(-0.92, 0.25, 0.2))
		way = (way - axis * way.dot(axis)).normalized()
		var inside := way.cross(axis)
		_grasp(".L", grip_ + axis * shaft.other_hand() - way * 0.048 * H - inside * 0.014 * H, {"elbow": Vector3(0.5, -1, -0.2), "hand": way, "palm": inside, "curl": 0.9}, other)

## An arm whose hand closes round something: the wrist comes to `to`, seen from the skeleton.
func _grasp(side: String, to: Vector3, arm: Dictionary, w: float) -> void:
	var up: int = ix["upper_arm" + side]
	var fore: int = ix["forearm" + side]
	var hand: int = ix["hand" + side]
	var a := sk.get_bone_global_pose(up)
	var ways := Rig.reach(a.origin, to, (d["local"][fore] as Transform3D).origin.length(), (d["local"][hand] as Transform3D).origin.length(), arm["elbow"])
	a.basis = Basis(a.basis.get_rotation_quaternion().slerp(_aimed(a.basis, ways[0]).get_rotation_quaternion(), w))
	sk.set_bone_global_pose(up, a)
	var b := sk.get_bone_global_pose(fore)
	b.basis = Basis(b.basis.get_rotation_quaternion().slerp(_aimed(b.basis, ways[1]).get_rotation_quaternion(), w))
	sk.set_bone_global_pose(fore, b)
	var h := sk.get_bone_global_pose(hand)
	h.basis = Basis(h.basis.get_rotation_quaternion().slerp(Rig.facing(arm["hand"], arm["palm"]).get_rotation_quaternion(), w))
	sk.set_bone_global_pose(hand, h)
	var curl: float = arm["curl"]
	for f: Array in [["fingers1", 1.35], ["fingers2", 1.6], ["index1", 1.15], ["index2", 1.36], ["thumb1", 0.3], ["thumb2", 0.54]]:
		var i: int = ix[f[0] + side]
		var round_it := ((d["local"][i] as Transform3D).basis * Basis(Vector3.RIGHT, float(f[1]) * curl)).get_rotation_quaternion()
		sk.set_bone_pose_rotation(i, sk.get_bone_pose_rotation(i).slerp(round_it, w))

## Which way an elbow or a knee points. There are always two ways to bend a limb between two points; this one turns from
## where it pointed to `want` no faster than a body can, and never switches. `now` is where the joint is in the pose.
func _steady(key: String, from_: Vector3, to: Vector3, now: Vector3, want: Vector3) -> Vector3:
	var n := (to - from_).normalized()
	var frame := Engine.get_process_frames()
	var was: Vector3 = now - from_
	if _sides.has(key) and frame - int(_sides[key][1]) < 3:
		was = _sides[key][0]
	was -= n * was.dot(n)
	want -= n * want.dot(n)
	if want.length() < 0.001:
		want = was
	if was.length() < 0.001:
		was = want
	was = was.normalized()
	want = want.normalized()
	var by := was.signed_angle_to(want, n)
	var quick := (6.0 if swings else 14.0) * _dt
	var out := was.rotated(n, clampf(by, -quick, quick)) if n.is_normalized() else want
	_sides[key] = [out, frame]
	return out

## Bends a leg so that its ankle comes to `goal` (seen from the skeleton). `pole`: extra pull on the knee.
func _leg_to(side: String, goal: Vector3, pole := Vector3.ZERO) -> void:
	var foot := sk.get_bone_global_pose(ix["foot" + side])
	var th: int = ix["thigh" + side]
	var sh: int = ix["shin" + side]
	var a := sk.get_bone_global_pose(th)
	var b := sk.get_bone_global_pose(sh)
	var front := a.basis.z.normalized() + a.basis.y.normalized() * 0.05
	if swings and pole == Vector3.ZERO:  # A front that points along the leg says nothing, and the knee would turn over.
		var own := (foot.origin - a.origin).normalized()
		front = Basis(Quaternion(own, (goal - a.origin).normalized())) * (b.origin - a.origin - own * own.dot(b.origin - a.origin) + a.basis.z.normalized() * 0.03)
	var ways := Rig.reach(a.origin, goal, a.origin.distance_to(b.origin), b.origin.distance_to(foot.origin), _steady("knee" + side, a.origin, goal, b.origin, front + pole))
	a.basis = _rolled("thigh" + side, a.basis, ways[0])
	sk.set_bone_global_pose(th, a)
	b = sk.get_bone_global_pose(sh)
	b.basis = _rolled("shin" + side, b.basis, ways[1])
	sk.set_bone_global_pose(sh, b)
	foot.origin = sk.get_bone_global_pose(ix["foot" + side]).origin
	sk.set_bone_global_pose(ix["foot" + side], foot)

## The foot is where the recording has it again, but the knee may still point where the leading had turned it. It goes back to where
## the recording has it as fast as a leg turns, and not from one picture to the next.
func _leg_home(side: String) -> void:
	var a := sk.get_bone_global_pose(ix["thigh" + side]).origin
	var foot := sk.get_bone_global_pose(ix["foot" + side]).origin
	var n := (foot - a).normalized()
	var own := sk.get_bone_global_pose(ix["shin" + side]).origin - a
	own -= n * own.dot(n)
	var rolled := 0.0
	if swings:
		for bone: String in ["thigh" + side, "shin" + side]:
			if _rolls.has(bone):
				rolled = maxf(rolled, sk.get_bone_global_pose(ix[bone]).basis.x.angle_to((_rolls[bone][0] as Basis).x))
	if own.length() < 0.01 or (own.angle_to(_sides["knee" + side][0]) < 0.02 and rolled < 0.02):
		return
	_leg_to(side, foot, own.normalized() * 1000.0)

## Keeps a leg out of the thing that is climbed: a foot goes over it, stands on it or stays before it, never inside.
func _clear(side: String) -> void:
	var world := sk.get_global_transform_interpolated()
	var into := world.affine_inverse()
	var ahead: Vector3 = solid["ahead"]
	var face: Vector3 = solid["face"]
	var top: float = solid["top"]
	var thick: float = solid["thick"]
	var H: float = d["H"]
	var sole := (d["rest"][ix["foot" + side]] as Transform3D).origin.y
	var ankle := world * sk.get_bone_global_pose(ix["foot" + side]).origin
	var toe := world * sk.get_bone_global_pose(ix["toes" + side]).origin
	var by := Vector3.ZERO
	if solid.has("lift"):  # Higher than the recorded step: the feet go up as much more as it takes, all along their way.
		by.y = maxf(0.0, minf(ankle.y - sole, toe.y) - float(solid["ground"])) * (float(solid["lift"]) - 1.0)
	if solid.has("extra"):  # Onto something higher than in the recording: see _step_up in player.gd.
		var extra: float = solid["extra"]
		var up_now: float = solid["up"]
		var h := minf(ankle.y - sole, toe.y) - float(solid["ground"]) - extra * up_now
		by.y = extra * (smoothstep(0.0, float(solid["step"]), h) - up_now)
	var deep_a := (ankle - face).dot(ahead)
	var deep_t := (toe - face).dot(ahead) + 0.045 * H  # The tip of the shoe.
	var first := maxf(deep_a, deep_t) + 0.015
	var last := minf(deep_a, deep_t) - 0.03 * H
	var low := minf(ankle.y - sole, toe.y - 0.012 * H) + by.y
	if first > 0.0 and last < thick and low < top:  # The shortest way out: up, back, or on.
		var up := top - low
		var on := thick - last
		if up <= first and up <= on or (first > 0.34 and on > 0.34):
			by.y += up
		elif first <= on:
			by -= ahead * first
		else:
			by += ahead * on
	if thick < 0.6 and not solid.has("lift"):  # Legs that swing over something thin rise before they get there.
		var near := maxf(0.0, maxf(-first, last - thick))
		var close := 1.0 - smoothstep(0.30, 0.55, top - low)
		by = by.lerp(Vector3(0, maxf(0.0, top + 0.03 - low) * (1.0 - smoothstep(0.02, 0.32, near)), 0), close)
	# Never from one frame to the next.
	var was: Vector3 = _kept.get(side, Vector3.ZERO)
	by = was.lerp(by, 1.0 - exp(-_dt * 30.0))
	_kept[side] = by
	if by.length() > 0.001:
		_leg_to(side, into * (ankle + by))
	# The knee before the wall goes no further than the wall.
	var knee := world * sk.get_bone_global_pose(ix["shin" + side]).origin
	var bent: float = _knees.get(side, 0.0)
	var in_ := (knee - face).dot(ahead) + 0.035 * H
	var held := in_ > -0.02 and knee.y < top + 0.01 and in_ < thick + 0.07 * H
	bent = move_toward(bent, 1.0 if held else 0.0, _dt * (9.0 if held else 4.0))
	_knees[side] = bent
	if bent > 0.0:
		var ankle_at := sk.get_bone_global_pose(ix["foot" + side]).origin
		var out := world.basis.x.normalized() * (1.0 if side == ".L" else -1.0)
		_leg_to(side, ankle_at, into.basis * (out * 0.9 - ahead * 0.5) * bent)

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
	_hand(hand_side, hand_at, smoothstep(0.0, hand_in, hand_time) * (1.0 - smoothstep(0.0, 0.36, out)))

func _hand(side: String, point: Vector3, w: float) -> void:
	var up: int = ix["upper_arm" + side]
	var fore: int = ix["forearm" + side]
	var a := sk.get_bone_global_pose(up)
	var b := sk.get_bone_global_pose(fore)
	var l1: float = (d["local"][fore] as Transform3D).origin.length()
	var l2: float = (d["local"][ix["hand" + side]] as Transform3D).origin.length()
	var goal := sk.global_transform.affine_inverse() * point
	goal -= (goal - a.origin).normalized() * 0.05 * float(d["H"])  # The fingers touch it, not the wrist.
	var m := 1.0 if side == ".L" else -1.0
	# An elbow points down when the arm goes ahead, back when it hangs, and always a little out. That never turns over.
	var own := sk.get_bone_global_pose(ix["hand" + side]).origin
	if swings:  # The hand is on its way there, and not the turning of each bone: far from the recording those took the wrong way round.
		goal = own.lerp(goal, w)
	var n := (goal - a.origin).normalized()
	var want := Vector3(m * 0.55, -n.z, n.y)
	if swings:
		var out := b.origin - a.origin
		want = (out - n * out.dot(n)).normalized().lerp(want, w)
		w = 1.0
	var ways := Rig.reach(a.origin, goal, l1, l2, _steady("elbow" + side, a.origin, goal, b.origin, want))
	a.basis = Basis(a.basis.get_rotation_quaternion().slerp(_rolled("upper_arm" + side, a.basis, ways[0]).get_rotation_quaternion(), w))
	sk.set_bone_global_pose(up, a)
	b.origin = sk.get_bone_global_pose(fore).origin
	b.basis = Basis(b.basis.get_rotation_quaternion().slerp(_rolled("forearm" + side, b.basis, ways[1]).get_rotation_quaternion(), w))
	sk.set_bone_global_pose(fore, b)

## As _aimed, for a limb that is led far from where the recording has it: the shortest way there turns over where the two point nearly
## opposite ways, and sleeve or trouser leg twisted round in one picture. The roll about the bone goes on from the last picture here.
func _rolled(key: String, now: Basis, dir: Vector3) -> Basis:
	var out := _aimed(now, dir)
	if not swings:
		return out
	var frame := Engine.get_process_frames()
	if _rolls.has(key) and frame - int(_rolls[key][1]) < 3:
		var last := _aimed(_rolls[key][0], dir)
		var quick := 6.0 * _dt
		out = Basis(dir.normalized(), clampf(last.z.signed_angle_to(out.z, dir), -quick, quick)) * last
	out = out.orthonormalized()
	_rolls[key] = [out, frame]
	return out

static func _aimed(now: Basis, dir: Vector3) -> Basis:
	return Basis(Quaternion(now.y.normalized(), dir)) * now
