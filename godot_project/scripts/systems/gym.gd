extends Node
## The training corner in the park: a coach, a mat and a heavy bag that really swings.
## Sparring is agreed between two people, so no blow here is a wrong, and it teaches you to defend yourself.

const Kit := preload("res://scripts/world/kit.gd")

var game: Node3D
var mid := Vector3.ZERO
var coach: Node3D
var bag: RigidBody3D
var blows := 0
var cool := 0.0
var spot: Area3D

func start() -> void:
	mid = _clear_place()
	var w: Node3D = game.world
	Kit.box(w, Vector3(6.4, 0.08, 6.4), mid + Vector3(0, 0.04, 0), Kit.mat(Color("2f6f7a"), 0.9), true)
	Kit.box(w, Vector3(5.2, 0.085, 5.2), mid + Vector3(0, 0.042, 0), Kit.mat(Color("c98a4a"), 0.9))
	w.sign_board(mid + Vector3(0, 2.7, -3.6), 0.0, "Self-defence, all welcome", Vector2(3.6, 0.5), Color("2f6f7a"))
	var steel := Kit.mat(Color("5b6066"), 0.4)
	for x: float in [-1.9, 1.9]:
		Kit.limb(w, mid + Vector3(x, 0, -3.6), mid + Vector3(x, 3.0, -3.6), 0.05, 0.05, steel, 8)
	var hook := mid + Vector3(4.4, 2.75, 0)
	Kit.limb(w, hook + Vector3(0.9, -2.75, 0), hook + Vector3(0.9, 0.1, 0), 0.06, 0.06, steel, 8)
	Kit.limb(w, hook + Vector3(0.9, 0.1, 0), hook + Vector3(0, 0.1, 0), 0.05, 0.05, steel, 8)
	bag = RigidBody3D.new()
	bag.mass = 32.0
	bag.angular_damp = 1.1
	bag.linear_damp = 0.25
	bag.position = hook + Vector3(0, -1.35, 0)
	Kit.put(bag, Kit.lathe([Vector2(0, -0.55), Vector2(0.18, -0.52), Vector2(0.2, -0.45), Vector2(0.2, 0.45), Vector2(0.17, 0.52), Vector2(0, 0.55)], 14), Kit.mat(Color("8d2f2f"), 0.6))
	Kit.limb(bag, Vector3(0, 0.52, 0), Vector3(0, 1.3, 0), 0.012, 0.012, steel, 5)
	var c := CollisionShape3D.new()
	var s := CapsuleShape3D.new()
	s.radius = 0.2
	s.height = 1.1
	c.shape = s
	bag.add_child(c)
	w.add_child(bag)
	var pin := StaticBody3D.new()
	pin.position = hook
	w.add_child(pin)
	var joint := PinJoint3D.new()
	joint.position = hook
	w.add_child(joint)
	joint.node_a = joint.get_path_to(pin)
	joint.node_b = joint.get_path_to(bag)
	coach = game.crowd._person("man" if not GameState.is_girl() else "woman")
	coach.set_meta("post", {"from": 7, "to": 21, "pos": [mid.x, mid.y + 0.08, mid.z - 1.9], "yaw": 0})
	coach.set_meta("title", "coach")
	coach.global_position = mid + Vector3(0, 0.08, -1.9)
	coach.rotation.y = 0.0
	coach.route = []
	coach.settle_down("")
	spot = game.place("coach", mid + Vector3(0, 0, -1.2), 1.9, func() -> String: return "Train with the coach" if coach.visible and game.fight.foe == null else "", talk)
	game.fight.bout_over.connect(_over)

func _clear_place() -> Vector3:
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var ball := BoxShape3D.new()
	ball.size = Vector3(10.4, 2.0, 7.6)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	for z in range(14, 60, 3):
		for x in range(-46, -8, 3):
			var at := Vector3(x, 0, z)
			if not game.world.is_garden(at + Vector3(-3, 0, -3)) or not game.world.is_garden(at + Vector3(5, 0, 3)):
				continue
			q.transform.origin = at + Vector3(1.2, 1.35, 0)
			if space.intersect_shape(q, 1).is_empty():
				return at
	return Vector3(-24, 0, 30)

