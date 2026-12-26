extends CharacterBody3D
## Scene: CharacterBody3D + CollisionShape3D + child + SpringArm3D + Camera3D.
## Controls: WASD/arrows move, Shift run, Space jump, Mouse look camera.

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

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if model:
		_use_model(model)

func _use_model(m: Node3D) -> void:
	model = m
	anim = m.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim:
		for n in ["idle", "walk", "run", "talk", "idle_loop", "walk_loop", "run_loop", "talk_loop"]:
			var full := _clip(n)
			if full != "" and anim.has_animation(full):
				anim.get_animation(full).loop_mode = Animation.LOOP_LINEAR
		anim.animation_finished.connect(_on_animation_finished)
		_play("idle")

func _clip(n: String) -> String:
	if not anim:
		return ""
	for c in [n, n + "_loop"]:
		if anim.has_animation(c):
			return c
	return ""

func _play(n: String) -> void:
	if not anim:
		return
	var c := _clip(n)
	if c != "" and anim.current_animation != c:
		anim.play(c, 0.15)

func _on_animation_finished(_name: StringName) -> void:
	pass

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		if spring_arm:
			spring_arm.rotate_x(-event.relative.y * mouse_sensitivity)
			spring_arm.rotation.x = clamp(spring_arm.rotation.x, deg_to_rad(-70), deg_to_rad(30))
			
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta

	# Handle Jump
	if Input.is_action_just_pressed("ui_accept") and is_on_floor():
		velocity.y = jump_velocity
		_play("jump")

	var input_dir := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	var camera := get_viewport().get_camera_3d()
	var camera_transform := camera.global_transform if camera else global_transform
	var forward := -camera_transform.basis.z
	var right := camera_transform.basis.x
	forward.y = 0.0
	right.y = 0.0
	forward = forward.normalized()
	right.normalized()

	var move_dir := (forward * -input_dir.y + right * input_dir.x).normalized()
	var running := Input.is_action_pressed("run") if InputMap.has_action("run") else false
	var speed := run_speed if running else walk_speed

	if move_dir:
		velocity.x = move_dir.x * speed
		velocity.z = move_dir.z * speed
	else:
		velocity.x = move_to_desired(velocity.x, 0.0, speed * delta * 10.0)
		velocity.z = move_to_desired(velocity.z, 0.0, speed * delta * 10.0)

	move_and_slide()

	if model != null and move_dir.length() > 0.1:
		var target_angle = atan2(move_dir.x, move_dir.z)
		model.rotation.y = lerp_angle(model.rotation.y, target_angle, turn_speed * delta)

	landing = max(landing - delta, 0.0)
	var grounded := is_on_floor()
	if grounded and not was_on_floor:
		landing = 0.25
		_play("land")
	was_on_floor = grounded

	if anim == null or not grounded or velocity.y > 0.0:
		return
	if move_dir.length() > 0.1:
		_play("run" if running else "walk")
	elif landing <= 0.0:
		_play("idle")

func move_to_desired(current: float, target: float, max_change: float) -> float:
	if abs(target - current) <= max_change:
		return target
	return current + sign(target - current) * max_change

