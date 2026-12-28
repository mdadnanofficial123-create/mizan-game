extends RefCounted
## Sitting at a wheel, and the way to the seat and back. For anybody: the player, people in the traffic, whoever is pulled out.
## The places are those of the models (PEOPLE in tools/blender/vehicles.py), in metres in the space of the car.

const Postures := preload("res://scripts/world/postures.gd")
const Look := preload("res://scripts/world/character_look.gd")

## Seat (x, y, z), the middle of the wheel, and how far the back leans.
const AT := {"car": [Vector3(0.353, 0.43, 0.08), Vector3(0.37, 0.90, 0.53), -0.16], "sport": [Vector3(0.343, 0.28, -0.12), Vector3(0.35, 0.77, 0.37), -0.34], "pickup": [Vector3(0.358, 0.66, 0.22), Vector3(0.38, 1.10, 0.65), -0.16],
	"van": [Vector3(0.407, 0.62, 0.72), Vector3(0.42, 1.12, 1.11), -0.16], "truck": [Vector3(0.456, 0.98, 2.02), Vector3(0.42, 1.38, 2.37), -0.16], "bus": [Vector3(0.62, 1.05, 3.65), Vector3(0.62, 1.34, 3.98), -0.16], "tuktuk": [Vector3(0, 0.60, 0.20), Vector3(0, 1.0, 0.53), -0.16]}
const Rig := preload("res://scripts/world/rig.gd")
const HIPS := 0.305
const RIM := {"bus": 0.24}  # How big the wheel is, 0.175 unless said otherwise.
const FLOOR := {"bus": 0.645}  # Where the floor is not just under a low seat.
## Half in: the inner leg is over the sill, the head goes under the roof. For a door on the left; the other side is its mirror.
const HALF := {"hips": Vector3(0, 0.37, 0), "pelvis": Vector3(20, 0, 0), "spine": Vector3(16, 0, 0), "head": Vector3(-12, 0, 0),
	"leg_l": {"to": Vector3(0.05, 0.045, -0.03), "knee": Vector3(0.3, 0, 1)}, "leg_r": {"to": Vector3(-0.20, 0.17, 0.13), "knee": Vector3(-0.3, 0.6, 1)},
	"arm_l": {"up": Vector3(0.5, -0.6, 0.5), "fore": Vector3(0.2, 0.2, 1), "curl": 0.5}, "arm_r": {"up": Vector3(-0.4, -0.4, 0.8), "fore": Vector3(-0.1, 0.1, 1), "curl": 0.5}}
## Pulled out by the arm: bent, off balance, the feet behind.
const HAULED := {"hips": Vector3(0, 0.36, 0), "pelvis": Vector3(30, 0, 0), "spine": Vector3(22, 0, 0), "head": Vector3(-16, 0, 0), "leg_l": {"to": Vector3(0.05, 0.05, -0.04), "knee": Vector3(0.3, 0, 1)}, "leg_r": {"to": Vector3(-0.06, 0.08, -0.17), "knee": Vector3(-0.2, 0, 1)},
	"arm_l": {"up": Vector3(0.4, -0.2, 0.9), "fore": Vector3(0.1, 0.3, 1), "curl": 0.2}, "arm_r": {"up": Vector3(-0.4, -0.1, 0.9), "fore": Vector3(-0.1, 0.4, 1), "curl": 0.2}}

static func has(kind: String) -> bool:
	return AT.has(kind)

## How high an ankle is over the pedals.
static func ankle_on(kind: String) -> float:
	return float(FLOOR[kind]) + 0.09 if FLOOR.has(kind) else (AT[kind][0] as Vector3).y - 0.11

## Where the feet of the model would be for its hips to be on the seat, in the space of the car.
static func root(model: Node3D, kind: String) -> Vector3:
	var seat: Vector3 = AT[kind][0]
	return Vector3(seat.x, seat.y + 0.10 - HIPS * Look.height(model) * model.scale.y, seat.z - 0.10)

## A place in the space of the car for a model, facing `yaw`.
static func stand(model: Node3D, car: Transform3D, at: Vector3, yaw := 0.0) -> void:
	model.global_transform = car.orthonormalized() * Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(model.scale), at)

## Where a hand holds the rim. `turn` is how far the wheel is turned; past a quarter the hands take a new hold.
static func rim(kind: String, left: bool, turn: float) -> Vector3:
	var a := (0.32 if left else PI - 0.32) - clampf(turn, -1.1, 1.1)
	var r: float = RIM.get(kind, 0.175)
	var lean := 0.9 if kind == "bus" else 0.5
	return (AT[kind][1] as Vector3) + Vector3(cos(a) * r, sin(a) * r * cos(lean), sin(a) * r * sin(lean))  # The top of the rim is farther away.

