extends Node
## What you know of the city: places found, viewpoints, your own mark on the map, taxis, and
## prayer places in the districts.

const Kit := preload("res://scripts/world/kit.gd")
const Masjid := preload("res://scripts/world/masjid.gd")
const Rooms := preload("res://scripts/world/rooms.gd")
const VIEWS := {"summit": [Vector3(0, 0, 288), "the top of the hill"], "old_roofs": [Vector3(-148, 0, -115.5), "the roofs of the Old Quarter"], "works_roof": [Vector3(110, 0, 66), "the warehouse roof"], "home_roof": [Vector3(-83, 0, 27), "the roof by the small houses"]}

var game: Node3D
var known: Dictionary:
	get: return GameState.city.get_or_add("known", {})
var wait := 0.0

func start() -> void:
	for id: String in ["old_masjid", "west_masjid", "seamen"]:
		var v: Dictionary = game.world.venues[id]
		var wudu: Vector3 = v["door"] + (v["door"] - v["at"]).normalized().rotated(Vector3.UP, PI / 2) * 2.6
		var out: Vector3 = (v["door"] - v["at"]).normalized()
		_taps(wudu, out)
		game.place("wudu_" + id, wudu, 1.6, func() -> String: return "" if GameState.wudu else "Make wudu", func() -> void: await game._use("wudu_area", null))
	game.hud.city.clicked.connect(func(at: Variant) -> void: set_mark(at))
	game.city.phone.apps["Taxi"] = ["From 3 coins, to any place you know", taxi]
	for id: String in ["home", "clinic", "library"]:
		known[id] = true

## Two taps on a low tiled wall beside a prayer place.
func _taps(at: Vector3, out: Vector3) -> void:
	var turn := atan2(-out.z, out.x) + PI  # The wall is on the side of the building.
	var n := Node3D.new()
	game.world.add_child(n)
	n.position = Vector3(at.x, 0, at.z)
	n.rotation.y = turn
	Kit.box(n, Vector3(0.16, 1.3, 2.6), Vector3(0.75, 0.65, 0), Kit.mat(Color("d8e8e4"), 0.35), true)
	Kit.box(n, Vector3(0.19, 0.08, 2.6), Vector3(0.75, 1.3, 0), Kit.mat(Color("2f8f86"), 0.4))
	Kit.box(n, Vector3(0.45, 0.02, 2.4), Vector3(0.4, 0.02, 0), Kit.mat(Color("3b4046"), 0.4))
	for z: float in [-0.62, 0.62]:
		Masjid.tap(game.world, n.transform * Vector3(0.67, 0.02, z), turn)

func place_of(id: String) -> Vector3:
	return Vector3(-12, 0, -4.6) if id == "home" else game.world.venues[id]["door"]

func _process(delta: float) -> void:
	wait -= delta
	if not GameState.explore or wait > 0.0 or game.rides.mode in ["bus", "lift"]:
		return
	wait = 0.6
	var here: Vector3 = game.player.global_position
	for id: String in game.world.venues:
		if not known.has(id) and here.distance_to(game.world.venues[id]["door"]) < 16.0:
			known[id] = true
			if not game.busy:
				game.hud.show_toast("New on your map: " + str(game.world.venues[id]["name"]))
			GameState.city["places"] = int(GameState.city.get("places", 0)) + 1
	for id: String in VIEWS:
		var p: Vector3 = VIEWS[id][0]
		if not known.has("view_" + id) and here.y > 4.0 and Vector2(here.x - p.x, here.z - p.z).length() < (12.0 if id == "summit" else 9.0):
			known["view_" + id] = true
			var n := 0
			for k: String in game.world.venues:
				if not known.has(k) and here.distance_to(game.world.venues[k]["door"]) < 190.0:
					known[k] = true
					n += 1
			game.city.needs.add("stress", -15.0)
			game.hud.show_toast("From %s the city lies open. %d places are new on your map. SubhanAllah." % [VIEWS[id][1], n], 6.0)
	var m: Array = GameState.city.get("mark", [])
	if m.size() == 2 and Vector2(here.x - float(m[0]), here.z - float(m[1])).length() < (13.0 if game.rides.mode == "drive" else 6.0):
		set_mark(null)
		game.sound.play("note", null, -6.0)
		game.hud.show_toast("You are where you wanted to be.")

## `called` names the place. Without it the nearest place you know within a few steps gives its door and its name.
func set_mark(at: Variant, called := "") -> void:
	game.unmark("own_mark")
	GameState.city["mark"] = []
	game.city.guide.stop()
	if at != null:
		if called == "":
			var best := 7.0
			for id: String in known:
				if id != "home" and not game.world.venues.has(id):
					continue
				var door := Vector2(place_of(id).x, place_of(id).z)
				if door.distance_to(at) < best:
					best = door.distance_to(at)
					at = door
					called = "Home" if id == "home" else str(game.world.venues[id]["name"])
		GameState.city["mark_name"] = called
		GameState.city["mark"] = [at.x, at.y]
		game.mark("own_mark", Vector3(at.x, 0, at.y))
		game.city.guide.lead(Vector3(at.x, 0, at.y), called)

func taxi() -> bool:
	var here: Vector3 = game.player.global_position
	var ids := known.keys().filter(func(id: String) -> bool: return id == "home" or (game.world.venues.has(id) and here.distance_to(place_of(id)) > 30.0))
	ids.sort_custom(func(a: String, b: String) -> bool: return here.distance_to(place_of(a)) < here.distance_to(place_of(b)))
	var cost := func(id: String) -> int: return 3 + int(here.distance_to(place_of(id)) / 45.0)
	var i: int = await game.sheet.open("Taxi", "You have %d coins." % GameState.coins, ids.map(func(id: String) -> Dictionary: return {"text": "Home" if id == "home" else game.world.venues[id]["name"], "right": cost.call(id), "off": "" if GameState.coins >= cost.call(id) else "Not enough coins"}))
	if i < 0:
		return false
	if game.rides.mode != "":
		game.hud.show_toast("Get off first.")
		return true
	GameState.spend(cost.call(ids[i]))
	game.city.phone.take_out("phone_ear")
	await game.actions.wait(1.6)
	await game.rides.quick_trip(place_of(ids[i]), 4.0 + here.distance_to(place_of(ids[i])) / 22.0)
	game.hud.show_toast(["\"My daughter starts at the college this year,\" the driver says, and says it again at every light.", "The driver plays recitation, low, and drives like a man with nothing to prove.", "\"No charge for the shortcut,\" says the driver, who took the long way."].pick_random(), 5.0)
	return true
