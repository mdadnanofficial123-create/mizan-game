extends CharacterBody3D
## A vehicle the player drives: car, van, pickup or motorbike. It has weight and grip, slides on wet roads
## and mud, wears out, burns fuel, and brakes by itself for anyone in the way.

const Car := preload("res://scripts/world/car.gd")
const Roads := preload("res://scripts/world/roads.gd")
const Kit := preload("res://scripts/world/kit.gd")
const Player := preload("res://scripts/player.gd")

signal ran_red
signal crashed(force: float)
signal ran_dry
signal sliding
signal dressed
signal splashed

var spec := {"model": "car", "top": 16.0, "push": 5.0, "grip": 1.0, "brake": 12.0, "tank": 40.0, "thirst": 1.0, "half": 2.1, "wide": 0.86, "steer": 1.0}
var state := {}  # Fuel, wear and paint. Empty for the family car of the story, which needs no care.
var driving := false:
	set(yes):
		driving = yes
		if is_instance_valid(seated):
			seated.visible = yes and not open_air()
		if is_instance_valid(beam):
			beam.visible = yes
var water := Callable()  # What water lies at a place.
var flood := 0.0  # How much of it has run in, from 0 to 1. Then it goes down.
var surface := 0.0  # Height of that water.
var look := 0.0
var speed := 0.0  # Along the vehicle. `slip` is the speed sideways.
var slip := 0.0
var people := Callable()  # Everyone in the street, as [position, radius].
var traffic: Node3D
var road_grip := Callable()  # From the weather, 1 on a dry road.
var junction: Variant = null
var braking := false
var off_road := false
var shape: CollisionShape3D
var hull: Node3D
var beam: MeshInstance3D
var seated: MeshInstance3D  # Who is seen at the wheel, in vehicles that are closed.
var last_speed := 0.0
var fall := 0.0
var skid_wait := 0.0
var hit_at := Vector3.ZERO  # Where it was hit last, and by what.
var hit_on: Node

func _init() -> void:
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	hull = Node3D.new()
	add_child(hull)
	shape = CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	add_child(shape)
	dress(Color("4f7a8c"))

## The driver is seen: nothing closes them in.
func open_air() -> bool:
	return bool(spec.get("open", spec["model"] == "motorbike"))

## Two wheels fall over.
func two_wheels() -> bool:
	return spec["model"] in ["motorbike", "scooter"]

func dress(color: Color) -> void:
	for c in hull.get_children():
		hull.remove_child(c)
		c.queue_free()
	var made := Car.build(spec["model"], color, true)
	beam = made.get_node_or_null("beam")
	beam.visible = driving
	seated = made.get_node_or_null("driver")
	if seated:
		seated.visible = driving and not open_air()
	hull.add_child(made)
	var box := BoxShape3D.new()
	# It stands a little over the ground, so that kerbs do not stop it.
	var tall: float = maxf(1.25, Car.SIZE[spec["model"]].y) - 0.3
	box.size = Vector3(spec["wide"] * 2.0, tall, spec["half"] * 2.0)
	shape.shape = box
	shape.position.y = 0.3 + tall / 2.0
	dressed.emit()

func show_car(on: bool) -> void:
	visible = on
	shape.set_deferred("disabled", not on)

func ups(id: String) -> int:
	return int(state.get("ups", {}).get(id, 0))

func wear(id: String) -> float:
	return float(state.get(id, 100.0)) / 100.0

func _surface() -> float:
	var x := INF
	off_road = true
	for k: float in Roads.COLUMNS:
		x = minf(x, absf(global_position.x - k))
	for k: float in Roads.ROWS:
		x = minf(x, absf(global_position.z - k))
	off_road = x > 7.0
	return x

func grip() -> float:
	var g: float = spec["grip"] * (0.7 + 0.3 * wear("tyres")) * (1.0 + 0.08 * ups("tyres"))
	var wet: float = road_grip.call() if road_grip.is_valid() else 1.0
	return g * wet * ((0.62 if wet < 0.85 else 0.82) if off_road and global_position.z > 144.0 else 1.0)

