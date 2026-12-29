extends Node
## Vehicles that break: the body crumples where it was hit, a hurt engine smokes, and a wreck can burn.
## Smoke first, then black smoke, then fire. There is always time to get out and to use the extinguisher.

const Breakage := preload("res://scripts/systems/breakage.gd")
const Smoke := preload("res://scripts/world/smoke.gd")
const FLICKER := preload("res://scripts/world/firelight.gd")
const GUSTS := preload("res://scripts/world/gusts.gd")
const SMALL := 0.25  # Sparks, splinters and drops below this size stay simple.
const Kit := preload("res://scripts/world/kit.gd")
const Car := preload("res://scripts/world/car.gd")
const Panels := preload("res://scripts/world/panels.gd")
const BURN := 13.0
const TOUCH := 0.9  # Metres a second. Less is no blow but a touch.

var game: Node3D
var soon := []  # Meshes whose sheets are being read.
var known := {}  # Vehicle: {smoke, fire, light, burning, fuse, out}
var spot: Area3D
var others := {}  # Vehicles that are not the player's and were hit: node -> {dents, marks, half, car, push, twist, smoke, stage}

func start() -> void:
	spot = game.place("fire", Vector3(0, -60, 0), 3.6, func() -> String: return "Use the extinguisher" if _burning_near() != null else "", func() -> void: await _put_out())
	game.city.phone.apps["Tow truck"] = ["35 coins. It brings your vehicle to the garage", tow]

## What condition a vehicle is in: 0 whole, 1 light smoke, 2 black smoke, 3 on fire.
func stage(c: CharacterBody3D) -> int:
	if c.state.is_empty() or c.flood > 0.2:
		return 0
	if known.has(c) and known[c]["burning"] > 0.0:
		return 3
	if c.state.get("burnt", false):
		return 1
	var dents := float(c.state["dents"])
	var engine := float(c.state["engine"])
	return 2 if dents > 78.0 or engine < 22.0 else (1 if dents > 48.0 or engine < 38.0 else 0)

var reading := -1

## Read ahead on another thread, or the first door or bumper would hold the picture still for a moment.
func _enter_tree() -> void:
	reading = WorkerThreadPool.add_task(func() -> void:
		for kind: String in Panels.KINDS:
			Car.parts(kind + "_parts"))

func _exit_tree() -> void:
	WorkerThreadPool.wait_for_task_completion(reading)

func _process(delta: float) -> void:
	if not GameState.explore:
		return
	_mind_others(delta)
	var fire_at := Vector3(0, -60, 0)
	for c: Variant in known.keys():
		if not is_instance_valid(c):
			known.erase(c)
	for c: CharacterBody3D in game.rides.fleet:
		if not known.has(c):
			_meet(c)
		var k: Dictionary = known[c]
		var s := stage(c)
		if s != k["stage"]:
			k["stage"] = s
			_show(c, k, s)
		if s in [1, 2] and k["smoke"] != null:
			k["smoke"].much = 0.15 if c.state.get("burnt", false) else clampf(maxf((float(c.state["dents"]) - 45.0) / 45.0, (38.0 - float(c.state["engine"])) / 38.0), 0.0, 1.0)
		if k["burning"] > 0.0 and c.flood > 0.2:
			k["burning"] = 0.0  # The water puts it out.
		if k["burning"] > 0.0:
			k["burning"] -= delta
			fire_at = c.global_position
			k["light"].light_energy = 2.4 + sin(Time.get_ticks_msec() * 0.021) * 0.5 + randf() * 0.4
			if k["burning"] <= 0.0:
				_burst(c, k)
		elif c.has_node("Burning"):
			c.get_node("Burning").free()
	if fire_at.y > -50.0:
		spot.global_position = fire_at
	elif spot.global_position.y > -50.0:
		spot.global_position = Vector3(0, -60, 0)

func _meet(c: CharacterBody3D) -> void:
	known[c] = {"stage": 0, "burning": 0.0, "smoke": null, "fire": null, "light": null}
	c.crashed.connect(_crashed.bind(c))
	_read_ahead(c)
	c.dressed.connect(func() -> void: marks(c))
	c.goes_over.connect(func(side: float) -> void: over(c, side))
	c.lay_down.connect(func(at: Vector3, way: Vector3) -> void:
		if way.length() > 1.0:
			game.city.stains.put("scuff", at + way * 0.22, 0.7, way.length() * 0.45, atan2(way.x, way.z))
		game.city.stains.put("oil", c.global_position, 0.8, 0.8, randf() * TAU, 9.0))
	marks(c)

## Its sheets are read long before the first dent, beside the game.
func _read_ahead(c: CharacterBody3D) -> void:
	for mesh: MeshInstance3D in c.hull.find_children("*", "MeshInstance3D", true, false):
		var it := mesh.mesh
		if it and not it.has_meta("sheets") and not mesh.has_meta("wheel") and mesh.name != "driver" and not it in soon:
			soon.append(it)
			game.city.breakage.ahead.add(_fetch.bind(it), func(sheets: Array) -> void:
				soon.erase(it)
				if not it.has_meta("sheets"):
					it.set_meta("sheets", sheets))
	game.city.breakage.set_process(true)

static func _fetch(mesh: Mesh) -> Array:
	return range(mesh.get_surface_count()).map(func(s: int) -> Array: return mesh.surface_get_arrays(s))

func _crashed(force: float, c: CharacterBody3D) -> void:
	_hit_other(c, force)
	if c.knocked != null:
		force = c.felt
	crumple(c, c.hull.to_local(c.hit_at), minf(force * 0.028, 0.34), force)
	_glass(c.hit_at, force)
	if force > 8.0 and not c.state.is_empty() and (c.get_meta("oil_at", Vector3.INF) as Vector3).distance_to(c.global_position) > 3.0:  # It runs out under the engine.
		c.set_meta("oil_at", c.global_position)
		game.city.stains.put("oil", c.global_position + c.basis.z * float(c.spec["half"]) * 0.6, 1.5, 1.5, randf() * TAU, 14.0)
	game.city.body.shake(clampf(force / 14.0, 0.2, 1.0))
	if force > 7.0:
		game.city.body.hurt((force - 6.0) * 2.6 + maxf(0.0, force - 14.0) * 3.4, "the crash")
	if c.state.is_empty():
		return
	if c.two_wheels() and force > 6.0:
		game.rides.thrown_off(c.basis.z * force * 0.55 + Vector3(0, 2.6, 0))
	if (float(c.state["dents"]) >= 92.0) and not c.state.get("burnt", false) and known[c]["burning"] <= 0.0:
		ignite(c)

