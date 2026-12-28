extends Node
## Books that can be read: from every bookcase, on a seat beside one, from the hand and from the bag. The reading itself is phone.read().
## The Qur'an is not among them: it gets an animation of its own. (User, 28 December 2026.)

const Controls := preload("res://scripts/controls.gd")
const Postures := preload("res://scripts/world/postures.gd")
const KINDS := ["book", "novel", "thick_book", "notebook"]
const REACH := 1.25  # From the front of a bookcase.
const NEAR_SEAT := 7.0  # So far one has gone for a book before sitting down.
const LINES := [
	"A traveller loses his camel, finds a friend, and keeps the friend.", "How to mend a clock, in eleven steps. Step nine is patience.",
	"A map of a town that has moved twice since.", "Forty ways to cook lentils. The writer likes thirty of them.",
	"The stars have names, and most of the names are Arabic.", "A page about bees. They never hold a meeting, and everything gets done.",
	"Somebody has written in the margin: \"I did not understand this either.\"", "A lighthouse keeper counts ships, and later only the ones that wave."]

var game: Node3D
var spot: Area3D
var case_: Node3D  # The bookcase in reach.
var tick := 0.0
var told := false

func start() -> void:
	spot = game.place("bookcase", Vector3(0, -60, 0), REACH, func() -> String: return "Take a book and read" if case_ and _able() else "", func() -> void: await read())
	for id: String in KINDS:
		if game.city.bag.items.has(id):
			game.city.uses[id] = ["Read it", read]

func _able() -> bool:
	var p: CharacterBody3D = game.player
	return p.seat.is_empty() and not p.carrying and game.city.lift.hand_free() and game.rides.mode == ""

func is_book(b: Node) -> bool:
	return b.has_meta("good") and b.get_meta("whole", true) and str(b.get_meta("good")) in KINDS

## A page or two. The first book of a day teaches something.
func read() -> void:
	if not await game.city.phone.read():
		return
	game.hud.comment(LINES[randi() % LINES.size()], 4.5)
	if game.actions.first_today("book"):
		GameState.practise("knowledge", 1.0)
		game.city.needs.add("stress", -5.0)

## An hour in the city library is a scene of its own: at a table between the shelves, with a page that is turned.
const SHOTS := [
	[Vector3(1.35, 1.45, 1.75), Vector3(1.10, 1.35, 1.60), Vector3(0, 0.95, 0.15), 44.0],
	[Vector3(-0.46, 1.72, -0.30), Vector3(-0.38, 1.64, -0.20), Vector3(0, 0.95, 0.42), 46.0],
	[Vector3(-1.00, 1.34, 0.95), Vector3(-0.85, 1.34, 0.86), Vector3(0, 1.02, 0.18), 42.0]]

func library() -> void:
	var p: CharacterBody3D = game.player
	var best := {}
	var near := 20.0
	for s: Dictionary in game.world.seats:
		var far: float = (s["pos"] as Vector3).distance_to(game.world.places["library"]["pos"])
		if is_equal_approx(float(s.get("high", 0.0)), 0.46) and far < near:
			near = far
			best = s
	if best.is_empty():
		await game.city.phone.read()
		return
	var scene: Node = game.scene
	p.set_frozen(true)
	await game.hud.fade_to(1.0, 0.35)
	var old := [p.global_position, p.model.rotation.y]
	p.seat = best
	p.velocity = Vector3.ZERO
	p.global_position = best["pos"] + Vector3(0, Postures.seated("bench", best["high"], p.tall)[1], 0)
	p.model.rotation.y = best["yaw"]
	p.reset_physics_interpolation()
	Postures.take(p.model, Postures.seated("bench", best["high"], p.tall)[0], 0.01)
	scene.begin(p.model, [])
	scene.shot(scene.both(SHOTS[0]), 6.0)
	var cut := func(i: int) -> void:
		if scene.on and not scene.skipped:
			scene.shot(scene.both(SHOTS[i]), 6.0)
	get_tree().create_timer(4.6).timeout.connect(cut.bind(1))
	get_tree().create_timer(9.0).timeout.connect(cut.bind(2))
	get_tree().create_timer(0.5).timeout.connect(func() -> void: game.hud.fade_to(0.0, 0.5))
	await game.city.phone.read(13.0)
	await game.hud.fade_to(1.0, 0.35)
	scene.end()
	p.seat = {}
	Postures.release(p.model)
	p.global_position = old[0]
	p.model.rotation.y = old[1]
	p.reset_physics_interpolation()
	p.set_frozen(false)
	await get_tree().create_timer(0.35).timeout  # Until the body stands again.
	await game.hud.fade_to(0.0, 0.35)

## The book that is carried is the one that is read, and is in the hands again afterwards.
func read_held(b: RigidBody3D) -> void:
	var p: CharacterBody3D = game.player
	b.visible = false
	p.carrying = false
	await read()
	if is_instance_valid(b):
		b.visible = true
		p.carrying = game.city.lift.held == b

## The way to the front of the nearest bookcase, on the same floor.
func _nearest(reach: float) -> Node3D:
	var here: Vector3 = game.player.global_position
	var best: Node3D = null
	for n: Node3D in get_tree().get_nodes_in_group("bookcase"):
		if here.distance_squared_to(n.global_position) > 144.0 or not n.is_visible_in_tree():
			continue
		var at := front(n, here)
		var far := Vector2(at.x - here.x, at.z - here.z).length()
		if far < reach and absf(n.global_position.y - here.y) < 1.0:
			reach = far
			best = n
	return best

func front(n: Node3D, here: Vector3) -> Vector3:
	var s: Vector3 = n.get_meta("books")
	var own := n.global_transform.orthonormalized()
	var q := own.affine_inverse() * here
	return own * Vector3(clampf(q.x, -s.x / 2.0, s.x / 2.0), 0.0, s.z / 2.0)

func seated_book() -> bool:
	var p: CharacterBody3D = game.player
	return not p.seat.is_empty() and (_nearest(NEAR_SEAT) != null or KINDS.any(func(id: String) -> bool: return game.city.bag.has(id)))

func _physics_process(delta: float) -> void:
	tick -= delta
	if tick > 0.0 or spot == null or not GameState.explore:
		return
	tick = 0.2
	var p: CharacterBody3D = game.player
	case_ = _nearest(REACH) if p.seat.is_empty() and p.indoors else null
	spot.global_position = front(case_, p.global_position) if case_ else Vector3(0, -60, 0)
	if p.seat.is_empty():
		told = false
	elif not told and not game.busy and seated_book():
		told = true
		game.hud.comment("%s reads a book" % Controls.named("handle"), 3.0)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("handle") and not event.is_echo() and not game.busy and not game.player.frozen and seated_book():
		get_viewport().set_input_as_handled()
		game._guard(read)
