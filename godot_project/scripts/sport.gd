extends Node
## Friendly wrestling on the sand ring and a race around the pitch, both in the big park.
## Rules are said first, hands are shaken before and after, and nobody is hurt.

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
var pace := 4.7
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
	var who: String = game.actions.name_of(n).get_slice(",", 0)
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

func race() -> void:
	var p: CharacterBody3D = game.player
	var with: bool = runner.visible
	var who: String = game.actions.name_of(runner).get_slice(",", 0)
	var best: float = float(GameState.steps.get("best_race", 0.0))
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
	p.global_position = START + Vector3(-0.5, 0.06, 0.2)
	p.model.rotation.y = PI
	p.spring_arm.look(0.0, -0.2, 0.9)
	if with:
		runner.busy = true
		runner.global_position = START + Vector3(0.9, 0, 0.2)
		runner.rotation.y = PI
	p.act("warm_up")
	if with:
		runner.anim.play("warm_up", 0.2)
	for s: String in ["Three", "Two", "One"]:
		game.hud.show_lines("", s, "")
		await game.actions.wait(0.8)
	game.hud.show_lines("", "Bismillah, go!", "")
	racing = true
	time = 0.0
	wind = 1.0
	mine = 0
	theirs = 0
	p.set_frozen(false)
	game.busy = true
	var ended := ""
	while ended == "":
		await get_tree().physics_frame
		var dt := get_physics_process_delta_time()
		time += dt
		if time > 1.5:
			game.hud.hide_lines()
		_gate(p)
		var fast: bool = Input.is_action_pressed("run") and Vector2(p.velocity.x, p.velocity.z).length() > 4.0
		wind = clampf(wind - dt / 13.0 if fast else wind + dt / 22.0, 0.0, 1.0)
		if wind <= 0.0:
			p.winded = true
		elif wind > 0.25:
			p.winded = false
		game.hud.meter("Breath    %.1f s" % time, wind)
		if with and theirs < COURSE.size():
			_rival(dt)
		if mine >= COURSE.size():
			ended = "won" if not with or theirs < COURSE.size() else "lost"
		elif Input.is_action_just_pressed("ui_cancel") or time > 120.0 or p.global_position.distance_to(Vector3(-61, 0, 65)) > 60.0:
			ended = "left"
	racing = false
	p.winded = false
	gate.visible = false
	game.hud.meter("", 0.0)
	game.hud.hide_lines()
	if with:
		while theirs < COURSE.size() and ended == "won":
			await get_tree().physics_frame
			_rival(get_physics_process_delta_time())
		runner.anim.speed_scale = 1.0
		runner.play("idle")
	if ended == "left":
		game.hud.comment("You leave the race.")
	else:
		if best <= 0.0 or time < best:
			GameState.steps["best_race"] = snappedf(time, 0.1)
		if with:
			await game.actions.meet(runner, 0.57 * (p.tall + runner.tall) / 2.0)
			await _shake(runner)
			GameState.change_trust(game.actions.id_of(runner), 2.0)
		if game.actions.first_today("race"):
			GameState.record("Ran a fair race", 2.0, 1.0)
		GameState.remember("race", ended, true, [game.actions.id_of(runner)] if with else [])
		game.hud.show_toast("%.1f seconds. %s" % [time, "A new best." if best > 0.0 and time < best else ("You were first. Alhamdulillah." if with and ended == "won" else ("%s was first today. A fair race." % who if with else "Well run."))], 5.0)
	p.set_frozen(false)
	if with:
		runner.busy = false
		runner.global_position = START + Vector3(1.2, 0, 1.0)
		runner.settle_down()

func _gate(p: CharacterBody3D) -> void:
	if mine >= COURSE.size():
		return
	gate.visible = true
	gate.position = COURSE[mine] + Vector3(0, 0.05, 0)
	var to: Vector3 = COURSE[mine] - p.global_position
	if Vector2(to.x, to.z).length() < 2.4:
		mine += 1
		game.sound.play("note")

func _rival(dt: float) -> void:
	var to: Vector3 = COURSE[theirs] - runner.global_position
	to.y = 0.0
	if to.length() < 1.0:
		theirs += 1
		return
	# Starts fast, tires in the middle and finds a little more at the end.
	var now: float = pace + [0.7, 0.2, -0.3, 0.0, 0.6][theirs]
	runner.global_position += to.normalized() * now * dt
	runner.rotation.y = lerp_angle(runner.rotation.y, atan2(to.x, to.z), minf(1.0, dt * 6.0))
	var gait := Moves.gait(runner.tall, now)
	runner.play(gait[0])
	runner.anim.speed_scale = gait[1]
