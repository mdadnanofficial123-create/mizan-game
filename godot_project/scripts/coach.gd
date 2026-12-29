extends Node3D
## The bus ride, from the stop to the other stop, without a dark screen: the bus comes, one gets in by the front door, walks to a
## seat, rides, gets up and steps out. This is the one owner of `phase`. While one waits nobody is held: whoever walks off has missed it.
## It also seats the passengers of all buses and trains near the player.

const Roads := preload("res://scripts/world/roads.gd")
const Streets := preload("res://scripts/world/streets.gd")
const Panels := preload("res://scripts/world/panels.gd")
const Aisle := preload("res://scripts/world/aisle.gd")
const Passenger := preload("res://scripts/world/passenger.gd")
const Postures := preload("res://scripts/world/postures.gd")
const Look := preload("res://scripts/world/character_look.gd")
const Kit := preload("res://scripts/world/kit.gd")
const PATIENCE := 50.0  # Seconds one waits at the most.
const AWAY := 14.0  # Metres from the stop: whoever is farther off has missed it.
const RIDERS := {"bus": 5, "train": 6}
const SEEN := 60.0  # Metres up to which one sees somebody behind a pane.

var game: Node3D
var rides: Node3D
var player: CharacterBody3D
var phase := ""  # "", "wait", "in", "ride" or "out"
var skip := false
var outside := false  # Looks at the bus from outside.
var bus := {}
var guests := {}  # Vehicle: the people who sit in it.
var tick := 1.0
var made := 0

func setup(r: Node3D) -> void:
	rides = r
	game = r.game
	player = r.player
	process_physics_priority = 20  # After the traffic has moved.

# --- The ride ----------------------------------------------------------------

func take(id: String) -> void:
	var from: Dictionary = rides.at_stop(id)
	var line: int = from.get("line", 2)
	var to: Dictionary = await rides._choose_place("Number %d bus" % line, "Where are you going?" + (" A ride costs 1 coin." if GameState.explore else ""), from)
	if to.is_empty():
		return
	var paid := false
	if GameState.explore:
		paid = GameState.spend(1)
		if not paid:
			game.hud.show_toast("You have no coin for the bus. The driver looks at you, and nods towards a seat.")
			GameState.city["bus_kindness"] = true
		if int(to.get("line", 2)) != line:
			await rides.quick_trip(Streets.stop_place(to), 14.0)
			game.hud.comment("%s. You changed buses once and shared a bench with a man and his melons." % to["name"])
			return
	bus = _next_bus(line, from)
	if bus.is_empty():  # No bus of this line on the road: the trip is told instead of shown.
		await rides.quick_trip(Streets.stop_place(to), 14.0)
		game.hud.comment("%s. You thank the driver." % to["name"])
		return
	if not await _wait(line, from):
		bus = {}
		if paid:
			GameState.coins += 1
			GameState.stats_changed.emit()
		return
	if not await _get_on():
		return
	game.hud.show_lines("", "Number %d to %s" % [line, to["name"]], "E skips the ride. R looks from outside")
	var time := 0.0
	while phase == "ride" and not _stands_at(to) and not skip and time < 240.0:
		await get_tree().physics_frame
		time += get_physics_process_delta_time()
	if phase != "ride":
		return
	if not _stands_at(to):
		await game.hud.fade_to(1.0)
		_stop_at(to)
		await get_tree().physics_frame
		player.spring_arm.cut()
		game.hud.fade_to(0.0)
	await _get_off()
	game.hud.comment("%s. You thank the driver." % to["name"])

func _stands_at(s: Dictionary) -> bool:
	return bus["served"] == s["id"] and float(bus["dwell"]) > 0.0

func _stop_at(s: Dictionary) -> void:
	rides._stop_at(bus, s, 6.0)

## How far this bus has to go to a stop, along its line.
func _to_go(c: Dictionary, s: Dictionary) -> float:
	var way: Array[Vector2i] = c["way"]
	var i := way.find(c["a"])
	if i < 0 or way[(i + 1) % way.size()] != c["b"]:
		return INF
	var far := -float(c["s"])
	for k in way.size() + 1:
		var a := way[(i + k) % way.size()]
		var b := way[(i + k + 1) % way.size()]
		if a == s["a"] and b == s["b"] and far + float(s["s"]) > -0.4:
			return far + float(s["s"])
		far += Roads.length(a, b)
	return INF

