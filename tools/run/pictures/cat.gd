extends SceneTree
## A cat from close by: standing, walking, sitting, eating, and all four colours. OUT=<file.png>
const Cat := preload("res://scripts/world/cat.gd")

func _initialize() -> void:
	await process_frame
	var w := Node3D.new()
	root.add_child(w)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("8fa3ab")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.5
	w.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.7, 0)
	sun.shadow_enabled = true
	w.add_child(sun)
	var floor_ := MeshInstance3D.new()
	floor_.mesh = PlaneMesh.new()
	floor_.mesh.size = Vector2(8, 8)
	w.add_child(floor_)
	var cam := Camera3D.new()
	cam.fov = 30
	w.add_child(cam)
	var out := Image.create(640 * 4, 360 * 3, false, Image.FORMAT_RGB8)
	for i in 12:
		var c := Cat.new()
		c.setup(Vector3.ZERO, [0, 0, 0, 0, 1, 2, 0, 0, 3, 0, 0, 1][i])
		w.add_child(c)
		c.set_physics_process(false)
		c.time = 1.0
		c.pace = 0.55 if i in [1, 2, 3, 4, 9] else 0.0
		c.stride = [0.0, 0.0, 0.25, 0.55, 0.8, 0.0, 0.0, 0.0, 0.0, 0.4, 0.0, 0.0][i]
		c._pose(0.0, 0.0, 0.0)
		for k in 90:
			c._pose(0.0 if c.pace > 0.0 else 0.02, 1.0 if i in [5, 6, 10] else 0.0, 1.0 if i in [7, 8] else 0.0)
		cam.position = [Vector3(1.35, 0.35, 0.02), Vector3(1.35, 0.35, 0.02), Vector3(1.35, 0.35, 0.02), Vector3(1.35, 0.35, 0.02), Vector3(0.95, 0.45, 0.95), Vector3(1.35, 0.35, 0.02), Vector3(0.75, 0.4, 1.1), Vector3(1.35, 0.35, 0.02), Vector3(0.8, 0.45, 1.05), Vector3(-0.7, 0.55, -1.1), Vector3(0.12, 0.33, 0.85), Vector3(0.45, 0.45, 0.75)][i]
		cam.look_at(Vector3(0, 0.17 if i != 10 else 0.27, 0.02))
		for k in 6:
			await process_frame
		await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		im.resize(640, 360)
		out.blit_rect(im, Rect2i(0, 0, 640, 360), Vector2i(i % 4 * 640, i / 4 * 360))
		c.queue_free()
	out.save_png(OS.get_environment("OUT"))
	quit()
