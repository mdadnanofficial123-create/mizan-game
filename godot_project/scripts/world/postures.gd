extends RefCounted
## The poses people hold: prayer, wudu, sitting and work. See rig.gd for how a pose is written.

const Moves := preload("res://scripts/world/moves.gd")
const Rig := preload("res://scripts/world/rig.gd")
const Look := preload("res://scripts/world/character_look.gd")

const DOWN := Vector3(0, -1, 0)
const AHEAD := Vector3(0, 0, 1)

# Legs shared by several poses. Lengths are shares of the body height.
const KNEEL := {"hips": Vector3(0, 0.128, -0.03),
	"leg_l": {"thigh": Vector3(0.20, -0.35, 1), "shin": Vector3(-0.30, -0.07, -1), "knee": Vector3(0, 0.3, 1), "foot": Vector3(-0.35, -0.02, -1), "top": Vector3(0, -1, 0)},
	"leg_r": {"thigh": Vector3(-0.20, -0.35, 1), "shin": Vector3(-0.06, 0.34, -1), "knee": Vector3(0, 0.3, 1), "foot": Vector3(0, -1, -0.12), "top": Vector3(0, 0, 1), "toes": Vector3(0, -0.05, 1), "toe_top": Vector3(0, 1, 0)}}
const SEAT := {"hips": Vector3(0, 0.305, 0), "leg": {"to": Vector3(0.062, 0.045, 0.225), "knee": Vector3(0.15, 1, 1)}}
const ON_LAP := {"from": "shin", "to": Vector3(-0.012, 0.052, -0.055), "elbow": Vector3(0.7, -0.3, -0.7), "hand": Vector3(-0.05, -0.12, 1), "palm": Vector3(0, -1, -0.1), "curl": 0.16}

