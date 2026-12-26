extends Node3D
## Getting around: the bicycle, the bus, a lift from Father, and driving the family car.

const Kit := preload("res://scripts/world/kit.gd")
const Roads := preload("res://scripts/world/roads.gd")
const Streets := preload("res://scripts/world/streets.gd")
const DriveCar := preload("res://scripts/world/drive_car.gd")
const Interactable := preload("res://scripts/interactable.gd")

const BIKE_HOME := Vector3(-10.4, 0, -7.4)
const CAR_HOME := Vector3(-21.0, 0.02, -7.1)

var game: Node3D
var player: CharacterBody3D
var traffic: Node3D
var mode := ""  # "", "bike", "bus", "lift" or "drive"
var bike: Node3D
var bike_spot: Area3D
var car: CharacterBody3D
var car_spot: Area3D
var seat := {}  # The vehicle in the traffic that carries the player.
var skip := false
var leaving: Array[Dictionary] = []
var mouse_rest := 0.0

func setup(g: Node3D) -> void:
	game = g
	player = g.player
	traffic = g.world.traffic
	bike = _build_bike()
	add_child(bike)
	bike_spot = _spot("bicycle", 1.4, func() -> String: return "" if game.busy or mode != "" else "Ride the bicycle", func() -> void: ride_bike())
	car = DriveCar.new()
	car.traffic = traffic
	car.people = func() -> Array: return game.crowd.everyone().filter(func(n: Node3D) -> bool: return n.visible).map(func(n: Node3D) -> Array: return [n.global_position, 0.3])
	car.ran_red.connect(func() -> void: game.hud.show_toast("That light was red. People crossing trust you to stop."))
	add_child(car)
	car_spot = _spot("car", 2.6, _car_prompt, func() -> void: game._guard(_use_car))
	player.got_off.connect(func() -> void: leave_bike())
	park_all()

func _spot(id: String, radius: float, prompt: Callable, use: Callable) -> Area3D:
	var s := Interactable.new()
	s.place_id = id
	s.radius = radius
	s.minor = true
	s.prompt_source = prompt
	s.used.connect(func(_s: Area3D) -> void: use.call())
	add_child(s)
	return s

## Everything is back at home in the morning.
func park_all() -> void:
	if mode == "bike":
		leave_bike()
	bike.position = BIKE_HOME
	bike.rotation = Vector3(0, PI / 2, 0.12)
	car.position = CAR_HOME
	car.rotation.y = -PI / 2
	car.show_car(true)

func adult() -> bool:
	return GameState.explore or GameState.age() >= 18

# --- Bicycle -----------------------------------------------------------------

func _build_bike() -> Node3D:
	var b := Node3D.new()
	var paint := Kit.mat(Color("c2453c"), 0.35)
	var dark := Kit.mat(Color("22252a"), 0.6)
	var steel := Kit.mat(Color("b9bec2"), 0.3)
	for z: float in [-0.42, 0.42]:
		var wheel := Node3D.new()
		wheel.name = "Back" if z < 0.0 else "Front"
		wheel.position = Vector3(0, 0.24, z)
		b.add_child(wheel)
		var tyre := TorusMesh.new()
		tyre.inner_radius = 0.205
		tyre.outer_radius = 0.24
		tyre.rings = 22
		tyre.ring_segments = 6
		Kit.put(wheel, tyre, dark).rotation.z = PI / 2.0
		for i in 6:
			var a := TAU * i / 6.0
			Kit.limb(wheel, Vector3.ZERO, Vector3(0, cos(a), sin(a)) * 0.21, 0.005, 0.005, steel, 4)
	var crank := Vector3(0, 0.26, -0.06)
	var saddle := Vector3(0, 0.56, -0.16)
	var head := Vector3(0, 0.6, 0.28)
	for t: Array in [[crank, saddle], [crank, head], [saddle - Vector3(0, 0.06, 0), head], [Vector3(0, 0.24, -0.42), crank], [Vector3(0, 0.24, -0.42), saddle - Vector3(0, 0.06, 0)], [Vector3(0, 0.24, 0.42), head]]:
		Kit.limb(b, t[0], t[1], 0.018, 0.018, paint, 7)
	Kit.limb(b, head, head + Vector3(0, 0.12, -0.02), 0.014, 0.014, steel, 6)
	Kit.limb(b, head + Vector3(-0.22, 0.12, -0.05), head + Vector3(0.22, 0.12, -0.05), 0.014, 0.014, dark, 6)
	Kit.blob(b, saddle + Vector3(0, 0.03, 0), Vector3(0.07, 0.03, 0.12), dark, 9)
	Kit.box(b, Vector3(0.24, 0.12, 0.16), head + Vector3(0, 0.02, 0.16), Kit.mat(Color("a98a5c")))
	var pedals := Node3D.new()
	pedals.name = "Pedals"
	pedals.position = crank
	b.add_child(pedals)
	for s: float in [-1.0, 1.0]:
		Kit.limb(pedals, Vector3(s * 0.05, 0, 0), Vector3(s * 0.05, s * 0.09, 0), 0.01, 0.01, steel, 5)
		Kit.box(pedals, Vector3(0.08, 0.02, 0.06), Vector3(s * 0.09, s * 0.09, 0), dark)
	return b

