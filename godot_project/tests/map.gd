extends SceneTree
## The big map and the small one. godot --path godot_project --resolution 1280x720 -s tests/map.gd    Env: SHOT_DIR takes pictures

const Art := preload("res://scripts/ui/map_art.gd")
var fails := 0

func check(ok: bool, text: String) -> void:
	fails += 0 if ok else 1
	print(("PASS  " if ok else "FAIL  ") + text)

func snap(id: String) -> void:
	for i in 3:
		await process_frame
	if OS.has_environment("SHOT_DIR"):
		root.get_texture().get_image().save_png("%s/map_%s.png" % [OS.get_environment("SHOT_DIR"), id])

func mouse(button: int, at: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.position = at
	e.pressed = down
	root.push_input(e, true)

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_map.json"
	gs.new_life({"gender": "boy"})
	if not OS.has_environment("STORY"):
		gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(5.0).timeout
	var g := current_scene
	if OS.has_environment("STORY"):  # The neighbourhood of the story has a small map that lies still.
		g.hud.city.show()
		await create_timer(0.5).timeout
		check(not g.world.wide and g.hud.city.drawn != "", "the story has its map")
		await snap("story")
		quit(1 if fails else 0)
		return
	g.city.director.gap = 1e9
	var p: CharacterBody3D = g.player
	var m: Control = g.hud.city
	var art := Art.of(g.world)
	check(art.ready and art.ways.get_surface_count() == 1 and art.houses.get_surface_count() == 1 and art.veil.get_surface_count() == 1, "roads, houses and the veil are drawn from the data")
	check(Art.is_open(Vector2(0, 0)) and Art.is_open(Vector2(20, -560)) and not Art.is_open(Vector2(830, -430)), "home and Crescent Heights are open, Glass Bay is not")
	await snap("walking")
	m.show()
	await snap("home")
	var from: float = m.zoom
	var spot := Vector2(300, 200)
	var under: Vector2 = (spot - m.middle()) / m.scale_now()
	mouse(MOUSE_BUTTON_WHEEL_UP, spot, true)
	check(m.zoom > from and ((spot - m.middle()) / m.scale_now()).distance_to(under) < 0.1, "the wheel comes closer and keeps the place under the mouse")
	var was: Vector2 = m.centre
	mouse(MOUSE_BUTTON_LEFT, spot, true)
	var e := InputEventMouseMotion.new()
	e.position = spot + Vector2(80, 40)
	e.relative = Vector2(80, 40)
	root.push_input(e, true)
	mouse(MOUSE_BUTTON_LEFT, spot + Vector2(80, 40), false)
	check(m.centre.distance_to(was - Vector2(80, 40) / m.zoom) < 0.1 and not g.world.places.has("own_mark"), "dragging moves the map and sets no mark")
	m.centre = Vector2(20, -430)
	m.zoom = 0.95
	var to := Vector2(-94, -547)
	mouse(MOUSE_BUTTON_LEFT, m.middle() + to * m.zoom, true)
	mouse(MOUSE_BUTTON_LEFT, m.middle() + to * m.zoom, false)
	check(g.world.places.has("own_mark") and Vector2(g.world.places["own_mark"]["pos"].x, g.world.places["own_mark"]["pos"].z).distance_to(to) < 8.0, "a click in Crescent Heights sets the mark")
	await create_timer(0.6).timeout
	var guide: Node = g.city.guide
	check(guide.path.size() > 12 and guide.left > 540.0 and guide.left < 1100.0, "the way there follows the bends of the roads (%d points, %d m)" % [guide.path.size(), guide.left])
	await snap("crescent")
	m.centre = Vector2(830, -430)
	mouse(MOUSE_BUTTON_LEFT, m.middle() + m.centre * m.zoom, true)
	mouse(MOUSE_BUTTON_LEFT, m.middle() + m.centre * m.zoom, false)
	check(m.said != "" and Vector2(g.world.places["own_mark"]["pos"].x, g.world.places["own_mark"]["pos"].z).distance_to(to) < 8.0, "a click where nobody can go yet says so and keeps the mark")
	m.centre = Vector2(100, -380)
	m.zoom = 2.2
	await snap("close")
	for i in 40:
		mouse(MOUSE_BUTTON_WHEEL_DOWN, Vector2(500, 360), true)
	m.centre = Vector2(-250, 0)
	check(absf(m.zoom - m.least()) < 0.001, "the whole island fits on the screen")
	await snap("island")
	m.hide()
	p.global_position = Vector3(105, 0.1, -330)
	p.yaw = 0.7
	await create_timer(3.0).timeout
	await snap("small_walking")
	g.rides.mode = "drive"
	g.rides.car.speed = 14.0
	for i in 90:
		g.rides.car.speed = 14.0
		g.hud.map._process(1.0 / 60.0)
	check(g.hud.map.reach > 70.0, "the small map shows more at speed (%d m)" % g.hud.map.reach)
	await snap("small_driving")
	g.rides.mode = ""
	print("MAP %d failed" % fails)
	quit(1 if fails else 0)
