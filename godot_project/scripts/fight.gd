extends Node
## Anger between people. Striking somebody without cause costs Deen and trust, and only that person can forgive it.
## Defending yourself or someone weaker is no sin while it is needed. Calming down and walking away always work.
## Children only push. Nobody bleeds, nobody dies, and nobody can hit a child.

const Names := preload("res://scripts/names.gd")
const Tumble := preload("res://scripts/world/tumble.gd")
const Options := preload("res://scripts/options.gd")
const Interactable := preload("res://scripts/interactable.gd")
const Kit := preload("res://scripts/world/kit.gd")
const Style := preload("res://scripts/ui/style.gd")
const COST := {"strike": 8.0, "push": 3.0, "grab": 3.0}
const PAST := {"strike": "Struck", "push": "Pushed", "grab": "Grabbed"}

var game: Node3D
var foe: Node3D  # The person who is angry with the player.
var began := false  # The other one began it.
var heat := 0  # How angry. At 0 it is over.
var most := 3
var worn := 0
var breath := 5
var hits := 0
var next := 0.0
var lands := -1.0
var theirs := "strike"  # The blow that is on its way.
var acting := 0.0
var away := 0.0
var cool := 0.0
var trouble := {}  # {bad, weak, heat, left, swing}: one person pushing another about.
var quiet := 0.0
var chain := 0  # Which blow of a combination comes next.
var chain_time := 0.0
var guard_since := 0.0  # How long the guard has been up. A guard raised just in time turns the blow aside.
var bruise := 0.0  # Blows since the last time the other one lost heart.
var opening := 0.0  # The other one is off balance.
var sparring := false  # Training with somebody who agreed to it.
var panel: Control
var foe_arm := ""  # What the other one swings, and the thing in their hand.
var foe_thing: Node3D
const CHAIN := [["jab", 0.12, 0.30, "reel_r"], ["strike", 0.22, 0.40, "reel_l"], ["hook", 0.20, 0.42, "reel_r"], ["front_kick", 0.27, 0.62, "reel_low"]]

signal bout_over(won: bool)
var spot: Area3D
var mark: MeshInstance3D

func _ready() -> void:
	spot = Interactable.new()
	spot.place_id = "trouble"
	spot.radius = 2.6
	spot.prompt_source = func() -> String:
		if game.busy:
			return ""
		if foe:
			return "Calm %s down" % ("her" if game.actions.female(foe) else "him")
		return "" if trouble.is_empty() else "Step in"
	spot.used.connect(func(_s: Area3D) -> void: game._guard(calm if foe else _step_in))
	game.add_child(spot)
	mark = Kit.put(game, Kit.lathe([Vector2(0, -0.16), Vector2(0.12, 0.02), Vector2(0, 0.14)], 4), Kit.mat(Style.ROSE, 0.4, false, 0.8))
	mark.visible = false
	panel = load("res://scripts/ui/fight_panel.gd").new()
	panel.fight = self
	game.hud.add_marks(panel)

func upset(n: Node3D) -> bool:
	return n != null and (n == foe or (not trouble.is_empty() and n in [trouble["bad"], trouble["weak"]]))

## The one to be stopped. Blows go there first, never to the person who is being protected.
func against(n: Node3D) -> bool:
	return n != null and (n == foe or (not trouble.is_empty() and n == trouble["bad"]))

## What the panel shows: the keys that work now.
func keys() -> Array:
	if GameState.explore and game.city.grapple.active():
		return game.city.grapple.keys()
	return [["LMB", "Strike"], ["RMB", "Block"], ["Space", "Step aside"], ["X", "Push"], ["G", "Grab"], ["V", "Hold back"], ["E", "Calm"]]

func young() -> bool:
	return game.actions.is_child(game.player)

func _ready_to_act() -> bool:
	var p: CharacterBody3D = game.player
	return not game.busy and not p.frozen and not p.carrying and p.seat.is_empty() and p.ride == null and p.is_on_floor() and not p.down and game.rides.mode == "" and not game.hud.city.visible

# --- The player --------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo() or cool > 0.0 or (GameState.explore and game.city.grapple.active()):
		return
	for kind: String in ["strike", "push", "hold_back"]:
		if InputMap.has_action(kind) and event.is_action_pressed(kind) and _ready_to_act():
			get_viewport().set_input_as_handled()
			if kind == "hold_back":
				_hold()
			else:
				_hit(kind)

