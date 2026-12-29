extends RefCounted
## Everything that is sat on astride: bicycle, motorbike, scooter and quad. The way up from the ground beside it and down again, and
## where hips, hands and feet are while somebody rides. For anybody with a model: one Saddle for each rider and machine.
## The body moves as recorded: "saddle_on" and "saddle_off" are somebody who steps sideways over a stool, first one leg, then the
## other (CMU 40_08). What the recording cannot know is led here: how high the saddle is, where the feet stand and the hands hold.

const Wheels := preload("res://scripts/world/wheels.gd")
const Rig := preload("res://scripts/world/rig.gd")
const Look := preload("res://scripts/world/character_look.gd")
const Wheel := preload("res://scripts/world/wheel.gd")
const Strides := preload("res://scripts/world/strides.gd")
const Postures := preload("res://scripts/world/postures.gd")
const Recorded := preload("res://scripts/world/recorded.gd")

## In metres of the model, which looks along +z. seat: the top of the saddle where one sits. grip: the left end of the bar. peg: what
## the ball of the left foot stands on. over: how high the ankle has to be on its way across. back: how much farther behind the hips
## the leg passes than recorded, over the tail, and bow: how far the trunk bends forward for that. from: where the hips are along the
## machine while the leg goes over, astride: where they are when it is over, if that is somewhere else: ahead of a narrow saddle, not in it. tilt: how far it leans towards whoever gets on. board: one steps up on this first.
const AT := {
	"bicycle": {"seat": Vector3(0, 0.612, -0.20), "grip": Vector3(0.195, 0.728, 0.236), "over": 0.72, "back": 0.60, "bow": 0.55, "from": 0.02, "astride": 0.105, "tilt": 0.20, "two": true},
	"motorbike": {"seat": Vector3(0, 0.815, -0.27), "grip": Vector3(0.31, 1.025, 0.365), "peg": Vector3(0.185, 0.315, -0.10), "over": 1.02, "back": 0.95, "bow": 0.50, "from": -0.12, "tilt": 0.16, "two": true},
	"scooter": {"seat": Vector3(0, 0.792, -0.36), "grip": Vector3(0.27, 1.025, 0.325), "peg": Vector3(0.11, 0.328, 0.16), "over": 0.60, "back": -0.04, "bow": 0.0, "from": -0.13, "tilt": 0.10, "two": true},
	"quad": {"seat": Vector3(0, 0.808, -0.27), "grip": Vector3(0.31, 1.025, 0.365), "peg": Vector3(0.29, 0.352, 0.13), "over": 0.98, "back": 0.72, "bow": 0.52, "from": -0.04, "tilt": 0.0, "board": Vector3(0.30, 0.352, 0.02)}}
const HIPS := 0.052  # The hip bone over the saddle, as a share of the height.
const SIT := 0.62  # Seconds from standing astride to sitting.
const STEP := 0.42  # Seconds for the step onto a footboard or down from it.
## How far the trunk of the recorded cyclist was bent, on a road bike, and how far it is on ours with its high bar: pelvis to head.
const BENT := [37.0, 51.0, 64.5, 59.0, 51.0]
const SITS := [16.0, 21.0, 25.0, 13.0, 3.0]
const SEEN := 0.3  # Seconds in which the hand finds the bar before the leg goes.

var model: Node3D
var on: Node3D  # The machine. It leans about its z axis, on the ground.
var kind := ""
var size := 1.0
var wheels: Node  # They know how far the bar is turned.
var side := 1.0  # 1: from the left of the machine, -1: from the right.
var at := {}
var alive: Node
var sk: Skeleton3D
var H := 1.78
var sole := 0.07  # The ankle over the ground.
var ball := 0.021
var feet := {".L": {}, ".R": {}}  # {at: seen from the skeleton, ball: it is meant for the ball of the foot, from, k: see _foot}
var down := 1.0  # How far the near foot is on the ground, for a machine that would fall over.
var crank := 0.0  # The angle of the crank; 0 has the left pedal on top.
var clip := ""
var hold := {".L": 0.0, ".R": 0.0}  # How firmly each hand has the bar. It takes a moment to get there.
var bowed := 0.0  # How far the trunk is bent now.
var leans := Callable()  # Told how far the machine leans; without it the machine is turned here.
var going := Callable()  # Asked at every moment: false, and the way up or down ends at once.

