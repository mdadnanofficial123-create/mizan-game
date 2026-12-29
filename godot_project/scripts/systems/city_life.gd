extends Node
## Brings the systems of the open city together: body, bag, shops, kitchen, promises, phone and repairs.
## In the story they stay asleep. Later phases add their own systems here.

const Sheet := preload("res://scripts/ui/sheet.gd")
const Hands := preload("res://scripts/ui/hands.gd")
const Wires := preload("res://scripts/ui/wires.gd")
const SKILLS := {"trade": "Trade", "mechanics": "Mechanics", "cooking": "Cooking", "driving": "Driving", "calm": "Calming people", "aid": "First aid", "fitness": "Fitness", "defence": "Self-defence", "knowledge": "Knowledge", "photography": "Photography", "fishing": "Fishing", "archery": "Archery", "flying": "Flying", "riding": "Riding", "growing": "Growing things", "sleight": "Quick hands"}
const PARTS := {"banter": "banter", "needs": "needs", "bag": "bag", "trade": "trade", "kitchen": "kitchen", "promises": "promises", "phone": "phone", "books": "books", "taps": "taps", "quran": "quran", "repairs": "repairs", "garage": "garage", "law": "law", "atlas": "atlas", "folk": "folk", "works": "works", "director": "director", "body": "body", "meals": "meals", "impact": "impact", "wreck": "wreck", "nerve": "nerve", "mind": "mind", "gym": "gym", "harm": "harm", "homes": "homes", "trains": "trains", "flights": "flights", "boats": "boats", "arms": "arms", "belongings": "belongings", "grapple": "grapple", "theft": "theft", "guide": "guide", "physique": "physique", "pilot": "pilot", "places": "places", "blocks": "blocks", "peril": "peril", "service": "service", "pursuit": "pursuit", "lift": "lift", "heft": "heft", "footing": "footing", "water": "water", "gusts": "gusts", "breakage": "breakage", "stock": "stock", "tumble": "tumble", "rollover": "rollover", "stick": "stick", "drivers": "drivers", "shoes": "shoes", "washing": "washing", "feeding": "feeding", "keepers": "keepers", "stains": "stains", "mirrors": "mirrors", "closing": "closing"}
const MONTHS := ["Muharram", "Safar", "Rabi al-Awwal", "Rabi al-Thani", "Jumada al-Ula", "Jumada al-Akhirah", "Rajab", "Sha'ban", "Ramadan", "Shawwal", "Dhul Qa'dah", "Dhul Hijjah"]
const WEEK := ["Saturday", "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday"]

var game: Node3D
var needs: Node
var stains: Node
var mirrors: Node
var closing: Node
var arms: Node
var belongings: Node
var footing: Node
var stick: Node
var drivers: Node
var shoes: Node
var washing: Node
var feeding: Node
var keepers: Node
var grapple: Node
var theft: Node
var guide: Node
var physique: Node
var pilot: Node
var places: Node
var peril: Node
var service: Node
var pursuit: Node
var lift: Node
var blocks: Node
var breakage: Node
var stock: Node
var tumble: Node
var heft: Node
var water: Node
var gusts: Node
var bag: Node
var trade: Node
var kitchen: Node
var promises: Node
var phone: Node
var books: Node
var taps: Node
var quran: Node
var repairs: Node
var garage: Node
var rollover: Node
var law: Node
var atlas: Node
var folk: Node
var banter: Node
var works: Node
var director: Node
var body: Node
var meals: Node
var impact: Node
var wreck: Node
var nerve: Node
var mind: Node
var gym: Node
var harm: Node
var homes: Node
var trains: Node
var flights: Node
var boats: Node
var uses := {}  # Item: [what the button says, action].
var on: bool:
	get: return GameState.explore

func setup(g: Node3D) -> void:
	game = g
	g.sheet = Sheet.new()
	g.get_node("UI").add_child(g.sheet)
	g.hands = Hands.new()
	g.get_node("UI").add_child(g.hands)
	g.wires = Wires.new()
	g.get_node("UI").add_child(g.wires)
	for id: String in PARTS:
		var n: Node = load("res://scripts/systems/%s.gd" % PARTS[id]).new()
		n.game = g
		set(id, n)
	for id: String in PARTS:
		add_child(get(id))
	GameState.learned.connect(func(id: String, level: int) -> void: game.hud.show_toast("%s: level %d." % [SKILLS.get(id, id), level]))

## Runs once the whole scene stands. Only in the open city.
func start() -> void:
	for id: String in PARTS:
		if get(id).has_method("start"):
			get(id).start()
	phone.apps["Fines"] = [func() -> String: return "%d coins to pay" % law.owed(), func() -> bool:
		law.pay_all()
		return true]
	var m: Array = GameState.city.get("mark", [])
	if m.size() == 2:
		atlas.set_mark(Vector2(m[0], m[1]), GameState.city.get("mark_name", ""))

