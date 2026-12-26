extends RefCounted
## Blood and bruises on a person. A mark is [place, strength], strength above zero for blood and below for a
## bruise. The skin shader draws at most six, strongest first. Children never carry any.

const Look := preload("res://scripts/world/character_look.gd")
const MOST := 6
const FACE := ["brow_l", "brow_r", "cheek_l", "cheek_r", "nose", "lip"]
const LIMBS := ["knee_l", "knee_r", "palm_l", "palm_r", "elbow_l", "elbow_r"]
## Place: bone at rest, then the way from it as a share of body height.
const PLACES := {"brow_l": ["head", Vector3(0.020, 0.082, 0.052)], "brow_r": ["head", Vector3(-0.020, 0.082, 0.052)], "cheek_l": ["head", Vector3(0.028, 0.048, 0.046)], "cheek_r": ["head", Vector3(-0.028, 0.048, 0.046)],
	"nose": ["head", Vector3(0.0, 0.050, 0.062)], "lip": ["head", Vector3(0.008, 0.032, 0.055)], "chest": ["chest", Vector3(0.02, 0.03, 0.075)], "belly": ["spine", Vector3(0, 0.02, 0.075)], "back": ["chest", Vector3(0, 0.02, -0.07)],
	"knee_l": ["shin.L", Vector3(0, 0, 0.035)], "knee_r": ["shin.R", Vector3(0, 0, 0.035)], "palm_l": ["hand.L", Vector3(0, 0, 0)], "palm_r": ["hand.R", Vector3(0, 0, 0)], "elbow_l": ["forearm.L", Vector3(0, 0, -0.02)], "elbow_r": ["forearm.R", Vector3(0, 0, -0.02)]}

static var blood := true  # Off in the settings: only bruises are shown.

## Where a place lies on the standing body.
static func point(model: Node3D, place: String) -> Vector3:
	var sk := Look.skeleton_of(model)
	var i := sk.find_bone(PLACES[place][0])
	return (sk.get_bone_global_rest(i).origin if i >= 0 else Vector3.ZERO) + (PLACES[place][1] as Vector3) * Look.height(model)

static func show(model: Node3D, marks: Array) -> void:
	var sk := Look.skeleton_of(model)
	var mi := sk.get_node("Body") as MeshInstance3D
	var list := marks if model.get_meta("kind") != "child" else []
	if not blood:
		list = list.map(func(m: Array) -> Array: return [m[0], -absf(m[1]) * 0.7])
	list = list.duplicate()
	list.sort_custom(func(a: Array, b: Array) -> bool: return absf(a[1]) > absf(b[1]))
	for i in MOST:
		var v := Vector4.ZERO
		if i < list.size() and PLACES.has(list[i][0]):
			var at := point(model, list[i][0])
			v = Vector4(at.x, at.y, at.z, clampf(float(list[i][1]), -1.0, 1.0))
		mi.set_instance_shader_parameter("mark%d" % i, v)

## Adds a mark, or makes the one that is there worse.
static func add(marks: Array, place: String, strength: float) -> void:
	for m: Array in marks:
		if m[0] == place and signf(m[1]) == signf(strength):
			m[1] = clampf(float(m[1]) + strength * 0.6, -1.0, 1.0)
			return
	marks.append([place, clampf(strength, -1.0, 1.0)])
	if marks.size() > MOST:
		marks.sort_custom(func(a: Array, b: Array) -> bool: return absf(a[1]) > absf(b[1]))
		marks.pop_back()

## Time closes wounds. Blood dries up first, bruises stay longer.
static func fade(marks: Array, hours: float) -> void:
	for i in range(marks.size() - 1, -1, -1):
		marks[i][1] = move_toward(float(marks[i][1]), 0.0, hours * (0.16 if marks[i][1] > 0.0 else 0.05))
		if absf(marks[i][1]) < 0.03:
			marks.remove_at(i)

## Water takes the blood away and leaves the bruise under it.
static func wash(marks: Array) -> void:
	for m: Array in marks:
		if m[1] > 0.0:
			m[1] = -m[1] * 0.45
