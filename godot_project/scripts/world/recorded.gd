extends RefCounted
## Movements recorded from people, put on our bodies. The files in assets/ready/motion come from tools/motion and know
## nothing of any body: lengths are shares of a leg, turns are measured from standing upright, and a foot is told by
## the place where it would stand flat. Here each body gets its own clip, with its feet held on the ground.
## A recorded clip has the name of the clip it stands in for. Where there is none, or it is switched off, the clip
## worked out in moves.gd stays. "walk.elder_m" or "walk.elder" comes before "walk" for those bodies.

const Rig := preload("res://scripts/world/rig.gd")

const FOLDER := "res://assets/ready/motion"
## Clips whose recording has fingers, baked on each of our bodies in Blender (tools/blender/onto_body.py): <body>.bin. A clip that is
## not in there, or a copy of the game without these files, plays the clip fitted here.
const BAKED := "res://assets/ready/motion/baked"
const SWITCHES := "res://data/motion.json"  # {"on": true, "clips": {"walk": false}}. A clip that is not named is on.
const TRUNK := 5
const ROW := 69
const SIDE := 23  # Numbers for one side of the body, after 23 for hips and trunk.
## Worked out moves of the arms alone. Legs, hips and breath under them are the recorded resting stance ("idle").
const ARMS := ["interact", "give", "greet", "shake", "comfort", "calm", "hug", "knock", "cap_on", "cap_off", "talk_open", "talk_count", "listen"]
const LEAD := 0.22  # Seconds in which the arms come out of the resting stance and go back into it.
const LONGEST := 0.9  # Seconds the game lets somebody take to sit down or get up.

static var _files := {}     # Clip: what is in its file.
static var _switches := {}
static var _ready := false
static var _folder := ""
static var _baked := {}     # Body: {bones, clips, data, sum}, empty without a file.
static var _known := {}     # Body: {lib, made: {id: Animation}, found: {id: Animation}}

## What was recorded, read once.
static func _read() -> void:
	if _ready:
		return
	_ready = true
	# Tests bring clips of their own, or switch everything off with MOTION=off.
	_folder = OS.get_environment("MOTION_DIR") if OS.has_environment("MOTION_DIR") else FOLDER
	var s: Variant = JSON.parse_string(FileAccess.get_file_as_string(SWITCHES)) if FileAccess.file_exists(SWITCHES) else {}
	_switches = s if s is Dictionary else {}
	if OS.get_environment("MOTION") == "off" or not DirAccess.dir_exists_absolute(_folder):
		return
	for f: String in DirAccess.get_files_at(_folder):
		if not f.ends_with(".json"):
			continue
		var text := FileAccess.get_file_as_string(_folder + "/" + f)
		var data: Variant = JSON.parse_string(text)
		if not data is Dictionary or int(data.get("wide", 0)) != ROW or (data["rows"] as Array).size() < ROW * 13:
			push_warning("%s is not a recorded clip and is left out" % f)
			continue
		data["elder"] = f.contains(".elder")
		data["sum"] = text.md5_text()
		data["rows"] = PackedFloat32Array(data["rows"])
		_files[f.trim_suffix(".json")] = data

static func is_on(id: String) -> bool:
	_read()
	return bool(_switches.get("on", true)) and bool((_switches.get("clips", {}) as Dictionary).get(id, true))

## Switches one clip between the recorded and the worked out one, for everybody, while the game runs.
static func switch(id: String, on: bool) -> void:
	_read()
	if not _switches.has("clips"):
		_switches["clips"] = {}
	_switches["clips"][id] = on
	for body: String in _known:
		_place(_known[body], id)

static func _place(k: Dictionary, id: String) -> void:
	var lib: AnimationLibrary = k["lib"]
	var want: Animation = k["found"].get(id) if is_on(id) and k["found"].has(id) else k["made"].get(id)
	if lib.has_animation(id):
		if lib.get_animation(id) == want:
			return
		lib.remove_animation(id)
	if want:
		lib.add_animation(id, want)