func _hit(kind: String) -> void:
	var p: CharacterBody3D = game.player
	if kind == "strike" and young():
		kind = "push"
	var arm: Array = game.city.arms.ready() if kind == "strike" and GameState.explore and not sparring and not young() else []
	var longer: float = arm[1] if arm else 0.0
	var n: Node3D = game.actions.facing(1.9 + longer, true)
	if foe and n == null and foe.global_position.distance_to(p.global_position) < 2.1:
		n = foe
	cool = 0.6
	if n and kind == "strike" and game.actions.is_child(n):
		game.hud.show_toast("You stop your hand. A child is never hit.")
		return
	if n and not Options.on("fights") and not sparring and n != foe and trouble.is_empty():
		game.hud.show_toast("You stop your hand. (Hitting people is off in the settings.)")
		return
	if n:
		p.face(n.global_position)
	var clip := kind
	var reach := 0.24
	var reel := "hurt"
	var tired: bool = not game.city.body.spend(0.055)
	if kind == "strike":
		if chain_time <= 0.0:
			chain = 0
		var c: Array = CHAIN[chain % CHAIN.size()]
		clip = c[0]
		reach = c[1]
		cool = float(c[2]) * (1.6 if tired else 1.0)
		reel = c[3]
		if arm:
			clip = "swing_a" if chain % 2 == 0 else "swing_b"
			reach = 0.27
			cool = 0.62 * (1.5 if tired else 1.0)
		chain += 1
		chain_time = cool + 0.55
	p.act(clip)
	if tired:
		p.anim.speed_scale = 0.75
	p.action_time = cool * 0.85
	# A step into the blow.
	if n and n.global_position.distance_to(p.global_position) > 1.15:
		p.shove = (n.global_position - p.global_position).normalized() * 1.7
	await game.actions.wait(reach)
	if n and is_instance_valid(n) and not game.busy and n.global_position.distance_to(p.global_position) < 2.0 + longer:
		_landed(n, kind, reel, clip)
	else:
		if GameState.explore and not young():
			game.city.stock.swung(clip, longer)
	if n == null and clip != "push":
		game.sound.play("cloth", null, -6.0)

## The instant of contact: a flash of dust, a short halt, a sound and a shake.
func _contact(at: Vector3, force: float, stopped := false) -> void:
	game.sound.play("hit" if not stopped else "thud", at, -4.0 + force * 5.0)
	game.city.wreck._puff(at, Color(0.95, 0.92, 0.85, 0.55) if not stopped else Color(0.7, 0.8, 0.95, 0.5), 7, 0.28, 1.7, 0.22)
	game.city.body.shake(0.16 + force * 0.25)
	var halted: Array = [game.player.anim, foe.anim if foe else null]
	for a: Variant in halted:
		if a:
			a.speed_scale *= 0.05
	await get_tree().create_timer(0.055).timeout
	for a: Variant in halted:
		if a and is_instance_valid(a) and a.speed_scale < 0.1:
			a.speed_scale = 1.0

func _landed(n: Node3D, kind: String, reel := "hurt", clip := "") -> void:
	var p: CharacterBody3D = game.player
	var protecting: bool = not trouble.is_empty() and n == trouble["bad"]
	var needed: bool = not n.has_meta("down") and ((n == foe and began and heat > 0) or protecting)
	var at: Vector3 = n.global_position + Vector3(0, n.tall * (0.62 if clip == "front_kick" else 0.82), 0) + (p.global_position - n.global_position).normalized() * 0.2
	if n.has_meta("dead"):
		return
	if n.has_meta("down"):
		_contact(at, 0.3)
		var lies := Tumble.of(n)
		if lies and lies.loose and not lies.loose.frozen:  # The body gives way under it.
			lies.loose.strike("chest", (n.global_position - p.global_position).slide(Vector3.UP).normalized() * 1.6)
		_wrong(n, kind)
		_damage(n, clip, kind)
		return
	# Somebody who is ready for it can stop a blow, but not twice, and not when off balance.
	if n == foe and kind == "strike" and opening <= 0.0 and acting <= 0.0 and randf() < (0.30 if sparring else 0.16):
		n.anim.speed_scale = 1.0
		n.anim.play("block", 0.06)
		acting = 0.45
		_contact(at, 0.1, true)
		opening = 0.8
		return
	if n.rest_pose != "":
		game.Postures.release(n.model)
		n.set_meta("sat", n.rest_pose)
		n.rest_pose = ""
	_contact(at, 0.8 if clip in ["front_kick", "hook"] else 0.4)
	_knock(n, (n.global_position - p.global_position), 0.45 if kind == "push" else (0.6 if clip == "front_kick" else 0.2), reel if kind == "strike" else "hurt")
	var out: bool = _damage(n, clip, kind)
	if not needed:
		_wrong(n, kind)
		return
	if out:
		return
	if protecting:
		_turn_on_player()
	next = maxf(next, 0.9 if chain < CHAIN.size() else 1.5)
	if kind == "strike":
		hits += 1
		bruise += 1.0 + (1.0 if clip == "front_kick" else 0.0) + (1.0 if opening > 0.0 else 0.0)
		if bruise >= 2.0:
			bruise = 0.0
			heat -= 1
		if GameState.explore:
			GameState.practise("defence", 0.5)
		if heat > 0 and not sparring and chain >= CHAIN.size() and clip in ["hook", "front_kick"] and randf() < 0.45:  # A whole combination, and off their feet.
			_floored(n, clip, 0.8)
		if heat <= 0:
			if not sparring:
				_floored(n, clip, 12.0)
			_end("struck")
	else:
		worn += 1
		_tire()

