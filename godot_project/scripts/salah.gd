extends Node
## A whole prayer with its right number of rak'ahs. E moves on. Being still in each posture before moving is
## khushu: the city grows quiet, the view comes closer and breathing can be heard. Behind an imam nobody goes first.
## The first prayer is taught that way, step by step. From the second on it is a scene (world/cutscene.gd). The ways from one posture to the
## next are recordings of people who pray (go), for everybody who prays.

signal advanced

const Postures := preload("res://scripts/world/postures.gd")
const Recorded := preload("res://scripts/world/recorded.gd")
const SETTLE := 1.3
const UP := ["stand", "takbir", "qiyam"]
const HOLDS := {"takbir": 0.7, "qiyam": 3.6, "ruku": 1.7, "stand": 1.3, "sujud": 1.9, "sit": 1.2, "tashahhud": 3.4, "salam_right": 1.2, "salam_left": 1.3}  # Seconds of stillness in the scene.
## Shots of the scene for each posture, the first that is clear: [from, to, what one looks at, angle]. Left, up and ahead of the person, in metres.
const SHOTS := {
	"takbir": [[Vector3(0.75, 1.52, 1.75), Vector3(0.64, 1.50, 1.60), Vector3(0, 1.45, 0), 42.0], [Vector3(-0.75, 1.52, 1.75), Vector3(-0.64, 1.50, 1.60), Vector3(0, 1.45, 0), 42.0], [Vector3(0.3, 1.9, -2.6), Vector3(0.2, 1.8, -2.2), Vector3(0, 1.2, 0), 45.0]],
	"qiyam": [[Vector3(-0.75, 1.45, 1.50), Vector3(-0.58, 1.47, 1.36), Vector3(0, 1.42, 0.05), 41.0], [Vector3(0.75, 1.45, 1.50), Vector3(0.58, 1.47, 1.36), Vector3(0, 1.42, 0.05), 41.0]],
	"ruku": [[Vector3(2.4, 0.95, 0.9), Vector3(2.2, 0.90, 1.1), Vector3(0, 0.85, 0.15), 44.0, true], [Vector3(-2.4, 0.95, 0.9), Vector3(-2.2, 0.90, 1.1), Vector3(0, 0.85, 0.15), 44.0, true], [Vector3(0.66, 1.20, 1.42), Vector3(0.58, 1.20, 1.38), Vector3(0, 0.85, 0.18), 60.0, true], [Vector3(-0.66, 1.20, 1.42), Vector3(-0.58, 1.20, 1.38), Vector3(0, 0.85, 0.18), 60.0, true], [Vector3(0.62, 1.15, 2.05), Vector3(0.50, 1.05, 2.0), Vector3(0, 0.85, 0.2), 48.0, true], [Vector3(-0.62, 1.15, 2.05), Vector3(-0.50, 1.05, 2.0), Vector3(0, 0.85, 0.2), 48.0, true], [Vector3(0.25, 1.25, 2.1), Vector3(0.18, 1.15, 2.0), Vector3(0, 0.85, 0.2), 48.0, true], [Vector3(1.0, 1.1, 1.9), Vector3(0.9, 1.0, 1.9), Vector3(0, 0.85, 0.2), 52.0, true], [Vector3(-1.0, 1.1, 1.9), Vector3(-0.9, 1.0, 1.9), Vector3(0, 0.85, 0.2), 52.0, true], [Vector3(1.3, 1.1, -1.5), Vector3(1.4, 1.0, -1.3), Vector3(0, 0.85, 0.1), 52.0, true]],
	"sujud": [[Vector3(1.9, 0.70, 1.35), Vector3(1.6, 0.58, 1.45), Vector3(0, 0.40, 0.25), 48.0, true], [Vector3(-1.9, 0.70, 1.35), Vector3(-1.6, 0.58, 1.45), Vector3(0, 0.40, 0.25), 48.0, true], [Vector3(0.66, 0.95, 1.42), Vector3(0.58, 0.95, 1.38), Vector3(0, 0.40, 0.18), 60.0, true], [Vector3(-0.66, 0.95, 1.42), Vector3(-0.58, 0.95, 1.38), Vector3(0, 0.40, 0.18), 60.0, true], [Vector3(0.62, 0.95, 2.05), Vector3(0.50, 0.82, 2.0), Vector3(0, 0.40, 0.2), 48.0, true], [Vector3(-0.62, 0.95, 2.05), Vector3(-0.50, 0.82, 2.0), Vector3(0, 0.40, 0.2), 48.0, true], [Vector3(0.25, 1.05, 2.1), Vector3(0.18, 0.95, 2.0), Vector3(0, 0.40, 0.2), 48.0, true], [Vector3(0.70, 0.80, 1.9), Vector3(0.60, 0.68, 1.85), Vector3(0, 0.40, 0.25), 54.0, true], [Vector3(-0.70, 0.80, 1.9), Vector3(-0.60, 0.68, 1.85), Vector3(0, 0.40, 0.25), 54.0, true]],
	"tashahhud": [[Vector3(-0.85, 0.80, 1.30), Vector3(-0.72, 0.76, 1.15), Vector3(0, 0.62, 0.05), 44.0], [Vector3(0.85, 0.80, 1.30), Vector3(0.72, 0.76, 1.15), Vector3(0, 0.62, 0.05), 44.0]],
	"salam_right": [[Vector3(0.10, 0.88, 1.35), Vector3(0.0, 0.86, 1.15), Vector3(0, 0.70, 0), 40.0], [Vector3(0.45, 0.88, 1.25), Vector3(0.40, 0.86, 1.10), Vector3(0, 0.70, 0), 40.0]]}