## The file with this movement for this body, or "": its own, else that of its age, else that for women, else the one for all.
static func _file_for(id: String, body: String) -> String:
	for key: String in ["%s.%s" % [id, body], "%s.%s" % [id, body.left(-2)], "%s.%s" % [id, body.right(1)], id]:
		if _files.has(key) and not body in _files[key].get("not", []):
			return key
	return ""

## Lays the recorded clips over the worked out ones.
static func over(made: AnimationLibrary, sk: Skeleton3D, path: String) -> AnimationLibrary:
	_read()
	if _files.is_empty():
		return made
	var body: String = sk.get_meta("body")
	var k := {"lib": AnimationLibrary.new(), "made": {}, "found": {}}
	for id: String in made.get_animation_list():
		k["made"][id] = made.get_animation(id)
		k["lib"].add_animation(id, made.get_animation(id))
	var ids := {}
	for key: String in _files:
		ids[key.get_slice(".", 0)] = true
	var kept := _kept(sk, body)  # Reads what was baked for this body too.
	var ready: AnimationLibrary = ResourceLoader.load(kept, "AnimationLibrary") if kept != "" and FileAccess.file_exists(kept) else null
	var fitted := ready if ready else AnimationLibrary.new()
	for id: String in ids:
		var key := _file_for(id, body)
		if key == "":
			continue
		if not ready:
			fitted.add_animation(id, _fit(sk, path, id, _files[key], k["made"].get(id)))
		k["found"][id] = fitted.get_animation(id)
	if fitted.has_animation("idle"):
		for id: String in ARMS:
			if fitted.has_animation(id) or not k["made"].has(id):
				continue
			if not ready:
				fitted.add_animation(id, _on_feet(sk, path, k["made"][id], k["made"]["interact"], fitted.get_animation("idle")))
			k["found"][id] = fitted.get_animation(id)
	_known[body] = k
	for id: String in k["found"]:
		_place(k, id)
	if not ready and kept != "":
		_keep(fitted, body, kept)
	return k["lib"]

## A move of the arms over the recorded resting stance. `rest` begins with the worked out stance from which `made` was drawn.
static func _on_feet(sk: Skeleton3D, path: String, made: Animation, rest: Animation, idle: Animation) -> Animation:
	var out := made.duplicate(true) as Animation
	var loop := made.loop_mode != Animation.LOOP_NONE
	# A round of the stance would not close within a shorter one: it goes there and back.
	var at_idle := func(t: float) -> float: return minf(made.length, idle.length) * 0.25 * (1.0 - cos(TAU * t / made.length)) if loop else fposmod(t, idle.length)
	var moves := {"L": false, "R": false}  # An arm with nothing to do stays with the stance.
	for t in out.get_track_count():
		var bone := str(out.track_get_path(t)).get_slice(":", 1)
		var r := rest.find_track(out.track_get_path(t), Animation.TYPE_ROTATION_3D)
		if bone.begins_with("upper_arm") or bone.begins_with("forearm"):
			for n in out.track_get_key_count(t):
				if (out.track_get_key_value(t, n) as Quaternion).angle_to(rest.rotation_track_interpolate(r, 0.0)) > 0.12:
					moves[bone.right(1)] = true
	for t in out.get_track_count():
		var kind := out.track_get_type(t)
		var bone := str(out.track_get_path(t)).get_slice(":", 1)
		var i := idle.find_track(out.track_get_path(t), kind)
		if i < 0:
			continue
		var arm := false
		for part: String in ["shoulder", "upper_arm", "forearm", "hand", "thumb", "index", "middle", "ring", "pinky", "finger"]:
			arm = arm or bone.begins_with(part)
		var trunk := bone in ["spine", "chest", "neck", "head"]
		var r := rest.find_track(out.track_get_path(t), kind)
		for n in out.track_get_key_count(t):
			var when := out.track_get_key_time(t, n)
			if kind == Animation.TYPE_POSITION_3D:
				out.track_set_key_value(t, n, idle.position_track_interpolate(i, at_idle.call(when)))
				continue
			var own := idle.rotation_track_interpolate(i, at_idle.call(when))
			var worked: Quaternion = out.track_get_key_value(t, n)
			if trunk:
				own = own * rest.rotation_track_interpolate(r, 0.0).inverse() * worked
			elif arm and moves.get(bone.right(1), false):
				own = own.slerp(worked, 1.0 if loop else smoothstep(0.0, LEAD, minf(when, made.length - when)))
			out.track_set_key_value(t, n, own.normalized())
	return out

