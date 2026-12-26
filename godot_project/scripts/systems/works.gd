extends Node
## Good works that anybody can do: the food bank, visiting the sick, giving blood, learning first aid, planting trees.

const Kit := preload("res://scripts/world/kit.gd")

var game: Node3D
var grown: Array[Node3D] = []
var trees: Array:
	get: return GameState.city.get_or_add("trees", [])

func start() -> void:
	var v: Dictionary = game.world.venues
	game.place("v_food_bank", v["food_bank"]["at"], 1.7, func() -> String: return "Help at the food bank", food_bank)
	game.place("v_hospital", v["hospital"]["at"], 1.7, func() -> String: return "Speak to the nurse", hospital)
	game.place("v_clinic", v["clinic"]["at"], 1.7, func() -> String: return "Speak to the nurse", clinic)
	# He is allowed out into the sun, in front of the door.
	var chair: Vector3 = v["hospital"]["door"] + Vector3(4.2, 0, 0.3)
	Kit.box(game.world, Vector3(0.55, 0.06, 0.5), chair + Vector3(0, 0.46, 0), Kit.mat(Color("2f8f86")), true)
	Kit.box(game.world, Vector3(0.55, 0.6, 0.06), chair + Vector3(0, 0.75, -0.27), Kit.mat(Color("2f8f86")))
	for x: float in [-0.32, 0.32]:
		Kit.put(game.world, Kit.lathe([Vector2(0.3, -0.02), Vector2(0.3, 0.02), Vector2(0.26, 0.02), Vector2(0.26, -0.02), Vector2(0.3, -0.02)], 16), Kit.mat(Color("2a2c30")), chair + Vector3(x, 0.3, -0.05)).rotation.z = PI / 2
	var n: Node3D = game.crowd._person("elder")
	n.set_meta("post", {"from": 0, "to": 24, "pos": [chair.x, 0, chair.z], "pose": "bench"})
	n.set_meta("key", "patient")
	n.set_meta("who", "Hajj Yunus, a patient")
	n.set_meta("prays", false)
	n.position = chair
	n.home_yaw = 0.0
	n.settle_down("bench")
	game.place("sick_visit", chair + Vector3(0, 0, 0.7), 1.6, func() -> String: return "Sit with the patient", visit)
	game.city.uses["sapling"] = ["Plant it here", plant]
	for t: Array in trees:
		_grow(t)

func _once(id: String, days := 1) -> bool:
	var done: Dictionary = GameState.city.get_or_add("works", {})
	if GameState.day - int(done.get(id, -99)) < days:
		return false
	done[id] = GameState.day
	return true

func food_bank() -> void:
	if not game.world.venues["food_bank"].is_empty() and (PrayerClock.hour < 8.0 or PrayerClock.hour > 20.0):
		game.hud.show_toast("The food bank opens at 8.")
		return
	var food: Array = game.city.bag.list().filter(func(s: Array) -> bool: return game.city.bag.items[s[0]]["kind"] == "food" and not game.city.bag.spoiled(s))
	var poor := float(GameState.city["food"]) < 40.0 and GameState.coins < 8
	var rows := [{"text": "Pack boxes for an hour", "note": "Twenty families wait for theirs", "off": "" if _can("packing") else "You have done your part today"},
		{"text": "Give food from your bag", "off": "" if food.size() > 0 else "You have no good food with you"},
		{"text": "Take a box home", "note": "For anybody who needs it", "off": "" if poor else "Leave it for someone who needs it more today"}]
	var i: int = await game.sheet.open("Neighbours' Food Bank", "\"Peace. Nobody here asks why. Take an apron, or take a box.\"", rows)
	match i:
		0:
			var score: float = await game.hands.play("order", "Pack the boxes", GameState.skill("cooking"))
			_once("packing")
			PrayerClock.advance(1.0)
			game.city.needs.pass_time(1.0)
			game.city.needs.add("energy", -6.0)
			GameState.change_trust("at_food_bank", 5.0)
			game.city.good_name(1.0)
			GameState.deed("people", "food_bank", "Packed food for families", 5.0 + score * 2.0, {"barakah": 3.0, "who": ["at_food_bank"]})
			game.hud.show_toast("Twenty boxes stand by the door. One has a drawing on it. Nobody knows who drew it.", 5.0)
		1:
			var k: int = await game.sheet.open("What will you give?", "", food.map(func(s: Array) -> Dictionary: return {"text": "%s  x%d" % [game.city.bag.name_of(s[0]), int(s[1])]}))
			if k < 0:
				return
			var id: String = food[k][0]
			var many: int = game.city.bag.count(id)
			game.city.bag.take(id, many)
			var worth := float(game.city.bag.items[id]["price"]) * many
			GameState.deed("intention", "gave_food", "Gave food away", clampf(2.0 + worth * 0.4, 2.0, 10.0), {"barakah": clampf(worth * 0.3, 1.0, 5.0)})
			GameState.change_trust("at_food_bank", 3.0)
			game.hud.show_toast("She writes nothing down. \"It is known,\" she says, \"where it needs to be known.\"", 5.0)
		2:
			for id: String in ["rice", "lentils", "bread", "onion"]:
				game.city.bag.add(id)
			game.hud.show_toast("Rice, lentils, bread, an onion. She has turned to the shelves, so that you can go without being looked at.", 6.0)

