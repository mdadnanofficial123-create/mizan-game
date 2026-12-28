extends Node
## What can be done in the rooms of the city: the library, the school, the madrasa, the bank, City Hall and the
## rest come from data/places.json. The hospital beds, the police cells and the desk for statements are here too.

const DATA := "res://data/places.json"

var game: Node3D
var data: Dictionary = GameState.load_json(DATA)
var done: Dictionary:
	get: return GameState.city.get_or_add("served", {})

func start() -> void:
	for id: String in data["places"]:
		if not game.world.venues.has(id):
			continue  # The office floor is reached through blocks.gd.
		var v: Dictionary = game.world.venues[id]
		# Where a shop counter already has its own prompt, this one stands beside it.
		var at: Vector3 = v["at"]
		if game.city.trade.shops.has(id) or id in ["dock_office"]:
			at += (v["door"] - v["at"]).normalized().rotated(Vector3.UP, PI / 2.0) * 1.9
		game.place("p_" + id, at, 1.7, func() -> String: return ("" if game.world.is_indoors(game.player.global_position) != game.world.is_indoors(at) else str(v["name"])) if is_open(id) else "%s is closed" % v["name"], func() -> void: await visit(id))
	for h: String in ["hospital", "clinic"]:
		var rooms: Dictionary = game.world.insides[h]
		game.place("care_" + h, rooms["care"][0]["pos"], 1.5, func() -> String: return "Have your wounds seen to" if hurt() else "", func() -> void: await care(h))
		game.place("machine_" + h, rooms["machine"][0]["pos"], 1.1, func() -> String: return "Juice, 2 coins", machine)
		for i in rooms.get("patient", []).size():
			game.place("bed_%s_%d" % [h, i], rooms["patient"][i]["pos"], 1.1, func() -> String: return "Sit with the patient", func() -> void: await patient("%s_%d" % [h, i]))
	var station: Dictionary = game.world.insides["police"]
	game.place("cell_talk", station["gate"][0]["pos"], 1.1, func() -> String: return "Speak to the man in the cell", prisoner)
	game.place("statement", station["statement"][0]["pos"], 1.2, func() -> String: return "Make a statement", statement)

func is_open(id: String) -> bool:
	if not game.world.venues.has(id):
		return true
	var h: Array = game.world.venues[id]["hours"]
	return PrayerClock.hour >= float(h[0]) and PrayerClock.hour < float(h[1])

func waits(key: String, days: int) -> bool:
	return days > 0 and GameState.day - int(done.get(key, -99)) < days

func visit(id: String) -> void:
	var v: Dictionary = game.world.venues.get(id, {"name": "The office", "hours": [0, 24]})
	if not is_open(id):
		game.hud.show_toast("Closed. It opens at %s." % PrayerClock.clock_text(float(v["hours"][0])))
		return
	var ways: Array = data["places"][id]["ways"]
	var rows := ways.map(func(w: Dictionary) -> Dictionary:
		var no: String = "Another day" if waits(id + "." + w["id"], int(w.get("days", 0))) else game.city.director.lacks(w)
		if w.get("special", "") == "withdraw" and int(GameState.city.get("safe_box", 0)) <= 0:
			no = "The box is empty"
		return {"text": w["text"], "note": w.get("note", "") if w.get("special", "") != "withdraw" else "%d coins lie in it" % int(GameState.city.get("safe_box", 0)), "off": no.capitalize() if no.begins_with("you") else no})
	var i: int = await game.sheet.open(v["name"], data["places"][id]["line"], rows)
	if i < 0:
		return
	var w: Dictionary = ways[i]
	done[id + "." + w["id"]] = GameState.day
	if w.has("special"):
		await call("_" + str(w["special"]))
		return
	if w["id"] == "read" and id == "library":
		await game.city.books.library()
	elif w["id"] == "read":
		await game.city.phone.read()
	await game.city.director.take({"id": "place_" + id, "where": ["phone"]}, w, keeper(id))

## The person who works there, for who hears of it and whose trust it is.
func keeper(id: String) -> Array:
	return game.crowd.strangers.filter(func(n: Node3D) -> bool: return n.get_meta("key") == "at_" + id and n.visible).slice(0, 1)

func _deposit() -> void:
	GameState.spend(20)
	GameState.city["safe_box"] = int(GameState.city.get("safe_box", 0)) + 20
	game.sound.play("till")
	game.hud.comment("A key turns twice. %d coins lie in your box, and tomorrow there will be just as many." % int(GameState.city["safe_box"]), 5.0)

func _withdraw() -> void:
	var much := mini(20, int(GameState.city.get("safe_box", 0)))
	GameState.city["safe_box"] = int(GameState.city.get("safe_box", 0)) - much
	GameState.coins += much
	GameState.stats_changed.emit()
	game.sound.play("till")
	game.hud.comment("%d coins, the same ones, as far as anybody can tell." % much)

func _map() -> void:
	GameState.spend(5)
	var n := 0
	for id: String in game.world.venues:
		if not game.city.atlas.known.has(id):
			game.city.atlas.known[id] = true
			n += 1
	game.hud.comment("The clerk unfolds it, and unfolds it again. %d places are new on your map." % n if n > 0 else "You know the city better than the map does. The clerk gives you a biscuit.", 5.0)

func _paper() -> void:
	await game.city.folk.paper()

# --- Hospital ----------------------------------------------------------------

func hurt() -> bool:
	return GameState.explore and game.city.body.health < 90.0