static func has(what: String) -> bool:
	return AT.has(what)

static func can(who: Node3D, what: String) -> bool:
	var anim := who.get_node_or_null("AnimationPlayer") as AnimationPlayer
	return AT.has(what) and anim != null and anim.has_animation("saddle_on") and anim.has_animation("saddle_off") and who.has_meta("alive")

func _init(who: Node3D, machine: Node3D, what: String, scale := 1.0) -> void:
	model = who
	on = machine
	kind = what
	size = scale
	at = AT[what]
	alive = who.get_meta("alive")
	sk = Look.skeleton_of(who)
	H = Look.height(who)
	sole = sk.get_bone_global_rest(sk.find_bone("foot.L")).origin.y
	ball = sk.get_bone_global_rest(sk.find_bone("toes.L")).origin.y

## The machine as it stands, with its lean, and the ground under it, upright.
func machine() -> Transform3D:
	return on.global_transform.orthonormalized()

func ground() -> Transform3D:
	var z := on.global_basis.z
	return Transform3D(Basis(Vector3.UP, atan2(z.x, z.z)), on.global_position)

func _near() -> String:
	return ".L" if side > 0.0 else ".R"

func _far() -> String:
	return ".R" if side > 0.0 else ".L"

func _m(which: String) -> float:
	return 1.0 if which == ".L" else -1.0

func grip(which: String) -> Vector3:
	if wheels == null or not is_instance_valid(wheels):
		wheels = Wheels.of(on)
	return Wheels.turned(kind, wheels.steer if wheels else 0.0) * ((at["grip"] as Vector3) * Vector3(_m(which), 1, 1)) * size  # Where the bar has gone.

## What the ball of a foot stands on: a peg, a board, or the pedal that goes round.
func peg(which: String) -> Vector3:
	if at.has("peg"):
		return (at["peg"] as Vector3) * Vector3(_m(which), 1, 1) * size
	var a := crank + (0.0 if which == ".L" else PI)  # The left pedal is on top when the crank has not turned.
	return Vector3(_m(which) * 0.092, 0.26 + 0.09 * cos(a) + 0.011, -0.06 + 0.09 * sin(a)) * size

func hips() -> Vector3:
	return (at["seat"] as Vector3) * size + Vector3(0, HIPS * H, 0)

## How somebody sits on it, with the feet of the skeleton at the origin of the machine.
func pose() -> Dictionary:
	var lean := 15.0 if kind != "bicycle" else 20.0
	var p := {"hips": hips() / H, "pelvis": Vector3(lean * 0.55, 0, 0), "spine": Vector3(lean, 0, 0), "head": Vector3(-lean * 1.45, 0, 0)}
	for which: String in [".L", ".R"]:
		var m := _m(which)
		var foot := Vector3(m * 0.10, -0.18, 1)
		var ankle := peg(which) + Vector3(0, sole - ball + 0.03, -0.125 * H / 1.78)
		p["leg_l" if m > 0.0 else "leg_r"] = {"to": ankle / H, "knee": Vector3(m * (0.36 if kind == "motorbike" else 0.22), 0.3, 1), "foot": foot}  # Round the tank, not through it.
		p["arm_l" if m > 0.0 else "arm_r"] = {"to": (grip(which) + Vector3(m * -0.005, 0.03, -0.075)) / H, "elbow": Vector3(m * 0.9, -0.75, -0.3), "hand": Vector3(-m * 0.06, -0.12, 1), "palm": Vector3(0, -1, -0.15), "curl": 0.9}
	return p

# --- Feet and hands ----------------------------------------------------------

## Where a foot has to be from now on, in the world. Kept as seen from the skeleton: between two steps of the machine it goes with it.
## `from`, `k`: it is only on its way there, from this place of the ankle, and has come so far.
func _foot(which: String, to: Vector3, on_ball: bool, from: Variant = null, k := 1.0) -> void:
	var into := sk.global_transform.affine_inverse()
	feet[which] = {"at": into * to, "ball": on_ball, "from": into * (from as Vector3) if from != null else null, "k": k}

