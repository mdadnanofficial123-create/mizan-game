extends Node
## What people carry is a thing of its own. Whoever is struck, run over or falls lets go of an open umbrella or a walking stick: it
## leaves the hand with the speed of the body, falls, rolls and is caught by the wind, and lies there to be picked up. Whoever gets
## up beside it takes it back. On the next day everybody has theirs again.

const Names := preload("res://scripts/names.gd")
const Loose := preload("res://scripts/world/loose.gd")
const Things := preload("res://scripts/world/things.gd")
const Look := preload("res://scripts/world/character_look.gd")
const Walker := preload("res://scripts/world/walker.gd")
const Tumble := preload("res://scripts/world/tumble.gd")
const ARM := 2.4  # How far away something may lie so that its owner takes it back.

static var _gores: Array[ConvexPolygonShape3D] = []

var game: Node3D
var fallen: Array = []  # [body, owner, "stick" or "umbrella", since when]
var had := {}  # Who was on the ground when last looked at.
var time := 0.0
var day := -1
var turn := 0
var looked := 0.0

func _physics_process(delta: float) -> void:
	if not GameState.explore:
		return
	time += delta
	turn = (turn + 1) % 4
	var people: Array = game.crowd.strangers
	for i in range(turn, people.size(), 4):  # Everybody is asked 15 times a second.
		var n: Variant = people[i]
		if not is_instance_valid(n) or n.has_meta("dead"):
			continue
		var hit: bool = n.has_meta("down") or game.fight.foe == n
		if hit and not had.has(n):
			had[n] = true
			let_go(n)
		elif not hit and had.has(n):
			had.erase(n)
			_take_back(n)
	if day != GameState.day:
		_new_day()
	if time - looked > 1.0:  # Whoever stands beside what is theirs picks it up, also when it only came to rest there later.
		looked = time
		for f: Array in fallen.duplicate():
			var n: Variant = f[1]
			if n != null and is_instance_valid(n) and time - float(f[3]) > 2.0 and not n.has_meta("down") and not n.has_meta("dead") and game.fight.foe != n and n.is_visible_in_tree():
				_take_back(n)

## Everything that this person holds falls. Returns the bodies.
func let_go(n: Node3D) -> Array:
	var out := []
	if not n.is_visible_in_tree():
		return out
	if n.brolly and not n.has_meta("no_brolly") and (n.brolly.visible or Time.get_ticks_msec() - n.closed < 400):
		out.append(_drop(n, "umbrella", n.brolly.global_transform, n.brolly.get_meta("own")))
		n.brolly.visible = false
		n.set_meta("no_brolly", true)
	var stick := Look.skeleton_of(n.model).get_node_or_null("Stick") as MeshInstance3D
	if stick and stick.visible and not n.get_meta("no_stick", false):
		var sk := Look.skeleton_of(n.model)
		var hand := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("hand.L")).origin
		# The thing points up from the hand, and a stick that one leans on points down.
		var turn: Basis = n.global_basis.orthonormalized() * Basis(Vector3.RIGHT, PI)
		out.append(_drop(n, "stick", Transform3D(turn, hand + Vector3(0, 0.02, 0)), Color.WHITE))
		stick.visible = false
		n.set_meta("no_stick", true)
	return out

func _drop(n: Node3D, what: String, at: Transform3D, own: Color) -> RigidBody3D:
	var b := umbrella(game.world, at, own) if what == "umbrella" else stick_(game.world, at)
	b.set_meta("item", what)
	b.set_meta("owner", game.actions.id_of(n))
	b.add_collision_exception_with(n.body)
	b.linear_velocity = Vector3(randf_range(-0.5, 0.5), 0.8, randf_range(-0.5, 0.5))
	b.angular_velocity = Vector3(randf_range(-2, 2), randf_range(-1, 1), randf_range(-2, 2))
	fallen.append([b, n, what, time])
	_with_the_body(b, n)
	_few()
	return b

## Not more than this lie about. The one farthest away goes first, where nobody sees it.
func _few() -> void:
	fallen = fallen.filter(func(f: Array) -> bool: return is_instance_valid(f[0]))
	while fallen.size() > 14:
		var at: Vector3 = game.player.global_position
		var last: Array = fallen[0]
		for f: Array in fallen:
			if (f[0] as Node3D).global_position.distance_to(at) > (last[0] as Node3D).global_position.distance_to(at):
				last = f
		fallen.erase(last)
		_remove(last)

## Out of the player's hand into the air: the very thing, not a copy.
func thrown(what: String, at: Transform3D) -> RigidBody3D:
	var b: RigidBody3D
	if what == "stick":
		b = stick_(game.world, at)
	else:
		b = Loose.thing(game.world, what, at.origin, Things.hull(what), 0.6, 0.3, Color("2f4a5f") if what == "umbrella" else Color.WHITE)
		_put(b, at)
		b.set_meta("slim", 0.12)
		b.angular_damp = 1.6  # A crook, a rim or a blade does not roll on for ever.
	b.set_meta("item", what)
	b.set_meta("arm", true)
	fallen.append([b, null, what, time])
	_few()
	return b