## The way a body goes in a clip that leaves it to the game: metres [forward, up], evenly over the clip. Empty if it stays.
static func travel(model: Node3D, id: String) -> PackedVector2Array:
	_read()
	var out := PackedVector2Array()
	var sk := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var key := _file_for(id, sk.get_meta("body"))
	if key == "" or not is_on(id) or not _files[key].has("way"):
		return out
	var leg := leg_of(sk)
	var way: Array = _files[key]["way"]
	for i in range(0, way.size(), 2):
		out.append(Vector2(way[i + 1], way[i]) * leg)
	return out

## How far somebody turned in a clip that leaves the turning to the game: radians, evenly over the clip.
static func turning(model: Node3D, id: String) -> PackedFloat32Array:
	_read()
	var key := _file_for(id, load("res://scripts/world/character_look.gd").skeleton_of(model).get_meta("body"))
	return PackedFloat32Array(_files[key].get("turn", [])) if key != "" and is_on(id) else PackedFloat32Array()

## Where that way is at a share of the clip.
static func on_way(way: PackedVector2Array, k: float) -> Vector2:
	var x := clampf(k, 0.0, 1.0) * (way.size() - 1)
	var i := mini(int(x), way.size() - 2)
	return way[i].lerp(way[i + 1], x - i)

## The recorded way to do something the game works out by itself, such as "sit_down". Null if there is none.
static func way(model: Node3D, id: String) -> Animation:
	var anim := model.get_node_or_null("AnimationPlayer") as AnimationPlayer
	return anim.get_animation(id) if anim and anim.has_animation(id) else null

## Where a bone is at a moment of a clip, seen from the skeleton, without playing it.
static func bone_at(model: Node3D, id: String, t: float, bone: String) -> Transform3D:
	var sk := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var a := (model.get_node("AnimationPlayer") as AnimationPlayer).get_animation(id)
	var path := str(model.get_path_to(sk)) + ":"
	var out := Transform3D.IDENTITY
	var i := sk.find_bone(bone)
	while i >= 0:
		var own := sk.get_bone_rest(i)
		var turn := a.find_track(NodePath(path + sk.get_bone_name(i)), Animation.TYPE_ROTATION_3D)
		var place := a.find_track(NodePath(path + sk.get_bone_name(i)), Animation.TYPE_POSITION_3D)
		if turn >= 0:
			own.basis = Basis(a.rotation_track_interpolate(turn, t))
		if place >= 0:
			own.origin = a.position_track_interpolate(place, t)
		out = own * out
		i = sk.get_bone_parent(i)
	return out

## A clip `id` made out of the recording `from`, where a part of the body does something else: `change` is told every pose and
## its moment and alters it, such as the legs of somebody who sits, or arms that hold a book. Every `step`th picture is
## enough for calm movements. False when there is no such recording for this body.
static func mixed(model: Node3D, id: String, from: String, change: Callable, step := 2) -> bool:
	_read()
	var anim := model.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if anim == null:
		return false
	if anim.has_animation(id):
		return true
	var sk := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var key := _file_for(from, sk.get_meta("body"))
	if key == "" or not is_on(from):
		return false
	var data: Dictionary = _files[key]
	var all := frames(sk, data, data["seconds"])
	var some := []
	for n in all.size():
		if n % step == 0 or n == all.size() - 1:
			change.call(all[n][1], all[n][0])
			some.append(all[n])
	var Moves: GDScript = load("res://scripts/world/moves.gd")
	var made: Animation = Moves._clip(sk, str(model.get_path_to(sk)), some, data["kind"] != "once")
	var own := _played(sk, str(model.get_path_to(sk)), from, data, data["seconds"])
	if own:  # The fingers as they were recorded.
		for t in made.get_track_count():
			var bone := made.track_get_path(t).get_concatenated_subnames()
			if bone.begins_with("index") or bone.begins_with("fingers") or bone.begins_with("thumb"):
				var f := own.find_track(made.track_get_path(t), Animation.TYPE_ROTATION_3D)
				for k in made.track_get_key_count(t):
					made.track_set_key_value(t, k, own.rotation_track_interpolate(f, made.track_get_key_time(t, k)))
	anim.get_animation_library("").add_animation(id, made)
	return true

