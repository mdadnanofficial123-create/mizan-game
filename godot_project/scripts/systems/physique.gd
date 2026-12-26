extends Node
## Fat and muscle. Food, water and movement change them over days, the body shows it, and it changes what you can do.
## Both run from 0 to 100. At 35 the body looks as it was made. Being heavy or thin is never called good or bad.

const Rig := preload("res://scripts/world/rig.gd")
const Look := preload("res://scripts/world/character_look.gd")
const SWEET := ["ice_cream", "pastry", "date_cake", "honey", "juice", "sugar"]

var game: Node3D
var shown := Vector2.INF
var full := 0.0  # Hours that a meal too many still weighs on you.
var fat: float:
	get: return float(GameState.city.get("fat", 35.0))
	set(x): GameState.city["fat"] = clampf(x, 4.0, 100.0)
var muscle: float:
	get: return float(GameState.city.get("muscle", 35.0))
	set(x): GameState.city["muscle"] = clampf(x, 5.0, 100.0)

func start() -> void:
	GameState.practised.connect(func(id: String, points: float) -> void:
		if id in ["fitness", "defence"]:
			work(points * 0.25))
	_show()

## -1 to 1, as the model takes it.
func shape() -> Vector2:
	return Vector2(clampf((fat - 35.0) / 50.0, -0.6, 1.0), clampf((muscle - 35.0) / 50.0, -0.6, 1.0))

func weight() -> float:
	var h: float = Rig.HEIGHT["young_adult_f" if GameState.is_girl() else "adult_m"]
	var s := shape()
	return h * h * 22.5 * (1.0 + s.x * (0.34 if s.x > 0.0 else 0.2) + s.y * 0.12)

## A body builds muscle from food and water. Without them hard work does little.
func work(points: float) -> void:
	if not GameState.explore:
		return
	var c := GameState.city
	var fed := 1.0 if float(c.get("food", 50)) > 30.0 and float(c.get("water", 50)) > 25.0 else 0.3
	muscle += points * fed * (1.0 - muscle / 115.0)
	fat -= points * 0.25 * clampf(fat / 40.0, 0.1, 1.5)
	_show()

## Called with every meal, before it is counted. More than you need stays on the body.
func ate(id: String, food: float) -> void:
	var over := maxf(0.0, float(GameState.city.get("food", 50.0)) + food - 100.0)
	fat += over * 0.05 + (food * 0.06 if id in SWEET else 0.0)
	if over > 8.0:
		full = minf(2.0, full + over / 22.0)
		game.hud.show_toast("Too much. \"A third for food, a third for drink and a third for breath,\" and you left no room for the breath.", 5.0)
	_show()

## Time that passes, in hours.
func pass_time(hours: float, asleep := false) -> void:
	if GameState.city.is_empty():
		return
	var c := GameState.city
	var food := float(c.get("food", 50.0))
	var r: float = game.city.needs.rate()
	full = maxf(0.0, full - hours)
	if food > 72.0 and not asleep:
		fat += 0.35 * hours * r
	elif food < 30.0:
		fat -= (0.55 if food > 10.0 else 1.0) * hours * r * clampf(fat / 25.0, 0.1, 1.0)
		if food < 12.0:
			muscle -= 0.35 * hours * r
	muscle -= 0.05 * hours * r * clampf((muscle - 20.0) / 20.0, 0.0, 1.5)

## How hard you hit, throw and hold, 1 for a body in order.
func force() -> float:
	var c := GameState.city
	var k := 1.0 + 0.4 * shape().y
	k *= lerpf(0.7, 1.0, clampf(float(c.get("energy", 50)) / 25.0, 0.0, 1.0))
	return k * lerpf(0.75, 1.0, clampf(float(c.get("food", 50)) / 20.0, 0.0, 1.0))

## How much of a blow is felt.
func felt() -> float:
	var s := shape()
	return 1.0 - 0.14 * maxf(s.y, 0.0) - 0.06 * maxf(s.x, 0.0)

func speed() -> float:
	var s := shape()
	return (1.0 - 0.14 * maxf(s.x, 0.0) + 0.05 * s.y) * (0.86 if full > 0.0 else 1.0)

## How fast breath is used up.
func breath() -> float:
	var s := shape()
	return 1.0 + 0.55 * maxf(s.x, 0.0) - 0.22 * s.y

## How much breath there can be at all. Tiredness takes the top away.
func breath_most() -> float:
	return lerpf(0.3, 1.0, clampf(float(GameState.city.get("energy", 100.0)) / 45.0, 0.0, 1.0))

func words() -> String:
	var s := shape()
	var build := "Lean" if s.x < -0.25 else ("Average" if s.x < 0.25 else ("Full" if s.x < 0.65 else "Heavy"))
	return build + (", strong" if s.y > 0.3 else (", weak" if s.y < -0.3 else ""))

func _process(delta: float) -> void:
	if not GameState.explore:
		return
	var p: CharacterBody3D = game.player
	var moving := Vector2(p.velocity.x, p.velocity.z).length()
	if p.swimming and moving > 0.5:
		work(delta * 0.02)
		fat -= delta * 0.012
	elif p.ride and moving > 2.0:
		fat -= delta * 0.008
	elif p.is_on_floor() and moving > p.walk_speed * 1.25 and not p.frozen:
		fat -= delta * 0.014

func _show() -> void:
	var now := (shape() * 10.0).round()
	if now == shown:
		return
	shown = now
	var m: Node3D = game.player.model
	var look: Dictionary = (m.get_meta("look") as Dictionary).duplicate()  # Bare feet stay bare.
	look["shape"] = now / 10.0
	Look.apply(m, m.get_meta("kind"), look)

func morning() -> void:
	_show()
