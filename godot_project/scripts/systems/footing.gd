extends Node
## What falls stays above the ground. A small thing at speed can pass a thin floor or wall between two steps: its way is
## looked back on, and it is set down on the side it came from. When there are too many things, those go first that nobody sees.


## The physics budget (user, 28 December 2026: smooth play before the number of things). Loose goods, wreckage and what people drop share it.
const GOODS := 10  # As long as fewer bodies move than this, small goods beside the player get a body of their own; all others only tumble (tumble.gd).
const BITS := 45  # Beyond this small splinters are not made at all.
const EVERY := 24  # Up to so many moving bodies are looked at in every step.
const FASTEST := 42.0  # Metres a second.
const UP := 20.0  # And so fast upwards: a ball goes high.
const UP_PIECE := 8.0  # A broken board does not.
const REST := 18  # Steps after which something that hardly moves lies still.

var game: Node3D
var last := {}  # Number of the body: where its middle was.
var often := {}  # Number of the body: how many times lately. What is wedged in somewhere would tremble otherwise.
var calm := 0.0
var moving: Array = []  # Those bodies, for everyone who asks only about what moves: nobody else goes through all of them.
var turn := 0
var awake := 0  # Bodies that move just now: the budget of everything that makes some.
var calm_ := {}  # Number of the body: [steps in which it hardly moved, steps since it woke]
var saved := 0  # How many would have been lost, for the tests.

func _physics_process(delta: float) -> void:
	if not GameState.explore:
		return
	calm -= delta
	if calm < 0.0:
		calm = 4.0
		often.clear()
	var now := {}
	var rests := {}
	awake = 0
	moving = []
	var held: Variant = game.city.lift.held
	var pulled: Variant = game.city.heft.held
	turn += 1
	for b: Variant in game.world.loose + game.city.breakage.pieces:
		if not is_instance_valid(b) or not b.is_inside_tree() or b.freeze or b.sleeping:
			continue
		awake += 1
		moving.append(b)
		if b.collision_mask & 1 == 0:
			continue
		if b.linear_velocity.length_squared() > 81.0:  # Squeezed out from under a wheel something small would fly over the whole city.
			var up := UP_PIECE if b.has_meta("of") else UP
			b.linear_velocity = Vector3(b.linear_velocity.x, minf(b.linear_velocity.y, up), b.linear_velocity.z).limit_length(FASTEST)
		var id: int = b.get_instance_id()
		if moving.size() > EVERY and (moving.size() + turn) % 2 == 0 and last.has(id):  # Many at once take turns: every other step, over the way of both.
			now[id] = last[id]
			if calm_.has(id):
				rests[id] = calm_[id]
			continue
		var here: Vector3 = b.global_position
		var was: Vector3 = last.get(id, here)
		var way := here - was
		if way.length_squared() > 0.0009 and way.length_squared() < 4.0:  # Farther than that it was put somewhere on purpose.
			var q := PhysicsRayQueryParameters3D.create(was, here, 1, [b.get_rid()])
			var hit := game.get_world_3d().direct_space_state.intersect_ray(q)
			if not hit.is_empty() and hit["collider"] is StaticBody3D and hit["normal"].dot(way) < 0.0 and hit["normal"].y > -0.3 and int(often.get(id, 0)) < 3:
				var n: Vector3 = hit["normal"]
				here = hit["position"] + n * maxf(0.02, _half(b, n))
				b.global_position = here
				b.linear_velocity = (b.linear_velocity - n * minf(0.0, b.linear_velocity.dot(n)) * 1.15) * 0.7
				often[id] = int(often.get(id, 0)) + 1
				saved += 1
		now[id] = here
		if b == held or b == pulled or b.get("wet") == true:
			continue
		var c: Array = calm_.get(id, [0, 0])
		c[1] += 1
		var late: bool = c[1] > 240  # A heap of boards could tremble for ever: after four seconds less is enough.
		var slow: bool = b.linear_velocity.length_squared() < (0.2 if late else 0.03) and b.angular_velocity.length_squared() < (6.0 if late else 0.6)
		c[0] = c[0] + 1 if slow else 0
		rests[id] = c
	if turn % 20 == 0:  # All that are calm in the same step: one that is awake would wake the others of its pile again, for ever.
		for b: RigidBody3D in moving:
			if int(rests.get(b.get_instance_id(), [0])[0]) > REST:
				b.sleeping = true
				rests.erase(b.get_instance_id())
	last = now
	calm_ = rests

## How far the body reaches towards a floor or wall.
func _half(b: RigidBody3D, n: Vector3) -> float:
	for c: Node in b.get_children():
		if c is CollisionShape3D and c.shape:
			if c.shape is ConvexPolygonShape3D:
				var far := 0.0
				for p: Vector3 in c.shape.points:
					far = maxf(far, -(b.global_basis * (c.transform * p)).dot(n))
				return far + 0.005
			return (c.shape as Shape3D).get_debug_mesh().get_aabb().size.length() * 0.29
	return 0.05

## Picks what may go when there are more than `most`: far away or out of sight, the oldest first. Only in need something seen, and then a far one.
func spare(list: Array, most: int) -> Array:
	var over := list.size() - most
	var out := []
	if over <= 0:
		return out
	var here: Vector3 = game.player.global_position
	for b: Variant in list:
		if out.size() >= over:
			return out
		if is_instance_valid(b) and b.is_inside_tree() and b.global_position.distance_to(here) > 6.0 and game.city.director.unseen(b.global_position - Vector3(0, 1.2, 0)):
			out.append(b)
	if list.size() - out.size() > most * 3 / 2:
		var rest := list.filter(func(b: Variant) -> bool: return is_instance_valid(b) and not b in out)
		rest.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_squared_to(here) > b.global_position.distance_squared_to(here))
		out.append_array(rest.slice(0, over - out.size()))
	return out
