extends RefCounted
## Out of a car and in again for anybody who is not the player, by the recordings "car_out" and "car_in": the door opens, the feet go over
## the sill, and the door is pushed shut. For a door on the left, in vehicles that Wheel knows. See rides.gd for the player's own way.

const Wheel := preload("res://scripts/world/wheel.gd")
const Panels := preload("res://scripts/world/panels.gd")
const ClimbIn := preload("res://scripts/world/climb_in.gd")
const Rides := preload("res://scripts/rides.gd")

## Where somebody stands who has got out, or [] when this car or this body cannot do it, or something is in the way there.
static func place(n: Node3D, car: Node3D, kind: String) -> Array:
	var id := Panels.drivers_door(kind)
	if id == "" or ClimbIn.STEPS.has(kind) or not Wheel.recorded(n.model, kind) or not Panels.split(car, kind) or Panels.part(car, id) == null:
		return []
	var on := car.global_transform.orthonormalized()
	var spot: Vector3 = on * ((Wheel.clip_root(n.model, kind, "car_out", Rides.OUT) + Wheel.hips_at(n.model, "car_out", Rides.OUT_DONE).origin * n.model.scale) * Vector3(1, 0, 1))
	var ball := SphereShape3D.new()
	ball.radius = 0.24
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.transform.origin = spot + Vector3(0, 0.9, 0)
	q.exclude = [n.body.get_rid()]
	return [spot] if car.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty() else []

## They sit in the car already or are set into it, and get out. Call `place` first.
static func out(n: Node3D, car: Node3D, kind: String, wide: float, spot: Vector3, noise: Callable, seated := Callable()) -> void:
	var id := Panels.drivers_door(kind)
	var seat := Wheel.clip_root(n.model, kind, "car_out", Rides.OUT)
	n.global_position = spot
	n.reset_physics_interpolation()
	Wheel.sit(n.model, car.global_transform, kind)
	n.model.reset_physics_interpolation()
	for i in 3:  # Until the body has really taken the seat, the one who sat there before is still shown.
		await n.get_tree().physics_frame
	if seated.is_valid():
		seated.call()
	if not is_instance_valid(car) or not Panels.split(car, kind):
		return
	var leaf := Panels.part(car, id)
	Panels.solid(car, id, true)
	var now := [Rides.OUT]
	var shut := [false]
	n.alive.tread = _tread(n, car, kind, wide, seat.x + 0.70, now)
	noise.call("car_door_open")
	var at := func(s: float) -> Vector3: return Vector3(seat.x, lerpf(seat.y, 0.0, smoothstep(1.0, 1.75, s)), seat.z)
	var led := func(s: float) -> void:
		now[0] = s
		if not is_instance_valid(leaf):
			return
		leaf.transform = Panels.pose(car, id, smoothstep(0.72, 1.35, s) * (1.0 - smoothstep(3.45, 4.0, s)))
		if s > 3.95 and not shut[0]:
			shut[0] = true
			noise.call("car_door_close")
		_hold(n, leaf, Rides.PULL if s < 2.0 else Rides.HANDLE, s < 1.3 or s > 3.4 and s < 3.98)
	await Wheel.act(n.model, car, "car_out", ClimbIn.parts(kind, Rides.OUT, Rides.OUT_DONE, 1.3, 2.6, Rides.PACE), at, led).finished
	_let_go(n, car, id)
	stand(n, spot, car.global_rotation.y + Wheel.hips_at(n.model, "car_out", Rides.OUT_DONE).basis.get_euler().y)

## Where to stand before getting in, so that the recording begins without a hop: [place, turned to].
static func before(n: Node3D, car: Node3D, kind: String) -> Array:
	var h := Wheel.hips_at(n.model, "car_in", Rides.IN)
	var spot: Vector3 = car.global_transform.orthonormalized() * ((Wheel.clip_root(n.model, kind, "car_in", Rides.IN_SAT) + h.origin * n.model.scale - Vector3(Rides.CLOSER, 0, 0)) * Vector3(1, 0, 1))
	return [spot, car.global_rotation.y + h.basis.get_euler().y]

