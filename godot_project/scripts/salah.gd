extends Node
## A whole prayer with its right number of rak'ahs. E moves on. Being still in each posture before moving is
## khushu: the city grows quiet, the view comes closer and breathing can be heard. Behind an imam nobody goes first.

signal advanced

const Postures := preload("res://scripts/world/postures.gd")
const Look := preload("res://scripts/world/character_look.gd")
const SETTLE := 1.3
const LOUD := {"fajr": 2, "maghrib": 2, "isha": 2}  # Rak'ahs in which the imam recites aloud.

var active := false
var still := 0.0
var calm := 0.0  # How present the player is now, from 0 to 1.
var early := false
var game: Node3D
var led := false
var breath_base := Quaternion.IDENTITY
var breathing := false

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
	game.player.spring_arm.spring_length = lerpf(3.6, 2.6, smoothstep(0.0, 1.0, calm))
	game.player.yaw += delta * 0.006
	if game.hud.meter_box.visible:
		game.hud.meter_bar.value = clampf(still / SETTLE, 0.0, 1.0)
	# The chest rises and falls while the body is still.
	var sk := Look.skeleton_of(game.player.model)
	var i := sk.find_bone("spine")
	if still > 0.85:
		if not breathing:
			breathing = true
			breath_base = sk.get_bone_pose_rotation(i)
		sk.set_bone_pose_rotation(i, breath_base * Quaternion(Vector3.RIGHT, 0.010 * sin((still - 0.85) * 1.7)))

func _unhandled_input(event: InputEvent) -> void:
	if active and event.is_action_pressed("interact") and not event.is_echo():
		get_viewport().set_input_as_handled()
		if still < SETTLE:
			early = true
			if led:
				game.hud.show_toast("Let the imam move first.", 1.5)
				return
		advanced.emit()

## Returns khushu from 0 to 1. `imam` moves first and `rows` follow. Alone, `imam` is null.
func perform(prayer: Dictionary, imam: Node3D, rows: Array, short: bool) -> float:
	active = true
	led = imam != null
	calm = 0.2
	var good := 0
	var count := 0
	var list := order(prayer["id"], int(prayer["rakat"]), short)
	game.sound.pray(true)
	for i in list.size():
		var s: Array = list[i]
		breathing = false
		if s[0] == "skip":
			game.hud.hide_lines()
			game.hud.meter("Rak'ah %d of %d" % [s[3], prayer["rakat"]], 0.0)
			await game.hud.fade_to(1.0, 0.5)
			for b: Node3D in rows + ([imam] if led else []):
				Postures.apply(b, "stand", 0.01)
			await game.get_tree().create_timer(0.5).timeout
			await game.hud.fade_to(0.0, 0.5)
			continue
		still = -0.45 if led else 0.0
		early = false
		if led:
			Postures.apply(imam, s[0], 0.75)
			game.get_tree().create_timer(0.4).timeout.connect(_follow.bind(rows, s[0]))
		else:
			_follow(rows, s[0])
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

func _follow(rows: Array, pose: String) -> void:
	if active:
		for b: Node3D in rows:
			Postures.apply(b, pose, 0.75)
