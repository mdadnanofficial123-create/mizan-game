extends SceneTree
## Looks for flicker and other faults all over the city: stands at many places, stops the world, and glides the camera a little.
## What jumps back and forth is flicker. tests/tour.py ranks the places and shows the worst ones close up.
## godot --path godot_project --resolution 1280x720 --fixed-fps 60 --disable-vsync -s tests/tour.gd    Env: SHOT_DIR, TAG, HOUR, PART and PARTS (shares the places out), STEP (metres between places, default 48), AT ("x,z,yaw;x,z,yaw": only these)

const REACH := 200.0
const FRAMES := 8

func _initialize() -> void:
	await process_frame
	var part := int(OS.get_environment("PART"))
	var parts := maxi(1, int(OS.get_environment("PARTS")))
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_tour%d.json" % part
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(3.0).timeout
	var g := current_scene
	g.city.director.gap = 1e9
	g.hud.visible = false
	g.player.model.visible = false
	var clock := root.get_node("PrayerClock")
	clock.hour = float(OS.get_environment("HOUR")) if OS.has_environment("HOUR") else 10.0
	clock.running = false
	var cam := Camera3D.new()
	g.add_child(cam)
	cam.far = 1500.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var name_ := "%s/tour_%s_%d" % [OS.get_environment("SHOT_DIR"), OS.get_environment("TAG"), part]
	var out := FileAccess.open(name_ + ".raw", FileAccess.WRITE)
	var list := []
	var space: PhysicsDirectSpaceState3D = g.get_world_3d().direct_space_state
	var i := -1
	for v: Vector3 in _places():
		i += 1
		if i % parts != part:
			continue
		paused = false
		g.player.global_position = Vector3(v.x, 0.3, v.z)
		await create_timer(0.7).timeout
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(v.x, 60.0, v.z), Vector3(v.x, -5.0, v.z), 0xffffffff, [g.player.get_rid()]))
		if hit.is_empty() or hit["position"].y > 0.6:  # A roof or a tree: nobody stands there.
			continue
		cam.global_position = Vector3(v.x, hit["position"].y + 1.7, v.z)
		cam.rotation = Vector3(0.02, v.y, 0.0)
		cam.make_current()
		paused = true
		for f in 4:
			await process_frame
		var way := -cam.global_basis.z * 0.006 + cam.global_basis.x * 0.004
		for f in FRAMES:
			cam.global_position += way
			await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image()
			if f == 2:
				im.convert(Image.FORMAT_RGB8)
				im.save_jpg("%s_%d.jpg" % [name_, i], 0.9)
			im.convert(Image.FORMAT_L8)
			out.store_buffer(im.get_data())
		list.append([i, v.x, v.z, v.y])
	out.close()
	var about := FileAccess.open(name_ + ".json", FileAccess.WRITE)
	about.store_string(JSON.stringify(list))
	about.close()
	print("TOUR part %d: %d places" % [part, list.size()])
	paused = false
	quit()

## x, direction, z.
func _places() -> Array[Vector3]:
	var all: Array[Vector3] = []
	if OS.has_environment("AT"):
		for s: String in OS.get_environment("AT").split(";"):
			var v := s.split_floats(",")
			all.append(Vector3(v[0], v[2], v[1]))
		return all
	var step := float(OS.get_environment("STEP")) if OS.has_environment("STEP") else 48.0
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	var x := -REACH
	while x <= REACH:
		var z := -REACH
		while z <= REACH:
			all.append(Vector3(x + dice.randf_range(-6, 6), dice.randf() * TAU, z + dice.randf_range(-6, 6)))
			z += step
		x += step
	return all
