extends Node
## Two small motorboats, on the river and on the lake. They drift, lean into a turn and leave a wake.

const Kit := preload("res://scripts/world/kit.gd")
const Postures := preload("res://scripts/world/postures.gd")
const HOMES := {"river": [Vector3(-19.5, 0, 106), -PI / 2.0, Vector3(-12.4, -0.2, 106)], "lake": [Vector3(-130.8, 0, 270), 0.0, Vector3(-133.4, 0.1, 270)]}
const Afloat := preload("res://scripts/world/afloat.gd")
const TOP := 9.0
const PUSH := 3.0  # What the motor gives, in metres a second each second. Drag eats all of it at top speed.

var game: Node3D
var boats: Array[Dictionary] = []
var mine := {}
var speed := 0.0
var time := 0.0

func start() -> void:
	for id: String in HOMES:
		var b := _build(Color("33506e") if id == "river" else Color("7a2f34"))
		game.world.add_child(b)
		var level: float = game.world.water_at(HOMES[id][0]).get("level", -0.5)
		b.position = Vector3(HOMES[id][0].x, level, HOMES[id][0].z)
		b.rotation.y = HOMES[id][1]
		var boat := {"id": id, "node": b, "level": level, "lean": 0.0}
		boat["spot"] = game.place("boat_" + id, b.position, 3.4, func() -> String: return "Take the boat out" if game.rides.mode == "" else "", func() -> void: _board(boat))
		boats.append(boat)

func _build(color: Color) -> CharacterBody3D:
	var c := CharacterBody3D.new()
	c.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	c.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	var hull := Node3D.new()
	hull.name = "Hull"
	c.add_child(hull)
	var paint := Kit.mat(color, 0.4)
	var wood := Kit.mat(Color("a8804f"), 0.6)
	# Ribs from stern to bow, joined into a skin: [z, half width, keel, edge].
	var ribs := [[-1.7, 0.62, -0.12, 0.40], [-0.8, 0.74, -0.2, 0.40], [0.4, 0.70, -0.2, 0.44], [1.3, 0.42, -0.12, 0.54], [2.0, 0.03, 0.12, 0.68]]
	var tris := PackedVector3Array()
	var inner := PackedVector3Array()
	for i in ribs.size() - 1:
		for s: float in [-1.0, 1.0]:
			var a := []
			for r: Array in [ribs[i], ribs[i + 1]]:
				a.append([Vector3(0, r[2], r[0]), Vector3(s * r[1] * 0.78, r[2] + 0.12, r[0]), Vector3(s * r[1], r[3], r[0])])
			for k in 2:
				var q := [a[0][k], a[0][k + 1], a[1][k + 1], a[1][k]]
				if s < 0.0:
					q.reverse()
				tris.append_array([q[0], q[1], q[2], q[0], q[2], q[3]])
				for v: Vector3 in [q[2], q[1], q[0], q[3], q[2], q[0]]:
					inner.append(v * Vector3(0.94, 1.0, 0.97) + Vector3(0, 0.02, 0))
	Kit.put(hull, Kit.faceted(tris), paint)
	Kit.put(hull, Kit.faceted(inner), wood)
	Kit.box(hull, Vector3(1.24, 0.5, 0.05), Vector3(0, 0.14, -1.7), paint)
	Kit.box(hull, Vector3(0.84, 0.03, 2.0), Vector3(0, 0.0, -0.5), wood)
	for z: float in [-1.0, 0.35]:
		Kit.box(hull, Vector3(1.2, 0.05, 0.34), Vector3(0, 0.34, z), wood)
	Kit.box(hull, Vector3(0.26, 0.4, 0.3), Vector3(0, 0.62, -1.86), Kit.mat(Color("23272c"), 0.4))
	Kit.limb(hull, Vector3(0, 0.45, -1.88), Vector3(0, -0.45, -1.92), 0.05, 0.05, Kit.mat(Color("8d9499"), 0.4), 6)
	Kit.limb(hull, Vector3(0, 0.62, -1.75), Vector3(-0.18, 0.66, -1.2), 0.022, 0.022, Kit.mat(Color("23272c")), 6)
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	(cs.shape as BoxShape3D).size = Vector3(1.4, 0.8, 3.7)
	cs.position = Vector3(0, 0.1, 0.1)
	c.add_child(cs)
	var wake := CPUParticles3D.new()
	wake.name = "Wake"
	wake.amount = 130
	wake.lifetime = 1.5
	wake.emitting = false
	wake.local_coords = false
	wake.position = Vector3(0, 0.05, -1.9)
	wake.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	wake.emission_box_extents = Vector3(0.35, 0.02, 0.1)
	wake.direction = Vector3(0, 0.5, -1)
	wake.spread = 32.0
	wake.initial_velocity_min = 0.6
	wake.initial_velocity_max = 1.8
	wake.gravity = Vector3(0, -2.2, 0)
	var drop := SphereMesh.new()
	drop.radius = 0.05
	drop.height = 0.05
	drop.radial_segments = 6
	drop.rings = 3
	drop.material = Kit.mat(Color("e4f2f5"), 0.4)
	wake.mesh = drop
	c.add_child(wake)
	return c

