extends Node
## Flying on your own: a small aeroplane, the passenger jet and helicopters. They can be rented, or taken without
## asking. They crash into what is really there. E in the air means jumping out, falling freely until Space or E opens the
## parachute. Who never opens it hits the ground as fast as they fall.

const Airport := preload("res://scripts/world/airport.gd")
const Fitted := preload("res://scripts/world/fitted.gd")
const Kit := preload("res://scripts/world/kit.gd")
const Options := preload("res://scripts/options.gd")
const Soundscape := preload("res://scripts/soundscape.gd")

## lift: speed that carries the wings. push: metres a second faster every second. low: what is lower on it touches the ground. bulk: width and length of the cabin, for whoever stands in the way.
const KINDS := {
	"small": {"name": "small aeroplane", "badge": "Hudhud 172", "lift": 20.0, "cruise": 36.0, "top": 50.0, "push": 6.5, "climb": 0.45, "roll": 0.8, "turn": 9.8, "zoom": 11.0, "eye": 1.6, "door": 1.7, "rent": 25, "skill": 1, "low": 0.85, "bulk": Vector2(1.2, 6.0)},
	"jet": {"name": "passenger plane", "badge": "Rukh 320", "lift": 38.0, "cruise": 78.0, "top": 105.0, "push": 7.0, "climb": 0.32, "roll": 0.55, "turn": 14.0, "zoom": 30.0, "eye": 3.6, "door": 3.2, "rent": 0, "skill": 0, "low": 1.7, "bulk": Vector2(2.8, 22.0)},
	"heli": {"name": "helicopter", "badge": "Yasub H2", "lift": 0.0, "cruise": 38.0, "top": 38.0, "push": 9.0, "climb": 0.0, "roll": 0.35, "turn": 0.0, "zoom": 11.0, "eye": 1.7, "door": 1.7, "rent": 40, "skill": 2, "low": 0.75, "bulk": Vector2(1.6, 7.4)}}
const ROOM := 1000.0  # Farther out than this, the tower calls you back.

var game: Node3D
var crafts: Array[Dictionary] = []
var mine := {}  # What the player flies now.
var pack: Node3D
var chute := {}  # {v, yaw, open, sail} from the jump to the ground. `open` goes from 0 to 1 while the cloth fills with air.
const SHOULDERS := 0.825  # Of the height: where the straps hold.
const Look := preload("res://scripts/world/character_look.gd")
const Parasail := preload("res://scripts/world/parasail.gd")
const BELLY := 53.0  # How fast one falls in the end, flat on the air. Head down it is faster.
const HEAD_DOWN := 78.0
var walls: Array[RID] = []  # The edge of the city holds people, not aeroplanes.
var said := 0.0
var sweep := 0.0

func start() -> void:
	for b: Node in game.world.get_children():
		if b is StaticBody3D and b.get_child_count() == 1 and b.get_child(0) is CollisionShape3D and (b.get_child(0).shape as BoxShape3D) != null and b.get_child(0).shape.size.y >= 19.9 and maxf(b.get_child(0).shape.size.x, b.get_child(0).shape.size.z) > 100.0:
			walls.append(b.get_rid())
	_add("small", Airport.plane("small", Color("2f6fa0")), Airport.SMALL + Vector3(0, 0, -14), -PI / 2.0)
	_add("heli", Airport.heli(Color("e0a52e")), Vector3(-286, 0, 190), -PI / 2.0)
	_add("heli", Airport.heli(Color("c23b2e")), _flat_place(game.world.venues["dock_office"]["door"]), PI)
	_add("jet", game.city.flights.jet, Airport.STAND, -PI / 2.0)
	_settle(crafts[2])

## Looks again once the walls are really there: in the first moments physics does not know all of them, and one could be missed.
func _settle(c: Dictionary) -> void:
	for i in 3:
		await get_tree().physics_frame
	if c["aloft"] or c["speed"] > 0.0:
		return
	(c["body"] as CollisionObject3D).process_mode = Node.PROCESS_MODE_DISABLED  # It must not be in its own way.
	await get_tree().physics_frame
	c["home"] = _flat_place(game.world.venues["dock_office"]["door"])
	(c["body"] as CollisionObject3D).process_mode = Node.PROCESS_MODE_INHERIT
	c["node"].position = c["home"]
	c["node"].reset_physics_interpolation()
	c["spot"].global_position = c["home"]

## An open square of ground near a place, for a helicopter.
func _flat_place(by: Vector3) -> Vector3:
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(9.5, 3.0, 9.5)
	q.shape = box
	for r in range(8, 60, 3):
		for i in 16:
			var at := by + Vector3(r, 0, 0).rotated(Vector3.UP, i * TAU / 16.0)
			q.transform.origin = Vector3(at.x, 1.75, at.z)
			if absf(at.x) < 215.0 and game.world.water_at(at).is_empty() and game.city.guide.road_far(at) > 9.5 and game.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
				return Vector3(at.x, 0, at.z)
	return by + Vector3(0, 0, 14)

