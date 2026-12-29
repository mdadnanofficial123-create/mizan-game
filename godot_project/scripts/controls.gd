extends RefCounted
## Every key of the game in one place, and the keys the player has chosen instead. They are kept in options.cfg.

static var file := "user://options.cfg"  # Tests use one of their own.
## id: [what it does, key or mouse button, group]
const LIST := {
	"move_forward": ["Forward", KEY_W, "Moving"], "move_back": ["Back", KEY_S, "Moving"], "move_left": ["Left", KEY_A, "Moving"], "move_right": ["Right", KEY_D, "Moving"],
	"run": ["Run, more power", KEY_SHIFT, "Moving"], "jump": ["Jump, brake, air brake, go up", KEY_SPACE, "Moving"], "crouch": ["Crouch, less power, go down", KEY_CTRL, "Moving"],
	"interact": ["Use, pick up, get in and out", KEY_E, "Doing"], "wheel": ["Actions and greetings", KEY_Q, "Doing"], "head": ["Cap or scarf", KEY_C, "Doing"], "handle": ["Open, close or switch what is in the hand", KEY_R, "Doing"], "horn": ["Horn or bell", KEY_H, "Doing"], "lights": ["Headlights", KEY_L, "Doing"], "hazard": ["Hazard lights", KEY_K, "Doing"],
	"rudder": ["Car: indicator left. In the air: rudder left", KEY_Z, "Doing"], "flaps": ["Flaps of an aeroplane", KEY_F, "Doing"],
	"strike": ["Hit", -MOUSE_BUTTON_LEFT, "Fighting"], "block": ["Guard", -MOUSE_BUTTON_RIGHT, "Fighting"], "push": ["Push. Car: indicator right. In the air: rudder right", KEY_X, "Fighting"], "grab": ["Grab somebody, and throw", KEY_G, "Fighting"],
	"hold_back": ["Hold your anger back", KEY_V, "Fighting"], "weapon": ["Take what you swing into the hand, or put it into the bag", KEY_B, "Fighting"], "throw": ["Throw what is in the hand", KEY_T, "Fighting"],
	"bag": ["Bag", KEY_I, "Looking"], "phone": ["Phone", KEY_P, "Looking"], "notes": ["Journal", KEY_J, "Looking"], "map": ["Map", KEY_M, "Looking"], "goals": ["All goals", KEY_TAB, "Looking"]}

## What the same keys do in and on things, for the page with all keys.
const WAYS := [
	["Car, motorbike", "W and S drive and brake, A and D steer, Space is the hand brake, H the horn. L switches the headlights, Z and X the indicators, K the hazard lights. Stop, then E to get out"],
	["Bicycle", "WASD to ride, Shift to go faster, E to get off"],
	["Aeroplane", "W rolls on the ground, S lifts the nose. In the air W dives, S climbs, A and D lean. Shift more power, Ctrl less, and it stays there. Space slows down, on the ground it brakes. Z and X rudder, F flaps. E jumps out"],
	["Helicopter", "Space goes up, Ctrl goes down. W forward, S back, A and D turn, Z and X slide sideways. E gets out on the ground"],
	["Boat", "W and S for the motor, A and D to steer. E steps off"],
	["Train", "W gives power, S brakes. E gets out while the doors are open"],
	["Parachute", "First you fall: Space or E opens it. A and D turn, W dives, S floats and brakes before the ground"],
	["Fight", "Left mouse strikes, hold right mouse to block. Space steps away. G grabs and throws, hold right mouse then to choke, E lets go"],
	["In the hand", "One thing at a time. Left mouse strikes with a stick, an umbrella or a tool, T throws it, B puts it into the bag. R opens and closes an umbrella and switches a torch. What needs both hands is put down with E and thrown with T"],
	["Everywhere", "WASD to walk, Shift to run, Space jumps and climbs, Ctrl crouches, E uses things, Q opens the wheel of actions, I bag, P phone, J journal, M map, Tab all goals, Esc pause"]]

