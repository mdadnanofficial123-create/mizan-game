extends Node
## Two trains on the ring. They brake, stop, open their doors and go on. What stands on the track is hit.

const Rail := preload("res://scripts/world/railway.gd")
const Postures := preload("res://scripts/world/postures.gd")
const Soundscape := preload("res://scripts/soundscape.gd")
const TOP := 18.0
const PUSH := 1.3
const WAIT := 14.0
const FARE := 2
const Passenger := preload("res://scripts/world/passenger.gd")
const Coach := preload("res://scripts/coach.gd")
const SEAT := Vector3(-0.59, 0.49, 0.9)

var game: Node3D
var trains: Array[Dictionary] = []
var riding := {}
var skip := false
var outside := false  # The traveller looks at the train from outside.
var cab := false  # The player holds the handle.
var closed := {}  # Crossing: 1 when its barriers are down.
var bell := 0.0
var hit_wait := 0.0
var moving := ""  # "in" or "out" while the traveller goes to the seat or to the platform.
var called := ""  # The station where the waiting player was told that the train is in.

func start() -> void:
	var w: Node3D = game.world
	var kinds := [Rail.car(w, 1), Rail.car(w, 0), Rail.car(w, -1)]
	for i in 2:
		var t := {"d": float(w.rail[i * 3]["d"]), "v": 0.0, "dwell": 8.0, "stop": i * 3, "cars": [], "doors": 0.0}
		for k in 3:
			var c: Node3D = kinds[k] if i == 0 else kinds[k].duplicate()
			w.add_child(c)
			c.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
			var body := AnimatableBody3D.new()
			body.sync_to_physics = false
			var cs := CollisionShape3D.new()
			cs.shape = BoxShape3D.new()
			(cs.shape as BoxShape3D).size = Vector3(2.66, 2.8, 12.8 if k != 1 else 11.2)
			cs.position.y = 1.7
			body.add_child(cs)
			c.add_child(body)
			t["cars"].append(c)
		var hum := AudioStreamPlayer3D.new()
		hum.stream = Soundscape.looped("engine")
		hum.add_to_group("hum")
		hum.unit_size = 7.0
		hum.max_distance = 90.0
		hum.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_PHYSICS_STEP
		hum.autoplay = true
		t["cars"][1].add_child(hum)
		t["hum"] = hum
		trains.append(t)
		_put(t)
	for s: Dictionary in w.rail:
		game.place("rail_" + str(s["id"]), s["spot"], 3.2, func() -> String: return _prompt(s), func() -> void: await travel(s))

## The ticket in your pocket: {"to": station, "paid": bool}. It stays good until it is used, also from another station.
func ticket() -> Dictionary:
	return GameState.city.get("ticket", {})

func _station(id: String) -> Dictionary:
	for s: Dictionary in game.world.rail:
		if str(s["id"]) == id:
			return s
	return {}

func _prompt(s: Dictionary) -> String:
	if game.rides.mode != "":
		return ""
	var to := _station(str(ticket().get("to", "")))
	if not to.is_empty() and not is_same(to, s):
		return "Board the train to %s" % to["name"] if not here(s).is_empty() else "Wait for the train to %s, %d s" % [to["name"], int(due(s))]
	return "Board the train" if not here(s).is_empty() else "Buy a ticket. Next train in %d s" % int(due(s))

## The train that stands at this station now.
func here(s: Dictionary) -> Dictionary:
	for t in trains:
		if t["dwell"] > 1.0 and is_same(game.world.rail[t["stop"]], s):
			return t
	return {}

func due(s: Dictionary) -> float:
	var best := INF
	for t in trains:
		var far := fposmod(float(s["d"]) - float(t["d"]), Rail.total())
		var stops := 0
		for o: Dictionary in game.world.rail:
			if fposmod(float(o["d"]) - float(t["d"]), Rail.total()) < far - 1.0:
				stops += 1
		best = minf(best, far / (TOP * 0.85) + stops * (WAIT + 8.0) + maxf(t["dwell"], 0.0))
	return best