func _add(kind: String, n: Node3D, at: Vector3, yaw: float) -> void:
	var c := {"kind": kind, "node": n, "home": at, "yaw": yaw, "speed": 0.0, "pitch": 0.0, "bank": 0.0, "aloft": false, "v": Vector3.ZERO, "spin": 0.0, "wreck": false, "away": false, "throttle": 0.0, "flaps": 0, "brake": false, "health": 100.0}
	if kind != "jet":
		game.world.add_child(n)
		n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON  # Else it jerks in front of the camera, which glides.
		n.position = at
		n.rotation.y = yaw
		Fitted.skin(n, true)
		var a := AudioStreamPlayer3D.new()
		a.name = "Hum"
		a.stream = Soundscape.looped("engine")
		a.add_to_group("hum")
		a.unit_size = 10.0
		a.max_distance = 200.0
		n.add_child(a)
		c["hum"] = a
	else:
		c["hum"] = game.city.flights.jet_hum
	c["body"] = n.find_children("*", "AnimatableBody3D", true, false)[0]
	crafts.append(c)
	c["spot"] = game.place("craft_%d" % crafts.size(), at, float(KINDS[kind]["door"]) + 1.5, func() -> String: return _prompt(c), func() -> void: await climb_in(c))

func _prompt(c: Dictionary) -> String:
	if game.rides.mode != "" or c["wreck"] or not c["node"].visible or (c["kind"] == "jet" and not (game.city.flights.standing or c["away"])):
		return ""
	return "Climb into the " + str(KINDS[c["kind"]]["name"])

func heading() -> float:
	return mine["node"].global_rotation.y if not mine.is_empty() else (game.player.model.global_rotation.y)

# --- Getting in --------------------------------------------------------------

func climb_in(c: Dictionary) -> void:
	var k: Dictionary = KINDS[c["kind"]]
	if not c["away"]:
		var rows := []
		if int(k["rent"]) > 0:
			var why := "" if GameState.skill("flying") >= int(k["skill"]) else "They ask for flying skill %d. Lessons are given over there" % int(k["skill"])
			if GameState.coins < int(k["rent"]):
				why = "Not enough coins"
			rows.append({"text": "Rent it for today", "note": "Paid at the tower, with the papers in order", "right": k["rent"], "off": why})
		rows.append({"text": "Take it without asking", "note": "It is not yours, and the whole airport will see you go"})
		rows.append({"text": "Leave it"})
		var i: int = await game.sheet.open("The " + str(k["name"]), "The key hangs inside, as if nobody could think of such a thing.", rows)
		if i < 0 or i == rows.size() - 1:
			return
		if rows[i]["text"].begins_with("Rent"):
			GameState.spend(int(k["rent"]))
		else:
			GameState.deed("people", "plane_theft", "Took a %s that belongs to others" % k["name"], -18.0, {"choice": "stole", "barakah": -12.0})
			game.city.law.offence("plane_theft", true)
	take_off(c)

func take_off(c: Dictionary) -> void:
	var p: CharacterBody3D = game.player
	var k: Dictionary = KINDS[c["kind"]]
	mine = c
	c["away"] = true
	if c["kind"] == "jet":
		game.city.flights.taken = true
	game.rides.mode = "pilot"
	game.hud.show_place(k["badge"], str(k["name"]).capitalize())
	p.set_frozen(true)
	p.model.visible = false
	p.get_node("CollisionShape3D").set_deferred("disabled", true)
	p.spring_arm.spare(c["body"].get_rid())
	var n: Node3D = c["node"]
	p.spring_arm.ask("craft", {"far": k["zoom"], "yaw": n.rotation.y + PI, "pitch": -0.2, "turn": 1.0, "behind": func() -> float: return n.rotation.y + PI,
		"as_long": func() -> bool: return game.rides.mode == "pilot"})
	c["hum"].play()
	game.sound.play("car_door_close")
	game.hud.comment("W forward, S back, A and D turn. Z and X slide sideways. Space goes up, Ctrl goes down. E gets out on the ground." if c["kind"] == "heli" else "W rolls. When it is fast enough, S lifts the nose. In the air: W down, S up, A and D lean. Shift more power, Ctrl less, and it stays there. Space slows down. Z and X rudder, F flaps. E jumps out.", 9.0)

func leave() -> void:
	var c := mine
	var p: CharacterBody3D = game.player
	var n: Node3D = c["node"]
	mine = {}
	c["speed"] = 0.0
	c["v"] = Vector3.ZERO
	c["hum"].stop()
	_on_foot(n.global_transform * Vector3(KINDS[c["kind"]]["door"], 0.2, 1.0))
	p.set_frozen(false)
	c["spot"].global_position = n.global_position

func _on_foot(at: Vector3) -> void:
	var p: CharacterBody3D = game.player
	game.rides.mode = ""
	game.hud.meter("", 0.0)
	p.global_position = at
	p.velocity = Vector3.ZERO
	p.model.visible = true
	p.model.rotation = Vector3(0, p.model.rotation.y, 0)
	p.get_node("CollisionShape3D").set_deferred("disabled", false)
	p.spring_arm.settle()

