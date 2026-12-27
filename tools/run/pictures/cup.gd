extends SceneTree
## Wardrobe and fridge, shut, opening, open, with the player right in front of the doors. Env: OUT (png)
func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState"); gs.save_path = "user://cup.json"; gs.new_life({"gender": "boy"}); gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.0).timeout
	var g := current_scene; g.city.director.gap = 1e9; g.hud.visible = false
	root.get_node("PrayerClock").hour = 10.0
	var cam := Camera3D.new(); g.add_child(cam); cam.fov = 60; cam.physics_interpolation_mode = 2
	var out := Image.create(1920, 1080, false, Image.FORMAT_RGB8); var k := 0
	for id: String in ["wardrobe", "fridge"]:
		var p: Node3D = g.world.props[id]; var c: Vector3 = Vector3(-18.5, 0.02, -19.52) if id == "wardrobe" else Vector3(-11.72, 0.02, -19.42)
		g.player.global_position = c + Vector3(0.1, 0.05, 0.62); g.player.reset_physics_interpolation(); g.player.face(c)
		for s in 3:
			if s == 1: g.props_._swing(p, true) if g.get("props_") else g.get_node("Props")._swing(p, true) if g.has_node("Props") else p.leaves.map(func(l: Node3D) -> void: l.swing(1.0))
			if s == 1:
				for n: Node3D in p.inside: n.visible = true
			for i in ([20, 22, 110][s]): await physics_frame
			if s == 2: print(id, " angles ", p.leaves.map(func(l: Node3D) -> float: return snappedf(l.rotation.y, 0.01)), " player ", g.player.global_position - c)
			g.player.visible = true
			cam.current = true; cam.make_current(); cam.global_position = c + Vector3(-1.1, 1.75, 2.2); cam.look_at(c + Vector3(0, 1.0, 0))
			await process_frame; await process_frame
			var im := root.get_viewport().get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(640, 360)
			out.blit_rect(im, Rect2i(0, 0, 640, 360), Vector2i(k % 3 * 640, k / 3 * 360)); k += 1
	out.crop(1920, 720); out.save_png(OS.get_environment("OUT")); print("DONE"); quit()