func _tread(which: String, ankle: Vector3) -> Vector3:
	var f: Dictionary = feet[which]
	if f.is_empty():
		return ankle
	var there := sk.get_global_transform_interpolated()
	var goal: Vector3 = there * (f["at"] as Vector3)
	if f["ball"]:
		var toe: Vector3 = there * sk.get_bone_global_pose(sk.find_bone("toes" + which)).origin
		goal += Vector3(0, ball, 0) - (toe - ankle)
	return goal if f["from"] == null else Strides.swung(there * (f["from"] as Vector3), goal, f["k"])

func _take_feet() -> void:
	alive.feet_on = false
	alive.swings = true
	alive.tread = _tread

## These hands hold the bar, or are on their way to it from where the recording has them; the others let go of it as gently.
func _hands(which: Array) -> void:
	var on_it := machine()
	alive.grip = 1.0
	alive.grips_on = on_it
	alive.grips_by = sk.global_transform
	var held := {}
	for w: String in [".L", ".R"]:
		hold[w] = move_toward(hold[w], 1.0 if w in which else 0.0, 2.4 / Engine.physics_ticks_per_second)
		held[w] = grip(w)
		alive.grip_of[w] = smoothstep(0.0, 1.0, hold[w])
	alive.grips = held

func let_go() -> void:
	feet = {".L": {}, ".R": {}}
	hold = {".L": 0.0, ".R": 0.0}
	if is_instance_valid(alive):
		alive.tread = Callable()
		alive.swings = false
		alive.grip = 0.0
		Wheel.let_go(model)

# --- On and off --------------------------------------------------------------

func _clip(id: String) -> String:
	return id if side > 0.0 else id + "_r"

## Where the model stands, in the space of the ground, while the leg goes over.
func _base() -> Vector3:
	return Vector3(0, 0, float(at["from"]) * size - 0.06 * H / 1.78)

## Where somebody stands before getting on: under the hips of the first picture.
func beside() -> Vector3:
	var h := Wheel.hips_at(model, _clip("saddle_on"), 0.0).origin
	return ground() * ((_base() + h) * Vector3(1, 0, 1))

## The body at a moment of a clip. `bent`: 0 to 1, how much of its bow it takes.
func _show(id: String, s: float, base: Vector3, bent: float) -> void:
	var anim := model.get_node("AnimationPlayer") as AnimationPlayer
	anim.seek(s, true)
	var by := Transform3D(Basis.from_scale(model.scale), base)
	var most: float = float(at["bow"]) * bent
	var h := base + Wheel.hips_at(model, id, s).origin * model.scale
	var bow := _bow(by, h, most)
	bowed = move_toward(bowed, bow, (2.6 if bow > 0.0 else 1.2) / Engine.physics_ticks_per_second)
	by = Transform3D(Basis(Vector3.RIGHT, bowed), h) * Transform3D(Basis.IDENTITY, -h) * by
	model.global_transform = ground() * by

## As far bent as asked, but never so far that a shoulder comes down to the bar: who stoops already bends less, and an arm has no way
## to lie between a shoulder and a grip in the same place.
func _bow(by: Transform3D, about: Vector3, most: float) -> float:
	var least := 0.12 * H
	var room := func(bow: float) -> bool:
		for which: String in [".L", ".R"]:
			var s := by * sk.transform * sk.get_bone_global_pose(sk.find_bone("upper_arm" + which)).origin
			if (about + (s - about).rotated(Vector3.RIGHT, bow)).distance_to(ground().affine_inverse() * (machine() * grip(which))) < least:
				return false
		return true
	if room.call(most):
		return most
	var low := -0.35
	for i in 8:
		var mid := (low + most) * 0.5
		if room.call(mid):
			low = mid
		else:
			most = mid
	return low

## The foot that goes over, in the space of the ground: as recorded, but as high and as far behind as this machine asks for.
func _crossing(id: String, s: float, base: Vector3, open: float) -> Vector3:
	var seen := base + _ankle(id, s, _far())
	seen.y += maxf(0.0, float(at["over"]) * size - 0.69 * H / 1.78 - base.y) * open
	seen.z -= float(at["back"]) * size * open
	return seen

