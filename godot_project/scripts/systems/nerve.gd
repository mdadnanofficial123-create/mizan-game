extends Node
## Not everybody takes a blow the same way. After a crash most drivers get over the fright and drive on, wide of the player; a few lose
## their temper, leave their lane and ram. People who are struck fight back, run away or call for help, each by their character.

const Names := preload("res://scripts/names.gd")
const Car := preload("res://scripts/world/car.gd")
const Roads := preload("res://scripts/world/roads.gd")
const Options := preload("res://scripts/options.gd")
const CHASERS := 2  # Never more at once.
const FAST := 15.5
const PATIENCE := 26.0  # Seconds until the anger is gone.

var game: Node3D
var always := ""  # For the tests: "calm" or "angry" drivers, "fight", "run" or "call" people.
var rng := RandomNumberGenerator.new()
var chasing: Array[Dictionary] = []  # Vehicles that have left their lane.
var crumbs: Array[Vector3] = []  # Where the player drove, so that a chaser finds the way round a corner.
var shape := BoxShape3D.new()
var query := PhysicsShapeQueryParameters3D.new()

func start() -> void:
	rng.randomize()
	query.shape = shape
	query.collide_with_areas = false
	query.collision_mask = 1

# --- Drivers -----------------------------------------------------------------

## The player has driven into a vehicle in traffic.
func struck(c: Dictionary, force: float) -> void:
	if c.has("chase") or c.has("wreck"):
		return
	c["struck"] = int(c.get("struck", 0)) + 1
	c["dwell"] = maxf(float(c["dwell"]), rng.randf_range(1.4, 3.0) + force * 0.08)
	var may: bool = GameState.explore and game.rides.mode == "drive" and not c["bus"] and not c["rider"] and float(c["goal"]) < 0.0 and Options.on("fights") and chasing.size() < CHASERS and not c.has("ruined")
	var angry := always == "angry" or (always == "" and force > 3.0 and rng.randf() < 0.18 + 0.14 * (int(c["struck"]) - 1))
	c["mood"] = "angry" if may and angry else "wary"
	c["mood_time"] = 30.0
	if c["mood"] == "angry":
		c["dwell"] = 1.3
		game.world.traffic.hooted.emit(c["node"].position)
	elif may and always == "":
		game.city.mind.crashed(c, force)

## After a crash that threw it out of its lane: on with the chase for who is angry, and back into the lane for all others.
func go_home(c: Dictionary) -> void:
	if c.get("mood", "") == "angry" and not c.has("ruined"):
		c.erase("chase")
		_let_loose(c)
		if c.has("chase"):
			return
	c["chase"] = {"time": 14.0, "yaw": c["node"].rotation.y, "v": 0.0, "rams": 3, "cool": 0.0, "back": 0.0, "stuck": 0.0, "home": true, "lost": 0.0}
	if not c in chasing:
		chasing.append(c)

## This driver has had enough: the vehicle burns, and stays where it stands.
func calm(c: Dictionary) -> void:
	chasing.erase(c)
	c.erase("mood")
	if c.has("chase"):  # The mark stays, so that nothing pulls the wreck back into its lane.
		c["chase"]["v"] = 0.0

func _physics_process(delta: float) -> void:
	if game == null or not GameState.explore:
		return
	var traffic: Node3D = game.world.traffic
	var here: Vector3 = game.player.global_position
	if not chasing.is_empty() and (crumbs.is_empty() or crumbs[-1].distance_to(here) > 3.0):
		crumbs.append(here)
		if crumbs.size() > 80:
			crumbs.pop_front()
	for c: Dictionary in traffic.cars:
		if not c.has("mood"):
			continue
		c["mood_time"] = float(c["mood_time"]) - delta
		if c["mood"] == "angry" and float(c["dwell"]) <= 0.0 and not c.has("chase"):
			_let_loose(c)
		elif float(c["mood_time"]) <= 0.0 and not c.has("chase"):
			c.erase("mood")
	for c in chasing.duplicate():
		if not is_instance_valid(c["node"]) or not c in traffic.cars:
			chasing.erase(c)
		else:
			_chase(c, delta)
	if chasing.is_empty():
		crumbs.clear()