func _put(t: Dictionary) -> void:
	for k in 3:
		var a := Rail.at(float(t["d"]) + (1 - k) * Rail.CAR)
		var c: Node3D = t["cars"][k]
		c.position = a[0]
		c.rotation.y = atan2(a[1].x, a[1].z)
		for q in 2:
			c.get_node("Door%d" % q).position.z = (-2.7 if q == 0 else 2.7) + 1.35 * float(t["doors"])
			c.get_node("Door%d" % q).position.x = 1.34 + 0.05 * minf(1.0, float(t["doors"]) * 6.0)

func _physics_process(delta: float) -> void:
	if trains.is_empty():
		return
	hit_wait = maxf(hit_wait - delta, 0.0)
	for t in trains:
		_run(t, delta)
	_crossing(delta)
	_call()
	if not riding.is_empty():
		var c: Node3D = riding["cars"][1]
		if moving != "":
			riding["dwell"] = clampf(float(riding["dwell"]), 3.0, WAIT - 1.0)  # It waits, with its doors open.
		var p: CharacterBody3D = game.player
		if cab:
			c = riding["cars"][0]
			p.global_position = c.global_transform * Vector3(0.0, 0.55, 5.3)
			p.model.rotation.y = c.rotation.y
		elif moving == "":
			Coach.carry(p, c, "train")

## Whoever waits with a ticket hears that the train is in.
func _call() -> void:
	if ticket().is_empty() or game.rides.mode != "" or game.busy:
		return
	var now := ""
	for s: Dictionary in game.world.rail:
		if game.player.global_position.distance_to(s["spot"]) < 25.0 and str(s["id"]) != str(ticket()["to"]) and not here(s).is_empty():
			now = str(s["id"])
	if now != "" and now != called:
		game.hud.show_toast("Your train is in. Get on with E.", 4.0)
	called = now

func _run(t: Dictionary, delta: float) -> void:
	var stops: Array = game.world.rail
	if t["dwell"] > 0.0:
		t["dwell"] = float(t["dwell"]) - delta
		var open := 1.0 if t["dwell"] > 1.4 and t["dwell"] < WAIT - 0.4 else 0.0
		if open != t.get("aim", 0.0):
			t["aim"] = open
			game.sound.play("slide", t["cars"][1].position, -4.0, 0.8)
		t["doors"] = move_toward(t["doors"], open, delta * 1.1)
		if t["dwell"] <= 0.0:
			# Never closer than one station to the train ahead.
			var other: Dictionary = trains[1] if is_same(t, trains[0]) else trains[0]
			var gap := fposmod(float(other["d"]) - float(t["d"]), Rail.total())
			if gap < 160.0:
				t["dwell"] = 3.0
			else:
				t["stop"] = (int(t["stop"]) + 1) % stops.size()
				game.sound.play("bell", t["cars"][1].position, -2.0, 0.8)
	elif cab and is_same(t, riding):
		_drive(t, delta)
		_strike(t)
	else:
		var left := fposmod(float(stops[t["stop"]]["d"]) - float(t["d"]), Rail.total())
		if left > Rail.total() - 2.0:
			left = 0.0
		var goal := minf(TOP, sqrt(2.0 * PUSH * maxf(left, 0.0)))
		t["v"] = move_toward(float(t["v"]), goal, delta * (PUSH if goal > t["v"] else PUSH * 2.0))
		t["d"] = fposmod(float(t["d"]) + minf(float(t["v"]) * delta, left), Rail.total())
		if left < 0.12:
			t["d"] = float(stops[t["stop"]]["d"])
			t["v"] = 0.0
			t["dwell"] = WAIT
		_strike(t)
	_put(t)
	var hum: AudioStreamPlayer3D = t["hum"]
	hum.volume_db = lerpf(-26.0, -5.0, float(t["v"]) / TOP)
	hum.pitch_scale = 0.45 + 0.5 * float(t["v"]) / TOP

