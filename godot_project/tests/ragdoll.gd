extends SceneTree
## Throws bodies about in many ways and measures every joint: how far it bends, turns and comes apart. Nothing may go
## further than a real joint does. godot --headless --fixed-fps 60 --path godot_project -s tests/ragdoll.gd   (RUNS=24)

const HINGES := ["forearm", "shin"]
var bad := 0
var Rig: GDScript
var Ragdoll: GDScript
var loose: Node3D

func check(ok: bool, text: String) -> void:
	print(("ok    " if ok else "WRONG ") + text)
	if not ok:
		bad += 1

func block(size: Vector3, at: Vector3) -> void:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	b.add_child(cs)
	root.add_child(b)
	b.position = at

## Bending, twist and sideways of a bone to the one it hangs from, in degrees, against the upright body.
func angles(sk: Skeleton3D, d: Dictionary, bone: String, from: String) -> Vector3:
	var ra: Basis = (d["rest"][d["ix"][from]] as Transform3D).basis.orthonormalized()
	var rb: Basis = (d["rest"][d["ix"][bone]] as Transform3D).basis.orthonormalized()
	var a := sk.get_bone_global_pose(d["ix"][from]).basis.orthonormalized() * ra.inverse() * (loose.frames[bone][0] as Basis)
	var b := sk.get_bone_global_pose(d["ix"][bone]).basis.orthonormalized() * rb.inverse() * (loose.frames[bone][1] as Basis)
	return Ragdoll.parts_of((a.inverse() * b).get_rotation_quaternion()) * 180.0 / PI

func _initialize() -> void:
	await process_frame
	var Look: GDScript = load("res://scripts/world/character_look.gd")
	Rig = load("res://scripts/world/rig.gd")
	Ragdoll = load("res://scripts/world/ragdoll.gd")
	block(Vector3(80, 1, 80), Vector3(0, -0.5, 0))
	block(Vector3(3, 0.5, 0.6), Vector3(0, 0.25, 3.0))  # A kerb to fall over,
	block(Vector3(6, 3, 0.4), Vector3(0, 1.5, -3.0))  # and a wall behind.
	var runs := int(OS.get_environment("RUNS")) if OS.has_environment("RUNS") else 24
	var low := {}
	var high := {}
	var apart := {}
	var turned := {}
	var past := {}
	var often := {}
	var all_ := {}
	var sunk := 0.0
	var clips := ["idle", "walk", "run", "sit", "idle", "climb"]
	seed(7)
	for n in runs:
		var m: Node3D = Look.person(["adult", "young_adult", "elder", "adult"][n % 4], {"female": n % 8 > 3})
		root.add_child(m)
		m.rotation.y = n * 1.1
		var sk: Skeleton3D = m.get_meta("skeleton")
		var d: Dictionary = Rig.info(sk)
		var anim: AnimationPlayer = m.get_node("AnimationPlayer")
		var clip: String = clips[n % clips.size()]
		if anim.has_animation(clip):
			anim.play(clip)
			anim.seek(randf() * anim.get_animation(clip).length, true)
		await physics_frame
		await process_frame
		var alive: Node = m.get_meta("alive")
		anim.pause()
		var hard: float = [2.0, 5.0, 9.0, 14.0][(n / 2) % 4]
		loose = Ragdoll.new()
		root.add_child(loose)
		loose.setup(sk, Vector3(sin(n * 2.3), 0.3, cos(n * 2.3)) * hard, [] as Array[RID])
		if n % 3 == 0:
			loose.strike("head", Vector3(cos(n), 0.2, sin(n)) * 6.0)
		var before := {}
		for t in 240:
			await physics_frame
			loose.carry(sk)
			if t < 24:
				continue  # What the body did before the fall goes back first.
			for bone: String in Ragdoll.PARTS:
				var from: String = Ragdoll.PARTS[bone][0]
				if from == "":
					continue
				var a := angles(sk, d, bone, from)
				var key := bone.get_slice(".", 0)
				low[key] = (low.get(key, a) as Vector3).min(a)
				high[key] = (high.get(key, a) as Vector3).max(a)
				var held: Vector3 = (loose.bodies[from] as Node3D).global_transform * (loose.offset[from] as Transform3D) * ((d["rest"][d["ix"][from]] as Transform3D).affine_inverse() * (d["rest"][d["ix"][bone]] as Transform3D).origin)
				var is_: Vector3 = ((loose.bodies[bone] as Node3D).global_transform * (loose.offset[bone] as Transform3D)).origin
				apart[key] = maxf(apart.get(key, 0.0), held.distance_to(is_))
				var raw: Vector3 = Ragdoll.parts_of(((loose._turned(from) * loose.frames[bone][0]).inverse() * loose._turned(bone) * loose.frames[bone][1]).get_rotation_quaternion())
				var off: float = rad_to_deg((raw - Ragdoll._limit(raw, bone, 0.0)).length())
				past[key] = maxf(past.get(key, 0.0), off)
				often[key] = float(often.get(key, 0.0)) + (1.0 if off > 6.0 else 0.0)
				all_[key] = float(all_.get(key, 0.0)) + 1.0
				if before.has(bone):
					if rad_to_deg((before[bone] as Quaternion).angle_to(Ragdoll.turn_of(a * PI / 180.0))) > 25.0 and OS.has_environment("TELL"):
						print("   run %d %s tick %d hard %.0f: %s" % [n, bone, t, hard, a.round()])
					turned[key] = maxf(turned.get(key, 0.0), rad_to_deg((before[bone] as Quaternion).angle_to(Ragdoll.turn_of(a * PI / 180.0))))
				before[bone] = Ragdoll.turn_of(a * PI / 180.0)
			if t > 200:
				for bone in ["head", "hips", "hand.L", "foot.R"]:
					sunk = minf(sunk, (sk.global_transform * sk.get_bone_global_pose(d["ix"][bone])).origin.y)
		alive.limp = null
		loose.queue_free()
		m.queue_free()
		await process_frame
	for key: String in low:
		var most: Array = Ragdoll.LIMITS[key]
		var l: Vector3 = low[key]
		var h: Vector3 = high[key]
		var fine: bool = l.x > most[0] - 6 and h.x < most[1] + 6 and maxf(-l.y, h.y) < most[3] + 6 and maxf(-l.z, h.z) < most[2] + 6
		check(fine, "%-9s bends %4.0f to %4.0f (%d to %d), twists %.0f (%d), sideways %.0f (%d); apart %.1f cm, %.0f degrees a frame; the part itself up to %.0f past it, %.1f %% of the time" % [key, l.x, h.x, most[0], most[1],
			maxf(-l.y, h.y), most[3], maxf(-l.z, h.z), most[2], apart[key] * 100.0, turned[key], past[key], often[key] / all_[key] * 100.0])
		check(turned[key] < 25.0, "%s: no snap" % key)
	check(sunk > -0.10, "nobody sinks into the ground (%.2f m)" % sunk)
	print("RAGDOLL %s" % ("all well" if bad == 0 else "%d wrong" % bad))
	quit(1 if bad else 0)