func _let_loose(c: Dictionary) -> void:
	var n: Node3D = c["node"]
	if game.rides.mode != "drive" or n.global_position.distance_to(game.rides.car.global_position) > 45.0:
		c["mood"] = "wary"
		return
	c["chase"] = {"time": PATIENCE, "yaw": n.rotation.y, "v": 0.0, "rams": 0, "cool": 0.0, "back": 0.0, "stuck": 0.0, "home": false, "lost": 0.0}
	c.erase("knock")
	chasing.append(c)
	crumbs.clear()

## One step of an angry driver, or of one who goes back to the lane.
func _chase(c: Dictionary, delta: float) -> void:
	var d: Dictionary = c["chase"]
	var n: Node3D = c["node"]
	var car: CharacterBody3D = game.rides.car
	var at := n.global_position
	d["time"] = float(d["time"]) - delta
	d["cool"] = maxf(0.0, float(d["cool"]) - delta)
	d["back"] = maxf(0.0, float(d["back"]) - delta)
	var far := at.distance_to(car.global_position)
	var goal := car.global_position + car.velocity * clampf(far / 22.0, 0.0, 0.8)
	d["lost"] = float(d["lost"]) + delta if game.rides.mode != "drive" or far > 70.0 else 0.0
	if not d["home"] and (float(d["time"]) <= 0.0 or int(d["rams"]) >= 3 or float(d["lost"]) > 1.0 or float(game.city.wreck.others.get(n, {}).get("dents", 0.0)) > 85.0):
		d["home"] = true
		d["time"] = 14.0
	if d["home"]:
		var l := Roads.nearest_lane(at + n.global_basis.z * 7.0)
		if l.is_empty():
			return
		var spot := Roads.lane(l[0], l[1], l[2])
		var way := Roads.heading(l[0], l[1], l[2])
		var off := at - Roads.lane(l[0], l[1], maxf(0.0, float(l[2]) - 7.0))
		if (absf(off.dot(Roads.right_of(way))) < 2.2 and n.global_basis.z.dot(way) > 0.6) or float(d["time"]) <= 0.0:
			_back_in_lane(c)
			return
		goal = spot + way * 6.0
	elif not _sees(n, car):
		goal = _next_crumb(at, n.global_basis.z, goal)
	# Steering: slower the more it has to turn, and the wheels hold only so much.
	var to := goal - at
	var aim := angle_difference(float(d["yaw"]), atan2(to.x, to.z))
	var v: float = d["v"]
	var top := lerpf(9.0 if d["home"] else FAST, 4.5, clampf(absf(aim) / 1.3, 0.0, 1.0))
	if float(d["back"]) > 0.0:
		top = -4.0
		aim = -aim
	elif _somebody_ahead(n, v, float(c["half"]), float(c["wide"])):
		top = 0.0
	var before := v
	v = move_toward(v, top, delta * (5.5 if absf(top) > absf(v) else 10.0))
	var turn := clampf(aim * 2.6, -1.0, 1.0) * clampf(v / 5.0, -1.0, 1.0) * 1.35
	turn = clampf(turn, -10.0 / maxf(absf(v), 1.0), 10.0 / maxf(absf(v), 1.0))
	d["yaw"] = float(d["yaw"]) + turn * delta
	c["rub"] = clampf(maxf((before - v) / delta - 6.0, absf(turn * v) - 6.5) / 3.0, 0.0, 1.0)
	var step := Vector3(sin(d["yaw"]), 0, cos(d["yaw"])) * v * delta
	var hit := _touches(c, at + step, float(d["yaw"]))
	if hit == null:
		n.global_position = at + step
		d["stuck"] = float(d["stuck"]) + delta if absf(v) < 0.4 else 0.0
	else:
		if hit == car:
			_slam(c, car, v)
			v = float(d["v"])
		else:
			v = -v * 0.12
			d["back"] = 1.1
			d["stuck"] = float(d["stuck"]) + 1.2
	d["v"] = v
	n.rotation.y = d["yaw"]
	c["v"] = absf(v)
	if float(d["stuck"]) > 6.0:
		d["home"] = true
		if float(d["stuck"]) > 9.0:
			_back_in_lane(c)