func _unhandled_input(event: InputEvent) -> void:
	if not on or game.busy or game.player.frozen or event.is_echo():
		return
	var what: Variant = null
	for pair: Array in [["bag", bag.open], ["phone", phone.open], ["notes", phone.notes]]:
		if event.is_action_pressed(pair[0]):
			what = pair[1]
	if what != null and game.rides.mode in ["", "bike"]:
		get_viewport().set_input_as_handled()
		game._guard(what)

## Saves this very moment, with the hour and the place.
func save() -> void:
	GameState.city["hour"] = PrayerClock.hour
	var p: Vector3 = game.player.global_position
	garage.left_all()
	GameState.city["at"] = [p.x, p.y, p.z] if game.rides.mode in ["", "bike"] and not game.player.swimming and game.player.ladder.is_empty() else []
	GameState.save_game()
	GameState.city.erase("hour")

## Goes on from a saved moment. False when the day starts from the bed.
func resume() -> bool:
	if not GameState.city.has("hour"):
		return false
	PrayerClock.hour = float(GameState.city["hour"])
	GameState.city.erase("hour")
	var at: Array = GameState.city.get("at", [])
	if at.size() == 3:
		game.player.global_position = Vector3(at[0], float(at[1]) + 0.1, at[2])
	return true

# --- The day -----------------------------------------------------------------

func date_text() -> String:
	var d := GameState.day + 9
	@warning_ignore("integer_division")
	return "%s, %d %s" % [WEEK[GameState.day % 7], d % 30 + 1, MONTHS[(6 + d / 30) % 12]]

## Called each morning, after the night has been slept.
func morning() -> void:
	if not on:
		return
	trade.deal.clear()
	needs.warned.clear()
	law.morning()
	folk.morning()
	works.morning()
	harm.morning()
	mind.morning()
	homes.morning()
	body.morning()
	physique.morning()
	pilot.morning()
	theft.morning()
	breakage.morning()
	stock.morning()
	game.rides.trample.morning()
	if GameState.day % 7 == 0:
		GameState.city["screen"] = 0.0
	if GameState.day > 0:
		_groceries()

func _groceries() -> void:
	var pool := ["bread", "milk", "eggs", "onion", "tomato", "rice", "apple", "tea", "oil", "cheese"].filter(func(i: String) -> bool: return bag.count(i, "store") == 0)
	pool.shuffle()
	var ask := pool.slice(0, 2)
	if ask.is_empty() or promises.list().any(func(p: Dictionary) -> bool: return p["who"] == "mother"):
		return
	var words: String = " and ".join(ask.map(func(i: String) -> String: return bag.name_of(i).to_lower()))
	phone.message("Mother", "Could you bring %s before Maghrib? We have guests in mind." % words, {"id": "groceries", "items": ask, "answers": ["In sha' Allah, I will bring them", "I cannot today, I am sorry"]})

func replied(r: Dictionary, pick: int) -> void:
	if r.get("id") == "enc":
		await director.answered(r, pick)
		return
	if r.get("id") == "groceries" and pick == 0:
		promises.make("mother", "Mother", "Bring %s home" % " and ".join((r["items"] as Array).map(func(i: String) -> String: return bag.name_of(i).to_lower())), "bring", {"items": r["items"], "by": 18.25, "thanks": "Mother: \"And you remembered the good kind. May Allah be pleased with you.\""})

## The bed: a nap, the night, or a long sleep that costs Fajr.
func bed() -> void:
	var late := PrayerClock.is_bedtime()
	var due := PrayerClock.due()
	var rows := [["Lie down for an hour", 1.0]]
	if late:
		rows.append(["Sleep until just before Fajr", 0.0])
		rows.append(["Sleep until mid-morning", 9.0])
	rows.append(["Get up again", -1.0])
	var pick: int = await game.popup.ask("Your bed", "%s has not been prayed yet." % due["name"] if not due.is_empty() else "How long will you sleep?", rows.map(func(r: Array) -> String: return r[0]))
	var h: float = rows[pick][1]
	if h < 0.0:
		return
	var place: Dictionary = game.world.get_meta("bed", {})
	if not place.is_empty():
		await game.player.lie_on(place)
	await game.hud.fade_to(1.0)
	if h == 1.0:
		PrayerClock.advance(1.0)
		needs.pass_time(1.0, true)
		game.hud.fade_to(0.0)
		await game.player.leave_bed(place)
		return
	var slept := 24.0 - PrayerClock.hour + (PrayerClock.WAKE if h == 0.0 else h)
	if GameState.prayed.size() == 5:
		GameState.record("Prayed all five prayers", 5.0, 3.0)
	if not GameState.prayed.has("isha"):
		PrayerClock.prayer_missed.emit(PrayerClock.PRAYERS[4])
	needs.pass_time(slept, true)
	GameState.next_day()
	await game.begin_day()
	if h > 0.0:
		PrayerClock.advance(h - PrayerClock.hour)

