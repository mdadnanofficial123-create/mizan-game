extends Node
## The vehicles you own: fuel, wear, repair, paint, better parts, buying, selling and parking.

const SERVICE := {"engine": ["Engine service", 70], "tyres": ["New tyres", 60], "brakes": ["Brakes", 45], "steering": ["Set the steering straight", 40], "gearbox": ["Gearbox", 60], "lamps": ["New lamps", 20], "glass": ["New windows", 50], "dents": ["Straighten the body", 65]}
const UPS := {"engine": ["Tuned engine", 220], "brakes": ["Better brakes", 140], "tyres": ["Grippy tyres", 130]}
const PAINT := {"Sea blue": "33506e", "Sand": "d8c9a4", "Olive": "6f7a5c", "Wine": "7a2f34", "White": "e9e6de", "Charcoal": "2b2f35", "Amber": "c98a2e", "Teal": "2f7d6b"}

var game: Node3D
var kinds: Dictionary = GameState.load_json("res://data/vehicles.json")
var list: Array:
	get: return GameState.city.get_or_add("vehicles", [])
var rng := RandomNumberGenerator.new()

func new_state(kind: String, color: String, used := false) -> Dictionary:
	return {"kind": kind, "color": color, "fuel": float(kinds[kind]["tank"]) * (0.35 if used else 0.8), "engine": rng.randf_range(45, 80) if used else 100.0, "tyres": rng.randf_range(35, 75) if used else 100.0,
		"brakes": rng.randf_range(40, 80) if used else 100.0, "steering": 100.0, "gearbox": rng.randf_range(55, 95) if used else 100.0, "lamps": 100.0, "glass": 100.0, "dents": rng.randf_range(5, 35) if used else 0.0, "dirt": 0.0, "km": 0.0, "ups": {}, "at": []}

func start() -> void:
	rng.randomize()
	if list.is_empty():
		var s := new_state("family", "4f7a8c")
		s["fuel"] = 22.0
		s["tyres"] = 78.0
		s["engine"] = 82.0
		s["at"] = [-21.0, 0.02, -7.1, -PI / 2]
		list.append(s)
	var first := true
	for s: Dictionary in list:
		s.merge({"steering": 100.0, "gearbox": 100.0, "lamps": 100.0, "glass": 100.0})  # Older saves do not know these parts.
		if first:
			var c: CharacterBody3D = game.rides.car
			c.spec = kinds[s["kind"]]
			c.state = s
			c.dress(Color(s["color"]))
			_put(c)
			first = false
		else:
			_put(game.rides.new_car(s))
	for c: CharacterBody3D in game.rides.fleet:
		c.ran_dry.connect(func() -> void: game.hud.show_toast("The engine coughs and stops. The tank is empty. A fuel can, or a push to the station.", 6.0))
	var fuel: Vector3 = game.world.places["fuel"]["pos"]
	for off: Vector3 in [Vector3.ZERO, Vector3(10, 0, 0)]:
		game.place("pump", fuel + off, 3.4, func() -> String: return "Fill the tank" if near_car(9.0) != null else "", func() -> void: await fill())
	for id: String in ["garage", "tyres"]:
		game.place("v_" + id, game.world.venues[id]["at"], 1.7, func() -> String: return "Talk to the " + str(game.world.venues[id]["who"]), func() -> void: await workshop(id))
	game.place("v_dealer", game.world.venues["dealer"]["at"], 1.7, func() -> String: return "Look at the cars", func() -> void: await dealer())
	game.city.uses["jerrycan"] = ["Pour it into the tank", _pour]
	game.city.uses["tyre_kit"] = ["Mend a tyre", _patch]

func _put(c: CharacterBody3D) -> void:
	var at: Array = c.state["at"]
	if at.size() == 4:
		c.global_position = Vector3(at[0], at[1], at[2])
		c.rotation.y = at[3]

func near_car(reach := 8.0) -> CharacterBody3D:
	var best: CharacterBody3D = null
	for c: CharacterBody3D in game.rides.fleet:
		var d: float = c.global_position.distance_to(game.player.global_position)
		if d < reach and c.visible:
			best = c
			reach = d
	return best

