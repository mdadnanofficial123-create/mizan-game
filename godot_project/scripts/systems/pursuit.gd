extends Node
## Somebody runs after you: a shopkeeper, or the person you robbed. They run about as fast as you jog, look for a way
## round walls and get out of breath. Get away, or be caught by the arm and choose what to do.

const Names := preload("res://scripts/names.gd")
const FAST := 4.7  # Metres a second. You sprint faster than this, but not for ever.

var game: Node3D
var who: Node3D
var item := ""  # What was taken.
var coins := 0
var shop := ""  # Id of the shop, or "" for somebody in the street.
var wind := 0.0  # Seconds that they can still run.
var side := 0.0
var leaping := 0.0
var grip := 0.3  # The chance that they do not let go.
var stuck := 0.0
var shout := 0.0
var home := Vector3.ZERO
var give_up := 26.0  # Metres, by who they are.
var blind := 0.0  # Seconds without seeing the player.
var seen_at := Vector3.ZERO  # Where they saw them last: that is where they run to.
var looks := 0.0
var search := 0.0
var was_pace := 1.4

func on() -> bool:
	return who != null and is_instance_valid(who)

func begin(n: Node3D, what: String, worth: int, from_shop := "") -> void:
	if on() or n == null or n.has_meta("down"):
		return
	who = n
	item = what
	coins = worth
	shop = from_shop
	var stubborn: float = game.city.mind.trait_of(n, "brave")
	wind = randf_range(11.0, 19.0) * (0.85 + 0.7 * stubborn) * (0.55 if str(n.model.get_meta("kind")) == "elder" else 1.0)
	give_up = 18.0 + 24.0 * stubborn
	blind = 0.0
	looks = 0.0
	search = 0.0
	seen_at = game.player.global_position
	home = n.global_position
	stuck = 0.0
	side = 0.0
	shout = 0.0
	leaping = 0.0
	n.busy = true
	n.route = []
	n.rest_pose = ""
	game.Postures.release(n.model)
	game.hud.show_toast("%s comes after you. Run, or stop and face it." % Names.start(who), 4.0)

func _name() -> String:
	return Names.short(who)

func _physics_process(delta: float) -> void:
	if who == null:
		return
	if not is_instance_valid(who) or who.has_meta("down") or who.has_meta("dead") or game.fight.foe == who:
		who = null
		return
	if leaping > 0.0:
		leaping -= delta
		return
	if game.busy:
		who.anim.speed_scale = 1.0
		who.play("idle")
		return
	var p: CharacterBody3D = game.player
	var to := p.global_position - who.global_position
	var high := absf(to.y)
	to.y = 0.0
	var far := to.length()
	wind -= delta
	if far > give_up or wind <= 0.0 or p.swimming or (high > 2.2 and far < 4.0) or game.rides.mode in ["drive", "bus", "train", "lift", "fly", "pilot"]:
		_lost()
		return
	if far < 1.15 and high < 1.2:
		game._guard(caught)
		return
	looks -= delta
	if looks <= 0.0:
		looks = 0.2
		var ray := PhysicsRayQueryParameters3D.create(who.global_position + Vector3(0, who.tall * 0.92, 0), p.global_position + Vector3(0, 1.45, 0), 1, [p.get_rid(), who.body.get_rid()])
		if game.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			blind = 0.0
			search = 0.0
			seen_at = p.global_position
		else:
			blind += 0.2
			if blind < 1.0:  # One still hears the steps round the corner.
				seen_at = p.global_position
	if blind >= 1.0:
		to = (seen_at - who.global_position) * Vector3(1, 0, 1)
		far = to.length()
		if far < 1.0 or blind > 8.0:  # Nobody there. They stop, look to both sides, and give it up.
			search += delta
			who.speed = 0.0
			who.anim.speed_scale = 1.0
			who.play("idle")
			who.rotation.y += sin(search * 2.2) * delta * 1.5
			if search > 3.0:
				_lost()
			return
	shout -= delta
	if shout <= 0.0:
		shout = randf_range(3.5, 5.5)
		game.hud.show_toast("%s: \"%s\"" % [_name(), ["Stop! Thief!", "Somebody stop them!", "That is mine! Come back!", "Fear Allah, and stop!"].pick_random()], 2.5)
	_run(to / maxf(far, 0.01), delta)

