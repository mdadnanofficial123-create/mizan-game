extends Node
## Real people at the wheels near the player. Farther away the simple figure in the model is enough. A few people are made once
## and handed from car to car. Whoever is pulled out or climbs out looks exactly like the one who sat there.

const Wheel := preload("res://scripts/world/wheel.gd")
const Look := preload("res://scripts/world/character_look.gd")
const TYPES := ["man", "worker", "trader", "thobe", "student", "woman", "man"]
const NEAR := 26.0
const FAR := 33.0

var game: Node3D
var pool: Array[Dictionary] = []  # {model, type, kind, look, node, car, yaw, turn}
var tick := 0.0
var seated := false  # The player sits at a wheel.
var turned := 0.0

func start() -> void:
	process_physics_priority = 20  # After the cars have moved.
	for type: String in TYPES:
		var l: Array = game.crowd.look_of(type, pool.size() * 5 + 2)
		var m: Node3D = Look.person(l[0], l[1])
		add_child(m)
		m.scale = Vector3(1.0, 0.96 + 0.012 * pool.size(), 1.0)
		(m.get_meta("skeleton") as Node).get_node("Body").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pool.append({"model": m, "type": type, "kind": l[0], "look": l[1], "node": null, "car": {}, "yaw": 0.0, "turn": 0.0})
		_rest(pool[-1])

func _rest(d: Dictionary) -> void:
	if is_instance_valid(d["node"]) and not d["car"].has("empty"):
		var dummy: Node = d["node"].get_node_or_null("driver")
		if dummy:
			dummy.visible = true
	d["node"] = null
	d["car"] = {}
	d["model"].visible = false
	d["model"].process_mode = Node.PROCESS_MODE_DISABLED

func _take(d: Dictionary, c: Dictionary) -> void:
	d["node"] = c["node"]
	d["car"] = c
	d["yaw"] = c["node"].global_rotation.y
	d["turn"] = 0.0
	var m: Node3D = d["model"]
	m.process_mode = Node.PROCESS_MODE_INHERIT
	m.visible = true
	var dummy: Node = c["node"].get_node_or_null("driver")
	if dummy:
		dummy.visible = false
	Wheel.sit(m, c["node"].global_transform, c["kind"])
	m.reset_physics_interpolation()

func _fits(c: Dictionary, far: float) -> bool:
	return is_instance_valid(c.get("node")) and c in game.world.traffic.cars and Wheel.has(c["kind"]) and not c.has("empty") and not c.has("wreck") and c["node"].is_visible_in_tree() and c["node"].global_position.distance_to(game.player.global_position) < far

func _physics_process(delta: float) -> void:
	tick -= delta
	if tick <= 0.0:
		tick = 0.3
		_hand_out()
	for d in pool:
		if not is_instance_valid(d["node"]):
			if d["model"].visible:
				_rest(d)
			continue
		var n: Node3D = d["node"]
		var yaw := n.global_rotation.y
		d["turn"] = lerpf(d["turn"], clampf(-angle_difference(d["yaw"], yaw) / delta * 1.6, -1.1, 1.1), minf(1.0, delta * 6.0))
		d["yaw"] = yaw
		var was: Vector3 = d["model"].global_position
		Wheel.hold(d["model"], n.global_transform, d["car"]["kind"], d["turn"])
		if d["model"].global_position.distance_to(was) > 3.0:
			d["model"].reset_physics_interpolation()
	var r: Node = game.rides
	var sits: bool = r.mode == "drive" and not r.stepping and not r.car.open_air() and Wheel.has(r.car.spec["model"])
	if sits:
		turned = lerpf(turned, (Input.get_action_strength("move_right") - Input.get_action_strength("move_left")) * 1.0, minf(1.0, delta * 5.0))
		if not seated:
			Wheel.sit(game.player.model, r.car.hull.global_transform, r.car.spec["model"])
			game.player.model.reset_physics_interpolation()
		Wheel.hold(game.player.model, r.car.hull.global_transform, r.car.spec["model"], turned)
	elif seated:
		Wheel.let_go(game.player.model)
	seated = sits
	r.ride_along(delta)

func _hand_out() -> void:
	for d in pool:
		if d["node"] != null and not _fits(d["car"], FAR):
			_rest(d)
	var free := pool.filter(func(d: Dictionary) -> bool: return d["node"] == null)
	if free.is_empty():
		return
	var here: Vector3 = game.player.global_position
	var want: Array = game.world.traffic.cars.filter(func(c: Dictionary) -> bool: return _fits(c, NEAR) and of(c["node"]).is_empty())
	want.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["node"].global_position.distance_to(here) < b["node"].global_position.distance_to(here))
	for c: Dictionary in want:
		if free.is_empty():
			return
		# The same car keeps the same kind of person.
		_take(free.pop_at(absi(int(c["habit"]["wave"] * 7.0)) % free.size()), c)

## Who sits in this car, or nobody.
func of(node: Node3D) -> Dictionary:
	for d in pool:
		if d["node"] == node:
			return d
	return {}

## Makes somebody from the street into the one who sat there, on the very same place and in the same pose.
func become(d: Dictionary, n: Node3D) -> void:
	Look.apply(n.model, d["kind"], d["look"])
	n.model.scale = d["model"].scale

## Somebody from the street with the same body, out of sight.
func double(d: Dictionary) -> Node3D:
	# Nobody whom the player has had to do with: that one would be missing where one left them.
	var known: Array = game.crowd.strangers.filter(func(o: Node3D) -> bool: return GameState.trust(game.actions.id_of(o)) != 0.0)
	var n: Node3D = game.city.director._actor([d["type"]] if d["type"] != "man" else ["man", "worker", "trader", "thobe"], known)
	if n:
		become(d, n)
	return n
