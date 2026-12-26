extends CharacterBody3D
## Scene: CharacterBody3D + CollisionShape3D + child + SpringArm3D + Camera3D.
## Controls: WASD/arrows move, Shift run, Space jump, mouse look, wheel zoom, E interact.

signal focus_changed(spot: Node)
signal got_off

const Postures := preload("res://scripts/world/postures.gd")
const Look := preload("res://scripts/world/character_look.gd")

@export var walk_speed := 3.5
@export var run_speed := 6.0
@export var jump_velocity := 4.5
@export var turn_speed := 12.0
@export var mouse_sensitivity := 0.003

@onready var spring_arm: SpringArm3D = $SpringArm3D
@onready var model: Node3D = $child

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var anim: AnimationPlayer
var was_on_floor := true
var landing := 0.0
var yaw := 0.0
var pitch := -0.3
var frozen := false
var action_time := 0.0
var focus: Node
var focus_prompt := ""
var zoom := 3.5
var indoors := false
var kind := "child"
var ride: Node3D  # The bicycle, while riding.
var ride_speed := 0.0
var pedal := 0.0

func _ready() -> void:
	add_to_group("player")
	spring_arm.add_excluded_object(get_rid())
	model.rotation.y = PI
	_use_model(model)

## Gives the player the body and clothes of the current life stage.
func dress(body_kind: String, look: Dictionary) -> void:
	if body_kind == kind:
		Look.clear(model)
	else:
		kind = body_kind
		var turn := model.rotation.y
		model.queue_free()
		var body := (load("res://assets/ready/characters/%s.glb" % kind) as PackedScene).instantiate() as Node3D
		add_child(body)
		body.rotation.y = turn
		_use_model(body)
	Look.apply(model, kind, look)

func _use_model(m: Node3D) -> void:
	model = m
	anim = m.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim:
		for n: String in ["idle", "walk", "run", "talk"]:
			var full := _clip(n)
			if full != "":
				anim.get_animation(full).loop_mode = Animation.LOOP_LINEAR
		_play("idle")

func _clip(n: String) -> String:
	if anim:
		for c: String in [n, n + "_loop"]:
			if anim.has_animation(c):
				return c
	return ""

func _play(n: String) -> void:
	var c := _clip(n)
	if c != "" and anim.current_animation != c:
		anim.play(c, 0.15)

## Plays a one-off clip such as "pick_up" or "interact" before walking resumes.
func act(n: String) -> void:
	var c := _clip(n)
	if c != "":
		anim.play(c, 0.1)
		action_time = minf(anim.get_animation(c).length, 0.9)

func face(point: Vector3) -> void:
	var to := point - global_position
	if Vector2(to.x, to.z).length() > 0.05:
		model.rotation.y = atan2(to.x, to.z)

func set_frozen(value: bool) -> void:
	frozen = value
	velocity = Vector3.ZERO
	ride_speed = 0.0
	if value:
		_set_focus(null, "")
		if ride == null:
			_play("idle")

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x * mouse_sensitivity
		pitch = clampf(pitch - event.relative.y * mouse_sensitivity, deg_to_rad(-70), deg_to_rad(15))
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom = maxf(1.8, zoom - 0.3)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom = minf(6.5, zoom + 0.3)
	elif event.is_action_pressed("interact") and not event.is_echo() and not frozen and ride:
		get_viewport().set_input_as_handled()
		got_off.emit()
	elif event.is_action_pressed("interact") and not event.is_echo() and not frozen and focus:
		get_viewport().set_input_as_handled()
		face((focus as Node3D).global_position)
		focus.call("use")