## How far the body has gone ahead when the leg is over, and how it gets from there onto the saddle: up first, and then back.
func _ahead() -> float:
	return (float(at["astride"]) - float(at["from"])) * size if at.has("astride") else 0.0

## A machine that leans is not over its wheels: this is how far to the side the saddle is. Whoever stands astride stands over it.
func _aside(lean: float) -> float:
	return side * sin(lean) * float(at["seat"].y) * size if at.has("two") else 0.0

## The far thigh has to come down beside the saddle, so the body goes a little farther across for that moment and comes back.
func _across(k: float) -> float:
	return side * 0.07 * sin(PI * k) if at.has("two") else 0.0

func _hop(k: float) -> Vector3:
	return Vector3(0, 0.12, 0.19) * sin(PI * k) if at.has("astride") else Vector3(0, 0.03, 0) * sin(PI * k)

func _ankle(id: String, t: float, which: String) -> Vector3:
	return Recorded.bone_at(model, id, t, "foot" + which).origin * model.scale

func _begin(id: String, s: float, base: Vector3, over := 0.24) -> void:
	var before := sk.global_transform
	Postures.stop(model)
	alive.flow(over)
	var anim := model.get_node("AnimationPlayer") as AnimationPlayer
	anim.speed_scale = 1.0
	anim.play(id, 0.0, 0.0)
	bowed = 0.0
	_show(id, s, base, 0.0)
	alive.rebase(before)
	model.reset_physics_interpolation()

## Where the ankles are, in the space of the ground: as they are led, or as the pose has them.
func _feet_now() -> Dictionary:
	var out := {}
	for which: String in [".L", ".R"]:
		var ankle := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("foot" + which)).origin
		out[which] = ground().affine_inverse() * (alive.shown.get(which, ankle) as Vector3)
	return out

func _goes() -> bool:
	return is_instance_valid(on) and is_instance_valid(model) and (not going.is_valid() or going.call())

func _tilt(by: float) -> void:
	on.rotation.z = -side * by
	if leans.is_valid():
		leans.call(-side * by)