## How long that takes, or `other` if it was not recorded.
static func seconds(model: Node3D, id: String, other: float) -> float:
	var a := way(model, id)
	return clampf(a.length, other, LONGEST) if a else other

## The turns and the place of the hips at a share of a clip, bent so that it leads from one pose to another.
static func bent(a: Animation, sk: Skeleton3D, path: String, k: float, from: Array, to: Array, from_hips: Vector3, to_hips: Vector3) -> Dictionary:
	var turn := to.duplicate()
	var s := smoothstep(0.0, 1.0, k)
	for i in to.size():
		var t := a.find_track("%s:%s" % [path, sk.get_bone_name(i)], Animation.TYPE_ROTATION_3D)
		if t < 0:
			turn[i] = (from[i] as Quaternion).slerp(to[i], s)
			continue
		var first := a.rotation_track_interpolate(t, 0.0).inverse() * (from[i] as Quaternion)
		var last := a.rotation_track_interpolate(t, a.length).inverse() * (to[i] as Quaternion)
		turn[i] = (a.rotation_track_interpolate(t, a.length * k) * first.slerp(last, s)).normalized()
	var h := a.find_track(path + ":hips", Animation.TYPE_POSITION_3D)
	var hips := a.position_track_interpolate(h, a.length * k)
	hips += (from_hips - a.position_track_interpolate(h, 0.0)).lerp(to_hips - a.position_track_interpolate(h, a.length), s)
	return {"turn": turn, "hips": hips}

## Fitted clips are kept like the others. The name holds a sum of the files, the scripts and the bones.
static func _kept(sk: Skeleton3D, body: String) -> String:
	var sum := str(Engine.get_version_info()["string"]) + str(_blender(body).get("sum", ""))
	for f: String in ["recorded", "moves", "rig", "brawl", "strokes"]:
		var md5 := FileAccess.get_md5("res://scripts/world/%s.gd" % f)
		if md5 == "":
			return ""  # An exported game has no such files. Then they are fitted each time.
		sum += md5
	for key: String in _files:
		sum += key + str(_files[key]["sum"])
	for i in sk.get_bone_count():
		sum += str(sk.get_bone_rest(i))
	return "user://clips/recorded_%s_%s.res" % [body, sum.md5_text().left(12)]

static func _keep(lib: AnimationLibrary, body: String, file: String) -> void:
	DirAccess.make_dir_recursive_absolute("user://clips")
	for old: String in DirAccess.get_files_at("user://clips"):
		if old.begins_with("recorded_%s_" % body) and not old.ends_with(".part.res"):
			DirAccess.remove_absolute("user://clips/" + old)
	var part := file.replace(".res", "_%d.part.res" % OS.get_process_id())
	if ResourceSaver.save(lib, part) == OK:
		DirAccess.rename_absolute(part, file)

static func _blender(body: String) -> Dictionary:
	if not _baked.has(body):
		var file := "%s/%s.bin" % [BAKED, body]
		var raw := FileAccess.get_file_as_bytes(file) if OS.get_environment("BAKED") != "off" and FileAccess.file_exists(file) else PackedByteArray()
		_baked[body] = {}
		if raw.size() > 8 and raw.slice(0, 4).get_string_from_ascii() == "MIZB":
			var head := raw.decode_u32(4)
			_baked[body] = JSON.parse_string(raw.slice(8, 8 + head).get_string_from_utf8())
			_baked[body]["data"] = raw.slice(8 + head)
			_baked[body]["sum"] = FileAccess.get_md5(file)
	return _baked[body]

