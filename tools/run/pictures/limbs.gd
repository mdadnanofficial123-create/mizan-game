extends SceneTree
## Legs and flaps of the aeroplanes, from in and half to out. Env: OUT (folder/name.jpg).
const W := 480
const H := 300

func _initialize() -> void:
	await process_frame
	var Airport: GDScript = load("res://scripts/world/airport.gd")
	var world := Node3D.new()
	root.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.5, 0.7, 0)
	world.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("9fb6c4")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("c9d2d8")
	env.environment.ambient_light_energy = 0.7
	world.add_child(env)
	var cam := Camera3D.new()
	cam.fov = 40
	world.add_child(cam)
	cam.make_current()
	var cells := []
	for k: Array in [["jet", Vector3(9, 0.2, 9), Vector3(0, 1.4, 1)], ["jet", Vector3(13, 4.0, -13), Vector3(3.5, 1.6, -1)], ["jet", Vector3(0, -7, 4), Vector3(0, 1, 2.5)], ["small", Vector3(5, 1.4, -5), Vector3(1, 1.9, 0)]]:
		var n: Node3D = Airport.plane(k[0], Color("2f6f7a"))
		world.add_child(n)
		for s: Vector2 in [Vector2(1, 0), Vector2(0.5, 0.5), Vector2(0.15, 1), Vector2(0, 0)]:
			Airport.pose_craft(n, s.x, s.y)
			cam.position = k[1]
			cam.look_at(k[2], Vector3.UP if absf((k[1] as Vector3).x) > 0.1 else Vector3.BACK)
			await process_frame
			await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			im.resize(W, int(W * 9 / 16.0), Image.INTERPOLATE_LANCZOS)
			cells.append(im)
		n.queue_free()
	var h := int(W * 9 / 16.0)
	var all := Image.create(W * 4, h * 4, false, Image.FORMAT_RGB8)
	for i in cells.size():
		all.blit_rect(cells[i], Rect2i(0, 0, W, h), Vector2i(i % 4 * W, i / 4 * h))
	all.save_jpg(OS.get_environment("OUT"), 0.88)
	quit()
