extends Node3D
## Getting around: the bicycle, the bus, a lift from Father, and driving the family car.

const Wheel := preload("res://scripts/world/wheel.gd")
const Saddle := preload("res://scripts/world/saddle.gd")
const ClimbIn := preload("res://scripts/world/climb_in.gd")
const Aisle := preload("res://scripts/world/aisle.gd")
const Kit := preload("res://scripts/world/kit.gd")
const Roads := preload("res://scripts/world/roads.gd")
const Streets := preload("res://scripts/world/streets.gd")
const Marks := preload("res://scripts/world/tyre_marks.gd")
const Fumes := preload("res://scripts/systems/fumes.gd")
const DriveCar := preload("res://scripts/world/drive_car.gd")
const Car := preload("res://scripts/world/car.gd")
const Interactable := preload("res://scripts/interactable.gd")

const BIKE_HOME := Vector3(-10.4, 0, -7.4)
const CAR_HOME := Vector3(-21.0, 0.02, -7.1)

var game: Node3D
var player: CharacterBody3D
var traffic: Node3D
var saddle: RefCounted  # What the player sits on astride, or is getting on or off, see saddle.gd.
var mode := ""  # "", "bike", "bus", "lift" or "drive"
var bike: Node3D
var bike_spot: Area3D
var bike_shape: CollisionShape3D  # Stops people while the bicycle stands by itself.
var car: CharacterBody3D  # The one being driven, or the family car.
var car_spot: Area3D
## Moments of the recorded ways in and out, in seconds of the clip.
const IN := 0.55
const IN_OPEN := 1.7  # The door is open already.
const IN_SAT := 3.35
const OUT := 0.6
const OUT_DONE := 4.3
const STILL_OUT := 2.0  # Until then both feet are on the ground, and one can still change one's mind.
const ON_FEET := 2.85  # Out and upright; the rest is shutting the door.
const PACE := 1.5
const CLOSER := 0.15  # The recorded car was wider than ours: this much nearer at the start.
const HANDLE := Vector3(0.05, 0.85, -0.85)  # On the driver's door, from its hinge.
const PULL := Vector3(-0.08, 0.80, -0.60)

var fleet: Array[CharacterBody3D] = []
var speed_seen := 0.0
var seat := {}  # The vehicle in the traffic that carries the player.
var skip := false
var marks := Marks.new()
var trample := preload("res://scripts/world/trample.gd").new()
const Panels := preload("res://scripts/world/panels.gd")
var stepping := false  # Getting in or out.
var step_began := 0
var backs := false  # A step or E while getting in or out: one thinks better of it, or walks off at once. The door stays as it is then.
var ajar := preload("res://scripts/world/ajar.gd").new()
var leaving: Array[Dictionary] = []

func setup(g: Node3D) -> void:
	game = g
	player = g.player
	traffic = g.world.traffic
	add_child(marks)
	trample.game = g
	add_child(trample)
	ajar.game = g
	add_child(ajar)
	var fumes := Fumes.new()
	fumes.name = "Fumes"
	fumes.game = game
	add_child(fumes)
	bike = _build_bike()
	add_child(bike)
	bike_spot = _spot("bicycle", 1.4, func() -> String: return "" if game.busy or mode != "" else "Ride the bicycle", func() -> void: ride_bike())
	car = new_car({})
	car_spot = _spot("car", 2.6, _car_prompt, func() -> void: game._guard(_use_car))
	player.got_off.connect(func() -> void: get_off_bike())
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

## A vehicle in the world. `state` is its entry in the garage of the open city.
func new_car(state: Dictionary) -> CharacterBody3D:
	var c := DriveCar.new()
	if not state.is_empty():
		c.spec = game.city.garage.kinds[state["kind"]]
		c.state = state
		c.dress(Color(state["color"]))
	c.traffic = traffic
	c.water = game.world.water_at
	c.splashed.connect(func() -> void: game.sound.play("splash", c.global_position, 6.0, 0.7))
	c.people = func() -> Array: return game.crowd.everyone().filter(func(n: Node3D) -> bool: return n.visible).map(func(n: Node3D) -> Array: return [n.global_position, 0.3, not GameState.explore or game.actions.is_child(n)])
	c.road_grip = func() -> float: return game.weather.grip()
	c.ground_at = game.world.ground.at
	c.landed.connect(func(force: float) -> void: game.sound.play("thud", null, clampf(force - 5.0, -6.0, 4.0), 0.7))
	c.worn_out.connect(func(part: String) -> void:
		game.hud.show_toast({"steering": "The steering pulls to one side. The garage can set it straight.", "gearbox": "The gears grind. The garage should look at them.", "lamps": "A lamp is broken.", "glass": "The windows are gone. The garage can put in new ones."}[part], 4.0)
		if part == "glass":
			game.city.breakage.burst(c.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 1.2, 0.3)), Vector3(1.4, 0.5, 1.8), c.basis.z * c.speed * 0.5, 60)
			game.sound.play("bottle", c.global_position, 8.0, 1.25))
	c.ran_red.connect(func() -> void:
		game.hud.show_toast("That light was red. People crossing trust you to stop.")
		if GameState.explore:
			game.city.law.offence("red_light"))
	c.crashed.connect(func(force: float) -> void:
		game.sound.play("bump")
		if GameState.explore:
			game.city.law.crashed(c, force))
	c.ticked.connect(func(on: bool) -> void: game.sound.play("click", null, -9.0, 1.25 if on else 1.05))
	c.sliding.connect(func() -> void: game.sound.play("slide" if c.off_road else "skid"))
	add_child(c)
	c.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	fleet.append(c)
	return c

## Everything is back at home in the morning.
func park_all() -> void:
	if mode == "bike":
		leave_bike()
	if player.anim:
		bike.scale = Vector3.ONE * player.bike_size()
	bike.position = BIKE_HOME
	bike.rotation = Vector3(0, PI / 2, 0.12)
	if not GameState.explore:
		car.position = CAR_HOME
		car.rotation.y = -PI / 2
	car.show_car(true)

func adult() -> bool:
	return GameState.explore or GameState.age() >= 18

# --- Bicycle -----------------------------------------------------------------

func _build_bike() -> Node3D:
	# The frame, the fork and the wheels are modelled in Blender. wheels.gd turns what turns.
	var b := Node3D.new()
	var dark := Kit.mat(Color("22252a"), 0.6)
	var steel := Kit.mat(Color("b9bec2"), 0.3)
	var all := Car.parts("bicycle")
	var wheels := Car.Wheels.new()
	wheels.name = "Wheels"
	wheels.kind = "bicycle"
	b.add_child(wheels)
	for id: String in all:
		var mi := MeshInstance3D.new()
		mi.mesh = all[id][0]
		mi.transform = all[id][1]
		mi.material_override = Car.paint(Color("a83a32"))
		if id.begins_with("wheel"):
			wheels.add(mi, mi.mesh.get_aabb().size.y / 2.0)
			continue
		if id == "steer":
			wheels.bar = mi
		b.add_child(mi)
	var pedals := Node3D.new()
	pedals.name = "Pedals"
	pedals.position = Vector3(0, 0.26, -0.06)
	b.add_child(pedals)
	for s: float in [-1.0, 1.0]:
		Kit.limb(pedals, Vector3(s * 0.05, 0, 0), Vector3(s * 0.05, s * 0.09, 0), 0.01, 0.01, steel, 5)
		Kit.box(pedals, Vector3(0.08, 0.02, 0.06), Vector3(s * 0.09, s * 0.09, 0), dark)
	var solid := StaticBody3D.new()
	bike_shape = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.26, 0.76, 1.3)
	bike_shape.shape = box
	bike_shape.position.y = 0.39
	solid.add_child(bike_shape)
	b.add_child(solid)
	return b

