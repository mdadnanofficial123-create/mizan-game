extends SceneTree
## Light figures for people far away: seven outfits, each about 1,000 triangles, with one stride of the recorded walk and a moment of standing baked in.
## <godot> --headless --path godot_project -s ../tools/people_afar.gd      Run it again after the people or their walk were made anew.
## Writes assets/ready/people/afar.bin: {outfit: {"ix", "zone", "tall", "stride", "pace", "frames", "wide", "picture"}}. Read by scripts/world/afar.gd.
const Look := preload("res://scripts/world/character_look.gd")
const Moves := preload("res://scripts/world/moves.gd")
const FRAMES := 16  # Of the walk; one more is standing.
const MOST := 1000  # Triangles.
const WHO := {
	"man": ["adult", {"wear": "shirt", "top": "#808080", "pants": "#404040", "hairstyle": "short", "beard": "short", "face": "a"}],
	"robe": ["adult", {"thobe": "#e0e0e0", "beard": "short", "head": "kufi", "face": "a"}],
	"woman": ["young_adult", {"female": true, "wear": "abaya", "top": "#404060", "scarf": "#e0d0c0", "face": "a"}],
	"elder": ["elder", {"wear": "kurta", "top": "#6b5a45", "head": "kufi", "beard": "short", "face": "a"}],
	"grandmother": ["elder", {"female": true, "wear": "abaya", "top": "#404060", "scarf": "#e0d0c0", "face": "a"}],
	"boy": ["child", {"wear": "tee", "top": "#c2453c", "pants": "#3d4654", "hairstyle": "short", "face": "a"}],
	"girl": ["child", {"female": true, "wear": "abaya", "top": "#b5476a", "scarf": "#f2e3cf", "face": "a"}]}
const PACE := {"man": 1.4, "robe": 1.25, "woman": 1.4, "elder": 0.9, "grandmother": 0.85, "boy": 1.6, "girl": 1.5}

## 0 skin, 1 the upper garment or gown, 2 trousers, 3 scarf, cap or hair, 4 shoes, 5 beard.
func zone(layer: String) -> int:
	for k: Array in [["head_", 0], ["hand", 0], ["arm_", 0], ["shoe", 4], ["sneaker", 4], ["sock", 4], ["wool", 2], ["jeans", 2], ["suit_t", 2], ["scarf", 3], ["kufi", 3], ["hair_", 3], ["beard", 5]]:
		if layer.begins_with(k[0]):
			return k[1]
	for k: String in ["mouth", "lash", "brow", "eye", "glasses", "stick", "calf", "foot"]:
		if layer.begins_with(k):
			return -1
	return 1

func _initialize() -> void:
	await process_frame
	var all := {}
	for id: String in WHO:
		var kind: String = WHO[id][0]
		var look: Dictionary = WHO[id][1]
		var m: Node3D = Look.person(kind, look)
		root.add_child(m)
		await process_frame
		m.get_meta("alive").active = false
		var body := Look.body_name(kind, look)
		# Every layer in its coarsest version, without what lies under other clothes.
		var g := {"list": Look.layers(kind, look).filter(func(l: Array) -> bool: return zone(l[0]) >= 0)}
		Look._lay_out(g)
		var zones := PackedInt32Array()
		for l: Array in g["list"]:
			Look._add_layer(g, body, l, Vector2.ZERO, "a")
			while zones.size() < g["v"].size():
				zones.append(zone(l[0]))
		# Corners in one place count as one, so that the shape can be made simpler.
		var ids := {}
		var first := PackedInt32Array()
		var to := PackedInt32Array()
		var soft := PackedVector3Array()
		for i: int in g["v"].size():
			var key := [g["v"][i].snappedf(0.002), zones[i]]
			if not ids.has(key):
				ids[key] = first.size()
				first.append(i)
				soft.append(Vector3.ZERO)
			to.append(ids[key])
			soft[ids[key]] += g["n"][i]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in first.size():
			st.set_normal(soft[k].normalized())
			st.add_vertex(g["v"][first[k]])
		var ix: PackedInt32Array = g["far"][Look.FAR.size() - 1]
		for i in range(0, ix.size(), 3):
			var t := [to[ix[i]], to[ix[i + 1]], to[ix[i + 2]]]
			if t[0] != t[1] and t[1] != t[2] and t[0] != t[2]:
				for q: int in t:
					st.add_index(q)
		var less := st.generate_lod(1e3, MOST * 3)
		# Only the corners that are still needed.
		var used := {}
		var keep := PackedInt32Array()
		var small := PackedInt32Array()
		for q in less:
			if not used.has(q):
				used[q] = keep.size()
				keep.append(q)
			small.append(used[q])
		var sk := Look.skeleton_of(m)
		var skin: Skin = (sk.get_node("Body") as MeshInstance3D).skin
		var bones := []
		for i in skin.get_bind_count():
			bones.append(skin.get_bind_bone(i) if skin.get_bind_name(i) == &"" else sk.find_bone(skin.get_bind_name(i)))
		var anim: AnimationPlayer = m.get_node("AnimationPlayer")
		anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		var tall := Look.height(m)
		var gait: Array = Moves.gait(tall, PACE[id])
		var long: float = anim.get_animation(gait[0]).length
		var picture := Image.create(keep.size(), (FRAMES + 1) * 2, false, Image.FORMAT_RGBAH)
		for f in FRAMES + 1:
			anim.play(gait[0] if f < FRAMES else "idle", 0.0)
			anim.seek(long * f / FRAMES if f < FRAMES else 0.5, true)
			await process_frame
			var now := []
			for i in bones.size():
				now.append(sk.global_transform * sk.get_bone_global_pose(bones[i]) * skin.get_bind_pose(i))
			for k in keep.size():
				var i := first[keep[k]]
				var p := Vector3.ZERO
				var n := Vector3.ZERO
				for q in 4:
					var w: float = g["w"][i * 4 + q]
					if w > 0.0:
						var tr: Transform3D = now[g["b"][i * 4 + q]]
						p += tr * g["v"][i] * w
						n += tr.basis * soft[keep[k]].normalized() * w
				n = n.normalized()
				picture.set_pixel(k, f * 2, Color(p.x, p.y, p.z))
				picture.set_pixel(k, f * 2 + 1, Color(n.x, n.y, n.z))
		var zone_of := PackedInt32Array()
		for q in keep:
			zone_of.append(zones[first[q]])
		all[id] = {"ix": small, "zone": zone_of, "tall": tall, "pace": PACE[id], "stride": long / float(gait[1]), "frames": FRAMES, "wide": keep.size(), "picture": picture.get_data()}
		print("AFAR %-12s %d triangles, %d corners, %s, one stride %.2f s" % [id, small.size() / 3, keep.size(), gait, all[id]["stride"]])
		m.queue_free()
	var out := FileAccess.open("res://assets/ready/people/afar.bin", FileAccess.WRITE)
	out.store_var(all)
	out.close()
	print("AFAR ", FileAccess.get_file_as_bytes("res://assets/ready/people/afar.bin").size() / 1024, " kB")
	quit()