func _physics_process(delta: float) -> void:
	spring_arm.rotation = Vector3(pitch, yaw, 0)
	if frozen:
		return
	spring_arm.spring_length = lerpf(spring_arm.spring_length, minf(zoom, 2.4) if indoors else zoom, minf(1.0, delta * 6.0))
	if ride:
		_cycle(delta)
		return
	action_time = maxf(action_time - delta, 0.0)
	if not is_on_floor():
		velocity.y -= gravity * delta
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity
		_play("jump")

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var move_dir := (Basis(Vector3.UP, yaw) * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	if action_time > 0.0:
		move_dir = Vector3.ZERO
	var running := Input.is_action_pressed("run")
	var speed := run_speed if running else walk_speed
	velocity.x = move_toward(velocity.x, move_dir.x * speed, speed * delta * 10.0)
	velocity.z = move_toward(velocity.z, move_dir.z * speed, speed * delta * 10.0)
	move_and_slide()
	if global_position.y < -5.0:
		global_position = Vector3(0, 0.5, 1)

	if move_dir.length() > 0.1:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(move_dir.x, move_dir.z), turn_speed * delta)

	landing = maxf(landing - delta, 0.0)
	var grounded := is_on_floor()
	if grounded and not was_on_floor:
		landing = 0.25
		_play("land")
	was_on_floor = grounded
	_find_focus()

	if anim == null or not grounded or velocity.y > 0.0 or action_time > 0.0:
		return
	if move_dir.length() > 0.1:
		_play("run" if running else "walk")
	elif landing <= 0.0:
		_play("idle")

# --- Bicycle -----------------------------------------------------------------

func bike_size() -> float:
	var sk := Look.skeleton_of(model)
	return sk.get_bone_global_rest(sk.find_bone("hips")).origin.y / 0.56

func mount(bike: Node3D) -> void:
	ride = bike
	ride.scale = Vector3.ONE * bike_size()
	ride_speed = 0.0
	_set_focus(null, "")
	Postures.apply(model, "cycle", 0.25)

func dismount() -> void:
	ride = null
	velocity = Vector3.ZERO
	Postures.release(model)
	model.rotation.z = 0.0
	_play("idle")

func _cycle(delta: float) -> void:
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var want := Basis(Vector3.UP, yaw) * Vector3(input_dir.x, 0, input_dir.y)
	var top := 9.0 if Input.is_action_pressed("run") else 6.0
	var pushing := want.length() > 0.1
	ride_speed = move_toward(ride_speed, top if pushing else 0.0, delta * (4.0 if pushing else 5.0))
	var lean := 0.0
	if pushing:
		var turn := angle_difference(model.rotation.y, atan2(want.x, want.z))
		var step := clampf(turn, -2.8 * delta, 2.8 * delta)
		model.rotation.y += step
		if absf(turn) > 1.6:
			ride_speed = minf(ride_speed, 2.5)
		lean = -clampf(step / delta * ride_speed * 0.018, -0.25, 0.25)
	model.rotation.z = lerpf(model.rotation.z, lean, delta * 6.0)
	var ahead := Vector3(sin(model.rotation.y), 0, cos(model.rotation.y))
	velocity = Vector3(ahead.x * ride_speed, velocity.y - gravity * delta if not is_on_floor() else 0.0, ahead.z * ride_speed)
	move_and_slide()
	ride_speed = minf(ride_speed, Vector2(velocity.x, velocity.z).length() + 0.3)
	pedal += ride_speed * delta * (2.2 if pushing else 0.0)
	var roll := ride_speed * delta / (0.24 * ride.scale.x)
	ride.get_node("Back").rotate_x(roll)
	ride.get_node("Front").rotate_x(roll)
	ride.get_node("Pedals").rotation.x = pedal
	var sk := Look.skeleton_of(model)
	for side: String in ["L", "R"]:
		var a := pedal + (0.0 if side == "L" else PI)
		var x := 0.12 if side == "L" else -0.12
		Postures.aim(sk, "thigh." + side, Vector3(x, -0.62 - 0.28 * cos(a), 0.75 + 0.12 * sin(a)))
		Postures.aim(sk, "shin." + side, Vector3(0, -1, -0.38 + 0.25 * sin(a)))

func _find_focus() -> void:
	var best: Node = null
	var best_score := 2.0
	var best_prompt := ""
	for spot: Node3D in get_tree().get_nodes_in_group("interactable"):
		var to := spot.global_position - global_position
		var score := Vector2(to.x, to.z).length() / float(spot.get("radius"))
		if score >= 1.0:
			continue
		if spot.get("minor"):
			score += 1.0
		if score < best_score:
			var text: String = spot.call("prompt")
			if text != "":
				best = spot
				best_score = score
				best_prompt = text
	_set_focus(best, best_prompt)

func _set_focus(spot: Node, text: String) -> void:
	if spot != focus or text != focus_prompt:
		focus = spot
		focus_prompt = text
		focus_changed.emit(spot)