## A moment later the body moves by itself, and what was in the hand has got the same push.
func _with_the_body(b: RigidBody3D, n: Node3D) -> void:
	for i in 3:
		await get_tree().physics_frame
	if not is_instance_valid(b) or not is_instance_valid(n):
		return
	var fall: Node = Tumble.of(n)
	if fall and fall.loose:
		b.linear_velocity += (fall.loose.bodies["chest"] as RigidBody3D).linear_velocity * 0.8
	await get_tree().create_timer(1.0, false).timeout
	if is_instance_valid(b) and is_instance_valid(n):
		b.remove_collision_exception_with(n.body)

static func stick_(w: Node3D, at: Transform3D) -> RigidBody3D:
	var b := Loose.thing(w, "stick", at.origin, Things.hull("stick"), 0.9, 0.3)
	_put(b, at)
	b.angular_damp = 0.4
	b.set_meta("slim", 0.1)  # So broad for the wind: a rod that lies on the ground gives it little to hold.
	return b

## Open, it is hollow and full of air: each of its eight fields is solid by itself, and so is the shaft with its crook.
static func umbrella(w: Node3D, at: Transform3D, own: Color) -> RigidBody3D:
	var parts := Things.parts("umbrella_open")
	if _gores.is_empty():
		var all: Array[PackedVector3Array] = []
		for i in 8:
			all.append(PackedVector3Array())
		for p: Vector3 in (parts["cover"] as Mesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			var a := fposmod(atan2(p.z, p.x), TAU) / TAU * 8.0
			for i in 8:
				if absf(wrapf(a - i - 0.5, -4.0, 4.0)) < 0.501:
					all[i].append(p)
		for points in all:
			var s := ConvexPolygonShape3D.new()
			s.points = points
			_gores.append(s)
		for part: String in ["shaft", "handle"]:
			_gores.append((parts[part] as Mesh).create_convex_shape(true, false))
	var size := at.basis.get_scale().x
	var b := Loose.thing(w, "umbrella_open", at.origin, Things.hull("umbrella_open"), 0.98, 0.6, own, size)
	b.set_meta("spread", true)
	var first := b.get_child(0) as CollisionShape3D
	for i in _gores.size():
		var cs := first if i == 0 else CollisionShape3D.new()
		var s := ConvexPolygonShape3D.new()
		var points := _gores[i].points
		for k in points.size():
			points[k] *= size
		s.points = points
		cs.shape = s
		if i > 0:
			b.add_child(cs)
	_put(b, Transform3D(at.basis.orthonormalized(), at.origin))
	b.linear_damp = 1.1  # The cloth holds it back in the air.
	b.angular_damp = 1.3
	return b

static func _put(b: RigidBody3D, at: Transform3D) -> void:
	b.global_transform = at
	b.start = at
	b.reset_physics_interpolation()

func _entry(b: RigidBody3D) -> Array:
	for f: Array in fallen:
		if is_instance_valid(f[0]) and f[0] == b:
			return f
	return []

## The player picks it up: an umbrella is folded, a stick is taken into the hand or the bag.
func pick_up(b: RigidBody3D) -> void:
	var f := _entry(b)
	var what: String = b.get_meta("item")
	var p: CharacterBody3D = game.player
	p.set_frozen(true)
	p.face(b.global_position)
	p.act("pick_up")
	await game.actions.wait(0.5)
	p.set_frozen(false)
	if f.is_empty() or not is_instance_valid(b):
		return
	fallen.erase(f)
	_remove(f)
	game.city.bag.add(what)
	var spread: bool = b.has_meta("spread")
	game.city.arms.take_up(what)  # Into the hand, where one can see it. From there it is thrown or goes into the bag.
	if spread and game.city.arms.hand == what:  # It stays as it lay: open.
		game.city.arms.chosen[what] = true
		game.hud.comment("The umbrella in your hand. " + game.city.arms.keys(), 4.0)
	if not b.has_meta("owner"):  # One's own, thrown before.
		return
	var n: Variant = f[1]
	var who: String = Names.mid(n) if is_instance_valid(n) else "somebody"
	GameState.deed("people", "theft", "Kept the %s that %s dropped" % [game.city.bag.name_of(what).to_lower(), who], -3.0, {"choice": what, "barakah": -2.0, "harmed": b.get_meta("owner"), "who": [b.get_meta("owner")]})
	game.hud.comment("The %s was in %s's hand. %s" % [game.city.bag.name_of(what).to_lower(), who, game.city.arms.keys()], 4.5)

func _take_back(n: Node3D) -> void:
	for f: Array in fallen.duplicate():
		if is_instance_valid(f[0]) and is_same(f[1], n) and (f[0] as Node3D).global_position.distance_to(n.global_position) < ARM and f[0] != game.city.lift.held:
			fallen.erase(f)
			_remove(f)
			_give(n, f[2])

func _give(n: Node3D, what: String) -> void:
	if what == "stick":
		n.remove_meta("no_stick")
		Look.show_stick(n.model, true)
	else:
		n.remove_meta("no_brolly")

func _remove(f: Array) -> void:
	if is_instance_valid(f[0]):
		game.world.loose.erase(f[0])
		(f[0] as Node).queue_free()

func _new_day() -> void:
	if day >= 0:
		for f: Array in fallen:
			_remove(f)
		fallen.clear()
		for n: Variant in game.crowd.strangers:
			if is_instance_valid(n) and not n.has_meta("down"):
				_give(n, "umbrella")
				if n.get_meta("no_stick", false):
					_give(n, "stick")
	day = GameState.day
