extends SceneTree
## Are the recordings on our bodies the right way? For every body: the resting pose, the sizes, whether arms and legs point
## where they pointed in the recording, whether a knee or an elbow ever folds the wrong way, and whether anything jumps.
## godot --headless --path godot_project -s tests/bones.gd      CLIPS=climb_up,vault for some, BODIES=adult_m

const LIMBS := [["upper_arm.L", "forearm.L", 34], ["forearm.L", "hand.L", 37], ["upper_arm.R", "forearm.R", 57], ["forearm.R", "hand.R", 60]]
var bad := 0

func check(ok: bool, text: String) -> void:
	if not ok:
		print("WRONG " + text)
		bad += 1

func _initialize() -> void:
	await process_frame
	var Look: GDScript = load("res://scripts/world/character_look.gd")
	var Recorded: GDScript = load("res://scripts/world/recorded.gd")
	for kind: String in ["adult", "young_adult", "elder", "child"]:
		for f: bool in [false, true]:
			var m: Node3D = Look.person(kind, {"female": f})
			root.add_child(m)
			var sk: Skeleton3D = m.get_meta("skeleton")
			var body: String = sk.get_meta("body")
			if OS.has_environment("BODIES") and not body in OS.get_environment("BODIES").split(","):
				continue
			resting(m, sk, body)
			var anim: AnimationPlayer = m.get_node("AnimationPlayer")
			var some := OS.get_environment("CLIPS").split(",", false)
			var ids := {}
			for key: String in Recorded._files:
				ids[key.get_slice(".", 0)] = true
			for id: String in ["vault", "pull_up", "plunge", "skydive", "canopy"]:
				ids[id] = true
			for id: String in ids:
				if anim.has_animation(id) and (some.is_empty() or id in some):
					var file: String = Recorded._file_for(id, body)
					moving(sk, anim.get_animation(id), body + " " + id, Recorded._files.get(file, {}) if Recorded.is_on(id) else {})
	print("BONES %s" % ("all well" if bad == 0 else "%d wrong" % bad))
	quit(1 if bad else 0)

func at(sk: Skeleton3D, bone: String) -> Vector3:
	return sk.get_bone_global_pose(sk.find_bone(bone)).origin

func resting(m: Node3D, sk: Skeleton3D, body: String) -> void:
	var n: Node = sk
	while n and n != root:
		if n is Node3D:
			var s: Vector3 = (n as Node3D).scale
			check(absf(s.x - s.y) < 0.001 and absf(s.x - s.z) < 0.001 and s.x > 0.5 and s.x < 1.6, "%s: %s has the scale %s" % [body, n.name, s])
			check((n as Node3D).basis.get_euler().length() < 0.01 or n == m, "%s: %s is turned" % [body, n.name])
		n = n.get_parent()
	var r := func(b: String) -> Vector3: return sk.get_bone_global_rest(sk.find_bone(b)).origin
	check(r.call("hand.L").x > 0.05 and r.call("hand.R").x < -0.05, body + ": left and right are the wrong way round")
	check(r.call("toes.L").z > r.call("foot.L").z, body + ": it does not look ahead")
	var arm: Vector3 = (r.call("hand.L") - r.call("upper_arm.L")).normalized()
	print("%s rests with the arms %d degrees below level, %.2f m tall to the head bone" % [body, rad_to_deg(asin(-arm.y)), r.call("head").y])

func moving(sk: Skeleton3D, a: Animation, who: String, file: Dictionary) -> void:
	var count := int(a.length * 60.0)
	var was := {}
	var jump := [0.0, "", 0.0]
	var off := [0.0, "", 0.0]
	var fold := [0.0, "", 0.0]
	var rows: PackedFloat32Array = file.get("rows", PackedFloat32Array())
	for n in count + 1:
		var t := minf(n / 60.0, a.length)
		for k in a.get_track_count():
			var bone := sk.find_bone(a.track_get_path(k).get_concatenated_subnames())
			if a.track_get_type(k) == Animation.TYPE_ROTATION_3D:
				sk.set_bone_pose_rotation(bone, a.rotation_track_interpolate(k, t))
			elif a.track_get_type(k) == Animation.TYPE_POSITION_3D:
				sk.set_bone_pose_position(bone, a.position_track_interpolate(k, t))
		for s: String in [".L", ".R"]:
			for l: Array in [["thigh", "shin", "foot", -1.0], ["upper_arm", "forearm", "hand", 1.0]]:
				var A := sk.get_bone_global_pose(sk.find_bone(l[0] + s))
				var u := (at(sk, l[1] + s) - A.origin).normalized()
				var w := (at(sk, l[2] + s) - at(sk, l[1] + s)).normalized()
				# The front of the thigh or upper arm says which way it folds.
				var wrong := rad_to_deg(u.angle_to(w)) if u.angle_to(w) > 0.1 and w.dot(A.basis.z.normalized() * float(l[3])) < -0.05 else 0.0
				if wrong > fold[0]:
					fold = [wrong, l[1] + s, t]
		for bone: String in ["foot.L", "foot.R", "shin.L", "shin.R", "hand.L", "hand.R", "forearm.L", "forearm.R", "head", "hips"]:
			var p := at(sk, bone)
			if was.has(bone):
				var v: Vector3 = (p - was[bone][0]) * 60.0
				if was[bone][1] != null:
					var by: float = (v - was[bone][1]).length()
					if by > jump[0]:
						jump = [by, bone, t]
				was[bone] = [p, v]
			else:
				was[bone] = [p, null]
		if rows.size() > 0 and file.get("arms", "") == "" and (file.get("ends", "") == "own" or file["kind"] != "once" or (t > 0.25 and t < a.length - 0.25)):
			@warning_ignore("integer_division")
			var last := rows.size() / 69 - 1
			var x := t / a.length * last
			var i := mini(int(x), last - 1)
			for l: Array in LIMBS:
				var c: int = l[2]
				var one := Vector3(rows[i * 69 + c], rows[i * 69 + c + 1], rows[i * 69 + c + 2])
				var two := Vector3(rows[i * 69 + 69 + c], rows[i * 69 + 70 + c], rows[i * 69 + 71 + c])
				var by := rad_to_deg((at(sk, l[1]) - at(sk, l[0])).angle_to(one.lerp(two, x - i)))
				if by > off[0]:
					off = [by, l[0], t]
	check(fold[0] < 12.0, "%s: %s folds the wrong way by %d degrees at %.2f s" % [who, fold[1], fold[0], fold[2]])
	check(jump[0] < 6.0, "%s: %s jumps, by %.1f m/s in one frame at %.2f of %.2f s" % [who, jump[1], jump[0], jump[2], a.length])
	check(off[0] < 25.0, "%s: %s points %d degrees away from the recording at %.2f s" % [who, off[1], off[0], off[2]])