const TABLE := {
	"stand": {},
	# --- Salah ---
	"takbir": {"head": Vector3(6, 0, 0), "arm": {"to": Vector3(0.128, 0.835, 0.055), "elbow": Vector3(1, -0.9, 0.1), "hand": Vector3(0.05, 1, 0.03), "palm": Vector3(-0.1, 0, 1), "curl": 0.06}},
	"qiyam": {"head": Vector3(16, 0, 0), "arm_l": {"to": Vector3(0.050, 0.715, 0.103), "elbow": Vector3(1, -0.8, -0.2), "hand": Vector3(-1, 0.10, 0.12), "palm": Vector3(0, 0, -1), "curl": 0.12},
		"arm_r": {"to": Vector3(-0.030, 0.722, 0.128), "elbow": Vector3(-1, -0.8, -0.2), "hand": Vector3(1, 0.02, 0.0), "palm": Vector3(0, 0, -1), "curl": 0.3}},
	"ruku": {"dip": Vector3(0, -0.006, -0.075), "pelvis": Vector3(78, 0, 0), "spine": Vector3(9, 0, 0), "head": Vector3(-8, 0, 0),
		"arm": {"from": "shin", "to": Vector3(0.004, 0.040, 0.043), "elbow": Vector3(1, 0.3, 0.2), "hand": Vector3(0.05, -1, 0.12), "palm": Vector3(0, -0.1, -1), "curl": 0.14}},
	"sujud": {"hips": Vector3(0, 0.268, -0.055), "pelvis": Vector3(106, 0, 0), "spine": Vector3(20, 0, 0), "head": Vector3(-14, 0, 0),
		"leg": {"to": Vector3(0.056, 0.104, -0.245), "knee": Vector3(0.05, -1, 1), "foot": Vector3(0, -1, -0.12), "top": AHEAD, "toes": Vector3(0, -0.05, 1), "toe_top": Vector3(0, 1, 0)},
		"arm": {"to": Vector3(0.135, 0.030, 0.215), "elbow": Vector3(0.9, 0.0, -0.9), "hand": Vector3(-0.06, -0.06, 1), "palm": DOWN, "curl": 0.02, "thumb": 0.0}},
	"sit": {"with": "KNEEL", "spine": Vector3(3, 0, 0), "head": Vector3(18, 0, 0), "arm": ON_LAP},
	# The right index finger points while the shahada is said.
	"tashahhud": {"with": "KNEEL", "spine": Vector3(3, 0, 0), "head": Vector3(20, 0, 0), "arm": ON_LAP, "arm_r": {"curl": 0.95, "index": 0.0, "thumb": 0.9}},
	"salam_right": {"with": "KNEEL", "spine": Vector3(3, 0, 0), "head": Vector3(4, -72, 0), "arm": ON_LAP},
	"salam_left": {"with": "KNEEL", "spine": Vector3(3, 0, 0), "head": Vector3(4, 72, 0), "arm": ON_LAP},
	"dua": {"with": "KNEEL", "spine": Vector3(3, 0, 0), "head": Vector3(14, 0, 0), "arm": {"from": "chest", "to": Vector3(0.040, 0.035, 0.150), "elbow": Vector3(0.6, -1, -0.2), "hand": Vector3(-0.10, 0.62, 0.75), "palm": Vector3(-0.1, 0.75, -0.65), "curl": 0.16}},
	"dua_stand": {"head": Vector3(8, 0, 0), "arm": {"from": "chest", "to": Vector3(0.040, 0.035, 0.150), "elbow": Vector3(0.6, -1, -0.2), "hand": Vector3(-0.10, 0.62, 0.75), "palm": Vector3(-0.1, 0.75, -0.65), "curl": 0.16}},
	# --- Sitting and riding ---
	"bench": {"with": "SEAT", "spine": Vector3(4, 0, 0), "arm": ON_LAP},
	"ground": {"hips": Vector3(0, 0.072, -0.06), "pelvis": Vector3(-6, 0, 0), "spine": Vector3(12, 0, 0), "leg_l": {"thigh": Vector3(0.75, 0.12, 0.8), "shin": Vector3(-1, -0.22, 0.10), "knee": Vector3(0.6, 0.5, 1), "foot": Vector3(-0.7, -0.1, 0.6)}, "leg_r": {"thigh": Vector3(-0.75, 0.10, 0.8), "shin": Vector3(1, -0.22, -0.30), "knee": Vector3(-0.6, 0.5, 1), "foot": Vector3(0.7, -0.1, 0.6)}, "arm": ON_LAP},
	"sofa": {"with": "SEAT", "pelvis": Vector3(-14, 0, 0), "spine": Vector3(4, 0, 0), "head": Vector3(8, 0, 0), "arm": ON_LAP, "arm_l": {"to": Vector3(0.02, 0.055, -0.09)}},
	"cycle": {"dip": Vector3(0, 0.040, 0), "pelvis": Vector3(14, 0, 0), "head": Vector3(-8, 0, 0), "leg": {"thigh": Vector3(0.1, -0.5, 0.8), "shin": Vector3(0, -1, -0.1)},
		"arm": {"up": Vector3(0.18, -0.75, 0.6), "fore": Vector3(0.0, -0.1, 1), "world": true, "hand": Vector3(0, -0.15, 1), "palm": DOWN, "curl": 0.75}},
	"drive": {"with": "SEAT", "pelvis": Vector3(-10, 0, 0), "arm": {"from": "chest", "to": Vector3(0.09, -0.05, 0.21), "hand": Vector3(-0.3, 0.6, 0.8), "palm": Vector3(-0.8, -0.2, 0.3), "curl": 0.8}},
	"cradle": {"head": Vector3(24, 0, 0), "arm_l": {"from": "chest", "to": Vector3(0.01, -0.055, 0.155), "elbow": Vector3(1, -0.8, 0), "hand": Vector3(-1, 0.05, 0.1), "palm": Vector3(0, 0.9, -0.4), "curl": 0.3},
		"arm_r": {"from": "chest", "to": Vector3(-0.055, -0.075, 0.150), "elbow": Vector3(-1, -0.8, 0), "hand": Vector3(1, 0.1, 0.15), "palm": Vector3(0, 0.9, -0.4), "curl": 0.3}},
	"carry": {"spine": Vector3(-3, 0, 0), "arm": {"from": "chest", "to": Vector3(0.095, -0.120, 0.120), "elbow": Vector3(0.8, -1, -0.5), "hand": Vector3(-0.35, -0.1, 1), "palm": Vector3(-0.75, 0.65, 0), "curl": 0.25}},
	# --- Wudu. The legs come from the base pose, seated at the taps or standing at a basin ---
	"w_hands": {"spine": Vector3(16, 0, 0), "head": Vector3(16, 0, 0), "arm_l": {"from": "chest", "to": Vector3(0.055, -0.090, 0.165), "elbow": Vector3(0.9, -0.7, -0.3), "hand": Vector3(-0.75, -0.1, 0.65), "palm": Vector3(-0.2, 0.9, 0.1), "curl": 0.3},
		"arm_r": {"from": "chest", "to": Vector3(-0.050, -0.070, 0.165), "elbow": Vector3(-0.9, -0.7, -0.3), "hand": Vector3(0.75, -0.1, 0.65), "palm": Vector3(-0.1, -1, 0.1), "curl": 0.35}},
	"w_mouth": {"spine": Vector3(14, 0, 0), "head": Vector3(14, 0, 0), "arm_l": {"from": "chest", "to": Vector3(0.060, -0.100, 0.150), "elbow": Vector3(0.9, -0.7, -0.3), "hand": Vector3(-0.5, 0, 0.8), "palm": Vector3(-0.3, 0.9, 0)},
		"arm_r": {"from": "head", "to": Vector3(-0.062, -0.025, 0.105), "elbow": Vector3(-0.8, -1, 0.1), "hand": Vector3(0.85, 0.42, -0.10), "palm": Vector3(0, 0.55, -0.85), "curl": 0.35}},
	"w_nose": {"spine": Vector3(14, 0, 0), "head": Vector3(12, 0, 0), "arm_l": {"from": "chest", "to": Vector3(0.060, -0.100, 0.150), "elbow": Vector3(0.9, -0.7, -0.3), "hand": Vector3(-0.5, 0, 0.8), "palm": Vector3(-0.3, 0.9, 0)},
		"arm_r": {"from": "head", "to": Vector3(-0.058, 0.005, 0.110), "elbow": Vector3(-0.8, -1, 0.1), "hand": Vector3(0.80, 0.52, -0.10), "palm": Vector3(0, 0.45, -0.9), "curl": 0.45}},
	"w_face": {"spine": Vector3(16, 0, 0), "head": Vector3(12, 0, 0), "arm": {"from": "head", "to": Vector3(0.048, -0.035, 0.090), "elbow": Vector3(0.9, -0.9, 0.2), "hand": Vector3(-0.12, 1, 0.02), "palm": Vector3(-0.25, 0, -1), "curl": 0.12}},
	"w_face_low": {"spine": Vector3(16, 0, 0), "head": Vector3(8, 0, 0), "arm": {"from": "head", "to": Vector3(0.060, -0.080, 0.080), "elbow": Vector3(0.9, -0.9, 0.2), "hand": Vector3(-0.22, 1, 0.06), "palm": Vector3(-0.4, 0, -1), "curl": 0.2}},
	"w_right": {"spine": Vector3(12, -6, 0), "head": Vector3(16, -14, 0), "arm_r": {"from": "chest", "to": Vector3(-0.055, -0.030, 0.215), "elbow": Vector3(-0.8, -1, 0), "hand": Vector3(0.1, 0.35, 1), "palm": Vector3(0.7, 0.6, 0), "curl": 0.15},
		"arm_l": {"from": "forearm!", "to": Vector3(0.050, 0.020, 0.075), "elbow": Vector3(0.9, -0.7, 0), "hand": Vector3(-0.95, -0.05, -0.35), "palm": Vector3(-0.2, -1, -0.1), "curl": 0.55}},
	"w_right_up": {"spine": Vector3(12, -6, 0), "head": Vector3(16, -14, 0), "arm_r": {"from": "chest", "to": Vector3(-0.055, -0.030, 0.215), "elbow": Vector3(-0.8, -1, 0), "hand": Vector3(0.1, 0.35, 1), "palm": Vector3(0.7, 0.6, 0), "curl": 0.15},
		"arm_l": {"from": "forearm!", "to": Vector3(0.058, 0.025, 0.025), "elbow": Vector3(0.9, -0.7, 0), "hand": Vector3(-0.95, -0.2, -0.25), "palm": Vector3(-0.3, -1, -0.1), "curl": 0.55}},
	"w_left": {"mirror": "w_right"},
	"w_left_up": {"mirror": "w_right_up"},
	"w_head": {"spine": Vector3(6, 0, 0), "head": Vector3(14, 0, 0), "arm": {"from": "head", "to": Vector3(0.062, 0.095, 0.050), "elbow": Vector3(1, 0.1, 0.3), "hand": Vector3(-0.55, 0.45, -0.55), "palm": Vector3(-0.3, -1, -0.4), "curl": 0.15}},
	"w_head_back": {"spine": Vector3(6, 0, 0), "head": Vector3(10, 0, 0), "arm": {"from": "head", "to": Vector3(0.088, 0.080, -0.040), "elbow": Vector3(1, 0.2, 0.4), "hand": Vector3(-0.75, 0.15, -0.65), "palm": Vector3(-0.6, -0.4, 0.8), "curl": 0.25}},
	"w_ears": {"spine": Vector3(6, 0, 0), "head": Vector3(6, 0, 0), "arm": {"from": "head", "to": Vector3(0.108, -0.030, 0.035), "elbow": Vector3(1, -0.4, 0.3), "hand": Vector3(-0.22, 1, -0.22), "palm": Vector3(-1, -0.2, 0), "curl": 0.6, "index": 0.1}},
	"w_foot_right": {"with": "SEAT", "spine": Vector3(40, -10, 0), "pelvis": Vector3(22, 0, 0), "head": Vector3(2, 0, 0), "leg_r": {"to": Vector3(-0.045, 0.110, 0.235), "knee": Vector3(-0.35, 1, 0.8), "foot": Vector3(0, -0.15, 1)},
		"arm_l": {"from": "foot!", "to": Vector3(0.055, 0.045, 0.040), "elbow": Vector3(1, 0, -0.3), "hand": Vector3(-0.7, -0.6, 0.45), "palm": Vector3(-0.4, -0.9, -0.2), "curl": 0.5},
		"arm_r": {"from": "foot", "to": Vector3(-0.045, 0.085, 0.005), "elbow": Vector3(-1, 0, -0.3), "hand": Vector3(0.45, -0.85, 0.35), "palm": Vector3(0.6, -0.5, -0.2), "curl": 0.4}},
	"w_foot_left": {"mirror": "w_foot_right"},
	"w_dua": {"head": Vector3(-14, 0, 0), "arm": {"from": "chest", "to": Vector3(0.040, 0.035, 0.150), "elbow": Vector3(0.6, -1, -0.2), "hand": Vector3(-0.10, 0.62, 0.75), "palm": Vector3(-0.1, 0.75, -0.65), "curl": 0.16}},
}