func _traffic_car(body: Node) -> Dictionary:
	if body == null:
		return {}
	for t: Dictionary in game.rides.traffic.cars:
		if t["node"] == body or t["node"].is_ancestor_of(body):
			return t
	return {}

# --- The vehicle on the other side -------------------------------------------

## The blow goes both ways, by weight, by speed and by where it lands. What is hit hard is thrown out of its lane.
func _hit_other(c: CharacterBody3D, force: float) -> void:
	if not is_instance_valid(c.hit_on):
		return
	var weights: Dictionary = game.city.breakage.WEIGHT
	if c.hit_on is CharacterBody3D and c.hit_on in game.rides.fleet and c.hit_on != c:
		var mine: CharacterBody3D = c.hit_on
		var both := _exchange(c, mine, mine.spec["model"], Vector3.ZERO)
		if float(both[3]) < TOUCH:
			return
		mine.take(both[2], mine.to_local(c.hit_at))
		crumple(mine, mine.hull.to_local(c.hit_at), minf(float(both[2]) * 0.028, 0.34), both[2])
		if (both[0] as Vector3).length() > 0.5 and not mine.two_wheels() and not mine.over:
			game.city.rollover.let_go(mine, mine.spec["model"], {}, both[0], both[1])
		return
	var car := _traffic_car(c.hit_on)
	var node: Node3D = car.get("node")
	var kind: String = car.get("kind", "")
	if node == null:
		for w: Dictionary in game.world.parked_cars:
			if w["node"] == c.hit_on or w["node"].is_ancestor_of(c.hit_on):
				node = w["node"]
				kind = w["kind"]
	if node == null:
		return
	var rolls: Vector3 = node.global_basis.z * float(car.get("v", 0.0)) if not car.is_empty() else Vector3.ZERO
	for l: Dictionary in game.city.rollover.loose:  # Thrown already: then it is as fast as its body.
		if l["node"] == node and is_instance_valid(l.get("body")):
			rolls = (l["body"] as RigidBody3D).linear_velocity * Vector3(1, 0, 1)
	var got := _exchange(c, node, kind, rolls)
	# How fast they come together, by weight. As long as they only lean on each other it is no new blow.
	force = float(got[2]) * 1.25
	if float(got[3]) < TOUCH:
		return
	var share := clampf(sqrt(float(weights.get(c.spec["model"], 1300.0)) / float(weights.get(kind, 1300.0))), 0.35, 1.5)
	var o := dent(node, car, node.to_local(c.hit_at), force, kind)
	if not car.is_empty():
		car["shove"] = 1.0 if force > 4.0 else 0.0  # Shoved over the road on wheels that do not turn.
		game.city.nerve.struck(car, force)
	if ((got[0] as Vector3) - rolls).length() > (0.5 if car.is_empty() else 2.4) and not o.has("burning") and not car.get("rider", false) and not (car.get("bus", false) and force < 12.0):
		game.city.rollover.let_go(node, kind, car, got[0], got[1])
	else:
		# A light one only moves it a little.
		var way := (node.global_position - c.global_position) * Vector3(1, 0, 1)
		way = way.normalized() * minf(force * 0.07, 0.9) * share
		var turn := clampf((c.hit_at - node.global_position).cross(way).y * 0.12, -0.22, 0.22)
		if not car.is_empty():
			o["push"] = ((o["push"] as Vector3) + way).limit_length(1.6)
			o["twist"] = clampf(float(o["twist"]) + turn, -0.4, 0.4)
			car["v"] = 0.0
	if force > 6.0:
		game.city.law.offence("crash")

## Two vehicles meet: gives how the other one goes on [speed, turn, how hard it was, how fast they came together], and leaves the same for `c` in `knocked`.
func _exchange(c: CharacterBody3D, other: Node3D, kind: String, rolls: Vector3) -> Array:
	var weights: Dictionary = game.city.breakage.WEIGHT
	var kinds := [c.spec["model"], kind]
	var flat := Basis(Vector3.UP, c.rotation.y)
	var v: Vector3 = flat * Vector3(-c.slip, 0, c.speed)
	var n: Vector3 = (c.hit_way * Vector3(1, 0, 1)).normalized()
	if n.length() < 0.5:
		n = ((c.global_position - other.global_position) * Vector3(1, 0, 1)).normalized()
	var m := []
	var turns := []  # How hard each is to turn.
	for k: String in kinds:
		var size: Vector3 = Car.SIZE.get(k, Vector3(1.8, 1.4, 4.4))
		m.append(float(weights.get(k, 1300.0)))
		turns.append(m[-1] * (size.x * size.x + size.z * size.z) / 12.0)
	var arms := [(c.hit_at - c.global_position) * Vector3(1, 0, 1), (c.hit_at - other.global_position) * Vector3(1, 0, 1)]
	var closing := maxf(0.0, -(v - rolls).dot(n))
	var gives := 1.0 / float(m[0]) + 1.0 / float(m[1])
	for i in 2:
		gives += pow((arms[i] as Vector3).cross(n).y, 2.0) / float(turns[i])
	var blow := n * 1.12 * closing / gives
	var along := (v - rolls) - n * (v - rolls).dot(n)  # Sheets that scrape along each other pull a little.
	blow -= along.limit_length(blow.length() * 0.25 / maxf(float(m[0]), 1.0)) * float(m[0])
	var mine := blow / float(m[0])
	var theirs := -blow / float(m[1])
	c.knocked = [v + mine, (arms[0] as Vector3).cross(blow).y / float(turns[0])]
	c.felt = maxf(mine.length() * 1.55, 0.1)
	if c.HIGH.has(c.spec["model"]):
		c.tip_v += mine.dot(flat.x) * -0.09
	var spun := Vector3(0, clampf((arms[1] as Vector3).cross(-blow).y / float(turns[1]), -4.0, 4.0), 0)
	# A blow into the side of a high one lifts it as well.
	var high: float = (Car.SIZE.get(kind, Vector3.ONE * 1.4) as Vector3).y
	var aside := theirs.dot(other.global_basis.x.normalized())
	spun += Vector3.UP.cross(other.global_basis.x.normalized() * aside) * 0.34 * clampf(high - 0.7, 0.4, 1.4)
	return [rolls + theirs + Vector3(0, minf(theirs.length() * 0.06, 0.8), 0), spun, theirs.length() * 1.55, closing]

