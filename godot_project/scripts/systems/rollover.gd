extends Node
## Vehicles that a blow or a bend has thrown off their wheels. For as long as it lasts they are real bodies with their own weight:
## they slide, turn over, roll, hit others, and stay lying on a side or on the roof. Then the driver drives on, or climbs out.

const Car := preload("res://scripts/world/car.gd")
const Panels := preload("res://scripts/world/panels.gd")
const DriveCar := preload("res://scripts/world/drive_car.gd")
const MOST := 7
const LONGEST := 9.0  # Seconds after which it is slowed down until it lies.
const ENDS := 16.0  # It lies by then in any case.
const BESIDE := [0.45, 0.94]  # Upright by this much (1 is on its wheels) it neither stands nor lies.

class Body extends RigidBody3D:
	signal knocked(dv: float, at: Vector3, on: Object)
	var before := Vector3.INF
	var leans := false  # Something other than the ground holds it: a wall, a pole, another vehicle.
	func _integrate_forces(s: PhysicsDirectBodyState3D) -> void:
		var v := s.linear_velocity
		leans = false
		for i in s.get_contact_count():
			leans = leans or s.get_contact_local_normal(i).y < 0.8 or not s.get_contact_collider_object(i) is StaticBody3D
		if before != Vector3.INF and s.get_contact_count() > 0:
			var dv := (v - before - s.total_gravity * s.step).length()
			if dv > 1.6:
				knocked.emit.call_deferred(dv, s.get_contact_collider_position(0), s.get_contact_collider_object(0))
		before = v

var game: Node3D
var loose: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()

func start() -> void:
	rng.randomize()

func is_loose(n: Node3D) -> bool:
	return loose.any(func(l: Dictionary) -> bool: return l["node"] == n)

## Lets go of a vehicle with this speed and turn. `car` is its entry in traffic, empty for one that is parked.
func let_go(n: Node3D, kind: String, car: Dictionary, v: Vector3, w: Vector3) -> void:
	if is_loose(n) or loose.size() >= MOST or not n.is_inside_tree():
		return
	var mine := n as CharacterBody3D
	var size: Vector3 = Car.SIZE[kind]
	var b := Body.new()
	b.top_level = true
	b.mass = float(game.city.breakage.WEIGHT.get(kind, 1300.0))
	b.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	b.center_of_mass = Vector3(0, float(DriveCar.HIGH.get(kind, size.y * 0.36)), 0)
	b.continuous_cd = true
	b.contact_monitor = true
	b.max_contacts_reported = 6
	b.angular_damp = 0.45
	b.linear_damp = 0.05
	var rubs := PhysicsMaterial.new()
	rubs.friction = 0.62
	rubs.bounce = 0.06
	b.physics_material_override = rubs
	Car.solid(kind, b)
	var place: Transform3D = mine.hull.global_transform if mine else n.global_transform
	var off := []
	if mine:
		mine.solid(false)
		mine.tumbling = b
	else:
		for k in n.get_children():
			if k is CollisionObject3D:
				off.append([k, k.collision_layer])
				k.collision_layer = 0
	n.add_child(b)
	place = place.orthonormalized()
	var deep := 0.0  # Only what reaches into the ground is lifted out of it. Everything else would be a hop.
	for p in Car.outline(kind):
		deep = maxf(deep, n.global_position.y + 0.004 - (place * Vector3(p.x, p.y, 0)).y)
	b.global_transform = Transform3D(place.basis, place.origin + Vector3(0, minf(deep, 0.05), 0))
	b.reset_physics_interpolation()
	b.linear_velocity = v
	b.angular_velocity = w
	var l := {"node": n, "kind": kind, "car": car, "body": b, "time": 0.0, "still": 0.0, "off": off, "tilt": 0.0}
	loose.append(l)
	b.knocked.connect(_knocked.bind(l))
	if v.length_squared() > 9.0:  # What stands right in front of it breaks now, before the solid body stops there.
		game.city.breakage._rolls(l, 1.0 / Engine.physics_ticks_per_second)
	if not car.is_empty():
		game.city.nerve.chasing.erase(car)
		car["chase"] = {"loose": true, "time": 14.0, "yaw": n.rotation.y, "v": 0.0, "rams": 0, "cool": 0.0, "back": 0.0, "stuck": 0.0, "home": true, "lost": 0.0}