static var _ready_poses := {}

## The full pose, with its shared legs filled in.
static func pose(id: String, base := "") -> Dictionary:
	var key := id + "|" + base
	if _ready_poses.has(key):
		return _ready_poses[key]
	var p: Dictionary = TABLE[id].duplicate(true)
	if p.has("mirror"):
		p = mirrored(pose(p["mirror"]))
	if p.has("with"):
		p.merge({"KNEEL": KNEEL, "SEAT": SEAT}[p["with"]])
		if p.has("leg_r") and not p.has("leg_l") and p.has("leg"):
			pass
	if base != "" and not p.has("with"):
		var b := pose(base)
		for k: String in ["hips", "dip", "leg", "leg_l", "leg_r"]:
			if b.has(k) and not p.has(k):
				p[k] = b[k]
	_ready_poses[key] = p
	return p

static func mirrored(p: Dictionary) -> Dictionary:
	var out := {}
	for k: String in p:
		var v: Variant = p[k]
		var to := k
		if k.ends_with("_l"):
			to = k.trim_suffix("_l") + "_r"
		elif k.ends_with("_r"):
			to = k.trim_suffix("_r") + "_l"
		if k in ["pelvis", "spine", "head"]:
			out[k] = (v as Vector3) * Vector3(1, -1, -1)
		elif k in ["hips", "dip"]:
			out[k] = (v as Vector3) * Rig.MIRROR
		elif v is Dictionary and to != k:
			out[to] = {}
			for j: String in v:
				out[to][j] = v[j] * Rig.MIRROR if v[j] is Vector3 else v[j]
		else:
			out[to] = v
	return out