func _board(b: Dictionary) -> void:
	var p: CharacterBody3D = game.player
	mine = b
	speed = 0.0
	game.rides.mode = "boat"
	game.hud.show_place("Mawj 5", "Boat")
	p._leave_water()
	p.set_frozen(true)
	p.get_node("CollisionShape3D").set_deferred("disabled", true)
	p.spring_arm.spare(b["node"].get_rid())
	var n: Node3D = b["node"]
	p.spring_arm.ask("boat", {"of": n, "yaw": n.rotation.y + PI, "pitch": -0.22, "behind": func() -> float: return n.rotation.y + PI, "as_long": func() -> bool: return not mine.is_empty()})
	Postures.take(p.model, Postures.on_seat("tiller", 0.36, p.tall), 0.4)
	game.sound.play("engine_start", null, -6.0, 1.4)
	game.hud.comment("W and S for the motor, A and D to steer. E steps off near the bank, or into the water.", 6.0)

## Out of the boat at once, for whoever faints or is taken away.
func let_go() -> void:
	if not mine.is_empty():
		_leave()

func _leave() -> void:
	var p: CharacterBody3D = game.player
	var b: Dictionary = mine
	var at: Vector3 = b["node"].global_position
	var out: Vector3 = at + b["node"].basis.x * 1.6
	if at.distance_to(HOMES[b["id"]][2]) < 9.5:
		out = HOMES[b["id"]][2]
	else:
		# The nearest bank, if one is close.
		var r: Rect2 = game.world.water_at(at).get("rect", Rect2())
		for q: Vector3 in [Vector3(at.x, 0.1, r.position.y - 1.6), Vector3(at.x, 0.1, r.end.y + 1.6), Vector3(r.position.x - 1.6, 0.1, at.z), Vector3(r.end.x + 1.6, 0.1, at.z)]:
			if Vector2(q.x - at.x, q.z - at.z).length() < 4.5:
				out = q
	mine = {}
	speed = 0.0
	b["node"].get_node("Wake").emitting = false
	game.sound.motor(-1.0)
	game.rides.mode = ""
	Postures.release(p.model)
	p.model.rotation = Vector3(0, p.model.rotation.y, 0)
	p.global_position = out
	p.get_node("CollisionShape3D").set_deferred("disabled", false)
	p.spring_arm.settle()
	p.set_frozen(false)