func ride_bike() -> void:
	if mode != "" or game.busy or stepping:
		return
	mode = "bike"
	game.hud.show_place("Nasim Classic", "Bicycle")
	bike.scale = Vector3.ONE * player.bike_size()
	bike_shape.disabled = true
	var s := Saddle.new(player.model, bike, "bicycle", player.bike_size())
	if Saddle.can(player.model, "bicycle") and player.global_position.distance_to(bike.global_position) < 4.0 and not await _climb_on(s, bike, 0.3, 0.9):
		return
	if saddle == null:  # No room on either side, or it is too far for the way there to be seen.
		saddle = s
		player.set_frozen(false)
		player.global_position = bike.global_position
		player.model.rotation = Vector3(0, bike.global_rotation.y, 0)
		s.sit()
	player.model.position = Vector3.ZERO
	bike.reparent(player.model, false)
	bike.position = Vector3.ZERO
	bike.rotation = Vector3.ZERO
	player.get_node("CollisionShape3D").set_deferred("disabled", false)
	player.set_frozen(false)
	player.mount(bike, saddle)
	game.hud.comment("WASD to ride, Shift to go faster, E to get off.")

## Brakes, puts a foot down, swings the leg back and leaves it on its stand.
func get_off_bike() -> void:
	if mode != "bike" or stepping:
		return
	player.halts = true
	while mode == "bike" and player.ride and (player.ride_speed > 0.1 or player.saddle.down < 0.9):
		await get_tree().physics_frame
	if mode != "bike" or player.ride == null:
		return
	var s: RefCounted = saddle
	if not _free_side(s, bike, false):
		leave_bike()
		return
	_put_bike(player.global_position, player.model.rotation.y, player.model.rotation.z)
	player.ride = null
	player.set_frozen(true)
	if await _climb_off(s, bike):
		mode = ""
		bike_shape.set_deferred("disabled", false)

func _put_bike(at: Vector3, turn: float, lean: float) -> void:
	bike.reparent(self, false)
	bike.scale = Vector3.ONE * player.bike_size()
	bike.global_position = Vector3(at.x, _ground_under(at), at.z)
	bike.rotation = Vector3(0, turn, lean)
	bike.reset_physics_interpolation()

## Off the bicycle at once, wherever and however: a fall, a faint, a door.
func leave_bike() -> void:
	if mode != "bike":
		return
	mode = ""
	stepping = false
	var turn: float = player.model.rotation.y
	if player.ride:
		var own: Array[RID] = [(bike_shape.get_parent() as StaticBody3D).get_rid()]
		var aside := player.global_position
		for x: float in [0.55, -0.55]:  # Beside them, unless a wall or a vehicle stands there.
			if _room_at(player.global_position + Vector3(x, 0, 0).rotated(Vector3.UP, turn), own.duplicate()):
				aside += Vector3(x, 0, 0).rotated(Vector3.UP, turn)
				break
		_put_bike(aside, turn, -0.12)
	_unsaddle()
	player.dismount()
	player.Postures.release(player.model)
	player.model.position = Vector3.ZERO
	player.model.rotation = Vector3(0, turn, 0)
	player.get_node("CollisionShape3D").set_deferred("disabled", false)
	player.set_frozen(false)
	bike_shape.set_deferred("disabled", false)

# --- On and off a saddle -----------------------------------------------------

func _unsaddle() -> void:
	if saddle:
		saddle.let_go()
	saddle = null

## Whoever is thrown sits on nothing any more, and gets on nothing any more.
func off_saddle() -> void:
	if mode == "bike":
		leave_bike()
	elif saddle and stepping:
		stepping = false
		_unsaddle()
		if mode == "drive":
			release(player.global_position)
		else:
			_stand_up()
			player.get_node("CollisionShape3D").set_deferred("disabled", false)
			player.set_frozen(false)

## The nearer side, or the other one where a wall is in the way. False when there is no room at all.
func _free_side(s: RefCounted, on: Node3D, before: bool) -> bool:
	var own: Array[RID] = []
	for b: Node in [on, on.get_parent()] + on.find_children("*", "CollisionObject3D", true, false):
		if b is CollisionObject3D:
			own.append((b as CollisionObject3D).get_rid())
	# The side one stands on already; the left where that says nothing.
	var near := -1.0 if before and (on.global_transform.affine_inverse() * player.global_position).x < -0.1 else (1.0 if before else float(s.side))
	for side: float in [near, -near]:
		s.side = side
		if _room_at(s.beside() if before else s.off_at(), own):
			return true
	return false

## Walks to its side and gets on. True also when there is no room for that; then `saddle` is null.
func _climb_on(s: RefCounted, on: Node3D, wide: float, half: float, first := Callable()) -> bool:
	if not _free_side(s, on, true):
		return true
	stepping = true
	backs = false
	step_began = Engine.get_physics_frames()
	saddle = s
	var how := mode
	s.going = func() -> bool: return saddle == s and mode == how
	player.set_frozen(true)
	player.spring_arm.spare(car.get_rid())
	var to: Vector3 = s.beside()
	to.y = player.global_position.y
	await _walk_round(on, to, s.side, wide, half)
	if not s.going.call():
		return false
	if first.is_valid():
		player._play("idle")
		player.face(on.global_position)
	if first.is_valid() and not await first.call() or backs and not first.is_valid():
		stepping = false
		_unsaddle()
		if mode == "bike":
			mode = ""
			bike_shape.set_deferred("disabled", false)
		player._play("idle")
		player.get_node("CollisionShape3D").set_deferred("disabled", false)
		player.set_frozen(false)
		return false
	if not s.going.call():
		return false
	if on.get_parent() is DriveCar and on.get_parent().fallen != 0.0:  # It lies on its side: first it is set up.
		player.face(on.global_position)
		player.act("heave" if player.anim.has_animation("heave") else "pick_up")
		await on.get_parent().lift_up(1.1)
		if not s.going.call():
			return false
	var from := player.global_position
	var seat_ := Vector3.ZERO if how == "bike" else Vector3(0, 0.24, 0) - on.global_basis.z * 0.2  # Where the player is counted as being, as in _physics_process.
	if not await s.get_on(func(k: float) -> void:
			var x := smoothstep(0.0, 1.0, k)
			_carry_player(from.lerp(on.global_position + seat_, x))):
		return false
	stepping = false
	return true

## Off it, and onto the own feet beside it. False when something came between.
func _climb_off(s: RefCounted, on: Node3D) -> bool:
	stepping = true
	step_began = Engine.get_physics_frames()
	var how := mode
	s.going = func() -> bool: return saddle == s and mode == how
	var from := player.global_position
	var to: Vector3 = s.off_at()
	to.y = _ground_under(to)
	if not await s.get_off(func(k: float) -> void:
			_carry_player(from.lerp(to, smoothstep(0.0, 1.0, k)))):
		return false
	stepping = false
	var before: Transform3D = player.alive.sk.global_transform
	var turn: float = s.off_turn()
	player.alive.flow(0.3)
	_unsaddle()
	if mode == "drive":
		release(to)
	else:
		player.dismount()
		player.Postures.release(player.model)
		player.model.position = Vector3.ZERO
		player.global_position = to
		player.get_node("CollisionShape3D").set_deferred("disabled", false)
		player.set_frozen(false)
	player.model.rotation = Vector3(0, turn, 0)
	_let_by(on)
	player.anim.play("idle", 0.0)
	player.alive.rebase(before)
	player.reset_physics_interpolation()
	return true

## Whoever has just got off stands so close to the machine that it would push them away. It lets them be until they have walked off.
func _let_by(on: Node3D) -> void:
	var solid: Node = on.get_parent() if on.get_parent() is PhysicsBody3D else on.find_children("*", "PhysicsBody3D", true, false)[0]
	player.add_collision_exception_with(solid)
	player.spring_arm.spare((solid as PhysicsBody3D).get_rid())
	while is_instance_valid(on) and saddle == null and player.global_position.distance_to(on.global_position) < 1.0:
		await get_tree().create_timer(0.2, false).timeout
	if is_instance_valid(solid):
		player.remove_collision_exception_with(solid)
		if mode == "":
			player.spring_arm.settle()

## The player goes along under a body that is led by something else.
func _carry_player(at: Vector3) -> void:
	var keep: Transform3D = player.model.global_transform
	player.global_position = at
	player.model.global_transform = keep

## After the vehicle has moved: whoever sits on it goes with it, hands on the bar, and at a stop one foot goes down.
func ride_along(delta: float) -> void:
	if mode == "drive" and not stepping and saddle and is_instance_valid(car) and not is_instance_valid(car.tumbling):
		car.leans = -saddle.side * saddle.rest_tilt() * smoothstep(0.0, 1.0, saddle.down)
		saddle.ride(delta, absf(car.speed) < 0.7 and Input.get_action_strength("move_forward") < 0.1)

