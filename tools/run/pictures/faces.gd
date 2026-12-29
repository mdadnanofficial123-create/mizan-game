extends SceneTree
## Faces and shoulders from close by: beards of every kind and colour, apron straps. OUT=<picture>. A row for each person: front, half side, side, from above behind.
const Look := preload("res://scripts/world/character_look.gd")
func _initialize() -> void:
	await process_frame
	var w := Node3D.new()
	root.add_child(w)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("9fb0bd")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("c8d4e0")
	env.environment.ambient_light_energy = 0.7
	w.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.5, 0)
	sun.shadow_enabled = true
	w.add_child(sun)
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.fov = 24
	cam.current = true
	var who := [["adult", {"wear": "shirt", "top": "#3f5d7a", "pants": "#2f3640", "beard": "short", "kufi": "#f4efe4"}], ["adult", {"wear": "shirt", "top": "#6b7f4a", "beard": "stubble", "apron": "#f1eee6"}], ["adult", {"wear": "kurta", "top": "#8a5a3c", "beard": "full", "apron": "#f1eee6"}],
		["young_adult", {"wear": "tee", "top": "#8a5a3c", "beard": "short", "apron": "#f1eee6"}], ["elder", {"wear": "shirt", "top": "#6b7f4a", "apron": "#f1eee6"}], ["adult", {"female": true, "wear": "shirt", "top": "#7a5a9a", "apron": "#38424f"}]]
	var out := Image.create(4 * 320, who.size() * 300, false, Image.FORMAT_RGB8)
	for r in who.size():
		var m: Node3D = Look.person(who[r][0], who[r][1])
		w.add_child(m)
		for i in 12:
			await process_frame
		var sk := Look.skeleton_of(m)
		var head: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("head")).origin
		for c in 4:
			var mid := head + Vector3(0, 0.03 if c < 2 else -0.12, 0)
			cam.position = mid + ([Vector3(0, 0, 1.0), Vector3(0.7, 0.0, 0.75), Vector3(1.5, 0.2, 0.3), Vector3(-0.35, 0.75, -1.15)][c] as Vector3)
			cam.look_at(mid)
			for i in 12:
				await process_frame
			var im := root.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			im.resize(320, 300, Image.INTERPOLATE_LANCZOS)
			out.blit_rect(im, Rect2i(0, 0, 320, 300), Vector2i(c * 320, r * 300))
		m.queue_free()
	out.save_png(OS.get_environment("OUT"))
	quit()