func _physics_process(delta: float) -> void:
	for i in range(loose.size() - 1, -1, -1):
		var l := loose[i]
		if not is_instance_valid(l["node"]) or not is_instance_valid(l["body"]):
			loose.remove_at(i)
			continue
		if l.has("rests"):
			l["rests"] -= delta
			if l["rests"] <= 0.0:
				loose.remove_at(i)
				_drives_on(l)
			continue
		var b: Body = l["body"]
		_follow(l)
		l["time"] += delta
		l["tilt"] = maxf(l["tilt"], b.global_basis.y.angle_to(Vector3.UP))
		if l["node"] is CharacterBody3D and (l["node"].driving or l["node"].alone) and l["time"] > 0.3 and _on_wheels(l):  # One that is parked slides until it stands.
			_rolls_on(l)
			continue
		var calm := b.linear_velocity.length() < 0.35 and b.angular_velocity.length() < 0.35
		l["still"] = l["still"] + delta if calm else 0.0
		if l["time"] > LONGEST:
			b.linear_damp += delta * 2.0
			b.angular_damp += delta * 2.0
		if (l["still"] > 0.45 or l.has("gives")) and l["time"] < ENDS and _halfway(b):
			_gives_way(l, delta)
		elif l["still"] > 0.45 or l["time"] > ENDS or b.global_position.y < -7.0:
			_rest(l)

## Balancing on a corner with nothing but the ground under it.
func _halfway(b: Body) -> bool:
	var up := b.global_basis.y.y
	return up > BESIDE[0] and up < BESIDE[1] and not b.leans and b.get_contact_count() > 0

## In life the edge of a roof or a wheel gives way under the weight: it goes over the way it leans, or falls back on its wheels when it leans little.
func _gives_way(l: Dictionary, delta: float) -> void:
	var b: Body = l["body"]
	l["gives"] = l.get("gives", 0.0) + delta
	var axis := (b.global_basis.z * Vector3(1, 0, 1)).normalized()
	var rolls := Vector3.UP.cross(b.global_basis.y).dot(axis)
	var way := signf(rolls) * (1.0 if b.global_basis.y.y < 0.8 else -1.0)
	b.sleeping = false
	if b.angular_velocity.dot(axis) * way < 0.9:
		b.apply_torque(axis * way * b.mass * 9.8 * minf(0.1 + l["gives"] * 0.35, 1.2))

## All wheels on the ground again, or nearly.
func _on_wheels(l: Dictionary) -> bool:
	var b: Body = l["body"]
	var up := b.global_basis.y
	l["lands"] = l.get("lands", 0) + 1 if up.y > 0.94 and absf(b.angular_velocity.dot(b.global_basis.z)) < 1.4 and absf(b.linear_velocity.y) < 1.6 and b.get_contact_count() > 0 else 0
	return l["lands"] >= 3

## It has come down on its wheels: they roll, so it keeps its speed, and whoever drives has it back at once.
func _rolls_on(l: Dictionary) -> void:
	var n: CharacterBody3D = l["node"]
	var b: Body = l["body"]
	var v := b.linear_velocity
	var flat := Basis(Vector3.UP, n.rotation.y)
	var roll: float = n.hull.rotation.z
	loose.erase(l)
	b.collision_layer = 0
	b.queue_free()
	n.tumbling = null
	n.solid(n.visible)
	n.speed = v.dot(flat.z)
	n.last_speed = n.speed
	n.slip = -v.dot(flat.x)
	n.spin = clampf(b.angular_velocity.y, -1.2, 1.2)
	n.fall = 0.0
	n.lean = Vector3(0, clampf(roll, -0.14, 0.14), 0)
	n.jolt(-0.6)
	game.sound.play("thud", n.global_position, 0.0, 0.8)

## The vehicle goes where the body goes.
func _follow(l: Dictionary) -> void:
	var b: Body = l["body"]
	var t := b.global_transform
	var n: Node3D = l["node"]
	var ahead := t.basis.z * Vector3(1, 0, 1)
	if n is CharacterBody3D:
		n.global_position = t.origin
		if ahead.length() > 0.3:
			n.rotation = Vector3(0, atan2(ahead.x, ahead.z), 0)
		n.hull.transform = n.global_transform.affine_inverse() * t
		n.speed = b.linear_velocity.length()
		n.last_speed = n.speed
		n.slip = 0.0
		_wheels_with(n)
	else:
		n.global_transform = t
		if not (l["car"] as Dictionary).is_empty():
			var up := t.basis.y.y > 0.85
			l["car"]["v"] = b.linear_velocity.dot(t.basis.z)
			l["car"]["rub"] = clampf(b.linear_velocity.length() / 5.0, 0.0, 1.0) if up else 0.0

func _wheels_with(c: CharacterBody3D) -> void:
	var wheels := Panels.model(c).get_node_or_null("Wheels")
	if wheels:
		wheels.rest = Transform3D.IDENTITY

