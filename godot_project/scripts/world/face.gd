extends Node
## Blinking, small eye movements and a mouth that moves while talking.

const NEAR := 22.0

var sk: Skeleton3D
var talking := false
var mood := 0.0  # Eyebrows: above 0 raised, below 0 drawn down.
var closed := false  # Eyes stay shut, as in a deep breath.
var bones := {}
var rest := {}
var blink := 2.0
var time := randf() * 20.0
var gaze := Vector2.ZERO
var goal := Vector2.ZERO
var gaze_time := 1.0
var jaw := 0.0
var wait := randf() * 0.2  # Seconds until somebody far away is asked again whether they are near.
var up := {}  # Bone: from the head to its own axes. They never change.

func setup(skeleton: Skeleton3D) -> void:
	sk = skeleton
	for n: String in ["jaw", "lid.L", "lid.R", "eye.L", "eye.R", "brow.L", "brow.R"]:
		bones[n] = sk.find_bone(n)
		rest[n] = sk.get_bone_rest(bones[n])
		up[n] = sk.get_bone_global_rest(sk.get_bone_parent(bones[n])).basis.orthonormalized().inverse()

var shown := {}

func _process(delta: float) -> void:
	wait -= delta
	if wait > 0.0:
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null or camera.global_position.distance_squared_to(sk.global_position) > NEAR * NEAR:
		wait = 0.2
		return
	time += delta
	blink -= delta
	if blink < -0.16:
		blink = randf_range(1.8, 5.5)
	var shut := 1.0 if closed else clampf(1.0 - absf(blink + 0.08) / 0.08, 0.0, 1.0)
	gaze_time -= delta
	if gaze_time < 0.0:
		gaze_time = randf_range(0.8, 3.0)
		goal = Vector2(randf_range(-0.22, 0.22), randf_range(-0.08, 0.08)) if randf() < 0.6 else Vector2.ZERO
	gaze = gaze.lerp(goal, minf(1.0, delta * 14.0))
	var open := 0.0
	if talking:
		open = clampf(0.45 + 0.4 * sin(time * 11.0) + 0.3 * sin(time * 17.3 + 1.0), 0.0, 1.0) * (0.35 if fmod(time, 2.6) > 2.2 else 1.0)
	jaw = lerpf(jaw, open, minf(1.0, delta * 18.0))
	_turn("jaw", Vector3.RIGHT, jaw * 0.17)
	for s: String in [".L", ".R"]:
		_turn("lid" + s, Vector3.RIGHT, shut * 0.72 + gaze.y * -0.5)
		_turn("eye" + s, Vector3.UP, gaze.x, Vector3.RIGHT, -gaze.y)
		_turn("brow" + s, Vector3.RIGHT, -mood * 0.12 - jaw * 0.03)

## Turns a bone around an axis of the head, from its resting place.
func _turn(bone: String, axis: Vector3, angle: float, axis2 := Vector3.RIGHT, angle2 := 0.0) -> void:
	# Most of the time nothing in a face moves. What stands already is not worked out again.
	var now := Vector2(angle, angle2)
	if shown.has(bone) and (shown[bone] as Vector2).distance_squared_to(now) < 0.000004:
		return
	shown[bone] = now
	var i: int = bones[bone]
	var to: Basis = up[bone]
	var turn := Basis(to * axis, angle)
	if angle2 != 0.0:
		turn *= Basis(to * axis2, angle2)
	sk.set_bone_pose_rotation(i, (turn * (rest[bone] as Transform3D).basis).get_rotation_quaternion())
