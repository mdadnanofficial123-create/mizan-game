extends Node
## What happens at a counter: the keeper takes the thing from the shelf and holds it out, you pay, and it goes into
## your bag. Runs beside the list of the shop, so buying quickly is never slowed down.

const Look := preload("res://scripts/world/character_look.gd")
const Goods := preload("res://scripts/world/goods.gd")
const Postures := preload("res://scripts/world/postures.gd")
const Kit := preload("res://scripts/world/kit.gd")

var game: Node3D
var line := []  # Things still to be handed over: [item, from the player].
var going := false

## Whoever serves here: the closest grown-up at a post.
func keeper() -> Node3D:
	var best: Node3D = null
	var near := 5.0
	for n: Node3D in game.crowd.strangers:
		if not n.visible or not n.has_meta("post") or n.has_meta("down") or str(n.model.get_meta("kind")) == "child":
			continue
		var d: float = n.global_position.distance_to(game.player.global_position)
		if d < near and absf(n.global_position.y - game.player.global_position.y) < 1.0:
			near = d
			best = n
	return best

## Shows that `item` changes hands. `selling` turns it round: you give, the keeper pays.
func hand_over(item: String, selling := false) -> void:
	if line.size() < 2:
		line.append([item, selling])
	if not going:
		_serve()

static func palm(model: Node3D) -> Vector3:
	var sk := Look.skeleton_of(model)
	var hand := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("hand.R"))
	var tip := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("fingers1.R"))
	return hand.origin.lerp(tip.origin, 0.9)

## A model small enough for one hand, with its middle at the origin.
static func small(item: String, most := 0.26) -> Node3D:
	var n := Node3D.new()
	var thing := Goods.make(item)
	n.add_child(thing)
	var box := AABB()
	var first := true
	for m: MeshInstance3D in thing.find_children("*", "MeshInstance3D", true, false):
		var at := Transform3D.IDENTITY
		var up: Node = m
		while up != n:
			at = (up as Node3D).transform * at
			up = up.get_parent()
		var b := at * m.get_aabb()
		box = b if first else box.merge(b)
		first = false
	var big := maxf(box.size.x, maxf(box.size.y, box.size.z))
	thing.position -= box.get_center()
	n.scale = Vector3.ONE * minf(1.0, most / maxf(big, 0.01))
	n.set_meta("half", box.size.y * 0.5 * n.scale.y)
	return n

func _serve() -> void:
	going = true
	var p: CharacterBody3D = game.player
	var n := keeper()
	while not line.is_empty() and is_instance_valid(n) and p.seat.is_empty() and not p.swimming:
		var item: String = line[0][0]
		var selling: bool = line[0][1]
		line.pop_front()
		var stands: bool = n.rest_pose == "" and n.route.is_empty()
		var was_busy: bool = n.busy
		if was_busy and n.has_meta("down"):
			break
		n.busy = true
		var to := p.global_position - n.global_position
		var yaw := atan2(to.x, to.z)
		p.face(n.global_position)
		if stands:
			n.anim.speed_scale = 1.0
			if not selling:
				# Round to the shelf behind, and back with the thing in the hand.
				await _turn(n, yaw + 2.5, 0.32)
				n.anim.play("interact", 0.15)
				await _wait(0.5)
		if not is_instance_valid(n):
			break
		var giver: Node3D = p.model if selling else n.model
		var taker: Node3D = n.model if selling else p.model
		var thing := small(item)
		game.world.add_child(thing)
		thing.global_position = palm(giver)
		game.sound.play("bag", thing.global_position, -8.0)
		if stands:
			await _turn(n, yaw, 0.32, func() -> void: thing.global_position = palm(giver) + Vector3(0, float(thing.get_meta("half")), 0))
			n.anim.play("idle", 0.2)
			Postures.apply(n.model, "hand_out", 0.35, "at_ease")
		if not p.down:
			Postures.apply(p.model, "hand_out", 0.4, "at_ease")
		await _follow(thing, giver, giver, 0.42)
		await _follow(thing, giver, taker, 0.34)
		await _pay(taker, giver)
		await _follow(thing, taker, taker, 0.12)
		if is_instance_valid(thing):
			var t := thing.create_tween().set_parallel()
			t.tween_property(thing, "scale", Vector3.ONE * 0.02, 0.22)
			t.tween_property(thing, "global_position", taker.global_position + Vector3(0, 0.95, 0), 0.22)
			t.chain().tween_callback(thing.queue_free)
		if line.is_empty() or not stands:
			if stands and is_instance_valid(n):
				Postures.release(n.model)
		if is_instance_valid(n):
			n.busy = was_busy
			if stands and not was_busy and line.is_empty():
				n.settle_down("")
	line.clear()
	if p.seat.is_empty() and not p.swimming and p.ride == null:
		Postures.release(p.model)
	going = false

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false, true).timeout

func _turn(n: Node3D, yaw: float, seconds: float, each := Callable()) -> void:
	var from := n.rotation.y
	var by := angle_difference(from, yaw)
	var t := n.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_trans(Tween.TRANS_SINE)
	t.tween_method(func(k: float) -> void:
		n.rotation.y = from + by * k
		if each.is_valid():
			each.call(), 0.0, 1.0, seconds)
	await t.finished

## The thing goes with a hand, or from one hand to the other.
func _follow(thing: Node3D, a: Node3D, b: Node3D, seconds: float) -> void:
	var left := seconds
	while left > 0.0 and is_instance_valid(thing) and is_instance_valid(a) and is_instance_valid(b):
		left -= get_process_delta_time()
		var k := smoothstep(0.0, 1.0, 1.0 - maxf(left, 0.0) / seconds)
		thing.global_position = palm(a).lerp(palm(b), k) + Vector3(0, float(thing.get_meta("half")), 0)
		await get_tree().process_frame

## Two coins go the other way.
func _pay(from: Node3D, to: Node3D) -> void:
	var coins := Node3D.new()
	game.world.add_child(coins)
	for i in 2:
		Kit.put(coins, Kit.lathe([Vector2(0, 0), Vector2(0.013, 0), Vector2(0.013, 0.002), Vector2(0, 0.002)], 14), Kit.mat(Color("c9a24a"), 0.25), Vector3(0.012 * i, 0.003 * i, 0.008 * i))
	coins.set_meta("half", 0.012)
	game.sound.play("coins", palm(from), -4.0)
	await _follow(coins, from, to, 0.3)
	coins.queue_free()
