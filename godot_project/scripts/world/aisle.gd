extends RefCounted
## Through the front door of a bus: the two leaves turn inwards, up by the step onto the floor, across to the seat of the
## driver, and the same way out again. For anybody who sits at the wheel. The places are those of GATE in
## tools/blender/vehicles.py, in metres in the space of the vehicle; the door is on the right.

const Wheel := preload("res://scripts/world/wheel.gd")
const Strides := preload("res://scripts/world/strides.gd")
const Panels := preload("res://scripts/world/panels.gd")
const Look := preload("res://scripts/world/character_look.gd")

## `door`: the middle of the opening. `step` and `floor`: how high they are. `side`: where one stands beside the seat.
const WAYS := {"bus": {"leaves": ["door_kf", "door_kr"], "door": Vector3(-1.14, 0, 3.89), "step": 0.37, "floor": 0.645, "side": Vector3(0.20, 0.645, 3.90)}}
const HALF := 0.095  # Half the distance between the feet.
const OPENS := 0.55
const SITS := 1.0
const ENTERS := 3.7  # Seconds of the whole way in, and out.
const LEAVES := 4.5

static func has(kind: String) -> bool:
	return WAYS.has(kind)

static func can(model: Node3D, kind: String) -> bool:
	return WAYS.has(kind) and Strides.can(model) and Panels.Car.parts(kind + "_parts").has(WAYS[kind]["leaves"][0])

## Where one stands before the door, on the ground.
static func before(kind: String) -> Vector3:
	return (WAYS[kind]["door"] as Vector3) + Vector3(-0.50, 0, 0)

## Opens or shuts both leaves.
static func swing(made: Node3D, kind: String, open: float, seconds := OPENS) -> Tween:
	var last: Tween
	for id: String in WAYS[kind]["leaves"]:
		if Panels.part(made, id):
			last = Panels.swing(made, id, open, seconds)
	return last

static func is_open(made: Node3D, kind: String) -> bool:
	var leaf := Panels.part(made, WAYS[kind]["leaves"][0])
	return leaf != null and float(leaf.get_meta("open", 0.0)) > 0.9

## From before the door into the seat. `ground`: how high the ground is there.
static func enter(model: Node3D, car: Node3D, made: Node3D, kind: String, ground: float, also := Callable()) -> void:
	var w: Dictionary = WAYS[kind]
	var x: float = w["door"].x
	var z: float = w["door"].z
	var high: float = w["floor"]
	var side: Vector3 = w["side"]
	var from := before(kind)
	var feet := {".L": Vector3(from.x, ground, z - HALF), ".R": Vector3(from.x, ground, z + HALF)}
	_from_here(model, car, Strides.over(feet), PI / 2.0, also)
	_hold(model, made, w["leaves"][1], true)
	var way := Strides.go(model, car, feet, PI / 2.0, [
		[".R", Vector3(x + 0.13, w["step"], z + HALF), PI / 2.0, 0.62],
		[".L", Vector3(x + 0.53, high, z - HALF), PI / 2.0, 0.66],
		[".R", Vector3(x + 0.90, high, z + 0.06), PI * 0.42, 0.52],
		[".L", Vector3(side.x + HALF, high, side.z - 0.02), PI * 0.15, 0.50],
		[".R", Vector3(side.x - HALF, high, side.z), 0.0, 0.42]], also)
	var let := model.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	let.tween_interval(1.15)
	let.tween_callback(func() -> void: _hold(model, made, "", false))
	await way.finished
	if not is_instance_valid(car):
		Strides.let_go(model)
		return
	swing(made, kind, 0.0, 0.7)
	var seat := _seated(model, kind)
	await _shift(model, car, feet, seat, Wheel.root(model, kind), Wheel.pose(model, kind), "sit_down", [".L", ".R"], also)
	Strides.let_go(model)