## Moves somebody into a pose. `base` gives the legs for a pose that has none, such as "bench".
static func apply(model: Node3D, id: String, seconds := 0.7, base := "") -> void:
	take(model, pose(id, base), seconds)

static func take(model: Node3D, p: Dictionary, seconds := 0.5) -> void:
	var sk := Look.skeleton_of(model)
	var anim := model.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if anim:
		anim.stop(true)
	var goal := Rig.solve(sk, p)
	var d := Rig.info(sk)
	var from: Array[Quaternion] = []
	var used: Array[int] = []
	var late: Array[float] = []
	for i in sk.get_bone_count():
		from.append(sk.get_bone_pose_rotation(i))
		if not d["face"][i] and not from[i].is_equal_approx(goal["turn"][i]):
			used.append(i)
			late.append(0.24 * Moves._late(sk.get_bone_name(i)))
	var hips: int = d["ix"]["hips"]
	var start := sk.get_bone_pose_position(hips)
	var old: Variant = model.get_meta("pose_tween") if model.has_meta("pose_tween") else null
	if old is Tween and (old as Tween).is_valid():
		(old as Tween).kill()
	var move := func(k: float) -> void:
		# The trunk leads. Arms, hands and head arrive a little later, as they do in life.
		for n in used.size():
			var i := used[n]
			sk.set_bone_pose_rotation(i, from[i].slerp(goal["turn"][i], smoothstep(0.0, 1.0, k * 1.24 - late[n])))
		sk.set_bone_pose_position(hips, start.lerp(goal["hips"], smoothstep(0.0, 1.0, k * 1.24)))
	if seconds <= 0.02 or not model.is_inside_tree():
		move.call(1.0)
		return
	var tween := model.create_tween()
	tween.tween_method(move, 0.0, 1.0, seconds)
	model.set_meta("pose_tween", tween)

## Points one limb along a direction in model space, at once. Used for pedalling.
static func aim(sk: Skeleton3D, bone: String, dir: Vector3) -> void:
	var i := sk.find_bone(bone)
	var rest := sk.get_bone_global_rest(i).basis.orthonormalized()
	var want := Basis(Quaternion(rest.y.normalized(), dir.normalized())) * rest
	var up := sk.get_bone_global_pose(sk.get_bone_parent(i)).basis.orthonormalized()
	sk.set_bone_pose_rotation(i, (up.inverse() * want).get_rotation_quaternion())

static func release(model: Node3D) -> void:
	var old: Variant = model.get_meta("pose_tween") if model.has_meta("pose_tween") else null
	if old is Tween and (old as Tween).is_valid():
		(old as Tween).kill()
	Look.skeleton_of(model).get_node("Alive").flow(0.4)
	Look.skeleton_of(model).reset_bone_poses()
	Look.idle(model)
