extends SceneTree
## Pictures of the pieces of the street: by themselves, or in the city by day and by night.
## SHOT_DIR=... [PIECES=lamp,signal or all] [HOUR=21] [ONLY=home,old] [TAG=x] godot --path godot_project --resolution 1280x720 -s tests/streets.gd

const StreetKit := preload("res://scripts/world/street_kit.gd")
const VIEWS := {"lamp": [Vector3(1.0, 1.7, 26), Vector3(4.5, 3.0, 14)], "junction": [Vector3(-1.2, 1.8, 16), Vector3(1.0, 2.6, 0)], "signal": [Vector3(-1.5, 1.9, 13.0), Vector3(-4.2, 3.6, 6.4)], "signal_near": [Vector3(-2.6, 2.6, -9.6), Vector3(-4.1, 2.9, -6.7)],
	"corner": [Vector3(-8.2, 2.0, 7.2), Vector3(-3.6, 0.0, 3.8)], "kerb": [Vector3(-5.4, 1.1, 25.5), Vector3(-3.4, 0.0, 21.5)], "road": [Vector3(0, 2.2, 38), Vector3(0, 0.0, 14)], "names": [Vector3(6.6, 2.0, -7.6), Vector3(4.2, 2.5, -4.2)], "stop": [Vector3(18.5, 1.8, 1.0), Vector3(12.0, 1.3, 5.6)],
	"high": [Vector3(1, 11, 24), Vector3(0, 0, 6)], "far": [Vector3(0, 2.0, -34), Vector3(0, 2.0, 40)], "old": [Vector3(-88, 1.8, -112), Vector3(-94, 2.6, -140)], "alley": [Vector3(-148, 1.7, -166), Vector3(-148, 1.2, -190)], "alley2": [Vector3(-161, 1.7, -122), Vector3(-161, 1.2, -145)], "works": [Vector3(206, 1.8, 70), Vector3(209, 4.0, 40)], "mill": [Vector3(-80, 1.8, 221), Vector3(-50, 3.5, 219)],
	"market": [Vector3(55, 1.8, 43), Vector3(75, 1.5, 38)], "downtown": [Vector3(118, 1.8, -86), Vector3(150, 3.0, -90)], "plaza": [Vector3(42.5, 1.7, -14), Vector3(50, 0.6, -20)], "tree": [Vector3(52, 1.6, -17), Vector3(50.0, 0.1, -19.5)]}

func _initialize() -> void:
	await process_frame
	if OS.has_environment("PIECES"):
		await _alone()
	else:
		await _city()
	quit()

func _save(id: String) -> void:
	for i in 3:
		await process_frame
	root.get_texture().get_image().save_png("%s/street_%s%s.png" % [OS.get_environment("SHOT_DIR"), id, OS.get_environment("TAG")])

func _city() -> void:
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_streets.json"
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.0).timeout
	var g := current_scene
	g.city.director.gap = 1e9
	g.hud.visible = false
	g.player.model.visible = false
	root.get_node("PrayerClock").hour = float(OS.get_environment("HOUR")) if OS.has_environment("HOUR") else 9.5
	var cam := Camera3D.new()
	g.add_child(cam)
	cam.far = 1500
	var only := OS.get_environment("ONLY").split(",", false)
	for id: String in VIEWS:
		if not only.is_empty() and not id in only:
			continue
		g.player.global_position = Vector3(VIEWS[id][0].x, 0.1, VIEWS[id][0].z)
		cam.make_current()
		cam.global_position = VIEWS[id][0]
		cam.look_at(VIEWS[id][1])
		await create_timer(0.8).timeout
		cam.make_current()
		await _save(id)

func _alone() -> void:
	var w := Node3D.new()
	root.add_child(w)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_SKY
	env.environment.sky = Sky.new()
	env.environment.sky.sky_material = ProceduralSkyMaterial.new()
	env.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment.ssao_enabled = true
	w.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 30, 0)
	sun.shadow_enabled = true
	sun.light_energy = 1.3
	w.add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = PlaneMesh.new()
	(floor_mesh.mesh as PlaneMesh).size = Vector2(200, 200)
	var grey := StandardMaterial3D.new()
	grey.albedo_color = Color("6c6e70")
	floor_mesh.material_override = grey
	w.add_child(floor_mesh)
	var eye := Camera3D.new()
	eye.fov = 36.0
	w.add_child(eye)
	eye.make_current()
	var ids := Array(OS.get_environment("PIECES").split(","))
	if ids == ["all"]:
		ids = Array(DirAccess.get_files_at("res://assets/ready/streets")).filter(func(f: String) -> bool: return f.ends_with(".glb")).map(func(f: String) -> String: return f.get_basename())
	for id: String in ids:
		var n := Node3D.new()
		w.add_child(n)
		for mi in StreetKit.piece(n, id):
			var i: int = ["red", "amber", "green", "dont", "walk"].find(String(mi.name))
			if i >= 0:
				mi.material_override = StreetKit.lens(i, i in [0, 4])
		var box := AABB()
		var count := [0, 0]
		for part: String in StreetKit.parts(id):
			for lod in 2:
				var mesh: Mesh = StreetKit.parts(id)[part][lod]
				box = box.merge(mesh.get_aabb())
				count[lod] += mesh.get_faces().size() / 3
		print("%s: %d triangles close, %d far, %s" % [id, count[0], count[1], box])
		var simple := Node3D.new()  # The simple version beside it.
		w.add_child(simple)
		simple.position.x = box.size.x + 0.6
		for part: String in StreetKit.parts(id):
			Kit_put(simple, StreetKit.parts(id)[part][1], StreetKit.coat(part))
		var mid := box.get_center() + Vector3(simple.position.x / 2.0, 0, 0)
		var far := maxf(box.size.y * 1.1, (box.size.x * 2.0 + 0.6) * 0.62) + 0.6
		var views := {"a": [mid + Vector3(0.35, 0.25, 1.0).normalized() * far * 1.6, mid], "b": [mid + Vector3(-0.6, 0.35, -1.0).normalized() * far * 1.6, mid]}
		if box.size.y > 2.0:
			var top := Vector3(box.get_center().x, box.end.y - 0.55, box.get_center().z)
			views["c"] = [top + Vector3(1.6, 0.4, 2.6), top]
			views["d"] = [Vector3(1.0, 1.0, 1.7), Vector3(0, 0.45, 0)]
			views["e"] = [top + Vector3(-1.8, -1.3, 1.9), top]
		for v: String in views:
			eye.position = views[v][0]
			eye.look_at(views[v][1])
			await create_timer(0.1).timeout
			await _save("%s_%s" % [id, v])
		n.free()
		simple.free()

func Kit_put(parent: Node3D, mesh: Mesh, m: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	parent.add_child(mi)