func _saddle_of(c: CharacterBody3D) -> RefCounted:
	var s := Saddle.new(player.model, c.hull, c.spec["model"])
	s.leans = func(by: float) -> void: c.leans = by
	return s

# --- Bus ---------------------------------------------------------------------

func at_stop(id: String) -> Dictionary:
	for s: Dictionary in Streets.STOPS:
		if s["id"] == id:
			return s
	return {}

func _choose_place(title: String, text: String, from: Dictionary) -> Dictionary:
	var places := Streets.STOPS.filter(func(s: Dictionary) -> bool: return s != from)
	if GameState.explore:
		var i: int = await game.sheet.open(title, text, places.map(func(s: Dictionary) -> Dictionary: return {"text": s["name"], "note": "Line %d" % int(s.get("line", 2)) + ("" if from.is_empty() or s.get("line", 2) == from.get("line", 2) else ", change on the way")}))
		return {} if i < 0 else places[i]
	var pick: int = await game.popup.ask(title, text, places.map(func(s: Dictionary) -> String: return s["name"]) + ["Stay here"], game.popup.LAST)
	return {} if pick >= places.size() else places[pick]

func take_bus(id: String) -> void:
	var from := at_stop(id)
	var line: int = from.get("line", 2)
	var to := await _choose_place("Number %d bus" % line, "Where are you going?" + (" A ride costs 1 coin." if GameState.explore else ""), from)
	if to.is_empty():
		return
	if GameState.explore:
		if not GameState.spend(1):
			game.hud.show_toast("You have no coin for the bus. The driver looks at you, and nods towards a seat.")
			GameState.city["bus_kindness"] = true
		if int(to.get("line", 2)) != line:
			await quick_trip(Streets.stop_place(to), 14.0)
			game.hud.comment("%s. You changed buses once and shared a bench with a man and his melons." % to["name"])
			return
	await game.hud.fade_to(1.0)
	var bus := {}
	for c: Dictionary in traffic.cars:
		if c["bus"] and int(c["line"]) == line:
			bus = c
			break
	if bus.is_empty():  # No bus of this line on the road: the trip is told instead of shown.
		await quick_trip(Streets.stop_place(to), 14.0)
		game.hud.comment("%s. You thank the driver." % to["name"])
		return
	_stop_at(bus, from, 2.5)
	_board(bus, "bus")
	await game.hud.fade_to(0.0)
	game.hud.show_lines("", "Number %d to %s" % [line, to["name"]], "E skips the ride")
	var time := 0.0
	while not (bus["served"] == to["id"] and bus["dwell"] > 0.0) and not skip and time < 240.0:
		await get_tree().physics_frame
		time += get_physics_process_delta_time()
	if bus["served"] != to["id"]:
		await game.hud.fade_to(1.0)
		_stop_at(bus, to, 6.0)
	bus["dwell"] = maxf(bus["dwell"], 3.0)
	await _get_out(Streets.stop_place(to))
	game.hud.comment("%s. You thank the driver." % to["name"])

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
	player.model.visible = false
	player.get_node("CollisionShape3D").set_deferred("disabled", true)
	var body: CollisionObject3D = c["node"].find_children("*", "AnimatableBody3D", true, false)[0]
	player.spring_arm.spare(body.get_rid())
	var n: Node3D = c["node"]
	player.spring_arm.ask("coach", {"far": 10.0 if how == "bus" else 5.6, "up": 2.8 if how == "bus" else 1.7, "yaw": n.rotation.y + PI, "pitch": -0.22, "turn": 0.0,
		"at": func() -> Vector3: return n.get_global_transform_interpolated().origin, "behind": func() -> float: return n.rotation.y + PI,
		"of": n, "as_long": func() -> bool: return is_instance_valid(n) and mode == how})
	player.spring_arm.cut()

func _get_out(at: Vector3) -> void:
	await game.hud.fade_to(1.0)
	game.hud.hide_lines()
	seat["rider"] = false
	seat = {}
	mode = ""
	player.global_position = Vector3(at.x, _ground_under(at), at.z)
	player.model.visible = true
	player.get_node("CollisionShape3D").set_deferred("disabled", false)
	player.spring_arm.settle()
	player.set_frozen(false)
	await game.hud.fade_to(0.0)

func _unhandled_input(event: InputEvent) -> void:
	if stepping and Engine.get_physics_frames() - step_began > 15 and not event.is_echo() and ["interact", "move_left", "move_right", "move_forward", "move_back"].any(func(a: String) -> bool: return event.is_action_pressed(a)):
		backs = true
	if mode == "bike" and event.is_action_pressed("horn") and not event.is_echo():
		game.sound.play("bell")
	if mode == "drive" and not event.is_echo() and _lamp_key(event):
		get_viewport().set_input_as_handled()
		return
	if not event.is_action_pressed("interact") or event.is_echo():
		return
	if mode in ["bus", "lift"]:
		get_viewport().set_input_as_handled()
		skip = true
	elif mode == "drive" and not stepping and not is_instance_valid(car.tumbling) and absf(car.speed) < (4.0 if car.has_node("Burning") or car.flood > 0.0 else 1.5):
		get_viewport().set_input_as_handled()
		get_out()
	elif mode == "drive" and not stepping and not is_instance_valid(car.tumbling):
		holding = 0.001
		game.hud.show_toast("Too fast to get out. Slow down, or hold %s to jump." % preload("res://scripts/controls.gd").named("interact"), 1.6)

## The switches of the lamps in the vehicle that is driven. True when the key was one of them.
func _lamp_key(event: InputEvent) -> bool:
	if event.is_action_pressed("rudder"):
		car.indicate(1)
	elif event.is_action_pressed("push"):
		car.indicate(-1)
	elif event.is_action_pressed("hazard"):
		car.switch_hazard()
	elif event.is_action_pressed("lights"):
		car.switch_lights()
	else:
		return false
	return true

# --- Car ---------------------------------------------------------------------

func _car_prompt() -> String:
	if game.busy or mode != "" or not car.visible or stepping or is_instance_valid(car.tumbling):
		return ""
	if car.over:
		return "Push it back onto its wheels"
	return "Drive the %s" % str(car.spec.get("name", "car")).to_lower() if adult() else "Ask Father for a lift"

func _use_car() -> void:
	if car.over:
		await game.city.rollover.set_up(car)
		return
	if adult():
		await get_in()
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

## Which door the driver takes: [name, its side, how far it can open], or empty when none opens. The other one when the first is
## bent shut or stands against a wall.
func _door() -> Array:
	var kind: String = car.spec["model"]
	var first := Panels.drivers_door(kind)
	if kind in ClimbIn.OPEN and Wheel.recorded(player.model, kind):
		return ["", 1.0, 0.0]
	if first == "":
		return []
	var lost: Dictionary = car.state.get("lost", {})
	for id: String in [first, "door_fr" if first == "door_fl" else "door_fl"]:
		if str(lost.get(id, "")) == "hang":
			continue
		var side := 1.0 if id == "door_fl" else -1.0
		var rest: Transform3D = Panels.Car.parts(kind + "_parts")[id][1]
		var hinge: Vector3 = car.to_global(rest.origin + Vector3(0, 0.9, 0))
		var most := 1.0
		var own: Array[RID] = [car.get_rid(), player.get_rid()]
		var there := Panels.part(Panels.model(car), id)
		if there and there.has_node("Solid"):  # It stands open already and is not in its own way.
			own.append((there.get_node("Solid") as StaticBody3D).get_rid())
		for k: float in [1.0, 0.8, 0.6, 0.45]:
			var tip: Vector3 = hinge + car.global_basis * (Vector3(0, 0, -1).rotated(Vector3.UP, -side * 1.12 * k) * 1.05)
			var ray := PhysicsRayQueryParameters3D.create(hinge + car.global_basis.x * side * 0.12, tip, 1, own)
			most = k
			if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
				break
			most = 0.0
		if most > 0.0:
			return [id, side, most]
	return []

## Beside the driver's door, in the city.
func _at_door(side: float) -> Vector3:
	var hinge: Vector3 = Panels.Car.parts(car.spec["model"] + "_parts")["door_fl"][1].origin
	return car.to_global(Vector3(side * (float(car.spec["wide"]) + 0.55), 0, hinge.z - 1.0))