## The player at the handle. W gives power, S brakes. Standing still at a platform opens the doors.
func _drive(t: Dictionary, delta: float) -> void:
	var stops: Array = game.world.rail
	var pedal := Input.get_action_strength("move_forward") - Input.get_action_strength("move_back")
	var v := float(t["v"])
	v = move_toward(v, 26.0 if pedal > 0.0 else 0.0, delta * (1.5 * pedal if pedal > 0.0 else (-2.6 * pedal + 0.12)))
	# A signal keeps two trains apart, whoever drives.
	var other: Dictionary = trains[1] if is_same(t, trains[0]) else trains[0]
	var gap := fposmod(float(other["d"]) - float(t["d"]), Rail.total()) - 60.0
	if v * v > maxf(gap, 0.0) * 5.0:
		v = move_toward(v, 0.0, delta * 3.4)
		if v > 1.0:
			game.hud.show_toast("Red signal. The brakes come on by themselves.", 2.0)
	t["v"] = v
	t["d"] = fposmod(float(t["d"]) + v * delta, Rail.total())
	var total := Rail.total()
	var to_go := fposmod(float(stops[t["stop"]]["d"]) - float(t["d"]) + 30.0, total) - 30.0
	if to_go > total - 60.0:
		to_go -= total
	game.hud.meter("%d km/h    %s in %d m" % [int(v * 3.6), stops[t["stop"]]["name"], int(to_go)], v / 26.0)
	if v < 0.05 and absf(to_go) < 6.0:
		t["v"] = 0.0
		t["dwell"] = WAIT
		var good := absf(to_go) < 1.5
		GameState.practise("driving", 4.0 if good else 2.0)
		game.hud.show_toast("The doors stop at the marks. \"MashaAllah,\" says the driver, \"like you were born here.\"" if good else "A little off the mark, but everybody gets out.", 4.0)
	elif to_go < -14.0:
		t["stop"] = (int(t["stop"]) + 1) % stops.size()
		game.city.needs.add("stress", 6.0)
		game.hud.show_toast("Faces fly past on the platform. \"That was a stop,\" says the driver quietly.", 4.0)

## Whoever stands on the track, and any car left there.
func _strike(t: Dictionary) -> void:
	if float(t["v"]) < 2.0 or hit_wait > 0.0:
		return
	var p: CharacterBody3D = game.player
	var v: float = t["v"]
	for c: Node3D in t["cars"]:
		if game.rides.mode in ["", "bike"] and _inside(c, p.global_position, 0.35) and not p.down:
			hit_wait = 2.0
			if game.rides.mode == "bike":
				game.rides.leave_bike()
			var side := signf(c.to_local(p.global_position).x + 0.01)
			p.global_position += c.basis.x * side * 1.2
			game.sound.play("thud", p.global_position, 4.0, 0.7)
			game.city.body.throw(c.basis.z * v * 0.5 + c.basis.x * side * 4.0 + Vector3(0, 3.0, 0), 1.8)
			game.city.body.hurt(minf(v * 4.5, 85.0), "a train")
			game.hud.show_toast("You were on the track. The driver had no chance to stop.", 6.0)
			return
		for car: CharacterBody3D in game.rides.fleet:
			if car.visible and _inside(c, car.global_position, 1.2):
				hit_wait = 2.0
				t["v"] = v * 0.6
				var side := signf(c.to_local(car.global_position).x + 0.01)
				car.hit_at = car.global_position - c.basis.z * 1.0 + Vector3(0, 0.8, 0)
				car.speed = 0.0
				var way := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
				way.tween_property(car, "global_position", car.global_position + c.basis.z * v * 0.45 + c.basis.x * side * 4.4, 0.9)
				way.parallel().tween_property(car, "rotation:y", car.rotation.y + side * 1.7, 0.9)
				car.crashed.emit(v + 4.0)
				return

func _inside(c: Node3D, at: Vector3, room: float) -> bool:
	var q := c.to_local(at)
	return absf(q.x) < 1.3 + room and absf(q.z) < 6.65 + room and at.y < 1.6

func _crossing(delta: float) -> void:
	bell -= delta
	var ring := false
	for c: Array in Rail.crossings():
		var here_d: float = c[0]
		var near := trains.any(func(t: Dictionary) -> bool:
			var far := fposmod(here_d - float(t["d"]) + 24.0, Rail.total())
			return far < 130.0 and (float(t["v"]) > 0.5 or t["dwell"] < 3.0))
		closed[here_d] = move_toward(closed.get(here_d, 0.0), 1.0 if near else 0.0, delta * 0.45)
		for b: Dictionary in game.world.barriers:
			if b["d"] == here_d:
				b["pole"].rotation.x = b["side"] * 1.4 * (1.0 - smoothstep(0.0, 1.0, closed[here_d]))
				b["shape"].disabled = closed[here_d] < 0.7
		if near and bell < 0.0:
			ring = true
			var at: Vector3 = Rail.at(here_d)[0]
			if at.distance_to(game.player.global_position) < 70.0:
				game.sound.play("bell", at + Vector3(4, 2.5, 4), -6.0, 1.4)
	if ring:
		bell = 0.7

