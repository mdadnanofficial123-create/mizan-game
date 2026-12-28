extends RefCounted
## Movements, written as poses over time and turned into animation clips once for each body.
## Walking and running plant the feet: a foot on the ground moves back exactly as fast as the body moves on.

const Rig := preload("res://scripts/world/rig.gd")
const Brawl := preload("res://scripts/world/brawl.gd")
const Strokes := preload("res://scripts/world/strokes.gd")
const Recorded := preload("res://scripts/world/recorded.gd")

## Every gait, as measured on people: metres per second for a person of 1.76 m, seconds for two steps, the share of
## the cycle a foot is on the ground, how wide the joints swing, and how far the arms go.
const GAITS := {
	"stroll": {"speed": 0.85, "time": 1.28, "ground": 0.64, "wide": 0.74, "arms": 0.55},
	"walk": {"speed": 1.40, "time": 1.02, "ground": 0.60, "wide": 1.0, "arms": 1.0},
	"brisk": {"speed": 2.05, "time": 0.84, "ground": 0.55, "wide": 1.12, "arms": 1.35},
	"jog": {"speed": 3.1, "time": 0.72, "ground": 0.35, "wide": 0.86, "arms": 0.8, "run": true},
	"run": {"speed": 5.4, "time": 0.64, "ground": 0.26, "wide": 1.08, "arms": 1.2, "run": true},
	"carry_walk": {"speed": 1.30, "time": 1.04, "ground": 0.62, "wide": 0.94, "arms": 0.0},
	"guard_walk": {"speed": 1.25, "time": 0.84, "ground": 0.66, "wide": 0.55, "arms": 0.2},
	"push_walk": {"speed": 0.44, "time": 2.70, "ground": 0.70, "wide": 0.70, "arms": 0.0},
	"pull_walk": {"speed": 0.41, "time": 1.13, "ground": 0.70, "wide": 0.45, "arms": 0.0},
	"stairs_up": {"speed": 0.62, "time": 1.0, "ground": 0.62, "wide": 0.9, "arms": 0.6},  # One step for each foot, and two of them.
	"stairs_down": {"speed": 0.62, "time": 1.0, "ground": 0.62, "wide": 0.8, "arms": 0.6},
	"stairs_up_two": {"speed": 1.35, "time": 0.9, "ground": 0.62, "wide": 0.9, "arms": 0.6},
	"stairs_down_two": {"speed": 1.35, "time": 0.9, "ground": 0.62, "wide": 0.8, "arms": 0.6},
	"sneak": {"speed": 1.10, "time": 1.10, "ground": 0.63, "wide": 0.85, "arms": 0.4, "low": true},
}
const LADDER := ["stroll", "walk", "brisk", "jog", "run"]
## Joint angles in degrees over one cycle of one leg, from the moment the heel lands: [when, angle].
const WALK_HIP := [[0.0, 28.0], [0.1, 24.0], [0.2, 14.0], [0.3, 4.0], [0.4, -5.0], [0.5, -10.0], [0.6, -5.0], [0.7, 12.0], [0.8, 26.0], [0.9, 31.0]]
const WALK_KNEE := [[0.0, 5.0], [0.1, 16.0], [0.2, 14.0], [0.3, 7.0], [0.4, 5.0], [0.5, 11.0], [0.6, 36.0], [0.7, 60.0], [0.8, 44.0], [0.9, 13.0]]
const WALK_PITCH := [[0.0, -20.0], [0.07, -6.0], [0.12, 0.0], [0.34, 0.0], [0.42, 9.0], [0.5, 28.0], [0.6, 62.0], [0.7, 56.0], [0.8, 16.0], [0.9, -13.0]]
const RUN_HIP := [[0.0, 32.0], [0.1, 26.0], [0.2, 11.0], [0.3, -4.0], [0.38, -9.0], [0.5, 8.0], [0.6, 28.0], [0.7, 45.0], [0.8, 50.0], [0.9, 42.0]]
const RUN_KNEE := [[0.0, 16.0], [0.1, 34.0], [0.16, 38.0], [0.25, 28.0], [0.35, 17.0], [0.45, 42.0], [0.55, 80.0], [0.65, 98.0], [0.75, 86.0], [0.85, 48.0], [0.93, 22.0]]
const RUN_PITCH := [[0.0, -9.0], [0.05, 0.0], [0.18, 0.0], [0.28, 24.0], [0.38, 56.0], [0.5, 74.0], [0.6, 62.0], [0.75, 34.0], [0.9, 2.0]]
const LOOPS := ["idle", "blocking", "crouched", "talk", "talk_open", "talk_count", "listen", "plunge", "drops", "skydive", "canopy", "carry", "guard", "hold", "warm_up"]

static var _libraries := {}

## Metres per second at which the feet of this clip do not slide.
static func natural_speed(height: float, gait: String) -> float:
	return GAITS[gait]["speed"] * height / 1.76

## The clip for this speed and how fast to play it, as [clip, speed].
static func gait(height: float, speed: float, carrying := false, low := false, now := "") -> Array:
	var id := "sneak" if low else "carry_walk"
	if not low and not carrying:
		var best := 99.0
		for g: String in LADDER:
			var off := absf(log(maxf(speed, 0.2) / natural_speed(height, g))) - (0.07 if g == now else 0.0)
			if off < best:
				best = off
				id = g
	return [id, clampf(speed / natural_speed(height, id), 0.4, 1.7)]

## Walks on in another gait with the same foot in front.
static func stride(anim: AnimationPlayer, clip: String, speed: float) -> void:
	var now := anim.current_animation
	if now != clip:
		var phase := anim.current_animation_position / anim.current_animation_length if GAITS.has(now) else 0.0
		anim.play(clip, 0.42 if GAITS.has(now) and GAITS[now].get("run", false) != GAITS[clip].get("run", false) else 0.28)  # The arms have further to go.
		if phase > 0.0:
			anim.seek(phase * anim.current_animation_length)
	anim.speed_scale = speed

## How much later than the hips a part of the body follows, as a share of the softening time.
static func _late(bone: String) -> float:
	for k: Array in [["fingers", 1.0], ["index", 1.0], ["thumb", 1.0], ["hand", 0.8], ["forearm", 0.5], ["head", 0.6], ["neck", 0.4], ["upper_arm", 0.25], ["chest", 0.2]]:
		if bone.begins_with(k[0]):
			return k[1]
	return 0.0

static var _sum := ""

## Every clip for this body. A recorded one stands in place of the one worked out here, clip by clip.
static func library(model: Node3D, sk: Skeleton3D) -> AnimationLibrary:
	var body: String = sk.get_meta("body")
	if not _libraries.has(body):
		_libraries[body] = Recorded.over(_worked_out(model, sk), sk, str(model.get_path_to(sk)))
	return _libraries[body]

