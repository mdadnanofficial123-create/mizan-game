extends Node
## Eating and drinking are seen: the thing is in the right hand, it goes to the mouth in three turns, and gets smaller.

const Look := preload("res://scripts/world/character_look.gd")
const Kit := preload("res://scripts/world/kit.gd")
const Postures := preload("res://scripts/world/postures.gd")
const Service := preload("res://scripts/systems/service.gd")
const Goods := preload("res://scripts/world/goods.gd")

const LEVEL := ["lentil_soup", "omelette", "shakshuka", "chicken_rice", "lamb_stew", "fish_rice", "salad", "date_cake"]

var game: Node3D
var level: Node3D  # A bowl or plate that must not spill.
var skip := false
var going := false

func _unhandled_input(event: InputEvent) -> void:
	if going and event.is_action_pressed("interact"):
		skip = true

func _process(_delta: float) -> void:
	if is_instance_valid(level) and level.is_inside_tree():
		var big := level.global_basis.get_scale()
		level.global_basis = Basis(Vector3.UP, game.player.model.global_rotation.y).scaled(big)

func _wait(seconds: float) -> void:
	var left := seconds
	while left > 0.0 and not skip:
		await get_tree().process_frame
		left -= get_process_delta_time()

func is_drink(item: Dictionary) -> bool:
	return float(item.get("water", 0)) > float(item.get("food", 0))

## What is held in the hand: the thing itself, upright when the forearm is level.
func thing(id: String, item: Dictionary) -> Node3D:
	var n := Node3D.new()
	var it := Service.small(id if Goods.has(id) else ("water_bottle" if is_drink(item) else "bread"), 0.24 if is_drink(item) else 0.17)
	it.rotation.x = PI / 2.0
	it.position = Vector3(0.024, 0, 0.02) if is_drink(item) else Vector3(0.03, 0, 0.03)
	n.add_child(it)
	level = it if id in LEVEL else null
	return n

## Plays one meal and returns when the hands are free again.
func have(id: String, item: Dictionary, first := Callable()) -> void:  # `first` is done with the thing in the hand, such as filling a mug.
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
	held.scale = Vector3.ONE * clampf(p.tall / 1.75, 0.8, 1.0)
	var pose := func(what: String, seconds: float) -> void:
		if not p.seat.is_empty() and p.seat.has("high"):
			Postures.take(p.model, Postures.on_seat(what, p.seat["high"], p.tall), seconds)
		elif not p.seat.is_empty():
			Postures.apply(p.model, what, seconds, str(p.seat.get("pose", "bench")))
		else:
			Postures.apply(p.model, what, seconds, "at_ease")
	if first.is_valid():
		await first.call()
	else:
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