func _next_bus(line: int, s: Dictionary) -> Dictionary:
	var best := {}
	var least := INF
	for c: Dictionary in rides.traffic.cars:
		if c["bus"] and int(c["line"]) == line and not c.has("chase") and not c.has("ruined") and is_instance_valid(c["node"]) and _to_go(c, s) < least:
			least = _to_go(c, s)
			best = c
	return best

## The bus is set on the road out of sight, not too far before the stop, and drives there by itself.
func _send(s: Dictionary) -> void:
	if _to_go(bus, s) < 90.0 or game.crowd.watched(bus["node"].global_position):
		return
	var way: Array[Vector2i] = bus["way"]
	var i := -1
	for k in way.size():
		if way[k] == s["a"] and way[(k + 1) % way.size()] == s["b"]:
			i = k
	if i < 0:
		return
	var at := float(s["s"]) - 34.0
	for k in 4:
		var a := way[posmod(i - k, way.size())]
		var b := way[posmod(i - k + 1, way.size())]
		if k > 0:
			at = minf(at + Roads.length(a, b), Roads.length(a, b) - 12.0)
		while at > 4.0:
			var p := Roads.lane(a, b, at)
			if p.distance_to(player.global_position) > 34.0 and not game.crowd.watched(p) and rides.traffic.room_at(a, b, at, 14.0):
				rides.traffic.place_car(bus, a, b, at)
				bus["v"] = 7.0
				(bus["node"] as Node3D).reset_physics_interpolation()
				return
			at -= 9.0

func _wait(line: int, s: Dictionary) -> bool:
	phase = "wait"
	skip = false
	var stop := Streets.stop_place(s)
	if not _stands_at(s):
		_send(s)
		game.hud.show_lines("", "The number %d is on its way" % line, "E: do not wait. Walk off, and it goes without you")
	var time := 0.0
	while not (_stands_at(s) and float(bus["v"]) < 0.1):
		await get_tree().physics_frame
		time += get_physics_process_delta_time()
		if player.down or not is_instance_valid(bus["node"]) or bus.has("ruined") or player.global_position.distance_to(stop) > AWAY:
			phase = ""
			game.hud.hide_lines()
			game.hud.show_toast("You did not wait for the bus.")
			return false
		if skip or time > PATIENCE:
			await game.hud.fade_to(1.0)
			_stop_at(s)
			await get_tree().physics_frame
			game.hud.fade_to(0.0)
			break
	game.hud.hide_lines()
	return true

func _get_on() -> bool:
	var n: Node3D = bus["node"]
	phase = "in"
	skip = false
	outside = false
	rides.mode = "bus"
	rides.seat = bus
	bus["rider"] = true
	player.set_frozen(true)
	if game.city.on:
		game.city.arms.put_away()
	player.spring_arm.spare((n.find_children("*", "AnimatableBody3D", true, false)[0] as CollisionObject3D).get_rid())
	if not Passenger.can(player.model, "bus") or not Panels.split(n, "bus"):
		await game.hud.fade_to(1.0)
		player.get_node("CollisionShape3D").set_deferred("disabled", true)
		Postures.take(player.model, Passenger.seated(player.model, "bus", Passenger.PLACES["bus"]["seat"])[1], 0.0)
		_sits()
		await game.hud.fade_to(0.0)
		return phase == "ride"
	_see_gate()
	var before: Vector3 = Passenger.PLACES["bus"]["before"]
	var opens := Aisle.swing(n, "bus", 1.0, 0.8)
	game.sound.play("slide", n.global_position, -4.0, 0.9)
	await rides._walk_round(n, n.to_global(before), -1.0, 1.16, 4.6)
	if phase != "in":
		return false
	player.face(player.global_position + n.global_basis.x)
	player._play("idle")
	if opens and opens.is_running():
		await opens.finished
	var ground := n.to_local(player.global_position).y
	await Passenger.enter(player.model, n, "bus", ground, rides._goes_along(n, Passenger.PLACES["bus"]["seat"] + Vector3(0, 0.645, 0), Passenger.seconds(Passenger.IN["bus"]) + 1.0))
	if phase != "in":
		return false
	Aisle.swing(n, "bus", 0.0, 0.8)
	game.sound.play("slide", n.global_position, -6.0, 0.8)
	_sits()
	return true

