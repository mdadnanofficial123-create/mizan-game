extends CharacterBody3D
## Scene: CharacterBody3D + CollisionShape3D + child + SpringArm3D + Camera3D.
## Controls: WASD/arrows move, Shift run, Space jump, mouse look, wheel zoom, E interact.

signal focus_changed(spot: Node)
signal got_off
signal splashed
signal fell(speed: float)
signal stepped
signal jumped
signal tipped(way: Vector3)  # Lost the balance at an edge.

const View := preload("res://scripts/world/view.gd")
const Options := preload("res://scripts/options.gd")
const Door := preload("res://scripts/world/door.gd")
const Postures := preload("res://scripts/world/postures.gd")
const Controls := preload("res://scripts/controls.gd")
const Moves := preload("res://scripts/world/moves.gd")
const CityWorld := preload("res://scripts/world/city_world.gd")
const Recorded := preload("res://scripts/world/recorded.gd")
const Brolly := preload("res://scripts/world/brolly.gd")
const Look := preload("res://scripts/world/character_look.gd")

@export var walk_speed := 2.15
@export var run_speed := 5.8
@export var jump_velocity := 3.1  # Half a metre, as people jump.
@export var turn_speed := 12.0
@export var mouse_sensitivity := 0.003

@onready var spring_arm: View = $SpringArm3D

var model: Node3D
var tall := 1.3
var hauled: Node3D  # The heavy thing that is pushed or pulled just now.
var carrying := false
var seat := {}  # The bench or chair the player is sitting on.
var crouched := false
var _hull: CollisionShape3D  # The one solid shape of the player: as tall as the body, lower while crouched.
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
var bed_spot := Vector3.INF
var rungs := 0.0  # How far up the ladder, in turns of the climb.
var stroke := 0.0
var slanted := Vector2.ZERO  # The last way with two keys, and how long it still counts.
var slant_left := 0.0
var falling := 0.0
var strode := 0.0

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var anim: AnimationPlayer
var was_on_floor := true
var landing := 0.0
var asked := 0.0  # Time for which a press of the jump key still counts.
var in_air := 0.0  # Time since the ground was left.
var push_off := -1.0  # Time until the feet leave the ground: the knees bend first.
var rolling := 0.0
var roll_way := PackedVector2Array()
## Where the camera looks. It belongs to world/view.gd; in the game only that script writes it.
var yaw: float:
	get: return spring_arm.yaw if spring_arm else 0.0
	set(v): if spring_arm: spring_arm.look(v)
var pitch: float:
	get: return spring_arm.pitch if spring_arm else -0.3
	set(v): if spring_arm: spring_arm.look(spring_arm.yaw, v)
var frozen := false
var action_time := 0.0
var acted := ""  # A longer move goes on to its end after `action_time`, unless one walks away.
var focus: Node
var focus_prompt := ""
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
var turning: Tween  # The quick turn towards something.
var paces := preload("res://scripts/world/paces.gd").new()  # First step, stopping, turning on the spot, stairs.
var spin := 0.0  # How fast the body turns, while walking.
var hoist := 0.0  # How much higher the body is shown than it is, on steps.
var brolly: Node3D  # An open umbrella.
var interest: Variant = null  # Somebody the player speaks with.

func _ready() -> void:
	add_to_group("player")
	Controls.add()
	_use_model(Look.person(kind, {}), PI)

## Gives the player the body and clothes of the current life stage.
func dress(body_kind: String, look: Dictionary) -> void:
	var unshod: bool = model.get_meta("unshod", false)
	if unshod:  # Other clothes, but the shoes stay at the door.
		look["barefoot"] = true
	if Look.body_name(body_kind, look) == Look.skeleton_of(model).get_meta("body"):
		Look.apply(model, body_kind, look)
		return
	kind = body_kind
	var turn := model.rotation.y
	model.queue_free()
	_use_model(Look.person(kind, look), turn)
	model.set_meta("unshod", unshod)

func _use_model(m: Node3D, turn: float) -> void:
	model = m
	add_child(m)
	m.rotation.y = turn
	tall = Look.height(m)
	alive = Look.Alive.of(m)
	alive.feet_rays = true
	alive.feet_not = [get_rid()] as Array[RID]
	paces.p = self
	paces.fresh()
	anim = m.get_node("AnimationPlayer") as AnimationPlayer
	_play("idle")

var tilting := 0.0

## The weight has to be over something. Whoever stands with the middle of the body over nothing tips over the edge:
## a step down if it is low, a real fall if it is not.
func _balance(delta: float, grounded: bool) -> void:
	if not grounded or push_off >= 0.0 or rolling > 0.0 or down:
		tilting = 0.0
		return
	var at := global_position
	if not _ray(at + Vector3(0, 0.3, 0), at - Vector3(0, 0.38, 0)).is_empty():
		tilting = 0.0
		return
	tilting += delta
	var firm := Vector3.ZERO  # Where there still is something under the rim of the feet.
	for i in 8:
		var way := Vector3(sin(i * TAU / 8), 0, cos(i * TAU / 8))
		if not _ray(at + way * 0.24 + Vector3(0, 0.3, 0), at + way * 0.24 - Vector3(0, 0.3, 0)).is_empty():
			firm += way
	var off := -firm.normalized() if firm.length() > 0.1 else Vector3(sin(model.rotation.y), 0, cos(model.rotation.y))
	if tilting > 0.22:
		tilting = 0.0
		var deep := _ray(at + off * 0.45, at + off * 0.45 - Vector3(0, 1.3, 0)).is_empty()
		if deep and Vector2(velocity.x, velocity.z).length() < 2.6:
			tipped.emit(off)
		else:
			shove = off * 2.2

func grounded_move(move_dir: Vector3) -> bool:
	return move_dir.length() > 0.1 and not blocking and is_on_floor()

func _play(n: String) -> void:
	anim.speed_scale = 1.0
	if anim.current_animation != n:
		anim.play(n, 0.24)

const ALONE := ["fall", "rise", "dodge", "reel_low", "warm_up", "cap_on", "cap_off", "heave"]  # Not done to anything in front.
var doing: Variant = null  # Where the thing is that the player busies himself with.
var doing_at := 0.0

## What the player has in front of him from now on: the body turns to it with every movement of the hands.
func attend(at: Vector3) -> void:
	doing = at
	doing_at = Time.get_ticks_msec() / 1000.0

## Where the thing really is. The spot of a prompt often lies on the ground before it, so the nearest solid body counts.
func _really_at(spot: Node3D) -> Vector3:
	var at := spot.global_position
	if spot is CharacterBody3D or spot.get_parent().has_meta("who") or "data" in spot.get_parent():
		return at
	var ball := SphereShape3D.new()
	ball.radius = 0.95
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.collision_mask = 1
	q.exclude = [get_rid()]
	q.transform.origin = Vector3(at.x, global_position.y + 1.05, at.z)
	var hit := get_world_3d().direct_space_state.get_rest_info(q)
	if hit.is_empty() or absf((hit["normal"] as Vector3).y) > 0.7:
		return at
	var p: Vector3 = hit["point"]
	return p if Vector2(p.x - global_position.x, p.z - global_position.z).length() > 0.2 else at

## Plays a one-off clip such as "pick_up" or "interact" before walking resumes. The body turns to what it is done to.
func act(n: String) -> void:
	if doing != null and not n in ALONE:
		var to: Vector3 = doing - global_position
		if Vector2(to.x, to.z).length() < 3.2 and Time.get_ticks_msec() / 1000.0 - doing_at < 45.0 and (lock == null or stance == ""):
			face(doing)
	anim.speed_scale = 1.0
	anim.play(n, 0.16)
	action_time = minf(anim.get_animation(n).length, 0.9)
	acted = n if anim.get_animation(n).loop_mode == Animation.LOOP_NONE else ""

func face(point: Vector3) -> void:
	var to := point - global_position
	if Vector2(to.x, to.z).length() > 0.05:
		if turning:
			turning.kill()
		if anim.current_animation == "idle" and paces.turn(angle_difference(model.rotation.y, atan2(to.x, to.z))):
			return
		if paces.id.begins_with("turn"):
			paces.id = ""
		turn_to(atan2(to.x, to.z))

## Quickly, without steps.
func turn_to(yaw_: float) -> void:
	if turning:
		turning.kill()
	var from := model.rotation.y
	var by := angle_difference(from, yaw_)
	turning = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_trans(Tween.TRANS_SINE)
	turning.tween_method(func(k: float) -> void: model.rotation.y = from + by * k, 0.0, 1.0, 0.08 + 0.07 * absf(by))

