extends Node
## Close fighting. G takes hold of somebody: strike them, throw them, or let go. From behind, or with the right mouse
## button, it is an arm around the neck. They struggle, and your grip gives way. An angry person can take hold of
## you as well. Children cannot be held at all.

const Options := preload("res://scripts/options.gd")
const Tumble := preload("res://scripts/world/tumble.gd")
const GAP := {"front": 0.335, "back": 0.165}  # Shares of the body height between two people.

var game: Node3D
var held: Node3D
var holder: Node3D  # Somebody who holds the player.
var how := "front"
var grip := 0.0
var cool := 0.0
var squeeze := 0.0
var warned := false
var free := 0.0
var beat := 0.0
var since := 0.0
var choking := false

func active() -> bool:
	return held != null or holder != null

func keys() -> Array:
	if holder:
		return [["Space", "Tap to break free"]]
	return [["LMB", "Strike"], ["RMB", "Choke"], ["G", "Throw"], ["WASD", "Drag"], ["E", "Let go"]]

func _unhandled_input(event: InputEvent) -> void:
	if not GameState.explore or event.is_echo():
		return
	if holder:
		if event.is_action_pressed("jump"):
			get_viewport().set_input_as_handled()
			free += 0.13 + 0.02 * GameState.skill("defence")
			game.city.body.shake(0.12)
		return
	var g: bool = event.is_action_pressed("grab")
	if held == null:
		if g and game.fight._ready_to_act() and cool <= 0.0:
			get_viewport().set_input_as_handled()
			_reach()
		return
	if g or event.is_action_pressed("interact") or event.is_action_pressed("strike"):
		get_viewport().set_input_as_handled()
		if since < 0.35 or cool > 0.0:
			return
		if g:
			throw()
		elif event.is_action_pressed("strike"):
			blow()
		else:
			let_go()

func _reach() -> void:
	cool = 0.6
	var p: CharacterBody3D = game.player
	var n: Node3D = game.actions.facing(1.7, true)
	if n == null:
		p.act("push")
		return
	if game.actions.is_child(n) or game.actions.is_child(p):
		game.hud.show_toast("You keep your hands to yourself. A child is never handled like that.")
		return
	if n.has_meta("down") or n.has_meta("dead"):
		return
	if not Options.on("fights") and n != game.fight.foe and game.fight.trouble.is_empty():
		game.hud.show_toast("You stop your hand. (Grabbing people is off in the settings.)")
		return
	var needed: bool = (n == game.fight.foe and game.fight.began) or (not game.fight.trouble.is_empty() and n == game.fight.trouble["bad"])
	if not needed and not (game.fight.sparring and n == game.fight.foe):
		game.fight._wrong(n, "grab")
		game.city.theft.report("assault")
	if not game.fight.trouble.is_empty() and n == game.fight.trouble["bad"]:
		game.fight._turn_on_player()
	seize(n)

func seize(n: Node3D) -> void:
	var p: CharacterBody3D = game.player
	if n.rest_pose != "":
		game.Postures.release(n.model)
		n.set_meta("sat", n.rest_pose)
		n.rest_pose = ""
	if game.fight.foe != n:
		game.fight._engage(n, false, 3)
	var to: Vector3 = p.global_position - n.global_position
	to.y = 0.0
	how = "back" if n.global_basis.z.dot(to.normalized()) < -0.35 else "front"
	held = n
	game.fight.disarm()
	n.busy = true
	n.crossing = null
	n.waiting = null
	grip = 1.0
	squeeze = 0.0
	warned = false
	since = 0.0
	choking = how == "back"
	p.set_frozen(true)
	p.stance = ""
	game.sound.play("cloth", n.global_position, 2.0)
	_show()
	if not GameState.steps.get("knows_grapple", false):
		GameState.steps["knows_grapple"] = true
		game.hud.show_toast("You have hold of them. Left mouse strikes, hold right mouse to choke, G throws, E lets go. They will not hold still for long.", 6.0)

func _show(blend := 0.2) -> void:
	var p: CharacterBody3D = game.player
	p.anim.speed_scale = 1.0
	held.anim.speed_scale = 1.0
	var a := "choke" if choking else "clinch"
	var b := "limp" if choking and game.city.harm.health(held) < 18.0 else ("choked" if choking else "clinched")
	if p.anim.current_animation != a:
		p.anim.play(a, blend)
	if held.anim.current_animation != b:
		held.anim.play(b, blend)