static func _worked_out(model: Node3D, sk: Skeleton3D) -> AnimationLibrary:
	var body: String = sk.get_meta("body")
	var file := _file(body)
	if file != "" and FileAccess.file_exists(file):
		var ready := ResourceLoader.load(file, "AnimationLibrary") as AnimationLibrary
		if ready:
			return ready
	var lib := AnimationLibrary.new()
	var path := str(model.get_path_to(sk))
	var old := body.begins_with("elder")
	for gait: String in GAITS:
		lib.add_animation(gait, _clip(sk, path, _stride_frames(sk, gait, old, false), true))
	var clips := _clips(old, body.ends_with("_f"), (Rig.info(sk)["rest"][Rig.info(sk)["ix"]["foot.L"]] as Transform3D).origin.y / float(Rig.info(sk)["H"]))
	for id: String in clips:
		lib.add_animation(id, _clip(sk, path, clips[id], id in LOOPS or id in Brawl.LOOPS))
	var H := float(Rig.info(sk)["H"])
	var hips := (Rig.info(sk)["rest"][Rig.info(sk)["ix"]["hips"]] as Transform3D).origin.y
	for id: String in Strokes.IDS:
		lib.add_animation(id, _clip(sk, path, Strokes.frames(id, H, hips / 0.62), true))
	_keep(lib, body, file)
	return lib

## Working out the clips takes most of a second for each body, so they are kept on the disk after the first time.
## The name holds a sum of everything they are made from, so a change to a movement or a body makes new ones.
static func _file(body: String) -> String:
	if _sum == "":
		for f: String in ["moves", "rig", "brawl", "strokes", "postures"]:
			var md5 := FileAccess.get_md5("res://scripts/world/%s.gd" % f)
			if md5 == "":
				return ""  # An exported game has no such files. Then they are worked out each time.
			_sum += md5
	var model := FileAccess.get_md5("res://assets/ready/people/%s.glb" % body)
	return "" if model == "" else "user://clips/%s_%s.res" % [body, (_sum + model + Engine.get_version_info()["string"]).md5_text().left(12)]

static func _keep(lib: AnimationLibrary, body: String, file: String) -> void:
	if file == "":
		return
	DirAccess.make_dir_recursive_absolute("user://clips")
	for old: String in DirAccess.get_files_at("user://clips"):
		if old.begins_with(body + "_") and not old.ends_with(".part.res") and old != file.get_file():
			DirAccess.remove_absolute("user://clips/" + old)
	# Written under another name first, so that nobody ever reads half a file.
	var part := file.replace(".res", "_%d.part.res" % OS.get_process_id())
	if ResourceSaver.save(lib, part) == OK:
		DirAccess.rename_absolute(part, file)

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
	var d := Rig.info(sk)
	var H: float = d["H"]
	for c in count + 1:
		var t := a.length * c / count
		var turn := []
		turn.resize(sk.get_bone_count())
		var hips := Vector3.ZERO
		for k: Array in kernel:
			var m: Array = moment.call(t + k[0] * soft)
			hips += (poses[m[0] - 1]["hips"] as Vector3).lerp(poses[m[0]]["hips"], m[1]) * k[1] / 9.0
		for i in turn.size():
			if not tracks.has(i):
				turn[i] = (poses[0]["turn"][i] as Quaternion)
				continue
			var late := _late(sk.get_bone_name(i)) * soft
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
			turn[i] = end
		var now: Array = moment.call(t)
		var hand: Array = moment.call(t - 0.4 * soft)
		var goals := Rig.between(poses[now[0] - 1]["ends"], poses[now[0]]["ends"], now[1], now[1], H)
		var hands := Rig.between(poses[hand[0] - 1]["ends"], poses[hand[0]]["ends"], hand[1], hand[1], H)
		goals[2] = hands[2]
		goals[3] = hands[3]
		Rig.limbs(d, turn, hips, goals)
		for i: int in tracks:
			a.rotation_track_insert_key(tracks[i], t, turn[i])
		a.position_track_insert_key(at, t, hips)

## The value of a curve that comes round again, smooth through all its points.
static func _curve(points: Array, k: float) -> float:
	k = fposmod(k, 1.0)
	var n := points.size()
	var i := n - 1
	while i > 0 and k < points[i][0]:
		i -= 1
	var at := func(j: int) -> Array: return [points[posmod(j, n)][0] + floorf(float(j) / n), points[posmod(j, n)][1]]
	var a: Array = at.call(i)
	var b: Array = at.call(i + 1)
	var before: Array = at.call(i - 1)
	var after: Array = at.call(i + 2)
	return cubic_interpolate_in_time(a[1], b[1], before[1], after[1], k - a[0], b[0] - a[0], before[0] - a[0], after[0] - a[0])

