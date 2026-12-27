extends CharacterBody3D
## Scene: CharacterBody3D + CollisionShape3D + child + SpringArm3D + Camera3D.
## Controls: WASD/arrows move, Shift run, Space jump, mouse look, wheel zoom, E interact.

signal focus_changed(spot: Node)
signal got_off
signal splashed
signal fell(speed: float)
signal stepped
signal jumped

const Options := preload("res://scripts/options.gd")
const Door := preload("res://scripts/world/door.gd")
const Postures := preload("res://scripts/world/postures.gd")
const Controls := preload("res://scripts/controls.gd")
const Moves := preload("res://scripts/world/moves.gd")
const Recorded := preload("res://scripts/world/recorded.gd")
const Look := preload("res://scripts/world/character_look.gd")

@export var walk_speed := 2.15
@export var run_speed := 5.8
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
var lock: Node3D  # The opponent the body stays turned to in a fight.
var dodging := 0.0
var shove := Vector3.ZERO  # Pushed by someone, or stepping aside.
var down := false
var winded := false  # Out of breath in a race.
var world: Node3D
var pace := 1.0  # Slower with a heavy bag or a heavy body.
var limp := false  # Badly hurt.
var sprint := false  # Running in this very step. body.gd takes breath for it.
var swimming := false
var ladder := {}
var stroke := 0.0
var falling := 0.0
var strode := 0.0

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
var zoom := 2.9
var indoors := false
var kind := "child"
var ride: Node3D  # The bicycle, while riding.
var ride_speed := 0.0
var pedal := 0.0
var alive: Node
var was_at := Vector3.ZERO
var turned := 0.0
var rising := 0.0  # Getting up from a seat.
var speed_before := 0.0
var brolly: Node3D  # An open umbrella.
var interest: Variant = null  # Somebody the player speaks with.

func _ready() -> void:
	add_to_group("player")
	Controls.add()
	spring_arm.add_excluded_object(get_rid())
	# A ball instead of a thin ray: it stays clear of ledges, frames and corners, so the view does not end up inside them.
	var ball := SphereShape3D.new()
	ball.radius = 0.2
	spring_arm.shape = ball
	spring_arm.margin = 0.05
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
	alive = Look.Alive.of(m)
	alive.feet_rays = true
	alive.feet_not = [get_rid()] as Array[RID]
	anim = m.get_node("AnimationPlayer") as AnimationPlayer
	_play("idle")

func _play(n: String) -> void:
	anim.speed_scale = 1.0
	if anim.current_animation != n:
		anim.play(n, 0.24)

## Plays a one-off clip such as "pick_up" or "interact" before walking resumes.
func act(n: String) -> void:
	anim.speed_scale = 1.0
	anim.play(n, 0.16)
	action_time = minf(anim.get_animation(n).length, 0.9)

func face(point: Vector3) -> void:
	var to := point - global_position
	if Vector2(to.x, to.z).length() > 0.05:
		var t := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_trans(Tween.TRANS_SINE)
		var from := model.rotation.y
		var by := angle_difference(from, atan2(to.x, to.z))
		t.tween_method(func(k: float) -> void: model.rotation.y = from + by * k, 0.0, 1.0, 0.08 + 0.07 * absf(by))

## The hand goes to the thing itself: a door handle, a shelf, a tap.
func touch(at: Vector3, hold := 0.2) -> void:
	var shoulder := global_position + Vector3(0, tall * 0.8, 0)
	if Vector2(at.x - shoulder.x, at.z - shoulder.z).length() < tall * 0.75:
		alive.touch(at, hold)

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
		yaw -= event.relative.x * mouse_sensitivity * Options.value("look")
		pitch = clampf(pitch - event.relative.y * mouse_sensitivity * Options.value("look") * (-1.0 if Options.on("invert") else 1.0), deg_to_rad(-70), deg_to_rad(15))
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
			touch(focus.handle(global_position), 0.15)
		focus.call("use")

