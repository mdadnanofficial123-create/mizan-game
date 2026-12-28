extends Node
## Loose things can be picked up, carried, set down, put into the bag and thrown. A thing that hits somebody hurts,
## and they know who threw it. Children are never hit.

const Look := preload("res://scripts/world/character_look.gd")
const Loose := preload("res://scripts/world/loose.gd")
const Service := preload("res://scripts/systems/service.gd")
const Tumble := preload("res://scripts/world/tumble.gd")
const Controls := preload("res://scripts/controls.gd")
## What they are made of, for all that are not wood.
const OF := {"pots": "stone", "toolbox": "steel", "jerrycan": "plastic", "football": "rubber", "teddy": "cloth", "spice_sack": "cloth", "paint": "steel", "carpet": "cloth", "date_box": "card", "basket": "card"}
const HEAVY := 12.0  # Kilos. More than this stays where it is.
## Things that stand in front of the places they belong to: [item, venue, steps to the side].
const OUTSIDE := [["pots", "household", 2.2], ["basket", "household", -2.2], ["toolbox", "station", 2.4], ["jerrycan", "station", -2.4], ["football", "gifts", 2.2], ["teddy", "gifts", -2.2], ["basket", "bakery", 2.2],
	["spice_sack", "herbs", 2.2], ["paint", "tiles", 2.2], ["pots", "tiles", -2.2], ["carpet", "carpets", 2.4], ["honey_crate", "farm", 2.4], ["date_box", "warehouse", 2.6], ["basket", "baskets", 2.2]]

var game: Node3D
var held: RigidBody3D
var throwing := false  # It lies in the right hand, which goes back and over the shoulder.
var near: RigidBody3D
var shelf := []  # The thing on a shelf that is in reach: [node, which].
var spot: Area3D
var tick := 0.0
var flying := {}  # {body, left} after a throw.
var layers := Vector2i.ZERO

func start() -> void:
	for o: Array in OUTSIDE:
		if game.world.venues.has(o[1]):
			_put_out(o[0], game.world.venues[o[1]], o[2])
	spot = game.place("lift", Vector3(0, -60, 0), 1.35, func() -> String:
		if held == null and not game.busy and _able() and not hand_free() and (near or shelf.size() > 0):
			return game.city.arms.words()
		if held and held.has_meta("good"):
			return game.city.stock.words(held)
		if held:
			return "%s (%s throws%s)" % ["Put it on top" if _top() else "Put it down", Controls.named("throw"), (", %s puts it in your bag" % Controls.named("bag") if held.has_meta("item") else "")]
		if near == null and shelf.size() > 0 and is_instance_valid(shelf[0]) and not game.busy and _free():
			return "Take %s" % named(shelf[0].get_meta("stock")["id"])
		return "Pick up %s" % name_of(near) if near and not game.busy and _free() else "", func() -> void: await use())
	spot.minor = true

func _put_out(item: String, v: Dictionary, side: float) -> void:
	var out: Vector3 = v["door"] - v["at"]
	out.y = 0.0
	out = out.normalized()
	var at: Vector3 = v["door"] + out.cross(Vector3.UP) * side - out * 0.7
	var model := Service.small(item, 0.55)
	var half := float(model.get_meta("half"))
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3(0, 1.6, 0), at - Vector3(0, 0.6, 0))
	var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or hit["position"].y > 0.5:
		model.free()
		return
	var weight := maxf(0.05, float(game.city.bag.items[item]["weight"]))
	var body := Loose.make(game.world, hit["position"] + Vector3(0, half + 0.03, 0), skin_of(model), weight, 0.06 if item == "pots" else 0.3, half * 2.0)
	body.of = OF.get(item, "wood")
	body.add_child(model)
	body.set_meta("item", item)
	body.set_meta("shop", v["id"])

## The solid shape of a small thing: a tight skin round all that can be seen of it, so that a pot rolls and a box stands.
static func skin_of(model: Node3D) -> Shape3D:
	var points := PackedVector3Array()
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var t := Transform3D.IDENTITY
		var up: Node = m
		while up != model:
			t = (up as Node3D).transform * t
			up = up.get_parent()
		var hull := m.mesh.create_convex_shape(true, false)
		if hull:
			points.append_array(Transform3D(Basis.from_scale(model.scale), Vector3.ZERO) * t * hull.points)
	if points.size() < 4:
		var box := BoxShape3D.new()
		box.size = Vector3.ONE * 0.1
		return box
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	return shape

func name_of(b: RigidBody3D) -> String:
	if b.has_meta("item"):
		return "the " + game.city.bag.name_of(b.get_meta("item")).to_lower()
	if b.has_meta("name"):
		return b.get_meta("name")
	return named(b.get_meta("thing", "thing"))

