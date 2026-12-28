extends Node
## The front doors of the closed buildings. Behind each is a stairwell, the court of an old house or the lobby of a
## tower. The insides are shared (world/halls.gd): `now` says which building the player is in and on which floor.

var game: Node3D
var spot: Area3D
var near := {}
var doors: Array = GameState.load_json("res://data/places.json")["doors"]
var wait := 0.0
var moving := false  # On the way through a door.
var now: Dictionary:  # {front, floor, hall} or empty.
	get: return GameState.city.get("in_block", {})
	set(v): GameState.city["in_block"] = v

func start() -> void:
	spot = game.place("front", Vector3(0, -50, 0), 1.35, func() -> String: return _prompt(), enter)
	for kind: String in game.world.halls:
		var h: Dictionary = game.world.halls[kind]
		game.place("out_" + kind, h["out"], 1.3, func() -> String: return "" if now.is_empty() else ("Go down in the lift" if kind == "office" else "Go out"), out_there.bind(kind))
		for i in h["up"].size():
			game.place("up_%s_%d" % [kind, i], h["up"][i], 1.2, func() -> String: return "" if now.is_empty() else ("Take the lift" if kind == "tower" or i == 1 else ("Go up to the roof" if kind == "court" else "Take the stairs")), climb)
		for i in h["doors"].size():
			game.place("flat_%s_%d" % [kind, i], h["doors"][i]["pos"], 1.0, func() -> String: return "Knock", func() -> void: await knock(kind, i))
	var tower: Dictionary = game.world.halls["tower"]
	game.place("tower_desk", tower["desk"], 1.4, func() -> String: return "Speak to the doorman", doorman)
	var office: Dictionary = game.world.halls["office"]
	game.place("office_desk", office["desk"], 1.7, func() -> String: return "Speak to somebody", func() -> void: await game.city.places.visit("office"))
	game.place("office_window", office["window"], 1.3, func() -> String: return "Look out", func() -> void:
		game.city.needs.add("stress", -4.0)
		game.hud.comment(["The cars are the size of dates. From up here nobody honks.", "You find your own street by the minaret, and then your own roof.", "A bird goes past below you. It does not look up."].pick_random(), 5.0))
	_place_on_map()

func _prompt() -> String:
	if near.is_empty() or game.rides.mode != "":
		return ""
	if near.has("roof"):
		return "Go down into the house"
	return {"court": "Say salam and go in", "tower": "Go into the tower", "stair": "Go into the building"}[near["kind"]]

func _physics_process(delta: float) -> void:
	if spot == null:
		return
	wait -= delta
	if wait > 0.0:
		return
	wait = 0.12
	var p: Vector3 = game.player.global_position
	if not moving and not now.is_empty() and p.x > -400.0:  # Carried away: fainted, or a new day.
		now = {}
		_place_on_map()
	near = {}
	var best := 1.9
	for i in game.world.fronts.size():
		var f: Dictionary = game.world.fronts[i]
		var at: Vector3 = f["at"] + Vector3(sin(f["yaw"]), 0, cos(f["yaw"])) * 0.7
		if absf(at.x - p.x) < 2.0 and absf(at.z - p.z) < 2.0 and p.y < 2.0 and at.distance_to(p) < best:
			best = at.distance_to(p)
			near = {"i": i, "kind": f["kind"], "at": at}
		elif p.y > 3.5 and absf(p.y - f["high"]) < 1.2 and roof(f).distance_to(p) < best:
			best = roof(f).distance_to(p)
			near = {"i": i, "kind": f["kind"], "at": roof(f), "roof": true}
	spot.global_position = near["at"] if not near.is_empty() else Vector3(0, -50, 0)

## The place on the roof in front of the stair hut.
func roof(f: Dictionary) -> Vector3:
	var s: Vector2 = f["size"]
	return f["mid"] + Vector3(-s.x * 0.25, float(f["high"]) + 0.05, -s.y * 0.2 + 1.9)

func front() -> Dictionary:
	return game.world.fronts[int(now["front"])]

func _place_on_map() -> void:
	game.world.outside = null
	if not now.is_empty():
		var at: Vector3 = front()["at"]
		game.world.outside = Vector3(at.x, 0, at.z)

func _move(to: Vector3, yaw: float) -> void:
	moving = true
	await game.hud.fade_to(1.0, 0.25)
	var p: CharacterBody3D = game.player
	p.velocity = Vector3.ZERO
	p.global_position = to
	p.model.rotation.y = yaw
	p.spring_arm.look(yaw + PI)
	p.spring_arm.cut()
	moving = false
	_place_on_map()
	_label()
	await get_tree().physics_frame
	await get_tree().physics_frame
	await game.hud.fade_to(0.0, 0.3)

func _label() -> void:
	if now.is_empty():
		return
	var l: Variant = game.world.halls[now["hall"]]["label"]
	if l != null:
		l.text = "Ground floor" if int(now["floor"]) == 0 else ("Floor %d" % int(now["floor"]))

func enter() -> void:
	if near.is_empty():
		return
	var f: Dictionary = game.world.fronts[near["i"]]
	game.player.face(near["at"] - Vector3(sin(f["yaw"]), 0, cos(f["yaw"])))
	game.sound.play("door")
	moving = true
	now = {"front": near["i"], "floor": 0, "hall": f["kind"]}
	var h: Dictionary = game.world.halls[f["kind"]]
	await _move(h["in"], h["yaw"])

