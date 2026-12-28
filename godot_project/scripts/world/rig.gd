extends RefCounted
## Works out a pose for any body. A pose says where the hips, hands and feet are and which way things face,
## in model space (+Z forward, +X the person's left, +Y up). Lengths are shares of the body height, so one
## pose fits every age. Arms and legs find their own way to their targets.
##
## Keys of a pose:
##   hips   Vector3, place of the hips. Or dip, a Vector3 added to where they rest.
##   trunk  [pelvis, spine, chest, neck, head] as turns in model space, in place of the next three. Recorded clips use it.
##   pelvis, spine, head   Vector3 in degrees: lean forward, turn left, tilt.  spine and head add to what is below.
##   leg, leg_l, leg_r   {to, knee, foot, top, toes} or {thigh, shin}. front: where the knee of a straight leg faces
##   arm, arm_l, arm_r   {to, from, elbow, hand, palm, curl, index, thumb} or {up, fore}
## `leg` and `arm` are written for the left side and mirrored for the right.

const HEIGHT := {"child_m": 1.30, "child_f": 1.30, "young_adult_m": 1.74, "young_adult_f": 1.64, "adult_m": 1.78, "adult_f": 1.65, "elder_m": 1.70, "elder_f": 1.58}
const FACE := ["jaw", "eye.L", "eye.R", "lid.L", "lid.R", "brow.L", "brow.R"]
const MIRROR := Vector3(-1, 1, 1)

static var _info := {}

static func info(sk: Skeleton3D) -> Dictionary:
	var body: String = sk.get_meta("body")
	if not _info.has(body):
		var d := {"H": HEIGHT[body], "out": 0.13 if body.ends_with("_f") else 0.03, "ix": {}, "parent": [], "local": [], "rest": [], "face": [], "order": []}
		for i in sk.get_bone_count():
			d["ix"][sk.get_bone_name(i)] = i
			d["parent"].append(sk.get_bone_parent(i))
			d["local"].append(sk.get_bone_rest(i))
			d["rest"].append(sk.get_bone_global_rest(i))
			d["face"].append(sk.get_bone_name(i) in FACE)
		_info[body] = d
	return _info[body]

## Returns {"turn": local rotations, "hips": local place of the hips, "at": where each bone starts}.
static func solve(sk: Skeleton3D, pose: Dictionary) -> Dictionary:
	var d := info(sk)
	var H: float = d["H"]
	var ix: Dictionary = d["ix"]
	var rest: Array = d["rest"]
	var parent: Array = d["parent"]
	var g := []
	g.resize(rest.size())
	var root: Transform3D = rest[ix["root"]]
	g[ix["root"]] = root
	# Trunk.
	var hips: Transform3D = rest[ix["hips"]]
	var at: Vector3 = hips.origin + (pose.get("dip", Vector3.ZERO) as Vector3) * H
	if pose.has("hips"):
		at = (pose["hips"] as Vector3) * H
	var lean: Vector3 = pose.get("pelvis", Vector3.ZERO)
	var bend: Vector3 = pose.get("spine", Vector3.ZERO)
	var nod: Vector3 = pose.get("head", Vector3.ZERO)
	var trunk: Array = pose.get("trunk", [])
	if trunk.is_empty():
		var turned := _euler(lean)
		trunk.append(turned)
		for part: Vector3 in [bend * 0.5, bend * 0.5, nod * 0.4, nod * 0.6]:
			turned = turned * _euler(part)
			trunk.append(turned)
	g[ix["hips"]] = Transform3D(trunk[0] * hips.basis, at)
	_hang(d, g, "spine", trunk[1])
	_hang(d, g, "chest", trunk[2])
	_hang(d, g, "neck", trunk[3])
	_hang(d, g, "head", trunk[4])
	for side: String in [".L", ".R"]:
		var left := side == ".L"
		var low := "_l" if left else "_r"
		_leg(d, g, side, _side(pose, "leg", low, left), H)
	# An arm that holds the other arm is worked out after it.
	var arms := [_side(pose, "arm", "_l", true), _side(pose, "arm", "_r", false)]
	if String(arms[0].get("from", "")).ends_with("!") or arms[0].has("along"):
		_arm(d, g, ".R", arms[1], H)
		_arm(d, g, ".L", arms[0], H)
	else:
		_arm(d, g, ".L", arms[0], H)
		_arm(d, g, ".R", arms[1], H)
	var turn := []
	var places := []
	for i in rest.size():
		if g[i] == null:
			g[i] = (g[parent[i]] as Transform3D) * (d["local"][i] as Transform3D)
		var local: Basis = (g[i] as Transform3D).basis if parent[i] < 0 else (g[parent[i]] as Transform3D).basis.inverse() * (g[i] as Transform3D).basis
		turn.append(local.orthonormalized().get_rotation_quaternion())
		places.append((g[i] as Transform3D).origin)
	return {"turn": turn, "hips": root.affine_inverse() * at, "at": places, "ends": ends(d, g), "chest": (g[ix["chest"]] as Transform3D).orthonormalized()}

