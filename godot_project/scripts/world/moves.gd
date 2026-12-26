extends RefCounted
## Movements, written as poses over time and turned into animation clips once for each body.
## Walking and running plant the feet: a foot on the ground moves back exactly as fast as the body moves on.

const Rig := preload("res://scripts/world/rig.gd")

# [half step, share of the cycle on the ground, seconds, foot lift]
const GAITS := {"walk": [0.225, 0.60, 1.0, 0.045], "jog": [0.25, 0.36, 0.62, 0.085], "run": [0.29, 0.28, 0.60, 0.13], "carry_walk": [0.205, 0.62, 0.9, 0.04], "sneak": [0.19, 0.60, 1.0, 0.05]}
const LOOPS := ["idle", "blocking", "crouched", "talk", "carry", "guard", "hold", "warm_up"]

static var _libraries := {}

## Metres per second at which the feet of this clip do not slide.
static func natural_speed(height: float, gait: String) -> float:
	var g: Array = GAITS[gait]
	return 2.0 * g[0] * height / (g[1] * g[2])

## The clip for this speed and how fast to play it, as [clip, speed].
static func gait(height: float, speed: float, carrying := false, low := false, now := "") -> Array:
	var id := "walk"
	if low:
		id = "sneak"
	elif carrying:
		id = "carry_walk"
	elif speed > (2.65 if now == "run" else 2.9) * height:
		id = "run"
	elif speed > (1.2 if now in ["jog", "run"] else 1.35) * height:
		id = "jog"
	return [id, clampf(speed / natural_speed(height, id), 0.45, 1.9)]

## Walks on in another gait with the same foot in front.
static func stride(anim: AnimationPlayer, clip: String, speed: float) -> void:
	var now := anim.current_animation
	if now != clip:
		var phase := anim.current_animation_position / anim.current_animation_length if GAITS.has(now) else 0.0
		anim.play(clip, 0.28)
		if phase > 0.0:
			anim.seek(phase * anim.current_animation_length)
	anim.speed_scale = speed

## How much later than the hips a part of the body follows, as a share of the softening time.
static func _late(bone: String) -> float:
	for k: Array in [["fingers", 1.0], ["index", 1.0], ["thumb", 1.0], ["hand", 0.8], ["forearm", 0.5], ["head", 0.6], ["neck", 0.4], ["upper_arm", 0.25], ["chest", 0.2]]:
		if bone.begins_with(k[0]):
			return k[1]
	return 0.0

static func library(model: Node3D, sk: Skeleton3D) -> AnimationLibrary:
	var body: String = sk.get_meta("body")
	if _libraries.has(body):
		return _libraries[body]
	var lib := AnimationLibrary.new()
	var path := str(model.get_path_to(sk))
	var old := body.begins_with("elder")
	for gait: String in GAITS:
		var frames := []
		var length: float = GAITS[gait][2] * (1.12 if old else 1.0)
		var n := 16
		for i in n + 1:
			frames.append([length * i / n, _gait(gait, float(i) / n, old, body == "elder_m")])
		lib.add_animation(gait, _clip(sk, path, frames, true))
	var clips := _clips(old, body.ends_with("_f"))
	for id: String in clips:
		lib.add_animation(id, _clip(sk, path, clips[id], id in LOOPS))
	_libraries[body] = lib
	return lib

static func _clip(sk: Skeleton3D, path: String, frames: Array, loop: bool) -> Animation:
	var a := Animation.new()
	a.length = frames[-1][0]
	a.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var d := Rig.info(sk)
	var tracks := {}
	for i in sk.get_bone_count():
		if d["face"][i] or sk.get_bone_name(i) == "root":
			continue
		var t := a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(t, "%s:%s" % [path, sk.get_bone_name(i)])
		tracks[i] = t
	var at := a.add_track(Animation.TYPE_POSITION_3D)
	a.track_set_path(at, "%s:hips" % path)
	# Between two poses the way is worked out here, easing in and out. Godot's own smoothing overshoots after a long hold.
	if frames.size() <= 12:
		_soft(sk, a, frames, loop, tracks, at)
		return a
	var last: Dictionary = {}
	for n in frames.size():
		var now := Rig.solve(sk, frames[n][1])
		var end: float = frames[n][0]
		var begin: float = frames[n - 1][0] if n > 0 else 0.0
		var steps := 1 if n == 0 or frames.size() > 12 else maxi(1, ceili((end - begin) * 20.0))
		for k in range(1, steps + 1):
			var x := float(k) / steps
			var at_time := lerpf(begin, end, x)
			x = x * x * (3.0 - 2.0 * x) if steps > 1 else x
			for i: int in tracks:
				var q: Quaternion = now["turn"][i]
				a.rotation_track_insert_key(tracks[i], at_time, (last["turn"][i] as Quaternion).slerp(q, x) if n > 0 else q)
			a.position_track_insert_key(at, at_time, (last["hips"] as Vector3).lerp(now["hips"], x) if n > 0 else now["hips"])
		last = now
	return a

