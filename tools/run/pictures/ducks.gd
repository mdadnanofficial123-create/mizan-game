extends SceneTree
## The duck, the drake and the washing by themselves, large. OUT=<file.png>
const Things := preload("res://scripts/world/things.gd")

func _initialize() -> void:
	await process_frame
	var w := Node3D.new()
	root.add_child(w)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("5f8fa0")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("c8d4e0")
	env.environment.ambient_light_energy = 0.6
	w.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.6, 0)
	sun.shadow_enabled = true
	w.add_child(sun)
	var x := -0.6
	for a: Array in [["duck", 0, 1.3], ["duck", 1, 1.9], ["drake", 0, 1.3], ["drake", 0, 0.4]]:
		var n := Things.whole(a[0], Things.kinds(a[0])[a[1]])
		n.position = Vector3(x, 0, 0)
		n.rotation.y = a[2]
		w.add_child(n)
		x += 0.45
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.fov = 40
	cam.global_position = Vector3(0.1, 0.45, 1.5)
	cam.look_at(Vector3(0.1, 0.06, 0))
	cam.current = true
	for i in 10:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("OUT"))
	quit()