## Where the feet stand and where the hands are on the chest: what the eye follows between two poses.
static func ends(d: Dictionary, g: Array) -> Array:
	var ix: Dictionary = d["ix"]
	var chest: Transform3D = (g[ix["chest"]] as Transform3D).orthonormalized().affine_inverse()
	return [(g[ix["foot.L"]] as Transform3D).orthonormalized(), (g[ix["foot.R"]] as Transform3D).orthonormalized(),
		chest * (g[ix["hand.L"]] as Transform3D).orthonormalized(), chest * (g[ix["hand.R"]] as Transform3D).orthonormalized()]

## The way of the feet and hands from one pose to another. A foot is lifted to its new place, a hand passes in front of the body.
static func between(a: Array, b: Array, x: float, late: float, H: float) -> Array:
	var out := []
	for n in 4:
		var from: Transform3D = a[n]
		var to: Transform3D = b[n]
		var k := x if n < 2 else late
		var at := from.origin.lerp(to.origin, k)
		var arc := sin(PI * k)
		if n < 2:
			var way := Vector2(to.origin.x - from.origin.x, to.origin.z - from.origin.z).length()
			at.y += arc * minf(way * 0.35, 0.035 * H) if way > 0.012 * H else 0.0
		else:
			at.z += arc * minf(from.origin.distance_to(to.origin) * 0.16, 0.06 * H)
		out.append(Transform3D(Basis(from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), k)), at))
	return out

## Bends arms and legs so that hands and feet are at `goals`. With many = 2 only the legs. The places of the hands are seen from the chest, or from the ground if they are `firm`. `turn` holds the local rotations and is changed.
static func limbs(d: Dictionary, turn: Array, hips: Vector3, goals: Array, many := 4, firm := false) -> void:
	var ix: Dictionary = d["ix"]
	var local: Array = d["local"]
	var g := {}
	var up := (d["rest"][ix["root"]] as Transform3D)
	up = up * Transform3D(Basis(turn[ix["hips"]] as Quaternion), hips)
	g["hips"] = up
	for bone: String in ["spine", "chest"]:
		up = up * Transform3D(Basis(turn[ix[bone]] as Quaternion), (local[ix[bone]] as Transform3D).origin)
	g["chest"] = up
	var chest := up.orthonormalized()
	for n in many:
		var side := ".L" if n % 2 == 0 else ".R"
		var goal: Transform3D = goals[n] if n < 2 or firm else chest * (goals[n] as Transform3D)
		var base: Transform3D = g["hips"]
		var names := ["thigh" + side, "shin" + side, "foot" + side]
		if n >= 2:
			var sh: int = ix["shoulder" + side]
			base = chest * Transform3D(Basis(turn[sh] as Quaternion), (local[sh] as Transform3D).origin)
			names = ["upper_arm" + side, "forearm" + side, "hand" + side]
		var i: int = ix[names[0]]
		var j: int = ix[names[1]]
		var k: int = ix[names[2]]
		var a := base * Transform3D(Basis(turn[i] as Quaternion), (local[i] as Transform3D).origin)
		var b := a * Transform3D(Basis(turn[j] as Quaternion), (local[j] as Transform3D).origin)
		var end := b * (local[k] as Transform3D).origin
		var l1 := (local[j] as Transform3D).origin.length()
		var l2 := (local[k] as Transform3D).origin.length()
		# The joint keeps to the side it bends to.
		var line := (end - a.origin).normalized()
		var pole := b.origin - a.origin
		pole -= line * pole.dot(line)
		if pole.length() < 0.012:
			pole = a.basis.z if n < 2 else -a.basis.z
		var ways := reach(a.origin, goal.origin, l1, l2, pole)
		var first := Basis(Quaternion(a.basis.y.normalized(), ways[0])) * a.basis
		var second := Basis(Quaternion(b.basis.y.normalized(), ways[1])) * b.basis
		turn[i] = (base.basis.inverse() * first).orthonormalized().get_rotation_quaternion()
		turn[j] = (first.inverse() * second).orthonormalized().get_rotation_quaternion()
		turn[k] = (second.inverse() * goal.basis).orthonormalized().get_rotation_quaternion()