func _can(id: String, days := 1) -> bool:
	return GameState.day - int(GameState.city.get("works", {}).get(id, -99)) >= days

func hospital() -> void:
	var rows := [{"text": "Give blood", "note": "Half an hour, and an apple afterwards", "off": "" if _can("blood", 14) else "Your body needs %d more days" % (14 - GameState.day + int(GameState.city["works"]["blood"]))}, {"text": "Ask who has no visitors"}]
	var i: int = await game.sheet.open("City Hospital", "\"Visiting hours are always, if you are quiet.\"", rows)
	if i == 0:
		if float(GameState.city["energy"]) < 35.0 or float(GameState.city["food"]) < 25.0:
			game.hud.show_toast("\"Eat and sleep first,\" says the nurse. \"I would like you to walk out of here.\"")
			return
		_once("blood", 14)
		await game.hud.fade_to(1.0)
		PrayerClock.advance(0.5)
		await game.hud.fade_to(0.0)
		game.city.needs.add("energy", -18.0)
		game.city.needs.add("water", -15.0)
		game.city.bag.add("apple")
		GameState.deed("people", "gave_blood", "Gave blood", 9.0, {"barakah": 4.0})
		game.city.director._later({"days": 2, "from": "City Hospital", "text": "Your blood was used last night. We may not say for whom. She is awake, and has asked for ice cream."})
		game.hud.show_toast("You press the cotton to your arm. Somewhere in this building it is already being counted on.", 5.0)
	elif i == 1:
		game.hud.show_toast("\"Hajj Yunus, out there in the sun. His sons live abroad. He says he does not mind.\"", 5.0)

func clinic() -> void:
	var rows := [{"text": "Learn first aid", "note": "An evening course in one hour", "right": 5, "off": "" if GameState.coins >= 5 and _can("course", 3) else ("Come again in a few days" if GameState.coins >= 5 else "Not enough coins")}, {"text": "Have yourself looked at", "right": 4, "off": "" if GameState.coins >= 4 else "Not enough coins"}]
	var i: int = await game.sheet.open("Clinic", "\"Who is next? You? You look healthy.\"", rows)
	if i == 0:
		GameState.spend(5)
		_once("course", 3)
		var score: float = await game.hands.play("order", "First aid", GameState.skill("aid"))
		PrayerClock.advance(1.0)
		GameState.practise("aid", 6.0 + score * 10.0)
		game.hud.show_toast("Check, call, press, and keep talking. You bandage a teddy bear beyond recognition.", 5.0)
	elif i == 1:
		GameState.spend(4)
		var c: Dictionary = GameState.city
		var word := "Sleep. That is not advice, it is an order." if float(c["energy"]) < 40.0 else ("When did you last eat something with a colour?" if float(c["food"]) < 40.0 else ("Your shoulders are up at your ears. Let something go this week." if float(c["stress"]) > 55.0 else "You are well. Say alhamdulillah, and leave my chair to someone else."))
		game.city.needs.add("stress", -8.0)
		await game.popup.ask("The nurse", "\"%s\"" % word, ["Thank her"])