## A prayer that was missed is owed until it is made up.
func missed(p: Dictionary) -> void:
	GameState.city["qada"].append(p["id"])
	GameState.deed("allah", "prayer_missed", "Missed " + str(p["name"]), -8.0, {"choice": p["id"]})
	needs.add("stress", 5.0)
	game.hud.show_toast("The time for %s has passed. It is still owed, and can be made up on any prayer mat." % p["name"], 5.0)

func owed() -> Dictionary:
	var q: Array = GameState.city.get("qada", [])
	for p: Dictionary in PrayerClock.PRAYERS:
		if q.size() > 0 and p["id"] == q[0]:
			return p
	return {}

func paid_back(p: Dictionary) -> void:
	GameState.city["qada"].erase(p["id"])
	GameState.deed("allah", "prayer_made_up", "Made up " + str(p["name"]), 4.0, {"choice": p["id"], "barakah": 1.0})
	needs.add("stress", -8.0)

# --- Small things other systems ask for --------------------------------------

func skills_text() -> String:
	var out: Array[String] = []
	for id: String in SKILLS:
		if GameState.skill(id) > 0:
			out.append("%s %d" % [SKILLS[id], GameState.skill(id)])
	return ", ".join(out) if out.size() > 0 else "Nothing special yet. Skills grow by doing."

func lead(id: String, title: String, text: String) -> void:
	for l: Dictionary in GameState.city["leads"]:
		if l["id"] == id:
			l["text"] = text
			return
	GameState.city["leads"].append({"id": id, "title": title, "text": text})
	game.hud.comment("Written in your notebook: " + title)

func close_lead(id: String) -> void:
	GameState.city["leads"] = GameState.city["leads"].filter(func(l: Dictionary) -> bool: return l["id"] != id)

## How the neighbourhood speaks about you, -100 to 100.
func good_name(by: float) -> void:
	GameState.city["name"] = clampf(float(GameState.city.get("name", 0.0)) + by, -100.0, 100.0)

## Weather moves prices. Later phases add news and supply.
func market_factor(item: String) -> float:
	match game.weather.now:
		"rain": return 1.5 if item == "umbrella" else 1.0
		"storm": return float({"umbrella": 1.7, "fish": 1.5, "tomato": 1.25, "apple": 1.2, "orange": 1.2, "torch": 1.3}.get(item, 1.0))
		"hot": return 1.4 if item in ["water_bottle", "juice", "ice_cream"] else 1.0
	return 1.0

func extras(shop: String) -> Array:
	var out := [["Is there anything to deliver?", "A small errand on foot", game.errands.talk]] if shop == "shop" else []
	out.append(["Slip something into your bag", "Without paying", theft.shoplift.bind(shop)])
	return out

## Puts a wrong against a shop or office right: admit it, and give back what was taken.
func make_right(key: String, who: String) -> bool:
	var wrongs := GameState.wrongs(key)
	if wrongs.is_empty() and GameState.trust(key) > -30.0:
		return true
	var cost := 6 + wrongs.size() * 5
	var pick: int = await game.popup.ask(who, "He waits to see whether you have anything to say.", ["Admit it, pay %d coins" % cost, "Walk out"], game.popup.LAST)
	if pick != 0:
		return false
	if not GameState.spend(cost):
		game.hud.show_toast("You do not have enough to give back what you took.")
		return false
	GameState.forgiven(key)
	GameState.steps.get_or_add("trust", {})[key] = -8.0
	GameState.deed("people", "made_right", "Gave back what was not yours", 5.0, {"barakah": 4.0, "who": [key]})
	game.hud.show_toast("\"It takes a man to say that,\" he says after a while. \"I will need time. But come in.\"" if not GameState.is_girl() else "\"That was not easy to say,\" he says after a while. \"I will need time. But come in.\"", 5.0)
	return true

func photographed() -> void:
	game.hud.comment("Saved to your photos.")

## Lines for the goal list.
func goals_list() -> Array:
	var out := []
	for p: Dictionary in promises.list():
		out.append([p["text"], "Promised to %s, by %s" % [p["name"], PrayerClock.clock_text(float(p["by"]))], PrayerClock.hour > float(p["by"]) - 1.5 and int(p["day"]) == GameState.day])
	for l: Dictionary in GameState.city.get("leads", []):
		out.append([l["title"], l["text"], false])
	return out