const HARD := {"front_kick": ["hips", 2.6, 3.0], "hook": ["head", 1.7, 4.5], "jab": ["head", 1.3, 3.0], "strike": ["head", 1.6, 3.8]}  # Where, how fast the body goes, how fast the part.

## Knocked down: they fall away from the blow, and the part that was hit goes first.
func _floored(n: Node3D, clip: String, seconds: float) -> void:
	var how: Array = HARD.get(clip, ["chest", 2.0, 2.5])
	var way: Vector3 = (n.global_position - game.player.global_position).slide(Vector3.UP).normalized()
	var push: Vector3 = way * float(how[1]) + Vector3(0, 0.5, 0)
	var blow: Vector3 = way * float(how[2]) + way.cross(Vector3.UP) * float(how[2]) * (0.5 if clip == "hook" else 0.0)
	if seconds > 5.0:
		game.actions.knock_down(n, seconds, push, how[0], blow)
		return
	if Tumble.of(n):
		return
	n.set_meta("down", true)
	n.anim.speed_scale = 1.0
	var t := Tumble.fling(n, push, seconds, func(f: float) -> void: game.sound.play("thud", n.global_position, clampf(f - 7.0, -8.0, 0.0)))
	if t.loose:
		t.loose.strike(how[0], blow)
	t.up.connect(func() -> void:
		if not n.has_meta("dying") and not n.has_meta("dead"):
			n.remove_meta("down")
			n.play("guard" if n == foe else "idle"))

## What a blow does to the body. A push only bruises.
func _damage(n: Node3D, clip: String, kind: String) -> bool:
	var strong: float = (1.0 + 0.08 * GameState.skill("defence")) * (game.city.physique.force() if GameState.explore else 1.0)
	var amount: float = {"jab": 5.0, "strike": 8.0, "hook": 10.0, "front_kick": 13.0}.get(clip, 1.5) * strong
	var arm: Array = game.city.arms.now() if clip.begins_with("swing") else []
	if arm:
		amount = float(arm[0]) * strong
		game.city.arms.used(n.global_position + Vector3(0, n.tall * 0.85, 0))
	var place: String = "chest" if kind == "push" else ("belly" if clip == "front_kick" else ["brow_l", "cheek_l", "nose", "lip", "cheek_r"].pick_random())
	if sparring:
		amount = minf(amount * 0.25, maxf(0.0, game.city.harm.health(n) - 45.0))
	var bleeds: bool = not sparring and clip != "front_kick" and kind == "strike" and randf() < (float(arm[2]) if arm else 0.5)
	return game.city.harm.hurt(n, amount, place, (0.25 + amount * 0.035) if bleeds else -0.2 - amount * 0.03)

func _hold() -> void:
	var n: Node3D = game.actions.facing(1.8, true)
	if n == null:
		return
	if young():
		game.hud.show_toast("You are too small to hold anyone back. Speak to them, or fetch a grown-up.")
		return
	cool = 0.6
	if not upset(n) or n.has_meta("down") or (not trouble.is_empty() and n == trouble["weak"]):
		if GameState.explore:
			game.city.grapple._reach()
		else:
			_wrong(n, "grab")
		return
	game._guard(_holding.bind(n))

func _holding(n: Node3D) -> void:
	await game.actions.meet(n, 0.42 * (game.player.tall + n.tall) / 2.0)
	game.player.act("hold")
	n.anim.play("hold", 0.1)
	await game.actions.wait(1.6)
	game.player.set_frozen(false)
	_cooler(n, "held")

