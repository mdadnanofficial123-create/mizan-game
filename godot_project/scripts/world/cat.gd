extends "res://scripts/interactable.gd"
## A street cat. Strolls near its own spot, sits, and can be stroked.

const Kit := preload("res://scripts/world/kit.gd")

const LINES := ["It pushes its head into your palm and closes its eyes.", "It purrs like a very small engine.", "It allows this, for exactly as long as it wants.", "It rolls over, trusts you for a moment, and thinks better of it."]

var centre := Vector3.ZERO
var goal := Vector3.ZERO
var wait_time := 1.0
var legs: Array[Node3D] = []
var tail: Node3D
var body: Node3D
var time := 0.0
var strokes := 0
var fine := true  # Not lying hurt.
var scared := false
var bite: Node3D  # A piece of bread that lies there for it: systems/feeding.gd.
var eating := 0.0

func setup(at: Vector3, fur: Color, patch: Color) -> void:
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
	var m := Kit.mat(fur)
	var p := Kit.mat(patch)
	Kit.blob(body, Vector3(0, 0.2, 0), Vector3(0.075, 0.08, 0.17), m, 12)
	Kit.blob(body, Vector3(0.01, 0.25, -0.03), Vector3(0.06, 0.045, 0.1), p, 10)
	Kit.blob(body, Vector3(0, 0.29, 0.2), Vector3(0.062, 0.058, 0.06), m, 12)
	Kit.blob(body, Vector3(0, 0.275, 0.255), Vector3(0.028, 0.02, 0.02), Kit.mat(Color("f4f0e6")), 8)
	Kit.blob(body, Vector3(0, 0.283, 0.274), Vector3(0.008, 0.006, 0.005), Kit.mat(Color("c98080")), 6)
	for s: float in [-1.0, 1.0]:
		Kit.put(body, Kit.lathe([Vector2(0.022, 0), Vector2(0, 0.05)], 4), p, Vector3(s * 0.038, 0.33, 0.195))
		Kit.blob(body, Vector3(s * 0.026, 0.302, 0.252), Vector3(0.009, 0.011, 0.006), Kit.mat(Color("7fae3c"), 0.2), 7)
		for z: float in [-0.11, 0.11]:
			var leg := Node3D.new()
			leg.position = Vector3(s * 0.045, 0.17, z)
			body.add_child(leg)
			Kit.limb(leg, Vector3.ZERO, Vector3(0, -0.16, 0.005), 0.024, 0.018, m, 7)
			legs.append(leg)
	tail = Node3D.new()
	tail.position = Vector3(0, 0.23, -0.16)
	body.add_child(tail)
	Kit.limb(tail, Vector3.ZERO, Vector3(0, 0.12, -0.12), 0.018, 0.015, m, 6)
	Kit.limb(tail, Vector3(0, 0.12, -0.12), Vector3(0, 0.25, -0.11), 0.015, 0.01, p, 6)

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
	tail.rotation.z = sin(time * 1.7) * 0.3
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var far := player.global_position.distance_to(global_position) if player else 99.0
	if far > 60.0:
		return
	if is_instance_valid(bite):
		_eat(delta)
		return
	var to := goal - position
	to.y = 0.0
	if to.length() < 0.1 or far < 1.6:
		for l in legs:
			l.rotation.x = 0.0
		body.rotation.x = lerpf(body.rotation.x, -0.28, delta * 4.0)  # Sits back a little.
		wait_time -= delta
		if wait_time < 0.0 and far > 1.6:
			wait_time = randf_range(2.0, 7.0)
			goal = centre + Vector3(randf_range(-2.4, 2.4), 0, randf_range(-1.6, 1.6))
		return
	body.rotation.x = lerpf(body.rotation.x, 0.0, delta * 6.0)
	position += to.normalized() * 0.6 * delta
	rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), delta * 5.0)
	for i in 4:
		legs[i].rotation.x = sin(time * 9.0 + (0.0 if i in [0, 3] else PI)) * 0.5

## Goes to the bread, and eats with its head down.
func _eat(delta: float) -> void:
	var to := bite.global_position - global_position
	to.y = 0.0
	rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), delta * 6.0)
	var far := to.length() - 0.27  # The mouth is that far ahead.
	if absf(far) > 0.05:
		eating = 0.0
		body.rotation.x = lerpf(body.rotation.x, 0.0, delta * 6.0)
		position += to.normalized() * clampf(far * 3.0, -0.3, 0.75) * delta
		for i in 4:
			legs[i].rotation.x = sin(time * 11.0 + (0.0 if i in [0, 3] else PI)) * 0.5
		return
	eating += delta
	body.rotation.x = lerpf(body.rotation.x, 0.42 + sin(time * 14.0) * 0.05, delta * 9.0)
	for l in legs:
		l.rotation.x = -body.rotation.x  # The legs stay upright.
	if eating > 0.9:
		eating = 0.0
		bite.set_meta("eaten", true)
		bite = null
		goal = position
		wait_time = 3.0