## Too fast in a bend, or hit from the side: it goes over.
func over(c: CharacterBody3D, side: float) -> void:
	if c.tumbling or c.over:
		return
	var flat := Basis(Vector3.UP, c.rotation.y)
	var v: Vector3 = flat * Vector3(-c.slip, 0, c.speed)
	# It goes on exactly as it was: the same place, the same speed, turning about the wheels it still stands on.
	var w: Vector3 = flat.z * (c.tip_v if absf(c.tip_v) > 0.2 else side * 0.2) + Vector3(0, c.spin, 0)
	var b: Vector2 = c.balance()
	var arm: Vector3 = c.hull.global_transform * Vector3(0, b.y, 0) - c.global_transform * Vector3(-side * b.x, 0, 0)
	game.city.rollover.let_go(c, c.spec["model"], {}, v + w.cross(arm), w)
	c.tip = 0.0
	c.tip_v = 0.0
	game.sound.play("skid", c.global_position)

## Everything on the road that does not move by itself: traffic goes round it or stops.
func solid() -> Array:
	var out := []
	for c: CharacterBody3D in game.rides.fleet:
		if c.visible and not (game.rides.mode == "drive" and game.rides.car == c):
			out.append([c, float(c.spec["half"]), float(c.spec["wide"])])
	for l: Dictionary in game.city.rollover.loose:
		if is_instance_valid(l["node"]) and not l["node"] is CharacterBody3D:
			out.append([l["node"], Car.SIZE[l["kind"]].z / 2.0, Car.SIZE[l["kind"]].x / 2.0])
	for node: Variant in others.keys():
		if is_instance_valid(node) and (others[node]["car"].has("wreck") or others[node]["car"].is_empty()) and not game.city.rollover.is_loose(node):
			out.append([node, float(others[node]["half"]), 1.0])
	return out

## A blow against a vehicle that is not the player's. Gives what is known of it.
func dent(node: Node3D, car: Dictionary, at: Vector3, force: float, kind := "") -> Dictionary:
	if not others.has(node):
		others[node] = {"dents": 0.0, "marks": [], "half": Car.SIZE[kind if kind != "" else car["kind"]].z / 2.0, "car": car, "push": Vector3.ZERO, "twist": 0.0, "smoke": null, "stage": 0, "lost": {}, "kind": kind if kind != "" else car["kind"]}
	var o: Dictionary = others[node]
	o["dents"] = minf(100.0, float(o["dents"]) + minf(force * 4.0, 34.0))
	if float(o["dents"]) >= 92.0 and not o.has("burning") and not o.has("burnt") and not car.get("rider", false):
		_catch_fire(node, o)
	var deep := minf(force * 0.028, 0.34)
	(o["marks"] as Array).append([at.x, at.y, at.z, deep])
	if (o["marks"] as Array).size() > 14:
		(o["marks"] as Array).pop_front()
	_press(node, node, at, deep)
	_shed(node, node, o["kind"], at, force, o["lost"], o["marks"], node.global_basis.z * float(car.get("v", 0.0)))
	if (o["lost"] as Dictionary).values().has("off") and not car.is_empty() and (o["lost"] as Dictionary).keys().any(func(k: String) -> bool: return k.begins_with("wheel") and o["lost"][k] == "off"):
		car["lame"] = true
	if float(o["dents"]) > 78.0 and not car.is_empty():
		car["ruined"] = true  # It still rolls, but only just.
	return o

## What the others show: they stand crooked after the blow, straighten when they drive on, and smoke when it was bad.
func _mind_others(delta: float) -> void:
	for node: Variant in others.keys():
		if not is_instance_valid(node):
			others.erase(node)
			continue
		var o: Dictionary = others[node]
		var car: Dictionary = o["car"]
		if o.has("burning"):
			o["burning"] = float(o["burning"]) - delta
			if float(o["burning"]) <= 0.0:
				_burst_other(node, o)
		if not car.is_empty():
			var bent: Array = car.get("knock", [Vector3.ZERO, 0.0])
			var on := float(car["v"]) > 0.6
			var ease_by := minf(1.0, delta * (0.8 if on else 9.0))
			car["knock"] = [(bent[0] as Vector3).lerp(o["push"], ease_by), lerpf(bent[1], o["twist"], ease_by)]
			if on:
				o["push"] = Vector3.ZERO
				o["twist"] = 0.0
			game.rides.traffic._put(car)
			# Far away it goes to a garage, and another one takes its place on the road.
			if (node as Node3D).global_position.distance_to(game.player.global_position) > 120.0 and (not car["bus"] or o.has("burnt")) and not car["rider"]:
				var traffic: Node3D = game.rides.traffic
				traffic.remove_car(car)
				if car["bus"]:  # The line gets another one.
					traffic.add_car("bus", Color(str(car["color"])), car["way"][0], car["way"][1], 4.0, int(car["line"]))
				else:
					traffic.refill(game.player.global_position)
				others.erase(node)
				continue
		var s := 3 if o.has("burning") else (1 if o.has("burnt") else 2 if float(o["dents"]) > 78.0 else (1 if float(o["dents"]) > 48.0 else 0))
		if s != o["stage"]:
			o["stage"] = s
			if o["smoke"] != null:
				o["smoke"].queue_free()
			o["smoke"] = _smoke(node, s, o["half"])
		if s in [1, 2]:
			o["smoke"].much = clampf((float(o["dents"]) - 45.0) / 45.0, 0.0, 1.0) if not o.has("burnt") else 0.15

## The marks go with a vehicle that is taken.
func inherit(node: Node3D, state: Dictionary) -> void:
	if others.has(node):
		state["dents"] = others[node]["dents"]
		state["marks"] = (others[node]["marks"] as Array).duplicate(true)
		state["lost"] = (others[node]["lost"] as Dictionary).duplicate(true)

## Pushes the metal in around a point. The marks stay until the garage straightens them.
func crumple(c: CharacterBody3D, at: Vector3, deep: float, force := 0.0) -> void:
	var list: Array = c.state.get_or_add("marks", []) if not c.state.is_empty() else []
	list.append([at.x, at.y, at.z, deep])
	if list.size() > 14:
		list.pop_front()
	_press(c.hull, c.hull, at, deep, false)
	if force > 0.0 and not c.state.is_empty():
		_shed(c.hull, Panels.model(c), c.spec["model"], at, force, c.state.get_or_add("lost", {}), list, c.velocity)
		_lame(c)

func _lame(c: CharacterBody3D) -> void:
	c.state["lame"] = 0.0
	for id: String in c.state.get("lost", {}):
		if id.begins_with("wheel") and str(c.state["lost"][id]) == "off":
			c.state["lame"] = signf((Car.parts(c.spec["model"])[id][1] as Transform3D).origin.x)

