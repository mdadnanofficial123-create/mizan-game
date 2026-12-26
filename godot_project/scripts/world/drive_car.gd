extends CharacterBody3D
## The family car. An adult can drive it. It brakes by itself for anyone in the way.

const Car := preload("res://scripts/world/car.gd")
const Roads := preload("res://scripts/world/roads.gd")

const Player := preload("res://scripts/player.gd")

const TOP := 13.0
const HALF := 2.1

signal ran_red

var driving := false
var speed := 0.0
var people := Callable()  # Everyone in the street, as [position, radius].
var traffic: Node3D
var junction: Variant = null
var braking := false
var shape: CollisionShape3D

func _init() -> void:
	add_child(Car.build("car", Color("4f7a8c")))
	shape = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.72, 1.3, 4.2)
	shape.shape = box
	shape.position.y = 0.85
	add_child(shape)
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING

func show_car(on: bool) -> void:
	visible = on
	shape.set_deferred("disabled", not on)

func _physics_process(delta: float) -> void:
	if not driving:
		speed = 0.0
		return
	var pedal := Input.get_action_strength("move_forward") - Input.get_action_strength("move_back")
	if Input.is_action_pressed("jump"):
		speed = move_toward(speed, 0.0, delta * 12.0)
	elif pedal > 0.0:
		speed = move_toward(speed, TOP, delta * (4.5 if speed >= 0.0 else 12.0))
	elif pedal < 0.0:
		speed = move_toward(speed, -3.5, delta * (10.0 if speed > 0.0 else 3.0))
	else:
		speed = move_toward(speed, 0.0, delta * 2.0)
	_mind_people()
	var steer := Input.get_action_strength("move_left") - Input.get_action_strength("move_right")
	rotation.y += steer * clampf(speed / 5.0, -1.0, 1.0) * lerpf(1.5, 0.8, absf(speed) / TOP) * delta
	velocity = basis.z * speed
	var before := global_position
	move_and_slide()
	Player.shove_things(self, 2.0 + absf(speed))
	global_position.y = 0.02
	var real := (global_position - before).dot(basis.z) / delta
	if absf(real) < absf(speed) * 0.6:
		speed = real
	_mind_lights()

func _mind_people() -> void:
	braking = false
	var way := basis.z * (1.0 if speed >= 0.0 else -1.0)
	for o: Array in people.call():
		var to: Vector3 = o[0] - global_position
		var ahead: float = to.dot(way) - HALF - o[1]
		if absf(to.dot(basis.x)) < 1.15 + o[1] and to.dot(way) > 0.0 and ahead < 0.9 + speed * speed / 18.0:
			braking = true
			speed = signf(speed) * minf(absf(speed), sqrt(maxf(ahead - 0.7, 0.0) * 18.0))

func _mind_lights() -> void:
	var here: Variant = null
	for n: Vector2i in traffic.junctions:
		var to := global_position - Roads.at(n)
		if maxf(absf(to.x), absf(to.z)) < 5.0:
			here = n
	if here != null and here != junction and speed > 1.0:
		var d := Vector2i(roundi(basis.z.x), roundi(basis.z.z))
		var j: Dictionary = traffic.junctions[here]
		if j["lit"] and here - d in j["ways"] and traffic._light(j, here - d) == "red":
			ran_red.emit()
	junction = here
