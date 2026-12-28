extends Node
## The wind pushes loose things, wreckage and whoever walks against it. It comes in gusts that cross the city, houses give
## shelter, and what is light and broad goes first. The weather sets the wind; trees, grass and water bend with it in their shaders.

const Ground := preload("res://scripts/world/ground.gd")
const FAST := 9.0  # Metres a second near the ground at a strength of 1. A storm has 1.5 and more.
const NEAR := 90.0
const BLUNT := {"rubber": 0.5, "plastic": 0.4}

var game: Node3D
var time := 0.0
var turn := 0
var open := {}  # Thing: whether the wind reaches it.

func strength(at: Vector3) -> float:
	var w: Vector3 = game.nature.wind
	# The same slow swell as in assets/shaders/leaves.gdshader, so that things roll when the trees bow.
	var t: float = time * 0.7 + game.nature.blown * 1.4
	return w.y * (0.7 + 0.45 * sin(t * 0.55 + at.x * 0.06 + at.z * 0.05) + 0.12 * sin(t * 2.3 + at.x * 0.3))

func way() -> Vector3:
	return Vector3(game.nature.wind.x, 0, game.nature.wind.z).normalized()

## How hard it pushes a thing this tall, in newtons.
func push(tall: float, of: String, at: Vector3, along := 0.0) -> float:
	var v := maxf(0.0, strength(at) * FAST - along)  # What already flies along feels less of it.
	return 0.6 * float(BLUNT.get(of, 1.05)) * tall * tall * v * v

func _physics_process(delta: float) -> void:
	if not GameState.explore:
		return
	time += delta
	var here: Vector3 = game.player.global_position
	var calm: bool = game.nature.wind.y < 0.3
	turn += 1
	# Each thing is asked every 40 steps whether the wind reaches it. Only those it reaches are gone through in every step.
	var loose: Array = game.world.loose
	var pieces: Array = game.city.breakage.pieces
	if not calm:
		for i in range(turn % 40, loose.size() + pieces.size(), 40):
			var b: Variant = loose[i] if i < loose.size() else pieces[i - loose.size()]
			if not is_instance_valid(b) or b.freeze:
				continue
			if b.global_position.distance_to(here) < NEAR and _reaches(b):
				open[b] = true
			else:
				open.erase(b)
	var reached: Array = [] if calm else open.keys()
	var shares := 1 if reached.size() <= 20 else 3  # Many at once take turns, each with the push of all its steps.
	for i in range(turn % shares, reached.size(), shares):
		var b: Variant = reached[i]
		if not is_instance_valid(b):
			open.erase(b)
			continue
		if b.freeze or not b.is_inside_tree():
			continue
		var tall: float = b.get("tall") if b.get("tall") != null else 0.3
		var of: String = b.get("of") if b.get("of") != null else b.get_meta("of", "steel")
		var force := push(b.get_meta("slim", tall), of, b.global_position, b.linear_velocity.dot(way()))
		var ball := _rolls(b)
		var lies: bool = b.sleeping or b.linear_velocity.length_squared() < 0.04  # What stands on the ground holds on to it, asleep or not.
		if (lies or ball) and force < b.mass * 9.8 * (0.35 if ball else float(Ground.material(of)["friction"]) * (0.8 if b.sleeping else 0.4)):
			continue
		if not b.can_process():  # Wreckage that had left the physics: the wind takes it up again.
			game.city.breakage.heaps.rouse(b.global_position, 0.5)
			if not b.can_process():
				open.erase(b)
				continue
		b.sleeping = false
		b.set_meta("blown", true)
		# It takes hold a little above the middle, so that tall things tip.
		b.apply_force((way() * force + Vector3(0, force * 0.08, 0)) * shares, Vector3(0, tall * 0.15, 0))
	if turn % 600 == 0:
		for b: Variant in game.world.loose:  # What has been blown away comes back while nobody looks.
			if is_instance_valid(b) and b.has_meta("blown") and not b.freeze and b.global_position.distance_to(b.start.origin) > 12.0 and b.global_position.distance_to(here) > 70.0 and b.start.origin.distance_to(here) > 70.0:
				b.reset()
				b.remove_meta("blown")
		for b: Variant in open.keys():
			if not is_instance_valid(b):
				open.erase(b)
	_walker(delta)

func _rolls(b: RigidBody3D) -> bool:
	return b.get_child_count() > 0 and b.get_child(0) is CollisionShape3D and b.get_child(0).shape is SphereShape3D

## Nothing stands close on the side the wind comes from, and there is no roof.
func _reaches(b: RigidBody3D) -> bool:
	var at := b.global_position + Vector3(0, 0.35, 0)
	if game.world.is_indoors(b.global_position):
		return false
	var q := PhysicsRayQueryParameters3D.create(at, at - way() * 5.0 + Vector3(0, 0.6, 0), 1, [b.get_rid()])
	return b.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

## A strong wind is felt in the legs: slower against it, a little quicker with it.
func _walker(delta: float) -> void:
	var p: CharacterBody3D = game.player
	if p.indoors or p.frozen or not p.is_on_floor() or p.ride != null or game.rides.mode != "":
		return
	var s := strength(p.global_position)
	var flat := Vector3(p.velocity.x, 0, p.velocity.z)
	if s < 0.8 or flat.length() < 0.5:
		return
	var against := flat.normalized().dot(way())
	p.move_and_collide(flat.normalized() * against * minf(s - 0.8, 1.0) * 0.7 * delta)