## Bumpers, doors, bonnet and wheels hang or come off, and lie on the road from then on.
func _shed(base: Node3D, made: Node3D, kind: String, at: Vector3, force: float, lost: Dictionary, dents: Array, v: Vector3) -> void:
	if not kind in Panels.KINDS or force < 3.0:
		return
	for r: Array in Panels.struck(made, kind, at, force, lost):
		if not _apart(base, made, kind, dents):
			return
		if r[1] == "hang":
			Panels.hang(made, r[0])
			game.sound.play("tool", base.to_global(at), -2.0, 0.8)
			continue
		var mi := Panels.take_off(made, r[0])
		if mi:
			_fling_part(mi, r[0], base.global_position, v, force)

## One part goes at once, however firm it still was: an open door that a passing vehicle takes along.
func tear_off(c: CharacterBody3D, id: String, v: Vector3) -> void:
	var made := Panels.model(c)
	if not _apart(c.hull, made, c.spec["model"], c.state.get("marks", [])):
		return
	var mi := Panels.take_off(made, id)
	if mi:
		if not c.state.is_empty():
			c.state.get_or_add("lost", {})[id] = "off"
		_fling_part(mi, id, c.global_position, v * 0.6, v.length())
		game.sound.play("crash", c.global_position)

## Takes the vehicle apart into its panels, with the dents it has.
func _apart(base: Node3D, made: Node3D, kind: String, dents: Array) -> bool:
	if made.has_meta("panels"):
		return true
	if not Panels.split(made, kind):
		return false
	made.set_meta("bent", true)
	for m: Array in dents:
		_press(base, made, Vector3(m[0], m[1], m[2]), m[3])
	return true

## The blast tears off all that is only bolted on, and throws it over the street. Two wheels go, so the shell lies askew.
func _tear(base: Node3D, made: Node3D, kind: String, lost: Dictionary, dents: Array) -> void:
	if not kind in Panels.KINDS or not _apart(base, made, kind, dents):
		return
	var black := Kit.mat(Color("1b1918"), 0.95)
	var side := 1.0 if randf() < 0.5 else -1.0
	var ids: Array = (made.get_meta("panels") as Dictionary).keys().filter(func(id: String) -> bool: return Panels.KILOS.has(Panels.sort(id)))
	var all := Car.parts(kind)
	var wheels: Array = all.keys().filter(func(id: String) -> bool: return id.begins_with("wheel") and (all[id][1] as Transform3D).origin.x * side > 0.0)
	for id: String in ids + wheels.slice(0, 2):
		var mi := Panels.take_off(made, id)
		if mi == null:
			continue
		lost[id] = "off"
		for one: Node in [mi] + mi.get_children():
			if one is MeshInstance3D:
				(one as MeshInstance3D).material_override = black
		var b := _fling_part(mi, id, base.global_position, Vector3.ZERO, 20.0)
		var out := ((b.global_position - base.global_position) * Vector3(1, 0, 1)).normalized()
		b.linear_velocity = out * randf_range(4.0, 8.5) + Vector3(randf_range(-1.5, 1.5), randf_range(5.0, 8.5), randf_range(-1.5, 1.5))
		b.angular_velocity = Vector3(randf_range(-9, 9), randf_range(-5, 5), randf_range(-9, 9))

func _fling_part(mi: MeshInstance3D, id: String, from: Vector3, v: Vector3, force: float) -> RigidBody3D:
	var box: AABB = mi.mesh.get_aabb()
	var place: Transform3D = mi.get_meta("place")
	var b := RigidBody3D.new()
	b.mass = Panels.KILOS[Panels.sort(id)]
	b.set_meta("of", "steel")
	b.collision_layer = game.city.breakage.PIECES
	b.collision_mask = 1 | game.city.breakage.PIECES
	b.continuous_cd = true
	b.angular_damp = 0.7
	b.physics_material_override = game.city.breakage.Ground.physics("steel")
	b.set_meta("part", id)
	b.set_meta("large", true)
	var cs := CollisionShape3D.new()
	if id.begins_with("wheel"):
		var c := CylinderShape3D.new()
		c.radius = box.size.y / 2.0
		c.height = box.size.x
		cs.shape = c
		cs.rotation.z = PI / 2.0
	else:
		cs.shape = Breakage.piece_shape(mi.mesh, Transform3D(Basis.IDENTITY, -box.get_center()))
	b.add_child(cs)
	b.add_child(mi)
	mi.position = -box.get_center()
	mi.basis = Basis.IDENTITY
	Kit.fade_far(mi, 150.0, 20.0)
	game.world.add_child(b)
	b.global_transform = place.orthonormalized() * Transform3D(Basis.IDENTITY, box.get_center())
	b.reset_physics_interpolation()
	var out := (b.global_position - from) * Vector3(1, 0, 1)
	b.linear_velocity = v * 0.6 + out.normalized() * (1.0 + force * 0.16) + Vector3(0, 1.0 + force * 0.09, 0)
	b.angular_velocity = Vector3(randf_range(-3, 3), randf_range(-2, 2), randf_range(-3, 3)) * clampf(force / 10.0, 0.4, 1.6)
	var all: Array[RigidBody3D] = game.city.breakage.pieces
	all.append(b)
	game.city.breakage.make_room()
	game.sound.play("tool", b.global_position, 2.0, randf_range(0.6, 0.85))
	var sparks := _puff(b.global_position, Color("ffc56a"), 10, 0.4, 3.5, 0.025)
	sparks.gravity = Vector3(0, -9, 0)
	return b

func marks(c: CharacterBody3D) -> void:
	if c.state.is_empty():
		return
	if float(c.state["dents"]) < 1.0:
		c.state.erase("marks")
		c.state.erase("burnt")
		c.state.erase("lost")
		c.state.erase("lame")
	for m: Array in c.state.get("marks", []):
		_press(c.hull, c.hull, Vector3(m[0], m[1], m[2]), m[3])
	var made := Panels.model(c)
	for id: String in c.state.get("lost", {}):
		if id != "worn" and _apart(c.hull, made, c.spec["model"], c.state.get("marks", [])):
			if str(c.state["lost"][id]) == "hang":
				Panels.hang(made, id)
			else:
				var gone := Panels.take_off(made, id)
				if gone:
					gone.free()
	_lame(c)
	if c.state.get("burnt", false):
		for mesh: MeshInstance3D in c.hull.find_children("*", "MeshInstance3D", true, false):
			mesh.material_override = Kit.mat(Color("1b1918"), 0.95)

