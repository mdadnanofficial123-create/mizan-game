extends RefCounted
## Watches somebody who gets on, rides and gets off, picture for picture: jumps of hips, hands, feet and camera, limbs that flip, and a
## thigh inside the saddle. For the bot "rides" in play.gd and for the picture tool tools/run/pictures/saddle.gd.

const Look := preload("res://scripts/world/character_look.gd")

var g: Node
var machine: Node3D
var probe := {}
var track: Array[Dictionary] = []
var worst := {}  # Of the last measure(): "jerk" (cm in a tick, squared), "turn" (degrees in a tick, squared), "deep" (cm).

func _init(game: Node) -> void:
	g = game
	listen(Look.skeleton_of(g.player.model))

## One picture is over.
func step() -> void:
	if probe.is_empty():
		return
	track.append(probe.duplicate())
	track[-1]["deep"] = deep() if track.size() % 6 == 1 else [0.0]

## Points all over saddle, tank and frame, in the space of the machine: how deep a thigh (6.5 cm thick) goes into them.
var cloud := PackedVector3Array()

func scan(kind: String, size: float) -> void:
	cloud.clear()
	var m: Mesh = load("res://scripts/world/car.gd").parts(kind)["body"][0]
	var f := m.get_faces()
	for i in range(0, f.size(), 3):
		var a := f[i] * size
		var b := f[i + 1] * size
		var c := f[i + 2] * size
		if a.z > 0.30 * size or a.y < 0.35:  # The bar and what lies under the thighs do not count.
			continue
		var n := clampi(ceili(maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a))) / 0.025), 1, 12)
		for u in n + 1:
			for v in n + 1 - u:
				cloud.append(a + (b - a) * u / n + (c - a) * v / n)

func deep() -> Array:
	var inv := machine.get_global_transform_interpolated().orthonormalized().affine_inverse()
	var out := [0.0, Vector3.ZERO, ""]
	for w: String in [".L", ".R"]:
		var a: Vector3 = inv * (probe["thigh" + w] as Vector3)
		var b: Vector3 = inv * (probe["shin" + w] as Vector3)
		for p in cloud:
			var d := 0.065 - p.distance_to(Geometry3D.get_closest_point_to_segment(p, a, b))
			if d > out[0]:
				out = [d, p, w]
	return out

func listen(sk: Skeleton3D) -> void:
	sk.skeleton_updated.connect(func() -> void:
		var t := sk.get_global_transform_interpolated()
		for b: String in ["hips", "foot.L", "foot.R", "toes.L", "toes.R", "hand.L", "hand.R", "head", "thigh.L", "thigh.R", "shin.L", "shin.R"]:
			probe[b] = t * sk.get_bone_global_pose(sk.find_bone(b)).origin
		var turns := []
		for b: String in JOINTS:
			if b != "camera":
				turns.append((t.basis.orthonormalized() * sk.get_bone_global_pose(sk.find_bone(b)).basis.orthonormalized()).get_rotation_quaternion() if b == "hips" else sk.get_bone_pose_rotation(sk.find_bone(b)))
		var lens: Camera3D = g.player.spring_arm.get_parent().find_children("*", "Camera3D", true, false)[0]
		turns.append(lens.get_global_transform_interpolated().basis.get_rotation_quaternion())
		probe["turns"] = turns
		probe["camera"] = lens.get_global_transform_interpolated().origin
		probe["machine"] = machine.get_global_transform_interpolated() * Vector3(0, 1, 0) if is_instance_valid(machine) else Vector3.ZERO)

## The worst change from one tick to the next: of the way of a bone (cm), of the turning of a joint and of the camera (degrees), of the machine.
func measure(name: String, tell := true) -> void:
	worst = {"jerk": 0.0, "turn": 0.0, "deep": 0.0}
	var row := ""
	for b: String in ["hips", "foot.L", "foot.R", "head", "hand.L", "hand.R", "machine", "camera"]:
		var most := [0.0, 0]
		for i in range(2, track.size()):
			var jerk: float = (track[i][b] - 2.0 * track[i - 1][b] + track[i - 2][b]).length() * 100.0
			if jerk > most[0]:
				most = [jerk, i]
		worst["jerk"] = maxf(worst["jerk"], most[0])
		row += "%s%s %.1f@%d  " % ["!" if most[0] > 3.0 else "", b, most[0], most[1]]
	if tell:
		print("JERK %s (%d) %s" % [name, track.size(), row])
	row = ""
	var turns: Array = track[-1]["turns"]
	for n in turns.size():
		var most := [0.0, 0]
		for i in range(2, track.size()):
			var a: Quaternion = (track[i - 1]["turns"][n] as Quaternion).inverse() * (track[i]["turns"][n] as Quaternion)
			var b: Quaternion = (track[i - 2]["turns"][n] as Quaternion).inverse() * (track[i - 1]["turns"][n] as Quaternion)
			var jerk := rad_to_deg(a.angle_to(b))
			if jerk > most[0]:
				most = [jerk, i]
		worst["turn"] = maxf(worst["turn"], most[0])
		if most[0] > 7.0:
			row += "%s %.0f@%d  " % [JOINTS[n], most[0], most[1]]
	if tell:
		print("SNAP %s %s" % [name, row])
	var into := ""
	for i in track.size():
		worst["deep"] = maxf(worst["deep"], track[i]["deep"][0] * 100.0)
		if track[i]["deep"][0] > 0.02:
			into += "%d:%.0f%s(%.2v) " % [i, track[i]["deep"][0] * 100.0, track[i]["deep"][2], track[i]["deep"][1]]
	if tell:
		print("DEEP %s cm %s" % [name, into])

const JOINTS := ["hips", "spine", "chest", "head", "thigh.L", "thigh.R", "shin.L", "shin.R", "foot.L", "foot.R", "upper_arm.L", "upper_arm.R", "forearm.L", "forearm.R", "hand.L", "hand.R", "camera"]
