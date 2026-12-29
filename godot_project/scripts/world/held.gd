extends RefCounted
## What somebody holds before the eyes: a phone or an open book (tools/blender/reading.py), and the clips that go with it.
## The phone is used as recorded ("phone_out", "phone_use", "phone_away"). For reading there is no recording: the body stands or
## sits as recorded, and only the arms and the bend of the neck are made here. For anybody, standing or on any seat.

const Things := preload("res://scripts/world/things.gd")
const Recorded := preload("res://scripts/world/recorded.gd")
const Look := preload("res://scripts/world/character_look.gd")
const Kit := preload("res://scripts/world/kit.gd")
const Rig := preload("res://scripts/world/rig.gd")

const DRAWN := 0.56  # Seconds of "phone_out" until the hand comes out of the pocket with it,
const GONE := 0.44  # and of "phone_away" until it is in there again.
const TURNS := Vector2(3.0, 4.5)  # When a page is turned, in seconds of "read_book".
const PAGE := Vector3(0, -0.050, 0.215)  # The middle of the book from the chest, in body heights.
const TABLE := Vector3(0, 0.062, 0.010)  # So much higher over a table, with the elbows at its edge.
const TILT := 0.72  # How far the book is raised towards the eyes.

## The phone in the right hand. The place in it is told by `lies`, `in_palm` or `at_ear`.
static func phone(model: Node3D) -> Node3D:
	var n := _in(model, "hand.R")
	var body := Things.build("phone_open")
	(body.get_node("screen") as MeshInstance3D).material_override = Kit.mat(Color("9fc9e6"), 0.2, false, 0.9)
	n.add_child(body)
	return n

static func _in(model: Node3D, bone: String) -> Node3D:
	var at := BoneAttachment3D.new()
	at.bone_name = bone
	Look.skeleton_of(model).add_child(at)
	var n := Node3D.new()
	at.add_child(n)
	return n

static func drop(n: Node3D) -> void:
	if is_instance_valid(n):
		n.get_parent().queue_free()

## Where the phone lies in the right hand while both thumbs are over it, as the recorded hands are at `t` of the clip.
static func lies(model: Node3D, id := "phone_use", t := 1.0) -> Transform3D:
	var baked := Recorded.phone_in_hand(model, id)
	if baked != Transform3D():
		return baked
	var r := Recorded.bone_at(model, id, t, "hand.R")
	var l := Recorded.bone_at(model, id, t, "hand.L")
	var head := Recorded.bone_at(model, id, t, "head").origin
	var long := _fingers(model)
	var pr := r.origin + r.basis.y * long * 0.80 + r.basis.z * 0.028
	var pl := l.origin + l.basis.y * long * 0.80 + l.basis.z * 0.028
	var mid := pr.lerp(pl, 0.40)
	var up := (head - mid).normalized()  # The screen looks at the eyes.
	var away := r.basis.y + l.basis.y
	away = (away - up * away.dot(up)).normalized()
	return r.affine_inverse() * Transform3D(Basis(up.cross(-away), up, -away), mid)

## Along the fingers, in front of the palm: to photograph, and at the ear.
static func in_palm(model: Node3D) -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Vector3(0, _fingers(model) * 0.95, 0.018))

static func _fingers(model: Node3D) -> float:
	var sk := Look.skeleton_of(model)
	return sk.get_bone_global_rest(sk.find_bone("hand.R")).origin.distance_to(sk.get_bone_global_rest(sk.find_bone("fingers1.R")).origin)

## The legs of a seat under a recorded body. `seat` is a pose of postures.gd.
static func sat(p: Dictionary, seat: Dictionary) -> void:
	for k: String in ["leg_l", "leg_r"]:
		p.erase(k)
	for k: String in ["hips", "leg", "leg_l", "leg_r"]:
		if seat.has(k):
			p[k] = seat[k]

## Using the phone on a seat: arms, back and head as recorded. The name of the clip, or "" without a recording.
static func phone_on_seat(model: Node3D, seat: Dictionary) -> String:
	var id := "phone_use_%d" % roundi((seat["hips"] as Vector3).y * 1000.0)
	return id if Recorded.mixed(model, id, "phone_use", func(p: Dictionary, _t: float) -> void: sat(p, seat), 3) else ""

# --- Reading -----------------------------------------------------------------