## Up from beside it until one sits, the far foot on its peg. False when something came between. `also` is told at every moment
## how far along it is, 0 to 1.
func get_on(also := Callable()) -> bool:
	var id := _clip("saddle_on")
	var long := (model.get_node("AnimationPlayer") as AnimationPlayer).get_animation(id).length
	var tree := model.get_tree()
	var base := _base()
	var step := STEP if at.has("board") else 0.0
	var board: Vector3 = (at.get("board", Vector3.ZERO) as Vector3) * Vector3(side, 1, 1)
	var near := _near()
	var far := _far()
	var was: float = on.rotation.z * -side
	var lean: float = at["tilt"]
	var were := _feet_now()
	var seen := SEEN + 0.10 * absf(angle_difference(model.global_rotation.y, on.global_rotation.y))
	_begin(id, 0.0, base, seen)
	var stood := base + _ankle(id, 0.0, near)
	var begun := base + _ankle(id, 0.0, far)
	_take_feet()
	var total := seen + step + long
	var gone := 0.0
	while gone < total:
		gone = minf(gone + 1.0 / Engine.physics_ticks_per_second, total)
		var s := maxf(0.0, gone - seen - step)
		var up := clampf((gone - seen * 0.5) / step, 0.0, 1.0) if step > 0.0 else 0.0
		var open := smoothstep(0.08, 0.42, s) * (1.0 - smoothstep(0.66, 1.06, s))
		var here := base + Vector3(0, board.y * smoothstep(0.3, 1.0, up), _ahead() * smoothstep(0.62, 1.02, s))
		var over := smoothstep(0.55, 1.0, s)  # Astride they pull it upright between their legs.
		var leans_by := lerpf(lerpf(was, lean, smoothstep(0.0, seen + 0.2, gone)), rest_tilt(), over)
		_tilt(leans_by)
		here.x += _aside(leans_by) * over - _across(smoothstep(0.42, 1.2, s))
		_show(id, s, here, open if step <= 0.0 else smoothstep(0.3, 1.0, up))  # On a footboard one stands bent all the time, or the bar is out of reach.
		var g := ground()
		var foot := stood
		if step > 0.0:
			foot = Strides.swung(stood, board + Vector3(0, sole, -0.05), smoothstep(0.0, 0.8, up))
		var here_yet := smoothstep(0.0, seen * 0.55, gone)  # Two small steps, until the feet are where the recording begins.
		if gone < seen:
			foot = Strides.swung(were[near], foot, here_yet)
		_foot(near, g * foot, false)
		var cross := _crossing(id, s, here, open) if s > 0.02 else begun.lerp(here + _ankle(id, 0.0, far), up * up)
		if gone < seen:
			cross = Strides.swung(were[far], begun, smoothstep(seen * 0.45, seen, gone))
		if step > 0.0:  # It comes down on the other board, not on the ground.
			cross = cross.lerp(peg(far) + Vector3(0, sole - ball, -0.10), smoothstep(0.62, 1.0, s))
		_foot(far, g * cross, false)
		_hands([near] if s < 0.72 else [near, far])
		if also.is_valid():
			also.call(gone / (total + SIT))
		await tree.physics_frame
		if not _goes():
			let_go()
			return false
	# Down into the saddle: the hips are held over the machine from now on, so the skeleton is seen from there.
	var hip := sk.find_bone("hips")
	var hips_now := sk.global_transform * sk.get_bone_pose_position(hip)
	var ends := _feet_now()
	var trunk := sk.global_basis.orthonormalized() * sk.get_bone_pose(hip).basis
	var before := sk.global_basis
	Wheel.stand(model, ground(), Vector3.ZERO)
	alive.turned(sk.global_basis.inverse() * before)
	sk.set_bone_pose_rotation(hip, (sk.global_basis.orthonormalized().inverse() * trunk).get_rotation_quaternion())
	sk.set_bone_pose_position(hip, sk.global_transform.affine_inverse() * hips_now)
	model.reset_physics_interpolation()
	Postures.take(model, pose(), SIT)
	gone = 0.0
	while gone < SIT:
		gone = minf(gone + 1.0 / Engine.physics_ticks_per_second, SIT)
		var k := smoothstep(0.0, 1.0, gone / SIT)
		_tilt(rest_tilt())
		Wheel.stand(model, ground().interpolate_with(machine(), k), _hop(gone / SIT))
		_foot(far, machine() * peg(far), true, ground() * (ends[far] as Vector3), clampf(gone / SIT * 1.15, 0.0, 1.0))
		if at.has("two"):
			_foot(near, (ground() * (ends[near] as Vector3)).lerp(ground() * standing_foot(), k), false)
		else:
			_foot(near, machine() * peg(near), true, ground() * (ends[near] as Vector3), k)
		_hands([near, far])
		if also.is_valid():
			also.call((total + gone) / (total + SIT))
		await tree.physics_frame
		if not _goes():
			let_go()
			return false
	down = 1.0 if at.has("two") else 0.0
	return true

## How far a standing machine leans on the foot of its rider.
func rest_tilt() -> float:
	return float({"bicycle": 0.16, "motorbike": 0.06, "scooter": 0.05}.get(kind, 0.0))

## Where the ankle of the foot is that holds a standing machine, seen from the ground. On the toes when the saddle is high.
func standing_foot() -> Vector3:
	var leg := sk.get_bone_global_rest(sk.find_bone("thigh.L")).origin.y - sole
	var spare := maxf(0.0, hips().y - 0.03 - leg * 0.985 - sole)
	var x := 0.36  # Wide enough for the thigh to pass beside the saddle.
	var up := sole + minf(spare, 0.10)
	# As far ahead as the leg is long, so that it is nearly straight and the knee does not fall outward.
	var ahead := sqrt(maxf(0.0, pow(leg * 0.97, 2) - pow(hips().y - 0.03 - up, 2) - 0.06))
	return Vector3(side * x, up, hips().z + clampf(ahead, 0.06, 0.36))