## The hand goes to the thing itself: a door handle, a shelf, a tap.
func touch(at: Vector3, hold := 0.2) -> void:
	var shoulder := global_position + Vector3(0, tall * 0.8, 0)
	if Vector2(at.x - shoulder.x, at.z - shoulder.z).length() < tall * 0.75:
		alive.touch(at, hold)

## The hand on the edge of a door that turns (hinged.gd): from the grip until it stands still or the arm is too short for it.
## `edge` is the place on the leaf, as the leaf sees it.
func lead(leaf: Node3D, edge: Vector3) -> void:
	var here: Vector3 = alive.sk.global_transform.affine_inverse() * leaf.to_global(edge)
	var side := ".L" if here.x > 0.0 else ".R"
	while is_instance_valid(leaf) and leaf.is_physics_processing() and not down:
		var at := leaf.to_global(edge)
		var arm := at - (global_position + Vector3(0, tall * 0.8, 0))
		var near := arm.length() < tall * 0.43 and arm.dot(model.global_basis.z) > 0.0
		alive.grips = {side: at} if near else {}
		alive.grip = 1.0 if near else 0.0
		await get_tree().physics_frame
	alive.grips = {}
	alive.grip = 0.0

## Three knocks on the door itself. `at` is a place on the ground before it, `out` the way it faces. `heard` is called at each one.
## Whoever stands too far off or askew takes the steps there first.
func knock(at: Vector3, out: Vector3, heard: Callable) -> void:
	out = out.slide(Vector3.UP).normalized()
	if out.dot(global_position - at) < 0.0:
		out = -out
	var was := frozen
	await step_to(at + out * 0.5, atan2(-out.x, -out.z))
	var right := out.cross(Vector3.UP)  # Of whoever faces the door.
	var spot := Vector3(at.x, global_position.y + tall * 0.80, at.z) + right * 0.10 + out * 0.03
	if Vector2(global_position.x - spot.x, global_position.z - spot.z).length() > tall * 0.5:
		act("knock")  # Something stands before it: the plain gesture.
		await get_tree().create_timer(0.33, false).timeout
		for i in 3:
			heard.call()
			await get_tree().create_timer(0.22, false).timeout
	else:
		set_frozen(true)
		alive.grip_of = {}
		var t := 0.0
		var done := 0
		while t < 1.15 and not down:
			# The knuckles go to the wood, a hand's breadth back, and there again.
			var beat := (t - 0.34) / 0.22
			var back := 0.09 * absf(sin(PI * clampf(beat, 0.0, 2.0))) if t > 0.34 and beat < 2.0 else 0.09 * (1.0 - smoothstep(0.2, 0.34, t)) + 0.09 * smoothstep(0.80, 0.95, t)
			alive.grips = {".R": spot + out * back}
			alive.grip = 1.0 if t < 0.95 else 0.0
			if done < 3 and t >= 0.34 + 0.22 * done:
				done += 1
				heard.call()
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
		alive.grips = {}
		alive.grip = 0.0
	set_frozen(was)

func set_frozen(value: bool) -> void:
	frozen = value
	velocity = Vector3.ZERO
	ride_speed = 0.0
	if value:
		_set_focus(null, "")
		if ride == null and seat.is_empty():
			_play("carry" if carrying else "idle")

const STEPS := 2.4  # Metres. Farther than this nobody is led by an action: they walk there themselves.

