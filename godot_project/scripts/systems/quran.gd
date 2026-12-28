extends Node
## Reading the Qur'an at a folding stand: at home, in the masjid, in the madrasa. It has movements of its own, never those for books
## (user, 28 December 2026): sitting down on the floor as it was recorded, a finger that goes along the lines from the right to the left, a leaf that is
## turned from the left to the right, as in every Arabic book.
## Wudu comes first. The very first time is taught step by step, from the second on it is a scene (world/cutscene.gd). Nothing is recited here: no voice
## made by a computer, and no verse is quoted. Order and wording wait for a person of knowledge.

const Postures := preload("res://scripts/world/postures.gd")
const Recorded := preload("res://scripts/world/recorded.gd")
const Things := preload("res://scripts/world/things.gd")
const Look := preload("res://scripts/world/character_look.gd")
const SIT := 0.50  # From the middle of the stand to where one sits, in metres.
const LIVES := {"clip": "idle", "back": 0.8, "head": 0.4, "firm": true}
const TILT := 0.52  # How the two halves of the copy lean on the stand.
const LINES := 4
## [line, what it means, how long it stays in the scene]
const OPENING := [
	["A'udhu bi-llahi mina-sh-shaytani-r-rajim", "I seek refuge with Allah from Satan, the outcast", 3.0],
	["Bismi-llahi-r-Rahmani-r-Rahim", "In the name of Allah, the Most Gracious, the Most Merciful", 2.8]]
const SHOTS := {
	"sit": [Vector3(1.35, 1.10, 1.45), Vector3(1.15, 0.95, 1.35), Vector3(0, 0.55, 0.18), 46.0],
	"face": [Vector3(0.62, 0.78, 1.28), Vector3(0.50, 0.74, 1.14), Vector3(0, 0.60, 0.16), 40.0],
	"page": [Vector3(0.40, 1.06, -0.06), Vector3(0.33, 0.99, 0.03), Vector3(0, 0.36, 0.46), 42.0],
	"side": [Vector3(1.25, 0.66, 0.42), Vector3(1.12, 0.62, 0.50), Vector3(0, 0.48, 0.26), 42.0]}

var game: Node3D
var spot: Area3D
var stand: Node3D  # The one in reach.
var tick := 0.0

func start() -> void:
	spot = game.place("rehal", Vector3(0, -60, 0), 1.3, func() -> String: return "Read the Qur'an" if stand and _able() else "", func() -> void: await read())

func _able() -> bool:
	var p: CharacterBody3D = game.player
	return p.seat.is_empty() and not p.carrying and game.rides.mode == ""

func _physics_process(delta: float) -> void:
	tick -= delta
	if tick > 0.0 or spot == null or not GameState.explore or game.busy:
		return
	tick = 0.25
	stand = _nearest(1.6)
	spot.global_position = _seat(stand) if stand else Vector3(0, -60, 0)

func _nearest(reach: float) -> Node3D:
	var best: Node3D = null
	for n: Node3D in get_tree().get_nodes_in_group("rehal"):
		var far: float = _seat(n).distance_to(game.player.global_position)
		if far < reach and n.is_visible_in_tree():
			reach = far
			best = n
	return best

## The reader sits at -Z of the stand.
func _seat(n: Node3D) -> Vector3:
	return n.global_transform.orthonormalized() * Vector3(0, 0, -SIT)

func read() -> void:
	if stand == null:
		return
	if not GameState.wudu:
		game.hud.show_toast("Make wudu first, then take the Qur'an.", 4.0)
		return
	var p: CharacterBody3D = game.player
	var at := stand
	var scene: Node = game.scene
	var first: bool = not GameState.steps.get("quran_seen", false)
	GameState.steps["quran_seen"] = true
	p.set_frozen(true)
	p.velocity = Vector3.ZERO
	game.hud.hide_prompt()
	await game.hud.fade_to(1.0, 0.3)
	var old := [p.yaw, p.pitch, p.spring_arm.spring_length]
	game.clothes.cover()
	Look.shoes(p.model, false)
	p.global_position = _seat(at)
	p.model.rotation.y = at.global_rotation.y
	p.reset_physics_interpolation()
	Postures.take(p.model, Postures.pose("stand"), 0.01)
	p.yaw = p.model.rotation.y + 0.9
	p.pitch = -0.30
	p.spring_arm.spring_length = 2.0
	if not first:
		scene.begin(p.model, [])
		scene.shot(scene.both(SHOTS["sit"]), 5.0)
	var leaf := _leaf(at)
	await game.hud.fade_to(0.0, 0.4)
	await _through(at, leaf, first)
	game.hud.hide_lines()
	await game.hud.fade_to(1.0, 0.3)
	scene.end()
	leaf.queue_free()
	Look.shoes(p.model, true)
	Postures.release(p.model)
	p.yaw = old[0]
	p.pitch = old[1]
	p.spring_arm.spring_length = old[2]
	p.set_frozen(false)
	await get_tree().create_timer(0.35).timeout  # Until the body stands again.
	await game.hud.fade_to(0.0, 0.3)
	if game.actions.first_today("quran"):
		GameState.record("Read the Qur'an", 0.0, 3.0)
		GameState.practise("knowledge", 2.0)
		game.city.needs.add("stress", -10.0)
	game.hud.comment("You close it gently and stay a moment longer." if not first else "A page a day is a beginning. The stand is always here.", 5.0)

## Waits; true when the scene was skipped. In the lesson E goes on, and nothing goes on by itself while there is something to read.
func _wait(seconds: float, lesson := false) -> bool:
	if game.scene.on:
		return await game.scene.wait(seconds)
	var left := seconds
	while left > 0.0 or lesson:
		await get_tree().process_frame
		left -= get_process_delta_time()
		if lesson and left < seconds - 0.4 and Input.is_action_just_pressed("interact"):
			break
	return false