# --- Flying ------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	said = maxf(0.0, said - delta)
	for c in crafts:
		var on: bool = is_same(c, mine)
		c["spin"] = move_toward(float(c["spin"]), 1.0 if on else 0.0, delta * 0.45)
		_blades(c, delta)
		if c["kind"] != "heli" and not c["wreck"]:  # The legs come up by themselves on the climb and down again for the landing.
			var up: float = c["node"].position.y
			var high := up - ground(c["node"].position) if c["aloft"] else 0.0
			if not c["aloft"] or high < 40.0 and up < float(c.get("was_up", up)) or int(c["flaps"]) == 2:
				c["legs"] = true
			elif high > 14.0 and up > float(c.get("was_up", up)):
				c["legs"] = false
			c["was_up"] = up
			Airport.work(c["node"], delta, c.get("legs", true), int(c["flaps"]) / 2.0)
		if on:
			var stick := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
			if c["kind"] == "heli":
				_hover(c, delta, stick, Input.get_action_strength("jump") - Input.get_action_strength("crouch"), rudder())
			else:
				_wing(c, delta, stick, rudder(), Input.get_action_strength("run") - Input.get_action_strength("crouch"), Input.is_action_pressed("jump"))
		elif c["aloft"]:  # Nobody holds the stick.
			c["pitch"] = move_toward(float(c["pitch"]), -0.6, delta * 0.12)
			if c["kind"] == "heli":
				c["v"] = (c["v"] as Vector3) + Vector3(0, -6.0 * delta, 0)
				c["node"].rotation.y += delta * 2.0
				_go(c, c["node"].position + (c["v"] as Vector3) * delta)
			else:
				_wing(c, delta, Vector2(0.2, -0.6), 0.0, -1.0, false)
	if not mine.is_empty():
		_ride(delta)
	if not chute.is_empty():
		if float(chute["open"]) > 0.0:
			_hang(delta)
		else:
			_fall(delta)

## The feet: 1 to the right, -1 to the left.
func rudder() -> float:
	return Input.get_action_strength("push") - Input.get_action_strength("rudder")

## The slowest speed that still carries it. Flaps make it lower.
func least(c: Dictionary) -> float:
	return float(KINDS[c["kind"]]["lift"]) * (1.0 - 0.13 * int(c["flaps"]))

func _blades(c: Dictionary, delta: float) -> void:
	var s := float(c["spin"])
	if s <= 0.0 or c["wreck"]:
		return
	var n: Node3D = c["node"]
	if n.has_node("Prop"):
		(n.get_node("Prop") as Node3D).rotate_z(delta * s * (14.0 + float(c["speed"]) * 0.8))
	if n.has_node("Rotor"):
		(n.get_node("Rotor") as Node3D).rotate_y(delta * s * 26.0)
		(n.get_node("Tail") as Node3D).rotate_x(delta * s * 34.0)

func _ride(delta: float) -> void:
	var c := mine
	var n: Node3D = c["node"]
	var p: CharacterBody3D = game.player
	p.global_position = n.position + Vector3(0, KINDS[c["kind"]]["eye"], 0)
	c["spot"].global_position = n.position
	c["hum"].pitch_scale = (0.8 + float(c["speed"]) * 0.018) if c["kind"] != "jet" else 1.3 + float(c["speed"]) * 0.014
	var high := n.position.y - ground(n.position)
	var more := ""
	if c["kind"] != "heli":
		more = "    Power %d%%" % roundi(float(c["throttle"]) * 100.0) + ("    Flaps %d" % int(c["flaps"]) if int(c["flaps"]) > 0 else "") + ("    Air brake" if c["brake"] else "")
	game.hud.meter("%d km/h    Height %d m%s%s" % [int(absf(float(c["speed"])) * 3.6), int(high), more, "    Damage %d%%" % int(100.0 - float(c["health"])) if c["health"] < 99.0 else ""], clampf(absf(float(c["speed"])) / float(KINDS[c["kind"]]["top"]), 0.0, 1.0))
	if c["aloft"] and high > 5.0:
		GameState.practise("flying", delta * 0.08)
	if float(c["health"]) < 45.0 and Engine.get_physics_frames() % 6 == 0:
		game.city.wreck._puff(n.global_position + Vector3(0, 1.4, 0), Color(0.12, 0.11, 0.11, 0.7), 5, 1.6, 1.0, 0.9)

func say(text: String) -> void:
	if said <= 0.0 and not mine.is_empty():
		said = 6.0
		game.hud.show_toast(text, 4.0)

## What lies below: a roof, a hill, a street, or water.
func ground(at: Vector3) -> float:
	var skip: Array[RID] = walls.duplicate()
	for c in crafts:
		skip.append(c["body"].get_rid())
	var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 1.2, 0), at - Vector3(0, 500, 0), 1, skip))
	return float(hit["position"].y) if not hit.is_empty() else 0.0