func _physics_process(delta: float) -> void:
	cool = maxf(cool - delta, 0.0)
	if holder:
		_be_held(delta)
		return
	if held == null:
		return
	var p: CharacterBody3D = game.player
	var n := held
	since += delta
	if not is_instance_valid(n) or n.has_meta("dead") or n.has_meta("down") or p.down or game.rides.mode != "" or game.busy:
		_drop(false)
		return
	choking = how == "back" or Input.is_action_pressed("block")
	# Dragging. Both turn with the view, slowly.
	var way := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	p.model.rotation.y = rotate_toward(p.model.rotation.y, p.yaw + PI, delta * 2.2)
	var go := Basis(Vector3.UP, p.yaw) * Vector3(way.x, 0, way.y) * 0.95
	p.velocity = Vector3(go.x, -2.0, go.z)
	p.move_and_slide()
	var ahead := Vector3(sin(p.model.rotation.y), 0, cos(p.model.rotation.y))
	var gap: float = GAP["back" if choking else "front"] * (p.tall + n.tall) / 2.0
	var goal := p.global_position + ahead * gap
	var from := p.global_position + Vector3(0, 0.7, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + ahead * (gap + 0.24), 1, [p.get_rid(), n.body.get_rid()])
	if not game.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		p.global_position -= ahead * delta * 1.4
	n.global_position = n.global_position.lerp(goal, minf(1.0, delta * 14.0))
	var turn: float = p.model.rotation.y + (0.0 if choking else PI)
	n.rotation.y = lerp_angle(n.rotation.y, turn, minf(1.0, delta * 9.0))
	if cool <= 0.0:
		_show()
	# The struggle.
	var hp: float = game.city.harm.health(n)
	var old: bool = str(n.model.get_meta("kind")) == "elder"
	var fight_back := lerpf(0.05, 0.24, hp / 100.0) * (0.45 if old else 1.0) * (1.25 if choking else 1.0) * (0.6 if n == game.fight.foe and game.fight.opening > 0.0 else 1.0)
	game.city.body.spend(delta * (0.075 if choking else 0.035))
	grip -= delta * maxf(0.02, fight_back - 0.018 * GameState.skill("defence")) * (1.8 if game.city.body.stamina < 0.08 else 1.0)
	game.hud.meter("Your hold on %s" % game.actions.name_of(n).get_slice(",", 0), maxf(0.0, grip))
	if choking:
		squeeze += delta
		if squeeze > 0.5:
			squeeze = 0.0
			var gone: bool = game.city.harm.hurt(n, 1.5 if game.fight.sparring else 5.5, "cheek_r", -0.12, true, "choked")
			if gone:
				_drop(false)
				return
			if hp < 18.0 and not warned:
				warned = true
				game.hud.show_toast("They have gone limp in your arm. Let go now, or they will die.", 5.0)
	if grip <= 0.0:
		_break_out()

func blow() -> void:
	var p: CharacterBody3D = game.player
	var n := held
	if choking:
		return
	cool = 0.5
	var tired: bool = not game.city.body.spend(0.05)
	p.anim.play("clinch_hit", 0.05)
	await game.actions.wait(0.22)
	if held != n or n == null or not is_instance_valid(n):
		return
	game.fight._contact(n.global_position + Vector3(0, n.tall * 0.84, 0), 0.5)
	n.anim.play("clinched_hit", 0.04)
	grip = minf(1.0, grip + 0.05)
	_count(n, "strike")
	if game.city.harm.hurt(n, (4.0 if tired else 7.0) * game.city.physique.force() * (0.25 if game.fight.sparring else 1.0), ["nose", "lip", "brow_l", "cheek_l"].pick_random(), 0.45 if randf() < 0.5 and not game.fight.sparring else -0.4):
		_drop(false)

## Blows and throws against somebody who did not begin it are wrongs of their own.
func _count(n: Node3D, kind: String) -> void:
	if game.fight.sparring:
		return
	if n != game.fight.foe or not game.fight.began:
		var id: String = game.actions.id_of(n)
		var e := GameState.record("Struck %s while holding them" % game.actions.name_of(n).get_slice(",", 0) if kind == "strike" else "Threw %s to the ground" % game.actions.name_of(n).get_slice(",", 0), -6.0, -2.0)
		e["harmed"] = id
		GameState.change_trust(id, -10.0)

func throw() -> void:
	var p: CharacterBody3D = game.player
	var n := held
	cool = 1.0
	if choking and how == "back":
		how = "front"
	game.city.body.spend(0.16)
	p.anim.speed_scale = 1.0
	p.anim.play("heave", 0.1)
	await game.actions.wait(0.32)
	if held != n or not is_instance_valid(n):
		return
	held = null
	game.hud.meter("", 0.0)
	n.set_meta("down", true)
	var way := Vector3(sin(p.model.rotation.y), 0, cos(p.model.rotation.y))
	game.sound.play("cloth", n.global_position, 3.0)
	_count(n, "throw")
	var spar: bool = game.fight.sparring
	var fall := Tumble.fling(n, way * 4.4 + Vector3(0, 2.3, 0), 1.1, func(hard: float) -> void:
		game.sound.play("thud", n.global_position, clampf(hard - 5.0, -6.0, 3.0))
		if hard > 4.0:
			game.city.harm.hurt(n, 2.0 if spar else 5.0 + hard, "elbow_l", 0.0 if spar else 0.3, true, "thrown"))
	# Whoever stands behind them goes down too.
	for o: Node3D in game.crowd.around(p.global_position + way * 1.8):
		if o != n and o.visible and not o.busy and not o.has_meta("down") and not game.actions.is_child(o) and o.global_position.distance_to(p.global_position + way * 1.9) < 0.8:
			game.actions.knock_down(o, 3.0)
	fall.up.connect(func() -> void:
		if n.has_meta("dying") or n.has_meta("dead"):
			return
		n.remove_meta("down")
		if game.fight.foe == n:
			game.fight.heat -= 1
			if game.fight.heat <= 0:
				game.fight._end("struck"))
	await game.actions.wait(0.45)
	_stand()