## Whether the fingers of this clip are recorded ones.
static func has_fingers(model: Node3D, id: String) -> bool:
	_read()
	return is_on(id) and _folder == FOLDER and (_blender(load("res://scripts/world/character_look.gd").skeleton_of(model).get_meta("body")).get("clips", {}) as Dictionary).has(id)

## Where the phone lies in the right hand of these recorded fingers (onto_body.py put them round it). The identity where there are none.
static func phone_in_hand(model: Node3D, id: String) -> Transform3D:
	var from := "phone_use" if id.begins_with("phone_use") else id  # On a seat they are the same hands.
	if not has_fingers(model, from):
		return Transform3D()
	var sk: Skeleton3D = load("res://scripts/world/character_look.gd").skeleton_of(model)
	var told: Array = _blender(sk.get_meta("body")).get("phone", [])
	if told.is_empty():
		return Transform3D()
	var at: Array = told[0]
	var m: Array = told[1]
	var back := sk.get_bone_global_rest(sk.find_bone("hand.R")).basis.orthonormalized().inverse()
	var right := Vector3(m[0][0], m[1][0], m[2][0])
	var away := Vector3(m[0][1], m[1][1], m[2][1])
	var out := Vector3(m[0][2], m[1][2], m[2][2])
	return Transform3D(back * Basis(right, out, -away).orthonormalized(), back * Vector3(at[0], at[1], at[2]))

## The clip as it was baked for this body, `seconds` long. Null where there is none, or where it was made from another cut of the recording.
static func _played(sk: Skeleton3D, path: String, id: String, data: Dictionary, seconds: float) -> Animation:
	var b := _blender(sk.get_meta("body"))
	if b.is_empty() or not (b["clips"] as Dictionary).has(id) or _folder != FOLDER:
		return null
	var c: Dictionary = b["clips"][id]
	if absf(float(c["seconds"]) - float(data["seconds"])) > 0.002:
		push_warning("%s was baked from another cut and is left out" % id)
		return null
	var raw: PackedByteArray = b["data"]
	var bones: Array = b["bones"]
	var n := int(c["n"])
	var at := int(c["at"])
	var a := Animation.new()
	a.length = seconds
	a.loop_mode = Animation.LOOP_LINEAR if data["kind"] != "once" else Animation.LOOP_NONE
	var turned := {}  # Bone: its turn away from rest in every picture, seen from the skeleton.
	for k in bones.size():
		var all: Array[Quaternion] = []
		for i in n:
			var p := at + (i * bones.size() + k) * 8
			all.append(Quaternion(raw.decode_s16(p), raw.decode_s16(p + 2), raw.decode_s16(p + 4), raw.decode_s16(p + 6)).normalized())
		turned[bones[k]] = all
	for bone: String in bones:
		var ix := sk.find_bone(bone)
		var up := sk.get_bone_parent(ix)
		var rest := sk.get_bone_global_rest(ix).basis.get_rotation_quaternion()
		var above := sk.get_bone_global_rest(up).basis.get_rotation_quaternion().inverse()
		var parent: Array = turned.get(sk.get_bone_name(up), [])
		var t := a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(t, "%s:%s" % [path, bone])
		var last := Quaternion.IDENTITY
		for i in n:
			var q: Quaternion = above * ((parent[i] as Quaternion).inverse() if parent else Quaternion.IDENTITY) * (turned[bone][i] as Quaternion) * rest
			last = -q if i > 0 and q.dot(last) < 0.0 else q
			a.rotation_track_insert_key(t, seconds * i / (n - 1), last.normalized())
	var hips := sk.find_bone("hips")
	var from := sk.get_bone_global_rest(hips).origin
	var into := sk.get_bone_global_rest(sk.get_bone_parent(hips)).affine_inverse()
	var way := a.add_track(Animation.TYPE_POSITION_3D)
	a.track_set_path(way, "%s:hips" % path)
	for i in n:
		var p := at + n * bones.size() * 8 + i * 12
		a.position_track_insert_key(way, seconds * i / (n - 1), into * (from + Vector3(raw.decode_float(p), raw.decode_float(p + 4), raw.decode_float(p + 8))))
	return a