func named(id: String) -> String:
	return "the " + (String(game.city.bag.name_of(id)) if game.city.bag.items.has(id) else id.replace("_", " ")).to_lower()

## The right hand holds one thing at a time.
func hand_free() -> bool:
	return held == null and game.city.arms.hand == "" and not game.player.carrying

func _free() -> bool:
	return _able() and hand_free()

func _able() -> bool:
	var p: CharacterBody3D = game.player
	return not p.carrying and not p.swimming and p.ride == null and p.seat.is_empty() and p.ladder.is_empty() and not p.down and game.rides.mode == "" and game.fight.foe == null

func use() -> void:
	if held == null and not hand_free() and _able():
		game.hud.show_toast(game.city.arms.words(), 3.0)
		return
	if held and held.has_meta("good"):
		if game.city.books.is_book(held):
			await game.city.books.read_held(held)
		elif game.city.stock.edible(held):
			var b := _release()
			b.freeze = true
			await game.city.stock.eat(b)
		else:
			throw()
	elif held:
		put_down()
	elif near and (near.has_meta("owner") or near.has_meta("arm")) and _free():
		await game.city.belongings.pick_up(near)
	elif near and _free():
		await pick_up(near)
	elif shelf.size() > 0 and is_instance_valid(shelf[0]) and _free():
		var one: RigidBody3D = game.city.stock.wake(shelf[0], shelf[1], true)[0]
		one.freeze = true
		shelf = []
		await pick_up(one)

func pick_up(b: RigidBody3D) -> void:
	var p: CharacterBody3D = game.player
	p.set_frozen(true)
	p.face(b.global_position)
	game.city.arms.put_away()
	var low := b.global_position.y - p.global_position.y < 0.7
	var heavy: bool = low and b.mass > 3.5 and p.anim.has_animation("lift_heavy")
	p.act("lift_heavy" if heavy else ("pick_up" if low else "interact"))
	await game.actions.wait(0.62 if heavy else 0.42)
	held = b
	layers = Vector2i(b.collision_layer, b.collision_mask)
	b.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	b.freeze = true
	b.collision_layer = 0
	b.collision_mask = 0
	game.sound.play("bag", b.global_position, -4.0)
	p.carrying = true
	await game.actions.wait(0.75 if heavy else 0.25)
	p.set_frozen(false)

func _release() -> RigidBody3D:
	var b := held
	held = null
	game.player.carrying = false
	if not is_instance_valid(b):
		return null
	b.collision_layer = layers.x
	b.collision_mask = layers.y
	b.freeze = false
	b.sleeping = false
	b.reset_physics_interpolation()
	return b

## The flat top of whatever stands in front, not higher than the chest: {position, collider}.
func _top() -> Dictionary:
	var p: CharacterBody3D = game.player
	var ahead: Vector3 = p.model.global_basis.z.normalized()
	for far: float in [0.55, 0.8]:
		var at: Vector3 = p.global_position + ahead * (far + held.tall * 0.3)
		var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, p.tall * 0.8, 0), at + Vector3(0, 0.22, 0), 1, [p.get_rid(), held.get_rid()])
		var hit: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty() or hit["normal"].y < 0.95:
			continue
		var room := PhysicsShapeQueryParameters3D.new()  # Something may be in the way above it.
		room.shape = BoxShape3D.new()
		room.shape.size = Vector3.ONE * held.tall * 0.6
		room.transform.origin = hit["position"] + Vector3(0, held.tall * 0.5 + 0.06, 0)
		room.collision_mask = 1
		room.exclude = [p.get_rid(), held.get_rid()]
		if p.get_world_3d().direct_space_state.intersect_shape(room, 1).is_empty():
			return hit
	return {}

func put_down() -> void:
	var top := _top()
	if not top.is_empty():
		_put_on(top)
		return
	var p: CharacterBody3D = game.player
	var ahead: Vector3 = p.model.global_basis.z.normalized()
	p.act("pick_up")
	var b := _release()
	if b:
		var at: Vector3 = p.global_position + ahead * (0.5 + b.tall * 0.3)
		var wall := PhysicsRayQueryParameters3D.create(p.global_position + Vector3(0, 0.6, 0), at + ahead * 0.3 + Vector3(0, 0.6, 0), 0xFFFFFFFF, [p.get_rid(), b.get_rid()])
		if not p.get_world_3d().direct_space_state.intersect_ray(wall).is_empty():
			at = p.global_position + ahead * 0.1 + Vector3(0, 0.5, 0)
			b.add_collision_exception_with(p)
			get_tree().create_timer(1.5, false).timeout.connect(func() -> void:
				if is_instance_valid(b):
					b.remove_collision_exception_with(p))
		b.global_position = at + Vector3(0, b.tall * 0.5 + 0.05, 0)
		b.global_rotation = Vector3(0, p.model.global_rotation.y, 0)
		b.linear_velocity = Vector3.ZERO
		b.angular_velocity = Vector3.ZERO
		game.sound.play("thud", at, -10.0)