## Where traffic has to wait, in the form that traffic.gd asks for: [place, radius, "barrier"].
func shut() -> Array:
	return game.world.barriers.filter(func(b: Dictionary) -> bool: return closed.get(b["d"], 0.0) > 0.02).map(func(b: Dictionary) -> Array: return [b["stop"], 2.6, "barrier"])

# --- Travelling --------------------------------------------------------------

func travel(from: Dictionary) -> void:
	var kept := _station(str(ticket().get("to", "")))
	if not kept.is_empty() and not is_same(kept, from):
		await _platform(from, kept)
		return
	var list: Array = game.world.rail
	var first := list.find(from)
	var to_list := []
	for i in range(1, list.size()):
		to_list.append(list[(first + i) % list.size()])
	var rows := to_list.map(func(s: Dictionary) -> Dictionary: return {"text": s["name"], "note": "%d stops" % (to_list.find(s) + 1) if to_list.find(s) > 0 else "The next stop", "right": FARE})
	rows.append({"text": "Ask to drive it", "note": "The driver shows you the handle and stays beside you", "off": "" if not here(from).is_empty() else "Wait until a train stands here"})
	var i: int = await game.sheet.open(from["name"], "The ring line. A ride costs %d coins. You have %d." % [FARE, GameState.coins], rows)
	if i < 0:
		return
	if i == to_list.size():
		var mine := here(from)
		if not mine.is_empty():
			_take_cab(mine)
		return
	var to: Dictionary = to_list[i]
	var paid := true
	if GameState.coins < FARE or not GameState.spend(FARE):
		paid = false
		if await game.popup.ask("The machine", "You do not have %d coins." % FARE, ["Do not ride", "Ride without a ticket"], 0) == 0:
			return
	GameState.city["ticket"] = {"to": str(to["id"]), "paid": paid}
	await _platform(from, to)

## On the platform with a ticket. Waiting on foot never holds the player: the ticket is kept, and the city goes on.
func _platform(from: Dictionary, to: Dictionary) -> void:
	var t := here(from)
	if t.is_empty():
		called = ""
		var pick: int = await game.popup.ask("Platform", "The next train comes in about %d seconds. Your ticket to %s stays good until you use it." % [int(due(from)), to["name"]], ["Sit and wait", "Stand and wait", "Return the ticket"], 1)
		if pick == 2:
			if ticket().get("paid", false):
				GameState.coins += FARE
				GameState.stats_changed.emit()
			GameState.city.erase("ticket")
			return
		if pick != 0:
			return
		await game.hud.fade_to(1.0)
		t = _bring(from)
		PrayerClock.advance(0.05)
		await game.hud.fade_to(0.0)
	var paid: bool = ticket().get("paid", true)
	GameState.city.erase("ticket")
	await _ride(t, from, to, paid)

func _ride(t: Dictionary, from: Dictionary, to: Dictionary, paid: bool) -> void:
	var list: Array = game.world.rail
	var stops := posmod(list.find(to) - list.find(from), list.size())
	if not await _get_on(t):
		return
	game.hud.show_lines("", "Ring line to " + str(to["name"]), "E skips the ride. R looks from outside")
	if not paid:
		_inspector.call_deferred()
	var time := 0.0
	while not (is_same(list[t["stop"]], to) and t["dwell"] > 0.0 and t["dwell"] < WAIT - 1.0) and not skip and time < 400.0 and not riding.is_empty():
		await get_tree().physics_frame
		time += get_physics_process_delta_time()
	if riding.is_empty():
		return
	if not is_same(list[t["stop"]], to) or t["dwell"] <= 0.0:
		await game.hud.fade_to(1.0)
		_bring(to, t)
		PrayerClock.advance(0.02 * stops)
		await get_tree().physics_frame
		game.player.spring_arm.cut()
		game.hud.fade_to(0.0)
	await _get_off(t, to)
	game.hud.comment("%s. Mind the gap." % to["name"])