static func _fit(sk: Skeleton3D, path: String, id: String, data: Dictionary, made: Animation) -> Animation:
	var Moves: GDScript = load("res://scripts/world/moves.gd")
	var loop: bool = data["kind"] != "once"
	var seconds: float = data["seconds"]
	if data["kind"] == "gait":
		# The rest of the game counts on this gait going at its natural speed, so the steps take as long as they must.
		seconds = float(data["trip"]) * leg_of(sk) / Moves.natural_speed(Rig.info(sk)["H"], id if Moves.GAITS.has(id) else "walk")
	elif not loop and made and data.get("time", "") != "own":
		seconds = made.length  # What happens at a moment of the clip still happens at that moment.
	var a := _played(sk, path, id, data, seconds)
	if a == null:
		a = Moves._clip(sk, path, frames(sk, data, seconds), loop)
	if not loop and made and data.get("ends", "") != "own":
		_lead(a, made, float(data.get("lead", 0.2)))
	if not loop:
		_calm_ends(a)
	return a

## Toes and hands are small in a recording, and turn wildly for a frame or two. A real one turns no faster than its muscles can.
static func _calm_ends(a: Animation) -> void:
	for t in a.get_track_count():
		var bone := a.track_get_path(t).get_concatenated_subnames()
		if a.track_get_type(t) != Animation.TYPE_ROTATION_3D or not (bone.begins_with("toes") or bone.begins_with("hand") or bone.begins_with("forearm")):
			continue
		for pass_ in 24:
			var worst := 0.0
			for n in range(1, a.track_get_key_count(t)):
				var p: Quaternion = a.track_get_key_value(t, n - 1)
				var q: Quaternion = a.track_get_key_value(t, n)
				var turn := p.angle_to(q)
				worst = maxf(worst, turn)
				if turn > 0.6:  # Both give way by half of what is too much.
					var k := (turn - 0.6) / turn * 0.5
					a.track_set_key_value(t, n - 1, p.slerp(q, k))
					a.track_set_key_value(t, n, q.slerp(p, k))
			if worst <= 0.65:
				break

## A single action begins and ends in the pose of the clip it stands in for, because the next clip goes on from there.
static func _lead(a: Animation, made: Animation, share: float) -> void:
	var soft := minf(0.22, a.length * share)
	for t in a.get_track_count():
		var m := made.find_track(a.track_get_path(t), a.track_get_type(t))
		if m < 0:
			continue
		var turns := a.track_get_type(t) == Animation.TYPE_ROTATION_3D
		for n in a.track_get_key_count(t):
			var at := a.track_get_key_time(t, n)
			var k := smoothstep(0.0, soft, minf(at, a.length - at))
			if k >= 1.0:
				continue
			var end := 0.0 if at < a.length * 0.5 else made.length
			var now: Variant = a.track_get_key_value(t, n)
			if turns:
				a.track_set_key_value(t, n, made.rotation_track_interpolate(m, end).slerp(now, k))
			else:
				a.track_set_key_value(t, n, made.position_track_interpolate(m, end).lerp(now, k))

static func leg_of(sk: Skeleton3D) -> float:
	var d := Rig.info(sk)
	return (d["local"][d["ix"]["shin.L"]] as Transform3D).origin.length() + (d["local"][d["ix"]["foot.L"]] as Transform3D).origin.length()

