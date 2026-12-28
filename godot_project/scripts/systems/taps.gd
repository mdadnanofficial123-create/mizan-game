extends Node
## Water that one can use: the sink and the basin at home, the stall with free water, the taps of the masjid and the rim of every fountain. The hands go into the
## water where it really runs, with its sound and drops. The body and the work of the hands are those of somebody recorded while washing.

const Postures := preload("res://scripts/world/postures.gd")
const Masjid := preload("res://scripts/world/masjid.gd")
const Wudu := preload("res://scripts/wudu.gd")
const Look := preload("res://scripts/world/character_look.gd")
const RUB := {"clip": "wash", "hips": 0.6, "back": 0.8, "head": 0.6, "rub": 1.0}
const STILL := {"clip": "wash", "hips": 0.6, "back": 0.7, "head": 0.5, "rub": 0.4}
## Where the water comes out, how far it falls, where one stands. Told from the model of each: tools/blender/indoor.py.
const SPOTS := {
	"sink": {"from": Vector3(-16.07, 1.16, -19.516), "drop": 0.33, "stand": Vector3(-16.07, 0.03, -18.68), "yaw": PI, "hands": 0.98},
	# "Free clean water", the middle one of its three taps: Shops.water_station.
	"fountain": {"from": Vector3(23.0, 1.155, 8.54), "drop": 0.48, "stand": Vector3(23.0, 0.03, 7.95), "yaw": 0.0, "hands": 1.0, "beside": 0.6},
	"basin": {"from": Vector3(-8.9, 1.015, -19.649), "drop": 0.23, "stand": Vector3(-8.9, 0.03, -19.05), "yaw": PI, "hands": 0.925}}

var game: Node3D
var spot: Area3D
var tick := 0.0
var pool := []  # The fountain in reach.
var skip := false

func start() -> void:
	spot = game.place("fountain_rim", Vector3(0, -60, 0), 1.0, func() -> String: return "Wash your hands" if not pool.is_empty() and _able() else "", func() -> void: await use("pool"))

func _able() -> bool:
	var p: CharacterBody3D = game.player
	return p.seat.is_empty() and not p.carrying and game.rides.mode == "" and not p.swimming

func _physics_process(delta: float) -> void:
	tick -= delta
	if tick > 0.0 or spot == null or not GameState.explore:
		return
	tick = 0.25
	pool = []
	var here: Vector3 = game.player.global_position
	for q: Array in game.world.pools:
		var far := Vector2(here.x - q[0].x, here.z - q[0].z).length()
		if far < float(q[1]) + 1.1 and far > float(q[1]) - 0.1 and absf(here.y - q[0].y) < 0.8:
			pool = q
	spot.global_position = _rim(0.1) if not pool.is_empty() else Vector3(0, -60, 0)

## The point at the rim that is nearest to the player, so far outside of it.
func _rim(out: float) -> Vector3:
	var way: Vector3 = game.player.global_position - pool[0]
	way.y = 0.0
	return pool[0] + way.normalized() * (float(pool[1]) + out) + Vector3(0, 0.03, 0)

func use(what: String) -> void:
	var s: Dictionary
	if what == "pool":
		if pool.is_empty():
			return
		var stand := _rim(0.12)
		var to: Vector3 = pool[0] - stand
		s = {"stand": stand, "yaw": atan2(to.x, to.z), "hands": 0.37, "ahead": 0.60}
	elif SPOTS.has(what):
		s = SPOTS[what].duplicate()
		if s.has("beside"):  # The tap that is nearest.
			var by: float = s["beside"]
			var x := clampf(roundf((game.player.global_position.x - s["from"].x) / by), -1.0, 1.0) * by
			s["from"].x += x
			s["stand"].x += x
	else:
		s = _outdoor()
		if s.is_empty():
			return
	if what == "sink":
		await _drink(s)
	elif what == "fountain":
		await _sip(s)
	else:
		await _wash(s)