func _physics_process(delta: float) -> void:
	sprint = false
	spring_arm.rotation = Vector3(pitch, yaw, 0)
	# After a jump to another place nothing may glide across the city.
	if global_position.distance_squared_to(was_at) > 6.0:
		reset_physics_interpolation()
	was_at = global_position
	_carry_body(delta)
	if frozen:
		return
	if rising > 0.0:
		rising -= delta
		return
	if not ladder.is_empty():
		_climb(delta)
		return
	if _swim(delta):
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
	elif Input.is_action_just_pressed("jump") and is_on_floor() and action_time <= 0.0 and mantle():
		return
	elif Input.is_action_just_pressed("jump") and is_on_floor() and action_time <= 0.0:
		velocity.y = jump_velocity
		jumped.emit()
		_play("jump")

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var move_dir := (Basis(Vector3.UP, yaw) * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	if action_time > 0.0:
		move_dir = Vector3.ZERO
	if blocking:
		move_dir *= 0.35
	crouched = Input.is_action_pressed("crouch") and is_on_floor()
	sprint = Input.is_action_pressed("run") and not winded and not crouched and not blocking and move_dir.length() > 0.1 and is_on_floor()
	var hurry := sprint or (Input.is_action_pressed("run") and not winded and not is_on_floor())
	var speed := 1.3 if crouched else (run_speed if hurry else walk_speed) * pace * (0.7 if limp else 1.0)
	# Weight: getting going takes a step, stopping a little less.
	var flat := Vector2(velocity.x, velocity.z).move_toward(Vector2(move_dir.x, move_dir.z) * speed, delta * ((7.0 + speed * 2.2) if move_dir.length() > 0.1 else 9.0 + speed * 3.0))
	velocity.x = flat.x
	velocity.z = flat.y
	if shove.length() > 0.1:
		velocity.x = shove.x
		velocity.z = shove.z
	falling = minf(falling, velocity.y) if not is_on_floor() else falling
	move_and_slide()
	shove_things(self, 2.2)
	if is_on_floor():
		strode += Vector2(velocity.x, velocity.z).length() * delta
		if strode > 0.42 * tall + 0.05 * Vector2(velocity.x, velocity.z).length():
			strode = 0.0
			stepped.emit()
	if global_position.y < -5.0:
		global_position = Vector3(0, 0.5, 1)

	var facing_foe: bool = lock != null and is_instance_valid(lock) and stance != "" and not Input.is_action_pressed("run")
	if facing_foe:
		var to := lock.global_position - global_position
		model.rotation.y = lerp_angle(model.rotation.y, atan2(to.x, to.z), minf(1.0, 11.0 * delta))
	elif move_dir.length() > 0.1 and not blocking:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(move_dir.x, move_dir.z), turn_speed * delta)

	landing = maxf(landing - delta, 0.0)
	var grounded := is_on_floor()
	if grounded and not was_on_floor:
		landing = 0.25
		_play("land")
		if falling < -9.0:
			fell.emit(-falling)
		falling = 0.0
	was_on_floor = grounded
	_find_focus()

	if anim == null or not grounded or velocity.y > 0.0 or action_time > 0.0:
		return
	if blocking:
		_play("blocking")
	elif flat.length() > 0.35 and facing_foe:
		var ahead := Vector3(flat.x, 0, flat.y).dot(model.global_basis.z)
		Moves.stride(anim, "guard_walk", flat.length() / Moves.natural_speed(tall, "guard_walk") * (1.0 if ahead > -0.2 else -1.0))
	elif flat.length() > 0.35:
		var gait := Moves.gait(tall, flat.length(), carrying or holds_brolly(), crouched, anim.current_animation)
		Moves.stride(anim, gait[0], gait[1])
	elif landing <= 0.0:
		_play("crouched" if crouched else ("carry" if carrying or holds_brolly() else (stance if stance != "" else "idle")))

