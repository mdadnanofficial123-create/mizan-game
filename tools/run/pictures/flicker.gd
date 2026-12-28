extends SceneTree
## What flickers: every view is taken eight times while the eye glides 3 cm, and beside it how much each dot of the picture changed (white: much).
## AT is a list of "eye x,y,z,target x,y,z;..." or left out for the known places.
const VIEWS := {"post": [Vector3(-88.2, 1.5, -193.6), Vector3(-90, 0.4, -196)], "post far": [Vector3(-85, 1.6, -188), Vector3(-90, 0.8, -196)],
	"wheat": [Vector3(-60, 1.7, 214), Vector3(-60, 0.5, 170)], "zebra": [Vector3(50, 1.6, 12), Vector3(56, 0, 0)], "road": [Vector3(58, 1.7, 22), Vector3(58, 0.6, -20)]}

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_flicker_%d.json" % OS.get_process_id()
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.5).timeout
	var g := current_scene
	g.city.director.gap = 1e9
	g.hud.visible = false
	g.player.visible = false
	root.get_node("PrayerClock").running = false
	root.get_node("PrayerClock").hour = 10.0
	var cam := Camera3D.new()
	g.add_child(cam)
	cam.fov = 55
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var out := Image.create(1280, 360 * VIEWS.size(), false, Image.FORMAT_RGB8)
	var row := 0
	for name_: String in VIEWS:
		var v: Array = VIEWS[name_]
		g.player.global_position = v[0] + Vector3(0, 0.3, 0)
		cam.current = true
		cam.global_position = v[0]
		cam.look_at(v[1])
		await create_timer(2.5).timeout
		var taken: Array[PackedByteArray] = []
		var im: Image
		for k in 8:
			cam.global_position = v[0] + cam.global_basis.x * 0.004 * k
			await process_frame
			await RenderingServer.frame_post_draw
			im = root.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			im = im.get_region(Rect2i(0, 0, 1280, 720)) if im.get_width() < 1900 else im.get_region(Rect2i(320, 180, 1280, 720))
			var grey: Image = im.duplicate()
			grey.convert(Image.FORMAT_L8)
			taken.append(grey.get_data())
		var change := PackedByteArray()
		change.resize(taken[0].size())
		var sum := 0
		for i in range(0, change.size()):
			var most := 0
			for k in range(1, 7):  # Out and back again within three pictures: that is flicker, not movement.
				var a := taken[k][i] - taken[k - 1][i]
				var b := taken[k][i] - taken[k + 1][i]
				if a * b > 0:
					most = maxi(most, mini(absi(a), absi(b)))
			change[i] = mini(most * 5, 255)
			sum += most
		var seen := Image.create_from_data(1280, 720, false, Image.FORMAT_L8, change)
		seen.convert(Image.FORMAT_RGB8)
		seen.resize(640, 360, Image.INTERPOLATE_LANCZOS)
		im.resize(640, 360, Image.INTERPOLATE_LANCZOS)
		out.blit_rect(im, Rect2i(0, 0, 640, 360), Vector2i(0, row * 360))
		out.blit_rect(seen, Rect2i(0, 0, 640, 360), Vector2i(640, row * 360))
		print("FLICKER %s %.3f" % [name_, float(sum) / change.size()])
		row += 1
	out.save_png(OS.get_environment("OUT"))
	quit()
