extends SceneTree
## Pictures of the planes, the helicopter and the train cars by themselves.
## SHOT_DIR=... [ONLY=jet,train] godot --path godot_project --resolution 1600x900 -s tests/crafts.gd

const Airport := preload("res://scripts/world/airport.gd")
const Rail := preload("res://scripts/world/railway.gd")

func _initialize() -> void:
	await process_frame
	var w := Node3D.new()
	root.add_child(w)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_SKY
	env.environment.sky = Sky.new()
	env.environment.sky.sky_material = ProceduralSkyMaterial.new()
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment.ssao_enabled = true
	w.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 150, 0)
	sun.shadow_enabled = true
	sun.light_energy = 1.2
	w.add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = PlaneMesh.new()
	(floor_mesh.mesh as PlaneMesh).size = Vector2(200, 200)
	var grey := StandardMaterial3D.new()
	grey.albedo_color = Color("6c6e70")
	floor_mesh.material_override = grey
	w.add_child(floor_mesh)
	var eye := Camera3D.new()
	eye.fov = 40.0
	w.add_child(eye)
	eye.make_current()
	var train := func() -> Node3D:
		var n := Node3D.new()
		for i in 3:
			var c := Rail.car(n, 1 - i)
			if c.get_parent() == null:
				n.add_child(c)
			c.position.z = (1 - i) * Rail.CAR
		(n.find_child("Door1", true, false) as Node3D).position.z += 1.35
		return n
	var makes := {"jet": func() -> Node3D: return Airport.plane("jet", Color("2f6f7a")), "small": func() -> Node3D: return Airport.plane("small", Color("c23b2e")), "heli": func() -> Node3D: return Airport.heli(Color("e0a52e")), "train": train}
	# Where the eye stands and what it looks at.
	var views := {"jet": [[Vector3(17, 5, 22), Vector3(0, 2.4, 0)], [Vector3(-20, 9, -20), Vector3(0, 2.6, -1)], [Vector3(6.5, 2.4, 14.5), Vector3(1.0, 2.2, 7)], [Vector3(10, 1.7, 8.5), Vector3(4, 1.4, 1)]],
		"small": [[Vector3(6, 2.6, 7.5), Vector3(0, 1.3, 0)], [Vector3(-7, 3.4, -6.5), Vector3(0, 1.3, -.6)], [Vector3(3.0, 1.9, 2.4), Vector3(0, 1.5, 0.2)]],
		"heli": [[Vector3(6, 2.6, 7.0), Vector3(0, 1.5, -.6)], [Vector3(-7, 3.2, -8), Vector3(0, 1.6, -1.2)], [Vector3(2.8, 1.9, 3.6), Vector3(0, 1.5, 0.4)]],
		"train": [[Vector3(10, 3.4, 27), Vector3(0, 1.4, 10)], [Vector3(9, 2.6, 6), Vector3(0, 1.4, 1)], [Vector3(-9, 5.5, -26), Vector3(0, 1.5, -8)], [Vector3(0.1, 2.0, 4.9), Vector3(-0.2, 1.4, -5)], [Vector3(0.0, 2.1, 16.6), Vector3(0, 1.9, 30)]]}
	var only := OS.get_environment("ONLY").split(",", false)
	for id: String in makes:
		if not only.is_empty() and not id in only:
			continue
		var n: Node3D = makes[id].call()
		if n.get_parent() == null:
			w.add_child(n)
		var count := 0
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			for k in mi.mesh.get_surface_count():
				count += int((mi.mesh.surface_get_arrays(k)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3.0)
		print("%s: %d triangles" % [id, count])
		for i: int in views[id].size():
			eye.position = views[id][i][0]
			eye.look_at(views[id][i][1])
			for f in 4:
				await process_frame
			root.get_texture().get_image().save_png("%s/craft_%s_%d.png" % [OS.get_environment("SHOT_DIR"), id, i])
		n.queue_free()
		await process_frame
	quit()