func _sees(n: Node3D, car: CharacterBody3D) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(n.global_position + Vector3(0, 1.1, 0), car.global_position + Vector3(0, 1.1, 0), 1, [car.get_rid(), game.player.get_rid(), _body(n)])
	return n.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _body(n: Node3D) -> RID:
	for k in n.get_children():
		if k is AnimatableBody3D:
			return k.get_rid()
	return RID()

## The way the player went, from the piece that is nearest.
func _next_crumb(at: Vector3, ahead: Vector3, otherwise: Vector3) -> Vector3:
	var best := -1
	var near := 30.0
	for i in crumbs.size():
		var far := crumbs[i].distance_to(at)
		if far < near:
			near = far
			best = i
	if best < 0:
		return otherwise
	for i in range(best, crumbs.size()):
		if crumbs[i].distance_to(at) > 6.0 and (crumbs[i] - at).dot(ahead) > -4.0:
			return crumbs[i]
	return otherwise

## People on foot always make it brake, whoever they are.
func _somebody_ahead(n: Node3D, v: float, half: float, wide: float) -> bool:
	var way := n.global_basis.z
	var need := half + 1.6 + v * v / 16.0
	for o: Node3D in game.crowd.around(n.global_position) + game.crowd.around(n.global_position + way * 8.0):
		var to: Vector3 = o.global_position - n.global_position
		if o.visible and to.dot(way) > 0.0 and to.dot(way) < need and absf(to.dot(n.global_basis.x)) < wide + 0.7:
			return true
	if game.rides.mode != "drive":
		var to: Vector3 = game.player.global_position - n.global_position
		return to.dot(way) > 0.0 and to.dot(way) < need and absf(to.dot(n.global_basis.x)) < wide + 0.7
	return false

func _touches(c: Dictionary, at: Vector3, yaw: float) -> Node3D:
	var size: Vector3 = Car.SIZE[c["kind"]]
	shape.size = Vector3(size.x * 0.94, maxf(size.y - 0.55, 0.4), size.z * 0.98)
	query.transform = Transform3D(Basis(Vector3.UP, yaw), at + Vector3(0, 0.55 + shape.size.y / 2.0, 0))
	query.exclude = [_body(c["node"]), game.player.get_rid()]
	var found: Node3D = null
	for h: Dictionary in game.get_world_3d().direct_space_state.intersect_shape(query, 6):
		var o: Node3D = h["collider"]
		if o == game.rides.car:
			return o
		if o is RigidBody3D and o.mass < 60.0:
			o.apply_central_impulse((o.global_position - at).normalized() * minf(o.mass, 20.0) * 3.0)
			continue
		found = o
	return found

## The blow against the player's vehicle. Both feel it.
func _slam(c: Dictionary, car: CharacterBody3D, v: float) -> void:
	var d: Dictionary = c["chase"]
	var n: Node3D = c["node"]
	var to := (car.global_position - n.global_position) * Vector3(1, 0, 1)
	var way := n.global_basis.z * signf(v)
	var closing: float = (way * absf(v) - car.velocity).dot(to.normalized())
	d["v"] = v * 0.4 if v > 0.0 else 0.0
	if closing < 2.0 or float(d["cool"]) > 0.0:
		return
	d["cool"] = 1.2
	d["rams"] = int(d["rams"]) + 1
	d["back"] = 0.9
	var weights: Dictionary = game.city.breakage.WEIGHT
	var share := clampf(sqrt(float(weights.get(c["kind"], 1300.0)) / float(weights.get(car.spec["model"], 1300.0))), 0.4, 1.5)
	var at := n.global_position + way * float(c["half"]) + Vector3(0, 0.75, 0)
	car.shoved(way * minf(closing * 0.5 * share, 5.0), at)
	car.take(closing * 0.45 * share, car.to_local(at))
	var wreck: Node = game.city.wreck
	wreck.crumple(car, car.hull.to_local(at), minf(closing * 0.018 * share, 0.22), closing * 0.45 * share)
	wreck.dent(n, c, n.to_local(at), closing * 0.5)
	wreck._glass(at, closing * 0.5)
	game.city.body.shake(clampf(closing / 14.0, 0.2, 0.9))
	game.sound.play("crash", at, 0.0, randf_range(0.9, 1.1))
	if closing > 9.0:
		game.city.body.hurt((closing - 8.0) * 1.6, "the crash")
	if car.two_wheels() and closing > 6.0:
		game.rides.thrown_off(way * closing * 0.5 + Vector3(0, 2.2, 0))