## Puts a train at a station, as if time had passed.
func _bring(s: Dictionary, t := {}) -> Dictionary:
	if t.is_empty():
		t = trains[0] if fposmod(float(s["d"]) - float(trains[0]["d"]), Rail.total()) < fposmod(float(s["d"]) - float(trains[1]["d"]), Rail.total()) else trains[1]
	var other: Dictionary = trains[1] if is_same(t, trains[0]) else trains[0]
	if absf(wrapf(float(other["d"]) - float(s["d"]), -Rail.total() / 2.0, Rail.total() / 2.0)) < 90.0:
		var k: int = (game.world.rail.find(s) + 3) % game.world.rail.size()
		other.merge({"stop": k, "d": float(game.world.rail[k]["d"]), "v": 0.0, "dwell": WAIT}, true)
	t.merge({"stop": game.world.rail.find(s), "d": float(s["d"]), "v": 0.0, "dwell": WAIT - 1.5}, true)
	_put(t)
	return t

## In through the open door and onto the seat. The train waits for it.
func _get_on(t: Dictionary) -> bool:
	var p: CharacterBody3D = game.player
	var c: Node3D = t["cars"][1]
	if not Passenger.can(p.model, "train"):
		t["dwell"] = maxf(float(t["dwell"]), 4.0)
		_board(t)
		return true
	riding = t
	skip = false
	outside = false
	moving = "in"
	game.rides.mode = "train"
	p.set_frozen(true)
	game.city.arms.put_away()
	_spare(t)
	_see_door()
	t["dwell"] = 6.0
	await game.rides._walk_round(c, c.to_global(Passenger.PLACES["train"]["before"]), 1.0, 1.34, 40.0)
	p.face(p.global_position - c.global_basis.x)
	p._play("idle")
	while moving == "in" and float(t["doors"]) < 0.95:
		await get_tree().physics_frame
	if moving != "in":
		return false
	await Passenger.enter(p.model, c, "train", c.to_local(p.global_position).y, game.rides._goes_along(c, SEAT, Passenger.seconds(Passenger.IN["train"]) + 1.0))
	if moving != "in":
		return false
	moving = ""
	t["dwell"] = 2.4
	_see(true)
	return true

## Up from the seat, out by the door, and one stands on the platform.
func _get_off(t: Dictionary, s: Dictionary) -> void:
	var p: CharacterBody3D = game.player
	var c: Node3D = t["cars"][1]
	if not Passenger.can(p.model, "train"):
		await _alight(s)
		return
	moving = "out"
	game.hud.hide_lines()
	_see_door()
	t["dwell"] = 6.0
	while moving == "out" and float(t["doors"]) < 0.8:
		await get_tree().physics_frame
	if moving != "out":
		return
	var to: Vector3 = c.to_global(Vector3(2.05, 0, 2.56))
	to.y = float(s["out"].y) - 0.05
	await Passenger.leave(p.model, c, "train", c.to_local(to).y, game.rides._goes_along(c, c.to_local(to), Passenger.seconds(Passenger.OUT["train"]) + 1.0))
	if moving != "out":
		return
	moving = ""
	riding = {}
	game.rides.mode = ""
	Coach.stand(p, p.model.global_position, p.model.global_rotation.y)

func _spare(t: Dictionary) -> void:
	var p: CharacterBody3D = game.player
	p.get_node("CollisionShape3D").set_deferred("disabled", true)
	for c: Node3D in t["cars"]:
		p.spring_arm.spare((c.find_children("*", "AnimatableBody3D", true, false)[0] as CollisionObject3D).get_rid())

## From the platform through the open door.
func _see_door() -> void:
	var c: Node3D = riding["cars"][1]
	var arm: Node3D = game.player.spring_arm
	arm.leave("inside")
	arm.leave("train")
	arm.ask("door", {"of": c, "as_long": func() -> bool: return moving != "", "at": func() -> Vector3: return c.get_global_transform_interpolated() * Vector3(1.0, 0.35, 2.4),
		"yaw": c.rotation.y + PI * 0.36, "pitch": -0.10, "turn": 0.8, "far": 3.6})