static func _euler(v: Vector3) -> Basis:
	return Basis(Vector3.UP, deg_to_rad(v.y)) * Basis(Vector3.RIGHT, deg_to_rad(v.x)) * Basis(Vector3.BACK, deg_to_rad(v.z))

static func _hang(d: Dictionary, g: Array, bone: String, turned: Basis) -> void:
	var i: int = d["ix"][bone]
	var up: Transform3D = g[d["parent"][i]]
	g[i] = Transform3D(turned * (d["rest"][i] as Transform3D).basis, up * (d["local"][i] as Transform3D).origin)

## The limb for one side. A pose for both sides is written for the left.
static func _side(pose: Dictionary, key: String, low: String, left: bool) -> Dictionary:
	var out := {}
	if pose.has(key):
		for k: String in pose[key]:
			var v: Variant = pose[key][k]
			out[k] = v * MIRROR if v is Vector3 and not left else v
	if pose.has(key + low):
		out.merge(pose[key + low], true)
	return out

## Two bones that reach from `a` to `b`, bending towards `pole`. Gives the way each of them points.
static func reach(a: Vector3, b: Vector3, l1: float, l2: float, pole: Vector3) -> Array:
	var d := b - a
	var far := clampf(d.length(), absf(l1 - l2) + 0.002, (l1 + l2) * 0.9995)
	var n := d.normalized()
	var c := clampf((l1 * l1 + far * far - l2 * l2) / (2.0 * l1 * far), -1.0, 1.0)
	var side := pole - n * pole.dot(n)
	side = side.normalized() if side.length() > 0.001 else n.cross(Vector3.RIGHT).normalized()
	var first := n * c + side * sqrt(1.0 - c * c)
	return [first, (a + n * far - (a + first * l1)).normalized()]

static func _swing(rest: Basis, dir: Vector3) -> Basis:
	return Basis(Quaternion(rest.y.normalized(), dir.normalized())) * rest

## A bone that points along `dir` with its Z axis towards `z`.
static func facing(dir: Vector3, z: Vector3) -> Basis:
	var y := dir.normalized()
	var k := z - y * z.dot(y)
	k = k.normalized() if k.length() > 0.001 else y.cross(Vector3.RIGHT).normalized()
	return Basis(y.cross(k), y, k)

