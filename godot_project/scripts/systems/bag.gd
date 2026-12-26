extends Node
## What the player carries and what is kept at home. A stack is [item, how many, day it was made or bought].

var game: Node3D
var items: Dictionary = GameState.load_json("res://data/items.json")

func most() -> float:
	return 14.0 + 2.0 * GameState.skill("fitness") + 6.0 * maxf(0.0, game.city.physique.shape().y)

func list(where := "bag") -> Array:
	return GameState.city.get_or_add(where, [])

func weight() -> float:
	var sum := 0.0
	for s: Array in list():
		sum += float(items[s[0]]["weight"]) * int(s[1])
	return sum

func count(id: String, where := "bag") -> int:
	var n := 0
	for s: Array in list(where):
		if s[0] == id and not spoiled(s):
			n += int(s[1])
	return n

func has(id: String, n := 1) -> bool:
	return count(id) >= n

func add(id: String, n := 1, where := "bag") -> void:
	for s: Array in list(where):
		if s[0] == id and int(s[2]) == GameState.day:
			s[1] = int(s[1]) + n
			return
	list(where).append([id, n, GameState.day])

## Takes the oldest good ones first. Returns false and takes nothing if there are not enough.
func take(id: String, n := 1, where := "bag") -> bool:
	if count(id, where) < n:
		return false
	var stacks := list(where).filter(func(s: Array) -> bool: return s[0] == id and not spoiled(s))
	stacks.sort_custom(func(a: Array, b: Array) -> bool: return int(a[2]) < int(b[2]))
	for s: Array in stacks:
		var part := mini(n, int(s[1]))
		s[1] = int(s[1]) - part
		n -= part
	var all := list(where)
	for i in range(all.size() - 1, -1, -1):
		if int(all[i][1]) <= 0:
			all.remove_at(i)
	return true

func spoiled(s: Array) -> bool:
	return items[s[0]].has("days") and GameState.day - int(s[2]) > int(items[s[0]]["days"])

func name_of(id: String) -> String:
	return items[id]["name"]

func _note(s: Array) -> String:
	var d: Dictionary = items[s[0]]
	if spoiled(s):
		return "Spoiled"
	var out: Array[String] = []
	for k: Array in [["food", "food"], ["water", "water"], ["energy", "energy"]]:
		if d.has(k[0]) and int(d[k[0]]) > 0:
			out.append("+%d %s" % [int(d[k[0]]), k[1]])
	if d.get("raw", false):
		out.append("needs cooking")
	if d.has("days"):
		out.append("good for %d days" % (int(d["days"]) - GameState.day + int(s[2])))
	return ", ".join(out)

func open() -> void:
	game.sheet.skin = "bag"
	await _look()
	game.sheet.skin = ""
	game.sheet.skins["bag"].hide()

func _look() -> void:
	while true:
		var stacks := list()
		var rows := stacks.map(func(s: Array) -> Dictionary: return {"text": "%s%s" % [name_of(s[0]), "" if int(s[1]) == 1 else "  x%d" % int(s[1])], "note": _note(s), "right": "%.1f kg" % (float(items[s[0]]["weight"]) * int(s[1])), "item": s[0], "many": int(s[1]), "bad": spoiled(s)})
		game.sheet.skins["bag"].load_share = weight() / most()
		var i: int = await game.sheet.open("Your bag", "%.1f of %.0f kg     %d coins" % [weight(), most(), GameState.coins] + ("" if rows.size() > 0 else "\nIt is empty."), rows)
		if i < 0:
			return
		if not await _use(stacks[i]):
			return

## Returns false when the bag should close, because something is happening in the world.
func _use(s: Array) -> bool:
	var id: String = s[0]
	var d: Dictionary = items[id]
	var acts := []
	if d["kind"] == "food" and not d.get("raw", false) and not spoiled(s):
		acts.append(["Drink it" if float(d.get("water", 0)) > float(d.get("food", 0)) else "Eat it", "eat"])
	if game.city.uses.has(id):
		acts.append([game.city.uses[id][0], "use"])
	var near: Node3D = game.actions.facing(2.6)
	if near and not spoiled(s):
		acts.append(["Give one to " + game.actions.name_of(near).get_slice(",", 0), "give"])
	if game.clothes.at_home():
		acts.append(["Put it all in the kitchen", "store"])
	acts.append(["Throw it away" if spoiled(s) else "Leave it here for someone", "drop"])
	var i: int = await game.sheet.open(name_of(id), _note(s), acts.map(func(a: Array) -> Dictionary: return {"text": a[0]}), "item:" + id)
	if i < 0:
		return true
	if acts[i][1] in ["eat", "use", "give"]:  # The bag is put down first.
		game.sheet.skin = ""
	match acts[i][1]:
		"eat":
			take(id)
			await eat(id)
			game.sheet.skin = "bag"
		"use":
			await game.city.uses[id][1].call()
			return false
		"give":
			take(id)
			await give(near, id)
			return false
		"store":
			list().erase(s)
			list("store").append(s)
		"drop":
			list().erase(s)
			if spoiled(s):
				GameState.city["waste"] = int(GameState.city.get("waste", 0)) + int(s[1])
				GameState.barakah = maxf(0.0, GameState.barakah - 1.0)
				game.hud.show_toast("Good food, gone to waste. Buy a little less next time.")
	return true

func eat(id: String) -> void:
	await game.city.meals.have(id, items[id])
	game.city.needs.eat(items[id], id)
	game.city.body.heal(float(items[id].get("food", 0)) * 0.12 + float(items[id].get("water", 0)) * 0.06)
	if not GameState.city.get("said_bismillah", false):
		GameState.city["said_bismillah"] = true
		game.hud.show_toast("Bismillah. You eat with your right hand, and slowly.")
	else:
		game.hud.show_toast("%s. Alhamdulillah." % name_of(id), 2.0)

func give(n: Node3D, id: String) -> void:
	var who: String = game.actions.name_of(n).get_slice(",", 0)
	await game.actions.meet(n, 0.95)
	game.player.act("give")
	if n.rest_pose == "":
		n.anim.play("give", 0.2)
	await game.actions.wait(1.4)
	game.actions.part(n)
	var worth := float(items[id]["price"]) if int(items[id]["price"]) > 0 else 5.0
	var key: String = game.actions.id_of(n)
	GameState.change_trust(key, clampf(worth * 0.5, 1.0, 8.0))
	if game.actions.first_today("gift", n):
		GameState.deed("people", "gift", "Gave %s to %s" % [name_of(id).to_lower(), who], 1.0 + minf(worth * 0.2, 3.0), {"barakah": 2.0, "who": [key]})
	game.hud.show_toast("%s: \"%s\"" % [who, game.actions.data["give"].pick_random()])
	game.city.promises.gave(key, id)