const LOUD := {"fajr": 2, "maghrib": 2, "isha": 2}  # Rak'ahs in which the imam recites aloud.

var active := false
var still := 0.0
var far := 3.6  # How far the camera stands, see _clear_view in courtyard.gd.
var calm := 0.0  # How present the player is now, from 0 to 1.
var early := false
var game: Node3D
var led := false

## How much the body lives in each posture, see Postures._hold.
const LIVES := {"stand": {"hips": 1.0, "back": 1.0, "head": 0.6}, "takbir": {"hips": 0.8, "back": 0.8, "head": 0.4}, "qiyam": {"hips": 1.0, "back": 1.0, "head": 0.35},
	"ruku": {"hips": 0.3, "back": 0.5, "head": 0.3, "firm": true}, "sujud": {"hips": 0.12, "back": 0.2, "head": 0.0, "firm": true}}
const SITS := {"back": 0.8, "head": 0.4, "firm": true}

## The postures that lead there from where somebody is: [[posture, recording], ...].
static func _path(was: String, pose: String) -> Array:
	var up: bool = was in UP
	if pose == "ruku" and up:
		return [[pose, "bow"]]
	if was == "ruku" and pose in UP:
		return [[pose, "bow_up"]]
	if pose == "sujud":
		return [["sit", "kneel"], [pose, "sujud_down"]] if up else [[pose, "sujud_down"]]
	if was == "sujud":
		return [["sit", "sujud_up"], ["stand", "kneel_up"]] + ([[pose, ""]] if pose != "stand" else []) if pose in UP else [[pose, "sujud_up"]]
	if up != (pose in UP) and was != "ruku" and pose != "ruku":
		return [[pose, "kneel" if up else "kneel_up"]]
	if pose == "takbir":
		return [[pose, "raise"]]
	if was == "takbir":
		return [[pose, "lower"]]
	return [[pose, ""]]

## Moves somebody who prays into the next posture and returns how long that takes.
static func go(model: Node3D, pose: String) -> float:
	var way := _path(str(model.get_meta("prays_in", "stand")), pose)
	model.set_meta("prays_in", pose)
	var run := int(model.get_meta("prays_run", 0)) + 1
	model.set_meta("prays_run", run)
	var all := 0.0
	for s: Array in way:
		var a := Recorded.way(model, s[1]) if s[1] != "" else null
		var long: float = a.length if a else {"salam_right": 1.5, "salam_left": 2.0}.get(s[0], 1.05)
		if all == 0.0:
			Postures.take(model, Postures.pose(s[0]), long, s[1] if a else "", LIVES.get(s[0], SITS))
		else:
			model.get_tree().create_timer(all, false).timeout.connect(func() -> void:
				if is_instance_valid(model) and model.get_meta("prays_run", 0) == run:
					Postures.take(model, Postures.pose(s[0]), long, s[1] if a else "", LIVES.get(s[0], SITS)))
		all += long
	return all

## At once, where nobody sees it.
static func put(model: Node3D, pose: String) -> void:
	model.set_meta("prays_in", pose)
	model.set_meta("prays_run", int(model.get_meta("prays_run", 0)) + 1)
	Postures.take(model, Postures.pose(pose), 0.01, "", LIVES.get(pose, SITS))