func _physics_process(delta: float) -> void:
	time += delta
	for b in boats:
		var n: CharacterBody3D = b["node"]
		var hull: Node3D = n.get_node("Hull")
		var here := is_same(b, mine)
		if here:
			_steer(b, delta)
		elif n.global_position.distance_to(game.player.global_position) > 90.0:
			continue
		# It lies on the waves under its bow, stern and sides, and rises out of the water when it goes fast.
		var w: Dictionary = game.world.water_at(n.global_position)
		if w.is_empty():
			continue
		var lies: Array = [Vector3(0, 0, 1.6), Vector3(0, 0, -1.6), Vector3(0.7, 0, 0), Vector3(-0.7, 0, 0)].map(func(q: Vector3) -> float: return Afloat.height(w, n.global_transform * q))
		var fast := clampf(absf(speed) / TOP, 0.0, 1.0) if here else 0.0
		n.position.y = (lies[0] + lies[1] + lies[2] + lies[3]) / 4.0 + 0.06 + 0.1 * fast * fast + 0.12 * float(b.get("dry", 0.0))
		hull.rotation.z = lerpf(hull.rotation.z, float(b["lean"]) + atan2(lies[2] - lies[3], 1.4) + 0.012 * sin(time * 1.1), minf(1.0, delta * 3.0))
		hull.rotation.x = lerpf(hull.rotation.x, atan2(lies[1] - lies[0], 3.2) - 0.13 * float(b.get("dry", 0.0)) * float(b.get("dry_end", 1.0)) - 0.16 * smoothstep(0.1, 0.7, fast) + 0.05 * smoothstep(0.7, 1.0, fast) + 0.02 * sin(time * 1.7), minf(1.0, delta * 4.0))
		b["spot"].global_position = n.global_position
		if here:
			var p: CharacterBody3D = game.player
			p.global_position = n.global_transform * Vector3(0, 0.0, -1.0) + Vector3(0, 0.02, 0)
			p.model.rotation = Vector3(hull.rotation.x, n.rotation.y, hull.rotation.z)

func _steer(b: Dictionary, delta: float) -> void:
	var n: CharacterBody3D = b["node"]
	var pedal := Input.get_action_strength("move_forward") - Input.get_action_strength("move_back")
	var turn := Input.get_action_strength("move_left") - Input.get_action_strength("move_right")
	# The motor pushes, and the water holds back with the square of the speed. A sharp turn costs speed too.
	var drag := (PUSH - 0.9) / (TOP * TOP) * speed * absf(speed) + 0.1 * speed
	speed += (PUSH * pedal if pedal > 0.0 else 0.9 * pedal) * delta - drag * (1.0 + 0.5 * absf(turn)) * delta
	n.rotation.y += turn * delta * clampf(speed / 3.0, -0.6, 1.0) * 0.95
	b["lean"] = -turn * clampf(speed / TOP, 0.0, 1.0) * 0.2
	# The boat keeps sliding the old way for a while.
	var want := n.basis.z * speed
	n.velocity = n.velocity.lerp(want, minf(1.0, delta * 1.6))
	n.velocity.y = 0.0
	var from := n.position
	var flow := Afloat.current(game.world.water_at(n.global_position), n.global_position)
	n.velocity += flow
	n.move_and_slide()
	n.velocity -= flow
	game.player.shove_things(n, 4.0)
	# At the bank it runs up on the ground: the farther, the more of its weight lies there and rubs. The motor pulls it off again.
	var end := 1.0 if speed >= 0.0 else -1.0
	var dry := 0.0
	for z: float in [1.9, 1.5, 1.1, 0.7]:
		if game.world.water_at(n.global_transform * Vector3(0, 0, z * end)).is_empty():
			dry += 0.25
	if dry > 0.0 and float(b.get("dry", 0.0)) == 0.0 and absf(speed) > 1.5:
		game.sound.play("bump", n.global_position, clampf(absf(speed) - 7.0, -8.0, 0.0))
		game.city.body.shake(clampf(absf(speed) * 0.05, 0.05, 0.35))
	b["dry"] = dry
	b["dry_end"] = end
	if dry > 0.0:
		speed = move_toward(speed, 0.0, delta * (4.0 + 16.0 * dry))
		n.velocity = n.velocity.move_toward(Vector3.ZERO, delta * (4.0 + 16.0 * dry))
		if dry >= 0.75:  # Most of it is out: from here nothing pushes it on.
			n.position = from
			speed = 0.0 if speed * end > 0.0 else speed
			n.velocity = n.basis.z * speed
	elif n.get_slide_collision_count() > 0:
		speed = minf(speed, n.velocity.length())
	n.position.y = from.y
	n.get_node("Wake").emitting = absf(speed) > 1.2
	game.sound.motor(absf(speed) / TOP, maxf(pedal, 0.0), true)

func _unhandled_input(event: InputEvent) -> void:
	if not mine.is_empty() and event.is_action_pressed("interact") and not event.is_echo():
		get_viewport().set_input_as_handled()
		if absf(speed) < 3.0:
			_leave()
		else:
			game.hud.show_toast("Take the speed off first.")