static func pose(model: Node3D, kind: String) -> Dictionary:
	var H := Look.height(model)
	var from := root(model, kind)
	var into := func(p: Vector3) -> Vector3: return (p - from) / model.scale / H
	var lean := rad_to_deg(float(AT[kind][2]))
	var bent := maxf(0.0, -lean - 9.5) * 1.6  # Who lies far back in a low seat comes forward with the shoulders to reach the wheel.
	var foot := (ankle_on(kind) - from.y) / model.scale.y / H
	var p := {"hips": Vector3(0, HIPS, 0), "pelvis": Vector3(lean, 0, 0), "spine": Vector3(bent, 0, 0), "head": Vector3(-lean * 0.8 - bent, 0, 0), "leg_l": {"to": Vector3(0.060, foot, 0.62 / H), "knee": Vector3(0.25, 1, 0.8)}, "leg_r": {"to": Vector3(-0.040, foot, 0.66 / H), "knee": Vector3(-0.10, 1, 0.8)}}
	for left: bool in [true, false]:
		var m := 1.0 if left else -1.0
		p["arm_l" if left else "arm_r"] = {"to": into.call(rim(kind, left, 0.0) + Vector3(0, -0.03, -0.07)), "elbow": Vector3(m * 0.6, -1, -0.2), "hand": Vector3(-0.25 * m, 0.55, 0.8), "palm": Vector3(-0.75 * m, -0.35, 0.3), "curl": 0.8}
	return p

static func sit(model: Node3D, car: Transform3D, kind: String, seconds := 0.0) -> void:
	Postures.take(model, pose(model, kind), seconds)
	if seconds <= 0.0:
		stand(model, car, root(model, kind))

## Once for every step while somebody drives: the body goes along with the car, and the hands with the wheel.
static func hold(model: Node3D, car: Transform3D, kind: String, turn := 0.0) -> void:
	stand(model, car, root(model, kind))
	var alive: Node = model.get_meta("alive")
	alive.grip = 1.0
	alive.grips_on = car
	alive.grips_by = alive.sk.global_transform
	alive.grips = {".L": rim(kind, true, turn), ".R": rim(kind, false, turn)}

static func let_go(model: Node3D) -> void:
	var alive: Node = model.get_meta("alive")
	if not alive.grips.is_empty() and alive.grips_by != Transform3D():  # The hands come away from where they are, not from the middle of the world.
		var held := {}
		for side: String in alive.grips:
			held[side] = alive.grips_on * (alive.grips[side] as Vector3)
		alive._last = held
	alive.grips = {}
	alive.grips_by = Transform3D()

## Leads a model over `seconds` to a place in the space of a car that may roll on meanwhile, into a pose. `by`: the recording that shows how.
static func move(model: Node3D, car: Node3D, to: Vector3, yaw: float, p: Dictionary, seconds: float, by := "") -> Tween:
	Postures.take(model, p, seconds, by)
	var from := car.global_transform.orthonormalized().affine_inverse() * model.global_transform
	var at := from.origin
	var turned := from.basis.get_euler().y
	var t := model.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_trans(Tween.TRANS_SINE)
	t.tween_method(func(k: float) -> void:
		if is_instance_valid(car):
			stand(model, car.global_transform, at.lerp(to, k), lerp_angle(turned, yaw, k)), 0.0, 1.0, seconds)
	return t

## The recorded way in and out ("car_in", "car_out") is one with the seat: the clip holds the whole way from beside the car. This is
## where the model stands, in the space of the car, so that at `t` of the clip its hips are on the seat.
static func clip_root(model: Node3D, kind: String, id: String, t: float) -> Vector3:
	var goal: Vector3 = Rig.solve(Look.skeleton_of(model), pose(model, kind))["hips"]
	return root(model, kind) + (goal - hips_at(model, id, t).origin) * model.scale

## The hips at this moment of a clip, as the model sees them: where, and turned to the side by how much.
static func hips_at(model: Node3D, id: String, t: float) -> Transform3D:
	var sk := Look.skeleton_of(model)
	var a := (model.get_node("AnimationPlayer") as AnimationPlayer).get_animation(id)
	var path := NodePath(str(model.get_path_to(sk)) + ":hips")
	var rest := sk.get_bone_global_rest(sk.find_bone("hips")).basis
	var turned := Basis(a.rotation_track_interpolate(a.find_track(path, Animation.TYPE_ROTATION_3D), t)) * rest.inverse()
	return Transform3D(Basis(Vector3.UP, atan2(turned.z.x, turned.z.z)), a.position_track_interpolate(a.find_track(path, Animation.TYPE_POSITION_3D), t))

static func recorded(model: Node3D, kind: String) -> bool:
	var anim := model.get_node_or_null("AnimationPlayer") as AnimationPlayer
	return AT.has(kind) and anim != null and anim.has_animation("car_in") and anim.has_animation("car_out")

## Plays a clip while the model goes with the car. `parts` are the stretches of it, one after the other: [from, to, pace], in seconds of
## the clip. `at` tells where it stands at each moment, `also` is told the moment after that.
static func act(model: Node3D, car: Node3D, id: String, parts: Array, at: Callable, also := Callable()) -> Tween:
	var sk := Look.skeleton_of(model)
	var alive: Node = model.get_meta("alive")
	var before := sk.global_transform
	Postures.stop(model)
	alive.flow(0.22)
	stand(model, car.global_transform, at.call(parts[0][0]))
	alive.rebase(before)
	model.reset_physics_interpolation()
	var anim := model.get_node("AnimationPlayer") as AnimationPlayer
	anim.speed_scale = 1.0
	anim.play(id, 0.0, parts[0][2])
	anim.seek(parts[0][0], true)
	var t := model.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	for p: Array in parts:
		t.tween_method(func(s: float) -> void:
			if is_instance_valid(car):
				anim.speed_scale = float(p[2]) / float(parts[0][2])
				stand(model, car.global_transform, at.call(s))
				if also.is_valid():
					also.call(s), p[0], p[1], (p[1] - p[0]) / p[2])
	return t

static func half(side: float) -> Dictionary:
	return HALF if side > 0.0 else Postures.mirrored(HALF)