func visit() -> void:
	var gifts: Array = ["flowers", "book", "apple", "orange", "dates", "juice"].filter(func(id: String) -> bool: return game.city.bag.has(id))
	var texts := ["Only sit, and listen", "Read to him from the Qur'an", "Make dua for him"]
	for id: String in gifts:
		texts.append("Give him the %s" % game.city.bag.name_of(id).to_lower())
	texts.append("Let him rest")
	var i: int = await game.popup.ask("Hajj Yunus, a patient", "\"Sit, sit. The chair is new. Nobody has used it yet.\"", texts.slice(0, 6) if texts.size() > 6 else texts)
	if i == texts.size() - 1:
		return
	var first := _once("visit")
	PrayerClock.advance(0.4)
	game.city.needs.add("stress", -6.0)
	if i > 2:
		game.city.bag.take(gifts[i - 3])
		game.player.act("give")
	if first:
		GameState.change_trust("patient", 6.0)
		GameState.deed("people", "visited_sick", "Visited the sick", 6.0, {"barakah": 3.0, "who": ["patient"]})
	game.hud.show_toast([["He tells you about a ship, a storm, and a cook who could not swim. The nurse has heard it. She stays to hear it again."], ["He knows it by heart, and lets you read. At one place he corrects you with one finger."], ["\"Ameen,\" he says, before you have finished, and \"ameen\" again after."]][i][0] if i < 3 else "He holds it for a while before he puts it down. \"So that I remember it was real,\" he says.", 6.0)

# --- Trees -------------------------------------------------------------------

func plant() -> void:
	var p: Vector3 = game.player.global_position
	var at: Vector3 = p + Vector3(sin(game.player.model.rotation.y), 0, cos(game.player.model.rotation.y)) * 1.1
	if game.city.director.road_near(at) < 7.5 or game.world.is_indoors(at) or not game.city.director._free(at) or trees.any(func(t: Array) -> bool: return Vector2(t[0] - at.x, t[2] - at.z).length() < 2.5):
		game.hud.show_toast("There is no room for roots here. Try a park, a garden or the hills.")
		return
	game.player.act("tidy")
	var score: float = await game.hands.play("timing", "Dig, set, press down", GameState.skill("growing"))
	game.city.bag.take("sapling")
	var t := [at.x, game.city.director._ground(at), at.z, GameState.day]
	trees.append(t)
	_grow(t)
	GameState.practise("growing", 4.0 + score * 4.0)
	GameState.deed("intention", "planted_tree", "Planted a tree", 6.0, {"barakah": 3.0})
	game.hud.show_toast("Whoever sits in its shade, and every bird that eats from it, is written for you for as long as it stands.", 6.0)

func _grow(t: Array) -> void:
	var n := Node3D.new()
	n.position = Vector3(t[0], t[1], t[2])
	var h := clampf(0.8 + 0.22 * (GameState.day - int(t[3])), 0.8, 3.4)
	Kit.limb(n, Vector3.ZERO, Vector3(0, h, 0), 0.03 + h * 0.035, 0.02 + h * 0.02, Kit.mat(Color("6d5138")), 6)
	for i in 3:
		Kit.blob(n, Vector3(cos(i * 2.1) * 0.17 * h, h + 0.1 * i, sin(i * 2.1) * 0.17 * h), Vector3.ONE * (0.36 - i * 0.04) * h, Kit.leaf(Color("6a9348") if i % 2 == 0 else Color("7aa552"), 0.3), 8, 0.08)
	if h > 1.6:
		Kit.block(n, Vector3(0.25, h, 0.25), Vector3(0, h / 2.0, 0))
	game.world.add_child(n)
	grown.append(n)

func morning() -> void:
	for n in grown:
		n.queue_free()
	grown.clear()
	for t: Array in trees:
		_grow(t)
	if trees.size() > 0 and GameState.day % 7 == 0:
		GameState.barakah = minf(100.0, GameState.barakah + minf(5.0, trees.size()))
		game.hud.show_toast("Your trees have grown. %s" % ("There is a nest in one of them." if trees.size() > 2 else "Someone has watered them."))