## `stick`: x leans to the right, y pulls the nose up. `feet`: the rudder. `more`: 1 pushes the throttle forward, -1 pulls it back; it
## stays where it is left. `slow`: air brakes up there, wheel brakes on the ground.
func _wing(c: Dictionary, delta: float, stick: Vector2, feet: float, more: float, slow: bool) -> void:
	var k: Dictionary = KINDS[c["kind"]]
	var n: Node3D = c["node"]
	var v := float(c["speed"])
	var lift := least(c)
	var at := n.position
	var easy := Options.on("easy_flying") or not is_same(c, mine)
	var flaps := int(c["flaps"])
	var power := clampf(float(c["throttle"]) + more * delta * 0.55, 0.0, 1.0)
	c["brake"] = slow
	if not c["aloft"]:
		if stick.y < -0.1 and not slow:  # On the ground the stick gives power as well, which is all one needs to start.
			power = move_toward(power, 1.0, delta * 1.6)
		elif slow or (stick.y > 0.1 and v < lift * 0.7):
			power = move_toward(power, 0.0, delta * 2.5)
		elif v < lift * 0.6 and absf(more) < 0.1 and stick.y <= 0.1 and stick.y > -0.1:
			power = move_toward(power, 0.0, delta * 1.0)
		var push := power * float(k["push"]) - (1.6 * (1.0 - power) if v > 0.0 else 0.0)
		if slow:
			push = -8.0
		elif stick.y > 0.1 and v < lift * 0.5:
			push = -8.0 if v > 0.2 else -2.0  # Brakes, then slowly backwards.
		v = clampf(v + push * delta, -2.5, float(k["top"]) * 0.8)
		if v < 0.0 and not (stick.y > 0.1 and not slow):
			v = 0.0
		n.rotation.y -= clampf(stick.x + feet, -1.0, 1.0) * delta * clampf(v / 5.0, -1.0, 1.0) * lerpf(0.9, 0.2, clampf(v / lift, 0.0, 1.0))
		c["bank"] = move_toward(float(c["bank"]), 0.0, delta)
		c["pitch"] = move_toward(float(c["pitch"]), 0.15 if stick.y > 0.1 and v > lift * 0.9 else 0.0, delta * 0.4)
		c["speed"] = v
		if stick.y > 0.1 and v > lift and float(c["pitch"]) > 0.08:
			c["aloft"] = true
		at += Vector3(sin(n.rotation.y), 0, cos(n.rotation.y)) * v * delta
		var floor_y := ground(at)
		if floor_y < at.y - 1.5:
			c["aloft"] = true  # Over an edge.
		else:
			at.y = floor_y
	else:
		var pitch := float(c["pitch"])
		if slow and easy:  # Space means slower, whatever the throttle says. High up it lets go before the wings do.
			power = move_toward(power, 0.0, delta * 0.7)
			slow = v > lift * 1.2 or at.y - ground(at) < 8.0
			if not slow:
				power = maxf(power, 0.2)
		# What the engine can hold against the air at this throttle. Flaps and air brakes catch the air.
		var holds := lerpf(lift * 0.72, float(k["top"]), power) * (1.0 - 0.11 * flaps) * (0.72 if slow else 1.0)
		if slow and easy:
			holds = maxf(holds, lift * 0.9)
		var goal := holds - sin(pitch) * float(k["cruise"]) * 0.45
		var rate := float(k["push"]) * (0.7 if goal > v else 0.42 + 0.16 * flaps + (0.75 if slow else 0.0))
		v = move_toward(v, goal, delta * rate)
		if absf(stick.y) > 0.05:
			pitch = move_toward(pitch, clampf(stick.y * float(k["climb"]), -0.6, 0.6), delta * 0.6)
		elif easy:
			pitch = move_toward(pitch, 0.0, delta * 0.3)
		if v < lift:  # The wings let go and the nose drops.
			pitch = move_toward(pitch, -0.35, delta * 0.7)
			say("Too slow! Nose down, more power." if power < 0.9 else "Too slow! Nose down.")
		elif v < lift * 1.12 and at.y - ground(at) > 12.0:
			say("Slow. The wings begin to shake.")
		if absf(stick.x) > 0.05 or easy:
			c["bank"] = move_toward(float(c["bank"]), stick.x * float(k["roll"]), delta * (1.2 if absf(stick.x) > 0.1 else 0.8))
		n.rotation.y -= (tan(float(c["bank"])) * float(k["turn"]) / maxf(v, 12.0) + feet * 0.22) * delta
		var sink := maxf(0.0, lift + 2.0 - v) * 0.8 * clampf((n.position.y - ground(n.position)) / 5.0, 0.35, 1.0)  # Close to the ground the air carries.
		var fall := sin(pitch) * v - sink
		at += (Vector3(sin(n.rotation.y), 0, cos(n.rotation.y)) * cos(pitch) * v + Vector3(0, fall, 0)) * delta
		at.y = minf(at.y, 600.0)
		c["pitch"] = pitch
		c["speed"] = v
		_turn_back(n, at, delta)
		var low := ground(at)
		if at.y <= low + 0.02:
			if fall < -7.0 or absf(float(c["bank"])) > 0.45 or pitch < -0.25 or not game.world.water_at(at).is_empty():
				n.position = Vector3(at.x, low, at.z)
				crash(c, maxf(absf(fall) * 3.0, v))
				return
			at.y = low
			c["aloft"] = false
			c["pitch"] = maxf(pitch, 0.0)
			if easy:
				power = 0.0
			game.sound.play("skid", at, -4.0, 1.4)
			if fall < -4.0:
				c["health"] = float(c["health"]) + fall * 4.0
				say("A hard landing. Something bent.")
			elif is_same(c, mine):
				GameState.practise("flying", 4.0)
				say("Down, and in one piece. Alhamdulillah.")
	c["throttle"] = power
	_go(c, at)
	if c["wreck"]:
		return
	n.rotation = Vector3(-float(c["pitch"]), n.rotation.y, 0)
	var shakes := clampf(1.0 - (v - lift) / (lift * 0.12), 0.0, 1.0) * 0.014 if c["aloft"] else 0.0
	n.rotate_object_local(Vector3.BACK, float(c["bank"]) + randf_range(-shakes, shakes))