## Speaking calmly, with open hands. It takes longer with somebody who is very angry.
func calm() -> void:
	var p: CharacterBody3D = game.player
	var n: Node3D = foe if foe else trouble.get("bad")
	if n == null:
		return
	p.set_frozen(true)
	p.face(n.global_position)
	p.act("calm")
	game.hud.show_toast(["\"Peace, my friend. This is not worth it.\"", "\"Sit down a moment. Seek refuge with Allah from anger.\"", "\"I hear you. Let us talk.\""].pick_random(), 2.5)
	await game.actions.wait(1.9)
	p.set_frozen(false)
	_cooler(n, "calmed")

func _cooler(n: Node3D, how: String) -> void:
	next = maxf(next, 1.5)
	acting = 0.0
	lands = -1.0
	if n == foe:
		heat -= 1
		if heat <= 0:
			_end(how)
	elif not trouble.is_empty():
		trouble["heat"] -= 1
		if trouble["heat"] <= 0:
			_over(how)

# --- Harm --------------------------------------------------------------------

func _wrong(n: Node3D, kind: String) -> void:
	var id: String = game.actions.id_of(n)
	var who := Names.mid(n)
	var worse: float = 1.5 if id in game.actions.FAMILY or n.has_meta("down") else 1.0
	var e := GameState.record("%s %s without cause" % [PAST[kind], who], -COST[kind] * worse, -3.0 if kind == "strike" else -1.0)
	e["harmed"] = id
	GameState.change_trust(id, -20.0 if kind == "strike" else -8.0)
	GameState.remember("harm", kind, false, [id])
	var age: String = {"child": "child", "elder": "elder"}.get(str(n.model.get_meta("kind")), "adult")
	var line: String = game.actions.data["hurt"][age]
	if age == "elder" and game.actions.female(n):
		line = line.replace("grandfather", "grandmother")
	# People who see it.
	var seen := 0
	for o: Node3D in game.crowd.everyone():
		if o != n and o.visible and not o.busy and not o.has_meta("down") and o.global_position.distance_to(n.global_position) < 14.0:
			seen += 1
			if not GameState.explore or not o.has_meta("type"):
				GameState.change_trust(game.actions.id_of(o), -4.0)
			if o.route.is_empty() and o.rest_pose == "":
				var to: Vector3 = n.global_position - o.global_position
				o.rotation.y = atan2(to.x, to.z)
	if seen > 0:
		GameState.record("Seen harming %s" % who, 0.0, -minf(seen, 4))
		line += "\"\nSomeone who saw it: \"" + str(game.actions.data["witness_f" if game.actions.female(n) else "witness"].pick_random())
	game.hud.show_toast("%s: \"%s\"" % [Names.short(n), line], 5.0)
	if GameState.explore:
		game.city.mind.happened("assault", n.global_position, n)
	if foe == n:
		if not n.has_meta("down"):
			next = maxf(next, 0.9)
		return
	if n.has_meta("dying") or n.has_meta("dead"):
		return
	var fights: bool = age == "adult" and not young() and not n.has_meta("down") and not (id in game.actions.FAMILY)
	var how: String = game.city.nerve.of(n) if GameState.explore and not n.has_meta("post") and age != "child" and not (id in game.actions.FAMILY) else "fight"
	if how != "fight" and not n.has_meta("down") and (kind == "strike" or GameState.wrongs(id).size() > 1):
		n.busy = true
		await game.actions.wait(0.45)  # The shock of it.
		if is_instance_valid(n) and n != foe:
			game.city.nerve.run(n, how == "call")
	elif fights and (kind == "strike" or GameState.wrongs(id).size() > 1):
		_engage(n, false, 3)
	elif not n.has_meta("down"):
		n.busy = true
		await game.actions.wait(1.3)
		if n != foe and not n.has_meta("down"):
			_resume(n)

## Asking the person you harmed. Returns true if it was the matter spoken about.
func sorry(n: Node3D) -> bool:
	var id: String = game.actions.id_of(n)
	var list := GameState.wrongs(id)
	if list.is_empty() or n == foe:
		return false
	var who: String = game.actions.name_of(n)
	n.busy = true
	var pick: int = await game.popup.ask(who, "\"I have not forgotten what you did to me.\"", ["Ask to be forgiven", "Say nothing"], game.popup.LAST)
	if pick == 0:
		game.player.act("greet")
		var times: int = GameState.memory.filter(func(m: Dictionary) -> bool: return m["id"] == "harm" and id in m["who"]).size()
		var asked := "sorry_" + id
		if times >= 3 and not GameState.steps.has(asked):
			GameState.steps[asked] = GameState.day
			game.hud.show_toast("\"You have done this again and again. Let me think about it. Come back tomorrow.\"", 5.0)
		elif times >= 3 and int(GameState.steps[asked]) == GameState.day and not GameState.explore:
			game.hud.show_toast("\"Not today. Give me time.\"", 4.0)
		else:
			GameState.steps.erase(asked)
			GameState.forgiven(id)
			GameState.change_trust(id, 12.0)
			GameState.remember("harm_forgiven", "asked", true, [id])
			game.hud.show_toast("\"I forgive you, for the sake of Allah. Do not let it happen again.\" Most of what was lost returns.", 5.0)
	n.busy = false
	if n.route.is_empty():
		n.settle_down(n.rest_pose)
	return true

