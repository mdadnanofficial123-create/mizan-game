extends SceneTree
## Puts every body in clothes that lie over other clothes through every movement of the game, and counts how many drawn corners of the
## cloth beneath stand out through the cloth over it. No picture is made.
## godot --headless --path godot_project -s tests/people_layers.gd    Env: BODIES ("adult_m child_f") for only some   MOST=1 (per cent that may)

const Look := preload("res://scripts/world/character_look.gd")
const OUT := 0.005  # Metres that count as standing out.
const NEAR := 0.07  # A corner this far beneath a cloth when standing still belongs under it.
## What is worn, which cloth is over, and which are beneath.
const WEAR := {"m": [[{"wear": "shirt", "apron": "#aaaaaa"}, "apron", ["shirt", "wool", "jeans"]], [{"wear": "kurta", "apron": "#aaaaaa"}, "apron", ["kurta", "wool"]], [{"wear": "tee", "vest": "#ff8800"}, "vest", ["tee"]],
	[{"wear": "shirt", "vest": "#ff8800"}, "vest", ["shirt"]], [{"wear": "shirt", "jacket": "#333333"}, "jacket", ["jacket_shirt", "wool", "jeans"]], [{"thobe": "#ffffff"}, "thobe", ["wool"]], [{"wear": "kurta"}, "kurta", ["wool"]], [{"wear": "suit"}, "suit", ["suit_shirt", "suit_trousers"]]],
	"f": [[{"wear": "abaya"}, "abaya", ["wool"]], [{"wear": "abaya"}, "scarf", ["abaya"]], [{"wear": "thobe"}, "scarf", ["thobe"]], [{"wear": "thobe"}, "thobe", ["wool"]], [{"wear": "kurta"}, "kurta", ["wool"]], [{"wear": "shirt"}, "scarf", ["shirt"]]]}

func _initialize() -> void:
	await process_frame
	var most := float(OS.get_environment("MOST")) if OS.has_environment("MOST") else 1.0
	var bad := 0
	for kind: String in ["child", "young_adult", "adult", "elder"]:
		for sex: String in ["m", "f"]:
			var body := "%s_%s" % [kind, sex]
			if OS.has_environment("BODIES") and not body in OS.get_environment("BODIES").split(" "):
				continue
			for w: Array in WEAR[sex]:
				var look: Dictionary = (w[0] as Dictionary).duplicate()
				look["female"] = sex == "f"
				look["top"] = "#445566"
				var model := Look.person(kind, look)
				root.add_child(model)
				var got := _through(model, body, kind, look, w[1], w[2])
				var share: float = 100.0 * got[0] / maxi(got[1], 1)
				var ok: bool = share <= most or got[2] <= 6  # Six corners at a hem are nothing one can see.
				bad += 0 if ok else 1
				print("  %s %-14s %-7s over %-24s %6d of %8d corners stand out (%.2f %%), worst %3d in %s" % ["ok  " if ok else "FAIL", body, w[1], "+".join(w[2]), got[0], got[1], share, got[2], got[3]])
				model.free()
	print("PEOPLE LAYERS %s: %d" % ["ok" if bad == 0 else "CANNOT PASS", bad])
	quit(0 if bad == 0 else 1)

func _through(model: Node3D, body: String, kind: String, look: Dictionary, over: String, under: Array) -> Array:
	var sk := Look.skeleton_of(model)
	var mi := sk.get_node("Body") as MeshInstance3D
	var anim := model.get_node("AnimationPlayer") as AnimationPlayer
	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var a := mi.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var from := {}
	var at := 0
	for l: Array in Look.layers(kind, look):
		if str(l[0]).left(4) in ["hair", "bear", "brow", "lash"]:
			continue
		var many := (Look._part(body, l[0])[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		from[l[0]] = [at, at + many]
		at += many
	var drawn := {}
	for i: int in a[Mesh.ARRAY_INDEX]:
		drawn[i] = true
	var cells := {}  # The corners of the cloth over it, by place.
	for i in range(from[over][0], from[over][1]):
		(cells.get_or_add(Vector3i((v[i] / NEAR).floor()), []) as Array).append(i)
	var pairs := []
	var seen := {}
	for u: String in under:
		if not from.has(u):
			continue
		for i in range(from[u][0], from[u][1]):
			if not drawn.has(i) or seen.has(v[i]):
				continue
			seen[v[i]] = true
			var best := -1
			var least := NEAR
			var c := Vector3i((v[i] / NEAR).floor())
			for x in range(-1, 2):
				for y in range(-1, 2):
					for z in range(-1, 2):
						for o: int in cells.get(c + Vector3i(x, y, z), []):
							var d := v[o].distance_to(v[i])
							if d < least:
								least = d
								best = o
			# Beneath the middle of the cloth and not beside its edge.
			if best >= 0:
				var off := v[i] - v[best]
				if (off - n[best] * off.dot(n[best])).length() < 0.012 and n[i].dot(n[best]) > 0.3 and off.dot(n[best]) < 0.0:
					pairs.append([i, best])
	var out := [0, 0, 0, ""]
	for id: String in anim.get_animation_list():
		if id == "RESET":
			continue
		anim.play(id)
		var long := anim.get_animation(id).length
		for k in 3:
			anim.seek(long * (k + 0.5) / 3.0, true)
			var poses: Array[Transform3D] = []
			for j in mi.skin.get_bind_count():
				var bone := mi.skin.get_bind_bone(j)
				poses.append(sk.get_bone_global_pose(bone if bone >= 0 else sk.find_bone(mi.skin.get_bind_name(j))) * mi.skin.get_bind_pose(j))
			var here := 0
			for p: Array in pairs:
				var up := (_turn(a, p[1], poses).basis * n[p[1]]).normalized()
				if (_turn(a, p[0], poses) * v[p[0]] - _turn(a, p[1], poses) * v[p[1]]).dot(up) > OUT:
					here += 1
			out[0] += here
			out[1] += pairs.size()
			if here > out[2]:
				out[2] = here
				out[3] = id
	return out

func _turn(a: Array, i: int, poses: Array[Transform3D]) -> Transform3D:
	var x := Vector3.ZERO
	var y := Vector3.ZERO
	var z := Vector3.ZERO
	var o := Vector3.ZERO
	for k in 4:
		var w: float = a[Mesh.ARRAY_WEIGHTS][i * 4 + k]
		if w > 0.0:
			var t: Transform3D = poses[a[Mesh.ARRAY_BONES][i * 4 + k]]
			x += t.basis.x * w
			y += t.basis.y * w
			z += t.basis.z * w
			o += t.origin * w
	return Transform3D(Basis(x, y, z), o)
