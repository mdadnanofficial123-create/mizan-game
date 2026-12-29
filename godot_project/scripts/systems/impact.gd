extends Node
## What happens when wheels meet people. A driver can hit somebody, and a careless step can put you under a car.
## Children always jump clear and nobody dies, but the one who was hit is hurt, and what you do next is remembered.

const Names := preload("res://scripts/names.gd")
const Options := preload("res://scripts/options.gd")
const Tumble := preload("res://scripts/world/tumble.gd")

var game: Node3D
var recent := {}  # Person: when they were last hit or jumped clear.
var time := 0.0
var noticed := {}  # Person: [when they saw it coming, whether they will be quick enough].
var case := {}  # The person you hit: {n, speed, at, left, tended}.
var others: Array[Dictionary] = []  # The rest, when it was more than one. Each of them needs help.
var helper: Area3D

func start() -> void:
	helper = game.place("impact_help", Vector3(0, -60, 0), 2.6, func() -> String:
		return "" if case.is_empty() or game.busy or game.rides.mode == "drive" else "Help %s" % Names.mid(case["n"]), func() -> void: await tend())

func _physics_process(delta: float) -> void:
	if not GameState.explore:
		return
	time += delta
	var p: CharacterBody3D = game.player
	var c: CharacterBody3D = game.rides.under_way()
	if c:
		_let_through(c)
		if absf(c.speed) > 1.6:
			_sweep(c.global_position, c.basis, c.speed, float(c.spec["half"]), float(c.spec["wide"]), c)
	elif p.ride and p.ride_speed > 2.6:
		_sweep(p.global_position, p.model.global_basis, p.ride_speed, 0.85, 0.28, null)
	elif game.rides.mode == "" and not p.down and not p.frozen and p.seat.is_empty():
		_traffic_hits_player()
	if case.is_empty() and not others.is_empty():
		case = others.pop_front()
	if not case.is_empty():
		_follow_case(delta)

## A vehicle is not stopped by a body as by a wall. Whoever stands or lies there is struck, thrown or run over, see _sweep. At walking
## pace those who stand hold it up.
func _let_through(c: CharacterBody3D) -> void:
	var fast := absf(c.speed) > 1.6
	if not c.has_meta("through"):
		c.set_meta("through", {})
	var through: Dictionary = c.get_meta("through")  # Person: whether the vehicle goes through where they stand.
	for n: Node3D in game.crowd.around(c.global_position) + game.crowd.around(c.global_position + c.basis.z * signf(c.speed) * 6.0):
		if n.body == null:
			continue
		var free: bool = fast or n.has_meta("down")
		if free != bool(through.get(n, false)):
			through[n] = free
			if free:
				c.add_collision_exception_with(n.body)
			else:
				c.remove_collision_exception_with(n.body)

## Everybody in the way of a moving vehicle steps aside if there is time, and is thrown if there is not.
func _sweep(at: Vector3, basis: Basis, speed: float, half: float, wide: float, car: CharacterBody3D) -> void:
	var way := basis.z * signf(speed)
	for cat: Node3D in get_tree().get_nodes_in_group("animals"):
		var to: Vector3 = cat.global_position - at
		if absf(to.y) < 1.5 and cat.fine and absf(to.dot(basis.x)) < wide + 0.25 and to.dot(way) > -half and to.dot(way) < half + maxf(0.4, absf(speed) * 0.35):
			if Options.on("animals") and to.dot(way) < half + 0.4 and absf(speed) > 3.0:
				cat.struck(way * absf(speed))
				game.sound.play("thud", cat.global_position, -4.0, 1.5)
				GameState.deed("people", "hit_animal", "Ran over a cat", -6.0, {"choice": "hit", "barakah": -3.0})
				game.hud.comment("A small thing under the wheels. It limps off to a corner, and you know what you did.", 5.0)
			elif not cat.scared:
				cat.dash(basis.x * (signf(to.dot(basis.x)) if absf(to.dot(basis.x)) > 0.05 else 1.0) * (wide + 1.6))
	for n: Node3D in game.crowd.around(at) + game.crowd.around(at + way * 6.0):
		if not n.visible or n.has_meta("dead") or time - float(recent.get(n, -9.0)) < 1.6:
			continue
		var to: Vector3 = n.global_position - at
		if absf(to.y) > 2.0:
			continue
		var side := to.dot(basis.x)
		var ahead := to.dot(way) - half
		if absf(side) > wide + 0.42 or ahead > maxf(1.0, absf(speed) * 0.75) or to.dot(way) < -half:
			continue
		if n.has_meta("down"):
			if car and Options.on("run_over") and ahead < -0.6 and not game.actions.is_child(n):
				_run_over(n, absf(speed), car)
			continue
		var child: bool = game.actions.is_child(n) or not Options.on("run_over")
		# At speed it is noticed earlier, or their own body would stop the car between two looks.
		if ahead < 0.36 + absf(speed) * 0.035 and not child:
			recent[n] = time
			struck(n, way, absf(speed), side, car)
			continue
		if time - float(noticed.get(n, [-9.0])[0]) > 4.0:
			noticed[n] = [time, randf() < clampf(0.75 - absf(speed) / 13.0, 0.04, 0.6)]
		if child or noticed[n][1]:
			# A child is always quick enough.
			recent[n] = time
			var off := signf(side) if absf(side) > 0.05 else 1.0
			if not _jump_clear(n, basis.x * off * (wide + 0.95 - absf(side)), basis.x * -off * (wide + 0.95 + absf(side))) and child and car:
				car.speed = 0.0  # A wall on both sides. Nobody drives into a child.

