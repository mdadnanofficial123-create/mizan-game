extends "res://scripts/interactable.gd"
## A street cat. Strolls near its own spot, sits, comes to bread, and can be stroked. Modelled in Blender (tools/blender/outdoors.py);
## the paws stay on the ground where they stand, the legs are bent to them.

const Kit := preload("res://scripts/world/kit.gd")
const Things := preload("res://scripts/world/things.gd")

const LINES := ["It pushes its head into your palm and closes its eyes.", "It purrs like a very small engine.", "It allows this, for exactly as long as it wants.", "It rolls over, trusts you for a moment, and thinks better of it."]

var centre := Vector3.ZERO
var goal := Vector3.ZERO
var wait_time := 1.0
var body: Node3D
var time := 0.0
var strokes := 0
var fine := true  # Not lying hurt.
var scared := false
var bite: Node3D  # A piece of bread that lies there for it: systems/feeding.gd.
var eating := 0.0
var petted := 0.0  # 1: a hand goes over its back. It pushes up against it.
var enjoys := false

var torso: Node3D  # Turns and sinks with the pose. The legs and the head hang on it, the paws stay where they stand.
var neck: Node3D
var legs := []  # Each: [upper, lower, joint, side, front].
var tail: Array[Node3D] = []
var stride := 0.0  # Steps so far.
var pace := 0.0  # How fast it goes just now.
var sat := 0.0  # 0 stands, 1 sits.
var low := 0.0  # 1: crouched over its food.
var look := Vector2.ZERO

const NECK := Vector3(0, 0.250, 0.160)
const FORE := Vector3(0.033, 0.196, 0.105)
const HIND := Vector3(0.036, 0.205, -0.125)
const BONES := [Vector2(0.095, 0.110), Vector2(0.100, 0.126)]  # Fore and hind, upper and lower.
const STEP := 0.30  # Metres for a whole round of the four legs.

func setup(at: Vector3, shade: int) -> void:
	place_id = "cat"
	add_to_group("animals")
	radius = 1.1
	minor = true
	prompt_text = "Stroke the cat"
	centre = at
	goal = at
	position = at
	body = Node3D.new()
	add_child(body)
	_build(shade)
	_pose(0.0, 0.0, 0.0)

func _build(shade: int) -> void:
	var colors: Array = Things.kinds("cat")
	var own: Color = colors[shade % colors.size()]
	var part := func(names: Array, to: Node3D, at: Vector3) -> Node3D:
		var n := Node3D.new()
		n.position = at
		to.add_child(n)
		var m := Things.whole("cat", own, 1.0, [], [], names)
		n.add_child(m)
		Kit.fade_far(m, 60.0, 12.0)
		return n
	torso = part.call(["body"], body, Vector3.ZERO)
	neck = part.call(["head", "eyes"], torso, NECK)
	neck.get_child(0).position = -NECK
	for front: bool in [true, false]:
		for s: float in [1.0, -1.0]:
			var at := (FORE if front else HIND) * Vector3(s, 1, 1)
			var up: Node3D = part.call(["fore_up" if front else "hind_up"], torso, at)
			var down: Node3D = part.call(["fore_low" if front else "hind_low"], up, Vector3(0, -(BONES[0] if front else BONES[1]).x, 0))
			legs.append([up, down, at, s, front])
	var on: Node3D = torso
	for i in 4:
		on = part.call(["tail" if i < 3 else "tail_end"], on, Vector3(0, 0.226, -0.186) if i == 0 else Vector3(0, 0.084, 0))
		tail.append(on)