## The clip of somebody who reads. `seat`: the pose of a seat, or empty for somebody who stands.
static func reading(model: Node3D, seat := {}, table := false) -> String:
	var H := Look.height(model)
	var id := "read_book" if seat.is_empty() else "read_book_%d" % roundi((seat["hips"] as Vector3).y * 1000.0)
	if table:
		id += "_table"
	var done := Recorded.mixed(model, id, "idle", func(p: Dictionary, t: float) -> void:
		if not seat.is_empty():
			sat(p, seat)
		var down := Basis(Vector3.RIGHT, deg_to_rad(5.0 + 1.5 * sin(t * 1.3)))
		p["trunk"][3] = p["trunk"][3] * Basis(down.get_rotation_quaternion() * Quaternion(Vector3.RIGHT, 0.16))
		p["trunk"][4] = p["trunk"][4] * Basis(down.get_rotation_quaternion() * Quaternion(Vector3.RIGHT, 0.36))
		var turned := turn_of(t)
		for left: bool in [true, false]:
			var m := 1.0 if left else -1.0
			var at := Vector3(m * 0.128, -0.050, -0.030)  # From the middle of the book: across, along the page, out of it.
			var busy := 0.0
			if not left and turned > 0.0:  # Over the page at its corner, across with it, and back under the cover.
				busy = smoothstep(0.0, 0.12, turned) * (1.0 - smoothstep(0.88, 1.0, turned))
				var over := smoothstep(0.15, 0.80, turned)
				at = at.lerp(Vector3(-0.15 * cos(over * PI * 0.72), -0.065, 0.055 + 0.085 * sin(over * PI)), busy)
				at += Vector3(-0.085, 0.0, 0.0) * sin(busy * PI)  # Round the edge of the book, not through the paper.
			var there := (PAGE + (TABLE if table else Vector3.ZERO)) * H + _of_page(at)
			p["arm_l" if left else "arm_r"] = {"from": "chest", "to": there / H, "turns": true, "elbow": Vector3(m * 0.55, -1, -0.25),
				"hand": Vector3(-m * 0.55, 0.45, 0.72).lerp(Vector3(-m * 0.45, -0.05, 0.9), busy), "palm": Vector3(-m * 0.30, 0.78, -0.55).lerp(Vector3(-m * 0.5, -0.75, 0.3), busy),
				"curl": lerpf(0.34, 0.30, busy), "thumb": lerpf(0.75, 0.5, busy)}, 3)
	return id if done else ""

static func _of_page(at: Vector3) -> Vector3:
	return Vector3(at.x, at.y * sin(TILT) + at.z * cos(TILT), at.y * cos(TILT) - at.z * sin(TILT))

## How far the turning of the page has got at this moment of the clip, 0 to 1. Zero while nothing is turned.
static func turn_of(t: float) -> float:
	return (t - TURNS.x) / (TURNS.y - TURNS.x) if t > TURNS.x and t < TURNS.y else 0.0

## The open book as the arms of the clip hold it before the chest. It is in the left hand, which does not let go of it: so it
## comes up with the hand and goes down with it.
static func book(model: Node3D, id: String, own := Color.WHITE) -> Node3D:
	var n := _in(model, "hand.L")
	n.add_child(Things.build("book_open", own))
	var sk := Look.skeleton_of(model)
	var face := _of_page(Vector3(0, 0, 1))
	var up := _of_page(Vector3(0, 1, 0))
	var chest := Recorded.bone_at(model, id, 1.0, "chest")
	# The chest bone has turns of its own at rest; the arms are told as seen from the front.
	var front := chest.basis.orthonormalized() * sk.get_bone_global_rest(sk.find_bone("chest")).basis.orthonormalized().inverse()
	var there := Transform3D(front * Basis(up.cross(face), face, -up), chest.origin + front * ((PAGE + (TABLE if id.ends_with("_table") else Vector3.ZERO)) * Look.height(model)))
	n.transform = Recorded.bone_at(model, id, 1.0, "hand.L").affine_inverse() * there
	return n

## The loose leaf goes over with the hand.
static func leaf(n: Node3D, t: float) -> void:
	(n.get_child(0).get_node("leaf") as Node3D).rotation.z = smoothstep(0.15, 0.80, turn_of(t)) * PI * 0.985