## The last steps up to something, as in life: at walking pace and with the solid shape, so that nothing is walked through and nobody is
## carried anywhere. The player is frozen afterwards. False, and free again, when it is too far, something stands in between or they are
## knocked down on the way. One owner for "the game walks the player": every action that needs a place to stand should ask here.
func step_to(stand: Vector3, facing: float) -> bool:
	stand.y = global_position.y
	var far := global_position.distance_to(stand)
	if far > STEPS or down or not is_on_floor():
		return false
	set_frozen(true)
	if far > 0.25:
		Moves.stride(anim, "walk", 1.3 / Moves.natural_speed(tall, "walk"))
	var left := far / 1.3 + 0.6
	var stuck := 0.0  # Against the edge of a worktop: near enough, no marking time there.
	while left > 0.0:
		await get_tree().physics_frame
		var delta := get_physics_process_delta_time()
		left -= delta
		if down or not frozen:
			return false
		var to := stand - global_position
		to.y = 0.0
		var by := angle_difference(model.rotation.y, facing)
		model.rotation.y += clampf(by, -delta * 5.0, delta * 5.0)
		if to.length() > 0.02 and stuck < 0.1:
			var was := global_position
			var hit := move_and_collide(to.limit_length(1.3 * delta))
			if hit:
				move_and_collide(hit.get_remainder().slide(hit.get_normal()) * Vector3(1, 0, 1))
			stuck = stuck + delta if was.distance_to(global_position) < 0.08 * delta else 0.0
		elif absf(by) < 0.02:
			break
	if Vector2(stand.x - global_position.x, stand.z - global_position.z).length() > 0.25:
		set_frozen(false)
		return false
	return true

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		spring_arm.by_hand(event.relative * mouse_sensitivity * Options.value("look") * Vector2(1.0, -1.0 if Options.on("invert") else 1.0))
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			spring_arm.wheel(-1.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			spring_arm.wheel(1.0)
	elif event.is_action_pressed("interact") and not event.is_echo() and not frozen and ride:
		get_viewport().set_input_as_handled()
		got_off.emit()
	elif event.is_action_pressed("interact") and not event.is_echo() and not frozen and not seat.is_empty():
		get_viewport().set_input_as_handled()
		stand_up()
	elif event.is_action_pressed("interact") and not event.is_echo() and not frozen and focus:
		get_viewport().set_input_as_handled()
		attend(_really_at(focus as Node3D))
		face(doing)
		if focus is Door:
			act("interact")
			touch(focus.handle(global_position), 0.15)
		focus.call("use")

func _physics_process(delta: float) -> void:
	sprint = false
	# After a jump to another place nothing may glide across the city.
	if global_position.distance_squared_to(was_at) > 6.0:
		reset_physics_interpolation()
	was_at = global_position
	_carry_body(delta)
	if frozen or rising > 0.0 or swimming or ride or not ladder.is_empty() or not seat.is_empty():
		asked = 0.0  # The key did its work there: nobody hops once more after a climb.
	if frozen:
		if paces.id.begins_with("turn"):
			paces.carry_turn(delta)
		return
	if rising > 0.0:
		rising -= delta
		return
	if not ladder.is_empty():
		_climb(delta)
		return
	if _swim(delta):
		return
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
		velocity.y -= gravity * (1.0 - minf(1.0, velocity.y * velocity.y / 2800.0) * (1.0 if velocity.y < 0.0 else -1.0)) * delta  # The air holds against it.
	if not is_on_floor() and push_off < 0.0 and Input.is_action_pressed("jump") and Input.get_vector("move_left", "move_right", "move_forward", "move_back").length() > 0.1 and velocity.y < 1.2 and mantle(true):
		return  # An edge within reach, out of a jump or a fall.
	# A key pressed a moment too early or too late counts as well: just before landing, just after an edge.
	asked = 0.12 if Input.is_action_just_pressed("jump") else maxf(0.0, asked - delta)
	in_air = 0.0 if is_on_floor() and velocity.y <= 0.0 else in_air + delta
	if stance != "" and Input.is_action_just_pressed("jump") and is_on_floor() and action_time <= 0.0:
		dodge()
	elif Input.is_action_just_pressed("jump") and is_on_floor() and action_time <= 0.0 and mantle():
		return
	elif asked > 0.0 and action_time <= 0.0 and push_off < 0.0 and (is_on_floor() or (in_air < 0.12 and velocity.y <= 0.0)):
		asked = 0.0
		var runs := Vector2(velocity.x, velocity.z).length() > 1.2  # Out of a walk too one jumps off one foot. The squat is for whoever stands.
		push_off = 0.06 if runs else 0.21  # As in the clips.
		anim.speed_scale = 1.0
		alive.flow(0.10)
		anim.stop()
		anim.play("jump_run" if runs else "jump", 0.0)
	if push_off >= 0.0:
		push_off -= delta
		if push_off < 0.0 and in_air < 0.2:
			in_air = 1.0
			velocity.y = jump_velocity
			jumped.emit()

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	# Two keys are never let go in the same instant. For a moment the slanted way still counts, or one would swing round at the end.
	if absf(input_dir.x) > 0.3 and absf(input_dir.y) > 0.3:
		slanted = input_dir
		slant_left = 0.08
	elif slant_left > 0.0:
		slant_left -= delta
		if input_dir.length() > 0.1 and input_dir.dot(slanted) > 0.3:
			input_dir = slanted
	var move_dir := (Basis(Vector3.UP, yaw) * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	if action_time > 0.0:
		move_dir = Vector3.ZERO
	if blocking:
		move_dir *= 0.35
	crouched = _fit(Input.is_action_pressed("crouch") and is_on_floor())
	sprint = Input.is_action_pressed("run") and not winded and not crouched and not blocking and move_dir.length() > 0.1 and is_on_floor()
	var hurry := sprint or (Input.is_action_pressed("run") and not winded and not is_on_floor())
	var speed := 1.1 if crouched else (run_speed if hurry else walk_speed) * pace * (0.7 if limp else 1.0)
	if not hurry and input_dir.length() < 0.95:  # A stick can be pushed a little: then one strolls.
		speed *= lerpf(0.45, 1.0, clampf(input_dir.length(), 0.0, 1.0))
	speed = paces.top_speed(speed, hurry)
	# Weight: getting going takes a step, stopping a little less. From a walk into a run takes two steps.
	var gain := 7.0 + speed * 2.2 if Vector2(velocity.x, velocity.z).length() < 1.6 else 10.0
	var flat := Vector2(velocity.x, velocity.z).move_toward(Vector2(move_dir.x, move_dir.z) * speed, delta * (gain if move_dir.length() > 0.1 else 9.0 + speed * 3.0))
	# Whoever runs does not turn on the spot: the way bends, and the sharper the bend the slower.
	var was := Vector2(velocity.x, velocity.z)
	if was.length() > 2.4 and move_dir.length() > 0.1 and shove.length() <= 0.1:
		var to_go := was.angle_to(Vector2(move_dir.x, move_dir.z))
		if is_on_floor():
			var most := lerpf(4.2, 8.5, clampf((absf(to_go) - 0.8) / 1.2, 0.0, 1.0))  # A slight bend is run in a curve, only a sharp one is a turn on the foot.
			var swing := clampf(to_go * minf(1.0, delta * 14.0), -delta * most, delta * most)
			var bend := clampf((absf(to_go) - 0.5) / 1.9, 0.0, 1.0)
			var fast := move_toward(was.length(), speed * lerpf(1.0, 0.45, bend), delta * (10.0 if bend < 0.05 else 7.0 + speed * 2.2))
			flat = was.normalized().rotated(swing) * fast
		else:  # In the air there is nothing to push against.
			flat = was.move_toward(Vector2(move_dir.x, move_dir.z) * speed, delta * 2.5)
	var plain: bool = is_on_floor() and not (carrying or crouched or blocking or limp or down) and stance == "" and action_time <= 0.0 \
		and push_off < 0.0 and rolling <= 0.0 and landing <= 0.0 and shove.length() <= 0.1 and not is_instance_valid(hauled)
	flat = paces.step(delta, was, Vector2(move_dir.x, move_dir.z) * speed, flat, plain)
	velocity.x = flat.x
	velocity.z = flat.y
	if rolling > 0.0:
		var long: float = anim.get_animation("roll").length
		var k := 1.0 - rolling / long
		rolling = maxf(0.0, rolling - delta)
		var gone := (Recorded.on_way(roll_way, 1.0 - rolling / long).x - Recorded.on_way(roll_way, k).x) / delta
		velocity.x = sin(model.rotation.y) * gone
		velocity.z = cos(model.rotation.y) * gone
	if shove.length() > 0.1:
		velocity.x = shove.x
		velocity.z = shove.z
	falling = minf(falling, velocity.y) if not is_on_floor() else falling
	paces.ledge(delta)
	move_and_slide()
	paces.even(delta)
	shove_things(self, 2.2)
	_mind_walls(delta, flat)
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
	elif flat.length() > 2.4 and grounded_move(move_dir):  # Feet and body point where one really goes.
		model.rotation.y = lerp_angle(model.rotation.y, atan2(flat.x, flat.y), minf(1.0, 18.0 * delta))
	elif move_dir.length() > 0.1 and not blocking and is_on_floor():
		# Nobody spins: getting into a turn takes a moment, and half a turn about a third of a second.
		var by := angle_difference(model.rotation.y, atan2(move_dir.x, move_dir.z))
		spin = move_toward(spin, clampf(by * turn_speed, -9.5, 9.5), delta * 110.0)
		model.rotation.y += spin * delta if absf(spin * delta) < absf(by) or by * spin < 0.0 else by

	landing = maxf(landing - delta, 0.0)
	var grounded := is_on_floor()
	if grounded and not was_on_floor:
		var hard := falling < -7.0
		var rolls := hard and flat.length() > 3.0 and not carrying and not holds_brolly() and Recorded.is_on("roll")
		landing = 0.9 if hard else (0.0 if flat.length() > 1.2 or falling > -1.0 else 0.5)  # A drop of a hand is no landing, nor is the moment after a seat in which nothing solid is felt yet.
		if rolls:  # Whoever lands running rolls off, and it hurts less.
			roll_way = Recorded.travel(model, "roll")
			rolling = anim.get_animation("roll").length
			action_time = rolling
			alive.flow(0.10)
			anim.speed_scale = 1.0
			anim.play("roll", 0.0)
		elif hard:  # The knees take it, and that takes a moment.
			_play("land_hard")
			action_time = 0.55
			velocity *= 0.3
		elif landing > 0.0:
			_play("land")
		if falling < -9.0:
			fell.emit(-falling * (0.82 if rolls else 1.0))
		falling = 0.0
	was_on_floor = grounded
	_balance(delta, grounded)
	_find_focus()

	if anim and not grounded and rolling <= 0.0 and action_time <= 0.0:
		if falling < -6.5:
			_play("plunge")
		elif falling < -2.0 and not (anim.is_playing() and anim.current_animation in ["jump", "jump_run", "plunge"]):
			_play("drops")  # Stepped off an edge: arms out, the feet look for the ground.
	if anim == null or not grounded or velocity.y > 0.0 or action_time > 0.0 or push_off >= 0.0:
		return
	if against > 0.12:  # Nobody runs on the spot in front of a wall.
		_play("crouched" if crouched else ("carry" if carrying else (stance if stance != "" else "idle")))
		return
	if paces.shows():
		return
	if blocking:
		_play("blocking")
	elif is_instance_valid(hauled):  # Leaning into it, or hanging back on it. Whoever stands still keeps the hold.
		var ahead := Vector3(flat.x, 0, flat.y).dot(model.global_basis.z)
		var id := "pull_walk" if ahead < -0.08 else "push_walk"
		if flat.length() > 0.08:
			Moves.stride(anim, id, clampf(flat.length() / Moves.natural_speed(tall, id), 0.4, 2.2) * (-1.0 if ahead < -0.08 else 1.0))
		elif not anim.current_animation in ["push_walk", "pull_walk"]:
			Moves.stride(anim, "push_walk", 1.0)
		elif anim.speed_scale != 0.0 and (anim.current_animation == "pull_walk" or anim.current_animation_position > 0.3):
			anim.speed_scale = 0.0
	elif flat.length() > 0.35 and facing_foe:
		var ahead := Vector3(flat.x, 0, flat.y).dot(model.global_basis.z)
		Moves.stride(anim, "guard_walk", flat.length() / Moves.natural_speed(tall, "guard_walk") * (1.0 if ahead > -0.2 else -1.0))
	elif flat.length() > 0.35:
		var gait := Moves.gait(tall, flat.length(), carrying, crouched, anim.current_animation)
		var stairs := paces.on_stairs()
		if stairs != "" and not carrying and not crouched:
			gait = [stairs, clampf(flat.length() / Moves.natural_speed(tall, stairs), 0.5, 2.0)]
		Moves.stride(anim, gait[0], gait[1])
	elif landing <= 0.0 and acted != "" and anim.is_playing() and anim.current_animation == acted and stance == "" and not carrying and not crouched:
		pass
	elif landing <= 0.0:
		_play("crouched" if crouched else ("carry" if carrying else (stance if stance != "" else "idle")))

var against := 0.0  # How long something solid has held them up.

## The legs follow the way that was really made, not the one that was wanted. Loose things give way and are pushed, so they do not count.
func _mind_walls(delta: float, wanted: Vector2) -> void:
	var real := Vector2(get_real_velocity().x, get_real_velocity().z)
	var held := is_on_wall() and wanted.length() > 0.2 and real.length() < maxf(0.35, wanted.length() * 0.25)
	for i in get_slide_collision_count() if held else 0:
		if get_slide_collision(i).get_collider() is RigidBody3D:
			held = false
	against = minf(0.3, against + delta) if held else maxf(0.0, against - delta * 3.0)

## The trunk leans into speed and bends (not in a recorded first step or stop, which has that lean in it already), and the eyes rest on what is near.
func _carry_body(delta: float) -> void:
	var now := Vector2(velocity.x, velocity.z).length() if not frozen and ride == null and seat.is_empty() and not swimming and ladder.is_empty() else 0.0
	var turn := angle_difference(turned, model.rotation.y) / delta
	turned = model.rotation.y
	alive.feet_on = anim != null and anim.is_playing() and is_on_floor() and ride == null and seat.is_empty() and not swimming and ladder.is_empty() and not down and not alive.tread.is_valid()
	alive.feet_speed = now
	alive.stairs = paces.on_stairs() != ""
	alive.edge = paces.treads > 0.0
	alive.lean_goal = Vector2(0.0 if paces.shows() else clampf((now - speed_before) / delta * 0.008, -0.07, 0.07), clampf(-turn * now * 0.014, -0.16, 0.16)) if now > 0.1 else Vector2.ZERO
	speed_before = now
	var at: Variant = interest
	if at == null and focus and is_instance_valid(focus) and not swimming:
		at = (focus as Node3D).global_position
		if at.y < global_position.y + 0.3:
			at.y = global_position.y + tall * 0.55
	alive.look_at = at if ride == null and not down else null

## Steps out of the way, to the side the player is moving or to the right.
func holds_brolly() -> bool:
	return brolly != null and is_instance_valid(brolly) and brolly.is_open()

## The umbrella in the right hand, closed. There is one, and it stays the same when it is opened.
func take_brolly() -> Node3D:
	if brolly == null or not is_instance_valid(brolly) or brolly.model != model:
		brolly = Brolly.give(model, alive, Color("2f4a5f"), tall)
	return brolly

## Opens or closes the umbrella. `fast`: shut at once, for a blow.
func shelter(on: bool, fast := false) -> void:
	if on:
		take_brolly()
	if brolly and is_instance_valid(brolly):
		brolly.set_open(on, fast)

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

## Makes the solid shape as tall as the body stands now. Who is under something low stays down until there is room, whatever is
## pressed: true means crouched.
func _fit(low: bool) -> bool:
	if _hull == null:
		_hull = $CollisionShape3D
	var c := _hull.shape as CapsuleShape3D
	var high := clampf(tall * 0.96, 0.8, 1.85)
	if low:
		high *= 0.72
	if absf(c.height - high) < 0.005:
		return low
	if high > c.height:
		var q := PhysicsShapeQueryParameters3D.new()
		var over := SphereShape3D.new()
		over.radius = c.radius - 0.03
		q.shape = over
		q.collision_mask = collision_mask
		q.exclude = [get_rid()]
		q.transform.origin = global_position + Vector3(0, c.height - c.radius, 0)
		q.motion = Vector3(0, high - c.height, 0)
		var room := get_world_3d().direct_space_state.cast_motion(q)
		if room[0] < 0.999:
			return c.height < tall * 0.9
	c.height = high
	_hull.position.y = high / 2.0
	return low

# --- Climbing and swimming ---------------------------------------------------

func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 0xFFFFFFFF, [get_rid()]))

