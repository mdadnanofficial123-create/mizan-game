extends Node
## Shops and stalls: buying, selling, haggling, and the small tests of honesty that come with money.

var game: Node3D
var shops: Dictionary = GameState.load_json("res://data/shops.json")
var deal := {}  # Discount won by haggling, for one day.
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.randomize()
	for id: String in shops:
		shops[id]["name"] = preload("res://scripts/world/shop_names.gd").of(shops[id].get("venue", id), shops[id]["name"])
	for id: String in shops:
		var s: Dictionary = shops[id]
		if s.has("at"):
			game.place("shop_" + id, Vector3(s["at"][0], s["at"][1], s["at"][2]), 1.7, func() -> String: return ("Shop at %s" % s["name"] if is_open(id) else "%s is closed" % s["name"]) if GameState.explore else "", func() -> void: await visit(id))

func start() -> void:
	for id: String in shops:
		var s: Dictionary = shops[id]
		if s.has("venue"):
			game.place("shop_" + id, game.world.venues[s["venue"]]["at"], 1.7, func() -> String: return "Shop at %s" % s["name"] if is_open(id) else "%s is closed" % s["name"], func() -> void: await visit(id))

## A shop in a house has the hours of its door.
func hours(id: String) -> Array:
	return game.world.venues[shops[id]["venue"]]["hours"] if shops[id].has("venue") else shops[id]["hours"]

func is_open(id: String) -> bool:
	var h: Array = hours(id)
	return PrayerClock.hour >= float(h[0]) and PrayerClock.hour < float(h[1])

## What one costs here today. Selling brings less than buying.
func price(item: String, shop: String, selling := false) -> int:
	var base := float(game.city.bag.items[item]["price"])
	if base <= 0.0:
		base = 5.0
	base *= game.city.market_factor(item)
	base *= 1.0 - clampf(float(GameState.city.get("name", 0.0)) / 100.0, -0.5, 0.5) * (0.2 if not selling else -0.2)
	var trust := clampf(GameState.trust("shop_" + shop) / 100.0, -0.5, 0.5)
	if selling:
		return maxi(1, int(round(base * (0.62 + trust * 0.2 + 0.03 * GameState.skill("trade")))))
	return maxi(1, int(round(base * (1.0 - trust * 0.2) * (1.0 - float(deal.get(shop, 0.0))))))

func visit(id: String) -> void:
	var s: Dictionary = shops[id]
	if id.begins_with("market_") and game.city.keepers.in_ruins(game.player.global_position):
		game.hud.show_toast("There is nothing to buy here until the stall stands again.")
		return
	if not is_open(id):
		game.hud.show_toast("Closed. It opens at %s." % PrayerClock.clock_text(float(hours(id)[0])))
		return
	if GameState.trust("shop_" + id) < -30.0:
		await game.popup.ask(s["keeper"], "\"After what you did, I would rather you bought your things somewhere else.\"", ["I understand"])
		if not await game.city.make_right("shop_" + id, s["keeper"]):
			return
	while true:
		var rows := [{"text": "Buy"}]
		if s["buys"].size() > 0:
			rows.append({"text": "Sell"})
		if s.get("haggle", false):
			rows.append({"text": "Ask for a better price", "off": "You have agreed on a price for today" if deal.has(id) else ""})
		for extra: Array in game.city.extras(id):
			rows.append({"text": extra[0], "note": extra[1]})
		var i: int = await game.sheet.open(s["name"], "%s. You have %d coins." % [s["keeper"], GameState.coins], rows)
		if i < 0:
			return
		match rows[i]["text"]:
			"Buy": await _buy(id)
			"Sell": await _sell(id)
			"Ask for a better price": await _haggle(id)
			_:
				for extra: Array in game.city.extras(id):
					if extra[0] == rows[i]["text"]:
						await extra[2].call()
						return

func _buy(id: String) -> void:
	var s: Dictionary = shops[id]
	var spent := 0
	while true:
		var rows: Array = s["sells"].map(func(k: String) -> Dictionary:
			var have: int = game.city.bag.count(k) + game.city.bag.count(k, "store")
			return {"text": game.city.bag.name_of(k), "note": "You have %d" % have if have > 0 else "", "right": price(k, id), "off": "" if GameState.coins >= price(k, id) else "Not enough coins"})
		var i: int = await game.sheet.open(s["name"], "You have %d coins. The bag weighs %.1f of %.0f kg." % [GameState.coins, game.city.bag.weight(), game.city.bag.most()], rows)
		if i < 0:
			break
		var item: String = s["sells"][i]
		var cost := price(item, id)
		if GameState.spend(cost):
			spent += cost
			game.city.bag.add(item)
			game.sound.play("till")
			game.city.service.hand_over(item)
			GameState.city["bought"] = int(GameState.city.get("bought", 0)) + 1
	if spent > 0:
		GameState.practise("trade", 0.5)
		GameState.change_trust("shop_" + id, 0.5)
		if rng.randf() < 0.16:
			await wrong_change(id, spent)

