extends Node
## Everybody in the street lives somewhere, works somewhere and has two friends. Friends tell each other
## how you treated them, and the news of the street follows you about.

const JOBS := {"man": ["the bank", "the paper mill", "City Hall", "the bus company", "a bakery"], "thobe": ["the masjid school", "a bookshop", "the college"], "worker": ["the Works", "the Docks", "the city gardens"], "woman": ["the clinic", "the college", "a tailor's shop", "City Hall"], "trader": ["the market"], "student": ["the college"], "sister": ["the college", "the library"], "elder": [], "grandmother": []}

var game: Node3D
var names: Array = ["Old Quarter", "Grand Bazaar", "New Town", "Downtown", "The Works", "West Gardens", "East Side", "Garden Street", "Riverside"]

func start() -> void:
	game.crowd.voice = line
	game.crowd.habit = goal
	game.city.phone.apps["People"] = [func() -> String: return "%d you know" % known().size(), people]
	game.city.phone.apps["News of the street"] = [func() -> String: return standing(), paper]

func _seed(n: Node3D) -> int:
	return absi(hash(str(n.get_meta("key"))))

func home_of(n: Node3D) -> String:
	return names[_seed(n) % names.size()]

func job_of(n: Node3D) -> String:
	var j: Array = JOBS.get(n.get_meta("type"), [])
	return "" if j.is_empty() else j[_seed(n) / 7 % j.size()]

func friends_of(n: Node3D) -> Array:
	var same: Array = game.crowd.strangers.filter(func(o: Node3D) -> bool: return o != n and o.get_meta("female") == n.get_meta("female") and str(o.model.get_meta("kind")) != "child")
	return [] if same.size() < 2 else [same[_seed(n) / 3 % same.size()], same[_seed(n) / 11 % same.size()]]

## Where somebody walks by habit: to work in the morning and home in the evening. -1 means anywhere.
func goal(n: Node3D) -> int:
	var h: float = PrayerClock.hour
	var to := ""
	if h > 6.5 and h < 9.5 and job_of(n) != "":
		to = names[_seed(n) / 5 % names.size()]
	elif h > 16.5 and h < 20.5:
		to = home_of(n)
	if to == "" or randf() < 0.55:
		return -1
	var at: Vector2 = game.world.names[to]
	return game.crowd.paths.nearest(Vector3(at.x, 0, at.y))

# --- News --------------------------------------------------------------------

func news() -> Array:
	return GameState.city.get_or_add("news", [])

func tell(text: String, good: bool, about: String) -> void:
	news().push_front({"text": text, "good": good, "about": about, "day": GameState.day})
	if news().size() > 12:
		news().resize(12)

## What somebody says to you beyond the usual greeting, or nothing.
func line(n: Node3D) -> String:
	var t := GameState.trust(n.get_meta("key"))
	var name_now := float(GameState.city.get("name", 0.0))
	if t < -12.0:
		return "I have nothing to say to you today."
	if str(n.model.get_meta("kind")) == "child":
		return ""
	var r := randf()
	if t >= 5.0 and r < 0.4:
		var f: Node3D = friends_of(n)[_seed(n) % 2]
		return ["%s told me what you did. I was not surprised.", "I was just talking about you with %s.", "%s asks after you. Go by one day."].pick_random() % str(f.get_meta("who")).get_slice(",", 0)
	if t >= 2.0 and r < 0.7:
		var j := job_of(n)
		return "I live in %s%s. Come by one day." % [home_of(n), ", and work at %s" % j if j != "" else ""]
	if news().size() > 0 and r < 0.45:
		var w: Dictionary = news()[randi() % mini(4, news().size())]
		if str(w["text"]) != "":
			return "Did you hear? Somebody %s. Yes, I know who it was." % w["text"]
		return "People say things about you. I would like to think they are wrong."
	if name_now < -15.0 and r < 0.8:
		return "Yes. Well. I must go."
	if name_now > 20.0 and r < 0.75:
		return ["May Allah put you in many ways like you.", "My mother mentions you in her dua. You do not even know her.", "You are a neighbour worth having."].pick_random()
	return ""

## In the night friends talk. What changed between you and one of them reaches the others, weaker.
func morning() -> void:
	var was: Dictionary = GameState.city.get("trust_was", {})
	var by_key := {}
	for n: Node3D in game.crowd.strangers:
		by_key[n.get_meta("key")] = n
	var trust: Dictionary = GameState.steps.get("trust", {})
	var moved := {}
	for k: String in trust:
		var d := float(trust[k]) - float(was.get(k, 0.0))
		if absf(d) >= 2.0 and by_key.has(k):
			moved[k] = d
	for k: String in moved:
		for f: Node3D in friends_of(by_key[k]):
			if not moved.has(f.get_meta("key")):
				GameState.change_trust(f.get_meta("key"), float(moved[k]) * 0.4)
	GameState.city["trust_was"] = GameState.steps.get("trust", {}).duplicate()
	game.city.good_name(-signf(float(GameState.city.get("name", 0.0))) * 0.3)  # Everything is slowly forgotten.

func standing() -> String:
	var n := float(GameState.city.get("name", 0.0))
	return "You are well spoken of" if n > 20.0 else ("People know your name" if n > 5.0 else ("People are careful with you" if n < -15.0 else ("There is some talk" if n < -4.0 else "Nobody talks about you")))

func known() -> Array:
	return game.crowd.strangers.filter(func(n: Node3D) -> bool: return absf(GameState.trust(n.get_meta("key"))) >= 1.0)

static func word(t: float) -> String:
	return "trusts you" if t > 25.0 else ("likes you" if t > 8.0 else ("knows you" if t > -4.0 else ("is wary of you" if t > -20.0 else "will not speak to you")))

func people() -> bool:
	var list := known()
	list.sort_custom(func(a: Node3D, b: Node3D) -> bool: return GameState.trust(a.get_meta("key")) > GameState.trust(b.get_meta("key")))
	while true:
		var i: int = await game.sheet.open("People", "" if list.size() > 0 else "You know nobody here yet. Say salam to somebody.", list.map(func(n: Node3D) -> Dictionary: return {"text": n.get_meta("who"), "note": "%s, lives in %s" % [word(GameState.trust(n.get_meta("key"))).capitalize(), home_of(n)]}))
		if i < 0:
			return false
		var n: Node3D = list[i]
		var f := friends_of(n)
		await game.popup.ask(n.get_meta("who"), "Lives in %s.%s Friends with %s and %s." % [home_of(n), " Works at %s." % job_of(n) if job_of(n) != "" else "", str(f[0].get_meta("who")).get_slice(",", 0), str(f[1].get_meta("who")).get_slice(",", 0)] if f.size() == 2 else "Lives in %s." % home_of(n), ["Close"])
	return false

func paper() -> bool:
	var rows := news().filter(func(w: Dictionary) -> bool: return str(w["text"]) != "").map(func(w: Dictionary) -> Dictionary: return {"text": "Somebody " + str(w["text"]), "note": "Today" if int(w["day"]) == GameState.day else "%d days ago" % (GameState.day - int(w["day"]))})
	await game.sheet.open("News of the street", standing() + "." + ("" if rows.size() > 0 else "\nNothing has been heard yet."), rows)
	return false
