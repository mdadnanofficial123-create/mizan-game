extends Node3D
## Anyone who can walk through the city: family members and strangers.

const Look := preload("res://scripts/world/character_look.gd")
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
var brolly: Node3D  # An open umbrella, in the rain.

func dress(kind: String, look: Dictionary) -> void:
	model = Look.person(kind, look)
	add_child(model)
	tall = Look.height(model)
	Kit.block(self, Vector3(0.42, 1.5, 0.42), Vector3(0, 0.75, 0))
	body = get_child(-1) as StaticBody3D
	anim = model.get_node("AnimationPlayer") as AnimationPlayer
	alive = Look.Alive.of(model)
	Look.idle(model)

func go(points: Array) -> void:
	route = points
	if rest_pose != "":
		Postures.release(model)
		rest_pose = ""

func play(clip: String) -> void:
	Look.talk(model, clip == "talk")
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
	if brolly == null:
		if not on:
			return
		brolly = umbrella([Color("33506e"), Color("7c2f3d"), Color("2f5d4c"), Color("3a3f48"), Color("b5822e")][get_index() % 5], tall)
		add_child(brolly)
	if brolly.visible != on:
		brolly.visible = on

static func umbrella(color: Color, high: float) -> Node3D:
	var n := Node3D.new()
	n.visible = false
	Kit.limb(n, Vector3(0, high * 0.62, 0.24), Vector3(0, high * 1.24, 0.16), 0.012, 0.012, Kit.mat(Color("2a2c30")), 5)
	Kit.put(n, Kit.lathe([Vector2(0.62, 0), Vector2(0.5, 0.13), Vector2(0.26, 0.23), Vector2(0, 0.28)], 8), Kit.mat(color, 0.7), Vector3(0, high * 1.06, 0.16))
	return n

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
			settle_down()
			arrived.emit()
		return
	waiting = null
	var wanted: float = pace * (1.0 + 0.2 * crowd.rain)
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
	global_position += move * delta
	speed = lerpf(speed, move.length(), minf(1.0, delta * 8.0))
	if speed > 0.15:
		if move.length() > 0.1:
			rotation.y = lerp_angle(rotation.y, atan2(move.x, move.z), minf(1.0, delta * 7.0))
		var gait := Moves.gait(tall, speed, brolly != null and brolly.visible, false, anim.current_animation)
		Look.talk(model, false)
		Moves.stride(anim, gait[0], gait[1])
		alive.feet_speed = speed
		alive.lean_goal = Vector2(0.02 * speed, clampf(-angle_difference(turned, rotation.y) / delta * speed * 0.03, -0.12, 0.12))
		turned = rotation.y
	else:
		play("carry" if brolly and brolly.visible else "idle")
		anim.speed_scale = 1.0
		alive.lean_goal = Vector2.ZERO
		_face_player(delta, rotation.y)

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