## The wheels go over somebody who lies in the road.
func _run_over(n: Node3D, speed: float, car: CharacterBody3D) -> void:
	recent[n] = time
	car.speed *= 0.8
	game.city.body.shake(0.4)
	game.sound.play("thud", n.global_position, 2.0, 0.8)
	car.jolt(1.6)
	var id: String = game.actions.id_of(n)
	GameState.deed("people", "run_over", "Drove over somebody who lay in the road", -10.0, {"harmed": id, "who": [id], "choice": "hit"})
	game.city.harm.hurt(n, 22.0 + speed * 4.0, "chest", 1.0, true, "road")

## Out of the way, to the nearer side or else to the other, and never through a wall. False when there is no room.
func _jump_clear(n: Node3D, near: Vector3, other: Vector3) -> bool:
	if n.rest_pose != "":
		return false
	var by := near * _free_share(n, near)
	var room := by.length() > near.length() - 0.05
	if not room and _free_share(n, other) >= 1.0:
		by = other
		room = true
	n.anim.speed_scale = 1.0
	n.anim.play("dodge", 0.08)
	var was: bool = n.busy
	n.busy = true
	var t := create_tween().set_trans(Tween.TRANS_SINE)
	t.tween_property(n, "global_position", n.global_position + by, maxf(0.3, by.length() / 4.5))  # As fast as somebody leaps.
	t.tween_interval(0.5)
	t.tween_callback(func() -> void:
		if is_instance_valid(n) and not n.has_meta("down"):
			n.busy = was)
	if game.rides.mode == "drive" and randf() < 0.4:
		game.hud.show_toast(["\"Slow down!\"", "\"Fear Allah! There are people here!\"", "\"Watch the road!\""].pick_random(), 2.5)
	return room

## How much of the way a body can go before it meets something solid that is not the vehicle: 0 to 1.
func _free_share(n: Node3D, by: Vector3) -> float:
	var q := PhysicsShapeQueryParameters3D.new()
	var body := CapsuleShape3D.new()
	body.radius = 0.24
	body.height = maxf(0.5, float(n.tall) - 0.4)
	q.shape = body
	q.transform.origin = n.global_position + Vector3(0, 0.38 + body.height / 2.0, 0)
	q.motion = by
	q.collision_mask = 1
	q.exclude = [n.body.get_rid()]
	return n.get_world_3d().direct_space_state.cast_motion(q)[0]