## Walks to a place beside the vehicle, round the front or the back of it when they stand on the other side.
func _walk_round(c: Node3D, to: Vector3, side: float, wide := -1.0, half := -1.0) -> void:
	if wide < 0.0:
		wide = float(c.spec["wide"])
		half = float(c.spec["half"])
	var way: Array[Vector3] = []
	var here := c.global_transform.orthonormalized().affine_inverse() * player.global_position
	if here.x * side < wide * 0.8:
		var end := (half + 0.6) * (1.0 if here.z > 0.0 else -1.0)
		if absf(here.z) < half + 0.3:
			way.append(c.global_transform.orthonormalized() * (Vector3(signf(here.x) * (wide + 0.6), 0, end)))
		way.append(c.global_transform.orthonormalized() * (Vector3(side * (wide + 0.6), 0, end)))
	way.append(to)
	player.get_node("CollisionShape3D").set_deferred("disabled", true)
	# One way with round corners, that begins and ends gently. Leg after leg at full pace, the body jerked at every corner and stop.
	var path := PackedVector3Array([player.global_position])
	for p in way:
		path.append(Vector3(p.x, player.global_position.y, p.z))
	var curve := Curve3D.new()
	curve.bake_interval = 0.05
	for p in path:
		curve.add_point(p)
	var far := curve.get_baked_length()
	if far < 0.08:
		return
	player._play("walk")
	var gone := 0.0
	var pace := 0.0
	var step := 1.0 / Engine.physics_ticks_per_second
	var spin := 0.0
	while gone < far - 0.002 and is_instance_valid(c):
		pace = minf(minf(pace + step * 9.0, 2.6), 0.12 + sqrt(2.0 * 6.0 * (far - gone)))
		gone = minf(far, gone + pace * step)
		var round_ := minf(0.4, minf(gone, far - gone))
		var at := Vector3.ZERO
		for i in 7:
			at += curve.sample_baked(gone + round_ * (i - 3) / 3.0) / 7.0
		var on := at - player.global_position
		if Vector2(on.x, on.z).length() > 0.004:
			var by := angle_difference(player.model.rotation.y, atan2(on.x, on.z))
			spin = move_toward(spin, clampf(by * 11.0, -8.0, 8.0), step * 70.0)
			player.model.rotation.y += spin * step
		player.global_position = at
		player.anim.speed_scale = clampf(pace / 2.6, 0.4, 1.0)
		await get_tree().physics_frame
	player.anim.speed_scale = 1.0

## The front door of a bus: which can be used when there is room before it.
func _gate_free(c: Node3D) -> bool:
	return Aisle.can(player.model, c.spec["model"]) and not c.over and c.flood <= 0.2 and not c.state.get("burnt", false) and not c.has_node("Burning") \
		and _room_at(c.to_global(Aisle.before(c.spec["model"]))) and Panels.split(Panels.model(c), c.spec["model"])

## The camera and all who ask for the player go along evenly from here to `to` (a place in the space of the vehicle), while the
## steps carry the body. Whoever drives is counted as being in the middle of the vehicle, so it ends or begins there.
func _goes_along(c: Node3D, to: Vector3, seconds: float) -> Callable:
	var from := c.to_local(player.global_position)
	var begun := Engine.get_physics_frames()
	return func() -> void:
		if not is_instance_valid(c):
			return
		var k := float(Engine.get_physics_frames() - begun) / Engine.physics_ticks_per_second / seconds
		var keep: Transform3D = player.model.global_transform
		player.global_position = c.to_global(from.lerp(to, smoothstep(0.0, 1.0, k)))
		player.model.global_transform = keep

## In through the front door, up the step and across to the seat.
func _board_front(c: Node3D, first: Callable) -> void:
	var kind: String = c.spec["model"]
	stepping = true
	player.set_frozen(true)
	player.spring_arm.spare(c.get_rid())
	var ground := player.global_position.y
	var step: Vector3 = Aisle.before(kind)
	_see_door(c, signf(step.x), step.z)
	await _walk_round(c, c.to_global(step), -1.0)
	player.face(player.global_position + c.global_basis.x)
	player._play("idle")
	var made := Panels.model(c)
	if not Aisle.is_open(made, kind):
		game.sound.play("car_door_open", c.global_position)
		await Aisle.swing(made, kind, 1.0).finished
	if is_instance_valid(c) and mode == "":
		game.sound.later("car_door_close", 3.4)
		await Aisle.enter(player.model, c.hull, made, kind, c.hull.to_local(Vector3(c.global_position.x, ground, c.global_position.z)).y, _goes_along(c, Vector3(0, 0.4, 0), Aisle.ENTERS))
	var stays: bool = await first.call() if first.is_valid() and mode == "" and is_instance_valid(c) else true
	stepping = false
	if mode != "" or not is_instance_valid(c):
		_stand_up()
		player.set_frozen(false)
		return
	car = c
	_drive(true)
	Panels.join(made)
	if not stays:
		get_out()

## Up from the seat and out by the front door.
func _leave_front(c: Node3D) -> void:
	var kind: String = c.spec["model"]
	var made := Panels.model(c)
	stepping = true
	c.speed = 0.0
	c.driving = false
	var step: Vector3 = Aisle.before(kind)
	_see_door(c, signf(step.x), step.z)
	Wheel.let_go(player.model)
	game.sound.play("car_door_open", c.global_position)
	var spot: Vector3 = c.to_global(Aisle.before(kind) + Vector3(-0.12, 0, 0))
	spot.y = _ground_under(spot)
	await Aisle.leave(player.model, c.hull, made, kind, c.hull.to_local(spot).y, _goes_along(c, c.to_local(spot), Aisle.LEAVES))
	if is_instance_valid(c) and mode == "drive" and car == c:
		_let_down(player.model.global_position, player.model.global_rotation.y)
	stepping = false
	if is_instance_valid(made):
		await Aisle.swing(made, kind, 0.0).finished
	if is_instance_valid(made) and not stepping and mode == "":
		game.sound.play("car_door_close", c.global_position)
		Panels.join(made)

