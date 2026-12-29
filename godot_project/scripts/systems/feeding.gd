extends Node
## Bread from the bag for the ducks of the pond, bread or cat food for the cats of the park. It is thrown or laid down in pieces, and they come and eat it.

const Kit := preload("res://scripts/world/kit.gd")
const Things := preload("res://scripts/world/things.gd")
const Service := preload("res://scripts/systems/service.gd")
const POND := Vector3(-20, 0, 66)
const EDGE := 9.2  # The rim of the pond, from its middle.
const SHORE := 4.2  # How far from the water one can still throw into it.
const PIECES := 6  # That one bread is torn into for a cat.
const HANDFULS := 3  # Throws in one loaf, with some crusts each.
const FULL := 1.0  # Hours until a cat wants more.
const LONGEST := 45.0  # Seconds. What nobody eats is gone after that, when nobody looks.
const DUCK_LINES := ["The two that were arguing have made peace, for as long as the bread lasts.", "They eat first and decide afterwards whether they trust you.",
	"One of them takes a piece from under the beak of another. Nobody calls the police."]
const CAT_LINES := ["Eaten to the last crumb.", "It eats with its ears turned to the street, as those do who live there.",
	"A second look says: and tomorrow?"]

var game: Node3D
var spot: Area3D
var ducks := []
var cats := []
var crumbs: Array[Node3D] = []
var tick := 0.0
var loaf := 0  # Handfuls left of the bread that is torn open.

func start() -> void:
	# Not `small`: with bread in the bag, giving it comes before watching.
	spot = game.place("feed_ducks", Vector3(0, -60, 0), 1.3, func() -> String: return ("Throw some more (%d left)" % loaf if loaf > 0 else "Throw some bread to the ducks") if _able() else "", feed_ducks, false)
	for c: Area3D in get_tree().get_nodes_in_group("animals"):
		c.prompt_source = func() -> String:
			if wants(c):
				return "Give the cat some " + ("cat food" if _food(c) == "cat_food" else "bread")
			return "Stroke the cat. It looks hungry" if hungry(c) else c.prompt_text

## What there is in the bag for this animal, the best first. Empty: nothing.
func _food(cat: Area3D = null) -> String:
	for id: String in (["cat_food", "bread"] if cat else ["bread"]):
		if game.city.bag.has(id):
			return id
	return ""

## Says what they would like and where it is sold, whenever somebody comes with empty hands.
func hint(cat := false) -> void:
	if _food() == "":
		game.hud.show_toast("It looks at your bag. Cat food or bread would do: the Corner Shop has both." if cat else "They look at your hands. Bread would make you friends: from the bakery or the Corner Shop.", 5.0)

func _able(cat: Area3D = null) -> bool:
	var p: CharacterBody3D = game.player
	return game.city.on and (_food(cat) != "" or (cat == null and loaf > 0)) and p.seat.is_empty() and not p.carrying and not p.swimming and not p.frozen and game.rides.mode == "" and game.city.lift.hand_free()

func _hour() -> float:
	return GameState.day * 24.0 + PrayerClock.hour

func wants(c: Area3D) -> bool:
	return _able(c) and hungry(c)

func hungry(c: Area3D) -> bool:
	return game.city.on and c.fine and not c.scared and _hour() - float(c.get_meta("fed", -99.0)) > FULL

## True when the cat gets bread now. Otherwise it is stroked.
func offer(c: Area3D) -> bool:
	if game.busy or not wants(c):
		return false
	game._guard(feed_cat.bind(c))
	return true