func _through(at: Node3D, leaf: Node3D, first: bool) -> void:
	var p: CharacterBody3D = game.player
	var scene: Node = game.scene
	if first:
		game.hud.show_lines("", "Before you read", "You have wudu, and the place is clean. Sit down calmly, facing the qibla if you can.      E to continue")
		await _wait(0.5, true)
	var down := Recorded.way(p.model, "cross_down")
	var long: float = down.length if down else 1.2
	Postures.take(p.model, _pose({}), long, "cross_down" if down else "", LIVES)
	if await _wait(long + 0.3):
		return
	for i in OPENING.size():
		if not first and i == 0:
			scene.shot(scene.both(SHOTS["face"]), 6.5)
		game.hud.show_lines("", OPENING[i][0], OPENING[i][1] + ("      E to continue" if first else ""))
		if await _wait(OPENING[i][2] if not first else 0.6, first):
			return
	if first:
		game.hud.show_lines("", "Read slowly", "Letter by letter, and think about what it says. A little with thought is better than much in haste.      E to continue")
	else:
		game.hud.hide_lines()
		scene.shot([SHOTS["page"], SHOTS["side"]], 11.0)
	if await _page(at, first):
		return
	if not first:
		scene.shot(scene.both(SHOTS["side"]), 9.0)
	if await _turn(at, leaf):
		return
	if await _page(at, false):
		return
	if first:
		game.hud.show_lines("", "When you stop", "Close it gently, keep it in a high, clean place, and take one thing of it with you into the day.      E to continue")
	Postures.take(p.model, _pose({}), 0.8, "", LIVES)
	await _wait(1.6, first)

## Along the lines of the right page, from the right to the left.
func _page(at: Node3D, lesson: bool) -> bool:
	for i in LINES if not lesson else 2:
		var z := 0.085 - i * 0.046
		if await _finger(at, Vector2(-0.150, z), 0.55) or await _finger(at, Vector2(-0.035, z), 1.75):
			return true
	if lesson:
		await _wait(0.2, true)
	return false

func _finger(at: Node3D, to: Vector2, seconds: float) -> bool:
	Postures.take(game.player.model, _pose({"arm_r": _reach(at, _paper(to.x, to.y, 0.020), Vector3(0.10, -0.80, 0.60), 0.85, 0.04)}), seconds, "", LIVES)
	return await _wait(seconds)

## A place on the paper as the stand sees it: x to the left of the reader, z away from the reader.
func _paper(x: float, z: float, over := 0.0) -> Vector3:
	return Vector3(x * cos(TILT), 0.325 + absf(x) * sin(TILT) + over, z)

## An arm whose fingertip is at a point of the stand.
func _reach(at: Node3D, there: Vector3, way: Vector3, curl: float, index: float) -> Dictionary:
	var p: CharacterBody3D = game.player
	var tall: float = p.tall
	var tip: Vector3 = p.model.global_transform.orthonormalized().affine_inverse() * (at.global_transform.orthonormalized() * there)
	return {"from": "", "to": tip / tall - way.normalized() * 0.098, "elbow": Vector3(-0.8, -0.7, -0.3), "hand": way, "palm": Vector3(0.25, -0.85, -0.55), "curl": curl, "index": index, "thumb": 0.3}

func _pose(more: Dictionary) -> Dictionary:
	var q: Dictionary = Postures.pose("q_sit").duplicate(true)
	for k: String in more:
		q[k] = more[k]
	return q

## One leaf of paper by itself, for the turning. It lies on the left half until then.
func _leaf(at: Node3D) -> Node3D:
	var n := Node3D.new()
	at.add_child(n)
	n.position = Vector3(0, 0.330, 0)
	var book := Things.build("book_open")
	var one := book.get_node("leaf") as Node3D
	book.remove_child(one)
	book.queue_free()
	n.add_child(one)
	one.position = Vector3.ZERO
	one.scale = Vector3(1.28, 1.0, 1.22)
	n.rotation.z = TILT
	n.visible = false
	return n

## The hand takes the leaf at its outer edge on the left and lays it over to the right.
func _turn(at: Node3D, leaf: Node3D) -> bool:
	var model: Node3D = game.player.model
	Postures.take(model, _pose({"arm_r": _reach(at, _paper(0.150, 0.02, 0.030), Vector3(0.45, -0.60, 0.65), 0.45, 0.3)}), 0.8, "", LIVES)
	if await _wait(0.9):
		return true
	leaf.visible = true
	game.sound.play("page", null, -12.0)
	var t := leaf.create_tween()
	t.tween_property(leaf, "rotation:z", PI - TILT, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	Postures.take(model, _pose({"arm_r": _reach(at, Vector3(0.0, 0.50, 0.02), Vector3(0.20, -0.35, 0.9), 0.45, 0.3)}), 0.55, "", LIVES)
	if await _wait(0.55):
		return true
	Postures.take(model, _pose({"arm_r": _reach(at, _paper(-0.150, 0.02, 0.035), Vector3(0.0, -0.65, 0.75), 0.40, 0.2)}), 0.55, "", LIVES)
	return await _wait(0.7)

## For the pictures: reading as the second time, wherever a stand is.
func test(what: String) -> void:
	if what == "library":
		game._guard(game.city.books.library)
		return
	GameState.wudu = true
	var all := get_tree().get_nodes_in_group("rehal")
	stand = all[0]
	game.player.global_position = _seat(stand) + Vector3(0, 0.05, 0)
	await get_tree().create_timer(1.0).timeout
	stand = all[0]
	game._guard(read)
