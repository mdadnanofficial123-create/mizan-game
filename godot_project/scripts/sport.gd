extends Node
## Friendly wrestling on the sand ring and a race around the pitch, both in the big park; at the lake a cycle race and a swimming race.
## All races are one function over one table (RACES): rings to pass, a rival with a pace of their own, breath, a best time.
## Rules are said first, hands are shaken before and after, and nobody is hurt.

const Names := preload("res://scripts/names.gd")
const Tumble := preload("res://scripts/world/tumble.gd")
const Interactable := preload("res://scripts/interactable.gd")
const Kit := preload("res://scripts/world/kit.gd")
const Style := preload("res://scripts/ui/style.gd")
const Moves := preload("res://scripts/world/moves.gd")
const Look := preload("res://scripts/world/character_look.gd")

const RING := Vector3(-34.2, 0, 72.6)
const START := Vector3(-41.4, 0, 51.0)
## Corners of the race. The last one is the finish.
const COURSE := [Vector3(-41.4, 0, 48.6), Vector3(-81.0, 0, 48.6), Vector3(-81.0, 0, 81.0), Vector3(-41.4, 0, 81.0), Vector3(-41.4, 0, 52.0)]
const LAKE := Vector3(-124.0, 0, 257.0)  # Where the friend at the lake stands.
## name, start, rings, how near one has to come (reach), seconds of hurrying and of getting the breath back, the longest time, how far one may
## stray from the middle, the rival's metres a second to each ring, height of the rings, key of the best time.
const RACES := {
	"run": {"start": START, "gates": COURSE, "reach": 2.4, "breath": [13.0, 22.0], "most": 120.0, "mid": Vector3(-61, 0, 65), "stray": 60.0, "paces": [5.4, 4.9, 4.4, 4.7, 5.3], "y": 0.05, "best": "best_race", "deed": "Ran a fair race"},
	"ride": {"start": Vector3(-111.0, 0, 258.0), "gates": [Vector3(-111, 0, 284), Vector3(-114, 0, 312), Vector3(-151, 0, 315), Vector3(-187, 0, 312), Vector3(-191, 0, 284), Vector3(-187, 0, 256), Vector3(-151, 0, 253), Vector3(-115, 0, 254)],
		"laps": 2, "reach": 4.2, "breath": [17.0, 15.0], "most": 240.0, "mid": Vector3(-151, 0, 284), "stray": 75.0, "paces": [8.6, 8.9, 8.3, 7.9, 8.2, 8.5, 8.0, 9.0], "y": 0.05, "best": "best_ride", "deed": "Rode a fair race"},
	"swim": {"start": Vector3(-125, -0.35, 274), "gates": [Vector3(-128, 0, 282), Vector3(-130, 0, 298), Vector3(-146, 0, 299), Vector3(-160, 0, 295), Vector3(-160, 0, 277), Vector3(-144, 0, 270)],
		"reach": 2.4, "breath": [20.0, 18.0], "most": 240.0, "mid": Vector3(-146, 0, 284), "stray": 45.0, "paces": [2.5, 2.3, 2.1, 2.15, 2.2, 2.6], "y": -0.38, "best": "best_swim", "deed": "Swam a fair race"}}
## What the partner does, and the key that answers it.
const TRIES := [["pushes forward", "lean in", "move_forward", "W"], ["pulls you in", "step back", "move_back", "S"], ["turns you to the left", "step right", "move_right", "D"], ["turns you to the right", "step left", "move_left", "A"]]

var game: Node3D
var wrestler: Node3D
var runner: Node3D
var ring: Area3D
var line: Area3D
var gate: Node3D
var racing := false
var time := 0.0
var wind := 1.0  # Breath left for sprinting.
var mine := 0  # Next corner for the player.
var theirs := 0
var pedal := 0.0  # Angle of the rival's crank.
var course := {}  # The race that is on: a line of RACES.
var rings: Array = []  # Its rings, all laps.
var friend: Node3D  # At the lake: rides and swims against the player.
var second: Node3D  # Their bicycle.
var saddle: RefCounted
var waiting := ""  # The race that was agreed on: it begins when the player is at the start, on the bicycle or in the water.
var left := 0.0  # Seconds until nobody waits any more.
var fast := 0.0  # Of the rival.
var set_out := false  # The friend is at the start.
var spot: Area3D  # Where one asks the friend; it goes where they stand.
var cue := -1  # For the test player: the open try.