## Over a counter, a bench or a low wall that stands in the way.
func _vault(way: Vector3, space: PhysicsDirectSpaceState3D) -> bool:
	var skip := [game.player.get_rid(), who.body.get_rid()]
	var at := who.global_position
	for far: float in [1.7, 2.2]:
		for a: float in [0.0, 0.5, -0.5]:
			var to := at + way.rotated(Vector3.UP, a) * far
			var over := PhysicsRayQueryParameters3D.create(at + Vector3(0, 1.38, 0), to + Vector3(0, 1.38, 0), 0xFFFFFFFF, skip)
			var down := PhysicsRayQueryParameters3D.create(to + Vector3(0, 1.38, 0), to - Vector3(0, 0.6, 0), 0xFFFFFFFF, skip)
			if not space.intersect_ray(over).is_empty():
				continue
			var ground := space.intersect_ray(down)
			if ground.is_empty() or absf(ground["position"].y - at.y) > 0.35:
				continue
			var n := who
			leaping = 0.95
			to.y = ground["position"].y
			n.rotation.y = atan2(to.x - at.x, to.z - at.z)
			n.anim.speed_scale = 1.0
			n.anim.play("mantle", 0.1)
			var t := n.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
			t.tween_method(func(k: float) -> void: n.global_position = at.lerp(to, smoothstep(0.06, 0.96, k)) + Vector3(0, sin(k * PI) * 1.06, 0), 0.0, 1.0, 0.9)
			game.sound.play("cloth", at)
			return true
	return false

## Straight at you if the way is free, or along whatever stands in between.
func _run(way: Vector3, delta: float) -> void:
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var best := Vector3.ZERO
	stuck = maxf(0.0, stuck - delta)
	if stuck <= 0.0:
		side = 0.0
	var tries := [0.0, 0.5, -0.5, 1.0, -1.0, 1.5, -1.5, 2.1, -2.1]
	if side != 0.0:  # Keep to the side that was chosen, or they would dance in front of a wall.
		tries = [0.0, side * 0.5, side, side * 1.5, side * 2.1, side * 2.7]
	var chest := who.global_position + Vector3(0, 0.55, 0)
	if not space.intersect_ray(PhysicsRayQueryParameters3D.create(chest, chest + way * 1.0, 0xFFFFFFFF, [game.player.get_rid(), who.body.get_rid()])).is_empty() and _vault(way, space):
		return
	for a: float in tries:
		var d := way.rotated(Vector3.UP, a)
		var from := who.global_position + Vector3(0, 0.55, 0)
		var free := true
		for s: float in [-0.26, 0.26]:
			var off := d.cross(Vector3.UP) * s
			var q := PhysicsRayQueryParameters3D.create(from + off, from + off + d * 1.15, 0xFFFFFFFF, [game.player.get_rid(), who.body.get_rid()])
			if not space.intersect_ray(q).is_empty():
				free = false
				break
		if free:
			best = d
			if absf(a) > 0.9 and side == 0.0:
				side = signf(a)
				stuck = 1.6
			break
	var speed: float = FAST * who.tall / 1.76 * (0.75 if wind < 4.0 else 1.0)
	if best == Vector3.ZERO:
		side = -side if side != 0.0 else 1.0
		stuck = 1.0
		who.play("idle")
		return
	who.global_position += best * speed * delta
	var floor_ray := PhysicsRayQueryParameters3D.create(who.global_position + Vector3(0, 0.9, 0), who.global_position - Vector3(0, 1.2, 0), 1, [game.player.get_rid(), who.body.get_rid()])
	var ground := space.intersect_ray(floor_ray)
	if ground:
		who.global_position.y = lerpf(who.global_position.y, ground["position"].y, minf(1.0, delta * 14.0))
	who.rotation.y = lerp_angle(who.rotation.y, atan2(best.x, best.z), minf(1.0, delta * 9.0))
	who.speed = speed
	var gait: Array = game.crowd.Walker.Moves.gait(who.tall, speed, false, false, who.anim.current_animation)
	game.crowd.Walker.Moves.stride(who.anim, gait[0], gait[1])
	who.alive.feet_speed = speed

func _lost() -> void:
	var n := who
	who = null
	game.hud.show_toast("%s stops, bent over, hands on the knees. You got away. They will not forget your face." % Names.start(n), 5.0)
	GameState.deed("people", "got_away", "Ran off with what was not yours", -4.0, {"choice": "ran", "barakah": -3.0, "harmed": _key(n), "who": [_key(n)]})
	GameState.change_trust(_key(n), -20.0)
	_go_back(n)
	if shop == "":
		game.city.mind.wronged(n, "theft")
	else:
		game.city.theft.report("theft", 0.75)

func _key(n: Node3D) -> String:
	return "shop_" + shop if shop != "" else game.actions.id_of(n)