func _board(t: Dictionary) -> void:
	var p: CharacterBody3D = game.player
	riding = t
	skip = false
	game.rides.mode = "train"
	p.set_frozen(true)
	p.get_node("CollisionShape3D").set_deferred("disabled", true)
	Postures.take(p.model, Passenger.seated(p.model, "train", SEAT)[1], 0.4)
	_spare(t)
	outside = false
	_see(true)
	game.sound.play("cloth")

## The driver sees the track. A traveller stands, as it were, in the aisle and sees the carriage and themselves; the key R goes outside and back.
func _see(dark := false) -> void:
	var c: Node3D = riding["cars"][0 if cab else 1]
	var eye := Vector3(0.0, 2.05, 5.3) if cab else Vector3(0.25, 2.0, SEAT.z - 2.3)
	var here := func() -> bool: return not riding.is_empty()
	var arm: Node3D = game.player.spring_arm
	arm.leave("inside")
	arm.leave("train")
	if outside:
		arm.ask("train", {"of": c, "at": func() -> Vector3: return c.get_global_transform_interpolated().origin, "behind": func() -> float: return c.rotation.y + PI + 0.9, "yaw": c.rotation.y + PI + 0.9, "pitch": -0.15, "turn": 0.0, "as_long": here})
	else:
		arm.ask("inside", {"of": c, "at": func() -> Vector3: return c.get_global_transform_interpolated() * eye, "along": c, "yaw": c.rotation.y + PI + (0.0 if cab else -0.18), "pitch": -0.06 if cab else -0.25, "turn": 0.0, "as_long": here})
	arm.cut()

func _take_cab(t: Dictionary) -> void:
	_board(t)
	cab = true
	game.player.model.visible = false
	_see(true)
	t["dwell"] = minf(float(t["dwell"]), 5.0)
	game.hud.comment("W gives power, S brakes. Stop at the marks of each platform. E gets out while the doors are open.", 8.0)

func _leave_cab() -> void:
	cab = false
	game.player.model.visible = true
	game.hud.meter("", 0.0)
	await _alight(game.world.rail[riding["stop"]])

func _alight(s: Dictionary) -> void:
	await game.hud.fade_to(1.0)
	if not riding.is_empty():
		let_go()
		game.player.global_position = s["out"]
	await game.hud.fade_to(0.0)

## Off the train at once, wherever it is.
func let_go() -> void:
	var p: CharacterBody3D = game.player
	riding = {}
	moving = ""
	Passenger.Strides.let_go(p.model)
	p.alive.feet_on = true
	p.model.position = Vector3.ZERO
	if cab:
		cab = false
		p.model.visible = true
		game.hud.meter("", 0.0)
	game.hud.hide_lines()
	game.rides.mode = ""
	Postures.release(p.model)
	p.anim.play("idle")
	p.get_node("CollisionShape3D").set_deferred("disabled", false)
	p.spring_arm.settle()
	p.set_frozen(false)

func _inspector() -> void:
	await game.actions.wait(6.0)
	if riding.is_empty():
		return
	if randf() < 0.45:
		skip = true
		game.city.law.offence("no_ticket", true)
		game.hud.comment("\"Tickets, please.\" The whole carriage looks at its shoes. So do you.", 6.0)
	else:
		GameState.deed("people", "no_ticket", "Rode the train without a ticket", -2.0, {"choice": "no_ticket"})

func _unhandled_input(event: InputEvent) -> void:
	if moving != "":
		return
	if not riding.is_empty() and event.is_action_pressed("handle") and not event.is_echo():
		get_viewport().set_input_as_handled()
		outside = not outside
		_see()
		return
	if not riding.is_empty() and event.is_action_pressed("interact") and not event.is_echo():
		get_viewport().set_input_as_handled()
		if cab:
			if float(riding["dwell"]) > 0.0:
				_leave_cab()
			else:
				game.hud.show_toast("Not while it moves. Stop at a platform first.", 3.0)
			return
		skip = true