## The buttons of a controller (pad.gd), by situation. Two actions: a short press and a long one. "L-", "L+", "Lu", "Ld" is the left stick.
const LOOKING := {"Up": ["phone", "notes"], "Back": ["map", "goals"], "Start": "ui_cancel"}
const WHEELS := {"L-": "move_left", "L+": "move_right", "RT": "move_forward", "LT": "move_back", "A": "jump", "X": "interact", "B": "horn", "Y": "handle",
	"LB": "rudder", "RB": "push", "Down": ["lights", "hazard"], "Left": "bag", "Up": ["phone", "notes"], "Back": ["map", "goals"], "Start": "ui_cancel"}
const WINGS := {"L-": "move_left", "L+": "move_right", "Lu": "move_forward", "Ld": "move_back", "RT": "run", "LT": "crouch", "A": "jump", "X": "interact",
	"LB": "rudder", "RB": "push", "Down": "flaps", "Up": ["phone", "notes"], "Back": ["map", "goals"], "Start": "ui_cancel"}
const PAD := {
	"foot": {"L-": "move_left", "L+": "move_right", "Lu": "move_forward", "Ld": "move_back", "A": "jump", "B": "crouch", "X": "interact", "Y": "grab", "LB": "wheel", "RB": ["push", "throw"],
		"RT": "strike", "LT": "block", "L3": "run", "R3": "hold_back", "Down": ["handle", "head"], "Left": "bag", "Right": "weapon", "Up": ["phone", "notes"], "Back": ["map", "goals"], "Start": "ui_cancel"},
	"drive": WHEELS,
	"bike": {"L-": "move_left", "L+": "move_right", "RT": "move_forward", "LT": "move_back", "A": "run", "X": "interact", "B": "horn", "Up": ["phone", "notes"], "Back": ["map", "goals"], "Start": "ui_cancel"},
	"fly": WINGS,
	"heli": {"L-": "move_left", "L+": "move_right", "Lu": "move_forward", "Ld": "move_back", "RT": "jump", "LT": "crouch", "X": "interact", "LB": "rudder", "RB": "push",
		"Up": ["phone", "notes"], "Back": ["map", "goals"], "Start": "ui_cancel"},
	"chute": {"L-": "move_left", "L+": "move_right", "Lu": "move_forward", "Ld": "move_back", "A": "jump", "X": "interact", "Start": "ui_cancel"}}
const SMOOTH := ["move_left", "move_right", "move_forward", "move_back"]  # Also "run", "crouch" and "jump" on the triggers would do; a key is enough there.
const SONY := {"A": "Cross", "B": "Circle", "X": "Square", "Y": "Triangle", "LB": "L1", "RB": "R1", "LT": "L2", "RT": "R2", "Back": "Share", "Start": "Options"}
const SPOTS := ["drive", "bike", "fly", "heli", "drive", "drive", "chute", "foot", "foot", "foot"]  # Which of them each row of WAYS is about.

static var on_pad := false
static var sony := false
static var situation := ""
static var _said := {}

## What the texts say has changed: another device, another situation, another key.
static func fresh() -> void:
	_said.clear()

## The button for an action, as it is printed on the controller. Empty when there is none.
static func button(id: String, where := "") -> String:
	var t: Dictionary = PAD[where if where != "" else (situation if situation != "" else "foot")]
	for b: String in t:
		var what: Variant = t[b]
		if what is String and what != id or what is Array and not id in what:
			continue
		var name_: String = {"L-": "left stick to the left", "L+": "left stick to the right", "Lu": "left stick forward", "Ld": "left stick back", "Up": "D-pad up", "Down": "D-pad down", "Left": "D-pad left", "Right": "D-pad right"}.get(b, SONY.get(b, b) if sony else b)
		return "%s (hold)" % name_ if what is Array and what[1] == id else name_
	return ""

static var chosen := {}  # Only what differs from the list: id to code. Mouse buttons are below zero.

static func add() -> void:
	var f := ConfigFile.new()
	f.load(file)
	chosen = {}
	for id: String in LIST:
		if not InputMap.has_action(id):
			InputMap.add_action(id)
		var c := int(f.get_value("keys", id, LIST[id][1]))
		if c != int(LIST[id][1]):
			chosen[id] = c
		_bind(id)
	fresh()

static func code(id: String) -> int:
	return int(chosen.get(id, LIST[id][1]))