## From the seat to the ground before the door. Ends in the recorded walk, facing away from the vehicle.
static func leave(model: Node3D, car: Node3D, made: Node3D, kind: String, ground: float, also := Callable()) -> void:
	var w: Dictionary = WAYS[kind]
	var x: float = w["door"].x
	var z: float = w["door"].z
	var high: float = w["floor"]
	var side: Vector3 = w["side"]
	var feet := _seated(model, kind)
	Strides.lead(model, car, feet)
	var stood := {".L": Vector3(side.x + HALF, high, side.z), ".R": Vector3(side.x - HALF, high, side.z)}
	swing(made, kind, 1.0, 0.8)
	await _shift(model, car, feet, stood, Strides.over(stood), Wheel.Postures.pose("stand"), "stand_up", [".R", ".L"], also)
	if not is_instance_valid(car):
		Strides.let_go(model)
		return
	_from_here(model, car, Strides.over(feet), 0.0, also)
	await Strides.go(model, car, feet, 0.0, [
		[".R", Vector3(side.x - 0.24, high, z - 0.12), -PI * 0.22, 0.46],
		[".L", Vector3(x + 0.92, high, z + HALF), -PI * 0.45, 0.48],
		[".R", Vector3(x + 0.50, high, z - HALF), -PI / 2.0, 0.48],
		[".L", Vector3(x + 0.19, w["step"], z + HALF), -PI / 2.0, 0.55],
		[".R", Vector3(x - 0.33, ground, z - HALF), -PI / 2.0, 0.62],
		[".L", Vector3(x - 0.62, ground, z + HALF), -PI / 2.0, 0.50],
		[".R", Vector3(x - 0.62, ground, z - HALF), -PI / 2.0, 0.40]], also).finished
	Strides.let_go(model)

## Where the feet are on the pedals, as places on the floor.
static func _seated(model: Node3D, kind: String) -> Dictionary:
	var p := Wheel.pose(model, kind)
	var H := Look.height(model)
	var root := Wheel.root(model, kind)
	var out := {}
	for s: Array in [[".L", "leg_l"], [".R", "leg_r"]]:
		var at: Vector3 = root + (p[s[1]]["to"] as Vector3) * H * model.scale
		out[s[0]] = Vector3(at.x, WAYS[kind]["floor"], at.z)
	return out

## Sits down or gets up on the spot, as recorded, while one foot after the other goes to its new place.
static func _shift(model: Node3D, car: Node3D, feet: Dictionary, to: Dictionary, root: Vector3, pose: Dictionary, by: String, order: Array, also: Callable) -> void:
	var from := feet.duplicate()
	(model.get_node("AnimationPlayer") as AnimationPlayer).speed_scale = 1.0
	var move := Wheel.move(model, car, root, 0.0, pose, SITS, by)
	feet["lift"] = 0.0
	var steps := model.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	steps.tween_method(func(k: float) -> void:
		for i in 2:
			var s: String = order[i]
			feet[s] = Strides.swung(from[s], to[s], clampf((k - 0.05 - 0.38 * i) / 0.50, 0.0, 1.0))
		if also.is_valid():
			also.call(), 0.0, 1.0, SITS)
	await move.finished
	for s: String in order:
		feet[s] = to[s]

## Stands the model there without a jump: what was seen a moment ago flows into it.
static func _from_here(model: Node3D, car: Node3D, at: Vector3, yaw: float, also := Callable()) -> void:
	var alive: Node = model.get_meta("alive")
	var before_ := Look.skeleton_of(model).global_transform
	Wheel.Postures.stop(model)
	alive.flow(0.22)
	Wheel.stand(model, car.global_transform, at, yaw)
	if also.is_valid():  # Whoever carries the model moves now and not after the reset, or one picture shows it beside itself.
		also.call()
	alive.rebase(before_)
	model.reset_physics_interpolation()

## The left hand on the rail of a leaf.
static func _hold(model: Node3D, made: Node3D, id: String, on: bool) -> void:
	var alive: Node = model.get_meta("alive")
	var leaf := Panels.part(made, id) if on else null
	alive.grip = 1.0 if leaf else 0.0
	alive.grips_by = Transform3D()
	alive.grips = {".L": leaf.to_global(Vector3(0.066, 1.30, 0.21))} if leaf else {}