## Called when the driver gets out.
func left(c: CharacterBody3D) -> void:
	c.state["at"] = [c.global_position.x, c.global_position.y, c.global_position.z, c.rotation.y]
	game.city.law.parked(c)

func left_all() -> void:
	for c: CharacterBody3D in game.rides.fleet:
		if not c.state.is_empty():
			c.state["at"] = [c.global_position.x, c.global_position.y, c.global_position.z, c.rotation.y]

# --- Fuel --------------------------------------------------------------------

func fill() -> void:
	var c := near_car(9.0)
	if c == null:
		return
	var tank := float(c.spec["tank"])
	var need := tank - float(c.state["fuel"])
	var each: float = 0.8 * game.city.market_factor("fuel")
	var full := maxi(1, int(ceil(need * each)))
	var i: int = await game.sheet.open("Fuel", "%d of %d litres in the tank. One litre costs %.1f. You have %d coins." % [int(c.state["fuel"]), int(tank), each, GameState.coins], [
		{"text": "Fill it up", "right": full, "off": "" if GameState.coins >= full and need > 1.0 else ("The tank is full" if need <= 1.0 else "Not enough coins")}, {"text": "Ten litres", "right": int(ceil(10 * each)), "off": "" if GameState.coins >= int(ceil(10 * each)) and need > 10.0 else "Not now"}])
	if i < 0:
		return
	GameState.spend(full if i == 0 else int(ceil(10 * each)))
	c.state["fuel"] = tank if i == 0 else float(c.state["fuel"]) + 10.0
	game.sound.play("till")
	game.hud.comment("The tank holds %d litres." % int(c.state["fuel"]))

func _pour() -> void:
	var c := near_car(5.0)
	if c == null:
		game.hud.show_toast("Stand beside your vehicle first.")
		return
	game.city.bag.take("jerrycan")
	c.state["fuel"] = minf(float(c.spec["tank"]), float(c.state["fuel"]) + 5.0)
	game.player.act("interact")
	game.hud.comment("Five litres. Enough to reach a pump.")

func _patch() -> void:
	var c := near_car(5.0)
	if c == null:
		game.hud.show_toast("Stand beside your vehicle first.")
		return
	var how: float = await game.hands.play("order", "Mending a tyre", GameState.skill("mechanics"))
	GameState.practise("mechanics", 4.0)
	if how > 0.4:
		game.city.bag.take("tyre_kit")
		c.state["tyres"] = minf(100.0, float(c.state["tyres"]) + 25.0 * how + 10.0)
	game.hud.comment("The tyre holds air again." if how > 0.4 else "It hisses at you. Try again.")

# --- Workshop ----------------------------------------------------------------

func about(s: Dictionary) -> String:
	return "Fuel %d l, engine %d%%, tyres %d%%, brakes %d%%, steering %d%%, gears %d%%, dents %d%%, %.1f km" % [int(s["fuel"]), int(s["engine"]), int(s["tyres"]), int(s["brakes"]), int(s.get("steering", 100.0)), int(s.get("gearbox", 100.0)), int(s["dents"]), float(s["km"])]