## The arrows and the gamepad stay as they are. Only the key itself changes.
static func _bind(id: String) -> void:
	for e: InputEvent in InputMap.action_get_events(id):
		if e.has_meta("own") or (e is InputEventKey and (e.physical_keycode == int(LIST[id][1]) or e.keycode == int(LIST[id][1]))) or e is InputEventMouseButton:
			InputMap.action_erase_event(id, e)
	var c := code(id)
	var n: InputEvent
	if c < 0:
		n = InputEventMouseButton.new()
		n.button_index = -c as MouseButton
	else:
		n = InputEventKey.new()
		n.physical_keycode = c as Key
	n.set_meta("own", true)
	InputMap.action_add_event(id, n)

## Gives an action another key. Whatever had that key before gets the old one, so nothing is ever without a key.
static func change(id: String, to: int) -> String:
	var was := code(id)
	var other := ""
	for o: String in LIST:
		if o != id and code(o) == to:
			other = o
	for pair: Array in [[id, to], [other, was]]:
		if pair[0] == "":
			continue
		chosen.erase(pair[0])
		if int(pair[1]) != int(LIST[pair[0]][1]):
			chosen[pair[0]] = pair[1]
		_bind(pair[0])
	_keep()
	return other

static func reset() -> void:
	chosen = {}
	for id: String in LIST:
		_bind(id)
	_keep()

static func _keep() -> void:
	fresh()
	var f := ConfigFile.new()
	f.load(file)
	if f.has_section("keys"):
		f.erase_section("keys")
	for id: String in chosen:
		f.set_value("keys", id, chosen[id])
	f.save(file)

## The code of a pressed key or button, or 0.
static func pressed(event: InputEvent) -> int:
	if event is InputEventKey and event.pressed and not event.echo:
		return int(event.physical_keycode if event.physical_keycode != 0 else event.keycode)
	if event is InputEventMouseButton and event.pressed and not event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		return -int(event.button_index)
	return 0

static func named(id: String) -> String:
	if on_pad and button(id) != "":
		return button(id)
	return name_of(code(id))

static func name_of(c: int) -> String:
	if c < 0:
		return {MOUSE_BUTTON_LEFT: "Left mouse", MOUSE_BUTTON_RIGHT: "Right mouse", MOUSE_BUTTON_MIDDLE: "Middle mouse"}.get(-c, "Mouse %d" % -c)
	return OS.get_keycode_string(c as Key)

## Puts the chosen keys into a text that was written for the usual ones, such as "E to get off".
## With a controller in the hands it is the buttons, of the situation one is in or of `where`.
static func words(text: String, where := "") -> String:
	if chosen.is_empty() and not on_pad:
		return text
	var key := where + "|" + text
	if not _said.has(key):
		if _said.size() > 300:
			_said.clear()
		_said[key] = _words(text, where)
	return _said[key]

static func _words(text: String, where: String) -> String:
	var out := text
	var marks := {}
	var next := 0xE000
	if on_pad:
		out = out.replace("WASD", "the left stick" if not (where if where != "" else situation) in ["drive", "bike"] else "%s, %s and the left stick" % [button("move_forward", where), button("move_back", where)])
		out = out.replace("A and D", "the left stick").replace("Esc", "Options" if sony else "Start").replace("Hold right mouse", "Hold " + button("block", "foot")).replace("hold right mouse", "hold " + button("block", "foot"))
	for id: String in (LIST if on_pad else chosen):
		var new_ := button(id, where) if on_pad else named(id)
		if new_ == "":
			continue
		var usual := name_of(int(LIST[id][1]))
		var pattern := "\\b%s\\b" % usual
		if usual in ["A", "I"]:  # Also words of the language.
			pattern = "(?<=Press )%s\\b|\\b%s(?= and D\\b)|\\b%s(?= (for|bag)\\b)" % [usual, usual, usual]
		var r := RegEx.create_from_string(pattern)
		var mark := String.chr(next)
		next += 1
		out = r.sub(out, mark, true)
		marks[mark] = new_
	if not on_pad and ["move_forward", "move_left", "move_back", "move_right"].any(func(id: String) -> bool: return chosen.has(id)):
		out = out.replace("WASD", " ".join(["move_forward", "move_left", "move_back", "move_right"].map(func(id: String) -> String: return named(id))))
	for m: String in marks:
		out = out.replace(m, marks[m])
	return out