# --- Somebody angry with the player ------------------------------------------

func _engage(n: Node3D, they_began: bool, how_angry: int) -> void:
	if foe and foe != n:
		_resume(foe)
	foe = n
	began = they_began
	heat = how_angry
	most = how_angry
	bruise = 0.0
	chain = 0
	opening = 0.0
	worn = 0
	hits = 0
	breath = 5
	away = 0.0
	next = 1.1
	lands = -1.0
	acting = 0.0
	n.busy = true
	n.rest_pose = ""
	disarm()
	if GameState.explore and not sparring and not young() and not game.actions.female(n) and randf() < (0.28 if they_began else 0.12):
		foe_arm = ["bottle", "pipe", "stick", "plank"].pick_random()
		foe_thing = game.city.arms.hold(n.model, foe_arm)
	game.player.stance = "guard"
	game.player.lock = n
	_see(n)
	if GameState.steps.get("knows_defence", 0) == 0:
		GameState.steps["knows_defence"] = 1
		game.hud.comment("Left mouse strikes, and keeps a combination going. Hold right mouse to block. Raise the guard just in time and the blow is turned aside. Space steps away, E calms, V holds back. Or simply walk away.", 7.0)

func _physics_process(delta: float) -> void:
	var p: CharacterBody3D = game.player
	cool = maxf(cool - delta, 0.0)
	chain_time = maxf(chain_time - delta, 0.0)
	opening = maxf(opening - delta, 0.0)
	p.blocking = InputMap.has_action("block") and Input.is_action_pressed("block") and _ready_to_act() and p.action_time <= 0.0
	guard_since = guard_since + delta if p.blocking else 0.0
	_scene(delta)
	if foe:
		_foe(delta)
	var at: Node3D = foe if foe else trouble.get("bad")
	spot.global_position = at.global_position if at else Vector3(0, -50, 0)
	mark.visible = at != null and not foe
	if at:
		mark.global_position = at.global_position + Vector3(0, at.tall + 0.35, 0)
		mark.rotation.y += delta * 2.0
	if foe and not GameState.explore:
		game.hud.meter("Breath", breath / 5.0)

## Both in the picture, from beside and behind the player. While two hold each other the view stands still: there it steers.
func _see(n: Node3D) -> void:
	var p: CharacterBody3D = game.player
	p.spring_arm.ask("fight", {"of": n, "as_long": func() -> bool: return foe == n and is_instance_valid(n) and game.rides.mode == "",
		"at": func() -> Vector3: return p.get_global_transform_interpolated().origin + (n.global_position - p.global_position).limit_length(4.0) * 0.42,
		"behind": func() -> float:
			var line := p.global_position - n.global_position
			if Vector2(line.x, line.z).length() < 0.2 or p.down or (GameState.explore and game.city.grapple.active()):
				return NAN
			var from := atan2(line.x, line.z)
			return from + (0.7 if angle_difference(from, p.yaw) >= 0.0 else -0.7)})

const LOST := 14.0  # Metres. Nobody fights over this distance.