func workshop(id: String) -> void:
	while true:
		var c := near_car(34.0)
		if c == null:
			var talk: Array = game.city.extras(id)
			var k: int = await game.sheet.open(game.world.venues[id]["name"], "\"Bring me something with wheels and I will tell you what is wrong with it.\"", talk.map(func(e: Array) -> Dictionary: return {"text": e[0], "note": e[1]}))
			if k >= 0:
				await talk[k][2].call()
			return
		var s: Dictionary = c.state
		var rows := []
		var acts := []
		for part: String in SERVICE:
			var gone := float(s["dents"]) if part == "dents" else 100.0 - float(s[part])
			var cost := maxi(3, int(gone * float(SERVICE[part][1]) / 100.0))
			rows.append({"text": SERVICE[part][0], "right": cost, "off": "Nothing to do" if gone < 3.0 else ("" if GameState.coins >= cost else "Not enough coins")})
			acts.append(["pay", part, cost])
		rows.append({"text": "Work on it yourself", "note": "Costs 5 for the bench. Your mechanics skill decides how much it helps", "right": 5, "off": "" if GameState.coins >= 5 else "Not enough coins"})
		acts.append(["self"])
		rows.append({"text": "Wash it", "right": 4, "off": "It is clean" if float(s["dirt"]) < 5.0 else ""})
		acts.append(["wash"])
		rows.append({"text": "New paint", "right": 40, "off": "" if GameState.coins >= 40 else "Not enough coins"})
		acts.append(["paint"])
		for up: String in UPS:
			var have := int(s["ups"].get(up, 0))
			var price: int = int(UPS[up][1]) * (have + 1)
			rows.append({"text": "%s %d" % [UPS[up][0], have + 1], "right": price, "off": "The best there is" if have >= 2 else ("" if GameState.coins >= price else "Not enough coins")})
			acts.append(["up", up, price])
		for e: Array in game.city.extras(id):
			rows.append({"text": e[0], "note": e[1]})
			acts.append(["extra", e[2]])
		var i: int = await game.sheet.open(c.spec["name"], about(s), rows)
		if i < 0:
			return
		var a: Array = acts[i]
		match a[0]:
			"pay":
				GameState.spend(a[2])
				s[a[1]] = 0.0 if a[1] == "dents" else 100.0
				c.windows()
			"self":
				GameState.spend(5)
				var how: float = await game.hands.play(["order", "timing", "steady"].pick_random(), "On the bench: " + str(c.spec["name"]).to_lower(), GameState.skill("mechanics"))
				GameState.practise("mechanics", 5.0 + 5.0 * how)
				var help: float = (12.0 + 8.0 * GameState.skill("mechanics")) * how
				for part: String in ["engine", "tyres", "brakes", "steering", "gearbox"]:
					s[part] = minf(100.0, float(s[part]) + help)
				s["dents"] = maxf(0.0, float(s["dents"]) - help)
				PrayerClock.advance(0.5)
				game.hud.comment("Half an hour, black hands, and it runs better." if how > 0.4 else "Two screws are left over. That is never good.")
			"wash":
				GameState.spend(4)
				s["dirt"] = 0.0
			"paint":
				var k: int = await game.sheet.open("New paint", "Forty coins for any colour.", PAINT.keys().map(func(n: String) -> Dictionary: return {"text": n}))
				if k >= 0:
					GameState.spend(40)
					s["color"] = PAINT.values()[k]
					c.dress(Color(s["color"]))
			"up":
				GameState.spend(a[2])
				s["ups"][a[1]] = int(s["ups"].get(a[1], 0)) + 1
			"extra":
				await a[1].call()
				return
		game.sound.play("till")

# --- Buying and selling ------------------------------------------------------

func worth(s: Dictionary) -> int:
	var whole := (float(s["engine"]) + float(s["tyres"]) + float(s["brakes"]) + 100.0 - float(s["dents"])) / 400.0
	var extra := 0.0
	for up: String in s["ups"]:
		extra += float(UPS[up][1]) * 0.4 * int(s["ups"][up])
	return int(float(kinds[s["kind"]]["price"]) * whole * 0.6 + extra)

func offers() -> Array:
	var r := RandomNumberGenerator.new()
	@warning_ignore("integer_division")
	r.seed = 90 + GameState.day / 3
	var out := []
	for k: String in ["hatch", "scooter", "motorbike", "tuktuk", "quad", "van", "pickup", "truck", "sedan", "sport"]:
		out.append({"kind": k, "used": false, "price": int(kinds[k]["price"]), "color": PAINT.values()[r.randi() % 8]})
	for i in 3:
		var k: String = ["hatch", "motorbike", "van", "pickup", "family", "scooter", "tuktuk"][r.randi() % 7]
		out.append({"kind": k, "used": true, "price": int(float(kinds[k]["price"]) * r.randf_range(0.35, 0.55)), "color": PAINT.values()[r.randi() % 8], "fault": r.randf() < 0.5})
	return out

func dealer() -> void:
	while true:
		var i: int = await game.sheet.open("Car Dealer", "\"Everything here drives. Most of it stops, too.\" You have %d coins." % GameState.coins, [{"text": "Buy"}, {"text": "Sell one of yours", "off": "" if list.size() > 1 else "You need the one you have"}] + game.city.extras("dealer").map(func(e: Array) -> Dictionary: return {"text": e[0], "note": e[1]}))
		if i < 0:
			return
		if i == 0:
			await _buy()
		elif i == 1:
			await _sell()
		else:
			await game.city.extras("dealer")[i - 2][2].call()
			return