func feed_ducks() -> void:
	var p: CharacterBody3D = game.player
	var way := POND - p.global_position
	way.y = 0.0
	if loaf <= 0:
		if not game.city.bag.take("bread"):
			return
		loaf = HANDFULS
	loaf -= 1
	p.attend(p.global_position + way)
	p.act("throw_far")
	await game.actions.wait(0.36)
	var from := Service.palm(p.model)
	var side := way.normalized().cross(Vector3.UP)
	for i in 2 + randi() % 2:
		var to := p.global_position + way.normalized() * randf_range(2.9, 5.6) + side * randf_range(-1.1, 1.1)
		var in_ := to - POND
		in_.y = 0.0
		_throw(from, POND + in_.limit_length(7.4) + Vector3(0, 0.13, 0), 0.62 + i * 0.05, true)
	if loaf == HANDFULS - 1:
		_kind("Fed the ducks", DUCK_LINES)

const STROKE := 1.05  # Seconds for one way of the hand over the back.

## Down on one's heels beside the cat, and the hand goes over its back from the neck to the tail, wherever that is just now.
## Walking away ends it at once, and so does whatever frightens the cat.
func stroke(c: Area3D) -> void:
	var p: CharacterBody3D = game.player
	var s := 1.0 if c.to_local(p.global_position).x > 0.0 else -1.0
	var side: Vector3 = c.global_basis.x * s
	var hand := ".R" if s > 0.0 else ".L"  # The one nearer to the tail, or the arm goes across its face.
	var spot: Vector3 = c.global_position + side * p.tall * 0.31
	var way: Vector3 = c.global_position - spot
	if p.carrying or not await p.step_to(spot, atan2(way.x, way.z) + 0.22 * s):
		p.attend(c.global_position)
		p.act("pick_up")
		c.stroke(game.hud)
		return
	p.anim.speed_scale = 1.0
	p.anim.play("pick_up", 0.2)  # Its lowest moment is held while the hand is at work.
	var long: float = p.anim.get_animation("pick_up").length
	c.enjoys = true
	c.stroke(game.hud)
	p.alive.grip_of = {}
	var t := -0.45
	while t < STROKE * 3.0 and not p.down and is_instance_valid(c) and c.fine and not c.scared:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if p.anim.current_animation == "pick_up" and p.anim.current_animation_position > long * 0.46:
			p.anim.speed_scale = 0.10 * cos(t * 1.9)
		if t > 0.2 and Input.get_vector("move_left", "move_right", "move_forward", "move_back").length() > 0.1:
			break
		var k := fposmod(maxf(t, 0.0), STROKE) / STROKE
		var on := smoothstep(0.0, 0.72, k)  # Slowly along the back, then in a small arc to the neck again.
		var over := 0.0
		if k > 0.72:
			on = 1.0 - smoothstep(0.72, 1.0, k)
			over = 0.07 * sin(PI * (k - 0.72) / 0.28)
		p.alive.grips = {hand: c.back(on, over)}
		if hand == ".L":  # The recorded one reaches down with the right: that rests on the knee.
			var knee: Transform3D = p.alive.sk.global_transform * p.alive.sk.get_bone_global_pose(p.alive.ix["shin.R"])
			p.alive.grips[".R"] = knee.origin + Vector3(0, 0.07, 0) + p.model.global_basis.z * 0.03
		p.alive.grip = 1.0
	p.alive.grips = {}
	p.alive.grip = 0.0
	if is_instance_valid(c):
		c.enjoys = false
	if not p.down:
		p.anim.speed_scale = 1.0
		await game.actions.wait(long * 0.45)
	p.set_frozen(false)
	if is_instance_valid(c) and hungry(c):
		hint(true)

func feed_cat(c: Area3D) -> void:
	var p: CharacterBody3D = game.player
	var food := _food(c)
	if food == "" or not game.city.bag.take(food):
		return
	p.attend(c.global_position)
	p.act("pick_up")
	await game.actions.wait(0.5)
	if not is_instance_valid(c):
		return
	var from := Service.palm(p.model)
	var way := c.global_position - p.global_position
	way.y = 0.0
	way = way.normalized() if way.length() > 0.05 else p.model.global_basis.z
	for i in PIECES:
		var a := i * TAU / PIECES
		_throw(from, Vector3(p.global_position.x, c.global_position.y + 0.012, p.global_position.z) + way * 0.55 + Vector3(cos(a), 0, sin(a)) * randf_range(0.05, 0.2), 0.22 + i * 0.02, false, food == "cat_food")
	c.set_meta("fed", _hour())
	_kind("Fed a street cat", CAT_LINES)