## Back to work, or on with the day. A keeper walks home to the counter.
func _go_back(n: Node3D) -> void:
	n.anim.speed_scale = 1.0
	n.alive.lean_goal = Vector2.ZERO
	if n.has_meta("post") and n.global_position.distance_to(home) > 1.0:
		n.play("idle")
		# Out of sight they are simply back behind the counter.
		var back := func() -> void:
			if is_instance_valid(n) and not n.has_meta("down") and n != who and game.fight.foe != n:
				n.global_position = home
				n.reset_physics_interpolation()
				n.busy = false
				n.settle_down(n.get_meta("post").get("pose", ""))
		var watch := Timer.new()
		watch.wait_time = 1.0
		add_child(watch)
		watch.timeout.connect(func() -> void:
			if not is_instance_valid(n) or n.global_position.distance_to(game.player.global_position) > 22.0 or not game.crowd.near_eye(n.global_position):
				back.call()
				watch.queue_free())
		watch.start()
	else:
		game.fight._resume(n)

## A hand on your arm.
func caught() -> void:
	var n := who
	if n == null:
		return
	var p: CharacterBody3D = game.player
	p.set_frozen(true)
	p.face(n.global_position)
	n.anim.speed_scale = 1.0
	n.play("idle")
	n.speed = 0.0
	n.rotation.y = atan2(p.global_position.x - n.global_position.x, p.global_position.z - n.global_position.z)
	var near_kin: bool = game.actions.female(n) == (GameState.profile["gender"] == "girl")
	if near_kin:
		game.Postures.apply(n.model, "hand_out", 0.25, "at_ease")
	var thing: String = game.city.bag.name_of(item).to_lower() if item != "" else "the money"
	var cost := maxi(2, coins * 2)
	var words := ("A hand closes around your arm." if near_kin else "The way is blocked, and there is nowhere to go.") + " \"Give it back.\" They are out of breath, and so are you. You have %s." % thing
	var i: int = await game.popup.ask(game.actions.name_of(n), words, ["Give it back", "Pay %d coins" % cost, "Break free" if near_kin else "Push past", "Fight"])
	p.set_frozen(false)
	if is_instance_valid(n):
		game.Postures.release(n.model)
	if not is_instance_valid(n):
		who = null
		return
	if i == 1 and not GameState.spend(cost):
		game.hud.show_toast("Your pockets do not hold that much. You give it back instead.", 4.0)
		i = 0
	match i:
		0:
			if item != "" and game.city.bag.has(item):
				game.city.bag.take(item)
			elif item == "":
				GameState.coins = maxi(0, GameState.coins - coins)
				GameState.stats_changed.emit()
			who = null
			GameState.deed("people", "gave_back", "Gave back what you had stolen", 6.0, {"choice": "returned", "barakah": 2.0, "who": [_key(n)]})
			GameState.change_trust(_key(n), 14.0)
			game.hud.show_toast("They look at it, and then at you. \"Ask, next time. Just ask.\"", 5.0)
			_go_back(n)
		1:
			who = null
			GameState.deed("people", "paid_for_theft", "Paid for what you had taken", 2.0, {"choice": "paid", "who": [_key(n)]})
			GameState.change_trust(_key(n), 4.0)
			game.hud.comment("The coins are counted twice. Nobody says goodbye.", 4.0)
			_go_back(n)
		2:
			if game.city.body.stamina > 0.3 and randf() >= grip:
				game.city.body.spend(0.25)
				p.act("push")
				n.anim.play("reel_low", 0.08)
				n.global_position -= (p.global_position - n.global_position).normalized() * 0.5
				GameState.deed("people", "tore_loose", "Tore yourself loose from the one you robbed", -4.0, {"choice": "ran", "who": [_key(n)]})
				wind = maxf(wind - 3.0, 5.0)
				await game.actions.wait(1.1)  # Enough for a head start: nobody is caught twice in a row.
			else:
				who = null
				game.hud.show_toast("The grip does not loosen. People have stopped to look, and somebody is on the phone.", 4.5)
				if item != "" and game.city.bag.has(item):
					game.city.bag.take(item)
				elif item == "":
					GameState.coins = maxi(0, GameState.coins - coins)
					GameState.stats_changed.emit()
				game.city.theft.report("theft", 1.0)
				_go_back(n)
		_:
			who = null
			GameState.deed("people", "fought_victim", "Raised a hand against the one you robbed", -8.0, {"choice": "fought", "harmed": _key(n), "who": [_key(n)]})
			game.city.theft.report("theft", 0.8)
			if game.actions.female(n) or str(n.model.get_meta("kind")) == "elder":
				game.hud.show_toast("They step back with both hands up. Everybody in the street has seen it.", 4.5)
				_go_back(n)
			else:
				game.fight._engage(n, false, 3)
