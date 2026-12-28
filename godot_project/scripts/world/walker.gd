extends Node3D
## Anyone who can walk through the city: family members and strangers.

const Look := preload("res://scripts/world/character_look.gd")
const Things := preload("res://scripts/world/things.gd")
const Kit := preload("res://scripts/world/kit.gd")
const Moves := preload("res://scripts/world/moves.gd")
const Postures := preload("res://scripts/world/postures.gd")

signal arrived

var model: Node3D
var anim: AnimationPlayer
var crowd: Node3D
var watch: Node3D
var busy := false  # Praying or speaking.
var route: Array = []  # [point, junction to cross at or null]
var tall := 1.78
var pace := 1.35
var speed := 0.0
var home_yaw := 0.0
var rest_clip := "idle"
var rest_pose := ""
var crossing: Variant = null  # The junction this person is crossing now.
var waiting: Variant = null
var body: StaticBody3D
var alive: Node
var turned := 0.0
var strode := 0.0
var hurt := false  # Badly hurt: slow, and leaning at every step.
var low := false  # The solid body has the shape of somebody who lies, bows or sits.
var strayed := false  # Off the paths, after a fright or a fall: here nothing says that the way is clear.
var stuck := 0.0
var around := 0.0  # Seconds in which something in the way is gone round, also on the pavement.
var looks := 0.0  # Until the next look ahead.
var hand := 1.0  # Which way round something they go.
var brolly: Node3D  # An open umbrella, in the rain.
var closed := -9999  # When it was last opened or closed.

func dress(kind: String, look: Dictionary) -> void:
	model = Look.person(kind, look)
	add_child(model)
	tall = Look.height(model)
	Kit.block(self, Vector3(0.42, 1.5, 0.42), Vector3(0, 0.75, 0))
	body = get_child(-1) as StaticBody3D
	body.set_meta("person", true)  # No wall for the camera: boom.gd.
	visibility_changed.connect(func() -> void: body.collision_layer = 1 if is_visible_in_tree() else 0)  # Nobody bumps into somebody who is not there.
	anim = model.get_node("AnimationPlayer") as AnimationPlayer
	alive = Look.Alive.of(model)
	Look.idle(model)

func go(points: Array) -> void:
	route = points
	if rest_pose != "":
		Postures.release(model)
		rest_pose = ""

func play(clip: String) -> void:
	Look.talk(model, clip.begins_with("talk"))
	if anim.current_animation != clip:
		anim.play(clip, 0.25)

## Stops where it stands and takes up its pose.
func settle_down(pose := "") -> void:
	route = []
	speed = 0.0
	crossing = null
	waiting = null
	rest_pose = pose
	anim.speed_scale = 1.0
	if pose != "":
		Postures.apply(model, pose, 0.01)
	else:
		play(rest_clip)

func on_road() -> bool:
	return crossing != null

func shelter(on: bool) -> void:
	on = on and not has_meta("no_brolly")
	if brolly == null:
		if not on:
			return
		brolly = umbrella([Color("33506e"), Color("7c2f3d"), Color("2f5d4c"), Color("3a3f48"), Color("b5822e")][get_index() % 5], tall)
		add_child(brolly)
		alive.shaft = brolly
	if brolly.visible != on:
		brolly.visible = on
		closed = Time.get_ticks_msec()

static func umbrella(color: Color, high: float) -> Node3D:
	var n := Node3D.new()
	n.visible = false
	n.add_child(Things.whole("umbrella_open", color))  # From Blender. The hand is at its origin.
	n.position = Vector3(-0.095, 0.63, 0.125) * high
	n.rotation = Vector3(-0.12, 0, -0.13)
	n.scale = Vector3.ONE * clampf(high / 1.75, 0.7, 1.1)
	n.set_meta("own", color)
	return n

## The solid body takes the shape of the pose, so that nobody walks through a person who prays, sits or lies
## down. Called now and then for people close to the player.
func shape_up() -> void:
	var cs := body.get_child(0) as CollisionShape3D
	var upright: bool = rest_pose == "" and not busy and not has_meta("down")
	if upright:
		if low:
			low = false
			(cs.shape as BoxShape3D).size = Vector3(0.42, 1.5, 0.42)
			cs.position = Vector3.ZERO
			body.position = Vector3(0, 0.75, 0)
		return
	var sk := Look.skeleton_of(model)
	var into := global_transform.affine_inverse() * sk.global_transform
	var box := AABB(into * sk.get_bone_global_pose(sk.find_bone("hips")).origin, Vector3.ZERO)
	for b: String in ["head", "chest", "shin.L", "shin.R", "foot.L", "foot.R"]:
		var i := sk.find_bone(b)
		if i >= 0:
			box = box.expand(into * sk.get_bone_global_pose(i).origin)
	low = true
	(cs.shape as BoxShape3D).size = Vector3(maxf(box.size.x + 0.2, 0.42), 1.5, maxf(box.size.z + 0.24, 0.42))
	cs.position = Vector3.ZERO
	var mid := box.get_center()
	body.position = Vector3(mid.x, 0.75, mid.z)

