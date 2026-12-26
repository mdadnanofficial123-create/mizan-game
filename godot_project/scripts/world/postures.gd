extends RefCounted
## Poses the shared rig for salah and sitting. Each limb is aimed along a direction in
## model space (+Z is forward, +X is the character's left), so one table suits every age.

const Look := preload("res://scripts/world/character_look.gd")

const TABLE := {
	"stand": {},
	"takbir": {"upper": Vector3(0.55, -0.55, 0.35), "fore": Vector3(0.0, 1.0, 0.12)},
	"qiyam": {"upper": Vector3(0.22, -1.0, 0.16), "fore": Vector3(-0.85, 0.12, 0.52)},
	"ruku": {"torso": 84.0, "head": 80.0, "upper": Vector3(0.0, -0.75, -0.62), "fore": Vector3(-0.02, -0.7, -0.72)},
	"sujud": {"torso": 122.0, "head": 128.0, "hip": "kneel", "thigh": Vector3(0.05, -1, 0.0), "shin": Vector3(0, 0.02, -1), "foot": Vector3(0, -1, -0.15),
		"upper": Vector3(0.7, 0.18, 0.45), "fore": Vector3(-0.1, -0.62, 0.78)},
	"sit": {"hip": "sit", "thigh": Vector3(0.14, -0.06, 1), "shin": Vector3(0, -0.02, -1), "foot": Vector3(0, -0.4, -1),
		"upper": Vector3(0.12, -0.95, 0.3), "fore": Vector3(-0.08, -0.42, 0.9)},
	"bench": {"hip": "bench", "thigh": Vector3(0.1, -0.05, 1), "shin": Vector3(0, -1, 0.05), "foot": Vector3(0, -0.35, 1),
		"upper": Vector3(0.12, -0.95, 0.3), "fore": Vector3(-0.12, -0.3, 0.95)},
	"cycle": {"hip": "saddle", "thigh": Vector3(0.1, -0.5, 0.8), "shin": Vector3(0, -1, -0.1), "foot": Vector3(0, -0.4, 1),
		"upper": Vector3(0.18, -0.75, 0.6), "fore": Vector3(0.0, -0.1, 1), "torso": 14.0, "head": 4.0},
	# Wudu. The base pose (seated or standing) gives the legs. "_r" sets the right arm by itself.
	"w_hands": {"torso": 14.0, "upper": Vector3(0.05, -0.75, 0.6), "fore": Vector3(-0.35, -0.05, 0.95)},
	"w_mouth": {"torso": 14.0, "head": 20.0, "upper": Vector3(0.05, -0.75, 0.6), "fore": Vector3(-0.35, -0.05, 0.95), "upper_r": Vector3(-0.15, -0.55, 0.8), "fore_r": Vector3(0.45, 0.85, -0.1)},
	"w_face": {"torso": 14.0, "head": 24.0, "upper": Vector3(0.3, -0.35, 0.85), "fore": Vector3(-0.6, 0.8, -0.15)},
	"w_right": {"torso": 10.0, "head": 24.0, "upper": Vector3(-0.1, -0.7, 0.7), "fore": Vector3(-0.8, 0.15, 0.55), "upper_r": Vector3(-0.1, -0.6, 0.75), "fore_r": Vector3(0.05, 0.25, 0.97)},
	"w_left": {"torso": 10.0, "head": 24.0, "upper": Vector3(0.1, -0.6, 0.75), "fore": Vector3(-0.05, 0.25, 0.97), "upper_r": Vector3(0.1, -0.7, 0.7), "fore_r": Vector3(0.8, 0.15, 0.55)},
	"w_head": {"head": 8.0, "upper": Vector3(0.75, 0.35, 0.45), "fore": Vector3(-0.7, 0.7, -0.1)},
	"w_foot_right": {"torso": 62.0, "head": 58.0, "upper": Vector3(-0.15, -0.95, 0.3), "fore": Vector3(-0.35, -0.9, 0.15), "upper_r": Vector3(0.0, -0.95, 0.25), "fore_r": Vector3(0.0, -0.95, 0.2)},
	"w_foot_left": {"torso": 62.0, "head": 58.0, "upper": Vector3(0.0, -0.95, 0.25), "fore": Vector3(0.0, -0.95, 0.2), "upper_r": Vector3(0.15, -0.95, 0.3), "fore_r": Vector3(0.35, -0.9, 0.15)},
	"w_dua": {"head": -12.0, "upper": Vector3(0.15, -0.75, 0.6), "fore": Vector3(-0.2, 0.6, 0.75)},
	"salam_right": {"base": "sit", "turn": -62.0},
	"salam_left": {"base": "sit", "turn": 62.0},
	"dua": {"base": "sit", "head": 14.0, "upper": Vector3(0.12, -0.9, 0.4), "fore": Vector3(-0.22, 0.45, 0.85)},
	"cradle": {"head": 24.0, "upper": Vector3(0.18, -0.95, 0.28), "fore": Vector3(-0.72, 0.12, 0.7)},
}