func setup(g: Node3D) -> void:
	game = g
	Kit.put(game.world, Kit.lathe([Vector2(2.75, 0.0), Vector2(2.7, 0.10), Vector2(2.45, 0.11), Vector2(2.4, 0.05), Vector2(0, 0.05)], 32), Kit.mat(Color("dcc48f")), RING)
	game.world._map(RING, Vector2(5.4, 5.4), Color("dcc48f"))
	game.world._flat(Vector2(3.4, 0.25), Vector3(START.x, 0, START.z), Color("f4f3ee"), 0.045)
	var girl := GameState.is_girl()
	var adult: bool = GameState.explore
	wrestler = _partner(("sister" if girl else "student") if adult else ("girl" if girl else "boy"), RING + Vector3(0, 0.05, 1.7), 180.0)
	runner = _partner(("woman" if girl else "man") if adult else ("girl" if girl else "boy"), START + Vector3(1.2, 0, 1.0), 180.0)
	ring = _spot("ring", RING + Vector3(0, 0.05, 0), 2.2, func() -> String: return "Wrestle" if wrestler.visible else "")
	ring.used.connect(func(_s: Area3D) -> void: game._guard(wrestle))
	line = _spot("race", START, 1.8, func() -> String: return "Race around the pitch")
	line.used.connect(func(_s: Area3D) -> void: game._guard(race))
	if GameState.explore:  # The lake is part of the open city; the story has only a floor there.
		friend = _partner(("woman" if girl else "man") if adult else ("girl" if girl else "boy"), LAKE + Vector3(0, 0.02, 0), 150.0)
		Names.role(friend, "friend at the lake")
		_second_bike.call_deferred()  # The bicycles are made after the sports.
		spot = _spot("lake_races", LAKE, 2.0, func() -> String: return "Race with %s" % Names.mid(friend) if friend.visible and not friend.busy and waiting == "" else "")
		spot.used.connect(func(_s: Area3D) -> void: game._guard(lake))
	gate = Node3D.new()
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(Style.BRASS, 0.45)
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	for y: float in [0.0, 0.5]:
		Kit.put(gate, Kit.lathe([Vector2(1.9, y), Vector2(1.9, y + 0.1)], 36), glow)
	Kit.put(gate, Kit.lathe([Vector2(0, 2.1), Vector2(0.22, 2.45), Vector2(0, 2.7)], 4), glow)
	gate.visible = false
	game.add_child(gate)

func _partner(type: String, at: Vector3, yaw: float) -> Node3D:
	var n: Node3D = game.crowd._person(type)
	n.set_meta("post", {"pos": [at.x, at.y, at.z], "yaw": yaw, "from": 8.0, "to": 19.0})
	n.position = at
	n.home_yaw = deg_to_rad(yaw)
	n.rotation.y = n.home_yaw
	n.set_meta("prays", false)
	n.settle_down()
	return n

func _spot(id: String, at: Vector3, radius: float, text: Callable) -> Area3D:
	var s := Interactable.new()
	s.place_id = id
	s.radius = radius
	s.position = at
	s.prompt_source = func() -> String: return "" if game.busy or racing or game.player.carrying else text.call()
	game.add_child(s)
	return s

func _shake(n: Node3D) -> void:
	game.player.act("shake")
	n.anim.play("shake", 0.1)
	await game.actions.wait(1.5)

# --- Wrestling ---------------------------------------------------------------

