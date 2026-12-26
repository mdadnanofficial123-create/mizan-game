extends Node
## Traffic rules, police and fines. Cameras and patrols see some things. Fines come as bills on the phone.

const Roads := preload("res://scripts/world/roads.gd")
const KINDS := {"red_light": ["Driving through a red light", 18, 2], "speeding": ["Driving too fast", 14, 2], "parking": ["Bad parking", 8, 0], "noise": ["Horn near a masjid at prayer time", 10, 1], "crash": ["Hitting something and driving on", 25, 3], "hit_run": ["Leaving somebody you hurt in the road", 120, 6], "no_ticket": ["Riding the train without a ticket", 20, 1], "break_in": ["Forcing the door of a home", 80, 5], "theft": ["Theft", 40, 3], "car_theft": ["Taking somebody's vehicle", 90, 5], "plane_theft": ["Taking an aircraft", 300, 8], "assault": ["Attacking somebody", 60, 4], "fled": ["Not stopping for the police", 60, 5]}
const LIMIT := 15.5  # Metres a second in town, about 56 km/h.
const QUIET := 9.0  # Near a masjid or the school.

var game: Node3D
var fast := 0.0
var last := {}
var asked := false
var fines: Array:
	get: return GameState.city.get_or_add("fines", [])

func start() -> void:
	var v: Dictionary = game.world.venues["police"]
	game.place("v_police", v["at"], 1.7, func() -> String: return "Speak to the duty officer", func() -> void: await desk())

func heat() -> float:
	return float(GameState.city.get("heat", 0.0))

func quiet_zone(p: Vector3) -> bool:
	for id: String in ["old_masjid", "west_masjid"]:
		if p.distance_to(game.world.venues[id]["door"]) < 34.0:
			return true
	return p.distance_to(Vector3(12, 0, -8)) < 30.0 or p.distance_to(Vector3(-55, 0, -12)) < 28.0

func offence(id: String, sure := false) -> void:
	if PrayerClock.hour < float(last.get(id, -9.0)) + 0.25 and PrayerClock.hour >= float(last.get(id, 99.0)):
		return
	last[id] = PrayerClock.hour
	var k: Array = KINDS[id]
	GameState.deed("people", "traffic_" + id, k[0], -1.5, {"choice": id})
	GameState.city["heat"] = minf(10.0, heat() + float(k[2]))
	if sure or randf() < 0.45:
		fines.append({"what": k[0], "cost": k[1], "day": GameState.day})
		game.city.phone.message("Traffic office", "%s. A fine of %d coins. Pay on your phone or at the police station within four days." % [k[0], k[1]])
	if heat() >= 5.0 and game.rides.mode == "drive" and not asked and not game.busy:
		asked = true
		game._guard(pulled_over)

func crashed(c: CharacterBody3D, force: float) -> void:
	game.city.needs.add("stress", force * 0.8)
	if force > 6.0:
		game.hud.show_toast("The whole car shakes. Check that nobody is hurt.")
		for n: Node3D in game.crowd.everyone():
			if n.visible and n.global_position.distance_to(c.global_position) < 5.0:
				offence("crash", true)
				return

func parked(c: CharacterBody3D) -> void:
	var p := c.global_position
	var near := INF
	for e: Array in Roads.edges():
		var a := Roads.at(e[0])
		var b := Roads.at(e[1])
		near = minf(near, Geometry3D.get_closest_point_to_segment(p, a, b).distance_to(p))
	var in_way := near < 2.4
	for s: Dictionary in game.world.Streets.STOPS:
		in_way = in_way or p.distance_to(game.world.Streets.stop_place(s)) < 5.0
	for id: String in ["old_masjid", "west_masjid", "clinic", "hospital"]:
		in_way = in_way or p.distance_to(game.world.venues[id]["door"]) < 3.6
	c.state["bad_park"] = in_way
	if in_way:
		game.hud.show_toast("You have left it in the way of others. Somebody will have to go around, or call the police.", 5.0)

func _physics_process(delta: float) -> void:
	if not GameState.explore or game.rides.mode != "drive":
		return
	var c: CharacterBody3D = game.rides.car
	var top := QUIET if quiet_zone(c.global_position) and not PrayerClock.due().is_empty() else LIMIT
	fast = fast + delta if c.speed > top + 1.5 and c.global_position.z < 144.0 else maxf(0.0, fast - delta * 2.0)
	if fast > 4.0:
		fast = 0.0
		offence("speeding")
		game.hud.show_toast("Too fast for this street." if top == LIMIT else "People are walking to prayer here. Slow down.")
	if c.speed > 6.0:
		GameState.practise("driving", delta * 0.03)