## Poses one after another, without the stop and jerk at each of them. Arms and head follow a little later.
static func _soft(sk: Skeleton3D, a: Animation, frames: Array, loop: bool, tracks: Dictionary, at: int) -> void:
	var poses := frames.map(func(f: Array) -> Dictionary: return Rig.solve(sk, f[1]))
	var least := 1.0
	for n in range(1, frames.size()):
		least = minf(least, frames[n][0] - frames[n - 1][0])
	var soft := minf(0.085, least * 0.4)
	var count := ceili(a.length * 24.0)
	var moment := func(t: float) -> Array:
		t = fposmod(t, a.length) if loop else clampf(t, 0.0, a.length)
		var n := 1
		while n < frames.size() - 1 and t > frames[n][0]:
			n += 1
		return [n, smoothstep(0.0, 1.0, inverse_lerp(frames[n - 1][0], frames[n][0], t))]
	var kernel := [[-1.0, 1.0], [-0.5, 2.0], [0.0, 3.0], [0.5, 2.0], [1.0, 1.0]]
	for i: int in tracks:
		var late := _late(sk.get_bone_name(i)) * soft
		var still := true
		for p: Dictionary in poses:
			still = still and (p["turn"][i] as Quaternion).is_equal_approx(poses[0]["turn"][i])
		if still:
			a.rotation_track_insert_key(tracks[i], 0.0, poses[0]["turn"][i])
			continue
		for c in count + 1:
			var t := a.length * c / count
			var sum := Quaternion(0, 0, 0, 0)
			var first: Quaternion
			for k: Array in kernel:
				var m: Array = moment.call(t - late + k[0] * soft)
				var q: Quaternion = (poses[m[0] - 1]["turn"][i] as Quaternion).slerp(poses[m[0]]["turn"][i], m[1])
				if k[0] == -1.0:
					first = q
				sum += q * (k[1] if q.dot(first) >= 0.0 else -k[1])
			# A single action ends exactly where it should.
			var end: Quaternion = sum.normalized()
			if not loop and t > a.length - soft:
				end = end.slerp(poses[-1]["turn"][i], inverse_lerp(a.length - soft, a.length, t))
			a.rotation_track_insert_key(tracks[i], t, end)
	for c in count + 1:
		var t := a.length * c / count
		var sum := Vector3.ZERO
		for k: Array in kernel:
			var m: Array = moment.call(t + k[0] * soft)
			sum += (poses[m[0] - 1]["hips"] as Vector3).lerp(poses[m[0]]["hips"], m[1]) * k[1] / 9.0
		a.position_track_insert_key(at, t, sum)