func let_go() -> void:
	var n := held
	var hp: float = game.city.harm.health(n)
	_drop(true)
	if hp < 18.0:
		if game.fight.foe == n:
			game.fight._end("struck")
		game.actions.knock_down(n, 25.0)
	elif game.fight.foe == n and (str(n.model.get_meta("kind")) == "elder" or hp < 45.0 or game.actions.id_of(n) in game.actions.FAMILY):
		game.fight._end("held")
	else:
		game.fight.next = 0.9

func _drop(gently: bool) -> void:
	var n := held
	held = null
	game.hud.meter("", 0.0)
	_stand()
	if n and is_instance_valid(n) and not n.has_meta("down") and not n.has_meta("dead"):
		n.anim.speed_scale = 1.0
		n.anim.play("guard" if gently else "reel_l", 0.2)
		if n != game.fight.foe:
			game.fight._resume(n)

func _stand() -> void:
	var p: CharacterBody3D = game.player
	if game.fight.foe:
		p.stance = "guard"
	if not p.down and not game.busy:
		p.set_frozen(false)
	p._play("guard" if game.fight.foe else "idle")

func _break_out() -> void:
	var p: CharacterBody3D = game.player
	var n := held
	_drop(true)
	n.anim.play("push", 0.06)
	p.act("reel_low")
	p.shove = -Vector3(sin(p.model.rotation.y), 0, cos(p.model.rotation.y)) * 2.8
	game.sound.play("hit", p.global_position, -2.0)
	game.city.body.hurt(3.0, "a blow")
	game.fight.next = 0.8
	cool = 1.0

# --- Held by somebody else ---------------------------------------------------

func caught_by(n: Node3D) -> void:
	var p: CharacterBody3D = game.player
	if p.down or p.frozen or active():
		return
	holder = n
	free = 0.0
	beat = 0.9
	since = 0.0
	p.set_frozen(true)
	p.anim.speed_scale = 1.0
	p.anim.play("clinched", 0.12)
	n.anim.speed_scale = 1.0
	n.anim.play("clinch", 0.12)
	game.sound.play("cloth", n.global_position, 2.0)
	game.hud.show_toast("They have you by the collar. Tap Space to break free.", 3.0)

func _be_held(delta: float) -> void:
	var p: CharacterBody3D = game.player
	var n := holder
	since += delta
	if not is_instance_valid(n) or n.has_meta("down") or n != game.fight.foe or p.down or game.busy:
		holder = null
		game.hud.meter("", 0.0)
		_stand()
		return
	var to := p.global_position - n.global_position
	to.y = 0.0
	var way := to.normalized() if to.length() > 0.05 else Vector3.BACK
	n.global_position = n.global_position.lerp(p.global_position - way * GAP["front"] * (p.tall + n.tall) / 2.0, minf(1.0, delta * 12.0))
	n.rotation.y = lerp_angle(n.rotation.y, atan2(way.x, way.z), minf(1.0, delta * 9.0))
	p.model.rotation.y = lerp_angle(p.model.rotation.y, atan2(-way.x, -way.z), minf(1.0, delta * 9.0))
	free = maxf(0.0, free - delta * 0.16)
	game.hud.meter("Break free", free)
	beat -= delta
	if beat <= 0.0:
		beat = 1.15
		n.anim.play("clinch_hit", 0.05)
		n.anim.queue("clinch")
		p.anim.play("clinched_hit", 0.05)
		p.anim.queue("clinched")
		game.city.body.hurt(4.5, "a blow")
		game.sound.play("hit", p.global_position)
		if holder == null:
			return
	if free >= 1.0:
		holder = null
		game.hud.meter("", 0.0)
		_stand()
		p.act("push")
		n.anim.play("reel_low", 0.06)
		n.global_position -= way * 0.35
		game.fight.opening = 1.5
		game.fight.acting = 1.1
		game.fight.next = 1.7
		GameState.practise("defence", 2.0)
	elif since > 4.6:
		holder = null
		game.hud.meter("", 0.0)
		n.anim.play("heave", 0.1)
		game.fight.acting = 1.0
		game.fight.next = 2.6
		p.frozen = false
		game.city.body.throw(way * 3.8 + Vector3(0, 2.0, 0), 1.2, true)