func _ground_under(at: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.9, 0), at - Vector3(0, 0.6, 0), 1, [player.get_rid(), car.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit["position"].y if hit else at.y

## Out of a recorded way into standing on one's own feet, without a jump: the body stays where the last picture showed it.
func _let_down(at: Vector3, turn: float) -> void:
	var sk: Skeleton3D = player.alive.sk
	var before := sk.global_transform
	release(at)
	player.model.rotation.y = turn
	player.alive.rebase(before)
	player.reset_physics_interpolation()

## To the door, hand on the handle, it swings open, in, and shut again. Vehicles without doors are simply mounted.
func get_in(opened := false, first := Callable()) -> void:
	if stepping or mode != "":
		return
	var c := car
	if Aisle.has(c.spec["model"]) and _gate_free(c):
		await _board_front(c, first)
		return
	if Saddle.has(c.spec["model"]) and Saddle.can(player.model, c.spec["model"]) and c.flood <= 0.2 and not c.state.get("burnt", false) and not c.over:
		var s := _saddle_of(c)
		if not await _climb_on(s, c.hull, float(c.spec["wide"]), float(c.spec["half"]), first):
			return
		if saddle == s:
			car = c
			_drive(true)
			return
	var door := _door()
	if door.is_empty() or c.flood > 0.2 or c.state.get("burnt", false) or (door[0] != "" and not Panels.split(Panels.model(c), c.spec["model"])):
		if first.is_valid():
			stepping = true
			var goes: bool = await first.call()
			stepping = false
			if not goes:
				return
		_drive()
		return
	stepping = true
	backs = false
	step_began = Engine.get_physics_frames()
	player.set_frozen(true)
	player.spring_arm.spare(c.get_rid())
	if not opened and door[0] != "" and ajar.open_of(Panels.model(c), door[0]) > 0.6:
		opened = true  # Left open before.
	if opened and door[0] != Panels.drivers_door(c.spec["model"]):  # That one cannot be used, so the other one has to be opened first.
		opened = false
	var side: float = door[1]
	_see_door(c, side)
	var kind: String = c.spec["model"]
	var begins := IN_OPEN if opened or door[0] == "" else IN
	var seat_clip := Wheel.clip_root(player.model, kind, "car_in", IN_SAT) if side > 0.0 and Wheel.recorded(player.model, kind) else Vector3.INF
	var aside := maxf(0.0, float(c.spec["wide"]) + 0.16 - seat_clip.x - 0.64) if door[0] == "" and seat_clip != Vector3.INF else 0.0
	var to := _at_door(side) if door[0] != "" else c.to_global(Vector3(float(c.spec["wide"]) + 0.55, 0, 0.1))
	if seat_clip != Vector3.INF:
		var start := Wheel.hips_at(player.model, "car_in", begins)
		var spot := c.to_global((seat_clip + start.origin * player.model.scale - Vector3(CLOSER - aside, 0, 0)) * Vector3(1, 0, 1))
		spot.y = player.global_position.y
		if _room_at(spot):
			to = spot
		else:
			seat_clip = Vector3.INF
	to.y = player.global_position.y
	await _walk_round(c, to, side)
	var made := Panels.model(c)
	var leaf := Panels.part(made, door[0])
	if backs and not first.is_valid():
		_think_better(c, made, door, float(leaf.get_meta("open", 0.0)) if leaf else 0.0)
		return
	if seat_clip != Vector3.INF and (leaf or door[0] == ""):
		await _step_in(c, made, leaf, door, seat_clip, begins, opened, aside, not first.is_valid())
		if mode == "" and not stepping:  # Thought better of it.
			return
		var stays: bool = await first.call() if first.is_valid() and mode == "" and is_instance_valid(c) else true
		stepping = false
		if mode != "" or not is_instance_valid(c):
			_stand_up()
			player.set_frozen(false)
			return
		car = c
		_drive(true)
		Panels.join(made)
		if not stays:
			get_out()
		return
	if door[0] == "":  # Something is in the way of the recorded steps.
		stepping = false
		if first.is_valid():
			stepping = true
			var goes: bool = await first.call()
			stepping = false
			if not goes:
				player.set_frozen(false)
				player.get_node("CollisionShape3D").set_deferred("disabled", false)
				return
		_drive()
		return
	player._play("idle")
	player.face(c.to_global(Vector3(0, 0, c.to_local(to).z + 0.2)))
	if leaf:
		player.touch(leaf.to_global(Vector3(0.05 * side, 0.85, -0.85)), 0.25)
		if not opened:
			await get_tree().create_timer(0.28, false, true).timeout
			game.sound.play("car_door_open", c.global_position)
		await Panels.swing(made, door[0], door[2], 0.01 if opened else 0.38).finished
	# One leg over the sill and the head under the roof, then down into the seat, and the other leg follows.
	var seat_at: Vector3 = Wheel.root(player.model, kind)
	player.alive.feet_on = false
	await Wheel.move(player.model, c.hull, Vector3(side * (float(c.spec["wide"]) + 0.10), minf(seat_at.y, 0.25), seat_at.z), 0.0, Wheel.half(side), 0.42).finished
	if is_instance_valid(c):
		await Wheel.move(player.model, c.hull, seat_at, 0.0, Wheel.pose(player.model, kind), 0.5, "sit_down").finished
	var goes_on: bool = await first.call() if first.is_valid() and mode == "" and is_instance_valid(c) else true
	stepping = false
	if mode != "" or not is_instance_valid(c):
		_stand_up()
		player.set_frozen(false)
		return
	car = c
	_drive()
	ajar.forget(made, door[0])
	_shut(made, door[0])
	if not goes_on:
		get_out()

## Not in after all: they stand beside the vehicle again and can walk, and the door stays as far open as it is.
func _think_better(c: CharacterBody3D, made: Node3D, door: Array, open: float) -> void:
	var at := player.global_position
	var turn: float = player.model.global_rotation.y
	var sk: Skeleton3D = player.alive.sk
	var before := sk.global_transform
	player.alive.feet_on = true
	player.Postures.release(player.model)
	player.model.position = Vector3.ZERO
	player.model.rotation = Vector3(0, turn, 0)
	player.global_position = at
	player._play("idle")
	player.alive.rebase(before)
	player.reset_physics_interpolation()
	player.get_node("CollisionShape3D").set_deferred("disabled", false)
	player.spring_arm.settle()
	player.set_frozen(false)
	stepping = false
	backs = false
	if door[0] != "" and Panels.part(made, door[0]):
		ajar.leave(c, made, door[0], open)

## As recorded: hand on the handle, the door comes open, a leg in, down into the seat, the other leg, and the door is pulled shut.
## Times are those of the clip "car_in".
func _step_in(c: Node3D, made: Node3D, leaf: Node3D, door: Array, seat: Vector3, begins: float, opened: bool, aside := 0.0, may_stop := false) -> void:
	var p := player
	var ground: float = c.hull.to_local(p.global_position).y
	var stood := p.global_position
	var kind: String = c.spec["model"]
	var stood_open := 0.95
	if opened and leaf:
		p.spring_arm.spare(Panels.solid(made, door[0], true).get_rid())
	var heard := [opened or leaf == null]  # A list, because a lambda keeps its own copy of anything simpler.
	var now := [begins]
	var step: Dictionary = ClimbIn.STEPS.get(kind, {})
	p.alive.feet_on = false
	var at := func(s: float) -> Vector3:
		var up := smoothstep(2.0, 2.42, s) * float(step.get("lift", 0.0))
		var ahead := smoothstep(2.0, 2.35, s) * (1.0 - smoothstep(2.6, 3.2, s)) * float(step.get("ahead", 0.0))
		return Vector3(seat.x - CLOSER * (1.0 - smoothstep(1.7, 2.5, s)) + aside * (1.0 - smoothstep(2.3, 3.0, s)), lerpf(ground + up, seat.y, smoothstep(2.65, IN_SAT, s)), seat.z + ahead)
	var planted := seat.x + aside + 0.64
	var climbs := ClimbIn.climb(kind, "in", p.model, ground)
	p.alive.tread = func(side: String, ankle: Vector3) -> Vector3:
		if not is_instance_valid(c):
			return ankle
		var car_: Transform3D = c.hull.global_transform.orthonormalized()
		var seen := car_.affine_inverse() * ankle
		return car_ * (climbs.at(side, now[0], seen) if climbs else ClimbIn.ankle(kind, float(c.spec["wide"]), planted, side, seen))
	var led := func(s: float) -> void:
		now[0] = s
		if not is_instance_valid(c) or (leaf != null and not is_instance_valid(leaf)):
			return
		if opened and leaf:  # It stands open already, and stays so until they sit.
			leaf.transform = Panels.pose(made, door[0], lerpf(stood_open, float(door[2]), smoothstep(begins, begins + 0.5, s)))
		elif leaf:
			if s > 1.0 and not heard[0]:
				heard[0] = true
				game.sound.play("car_door_open", c.global_position)
				p.spring_arm.spare(Panels.solid(made, door[0], true).get_rid())
			leaf.transform = Panels.pose(made, door[0], float(door[2]) * smoothstep(1.02, 1.75, s))
			_hold_leaf(leaf, HANDLE + Vector3(0, step.get("lift", 0.0), 0), s > 0.72 and s < 1.72)
		if not step.is_empty() and leaf and s > 1.85:  # Up by the handle on the inside of the door.
			_hold_leaf(leaf, PULL + Vector3(0, 0.45, 0), s < 2.7)
		elif leaf == null and ClimbIn.HOLDS.has(kind):  # By the post of the roof.
			p.alive.grip = 1.0 if s > 1.85 and s < 3.1 else 0.0
			p.alive.grips = {".L": c.hull.to_global(ClimbIn.HOLDS[kind])}
		var keep: Transform3D = p.model.global_transform
		p.global_position = stood.lerp(c.global_position + Vector3(0, 0.4, 0), smoothstep(begins + 0.4, IN_SAT, s))
		p.model.global_transform = keep
	var t := Wheel.act(p.model, c.hull, "car_in", ClimbIn.parts(kind, begins, IN_SAT, 1.76, 2.75, PACE), at, led)
	while t.is_running():
		if backs and may_stop and now[0] < STILL_OUT and is_instance_valid(c):
			t.kill()
			p.alive.tread = Callable()
			if leaf:
				_hold_leaf(leaf, HANDLE, false)
			_think_better(c, made, door, clampf(stood_open if opened else float(door[2]) * smoothstep(1.02, 1.75, now[0]), 0.0, 1.0))
			return
		await get_tree().physics_frame
	if not is_instance_valid(c) or mode != "":
		p.alive.tread = Callable()
		return
	# Sat down: the feet find the pedals while the left hand pulls the door shut, then both hands are on the wheel.
	var last := Wheel.root(p.model, kind)
	Wheel.Postures.take(p.model, Wheel.pose(p.model, kind), 0.55)
	var shut := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	shut.tween_method(func(k: float) -> void:
		if not is_instance_valid(c):
			return
		p.global_position = c.global_position + Vector3(0, 0.4, 0)
		Wheel.stand(p.model, c.hull.global_transform, seat.lerp(last, smoothstep(0.0, 1.0, k * 1.24)))
		if is_instance_valid(leaf):
			leaf.transform = Panels.pose(made, door[0], float(door[2]) * (1.0 - smoothstep(0.25, 1.0, k)))
			_hold_leaf(leaf, PULL, k > 0.08 and k < 0.82), 0.0, 1.0, 0.55)
	await shut.finished
	p.alive.tread = Callable()
	if leaf:
		_hold_leaf(leaf, PULL, false)
		leaf.set_meta("open", 0.0)
		ajar.forget(made, door[0])
		Panels.solid(made, door[0], false)
		game.sound.play("car_door_close", c.global_position)

## The left hand goes with a place on the door.
func _hold_leaf(leaf: Node3D, place: Vector3, on: bool) -> void:
	player.alive.grip = 1.0 if on else 0.0
	player.alive.grips = {".L": leaf.to_global(place)} if on and is_instance_valid(leaf) else {}

## Out as recorded, times of the clip "car_out": the door, a leg out, up, round, and the door pushed shut.
func _step_out(c: Node3D, made: Node3D, leaf: Node3D, door: Array, seat: Vector3, spot: Vector3, ends: float, aside := 0.0) -> void:
	var p := player
	var ground: float = c.hull.to_local(spot).y
	var sat := p.global_position
	c.driving = false
	Wheel.let_go(p.model)
	var heard := [false]
	var kind: String = c.spec["model"]
	var now := [OUT]
	var step: Dictionary = ClimbIn.STEPS.get(kind, {})
	if leaf:
		p.spring_arm.spare(Panels.solid(made, door[0], true).get_rid())
	var at := func(s: float) -> Vector3:
		var ahead := smoothstep(1.2, 1.7, s) * (1.0 - smoothstep(2.25, 2.7, s)) * float(step.get("ahead", 0.0))
		var y := lerpf(seat.y, ground, smoothstep(1.0, 1.75, s))
		if not step.is_empty():
			y = lerpf(lerpf(seat.y, ground + float(step["lift"]), smoothstep(1.2, 2.0, s)), ground, smoothstep(2.12, 2.5, s))
		return Vector3(seat.x + aside * smoothstep(1.0, 1.7, s), y, seat.z + ahead)
	var planted := seat.x + aside + 0.70
	var climbs := ClimbIn.climb(kind, "out", p.model, ground)
	p.alive.tread = func(side: String, ankle: Vector3) -> Vector3:
		if not is_instance_valid(c):
			return ankle
		var car_: Transform3D = c.hull.global_transform.orthonormalized()
		var seen := car_.affine_inverse() * ankle
		return car_ * (climbs.at(side, now[0], seen) if climbs else ClimbIn.ankle(kind, float(c.spec["wide"]), planted, side, seen))
	var led := func(s: float) -> void:
		now[0] = s
		if not is_instance_valid(c):
			return
		var keep: Transform3D = p.model.global_transform
		p.global_position = sat.lerp(spot, smoothstep(1.2, ends - 0.3, s))
		p.model.global_transform = keep
		if not is_instance_valid(leaf):
			return
		var open := smoothstep(0.72, 1.35, s) * (1.0 - smoothstep(3.45, 4.0, s))
		leaf.transform = Panels.pose(made, door[0], float(door[2]) * open)
		if s > 3.95 and not heard[0]:
			heard[0] = true
			game.sound.play("car_door_close", c.global_position)
		_hold_leaf(leaf, (PULL if s < 2.0 else HANDLE) + Vector3(0, step.get("lift", 0.0), 0), s < 1.3 or s > 3.4 and s < 3.98)
	var t := Wheel.act(p.model, c.hull, "car_out", ClimbIn.parts(kind, OUT, ends, 1.3, 2.6, PACE), at, led)
	var runs := false
	var free := []
	while t.is_running():
		runs = now[0] > ON_FEET and now[0] < 3.4 and leaf != null and Input.get_vector("move_left", "move_right", "move_forward", "move_back").length() > 0.3
		if runs:
			var body: Vector3 = p.model.to_global(Wheel.hips_at(p.model, "car_out", now[0]).origin)  # The model itself stays at the seat, the recording carries the body away from it.
			free = _clear_of(c, Vector3(body.x, spot.y, body.z), 1.0, 0.35)
			runs = not free.is_empty()  # Else the way out goes on until there is room to stand.
		if runs:  # Off at once: nobody shuts the door.
			t.kill()
			break
		await get_tree().physics_frame
	p.alive.tread = Callable()
	if not is_instance_valid(c):
		return
	_hold_leaf(leaf, HANDLE, false)
	if mode != "drive" or car != c:
		return
	if runs:
		_let_down(free[0], c.rotation.y + Wheel.hips_at(p.model, "car_out", now[0]).basis.get_euler().y)
		ajar.leave(c, made, door[0], float(door[2]))
		return
	_let_down(spot, c.rotation.y + Wheel.hips_at(p.model, "car_out", ends).basis.get_euler().y)

## Whether the whole body fits there, standing, with everything that is solid: also the vehicle one comes out of.
func fits(at: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var body := (player.get_node("CollisionShape3D") as CollisionShape3D).shape as CapsuleShape3D
	var room := CapsuleShape3D.new()
	room.radius = body.radius + 0.02
	room.height = maxf(room.radius * 2.0, body.height - 0.12)
	q.shape = room
	q.transform.origin = at + Vector3(0, 0.14 + room.height / 2.0, 0)  # A kerb or a sill under the feet is no wall.
	q.exclude = [player.get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

## The nearest place outwards from the vehicle, on this side, where the body stands free: [place], or empty when there is none within `most`.
func _clear_of(c: Node3D, at: Vector3, side: float, most := 0.5) -> Array:
	var way := c.global_basis.x.normalized() * side
	var k := 0.0
	while k <= most + 0.001:
		if fits(at + way * k):
			return [at + way * k]
		k += 0.05
	return []

func _room_at(at: Vector3, but: Array[RID] = []) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.28
	q.shape = ball
	q.transform.origin = at + Vector3(0, 0.9, 0)
	but.append(player.get_rid())
	q.exclude = but
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

func _shut(made: Node3D, id: String) -> void:
	if not is_instance_valid(made) or Panels.part(made, id) == null:
		return
	await Panels.swing(made, id, 0.0, 0.3).finished
	if is_instance_valid(made) and not stepping:
		Panels.join(made)

## Out again: the door opens, and falls shut behind them.
func get_out() -> void:
	var c := car
	if Aisle.has(c.spec["model"]) and _gate_free(c):
		await _leave_front(c)
		return
	if saddle and not c.over and c.flood <= 0.0 and not c.has_node("Burning") and _free_side(saddle, c.hull, false):
		c.speed = 0.0
		c.driving = false
		game.sound.motor(-1.0)
		await _climb_off(saddle, c.hull)
		return
	var door := _door()
	if door.is_empty() or c.over or c.flood > 0.0 or c.has_node("Burning") or (door[0] != "" and not Panels.split(Panels.model(c), c.spec["model"])):
		_stop_driving()
		return
	stepping = true
	var made := Panels.model(c)
	c.speed = 0.0
	_see_door(c, door[1])
	var leaf := Panels.part(made, door[0])
	if leaf:
		game.sound.play("car_door_open", c.global_position)
	if (leaf or door[0] == "") and door[1] > 0.0 and Wheel.recorded(player.model, c.spec["model"]):
		var seat := Wheel.clip_root(player.model, c.spec["model"], "car_out", OUT)
		var ends := OUT_DONE if leaf else 3.1  # No door to shut.
		var aside := maxf(0.0, float(c.spec["wide"]) + 0.16 - seat.x - 0.70) if leaf == null else 0.0
		var spot := c.to_global((seat + Vector3(aside, 0, 0) + Wheel.hips_at(player.model, "car_out", ends).origin * player.model.scale) * Vector3(1, 0, 1))
		spot.y = _ground_under(spot)  # Two centimetres too high, and the body falls and lands with bent knees.
		var clear := _clear_of(c, spot, 1.0)  # The step out is made so much longer that the body ends beside the vehicle and not in it.
		if not clear.is_empty():
			aside += clear[0].distance_to(spot)
			spot = clear[0]
			await _step_out(c, made, leaf, door, seat, spot, ends, aside)
			stepping = false
			if leaf and is_instance_valid(made) and mode == "" and ajar.open_of(made, door[0]) <= 0.0:
				Panels.solid(made, door[0], false)
				Panels.join(made)
			return
	if door[0] == "":
		stepping = false
		_stop_driving()
		return
	if Panels.part(made, door[0]):
		await Panels.swing(made, door[0], door[2], 0.32).finished
	if mode != "drive" or car != c:
		stepping = false
		_shut(made, door[0])
		return
	var at := _beside(door[1])
	if at.is_empty() or signf(c.to_local(at[0]).x) != door[1]:
		stepping = false
		_stop_driving(door[1])
	else:
		# The way in, backwards: a leg out, up under the roof, and upright.
		c.driving = false
		Wheel.let_go(player.model)
		var seat_at: Vector3 = Wheel.root(player.model, c.spec["model"])
		await Wheel.move(player.model, c.hull, Vector3(door[1] * (float(c.spec["wide"]) + 0.10), minf(seat_at.y, 0.25), seat_at.z), 0.0, Wheel.half(door[1]), 0.42).finished
		if mode == "drive" and car == c:
			await Wheel.move(player.model, c.hull, c.hull.to_local(at[0]), 0.0, player.Postures.pose("stand"), 0.42, "stand_up").finished
		stepping = false
		if mode == "drive" and car == c:
			release(at[0])
	if mode == "":
		await get_tree().create_timer(0.45, false, true).timeout
	_shut(made, door[0])

func _drive(seated := false) -> void:
	mode = "drive"
	if not seated:
		game.sound.play("car_door_open")
		game.sound.later("car_door_close", 0.55)
	game.sound.later("engine_start", 0.35 if seated else 0.9)
	if car.flood > 0.2:
		mode = ""
		game.hud.show_toast("Water in the engine, water in the seats. Only a tow truck gets this out. Call one on your phone.")
		return
	if car.state.get("burnt", false):
		mode = ""
		game.hud.show_toast("There is nothing left to drive. Call a tow truck on your phone.")
		return
	if car.over:
		game.city.rollover.upright(car)
	if car.fallen != 0.0:
		car.stand()
	car.hull.rotation = Vector3(0, 0, car.leans)  # Upright for one moment, a motorbike on the foot of its rider twitched.
	car.driving = true
	if not seated:  # It would play the standing pose for a moment.
		player.set_frozen(true)
	var open_air: bool = car.open_air()
	player.model.visible = open_air or Wheel.has(car.spec["model"])
	if open_air:
		if saddle == null:
			saddle = _saddle_of(car)
			player.model.rotation = Vector3(0, car.rotation.y, 0)
			saddle.sit()
		else:
			saddle.rest()
	player.get_node("CollisionShape3D").set_deferred("disabled", true)
	player.spring_arm.spare(car.get_rid())
	_see_vehicle()
	if car.spec.has("badge"):
		game.hud.show_place(car.spec["badge"], car.spec["name"])
	if not GameState.explore or not GameState.city.get("drove", false):
		GameState.city["drove"] = true
		game.hud.comment("W and S to drive, A and D to steer, Space to brake. Stop, then E to get out. It stops by itself only for children. Watch out for everybody else.", 7.0)

var holding := 0.0  # For so long the key has been held at speed.
var rolling: CharacterBody3D  # A vehicle whose driver has jumped out.

## The player's vehicle that moves: the one that is driven, or one that rolls on without a driver. Null when there is none.
func under_way() -> CharacterBody3D:
	if mode == "drive":
		return car
	return rolling if is_instance_valid(rolling) and rolling.alone else null

func _hold(delta: float) -> void:
	if rolling and (not is_instance_valid(rolling) or not rolling.alone):
		if is_instance_valid(rolling) and not rolling.driving and GameState.explore:
			game.city.garage.left(rolling)  # Where it came to rest.
		rolling = null
	if holding <= 0.0:
		return
	if mode != "drive" or stepping or not Input.is_action_pressed("interact"):
		holding = 0.0
		return
	holding += delta
	if holding > 0.45:
		holding = 0.0
		jump_out()

## Out of a vehicle that moves. The body keeps the speed of the vehicle and tumbles until the ground has taken it; the faster, the more it hurts.
## The vehicle rolls on by itself and hits what is in its way.
func jump_out() -> void:
	var c := car
	var made := Panels.model(c)
	var door := _door()
	var side: float = signf(door[1]) if not door.is_empty() and float(door[1]) != 0.0 else 1.0
	var out := float(c.spec["wide"]) + 0.75
	var from := c.global_position + Vector3(0, 0.9, 0)
	var free := func(s: float) -> bool:
		var q := PhysicsRayQueryParameters3D.create(from, from + c.basis.x * s * (out + 0.5), 1, [c.get_rid(), player.get_rid()])
		return get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	if not free.call(side):
		side = -side
		door = []
		if not free.call(side):
			game.hud.show_toast("There is no room to jump.")
			return
	var fast: float = c.speed
	var push: Vector3 = c.velocity * Vector3(0.9, 0, 0.9) + c.basis.x * side * 2.4 + Vector3(0, 0.7, 0)
	var id: String = str(door[0]) if not door.is_empty() else ""
	if id != "" and Panels.split(made, c.spec["model"]) and Panels.part(made, id):
		game.sound.play("car_door_open", c.global_position)
		Panels.swing(made, id, door[2], 0.16).finished.connect(func() -> void:  # Nobody shuts it behind them.
			if is_instance_valid(c) and is_instance_valid(made):
				ajar.leave(c, made, id, float(door[2])))
	release(c.global_position + c.basis.x * side * out + Vector3(0, 0.08, 0))
	# Out of the seat, folded low, and half turned to where one flies: nobody stands up first beside a rolling car.
	player.model.rotation.y = c.rotation.y + side * 0.7
	player.Postures.take(player.model, player.Postures.pose("bail"), 0.0)
	c.speed = fast
	c.alone = true
	rolling = c
	c.add_collision_exception_with(player)
	player.add_collision_exception_with(c)
	_apart(c)
	if GameState.explore:
		game.city.body.throw(push, 1.2)
		game.city.body.hurt(maxf(0.0, absf(fast) - 3.0) * 1.8, "a jump from a moving vehicle")

## The two are solid for each other again as soon as they no longer touch, however long that takes.
func _apart(c: CharacterBody3D) -> void:
	await get_tree().create_timer(0.15, false).timeout
	while is_instance_valid(c) and mode != "drive" and c.global_position.distance_to(player.global_position) < 6.0:
		c.remove_collision_exception_with(player)
		player.remove_collision_exception_with(c)
		if fits(player.global_position):
			return
		c.add_collision_exception_with(player)
		player.add_collision_exception_with(c)
		await get_tree().physics_frame
	if is_instance_valid(c):
		c.remove_collision_exception_with(player)
		player.remove_collision_exception_with(c)

## The rider leaves the motorbike without wanting to.
func thrown_off(push: Vector3) -> void:
	if mode != "drive":
		return
	var c := car
	c.speed = 0.0
	c.driving = false
	mode = ""
	game.sound.motor(-1.0)
	game.hud.meter("", 0.0)
	c.topple(signf(c.wheel) if absf(c.wheel) > 0.1 else [-1.0, 1.0].pick_random(), c.velocity * 0.5)  # It falls over, and lies there until somebody lifts it.
	player.model.rotation = Vector3(0, c.rotation.y, 0)
	_unsaddle()
	player.model.position = Vector3.ZERO
	player.global_position = c.global_position + Vector3(0, 0.3, 0)
	player.get_node("CollisionShape3D").set_deferred("disabled", false)
	player.spring_arm.settle()
	if GameState.explore:
		game.city.garage.left(c)
	player.Postures.release(player.model)
	c.add_collision_exception_with(player)
	player.add_collision_exception_with(c)
	_apart(c)
	game.city.body.throw(push, 1.6)
	game.city.body.hurt(push.length() * 2.2, "a fall from the motorbike")

## Free ground beside the car, the side of the door first: [place], or empty.
func _beside(side: float) -> Array:
	var wide := float(car.spec["wide"]) + 0.45
	var ways := [Vector3(wide * side, 0, 0.3), Vector3(-wide * side, 0, 0.3)]
	if car.over or car.flood > 0.0 or car.has_node("Burning"):  # Whoever has to get out climbs over the front or the back.
		ways.append_array([Vector3(0, 0, -3.0), Vector3(0, 0, 3.0)])
	for off: Vector3 in ways:
		var at: Vector3 = car.global_position + car.basis * off + Vector3(0, 0.1, 0)
		var q := PhysicsShapeQueryParameters3D.new()
		var ball := SphereShape3D.new()
		ball.radius = 0.35
		q.shape = ball
		q.transform.origin = at + Vector3(0, 0.8, 0)
		if get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			at.y = _ground_under(at)
			return [at]
	return []

func _stop_driving(side := 1.0) -> void:
	var at := _beside(side)
	if not at.is_empty():
		game.sound.play("car_door_close")
		release(at[0])
		return
	game.hud.show_toast("There is no room to open the door here.")

## Out of whatever carries the player, at once and without conditions: for a faint, an arrest or the end of a life.
func let_go() -> void:
	if saddle and stepping:
		off_saddle()
	match mode:
		"drive":
			car.speed = 0.0
			var beside := _beside(1.0)
			release(beside[0] if not beside.is_empty() else player.global_position)
		"bike": leave_bike()
		"boat": game.city.boats.let_go()
		"train": game.city.trains.let_go()
		"pilot", "chute": game.city.pilot.let_go()

## Off the seat: the body stands on its own feet again, where the player is.
func _stand_up() -> void:
	_unsaddle()
	Wheel.let_go(player.model)
	player.Postures.release(player.model)
	player.model.position = Vector3.ZERO
	player.model.rotation = Vector3(0, car.rotation.y, 0)
	player.model.reset_physics_interpolation()

## Lets go of the wheel and puts the driver at this place.
func release(at: Vector3) -> void:
	car.driving = false
	mode = ""
	game.sound.motor(-1.0)
	game.hud.meter("", 0.0)
	_stand_up()
	if GameState.explore:
		game.city.garage.left(car)
	player.global_position = at
	player.model.visible = true
	player.get_node("CollisionShape3D").set_deferred("disabled", false)
	player.spring_arm.settle()
	player.set_frozen(false)

func _physics_process(delta: float) -> void:
	_hold(delta)
	bike_spot.global_position = player.global_position if mode == "bike" else bike.global_position
	if mode == "" and fleet.size() > 1:
		for c in fleet:
			if c.visible and c.global_position.distance_to(player.global_position) < car.global_position.distance_to(player.global_position) - 0.3:
				car = c
	car_spot.global_position = car.global_position
	if mode == "bike" and game.world.is_indoors(player.global_position):
		leave_bike()
		game.hud.comment("The bicycle stays outside.")
	if mode != "drive" and seat.is_empty() and game.world.get("edge") and Vector2(player.velocity.x, player.velocity.z).length() > 0.5:
		game.world.edge.mind(game, player.global_position, Vector3(player.velocity.x, 0, player.velocity.z).normalized(), 3.0)
	marks.of_traffic(traffic.cars, player.global_position, delta)
	if not seat.is_empty():
		player.global_position = seat["node"].position + Vector3(0, 0.6, 0)
	elif mode == "drive":
		marks.follow(car)
		if game.world.get("edge"):
			car.room = Vector2(game.world.edge.room(car.global_position, car.basis.z), game.world.edge.room(car.global_position, -car.basis.z))
			if absf(car.speed) > 0.5:
				game.world.edge.mind(game, car.global_position, car.basis.z * signf(car.speed), 35.0)
		if car.flood > 0.35:
			game.sound.motor(-1.0)
		else:
			game.sound.motor(absf(car.speed) / float(car.spec["top"]), Input.get_action_strength("move_forward"), car.open_air(), car.rpm)
		game.hud.minds(("Child ahead" if GameState.explore else "Somebody ahead") if car.braking and absf(car.speed) > 0.2 or car.braking and Input.is_action_pressed("move_forward") else "", get_physics_process_delta_time())
		if car.state.has("fuel") and car.flood <= 0.0:
			game.hud.meter("%d km/h    Fuel %d l" % [int(absf(car.speed) * 3.6), ceili(car.state["fuel"])], float(car.state["fuel"]) / float(car.spec["tank"]))
		if not (saddle and stepping):  # Then the way off it leads the player.
			var k := clampf(absf(car.speed) / 28.0, 0.0, 1.0)
			for id: String in ["car", "bike", "heavy"]:
				player.spring_arm.change(id, {"wide": 60.0 + 8.0 * k})
			player.global_position = car.global_position + Vector3(0, 0.4 if not car.open_air() else 0.24, 0) - (car.basis.z * 0.2 if car.open_air() else Vector3.ZERO)
	for c in leaving.duplicate():
		var far: float = c["node"].position.distance_to(player.global_position)
		var camera := get_viewport().get_camera_3d()
		if far > 60.0 or (far > 28.0 and camera and not camera.is_position_in_frustum(c["node"].position + Vector3(0, 1, 0))):
			leaving.erase(c)
			traffic.remove_car(c)
			car.show_car(true)

## A ride that is only told: the screen goes dark, the clock moves, and you are there.
func quick_trip(to: Vector3, minutes: float) -> void:
	await game.hud.fade_to(1.0)
	PrayerClock.advance(minutes / 60.0)
	game.city.needs.pass_time(minutes / 60.0)
	player.global_position = to + Vector3(0, 0.1, 0)
	player.velocity = Vector3.ZERO
	await game.hud.fade_to(0.0)

## The view from behind the vehicle one drives. It comes back there by itself while one drives, not while one stands.
func _see_vehicle() -> void:
	var c := car
	var kind: String = c.spec["model"]
	var id := "bike" if Saddle.has(kind) else ("heavy" if kind in ["truck", "bus"] else "car")
	var more := {"of": c, "as_long": func() -> bool: return is_instance_valid(c) and mode == "drive" and car == c and not (saddle and stepping),
		"at": func() -> Vector3: return c.get_global_transform_interpolated().origin,
		"behind": func() -> float: return c.rotation.y + PI if absf(c.speed) > 1.0 and not is_instance_valid(c.tumbling) else NAN,
		"yaw": c.rotation.y + PI, "pitch": -0.17 if id == "heavy" else -0.2, "turn": 1.0}
	if id == "car":
		more["far"] = float(c.spec["half"]) + 3.7
		more["up"] = float(Car.SIZE[kind].y) - 0.1
	elif id == "heavy":
		more["far"] = float(c.spec["half"]) + 5.0
		more["up"] = float(Car.SIZE[kind].y) + 0.7
	else:
		more["lean"] = func() -> float: return -c.hull.rotation.z if c.two_wheels() else 0.0
	player.spring_arm.ask(id, more)

## Getting in and out is seen from outside, from behind and beside the door. The hull never lies between.
func _see_door(c: Node3D, side: float, along := 0.2) -> void:
	var beside := side * (float(c.spec["wide"]) + 0.55)
	player.spring_arm.ask("door", {"of": c, "as_long": func() -> bool: return is_instance_valid(c) and stepping,
		"at": func() -> Vector3: return c.get_global_transform_interpolated() * Vector3(beside, 0, along),
		"yaw": c.rotation.y + PI - side * 0.85, "pitch": -0.18, "turn": 0.9, "far": 3.4 + float(c.spec["half"]) * 0.35})