func _sits() -> void:
	phase = "ride"
	bus["dwell"] = 1.0
	_see()

func _get_off() -> void:
	var n: Node3D = bus["node"]
	phase = "out"
	game.hud.hide_lines()
	if not Passenger.can(player.model, "bus") or not Panels.split(n, "bus"):
		await game.hud.fade_to(1.0)
		_on_foot(n.to_global(Passenger.PLACES["bus"]["before"] - Vector3(0.12, 0, 0)), n.rotation.y - PI / 2.0)
		await game.hud.fade_to(0.0)
		return
	_see_gate()
	Aisle.swing(n, "bus", 1.0, 0.8)
	game.sound.play("slide", n.global_position, -4.0, 0.9)
	var to: Vector3 = n.to_global(Vector3(-1.76, 0, 3.89))
	to.y = rides._ground_under(to)
	await Passenger.leave(player.model, n, "bus", n.to_local(to).y, rides._goes_along(n, n.to_local(to), Passenger.seconds(Passenger.OUT["bus"]) + 1.0))
	if phase != "out":
		return
	var gone := bus
	_on_foot(player.model.global_position, player.model.global_rotation.y)
	gone["dwell"] = maxf(float(gone["dwell"]), 1.6)
	_shut(n)

func _shut(n: Node3D) -> void:
	await get_tree().create_timer(0.5, false).timeout
	if is_instance_valid(n):
		game.sound.play("slide", n.global_position, -6.0, 0.8)
		await Aisle.swing(n, "bus", 0.0, 0.8).finished
	if is_instance_valid(n):
		Panels.join(n)

## On the own feet again, here, without a jump: the body stays as the last picture showed it.
func _on_foot(at: Vector3, turn: float) -> void:
	bus["rider"] = false
	bus = {}
	phase = ""
	rides.seat = {}
	rides.mode = ""
	stand(player, at, turn)

static func stand(p: CharacterBody3D, at: Vector3, turn: float) -> void:
	var before: Transform3D = p.alive.sk.global_transform
	Passenger.Strides.let_go(p.model)
	p.alive.feet_on = true
	Postures.release(p.model)
	p.global_position = at
	p.velocity = Vector3.ZERO
	p.model.position = Vector3.ZERO
	p.model.rotation = Vector3(0, turn, 0)
	p.anim.speed_scale = 1.0
	p.anim.play("idle", 0.0)
	p.alive.rebase(before)
	p.reset_physics_interpolation()
	p.get_node("CollisionShape3D").set_deferred("disabled", false)
	p.spring_arm.settle()
	p.set_frozen(false)

## Off the bus at once, wherever it is: after a faint, or when the bus is gone.
func let_go() -> void:
	if phase in ["", "wait"]:
		phase = ""
		return
	var n: Node3D = bus["node"]
	var to := player.global_position
	if is_instance_valid(n):
		to = n.to_global(Vector3(-1.9, 0, 3.89))
		to.y = rides._ground_under(to)
	game.hud.hide_lines()
	_on_foot(to, player.model.global_rotation.y)

func _physics_process(delta: float) -> void:
	if phase in ["in", "ride", "out"]:
		if not is_instance_valid(bus["node"]):
			let_go()
		elif phase == "ride":
			carry(player, bus["node"], "bus")
		else:
			bus["dwell"] = maxf(float(bus["dwell"]), 1.2)
	tick -= delta
	if tick <= 0.0:
		tick = 0.25
		_fill()

## The player goes with the seat.
static func carry(p: CharacterBody3D, on: Node3D, kind: String) -> void:
	p.global_position = on.to_global(Passenger.PLACES[kind]["seat"] + Vector3(0, Passenger.PLACES[kind]["floor"], 0))
	Passenger.hold(p.model, on, kind)

func _unhandled_input(event: InputEvent) -> void:
	if phase == "" or event.is_echo():
		return
	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		skip = true
	elif event.is_action_pressed("handle") and phase == "ride":
		get_viewport().set_input_as_handled()
		outside = not outside
		_see()

# --- The picture -------------------------------------------------------------