func _hover(c: Dictionary, delta: float, stick: Vector2, lift: float, side: float) -> void:
	var k: Dictionary = KINDS["heli"]
	var n: Node3D = c["node"]
	var v: Vector3 = c["v"]
	if float(c["spin"]) < 0.9:
		say("The blades need a few seconds to come up to speed.")
		lift = minf(lift, 0.0)
	var head := Vector3(sin(n.rotation.y), 0, cos(n.rotation.y))
	var want := head * -stick.y * float(k["top"]) * (1.0 if stick.y < 0.0 else 0.35) if c["aloft"] else Vector3.ZERO
	if c["aloft"]:
		want -= Vector3(head.z, 0, -head.x) * side * float(k["top"]) * 0.35
	want.y = lift * (9.0 if lift > 0.0 else 7.0)
	if want.y < 0.0:  # The air under the blades carries it for the last metres.
		want.y = maxf(want.y, -1.5 - maxf(0.0, n.position.y - ground(n.position)) * 0.45)
	v = v.lerp(want, minf(1.0, delta * 0.75)) if c["aloft"] else Vector3(0, maxf(want.y, 0.0) * 0.4, 0)
	v.y = lerpf(v.y, want.y, minf(1.0, delta * 1.4))
	if absf(stick.x) > 0.05 and c["aloft"]:
		n.rotation.y -= stick.x * delta * 1.1
	var at := n.position + v * delta
	at.y = minf(at.y, 500.0)
	_turn_back(n, at, delta)
	var low := ground(at)
	if at.y <= low + 0.02:
		if c["aloft"] and (v.y < -6.5 or Vector2(v.x, v.z).length() > 9.0 or not game.world.water_at(at).is_empty()):
			n.position = Vector3(at.x, low, at.z)
			crash(c, v.length() * 2.0)
			return
		at.y = low
		v = Vector3(0, maxf(v.y, 0.0), 0)
		c["aloft"] = lift > 0.0
	else:
		c["aloft"] = true
	c["v"] = v
	c["speed"] = Vector2(v.x, v.z).length()
	_go(c, at)
	if c["wreck"]:
		return
	c["pitch"] = lerpf(float(c["pitch"]), v.dot(head) / float(k["top"]) * 0.32 + (0.12 * -stick.y if c["aloft"] else 0.0), minf(1.0, delta * 2.5))
	c["bank"] = lerpf(float(c["bank"]), stick.x * 0.25 * clampf(float(c["speed"]) / 12.0, 0.0, 1.0), minf(1.0, delta * 2.5))
	n.rotation = Vector3(float(c["pitch"]), n.rotation.y, 0)
	n.rotate_object_local(Vector3.BACK, float(c["bank"]))

func _turn_back(n: Node3D, at: Vector3, delta: float) -> void:
	var mid := Vector3(-100, 0, 100)
	if Vector2(at.x - mid.x, at.z - mid.z).length() > ROOM:
		n.rotation.y = rotate_toward(n.rotation.y, atan2(mid.x - at.x, mid.z - at.z), delta * 0.8)
		say("The tower: \"You are leaving our airspace. Turn back.\"")

## What of a craft hits things: [[box, middle], ...], from its model. Not what stands on the ground.
func _pieces(c: Dictionary) -> Array:
	if not c.has("pieces"):
		var out := []
		var low: float = KINDS[c["kind"]]["low"]
		Kit.take()
		var all := Fitted.boxes("craft " + str(c["kind"]), Fitted.seen(c["node"]))
		Kit.lock.unlock()
		for b: AABB in all:
			if b.end.y > low + 0.1:
				var from := maxf(b.position.y, low)
				var box := BoxShape3D.new()
				box.size = Vector3(b.size.x, b.end.y - from, b.size.z)
				out.append([box, Vector3(b.get_center().x, (from + b.end.y) / 2.0, b.get_center().z)])
		c["pieces"] = out
	return c["pieces"]

## Moves it, unless something stands there.
func _go(c: Dictionary, at: Vector3) -> void:
	var k: Dictionary = KINDS[c["kind"]]
	var n: Node3D = c["node"]
	var fast := maxf(absf(float(c["speed"])), (c["v"] as Vector3).length())
	var skip: Array[RID] = walls.duplicate()
	skip.append(c["body"].get_rid())
	skip.append(game.player.get_rid())
	var was := n.position
	n.position = at
	var q := PhysicsShapeQueryParameters3D.new()
	q.exclude = skip
	q.collision_mask = 1
	for piece: Array in _pieces(c):
		q.shape = piece[0]
		q.transform = n.global_transform * Transform3D(Basis.IDENTITY, piece[1])
		for hit: Dictionary in game.get_world_3d().direct_space_state.intersect_shape(q, 4):
			if hit["collider"] is CharacterBody3D and hit["collider"] in game.crowd.everyone():
				continue
			if fast > 9.0:
				crash(c, fast)
			else:
				n.position = was
				if fast > 2.5:
					c["health"] = float(c["health"]) - fast * 2.0
					game.sound.play("bump", at)
				c["speed"] = 0.0
				c["v"] = Vector3.ZERO
			return
	sweep -= get_physics_process_delta_time()
	if fast > 3.0 and at.y < 3.0 and sweep <= 0.0:
		sweep = 0.1
		_sweep(c, fast)

