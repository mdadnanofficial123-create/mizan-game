extends Node3D
## Anyone who can walk through the city: family members and strangers.

const Look := preload("res://scripts/world/character_look.gd")
const Kit := preload("res://scripts/world/kit.gd")
const Postures := preload("res://scripts/world/postures.gd")

signal arrived

var model: Node3D
var anim: AnimationPlayer
var crowd: Node3D
var watch: Node3D
var busy := false  # Praying or speaking.
var route: Array = []  # [point, junction to cross at or null]
var pace := 1.35
var speed := 0.0
var home_yaw := 0.0
var rest_clip := "idle"
var rest_pose := ""
var crossing: Variant = null  # The junction this person is crossing now.
var waiting: Variant = null
var body: StaticBody3D

func dress(kind: String, look: Dictionary) -> void:
	model = (load("res://assets/ready/characters/%s.glb" % kind) as PackedScene).instantiate()
	add_child(model)
	Look.apply(model, kind, look)
	Kit.block(self, Vector3(0.42, 1.5, 0.42), Vector3(0, 0.75, 0))
	body = get_child(-1) as StaticBody3D
	anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	for clip: String in ["idle", "walk", "talk", "run"]:
		if anim.has_animation(clip):
			anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	Look.idle(model)

func go(points: Array) -> void:
	route = points
	if rest_pose != "":
		Postures.release(model)
		rest_pose = ""

func play(clip: String) -> void:
	if anim.current_animation != clip:
		anim.play(clip, 0.2)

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

## Called by the crowd every physics step.
func step(delta: float) -> void:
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
	var wanted := pace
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
		play("run" if speed > 2.3 else "walk")
		anim.speed_scale = clampf(speed / (3.2 if speed > 2.3 else 1.7), 0.45, 1.4)
	else:
		play("idle")
		anim.speed_scale = 1.0
		_face_player(delta, rotation.y)

func _look_around(delta: float) -> void:
	speed = 0.0
	if rest_pose == "":
		_face_player(delta, home_yaw)

func _face_player(delta: float, otherwise: float) -> void:
	var yaw := otherwise
	if watch:
		var to := watch.global_position - global_position
		if to.length() < 4.5:
			yaw = atan2(to.x, to.z)
	rotation.y = lerp_angle(rotation.y, yaw, minf(1.0, delta * 4.0))