## Sets the body for this moment: standing, walking, sitting or eating.
func _pose(delta: float, sits: float, eats: float) -> void:
	sat = move_toward(sat, sits, delta * 1.8)
	low = move_toward(low, eats, delta * 2.6)
	stride += pace * delta / STEP
	var a := smoothstep(0.0, 1.0, sat)
	var b := smoothstep(0.0, 1.0, low)
	var going := clampf(pace / 0.5, 0.0, 1.0)
	torso.rotation.x = -0.66 * a + 0.10 * b
	torso.position = Vector3(0, -0.022 * a - 0.062 * b + 0.004 * sin(stride * TAU * 2.0) * going + 0.0012 * sin(time * 2.6), 0.100 * a)
	torso.rotation.z = 0.02 * sin(stride * TAU) * going
	var back := torso.transform.affine_inverse()
	for i in 4:
		var l: Array = legs[i]
		var at: Vector3 = l[2]
		var foot := Vector3(at.x, 0.0, at.z + (0.012 if l[4] else 0.004))
		# Hind left, fore left, hind right, fore right, each a quarter later.
		var t := fposmod(stride + (0.0 if l[3] > 0.0 else 0.5) + (0.75 if l[4] else 0.0), 1.0)
		if t < 0.64:  # On the ground, the body goes over it.
			foot.z += lerpf(0.096, -0.096, t / 0.64) * going
		else:
			var u := (t - 0.64) / 0.36
			foot.z += lerpf(-0.096, 0.096, smoothstep(0.0, 1.0, u)) * going
			foot.y += 0.034 * sin(u * PI) * going
		foot.z += (-0.040 if l[4] else 0.080) * a + (0.018 if l[4] else 0.030) * b
		_leg(l, back * foot)
	petted = move_toward(petted, 1.0 if enjoys else 0.0, delta * 2.0)
	torso.position.y += 0.014 * petted
	neck.rotation.x = -0.16 * petted + 0.60 * a + (0.92 + 0.10 * sin(time * 13.0)) * b + 0.03 * sin(stride * TAU * 2.0 + 1.0) * going + look.y * (1.0 - b)
	neck.rotation.y = look.x * (1.0 - b)
	for i in 4:  # Carried behind while it stands, high while it walks, round the body while it sits.
		var bend: float = [-1.95, 0.42, 0.42, 0.40][i]
		bend = lerpf(bend, [-1.25, 0.16, -0.14, -0.35][i], going)
		bend = lerpf(bend, [-1.05, -0.25, -0.10, 0.0][i], a)
		tail[i].rotation.x = bend
		tail[i].rotation.z = (0.07 + 0.05 * i) * sin(time * 1.5 - i * 0.7) * (1.0 - 0.6 * a) + 0.40 * a

## Bends a leg so that the paw is at this place of the body.
func _leg(l: Array, foot: Vector3) -> void:
	var bones: Vector2 = BONES[0] if l[4] else BONES[1]
	var to: Vector3 = foot - (l[2] as Vector3)
	var far := clampf(Vector2(to.z, to.y).length(), absf(bones.x - bones.y) + 0.02, bones.x + bones.y - 0.0015)
	var way := atan2(-to.z, -to.y)
	var up := acos(clampf((bones.x * bones.x + far * far - bones.y * bones.y) / (2.0 * bones.x * far), -1.0, 1.0))
	var down := acos(clampf((bones.y * bones.y + far * far - bones.x * bones.x) / (2.0 * bones.y * far), -1.0, 1.0))
	var knee := 1.0 if l[4] else -1.0  # The elbow points back, the knee ahead.
	(l[0] as Node3D).rotation.x = way + knee * up
	(l[1] as Node3D).rotation.x = -knee * (up + down)

## A place on its back, `along` from the neck (0) to the root of the tail (1), `over` metres above the fur.
func back(along: float, over := 0.0) -> Vector3:
	return torso.to_global(Vector3(0, 0.290 - 0.022 * along + over, lerpf(0.135, -0.165, along)))

func stroke(hud: Control) -> void:
	wait_time = 5.0
	goal = position
	hud.show_toast(LINES[strokes % LINES.size()])
	strokes += 1

