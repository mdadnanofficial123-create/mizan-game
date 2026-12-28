extends Node3D
## A duck on a pond: paddles about, dips its head, and hurries to bread. Modelled in Blender (tools/blender/outdoors.py).
## Works only while somebody is near: systems/feeding.gd wakes it.

const Kit := preload("res://scripts/world/kit.gd")
const Things := preload("res://scripts/world/things.gd")
const NECK := Vector3(0, 0.05, 0.12)  # Where the head turns, as in the model.
const LEVEL := 0.125  # The water of the pond.
const ROOM := 7.7  # How far from the middle there is water enough.

var middle := Vector3.ZERO
var goal := Vector3.ZERO
var bite: Node3D  # The piece of bread it has its eye on. feeding.gd gives it one.
var neck: Node3D
var time := 0.0
var rest := 0.0
var speed := 0.0
var dip := 0.0  # 1: the head is under water.
var dips := 0.0  # Seconds that it stays there.
var eating := 0.0

func setup(at: Vector3, centre: Vector3, drake: bool, shade: int) -> void:
	add_to_group("ducks")
	middle = centre
	position = Vector3(at.x, LEVEL, at.z)
	goal = position
	time = at.x * 3.7
	rotation.y = at.x * 2.3
	var id := "drake" if drake else "duck"
	var colors: Array = Things.kinds(id)
	var own: Color = colors[shade % colors.size()]
	add_child(Things.whole(id, own, 1.0, [], [], ["body"]))
	neck = Node3D.new()
	neck.position = NECK
	add_child(neck)
	var head := Things.whole(id, own, 1.0, [], [], ["head", "bill"])
	head.position = -NECK
	neck.add_child(head)
	for mi: MeshInstance3D in [get_child(0), head]:
		Kit.fade_far(mi, 60.0, 12.0)
	set_process(false)

func _process(delta: float) -> void:
	time += delta
	var hungry := is_instance_valid(bite)
	if hungry:
		goal = bite.global_position
	var to := goal - global_position
	to.y = 0.0
	var beak := 0.24 if hungry else 0.05  # The bill gets there, not the middle of the bird.
	var far := maxf(0.0, to.length() - beak)
	if far < 0.06:
		_there(delta, hungry)
	else:
		eating = 0.0
	var by := angle_difference(rotation.y, atan2(to.x, to.z)) if to.length() > 0.03 else 0.0
	var fast := (0.8 if hungry else 0.2) * clampf(far * 2.5, 0.0, 1.0) * clampf(cos(by), 0.12, 1.0)
	speed = move_toward(speed, fast, delta * 0.7)
	if far > 0.06 or hungry:
		rotation.y += clampf(by * 3.0, -2.6, 2.6) * delta
	var go := global_basis.z * speed
	for d: Node3D in get_tree().get_nodes_in_group("ducks"):  # They keep off each other.
		var off := global_position - d.global_position
		off.y = 0.0
		if d != self and off.length() < 0.42 and off.length() > 0.001:
			go += off.normalized() * (0.42 - off.length()) * 1.5
	global_position += go * delta
	var out := global_position - middle
	out.y = 0.0
	if out.length() > ROOM:
		global_position = middle + out.normalized() * ROOM
	global_position.y = LEVEL + sin(time * 1.7) * 0.006
	rotation.z = sin(time * 1.3) * 0.02 + sin(time * 7.0) * 0.03 * speed
	# The head nods while it paddles, and goes down for food.
	dips = maxf(0.0, dips - delta)
	dip = move_toward(dip, 1.0 if dips > 0.0 else 0.0, delta * 4.5)
	neck.rotation.x = smoothstep(0.0, 1.0, dip) * 1.25 + sin(time * 7.0) * 0.10 * speed
	neck.rotation.y = 0.0 if dip > 0.0 or hungry else sin(time * 0.45) * 0.5

func _there(delta: float, hungry: bool) -> void:
	if hungry:
		eating += delta
		dips = 0.2
		if eating > 0.45:
			eating = 0.0
			bite.set_meta("eaten", true)
			bite = null
			rest = 1.0
		return
	rest -= delta
	if rest > 0.0:
		return
	rest = randf_range(2.0, 8.0)
	if randf() < 0.4:
		dips = randf_range(0.5, 1.4)
		return
	var a := randf() * TAU
	goal = middle + Vector3(cos(a), 0, sin(a)) * sqrt(randf()) * (ROOM - 0.8)