func ride_bike() -> void:
	if mode != "" or game.busy:
		return
	mode = "bike"
	bike.reparent(player.model, false)
	bike.position = Vector3.ZERO
	bike.rotation = Vector3.ZERO
	player.global_position = bike_spot.global_position
	player.mount(bike)
	game.hud.show_toast("WASD to ride, Shift to go faster, E to get off.")

func leave_bike() -> void:
	if mode != "bike":
		return
	mode = ""
	player.dismount()
	var turn: float = player.model.rotation.y
	bike.reparent(self, false)
	bike.scale = Vector3.ONE * (1.0 if player.anim == null else player.bike_size())
	bike.global_position = player.global_position + Vector3(0, -player.global_position.y, 0) + Vector3(0.55, 0, 0).rotated(Vector3.UP, turn)
	bike.rotation = Vector3(0, turn, 0.12)

# --- Bus ---------------------------------------------------------------------

func at_stop(id: String) -> Dictionary:
	for s: Dictionary in Streets.STOPS:
		if s["id"] == id:
			return s
	return {}

func _choose_place(title: String, text: String, from: Dictionary) -> Dictionary:
	var places := Streets.STOPS.filter(func(s: Dictionary) -> bool: return s != from)
	var pick: int = await game.popup.ask(title, text, places.map(func(s: Dictionary) -> String: return s["name"]) + ["Stay here"])
	return {} if pick >= places.size() else places[pick]

func take_bus(id: String) -> void:
	var from := at_stop(id)
	var to := await _choose_place("Number 2 bus", "Where are you going?", from)
	if to.is_empty():
		return
	await game.hud.fade_to(1.0)
	var bus := {}
	for c: Dictionary in traffic.cars:
		if c["bus"]:
			bus = c
			break
	_stop_at(bus, from, 2.5)
	_board(bus, "bus")
	await game.hud.fade_to(0.0)
	game.hud.show_lines("", "Number 2 to " + str(to["name"]), "E skips the ride")
	var time := 0.0
	while not (bus["served"] == to["id"] and bus["dwell"] > 0.0) and not skip and time < 240.0:
		await get_tree().physics_frame
		time += get_physics_process_delta_time()
	if bus["served"] != to["id"]:
		await game.hud.fade_to(1.0)
		_stop_at(bus, to, 6.0)
	bus["dwell"] = maxf(bus["dwell"], 3.0)
	await _get_out(Streets.stop_place(to))
	game.hud.show_toast("%s. You thank the driver." % to["name"])

func _stop_at(c: Dictionary, s: Dictionary, wait: float) -> void:
	traffic.clear_spot(s["a"], s["b"], s["s"], c)
	traffic.place_car(c, s["a"], s["b"], s["s"])
	c["served"] = s["id"]
	c["dwell"] = wait

func _board(c: Dictionary, how: String) -> void:
	seat = c
	mode = how
	skip = false
	c["rider"] = true
	player.set_frozen(true)
	player.visible = false
	player.get_node("CollisionShape3D").set_deferred("disabled", true)
	var body: CollisionObject3D = c["node"].find_children("*", "AnimatableBody3D", true, false)[0]
	player.spring_arm.add_excluded_object(body.get_rid())
	player.spring_arm.spring_length = 10.0 if how == "bus" else 7.0
	player.yaw = c["node"].rotation.y + PI
	player.pitch = -0.35

func _get_out(at: Vector3) -> void:
	await game.hud.fade_to(1.0)
	game.hud.hide_lines()
	seat["rider"] = false
	seat = {}
	mode = ""
	player.global_position = at + Vector3(0, 0.1, 0)
	player.visible = true
	player.get_node("CollisionShape3D").set_deferred("disabled", false)
	player.spring_arm.spring_length = player.zoom
	player.set_frozen(false)
	await game.hud.fade_to(0.0)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		mouse_rest = 1.5
	if not event.is_action_pressed("interact") or event.is_echo():
		return
	if mode in ["bus", "lift"]:
		get_viewport().set_input_as_handled()
		skip = true
	elif mode == "drive" and absf(car.speed) < 1.5:
		get_viewport().set_input_as_handled()
		_stop_driving()

# --- Car ---------------------------------------------------------------------

func _car_prompt() -> String:
	if game.busy or mode != "" or not car.visible:
		return ""
	return "Drive the car" if adult() else "Ask Father for a lift"