## The recording as poses of this body: [[when, pose], ...]. See pack() in tools/motion/fit.py for the order of the numbers.
static func frames(sk: Skeleton3D, data: Dictionary, seconds: float) -> Array:
	var d := Rig.info(sk)
	var ix: Dictionary = d["ix"]
	var rest: Array = d["rest"]
	var H: float = d["H"]
	var body: String = sk.get_meta("body")
	var rows: PackedFloat32Array = data["rows"]
	@warning_ignore("integer_division")
	var count := rows.size() / ROW
	var leg := leg_of(sk)
	var loop: bool = data["kind"] != "once"
	var ankle: Vector3 = (rest[ix["foot.L"]] as Transform3D).origin
	var ball: Vector3 = (rest[ix["toes.L"]] as Transform3D).origin - Vector3(ankle.x, 0, ankle.z)
	var heel := Vector3(0, 0, -0.032 * H)
	var high := Vector3(0, ankle.y, 0)
	# Between the hip joints, seen from the bone "hips".
	var joints := ((d["local"][ix["thigh.L"]] as Transform3D).origin + (d["local"][ix["thigh.R"]] as Transform3D).origin) / 2.0
	var hips_rest: Basis = (rest[ix["hips"]] as Transform3D).basis
	# An old body stoops, unless somebody old was recorded for it.
	var stoop: float = 1.0 if body.begins_with("elder") and not data.get("elder", false) else 0.0
	var out := []
	var hips := []
	var ankles := [[], []]
	var held := []
	for n in count:
		var r := n * ROW
		var trunk := []
		for t in TRUNK:
			trunk.append(Basis(_turn(rows, r + 3 + t * 4)))
		if stoop > 0.0:
			trunk[0] = Basis(Vector3.RIGHT, deg_to_rad(9)) * trunk[0]
			trunk[1] = Basis(Vector3.RIGHT, deg_to_rad(15)) * trunk[1]
			trunk[2] = Basis(Vector3.RIGHT, deg_to_rad(20)) * trunk[2]
			trunk[3] = Basis(Vector3.RIGHT, deg_to_rad(14)) * trunk[3]
			trunk[4] = Basis(Vector3.RIGHT, deg_to_rad(7)) * trunk[4]
		var p := {"trunk": trunk}
		var at := Vector3(rows[r], 0, rows[r + 2]) * leg
		at.y = ankle.y + (rows[r + 1] - float(data["ankle"])) * leg
		hips.append(at)
		var firm := []
		for side in 2:
			var c := r + 23 + side * SIDE
			var stand := _vec(rows, c) * leg
			var foot := Basis(_turn(rows, c + 3))
			var knee := _vec(rows, c + 7)
			var down: float = rows[c + 10]
			var front := foot.z
			var flat := Basis(Vector3.UP, atan2(-foot.x.z, foot.x.x))  # Told by the axis across the foot, as in fit.py.
			# Toes up: it stands on the heel. Toes down: on the ball.
			var hold := ball if front.y < 0.0 else heel
			var goal := stand + flat * hold + foot * (high - hold)
			ankles[side].append(goal)
			firm.append(down > 0.5)
			var bone: Basis = (rest[ix["foot.L" if side == 0 else "foot.R"]] as Transform3D).basis
			var toe: Basis = (rest[ix["toes.L" if side == 0 else "toes.R"]] as Transform3D).basis
			var bend := flat.get_rotation_quaternion().slerp(foot.get_rotation_quaternion(), 0.55 * (1.0 - down) if front.y < 0.0 else 0.8)
			p["leg_l" if side == 0 else "leg_r"] = {"to": goal / H, "knee": knee, "front": knee, "foot": foot * bone.y, "top": foot * bone.z,
				"toes": Basis(bend) * toe.y, "toe_top": Basis(bend) * toe.z}
			var arm := {"up": _vec(rows, c + 11), "fore": _vec(rows, c + 14), "hand": _vec(rows, c + 17), "palm": _vec(rows, c + 20), "world": true, "curl": float(data.get("curl", 0.26))}
			if data.has("drop"):  # Arms that were held out ahead hang lower, by so many degrees at the shoulder. They swing as recorded.
				var down_by := Basis(trunk[2].x, deg_to_rad(float(data["drop"])))
				for k: String in ["up", "fore", "hand", "palm"]:
					arm[k] = down_by * (arm[k] as Vector3)
			# Sleeves and long dresses are wide, so arms that hang keep away from the body.
			var away: Vector3 = trunk[2].x * (1.0 if side == 0 else -1.0) * (maxf(0.0, float(d["out"]) - 0.10) if data.has("room") else float(d["out"]))  # "room": the clip keeps them away already.
			for k: String in ["up", "fore"]:
				arm[k] = (arm[k] + away * maxf(0.0, -(arm[k] as Vector3).dot(trunk[2].y))).normalized()
			p["arm_l" if side == 0 else "arm_r"] = arm
		_arms(p, String(data.get("arms", "")))
		held.append(firm)
		out.append([seconds * n / (count - 1), p])
	_reach(sk, hips, ankles, held, out, loop)
	for n in count:
		var turned: Basis = (out[n][1]["trunk"][0] as Basis) * hips_rest
		out[n][1]["hips"] = (hips[n] - turned * joints) / H
		out[n][1]["hips"].y = maxf(out[n][1]["hips"].y, 0.062)
		# A leg in the air never quite stretches, otherwise the knee would snap as it bends again.
		for side in 2:
			var half := ((d["local"][ix["thigh.L"]] as Transform3D).origin - (d["local"][ix["thigh.R"]] as Transform3D).origin) / 2.0
			var joint: Vector3 = hips[n] + turned * half * (1.0 if side == 0 else -1.0)
			var way: Vector3 = ankles[side][n] - joint
			var most := leg * 0.99
			var soft := leg * 0.07
			var far := way.length()
			if far > most - soft:
				var less := most - soft * exp(-(far - most + soft) / soft)
				var free: float = 1.0 - rows[n * ROW + 33 + side * SIDE]
				out[n][1]["leg_l" if side == 0 else "leg_r"]["to"] = (joint + way * lerpf(1.0, less / far, free)) / H
	return out

