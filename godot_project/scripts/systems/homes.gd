extends Node
## Visiting people. You knock, say salam and wait, up to three times. Inside you sit, drink tea and talk.
## A door can also be forced. Then somebody lives with an empty drawer, and it is written down who emptied it.

const LINES := ["\"%s\" they call, \"put the good glasses out!\" You did not know there were good glasses.",
	"You hear about a son who studies far away, and a lamp that never worked since the day he left.",
	"An old photo goes round. Half the people in it have died. \"We read Al-Fatihah for them, and make dua.\"",
	"They ask about your parents by name, and listen to the answer.",
	"The talk goes to the price of bread, then to the price of a good word, which is still nothing.",
	"\"My neighbour's right over me is big,\" they say. \"I only learned that when I needed one.\""]

var game: Node3D
var inside := ""  # The home the player stands in.
var guest := ""  # The home they were let into.
var knocks := {}
var forced := {}  # Doors broken open today.
var seen := {}

func start() -> void:
	for id: String in game.world.homes:
		var d: Area3D = game.world.doors[id]
		d.lock = func() -> String: return "" if guest == id or forced.has(id) or inside == id else "Knock at the %s home" % game.world.homes[id]["family"]
		d.knocked.connect(func() -> void: game._guard(knock.bind(id)))
		game.place("chest_" + id, game.world.homes[id]["chest"], 1.0, func() -> String: return "Open the drawer" if inside == id and guest != id and not _emptied(id) else "", func() -> void: await _drawer(id))
		var n := host(id)
		n.set_meta("home", id)

func host(id: String) -> Node3D:
	for n: Node3D in game.crowd.strangers:
		if n.get_meta("key") == "at_" + id:
			return n
	return null

func _emptied(id: String) -> bool:
	return int(GameState.city.get_or_add("robbed", {}).get(id, -99)) > GameState.day - 7

func late() -> bool:
	return PrayerClock.hour < 7.5 or PrayerClock.hour > 21.5

## May the two sit together? A man and a woman who are not family do not sit alone behind a closed door.
func may_enter(n: Node3D) -> bool:
	return bool(n.get_meta("female")) == GameState.is_girl()

func knock(id: String) -> void:
	var h: Dictionary = game.world.homes[id]
	var p: CharacterBody3D = game.player
	var n := host(id)
	var title: String = "The %s home" % h["family"]
	while true:
		var count: int = knocks.get(id, 0) + 1
		knocks[id] = count
		p.face(game.world.doors[id].global_position)
		p.act("knock")
		await game.actions.wait(0.33)
		for i in 3:
			game.sound.play("thud", game.world.doors[id].global_position, -7.0, 1.8)
			await game.actions.wait(0.22)
		await game.actions.wait(0.9)
		var answers: bool = n != null and not n.has_meta("dead") and not n.has_meta("down") and not late() and GameState.trust(game.actions.id_of(n)) > -35.0 and count <= 3
		if answers and count == 1 and absi(hash(id + str(GameState.day))) % 3 == 0:
			answers = false  # They did not hear it the first time.
		if answers:
			break
		var why := "Nothing moves inside." if not late() else "It is late. A light goes on, and off again."
		if n and GameState.trust(game.actions.id_of(n)) <= -35.0:
			why = "A curtain moves. Nobody comes to the door."
		var rows := ["Say salam and knock again", "Go back. You asked, and that is enough", "Force the door"]
		if count >= 3:
			rows.remove_at(0)
			why += " Three times is what we were taught. Then you go back."
		var i: int = await game.popup.ask(title, why, rows)
		var what: String = rows[i]
		if what.begins_with("Say"):
			if late():
				GameState.change_trust(game.actions.id_of(n), -3.0)
			continue
		if what.begins_with("Force"):
			await force(id)
		elif count >= 3 and not GameState.steps.get("used_today", {}).has("went_back"):
			GameState.steps.get_or_add("used_today", {})["went_back"] = true
			GameState.deed("people", "went_back", "Asked three times to come in, and went back", 1.0)
		return
	knocks.erase(id)
	var who: String = game.actions.name_of(n)
	var key: String = game.actions.id_of(n)
	var gifts: Array = ["date_cake", "dates", "flowers", "fresh_bread", "honey", "pastry"].filter(func(g: String) -> bool: return game.city.bag.has(g))
	var rows := ["Ask how they are, and go on"]
	if may_enter(n):
		rows.push_front("Come in, if they have time")
	if gifts.size() > 0:
		rows.append("Give the %s you brought" % game.city.bag.name_of(gifts[0]).to_lower())
	rows.append("Excuse yourself. Wrong door")
	game.world.doors[id].toggle()
	await game.actions.wait(0.5)
	var words := "\"Wa alaykum as-salam! Come in, come in.\"" if may_enter(n) else "\"Wa alaykum as-salam. The others are out, so I cannot ask you in. How are your people?\""
	var pick: String = rows[await game.popup.ask(who, words, rows)]
	if pick.begins_with("Give"):
		game.city.bag.take(gifts[0])
		p.act("give")
		GameState.deed("people", "gift_home", "Brought something to a neighbour's door", 3.0)
		GameState.change_trust(key, 9.0)
		await game.popup.ask(who, "\"You should not have. No, really. Wait, take this with you, the plate must not go back empty.\"", ["May Allah put blessing in your house"])
		if may_enter(n):
			pick = "Come in"
	if pick.begins_with("Come"):
		guest = id
		game.hud.show_toast("Go in and sit down. Your host puts the tea on.")
		return
	if pick.begins_with("Ask"):
		GameState.change_trust(key, 2.0)
		game.city.needs.add("stress", -3.0)
	game.world.doors[id].toggle()