## The trunk leans into speed and bends, and the eyes rest on what is near.
func _carry_body(delta: float) -> void:
	var now := Vector2(velocity.x, velocity.z).length() if not frozen and ride == null and seat.is_empty() and not swimming and ladder.is_empty() else 0.0
	var turn := angle_difference(turned, model.rotation.y) / delta
	turned = model.rotation.y
	alive.feet_on = anim != null and anim.is_playing() and is_on_floor() and ride == null and seat.is_empty() and not swimming and ladder.is_empty() and not down
	alive.feet_speed = now
	alive.lean_goal = Vector2(clampf((now - speed_before) / delta * 0.014, -0.10, 0.13), clampf(-turn * now * 0.014, -0.16, 0.16)) if now > 0.1 else Vector2.ZERO
	speed_before = now
	var at: Variant = interest
	if at == null and focus and is_instance_valid(focus) and not swimming:
		at = (focus as Node3D).global_position
		if at.y < global_position.y + 0.3:
			at.y = global_position.y + tall * 0.55
	alive.look_at = at if ride == null and not down else null

## Steps out of the way, to the side the player is moving or to the right.
func holds_brolly() -> bool:
	return brolly != null and brolly.visible

## Opens or closes the umbrella.
func shelter(on: bool) -> void:
	if on and brolly == null:
		brolly = preload("res://scripts/world/walker.gd").umbrella(Color("2f4a5f"), tall)
		model.add_child(brolly)
	if brolly and is_instance_valid(brolly) and brolly.visible != on:
		brolly.visible = on

func dodge() -> void:
	var side := -1.0 if Input.is_action_pressed("move_left") else 1.0
	act("dodge")
	dodging = 0.5
	shove = Basis(Vector3.UP, model.rotation.y) * Vector3(-side, 0, -0.35) * 3.6

## Gives a push to whatever loose thing the body ran into.
static func shove_things(who: CharacterBody3D, force: float) -> void:
	for i in who.get_slide_collision_count():
		var hit := who.get_slide_collision(i)
		var thing := hit.get_collider() as RigidBody3D
		if thing:
			thing.sleeping = false
			thing.apply_impulse(-hit.get_normal() * force * minf(2.0, thing.mass / 3.0) + Vector3(0, 0.15, 0), hit.get_position() - thing.global_position)

# --- Climbing and swimming ---------------------------------------------------

func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 0xFFFFFFFF, [get_rid()]))

## Climbs onto a low wall, a crate or a river bank right in front. Returns false if there is none.
func mantle() -> bool:
	var ahead := Vector3(sin(model.rotation.y), 0, cos(model.rotation.y))
	var base := global_position
	var wall := {}
	for h: float in [0.3, 0.7]:
		wall = _ray(base + Vector3(0, h * tall, 0), base + Vector3(0, h * tall, 0) + ahead * 0.95)
		if not wall.is_empty():
			break
	if wall.is_empty() or wall["collider"] is RigidBody3D or wall["collider"] is AnimatableBody3D or absf(wall["normal"].y) > 0.5:
		return false
	var over: Vector3 = Vector3(wall["position"].x, base.y, wall["position"].z) + ahead * 0.4
	var top := _ray(over + Vector3(0, 1.12 * tall, 0), over + Vector3(0, 0.22 * tall, 0))
	if top.is_empty() or top["normal"].y < 0.7:
		return false
	var room := _ray(top["position"] + Vector3(0, 0.1, 0), top["position"] + Vector3(0, tall * 0.95, 0))
	if not room.is_empty() or not _ray(base + Vector3(0, 0.6, 0), base + Vector3(0, top["position"].y - base.y + 0.6, 0)).is_empty():
		return false
	_leave_water()
	velocity = Vector3.ZERO
	falling = 0.0
	frozen = true
	_haul_up(top["position"] + Vector3(0, 0.05, 0))
	return true

