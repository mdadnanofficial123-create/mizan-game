extends Node
## Energy, food, water and stress in the open city. They change what you can do, and nobody dies of them.
## Low energy slows you and shortens your patience. A gentler setting halves the pace.

const NAMES := {"energy": "Energy", "food": "Food", "water": "Water"}

var game: Node3D
var c: Dictionary:
	get: return GameState.city
var warned := {}
var resting := 0.0

func rate() -> float:
	return [1.0, 0.5, 0.0][int(c.get("ease", 0))]

func add(what: String, by: float) -> void:
	c[what] = clampf(float(c.get(what, 50.0)) + by, 0.0, 100.0)

func eat(item: Dictionary, id := "") -> void:
	game.city.physique.ate(id, float(item.get("food", 0)))
	add("food", float(item.get("food", 0)))
	add("water", float(item.get("water", 0)))
	add("energy", float(item.get("energy", 0)))
	add("stress", -float(item.get("calm", 0)))

## How much patience is left, 0 to 1. Used by choices, driving and prayer.
func patience() -> float:
	if c.is_empty():
		return 1.0
	return clampf(1.05 - float(c["stress"]) / 110.0 - maxf(0.0, 35.0 - float(c["energy"])) / 90.0 - maxf(0.0, 25.0 - float(c["food"])) / 90.0, 0.05, 1.0)

## Hours that pass at once: a nap, a night, a ride.
func pass_time(hours: float, asleep := false) -> void:
	var r := rate() * (0.45 if asleep else 1.0)
	game.city.physique.pass_time(hours, asleep)
	add("food", -4.2 * hours * r)
	add("water", -5.5 * hours * r * (1.7 if game.weather.now == "hot" and not asleep else 1.0))
	add("energy", 12.5 * hours if asleep else -2.6 * hours * r)
	add("stress", -6.0 * hours if asleep else 0.0)

func signs() -> Array:
	var out := []
	if c.is_empty():
		return out
	for id: String in ["energy", "water", "food"]:
		if float(c[id]) < 28.0:
			out.append([{"energy": "Tired", "water": "Thirsty", "food": "Hungry"}[id], float(c[id]) < 12.0])
	if float(c["stress"]) > 65.0:
		out.append(["On edge", float(c["stress"]) > 85.0])
	if game.city.bag.weight() > game.city.bag.most():
		out.append(["Heavy bag", false])
	if game.city.physique.full > 0.0:
		out.append(["Too full", false])
	if game.nature.wet > 0.5 and game.weather.raining() and not game.player.indoors and not sheltered():
		out.append(["Soaked", false])
	return out

func sheltered() -> bool:
	return game.city.bag.has("umbrella") or game.rides.mode in ["bus", "lift", "drive", "train", "fly", "pilot"]

func _process(delta: float) -> void:
	if not GameState.explore or not PrayerClock.running:
		return
	var p: CharacterBody3D = game.player
	p.shelter(game.weather.raining() and game.city.bag.has("umbrella") and not p.indoors and not p.carrying and not p.swimming and p.ladder.is_empty() and p.seat.is_empty() and game.rides.mode == "" and not game.busy)
	var hours := delta / PrayerClock.seconds_per_hour * PrayerClock.pace
	pass_time(hours)
	var r := rate()
	var moving := Vector2(p.velocity.x, p.velocity.z).length()
	if p.swimming or (moving > 4.5 and p.ride == null):
		add("energy", -delta * 0.22 * r)
		add("water", -delta * 0.12 * r)
	elif p.ride and moving > 2.0:
		add("energy", -delta * 0.08 * r)
	if not p.seat.is_empty():
		add("energy", delta * 0.12)
		add("stress", -delta * 0.35)
	if game.weather.raining() and not p.indoors and not sheltered():
		add("stress", delta * 0.08 * r)
	if game.world.is_garden(p.global_position):
		add("stress", -delta * 0.1)
	var heavy: bool = game.city.bag.weight() > game.city.bag.most()
	p.pace = (0.78 if float(c["energy"]) < 15.0 else 1.0) * (0.9 if float(c["food"]) < 10.0 or float(c["water"]) < 10.0 else 1.0) * (0.72 if heavy else 1.0) * game.city.physique.speed()
	p.weary = float(c["energy"]) < 10.0 or heavy
	for s: Array in signs():
		if not warned.has(s[0]):
			warned[s[0]] = PrayerClock.hour
			var line: String = {"Tired": "Your eyes are heavy. Sit for a while, drink tea, or sleep.", "Thirsty": "Your mouth is dry. Find some water.", "Hungry": "Your stomach reminds you that you have not eaten.", "On edge": "Your shoulders are tight. A prayer, a walk in the park or a good talk would help.", "Too full": "", "Heavy bag": "The bag cuts into your shoulder. You cannot run with this much.", "Soaked": "You are getting soaked. An umbrella would have been wise."}[s[0]]
			if line != "":
				game.hud.show_toast(line)
	if float(c["energy"]) <= 0.0 and not game.busy and p.is_on_floor() and game.rides.mode == "":
		game._guard(_collapse)

func _collapse() -> void:
	await game.hud.fade_to(1.0)
	PrayerClock.advance(1.5)
	pass_time(1.5, true)
	add("energy", 12.0)
	await game.hud.fade_to(0.0)
	game.hud.show_toast("You fell asleep where you sat. An hour and a half is gone.", 5.0)
