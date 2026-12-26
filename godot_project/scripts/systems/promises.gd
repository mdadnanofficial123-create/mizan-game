extends Node
## Promises and debts. What you say you will do is written down, and people notice whether you did it.

var game: Node3D

func list() -> Array:
	return GameState.city.get_or_add("promises", [])

## kind "bring" waits for an item, "be" waits for you at a place, "pay" waits for coins.
func make(who: String, name_text: String, text: String, kind: String, more := {}) -> Dictionary:
	var p := {"who": who, "name": name_text, "text": text, "kind": kind, "day": GameState.day, "by": 21.0}
	p.merge(more, true)
	list().append(p)
	game.hud.refresh_tasks()
	return p

func kept(p: Dictionary) -> void:
	list().erase(p)
	GameState.change_trust(p["who"], 6.0)
	GameState.deed("people", "promise", "Kept a promise to " + str(p["name"]), 3.0, {"choice": "kept", "barakah": 2.0, "who": [p["who"]]})
	game.sound.play("note")
	game.hud.show_toast(str(p.get("thanks", "%s: \"You kept your word. May Allah reward you.\"" % p["name"])))
	game.hud.refresh_tasks()

func broken(p: Dictionary) -> void:
	list().erase(p)
	GameState.change_trust(p["who"], -9.0)
	GameState.deed("people", "promise", "Broke a promise to " + str(p["name"]), -4.0, {"choice": "broken", "barakah": -2.0, "who": [p["who"]]})
	game.city.phone.message(p["name"], "I waited. I am not angry, but I will not count on it next time.")
	game.hud.refresh_tasks()

func gave(who: String, item: String) -> void:
	for p: Dictionary in list().duplicate():
		if p["kind"] == "bring" and p["who"] == who and item in p["items"]:
			p["items"].erase(item)
			if p["items"].is_empty():
				kept(p)

## At home everything that was asked for can be put down at once.
func bring_home() -> bool:
	for p: Dictionary in list().duplicate():
		if p["kind"] != "bring" or p["who"] != "mother":
			continue
		for item: String in p["items"].duplicate():
			if game.city.bag.take(item):
				game.city.bag.add(item, 1, "store")
				p["items"].erase(item)
		if p["items"].is_empty():
			kept(p)
			return true
	return false

func _process(_delta: float) -> void:
	if not GameState.explore or game.busy:
		return
	for p: Dictionary in list().duplicate():
		if p["kind"] == "be" and int(p["day"]) == GameState.day and absf(PrayerClock.hour - float(p["by"])) < 0.75:
			var at: Array = p["at"]
			if game.player.global_position.distance_to(Vector3(at[0], at[1], at[2])) < 6.0:
				kept(p)
		elif int(p["day"]) < GameState.day or (int(p["day"]) == GameState.day and PrayerClock.hour > float(p["by"]) + 0.75):
			broken(p)

func line(p: Dictionary) -> String:
	var when := "today" if int(p["day"]) == GameState.day else "in %d days" % (int(p["day"]) - GameState.day)
	return "%s, by %s %s" % [p["text"], PrayerClock.clock_text(float(p["by"])), when]