## Two steps of a gait. The legs swing as measured legs do. While a foot is down it turns over the heel and then
## over the ball, and that point moves back exactly as fast as the body moves on, so it cannot slide.
static func _stride_frames(sk: Skeleton3D, id: String, old: bool, stick: bool) -> Array:
	var g: Dictionary = GAITS[id]
	var d := Rig.info(sk)
	var H: float = d["H"]
	var ix: Dictionary = d["ix"]
	var rest: Array = d["rest"]
	var run: bool = g.get("run", false)
	var low: bool = g.get("low", false)
	var down: float = g["ground"]
	var wide: float = g["wide"] * (0.85 if old else 1.0)
	var length: float = g["time"]
	var travel := natural_speed(H, id) * length  # Metres in one cycle.
	var hip_at: Vector3 = (rest[ix["thigh.L"]] as Transform3D).origin
	var ankle: Vector3 = (rest[ix["foot.L"]] as Transform3D).origin
	var ball: Vector3 = (rest[ix["toes.L"]] as Transform3D).origin
	var foot_dir: Vector3 = (rest[ix["foot.L"]] as Transform3D).basis.y.normalized()
	var foot_top: Vector3 = (rest[ix["foot.L"]] as Transform3D).basis.z.normalized()
	var l1: float = (d["local"][ix["shin.L"]] as Transform3D).origin.length()
	var l2: float = (d["local"][ix["foot.L"]] as Transform3D).origin.length()
	var hips_to_hip: float = hip_at.y - (rest[ix["hips"]] as Transform3D).origin.y
	var from_ball := Vector2(ankle.z - ball.z, ankle.y - ball.y)
	var from_heel := Vector2(0.032 * H, ankle.y)
	var turn := func(v: Vector2, deg: float) -> Vector2:  # As [forward, up], toes going down.
		var a := deg_to_rad(deg)
		return Vector2(v.x * cos(a) + v.y * sin(a), v.y * cos(a) - v.x * sin(a))
	var n := 32
	var pitches := []
	var free := []   # The ankle from the hip joint, as the joints swing.
	var plant := []  # The ankle over the ground while the foot is down, from where the flat foot stands.
	for i in n + 1:
		# The curves are written for a foot that leaves the ground at `lift`, and stretched to this gait.
		var k := float(i) / n
		var lift := 0.38 if run else 0.6
		var c := k / down * lift if k < down else lift + (k - down) / (1.0 - down) * (1.0 - lift)
		var hip := _curve(RUN_HIP if run else WALK_HIP, c) * wide + (26.0 if low else 0.0)
		var knee := _curve(RUN_KNEE if run else WALK_KNEE, c) * lerpf(1.0, wide, 0.6) + (46.0 if low else 0.0)
		var pitch := _curve(RUN_PITCH if run else WALK_PITCH, c) * (wide if not run else 1.0)
		var th := deg_to_rad(hip)
		var sh := deg_to_rad(hip - knee)
		free.append(Vector2(sin(th) * l1 + sin(sh) * l2, -cos(th) * l1 - cos(sh) * l2))
		pitches.append(pitch)
		# Toes up: it rests on the heel. Toes down: on the ball.
		if pitch < 0.0:
			var heel_z := ankle.z - from_heel.x
			plant.append(Vector2(heel_z - ankle.z, 0.0) + (turn.call(from_heel, pitch) as Vector2))
		else:
			plant.append(Vector2(ball.z - ankle.z, ball.y) + (turn.call(from_ball, pitch) as Vector2))
	# Where the foot comes down: where both legs reach the ground with the hips as high as they can be.
	var reach := (l1 + l2) * 0.990
	var ahead := 0.0
	var best := -1.0
	for m in 41:
		var x := travel * down * (0.30 + 0.01 * m)
		var least := 9.0
		for i in n + 1:
			var k := float(i) / n
			if k <= down:
				var z: float = (plant[i] as Vector2).x - travel * k + x
				least = minf(least, (plant[i] as Vector2).y + sqrt(maxf(0.0, reach * reach - z * z)))
		if least > best:
			best = least
			ahead = x
	ahead += 0.022 * H
	# The height of the hips comes from the leg that carries. In the air the body flies.
	var high := []
	for i in n:
		var sum := 0.0
		var share := 0.0
		for half in 2:
			var j := (i + half * n / 2) % n
			var k := float(j) / n
			if k <= down:
				var w := sin(PI * clampf(k / down, 0.04, 0.96))
				sum += w * ((plant[j] as Vector2).y - (free[j] as Vector2).y)
				share += w
		high.append(sum / share if share > 0.0 else NAN)
	if run:
		var air := (0.5 - down) * length
		var first := int(ceilf(down * n - 0.001))
		for half in 2:
			var a: int = (first - 1 + half * n / 2) % n
			var gap := n / 2 - first + 1
			for m in range(1, gap):
				var s := float(m) / gap
				high[(a + m) % n] = lerpf(high[a], high[(a + gap) % n], s) + 4.905 * air * air * s * (1.0 - s)
	for round in (3 if run else 2):
		var soft := []
		for i in n:
			soft.append((high[(i + n - 1) % n] + high[i] * 2.0 + high[(i + 1) % n]) / 4.0)
		high = soft
	# No planted foot may be out of reach.
	for i in n:
		for half in 2:
			var j := (i + half * n / 2) % n
			var k := float(j) / n
			if k <= down:
				var z: float = (plant[j] as Vector2).x - travel * k + ahead
				high[i] = minf(high[i], (plant[j] as Vector2).y + sqrt(maxf(0.01, reach * reach - z * z)))
	if OS.has_environment("GAIT"):
		print("FACT %s %s hips %.1f to %.1f cm, planted from %.2f to %.2f m" % [sk.get_meta("body"), id, 100 * high.min(), 100 * high.max(), ahead, ahead - travel * down])
	var frames := []
	for i in n + 1:
		var t := float(i) / n
		var p := {}
		var top: float = high[i % n]
		for left: bool in [true, false]:
			var j := (i + (0 if left else n / 2)) % n
			var k := float(j) / n
			var at: Vector2
			if k <= down:
				at = Vector2((plant[j] as Vector2).x - travel * k + ahead, (plant[j] as Vector2).y)
			else:
				# In the air the joints lead, tied to where the foot left and where it lands.
				var s := (k - down) / (1.0 - down)
				var off := down * n
				var e := int(off)
				var hl: float = lerpf(high[(e + (0 if left else n / 2)) % n], high[(e + 1 + (0 if left else n / 2)) % n], off - e)
				var leave := (plant[e] as Vector2).lerp(plant[e + 1], off - e) + Vector2(ahead - travel * down, 0) - ((free[e] as Vector2).lerp(free[e + 1], off - e) + Vector2(0, hl))
				var land := (plant[0] as Vector2) + Vector2(ahead, 0) - ((free[0] as Vector2) + Vector2(0, high[(0 if left else n / 2)]))
				at = (free[j] as Vector2) + Vector2(0, top) + leave.lerp(land, smoothstep(0.0, 1.0, s))
				var clear: float = (plant[j] as Vector2).y + 0.012 * H * sin(PI * s)
				at.y = maxf(at.y, clear)
			var m := 1.0 if left else -1.0
			var pitch: float = pitches[j]
			var tilt := Basis(Vector3.RIGHT, deg_to_rad(pitch))
			var bend := clampf(pitch, -20.0, 60.0) * (0.0 if k <= down and pitch > 0.0 else 0.55)
			var toe_dir: Vector3 = Basis(Vector3.RIGHT, deg_to_rad(bend)) * (rest[ix["toes.L"]] as Transform3D).basis.y.normalized()
			var out := 0.07 if not run else 0.03
			p["leg_l" if left else "leg_r"] = {"to": Vector3(m * (0.032 if not run else 0.022) , at.y / H, at.x / H), "knee": Vector3(m * 0.07, 0.1, 1),
				"foot": tilt * Vector3(m * out, foot_dir.y, foot_dir.z), "top": tilt * Vector3(0, foot_top.y, foot_top.z), "toes": Vector3(m * out, toe_dir.y, toe_dir.z), "toe_top": Vector3(0, 1, 0.2)}
		var swing := cos(TAU * t)  # 1 as the left heel lands in front.
		var late := cos(TAU * (t - 0.04))
		var side := sin(TAU * t)  # 1 while the left foot carries.
		var arms: float = g["arms"]
		p["hips"] = Vector3(side * (0.011 if not run else 0.005), (top - hips_to_hip) / H, 0.0)
		if run:
			var hard := arms
			p["pelvis"] = Vector3(4.0 + 5.0 * hard, swing * -6.0 * hard, side * 3.0)
			p["spine"] = Vector3(3.0, late * 15.0 * hard, side * -2.0)
			p["head"] = Vector3(-7.0, late * -9.0 * hard, 0)
			for left: bool in [true, false]:
				var m := 1.0 if left else -1.0
				var s := -late * m
				p["arm_l" if left else "arm_r"] = {"up": Vector3(m * 0.24, -1, s * 0.62 * hard - 0.22), "fore": Vector3(m * (-0.10 - 0.16 * maxf(s, 0.0)), 0.02 + s * 0.42 * hard, 1), "curl": 0.7, "palm": Vector3(-m, 0, 0)}
		else:
			p["pelvis"] = Vector3(1.5 + (9.0 if old else 0.0) + (22.0 if low else 0.0) + maxf(arms - 1.0, 0.0) * 5.0, swing * -5.5 * wide, side * -3.2)
			p["spine"] = Vector3(12.0 if old else 0.5, late * 8.5 * wide, side * 2.6)
			p["head"] = Vector3((-14.0 if old else 0.0) + (-19.0 if low else 0.0) + 0.8 * cos(TAU * 2.0 * t), late * -3.0 * wide, side * 0.6)
			for left: bool in [true, false]:
				var m := 1.0 if left else -1.0
				var s := -late * m * arms * (0.6 if old else 1.0)
				p["arm_l" if left else "arm_r"] = {"up": Vector3(m * 0.17, -1, s * 0.27 - 0.03), "fore": Vector3(m * (0.02 - 0.07 * maxf(s, 0.0)), -1, s * 0.36 + 0.24 + 0.10 * maxf(s, 0.0)), "curl": 0.30}
			if stick:
				p["arm_l"] = stick_arm(swing * -0.05)
			if id == "guard_walk":
				p["arm"] = _fists()
				p["pelvis"] += Vector3(5, -10, 0)
				p.erase("arm_l")
				p.erase("arm_r")
			if id == "carry_walk":
				p["arm"] = _carry()
				p.erase("arm_l")
				p.erase("arm_r")
		frames.append([length * (1.1 if old else 1.0) * t, p])
	return frames