## Without `now` the sheet is worked out beside the game and shown a frame or two later: nothing waits for a dent.
func _press(c: Node3D, hull: Node3D, at: Vector3, deep: float, now := true) -> void:
	# A dent goes as far round the blow as the vehicle is big. A scooter has a frame of steel tube: it is scratched and bent, not folded up.
	var narrow := minf(1.0, _breadth(hull) / 1.6)
	var reach := 1.35 * narrow
	deep *= narrow * narrow
	var most := 0.42 * narrow * narrow  # So far it gives way, however often it is hit: then the frame holds.
	var work := []  # [node, its mesh, sheets, sheets as they were when whole, its place]
	for mesh: MeshInstance3D in hull.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null or mesh.has_meta("wheel") or mesh.name == "driver" or (not mesh.visible and mesh.name in ["body", "body_glass"]):
			continue
		var into: Transform3D = c.global_transform.affine_inverse() * mesh.global_transform
		var box := into * mesh.mesh.get_aabb()
		if at.distance_squared_to(at.clamp(box.position, box.end)) > reach * reach:
			continue
		if not mesh.has_meta("whole") or (mesh.get_meta("whole") as Mesh).get_surface_count() != mesh.mesh.get_surface_count():
			mesh.set_meta("whole", mesh.mesh)
		work.append([mesh, mesh.mesh, _sheets(mesh.mesh), _sheets(mesh.get_meta("whole")), into])
	if now:
		for w: Array in work:
			_show_bent(w, _bent(w[2], w[3], w[4], at, reach, deep, most))
		return
	var done := []
	done.resize(work.size())
	var task := WorkerThreadPool.add_group_task(func(k: int) -> void: done[k] = _bent(work[k][2], work[k][3], work[k][4], at, reach, deep, most), work.size()) if work.size() > 0 else -1
	if task < 0:
		return
	while not WorkerThreadPool.is_group_task_completed(task):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_group_task_completion(task)
	for k in work.size():
		if not is_instance_valid(work[k][0]):
			continue
		if work[k][0].mesh != work[k][1]:  # Another blow came in between: this one goes on top of it.
			if work[k][0].mesh.get_surface_count() == work[k][3].size():
				work[k][2] = _sheets(work[k][0].mesh)
				_show_bent(work[k], _bent(work[k][2], work[k][3], work[k][4], at, reach, deep, most))
			continue
		_show_bent(work[k], done[k])

## The surfaces of a mesh as arrays, read back from the graphics card only once.
static func _sheets(mesh: Mesh) -> Array:
	if not mesh.has_meta("sheets"):
		mesh.set_meta("sheets", _fetch(mesh))
	return mesh.get_meta("sheets")

static func _show_bent(w: Array, sheets: Array) -> void:
	if sheets.is_empty():
		return
	var node: MeshInstance3D = w[0]
	var out := ArrayMesh.new()
	for s in sheets.size():
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sheets[s])
		out.surface_set_material(s, node.mesh.surface_get_material(s))
	out.set_meta("sheets", sheets)
	node.mesh = out