func _physics_process(delta: float) -> void:
	if flood > 0.0:
		_sink(delta)
		return
	if not driving:
		speed = 0.0
		slip = 0.0
		look -= delta
		if look <= 0.0:  # A parked one may have been left or pushed in.
			look = 1.5
			if visible and _afloat():
				flood = 1.0
		return
	if _afloat():
		flood = 0.01
		splashed.emit()
		return
	_surface()
	var g := grip()
	var top: float = spec["top"] * (0.65 + 0.35 * wear("engine")) * (1.0 + 0.07 * ups("engine")) * (0.6 if off_road and global_position.z > 144.0 and g < 0.6 else 1.0)
	var push: float = spec["push"] * (1.0 + 0.15 * ups("engine"))
	var dry: bool = state.has("fuel") and float(state["fuel"]) <= 0.0
	var pedal := Input.get_action_strength("move_forward") - Input.get_action_strength("move_back")
	var hand_brake := Input.is_action_pressed("jump")
	var stop: float = spec["brake"] * minf(g, 1.0) * (0.6 + 0.4 * wear("brakes")) * (1.0 + 0.12 * ups("brakes"))
	if hand_brake:
		speed = move_toward(speed, 0.0, delta * stop * 0.8)
	elif pedal > 0.0:
		if speed < 0.0:
			speed = move_toward(speed, 0.0, delta * stop)
		elif not dry:
			speed = move_toward(speed, top, delta * push * maxf(0.25, 1.15 - speed / top) * minf(g * 1.1, 1.0))
		else:
			speed = move_toward(speed, 0.0, delta * 2.4)
	elif pedal < 0.0:
		speed = move_toward(speed, 0.0 if speed > 0.0 or dry else -4.0, delta * (stop if speed > 0.0 else 3.0))
	else:
		speed = move_toward(speed, 0.0, delta * (1.6 if not dry else 2.4))
	if state.has("fuel") and not dry:
		state["fuel"] = maxf(0.0, float(state["fuel"]) - delta * (0.004 + absf(speed) * 0.0022 * (1.3 if pedal > 0.0 else 0.6)) * float(spec["thirst"]))
		if float(state["fuel"]) <= 0.0:
			ran_dry.emit()
	_mind_people()
	var steer := Input.get_action_strength("move_left") - Input.get_action_strength("move_right")
	var turn: float = steer * clampf(speed / 5.0, -1.0, 1.0) * lerpf(1.5, 0.7, clampf(absf(speed) / 18.0, 0.0, 1.0)) * float(spec["steer"]) * (1.25 if hand_brake else 1.0)
	# The wheels hold only so much. What they cannot hold becomes a slide.
	var hold := 11.0 * g * (0.4 if hand_brake else 1.0)
	var wanted := absf(turn * speed)
	if wanted > hold and wanted > 0.1:
		slip += turn * speed * delta * (1.0 - hold / wanted) * 1.6
		turn *= lerpf(1.0, hold / wanted, 0.55)
	rotation.y += turn * delta
	slip = move_toward(slip, 0.0, delta * hold * 0.9)
	skid_wait -= delta
	if absf(slip) > 1.6 and skid_wait <= 0.0:
		skid_wait = 0.6
		sliding.emit()
		if not state.is_empty():
			state["tyres"] = maxf(0.0, float(state["tyres"]) - 0.12)
	var flat := Basis(Vector3.UP, rotation.y)
	velocity = flat * Vector3(-slip, 0, speed)
	var before := global_position
	move_and_slide()
	Player.shove_things(self, 2.0 + absf(speed))
	_ground(delta)
	var moved := global_position - before
	moved.y = 0.0
	var real := moved.dot(flat.z) / delta
	if absf(real) < absf(speed) * 0.6:
		var force := absf(speed) - absf(real)
		if force > 3.0:
			hit_at = global_position + basis.z * float(spec["half"]) * signf(speed) + Vector3(0, 0.7, 0)
			if get_slide_collision_count() > 0:
				hit_at = get_slide_collision(0).get_position()
				hit_at.y = maxf(hit_at.y, global_position.y + 0.55)
				hit_on = get_slide_collision(0).get_collider()
			crashed.emit(force)
			if not state.is_empty():
				state["dents"] = minf(100.0, float(state["dents"]) + force * 1.4)
				state["engine"] = maxf(10.0, float(state["engine"]) - force * 0.4)
		speed = real if force < 6.0 else -real * 0.2
	if not state.is_empty():
		var far := moved.length()
		state["km"] = float(state["km"]) + far / 100.0
		state["tyres"] = maxf(0.0, float(state["tyres"]) - far * 0.0012)
		state["brakes"] = maxf(0.0, float(state["brakes"]) - (far * 0.004 if hand_brake or pedal < 0.0 else 0.0))
		state["engine"] = maxf(10.0, float(state["engine"]) - far * 0.0006)
		state["dirt"] = minf(100.0, float(state["dirt"]) + far * (0.05 if off_road else 0.004) * (2.0 if g < 0.8 else 1.0))
	_sway(delta, turn, (speed - last_speed) / delta)
	last_speed = speed
	_mind_lights()