## Hands on the edge, the weight over them, a knee up, and then standing.
func _haul_up(to: Vector3) -> void:
	frozen = true
	anim.speed_scale = 1.0
	alive.flow(0.14)
	anim.play("mantle", 0.0)
	var from := global_position
	var t := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	t.tween_interval(0.14)
	t.tween_property(self, "global_position:y", to.y, 0.44).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.parallel().tween_property(self, "global_position:x", lerpf(from.x, to.x, 0.25), 0.44)
	t.parallel().tween_property(self, "global_position:z", lerpf(from.z, to.z, 0.25), 0.44)
	t.tween_property(self, "global_position", to, 0.30).set_trans(Tween.TRANS_SINE)
	t.tween_interval(0.12)
	t.tween_callback(func() -> void:
		frozen = false
		falling = 0.0
		_play("idle"))

func use_ladder(l: Dictionary) -> void:
	ladder = l
	velocity = Vector3.ZERO
	_set_focus(null, "")
	var high: bool = global_position.y > float(l["top"]) * 0.6
	var out: Vector3 = l["out"]
	# Step up to it, or turn and lower yourself over the edge.
	var hold: Vector3 = l["foot"] + Vector3(0, float(l["top"]) - 0.9 * tall if high else 0.1, 0) - out * 0.12
	rising = 0.45 if high else 0.25
	var t := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_trans(Tween.TRANS_SINE)
	t.tween_property(self, "global_position", hold, rising)
	t.parallel().tween_property(model, "rotation:y", model.rotation.y + angle_difference(model.rotation.y, atan2(out.x, out.z)), rising * 0.8)
	alive.flow(0.25)
	anim.play("climb", 0.0)
	anim.speed_scale = 0.0

func _climb(delta: float) -> void:
	var way := Input.get_axis("move_back", "move_forward")
	global_position.y += way * 1.5 * delta
	# The clip follows the height, so that hands and feet stay on their rungs.
	if anim.current_animation != "climb":
		anim.play("climb", 0.0)
	anim.speed_scale = way * 1.5 / (2.0 * 0.32) * anim.get_animation("climb").length
	var foot: Vector3 = ladder["foot"]
	if global_position.y >= foot.y + float(ladder["top"]) - 0.72 * tall and way > 0.0:
		var edge: Vector3 = foot + ladder["out"] * 1.05 + Vector3(0, float(ladder["top"]) + 0.08, 0)
		ladder = {}
		_haul_up(edge)
	elif global_position.y < foot.y + 0.03 and way < 0.0:
		_off_ladder(global_position)

func _off_ladder(at: Vector3) -> void:
	ladder = {}
	anim.speed_scale = 1.0
	global_position = at
	falling = 0.0
	_play("idle")

func _leave_water() -> void:
	if not swimming:
		return
	swimming = false
	model.rotation.x = 0.0
	model.position = Vector3.ZERO
	anim.speed_scale = 1.0
	_play("idle")

## Swims while the water is deep enough. Returns true when it moved the player.
func _swim(delta: float) -> bool:
	var w: Dictionary = world.water_at(global_position) if world else {}
	var float_at: float = float(w.get("level", 0.0)) - 0.70 * tall
	if w.is_empty() or global_position.y > float_at + (0.35 if swimming else 0.0) or float(w["level"]) - float(w["bed"]) < 0.9 * tall:
		_leave_water()
		return false
	if not swimming:
		swimming = true
		falling = 0.0
		stand_up()
		_set_focus(null, "")
		splashed.emit()
		if anim.current_animation == "":
			Postures.release(model)
	if Input.is_action_just_pressed("jump") and mantle():
		return true
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var want := (Basis(Vector3.UP, yaw) * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	var fast := Input.is_action_pressed("run") and not winded
	var top := (2.4 if fast else 1.5) * (0.6 + 0.4 * pace)
	velocity.x = move_toward(velocity.x, want.x * top, delta * 3.0)
	velocity.z = move_toward(velocity.z, want.z * top, delta * 3.0)
	velocity.y = lerpf(velocity.y, (float_at + sin(Time.get_ticks_msec() * 0.002) * 0.04 - global_position.y) * 3.0, minf(1.0, delta * 12.0))
	var flow: Vector2 = w.get("flow", Vector2.ZERO)
	velocity += Vector3(flow.x, 0, flow.y) * delta * 1.4
	move_and_slide()
	shove_things(self, 0.8)
	var speed := Vector2(velocity.x, velocity.z).length()
	if want.length() > 0.1:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(want.x, want.z), delta * 3.5)
	# Flat in the water when moving, upright when treading.
	var flat := clampf(speed / 1.2, 0.0, 1.0)
	model.rotation.x = lerpf(model.rotation.x, flat * 1.32, delta * 4.0)
	model.position = Vector3(0, 0.56 * tall * model.rotation.x / 1.32, 0) - Vector3(sin(model.rotation.y), 0, cos(model.rotation.y)) * 0.45 * tall * model.rotation.x / 1.32
	# Treading water on the spot, breaststroke at ease, and crawl when hurrying.
	if flat < 0.35:
		_play("tread")
		anim.speed_scale = 0.9
	else:
		var hurry := speed > 1.75 or (anim.current_animation == "crawl" and speed > 1.55)
		_play("crawl" if hurry else "breaststroke")
		anim.speed_scale = speed / (2.1 if hurry else 1.4)
	_find_focus()
	return true

