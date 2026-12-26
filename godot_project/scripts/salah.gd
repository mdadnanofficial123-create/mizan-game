extends Node
## One guided rak'ah. E moves on; settling in each posture before moving earns full khushu.

signal advanced

const Postures := preload("res://scripts/world/postures.gd")
const SETTLE := 1.3

const ORDER := [
	["takbir", "Allahu Akbar", "Raise your hands and leave the world behind you"],
	["qiyam", "Al-Fatihah", "Standing, right hand over left"],
	["ruku", "Subhana Rabbiya-l-'Azim", "Glory to my Lord, the Most Great"],
	["stand", "Sami'a-llahu liman hamidah", "Allah hears the one who praises Him"],
	["sujud", "Subhana Rabbiya-l-A'la", "Glory to my Lord, the Most High"],
	["sit", "Rabbi-ghfir li", "My Lord, forgive me"],
	["sujud", "Subhana Rabbiya-l-A'la", "Glory to my Lord, the Most High"],
	["sit", "At-tahiyyatu li-llah", "All greetings of praise belong to Allah"],
	["salam_right", "As-salamu alaykum wa rahmatullah", "Peace and the mercy of Allah be upon you"],
	["salam_left", "As-salamu alaykum wa rahmatullah", "Peace and the mercy of Allah be upon you"],
]

var active := false
var still := 0.0

func _process(delta: float) -> void:
	still += delta

func _unhandled_input(event: InputEvent) -> void:
	if active and event.is_action_pressed("interact") and not event.is_echo():
		get_viewport().set_input_as_handled()
		advanced.emit()

## Returns khushu from 0 to 1.
func perform(hud: Control, prayer: Dictionary, bodies: Array) -> float:
	active = true
	var calm := 0
	for i in ORDER.size():
		var s: Array = ORDER[i]
		for b: Node3D in bodies:
			Postures.apply(b, s[0], 0.75)
		hud.show_lines("", s[1], s[2] + "      E to continue")
		if i == 0:
			hud.show_toast("%s, %d rak'ahs. One is shown here. Be still in each posture before you move on." % [prayer["name"], prayer["rakat"]], 5.0)
		still = 0.0
		await advanced
		if still >= SETTLE:
			calm += 1
	active = false
	hud.hide_lines()
	return calm / float(ORDER.size())