func _unhandled_input(event: InputEvent) -> void:
	if GameState.explore and game.rides.mode == "drive" and event.is_action_pressed("horn") and not event.is_echo():
		game.sound.play("horn")
		for n: Node3D in game.crowd.strangers:
			if n.visible and n.crossing != null and n.global_position.distance_to(game.player.global_position) < 14.0:
				n.speed = 2.2
		if quiet_zone(game.player.global_position) and not PrayerClock.due().is_empty():
			game.hud.show_toast("Inside, forty people lose their place in the recitation.")
			offence("noise")

## New day: old fines grow, badly parked cars get tickets, and tempers cool.
func morning() -> void:
	asked = false
	GameState.city["heat"] = maxf(0.0, heat() - 2.5)
	for f: Dictionary in fines:
		if GameState.day - int(f["day"]) == 4:
			f["cost"] = int(f["cost"]) + 8
			game.city.phone.message("Traffic office", "Your fine is late. It is now %d coins." % int(f["cost"]))
	for c: CharacterBody3D in game.rides.fleet:
		if c.state.get("bad_park", false):
			offence("parking", true)

func owed() -> int:
	return fines.reduce(func(sum: int, f: Dictionary) -> int: return sum + int(f["cost"]), 0)

func pay_all() -> void:
	if fines.is_empty():
		game.hud.show_toast("You owe nothing. Alhamdulillah.")
	elif GameState.spend(owed()):
		fines.clear()
		GameState.city["heat"] = 0.0
		GameState.deed("people", "paid_fines", "Paid your fines", 1.5)
		game.hud.show_toast("Paid. The matter is closed.")
	else:
		game.hud.show_toast("You owe %d coins and have %d." % [owed(), GameState.coins])

func pulled_over() -> void:
	var c: CharacterBody3D = game.rides.car
	c.speed = 0.0
	c.driving = false
	var cost := 20 + int(heat()) * 3
	var pick: int = await game.popup.ask("A police officer", "A blue light in the mirror. She leans down to the window. \"Do you know why I stopped you?\"", ["\"Yes. I was wrong.\" Pay %d coins" % cost, "\"No, and you have nothing on me.\"", "Fold some coins into your papers", "Drive off"])
	c.driving = true
	match pick:
		0:
			GameState.coins = maxi(0, GameState.coins - cost)
			GameState.city["heat"] = 0.0
			GameState.deed("self", "police_stop", "Owned up to a mistake", 3.0, {"choice": "honest"})
			game.hud.show_toast("She tears the sheet in half and hands you the smaller number. \"Drive so that your mother would sit beside you.\"", 5.0)
			GameState.coins += int(cost * 0.4)
		1:
			fines.append({"what": "Several offences", "cost": cost, "day": GameState.day})
			GameState.city["heat"] = 1.0
			game.city.needs.add("stress", 8.0)
			game.hud.show_toast("She writes for a long time, in a very neat hand.")
		2:
			if GameState.trust("police") < 0.0 or randf() < 0.7:
				fines.append({"what": "Offering a bribe", "cost": cost * 2, "day": GameState.day})
				game.hud.show_toast("\"I will pretend that these fell out by accident. Once.\" The fine is double.")
			else:
				GameState.city["heat"] = 0.0
				game.hud.show_toast("The papers come back lighter. Neither of you looks at the other.")
			GameState.coins = maxi(0, GameState.coins - 10)
			GameState.deed("people", "bribe", "Offered a bribe", -9.0, {"choice": "police", "barakah": -6.0, "harmed": "police", "who": ["police"]})
			GameState.change_trust("police", -15.0)
		3:
			offence("fled", true)
			GameState.change_trust("police", -20.0)
	GameState.stats_changed.emit()

func desk() -> void:
	var rows := [{"text": "Pay your fines", "right": owed(), "off": "" if fines.size() > 0 else "You owe nothing"}]
	rows.append({"text": "Hand in something you found", "off": "" if int(GameState.city.get("found", 0)) > 0 else "You have nothing that belongs to someone else"})
	var extra: Array = game.city.extras("police")
	for e: Array in extra:
		rows.append({"text": e[0], "note": e[1]})
	var i: int = await game.sheet.open("Police Station", "\"Peace be upon you. Sit, there is tea.\"", rows)
	match i:
		-1: return
		0: pay_all()
		1:
			GameState.city["found"] = 0
			GameState.change_trust("police", 6.0)
			GameState.deed("people", "handed_in", "Handed in something you found", 5.0, {"barakah": 3.0, "who": ["police"]})
			game.hud.show_toast("He writes it into a very old book. \"Its owner will make dua for somebody without a name tonight.\"", 5.0)
		_: await extra[i - 2][2].call()