func wrestle() -> void:
	var p: CharacterBody3D = game.player
	var n := wrestler
	var who := Names.short(n)
	if await game.popup.ask("Friendly wrestling", "%s: \"No hitting, no hands on the face or neck, and we stop when either one says so. Agreed?\"" % who, ["Agreed, bismillah", "Not now"], game.popup.LAST) != 0:
		return
	n.busy = true
	p.set_frozen(true)
	Look.shoes(p.model, false)
	Look.shoes(n.model, false)
	var half: float = 0.27 * (p.tall + n.tall) / 2.0
	n.global_position = RING + Vector3(0, 0.05, -half)
	p.global_position = RING + Vector3(0, 0.06, half)
	n.rotation.y = 0.0
	p.model.rotation.y = PI
	p.spring_arm.look(1.1, -0.2, 0.9)
	await _shake(n)
	p.anim.play("hold", 0.2)
	n.anim.play("hold", 0.2)
	n.anim.seek(0.4)
	var balance := 0.0
	var turn := 0.0
	var tries := TRIES.duplicate()
	var last := -1
	while absf(balance) < 0.99:
		cue = randi() % 4
		if cue == last:
			cue = (cue + 1) % 4
		last = cue
		var t: Array = tries[cue]
		game.hud.show_lines("", "%s %s" % [who, t[0]], "%s: %s" % [t[3], str(t[1]).capitalize()])
		var left := 1.5
		var won := false
		while left > 0.0:
			await get_tree().process_frame
			var dt := get_process_delta_time()
			left -= dt
			game.hud.meter("Balance", 0.5 + balance * 0.5)
			turn = lerp_angle(turn, turn + (0.5 if cue % 2 == 0 else -0.5), dt)
			var side := Basis(Vector3.UP, turn) * Vector3(0, 0, half)
			var sway := Basis(Vector3.UP, turn) * Vector3(0, 0, -balance * 0.5)
			p.global_position = RING + Vector3(0, 0.06, 0) + side + sway
			n.global_position = RING + Vector3(0, 0.05, 0) - side + sway
			p.model.rotation.y = turn + PI
			n.rotation.y = turn
			var pressed := -1
			for i in 4:
				if Input.is_action_just_pressed(tries[i][2]):
					pressed = i
			if pressed >= 0:
				won = pressed == cue
				break
		cue = -1
		balance += 0.34 if won else -0.25
		game.sound.play("thud")
		await game.actions.wait(0.25)
	game.hud.meter("", 0.0)
	game.hud.hide_lines()
	var lost: bool = balance < 0.0
	var one: Node3D = p if lost else n
	(n if lost else p).call("play" if lost else "_play", "idle")
	Tumble.fling(one, (one.global_position - (n if lost else p).global_position).slide(Vector3.UP).normalized() * 1.8 + Vector3(0, 0.9, 0), -1.0, func(f: float) -> void: game.sound.play("thud", one.global_position, clampf(f - 7.0, -8.0, 0.0)))
	await game.actions.wait(1.0)
	var pick: int = 0
	if lost:
		pick = await game.popup.ask("You are down", "%s holds out a hand to you." % who, ["Take the hand", "Walk off angry"])
		n.anim.play("help", 0.1)
	else:
		pick = await game.popup.ask("%s is down" % who, "A clean throw.", ["Shake hands", "Boast about it"])
		if pick == 0:
			p.act("help")
	await Tumble.lift(one)
	if pick == 0:
		await _shake(n)
		GameState.change_trust(game.actions.id_of(n), 2.0)
		if game.actions.first_today("wrestle"):
			GameState.record("Wrestled fairly and with respect", 3.0, 1.0)
		game.hud.show_toast("%s: \"MashaAllah. Again tomorrow?\"" % who, 4.0)
	else:
		GameState.change_trust(game.actions.id_of(n), -4.0)
		if game.actions.first_today("wrestle_pride"):
			GameState.record("Left a game with pride instead of thanks", -2.0)
		game.hud.show_toast("The strong one is not the one who throws others down, but the one who controls himself when angry. (Meaning of a hadith in al-Bukhari and Muslim)", 6.0)
	GameState.remember("wrestle", "lost" if lost else "won", pick == 0, [game.actions.id_of(n)])
	Look.shoes(p.model, true)
	Look.shoes(n.model, true)
	n.busy = false
	n.global_position = RING + Vector3(0, 0.05, 1.7)
	n.settle_down()
	p.set_frozen(false)

# --- Running -----------------------------------------------------------------

func _second_bike() -> void:
	second = game.rides._build_bike(false, Color("2f7d6b"))
	game.add_child(second)
	_stand_bike()

func _stand_bike() -> void:
	second.reparent(game, false)
	second.scale = Vector3.ONE * game.player.bike_size()
	second.position = LAKE + Vector3(2.2, 0, 0.6)
	second.rotation = Vector3(0, 0.4, 0.12)