static func apply(model: Node3D, pose_name: String, seconds := 0.7, base := "") -> void:
	var sk := Look.skeleton_of(model)
	var player := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if player:
		player.stop(true)
	var spec: Dictionary = TABLE[pose_name].duplicate()
	if base != "":
		for key: String in TABLE[base]:
			if key in ["hip", "thigh", "shin", "foot"]:
				spec[key] = TABLE[base][key]
	if spec.has("base"):
		spec.merge(TABLE[spec["base"]])
	var pitch: float = spec.get("torso", 0.0)
	var torso := Basis(Vector3.RIGHT, deg_to_rad(pitch))
	var head := Basis(Vector3.UP, deg_to_rad(spec.get("turn", 0.0))) * Basis(Vector3.RIGHT, deg_to_rad(spec.get("head", pitch)))
	var wanted := {}
	for i in sk.get_bone_count():
		var rest := sk.get_bone_global_rest(i).basis.orthonormalized()
		var n := sk.get_bone_name(i)
		var g := rest
		if n in ["spine", "chest"]:
			g = torso * rest
		elif n == "head":
			g = head * rest
		else:
			var key: String = {"upper_arm": "upper", "forearm": "fore", "thigh": "thigh", "shin": "shin", "foot": "foot"}.get(n.get_slice(".", 0), "")
			if key != "" and spec.has(key):
				var dir: Vector3 = spec[key]
				if n.ends_with("R") and spec.has(key + "_r"):
					dir = spec[key + "_r"]
				elif n.ends_with("R"):
					dir.x = -dir.x
				g = Basis(Quaternion(rest.y.normalized(), dir.normalized())) * rest
			elif key in ["upper", "fore"]:
				g = torso * rest
		wanted[i] = g
	var tween := model.create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	for i: int in wanted:
		var parent := sk.get_bone_parent(i)
		var local: Basis = wanted[i] if parent < 0 else (wanted[parent] as Basis).inverse() * (wanted[i] as Basis)
		var from := sk.get_bone_pose_rotation(i)
		var to := local.get_rotation_quaternion()
		tween.tween_method(func(k: float) -> void: sk.set_bone_pose_rotation(i, from.slerp(to, k)), 0.0, 1.0, seconds)
	var hips := sk.find_bone("hips")
	var knee := sk.get_bone_global_rest(sk.find_bone("shin.L")).origin.y
	var rest_pos := sk.get_bone_rest(hips).origin
	var height := sk.get_bone_global_rest(hips).origin.y
	var goal := rest_pos
	match spec.get("hip", ""):
		"kneel": goal.y += (height - knee + 0.05) - height
		"saddle": goal.y += height * 0.08
		"bench": goal.y += knee + 0.06 - height
		"sit": goal.y += 0.17 - height
	var start := sk.get_bone_pose_position(hips)
	tween.tween_method(func(k: float) -> void: sk.set_bone_pose_position(hips, start.lerp(goal, k)), 0.0, 1.0, seconds)

## Points one limb along a direction in model space, at once. Used for pedalling.
static func aim(sk: Skeleton3D, bone: String, dir: Vector3) -> void:
	var i := sk.find_bone(bone)
	var rest := sk.get_bone_global_rest(i).basis.orthonormalized()
	var want := Basis(Quaternion(rest.y.normalized(), dir.normalized())) * rest
	var up := sk.get_bone_global_pose(sk.get_bone_parent(i)).basis.orthonormalized()
	sk.set_bone_pose_rotation(i, (up.inverse() * want).get_rotation_quaternion())

static func release(model: Node3D) -> void:
	Look.skeleton_of(model).reset_bone_poses()
	Look.idle(model)