func care(where: String) -> void:
	var cost := 6 if where == "hospital" else 4
	var i: int = await game.popup.ask("A nurse", "\"Sit on the stool. This will sting, and then it will stop.\"", ["Sit down, %d coins" % cost if GameState.coins >= cost else "Sit down. You cannot pay today", "Not now"], game.popup.LAST)
	if i != 0:
		return
	GameState.spend(mini(cost, GameState.coins))
	game.player.act("tidy")
	await game.hud.fade_to(1.0)
	PrayerClock.advance(0.5)
	game.city.needs.pass_time(0.5)
	game.city.body.heal(100.0)
	await game.hud.fade_to(0.0)
	game.hud.comment("Clean, closed and covered. \"Alhamdulillah,\" says the nurse. \"Now stop doing whatever you are doing.\"", 5.0)

func machine() -> void:
	if not GameState.spend(2):
		game.hud.show_toast("The machine wants 2 coins, and it does not haggle.")
		return
	game.sound.play("till")
	game.city.bag.add("juice")
	game.hud.comment("It hums, thinks about it, and drops a bottle.")

func patient(id: String) -> void:
	var gifts: Array = ["flowers", "apple", "orange", "dates", "juice", "book"].filter(func(k: String) -> bool: return game.city.bag.has(k))
	var texts := ["Sit for a while, and listen", "Make dua for them, and go softly"]
	if gifts.size() > 0:
		texts.append("Leave the %s by the bed" % game.city.bag.name_of(gifts[0]).to_lower())
	texts.append("Let them rest")
	var i: int = await game.popup.ask("A patient", ["\"You are not family. Sit down, then. Family only asks about the food.\"", "\"Is it still sunny? They move the curtain for me, but it is not the same.\"", "\"They say another week. They said that last week.\""][absi(hash(id + str(GameState.day))) % 3], texts, game.popup.LAST)
	if i < 0 or i == texts.size() - 1:
		return
	if i == 2:
		game.city.bag.take(gifts[0])
		game.player.act("give")
	PrayerClock.advance(0.3 if i == 0 else 0.1)
	game.city.needs.add("stress", -5.0)
	if not waits("bed_" + id, 1):
		done["bed_" + id] = GameState.day
		GameState.deed("people", "visited_sick", "Visited the sick", 5.0, {"barakah": 3.0, "choice": "bedside"})
	game.hud.comment(["The hand on the blanket stops counting the days for a moment.", "\"Ameen,\" says the bed beside them too.", "It is moved twice, until it stands where the light falls on it."][i], 5.0)

# --- Police station ----------------------------------------------------------

func prisoner() -> void:
	var i: int = await game.popup.ask("A man in the cell", ["\"I took a bicycle. It was not even a good bicycle.\"", "\"I hit my brother. He is outside, waiting to take me home. That is the worst part.\"", "\"They asked where I was last night. I said: ashamed.\""][GameState.day % 3], ["Have you eaten?", "Remind him of tawbah", "Move on"], game.popup.LAST)
	if i == 0:
		var food: Array = ["bread", "sandwich", "apple", "dates", "pastry"].filter(func(k: String) -> bool: return game.city.bag.has(k))
		if food.is_empty():
			game.hud.show_toast("\"Not since yesterday.\" You have nothing with you. The constable says he will see to it, and does.", 5.0)
		else:
			game.city.bag.take(food[0])
			game.player.act("give")
			if not waits("prisoner", 1):
				GameState.deed("people", "fed_prisoner", "Fed a man in a cell", 6.0, {"barakah": 3.0})
			game.hud.show_toast("He breaks it in two, and holds half of it out to you through the bars.", 5.0)
		done["prisoner"] = GameState.day
	elif i == 1:
		game.city.needs.add("stress", -3.0)
		game.hud.show_toast("He looks at the lock, then at you. \"That one,\" he says, \"I can open from in here.\"", 5.0)

func statement() -> void:
	var rows := [{"text": "Tell what you saw in the street", "note": "Only what you saw, not what you think", "off": "Nothing to tell today" if waits("statement", 2) else ""},
		{"text": "Own up to something you did", "off": "" if game.city.law.heat() > 0.5 or not GameState.ledger.filter(func(e: Dictionary) -> bool: return str(e.get("harmed", "")) != "" and not e["repaired"]).is_empty() else "Nothing weighs on you here"},
		{"text": "Accuse someone you simply do not like", "off": "Not again this week" if waits("false_word", 7) else ""}]
	var i: int = await game.sheet.open("The desk for statements", "The constable turns to a clean page. \"Slowly. My hand is honest, but it is not fast.\"", rows)
	match i:
		0:
			done["statement"] = GameState.day
			PrayerClock.advance(0.3)
			GameState.change_trust("police", 4.0)
			GameState.deed("people", "witness", "Gave true witness", 4.0, {"barakah": 2.0, "who": ["police"]})
			game.hud.show_toast("You stop where your eyes stopped. \"And then?\" - \"Then I did not see.\" He underlines it. \"That is the best sentence today.\"", 6.0)
		1:
			GameState.city["heat"] = 0.0
			GameState.change_trust("police", 8.0)
			game.city.law.fines.append({"what": "What you owned up to", "cost": 15, "day": GameState.day})
			GameState.deed("self", "owned_up", "Owned up to a wrong", 6.0, {"choice": "police", "barakah": 2.0})
			game.hud.comment("He writes, reads it back, and lets you sign. There is a fine of 15 coins. Outside the air is lighter than before.", 6.0)
		2:
			done["false_word"] = GameState.day
			GameState.change_trust("police", -6.0)
			GameState.deed("people", "false_witness", "Accused someone who had done nothing", -14.0, {"choice": "false", "barakah": -8.0, "news": ""})
			game.city.good_name(-2.0)
			game.hud.comment("It takes four minutes. Tonight they will knock at a door where people are eating.", 6.0)
