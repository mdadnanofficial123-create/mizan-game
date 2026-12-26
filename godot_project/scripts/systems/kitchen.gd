extends Node
## Cooking at home. The fridge and cupboard are one store. Meals can be eaten, packed or shared.

var game: Node3D
var recipes: Array = GameState.load_json("res://data/recipes.json")["recipes"]

func _have(id: String) -> int:
	return game.city.bag.count(id, "store") + game.city.bag.count(id)

func _missing(r: Dictionary) -> String:
	var out: Array[String] = []
	for id: String in r["uses"]:
		if _have(id) < maxi(1, int(r["uses"][id])):
			out.append(game.city.bag.name_of(id).to_lower())
	return ", ".join(out)

func cook() -> void:
	var rows := recipes.map(func(r: Dictionary) -> Dictionary:
		var short := _missing(r)
		var off := "Needs cooking level %d" % int(r["level"]) if GameState.skill("cooking") < int(r["level"]) else ("Missing: " + short if short != "" else "")
		return {"text": game.city.bag.name_of(r["id"]), "note": game.city.bag._note([r["id"], 1, GameState.day]), "right": "%d plate%s" % [int(r["makes"]), "" if int(r["makes"]) == 1 else "s"], "off": off})
	var i: int = await game.sheet.open("What will you cook?", "Cooking level %d" % GameState.skill("cooking"), rows)
	if i < 0:
		return
	var r: Dictionary = recipes[i]
	for id: String in r["uses"]:
		for k in int(r["uses"][id]):
			if not game.city.bag.take(id, 1, "store"):
				game.city.bag.take(id)
	var how: float = await game.hands.play(r["task"], "Cooking: " + game.city.bag.name_of(r["id"]).to_lower(), GameState.skill("cooking"), "interact")
	PrayerClock.advance(0.35)
	GameState.practise("cooking", 3.0 + 4.0 * how)
	if how < 0.25:
		game.hud.show_toast("Burnt, all of it. The cat next door looks interested.")
		GameState.city["waste"] = int(GameState.city.get("waste", 0)) + 1
		return
	var plates := int(r["makes"]) + (1 if how > 0.85 else 0)
	var pick: int = await game.popup.ask("In the kitchen", "%s, %d plates. %s" % [game.city.bag.name_of(r["id"]), plates, "It smells wonderful." if how > 0.7 else "It will do."], ["Eat with the family", "Take a plate to the neighbours", "Pack it all for later"])
	match pick:
		0:
			await game.city.bag.eat(r["id"])
			plates -= 1
			var ate := mini(plates, 2)
			plates -= ate
			if ate > 0:
				for who: String in ["mother", "father"]:
					GameState.change_trust(who, 2.0)
				GameState.deed("people", "family_meal", "Cooked for the family", 3.0, {"barakah": 3.0, "who": ["mother", "father"]})
		1:
			plates -= 1
			GameState.city["neighbours"] = float(GameState.city.get("neighbours", 0.0)) + 3.0
			GameState.deed("people", "neighbour_plate", "Shared food with the neighbours", 4.0, {"barakah": 4.0, "who": ["neighbours"]})
			game.hud.show_toast("The plate comes back the next day, with something else on it. It always does.")
	if plates > 0:
		game.city.bag.add(r["id"], plates, "store")

func fridge() -> void:
	while true:
		var stacks: Array = game.city.bag.list("store")
		var i: int = await game.sheet.open("The kitchen", "Fridge and cupboard. Choose something to take with you." + ("" if stacks.size() > 0 else "\nThere is nothing left."), stacks.map(func(s: Array) -> Dictionary: return {"text": "%s%s" % [game.city.bag.name_of(s[0]), "" if int(s[1]) == 1 else "  x%d" % int(s[1])], "note": game.city.bag._note(s)}))
		if i < 0:
			return
		var s: Array = stacks[i]
		if game.city.bag.spoiled(s):
			stacks.erase(s)
			GameState.city["waste"] = int(GameState.city.get("waste", 0)) + int(s[1])
			game.hud.show_toast("You throw it out. It was good food once.")
			continue
		s[1] = int(s[1]) - 1
		if int(s[1]) <= 0:
			stacks.erase(s)
		if game.city.bag.items[s[0]].get("raw", false):
			game.city.bag.list().append([s[0], 1, s[2]])
			continue
		match await game.sheet.open(game.city.bag.name_of(s[0]), "", [{"text": "Have it now"}, {"text": "Put it in the bag"}]):
			0: await game.city.bag.eat(s[0])
			_: game.city.bag.list().append([s[0], 1, s[2]])