## Away from the wheels in one bound.
func dash(by: Vector3) -> void:
	scared = true
	goal = global_position + by
	var t := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	rotation.y = atan2(by.x, by.z)
	t.tween_property(self, "position", goal, 0.28).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_property(body, "position:y", 0.3, 0.14)
	t.tween_property(body, "position:y", 0.0, 0.1)
	t.tween_callback(func() -> void: scared = false)

## Thrown aside. It lies a while and then limps back to its corner.
func struck(push: Vector3) -> void:
	fine = false
	var t := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	t.tween_property(self, "position", position + Vector3(push.x, 0, push.z).limit_length(9.0) * 0.3, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(body, "rotation:z", PI / 2.0, 0.25)
	t.parallel().tween_property(body, "position:y", 0.07, 0.4)
	t.tween_interval(14.0)
	t.tween_property(body, "rotation:z", 0.0, 0.9)
	t.parallel().tween_property(body, "position:y", 0.0, 0.9)
	t.tween_callback(func() -> void:
		fine = true
		goal = centre)

func _physics_process(delta: float) -> void:
	time += delta
	if not fine or scared:
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var far := player.global_position.distance_to(global_position) if player else 99.0
	if far > 60.0:
		return
	if is_instance_valid(bite):
		_eat(delta)
		return
	var to := goal - position
	to.y = 0.0
	var turn := angle_difference(rotation.y, atan2(to.x, to.z)) if to.length() > 0.05 else 0.0
	var rests := to.length() < 0.1 or far < 1.6 or enjoys
	pace = move_toward(pace, 0.0 if rests else 0.55 * clampf(cos(turn), 0.15, 1.0), delta * 1.2)
	_see(player, far, delta)
	_pose(delta, 1.0 if rests and pace < 0.05 else 0.0, 0.0)
	if rests:
		wait_time -= delta
		if wait_time < 0.0 and far > 1.6:
			wait_time = randf_range(4.0, 12.0)
			goal = centre + Vector3(randf_range(-2.4, 2.4), 0, randf_range(-1.6, 1.6))
		return
	if sat > 0.35:  # It gets up first.
		pace = 0.0
		return
	rotation.y += clampf(turn * 3.0, -2.2, 2.2) * delta
	position += Vector3(sin(rotation.y), 0, cos(rotation.y)) * pace * delta

## Looks up at whoever is near, otherwise about.
func _see(who: Node3D, far: float, delta: float) -> void:
	var to := Vector2(0.5 * sin(time * 0.31) * sin(time * 0.83), 0.0)
	if who and far < 4.0:
		var at := to_local(who.global_position + Vector3(0, 1.4, 0)) - Vector3(0, 0.28, 0.15)
		to = Vector2(clampf(atan2(at.x, at.z), -1.0, 1.0), clampf(-atan2(at.y, Vector2(at.x, at.z).length()), -0.55, 0.2))
	look = look.lerp(to, minf(1.0, delta * 3.0))

## Goes to the bread, crouches, and eats.
func _eat(delta: float) -> void:
	var to := bite.global_position - global_position
	to.y = 0.0
	var turn := angle_difference(rotation.y, atan2(to.x, to.z))
	rotation.y += clampf(turn * 4.0, -2.6, 2.6) * delta
	var far := to.length() - 0.235  # The mouth is that far ahead.
	look = look.lerp(Vector2.ZERO, delta * 5.0)
	if absf(far) > 0.035 or absf(turn) > 0.25:
		eating = 0.0
		pace = move_toward(pace, clampf(far * 3.0, -0.25, 0.7) * clampf(cos(turn), 0.0, 1.0) if sat < 0.35 else 0.0, delta * 1.6)
		position += Vector3(sin(rotation.y), 0, cos(rotation.y)) * pace * delta
		_pose(delta, 0.0, 0.0 if absf(far) > 0.2 else low)
		return
	pace = move_toward(pace, 0.0, delta * 3.0)
	_pose(delta, 0.0, 1.0)
	eating += delta
	if eating > 1.5:
		eating = 0.7
		bite.set_meta("eaten", true)
		bite = null
		goal = position
		wait_time = 5.0