## On top of another thing: over its middle and turned as it is, so that it stands.
func _put_on(top: Dictionary) -> void:
	var p: CharacterBody3D = game.player
	p.act("interact")
	var b := _release()
	if b == null:
		return
	var at: Vector3 = top["position"]
	var turn: float = p.model.global_rotation.y
	var under := top["collider"] as RigidBody3D
	if under:
		at.x = under.global_position.x
		at.z = under.global_position.z
		var ahead: Vector3 = under.global_basis.z if absf(under.global_basis.z.y) < 0.5 else under.global_basis.x
		turn = atan2(ahead.x, ahead.z)
	b.global_transform = Transform3D(Basis(Vector3.UP, turn), at + Vector3(0, b.tall * 0.5 + 0.015, 0))
	b.linear_velocity = Vector3.ZERO
	b.angular_velocity = Vector3.ZERO
	b.was = Vector3.ZERO
	b.reset_physics_interpolation()
	game.sound.play("thud", at, -8.0, 1.1)

func throw() -> void:
	var p: CharacterBody3D = game.player
	var ahead: Vector3 = p.model.global_basis.z.normalized()
	p.carrying = false
	var far: bool = held.mass < 3.5 and p.anim.has_animation("throw_far")  # Heavy things are pushed off with both hands.
	p.act("throw_far" if far else "push")
	throwing = far
	var b := held
	await game.actions.wait(0.36 if far else 0.14)  # When the arm is stretched out ahead.
	throwing = false
	if held != b or b == null:
		return
	_release()
	b.add_collision_exception_with(p)
	var fast := clampf(11.0 / sqrt(maxf(b.mass, 0.6)), 3.6, 11.0) * (0.75 if game.actions.is_child(p) else 1.0)
	b.linear_velocity = ahead * fast + Vector3(0, 2.6, 0) + Vector3(p.velocity.x, 0, p.velocity.z) * 0.6
	b.angular_velocity = Vector3(randf_range(-4, 4), randf_range(-3, 3), randf_range(-4, 4))
	game.city.body.spend(0.04 + b.mass * 0.008)
	game.sound.play("cloth", p.global_position)
	flying = {"body": b, "left": 2.5}
	get_tree().create_timer(0.8, false).timeout.connect(func() -> void:
		if is_instance_valid(b):
			b.remove_collision_exception_with(p))

func into_bag() -> void:
	var b := held
	var item: String = b.get_meta("item", b.get_meta("good", ""))
	game.city.bag.add(item)
	held = null
	game.player.carrying = false
	game.world.loose.erase(b)
	b.queue_free()
	game.player._play("idle")
	game.sound.play("bag")
	if b.has_meta("good"):
		game.city.stock.taken(b, "Took %s from a shop")
		return
	var shop: String = b.get_meta("shop")
	GameState.deed("people", "shoplift", "Took %s from in front of a shop" % game.city.bag.name_of(item).to_lower(), -7.0, {"choice": item, "barakah": -5.0, "harmed": "shop_" + shop, "who": ["shop_" + shop]})
	GameState.change_trust("shop_" + shop, -10.0)
	game.hud.comment("It is in your bag. It was standing in front of somebody's shop.", 4.0)
	game.city.theft.report("theft", 0.0)

func _unhandled_input(event: InputEvent) -> void:
	if held == null or game.busy or game.player.frozen or event.is_echo():
		return
	if event.is_action_pressed("strike") or event.is_action_pressed("throw"):
		get_viewport().set_input_as_handled()
		throw()
	elif event.is_action_pressed("bag") and (held.has_meta("item") or held.has_meta("good")):
		get_viewport().set_input_as_handled()
		if held.has_meta("good") and not game.city.stock.fits(held):
			game.hud.show_toast("That does not fit into your bag.")
			return
		into_bag()

