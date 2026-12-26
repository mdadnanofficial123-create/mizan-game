extends CharacterBody3D
## Scene: CharacterBody3D + CollisionShape3D + child + SpringArm3D + Camera3D.
## Controls: WASD/arrows move, Shift run, Space jump, mouse look, wheel zoom, E interact.

signal focus_changed(spot: Node)
signal got_off

const Door := preload("res://scripts/world/door.gd")
const Postures := preload("res://scripts/world/postures.gd")
const Controls := preload("res://scripts/controls.gd")
const Moves := preload("res://scripts/world/moves.gd")
const Look := preload("res://scripts/world/character_look.gd")

@export var walk_speed := 3.5
@export var run_speed := 6.0
@export var jump_velocity := 4.5
@export var turn_speed := 12.0
@export var mouse_sensitivity := 0.003

@onready var spring_arm: SpringArm3D = $SpringArm3D

var model: Node3D
var tall := 1.3
var carrying := false
var seat := {}  # The bench or chair the player is sitting on.
var crouched := false
var sat := 0.0
var stance := ""  # "guard" while somebody is angry with the player.
var blocking := false
var dodging := 0.0
var shove := Vector3.ZERO  # Pushed by someone, or stepping aside.
var down := false
var winded := false  # Out of breath in a race.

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
	Controls.add()
	spring_arm.add_excluded_object(get_rid())
	_use_model(Look.person(kind, {}), PI)

## Gives the player the body and clothes of the current life stage.
func dress(body_kind: String, look: Dictionary) -> void:
	if Look.body_name(body_kind, look) == Look.skeleton_of(model).get_meta("body"):
		Look.apply(model, body_kind, look)
		return
	kind = body_kind
	var turn := model.rotation.y
	model.queue_free()
	_use_model(Look.person(kind, look), turn)

func _use_model(m: Node3D, turn: float) -> void:
	model = m
	add_child(m)
	m.rotation.y = turn
	tall = Look.height(m)
	anim = m.get_node("AnimationPlayer") as AnimationPlayer
	_play("idle")

func _play(n: String) -> void:
	anim.speed_scale = 1.0
	if anim.current_animation != n:
		anim.play(n, 0.18)

## Plays a one-off clip such as "pick_up" or "interact" before walking resumes.
func act(n: String) -> void:
	anim.speed_scale = 1.0
	anim.play(n, 0.1)
	action_time = minf(anim.get_animation(n).length, 0.9)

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
		if ride == null and seat.is_empty():
			_play("carry" if carrying else "idle")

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
	elif event.is_action_pressed("interact") and not event.is_echo() and not frozen and not seat.is_empty():
		get_viewport().set_input_as_handled()
		stand_up()
	elif event.is_action_pressed("interact") and not event.is_echo() and not frozen and focus:
		get_viewport().set_input_as_handled()
		face((focus as Node3D).global_position)
		if focus is Door:
			act("interact")
		focus.call("use")

func _physics_process(delta: float) -> void:
	spring_arm.rotation = Vector3(pitch, yaw, 0)
	if frozen:
		return
	spring_arm.spring_length = lerpf(spring_arm.spring_length, minf(zoom, 2.4) if indoors else zoom, minf(1.0, delta * 6.0))
	if ride:
		_cycle(delta)
		return
	if not seat.is_empty():
		sat += delta
		if sat > 0.7 and Input.get_vector("move_left", "move_right", "move_forward", "move_back").length() > 0.1:
			stand_up()
		return
	action_time = maxf(action_time - delta, 0.0)
	dodging = maxf(dodging - delta, 0.0)
	shove = shove.move_toward(Vector3.ZERO, delta * 9.0)
	if not is_on_floor():
		velocity.y -= gravity * delta
	if stance != "" and Input.is_action_just_pressed("jump") and is_on_floor() and action_time <= 0.0:
		dodge()
	elif Input.is_action_just_pressed("jump") and is_on_floor() and action_time <= 0.0:
		velocity.y = jump_velocity
		_play("jump")

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var move_dir := (Basis(Vector3.UP, yaw) * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	if action_time > 0.0:
		move_dir = Vector3.ZERO
	if blocking:
		move_dir *= 0.35
	crouched = Input.is_action_pressed("crouch") and is_on_floor()
	var speed := 1.3 if crouched else (run_speed if Input.is_action_pressed("run") and not winded else walk_speed)
	velocity.x = move_toward(velocity.x, move_dir.x * speed, speed * delta * 10.0)
	velocity.z = move_toward(velocity.z, move_dir.z * speed, speed * delta * 10.0)
	if shove.length() > 0.1:
		velocity.x = shove.x
		velocity.z = shove.z
	move_and_slide()
	if global_position.y < -5.0:
		global_position = Vector3(0, 0.5, 1)

	if move_dir.length() > 0.1 and not blocking:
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
	if blocking:
		_play("blocking")
	elif move_dir.length() > 0.1:
		var gait := Moves.gait(tall, Vector2(velocity.x, velocity.z).length(), carrying, crouched)
		_play(gait[0])
		anim.speed_scale = gait[1]
	elif landing <= 0.0:
		_play("crouched" if crouched else ("carry" if carrying else (stance if stance != "" else "idle")))

## Steps out of the way, to the side the player is moving or to the right.
func dodge() -> void:
	var side := -1.0 if Input.is_action_pressed("move_left") else 1.0
	act("dodge")
	dodging = 0.5
	shove = Basis(Vector3.UP, model.rotation.y) * Vector3(-side, 0, -0.35) * 3.6

# --- Sitting -----------------------------------------------------------------

## Sits on a bench or chair. A child's feet do not reach the ground, as in life.
func sit(s: Dictionary) -> void:
	if s.is_empty() or not seat.is_empty() or ride:
		return
	seat = s
	sat = 0.0
	velocity = Vector3.ZERO
	_set_focus(null, "")
	var lift: float = maxf(0.0, float(s["high"]) + 0.05 * tall - 0.305 * tall) if s.has("high") else 0.0
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	t.tween_property(self, "global_position", s["pos"] + Vector3(0, lift, 0), 0.55)
	t.tween_property(model, "rotation:y", model.rotation.y + angle_difference(model.rotation.y, s["yaw"]), 0.35)
	Postures.apply(model, s.get("pose", "bench"), 0.55)
	focus_prompt = "Get up"
	focus_changed.emit(null)

func stand_up() -> void:
	if seat.is_empty():
		return
	var s := seat
	seat = {}
	focus_prompt = ""
	focus_changed.emit(null)
	if s.has("high") and global_position.distance_to(s["pos"]) < 1.5:
		global_position = s["pos"] + Vector3(sin(s["yaw"]), 0.0, cos(s["yaw"])) * 0.62 + Vector3(0, 0.03, 0)
	Postures.release(model)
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
