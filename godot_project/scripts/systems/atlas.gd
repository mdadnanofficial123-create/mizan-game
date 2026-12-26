extends Node
## What you know of the city: places found, viewpoints, your own mark on the map, taxis, and
## prayer places in the districts.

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
		game.place("wudu_" + id, wudu, 1.6, func() -> String: return "" if GameState.wudu else "Make wudu", func() -> void: await game._use("wudu_area", null))
	game.hud.city.clicked.connect(func(at: Variant) -> void: set_mark(at))
	game.city.phone.apps["Taxi"] = ["From 3 coins, to any place you know", taxi]
	for id: String in ["home", "clinic", "library"]:
		known[id] = true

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
	if m.size() == 2 and Vector2(here.x - float(m[0]), here.z - float(m[1])).length() < 7.0:
		set_mark(null)
		game.hud.show_toast("You are where you wanted to be.")

func set_mark(at: Variant) -> void:
	game.unmark("own_mark")
	GameState.city["mark"] = []
	if at != null:
		GameState.city["mark"] = [at.x, at.y]
		game.mark("own_mark", Vector3(at.x, 0, at.y))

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
	await game.rides.quick_trip(place_of(ids[i]), 4.0 + here.distance_to(place_of(ids[i])) / 22.0)
	game.hud.show_toast(["\"My daughter starts at the college this year,\" the driver says, and says it again at every light.", "The driver plays recitation, low, and drives like a man with nothing to prove.", "\"No charge for the shortcut,\" says the driver, who took the long way."].pick_random(), 5.0)
	return true