## Deep water below both ends, and nothing in between such as a bridge.
func _afloat() -> bool:
	if not water.is_valid():
		return false
	var w: Dictionary = water.call(global_position)
	if w.is_empty() or float(w["level"]) - float(w["bed"]) < 0.8 or global_position.y > float(w["level"]) + 0.9:
		return false
	surface = w["level"]
	var ahead := basis.z * float(spec["half"]) * 0.8
	for p: Vector3 in [global_position + ahead, global_position - ahead]:
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.2, 0), p - Vector3(0, 9.0, 0), 1, [get_rid()])
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty() and float(hit["position"].y) > surface - 0.7:
			return false
	return true

## It drifts and fills, the engine dies, the nose goes under, and then it lies on the bottom.
func _sink(delta: float) -> void:
	var w: Dictionary = water.call(global_position)
	if w.is_empty() or global_position.y > float(w["level"]) + 1.2:  # Somebody pulled it out.
		flood = 0.0
		hull.rotation = Vector3.ZERO
		hull.position = Vector3.ZERO
		return
	surface = w["level"]
	var bed := float(w["bed"]) + 0.05
	if flood >= 1.0 and global_position.y <= bed + 0.02:
		speed = 0.0
		hull.rotation.x = lerpf(hull.rotation.x, 0.06, minf(1.0, delta * 2.0))
		hull.rotation.z = lerpf(hull.rotation.z, 0.10, minf(1.0, delta * 2.0))
		return
	var was := flood
	flood = minf(1.0, flood + delta / (1.6 if open_air() else 5.0))
	if was < 0.35 and flood >= 0.35 and not state.is_empty():
		state["engine"] = minf(float(state["engine"]), 26.0)
	var pedal := (Input.get_action_strength("move_forward") - Input.get_action_strength("move_back")) if driving and flood < 0.35 else 0.0
	speed = move_toward(speed, pedal * 1.6, delta * (2.0 + absf(speed) * 1.6))
	slip = move_toward(slip, 0.0, delta * 3.0)
	var flow: Vector2 = w.get("flow", Vector2.ZERO)
	var flat := Basis(Vector3.UP, rotation.y)
	velocity = flat * Vector3(-slip, 0, speed) + Vector3(flow.x, 0, flow.y) * 2.0
	var y := global_position.y
	move_and_slide()
	global_position.y = y
	if flood < 1.0:
		# The water stands at the bonnet first and at the windows at the end.
		var rest := surface - 0.55 - flood * flood * 0.75 + sin(Time.get_ticks_msec() * 0.0021) * 0.05 * (1.0 - flood)
		fall = move_toward(fall, 0.0, delta * 9.0)
		global_position.y = maxf(bed, lerpf(y - fall * delta, rest, minf(1.0, delta * 3.2)))
	else:
		global_position.y = maxf(bed, y - 0.75 * delta)
	hull.rotation.x = lerpf(hull.rotation.x, 0.30 * flood if global_position.y > bed + 0.5 else 0.06, minf(1.0, delta * 1.5))
	hull.rotation.z = lerpf(hull.rotation.z, sin(Time.get_ticks_msec() * 0.0013) * 0.05, minf(1.0, delta * 1.5))
	last_speed = speed