## Every posture of a prayer in order: [pose, line, meaning, rak'ah]. "skip" stands for rak'ahs left out of the
## shorter view, which are prayed but not shown.
static func order(id: String, rakat: int, short := false) -> Array:
	var out := [["takbir", "Allahu Akbar", "Raise your hands and leave the world behind you", 1]]
	for r in range(1, rakat + 1):
		if short and r > 1 and r < rakat:
			if r == 2:
				out.append(["skip", "", "", rakat - 1])
			continue
		var aloud: bool = r <= int(LOUD.get(id, 0))
		out.append(["qiyam", "Al-Fatihah, and a surah after it" if r <= 2 else "Al-Fatihah", "Right hand over left. " + ("Recited aloud behind an imam" if aloud else "Recited quietly"), r])
		out.append_array([
			["ruku", "Subhana Rabbiya-l-'Azim", "Glory to my Lord, the Most Great", r],
			["stand", "Sami'a-llahu liman hamidah. Rabbana wa laka-l-hamd", "Allah hears the one who praises Him. Our Lord, to You belongs all praise", r],
			["sujud", "Subhana Rabbiya-l-A'la", "Glory to my Lord, the Most High", r],
			["sit", "Rabbi-ghfir li", "My Lord, forgive me", r],
			["sujud", "Subhana Rabbiya-l-A'la", "Glory to my Lord, the Most High", r]])
		if r == 2 and rakat > 2:
			out.append(["tashahhud", "At-tahiyyatu li-llah", "The first sitting: all greetings belong to Allah, and the two testimonies", r])
	out.append_array([
		["tashahhud", "At-tahiyyatu li-llah. Allahumma salli 'ala Muhammad", "The last sitting: the testimonies, and blessings on the Prophet", rakat],
		["salam_right", "As-salamu alaykum wa rahmatullah", "Peace and the mercy of Allah be upon you", rakat],
		["salam_left", "As-salamu alaykum wa rahmatullah", "Peace and the mercy of Allah be upon you", rakat]])
	return out

func _process(delta: float) -> void:
	still += delta
	if not active:
		return
	calm = move_toward(calm, 1.0 if still > 0.7 and not early else 0.35, delta * (0.10 if not early else 0.6))
	game.sound.calm = calm
	game.hud.vignette(calm * 0.75)
	if not game.scene.on:
		game.player.spring_arm.spring_length = lerpf(far, far * 0.74, smoothstep(0.0, 1.0, calm))
		game.player.yaw += delta * 0.006
	if game.hud.meter_box.visible:
		game.hud.meter_bar.value = clampf(still / SETTLE, 0.0, 1.0)

func _unhandled_input(event: InputEvent) -> void:
	if active and not game.scene.on and event.is_action_pressed("interact") and not event.is_echo():
		get_viewport().set_input_as_handled()
		if still < SETTLE:
			early = true
			if led:
				game.hud.show_toast("Let the imam move first.", 1.5)
				return
		advanced.emit()

## Returns khushu from 0 to 1. `imam` moves first and `rows` follow. Alone, `imam` is null. While game.scene is on nobody has to press anything,
## and whoever skips it has prayed just the same.
func perform(prayer: Dictionary, imam: Node3D, rows: Array, short: bool) -> float:
	active = true
	led = imam != null
	calm = 0.2
	var good := 0
	var count := 0
	var list := order(prayer["id"], int(prayer["rakat"]), short)
	game.sound.pray(true)
	for b: Node3D in rows + ([imam] if led else []):
		put(b, "stand")
	var shown := ""
	for i in list.size():
		var s: Array = list[i]
		if s[0] == "skip":
			game.hud.hide_lines()
			if not game.scene.on:
				game.hud.meter("Rak'ah %d of %d" % [s[3], prayer["rakat"]], 0.0)
			await game.hud.fade_to(1.0, 0.5)
			for b: Node3D in rows + ([imam] if led else []):
				put(b, "stand")
			shown = ""
			if game.scene.on:
				shown = "qiyam"
				game.scene.shot(SHOTS[shown], 5.0)
			await game.get_tree().create_timer(0.5).timeout
			await game.hud.fade_to(0.0, 0.5)
			continue
		var long := 0.0
		early = false
		if led:
			long = go(imam, s[0]) + 0.4
			game.get_tree().create_timer(0.4).timeout.connect(_follow.bind(rows, s[0]))
		else:
			long = _follow(rows, s[0])
		still = minf(0.0, 0.75 - long)  # Stillness begins when the body has arrived.
		if game.scene.on:
			var time: float = long + HOLDS[s[0]]
			game.hud.show_lines("", s[1], s[2])
			var kind: String = {"stand": "ruku", "sit": "sujud", "salam_left": "salam_right"}.get(s[0], s[0])  # One shot goes on over some postures.
			if kind != shown:
				var up: bool = shown == "sujud"  # Whoever rises from the floor is watched until the body is nearly there.
				shown = kind
				if up and await game.scene.wait(long * 0.6):
					break
				time -= long * 0.6 if up else 0.0
				game.scene.shot(SHOTS[kind], time * (2.6 if kind in ["ruku", "sujud"] else 1.6))
			good += 1
			count += 1
			if await game.scene.wait(time):
				break
			continue
		game.hud.meter("%s    rak'ah %d of %d" % [prayer["name"], s[3], prayer["rakat"]], 0.0)
		game.hud.show_lines("", s[1], s[2] + "      E to continue")
		await advanced
		count += 1
		if still >= SETTLE and not early:
			good += 1
	active = false
	game.sound.pray(false)
	game.hud.meter("", 0.0)
	game.hud.vignette(0.0)
	game.hud.hide_lines()
	return good / float(count)

func _follow(rows: Array, pose: String) -> float:
	var long := 0.0
	if active:
		for b: Node3D in rows:
			long = maxf(long, go(b, pose))
	return long