## At the lake one agrees on a race first, then fetches the bicycle or gets into the water.
func lake() -> void:
	var near: bool = game.rides.mode == "" and game.rides.bike.global_position.distance_to(LAKE) < 45.0
	var says := "\"Two rounds of the lake by bicycle, or once round the buoys in the water? Hurrying costs breath, so keep some for the end. Nothing is wagered here.\""
	for id: String in ["ride", "swim"]:
		var best := float(GameState.steps.get(RACES[id]["best"], 0.0))
		if best > 0.0:
			says += " Your best %s: %.1f seconds." % ["ride" if id == "ride" else "swim", best]
	var pick: int = await game.popup.ask(Names.short(friend), says, ["Cycle race" if near else "Cycle race (a friend brings your bicycle, 10 minutes)", "Swimming race", "Not now"], game.popup.LAST)
	if pick == 2:
		return
	waiting = "ride" if pick == 0 else "swim"
	left = 90.0
	_get_ready(waiting)
	if pick == 0:
		if not near:
			PrayerClock.advance(10.0 / 60.0)
			game.rides._put_bike(RACES["ride"]["start"] + Vector3(-1.6, 0, 1.0), 0.0, 0.12)
		game.hud.show_toast("Get on your bicycle and stop at the gold ring.", 6.0)
	else:
		game.hud.show_toast("Get into the water and swim to the gold ring.", 6.0)

func _physics_process(delta: float) -> void:
	if waiting == "" or game.busy:
		return
	var p: CharacterBody3D = game.player
	var c: Dictionary = RACES[waiting]
	var at: Vector3 = c["start"]
	left -= delta
	gate.visible = true
	gate.position = Vector3(at.x, c["y"], at.z)
	if left <= 0.0 or p.global_position.distance_to(at) > 70.0 or p.down or not friend.visible:
		var was := waiting
		waiting = ""
		gate.visible = false
		_give_up(was)
		game.hud.comment("%s stops waiting. Another time." % Names.start(friend))
		return
	var there := Vector2(p.global_position.x - at.x, p.global_position.z - at.z).length() < 2.6
	if there and (game.rides.mode == "bike" and not game.rides.stepping and p.ride_speed < 1.0 if waiting == "ride" else p.swimming):
		var id := waiting
		waiting = ""
		game._guard(contest.bind(id))

func race() -> void:
	await contest("run")