## Follows the ground, so that hills can be driven.
func _ground(delta: float) -> void:
	var ahead := basis.z * float(spec["half"]) * 0.7
	var space := get_world_3d().direct_space_state
	var ys := []
	for p: Vector3 in [global_position + ahead, global_position - ahead]:
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.2, 0), p - Vector3(0, 2.5, 0), 1, [get_rid()])
		var hit := space.intersect_ray(q)
		ys.append(float(hit["position"].y) if not hit.is_empty() and hit["normal"].y > 0.5 else (global_position.y - 0.02 if hit.is_empty() else global_position.y - 0.02))
	var y: float = (ys[0] + ys[1]) / 2.0
	if y < global_position.y - 0.3:
		fall += delta * 9.8
		global_position.y = maxf(global_position.y - fall * delta, y + 0.02)
	else:
		fall = 0.0
		global_position.y = lerpf(global_position.y, y + 0.02, minf(1.0, delta * 14.0)) if absf(y) > 0.05 else y + 0.02
	var tilt := atan2(ys[0] - ys[1], float(spec["half"]) * 1.4)
	if absf(tilt) < 0.9:
		hull.rotation.x = lerpf(hull.rotation.x, -tilt, minf(1.0, delta * 8.0))
		speed -= sin(tilt) * delta * 4.0

## The body leans in curves and nods when braking.
func _sway(delta: float, turn: float, pull: float) -> void:
	var bike: bool = spec["model"] == "motorbike"
	var lean := clampf(turn * speed * (-0.035 if bike else 0.006), -0.5, 0.5)
	hull.rotation.z = lerpf(hull.rotation.z, lean, minf(1.0, delta * 6.0))
	hull.position.y = lerpf(hull.position.y, clampf(-absf(pull) * 0.002, -0.04, 0.0), minf(1.0, delta * 5.0))

## Always brakes for children. In the open city it does not brake for anybody else.
func _mind_people() -> void:
	braking = false
	var pressing := Input.is_action_pressed("move_forward") if speed >= 0.0 else Input.is_action_pressed("move_back")
	var way := basis.z * (1.0 if speed >= 0.0 else -1.0)
	for o: Array in people.call():
		if (pressing or not state.is_empty()) and not o[2]:
			continue
		var to: Vector3 = o[0] - global_position
		var ahead: float = to.dot(way) - float(spec["half"]) - o[1]
		if absf(to.dot(basis.x)) < float(spec["wide"]) + 0.3 + o[1] and to.dot(way) > 0.0 and ahead < 0.9 + speed * speed / 18.0:
			braking = true
			speed = signf(speed) * minf(absf(speed), sqrt(maxf(ahead - 0.7, 0.0) * 18.0))

func _mind_lights() -> void:
	var here: Variant = null
	for n: Vector2i in traffic.junctions:
		var to := global_position - Roads.at(n)
		if maxf(absf(to.x), absf(to.z)) < 5.0:
			here = n
	if here != null and here != junction and speed > 1.0:
		var d := Vector2i(roundi(basis.z.x), roundi(basis.z.z))
		var j: Dictionary = traffic.junctions[here]
		if j["lit"] and here - d in j["ways"] and traffic._light(j, here - d) == "red":
			ran_red.emit()
	junction = here
