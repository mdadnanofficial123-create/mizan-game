extends Node
## The weather of the day: clear, cloudy, windy, rain, storm, fog or hot. It moves slowly from one to the next.

signal changed(id: String)

const KINDS := {
	"clear": {"name": "Clear", "gloom": 0.0, "wind": 0.35, "rain": 0.0, "mist": 0.0, "weight": 6},
	"cloudy": {"name": "Cloudy", "gloom": 0.7, "wind": 0.5, "rain": 0.0, "mist": 0.05, "weight": 4},
	"windy": {"name": "Windy", "gloom": 0.25, "wind": 1.25, "rain": 0.0, "mist": 0.0, "weight": 2},
	"rain": {"name": "Rain", "gloom": 0.95, "wind": 0.65, "rain": 0.55, "mist": 0.12, "weight": 3},
	"storm": {"name": "Storm", "gloom": 1.0, "wind": 1.5, "rain": 1.0, "mist": 0.16, "weight": 1},
	"fog": {"name": "Fog", "gloom": 0.5, "wind": 0.1, "rain": 0.0, "mist": 1.0, "weight": 1},
	"hot": {"name": "Hot", "gloom": 0.0, "wind": 0.12, "rain": 0.0, "mist": 0.06, "weight": 2},
}

var game: Node3D
var light: Node
var nature: Node3D
var now := "clear"
var until := 9.0  # The hour at which it changes.
var turn := 0.6
var thunder := 9.0
var rng := RandomNumberGenerator.new()

func setup(g: Node3D, l: Node, n: Node3D) -> void:
	game = g
	light = l
	nature = n
	new_day()

## Each day has its own weather, the same every time that day is played.
func new_day() -> void:
	rng.seed = hash("%s%d" % [GameState.profile["name"], GameState.day])
	until = rng.randf_range(9.0, 13.0)
	set_to("clear" if GameState.day == 0 else _pick(), true)

func _pick() -> String:
	var total := 0
	for k: String in KINDS:
		total += int(KINDS[k]["weight"]) if k != now else 0
	var r := rng.randi() % total
	for k: String in KINDS:
		if k == now or (k == "fog" and PrayerClock.hour > 10.0) or (k == "hot" and (PrayerClock.hour < 9.0 or PrayerClock.hour > 15.0)):
			continue
		r -= int(KINDS[k]["weight"])
		if r < 0:
			return k
	return "clear" if now != "clear" else "cloudy"

func set_to(id: String, at_once := false) -> void:
	now = id
	turn = rng.randf() * TAU
	if at_once:
		_blend(1.0)
	changed.emit(id)

func raining() -> bool:
	return float(KINDS[now]["rain"]) > 0.0

## How well tyres and shoes hold the ground.
func grip() -> float:
	return 1.0 - 0.38 * nature.wet

func _blend(k: float) -> void:
	var w: Dictionary = KINDS[now]
	light.gloom = lerpf(light.gloom, w["gloom"], k)
	light.mist = lerpf(light.mist, w["mist"], k)
	nature.rain = lerpf(nature.rain, w["rain"], k)
	if k >= 1.0:
		nature.wet = 0.6 if float(w["rain"]) > 0.0 else 0.0
	var gust := 1.0 + 0.25 * sin(Time.get_ticks_msec() * 0.0004)
	var goal := Vector3(cos(turn), float(w["wind"]) * gust, sin(turn))
	nature.wind = nature.wind.lerp(goal, k)

func _process(delta: float) -> void:
	_blend(minf(1.0, delta * 0.12))
	if PrayerClock.running and PrayerClock.hour >= until:
		until = PrayerClock.hour + rng.randf_range(2.5, 6.0)
		set_to(_pick())
	light.flash = move_toward(light.flash, 0.0, delta * 4.0)
	if now == "storm":
		thunder -= delta
		if thunder <= 0.0:
			thunder = rng.randf_range(9.0, 26.0)
			light.flash = 1.0
			game.sound.later("thunder", rng.randf_range(0.6, 2.5))
	game.world.traffic.careful = 1.0 - 0.22 * nature.wet - 0.25 * light.mist
	if game.crowd:
		game.crowd.rain = nature.rain
	game.sound.wet = nature.wet
	game.rides.marks.wet = nature.wet
	game.sound.weather(nature.rain, nature.wind.y)