## One moment of a walk or run. t goes from 0 to 1 over two steps.
static func _gait(id: String, t: float, old: bool, stick: bool) -> Dictionary:
	var g: Array = GAITS[id]
	var half: float = g[0] * (0.82 if old else 1.0)
	var ground: float = g[1]
	var lift: float = g[3]
	var run := id in ["run", "jog"]
	var p := {}
	for left: bool in [true, false]:
		var k := fposmod(t + (0.0 if left else 0.5), 1.0)
		var z: float
		var y := 0.045
		var pitch: float  # Degrees the toes point down.
		if k < ground:
			var s := k / ground
			z = lerpf(half, -half, s)
			pitch = lerpf(-16.0 if not run else -4.0, 0.0, clampf(s * 5.0, 0.0, 1.0)) + smoothstep(0.62, 1.0, s) * (38.0 if not run else 48.0)
			y += smoothstep(0.62, 1.0, s) * (0.034 if not run else 0.045)
		else:
			var s := (k - ground) / (1.0 - ground)
			z = lerpf(-half, half, smoothstep(0.0, 1.0, s))
			y += sin(PI * pow(s, 0.75)) * lift + (1.0 - s) * (0.034 if not run else 0.045)
			pitch = lerpf(38.0 if not run else 60.0, -16.0 if not run else -4.0, smoothstep(0.1, 0.9, s))
		var a := deg_to_rad(pitch + 24.0)
		var m := 1.0 if left else -1.0
		var toe := deg_to_rad(clampf(24.0 + pitch * (0.35 if k < ground else 1.0), 8.0, 80.0) - 16.0)
		p["leg_l" if left else "leg_r"] = {"to": Vector3(m * (0.040 if not run else 0.030), y, z - (0.02 if run else 0.0)), "knee": Vector3(m * 0.08, 0.1, 1), "foot": Vector3(m * 0.06, -sin(a), cos(a)), "top": Vector3(0, cos(a), sin(a)), "toes": Vector3(m * 0.06, -sin(toe), cos(toe)), "toe_top": Vector3(0, 1, 0.2)}
	var swing := cos(TAU * t)  # 1 when the left foot is in front.
	var bob := cos(TAU * 2.0 * t)
	if run:
		p["dip"] = Vector3(0, -0.045 - 0.018 * cos(TAU * 2.0 * t - 1.0), 0.0)
		p["pelvis"] = Vector3(8.0 if id == "jog" else 13.0, swing * -7.0, 0)
		p["spine"] = Vector3(3, swing * 16.0, 0)
		p["head"] = Vector3(-7, swing * -8.0, 0)
		for left: bool in [true, false]:
			var m := 1.0 if left else -1.0
			var s := -swing * m
			p["arm_l" if left else "arm_r"] = {"up": Vector3(m * 0.22, -1, s * (0.75 if id == "run" else 0.5) - 0.18), "fore": Vector3(m * -0.12, 0.10 + s * 0.35, 1), "curl": 0.7, "palm": Vector3(-m, 0, 0)}
	else:
		p["dip"] = Vector3(sin(TAU * t) * 0.008, -0.017 - 0.008 * bob, 0.0)
		p["pelvis"] = Vector3(2.0 + (9.0 if old else 0.0) + (24.0 if id == "sneak" else 0.0), swing * -6.0, sin(TAU * t) * -2.0)
		p["spine"] = Vector3(12.0 if old else 1.0, swing * 9.0, 0)
		p["head"] = Vector3(-14.0 if old else 0.0, swing * -3.0, 0)
		for left: bool in [true, false]:
			var m := 1.0 if left else -1.0
			var s := -swing * m * (0.6 if old else 1.0)
			p["arm_l" if left else "arm_r"] = {"up": Vector3(m * 0.19, -1, s * 0.36 - 0.04), "fore": Vector3(m * 0.02, -1, s * 0.40 + 0.30), "curl": 0.28}
		if id == "sneak":
			p["dip"] += Vector3(0, -0.075, 0)
			p["head"] = Vector3(-20, 0, 0)
		if stick:
			p["arm_l"] = _stick(swing * -0.05)
		if id == "carry_walk":
			p["arm"] = _carry()
			p.erase("arm_l")
			p.erase("arm_r")
	return p

static func _stick(z: float) -> Dictionary:
	return {"to": Vector3(0.165, 0.515, 0.13 + z), "elbow": Vector3(0.5, -0.4, -1), "hand": Vector3(0.05, -0.62, 0.8), "palm": Vector3(-0.9, -0.35, 0), "curl": 0.8}

static func _carry() -> Dictionary:
	return {"from": "chest", "to": Vector3(0.095, -0.120, 0.120), "elbow": Vector3(0.8, -1, -0.5), "hand": Vector3(-0.35, -0.1, 1), "palm": Vector3(-0.75, 0.65, 0), "curl": 0.25}