func _physics_process(delta: float) -> void:
	if not GameState.explore or spot == null:
		return
	var p: CharacterBody3D = game.player
	if held:
		if not is_instance_valid(held):
			held = null
			p.carrying = false
			return
		if p.down or p.swimming or p.ride != null or not p.seat.is_empty() or not p.ladder.is_empty() or game.rides.mode != "":
			_release()
			return
		_hold(delta)
		spot.global_position = p.global_position
		return
	if not flying.is_empty():
		_fly(delta)
	tick -= delta
	if tick > 0.0:
		return
	tick = 0.12
	near = null
	var best := 1.3
	for b: RigidBody3D in game.world.loose:
		if is_instance_valid(b) and b.mass <= HEAVY and b.linear_velocity.length_squared() < 4.0:
			var from := p.global_position + Vector3(0, 0.4, 0)
			var d := minf(b.global_position.distance_to(from), b.to_global(b.center_of_mass).distance_to(from))  # Long things lie with their middle away from the handle.
			if d < best:
				best = d
				near = b
	shelf = game.city.stock.reachable() if near == null and _able() else []
	spot.global_position = near.global_position if near else (p.global_position if shelf.size() > 0 else Vector3(0, -60, 0))

## Between both hands, in front of the chest.
func _hold(delta: float) -> void:
	var p: CharacterBody3D = game.player
	var sk := Look.skeleton_of(p.model)
	var l := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("hand.L")).origin
	var r := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("hand.R")).origin
	var ahead: Vector3 = p.model.global_basis.z.normalized()
	var deep: float = held.tall * 0.5
	var goal: Vector3 = (l + r) * 0.5 + ahead * (deep * 0.55 + 0.05) + Vector3(0, deep - 0.06, 0)
	if throwing:
		goal = r + (r - sk.global_transform * sk.get_bone_global_pose(sk.find_bone("forearm.R")).origin).normalized() * (0.07 + deep * 0.6)
	held.global_position = held.global_position.lerp(goal, minf(1.0, delta * (40.0 if throwing else 22.0)))
	var turned := Quaternion(Basis(Vector3.UP, p.model.global_rotation.y))
	held.global_basis = Basis(held.global_basis.get_rotation_quaternion().slerp(turned, minf(1.0, delta * 12.0)))

func _fly(delta: float) -> void:
	var b: RigidBody3D = flying["body"]
	flying["left"] = float(flying["left"]) - delta
	if not is_instance_valid(b) or float(flying["left"]) <= 0.0:
		flying = {}
		return
	var fast := b.linear_velocity.length()
	if fast < 2.5:
		return
	for n: Node3D in game.crowd.everyone():
		if not n.visible or n.has_meta("down") or game.actions.is_child(n):
			continue
		var to: Vector3 = n.global_position - b.global_position - b.linear_velocity * delta * 2.0  # A corner may touch first.
		if Vector2(to.x, to.z).length() < 0.42 + b.tall * 0.5 and to.y < 0.1 and to.y > -n.tall:
			flying = {}
			_hits(n, b, fast)
			return

func _hits(n: Node3D, b: RigidBody3D, fast: float) -> void:
	var push := b.linear_velocity
	b.linear_velocity = -push * 0.2 + Vector3(0, 0.8, 0)
	game.city.stock.knocked.call_deferred(b, fast, b.global_position + push.normalized() * b.tall * 0.4, -push.normalized())
	var force := fast * sqrt(b.mass)
	var id: String = game.actions.id_of(n)
	game.sound.play("thud", n.global_position, 2.0)
	n.busy = true
	n.route = []
	if force > 17.0:
		var fall := Tumble.fling(n, push.normalized() * 2.4 + Vector3(0, 1.0, 0), 1.0, func(_h: float) -> void: game.sound.play("thud", n.global_position))
		n.set_meta("down", true)
		fall.up.connect(func() -> void:
			if not n.has_meta("dead") and not n.has_meta("dying"):
				n.remove_meta("down")
				game.fight._resume(n))
	else:
		game.fight._knock(n, push, 0.35, "reel_low")
	game.city.harm.hurt(n, clampf(force * 0.8, 2.0, 24.0), "", 0.12, true, "thrown")
	GameState.change_trust(id, -18.0)
	GameState.deed("people", "threw", "Threw something at %s" % game.actions.name_of(n).get_slice(",", 0), -6.0, {"choice": "threw", "barakah": -2.0, "harmed": id, "who": [id]})
	if n.has_meta("down"):
		game.city.theft.report("assault", 0.2)
		return
	await game.actions.wait(0.7)
	if not is_instance_valid(n) or n.has_meta("down") or n.has_meta("dead") or game.fight.foe:
		return
	if game.actions.female(n) or str(n.model.get_meta("kind")) == "elder" or randf() < 0.5:
		game.hud.show_toast("%s: \"%s\"" % [game.actions.name_of(n).get_slice(",", 0), ["What is wrong with you?", "Did your mother teach you that?", "You could have taken out an eye!"].pick_random()], 3.5)
		game.fight._resume(n)
	else:
		game.fight._engage(n, false, 2)