func _foe(delta: float) -> void:
	var p: CharacterBody3D = game.player
	if foe.global_position.distance_to(p.global_position) > LOST or not foe.visible:
		_end("left")
		return
	p.spring_arm.change("fight", {"far": 3.4 + minf(foe.global_position.distance_to(p.global_position), 6.0) * 0.4})
	if game.busy or p.down or (GameState.explore and game.city.grapple.active()):
		return
	var n := foe
	if n.has_meta("down"):
		next = maxf(next, 0.8)
		away = away + delta if n.global_position.distance_to(p.global_position) > 5.0 else 0.0
		if away > 1.0:  # Whoever walks away from somebody on the ground has ended it.
			_end("left")
		return
	var to := p.global_position - n.global_position
	to.y = 0.0
	var d := to.length()
	away = away + delta if d > 5.0 else 0.0
	if away > 1.0 or game.rides.mode != "":
		_end("left")
		return
	n.rotation.y = lerp_angle(n.rotation.y, atan2(to.x, to.z), minf(1.0, delta * 7.0))
	next -= delta
	if lands > 0.0:
		lands -= delta
		if lands <= 0.0:
			_lands(d)
			return
	if acting > 0.0:
		acting -= delta
		return
	if d > 1.25 or d < 0.8:
		var speed := 2.1 if d > 1.25 else -0.9
		n.global_position += to / maxf(d, 0.01) * speed * delta
		var gait: Array = game.crowd.Walker.Moves.gait(n.tall, absf(speed))
		var clip := "guard_walk" if d < 3.5 else str(gait[0])
		if n.anim.current_animation != clip:
			n.anim.play(clip, 0.2)
		n.anim.speed_scale = (absf(speed) / game.crowd.Walker.Moves.natural_speed(n.tall, clip) if clip == "guard_walk" else gait[1]) * signf(speed)
	elif next <= 0.0:
		next = randf_range(1.5, 2.5) if randf() < 0.65 else 0.9
		if GameState.explore and not sparring and not young() and foe_arm == "" and not p.blocking and randf() < 0.16:
			game.city.grapple.caught_by(n)
			return
		theirs = "push" if young() else ["jab", "strike", "strike", "hook", "front_kick"].pick_random()
		if foe_arm != "":
			theirs = ["swing_a", "swing_b"].pick_random()
		var pace: float = {"jab": 0.42, "strike": 0.58, "hook": 0.55, "front_kick": 0.62, "push": 0.58, "swing_a": 0.6, "swing_b": 0.6}[theirs]
		lands = {"jab": 0.12, "strike": 0.245, "hook": 0.22, "front_kick": 0.27, "push": 0.245, "swing_a": 0.29, "swing_b": 0.27}[theirs] / pace
		acting = lands + 0.5
		n.anim.play(theirs, 0.12, pace)
		n.anim.speed_scale = 1.0
	else:
		n.anim.speed_scale = 1.0
		if n.anim.current_animation != "guard":
			n.anim.play("guard", 0.2)

func _lands(d: float) -> void:
	var p: CharacterBody3D = game.player
	var at := p.global_position + Vector3(0, p.tall * 0.8, 0) + (foe.global_position - p.global_position).normalized() * 0.25
	if d > (2.0 if theirs == "front_kick" or foe_arm != "" else 1.75) or p.dodging > 0.0 or p.blocking:
		if p.blocking and d <= 2.0:
			_contact(at, 0.1, true)
			if guard_since < 0.28:
				# Turned aside: the other one stumbles, and there is a moment to answer or to hold them.
				opening = 1.5
				acting = 1.2
				next = maxf(next, 1.6)
				foe.anim.speed_scale = 1.0
				foe.anim.play("reel_l", 0.06)
				game.hud.meter("Turned aside!", 1.0)
				get_tree().create_timer(0.9).timeout.connect(func() -> void: game.hud.meter("", 0.0))
				GameState.practise("defence", 1.0)
			else:
				game.city.body.spend(0.10)
		worn += 1
		_tire()
		return
	breath -= 1
	_contact(at, 0.7)
	p.act({"jab": "reel_r", "strike": "reel_l", "hook": "reel_r", "front_kick": "reel_low"}.get(theirs, "hurt"))
	p.shove = (p.global_position - foe.global_position).normalized() * (3.2 if theirs == "front_kick" else 2.0)
	chain = 0
	game.city.body.hurt({"jab": 4.0, "strike": 7.0, "hook": 8.0, "front_kick": 10.0, "swing_a": 13.0, "swing_b": 11.0}.get(theirs, 2.0) * (0.4 if sparring else 1.0), "a blow")
	if breath <= 0:
		_player_falls()

## After a few attempts that come to nothing, anger runs out.
func _tire() -> void:
	if worn >= 3:
		worn = 0
		heat -= 1
		if heat <= 0:
			_end("tired")

func _player_falls() -> void:
	if not GameState.explore or foe == null:
		tumble("lost")
		return
	var push: Vector3 = (game.player.global_position - foe.global_position).normalized() * 2.4 + Vector3(0, 1.5, 0)
	_end("lost")
	game.city.body.throw(push, 1.8, true)

