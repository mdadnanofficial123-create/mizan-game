extends SceneTree
## Pictures of every plant by itself: all forms of a kind side by side, near, in the middle and far.
## SHOT_DIR=... [ONLY=olive,pine] [NIGHT=1] [LEVELS=near,mid,far] godot --path godot_project --resolution 1280x720 -s tests/plants.gd

const Flora := preload("res://scripts/world/flora.gd")

func _initialize() -> void:
	await process_frame
	var night := OS.has_environment("NIGHT")
	var w := Node3D.new()
	root.add_child(w)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_SKY
	env.environment.sky = Sky.new()
	env.environment.sky.sky_material = ProceduralSkyMaterial.new()
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment.ssao_enabled = true
	env.environment.background_energy_multiplier = 0.06 if night else 1.0
	w.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-46, 35, 0)
	sun.shadow_enabled = true
	sun.light_energy = 0.12 if night else 1.3
	sun.light_color = Color("a9bde0") if night else Color("fff4e2")
	sun.directional_shadow_max_distance = 170.0
	w.add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = PlaneMesh.new()
	(floor_mesh.mesh as PlaneMesh).size = Vector2(900, 900)
	var green := StandardMaterial3D.new()
	green.albedo_color = Color("7f8a5e")
	floor_mesh.material_override = green
	w.add_child(floor_mesh)
	var eye := Camera3D.new()
	eye.fov = 45.0
	eye.far = 900.0
	w.add_child(eye)
	eye.make_current()
	var only := OS.get_environment("ONLY").split(",", false)
	var levels := OS.get_environment("LEVELS").split(",", false) if OS.has_environment("LEVELS") else PackedStringArray(["near"])
	for kind: String in Flora.KINDS:
		if kind == "grass" or not (only.is_empty() or kind in only):
			continue
		var forms: Array = Flora.meshes(kind)
		var box := AABB()
		for f: Array in forms:
			box = box.merge((f[0] as Mesh).get_aabb())
		var step := maxf(box.size.x, box.size.z) * 1.05
		var said := []
		for i in forms.size():
			Flora.stand(w, Vector3((i - (forms.size() - 1) / 2.0) * step, 0, 0), kind, i, Basis(Vector3.UP, i * 0.8))
			var count := []
			for m: Mesh in forms[i]:
				count.append(int(m.get_faces().size() / 3.0))
			said.append(count)
		print("%s: triangles %s, %.1f m high" % [kind, said, box.end.y])
		var wide := maxf(step * forms.size(), box.size.y * 1.6)
		for level in levels:
			var far := {"near": wide * 0.86, "mid": Flora.reach(kind).x + 6.0, "far": Flora.reach(kind).y + 8.0}[level] as float
			eye.fov = clampf(rad_to_deg(2.0 * atan(wide * 0.36 / far)), 2.0, 60.0)
			eye.position = Vector3(0, box.size.y * 0.5 + far * 0.10, far)
			eye.look_at(Vector3(0, box.end.y * 0.5, 0))
			for f in 5:
				await process_frame
			root.get_texture().get_image().save_png("%s/plant_%s_%s%s.png" % [OS.get_environment("SHOT_DIR"), kind, level, "_night" if night else ""])
		for n in w.get_children():
			if n.get_child_count() > 0 and n.get_child(0).has_meta("keep"):
				n.queue_free()
		await process_frame
	quit()