## Off it again, the other way round: the far leg comes back over, and its foot is on the ground before the near one carries nothing
## any more. Ends standing beside the machine. False when something came between.
func get_off(also := Callable()) -> bool:
	var id := _clip("saddle_off")
	var long := (model.get_node("AnimationPlayer") as AnimationPlayer).get_animation(id).length
	var tree := model.get_tree()
	var base := _base()
	var step := STEP if at.has("board") else 0.0
	var board: Vector3 = (at.get("board", Vector3.ZERO) as Vector3) * Vector3(side, 1, 1)
	var near := _near()
	var far := _far()
	var was: float = on.rotation.z * -side
	var lean: float = at["tilt"]
	var lift := board.y
	var from := _feet_now()
	_begin(id, 0.0, base + Vector3(_aside(was), lift, _ahead()), 0.42)
	_take_feet()
	var stood := base + _ankle(id, 0.0, near)
	var astride := base + _ankle(id, 0.0, far) + Vector3(_aside(was), 0, _ahead())
	var last := base + _ankle(id, long, near)
	var rises := 0.42  # Up from the saddle onto both feet.
	var total := rises + long + step
	var gone := 0.0
	while gone < total:
		gone = minf(gone + 1.0 / Engine.physics_ticks_per_second, total)
		var s := clampf(gone - rises, 0.0, long)
		var stands := clampf(gone / rises, 0.0, 1.0)
		var open := smoothstep(0.06, 0.36, s) * (1.0 - smoothstep(0.60, 0.92, s))
		var here := base + Vector3(0, lift * (1.0 - smoothstep(0.62, 1.0, s)), _ahead() * (1.0 - smoothstep(0.02, 0.36, s)))
		if gone < rises:  # Up from the saddle and ahead of it, before anything goes down.
			here += _hop(gone / rises)
		var over := 1.0 - smoothstep(0.02, 0.40, s)
		here.x += _aside(lerpf(lean, was, over)) * over - _across(smoothstep(-0.18, 0.45, gone - rises))
		_tilt(lerpf(lean, was, over) if gone < total - 0.3 else lerpf(lean, 0.13 if at.has("two") else 0.0, smoothstep(total - 0.3, total, gone)))
		_show(id, s, here, open if step <= 0.0 else stands * (1.0 - smoothstep(0.62, 1.0, s)))
		var g := ground()
		var foot: Vector3
		if step > 0.0:
			var stays := board + Vector3(0, sole, -0.05)
			foot = (from[near] as Vector3).lerp(stays, stands)
			foot = Strides.swung(foot, last, clampf((gone - rises - long + 0.12) / (step + 0.12), 0.0, 1.0))
		else:
			foot = Strides.swung(from[near], stood, stands).lerp(base + _ankle(id, s, near), smoothstep(0.0, 0.3, s))
		_foot(near, g * foot, false)
		var cross: Vector3
		if s <= 0.0:
			cross = Strides.swung(from[far], astride if step <= 0.0 else from[far], stands)
			from["far"] = cross
		else:
			cross = (from["far"] as Vector3).lerp(_crossing(id, s, here, open), smoothstep(0.0, 0.22, s))
		_foot(far, g * cross, false)
		_hands([near, far] if gone < 0.12 else ([near] if s < long - 0.44 else []))
		if also.is_valid():
			also.call(gone / total)
		await tree.physics_frame
		if not _goes():
			let_go()
			return false
	return true

## Where the body stands when it is off, in the world.
func off_at() -> Vector3:
	var id := _clip("saddle_off")
	var a := (model.get_node("AnimationPlayer") as AnimationPlayer).get_animation(id)
	return ground() * ((_base() + Wheel.hips_at(model, id, a.length).origin * model.scale) * Vector3(1, 0, 1))

## Which way the body faces then, in the world.
func off_turn() -> float:
	var id := _clip("saddle_off")
	var a := (model.get_node("AnimationPlayer") as AnimationPlayer).get_animation(id)
	return ground().basis.get_euler().y + Wheel.hips_at(model, id, a.length).basis.get_euler().y

# --- Riding ------------------------------------------------------------------

