extends SceneTree
## Pictures for the things of homes and offices, in one sheet: OUT=<file.png> WHAT=models|rooms|others
var Joinery: GDScript
var Interiors: GDScript
const W := 480
const H := 300
var out: Image
var k := 0
var cam: Camera3D

func shot(columns: int) -> void:
	cam.current = true
	for i in 4:
		await process_frame
	var im := root.get_viewport().get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	im.resize(W, H, Image.INTERPOLATE_LANCZOS)
	out.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(k % columns * W, k / columns * H))
	k += 1

func _initialize() -> void:
	await process_frame  # The scripts need the autoloads, so they are loaded after them.
	Joinery = load("res://scripts/world/joinery.gd")
	Interiors = load("res://scripts/world/interiors.gd")
	cam = Camera3D.new()
	cam.physics_interpolation_mode = 2
	var what := OS.get_environment("WHAT")
	if what == "models":
		await models()
	else:
		await rooms(what)
	out.crop(4 * W, ceili(k / 4.0) * H)
	out.save_png(OS.get_environment("OUT"))
	print("DONE ", k)
	quit()

func models() -> void:
	out = Image.create(4 * W, 12 * H, false, Image.FORMAT_RGB8)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("9aa3a8")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.55
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.6, 0)
	root.add_child(sun)
	root.add_child(cam)
	cam.fov = 32
	var a := Color("a57a52")
	var b := Color("8c3b3b")
	var sets := [["*novel", "*thick_book", "*fruit_bowl", "*flower_vase", "*table_lamp", "*desk_lamp"], ["*painted_hills", "*painted_sea"], ["*painted_flowers", "*painted_stars"], ["*toaster", "*microwave", "*kitchen_jar", "*telephone", "*desk_bell", "*stapler"], ["*monitor", "*keyboard", "*computer_mouse", "*papers", "*folder"], ["*broken_pot"],
		["drinks_fridge", "bookcase", "coat_rack", "speaker", "trash_bin"], ["^lantern", "^crown", "^dome"], ["curtains", "window_frame", "text_frame"], ["rug", "prayer_rug", "doormat"], ["hood", "television"], ["wall_clock", "clock_hour", "light_switch", "wall_mirror", "towel_rail"], ["shower", "drain", "money_tin", "plant_pot", "tile_panel"], ["rack", "door_leaf1", "door_leaf2", "door_handle"], ["small_table", "writing_table"], ["reading_table"], ["wheelchair", "trolley"], ["barber_station", "barber_chair"], ["quran_case", "rehal", "shoe_rack"], ["slide"], ["skirting", "cornice", "ceiling_rose", "chair_rail", "wall_panel"]]
	for list: Array in sets:
		var all := Node3D.new()
		root.add_child(all)
		var x := 0.0
		var whole := AABB()
		for id: String in list:
			var n := Node3D.new()
			all.add_child(n)
			if id[0] == "*":
				Interiors.single(n, id.substr(1), Transform3D())
			elif id[0] == "^":
				Joinery.pendant(n, 0.4, id.substr(1))
			else:
				var draft: Node3D = Joinery.stamp(n, "show " + id, Vector3(0, 0.3, 0), 0.0, func(q: Node3D) -> void: load("res://scripts/world/indoor.gd").model(q, id, [a, b, Color("33506e")]))
				draft.position.y = 0.0
			var box := AABB()
			var first := true
			for g: GeometryInstance3D in n.find_children("*", "GeometryInstance3D", true, false):
				var bb := g.global_transform * g.get_aabb()
				box = bb if first else box.merge(bb)
				first = false
			n.position.x = x - box.position.x
			var at := AABB(box.position + n.position, box.size)
			whole = at if x == 0.0 else whole.merge(at)
			x += box.size.x + 0.05 * maxf(1.0, box.size.x)
		var flat := whole.size.y < 0.15 * whole.size.x and whole.size.z > whole.size.y * 3.0
		var far := maxf(whole.size.x / 1.6, maxf(whole.size.y, whole.size.z * (0.8 if flat else 0.4))) * 2.1 + whole.size.z * 0.5
		var mid := whole.get_center()
		cam.position = mid + (Vector3(0.1, 0.9, 0.6) if flat else Vector3(0.28, 0.25, 1.0)).normalized() * far
		cam.look_at(mid)
		await shot(4)
		all.free()