## People on the ground in front of it.
func _sweep(c: Dictionary, fast: float) -> void:
	var n: Node3D = c["node"]
	var k: Dictionary = KINDS[c["kind"]]
	for o: Node3D in game.crowd.around(n.global_position):
		var q := n.to_local(o.global_position)
		if not o.visible or o.has_meta("down") or o.has_meta("dead") or absf(q.x) > float(k["bulk"].x) * 0.5 + 0.5 or absf(q.z) > float(k["bulk"].y) * 0.5 + 0.8 + fast * 0.1 or absf(q.y) > 2.0:
			continue
		if game.actions.is_child(o):
			game.city.impact._jump_clear(o, n.basis.x * signf(q.x + 0.01) * 3.0)
			continue
		game.city.wreck.fling(o, (n.basis.z * fast * 0.6 + Vector3(0, 3.0, 0)), minf(fast * 6.0, 95.0), "road")

## The end of an aircraft. Whoever sits inside is thrown clear, badly hurt.
func crash(c: Dictionary, force: float) -> void:
	if c["wreck"]:
		return
	c["wreck"] = true
	c["aloft"] = false
	c["speed"] = 0.0
	c["v"] = Vector3.ZERO
	c["hum"].stop()
	var n: Node3D = c["node"]
	var inside := is_same(c, mine)
	var at := n.global_position
	var wet: bool = not game.world.water_at(at).is_empty() and at.y < 1.0
	if inside:
		mine = {}
		_on_foot(at + Vector3(0, 1.0, 0) + n.global_basis.x * 3.0)
		game.player.set_frozen(false)
	if wet:
		game.sound.play("splash", at, 6.0, 0.6)
		game.city.wreck._puff(at + Vector3(0, 0.5, 0), Color(0.85, 0.95, 1.0, 0.8), 60, 1.6, 7.0, 1.4)
		if inside:
			game.city.body.hurt(18.0 + force * 0.8 + maxf(0.0, force - 30.0) * 3.0, "the fall into the water")
	else:
		game.city.wreck.blast(at + Vector3(0, 1.0, 0), 16.0 if c["kind"] == "jet" else 9.0, inside)
	n.rotation.z = 0.35
	n.position.y -= 0.3 if not wet else 1.6
	_black(n)
	GameState.deed("people", "plane_crash", "Crashed a %s" % KINDS[c["kind"]]["name"], -6.0 if inside else -12.0, {"choice": "crashed", "barakah": -4.0})
	game.city.law.offence("crash", true)
	game.hud.comment("The %s is gone. By morning they will have cleared it away." % KINDS[c["kind"]]["name"], 6.0)

func _black(n: Node3D) -> void:
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		m.material_overlay = Kit.mat(Color(0.05, 0.05, 0.05, 1.0), 0.95)

## Overnight everything goes back to where it belongs.
func morning() -> void:
	for c in crafts:
		if not c["away"] or is_same(c, mine):
			continue
		var n: Node3D = c["node"]
		c.merge({"wreck": false, "away": false, "throttle": 0.0, "flaps": 0, "brake": false, "health": 100.0, "aloft": false, "speed": 0.0, "pitch": 0.0, "bank": 0.0, "v": Vector3.ZERO}, true)
		for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			m.material_overlay = null
		n.position = c["home"]
		n.rotation = Vector3(0, c["yaw"], 0)
		c["spot"].global_position = c["home"]
		if c["kind"] == "jet":
			game.city.flights.taken = false

## Whoever faints up there wakes up in the hospital, and the aircraft falls.
func let_go() -> void:
	mine = {}
	if not chute.is_empty():
		if chute["sail"]:
			(chute["sail"] as Node3D).queue_free()
		chute = {}
		_pack_off()
		game.player.model.position = Vector3.ZERO
		game.player.model.rotation = Vector3(0, game.player.model.rotation.y, 0)
	_on_foot(game.player.global_position)

# --- The parachute -----------------------------------------------------------

func jump() -> void:
	var n: Node3D = mine["node"]
	var p: CharacterBody3D = game.player
	# One leaves as fast as one was flying.
	var v: Vector3 = mine["v"] if mine["kind"] == "heli" and mine.has("v") else n.global_basis.z.normalized() * float(mine["speed"])
	mine = {}
	_on_foot(n.global_position + n.global_basis.x * 3.0 + Vector3(0, -1.0, 0))
	p.get_node("CollisionShape3D").set_deferred("disabled", true)
	game.rides.mode = "chute"
	p.set_frozen(true)
	p.spring_arm.ask("air", {"behind": func() -> float: return float(chute.get("yaw", NAN)) + PI, "as_long": func() -> bool: return game.rides.mode == "chute"})
	p.alive.flow(0.5)
	p.anim.play("skydive", 0.0)
	p.model.rotation = Vector3(0, n.rotation.y, 0)
	pack = Look.attach(p.model, "chest", Vector3(0, SHOULDERS * Look.height(p.model) / p.model.scale.y, -0.02))
	pack.add_child(Parasail.pack())
	chute = {"sail": null, "v": v + Vector3(0, -1.0, 0), "yaw": n.rotation.y, "open": 0.0, "tilt": 0.0}
	game.hud.comment("You fall. Space opens the parachute. W dives, S spreads out, A and D turn.", 5.0)

