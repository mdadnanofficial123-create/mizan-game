extends Node
## What food, drink and rest do in the open city. There are two bars only, health and stamina (body.gd). Food and drink
## heal, and feed muscle or fat (physique.gd). Sleep, a seat and coffee give stronger breath for some hours. Nothing runs
## down by itself, and nobody has to eat or sleep. Stress and a full stomach are kept, but take nothing away.

var game: Node3D
var c: Dictionary:
	get: return GameState.city
var warned := {}

## "food" and "water" heal, "energy" is breath: above zero it rests you, below it costs.
func add(what: String, by: float) -> void:
	match what:
		"energy":
			if by > 0.0:
				rest(by * 0.12)
			else:
				game.city.body.stamina = maxf(minf(game.city.body.stamina, 0.15), game.city.body.stamina + by / 40.0)
		"water":
			if by > 0.0:
				game.city.body.heal(by * 0.25)
		"food":
			if by > 0.0:
				game.city.body.heal(by * 0.4)
			c["food"] = clampf(float(c.get("food", 50.0)) + by, 0.0, 100.0)
		_:
			c[what] = clampf(float(c.get(what, 50.0)) + by, 0.0, 100.0)

func eat(item: Dictionary, id := "") -> void:
	game.city.physique.ate(id, float(item.get("food", 0)))
	for k: String in ["food", "water", "energy"]:
		add(k, float(item.get(k, 0)))
	add("stress", -float(item.get("calm", 0)))

## Hours of stronger breath: it lasts longer and comes back faster.
func rest(hours: float) -> void:
	c["rested"] = minf(8.0, rested() + hours)
	game.city.body.stamina = minf(1.0, game.city.body.stamina + hours * 0.5)

func rested() -> float:
	return float(c.get("rested", 0.0))

## Hours that pass at once: a nap, a night, a ride.
func pass_time(hours: float, asleep := false) -> void:
	game.city.physique.pass_time(hours, asleep)
	c["food"] = maxf(0.0, float(c.get("food", 50.0)) - 4.2 * hours * (0.45 if asleep else 1.0))
	c["rested"] = maxf(0.0, rested() - hours) if not asleep else rested()
	if asleep:
		rest(hours)
	add("stress", -(6.0 if asleep else 2.0) * hours)

func signs() -> Array:
	var out := []
	if c.is_empty():
		return out
	if game.city.bag.weight() > game.city.bag.most():
		out.append(["Heavy bag", false])
	return out

func sheltered() -> bool:
	return game.city.bag.has("umbrella") or game.rides.mode in ["bus", "lift", "drive", "train", "fly", "pilot"]

func _process(delta: float) -> void:
	if not GameState.explore or not PrayerClock.running:
		return
	var p: CharacterBody3D = game.player
	p.shelter(game.weather.raining() and game.city.arms.may_open() and game.city.bag.has("umbrella") and not p.indoors and not p.carrying and not p.swimming and p.ladder.is_empty() and p.seat.is_empty() and game.rides.mode == "" and not game.busy)
	pass_time(delta / PrayerClock.seconds_per_hour * PrayerClock.pace)
	if not p.seat.is_empty():
		c["rested"] = maxf(rested(), minf(2.0, rested() + delta * 0.04))
		add("stress", -delta * 0.35)
	var heavy: bool = game.city.bag.weight() > game.city.bag.most()
	p.pace = (0.75 if heavy else 1.0) * game.city.physique.speed()
	if heavy and not warned.has("bag"):
		warned["bag"] = true
		game.hud.show_toast("Your bag is too heavy, and slows you down.", 3.0)