## The arm that leans on a walking stick. alive.gd lays it over whatever the body does, while there is a stick in the hand.
static func stick_arm(z: float) -> Dictionary:
	return {"to": Vector3(0.165, 0.515, 0.13 + z), "elbow": Vector3(0.5, -0.4, -1), "hand": Vector3(0.05, -0.62, 0.8), "palm": Vector3(-0.9, -0.35, 0), "curl": 0.8}

static func _fists() -> Dictionary:
	return {"from": "chest", "to": Vector3(0.062, 0.055, 0.165), "elbow": Vector3(0.7, -1, 0), "hand": Vector3(-0.1, 1, 0.25), "palm": Vector3(-0.85, 0, -0.5), "curl": 1.0}

static func _carry() -> Dictionary:
	return {"from": "chest", "to": Vector3(0.095, -0.120, 0.120), "elbow": Vector3(0.8, -1, -0.5), "hand": Vector3(-0.35, -0.1, 1), "palm": Vector3(-0.75, 0.65, 0), "curl": 0.25}

static func _clips(old: bool, female: bool, ankle := 0.045) -> Dictionary:
	var stoop := {"pelvis": Vector3(6, 0, 0), "spine": Vector3(14, 0, 0), "head": Vector3(-14, 0, 0)} if old else {}
	if old and not female:
		stoop["arm_l"] = stick_arm(0.0)
	var st := func(more := {}) -> Dictionary:
		var p: Dictionary = stoop.duplicate()
		p.merge(more, true)
		return p
	var H := func(x: float, y: float, z: float) -> Vector3: return Vector3(x, y, z)
	# People do not stand like posts: feet a little apart and turned out, elbows loose, more weight on one leg.
	var easy := {"dip": Vector3(0.010, -0.010, 0), "leg_l": {"to": Vector3(0.042, ankle, 0.012), "knee": Vector3(0.22, 0, 1), "foot": Vector3(0.24, -0.42, 0.9), "toes": Vector3(0.24, -0.05, 1)},
		"leg_r": {"to": Vector3(-0.052, ankle, -0.012), "knee": Vector3(-0.30, 0, 1), "foot": Vector3(-0.34, -0.42, 0.9), "toes": Vector3(-0.34, -0.05, 1)}}
	var rap := func(k: float) -> Dictionary:
		return st.call({"arm_r": {"from": "chest", "to": Vector3(-0.055, 0.045, 0.150 + 0.045 * k), "elbow": Vector3(-0.7, -1, -0.1), "hand": Vector3(0.1, 0.92, 0.25 + 0.35 * k), "palm": Vector3(0.35, -0.2, 0.9 - 0.2 * k), "curl": 0.95}})
	if not stoop.has("arm_l"):
		easy["arm_l"] = {"up": Vector3(0.17, -1, -0.06), "fore": Vector3(0.0, -1, 0.30), "curl": 0.34}
	easy["arm_r"] = {"up": Vector3(-0.17, -1, -0.04), "fore": Vector3(0.0, -1, 0.26), "curl": 0.30}
	var breathe := func(k: float, more := {}) -> Dictionary:
		var p: Dictionary = st.call(easy)
		p["dip"] = Vector3(0.010 - 0.016 * smoothstep(0.0, 1.0, k), -0.010 - 0.002 * k, 0)
		p["pelvis"] = (p.get("pelvis", Vector3.ZERO) as Vector3) + Vector3(0, 1.5 - 3.0 * k, -1.8 + 3.0 * k)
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
	var both := func(x: float, y: float, turn: float) -> Dictionary:
		var d: Dictionary = say.call(x, y, turn, -1.0)
		d["arm_l"] = say.call(x * 0.9, y - 0.01, turn, 1.0)["arm_l"]
		return d
	var hears := func(nod: float, turn: float) -> Dictionary:
		return {"head": Vector3(nod, turn, turn * 0.6), "spine": Vector3(2 + nod * 0.15, turn * 0.3, 0)}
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
		"arm": {"from": "chest", "to": Vector3(0.062, 0.055, 0.165), "elbow": Vector3(0.7, -1, 0), "hand": Vector3(-0.1, 1, 0.25), "palm": Vector3(-0.85, 0, -0.5), "curl": 1.0}}
	var guard2 := guard.duplicate(true)
	guard2["dip"] = Vector3(0, -0.038, -0.006)
	var wind := guard.duplicate(true)
	wind.merge({"spine": Vector3(0, -22, 0), "arm_r": {"from": "chest", "to": Vector3(-0.115, 0.03, 0.02), "elbow": Vector3(-0.7, -0.5, -1), "hand": Vector3(0.1, 0.1, 1), "palm": Vector3(0.9, -0.3, 0), "curl": 1.0}}, true)
	var hit := guard.duplicate(true)
	hit.merge({"dip": Vector3(0, -0.035, 0.05), "spine": Vector3(8, 34, 0), "arm_r": {"from": "chest", "to": Vector3(0.0, 0.07, 0.315), "elbow": Vector3(-0.8, -0.6, 0), "hand": Vector3(0.05, 0, 1), "palm": Vector3(0.2, -1, 0), "curl": 1.0}}, true)
	var jab := guard.duplicate(true)
	jab.merge({"dip": Vector3(0, -0.035, 0.035), "pelvis": Vector3(6, -28, 0), "spine": Vector3(5, -16, 0), "head": Vector3(0, 38, 0), "arm_l": {"from": "chest", "to": Vector3(-0.015, 0.075, 0.325), "elbow": Vector3(0.8, -0.5, 0), "hand": Vector3(-0.05, 0, 1), "palm": Vector3(-0.2, -1, 0), "curl": 1.0}}, true)
	var hook1 := guard.duplicate(true)
	hook1.merge({"dip": Vector3(0.01, -0.05, 0), "spine": Vector3(4, 26, 0), "arm_l": {"from": "chest", "to": Vector3(0.150, 0.030, 0.060), "elbow": Vector3(1, 0, -0.4), "hand": Vector3(-0.5, 0.3, 0.8), "palm": Vector3(-0.7, -0.3, -0.4), "curl": 1.0}}, true)
	var hook2 := guard.duplicate(true)
	hook2.merge({"dip": Vector3(-0.01, -0.04, 0.045), "pelvis": Vector3(6, -34, 0), "spine": Vector3(6, -30, 0), "head": Vector3(0, 50, 0), "arm_l": {"from": "chest", "to": Vector3(-0.030, 0.085, 0.215), "elbow": Vector3(1, 0.15, 0.2), "hand": Vector3(-1, 0.05, 0.25), "palm": Vector3(-0.2, -0.3, -1), "curl": 1.0}}, true)
	var knee := guard.duplicate(true)
	knee.merge({"dip": Vector3(0.015, -0.02, 0), "pelvis": Vector3(-4, -6, 0), "leg_r": {"to": Vector3(-0.05, 0.27, 0.10), "knee": Vector3(-0.1, 0.6, 1), "foot": Vector3(0, -0.4, 0.9)}}, true)
	var kicked := guard.duplicate(true)
	kicked.merge({"dip": Vector3(0.015, -0.025, 0.05), "pelvis": Vector3(-22, 8, 0), "spine": Vector3(12, 0, 0), "leg_r": {"to": Vector3(-0.02, 0.47, 0.44), "knee": Vector3(-0.1, 0.7, 1), "foot": Vector3(0, 0.75, 0.65), "top": Vector3(0, 0.6, -0.8)}}, true)
	var reel := func(side: float) -> Dictionary:
		return {"dip": Vector3(side * -0.02, -0.05, -0.05), "pelvis": Vector3(-6, side * 14.0, 0), "spine": Vector3(4, side * 22.0, side * -8.0), "head": Vector3(-6, side * 34.0, side * -14.0), "leg_l": {"to": Vector3(0.055, 0.045, 0.05)}, "leg_r": {"to": Vector3(-0.065, 0.045, -0.13)}, "arm": {"up": Vector3(0.45, -0.85, 0.2), "fore": Vector3(0.1, 0.1, 1), "curl": 0.5}}
	var doubled := {"dip": Vector3(0, -0.07, -0.08), "pelvis": Vector3(26, 0, 0), "spine": Vector3(26, 0, 0), "head": Vector3(6, 0, 0), "leg_l": {"to": Vector3(0.055, 0.045, 0.05)}, "leg_r": {"to": Vector3(-0.065, 0.045, -0.12)}, "arm": {"from": "chest", "to": Vector3(0.02, -0.17, 0.11), "elbow": Vector3(0.9, -0.6, -0.2), "hand": Vector3(-1, -0.1, 0.2), "palm": Vector3(0, 0, -1), "curl": 0.4}}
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
	var stand: Dictionary = st.call(easy)
	var crouched := {"dip": Vector3(0, -0.12, -0.03), "pelvis": Vector3(26, 0, 0), "spine": Vector3(12, 0, 0), "head": Vector3(-26, 0, 0), "leg_l": {"to": Vector3(0.05, 0.045, 0.06)}, "leg_r": {"to": Vector3(-0.05, 0.045, -0.07)}, "arm": {"up": Vector3(0.2, -0.9, 0.25), "fore": Vector3(0.0, -0.5, 0.8), "curl": 0.3}}
	var crouched2 := crouched.duplicate(true)
	crouched2["dip"] = Vector3(0, -0.126, -0.03)
	var kick1 := {"dip": Vector3(0, -0.02, 0), "pelvis": Vector3(4, -14, 0), "leg_r": {"to": Vector3(-0.05, 0.13, -0.17), "foot": Vector3(0, -0.8, 0.6)}, "arm_l": {"up": Vector3(0.6, -0.7, 0.4), "fore": Vector3(0.3, -0.3, 0.8)}, "arm_r": {"up": Vector3(-0.5, -0.8, -0.4), "fore": Vector3(-0.3, -0.7, 0.2)}}
	var kick2 := {"dip": Vector3(0, -0.02, 0.01), "pelvis": Vector3(-10, 14, 0), "leg_r": {"to": Vector3(-0.03, 0.16, 0.25), "foot": Vector3(0.1, -0.35, 1)}, "arm_l": {"up": Vector3(0.6, -0.7, -0.3), "fore": Vector3(0.3, -0.5, 0.5)}, "arm_r": {"up": Vector3(-0.5, -0.8, 0.4), "fore": Vector3(-0.2, -0.3, 0.8)}}
	# Off the ground.
	var off := {"dip": Vector3(0, 0.035, 0.01), "pelvis": Vector3(4, 0, 0), "spine": Vector3(-6, 0, 0), "head": Vector3(-6, 0, 0), "leg_l": {"thigh": Vector3(0.05, -1, 0.02), "shin": Vector3(0.0, -1, -0.10), "foot": Vector3(0, -0.92, 0.35)}, "leg_r": {"thigh": Vector3(-0.05, -1, -0.02), "shin": Vector3(0.0, -1, -0.12), "foot": Vector3(0, -0.92, 0.35)},
		"arm": {"up": Vector3(0.35, 0.15, 0.9), "fore": Vector3(0.1, 0.7, 0.6), "curl": 0.35}}
	var touch_down := {"dip": Vector3(0, 0.0, 0), "pelvis": Vector3(10, 0, 0), "head": Vector3(8, 0, 0), "leg_l": {"thigh": Vector3(0.08, -1, 0.34), "shin": Vector3(0, -1, -0.10), "foot": Vector3(0, -0.45, 0.9)}, "leg_r": {"thigh": Vector3(-0.08, -1, 0.22), "shin": Vector3(0, -1, -0.16), "foot": Vector3(0, -0.5, 0.85)},
		"arm": {"up": Vector3(0.6, -0.75, 0.10), "fore": Vector3(0.35, -0.35, 0.8), "curl": 0.25}}
	var low_land := squat.duplicate(true)
	low_land.merge({"dip": Vector3(0, -0.23, -0.05), "pelvis": Vector3(44, 0, 0), "spine": Vector3(16, 0, 0), "head": Vector3(-30, 0, 0), "arm": {"to": Vector3(0.13, 0.16, 0.18), "elbow": Vector3(1, 0, -0.4), "hand": Vector3(0, -0.6, 0.8), "palm": Vector3(0, -0.8, -0.6), "curl": 0.1}}, true)
	# A leap out of a run: one knee leads, the other leg pushes, and they change over before the ground.
	var bound1 := {"dip": Vector3(0, 0.02, 0.02), "pelvis": Vector3(10, -10, 0), "spine": Vector3(-2, 14, 0), "head": Vector3(-6, -4, 0), "leg_l": {"thigh": Vector3(0.05, -0.45, 0.9), "shin": Vector3(0, -1, -0.25), "foot": Vector3(0, -0.35, 0.95)}, "leg_r": {"thigh": Vector3(-0.04, -0.9, -0.42), "shin": Vector3(0, -0.85, -0.55), "foot": Vector3(0, -0.95, 0.1)},
		"arm_l": {"up": Vector3(0.3, -0.8, -0.55), "fore": Vector3(0.1, -0.45, 0.9), "curl": 0.6}, "arm_r": {"up": Vector3(-0.25, -0.35, 0.9), "fore": Vector3(0.1, 0.8, 0.6), "curl": 0.6}}
	var bound2 := {"dip": Vector3(0, 0.02, 0.0), "pelvis": Vector3(8, -6, 0), "spine": Vector3(4, 8, 0), "head": Vector3(-6, -2, 0), "leg_l": {"thigh": Vector3(0.05, -0.35, 0.95), "shin": Vector3(0, -0.75, 0.55), "foot": Vector3(0, 0.1, 1)}, "leg_r": {"thigh": Vector3(-0.05, -0.75, -0.62), "shin": Vector3(0, -0.35, -0.95), "foot": Vector3(0, -0.85, -0.5)},
		"arm_l": {"up": Vector3(0.55, -0.7, -0.3), "fore": Vector3(0.3, -0.35, 0.9), "curl": 0.5}, "arm_r": {"up": Vector3(-0.5, -0.45, 0.65), "fore": Vector3(-0.1, 0.25, 1), "curl": 0.5}}
	var bound3 := {"dip": Vector3(0, 0.0, 0.0), "pelvis": Vector3(8, 0, 0), "spine": Vector3(4, 0, 0), "head": Vector3(2, 0, 0), "leg_l": {"thigh": Vector3(0.05, -0.8, 0.6), "shin": Vector3(0, -1, 0.12), "foot": Vector3(0, -0.2, 1)}, "leg_r": {"thigh": Vector3(-0.05, -0.95, 0.1), "shin": Vector3(0, -0.6, -0.8), "foot": Vector3(0, -0.8, 0.0)},
		"arm": {"up": Vector3(0.6, -0.7, 0.15), "fore": Vector3(0.35, -0.3, 0.85), "curl": 0.35}}
	# A long fall: the arms look for balance and the legs for ground.
	var plunge := func(k: float) -> Dictionary: return {"pelvis": Vector3(14 + 5 * k, k * 7.0, 0), "spine": Vector3(6, -k * 9.0, 0), "head": Vector3(14, 0, 0), "leg_l": {"thigh": Vector3(0.14, -0.85, 0.45 + 0.2 * k), "shin": Vector3(0, -0.9, -0.42)}, "leg_r": {"thigh": Vector3(-0.14, -0.85, 0.45 - 0.2 * k), "shin": Vector3(0, -0.9, -0.42)},
		"arm_l": {"up": Vector3(0.9, 0.15 + 0.35 * k, 0.1 + 0.3 * k), "fore": Vector3(0.7, 0.55, 0.45), "curl": 0.1}, "arm_r": {"up": Vector3(-0.9, 0.15 - 0.35 * k, 0.1 - 0.3 * k), "fore": Vector3(-0.7, 0.55, 0.45), "curl": 0.1}}
	# Belly to the wind (the model itself lies flat): arched back, arms and shins held out.
	var dive := func(k: float) -> Dictionary: return {"pelvis": Vector3(-6 - 2 * k, 0, 0), "spine": Vector3(-14, 0, 0), "head": Vector3(-34, 0, 0), "leg": {"thigh": Vector3(0.30, -1, -0.12), "shin": Vector3(0.12, -0.75, -0.62 - 0.06 * k), "foot": Vector3(0, -0.9, -0.3)}, "arm": {"up": Vector3(0.95, 0.12 + 0.05 * k, -0.12), "fore": Vector3(0.35, 0.95, -0.05 - 0.05 * k), "curl": 0.08}}
	var hang_on := func(k: float) -> Dictionary: return {"pelvis": Vector3(-6, 0, 0), "spine": Vector3(4, 0, 0), "head": Vector3(4, k * 8.0, 0), "leg_l": {"thigh": Vector3(0.10, -0.92, 0.36 + 0.05 * k), "shin": Vector3(0.02, -1, -0.20)}, "leg_r": {"thigh": Vector3(-0.10, -0.94, 0.28 - 0.05 * k), "shin": Vector3(-0.02, -1, -0.26)},
		"arm": {"up": Vector3(0.55, 0.62, 0.32), "fore": Vector3(-0.12, 1, 0.05), "hand": Vector3(-0.1, 1, 0.1), "curl": 0.9}}
	# Over something knee-high, one leg after the other.
	var over1 := {"dip": Vector3(0.025, 0.0, 0.0), "pelvis": Vector3(2, 0, -4), "head": Vector3(14, 0, 0), "leg_l": easy["leg_l"], "leg_r": {"to": Vector3(-0.07, 0.34, 0.17), "knee": Vector3(-0.35, 0.6, 1), "foot": Vector3(-0.1, -0.2, 1)}, "arm": {"up": Vector3(0.45, -0.85, 0.1), "fore": Vector3(0.3, -0.6, 0.6), "curl": 0.3}}
	var over2 := {"dip": Vector3(-0.01, -0.035, 0.03), "pelvis": Vector3(8, 0, 0), "head": Vector3(12, 0, 0), "leg_l": {"to": Vector3(0.05, 0.10, -0.20), "foot": Vector3(0, -0.85, 0.5)}, "leg_r": {"to": Vector3(-0.055, 0.045, 0.16)}, "arm": {"up": Vector3(0.5, -0.85, 0.15), "fore": Vector3(0.3, -0.5, 0.7), "curl": 0.3}}
	var over3 := {"dip": Vector3(-0.025, 0.0, 0.0), "pelvis": Vector3(4, 0, 4), "head": Vector3(8, 0, 0), "leg_r": {"to": Vector3(-0.055, 0.045, 0.02)}, "leg_l": {"to": Vector3(0.08, 0.32, -0.10), "knee": Vector3(0.6, 0.4, 1), "foot": Vector3(0.1, -0.6, 0.8)}, "arm": {"up": Vector3(0.45, -0.85, 0.05), "fore": Vector3(0.25, -0.6, 0.6), "curl": 0.3}}
	# A hand on the top and the legs through beside it. The body goes over with the top at 0.28 of its height.
	var vault1 := {"dip": Vector3(0, -0.05, 0.01), "pelvis": Vector3(20, 0, 0), "head": Vector3(-6, 0, 0), "leg_l": {"thigh": Vector3(0.05, -0.8, 0.6), "shin": Vector3(0, -1, -0.3)}, "leg_r": {"to": Vector3(-0.05, 0.05, -0.12), "foot": Vector3(0, -0.8, 0.55)}, "arm": {"up": Vector3(0.25, -0.25, 0.95), "fore": Vector3(0, -0.4, 0.95), "hand": Vector3(0, 0.3, 1), "palm": Vector3(0, -1, 0.3), "curl": 0.15}}
	var vault2 := {"pelvis": Vector3(26, -8, 22), "spine": Vector3(6, 0, 10), "head": Vector3(-16, 0, -20), "leg_l": {"thigh": Vector3(0.75, -0.25, 0.65), "shin": Vector3(0.55, -0.7, -0.15)}, "leg_r": {"thigh": Vector3(0.40, -0.65, 0.55), "shin": Vector3(0.45, -0.65, -0.55)},
		"arm_r": {"to": Vector3(-0.13, 0.30, 0.15), "elbow": Vector3(-1, 0, -0.5), "hand": Vector3(-0.2, -0.15, 1), "palm": Vector3(0, -1, 0), "curl": 0.05}, "arm_l": {"up": Vector3(0.75, 0.1, 0.5), "fore": Vector3(0.5, 0.35, 0.7), "curl": 0.2}}
	var vault3 := {"pelvis": Vector3(16, -6, 34), "spine": Vector3(8, 0, 12), "head": Vector3(-14, 0, -30), "leg_l": {"thigh": Vector3(0.80, -0.05, 0.60), "shin": Vector3(0.75, -0.35, 0.35)}, "leg_r": {"thigh": Vector3(0.62, -0.35, 0.62), "shin": Vector3(0.75, -0.45, 0.05)},
		"arm_r": {"to": Vector3(-0.15, 0.29, -0.02), "elbow": Vector3(-1, 0.1, -0.6), "hand": Vector3(-0.3, -0.2, 1), "palm": Vector3(0, -1, 0), "curl": 0.05}, "arm_l": {"up": Vector3(0.9, 0.25, 0.2), "fore": Vector3(0.6, 0.5, 0.4), "curl": 0.2}}
	var vault4 := {"pelvis": Vector3(8, 0, 12), "spine": Vector3(6, 0, 4), "head": Vector3(2, 0, -10), "leg_l": {"thigh": Vector3(0.28, -0.7, 0.68), "shin": Vector3(0.05, -1, 0.10)}, "leg_r": {"thigh": Vector3(0.12, -0.85, 0.50), "shin": Vector3(0.05, -1, -0.15)},
		"arm_r": {"to": Vector3(-0.16, 0.36, -0.20), "elbow": Vector3(-1, 0.2, -0.6), "hand": Vector3(-0.2, -0.6, -0.6), "palm": Vector3(0, -0.7, -0.7), "curl": 0.1}, "arm_l": {"up": Vector3(0.8, -0.3, 0.2), "fore": Vector3(0.4, 0.1, 0.8), "curl": 0.2}}
	# Hands on an edge at `y` of the own height, the feet walk up the wall.
	var hang := func(y: float, k: float) -> Dictionary: return {"dip": Vector3(0, 0, 0.0), "pelvis": Vector3(4 + 8 * k, 0, 0), "spine": Vector3(-4, 0, 0), "head": Vector3(-22, 0, 0), "arm": {"to": Vector3(0.115, y, 0.175), "elbow": Vector3(0.8, -1, 0.25), "hand": Vector3(0, 0.75, 0.65), "palm": Vector3(0, -0.65, 0.75), "curl": 0.55},
		"leg_l": {"to": Vector3(0.055, 0.07 + 0.22 * k, 0.12), "knee": Vector3(0.35, 0.3, 1), "foot": Vector3(0, 0.55, 0.85)}, "leg_r": {"to": Vector3(-0.055, 0.05 + 0.08 * k, 0.02 + 0.08 * k), "knee": Vector3(-0.3, 0.2, 1), "foot": Vector3(0, -0.3 + 0.5 * k, 0.9)}}
	var press := {"pelvis": Vector3(24, 0, 4), "spine": Vector3(16, 0, 0), "head": Vector3(-26, 0, 0), "arm": {"to": Vector3(0.125, 0.60, 0.175), "elbow": Vector3(1, 0.3, -0.7), "hand": Vector3(-0.2, -0.1, 1), "palm": Vector3(0, -1, 0), "curl": 0.1}, "leg_l": {"thigh": Vector3(0.05, -1, 0.10), "shin": Vector3(0, -1, -0.30), "foot": Vector3(0, -0.8, 0.6)},
		"leg_r": {"thigh": Vector3(-0.45, -0.25, 0.85), "shin": Vector3(0, -1, -0.35), "foot": Vector3(-0.1, -0.3, 1)}}
	var on_top := {"dip": Vector3(0, -0.20, 0.02), "pelvis": Vector3(38, 0, 0), "spine": Vector3(20, 0, 0), "head": Vector3(-34, 0, 0), "arm": {"to": Vector3(0.14, 0.09, 0.22), "elbow": Vector3(1, 0.3, -0.6), "hand": Vector3(0, -0.2, 1), "palm": Vector3(0, -1, 0), "curl": 0.1},
		"leg_l": {"to": Vector3(0.06, 0.07, -0.14), "knee": Vector3(0.2, 0, 1), "foot": Vector3(0.1, -0.8, 0.8), "toes": Vector3(0, 0, 1)}, "leg_r": {"to": Vector3(-0.06, 0.045, 0.12), "knee": Vector3(-0.3, 0, 1)}}
	var out := {
		"idle": [[0.0, breathe.call(0.0)], [1.6, breathe.call(1.0)], [3.6, breathe.call(0.35)], [5.0, breathe.call(0.0)]],
		"talk": [[0.0, st.call(say.call(0.075, -0.045, 4.0, -1.0))], [0.7, st.call(say.call(0.11, -0.01, -5.0, -1.0))], [1.4, st.call(say.call(0.06, -0.035, 0.0, -1.0))], [2.2, st.call(say.call(0.10, 0.015, 6.0, -1.0))], [3.0, st.call(say.call(0.075, -0.045, 4.0, -1.0))]],
		"talk_open": [[0.0, st.call(both.call(0.10, -0.06, -4.0))], [0.5, st.call(both.call(0.17, -0.01, 3.0))], [1.1, st.call(both.call(0.13, -0.05, 6.0))], [1.7, st.call(both.call(0.20, 0.02, -2.0))], [2.5, st.call(both.call(0.10, -0.06, -4.0))]],
		"talk_count": [[0.0, st.call(say.call(0.08, -0.05, -4.0, 1.0))], [0.45, st.call(say.call(0.10, -0.02, 2.0, 1.0))], [0.9, st.call(say.call(0.08, -0.06, 5.0, 1.0))], [1.35, st.call(say.call(0.11, -0.02, 0.0, 1.0))], [2.1, st.call(both.call(0.12, -0.03, 3.0))], [2.9, st.call(say.call(0.08, -0.05, -4.0, 1.0))]],
		"listen": [[0.0, st.call(hears.call(0.0, 3.0))], [0.8, st.call(hears.call(0.0, -2.0))], [1.1, st.call(hears.call(9.0, -2.0))], [1.4, st.call(hears.call(1.0, 0.0))], [1.7, st.call(hears.call(8.0, 1.0))], [2.0, st.call(hears.call(0.0, 2.0))], [3.6, st.call(hears.call(0.0, 3.0))]],
		"carry": [[0.0, {"spine": Vector3(-3, 0, 0), "arm": _carry()}], [1.5, {"spine": Vector3(-5, 0, 0), "dip": Vector3(0, -0.004, 0), "arm": _carry()}], [3.0, {"spine": Vector3(-3, 0, 0), "arm": _carry()}]],
		"mantle": [[0.0, stand], [0.16, {"dip": Vector3(0, -0.05, 0), "pelvis": Vector3(12, 0, 0), "head": Vector3(-14, 0, 0), "arm": {"from": "chest", "to": Vector3(0.10, 0.09, 0.20), "elbow": Vector3(0.7, -1, 0), "hand": Vector3(0, 0.25, 1), "palm": Vector3(0, -1, 0.3), "curl": 0.35}}],
			[0.40, {"pelvis": Vector3(24, 0, 4), "spine": Vector3(16, 0, 0), "head": Vector3(-26, 0, 0), "arm": {"from": "chest", "to": Vector3(0.12, -0.13, 0.17), "elbow": Vector3(1, 0.2, -0.6), "hand": Vector3(-0.2, -0.1, 1), "palm": Vector3(0, -1, 0), "curl": 0.1}, "leg_l": {"thigh": Vector3(0.05, -1, 0.12), "shin": Vector3(0, -1, -0.35), "foot": Vector3(0, -0.8, 0.6)}, "leg_r": {"thigh": Vector3(-0.35, -0.35, 0.85), "shin": Vector3(0, -1, -0.4), "foot": Vector3(-0.1, -0.3, 1)}}],
			[0.66, {"dip": Vector3(0, -0.20, 0.02), "pelvis": Vector3(38, 0, 0), "spine": Vector3(20, 0, 0), "head": Vector3(-34, 0, 0), "arm_l": {"to": Vector3(0.14, 0.09, 0.22), "elbow": Vector3(1, 0.3, -0.6), "hand": Vector3(0, -0.2, 1), "palm": Vector3(0, -1, 0), "curl": 0.1}, "arm_r": {"from": "chest", "to": Vector3(-0.15, -0.16, 0.12)}, "leg_l": {"to": Vector3(0.06, 0.07, -0.14), "knee": Vector3(0.2, 0, 1), "foot": Vector3(0.1, -0.8, 0.8), "toes": Vector3(0, 0, 1)}, "leg_r": {"to": Vector3(-0.06, 0.045, 0.12), "knee": Vector3(-0.3, 0, 1)}}], [1.0, stand]],
		"knock": [[0.0, stand], [0.26, rap.call(0.0)], [0.36, rap.call(1.0)], [0.48, rap.call(0.0)], [0.58, rap.call(1.0)], [0.70, rap.call(0.0)], [0.80, rap.call(1.0)], [0.94, rap.call(0.0)], [1.25, stand]],
		"interact": [[0.0, stand], [0.28, reach], [0.50, reach], [0.85, stand]],
		"pick_up": [[0.0, stand], [0.35, low], [0.52, hold_low], [0.95, stand]],
		"crouch": [[0.0, stand], [0.35, low], [1.6, low], [2.0, stand]],
		"crouched": [[0.0, crouched], [1.2, crouched2], [2.4, crouched]],
		"jump": [[0.0, squat], [0.10, off], [0.30, air], [0.62, touch_down]],
		"jump_run": [[0.0, bound1], [0.16, bound2], [0.36, bound3], [0.62, touch_down]],
		"land": [[0.0, squat], [0.25, stand]],
		"land_hard": [[0.0, squat], [0.12, low_land], [0.40, low_land], [0.95, stand]],
		"drops": [[0.0, touch_down], [0.45, bound3], [0.9, touch_down]],
		"plunge": [[0.0, plunge.call(1.0)], [0.35, plunge.call(-1.0)], [0.70, plunge.call(1.0)]],
		"skydive": [[0.0, dive.call(0.0)], [0.6, dive.call(1.0)], [1.2, dive.call(0.0)]],
		"canopy": [[0.0, hang_on.call(0.0)], [1.1, hang_on.call(1.0)], [2.2, hang_on.call(0.0)]],
		"step_over": [[0.0, stand], [0.22, over1], [0.42, over2], [0.60, over3], [0.80, stand]],
		"vault": [[0.0, vault1], [0.16, vault2], [0.34, vault3], [0.50, vault4], [0.66, touch_down]],
		"pull_up": [[0.0, squat], [0.14, off], [0.32, hang.call(1.22, 0.0)], [0.44, hang.call(1.20, 0.3)], [0.62, hang.call(1.02, 1.0)], [0.84, hang.call(0.80, 0.2)], [1.06, press], [1.30, on_top], [1.62, stand]],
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
		"jab": [[0.0, guard], [0.10, jab], [0.15, jab], [0.34, guard]],
		"hook": [[0.0, guard], [0.11, hook1], [0.22, hook2], [0.29, hook2], [0.52, guard]],
		"front_kick": [[0.0, guard], [0.15, knee], [0.27, kicked], [0.35, kicked], [0.48, knee], [0.70, guard]],
		"reel_l": [[0.0, guard], [0.09, reel.call(1.0)], [0.26, reel.call(1.0)], [0.60, guard]],
		"reel_r": [[0.0, guard], [0.09, reel.call(-1.0)], [0.26, reel.call(-1.0)], [0.60, guard]],
		"reel_low": [[0.0, guard], [0.10, doubled], [0.38, doubled], [0.80, guard]],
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
	# Whoever moves only the arms goes on standing at ease.
	for id: String in out:
		for f: Array in out[id]:
			var p: Dictionary = f[1]
			if not p.has("leg_l") and not p.has("leg") and not p.has("hips"):
				p = p.duplicate()
				p["leg_l"] = easy["leg_l"]
				p["leg_r"] = easy["leg_r"]
				if not p.has("dip"):
					p["dip"] = easy["dip"]
				f[1] = p
	out.merge(Brawl.frames(guard, stand))
	return out