## Nothing but air. It holds against the weight more and more, until one falls no faster.
func _fall(delta: float) -> void:
	var p: CharacterBody3D = game.player
	var turn := Input.get_action_strength("move_left") - Input.get_action_strength("move_right")
	var dive := Input.get_action_strength("move_forward") - Input.get_action_strength("move_back")
	chute["yaw"] = float(chute["yaw"]) + turn * delta * 1.3
	chute["tilt"] = lerpf(float(chute["tilt"]), dive, minf(1.0, delta * 2.0))
	var tilt := float(chute["tilt"])
	var yaw := float(chute["yaw"])
	var v: Vector3 = chute["v"]
	var most := lerpf(BELLY, HEAD_DOWN, maxf(tilt, 0.0)) + minf(tilt, 0.0) * 6.0
	v.y -= p.gravity * (1.0 - v.y * absf(v.y) / -(most * most)) * delta
	# The air takes the speed of the aircraft away. Tilted, one glides ahead a little.
	var glide := Vector3(sin(yaw), 0, cos(yaw)) * clampf(4.0 + tilt * 10.0, 0.0, 14.0) * clampf(-v.y / 30.0, 0.0, 1.0)
	var flat := Vector3(v.x, 0, v.z).lerp(glide, 1.0 - exp(-delta * 0.45))
	v = Vector3(flat.x, v.y, flat.z)
	chute["v"] = v
	var from := p.global_position
	var at := from + v * delta
	var low := ground(from)
	p.global_position = at
	# Flat on the belly, head down in a dive, one shoulder low in a turn. It takes a moment to get there after the jump.
	var lie := clampf((-v.y - 4.0) / 14.0, 0.0, 1.0)
	_hold_body(Vector3(lerpf(0.25, 1.35 + maxf(tilt, 0.0) * 0.75 + minf(tilt, 0.0) * 0.2, lie), lerp_angle(p.model.rotation.y, yaw, minf(1.0, delta * 4.0)), turn * -0.45 * lie))
	game.hud.meter("Height %d m   %d km/h" % [int(maxf(0.0, at.y - low)), int(-v.y * 3.6)], clampf((at.y - low) / 300.0, 0.0, 1.0))
	if at.y <= low + 0.3:
		_hit_ground(Vector3(at.x, low, at.z), v)

## The parachute comes out. It takes a second and a half to fill, and that far one goes on falling.
func open_chute() -> void:
	var p: CharacterBody3D = game.player
	var sail := Parasail.new()
	sail.top_level = true
	sail.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	p.add_child(sail)
	chute["sail"] = sail
	chute["open"] = 0.01
	chute["swing"] = 0.0
	chute["pull"] = Vector2.ZERO
	# At first it streams away with the wind, which comes from where one falls.
	chute["up"] = -(chute["v"] as Vector3).normalized()
	p.alive.flow(1.1)
	p.anim.play("canopy", 0.0)
	game.sound.play("cloth", null, 2.0, 0.7)
	game.hud.comment("The parachute opens. A and D turn, W dives, S floats and brakes before the ground.", 5.0)

## Turns the body about the shoulders, where the straps are, and not about the feet.
func _hold_body(turned: Vector3) -> void:
	var m: Node3D = game.player.model
	var high := Vector3(0, 1.45 * m.scale.y, 0)
	m.rotation = turned
	m.position = high - Basis.from_euler(turned) * high

func _pack_off() -> void:
	game.player.alive.grips = {}
	if is_instance_valid(pack):
		pack.get_parent().queue_free()
	pack = null

## The cloth is drawn anew for every picture, exactly above the shoulders as they are seen.
func _process(delta: float) -> void:
	if chute.is_empty() or chute["sail"] == null:
		return
	var m: Node3D = game.player.model
	var sail: Parasail = chute["sail"]
	var up: Vector3 = chute["up"]
	var yaw := m.get_global_transform_interpolated().basis.get_euler().y if absf(m.rotation.x) < 1.2 else float(chute["yaw"])
	var side := Vector3(cos(yaw), 0, -sin(yaw))
	side = (side - up * side.dot(up)).normalized()
	sail.global_transform = Transform3D(Basis(side, up, side.cross(up)), pack.get_global_transform_interpolated().origin)
	sail.pull = [(chute["pull"] as Vector2).x, (chute["pull"] as Vector2).y]
	sail.shape(chute["open"], delta)
	if float(chute["open"]) > 0.8:  # Then the hands take the two handles of the brakes, and stay on them.
		game.player.alive.grip = 1.0
		for i in 2:
			game.player.alive.grips[".L" if i == 0 else ".R"] = sail.global_transform * Vector3(0.27 if i == 0 else -0.27, 0.47 - 0.45 * float(sail.pull[i]), 0.07)

func _hit_ground(at: Vector3, v: Vector3) -> void:
	var p: CharacterBody3D = game.player
	var speed := v.length()
	if chute["sail"]:
		var sail: Node3D = chute["sail"]
		sail.reparent(game.world)
		# The air goes out of it and it sinks down in front, lines slack.
		var yaw := float(chute["yaw"])
		sail.global_transform = Transform3D(Basis(Vector3.UP, yaw), sail.global_position)
		var stood := sail.global_position
		var last := [0.0]
		sail.create_tween().tween_method(func(k: float) -> void:
			sail.gone = smoothstep(0.0, 1.0, k)
			sail.global_position = stood.lerp(at + Vector3(0, 1.40, 0), minf(1.0, k * 3.0))
			sail.shape(1.0, k * 2.2 - float(last[0]))
			last[0] = k * 2.2, 0.0, 1.0, 2.2)
		get_tree().create_timer(20.0).timeout.connect(sail.queue_free)
	chute = {}
	_pack_off()
	p.model.position = Vector3.ZERO
	p.model.rotation = Vector3(0, p.model.rotation.y, 0)
	_on_foot(at + Vector3(0, 0.05, 0))
	p.set_frozen(false)
	p.velocity = Vector3.ZERO
	var wet: bool = not game.world.water_at(at).is_empty()
	if speed < 7.5 and not wet:
		p._play("land")
		p.landing = 0.5
	if speed > 7.5 and not wet:
		game.city.body.throw(Vector3(v.x, 0, v.z).limit_length(9.0) + Vector3(0, minf(2.5, speed * 0.05), 0), 1.0)
	if speed > (12.0 if wet else 7.5):  # At that speed water is not much softer than the street.
		game.city.body.hurt((speed - (12.0 if wet else 6.5)) * 6.0, "a hard fall" if speed > 14.0 else "a hard landing")