func out_there(kind: String) -> void:
	if now.is_empty():
		return
	if kind == "office":
		now = {"front": now["front"], "floor": 0, "hall": "tower"}
		await _move(game.world.halls["tower"]["up"][0] + Vector3(0, 0.05, 0.6), 0.0)
		return
	var f := front()
	now = {}
	game.sound.play("door")
	await _move(Vector3(f["at"].x, 0.1, f["at"].z) + Vector3(sin(f["yaw"]), 0, cos(f["yaw"])) * 1.2, f["yaw"])

func climb() -> void:
	var f := front()
	var top: int = f["floors"]
	if f["kind"] == "court":
		await to_roof()
		return
	var rows := []
	var goes := []
	var here: int = now["floor"]
	if f["kind"] == "tower":
		rows.append({"text": "An office, floor %d" % (top / 2), "off": "" if PrayerClock.hour >= 8.0 and PrayerClock.hour < 18.0 else "The offices open at 8:00"})
		goes.append(top / 2)
	else:
		for i in range(top - 1, -1, -1):
			if i != here:
				rows.append({"text": "Floor %d" % i if i > 0 else "Ground floor"})
				goes.append(i)
	rows.append({"text": "The roof"})
	goes.append(-1)
	var k: int = await game.sheet.open("Lift" if f["kind"] == "tower" else "Stairs and lift", "", rows)
	if k < 0:
		return
	if goes[k] == -1:
		await to_roof()
		return
	game.city.needs.add("energy", -0.4 * absi(int(goes[k]) - here) if f["kind"] == "stair" else 0.0)
	var hall := "office" if f["kind"] == "tower" else "stair"
	now = {"front": now["front"], "floor": goes[k], "hall": hall}
	var h: Dictionary = game.world.halls[hall]
	await _move(h["in"] if hall == "office" else h["up"][0] + Vector3(0, 0.05, 0.4), h["yaw"] if hall == "office" else 0.0)

func to_roof() -> void:
	var f := front()
	now = {}
	await _move(roof(f) + Vector3(0, 0.1, 0), 0.0)
	game.city.needs.add("stress", -3.0)
	if game.actions.first_today("roof"):
		game.hud.comment("Wind, washing, water tanks, and the whole city talking at once.", 4.0)

func doorman() -> void:
	var i: int = await game.popup.ask("The doorman", "\"Peace be upon you. Everybody who works here walks past me twice a day. You are the first to stop.\"", ["How long have you stood here?", "Who is upstairs?", "Easy shift!"], game.popup.LAST)
	if i == 0:
		if game.actions.first_today("doorman"):
			GameState.deed("people", "doorman", "Gave your time to someone nobody sees", 3.0, {"choice": "listened"})
		game.hud.show_toast("\"Twenty-six years. I have seen four owners and one flood. The flood was more polite.\"", 5.0)
	elif i == 1:
		game.hud.show_toast("\"Insurance, more insurance, and one man who makes maps. Take the middle lift. The left one sulks.\"", 5.0)

# --- Knocking ----------------------------------------------------------------

func knock(kind: String, i: int) -> void:
	if now.is_empty():
		return
	var h: Dictionary = game.world.halls[kind]["doors"][i]
	var p: CharacterBody3D = game.player
	p.face(h["pos"] + Vector3(sin(h["yaw"]), 0, cos(h["yaw"])))
	p.act("knock")
	await game.actions.wait(0.33)
	for q in 3:
		game.sound.play("thud", h["pos"], -7.0, 1.8)
		await game.actions.wait(0.22)
	await game.actions.wait(0.8)
	var key := "%d.%d.%d" % [int(now["front"]), int(now["floor"]), i]
	if PrayerClock.hour < 7.5 or PrayerClock.hour > 21.5:
		game.hud.show_toast("Behind the door somebody turns over in bed. It is no hour to knock.", 4.0)
		game.city.needs.add("stress", 1.0)
		return
	var dice := absi(hash(key + "-" + str(GameState.day)))
	if game.city.places.waits("flat_" + key, 1):
		game.hud.show_toast("You have knocked here today. Nobody opens twice for the same salam.", 4.0)
		return
	if dice % 4 == 0:
		game.hud.show_toast(["You say salam three times. Nobody answers, so you go. That is the rule, and it is a good one.", "Only the clock inside answers.", "A shadow passes under the door, and stays quiet. That is their right."][dice / 4 % 3], 5.0)
		return
	var e: Dictionary = doors[(dice / 7) % doors.size()]
	var texts: Array = e["ways"].map(func(w: Dictionary) -> String: return str(w["text"]) + ("" if game.city.director.lacks(w) == "" else "  (%s)" % game.city.director.lacks(w)))
	texts.append("Say goodbye")
	var pick: int = await game.popup.ask("Flat %d%s" % [int(now["floor"]), ["A", "B", "C", "D"][i]] if kind == "stair" else "A door in the court", e["text"], texts, game.popup.LAST)
	if pick < 0 or pick >= e["ways"].size():
		return
	var w: Dictionary = e["ways"][pick]
	if game.city.director.lacks(w) != "":
		game.hud.show_toast("That is not possible now: %s." % game.city.director.lacks(w), 3.0)
		return
	game.city.places.done["flat_" + key] = GameState.day
	var ok: Dictionary = w["ok"].duplicate()
	ok["trust_id"] = "block_%d" % int(now["front"])
	var way := w.duplicate()
	way["ok"] = ok
	await game.city.director.take({"id": "door_" + str(e["id"]), "where": ["phone"]}, way, [])