## Counted once a day, however much bread there is.
func _kind(label: String, lines: Array) -> void:
	game.hud.comment(lines[randi() % lines.size()], 4.5)
	game.actions._reward("feed_animals", null, label, 1.5, 1.0)

func _throw(from: Vector3, to: Vector3, seconds: float, water: bool, brown := false) -> void:
	var n := Things.whole("crumb", Color(0.42, 0.24, 0.13) if brown else Color.WHITE, randf_range(0.8, 1.1) if brown else randf_range(1.3, 2.0))
	Kit.fade_far(n, 35.0, 8.0)
	n.rotation = Vector3(randf(), randf() * TAU, randf()) * (0.4 if water else 0.2)
	n.set_meta("water", water)
	game.world.add_child(n)
	n.global_position = from
	crumbs.append(n)
	var high := 0.7 if water else 0.05
	var t := n.create_tween()
	t.tween_method(func(k: float) -> void: n.global_position = from.lerp(to, k) + Vector3(0, high * 4.0 * k * (1.0 - k), 0), 0.0, 1.0, seconds)
	t.tween_callback(func() -> void:
		n.set_meta("lies", Time.get_ticks_msec())
		if water:
			game.city.water.ring(to, 0.45, 0.4, 1.3))

func _physics_process(delta: float) -> void:
	tick -= delta
	if tick > 0.0 or game.world == null or game.player == null:
		return
	tick = 0.2
	if ducks.is_empty():
		ducks = get_tree().get_nodes_in_group("ducks")
		cats = get_tree().get_nodes_in_group("animals")
	var here: Vector3 = game.player.global_position
	var off := Vector2(here.x - POND.x, here.z - POND.z).length()
	for d: Node3D in ducks:
		d.set_process(off < 75.0)
	if spot:
		spot.global_position = here if off < EDGE + SHORE and off > 7.0 and here.y < 1.0 else Vector3(0, -60, 0)
	if not crumbs.is_empty():
		_serve()

## Everyone who is hungry gets the nearest piece that nobody else is after.
func _serve() -> void:
	var taken := []
	for i in range(crumbs.size() - 1, -1, -1):
		var c := crumbs[i]
		if c.has_meta("eaten"):
			crumbs.remove_at(i)
			c.create_tween().tween_property(c, "scale", Vector3.ONE * 0.01, 0.15)
			get_tree().create_timer(0.2, false).timeout.connect(c.queue_free)
			if c.get_meta("water"):
				game.city.water.ring(c.global_position, 0.6, 0.3, 1.4)
		elif c.has_meta("lies") and Time.get_ticks_msec() - int(c.get_meta("lies")) > LONGEST * 1000.0 and not game.crowd.watched(c.global_position):
			crumbs.remove_at(i)
			c.queue_free()
	for a: Node3D in ducks + cats:
		if is_instance_valid(a.bite):
			taken.append(a.bite)
	for a: Node3D in ducks + cats:
		var wet: bool = a in ducks
		if is_instance_valid(a.bite) or (not wet and (not a.fine or a.scared)):
			continue
		var near := 16.0 if wet else 9.0
		for c in crumbs:
			var far := a.global_position.distance_to(c.global_position)
			if c.has_meta("lies") and not c.has_meta("eaten") and c.get_meta("water") == wet and far < near and not c in taken:
				near = far
				a.bite = c
		if is_instance_valid(a.bite):
			taken.append(a.bite)
			if not wet:
				a.set_meta("fed", _hour())