func _hang(delta: float) -> void:
	var p: CharacterBody3D = game.player
	var turn := Input.get_action_strength("move_left") - Input.get_action_strength("move_right")
	var dive := Input.get_action_strength("move_forward") - Input.get_action_strength("move_back")
	chute["yaw"] = float(chute["yaw"]) + turn * delta * 0.9
	var yaw := float(chute["yaw"])
	var want := Vector3(sin(yaw), 0, cos(yaw)) * (6.0 + dive * 3.0) + Vector3(0, -3.6 - dive * 2.0, 0)
	# While the cloth fills it takes hold little by little, never harder than a body bears.
	var open := minf(1.0, float(chute["open"]) + delta / 2.0)
	chute["open"] = open
	var hold := smoothstep(0.26, 0.85, open)  # Nothing holds before the lines are tight.
	var was: Vector3 = chute["v"]
	chute["v"] = was + ((want - was) * lerpf(0.0, 2.4, hold)).limit_length(36.0) * delta + Vector3(0, -p.gravity * (1.0 - hold) * 0.3 * delta, 0)
	var at := p.global_position + (chute["v"] as Vector3) * delta
	var skip: Array[RID] = walls.duplicate()
	skip.append(p.get_rid())
	var way := PhysicsRayQueryParameters3D.create(p.global_position + Vector3(0, 1, 0), at + Vector3(0, 1, 0) + Vector3(sin(yaw), 0, cos(yaw)) * 0.6, 1, skip)
	if not game.get_world_3d().direct_space_state.intersect_ray(way).is_empty():  # A wall: slide down along it.
		at = p.global_position + Vector3(0, (chute["v"] as Vector3).y * delta, 0)
	p.global_position = at
	p.spring_arm.change("air", {"far": 12.5})  # Far enough to see the whole cloth.
	# The body hangs from the shoulders like a weight on a string. The jerk pulls it upright, the legs swing through and settle.
	var lean := clampf(((chute["v"] as Vector3) - was).dot(Vector3(sin(yaw), 0, cos(yaw))) / delta * -0.02, -0.3, 0.3)
	chute["swing"] = float(chute["swing"]) + ((lean - p.model.rotation.x) * (2.0 + 9.0 * hold) * hold - float(chute["swing"]) * (0.5 + 1.0 * hold)) * delta
	_hold_body(Vector3(p.model.rotation.x + float(chute["swing"]) * delta, lerp_angle(p.model.rotation.y, yaw, minf(1.0, delta * 4.0)), lerpf(p.model.rotation.z, turn * -0.25, minf(1.0, delta * 2.5))))
	chute["up"] = (chute["up"] as Vector3).lerp(Vector3(sin(yaw) * 0.10, 1.0, cos(yaw) * 0.10) + Vector3(cos(yaw), 0, -sin(yaw)) * turn * 0.35, minf(1.0, delta * lerpf(0.6, 3.5, hold))).normalized()
	chute["pull"] = (chute["pull"] as Vector2).lerp(Vector2(maxf(turn, 0.0) + maxf(-dive, 0.0) * 0.8, maxf(-turn, 0.0) + maxf(-dive, 0.0) * 0.8), minf(1.0, delta * 3.0))
	var low := ground(at)
	game.hud.meter("Height %d m" % int(at.y - low), clampf((at.y - low) / 120.0, 0.0, 1.0))
	if at.y <= low + 0.05:
		_hit_ground(Vector3(at.x, low, at.z), chute["v"])

func _unhandled_input(event: InputEvent) -> void:
	if not chute.is_empty() and float(chute["open"]) <= 0.0 and not event.is_echo() and (event.is_action_pressed("jump") or event.is_action_pressed("interact")):
		get_viewport().set_input_as_handled()
		open_chute()
		return
	if not mine.is_empty() and mine["kind"] != "heli" and event.is_action_pressed("flaps") and not event.is_echo():
		get_viewport().set_input_as_handled()
		mine["flaps"] = (int(mine["flaps"]) + 1) % 3
		game.sound.play("tool", null, -8.0, 0.7)
		game.hud.comment(["Flaps in.", "Flaps half out: it flies slower and lands softer.", "Flaps full out, for landing."][mine["flaps"]], 2.5)
		return
	if mine.is_empty() or not event.is_action_pressed("interact") or event.is_echo():
		return
	get_viewport().set_input_as_handled()
	var c := mine
	if not c["aloft"]:
		if absf(float(c["speed"])) < 3.0:
			leave()
		else:
			say("Brake first. Space takes the power off.")
	elif c["node"].position.y - ground(c["node"].position) > 28.0:
		jump()
	else:
		say("Too low for a parachute. Land it, or climb.")