func contest(id: String) -> void:
	var p: CharacterBody3D = game.player
	var c: Dictionary = RACES[id]
	var foe := runner if id == "run" else friend
	var with: bool = foe.visible
	var who := Names.mid(foe)
	var best: float = float(GameState.steps.get(c["best"], 0.0))
	var start: Vector3 = c["start"]
	if id == "run":
		var text := "Once around the football pitch. Follow the gold rings. Sprinting tires you, so save your breath for the end. Esc leaves the race."
		if best > 0.0:
			text += " Your best time is %.1f seconds." % best
		var options := ["Run alone for time", "Not now"]
		if with:
			options.push_front("Race against " + who)
		var pick: int = await game.popup.ask("The race", text, options, game.popup.LAST)
		if pick == options.size() - 1:
			return
		with = with and pick == 0
		p.set_frozen(true)
		p.global_position = start + Vector3(-0.5, 0.06, 0.2)
		p.model.rotation.y = PI
		p.spring_arm.look(0.0, -0.2, 0.9)
		p.act("warm_up")
	else:
		p.halts = true  # Nobody rolls or swims off before the word.
	if with:
		foe.busy = true
		if id == "run":
			foe.global_position = start + Vector3(0.9, 0, 0.2)
			foe.rotation.y = PI
			foe.anim.play("warm_up", 0.2)
		else:
			while not set_out:  # The friend is still on the way to the line; every part of it has an end of its own.
				await get_tree().physics_frame
				if Input.is_action_just_pressed("ui_cancel"):
					p.halts = false
					_give_up(id)
					return
	course = c
	rings = []
	for lap in int(c.get("laps", 1)):
		rings.append_array(c["gates"])
	fast = 0.0
	mine = 0
	theirs = 0
	racing = true
	for s: String in ["Three", "Two", "One"]:
		game.hud.show_lines("", s, "")
		await game.actions.wait(0.8)
	game.hud.show_lines("", "Bismillah, go!", "")
	time = 0.0
	wind = 1.0
	p.halts = false
	if id == "run":
		p.set_frozen(false)
	game.busy = true
	var ended := ""
	var out := 0.0  # Off the bicycle or out of the water.
	while ended == "":
		await get_tree().physics_frame
		var dt := get_physics_process_delta_time()
		time += dt
		if time > 1.5:
			game.hud.hide_lines()
		_gate(p)
		var hurry: bool = Input.is_action_pressed("run") and Vector2(p.velocity.x, p.velocity.z).length() > {"run": 4.0, "ride": 5.7, "swim": 1.6}[id]
		wind = clampf(wind - dt / float(c["breath"][0]) if hurry else wind + dt / float(c["breath"][1]), 0.0, 1.0)
		if wind <= 0.0:
			p.winded = true
		elif wind > 0.25:
			p.winded = false
		var place := "" if not with or id == "run" else ("1st, " if _way(p, mine) <= _way(foe, theirs) else "2nd, ")
		game.hud.meter("%sBreath    %.1f s" % [place, time], wind)
		if with and theirs < rings.size():
			_rival(foe, id, dt)
		var fit: bool = id == "run" or (game.rides.mode == "bike" if id == "ride" else p.swimming)
		out = 0.0 if fit else out + dt
		if mine >= rings.size():
			ended = "won" if not with or theirs < rings.size() else "lost"
		elif Input.is_action_just_pressed("ui_cancel") or time > float(c["most"]) or p.down or out > 2.0 or p.global_position.distance_to(c["mid"]) > float(c["stray"]):
			ended = "left"
	p.winded = false
	gate.visible = false
	game.hud.meter("", 0.0)
	game.hud.hide_lines()
	if with:
		var more := 25.0 if id == "run" else 0.0  # At the lake the result comes at once, and the friend finishes alone.
		while theirs < rings.size() and ended == "won" and more > 0.0:
			await get_tree().physics_frame
			more -= get_physics_process_delta_time()
			_rival(foe, id, get_physics_process_delta_time())
		foe.anim.speed_scale = 1.0
		if id == "run":
			foe.play("idle")
	racing = false
	if ended == "left":
		game.hud.comment("You leave the race.")
	else:
		if best <= 0.0 or time < best:
			GameState.steps[c["best"]] = snappedf(time, 0.1)
		if with:
			if id == "run":
				await game.actions.meet(foe, 0.57 * (p.tall + foe.tall) / 2.0)
				await _shake(foe)
			GameState.change_trust(game.actions.id_of(foe), 2.0)
		if game.actions.first_today("race" if id == "run" else "race_" + id):
			GameState.record(c["deed"], 2.0, 1.0)
		if id != "run":
			GameState.practise("fitness", 4.0)
		GameState.remember("race" if id == "run" else "race_" + id, ended, true, [game.actions.id_of(foe)] if with else [])
		game.hud.show_toast("%.1f seconds. %s" % [time, "A new best." if best > 0.0 and time < best else ("You were first. Alhamdulillah." if with and ended == "won" else ("%s was first today. A fair race." % (who.left(1).to_upper() + who.substr(1)) if with else "Well run."))], 5.0)
	if id == "run":
		p.set_frozen(false)
	if with:
		if id != "run":
			_back(id)
			return
		foe.busy = false
		foe.global_position = START + Vector3(1.2, 0, 1.0)
		foe.settle_down()

## Metres that somebody still has to go.
func _way(n: Node3D, next: int) -> float:
	if next >= rings.size():
		return 0.0
	var far := Vector2(rings[next].x - n.global_position.x, rings[next].z - n.global_position.z).length()
	for i in range(next + 1, rings.size()):
		far += rings[i].distance_to(rings[i - 1])
	return far

