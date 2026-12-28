extends SceneTree
## Puts every body in every piece of clothing through every movement of the game and looks for cloth or skin that bursts,
## stretches or flies away. No picture is made: the corners are moved as the graphics card would move them.
## godot --headless --path godot_project -s tests/people_shapes.gd    Env: BODIES ("adult_m child_f") for only some of them

const Look := preload("res://scripts/world/character_look.gd")
const WEAR := {"m": [{"wear": "shirt", "jacket": "#333333", "beard": "long"}, {"wear": "thobe", "thobe": "#ffffff", "head": "turban", "beard": "full"}, {"wear": "kurta", "head": "cap", "vest": "#ff8800"}, {"wear": "tee", "apron": "#aaaaaa", "bag": "#224466", "glasses": true},
	{"wear": "suit", "hairstyle": "side"}, {"wear": "overalls", "beard": "moustache", "hairstyle": "afro"}, {"wear": "polo", "hairstyle": "curly", "shoe": "#dddddd"}, {"wear": "sweater", "hairstyle": "sleek"}],
	"f": [{"wear": "abaya"}, {"wear": "shirt", "bare": true, "hairstyle": "long"}, {"wear": "kurta", "glasses": true, "bag": "#224466"}, {"wear": "thobe", "bare": true, "hairstyle": "bun"},
	{"wear": "sweater", "bare": true, "hairstyle": "braid"}, {"wear": "polo", "bare": true, "hairstyle": "bob"}, {"wear": "shirt", "jacket": "#445566", "scarf": "#dddddd"}, {"wear": "tee", "bare": true, "hairstyle": "round", "barefoot": true}]}

func _initialize() -> void:
	await process_frame
	var bad := 0
	var worst := {}
	var by_layer := {}  # Piece of clothing: [bad edges, the longest one in metres, body and movement of it, where it is when standing].
	for kind: String in ["child", "young_adult", "adult", "elder"]:
		for sex: String in ["m", "f"]:
			if OS.has_environment("BODIES") and not "%s_%s" % [kind, sex] in OS.get_environment("BODIES").split(" "):
				continue
			for n in WEAR[sex].size():
				var look: Dictionary = (WEAR[sex][n] as Dictionary).duplicate()
				look["female"] = sex == "f"
				look["face"] = Look.FACES[(n + 1) % 6]
				look["shape"] = [Vector2.ZERO, Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)][n % 4]
				if kind == "child":
					look.erase("beard")
				var model := Look.person(kind, look)
				root.add_child(model)
				var got := _through(model, _owners("%s_%s" % [kind, sex], kind, look), by_layer)
				for g: Array in got:
					bad += 1
					var key := "%s_%s outfit %d" % [kind, sex, n]
					if not worst.has(key) or worst[key][1] < g[1]:
						worst[key] = g
				model.free()
	for k: String in worst:
		print("  FAIL  %s: %s stretches %.1f times (corner at %s, reach %.2f)" % [k, worst[k][0], worst[k][1], worst[k][2], worst[k][3]])
	var order := by_layer.keys()
	order.sort_custom(func(a: String, b: String) -> bool: return by_layer[a][0] > by_layer[b][0])
	for l: String in order:
		print("  %-14s %5d torn edges, longest %.2f m: %s, standing at %s" % [l, by_layer[l][0], by_layer[l][1], by_layer[l][2], by_layer[l][3]])
	print("PEOPLE SHAPES %s: %d bad poses" % ["ok" if bad == 0 else "CANNOT PASS", bad])
	quit(0 if bad == 0 else 1)

## Which piece of clothing each corner belongs to, for both surfaces of the joined mesh: [[first corner after it, name], ...].
func _owners(body: String, kind: String, look: Dictionary) -> Array:
	var out := [[], []]
	var sums := [0, 0]
	for l: Array in Look.layers(kind, look):
		var k := 1 if str(l[0]).left(4) in ["hair", "bear", "brow", "lash"] else 0
		sums[k] += (Look._part(body, l[0])[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		out[k].append([sums[k], l[0]])
	return out

func _through(model: Node3D, owners: Array, by_layer: Dictionary) -> Array:
	var sk := Look.skeleton_of(model)
	var mi := sk.get_node("Body") as MeshInstance3D
	var anim := model.get_node("AnimationPlayer") as AnimationPlayer
	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var bad := []
	var sets := []
	for i in mi.mesh.get_surface_count():
		var a := mi.mesh.surface_get_arrays(i)
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var pick := PackedInt32Array()
		var t := 0
		while t < ix.size():  # Every fifth triangle, and only edges that are long enough to matter.
			if v[ix[t]].distance_to(v[ix[t + 1]]) > 0.004:
				pick.append_array([ix[t], ix[t + 1]])
			t += 15
		sets.append([v, a[Mesh.ARRAY_BONES], a[Mesh.ARRAY_WEIGHTS], pick])
	for id: String in anim.get_animation_list():
		if id == "RESET":
			continue
		anim.play(id)
		var long := anim.get_animation(id).length
		for k in 4:
			anim.seek(long * (k + 0.5) / 4.0, true)
			var poses: Array[Transform3D] = []
			for j in mi.skin.get_bind_count():
				var bone := mi.skin.get_bind_bone(j)
				if bone < 0:
					bone = sk.find_bone(mi.skin.get_bind_name(j))
				poses.append(sk.get_bone_global_pose(bone) * mi.skin.get_bind_pose(j))
			var hips := sk.get_bone_global_pose(sk.find_bone("hips")).origin
			for n in sets.size():
				var s: Array = sets[n]
				var worst := [id, 0.0, Vector3.ZERO, 0.0]
				var pick: PackedInt32Array = s[3]
				for e in range(0, pick.size(), 2):
					var p := _moved(s, pick[e], poses)
					var q := _moved(s, pick[e + 1], poses)
					var gap := p.distance_to(q)
					var was: float = (s[0] as PackedVector3Array)[pick[e]].distance_to((s[0] as PackedVector3Array)[pick[e + 1]])
					var reach := p.distance_to(hips)
					# A long robe spreads between the knees, so only a real tear counts: many times longer and clearly visible.
					if not p.is_finite() or reach > 1.6 or (gap > was * 5.0 and gap > 0.10):
						var whose := ""
						for o: Array in owners[n]:
							if pick[e] < o[0]:
								whose = o[1]
								break
						var row: Array = by_layer.get_or_add(whose, [0, 0.0, "", Vector3.ZERO])
						row[0] += 1
						if gap > row[1]:
							by_layer[whose] = [row[0], gap, "%s in %s" % [model.get_meta("skeleton").get_meta("body"), id], (s[0] as PackedVector3Array)[pick[e]].snappedf(0.01)]
						if gap / was > worst[1]:
							worst = [id, gap / was, p, reach]
				if worst[1] > 0.0:
					bad.append(worst)
	return bad

func _moved(s: Array, i: int, poses: Array[Transform3D]) -> Vector3:
	var out := Vector3.ZERO
	var bones: PackedInt32Array = s[1]
	var share: PackedFloat32Array = s[2]
	for k in 4:
		var w := share[i * 4 + k]
		if w > 0.0:
			out += (poses[bones[i * 4 + k]] * (s[0] as PackedVector3Array)[i]) * w
	return out