func _use_car() -> void:
	if adult():
		_drive()
		return
	var father: Node3D = game.people["father"]
	if not father.visible or father.global_position.distance_to(car.global_position) > 55.0:
		game.hud.show_toast("Father has walked to the market with the keys. Ask him when he is back.")
		return
	var to := await _choose_place("Father", "\"Bismillah. Seat belt first. Where to?\"", {})
	if to.is_empty():
		return
	await game.hud.fade_to(1.0)
	var lane := Roads.nearest_lane(car.global_position)
	if lane[0] == to["a"] and lane[1] == to["b"]:
		await _get_out_near(to)
		return
	car.show_car(false)
	traffic.clear_spot(lane[0], lane[1], lane[2])
	var c: Dictionary = traffic.add_car("car", Color("4f7a8c"), lane[0], lane[1], lane[2])
	var way := Roads.route(lane[0], lane[1], to["a"], to["b"])
	c["next"] = way[1]
	c["route"] = way.slice(2)
	c["goal"] = to["s"]
	father.busy = true
	father._show(false)
	_board(c, "lift")
	await game.hud.fade_to(0.0)
	game.hud.show_lines("", "Father drives you to " + str(to["name"]), "E skips the ride")
	var time := 0.0
	while not c["arrived"] and not skip and time < 240.0:
		await get_tree().physics_frame
		time += get_physics_process_delta_time()
	if not c["arrived"]:
		await game.hud.fade_to(1.0)
		traffic.clear_spot(to["a"], to["b"], to["s"], c)
		traffic.place_car(c, to["a"], to["b"], to["s"])
	await _get_out(Streets.stop_place(to))
	father.busy = false
	father._show(true)
	c["goal"] = -1.0
	c["route"] = []
	c["arrived"] = false
	c["next"] = traffic._choose(c)
	c["dwell"] = 2.0
	leaving.append(c)
	game.hud.show_toast("Father waves. \"Walk back with good company, or take the bus.\"")

func _get_out_near(to: Dictionary) -> void:
	player.global_position = Streets.stop_place(to) + Vector3(0, 0.1, 0)
	await game.hud.fade_to(0.0)

func _drive() -> void:
	mode = "drive"
	car.driving = true
	player.set_frozen(true)
	player.visible = false
	player.get_node("CollisionShape3D").set_deferred("disabled", true)
	player.spring_arm.add_excluded_object(car.get_rid())
	player.yaw = car.rotation.y + PI
	player.pitch = -0.3
	player.spring_arm.spring_length = 6.5
	game.hud.show_toast("W and S to drive, A and D to steer, Space to brake. Stop, then E to get out. The car brakes for people.", 7.0)

func _stop_driving() -> void:
	for off: Vector3 in [Vector3(1.6, 0, 0.3), Vector3(-1.6, 0, 0.3), Vector3(0, 0, -3.0), Vector3(0, 0, 3.0)]:
		var at: Vector3 = car.global_position + car.basis * off + Vector3(0, 0.1, 0)
		var q := PhysicsShapeQueryParameters3D.new()
		var ball := SphereShape3D.new()
		ball.radius = 0.35
		q.shape = ball
		q.transform.origin = at + Vector3(0, 0.8, 0)
		if get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			car.driving = false
			mode = ""
			player.global_position = at
			player.visible = true
			player.get_node("CollisionShape3D").set_deferred("disabled", false)
			player.spring_arm.spring_length = player.zoom
			player.set_frozen(false)
			return
	game.hud.show_toast("There is no room to open the door here.")

func _physics_process(delta: float) -> void:
	mouse_rest = maxf(mouse_rest - delta, 0.0)
	bike_spot.global_position = player.global_position if mode == "bike" else bike.global_position
	car_spot.global_position = car.global_position
	if mode == "bike" and game.world.is_indoors(player.global_position):
		leave_bike()
		game.hud.show_toast("The bicycle stays outside.")
	if not seat.is_empty():
		player.global_position = seat["node"].position + Vector3(0, 0.6, 0)
		_follow_behind(seat["node"].rotation.y, delta)
	elif mode == "drive":
		player.global_position = car.global_position + Vector3(0, 0.4, 0)
		if absf(car.speed) > 1.0:
			_follow_behind(car.rotation.y, delta)
	for c in leaving.duplicate():
		if c["node"].position.distance_to(player.global_position) > 60.0:
			leaving.erase(c)
			traffic.remove_car(c)
			car.show_car(true)

## The camera swings back behind the vehicle when the mouse is still.
func _follow_behind(turn: float, delta: float) -> void:
	if mouse_rest <= 0.0:
		player.yaw = lerp_angle(player.yaw, turn + PI, minf(1.0, delta * 2.0))
