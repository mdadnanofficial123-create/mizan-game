extends SceneTree
## The wardrobe, the fridge and the stove as the player sees them, and the umbrella and torch in the hand. OUT=<file.png>, one sheet of six.
const W := 960
const H := 540
var g: Node
var gs: Node
var out: Image
var k := 0

func wait(s: float) -> void:
	await create_timer(s).timeout

func snap() -> void:
	await process_frame
	var im := root.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	im.resize(W, H, Image.INTERPOLATE_LANCZOS)
	out.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(k % 2 * W, k / 2 * H))
	k += 1

func focus(skin: String, i: int) -> void:
	var b: Array = g.sheet.skins[skin].find_children("*", "Button", true, false)
	if i < b.size():
		b[i].grab_focus()

func _initialize() -> void:
	await process_frame
	out = Image.create(2 * W, 4 * H, false, Image.FORMAT_RGB8)
	gs = root.get_node("GameState")
	gs.save_path = "user://test_shelves_%d.json" % OS.get_process_id()
	gs.start_exploring(OS.get_environment("BODY") if OS.has_environment("BODY") else "boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await wait(4.0)
	g = current_scene
	g.city.director.gap = 1e9
	var p: CharacterBody3D = g.player
	var w: Node3D = g.world.props["wardrobe"]
	p.global_position = w.global_position + w.global_basis.z.normalized() * 1.0 + Vector3(0, 0.1, 0)
	p.model.rotation.y = w.global_rotation.y + PI
	await wait(0.8)
	g.clothes.change()
	await wait(0.8)
	await snap()
	focus("wardrobe", 1)
	await wait(0.6)
	await snap()
	g.sheet.choose(-1)
	await wait(0.6)
	var store: Array = g.city.bag.list("store")
	store.clear()
	for s: Array in [["milk", 1, 2], ["eggs", 4, 1], ["tomato", 3, 3], ["onion", 2, 1], ["apple", 5, 2], ["lentils", 1, 0], ["spices", 1, 0], ["rice", 2, 0], ["honey", 1, 0], ["lentil_soup", 2, 1], ["bread", 1, 6], ["cheese", 1, 1], ["chicken", 1, 1], ["oil", 1, 0]]:
		store.append([s[0], s[1], gs.day - s[2]])
	g.city.bag.add("orange", 2)
	for id: String in ["fridge", "stove"]:
		var f: Node3D = g.world.props[id]
		p.global_position = f.global_position + f.global_basis.z.normalized() * 1.1 + Vector3(0, 0.1, 0)
		p.yaw = f.global_rotation.y
		await wait(0.5)
		g._guard(g.city.kitchen.fridge if id == "fridge" else g.city.kitchen.cook)
		await wait(1.2)
		focus(id, 1 if id == "fridge" else 6)
		await wait(0.6)
		await snap()
		if id == "fridge":
			g.sheet.choose(0)
			await wait(0.6)
			await snap()
			g.sheet.choose(-1)
			await wait(0.3)
		g.sheet.choose(-1)
		await wait(0.6)
	root.get_node("PrayerClock").hour = 10.0
	p.global_position = Vector3(0, 0.1, 62)
	g.city.bag.add("umbrella")
	g.city.bag.add("torch")
	g.city.arms.take_up("umbrella")
	await wait(0.8)
	await snap()
	g.city.arms.handle()
	await wait(0.8)
	await snap()
	root.get_node("PrayerClock").hour = 22.5
	g.city.arms.take_up("torch")
	g.city.arms.handle()
	await wait(1.5)
	await snap()
	out.save_png(OS.get_environment("OUT"))
	print("DONE ", k)
	quit()