## Back to where the traffic drives. What is left of the way over it makes good while it rolls.
func _back_in_lane(c: Dictionary) -> void:
	var n: Node3D = c["node"]
	var at := n.global_position
	var yaw := n.rotation.y
	chasing.erase(c)
	c.erase("chase")
	c["mood"] = "wary"
	c["mood_time"] = 20.0
	c["rub"] = 0.0
	c["aside"] = 0.0
	c["drift"] = 0.0
	c["passing"] = {}
	var l := Roads.nearest_lane(at)
	if l.is_empty():
		return
	var v: float = maxf(0.0, c["v"])
	game.world.traffic.place_car(c, l[0], l[1], l[2])
	c["v"] = minf(v, 5.0)
	var off := (at - n.global_position) * Vector3(1, 0, 1)
	var turn := angle_difference(n.rotation.y, yaw)
	if off.length() < 7.0 and absf(turn) < 1.4:
		c["knock"] = [off, turn]
		game.world.traffic._put(c)

# --- People ------------------------------------------------------------------

## How somebody takes a blow: "fight", "run" or "call". Always the same for the same person, but nobody is brave when badly hurt.
func of(n: Node3D) -> String:
	if always in ["fight", "run", "call"]:
		return always
	var id: String = game.actions.id_of(n)
	var h := absi(hash("nerve" + id)) % 100
	if game.city.harm.health(n) < 45.0:
		return "run"
	if game.actions.female(n):
		return "fight" if h < 15 else ("call" if h < 50 else "run")
	return "fight" if h < 42 else ("call" if h < 60 else "run")

## Away from the player, by the pavements, and out of breath after a while.
func run(n: Node3D, help := false, away := Vector3.INF) -> void:
	if n.has_meta("down") or n.has_meta("dead") or n.has_meta("dying"):
		return
	n.busy = false
	n.rest_pose = ""
	n.anim.speed_scale = 1.0
	var line: Array = ["Help! Somebody call the police!", "Stop them! Did you all see that?"] if help else ["Leave me alone!", "I want no trouble!", "Fear Allah!", "Get away from me!"]
	if away == Vector3.INF:
		game.hud.show_toast("%s: \"%s\"" % [Names.short(n), line.pick_random()], 3.0)
	if not n.has_meta("calm_pace"):
		n.set_meta("calm_pace", n.pace)
	n.pace = 4.3 * n.tall / 1.75
	var paths: RefCounted = game.crowd.paths
	var from: Vector3 = game.player.global_position if away == Vector3.INF else away
	var here: int = paths.nearest(n.position)
	var best := here
	var most := -INF
	for i: int in paths.corners.size():
		var p: Vector3 = paths.corner(i)
		var off := p.distance_to(n.position)
		if off > 18.0 and off < 70.0:
			var good := p.distance_to(from) - off * 0.4 + rng.randf() * 12.0
			if (p - n.position).normalized().dot((from - n.position).normalized()) > 0.3:
				good -= 40.0  # Not past the one they run from.
			if good > most:
				most = good
				best = i
	var way: Array = paths.route(paths.corner(here), paths.corner(best))
	way.push_front([paths.corner(here), null])
	if way.size() > 1 and (way[0][0] - n.position).dot(from - n.position) > 0.0 and way[0][0].distance_to(n.position) > 2.0:
		way.pop_front()
	n.go(way)
	n.strayed = true
	if help:
		get_tree().create_timer(4.0, false).timeout.connect(func() -> void:  # Out of reach first, and then the phone.
			if is_instance_valid(n) and not n.has_meta("down") and not n.has_meta("dead") and n != game.fight.foe:
				if n.has_meta("calm_pace"):
					n.pace = n.get_meta("calm_pace")
					n.remove_meta("calm_pace")
				n.busy = false
				game.city.mind.wronged(n, "assault"))
	get_tree().create_timer(rng.randf_range(11.0, 16.0), false).timeout.connect(func() -> void:
		if is_instance_valid(n) and n.has_meta("calm_pace"):
			n.pace = n.get_meta("calm_pace")
			n.remove_meta("calm_pace"))