## In again. At the end the body sits at the wheel.
static func into(n: Node3D, car: Node3D, kind: String, wide: float, noise: Callable) -> void:
	if not Panels.split(car, kind):
		return
	var id := Panels.drivers_door(kind)
	var seat := Wheel.clip_root(n.model, kind, "car_in", Rides.IN_SAT)
	var leaf := Panels.part(car, id)
	var now := [Rides.IN]
	var open := [false]
	n.alive.tread = _tread(n, car, kind, wide, seat.x + 0.64, now)
	var at := func(s: float) -> Vector3: return Vector3(seat.x - Rides.CLOSER * (1.0 - smoothstep(1.7, 2.5, s)), lerpf(0.0, seat.y, smoothstep(2.65, Rides.IN_SAT, s)), seat.z)
	var led := func(s: float) -> void:
		now[0] = s
		if not is_instance_valid(leaf):
			return
		if s > 1.0 and not open[0]:
			open[0] = true
			noise.call("car_door_open")
			Panels.solid(car, id, true)
		leaf.transform = Panels.pose(car, id, smoothstep(1.02, 1.75, s))
		_hold(n, leaf, Rides.HANDLE, s > 0.72 and s < 1.72)
	await Wheel.act(n.model, car, "car_in", ClimbIn.parts(kind, Rides.IN, Rides.IN_SAT, 1.76, 2.75, Rides.PACE), at, led).finished
	if is_instance_valid(car):
		var last := Wheel.root(n.model, kind)
		Wheel.Postures.take(n.model, Wheel.pose(n.model, kind), 0.55)
		var t := n.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		t.tween_method(func(k: float) -> void:
			if not is_instance_valid(car):
				return
			Wheel.stand(n.model, car.global_transform, seat.lerp(last, smoothstep(0.0, 1.0, k * 1.24)))
			if is_instance_valid(leaf):
				leaf.transform = Panels.pose(car, id, 1.0 - smoothstep(0.25, 1.0, k))
				_hold(n, leaf, Rides.PULL, k > 0.08 and k < 0.82), 0.0, 1.0, 0.55)
		await t.finished
		noise.call("car_door_close")
	_let_go(n, car, id)

## On their own feet again, where the recording has led them.
static func stand(n: Node3D, spot: Vector3, turn: float) -> void:
	var sk: Skeleton3D = n.alive.sk
	var was := sk.global_transform
	n.global_position = spot
	n.rotation.y = turn
	n.model.transform = Transform3D(Basis.from_scale(n.model.scale), Vector3.ZERO)
	n.anim.speed_scale = 1.0
	n.alive.flow(0.25)
	n.alive.rebase(was)
	n.anim.play("idle", 0.0)
	n.reset_physics_interpolation()

static func _tread(n: Node3D, car: Node3D, kind: String, wide: float, planted: float, _now: Array) -> Callable:
	n.alive.feet_on = false
	return func(side: String, ankle: Vector3) -> Vector3:
		if not is_instance_valid(car):
			return ankle
		var on := car.global_transform.orthonormalized()
		return on * ClimbIn.ankle(kind, wide, planted, side, on.affine_inverse() * ankle)

static func _hold(n: Node3D, leaf: Node3D, place_: Vector3, on: bool) -> void:
	n.alive.grip = 1.0 if on else 0.0
	n.alive.grips = {".L": leaf.to_global(place_)} if on else {}

static func _let_go(n: Node3D, car: Node3D, id: String) -> void:
	n.alive.tread = Callable()
	n.alive.grip = 0.0
	n.alive.grips = {}
	if is_instance_valid(car) and Panels.part(car, id):
		Panels.part(car, id).transform = Panels.pose(car, id, 0.0)
		Panels.part(car, id).set_meta("open", 0.0)
		Panels.solid(car, id, false)
		Panels.join(car)