## The nearest of the taps for wudu, used standing. Empty when none is near.
func _outdoor() -> Dictionary:
	var best := {}
	var near: float = game.player.STEPS
	for t: Dictionary in game.world.taps:
		var far: float = t["seat"].distance_to(game.player.global_position)
		if far < near:
			near = far
			best = t
	if best.is_empty():
		return {}
	var pipe: Vector3 = (best["stream"] as Node3D).global_position
	var way := Vector3(sin(best["yaw"]), 0, cos(best["yaw"]))
	var stand := pipe - way * 0.60
	stand.y = best["seat"].y
	return {"from": pipe, "tap": best["stream"], "stand": stand, "yaw": best["yaw"], "hands": pipe.y - stand.y - 0.14}

## Steps up to the water and faces it. How far ahead the water is then, or -1 when one cannot get there.
func _step_up(s: Dictionary) -> float:
	var p: CharacterBody3D = game.player
	skip = false
	if not await p.step_to(s["stand"], s["yaw"]):
		if not p.down:
			game.hud.show_toast("Something is in the way.", 2.0)
		return -1.0
	return s["ahead"] if s.has("ahead") else Vector2(s["from"].x - p.global_position.x, s["from"].z - p.global_position.z).length()

func _run(s: Dictionary) -> Node3D:
	game.sound.water(true)
	if not s.has("from"):
		return null
	var n: Node3D = s["tap"] if s.has("tap") else Masjid.stream(game, s["from"], s["drop"])
	if not s.has("tap"):
		n.scale = Vector3(0.75, 1.0, 0.75)  # A house tap runs thinner than those for wudu.
	n.who = game.player.model
	n.visible = true
	return n

func _shut(s: Dictionary, n: Node3D) -> void:
	game.sound.water(false)
	if n:
		n.visible = false
		if not s.has("tap"):
			n.queue_free()

func _pose(id: String, s: Dictionary, ahead: float, seconds: float, lives: Dictionary) -> void:
	var p: CharacterBody3D = game.player
	Postures.take(p.model, Postures.at_water(id, s["hands"], ahead, p.tall), seconds, "", lives)

func _wait(seconds: float) -> void:
	var left := seconds
	while left > 0.0 and not skip:
		await get_tree().process_frame
		left -= get_process_delta_time()
		skip = skip or left < seconds - 0.4 and Input.get_vector("move_left", "move_right", "move_forward", "move_back").length() > 0.3

func _wet(bone: String) -> CPUParticles3D:
	var p: CharacterBody3D = game.player
	var drops := Wudu._drops(p.model)
	var sk := Look.skeleton_of(p.model)
	drops.position = p.model.to_local(sk.global_transform * sk.get_bone_global_pose(sk.find_bone(bone)).origin) + Vector3(0, -0.02, 0.05)
	drops.emitting = true
	return drops

func _leave() -> void:
	Postures.release(game.player.model)
	game.player.set_frozen(false)

func _wash(s: Dictionary) -> void:
	var ahead := await _step_up(s)
	if ahead < 0.0:
		return
	var n := _run(s)
	_pose("w_hands", s, ahead, 0.55, RUB)
	await _wait(0.6)
	var drops := _wet("hand.R")
	await _wait(2.4)
	_shut(s, n)
	await _wait(0.35)
	drops.emitting = false
	if game.city.on:
		game.city.harm.wash()
	_leave()
	get_tree().create_timer(1.0).timeout.connect(drops.queue_free)

## Three times from the hollow of the right hand.
func _sip(s: Dictionary) -> void:
	var ahead := await _step_up(s)
	if ahead < 0.0:
		return
	var n := _run(s)
	for i in 3:
		_pose("w_cup", s, ahead, 0.5, STILL)
		await _wait(0.75)
		_pose("w_mouth", s, ahead, 0.5, STILL)
		await _wait(0.5)
		if skip:
			break
		game.sound.play("swallow", null, -2.0)
		await _wait(0.6)
	_shut(s, n)
	_leave()

## A mug is held under the tap, then drunk.
func _drink(s: Dictionary) -> void:
	var ahead := await _step_up(s)
	if ahead < 0.0:
		return
	await game.city.meals.have("mug", {"water": 1.0, "food": 0.0}, func() -> void:
		var n := _run(s)
		_pose("w_fill", s, ahead, 0.5, {"clip": "idle", "hips": 0.6, "back": 0.7, "head": 0.5})
		await _wait(0.45)
		n.scale.y = 0.5  # From here on it ends in the mug.
		await _wait(1.7)
		_shut(s, n))
	_leave()