## Arms that belong to the clip and not to the recording: a load, or a guard.
static func _arms(p: Dictionary, kind: String) -> void:
	var Moves: GDScript = load("res://scripts/world/moves.gd")
	if kind == "carry" or kind == "fists":
		p.erase("arm_l")
		p.erase("arm_r")
		p["arm"] = Moves._carry() if kind == "carry" else Moves._fists()

## Our legs are not those of the recorded person. Where a foot on the ground would be out of reach the hips come down,
## gently before and after.
static func _reach(sk: Skeleton3D, hips: Array, ankles: Array, held: Array, out: Array, loop: bool) -> void:
	var d := Rig.info(sk)
	var ix: Dictionary = d["ix"]
	var full := leg_of(sk) * 0.994
	var count := hips.size()
	var drop := PackedFloat32Array()
	for n in count:
		var most := 0.0
		for side in 2:
			if not held[n][side]:
				continue
			var turned: Basis = out[n][1]["trunk"][0]
			var half: Vector3 = ((d["local"][ix["thigh.L"]] as Transform3D).origin - (d["local"][ix["thigh.R"]] as Transform3D).origin) / 2.0
			var joint: Vector3 = hips[n] + turned * half * (1.0 if side == 0 else -1.0)
			var foot: Vector3 = ankles[side][n]
			var flat := Vector2(joint.x - foot.x, joint.z - foot.z).length()
			most = maxf(most, joint.y - foot.y - sqrt(maxf(0.0, full * full - flat * flat)))
		drop.append(most)
	var wide := 4
	var soft := PackedFloat32Array()
	for n in count:
		# The largest of the neighbours, then their mean, so that it is never less than what is needed.
		var sum := 0.0
		for a in range(-wide, wide + 1):
			var top := 0.0
			for b in range(-wide, wide + 1):
				top = maxf(top, drop[_at(n + a + b, count, loop)])
			sum += top
		soft.append(sum / (2 * wide + 1))
	for n in count:
		hips[n].y -= soft[n]

static func _at(n: int, count: int, loop: bool) -> int:
	return posmod(n, count - 1) if loop else clampi(n, 0, count - 1)

static func _vec(rows: PackedFloat32Array, at: int) -> Vector3:
	return Vector3(rows[at], rows[at + 1], rows[at + 2])

static func _turn(rows: PackedFloat32Array, at: int) -> Quaternion:
	return Quaternion(rows[at], rows[at + 1], rows[at + 2], rows[at + 3]).normalized()