static func _clips(old: bool, female: bool) -> Dictionary:
	var stoop := {"pelvis": Vector3(6, 0, 0), "spine": Vector3(14, 0, 0), "head": Vector3(-14, 0, 0)} if old else {}
	if old and not female:
		stoop["arm_l"] = _stick(0.0)
	var st := func(more := {}) -> Dictionary:
		var p: Dictionary = stoop.duplicate()
		p.merge(more, true)
		return p
	var H := func(x: float, y: float, z: float) -> Vector3: return Vector3(x, y, z)
	var breathe := func(k: float, more := {}) -> Dictionary:
		var p: Dictionary = st.call({"dip": Vector3(0.004 * sin(k * PI), -0.003 - 0.002 * k, 0)})
		p["spine"] = (p.get("spine", Vector3.ZERO) as Vector3) + Vector3(-1.6 * k, 0, 0)
		p["head"] = (p.get("head", Vector3.ZERO) as Vector3) + Vector3(1.2 * k, 3.0 * sin(k * 2.0), 0)
		p.merge(more, true)
		return p
	var reach := {"spine": Vector3(8, 14, 0), "arm_r": {"to": Vector3(-0.06, 0.66, 0.30), "elbow": Vector3(-0.7, -1, -0.2), "hand": Vector3(0.1, 0, 1), "palm": Vector3(0.6, -0.7, 0), "curl": 0.3}}
	var low := {"dip": Vector3(0, -0.235, -0.03), "pelvis": Vector3(34, 0, 0), "spine": Vector3(24, 10, 0), "head": Vector3(-14, 0, 0),
		"leg_l": {"to": Vector3(0.055, 0.045, 0.09), "knee": Vector3(0.3, 0.2, 1)}, "leg_r": {"to": Vector3(-0.055, 0.075, -0.13), "knee": Vector3(-0.3, 0, 1), "foot": Vector3(0, -0.75, 0.65), "toes": Vector3(0, -0.1, 1)},
		"arm_r": {"to": Vector3(-0.05, 0.06, 0.24), "elbow": Vector3(-1, 0, -0.4), "hand": Vector3(0, -0.8, 0.6), "palm": Vector3(0.4, -0.5, -0.7), "curl": 0.5}, "arm_l": {"from": "shin", "to": Vector3(0.0, 0.05, 0.02), "hand": Vector3(-0.3, -0.5, 1), "palm": Vector3(0, -1, 0)}}
	var hold_low := low.duplicate(true)
	hold_low["arm_r"]["curl"] = 0.9
	var say := func(x: float, y: float, turn: float, m: float) -> Dictionary:
		return {"head": Vector3(-3 + turn * 0.2, turn, 0), "spine": Vector3(1, turn * 0.4, 0), "arm_r" if m < 0.0 else "arm_l": {"from": "chest", "to": Vector3(m * x, y, 0.145), "elbow": Vector3(m * 0.8, -1, -0.3), "hand": Vector3(m * 0.25, 0.25, 1), "palm": Vector3(-m * 0.45, 0.9, 0), "curl": 0.2}}
	var heart := {"head": Vector3(12, 0, 0), "spine": Vector3(5, 0, 0), "arm_r": {"from": "chest", "to": Vector3(-0.055, 0.030, 0.122), "elbow": Vector3(-1, -0.7, 0), "hand": Vector3(1, 0.25, -0.12), "palm": Vector3(0, 0, -1), "curl": 0.1}}
	var wave := func(x: float) -> Dictionary:
		return {"head": Vector3(-3, -6, 0), "arm_r": {"to": Vector3(-0.17 + x * 0.03, 0.955, 0.06), "elbow": Vector3(-1, -0.6, 0), "hand": Vector3(x * 0.4, 1, 0), "palm": Vector3(0, 0, 1), "curl": 0.05}}
	var shake := func(y: float) -> Dictionary:
		return {"spine": Vector3(4, 10, 0), "head": Vector3(0, -6, 0), "arm_r": {"to": Vector3(-0.03, 0.58 + y, 0.265), "elbow": Vector3(-0.6, -1, -0.4), "hand": Vector3(0.12, 0, 1), "palm": Vector3(1, 0, 0), "curl": 0.45}}
	var hug := {"pelvis": Vector3(6, 0, 0), "spine": Vector3(8, 0, 0), "head": Vector3(4, 24, -8), "arm_l": {"from": "chest", "to": Vector3(0.02, 0.0, 0.265), "elbow": Vector3(1, -0.5, 0.3), "hand": Vector3(-0.9, 0.2, 0.1), "palm": Vector3(-0.1, 0, -1), "curl": 0.15},
		"arm_r": {"from": "chest", "to": Vector3(-0.03, 0.07, 0.262), "elbow": Vector3(-1, 0.1, 0.3), "hand": Vector3(0.9, 0.2, 0.1), "palm": Vector3(0.1, 0, -1), "curl": 0.15}}
	var shake_low := {"dip": Vector3(0, -0.02, -0.05), "pelvis": Vector3(30, 0, 0), "spine": Vector3(8, 10, 0), "head": Vector3(-18, -6, 0), "arm_r": {"to": Vector3(-0.03, 0.42, 0.27), "elbow": Vector3(-0.6, -1, -0.4), "hand": Vector3(0.12, 0, 1), "palm": Vector3(1, 0, 0), "curl": 0.45}}
	var hug_low := hug.duplicate(true)
	hug_low.merge({"dip": Vector3(0, -0.24, -0.02), "pelvis": Vector3(16, 0, 0), "leg_l": {"to": Vector3(0.06, 0.045, 0.10), "knee": Vector3(0.3, 0.2, 1)}, "leg_r": {"to": Vector3(-0.055, 0.075, -0.13), "knee": Vector3(-0.3, 0, 1), "foot": Vector3(0, -0.75, 0.65), "toes": Vector3(0, -0.1, 1)}}, true)
	var give := {"pelvis": Vector3(4, 0, 0), "arm": {"from": "chest", "to": Vector3(0.055, -0.045, 0.255), "elbow": Vector3(0.7, -1, -0.3), "hand": Vector3(-0.15, 0.05, 1), "palm": Vector3(-0.35, 1, 0), "curl": 0.15}}
	var comfort := {"spine": Vector3(5, 8, 0), "head": Vector3(8, -6, 6), "arm_r": {"to": Vector3(-0.06, 0.80, 0.26), "elbow": Vector3(-1, -0.6, 0), "hand": Vector3(0.1, -0.1, 1), "palm": Vector3(0, -1, 0), "curl": 0.25}}
	var help := {"dip": Vector3(0, -0.075, -0.04), "pelvis": Vector3(26, 0, 0), "spine": Vector3(10, 10, 0), "head": Vector3(-16, 0, 0), "leg_l": {"to": Vector3(0.05, 0.045, 0.10)}, "leg_r": {"to": Vector3(-0.05, 0.045, -0.08)},
		"arm_r": {"to": Vector3(-0.03, 0.40, 0.29), "elbow": Vector3(-0.7, -1, -0.3), "hand": Vector3(0.1, -0.3, 1), "palm": Vector3(0.7, 0.7, 0), "curl": 0.3}}
	var help2 := help.duplicate(true)
	help2.merge({"dip": Vector3(0, -0.01, -0.03), "pelvis": Vector3(-4, 0, 0)}, true)
	help2["arm_r"]["to"] = Vector3(-0.04, 0.60, 0.19)
	help2["arm_r"]["curl"] = 0.8
	var guard := {"dip": Vector3(0, -0.03, -0.01), "pelvis": Vector3(5, -18, 0), "head": Vector3(-2, 16, 0), "leg_l": {"to": Vector3(0.055, 0.045, 0.09)}, "leg_r": {"to": Vector3(-0.065, 0.045, -0.10)},
		"arm": {"from": "chest", "to": Vector3(0.062, 0.055, 0.165), "elbow": Vector3(0.7, -1, 0), "hand": Vector3(-0.1, 1, 0.25), "palm": Vector3(-0.5, 0, 0.85), "curl": 0.35}}
	var guard2 := guard.duplicate(true)
	guard2["dip"] = Vector3(0, -0.038, -0.006)
	var wind := guard.duplicate(true)
	wind.merge({"spine": Vector3(0, -22, 0), "arm_r": {"from": "chest", "to": Vector3(-0.115, 0.03, 0.02), "elbow": Vector3(-0.7, -0.5, -1), "hand": Vector3(0.1, 0.1, 1), "palm": Vector3(0.9, -0.3, 0), "curl": 1.0}}, true)
	var hit := guard.duplicate(true)
	hit.merge({"dip": Vector3(0, -0.035, 0.05), "spine": Vector3(8, 34, 0), "arm_r": {"from": "chest", "to": Vector3(0.0, 0.07, 0.315), "elbow": Vector3(-0.8, -0.6, 0), "hand": Vector3(0.05, 0, 1), "palm": Vector3(0.2, -1, 0), "curl": 1.0}}, true)
	var shove1 := guard.duplicate(true)
	shove1["arm"] = {"from": "chest", "to": Vector3(0.07, 0.02, 0.095), "elbow": Vector3(0.8, -1, -0.5), "hand": Vector3(0, 1, 0.3), "palm": Vector3(0, -0.2, 1), "curl": 0.1}
	var shove2 := guard.duplicate(true)
	shove2.merge({"dip": Vector3(0, -0.05, 0.06), "pelvis": Vector3(16, 0, 0)}, true)
	shove2["arm"] = {"from": "chest", "to": Vector3(0.065, 0.045, 0.285), "elbow": Vector3(0.8, -1, 0), "hand": Vector3(0, 1, 0.35), "palm": Vector3(0, -0.2, 1), "curl": 0.1}
	var block := guard.duplicate(true)
	block.merge({"dip": Vector3(0, -0.055, -0.04), "spine": Vector3(10, 0, 0), "head": Vector3(14, 0, 0)}, true)
	block["arm"] = {"from": "chest", "to": Vector3(0.025, 0.165, 0.135), "elbow": Vector3(0.6, -1, 0.5), "hand": Vector3(-0.15, 1, 0), "palm": Vector3(-0.3, 0, -1), "curl": 0.8}
	var block2 := block.duplicate(true)
	block2["dip"] = Vector3(0, -0.060, -0.04)
	var dodge := guard.duplicate(true)
	dodge.merge({"dip": Vector3(0.11, -0.10, -0.05), "pelvis": Vector3(12, -10, 16), "spine": Vector3(8, 0, 10), "head": Vector3(-10, 0, -16)}, true)
	var hold := guard.duplicate(true)
	hold.merge({"dip": Vector3(0, -0.05, 0.02), "pelvis": Vector3(12, 0, 0)}, true)
	hold["arm"] = {"from": "chest", "to": Vector3(0.085, 0.0, 0.225), "elbow": Vector3(1, -0.6, 0), "hand": Vector3(-0.35, 0.2, 1), "palm": Vector3(-0.8, -0.3, 0.2), "curl": 0.6}
	var hold2 := hold.duplicate(true)
	hold2["dip"] = Vector3(0.012, -0.058, 0.03)
	var hurt := {"dip": Vector3(0, -0.035, -0.06), "pelvis": Vector3(-12, 12, 0), "spine": Vector3(-8, 16, 0), "head": Vector3(-14, 22, 0), "leg_l": {"to": Vector3(0.05, 0.045, 0.05)}, "leg_r": {"to": Vector3(-0.06, 0.045, -0.15)}, "arm": {"up": Vector3(0.5, -0.8, 0.1), "fore": Vector3(0.3, 0.1, 1), "curl": 0.2}}
	var down := {"hips": Vector3(0, 0.075, -0.16), "pelvis": Vector3(-26, 0, 0), "spine": Vector3(20, 0, 0), "head": Vector3(12, 0, 0), "leg_l": {"to": Vector3(0.07, 0.045, 0.14), "knee": Vector3(0.2, 1, 0.3)}, "leg_r": {"to": Vector3(-0.08, 0.045, 0.23), "knee": Vector3(-0.3, 1, 0.2)},
		"arm": {"to": Vector3(0.15, 0.03, -0.27), "elbow": Vector3(0.6, 0.2, -1), "hand": Vector3(0.3, 0, -1), "palm": Vector3(0, -1, 0), "curl": 0.05}}
	var up_half := low.duplicate(true)
	up_half["arm_r"] = {"from": "shin", "to": Vector3(0.0, 0.05, 0.02), "hand": Vector3(0.3, -0.5, 1), "palm": Vector3(0, -1, 0)}
	var cap1 := {"head": Vector3(10, 0, 0), "arm": {"from": "head", "to": Vector3(0.092, 0.040, 0.030), "elbow": Vector3(1, -0.3, 0.3), "hand": Vector3(-0.15, 1, -0.1), "palm": Vector3(-1, 0, 0), "curl": 0.2}}
	var cap2 := {"head": Vector3(4, 0, 0), "arm": {"from": "head", "to": Vector3(0.082, 0.115, 0.045), "elbow": Vector3(1, -0.1, 0.4), "hand": Vector3(-0.25, 1, -0.1), "palm": Vector3(-1, 0, 0), "curl": 0.35}}
	var cap3 := {"head": Vector3(14, 0, 0), "arm": {"from": "chest", "to": Vector3(0.070, -0.050, 0.170), "elbow": Vector3(1, -0.7, 0), "hand": Vector3(-0.2, 0.3, 1), "palm": Vector3(-1, 0, 0), "curl": 0.45}}
	var tidy := func(x: float) -> Dictionary: return {"pelvis": Vector3(24, 0, 0), "spine": Vector3(14, x * 14.0, 0), "head": Vector3(-6, 0, 0), "dip": Vector3(0, -0.02, -0.05), "arm_r": {"to": Vector3(-0.05 + x * 0.09, 0.46, 0.26), "elbow": Vector3(-1, 0, -0.3), "hand": Vector3(0.2, -0.35, 1), "palm": Vector3(0, -1, -0.2), "curl": 0.1}}
	var calm := func(y: float) -> Dictionary: return {"dip": Vector3(0, -0.01, -0.02), "head": Vector3(2, 0, 0), "arm": {"from": "chest", "to": Vector3(0.075, 0.02 + y, 0.205), "elbow": Vector3(0.8, -1, 0), "hand": Vector3(0.05, 0.75, 0.7), "palm": Vector3(0, -0.6, 0.8), "curl": 0.05}}
	var air := {"dip": Vector3(0, 0.01, 0), "pelvis": Vector3(6, 0, 0), "leg_l": {"to": Vector3(0.05, 0.12, 0.05), "foot": Vector3(0, -0.7, 0.8)}, "leg_r": {"to": Vector3(-0.05, 0.10, -0.08), "foot": Vector3(0, -0.8, 0.6)}, "arm": {"up": Vector3(0.6, -0.8, 0.15), "fore": Vector3(0.35, -0.5, 0.7), "curl": 0.2}}
	var squat := {"dip": Vector3(0, -0.10, -0.03), "pelvis": Vector3(24, 0, 0), "spine": Vector3(8, 0, 0), "arm": {"up": Vector3(0.3, -0.9, -0.25), "fore": Vector3(0.1, -0.6, 0.6)}}
	var stand: Dictionary = st.call()
	var crouched := {"dip": Vector3(0, -0.12, -0.03), "pelvis": Vector3(26, 0, 0), "spine": Vector3(12, 0, 0), "head": Vector3(-26, 0, 0), "leg_l": {"to": Vector3(0.05, 0.045, 0.06)}, "leg_r": {"to": Vector3(-0.05, 0.045, -0.07)}, "arm": {"up": Vector3(0.2, -0.9, 0.25), "fore": Vector3(0.0, -0.5, 0.8), "curl": 0.3}}
	var crouched2 := crouched.duplicate(true)
	crouched2["dip"] = Vector3(0, -0.126, -0.03)
	var kick1 := {"dip": Vector3(0, -0.02, 0), "pelvis": Vector3(4, -14, 0), "leg_r": {"to": Vector3(-0.05, 0.13, -0.17), "foot": Vector3(0, -0.8, 0.6)}, "arm_l": {"up": Vector3(0.6, -0.7, 0.4), "fore": Vector3(0.3, -0.3, 0.8)}, "arm_r": {"up": Vector3(-0.5, -0.8, -0.4), "fore": Vector3(-0.3, -0.7, 0.2)}}
	var kick2 := {"dip": Vector3(0, -0.02, 0.01), "pelvis": Vector3(-10, 14, 0), "leg_r": {"to": Vector3(-0.03, 0.16, 0.25), "foot": Vector3(0.1, -0.35, 1)}, "arm_l": {"up": Vector3(0.6, -0.7, -0.3), "fore": Vector3(0.3, -0.5, 0.5)}, "arm_r": {"up": Vector3(-0.5, -0.8, 0.4), "fore": Vector3(-0.2, -0.3, 0.8)}}
	return {
		"idle": [[0.0, breathe.call(0.0)], [1.6, breathe.call(1.0)], [3.6, breathe.call(0.35)], [5.0, breathe.call(0.0)]],
		"talk": [[0.0, st.call(say.call(0.075, -0.045, 4.0, -1.0))], [0.7, st.call(say.call(0.11, -0.01, -5.0, -1.0))], [1.4, st.call(say.call(0.06, -0.035, 0.0, -1.0))], [2.2, st.call(say.call(0.10, 0.015, 6.0, -1.0))], [3.0, st.call(say.call(0.075, -0.045, 4.0, -1.0))]],
		"carry": [[0.0, {"spine": Vector3(-3, 0, 0), "arm": _carry()}], [1.5, {"spine": Vector3(-5, 0, 0), "dip": Vector3(0, -0.004, 0), "arm": _carry()}], [3.0, {"spine": Vector3(-3, 0, 0), "arm": _carry()}]],
		"interact": [[0.0, stand], [0.28, reach], [0.50, reach], [0.85, stand]],
		"pick_up": [[0.0, stand], [0.35, low], [0.52, hold_low], [0.95, stand]],
		"crouch": [[0.0, stand], [0.35, low], [1.6, low], [2.0, stand]],
		"crouched": [[0.0, crouched], [1.2, crouched2], [2.4, crouched]],
		"jump": [[0.0, squat], [0.14, air], [0.6, air]],
		"land": [[0.0, squat], [0.25, stand]],
		"kick": [[0.0, stand], [0.16, kick1], [0.30, kick2], [0.40, kick2], [0.65, stand]],
		"greet": [[0.0, stand], [0.35, heart], [1.2, heart], [1.6, stand]],
		"wave": [[0.0, stand], [0.3, wave.call(-1.0)], [0.5, wave.call(1.0)], [0.7, wave.call(-1.0)], [0.9, wave.call(1.0)], [1.1, wave.call(0.0)], [1.5, stand]],
		"shake": [[0.0, stand], [0.4, shake.call(0.0)], [0.6, shake.call(0.025)], [0.8, shake.call(-0.015)], [1.0, shake.call(0.02)], [1.2, shake.call(0.0)], [1.6, stand]],
		"shake_low": [[0.0, stand], [0.4, shake_low], [1.2, shake_low], [1.6, stand]],
		"hug_low": [[0.0, stand], [0.5, hug_low], [1.7, hug_low], [2.2, stand]],
		"hug": [[0.0, stand], [0.5, hug], [1.7, hug], [2.2, stand]],
		"give": [[0.0, stand], [0.4, give], [1.0, give], [1.4, stand]],
		"help": [[0.0, stand], [0.4, help], [0.8, help], [1.4, help2], [1.8, stand]],
		"comfort": [[0.0, stand], [0.45, comfort], [1.7, comfort], [2.1, stand]],
		"tidy": [[0.0, stand], [0.3, tidy.call(-1.0)], [0.55, tidy.call(1.0)], [0.8, tidy.call(-1.0)], [1.05, tidy.call(1.0)], [1.4, stand]],
		"calm": [[0.0, stand], [0.3, calm.call(0.02)], [0.7, calm.call(-0.02)], [1.1, calm.call(0.015)], [1.5, calm.call(-0.01)], [1.9, stand]],
		"guard": [[0.0, guard], [0.5, guard2], [1.0, guard]],
		"strike": [[0.0, guard], [0.12, wind], [0.24, hit], [0.32, hit], [0.55, guard]],
		"push": [[0.0, guard], [0.12, shove1], [0.28, shove2], [0.40, shove2], [0.65, guard]],
		"block": [[0.0, guard], [0.10, block], [0.50, block], [0.70, guard]],
		"blocking": [[0.0, block], [0.5, block2], [1.0, block]],
		"dodge": [[0.0, guard], [0.16, dodge], [0.34, dodge], [0.55, guard]],
		"hold": [[0.0, hold], [0.4, hold2], [0.8, hold]],
		"hurt": [[0.0, stand], [0.12, hurt], [0.35, hurt], [0.75, stand]],
		"fall": [[0.0, hurt], [0.40, down], [0.45, down]],
		"rise": [[0.0, down], [0.55, up_half], [1.1, stand]],
		"warm_up": [[0.0, {"arm": {"up": Vector3(1, 0.1, 0), "fore": Vector3(1, 0.2, 0)}}], [0.6, {"spine": Vector3(0, 24, 0), "arm": {"up": Vector3(1, 0.1, 0), "fore": Vector3(1, 0.2, 0)}}], [1.2, {"arm": {"up": Vector3(1, 0.1, 0), "fore": Vector3(1, 0.2, 0)}}], [1.8, {"spine": Vector3(0, -24, 0), "arm": {"up": Vector3(1, 0.1, 0), "fore": Vector3(1, 0.2, 0)}}], [2.4, {"arm": {"up": Vector3(1, 0.1, 0), "fore": Vector3(1, 0.2, 0)}}]],
		"cap_on": [[0.0, stand], [0.35, cap3], [0.75, cap2], [1.0, cap1], [1.35, stand]],
		"cap_off": [[0.0, stand], [0.30, cap1], [0.55, cap2], [0.90, cap3], [1.35, stand]],
	}