func struck(n: Node3D, way: Vector3, speed: float, side: float, car: CharacterBody3D) -> void:
	var p: CharacterBody3D = game.player
	game.sound.play("hit", n.global_position, 3.0)
	if n.rest_pose != "":
		game.Postures.release(n.model)
		n.rest_pose = ""
	n.busy = true
	n.set_meta("down", true)
	if game.fight.foe == n:
		game.fight._end("left")
	var bike := car == null
	var push := way * speed * (0.45 if bike else 0.72) + Vector3(0, 1.4 + minf(speed * (0.10 if bike else 0.24), 4.2), 0) + way.cross(Vector3.UP) * -signf(side) * minf(speed * 0.12, 1.5)
	var hard := speed > (99.0 if bike else 4.0)
	var fall := Tumble.fling(n, push, -1.0 if hard else 2.4, func(f: float) -> void: game.sound.play("thud", n.global_position, clampf(f - 7.0, -8.0, 2.0)))
	if fall.loose and not bike:  # The bumper takes the legs away, and the body goes over the bonnet.
		for leg: String in ["shin.L", "shin.R", "thigh.L", "thigh.R"]:
			fall.loose.strike(leg, way * speed * 0.45)
		fall.loose.strike("chest", way * speed * -0.22)
		fall.loose.strike("head", way * speed * -0.30)
	if not hard:
		fall.up.connect(func() -> void:
			n.remove_meta("down")
			game.fight._resume(n))
	if bike:
		p.ride_speed *= 0.2
		if speed > 4.2:
			game.city.body.throw(way * speed * 0.5 + Vector3(0, 1.8, 0), 1.2)
			game.city.body.hurt(speed * 1.6, "a fall from the bicycle")
	else:
		# A person weighs about 75 kg. The vehicle hardly feels it: at most the bonnet is dented.
		car.speed *= car.weight / (car.weight + 75.0) if not car.two_wheels() else 0.4
		car.last_speed = car.speed
		if speed > 9.0 and not car.two_wheels():
			var at := Vector3(clampf(side, -float(car.spec["wide"]) * 0.8, float(car.spec["wide"]) * 0.8), 0.75, float(car.spec["half"]) * signf(car.speed))
			car.take(minf((speed - 9.0) * 0.08, 1.0), at)
			game.city.wreck.crumple(car, at, minf((speed - 9.0) * 0.003, 0.04))
		game.city.body.shake(0.5)
		if car.two_wheels() and speed > 7.0:
			game.rides.thrown_off(way * speed * 0.6 + Vector3(0, 2.4, 0))
	var id: String = game.actions.id_of(n)
	var who := Names.mid(n)
	game.city.mind.happened("hit", n.global_position, n)
	GameState.deed("people", "hit_person", "Hit %s with a %s" % [who, "bicycle" if bike else "vehicle"], -3.0 if not hard else -8.0, {"harmed": id, "who": [id], "choice": "hit"})
	GameState.change_trust(id, -14.0 if hard else -6.0)
	var harm: Node = game.city.harm
	if not game.actions.is_child(n):
		# About 60 km/h kills. Slower than that, a life can still be saved.
		var amount := speed * (2.2 if bike else 6.2)
		var ends: bool = not bike and harm.health(n) - amount <= 0.0 and speed > 12.0 and Options.on("deaths")
		if ends and not "id" in n and not n.has_meta("scene"):
			fall.rest = -1.0
			harm.hurt(n, amount * 0.3, "brow_l", 1.0, true, "road")
			harm.die(n, "road", true)
			return
		harm.hurt(n, minf(amount, maxf(0.0, harm.health(n) - 5.0)), "brow_r" if hard else "knee_l", minf(1.0, speed / 13.0), true, "road")
		harm.hurt(n, 0.0, "knee_r", minf(1.0, speed / 14.0), true, "road")
	game.city.needs.add("stress", 14.0 if hard else 5.0)
	if hard:
		if not case.is_empty():
			others.append(case)
		case = {"n": n, "speed": speed, "fall": fall, "left": 60.0, "tended": false}
		game.hud.show_toast("You have hit %s. Stop, get out and help. Driving on makes it far worse." % who, 7.0)
	else:
		game.hud.show_toast("%s: \"%s\"" % [Names.short(n), ["Look where you are going!", "My knee! Are you blind?", "Ya Allah! Slow down!"].pick_random()], 4.0)

func _follow_case(delta: float) -> void:
	var n: Node3D = case["n"]
	if not is_instance_valid(n):
		case = {}
		helper.global_position = Vector3(0, -60, 0)
		return
	helper.global_position = n.global_position
	if game.busy:
		return
	case["left"] -= delta
	var far: float = n.global_position.distance_to(game.player.global_position)
	if far > 55.0 or case["left"] <= 0.0:
		_leave_case()

func _close() -> Dictionary:
	var c := case
	case = {}
	helper.global_position = Vector3(0, -60, 0)
	return c

## Driving on. Somebody always sees the number plate, or you do, at night.
func _leave_case() -> void:
	var c := _close()
	var id: String = game.actions.id_of(c["n"])
	GameState.deed("people", "hit_and_run", "Left somebody hurt in the road", -22.0, {"choice": "fled", "barakah": -10.0, "harmed": id, "who": [id]})
	GameState.change_trust(id, -30.0)
	game.city.law.offence("hit_run", true)
	if game.city.harm.health(c["n"]) < 45.0 and not "id" in c["n"] and randf() < 0.4 and Options.on("deaths"):
		game.city.harm.die(c["n"], "road", true)
		return
	game.hud.show_toast("Others stop where you did not. An ambulance is coming, and so are questions.", 6.0)
	_when_unseen(c["n"], c["fall"])

## Nobody vanishes before your eyes: they lie there until you are far off or look away.
func _when_unseen(n: Node3D, fall: Node) -> void:
	while is_instance_valid(n) and not game.crowd.may_go(n.global_position):
		await get_tree().create_timer(1.0, false).timeout
	if is_instance_valid(n) and not n.has_meta("dead") and not n.has_meta("dying"):
		_carried_away(n, fall)