## The sheets after a blow, or nothing when it did not reach them. Touches nothing but its arrays: it runs on any thread.
static func _bent(sheets: Array, whole: Array, into: Transform3D, at: Vector3, reach: float, deep: float, most: float) -> Array:
	var middle := Vector3(0, 0.7, 0)
	var back := into.affine_inverse()
	var here := back * at
	var out := []
	var moved := false
	for s in sheets.size():
		var a: Array = (sheets[s] as Array).duplicate()
		out.append(a)
		var v := (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()  # Or the dent goes into the sheet of every vehicle of this kind.
		var n := (a[Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate()
		var c := (a[Mesh.ARRAY_COLOR] as PackedColorArray).duplicate() if a[Mesh.ARRAY_COLOR] != null else PackedColorArray()
		var was: PackedVector3Array = whole[s][Mesh.ARRAY_VERTEX]
		for i in v.size():
			if v[i].distance_squared_to(here) > reach * reach:
				continue
			var p := into * v[i]
			var near := 1.0 - p.distance_to(at) / reach
			if near > 0.0:
				# The sheet folds in waves. Pieces that touch give way alike, so nothing tears.
				var odd := 1.0 + 0.22 * sin(p.x * 17.0 + p.y * 9.0) + 0.18 * sin(p.y * 23.0 + p.z * 13.0) + 0.1 * sin(p.z * 31.0 - p.x * 11.0)
				var push := (middle - p).normalized() * deep * near * odd * 1.5
				push.y *= 0.35
				var first := into * was[i]
				v[i] = back * (first + (p + push - first).limit_length(most))
				# Bent metal throws the light in all directions.
				n[i] = (n[i] + back.basis * push * (6.0 * (odd - 1.0))).normalized()
				# And its lacquer is broken: vehicle.gdshader takes the mirror off paint that is darker here. Without it a fold was one white patch.
				if i < c.size():
					var dull := clampf(1.0 - near * minf(1.0, deep * 7.0) * 0.30, 0.70, 1.0)
					c[i] = Color(minf(c[i].r, dull), minf(c[i].g, dull), minf(c[i].b, dull), c[i].a)
				moved = true
		if c.size() > 0:
			a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
	return out if moved else []

## How wide the vehicle is that this model belongs to.
func _breadth(hull: Node3D) -> float:
	if hull.has_meta("breadth"):
		return hull.get_meta("breadth")
	return hull.get_child(0).get_meta("breadth", 1.8) if hull.get_child_count() > 0 else 1.8

func _glass(at: Vector3, force: float) -> void:
	var p := _puff(at, Color("dfe8ec"), int(clampf(force * 3.0, 8, 40)), 0.7, 3.5, 0.02)
	p.gravity = Vector3(0, -9, 0)

# --- Smoke and fire ----------------------------------------------------------

func _cloud(color: Color, amount: int, size: float, life: float, rise: float, glow := false) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.preprocess = life
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.28
	p.direction = Vector3.UP
	p.spread = 16.0
	p.gravity = Vector3(0.35, rise * 0.4, 0.1)
	p.initial_velocity_min = rise * 0.7
	p.initial_velocity_max = rise * 1.2
	p.angular_velocity_min = -60
	p.angular_velocity_max = 60
	var curve := Curve.new()
	curve.max_value = 2.2
	if size >= SMALL:
		Smoke.dress(p, "fire" if glow else "puff", size)
		p.angular_velocity_min = -14
		p.angular_velocity_max = 14
		curve.add_point(Vector2(0, 0.45))
		curve.add_point(Vector2(1, 2.0))
		p.scale_amount_curve = curve
		p.scale_amount_min = 0.75
		p.scale_amount_max = 1.25
		var thin := Gradient.new()
		thin.set_color(0, Color(color, 0.0))
		thin.add_point(0.08, color)
		thin.add_point(0.55, Color(color, color.a * 0.8))
		thin.set_color(thin.get_point_count() - 1, Color(color.lightened(0.15), 0.0))
		p.color_ramp = thin
		return p
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if glow:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = _soft()
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	q.material = m
	p.mesh = q
	curve.add_point(Vector2(0, 0.35 if not glow else 0.9))
	curve.add_point(Vector2(1, 1.8 if not glow else 0.15))
	p.scale_amount_curve = curve
	var g := Gradient.new()
	g.set_color(0, Color(color, 0.0 if not glow else 0.9))
	g.add_point(0.15, Color(color, color.a))
	g.set_color(g.get_point_count() - 1, Color(color.lightened(0.15) if not glow else Color("7a1d05"), 0.0))
	p.color_ramp = g
	return p

static var _blur: GradientTexture2D
static func _soft() -> Texture2D:
	if _blur == null:
		_blur = GradientTexture2D.new()
		_blur.fill = GradientTexture2D.FILL_RADIAL
		_blur.fill_from = Vector2(0.5, 0.5)
		_blur.fill_to = Vector2(0.5, 0.0)
		_blur.width = 64
		_blur.height = 64
		var g := Gradient.new()
		g.set_color(0, Color.WHITE)
		g.set_color(1, Color(1, 1, 1, 0))
		_blur.gradient = g
	return _blur

## One cloud that goes up once and is gone.
func _puff(at: Vector3, color: Color, amount: int, life: float, speed: float, size: float) -> CPUParticles3D:
	var p := _cloud(color, amount, size, life, speed)
	p.one_shot = true
	p.preprocess = 0.0
	p.explosiveness = 0.95
	p.spread = 80.0
	game.add_child(p)
	p.global_position = at
	p.emitting = true
	get_tree().create_timer(life + 0.4, false).timeout.connect(p.queue_free)
	return p

## Fire that burns on and on over a patch of this size, from flames of this height.
func flames(tall: float, amount: int, patch: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	Smoke.dress(p, "fire", tall)
	p.amount = amount
	p.lifetime = 1.8
	p.lifetime_randomness = 0.3
	p.preprocess = 1.8
	p.anim_speed_min = 0.65
	p.anim_speed_max = 0.85
	p.local_coords = true
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = patch
	p.gravity = Vector3.ZERO
	p.scale_amount_min = 0.55
	p.scale_amount_max = 1.15
	var g := Gradient.new()
	g.set_color(0, Color(0.09, 0.08, 0.075, 0.0))
	g.add_point(0.2, Color(0.09, 0.08, 0.075, 0.55))
	g.add_point(0.7, Color(0.09, 0.08, 0.075, 0.55))
	g.set_color(g.get_point_count() - 1, Color(0.09, 0.08, 0.075, 0.0))
	p.color_ramp = g
	return p

## The fireball of an explosion with the black cloud it turns into, and what is thrown about.
func _fireball(at: Vector3, reach: float) -> void:
	game.city.stains.put("soot", at, reach * 0.95)
	var p := _puff(at + Vector3(0, reach * 0.1, 0), Color(0.06, 0.055, 0.05, 1.0), 7, 4.2, reach * 0.16, reach * 0.85)
	Smoke.dress(p, "blast", reach * 0.85)
	p.emission_sphere_radius = reach * 0.13
	p.gravity = Vector3(0.3, 0.5, 0.1)
	p.damping_min = 0.5
	p.damping_max = 0.9
	p.scale_amount_min = 0.6
	_puff(at, Color(0.09, 0.082, 0.075, 0.95), 14, 5.0, reach * 0.2, reach * 0.34)
	var sparks := _puff(at, Color("ffb050"), 40, 1.2, reach * 1.1, 0.06)
	sparks.gravity = Vector3(0, -9, 0)
	var l := OmniLight3D.new()
	l.light_color = Color("ff9a3c")
	l.omni_range = reach * 2.2
	l.light_energy = 9.0
	game.add_child(l)
	l.global_position = at + Vector3(0, reach * 0.25, 0)
	var t := l.create_tween()
	t.tween_property(l, "light_energy", 0.0, 0.9).set_ease(Tween.EASE_OUT)
	t.tween_callback(l.queue_free)

func _smoke(c: Node3D, s: int, half: float) -> CPUParticles3D:
	if s == 0:
		return null
	if c is CharacterBody3D:
		c = c.hull
	var nose := Vector3(0, 0.95, half * 0.68)
	var over_engine: PackedVector3Array = _skin(c, half)["top"]  # It rises from the dented bonnet, wherever that is now.
	if over_engine.size() > 4:
		nose = Vector3.ZERO
		for p in over_engine:
			nose += p / over_engine.size()
	var smoke := _cloud([Color(0.8, 0.8, 0.8, 0.5), Color(0.13, 0.125, 0.12, 0.95), Color(0.045, 0.042, 0.04, 1.0)][s - 1], [22, 38, 54][s - 1], [0.7, 1.15, 1.8][s - 1], [1.6, 2.2, 3.0][s - 1], [0.9, 1.3, 2.0][s - 1])
	smoke.position = nose
	smoke.set_script(GUSTS)
	smoke.steady = s == 3
	c.add_child(smoke)
	return smoke

func _show(c: CharacterBody3D, k: Dictionary, s: int) -> void:
	for part: String in ["smoke", "fire", "light"]:
		for one: Variant in (k[part] if k[part] is Array else [k[part]]):
			if one != null and is_instance_valid(one):
				one.queue_free()
		k[part] = null
	if s == 0:
		return
	k["smoke"] = _smoke(c, s, float(c.spec["half"]))
	if s == 3:
		var fire := _fire_on(c, float(c.spec["half"]))
		k["fire"] = fire[0]
		k["light"] = fire[1]
	elif s == 1 and game.rides.car == c and game.rides.mode == "drive":
		game.hud.show_toast("Smoke from the bonnet. The garage should look at this.", 4.0)
	elif s == 2 and game.rides.car == c and game.rides.mode == "drive":
		game.hud.show_toast("Black smoke. One more knock and it will burn.", 4.0)

## Fire comes out of the metal itself: from the engine and the gaps round the bonnet, later through the windows. The flames stand on
## the dented sheets as they are now, and go where the vehicle goes, also when it lies on its roof.
func _fire_on(n: Node3D, half: float) -> Array:
	var on: Node3D = n.hull if n is CharacterBody3D else n
	var skin := _skin(on, half)
	var out := []
	# [where, how high the flames are, how many, how long until they are there]
	for f: Array in [["top", 0.95, 7, 0.0], ["gaps", 0.5, 9, 0.0], ["windows", 1.0, 6, BURN * 0.45], ["low", 0.6, 5, BURN * 0.25]]:
		var points: PackedVector3Array = skin[f[0]]
		if points.is_empty():
			continue
		var fire := flames(f[1], f[2], Vector3.ONE * 0.05)
		fire.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
		fire.emission_points = points
		if f[3] > 0.0:
			fire.preprocess = 0.0
			fire.emitting = false
		on.add_child(fire)
		if f[3] > 0.0:  # Goes with the fire when that is put out before.
			fire.create_tween().tween_callback(fire.set_emitting.bind(true)).set_delay(f[3])
		out.append(fire)
	var l := OmniLight3D.new()
	l.light_color = Color("ff8a2a")
	l.omni_range = 9.0
	l.position = Vector3(0, 1.75, half * 0.68)
	l.set_script(FLICKER)
	on.add_child(l)
	return [out, l]

## Places on the sheets where fire comes out: on top of the engine, along the gaps, low at the front, and in the windows.
func _skin(on: Node3D, half: float) -> Dictionary:
	var out := {"top": PackedVector3Array(), "gaps": PackedVector3Array(), "windows": PackedVector3Array(), "low": PackedVector3Array()}
	var back := on.global_transform.affine_inverse()
	var high := {}  # The highest sheet over each hand's breadth of the front.
	var cabin := -INF
	for mesh: MeshInstance3D in on.find_children("*", "MeshInstance3D", true, false):
		if not mesh.is_visible_in_tree() and not mesh.name.contains("glass") or mesh.mesh == null or mesh.has_meta("wheel") or mesh.name in ["driver", "Under"]:
			continue
		var into := back * mesh.global_transform
		var glass := mesh.name.contains("glass")
		if glass and mesh.name == "body_glass" and not mesh.visible and mesh.get_parent().has_meta("panels"):
			continue
		for s in mesh.mesh.get_surface_count():
			var v: PackedVector3Array = mesh.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
			for i in range(0, v.size(), 2):
				var p := into * v[i]
				if glass:
					cabin = maxf(cabin, p.y)
					if out["windows"].size() < 400 and p.z < half * 0.6:
						out["windows"].append(p * Vector3(0.93, 1, 0.97))
				elif p.z > half * 0.42:
					var key := Vector2i(floori(p.x / 0.12), floori(p.z / 0.12))
					if not high.has(key) or high[key].y < p.y:
						high[key] = p
					if p.z > half * 0.9 and p.y > 0.3 and p.y < 0.75 and out["low"].size() < 200:
						out["low"].append(p)
	for key: Vector2i in high:
		var p: Vector3 = high[key]
		if absf(p.x) < 0.62 and p.z < half * 0.86:
			out["top"].append(p - Vector3(0, 0.05, 0))
		elif p.y > 0.45:
			out["gaps"].append(p - Vector3(0, 0.03, 0))
	return out

# Every vehicle goes the same way: dents, grey smoke from 48, black smoke from 78, flames from 92, and then the tank.
# Whoever sits in a vehicle in traffic stops, gets out and runs before it goes.
func _catch_fire(node: Node3D, o: Dictionary) -> void:
	o["burning"] = BURN
	o["flames"] = _fire_on(node, float(o["half"]))
	game.sound.play("crash", node.global_position)
	var car: Dictionary = o["car"]
	if car.is_empty():
		return
	game.city.nerve.calm(car)
	car["ruined"] = true
	car["wreck"] = true
	car["v"] = 0.0
	car["dwell"] = 1e9
	climb_out(node, car, true)

## The driver, and in a bus some others, get out by the door. From a fire they run.
func climb_out(node: Node3D, car: Dictionary, runs: bool) -> void:
	if car.has("empty") or car.get("rider", false):
		return
	car["empty"] = true
	var sat: Dictionary = game.city.drivers.of(node)
	var who := node.get_node_or_null("driver")
	if who:
		who.visible = false
	var door := Panels.drivers_door(car["kind"])
	var side: Vector3 = node.global_basis.x.normalized() * (-1.0 if door == "door_fr" else 1.0)
	if door != "" and node.global_basis.y.y > 0.8 and _apart(node, node, car["kind"], others.get(node, {}).get("marks", [])) and Panels.part(node, door):
		Panels.swing(node, door, 0.85, 0.3)
	for i in (3 if car["bus"] else 1):
		var n: Node3D = game.city.drivers.double(sat) if i == 0 and not sat.is_empty() else null
		if n == null:
			n = game.city.director._actor(["man", "worker", "trader", "thobe", "student"], [])
		if n == null:
			return
		side = (side * Vector3(1, 0, 1)).normalized() if absf(side.y) < 0.7 else node.global_basis.y.normalized() * -1.0
		n.global_position = _free_place(node, side, car, i)
		n.strayed = true
		n.global_position.y = game.player.global_position.y if game.rides.mode == "" else 0.02
		n.reset_physics_interpolation()
		if runs:
			game.city.nerve.run(n, false, node.global_position)

## Where somebody who climbs out can stand: beside the door if nothing is there, else on another side.
func _free_place(node: Node3D, side: Vector3, car: Dictionary, i: int) -> Vector3:
	var ahead := (node.global_basis.z * Vector3(1, 0, 1)).normalized()
	var out: float = float(car["wide"]) + 0.75
	var own: Array[RID] = []
	for b: CollisionObject3D in node.find_children("*", "CollisionObject3D", true, false):
		own.append(b.get_rid())
	var ball := SphereShape3D.new()
	ball.radius = 0.3
	var first := Vector3.INF
	for off: Vector3 in [side * out, side * out + ahead * 1.4, side * out - ahead * 1.4, side * -out, ahead * -(float(car["half"]) + 0.8), ahead * (float(car["half"]) + 0.8)]:
		var at := node.global_position + off - ahead * 1.1 * i
		first = at if first == Vector3.INF else first
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = ball
		q.exclude = own
		q.transform.origin = at + Vector3(0, 0.85, 0)
		var ray := PhysicsRayQueryParameters3D.create(node.global_position + Vector3(0, 1.0, 0), at + Vector3(0, 1.0, 0), 1, own)
		var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
		if space.intersect_shape(q, 1).is_empty() and space.intersect_ray(ray).is_empty():
			return at
	return first

func _burst_other(node: Node3D, o: Dictionary) -> void:
	o.erase("burning")
	o["burnt"] = true
	for part: Node in o["flames"][0] + [o["flames"][1]]:
		part.queue_free()
	o.erase("flames")
	blast(node.global_position + Vector3(0, 0.9, 0), 7.5)
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = Kit.mat(Color("1b1918"), 0.95)
	for l: Light3D in node.find_children("*", "Light3D", true, false):
		l.visible = false
	_tear(node, node, o["kind"], o["lost"], o["marks"])

## Nobody gets into a vehicle that burns or is burnt out.
func lost(node: Node3D) -> bool:
	return others.has(node) and (others[node].has("burning") or others[node].has("burnt"))

func ignite(c: CharacterBody3D) -> void:
	if not known.has(c):
		_meet(c)
	known[c]["burning"] = BURN
	var tag := Node.new()
	tag.name = "Burning"
	c.add_child(tag)
	game.sound.play("crash", c.global_position)
	game.hud.show_toast("Fire under the bonnet! Stop, press E and get away. There is an extinguisher in the boot.", 6.0)

func _burning_near() -> CharacterBody3D:
	# Through keys(): two vehicles that are gone count as the same key, and a loop over the table itself would never end.
	for c: Variant in known.keys():
		if is_instance_valid(c) and known[c]["burning"] > 0.0 and game.rides.mode != "drive" and c.global_position.distance_to(game.player.global_position) < 6.0:
			return c
	return null

func _put_out() -> void:
	var c := _burning_near()
	if c == null:
		return
	var p: CharacterBody3D = game.player
	p.face(c.global_position)
	p.set_frozen(true)
	game.Postures.apply(p.model, "spray", 0.3, "at_ease")
	var foam := _cloud(Color(0.95, 0.97, 1.0, 0.7), 50, 0.4, 0.7, 5.0)
	foam.gravity = Vector3(0, -2, 0)
	p.model.add_child(foam)
	foam.position = Vector3(0, p.tall * 0.62, 0.55)
	foam.direction = Vector3(0, -0.05, 1)
	foam.local_coords = false
	game.sound.play("splash")
	await game.actions.wait(2.2)
	foam.emitting = false
	get_tree().create_timer(1.0).timeout.connect(foam.queue_free)
	game.Postures.release(p.model)
	p.set_frozen(false)
	if known[c]["burning"] > 0.0:
		known[c]["burning"] = 0.0
		c.state["engine"] = minf(float(c.state["engine"]), 20.0)
		GameState.practise("aid", 3.0)
		game.hud.comment("White foam, a hiss, and it is over. The engine is not what it was.", 5.0)

## A great fire at one place, for what is not a car.
func blast(at: Vector3, reach: float, inside := false) -> void:
	_fireball(at, reach)
	game.sound.play("crash", null, 5.0, 0.6)
	game.sound.play("thunder", null, -3.0, 1.3)
	_push(at, reach, inside)

func _push(at: Vector3, reach: float, inside: bool) -> void:
	var far: float = game.player.global_position.distance_to(at)
	if far < reach:
		var away: Vector3 = game.player.global_position - at
		away.y = 0.0
		game.city.body.throw(away.normalized() * (8.0 - 7.0 * far / reach) + Vector3(0, 3.4, 0), 1.8)
		# In the heart of it nobody lives. Farther out it burns and breaks, and at the edge it only knocks down.
		var near := 1.0 if inside else clampf(1.25 - far / reach, 0.0, 1.0)
		game.city.body.hurt(400.0 if near > 0.72 else 14.0 + near * 95.0, "the blast")
	for n: Node3D in game.crowd.around(at):
		if n.visible and not n.has_meta("down") and not n.busy and n.global_position.distance_to(at) < reach * 0.8:
			fling(n, (n.global_position - at).normalized() * 4.0 + Vector3(0, 2.6, 0), 95.0 - 68.0 / reach * n.global_position.distance_to(at), "blast")

## Throws somebody, who gets up again if they can.
func fling(n: Node3D, push: Vector3, amount: float, how: String) -> void:
	n.busy = true
	n.set_meta("down", true)
	if game.city.harm.hurt(n, amount, "chest", 0.8, true, how):
		return
	game.city.impact.Tumble.fling(n, push, 2.5).up.connect(func() -> void:
		if n.has_meta("dying") or n.has_meta("dead"):
			return
		n.remove_meta("down")
		game.fight._resume(n))

## The tank goes. People near it are thrown back.
func _burst(c: CharacterBody3D, k: Dictionary) -> void:
	var at := c.global_position + Vector3(0, 0.9, 0)
	_fireball(at, 7.5)
	game.sound.play("crash", null, 5.0, 0.6)
	game.sound.play("thunder", null, -3.0, 1.3)
	var inside: bool = game.rides.mode == "drive" and game.rides.car == c
	if inside:
		c.speed = 0.0
		game.rides._stop_driving()
	_push(c.global_position, 7.5, inside)
	_tear(c.hull, Panels.model(c), c.spec["model"], c.state.get_or_add("lost", {}), c.state.get("marks", []))
	_lame(c)
	c.state["burnt"] = true
	c.state["dents"] = 100.0
	c.state["engine"] = 10.0
	c.state["fuel"] = 0.0
	k["burning"] = 0.0
	marks(c)
	game.city.needs.add("stress", 20.0)
	game.hud.show_toast("Only a black shell is left. The garage can build it up again, for a price. A tow truck can be called on the phone.", 7.0)

func tow() -> bool:
	var list: Array = game.city.garage.list
	var i: int = await game.sheet.open("Tow truck", "\"Peace be upon you. Which one, and where did you leave it?\" You have %d coins." % GameState.coins, list.map(func(s: Dictionary) -> Dictionary:
		return {"text": game.city.garage.kinds[s["kind"]]["name"], "note": game.city.garage.about(s), "right": 35, "off": "" if GameState.coins >= 35 else "Not enough coins"}))
	if i < 0 or not GameState.spend(35):
		return false
	var c: CharacterBody3D = game.city.garage._node(list[i])
	var door: Vector3 = game.world.venues["garage"]["door"]
	var out: Vector3 = (door - game.world.venues["garage"]["at"])
	out.y = 0.0
	c.global_position = door + out.normalized() * 3.4 + out.normalized().cross(Vector3.UP) * 3.0 * (i + 1)
	c.global_position.y = 0.02
	game.city.rollover.upright(c)
	c.reset_physics_interpolation()
	game.city.garage.left(c)
	game.hud.show_toast("The truck was already in the neighbourhood. It stands at the garage.", 5.0)
	return true
