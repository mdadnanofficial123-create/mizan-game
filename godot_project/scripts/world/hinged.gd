extends Node3D
## A door on its hinge: of a wardrobe, a fridge, a room. It is solid all the time, also while it turns. Whoever stands in its way is
## pushed a step back, and where they cannot go it stops until there is room. The hinge is in the origin.

const EASE := 7.0  # How soon it follows the hand, per second.

signal arrived

var wide := 1.7  # Fully open, in radians. The sign says which way.
var goal := 0.0
var speed := 0.0
var pace := 1.0  # How hard it is pushed.
var waited := 0.0
var own: Array[RID] = []

func _ready() -> void:
	set_physics_process(false)
	rotation.y = goal

## Turns until it is this far open (0 to 1).
func swing(share: float) -> void:
	goal = wide * share
	waited = 0.0
	if own.is_empty():
		for b: CollisionObject3D in find_children("*", "CollisionObject3D", true, false):
			own.append(b.get_rid())
	set_physics_process(true)

func _physics_process(delta: float) -> void:
	var left := goal - rotation.y
	if absf(left) < 0.004 or waited > 2.5:
		if absf(left) < 0.004:
			rotation.y = goal
		speed = 0.0
		set_physics_process(false)
		arrived.emit()
		return
	# It is set going, and slowed down before it arrives.
	speed = move_toward(speed, clampf(left * 5.0, -3.2, 3.2) * pace, delta * EASE * 2.2 * maxf(pace * pace, 0.5))
	if absf(speed) < 0.12:
		speed = 0.12 * signf(left)
	var step := clampf(speed * delta, -absf(left), absf(left))
	if room(self, step, own):
		rotation.y += step
	else:
		speed = 0.0
		waited += delta

## Whether everything solid under `leaf` can turn on by `step`. People are pushed back and loose things pushed away.
static func room(leaf: Node3D, step: float, own: Array[RID]) -> bool:
	var space := leaf.get_world_3d().direct_space_state
	var hinge := leaf.global_position
	var turn := Basis(Vector3.UP, step)
	var free := true
	var met := {}
	for cs: CollisionShape3D in leaf.find_children("*", "CollisionShape3D", true, false):
		if cs.disabled:
			continue
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = cs.shape
		var there := cs.global_transform
		q.transform = Transform3D(turn * there.basis, hinge + turn * (there.origin - hinge))
		q.exclude = own
		q.margin = 0.005
		for hit: Dictionary in space.intersect_shape(q, 6):
			met[hit["collider"]] = true
	for who: Node3D in met:
		var body := who as Node3D
		var arm := (body.global_position - hinge).slide(Vector3.UP)
		var way := Vector3.UP.cross(arm).normalized() * signf(step)
		var push := way * (absf(step) * maxf(arm.length(), 0.3) + 0.012)
		if body is CharacterBody3D:
			var rest: KinematicCollision3D = body.move_and_collide(push)
			if rest:  # Along the wall, if there is one behind them.
				var along: KinematicCollision3D = body.move_and_collide(push.slide(rest.get_normal()).slide(Vector3.UP).normalized() * rest.get_remainder().length())
				var gone := rest.get_travel().length() + (along.get_travel().length() if along else rest.get_remainder().length())
				if gone < push.length() * 0.3:
					free = false
		elif body is RigidBody3D:
			(body as RigidBody3D).sleeping = false
			(body as RigidBody3D).apply_central_impulse(way * minf(body.mass, 30.0) * 0.35)
			free = free and body.mass < 30.0
		elif body.get_parent() and body.get_parent().has_method("settle_down"):  # Somebody of the city.
			var n: Node3D = body.get_parent()
			if n.get("rest_pose") == "" and not n.has_meta("down"):
				n.global_position += push
			else:
				free = false
	return free