func tend() -> void:
	var n: Node3D = case["n"]
	var id: String = game.actions.id_of(n)
	var who := Names.mid(n)
	var skilled := GameState.skill("aid") >= 1
	game.player.face(n.global_position)
	game.player.act("pick_up")
	await game.actions.wait(0.7)
	var pick: int = await game.popup.ask(Names.head(n), "%s lies on the road, awake and very pale. \"My leg. I cannot feel... stay, please stay.\"" % Names.start(n), ["Call an ambulance", "Use your training" if skilled else "Pull them off the road", "Offer 40 coins", "Walk away"], game.popup.LAST)
	if pick == 3 or pick < 0:
		case["left"] = minf(case["left"], 12.0)
		return
	var c := _close()
	match pick:
		0:
			GameState.deed("people", "hit_person_help", "Stayed with the person you hurt", 7.0, {"choice": "stayed", "barakah": 2.0, "who": [id]})
			GameState.change_trust(id, 14.0)
			_costs(30)
			game.hud.show_toast("You say the shahada with them, slowly, and hold on until the siren stops. You pay for the treatment. It is their right.", 7.0)
		1:
			GameState.practise("aid", 8.0)
			GameState.deed("people", "hit_person_help", "Gave first aid to the person you hurt" if skilled else "Tried to help and moved somebody who was hurt", 9.0 if skilled else 2.0, {"choice": "aid", "who": [id]})
			GameState.change_trust(id, 18.0 if skilled else 5.0)
			_costs(18 if skilled else 45)
			game.hud.show_toast("\"Whoever did this knew what they were doing,\" says the medic. You pay for the treatment." if skilled else "The medic winces. \"Next time, do not move them.\" The treatment costs more, and you pay it.", 7.0)
		2:
			GameState.coins = maxi(0, GameState.coins - 40)
			GameState.deed("people", "hit_person_help", "Paid somebody you hurt to say nothing", -9.0, {"choice": "hushed", "barakah": -8.0, "harmed": id, "who": [id]})
			game.hud.comment("The coins lie in an open hand. Neither of you says salam.", 6.0)
	GameState.stats_changed.emit()
	await game.hud.fade_to(1.0, 0.5)
	PrayerClock.advance(0.5)
	_carried_away(n, c["fall"])
	await game.hud.fade_to(0.0, 0.5)

func _costs(coins: int) -> void:
	var now := mini(GameState.coins, coins)
	GameState.coins -= now
	if now < coins:
		game.city.law.fines.append({"what": "Treatment of somebody you hurt", "cost": coins - now, "day": GameState.day})

## Out of sight for a while, then on their way again somewhere else.
func _carried_away(n: Node3D, fall: Node) -> void:
	if is_instance_valid(fall):
		fall.queue_free()
	n.visible = false
	get_tree().create_timer(90.0, false).timeout.connect(func() -> void:
		if not is_instance_valid(n) or n.has_meta("dead"):
			return
		while is_instance_valid(n) and not n.has_meta("post") and not "id" in n and not game.crowd.may_go(n.global_position):  # Nor do they stand there again all at once.
			await get_tree().create_timer(2.0, false).timeout
		if not is_instance_valid(n) or n.has_meta("dead"):
			return
		game.Postures.release(n.model)
		n.remove_meta("down")
		n.visible = true
		if n.has_meta("post") or "id" in n:
			var at: Array = n.stop["pos"] if "id" in n else n.get_meta("post")["pos"]
			n.global_position = Vector3(at[0], at[1], at[2])
		game.fight._resume(n))

## Stepping out right in front of a car.
func _traffic_hits_player() -> void:
	var p: CharacterBody3D = game.player
	for c: Dictionary in game.rides.traffic.cars:
		if c["v"] < 2.2:
			continue
		var node: Node3D = c["node"]
		var to: Vector3 = p.global_position - node.global_position
		if to.length_squared() > 60.0 or absf(to.y) > 1.6:
			continue
		var ahead := to.dot(node.basis.z)
		if absf(to.dot(node.basis.x)) < c["wide"] + 0.25 and ahead > 0.0 and ahead < c["half"] + 0.45:
			hit_player(node.basis.z, c["v"])
			c["v"] = 0.0
			c["dwell"] = 5.0
			return

func hit_player(way: Vector3, speed: float) -> void:
	game.sound.play("hit", null, 3.0)
	game.sound.play("skid")
	game.city.body.throw(way * speed * 0.8 + Vector3(0, 1.4 + speed * 0.28, 0), 2.0)
	game.city.body.hurt(8.0 + speed * 4.2, "a car")
	game.hud.show_toast("The driver jumps out. \"You stepped right in front of me! Are you hurt?\"" if speed < 7.0 else "Brakes, a blow, and the sky turning over.", 5.0)
