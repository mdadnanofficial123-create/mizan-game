extends "res://scripts/interactable.gd"
## The ball on the park pitch. Run into it to dribble, press E to shoot. The boys on the pitch play too.

const Kit := preload("res://scripts/world/kit.gd")

const MIDDLE := Vector3(-62.5, 0, 66)
const HALF := Vector2(17, 11)
const R := 0.13

signal scored

var velocity := Vector3.ZERO
var ball: Node3D
var player: CharacterBody3D
var mates: Array = []
var think := 0.0
var back_in := 0.0
var goals := 0

func setup(p: CharacterBody3D, boys: Array) -> void:
	player = p
	mates = boys
	place_id = "football"
	radius = 1.3
	minor = true
	prompt_text = "Kick the ball"
	ball = Node3D.new()
	add_child(ball)
	Kit.blob(ball, Vector3.ZERO, Vector3.ONE * R, Kit.mat(Color("f4f3ee"), 0.4), 16)
	for d: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3(1, 0.45, 0), Vector3(-1, -0.45, 0), Vector3(0.3, 0.45, 0.95), Vector3(0.3, 0.45, -0.95), Vector3(-0.8, 0.45, 0.6), Vector3(-0.8, 0.45, -0.6), Vector3(0.8, -0.45, 0.6), Vector3(0.8, -0.45, -0.6)]:
		Kit.blob(ball, d.normalized() * R * 0.8, Vector3.ONE * R * 0.27, Kit.mat(Color("23272c"), 0.4), 7)
	centre_ball()

func centre_ball() -> void:
	position = MIDDLE + Vector3(0, R + 0.04, 0)
	velocity = Vector3.ZERO
	back_in = 0.0

func kick(dir: Vector3, speed: float, lift := 0.0) -> void:
	velocity = Vector3(dir.x, 0, dir.z).normalized() * speed + Vector3(0, lift, 0)

func _physics_process(delta: float) -> void:
	if player.global_position.distance_to(position) > 70.0:
		return
	var floor_y := R + 0.04
	velocity.y -= 9.8 * delta
	position += velocity * delta
	if position.y < floor_y:
		position.y = floor_y
		velocity.y = -velocity.y * 0.5 if velocity.y < -1.0 else 0.0
		var flat := Vector3(velocity.x, 0, velocity.z)
		flat = flat.move_toward(Vector3.ZERO, delta * 2.2)
		velocity = Vector3(flat.x, velocity.y, flat.z)
	var ground := Vector3(velocity.x, 0, velocity.z)
	if ground.length() > 0.05:
		ball.rotate(Vector3(ground.z, 0, -ground.x).normalized(), ground.length() * delta / R)
	_dribble()
	_lines(delta)
	_mates(delta)

func _dribble() -> void:
	var to := position - player.global_position
	to.y = 0.0
	var run := Vector3(player.velocity.x, 0, player.velocity.z)
	if to.length() < 0.5 and run.length() > 0.5 and run.dot(to) > 0.0 and not player.frozen:
		kick(run.normalized() * 0.7 + to.normalized() * 0.3, run.length() * 1.25)

func _lines(delta: float) -> void:
	if back_in > 0.0:
		back_in -= delta
		if back_in <= 0.0:
			centre_ball()
		return
	var at := position - MIDDLE
	if absf(at.x) > HALF.x and absf(at.z) < 2.2 and position.y < 2.1:
		goals += 1
		velocity *= 0.15
		back_in = 2.0
		scored.emit()
	elif absf(at.x) > HALF.x + 1.0 or absf(at.z) > HALF.y + 1.0:
		velocity *= 0.3
		back_in = 2.0

## The nearest boy goes for the ball and passes it, to you if you are playing. The others spread out.
func _mates(delta: float) -> void:
	think -= delta
	if think > 0.0:
		return
	think = 0.35
	var out := mates.filter(func(n: Node3D) -> bool: return n.visible and not n.busy)
	if out.is_empty():
		return
	out.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_to(position) < b.global_position.distance_to(position))
	var first: Node3D = out[0]
	var playing := absf(player.global_position.x - MIDDLE.x) < HALF.x and absf(player.global_position.z - MIDDLE.z) < HALF.y
	var flat := Vector3(position.x, 0, position.z)
	if first.global_position.distance_to(flat) < 0.75 and back_in <= 0.0:
		var aim := MIDDLE + Vector3([-17.0, 17.0].pick_random(), 0, randf_range(-2.0, 2.0))
		if playing and randf() < 0.6:
			aim = player.global_position
		elif out.size() > 1 and randf() < 0.5:
			aim = out[-1].global_position
		kick(aim - flat, randf_range(5.0, 8.0), randf_range(0.0, 1.5))
	for i in out.size():
		var n: Node3D = out[i]
		var place := MIDDLE + Vector3(-7.0 + i * 7.0, 0, 4.0 if i % 2 == 0 else -4.0)
		if i == 0 and (not playing or player.global_position.distance_to(position) > n.global_position.distance_to(flat)):
			place = flat
		n.pace = 2.7
		if n.global_position.distance_to(place) > 0.6:
			n.go([[place, null]])