func _process(delta: float) -> void:
	cool = maxf(0.0, cool - delta)
	if bag == null or not GameState.explore:
		return
	# A blow at the bag swings it.
	var p: CharacterBody3D = game.player
	if cool <= 0.0 and p.action_time > 0.0 and p.anim.current_animation in ["jab", "strike", "hook", "front_kick", "push"] and p.global_position.distance_to(Vector3(bag.global_position.x, p.global_position.y, bag.global_position.z)) < 1.35:
		var to: Vector3 = bag.global_position - p.global_position
		to.y = 0.0
		if p.model.global_basis.z.dot(to.normalized()) > 0.5 and p.anim.current_animation_position > 0.1:
			cool = 0.32
			blows += 1
			bag.sleeping = false
			bag.apply_impulse(to.normalized() * (34.0 if p.anim.current_animation == "front_kick" else 20.0), Vector3(0, -0.2, 0))
			game.sound.play("thud", bag.global_position)
			game.city.body.shake(0.15)
			GameState.practise("defence", 0.35)
			GameState.practise("fitness", 0.25)
			if blows % 20 == 0:
				game.hud.show_toast("%d blows on the bag. Your hands hum." % blows, 3.0)

func talk() -> void:
	var skill := GameState.skill("defence")
	var i: int = await game.sheet.open("The training corner", "\"The strong one is not the one who throws people down. The strong one holds himself when angry. Still, you should know how to stand.\"", [
		{"text": "Show me the guard and the first blows", "note": "Ten minutes, and your self-defence grows"},
		{"text": "Spar, lightly", "note": "Two rounds of patience. Nobody is wronged in a bout both agreed to"},
		{"text": "Spar, hard", "note": "Faster and heavier. Eat first", "off": "" if skill >= 1 else "Learn the first blows before this"}])
	if i < 0:
		return
	if i == 0:
		var p: CharacterBody3D = game.player
		p.global_position = mid + Vector3(0, 0.1, 0.2)
		p.face(coach.global_position)
		p.set_frozen(true)
		coach.busy = true
		for c: String in ["guard", "jab", "strike", "block", "hook", "front_kick", "dodge"]:
			coach.anim.speed_scale = 1.0
			coach.anim.play(c, 0.15, 0.7)
			await game.actions.wait(0.55)
			p.act(c)
			await game.actions.wait(0.75)
		coach.busy = false
		coach.anim.play("idle", 0.3)
		p.set_frozen(false)
		PrayerClock.advance(0.15)
		GameState.practise("defence", 9.0)
		game.city.needs.add("energy", -3.0)
		game.hud.show_toast("Left, right, left, kick. Guard up between them. The bag over there does not hit back.", 6.0)
		return
	begin(3 if i == 1 else 6)

func begin(rounds: int) -> void:
	game.player.global_position = mid + Vector3(0, 0.1, 0.8)
	game.fight._engage(coach, true, rounds)
	game.fight.sparring = true

func _over(won: bool) -> void:
	coach.settle_down("")
	coach.play("idle")
	GameState.practise("defence", 14.0 if won else 8.0)
	GameState.practise("fitness", 5.0)
	game.city.needs.add("stress", -10.0)
	if game.actions.first_today("spar"):
		GameState.deed("self", "trained", "Trained your body and your temper", 2.0, {"choice": "sparred"})
	game.hud.show_toast("\"Enough! Good.\" You shake hands. Your breath burns, and your head is clear." if won else "A hand reaches down and pulls you up. \"You looked at my hands. Look at my chest.\"", 6.0)
	create_tween().tween_property(coach, "global_position", mid + Vector3(0, 0.08, -1.9), 0.8)