# --- Sitting -----------------------------------------------------------------

## Sits on a bench or chair. A child's feet do not reach the ground, as in life.
func sit(s: Dictionary) -> void:
	if s.is_empty() or not seat.is_empty() or ride:
		return
	seat = s
	sat = 0.0
	velocity = Vector3.ZERO
	_set_focus(null, "")
	var place := Postures.seated(s.get("pose", "bench"), s["high"], tall) if s.has("high") else [Postures.pose(s.get("pose", "bench")), 0.0]
	var lift: float = place[1]
	var slow := Recorded.seconds(model, "sit_down", 0.42)
	# Turn with the back to the seat, a step back, and only then down.
	var front: Vector3 = s["pos"] + Vector3(sin(s["yaw"]), 0, cos(s["yaw"])) * (0.34 if s.has("high") else 0.0)
	front.y = global_position.y
	var t := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_trans(Tween.TRANS_SINE)
	t.tween_property(self, "global_position", front, 0.26)
	t.parallel().tween_property(model, "rotation:y", model.rotation.y + angle_difference(model.rotation.y, s["yaw"]), 0.26)
	if global_position.distance_to(front) > 0.25:
		Moves.stride(anim, "walk", 1.3)
	t.tween_callback(func() -> void:
		if is_same(seat, s):
			Postures.take(model, place[0], slow, "sit_down"))
	t.tween_property(self, "global_position", s["pos"] + Vector3(0, lift, 0), slow - 0.06)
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
		rising = Recorded.seconds(model, "stand_up", 0.36)
		var t := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_trans(Tween.TRANS_SINE)
		t.tween_property(self, "global_position", s["pos"] + Vector3(sin(s["yaw"]), 0.0, cos(s["yaw"])) * 0.62 + Vector3(0, 0.03, 0), rising - 0.02)
		if Recorded.way(model, "stand_up"):
			Postures.take(model, Postures.pose("at_ease"), rising - 0.02, "stand_up")
			t.tween_callback(func() -> void:
				if seat.is_empty() and not anim.is_playing():
					Postures.release(model))
			return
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
	pedal = 0.0
	alive.flow(0.3)
	anim.play("pedal", 0.0)
	anim.speed_scale = 0.0

func dismount() -> void:
	ride = null
	velocity = Vector3.ZERO
	anim.speed_scale = 1.0
	model.rotation.z = 0.0
	_play("idle")

func _cycle(delta: float) -> void:
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var want := Basis(Vector3.UP, yaw) * Vector3(input_dir.x, 0, input_dir.y)
	var top := 9.0 if Input.is_action_pressed("run") and not winded else 5.5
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
	if anim.current_animation != "pedal":
		alive.flow(0.2)
		anim.play("pedal", 0.0)
	anim.speed_scale = 0.0
	anim.seek(fposmod(pedal / TAU, 1.0) * anim.get_animation("pedal").length, true)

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