## The player ends up on the ground, and gets up again after a moment.
func tumble(end := "") -> void:
	var p: CharacterBody3D = game.player
	p.down = true
	p.set_frozen(true)
	var from: Vector3 = foe.global_position if foe else p.global_position - p.model.global_basis.z
	if end != "":
		_end(end)
	var t := Tumble.fling(p, (p.global_position - from).slide(Vector3.UP).normalized() * 2.0 + Vector3(0, 0.8, 0), 1.0, func(f: float) -> void: game.sound.play("thud", null, clampf(f - 7.0, -8.0, 0.0)))
	await t.up
	p.down = false
	p.set_frozen(false)

func _end(how: String) -> void:
	var n := foe
	disarm()
	foe = null
	game.player.stance = ""
	game.player.lock = null
	game.hud.meter("", 0.0)
	if sparring:
		sparring = false
		n.busy = false
		n.anim.speed_scale = 1.0
		bout_over.emit(how != "lost" and how != "left")
		return
	if not n.has_meta("down"):
		_resume(n)
	if not began:
		game.hud.show_toast("It is over. You began it, so you still owe %s an apology." % Names.mid(n), 5.0)
		return
	var deed: Array = {"calmed": ["Calmed an angry person", 6.0, 2.0], "held": ["Held someone back without harm", 5.0, 2.0], "tired": ["Protected yourself without harm", 4.0, 1.0],
		"left": ["Walked away from a fight", 4.0, 1.0], "struck": ["Defended with only the force needed", 3.0, 0.0], "lost": ["Stood your ground", 1.0, 0.0]}[how]
	if how == "tired" and hits > 0:
		deed = ["Defended with only the force needed", 3.0, 0.0]
	_good(deed, how, n)

func _good(deed: Array, how: String, n: Node3D) -> void:
	GameState.remember("anger", how, true, [game.actions.id_of(n)])
	if game.actions.first_today("anger"):
		GameState.record(deed[0], deed[1], deed[2])
	game.hud.comment({"calmed": "The anger goes out of them. \"Forgive me. I lost myself.\"", "held": "You hold on until the anger passes, and let go.", "tired": "They lower their hands and turn away.", "left": "You walk away. Nothing was worth staying for.", "struck": "It is over. Let them get up in peace, or help them up.", "lost": "You are winded. They leave you be."}[how], 4.5)

## Back to what they were doing. Someone who was moved goes by the pavements again, never straight across.
func _resume(n: Node3D) -> void:
	n.busy = false
	if game.city and game.city.banter:  # Nobody chats right after a quarrel.
		game.city.banter.spoke[n] = game.city.banter.clock
	n.anim.speed_scale = 1.0
	if n.has_meta("post") or "id" in n:
		if not n.route.is_empty():
			return
		var at: Array = n.stop["pos"] if "id" in n else n.get_meta("post")["pos"]
		var home := Vector3(at[0], at[1], at[2])
		if n.global_position.distance_to(home) < 9.0:
			n.global_position.y = home.y
			create_tween().tween_property(n, "global_position", home, 0.5)
		n.settle_down(n.get_meta("post", {}).get("pose", ""))
	else:
		game.crowd._wander(n)
		n.strayed = true  # Wherever they were thrown, they walk back from there round what is in the way.

func _knock(n: Node3D, dir: Vector3, far: float, clip := "hurt") -> void:
	dir.y = 0.0
	dir = dir.normalized() * far
	n.anim.speed_scale = 1.0
	n.anim.play(clip, 0.05)
	acting = 0.7 if n == foe else acting
	lands = -1.0 if n == foe else lands
	var from := n.global_position + Vector3(0, 0.6, 0)
	var ray := PhysicsRayQueryParameters3D.create(from, from + dir + dir.normalized() * 0.3, 0xFFFFFFFF, [game.player.get_rid(), n.body.get_rid()])
	if n.is_inside_tree() and n.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		create_tween().tween_property(n, "global_position", n.global_position + dir, 0.22)

# --- One person pushing another about ----------------------------------------

func _scene(delta: float) -> void:
	if trouble.is_empty():
		if foe or game.busy or game.player.indoors or not PrayerClock.running or GameState.steps.get("used_today", {}).has("trouble") or game.actions.fallen:
			return
		quiet += delta
		if quiet > 100.0:
			quiet = 97.0
			_find_trouble()
		return
	if game.busy:
		return
	var bad: Node3D = trouble["bad"]
	var weak: Node3D = trouble["weak"]
	trouble["left"] -= delta
	trouble["swing"] -= delta
	if trouble["swing"] <= 0.0:
		trouble["swing"] = 2.4
		game.city.harm.hurt(trouble["weak"], 2.0, "", -0.3, false)
		bad.anim.play("push", 0.1)
		get_tree().create_timer(0.25).timeout.connect(func() -> void:
			if not trouble.is_empty():
				weak.anim.play("hurt", 0.05))
	elif not bad.anim.is_playing():
		bad.anim.play("guard", 0.2)
	if not weak.anim.is_playing():
		weak.anim.play("calm", 0.2)
	if trouble["left"] <= 0.0:
		_over("")

