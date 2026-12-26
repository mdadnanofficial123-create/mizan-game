extends CharacterBody3D
## Scene: CharacterBody3D (this script) + CollisionShape3D (capsule) + one age .glb named "Model".
## Controls: WASD/arrows move, Shift run, Space jump, E interact, Q pick up.

@export var walk_speed := 2.0
@export var run_speed := 4.5
@export var jump_velocity := 4.5
@export var turn_speed := 12.0
@export var interact_range := 1.5

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var anim: AnimationPlayer
var model: Node3D
var busy := false          # true while interact / pick_up plays
var was_on_floor := true
var landing := 0.0

func _ready() -> void:
	_add_key("move_left", [KEY_A, KEY_LEFT])
	_add_key("move_right", [KEY_D, KEY_RIGHT])
	_add_key("move_forward", [KEY_W, KEY_UP])
	_add_key("move_back", [KEY_S, KEY_DOWN])
	_add_key("run", [KEY_SHIFT])
	_add_key("jump", [KEY_SPACE])
	_add_key("interact", [KEY_E])
	_add_key("pick_up", [KEY_Q])
	if has_node("Model"):
		_use_model($Model)

func _add_key(action: String, keys: Array) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	for k in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
		InputMap.action_add_event(action, e)

## Call this at a new chapter: player.set_age(preload("res://mizan_characters/elder.glb"))
func set_age(scene: PackedScene) -> void:
	if model:
		remove_child(model)
		model.queue_free()
	var m := scene.instantiate() as Node3D
	m.name = "Model"
	add_child(m)
	busy = false
	_use_model(m)

func _use_model(m: Node3D) -> void:
	model = m
	anim = m.find_child("AnimationPlayer", true, false) as AnimationPlayer
	for n in ["idle", "walk", "run", "talk"]:
		var full := _clip(n)
		if full != "":
			anim.get_animation(full).loop_mode = Animation.LOOP_LINEAR
	anim.animation_finished.connect(_on_animation_finished)
	_play("idle")

# Godot may or may not keep the "_loop" suffix on import, so accept both.
func _clip(n: String) -> String:
	for c in [n, n + "_loop"]:
		if anim.has_animation(c):
			return c
	return ""

func _play(n: String) -> void:
	var c := _clip(n)
	if c != "" and anim.current_animation != c:
		anim.play(c, 0.15)

func _on_animation_finished(_name: StringName) -> void:
	busy = false

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta

	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := Vector3(input.x, 0, input.y)    # world axes: suits a fixed camera
	var running := Input.is_action_pressed("run")
	var speed := run_speed if running else walk_speed
	if busy:
		dir = Vector3.ZERO
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed

	if not busy and is_on_floor():
		if Input.is_action_just_pressed("jump"):
			velocity.y = jump_velocity
			_play("jump")
		elif Input.is_action_just_pressed("interact"):
			_act("interact")
		elif Input.is_action_just_pressed("pick_up"):
			_act("pick_up")

	move_and_slide()

	if model == null:
		return
	if dir.length() > 0.1:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(dir.x, dir.z), turn_speed * delta)

	landing = max(landing - delta, 0.0)
	var grounded := is_on_floor()
	if grounded and not was_on_floor:
		landing = 0.25
		_play("land")
	was_on_floor = grounded

	if busy or not grounded or velocity.y > 0.0:
		return
	if dir.length() > 0.1:
		_play("run" if running else "walk")
	elif landing <= 0.0:
		_play("idle")

func _act(n: String) -> void:
	busy = true
	velocity = Vector3.ZERO
	_play(n)
	# Any node in the "interactable" group with an interact(player, action) method.
	for node in get_tree().get_nodes_in_group("interactable"):
		if node is Node3D and global_position.distance_to(node.global_position) <= interact_range:
			if node.has_method("interact"):
				node.interact(self, n)
				break