## The keeper miscounts. Nobody else will ever know.
func wrong_change(id: String, spent: int) -> void:
	var s: Dictionary = shops[id]
	var extra := maxi(2, int(spent * 0.5))
	if rng.randf() < 0.6:
		GameState.coins += extra
		GameState.stats_changed.emit()
		var pick: int = await game.popup.ask("In your hand", "Outside the door you count the change. There are %d coins too many." % extra, ["Return them", "Keep them", "Give to charity"], 1)
		match pick:
			0:
				GameState.spend(extra)
				GameState.change_trust("shop_" + id, 8.0)
				GameState.deed("people", "wrong_change", "Returned %d coins given by mistake" % extra, 6.0, {"choice": "returned", "barakah": 3.0, "who": ["shop_" + id]})
				game.hud.show_toast("%s counts twice, then looks at you for a moment. \"May Allah bless what is yours.\"" % s["keeper"], 5.0)
			1:
				GameState.deed("people", "wrong_change", "Kept coins that were not yours", -5.0, {"choice": "kept", "barakah": -4.0, "harmed": "shop_" + id, "who": ["shop_" + id]})
				GameState.city["income"]["wrong"] = int(GameState.city["income"]["wrong"]) + extra
			2:
				GameState.spend(extra)
				GameState.deed("people", "wrong_change", "Gave away money that belonged to the shop", -1.0, {"choice": "given_away", "harmed": "shop_" + id, "who": ["shop_" + id]})
				game.hud.comment("A good box, with money that was not yours to give.")
	else:
		var pick: int = await game.popup.ask("In your hand", "Outside the door you count the change. You are %d coins short." % extra, ["Ask politely", "Let it go", "Shout about it"], 1)
		match pick:
			0:
				GameState.practise("calm", 2.0)
				game.hud.show_toast("\"Forgive me, my eyes.\" The coins are in your hand before you finish the sentence.")
			1:
				GameState.coins = maxi(0, GameState.coins - extra)
				GameState.deed("people", "short_change", "Let a small loss go", 2.0, {"choice": "forgave", "barakah": 2.0})
			2:
				GameState.change_trust("shop_" + id, -12.0)
				game.city.needs.add("stress", 8.0)
				GameState.deed("self", "short_change", "Shamed someone over a mistake", -3.0, {"choice": "shouted", "who": ["shop_" + id]})
				game.hud.comment("You get your coins. Everyone in the shop looks at the floor.")

func _sell(id: String) -> void:
	var s: Dictionary = shops[id]
	while true:
		var stacks: Array = game.city.bag.list().filter(func(k: Array) -> bool: return game.city.bag.items[k[0]]["kind"] in s["buys"] and not game.city.bag.spoiled(k))
		var i: int = await game.sheet.open("Sell to " + s["keeper"], "You have %d coins." % GameState.coins + ("" if stacks.size() > 0 else "\nYou have nothing they want."), stacks.map(func(k: Array) -> Dictionary: return {"text": "%s  x%d" % [game.city.bag.name_of(k[0]), int(k[1])], "right": price(k[0], id, true)}))
		if i < 0:
			return
		var item: String = stacks[i][0]
		var pays := price(item, id, true)
		if int(game.city.bag.items[item]["weight"]) >= 2 and rng.randf() < 0.2:
			var pick: int = await game.popup.ask(s["keeper"], "\"Anything wrong with it?\" There is a crack on the underside. You saw it this morning.", ["Show the crack", "\"Nothing at all\""])
			if pick == 0:
				pays = maxi(1, int(pays * 0.7))
				GameState.deed("people", "hidden_fault", "Showed a fault before selling", 5.0, {"choice": "honest", "barakah": 4.0, "who": ["shop_" + id]})
				GameState.change_trust("shop_" + id, 6.0)
			else:
				GameState.deed("people", "hidden_fault", "Hid a fault to get a better price", -7.0, {"choice": "hid", "barakah": -5.0, "harmed": "shop_" + id, "who": ["shop_" + id]})
				GameState.change_trust("shop_" + id, -10.0)
		game.city.bag.take(item)
		GameState.earn(pays)
		GameState.practise("trade", 1.5)
		game.sound.play("till")
		game.city.service.hand_over(item, true)

func _haggle(id: String) -> void:
	var s: Dictionary = shops[id]
	var pick: int = await game.popup.ask(s["keeper"], "\"These prices are already for friends.\"", ["Ask for a better price", "Offer half", "Claim it is cheaper elsewhere", "Leave it"], game.popup.LAST)
	var skill := GameState.skill("trade")
	var luck := rng.randf() + skill * 0.08 + GameState.trust("shop_" + id) * 0.006
	match pick:
		0:
			deal[id] = 0.06 + 0.02 * skill if luck > 0.25 else 0.03
			game.hud.show_toast("\"For you, a little less. Do not tell my wife.\"")
		1:
			deal[id] = 0.15 + 0.02 * skill if luck > 0.6 else 0.0
			game.hud.comment("\"Come back, come back. Fine.\"" if luck > 0.6 else "He lets you walk. You turn around after ten steps, and the price is what it was.")
		2:
			deal[id] = 0.14
			GameState.deed("people", "haggle_lie", "Lied to lower a price", -3.0, {"choice": "lied", "barakah": -2.0, "who": ["shop_" + id]})
			if rng.randf() < 0.4:
				GameState.change_trust("shop_" + id, -8.0)
				game.hud.show_toast("\"Really? My brother runs that stall.\" He lowers the price, and his voice.")
	if pick < 3:
		GameState.practise("trade", 3.0)