func _find_trouble() -> void:
	var bads: Array = ["boy", "girl"] if young() else ["man", "worker", "student"]
	var weaks: Array = ["boy", "girl"] if young() else ["elder", "student", "man"]
	var camera := get_viewport().get_camera_3d()
	var unseen := func(n: Node3D) -> bool: return camera == null or not camera.is_position_in_frustum(n.global_position + Vector3(0, 1, 0))
	var all: Array = game.crowd.free_walkers(9.0, 60.0).filter(unseen)
	var bad: Array = all.filter(func(n: Node3D) -> bool: return n.get_meta("type") in bads and n.global_position.distance_to(game.player.global_position) < 30.0)
	if bad.is_empty():
		return
	var weak: Array = all.filter(func(n: Node3D) -> bool: return n != bad[0] and n.get_meta("type") in weaks and n.get_meta("female") == bad[0].get_meta("female"))
	if weak.is_empty():
		return
	game.actions.first_today("trouble")
	begin(bad[0], weak[0])

func begin(bad: Node3D, weak: Node3D) -> void:
	for n: Node3D in [bad, weak]:
		n.busy = true
		n.anim.speed_scale = 1.0
	var ahead := Vector3(sin(bad.rotation.y), 0, cos(bad.rotation.y))
	weak.crossing = null
	weak.waiting = null
	weak.global_position = bad.global_position + ahead * 0.95
	weak.rotation.y = bad.rotation.y + PI
	trouble = {"bad": bad, "weak": weak, "heat": 1 if young() else 2, "left": 40.0, "swing": 0.6}
	game.hud.show_toast("Raised voices nearby. Somebody is being pushed about.", 5.0)

func _step_in() -> void:
	var weak: Node3D = trouble["weak"]
	var bad: Node3D = trouble["bad"]
	var him := "her" if game.actions.female(weak) else "him"
	var small := young()
	var pick: int = await game.popup.ask(game.actions.name_of(bad), "%s is pushing %s about." % [Names.start(bad), Names.mid(weak)],
		["Stand up for %s" % him, "Fetch a grown-up" if small else "Calm them both", "Step between them", "Walk past"], game.popup.LAST)
	if trouble.is_empty():
		return
	match pick:
		0:
			trouble["heat"] = 1
			await calm()
		1:
			if small:
				_over("fetched")
			else:
				await calm()
		2:
			_turn_on_player()
		3:
			GameState.remember("trouble", "walked_past", false, [game.actions.id_of(weak)])
			game.hud.comment("You walk on. The voices follow you for a while.")

func _turn_on_player() -> void:
	var bad: Node3D = trouble["bad"]
	var weak: Node3D = trouble["weak"]
	trouble = {}
	_resume(weak)
	GameState.change_trust(game.actions.id_of(weak), 10.0)
	GameState.remember("trouble", "protected", true, [game.actions.id_of(weak)])
	_engage(bad, true, 1 if young() else 2)

func _over(how: String) -> void:
	var bad: Node3D = trouble["bad"]
	var weak: Node3D = trouble["weak"]
	trouble = {}
	_resume(bad)
	_resume(weak)
	if how == "":
		return
	GameState.change_trust(game.actions.id_of(weak), 10.0)
	GameState.remember("trouble", "protected", true, [game.actions.id_of(weak)])
	_good(["Fetched help for someone", 5.0, 2.0] if how == "fetched" else ["Stood up for someone weaker", 6.0, 2.0], "calmed", bad)
	if how == "fetched":
		game.hud.comment("A neighbour comes with you, and it stops at once.", 4.5)

## Whatever the other one was swinging falls away.
func disarm() -> void:
	foe_arm = ""
	if foe_thing and is_instance_valid(foe_thing):
		foe_thing.queue_free()
	foe_thing = null

## Before sleep, a journey or a new day.
func drop() -> void:
	if not trouble.is_empty():
		_over("")
	disarm()
	if foe:
		var n := foe
		foe = null
		sparring = false
		game.player.lock = null
		game.player.stance = ""
		game.hud.meter("", 0.0)
		_resume(n)
	quiet = 0.0