static func _leg(d: Dictionary, g: Array, side: String, leg: Dictionary, H: float) -> void:
	var ix: Dictionary = d["ix"]
	var rest: Array = d["rest"]
	var th: int = ix["thigh" + side]
	var sh: int = ix["shin" + side]
	var ft: int = ix["foot" + side]
	var start: Vector3 = (g[ix["hips"]] as Transform3D) * (d["local"][th] as Transform3D).origin
	var l1: float = (d["local"][sh] as Transform3D).origin.length()
	var l2: float = (d["local"][ft] as Transform3D).origin.length()
	var a: Vector3
	var b: Vector3
	var out := Vector3(0.12 if side == ".L" else -0.12, 0, 0)
	if leg.has("thigh"):
		a = (leg["thigh"] as Vector3).normalized()
		b = (leg["shin"] as Vector3).normalized()
	else:
		var to: Vector3 = (leg["to"] as Vector3) * H if leg.has("to") else (rest[ft] as Transform3D).origin
		var dirs := reach(start, to, l1, l2, leg.get("knee", Vector3(0, 0, 1) + out))
		a = dirs[0]
		b = dirs[1]
	# Knees face the way they bend.
	var hinge := a.cross(b)
	var front: Vector3 = hinge.cross(a) * -1.0 if hinge.length() > 0.05 else leg.get("front", Vector3(0, 0, 1) + out)
	if front.dot(leg.get("knee", Vector3(0, 0, 1))) < 0.0 and hinge.length() <= 0.05:
		front = -front
	g[th] = Transform3D(facing(a, front), start)
	var knee := start + a * l1
	# Bent past a right angle, the front of the thigh would point out of the back of the shin.
	g[sh] = Transform3D(facing(b, a - b * a.dot(b) if hinge.length() > 0.05 else front - b * front.dot(b)), knee)
	var ankle := knee + b * l2
	var foot_rest: Basis = (rest[ft] as Transform3D).basis
	var foot: Vector3 = leg.get("foot", foot_rest.y)
	g[ft] = Transform3D(facing(foot, leg.get("top", foot_rest.z)), ankle)
	var toe: int = ix["toes" + side]
	var toes: Vector3 = leg.get("toes", (rest[toe] as Transform3D).basis.y if not leg.has("foot") else foot)
	g[toe] = Transform3D(facing(toes, leg.get("toe_top", leg.get("top", Vector3.UP))), (g[ft] as Transform3D) * (d["local"][toe] as Transform3D).origin)