func _buy() -> void:
	var all := offers()
	var i: int = await game.sheet.open("For sale", "You have %d coins." % GameState.coins, all.map(func(o: Dictionary) -> Dictionary:
		var k: Dictionary = kinds[o["kind"]]
		return {"text": ("Used: " if o["used"] else "") + str(k["name"]), "note": "Speed %d, grip %d, carries %d kg, tank %d l" % [int(float(k["top"]) * 3.6), int(float(k["grip"]) * 100), int(k["load"]), int(k["tank"])], "right": o["price"], "off": "" if GameState.coins >= int(o["price"]) else "Not enough coins"}))
	if i < 0:
		return
	var o: Dictionary = all[i]
	var price: int = o["price"]
	if o["used"]:
		var ways := ["Buy it", "Look under the bonnet", "Leave it"]
		var pick: int = await game.popup.ask("Car dealer", "\"One owner. A doctor. Drove it only on Fridays.\"", ways, game.popup.LAST)
		if pick == 1:
			PrayerClock.advance(0.2)
			GameState.practise("mechanics", 2.0)
			if o["fault"] and GameState.skill("mechanics") >= 1:
				price = int(price * 0.7)
				pick = await game.popup.ask("Car dealer", "The frame has been welded, badly. You put your finger on it. He sighs. \"%d, and we do not speak of the doctor.\"" % price, ["Buy it", "Leave it"], game.popup.LAST)
				pick = 0 if pick == 0 else 2
			else:
				pick = await game.popup.ask("Car dealer", "It looks like an engine. \"Satisfied?\"" if GameState.skill("mechanics") < 1 else "Clean, dry and honest. You nod.", ["Buy it", "Leave it"], game.popup.LAST)
				pick = 0 if pick == 0 else 2
		if pick == 2:
			return
	if not GameState.spend(price):
		return
	var s := new_state(o["kind"], o["color"], o["used"])
	if o.get("fault", false):
		s["engine"] = 30.0
	var door: Vector3 = game.world.venues["dealer"]["door"]
	s["at"] = [door.x + 5.0 + 3.0 * (list.size() % 3), 0.02, door.z + 2.5, 0.0]
	list.append(s)
	var c: CharacterBody3D = game.rides.new_car(s)
	c.ran_dry.connect(func() -> void: game.hud.show_toast("The tank is empty."))
	_put(c)
	game.sound.play("till")
	game.hud.show_toast("The keys are yours. It stands outside the door.", 5.0)

func _sell() -> void:
	var i: int = await game.sheet.open("Sell to the car dealer", "He will only take what he can see from the door.", list.map(func(s: Dictionary) -> Dictionary: return {"text": kinds[s["kind"]]["name"], "note": about(s), "right": worth(s), "off": "" if _node(s).global_position.distance_to(game.player.global_position) < 40.0 else "It is not here"}))
	if i < 0:
		return
	var s: Dictionary = list[i]
	var pays := worth(s)
	if float(s["engine"]) < 60.0:
		var pick: int = await game.popup.ask("Car dealer", "\"Runs well?\" The engine does not run well. You know the sound by heart.", ["Tell the truth", "\"Like a dream\""])
		if pick == 0:
			GameState.deed("people", "car_fault", "Told a buyer about a fault", 6.0, {"choice": "honest", "barakah": 4.0, "who": ["at_dealer"]})
			pays = int(pays * 0.85)
		else:
			GameState.deed("people", "car_fault", "Hid a fault from a buyer", -9.0, {"choice": "hid", "barakah": -6.0, "harmed": "at_dealer", "who": ["at_dealer"]})
			pays = int(pays * 1.2)
	var c := _node(s)
	game.rides.fleet.erase(c)
	if game.rides.car == c:
		game.rides.car = game.rides.fleet[0]
	c.queue_free()
	list.erase(s)
	GameState.earn(pays, "clean" if float(s["engine"]) >= 60.0 else "doubtful")
	game.sound.play("till")

func _node(s: Dictionary) -> CharacterBody3D:
	for c: CharacterBody3D in game.rides.fleet:
		if is_same(c.state, s):
			return c
	return null