## Called by the crowd every physics step.
func step(delta: float) -> void:
	alive.feet_on = visible and anim.is_playing() and crowd != null and crowd.near_eye(global_position)
	if busy or not visible:
		speed = 0.0
		return
	if route.is_empty():
		_look_around(delta)
		return
	var next: Array = route[0]
	var to: Vector3 = next[0] - global_position
	to.y = 0.0
	if to.length() < 0.35:
		crossing = null
		global_position.y = next[0].y
		route.pop_front()
		if route.is_empty():
			strayed = false
			settle_down()
			arrived.emit()
		return
	waiting = null
	var wanted: float = pace * (1.0 + 0.2 * crowd.rain) * (0.55 if hurt else 1.0)
	if next[1] != null and crossing == null:
		if crowd.traffic.may_walk(next[1]):
			crossing = next[1]
		else:
			waiting = next[1]
			wanted = 0.0
	# Family waits for the player to come closer.
	if watch and crossing == null and global_position.distance_to(watch.global_position) < 2.2:
		wanted = 0.0
	var way := to.normalized()
	var push: Vector3 = crowd.push_on(self, way) if wanted > 0.0 else Vector3.ZERO
	var move := (way * wanted + push).limit_length(pace * 1.15)
	if wanted > 0.0 and move.dot(way) < 0.15 and crossing != null:
		move += way * 0.3
	looks -= delta
	around = maxf(0.0, around - delta)
	if looks <= 0.0 and wanted > 0.0 and not strayed and crowd.near_eye(global_position, 45.0):
		looks = 0.16
		if _reach(way) < 1.3:
			around = 1.4
	if (strayed or around > 0.0) and move.length() > 0.05:
		move = _round(move, delta)
	global_position += move * delta
	speed = lerpf(speed, move.length(), minf(1.0, delta * 8.0))
	if speed > 0.15:
		if move.length() > 0.1:
			rotation.y = lerp_angle(rotation.y, atan2(move.x, move.z), minf(1.0, delta * 7.0))
		var gait := Moves.gait(tall, speed, false, false, anim.current_animation)
		Look.talk(model, false)
		Moves.stride(anim, gait[0], gait[1])
		alive.feet_speed = speed
		alive.lean_goal = Vector2(0.02 * speed, clampf(-angle_difference(turned, rotation.y) / delta * speed * 0.03, -0.12, 0.12) + (0.10 * maxf(0.0, sin(anim.current_animation_position / maxf(0.1, anim.current_animation_length) * TAU)) if hurt else 0.0))
		turned = rotation.y
	else:
		play("idle")
		anim.speed_scale = 1.0
		alive.lean_goal = Vector2.ZERO
		_face_player(delta, rotation.y)

## Goes round fences, walls, parked vehicles and whatever else stands in the way.
func _round(move: Vector3, delta: float) -> Vector3:
	var way := move.normalized()
	if _open(way):
		stuck = maxf(0.0, stuck - delta * 0.5)
		return move
	if stuck == 0.0:  # The side that is open farther.
		hand = 1.0 if _reach(way.rotated(Vector3.UP, 1.2)) >= _reach(way.rotated(Vector3.UP, -1.2)) else -1.0
	stuck += delta
	if stuck > 7.0:
		stuck = 0.01
		hand = -hand
	for i in range(1, 8):
		var other := way.rotated(Vector3.UP, hand * i * 0.4)
		if _open(other):
			return other * move.length()
	return Vector3.ZERO if strayed else move  # Hemmed in on every side: something was set down on them. Out of it.

func _open(way: Vector3) -> bool:
	return _reach(way) > 0.5

func _reach(way: Vector3) -> float:
	var out := 4.0
	var own: Array[RID] = [body.get_rid()]
	var side := way.cross(Vector3.UP) * 0.24  # Both shoulders, so that nobody brushes through a corner.
	for from: Vector3 in [Vector3(0, 0.4, 0), Vector3(0, 1.0, 0), Vector3(0, 0.6, 0) + side, Vector3(0, 0.6, 0) - side]:
		from += global_position
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * 4.0, 1, own))
		if not hit.is_empty() and hit["normal"].y < 0.6 and not hit["collider"].has_meta("door"):  # A door opens before them.
			out = minf(out, from.distance_to(hit["position"]))
	return out

func _look_around(delta: float) -> void:
	speed = 0.0
	alive.lean_goal = Vector2.ZERO
	if rest_pose == "":
		_face_player(delta, home_yaw)

func _face_player(delta: float, otherwise: float) -> void:
	var yaw := otherwise
	if watch:
		var to := watch.global_position - global_position
		if to.length() < 4.5:
			yaw = atan2(to.x, to.z)
	rotation.y = lerp_angle(rotation.y, yaw, minf(1.0, delta * 4.0))
