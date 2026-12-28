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
	var order: Array = recipes.duplicate()
	var rank := func(r: Dictionary) -> int: return 0 if _missing(r) == "" and GameState.skill("cooking") >= int(r["level"]) else 1
	order = order.filter(func(r: Dictionary) -> bool: return rank.call(r) == 0) + order.filter(func(r: Dictionary) -> bool: return rank.call(r) == 1)
	var rows := order.map(func(r: Dictionary) -> Dictionary:
		var short := _missing(r)
		var off := "Needs cooking level %d" % int(r["level"]) if GameState.skill("cooking") < int(r["level"]) else ("Missing: " + short if short != "" else "")
		return {"text": game.city.bag.name_of(r["id"]), "note": game.city.bag._note([r["id"], 1, GameState.day]), "right": "%d plate%s" % [int(r["makes"]), "" if int(r["makes"]) == 1 else "s"], "off": off, "item": r["id"],
			"needs": r["uses"].keys().map(func(id: String) -> Array: return [id, _have(id), maxi(1, int(r["uses"][id])), game.city.bag.name_of(id)])})
	game.sheet.skin = "stove"
	var i: int = await game.sheet.open("What will you cook?", "Cooking level %d.  %d of %d dishes can be made with what is here." % [GameState.skill("cooking"), order.filter(func(r: Dictionary) -> bool: return rank.call(r) == 0).size(), order.size()], rows)
	_close("stove")
	if i < 0:
		return
	var r: Dictionary = order[i]
	for id: String in r["uses"]:
		for k in int(r["uses"][id]):
			if not game.city.bag.take(id, 1, "store"):
				game.city.bag.take(id)
	var how: float = await game.hands.play(r["task"], "Cooking: " + game.city.bag.name_of(r["id"]).to_lower(), GameState.skill("cooking"), "interact")
	PrayerClock.advance(0.35)
	GameState.practise("cooking", 3.0 + 4.0 * how)
	if how < 0.25:
		game.hud.comment("Burnt, all of it. The cat next door looks interested.")
		GameState.city["waste"] = int(GameState.city.get("waste", 0)) + 1
		return
	var plates := int(r["makes"]) + (1 if how > 0.85 else 0)
	var pick: int = await game.popup.ask("In the kitchen", "%s, %d plates. %s" % [game.city.bag.name_of(r["id"]), plates, "It smells wonderful." if how > 0.7 else "It will do."], ["Eat with the family", "Share with neighbours", "Pack it"], game.popup.LAST)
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
			game.hud.comment("The plate comes back the next day, with something else on it. It always does.")
	if plates > 0:
		game.city.bag.add(r["id"], plates, "store")

func _close(skin: String) -> void:
	game.sheet.skin = ""
	game.sheet.skins[skin].hide()

const PRODUCE := ["onion", "tomato", "apple", "orange", "aubergine", "banana", "cabbage", "carrot", "corn", "cucumber", "figs", "garlic", "grapes", "lemon", "mango", "melon", "pear", "pepper", "pineapple", "pomegranate", "potato", "pumpkin", "watermelon", "chillies"]

func _row(s: Array) -> Dictionary:
	var bag: Node = game.city.bag
	var d: Dictionary = bag.items[s[0]]
	var days := float(d.get("days", 0))
	var group := "Fruit and vegetables" if s[0] in PRODUCE else ("Cupboard" if days <= 0.0 else ("To cook with" if d.get("raw", false) else "Ready to eat"))
	return {"text": bag.name_of(s[0]) + ("" if int(s[1]) == 1 else "  x%d" % int(s[1])), "item": s[0], "many": int(s[1]), "note": bag._note(s), "bad": bag.spoiled(s), "group": group,
		"fresh": clampf((days - GameState.day + int(s[2])) / days, 0.0, 1.0) if days > 0.0 else -1.0}

func fridge() -> void:
	var bag: Node = game.city.bag
	while true:
		var stacks: Array = bag.list("store")
		var rows := stacks.map(_row)
		var mine: Array = bag.list().filter(func(s: Array) -> bool: return bag.items[s[0]]["kind"] == "food" and not bag.spoiled(s))
		var bad := stacks.filter(bag.spoiled)
		var acts: Array[String] = []
		if not mine.is_empty():
			acts.append("in")
			rows.append({"text": "Put away the food in your bag", "act": true})
		if not bad.is_empty():
			acts.append("out")
			rows.append({"text": "Throw out what is spoiled", "act": true})
		game.sheet.skin = "fridge"
		var i: int = await game.sheet.open("The kitchen", "Fridge and cupboard", rows)
		if i < 0:
			break
		if i >= stacks.size():
			if acts[i - stacks.size()] == "in":
				for s: Array in mine:
					bag.list().erase(s)
					_put(s[0], int(s[1]), int(s[2]), "store")
				game.sound.play("cloth")
			else:
				bad.map(_waste)
			continue
		await _one(stacks[i], i)
	_close("fridge")

## One thing on the shelf and what can be done with it.
func _one(s: Array, at: int) -> void:
	var bag: Node = game.city.bag
	var acts: Array = []
	if bag.spoiled(s):
		acts.append(["Throw it out", "waste"])
	else:
		if not bag.items[s[0]].get("raw", false):
			acts.append(["Have it now", "eat"])
		acts.append(["Put one in the bag" if int(s[1]) > 1 else "Put it in the bag", "one"])
		if int(s[1]) > 1:
			acts.append(["Put all %d in the bag" % int(s[1]), "all"])
	var i: int = await game.sheet.open(bag.name_of(s[0]), "", acts.map(func(a: Array) -> Dictionary: return {"text": a[0]}), "item:%d" % at)
	if i < 0:
		return
	if acts[i][1] == "waste":
		_waste(s)
		return
	var many := int(s[1]) if acts[i][1] == "all" else 1
	s[1] = int(s[1]) - many
	if int(s[1]) <= 0:
		bag.list("store").erase(s)
	if acts[i][1] == "eat":
		_close("fridge")
		await bag.eat(s[0])
	else:
		_put(s[0], many, int(s[2]), "bag")

## Into a stack of the same age, or a new one: the day it was made goes along.
func _put(id: String, many: int, day: int, where: String) -> void:
	for s: Array in game.city.bag.list(where):
		if s[0] == id and int(s[2]) == day:
			s[1] = int(s[1]) + many
			return
	game.city.bag.list(where).append([id, many, day])

func _waste(s: Array) -> void:
	game.city.bag.list("store").erase(s)
	GameState.city["waste"] = int(GameState.city.get("waste", 0)) + int(s[1])
	game.hud.comment("You throw it out. It was good food once.")