func _knocked(dv: float, at: Vector3, on: Object, l: Dictionary) -> void:
	if not is_instance_valid(l["node"]) or l.has("rests"):
		return
	var n: Node3D = l["node"]
	var wreck: Node = game.city.wreck
	var other: Dictionary = wreck._traffic_car(on as Node) if on is Node else {}
	if not other.is_empty() and not other.has("chase") and other["node"] != n and dv > 1.8:  # One pushes the next.
		var way: Vector3 = (other["node"].global_position - n.global_position) * Vector3(1, 0, 1)
		var push: Vector3 = way.normalized() * dv * 0.8
		wreck.dent(other["node"], other, other["node"].to_local(at), dv * 1.2)
		let_go(other["node"], other["kind"], other, other["node"].global_basis.z * float(other["v"]) + push, Vector3.ZERO)
		game.sound.play("crash", at, -3.0, randf_range(0.9, 1.1))
		return
	if dv < 2.6 or l["time"] - float(l.get("last", -1.0)) < 0.22:
		return
	l["last"] = l["time"]
	game.sound.play("crash" if dv > 4.0 else "thud", at, clampf(dv - 6.0, -8.0, 2.0), randf_range(0.8, 1.05))
	if n is CharacterBody3D:
		n.take(dv * 0.8, n.hull.to_local(at))
		wreck.crumple(n, n.hull.to_local(at), minf(dv * 0.024, 0.28), dv * 0.9)
		wreck._glass(at, dv)
		if game.rides.mode == "drive" and game.rides.car == n:
			game.city.body.shake(clampf(dv / 10.0, 0.2, 1.0))
			if dv > 4.0:
				game.city.body.hurt((dv - 3.0) * 2.2, "the crash")
	else:
		wreck.dent(n, l["car"], n.to_local(at), dv * 0.8, l["kind"])

func _rest(l: Dictionary) -> void:
	var n: Node3D = l["node"]
	var b: Body = l["body"]
	var t := b.global_transform
	var up := t.basis.y.y
	for k: Array in l["off"]:
		k[0].collision_layer = k[1]
	b.collision_layer = 0
	b.freeze = true
	if n is CharacterBody3D:
		loose.erase(l)
		b.queue_free()
		n.tumbling = null
		n.solid(n.visible)
		n.speed = 0.0
		n.last_speed = 0.0
		n.spin = 0.0
		if up > 0.8:
			n.hull.transform = Transform3D.IDENTITY
			n.jolt(-0.6)
			return
		n.over = true
		n.lay(n.hull.transform)
		if game.rides.mode == "drive" and game.rides.car == n:
			game.hud.show_toast("It lies on its %s. Press E to climb out." % ("roof" if up < -0.5 else "side"), 6.0)
		return
	if up > 0.8:
		n.global_transform = Transform3D(Basis(Vector3.UP, atan2(t.basis.z.x, t.basis.z.z)), t.origin)
	l["up"] = up > 0.8
	l["rests"] = rng.randf_range(1.2, 2.8)
	if not (l["car"] as Dictionary).is_empty():
		l["car"]["v"] = 0.0
		l["car"]["rub"] = 0.0

## Whoever can still drive goes back to the lane. A wreck stays, and its driver climbs out.
func _drives_on(l: Dictionary) -> void:
	var c: Dictionary = l["car"]
	(l["body"] as Node).queue_free()
	if c.is_empty() or c.has("wreck") or not c in game.world.traffic.cars:
		return
	if l["up"] and not c.has("lame"):
		c["chase"].erase("loose")
		game.city.nerve.go_home(c)
		return
	c["wreck"] = true
	c["ruined"] = true
	c["dwell"] = 1e9
	c["v"] = 0.0
	game.city.wreck.climb_out(l["node"], c, false)

## The player puts a vehicle back on its wheels. A heavy one needs the tow truck.
func set_up(c: CharacterBody3D) -> void:
	var p: CharacterBody3D = game.player
	if float(game.city.breakage.WEIGHT.get(c.spec["model"], 1300.0)) > 2600.0:
		game.hud.show_toast("Nobody lifts this. The tow truck can: call it on your phone.", 5.0)
		return
	p.set_frozen(true)
	p.face(c.global_position)
	p.act("interact")
	game.sound.play("tool", c.global_position)
	var from: Transform3D = c.hull.transform
	var side := signf(from.basis.get_euler().z + 0.001)
	var t := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.tween_method(func(k: float) -> void:
		c.hull.transform = from.interpolate_with(Transform3D.IDENTITY, k)
		c.hull.position.y += sin(k * PI) * 0.25
		c.hull.position.x -= sin(k * PI) * 0.2 * side, 0.0, 1.0, 1.3)
	await t.finished
	upright(c)
	game.sound.play("thud", c.global_position, 3.0, 0.7)
	p.set_frozen(false)

func upright(c: CharacterBody3D) -> void:
	c.over = false
	c.hull.transform = Transform3D.IDENTITY
	c.lay(Transform3D.IDENTITY)