## The friend goes to the start on their own feet: to the bicycle, onto it and to the line, or to the bank and into the water.
func _get_ready(id: String) -> void:
	friend.busy = true
	set_out = false
	fast = 0.0
	friend.anim.speed_scale = 1.0
	if id == "swim":
		await _go(Vector3(-121.2, 0.02, 261.6), 3.2)
		friend.anim.speed_scale = 1.0
		var from := friend.global_position
		var to: Vector3 = RACES["swim"]["start"] + Vector3(2.4, -0.7 * friend.tall, -9.5)
		friend.anim.play("fall" if friend.anim.has_animation("fall") else "tread", 0.2)
		var k := 0.0
		while k < 1.0:
			await get_tree().physics_frame
			k = minf(k + get_physics_process_delta_time() / 0.7, 1.0)
			friend.global_position = from.lerp(to, k) + Vector3(0, (from.y - to.y) * k * (1.0 - k) * 1.6, 0)
		game.sound.play("splash")
		friend.rotation.y = 0.0
		await _along([RACES["swim"]["start"] + Vector3(2.4, 0, 0)], id)
		friend.anim.play("tread", 0.4)
	else:
		saddle = load("res://scripts/world/saddle.gd").new(friend.model, second, "bicycle", game.player.bike_size())
		var s := saddle
		s.going = func() -> bool: return saddle == s
		var to: Vector3 = s.beside()
		await _go(Vector3(to.x, 0.02, to.z), 1.5)
		friend.anim.speed_scale = 1.0
		await s.get_on()
		var here: Transform3D = second.global_transform
		friend.global_position = Vector3(here.origin.x, 0.02, here.origin.z)
		friend.rotation.y = here.basis.get_euler().y
		friend.model.rotation = Vector3.ZERO
		friend.model.position = Vector3.ZERO
		second.reparent(friend.model, false)
		second.transform = Transform3D(Basis.from_scale(Vector3.ONE * game.player.bike_size()), Vector3.ZERO)
		s.sit()
		await _along([RACES["ride"]["start"] + Vector3(2.4, 0, -6.0), RACES["ride"]["start"] + Vector3(2.4, 0, 2.0)], id)
		await _brake()
	set_out = true

## Nobody came: back to the shore, as soon as they have got as far as the start.
func _give_up(id: String) -> void:
	while not set_out:
		await get_tree().physics_frame
		if not is_instance_valid(friend):
			return
	rings = []
	theirs = 0
	_back(id)

## On foot, straight there.
func _go(to: Vector3, pace: float) -> void:
	var most := 12.0
	while most > 0.0 and friend.global_position.distance_to(to) > 0.06:
		await get_tree().physics_frame
		var dt := get_physics_process_delta_time()
		most -= dt
		var way := to - friend.global_position
		friend.rotation.y = lerp_angle(friend.rotation.y, atan2(way.x, way.z), minf(1.0, dt * 7.0))
		friend.global_position = friend.global_position.move_toward(to, pace * dt)
		var gait := Moves.gait(friend.tall, pace)
		friend.play(gait[0])
		friend.anim.speed_scale = gait[1]

## Riding or swimming at ease through some places, outside a race.
func _along(places: Array, id: String) -> void:
	course = RACES[id]
	rings = places
	theirs = 0
	var most := 120.0
	while theirs < rings.size() and most > 0.0:
		await get_tree().physics_frame
		if not is_instance_valid(friend):
			return
		most -= get_physics_process_delta_time()
		time += get_physics_process_delta_time()
		_rival(friend, id, get_physics_process_delta_time())

func _brake() -> void:
	while fast > 0.02:
		await get_tree().physics_frame
		if not is_instance_valid(friend):
			return
		var dt := get_physics_process_delta_time()
		fast = move_toward(fast, 0.0, 4.5 * dt)
		friend.global_position += Vector3(sin(friend.rotation.y), 0, cos(friend.rotation.y)) * fast * dt
		friend.model.rotation.z = move_toward(friend.model.rotation.z, 0.0, dt)
		saddle.ride(dt, fast < 0.7, false)