static func _arm(d: Dictionary, g: Array, side: String, arm: Dictionary, H: float) -> void:
	var ix: Dictionary = d["ix"]
	var rest: Array = d["rest"]
	var left := side == ".L"
	var m := 1.0 if left else -1.0
	var sh: int = ix["shoulder" + side]
	var up: int = ix["upper_arm" + side]
	var fo: int = ix["forearm" + side]
	var ha: int = ix["hand" + side]
	var chest: Transform3D = g[ix["chest"]]
	var trunk: Basis = chest.basis * (rest[ix["chest"]] as Transform3D).basis.inverse()
	var l1: float = (d["local"][fo] as Transform3D).origin.length()
	var l2: float = (d["local"][ha] as Transform3D).origin.length()
	var a: Vector3
	var b: Vector3
	var shoulder: Transform3D = chest * (d["local"][sh] as Transform3D)
	var to := Vector3.ZERO
	if arm.has("to"):
		to = (arm["to"] as Vector3) * H
		if arm.has("along"):  # Between two joints, mostly of the other arm: [from, to, share of the way].
			var spots := []
			for name: String in [arm["along"][0], arm["along"][1]]:
				spots.append((g[ix[name.trim_suffix("!") + ((".R" if left else ".L") if name.ends_with("!") else side)]] as Transform3D).origin)
			to += (spots[0] as Vector3).lerp(spots[1], arm["along"][2])
		elif arm.get("from", "") != "":
			var from: String = arm["from"]
			var other: String = side if not from.ends_with("!") else (".R" if left else ".L")
			from = from.trim_suffix("!")
			var bone: int = ix[from + other] if ix.has(from + other) else ix[from]
			if arm.get("turns", false) is String:  # Told from the face: also the way of the hand goes along with it.
				var by := (g[bone] as Transform3D).basis * (rest[bone] as Transform3D).basis.inverse()
				arm = arm.duplicate()
				arm["hand"] = by * (arm["hand"] as Vector3)
				arm["palm"] = by * (arm["palm"] as Vector3)
				to = to * maxf(1.0, (d["local"][ix["jaw"]] as Transform3D).origin.length() / H / 0.064) + Vector3(m * 0.009 if float(d["out"]) > 0.1 else 0.0, 0, 0) * H
				to = (g[bone] as Transform3D).origin + by * to
			else:
				to = (g[bone] as Transform3D).origin + (trunk * to if arm.get("turns", false) else to)
	for turn in 2:  # The shoulder lifts with a raised arm, then the arm is worked out again.
		var start: Vector3 = shoulder * (d["local"][up] as Transform3D).origin
		if arm.has("to"):
			var dirs := reach(start, to, l1, l2, trunk * (arm.get("elbow", Vector3(m * 0.5, -0.5, -0.8)) as Vector3))
			a = dirs[0]
			b = dirs[1]
		else:
			# Sleeves and long dresses are wide, so the arms hang a little away from the body.
			var out := Vector3(m * float(d["out"]), 0, 0)
			a = trunk * ((arm.get("up", Vector3(m * 0.15, -1, -0.03)) as Vector3 + out).normalized())
			b = trunk * ((arm.get("fore", Vector3(m * 0.05, -1, 0.16)) as Vector3 + out).normalized())
			if arm.get("world", false):
				a = (arm["up"] as Vector3).normalized()
				b = (arm["fore"] as Vector3).normalized()
		if turn == 0:
			var lift := clampf((trunk.inverse() * a).y + 0.25, 0.0, 1.0) * 0.45
			var ahead := clampf((trunk.inverse() * a).z, 0.0, 1.0) * 0.25
			shoulder.basis = trunk * Basis(Vector3.BACK, lift * m) * Basis(Vector3.UP, -ahead * m) * trunk.inverse() * shoulder.basis
	g[sh] = shoulder
	var begin: Vector3 = shoulder * (d["local"][up] as Transform3D).origin
	# A hand with no direction of its own carries on from the forearm, palm towards the body.
	var hand: Vector3 = arm.get("hand", b)
	var palm: Vector3 = arm.get("palm", trunk * Vector3(-m, 0, -0.1))
	var hand_basis := facing(hand, palm)
	var upper := _swing(trunk * (rest[up] as Transform3D).basis, a)
	# The upper arm turns in the shoulder until the elbow folds like a hinge, forward and never sideways.
	var fold := b - a * b.dot(a)
	if fold.length() > 0.17:
		var by := upper.z.normalized().signed_angle_to(fold.normalized(), a)
		var share := smoothstep(0.17, 0.6, fold.length()) * 0.85 * (1.0 - smoothstep(2.3, 3.0, absf(by)))
		upper = Basis(a, by * share) * upper
	g[up] = Transform3D(upper, begin)
	var elbow := begin + a * l1
	var free := _swing(upper, b)
	var twist := facing(b, hand_basis.z if absf(hand_basis.z.dot(b)) < 0.9 else free.z)
	g[fo] = Transform3D(Basis(free.get_rotation_quaternion().slerp(twist.get_rotation_quaternion(), 0.55)), elbow)
	g[ha] = Transform3D(hand_basis, elbow + b * l2)
	var curl: float = arm.get("curl", 0.22)
	var point: float = arm.get("index", curl * 0.85)
	var thumb: float = arm.get("thumb", curl * 0.6)
	for f: Array in [["fingers1", curl * 1.35], ["fingers2", curl * 1.6], ["index1", point * 1.35], ["index2", point * 1.6], ["thumb1", thumb * 0.5], ["thumb2", thumb * 0.9]]:
		var i: int = ix[f[0] + side]
		var base: Transform3D = (g[d["parent"][i]] as Transform3D) * (d["local"][i] as Transform3D)
		g[i] = Transform3D(base.basis * Basis(Vector3.RIGHT, f[1]), base.origin)
