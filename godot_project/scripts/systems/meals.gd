extends Node
## Eating and drinking are seen: the thing is in the right hand, it goes to the mouth in three turns, and gets smaller.

const Look := preload("res://scripts/world/character_look.gd")
const Kit := preload("res://scripts/world/kit.gd")
const Postures := preload("res://scripts/world/postures.gd")
const BAR := {"dates": "6b3a22", "bread": "c99a5b", "apple": "b5402f", "banana": "e6c33a", "orange": "e08a2e", "rice": "efe6cf", "cheese": "f0d58a"}

var game: Node3D
var skip := false
var going := false

func _unhandled_input(event: InputEvent) -> void:
	if going and event.is_action_pressed("interact"):
		skip = true

func _wait(seconds: float) -> void:
	var left := seconds
	while left > 0.0 and not skip:
		await get_tree().process_frame
		left -= get_process_delta_time()

func is_drink(item: Dictionary) -> bool:
	return float(item.get("water", 0)) > float(item.get("food", 0))

## What is held in the hand: a glass, a bottle, a bowl or something to bite.
func thing(id: String, item: Dictionary) -> Node3D:
	var n := Node3D.new()
	if is_drink(item):
		var hot: bool = id in ["tea", "coffee"] or str(item.get("name", "")).to_lower().contains("tea")
		if hot:
			Kit.put(n, Kit.lathe([Vector2(0, 0), Vector2(0.026, 0), Vector2(0.034, 0.075), Vector2(0.030, 0.075), Vector2(0.022, 0.01), Vector2(0, 0.01)], 12), Kit.mat(Color("e9e2cf"), 0.3))
			Kit.put(n, Kit.lathe([Vector2(0, 0.055), Vector2(0.027, 0.055)], 12), Kit.mat(Color("8a4a1e"), 0.2))
		else:
			Kit.put(n, Kit.lathe([Vector2(0, -0.05), Vector2(0.032, -0.05), Vector2(0.034, 0.09), Vector2(0.014, 0.13), Vector2(0.014, 0.15), Vector2(0, 0.15)], 12), Kit.mat(Color("a9d6e8"), 0.1))
			Kit.put(n, Kit.lathe([Vector2(0, 0.15), Vector2(0.017, 0.15), Vector2(0.017, 0.17), Vector2(0, 0.17)], 10), Kit.mat(Color("2f6fa0"), 0.5))
	else:
		var tone := Color(BAR.get(id, "c08a4e"))
		Kit.blob(n, Vector3(0.02, 0.0, 0.045), Vector3(0.05, 0.042, 0.075), Kit.mat(tone, 0.7), 10, 0.08)
	return n

## Plays one meal and returns when the hands are free again.
func have(id: String, item: Dictionary) -> void:
	var p: CharacterBody3D = game.player
	if p.swimming or p.ride or game.rides.mode == "drive" or p.down or not p.ladder.is_empty():
		return
	var froze: bool = p.frozen
	p.set_frozen(true)
	going = true
	skip = false
	var drink := is_drink(item)
	var sk := Look.skeleton_of(p.model)
	var hand := sk.get_bone_global_rest(sk.find_bone("hand.R"))
	var tip := sk.get_bone_global_rest(sk.find_bone("fingers1.R")).origin
	var hold := Look.attach(p.model, "hand.R", hand.origin.lerp(tip, 0.85) + Vector3(0.034, 0, 0.02))
	var held := thing(id, item)
	hold.add_child(held)
	if drink:
		held.rotation.x = PI / 2  # Upright when the forearm is level, with the thumb on top.
		held.position = Vector3(0.012, 0, 0.01)
	held.scale = Vector3.ONE * clampf(p.tall / 1.75, 0.8, 1.0)
	var pose := func(what: String, seconds: float) -> void:
		if not p.seat.is_empty() and p.seat.has("high"):
			Postures.take(p.model, Postures.on_seat(what, p.seat["high"], p.tall), seconds)
		elif not p.seat.is_empty():
			Postures.apply(p.model, what, seconds, str(p.seat.get("pose", "bench")))
		else:
			Postures.apply(p.model, what, seconds, "at_ease")
	game.sound.play("bag", null, -4.0)
	pose.call("drink_hold" if drink else "eat_hold", 0.5)
	await _wait(0.6)
	for turn in 3:
		pose.call("drink_up" if drink else "eat_bite", 0.45)
		await _wait(0.5)
		if drink:
			game.sound.play("swallow", null, -2.0)
			await _wait(0.75)
		else:
			held.scale *= 0.8
			await _wait(0.12)
		pose.call("drink_hold" if drink else "eat_hold", 0.42)
		if not drink:
			Look.talk(p.model, true)
		await _wait(0.95 if not drink else 0.5)
		Look.talk(p.model, false)
		if skip:
			break
	hold.queue_free()
	if p.seat.is_empty():
		Postures.release(p.model)
	elif p.seat.has("high"):
		Postures.take(p.model, Postures.seated(p.seat.get("pose", "bench"), p.seat["high"], p.tall)[0], 0.4)
	else:
		Postures.apply(p.model, str(p.seat.get("pose", "bench")), 0.4)
	going = false
	if not froze:
		p.set_frozen(false)