## From the pavement: the door and whoever goes in or comes out.
func _see_gate() -> void:
	var n: Node3D = bus["node"]
	player.spring_arm.leave("inside")
	player.spring_arm.leave("coach")
	player.spring_arm.ask("door", {"of": n, "as_long": func() -> bool: return is_instance_valid(n) and phase in ["in", "out"],
		"at": func() -> Vector3: return n.get_global_transform_interpolated() * Vector3(-1.5, 0.25, 3.5),
		"yaw": n.rotation.y - PI * 0.80, "pitch": -0.12, "turn": 0.8, "far": 4.2})

func _see() -> void:
	var n: Node3D = bus["node"]
	var here := func() -> bool: return is_instance_valid(n) and phase == "ride"
	player.spring_arm.leave("inside")
	player.spring_arm.leave("coach")
	if outside:
		player.spring_arm.ask("coach", {"far": 10.0, "up": 2.8, "yaw": n.rotation.y + PI, "pitch": -0.22, "turn": 0.0, "at": func() -> Vector3: return n.get_global_transform_interpolated().origin,
			"behind": func() -> float: return n.rotation.y + PI, "of": n, "as_long": here})
	else:
		player.spring_arm.ask("inside", {"of": n, "at": func() -> Vector3: return n.get_global_transform_interpolated() * Vector3(0.06, 2.10, 0.98), "along": n, "yaw": n.rotation.y + PI - 0.20,
			"pitch": -0.20, "turn": 0.0, "as_long": here})
	player.spring_arm.cut()

# --- The other passengers ----------------------------------------------------

## People sit in the buses and in the middle carriage of the trains near by. One is made at a time, and only out of sight.
func _fill() -> void:
	var here := player.global_position
	for n: Variant in guests.keys():
		if not is_instance_valid(n):
			for m: Variant in guests[n]:  # Whoever was taken out of the picture does not go with the bus by themselves.
				if is_instance_valid(m):
					m.queue_free()
			guests.erase(n)
		elif (n as Node3D).global_position.distance_to(here) > 190.0:
			for m: Node3D in guests[n]:
				m.queue_free()
			guests.erase(n)
		else:  # Too far off to be seen through a window: they need not be carried along.
			var near: bool = (n as Node3D).global_position.distance_to(here) < SEEN + 20.0
			for m: Node3D in guests[n]:
				if near and m.get_parent() == null:
					n.add_child(m)
				elif not near and m.get_parent() != null and m.process_mode == Node.PROCESS_MODE_DISABLED:
					n.remove_child(m)
	var all := []
	for c: Dictionary in rides.traffic.cars:
		if c["bus"] and not c.has("ruined") and not c.has("chase") and is_instance_valid(c["node"]):
			all.append([c["node"], "bus"])
	if game.city.on and game.city.trains:
		for t: Dictionary in game.city.trains.trains:
			all.append([t["cars"][1], "train"])
	all.sort_custom(func(a: Array, b: Array) -> bool: return a[0].global_position.distance_squared_to(here) < b[0].global_position.distance_squared_to(here))
	for v: Array in all:
		var n: Node3D = v[0]
		var far := n.global_position.distance_to(here)
		if far > 170.0 or (guests.get(n, []) as Array).size() >= RIDERS[v[1]] or (far < SEEN and game.crowd.watched(n.global_position)):
			continue
		_seat_one(n, v[1])
		return

func _seat_one(n: Node3D, kind: String) -> void:
	var there: Array = guests.get_or_add(n, [])
	var places := Passenger.seats(kind)
	var k := there.size()
	made += 1
	# They look like somebody who walks about in the city already: that body is sewn, so a new passenger costs neither time nor memory.
	var like: Node3D = game.crowd.strangers[(made * 7) % game.crowd.strangers.size()].model
	if like.get_meta("kind") == "child":
		return
	var m := Look.person(like.get_meta("kind"), like.get_meta("look"))
	n.add_child(m)
	Passenger.sit(m, kind, places[(k * 4 + n.get_index()) % places.size()])
	var body := (m.get_meta("skeleton") as Node).get_node("Body") as MeshInstance3D
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Kit.fade_far(body, SEEN, 8.0)
	m.get_meta("alive").feet_on = false
	there.append(m)
	await get_tree().create_timer(0.3, false).timeout
	if is_instance_valid(m):  # Seated. From here on it is a still figure behind a window: no breathing, no glances, no work.
		m.get_meta("alive").active = false
		m.get_node("AnimationPlayer").active = false
		m.process_mode = Node.PROCESS_MODE_DISABLED