## The race is over for the player. The friend does what is left of it, comes back to the shore and gets off there. From the water they
## climb out where nobody sees it; as long as somebody looks, they tread water.
func _back(id: String) -> void:
	var swims := id == "swim"
	var home := [] if swims else [Vector3(-112, 0, 254), LAKE + Vector3(3.0, 0, -0.6)]
	await _along(rings.slice(theirs) + home, id)
	if not is_instance_valid(friend):
		return
	if swims:
		friend.anim.speed_scale = 1.0
		friend.anim.play("tread", 0.4)
		while friend.visible and game.get_viewport().get_camera_3d().is_position_in_frustum(friend.global_position + Vector3.UP * friend.tall * 0.7) and friend.global_position.distance_to(game.player.global_position) < 70.0:
			await get_tree().physics_frame
			if not is_instance_valid(friend):
				return
			var dt := get_physics_process_delta_time()
			friend.model.rotation.x = move_toward(friend.model.rotation.x, 0.0, 1.5 * dt)
			friend.model.position = friend.model.position.move_toward(Vector3.ZERO, dt)
		friend.global_position = LAKE + Vector3(0, 0.02, 0)
		friend.rotation.y = friend.home_yaw
	else:
		await _brake()
		if not is_instance_valid(friend):
			return
		second.reparent(game)
		var s := saddle
		var to: Vector3 = s.off_at()
		s.going = func() -> bool: return is_instance_valid(friend) and saddle == s
		await s.get_off()
		if not is_instance_valid(friend):
			return
		var turn: float = s.off_turn()
		var before: Transform3D = friend.model.get_meta("alive").sk.global_transform
		s.let_go()
		saddle = null
		load("res://scripts/world/postures.gd").release(friend.model)
		friend.global_position = Vector3(to.x, 0.02, to.z)
		friend.rotation.y = turn
		friend.anim.play("idle", 0.0)
		friend.model.get_meta("alive").rebase(before)
	friend.model.rotation = Vector3.ZERO
	friend.model.position = Vector3.ZERO
	friend.anim.speed_scale = 1.0
	friend.busy = false
	friend.settle_down()
	spot.global_position = friend.global_position

func _gate(p: CharacterBody3D) -> void:
	if mine >= rings.size():
		return
	gate.visible = true
	gate.position = Vector3(rings[mine].x, course["y"], rings[mine].z)
	var to: Vector3 = rings[mine] - p.global_position
	if Vector2(to.x, to.z).length() < float(course["reach"]):
		mine += 1
		game.sound.play("note")

## One step of the rival: on foot, on the bicycle or in the water. They turn and speed up no faster than one can.
func _rival(n: Node3D, id: String, dt: float) -> void:
	var to: Vector3 = rings[theirs] - n.global_position
	to.y = 0.0
	if to.length() < (1.0 if id == "run" else 2.6):
		theirs += 1
		return
	var paces: Array = course["paces"]
	var now: float = paces[theirs % paces.size()]
	if id != "run" and not racing:
		now = minf(now, 4.5 if id == "ride" else 1.5)
	if id == "run":
		n.global_position += to.normalized() * now * dt
		n.rotation.y = lerp_angle(n.rotation.y, atan2(to.x, to.z), minf(1.0, dt * 6.0))
		var gait := Moves.gait(n.tall, now)
		n.play(gait[0])
		n.anim.speed_scale = gait[1]
		return
	fast = move_toward(fast, now, dt * (2.2 if id == "ride" else 1.0))
	var turn := clampf(angle_difference(n.rotation.y, atan2(to.x, to.z)), -1.6 * dt, 1.6 * dt)
	n.rotation.y += turn
	n.global_position += Vector3(sin(n.rotation.y), 0, cos(n.rotation.y)) * fast * dt
	if id == "ride":
		n.model.rotation.z = lerpf(n.model.rotation.z, -clampf(turn / dt * fast * 0.03, -0.25, 0.25), dt * 5.0)
		pedal += minf(fast * 2.0, 4.2 + fast * 0.55) * dt
		second.get_node("Pedals").rotation.x = pedal
		second.get_node("Wheels").asked = clampf(turn / dt * 0.6, -1.0, 1.0)
		saddle.turn_crank(pedal)
		saddle.ride(dt, false, false)
	else:
		n.global_position.y = -0.35 - 0.7 * n.tall + sin(time * 2.0) * 0.04
		n.model.rotation.x = lerpf(n.model.rotation.x, 1.32, dt * 3.0)
		n.model.position = Vector3(0, 0.56, -0.45) * n.tall * n.model.rotation.x / 1.32
		n.anim.play("crawl" if fast > 1.9 else "breaststroke", 0.3)
		n.anim.speed_scale = fast / (2.1 if fast > 1.9 else 1.4)