## The clip of somebody who cycles on this machine: the trunk, the turning of the feet and the way of the knees as recorded, but the
## hips on this saddle, the feet on these pedals and the hands on this bar. Without the recording it is the one worked out in strokes.gd.
func cycling() -> String:
	var d := Rig.info(sk)
	var foot_rest: Dictionary = {}
	for which: String in [".L", ".R"]:
		foot_rest[which] = (d["rest"][d["ix"]["foot" + which]] as Transform3D).basis
	var ahead: float = (d["rest"][d["ix"]["toes.L"]] as Transform3D).origin.z - (d["rest"][d["ix"]["foot.L"]] as Transform3D).origin.z
	var anim := model.get_node("AnimationPlayer") as AnimationPlayer
	var mean := Vector3.ZERO
	if anim.has_animation("pedal"):
		for i in 8:
			mean += Wheel.hips_at(model, "pedal", anim.get_animation("pedal").length * i / 8.0).origin / 8.0
	var still := pose()
	var seconds: float = anim.get_animation("pedal").length
	var was := crank
	var made := Recorded.mixed(model, "cycling", "pedal", func(p: Dictionary, t: float) -> void:
		crank = TAU * t / seconds
		for i in 5:
			p["trunk"][i] = Basis(Vector3.RIGHT, deg_to_rad(SITS[i] - BENT[i])) * (p["trunk"][i] as Basis)
		p["hips"] = still["hips"] + ((p["hips"] as Vector3) - mean / H).limit_length(0.012)
		for which: String in [".L", ".R"]:
			var key := "leg_l" if which == ".L" else "leg_r"
			var leg: Dictionary = p[key]
			# In cleats and low over the bar the toes point farther down than in shoes on a flat pedal.
			var up := Basis(Vector3.RIGHT, deg_to_rad(-9.0))
			for k: String in ["foot", "top", "toes", "toe_top"]:
				leg[k] = up * (leg[k] as Vector3)
			var turned: Basis = Rig.facing(leg["foot"], leg["top"]) * (foot_rest[which] as Basis).inverse()
			leg["to"] = (peg(which) + Vector3(0, ball, 0) - turned * Vector3(0, ball - sole, ahead)) / H
			leg["knee"] = Vector3(_m(which) * 0.10, 0.3, 1)
			var arm := "arm_l" if which == ".L" else "arm_r"
			p[arm] = still[arm]
		, 1)
	crank = was
	return "cycling" if made else "pedal"

## Turns the crank: the clip goes with the angle, not with the time. 0 is the left pedal on top.
func turn_crank(angle: float) -> void:
	crank = angle
	var anim := model.get_node("AnimationPlayer") as AnimationPlayer
	if clip == "":
		clip = cycling()
	if anim.current_animation != clip:
		Postures.stop(model)
		alive.flow(0.25)
		anim.play(clip, 0.0)
	anim.speed_scale = 0.0
	anim.seek(fposmod(angle / TAU, 1.0) * anim.get_animation(clip).length, true)

## Once for every step while somebody rides. The model stands in the machine; hands and feet are where they belong. `slow`: it stands
## or nearly so, and a machine on two wheels is held with one foot.
func ride(delta: float, slow: bool, place := true) -> void:
	if place:
		Wheel.stand(model, machine(), Vector3.ZERO)
	down = move_toward(down, 1.0 if slow and at.has("two") else 0.0, delta * (2.4 if slow else 2.6))
	var k := smoothstep(0.0, 1.0, down)
	_hands([".L", ".R"])
	for which: String in [".L", ".R"]:
		var to := machine() * peg(which)
		if which == _near() and k > 0.0:
			_foot(which, to, true, ground() * standing_foot(), 1.0 - k)
		else:
			_foot(which, to, true)

## Takes the seat without the way there: a machine squeezed in between walls, or one that was just set upright.
func sit() -> void:
	rest()
	Wheel.stand(model, machine(), Vector3.ZERO)
	_take_feet()
	down = 1.0 if at.has("two") else 0.0

## Sits and breathes, hands on the bar.
func rest() -> void:
	Postures.take(model, pose(), 0.0, "", {"back": 0.5, "head": 0.6, "firm": true})