func rooms(what: String) -> void:
	out = Image.create(4 * W, 5 * H, false, Image.FORMAT_RGB8)
	var gs := root.get_node("GameState")
	gs.save_path = "user://homes_%s.json" % what
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.0).timeout
	var g := current_scene
	g.city.director.gap = 1e9
	g.hud.visible = false
	root.get_node("PrayerClock").hour = 10.0
	g.add_child(cam)
	cam.fov = 70
	g.player.visible = false
	var views := []
	if what == "rooms":
		views = [[Vector3(-14.5, 1.7, -9.9), Vector3(-18.5, 0.9, -13.8)], [Vector3(-20.5, 1.7, -14.0), Vector3(-16.5, 0.9, -9.4)], [Vector3(-17.4, 1.5, -11.3), Vector3(-17.4, 0.5, -13.6)], [Vector3(-20.6, 1.7, -9.8), Vector3(-23.5, 0.8, -13.5)], [Vector3(-18.6, 1.7, -15.2), Vector3(-23.5, 0.6, -19.2)], [Vector3(-21.0, 1.5, -18.2), Vector3(-21.0, 0.8, -19.6)], [Vector3(-22.3, 1.6, -16.3), Vector3(-24.9, 0.9, -14.9)], [Vector3(-12.0, 1.8, -16.0), Vector3(-16.0, 0.9, -19.5)],
			[Vector3(-14.9, 1.6, -18.2), Vector3(-14.4, 1.0, -19.6)], [Vector3(-13.8, 1.7, -15.2), Vector3(-15.9, 0.8, -16.7)], [Vector3(-10.6, 1.8, -16.2), Vector3(-7.8, 0.8, -19.4)], [Vector3(-7.6, 1.7, -19.0), Vector3(-10.2, 0.9, -15.9)], [Vector3(-13.0, 1.6, -12.6), Vector3(-11.1, 1.8, -12.6)], [Vector3(11.2, 1.6, 9.6), Vector3(8.4, 1.0, 9.6)], [Vector3(14.6, 1.7, 9.0), Vector3(16.1, 1.0, 10.2)]]
	else:
		var i := 0
		for id: String in g.world.homes:
			var h: Dictionary = g.world.homes[id]
			var r: Rect2 = h["rect"]
			var c := Vector3(r.get_center().x, 0, r.get_center().y)
			var d: Vector3 = h["in"]
			var c2: Vector3 = h["chest"]
			views.append([d + Vector3(0, 1.6, 0), h["guest"].lerp(c, 0.6) + Vector3(0, 0.6, 0)])
			views.append([c2.lerp(c, 0.55) + Vector3(0, 1.7, 0), c2 + Vector3(0, 0.6, 0)])
			i += 1
			if i == 3:
				break
		for id: String in g.world.venues:
			var v: Dictionary = g.world.venues[id]
			if v["kind"] in ["office", "books", "station", "class", "clinic", "garage", "cafe", "shop"] and g.world.is_indoors(v["at"]):
				if views.any(func(q: Array) -> bool: return q.size() > 2 and q[2] == v["kind"]):
					continue
				var away: Vector3 = (v["door"] - v["at"]).normalized()
				var side := away.cross(Vector3.UP)
				views.append([v["at"] + away * 1.6 + side * 1.6 + Vector3(0, 1.7, 0), v["at"] - away * 1.6 - side * 1.6 + Vector3(0, 0.8, 0), v["kind"]])
	for v: Array in views:
		g.player.global_position = Vector3(v[0].x, 0.05, v[0].z)
		cam.global_position = v[0]
		cam.look_at(v[1])
		for i in 30:
			await physics_frame
		await shot(4)