## Tea for a guest who has sat down.
func serve(id: String) -> void:
	if seen.get(id, -1) == GameState.day:
		return
	seen[id] = GameState.day
	var n := host(id)
	var who: String = game.actions.name_of(n)
	var key: String = game.actions.id_of(n)
	n.busy = true
	n.play("give")
	await game.actions.wait(0.8)
	await game.city.meals.have("mint_tea", game.city.bag.items["mint_tea"])
	game.city.needs.eat(game.city.bag.items["mint_tea"])
	var line: String = LINES[absi(hash(id + str(GameState.day))) % LINES.size()]
	if line.contains("%s"):
		line = line % str(game.world.homes[id]["family"])
	n.play("talk")
	var i: int = await game.popup.ask(who, line, ["Listen, and tell something of your own", "Ask what the street is saying", "Thank them and do not stay too long"])
	match i:
		0:
			GameState.change_trust(key, 7.0)
			GameState.deed("people", "visit_home", "Visited a neighbour, and really listened", 2.5)
		1:
			GameState.change_trust(key, 3.0)
			await game.popup.ask(who, game.city.folk.line(n), ["I see"])
		2:
			GameState.change_trust(key, 5.0)
			GameState.deed("people", "short_visit", "Was a light guest", 1.5)
	PrayerClock.advance(0.25)
	game.city.needs.add("stress", -10.0)
	n.busy = false
	n.play("idle")

func force(id: String) -> void:
	var p: CharacterBody3D = game.player
	p.act("strike")
	await game.actions.wait(0.45)
	game.sound.play("crash", game.world.doors[id].global_position, -6.0, 1.3)
	forced[id] = true
	if not game.world.doors[id].is_open:
		game.world.doors[id].toggle()
	game.city.law.offence("break_in", true)
	GameState.deed("people", "broke_in", "Broke open a neighbour's door", -9.0, {"choice": "broke_in", "who": [game.actions.id_of(host(id))]})
	GameState.change_trust(game.actions.id_of(host(id)), -45.0)

func _drawer(id: String) -> void:
	var i: int = await game.popup.ask("The top drawer", "An envelope with 35 coins. On it, in careful writing: \"For Umrah, in sha' Allah.\"", ["Put it back and leave", "Take it"])
	if i == 0:
		return
	game.player.act("pick_up")
	GameState.city.get_or_add("robbed", {})[id] = GameState.day
	GameState.earn(35, "wrong")
	GameState.deed("people", "stole_home", "Took somebody's savings for Umrah out of their drawer", -14.0, {"choice": "stole_home", "who": [game.actions.id_of(host(id))]})
	game.city.good_name(-6.0)
	game.hud.show_toast("35 coins. The envelope is worn at the corners. It was opened and counted many times.", 6.0)

func morning() -> void:
	knocks.clear()
	for id: String in forced:
		if game.world.doors[id].is_open:
			game.world.doors[id].toggle()
	forced.clear()

func _physics_process(_delta: float) -> void:
	if not GameState.explore:
		return
	var at := Vector2(game.player.global_position.x, game.player.global_position.z)
	if inside != "":
		if not (game.world.homes[inside]["rect"] as Rect2).grow(0.4).has_point(at):
			_left()
		elif guest == inside and not game.player.seat.is_empty() and game.player.sat > 1.0 and not game.busy and seen.get(inside, -1) != GameState.day:
			game._guard(serve.bind(inside))
		return
	if not game.player.indoors:
		if guest != "" and at.distance_to(Vector2(game.world.homes[guest]["door"].x, game.world.homes[guest]["door"].z)) > 9.0:
			_left()
		return
	for id: String in game.world.homes:
		if (game.world.homes[id]["rect"] as Rect2).grow(-0.35).has_point(at):
			inside = id
			if guest != id:
				_intruder(id)
			return

func _left() -> void:
	var id := inside if inside != "" else guest
	inside = ""
	if guest != "":
		guest = ""
		if game.world.doors[id].is_open:
			game.world.doors[id].toggle()

func _intruder(id: String) -> void:
	var n := host(id)
	if n == null or n.has_meta("dead") or n.has_meta("down") or not n.visible or seen.get("caught_" + id, -1) == GameState.day:
		return
	seen["caught_" + id] = GameState.day
	game._guard(func() -> void:
		var i: int = await game.popup.ask(game.actions.name_of(n), "\"Who let you in? This is my home. My children sleep here!\"", ["I am sorry. I am going", "Say nothing"])
		if i == 1:
			game.city.law.offence("break_in", true)
			GameState.change_trust(game.actions.id_of(n), -15.0)
		else:
			GameState.change_trust(game.actions.id_of(n), 6.0))