## Whether somebody can stand there.
func _fits(at: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var c := CylinderShape3D.new()
	c.radius = 0.2
	c.height = tall * 0.92
	q.shape = c
	q.transform = Transform3D(Basis.IDENTITY, at + Vector3(0, 0.06 + tall * 0.46, 0))
	q.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

const CLIMB_JUMP := 0.38
const CLIMB_ASIDE := 0.29  # Getting up from all fours shifts the weight: legs to the left. "hips_to" in recipes.json.
## Whether something bears a climber: everything that is built in, vehicles that stand still, and loose things that are heavy.
func _firm(what: Object) -> bool:
	if what is RigidBody3D:
		return (what as RigidBody3D).mass >= 40.0 and (what as RigidBody3D).linear_velocity.length() < 0.2
	if what is CharacterBody3D:
		return "spec" in what and absf(what.speed) < 0.2
	if what is AnimatableBody3D:  # A vehicle in traffic, a lift, a train.
		var v: Vector3 = PhysicsServer3D.body_get_state((what as AnimatableBody3D).get_rid(), PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY)
		return v.length() < 0.2
	return true

var refused := ""  # Why the last try to climb came to nothing. For the tests.
const HANDS_UP := 1.22  # How high the hands of somebody who hangs are, as a share of the own height. See "pull_up" in moves.gd.

## Gets over or onto what stands right in front: steps over what is knee-high, vaults what is hip-high, climbs onto what
## reaches the chest, and jumps for the edge of what is higher than the head. Returns false if there is nothing to climb.
## `flying`: out of the air, so only an edge that the hands can catch.
func mantle(flying := false) -> bool:
	refused = ""
	var ahead := Vector3(sin(model.rotation.y), 0, cos(model.rotation.y))
	var base := global_position
	var wall := {}
	var pace_now := Vector2(velocity.x, velocity.z).length()
	var arm := 0.95 if flying or indoors else 0.95 + clampf((pace_now - 2.0) * 0.32, 0.0, 1.05)  # Whoever runs takes off earlier.
	for h: float in [0.18, 0.3, 0.7, 1.05, 1.35]:
		wall = _ray(base + Vector3(0, h * tall, 0), base + Vector3(0, h * tall, 0) + ahead * arm)
		if not wall.is_empty():
			break
	var bar := 1.35 * tall
	while wall.is_empty() and bar > 0.18 * tall:  # Between the wires or bars of a fence: from the top down until one is met.
		wall = _ray(base + Vector3(0, bar, 0), base + Vector3(0, bar, 0) + ahead * arm)
		bar -= 0.02
	if wall.is_empty() or not _firm(wall["collider"]) or absf(wall["normal"].y) > 0.5:
		refused = "nothing firm in front"
		return false
	# Square to the wall, not at the angle one came.
	var into := -(wall["normal"] as Vector3).slide(Vector3.UP).normalized()
	if into.dot(ahead) > 0.5:
		ahead = into
	var face_ := Vector3(wall["position"].x, base.y, wall["position"].z)
	var most := 1.12 if indoors or swimming or tall < 1.4 else 1.52
	var top := {}
	for deep: float in [0.12, 0.05, 0.02, 0.4]:
		top = _ray(face_ + ahead * deep + Vector3(0, most * tall, 0), face_ + ahead * deep + Vector3(0, 0.14 * tall, 0))
		if not top.is_empty() and top["normal"].y > 0.7:
			break
	if top.is_empty() or top["normal"].y < 0.7:
		refused = "no level top within reach"
		return false
	var edge: float = top["position"].y
	var rise := (edge - base.y) / tall
	# Nothing may be in the way above.
	if not _ray(base + Vector3(0, 0.6, 0), base + Vector3(0, edge - base.y + 0.6, 0)).is_empty():
		refused = "something is in the way above"
		return false
	# How deep is it? Ground on the other side within a step makes it a thing to get over.
	var beyond := {}
	for deep: float in [0.45, 0.7, 0.95] if not flying else []:
		var g := _ray(face_ + ahead * deep + Vector3(0, edge - base.y + 0.35, 0), face_ + ahead * deep + Vector3(0, -2.5, 0))
		if g.is_empty() or g["position"].y > edge - 0.22 * tall:
			continue
		var stand: Vector3 = face_ + ahead * (deep + 0.28)
		stand.y = g["position"].y
		if _ray(stand + Vector3(0, 0.3, 0), stand + Vector3(0, 0.95 * tall, 0)).is_empty() and _ray(Vector3(base.x, edge + 0.25, base.z), Vector3(stand.x, edge + 0.25, stand.z)).is_empty():
			beyond = {"at": stand}
			break
	if beyond.is_empty():  # A bonnet, a roof, a heap rise from the edge on: one comes to stand where the feet will be, not inside the slope.
		var stands := edge
		for deep: float in [0.14, 0.28, 0.42, 0.56]:
			var on := _ray(face_ + ahead * deep + Vector3(0, stands - base.y + 0.3, 0), face_ + ahead * deep + Vector3(0, edge - base.y - 0.1, 0))
			if on.is_empty() or on["normal"].y < 0.7 or on["position"].y > stands + 0.16:
				break
			stands = maxf(stands, on["position"].y)
		edge = stands
		rise = (edge - base.y) / tall
	var room := _fits(Vector3(top["position"].x, edge, top["position"].z) + ahead * 0.22)
	if beyond.is_empty() and (rise < 0.2 or not room):
		refused = "no room on top" if not room else "low enough to walk"
		return false
	if flying and (rise < 0.45 or not room):
		return false
	if (face_ - base).slide(Vector3.UP).length() > 1.0 and (beyond.is_empty() or rise < 0.34 or rise >= VAULT_MOST):
		refused = "too far off"
		return false
	# How thick it is, for feet and knees.
	var thick := 2.0
	if not beyond.is_empty():
		var back: Vector3 = beyond["at"]
		for low: float in [0.06, 0.02]:  # A wire is thinner than a plank.
			var behind := _ray(Vector3(back.x, edge - low, back.z), Vector3(face_.x, edge - low, face_.z) - ahead * 0.02)
			if not behind.is_empty():
				thick = maxf(0.03, (behind["position"] - face_).dot(ahead))
				break
	alive.feet_on = false
	alive.solid = {"face": face_, "ahead": ahead, "top": edge, "thick": thick}
	_leave_water()
	velocity = Vector3.ZERO
	falling = 0.0
	frozen = true
	_set_focus(null, "")
	face(base + ahead)
	face_.y = edge
	if not beyond.is_empty() and rise < 0.34 and pace_now < 3.0:
		_get_over("step_over", face_, ahead, beyond["at"], 0.0, pace_now)
	elif not beyond.is_empty() and rise < VAULT_MOST and not Recorded.travel(model, "vault_two").is_empty():
		_vault("vault_low" if pace_now > 3.2 and rise < 0.62 else "vault_two", face_, ahead, beyond["at"], pace_now)
	elif not beyond.is_empty() and rise < 0.72:
		_get_over("vault", face_, ahead, beyond["at"], 0.28, pace_now)
	elif rise < 0.36 and room and anim.has_animation("step_up"):
		_step_up(face_, ahead)
	elif not Recorded.travel(model, "wall_up").is_empty():
		_wall_up(face_, ahead, beyond.get("at", Vector3.INF) if not room or thick < 0.5 else Vector3.INF)
	elif rise < 0.84 and room:
		_climb_on(face_, ahead, base, 0.0)
	else:
		_pull_up(face_, ahead, rise, room and beyond.is_empty())
	return true

## Over it in one go. `over` is how high the top passes the body, as a share of the own height.
func _get_over(clip: String, edge: Vector3, ahead: Vector3, to: Vector3, over: float, pace_now: float) -> void:
	anim.speed_scale = 1.0
	alive.flow(0.12)
	anim.play(clip, 0.0)
	var from := global_position
	var long: float = anim.get_animation(clip).length
	var way := Recorded.travel(model, clip)
	if over == 0.0 and not way.is_empty():
		_step_over(clip, way, edge, ahead, to)
		return
	var high := maxf(edge.y - over * tall, maxf(from.y, to.y)) if over > 0.0 else maxf(from.y, to.y)
	if over > 0.0:
		_grip(edge, ahead, "R")
	var t := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	climbing = t
	t.tween_method(func(k: float) -> void:
		var there := k
		if over == 0.0:
			there = Recorded.on_way(way, k).x / way[-1].x if not way.is_empty() else smoothstep(0.0, 1.0, k)
		else:
			alive.grip = 1.0 if k > 0.12 and k < 0.62 else 0.0
		var at := from.lerp(to, there)
		at.y = lerpf(from.y, to.y, k) + sin(minf(k * 1.06, 1.0) * PI) * maxf(0.0, high - (from.y + to.y) / 2.0)
		global_position = at, 0.0, 1.0, long)
	t.tween_callback(func() -> void:
		_off(ahead * (maxf(pace_now * 0.8, 1.4) if over > 0.0 else 0.8))
		was_on_floor = true
		stepped.emit()
		_play("idle"))

const VAULT_MOST := 0.76
## The two recorded vaults, in seconds of the clip: where it is taken up, when the hands touch and leave the top, when the first
## foot is down again and where it ends. "edge": how far along the way the top was, "top": how high. Both in legs.
const VAULTS := {"vault_low": {"from": 0.16, "touch": 0.47, "leave": 0.71, "land": 0.93, "to": 1.12, "edge": 2.83, "top": 0.885, "hands": "L"},
	"vault_two": {"from": 0.07, "touch": 0.54, "leave": 0.73, "land": 0.91, "to": 1.13, "edge": 2.47, "top": 0.99, "hands": "LR"}}

## Over it with a hand or two on top and the legs in the air. In the recording the take-off was two metres before it: from closer
## by the way to the top is as much shorter. Behind it, it goes as far as there is room.
func _vault(clip: String, edge: Vector3, ahead: Vector3, to: Vector3, pace_now: float) -> void:
	var v: Dictionary = VAULTS[clip]
	var long: float = anim.get_animation(clip).length
	var way := Recorded.travel(model, clip)
	var leg := Recorded.leg_of(model.get_meta("skeleton"))
	var from := global_position
	var middle := edge + ahead * minf(float(alive.solid["thick"]) * 0.5, 0.12)
	var mark: float = v["edge"] * leg
	var need := mark - Recorded.on_way(way, float(v["from"]) / long).x
	var near := (middle - from).dot(ahead)
	var past := Recorded.on_way(way, float(v["to"]) / long).x - mark
	var room := past
	while room > 0.6 and not _lands(middle, ahead * room, to.y):
		room -= 0.15
	room = maxf(room, (to - middle).dot(ahead) + 0.1)
	var up: float = edge.y - from.y - float(v["top"]) * leg
	anim.speed_scale = 1.0
	alive.flow(0.14)
	anim.play(clip, 0.0)
	anim.seek(v["from"], true)
	_grip(middle, ahead, v["hands"])
	alive.solid["clear"] = true
	var t := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	climbing = t
	t.tween_method(func(s: float) -> void:
		var x := Recorded.on_way(way, s / long).x - mark
		var at := middle + ahead * (x * near / need if x < 0.0 else x * room / past
				- 0.16 * leg * smoothstep(0.08, 0.17, s) * (1.0 - smoothstep(0.24, 0.42, s)))  # The knee rises before the thing, not in it.
		at.y = from.y + up * smoothstep(float(v["from"]) + 0.08, v["touch"], s)
		at.y = lerpf(at.y, to.y, smoothstep(v["leave"], v["land"], s))
		alive.grip = 1.0 if s > float(v["touch"]) - 0.06 and s < float(v["leave"]) else 0.0
		global_position = at, float(v["from"]), float(v["to"]), float(v["to"]) - float(v["from"]))
	t.tween_callback(func() -> void:
		alive.flow(0.2)
		_off(ahead * maxf(pace_now * 0.9, 2.0))
		was_on_floor = true
		stepped.emit())

## The recorded climb of a wall: a foot on it, both hands on the edge, pressed up, and a crouch on top. The wall in the recording was
## 2.45 m high. With a lower one, or out of a jump, it is taken up where the body is as far below the edge as it is here.
## `over`: where to come down behind it, when it is only a fence.
const WALL := {"from": 0.30, "last": 1.0, "edge": 3.72, "top": 2.78}

func _wall_up(edge: Vector3, ahead: Vector3, over := Vector3.INF) -> void:
	var long: float = anim.get_animation("wall_up").length
	var way := Recorded.travel(model, "wall_up")
	var leg := Recorded.leg_of(model.get_meta("skeleton"))
	var from := global_position
	var up: float = edge.y - way[-1].y
	var begin: float = WALL["from"]
	while begin < float(WALL["last"]) and Recorded.on_way(way, begin / long).y + up < from.y:
		begin += 0.02
	var first := Recorded.on_way(way, begin / long)
	var mark: float = WALL["edge"] * leg
	var off := maxf(begin, 0.40)
	var touch := off + 0.30
	var near := (edge - from).slide(Vector3.UP).dot(ahead)
	anim.speed_scale = 1.0
	alive.flow(0.2)
	anim.play("wall_up", 0.0)
	anim.seek(begin, true)
	_grip(edge, ahead)
	var ends := long if over == Vector3.INF else 1.42
	var t := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	climbing = t
	t.tween_method(func(s: float) -> void:
		var w := Recorded.on_way(way, s / long)
		var held := smoothstep(off, touch, s)
		# Where it was recorded against the wall. Until the hands hold, the way there is as long as it really was.
		var x := w.x - mark
		var short := (x + mark - first.x) * near / (mark - first.x) - near
		# Both feet well onto it while they are in the air.
		var at := edge + ahead * (lerpf(short, x, held) + 0.18 * leg * smoothstep(1.16, 1.5, s)
				- 0.10 * leg * smoothstep(0.98, 1.1, s) * (1.0 - smoothstep(1.2, 1.34, s)))  # The knees come over the edge, not through it.
		at.y = lerpf(from.y + w.y - first.y, w.y + up, held)
		alive.grip = 1.0 if s > touch - 0.10 and s < 1.36 else 0.0
		if winded and s > 0.9:  # Out of breath: the arms give way, and one falls.
			lose_hold()
			tipped.emit(-ahead)
			return
		global_position = at, begin, ends, ends - begin)
	if over != Vector3.INF:
		t.tween_callback(func() -> void:  # A foot on top, and down on the other side.
			alive.flow(0.3)
			global_position.y = maxf(global_position.y, edge.y - 0.1)
			_off(ahead * 2.4 + Vector3(0, 0.4, 0))
			_play("jump"))
		return
	t.tween_callback(func() -> void:
		# The feet are a little ahead of where the body was led along: from here on it stands over them.
		var before: Transform3D = alive.sk.global_transform
		alive.flow(0.25 if anim.has_animation("crouch_up") else 0.4)
		global_position += ahead * 0.27 * leg
		alive.rebase(before)
		reset_physics_interpolation()
		if anim.has_animation("crouch_up"):
			anim.play("crouch_up", 0.0)
			var rise := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
			climbing = rise
			rise.tween_method(func(k: float) -> void:
				if k > 0.45 and Input.get_vector("move_left", "move_right", "move_forward", "move_back").length() > 0.1:
					climbing.kill()  # Whoever wants to go on does not wait until everything is straight.
					alive.flow(0.22)
					_off(Vector3.ZERO), 0.0, 1.0, anim.get_animation("crouch_up").length)
			rise.tween_callback(_stand_there)
			return
		_stand_there())

func _stand_there() -> void:
	alive.flow(0.25)
	_off(Vector3.ZERO)
	was_on_floor = true
	_play("idle")

## Whether somebody can come down there: nothing in the way, and ground at about the same height.
func _lands(middle: Vector3, by: Vector3, ground: float) -> bool:
	var at := middle + by
	at.y = ground
	var floor_ := _ray(at + Vector3(0, 0.5, 0), at - Vector3(0, 0.4, 0))
	return not floor_.is_empty() and absf(floor_["position"].y - ground) < 0.12 and _fits(at) and _ray(middle + Vector3(0, 0.3, 0), Vector3(at.x, middle.y + 0.3, at.z)).is_empty()

const STEP_AT := 0.655  # Half way between the two places where the feet stand in the recording, in legs.
const STEP_HIGH := 0.40  # How high the feet go there.

## One leg after the other. The thing stands exactly where it stood for the person who was recorded.
func _step_over(clip: String, way: PackedVector2Array, edge: Vector3, ahead: Vector3, to: Vector3) -> void:
	var from := global_position
	var long: float = anim.get_animation(clip).length
	var leg := Recorded.leg_of(model.get_meta("skeleton"))
	var start: Vector3 = edge + ahead * (float(alive.solid["thick"]) * 0.5 - STEP_AT * leg)
	alive.solid["lift"] = maxf(1.0, (edge.y - from.y + 0.07) / (STEP_HIGH * leg))
	alive.solid["ground"] = from.y
	var t := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	climbing = t
	t.tween_method(func(k: float) -> void:
		var x := Recorded.on_way(way, k).x
		var at := from.lerp(start + ahead * x, smoothstep(0.0, 0.16, k))
		at.y = lerpf(from.y, to.y, smoothstep(0.35, 0.65, k))
		global_position = at, 0.0, 1.0, long)
	t.tween_callback(func() -> void:
		_off(ahead * 0.8)
		was_on_floor = true
		stepped.emit()
		_play("idle"))

## A big step onto something as high as the knee. The recorded step was onto something lower: the body rises by as much
## more as it takes, and so does each foot once it leaves the ground.
func _step_up(edge: Vector3, ahead: Vector3) -> void:
	anim.speed_scale = 1.0
	alive.flow(0.16)
	anim.play("step_up", 0.0)
	var way := Recorded.travel(model, "step_up")
	var from := global_position
	var leg := Recorded.leg_of(model.get_meta("skeleton"))
	var start := edge - ahead * 0.74 * leg
	var top := way[-1].y
	alive.solid["ground"] = from.y
	alive.solid["step"] = top
	alive.solid["extra"] = edge.y - from.y - top
	alive.solid["up"] = 0.0
	var t := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	climbing = t
	t.tween_method(func(k: float) -> void:
		var w := Recorded.on_way(way, k)
		var at := from.lerp(start + ahead * w.x, smoothstep(0.0, 0.3, k))
		alive.solid["up"] = w.y / top
		at.y = lerpf(from.y, edge.y, w.y / top)
		global_position = at
		if k > 0.86 and Input.get_vector("move_left", "move_right", "move_forward", "move_back").length() > 0.1:
			climbing.kill()
			alive.flow(0.2)
			_off(ahead * 0.9), 0.0, 1.0, anim.get_animation("step_up").length)
	t.tween_callback(func() -> void:
		alive.flow(0.2)
		_off(Vector3.ZERO)
		was_on_floor = true
		_play("idle"))

## From hanging on a fence with straight arms: the legs swing over beside the hand, and down on the other side.
func _swing_over(edge: Vector3, ahead: Vector3) -> void:
	alive.flow(0.16)
	anim.play("vault", 0.0)
	anim.seek(0.14)
	var from := global_position
	var t := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	climbing = t
	t.tween_method(func(k: float) -> void:
		var at := from.lerp(edge + ahead * (float(alive.solid.get("thick", 0.1)) + 0.42), k)
		at.y = lerpf(from.y, edge.y - 0.23 * tall, smoothstep(0.0, 0.45, k)) if k < 0.6 else edge.y - 0.23 * tall - (k - 0.6) * (k - 0.6) * 1.6
		alive.grip = 1.0 if k < 0.7 else 0.0
		global_position = at, 0.0, 1.0, 0.44)
	t.tween_callback(func() -> void:
		_off(ahead * 1.7 + Vector3(0, -0.6, 0))
		was_on_floor = false
		anim.play("jump", 0.2)
		anim.seek(0.55))

## The hands take hold of an edge, a shoulder's width apart.
func _grip(edge: Vector3, ahead: Vector3, which := "LR") -> void:
	var side := ahead.cross(Vector3.UP) * 0.125 * tall
	alive.grips = {}
	for w in which:
		alive.grips["." + w] = edge + ahead * 0.05 + Vector3(0, 0.02, 0) + side * (-1.0 if w == "L" else 1.0)
	alive.grip = 0.0

var climbing: Tween

## Whatever holds the player to a wall is over: a blow, or arms that give way.
func lose_hold() -> void:
	if climbing and climbing.is_valid():
		climbing.kill()
		_off(Vector3.ZERO)

func _off(speed: Vector3) -> void:
	alive.grips = {}
	alive.solid = {}
	alive.grip = 0.0
	frozen = false
	falling = 0.0
	velocity = speed

## Onto something: hands on the edge, up with a push of the legs, a knee over it, and up onto the feet.
## The recording is of somebody at a ledge as high as the hip. What is higher takes more of a jump at the start.
func _climb_on(edge: Vector3, ahead: Vector3, from: Vector3, begin: float) -> void:
	anim.speed_scale = 1.0
	var way := Recorded.travel(model, "climb_up")
	if way.is_empty() or not anim.has_animation("climb_stand"):
		_haul_up(edge + ahead * 0.28 + Vector3(0, 0.05, 0))
		return
	var long: float = anim.get_animation("climb_up").length
	alive.flow(0.18)
	anim.play("climb_up", 0.0)
	anim.seek(begin)
	if alive.grips.is_empty():
		_grip(edge, ahead)
	var leg := Recorded.leg_of(model.get_meta("skeleton"))
	var left := Vector3.UP.cross(ahead)
	var goes := way[-1].x
	var t := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	climbing = t
	t.tween_method(func(s: float) -> void:
		var w := Recorded.on_way(way, s / long)
		alive.grip = 1.0 if s > 0.08 else 0.0
		# First they take the edge, then they lie on top, one after the other.
		for side: String in [".L", ".R"]:
			var on := smoothstep(0.0, 1.0, clampf((s - (0.05 if side == ".R" else 0.11)) / 0.20, 0.0, 1.0))
			alive.grips[side] = edge + ahead * lerpf(0.05, 0.40, on) + Vector3(0, 0.02 + 0.07 * sin(on * PI), 0) + left * 0.125 * tall * (1.0 if side == ".L" else -1.0)
		# Seen from the edge the body goes as recorded. Until the hands hold, it gets there from where it stood.
		var k := smoothstep(0.0, 1.0, clampf((s - begin) / CLIMB_JUMP, 0.0, 1.0))
		var at := edge + ahead * (w.x - goes + lerpf(0.115, 0.235, smoothstep(0.5, 1.0, s / long)) * leg)
		at.y = edge.y + w.y - way[-1].y
		var stood := from + ahead * w.x
		stood.y = from.y + w.y
		var aside := left * CLIMB_ASIDE * leg * smoothstep(0.0, 1.0, s / long)
		global_position = (stood.lerp(at, k) if begin == 0.0 else from.lerp(at, k)) + aside, begin, long, long - begin)
	t.tween_callback(_stand_up_there)

## On all fours on top of it: a foot forward, and up.
func _stand_up_there() -> void:
	alive.flow(0.18)
	alive.grip = 0.0
	anim.play("climb_stand", 0.0)
	var t := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	climbing = t
	t.tween_method(func(k: float) -> void:
		# Whoever wants to go on does not wait until everything is straight.
		if k > 0.72 and Input.get_vector("move_left", "move_right", "move_forward", "move_back").length() > 0.1:
			climbing.kill()
			alive.flow(0.22)
			_off(Vector3.ZERO), 0.0, 1.0, anim.get_animation("climb_stand").length)
	t.tween_callback(func() -> void:
		alive.flow(0.25)
		_off(Vector3.ZERO)
		_play("idle"))

## Jumps for the edge, hangs, pulls the chest up to it, presses, and gets a foot on top. From there one stands up, or
## goes down on the other side when it is only a fence.
func _pull_up(edge: Vector3, ahead: Vector3, rise: float, stays: bool) -> void:
	anim.speed_scale = 1.0
	alive.flow(0.16)
	anim.play("pull_up", 0.0)
	# The clip, and where the hands are in it: at 0.32 they hang, at 0.84 the edge is at the chest, at 1.06 at the hips.
	var hands := [[0.32, HANDS_UP], [0.44, 1.20], [0.62, 1.02], [0.84, 0.80], [1.06, 0.60], [1.30, 0.02]]
	var begin := 0.0
	if rise < HANDS_UP:  # The edge is in reach: no jump, the pull starts where the hands are.
		for i in 3:
			if rise <= hands[i][1] and rise >= hands[i + 1][1]:
				begin = lerpf(hands[i][0], hands[i + 1][0], (hands[i][1] - rise) / maxf(0.001, hands[i][1] - hands[i + 1][1]))
		anim.seek(begin)
	var from := global_position
	var near := edge - ahead * 0.175 * tall
	var top := edge + ahead * (0.30 if stays else 0.08)
	var last := 0.98  # From there on it is the same as climbing onto something lower.
	_grip(edge, ahead)
	var t := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	climbing = t
	t.tween_method(func(s: float) -> void:
		var at := near
		if s < 0.32:
			var k := smoothstep(0.12, 0.32, s)
			at = from.lerp(near, k)
			at.y = lerpf(from.y, edge.y - HANDS_UP * tall, k)
		else:
			var y := 0.0
			for i in hands.size() - 1:
				if s >= hands[i][0]:
					y = lerpf(hands[i][1], hands[i + 1][1], smoothstep(0.0, 1.0, minf(1.0, (s - hands[i][0]) / (hands[i + 1][0] - hands[i][0]))))
			at = near.lerp(top, smoothstep(1.0, 1.30, s))
			at.y = edge.y - y * tall + 0.03
			at = from.lerp(at, smoothstep(0.0, 1.0, minf(1.0, (s - begin) / 0.14))) if begin > 0.0 else at
		alive.grip = 1.0 if s > 0.24 and s < 1.24 else 0.0
		if winded and s > 0.62:  # Out of breath: the arms give way, and one falls.
			lose_hold()
			tipped.emit(-ahead)
			return
		global_position = at, begin, last, last - begin)
	t.tween_callback(func() -> void:
		if stays:
			_climb_on(edge, ahead, global_position, 0.12)
		else:
			_swing_over(edge, ahead))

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

## One turn of the recorded climb is two rungs. The body goes up as it does in the recording, and whatever holds on is led to the very
## rung it holds: for each hand and foot, the share of the turn when it takes hold and lets go, and which rung that is.
const TURNS := 2.0  # So many a second.
const HOLDS := {"hand.L": [-0.05, 0.61, 5], "hand.R": [0.53, 1.15, 6], "foot.L": [-0.20, 0.15, -1], "foot.R": [0.30, 0.72, 0]}

func use_ladder(l: Dictionary) -> void:
	ladder = l
	velocity = Vector3.ZERO
	_set_focus(null, "")
	alive.feet_on = false
	var top := float(l["top"])
	var out: Vector3 = l["out"]
	var side := out.cross(Vector3.UP)
	var over := Recorded.travel(model, "ladder_top")
	var high: bool = global_position.y > float(l["foot"].y) + top * 0.6
	last_turn = maxf(1.0, floorf((top - over[-1].y + 0.1) / (2.0 * CityWorld.RUNG)))
	rungs = last_turn if high else 0.0
	var hold: Vector3 = l["foot"] + Vector3(0, rungs * 2.0 * CityWorld.RUNG, 0) + out * LADDER_NEAR
	var yaw := model.rotation.y + angle_difference(model.rotation.y, atan2(out.x, out.z))
	var t := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_trans(Tween.TRANS_SINE)
	if high:  # The same way as over the edge, backwards.
		rising = 1e9
		var at: Vector3 = hold + out * over[-1].x
		at.y = float(l["foot"].y) + top
		var far := global_position.distance_to(at)
		Moves.stride(anim, "walk", 1.2)
		alive.flow(0.2)
		t.tween_property(self, "global_position", at, clampf(far / 1.2, 0.3, 1.6))
		t.parallel().tween_property(model, "rotation:y", yaw, clampf(far / 1.2, 0.3, 0.8))
		t.tween_callback(func() -> void:
			alive.flow(0.25)
			_over_top(hold, true))
		return
	rising = 0.3
	t.tween_property(self, "global_position", hold, rising)
	t.parallel().tween_property(model, "rotation:y", yaw, rising * 0.8)
	alive.flow(0.3)
	_hold_rungs(side)
	_on_rungs()

const LADDER_NEAR := 0.11
var last_turn := 1.0

func _hold_rungs(side: Vector3) -> void:
	var foot: Vector3 = ladder["foot"] + ladder["out"] * CityWorld.LADDER_OFF
	var sole: float = (alive.d["rest"][alive.ix["foot.L"]] as Transform3D).origin.y
	alive.palm = func(s: String, wrist: Vector3) -> Array:
		var h := _held("hand" + s)
		return [Vector3(foot.x, h.x, foot.z) + side * clampf((wrist - foot).dot(side), -0.19, 0.19), h.y]
	alive.tread = func(s: String, ankle: Vector3) -> Vector3:
		var h := _held("foot" + s)
		return Vector3(ankle.x, lerpf(ankle.y, h.x + 0.018 + sole, h.y), ankle.z)

## How high the rung is that a hand or foot holds at this moment, and how firmly.
func _held(what: String) -> Vector2:
	var h: Array = HOLDS[what]
	var m := floorf(rungs - float(h[0]) + 0.1)
	var x := rungs - m
	var w := smoothstep(float(h[0]) - 0.1, float(h[0]), x) * (1.0 - smoothstep(float(h[1]), float(h[1]) + 0.1, x))
	var i := int(h[2]) + 2 * int(m)
	var foot: Vector3 = ladder.get("foot", Vector3.ZERO)
	return Vector2(foot.y + (CityWorld.RUNG_FIRST + i * CityWorld.RUNG if i >= 0 else -0.018), w)

func _on_rungs() -> float:
	if anim.current_animation != "ladder_up":
		anim.play("ladder_up", 0.0)
	anim.speed_scale = 0.0
	var k := rungs - floorf(rungs)
	anim.seek(k * anim.get_animation("ladder_up").length, true)
	var way := Recorded.travel(model, "ladder_up")
	return (floorf(rungs) + Recorded.on_way(way, k).y / way[-1].y) * 2.0 * CityWorld.RUNG

func _climb(delta: float) -> void:
	var way := Input.get_axis("move_back", "move_forward")
	rungs = clampf(rungs + way * TURNS * delta, 0.0, last_turn)
	global_position.y = float(ladder["foot"].y) + _on_rungs()
	if rungs >= last_turn and way > 0.0:
		_over_top(global_position, false)
	elif rungs <= 0.0 and way < 0.0:
		_off_ladder(global_position)

## Hands on the rails that stand up above the edge, one foot over it, and then standing on the roof. Or all of it backwards, `down`.
func _over_top(from: Vector3, down: bool) -> void:
	var way := Recorded.travel(model, "ladder_top")
	var long: float = anim.get_animation("ladder_top").length
	var l := ladder
	var out: Vector3 = l["out"]
	var side := out.cross(Vector3.UP)
	var top: float = float(l["foot"].y) + float(l["top"])
	var rail: Vector3 = l["foot"] + out * CityWorld.LADDER_OFF + side * CityWorld.LADDER_WIDE
	var rung: Vector3 = l["foot"] + out * CityWorld.LADDER_OFF
	rung.y = float(l["foot"].y) + CityWorld.RUNG_FIRST + (5.0 + 2.0 * last_turn) * CityWorld.RUNG
	var now := [0.0]
	ladder = {}
	frozen = true
	alive.feet_on = false
	alive.tread = Callable()
	alive.palm = func(s: String, wrist: Vector3) -> Array:
		if s == ".R":  # Up from the rung to the rail, and along it until the feet are over the edge.
			return [Vector3(rail.x, wrist.y, rail.z), smoothstep(0.30, 0.48, now[0]) * (1.0 - smoothstep(1.55, 1.75, now[0]))]
		return [rung + side * clampf((wrist - rung).dot(side), -0.19, 0.19), 1.0 - smoothstep(0.95, 1.10, now[0])]
	if not down:
		alive.flow(0.2)
	anim.play("ladder_top", 0.0)
	anim.speed_scale = 0.0
	var t := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	climbing = t
	t.tween_method(func(s: float) -> void:
		now[0] = s
		anim.seek(s, true)
		var w := Recorded.on_way(way, s / long)
		global_position = from + out * w.x + Vector3(0, w.y + (top - way[-1].y - from.y) * smoothstep(0.75, 1.9, s), 0), long if down else 0.0, 0.0 if down else long, long)
	t.tween_callback(func() -> void:
		alive.palm = Callable()
		anim.speed_scale = 1.0
		if down:
			frozen = false
			ladder = l
			rising = 0.0
			alive.flow(0.2)
			_hold_rungs(side)
			_on_rungs()
		else:
			_stand_there())

func _off_ladder(at: Vector3) -> void:
	ladder = {}
	alive.palm = Callable()
	alive.tread = Callable()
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

# --- Lying down ----------------------------------------------------------------

## Sits down on the edge of a bed, lifts the legs onto it, turning along it, and lies down. `bed`: "edge" where one sits, "middle" where
## the hips lie, "out" which way one faces while sitting, "feet" which way the feet point. Beds of other houses can use it too.
func lie_on(bed: Dictionary) -> void:
	if not anim.has_animation("lie_down") or not seat.is_empty() or ride:
		return
	set_frozen(true)
	var out := Vector3(sin(bed["out"]), 0, cos(bed["out"]))
	var hit := _ray(bed["middle"] + Vector3(0, 1.4, 0), bed["middle"])
	var top: float = hit["position"].y if not hit.is_empty() else bed["middle"].y + 0.45
	var sk := Look.skeleton_of(model)
	var hips := sk.find_bone("hips")
	var leg := Recorded.leg_of(sk)
	var spot: Vector3 = bed["edge"] + out * 0.53 * leg
	spot.y = global_position.y
	bed_spot = spot
	var t := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	var far := global_position.distance_to(spot)
	if far > 0.25:
		face(spot)
		Moves.stride(anim, "walk", 1.3)
	t.tween_property(self, "global_position", spot, clampf(far / 1.3, 0.05, 1.4))
	await t.finished
	var turn := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	alive.flow(0.3)
	anim.play("idle", 0.0)
	turn.tween_property(model, "rotation:y", model.rotation.y + angle_difference(model.rotation.y, bed["out"]), 0.35).set_trans(Tween.TRANS_SINE)
	await turn.finished
	alive.feet_on = false
	Look.shoes(model, false)  # Not in bed.
	alive.flow(0.25)
	anim.speed_scale = 1.0
	anim.play("sit_down", 0.0)
	await get_tree().create_timer(anim.get_animation("sit_down").length, false).timeout
	alive.flow(0.4)
	anim.play("lie_down", 0.0)
	anim.pause()
	var long: float = anim.get_animation("lie_down").length
	var sat_at: Vector3 = spot + model.global_basis * (sk.transform * sk.get_bone_pose_position(hips)).slide(Vector3.UP)
	var down := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	down.tween_method(func(s: float) -> void:
		anim.seek(s, true)
		var k := smoothstep(0.55, 2.2, s)
		model.rotation.y = lerp_angle(bed["out"], bed["feet"], k)
		var is_ := model.global_basis * (sk.transform * sk.get_bone_pose_position(hips)).slide(Vector3.UP)
		var goal := sat_at.lerp(bed["middle"], k)
		global_position = Vector3(goal.x - is_.x, lerpf(spot.y, top - 0.50 * leg, k), goal.z - is_.z), 0.0, long, long)
	await down.finished

## Up again from the edge of the bed.
func leave_bed(bed: Dictionary) -> void:
	if bed_spot == Vector3.INF:
		return
	global_position = bed_spot
	bed_spot = Vector3.INF
	model.rotation.y = bed["out"]
	Look.shoes(model, true)
	reset_physics_interpolation()
	anim.speed_scale = 1.0
	anim.play("stand_up", 0.0)
	await get_tree().create_timer(anim.get_animation("stand_up").length, false).timeout
	set_frozen(false)

# --- Bicycle -----------------------------------------------------------------

func bike_size() -> float:
	var sk := Look.skeleton_of(model)
	return sk.get_bone_global_rest(sk.find_bone("hips")).origin.y / 0.62  # So the leg is nearly straight when the pedal is down, and a foot reaches the ground at a stop.

var saddle: RefCounted  # How one sits on it, see saddle.gd.
var halts := false  # Brakes to get off.

func mount(bike: Node3D, how: RefCounted) -> void:
	ride = bike
	saddle = how
	halts = false
	ride_speed = 0.0
	_set_focus(null, "")
	pedal = how.crank
	how.turn_crank(pedal)

func dismount() -> void:
	ride = null
	saddle = null
	halts = false
	velocity = Vector3.ZERO
	anim.speed_scale = 1.0
	model.rotation.x = 0.0
	model.rotation.z = 0.0
	_play("idle")

func _cycle(delta: float) -> void:
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var want := Basis(Vector3.UP, yaw) * Vector3(input_dir.x, 0, input_dir.y)
	var top := 9.0 if Input.is_action_pressed("run") and not winded else 5.5
	var pushing := want.length() > 0.1 and not halts
	ride_speed = move_toward(ride_speed, top if pushing else 0.0, delta * (4.0 if pushing else 5.0))
	var slow := ride_speed < 0.7 and not pushing
	var lean: float = -saddle.side * saddle.rest_tilt() * saddle.down
	if pushing:
		var turn := angle_difference(model.rotation.y, atan2(want.x, want.z))
		var step := clampf(turn, -2.8 * delta, 2.8 * delta)
		model.rotation.y += step
		if absf(turn) > 1.6:
			ride_speed = minf(ride_speed, 2.5)
		lean -= clampf(step / delta * ride_speed * 0.018, -0.25, 0.25)
	model.rotation.z = lerpf(model.rotation.z, lean, delta * 6.0)
	var ahead := Vector3(sin(model.rotation.y), 0, cos(model.rotation.y))
	velocity = Vector3(ahead.x * ride_speed, velocity.y - gravity * delta if not is_on_floor() else 0.0, ahead.z * ride_speed)
	move_and_slide()
	ride_speed = minf(ride_speed, Vector2(velocity.x, velocity.z).length() + 0.3)
	# In a low gear at first, then in higher ones: 70 turns a minute at an easy pace, not 190 at full speed.
	pedal += minf(ride_speed * 2.0, 4.2 + ride_speed * 0.55) * delta * (1.0 if pushing else 0.0)
	ride.get_node("Wheels").asked = clampf(angle_difference(model.rotation.y, atan2(want.x, want.z)) * 1.2, -1.0, 1.0) if want.length() > 0.1 else 0.0
	ride.get_node("Pedals").rotation.x = pedal
	saddle.turn_crank(pedal)
	saddle.ride(delta, slow, false)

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
