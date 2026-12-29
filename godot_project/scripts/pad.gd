extends Node
## A game controller. The one place that knows its buttons: it turns them into the same actions the keys give (controls.gd), so that nothing
## else in the game has to ask what somebody plays with. What a button does depends on the situation: on foot, at a wheel, in the air.
## In a menu the left stick moves the pointer. Without a controller this node does nothing at all.

const Controls := preload("res://scripts/controls.gd")
const Options := preload("res://scripts/options.gd")
const OURS := 77  # Marks the mouse events that come from here.
const LONG := 0.35  # Seconds after which a button counts as held.
const TURN := 880.0  # Points of the mouse per second with the right stick all the way over.
const BUTTONS := {"A": JOY_BUTTON_A, "B": JOY_BUTTON_B, "X": JOY_BUTTON_X, "Y": JOY_BUTTON_Y, "LB": JOY_BUTTON_LEFT_SHOULDER, "RB": JOY_BUTTON_RIGHT_SHOULDER,
	"L3": JOY_BUTTON_LEFT_STICK, "R3": JOY_BUTTON_RIGHT_STICK, "Up": JOY_BUTTON_DPAD_UP, "Down": JOY_BUTTON_DPAD_DOWN, "Left": JOY_BUTTON_DPAD_LEFT, "Right": JOY_BUTTON_DPAD_RIGHT,
	"Back": JOY_BUTTON_BACK, "Start": JOY_BUTTON_START}

static var menu := -1  # For the tests, where no mouse is shown: 1 a menu is open, 0 none is.

var seen := false
var device := 0
var table := {}
var down := {}  # button: seconds it has been held
var stale := {}  # Held while the situation changed: these count again after they were let go.
var sent := {}  # action: strength it has now
var loose: Array[String] = []  # Tapped: let go in the next picture.
var running := false
var pointing := false
var at := Vector2.ZERO  # The pointer, in points of the window.
var dragging := false
var rolled := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -100
	for id: StringName in InputMap.get_actions():  # The engine has buttons for its own menus. The pointer does that here.
		if str(id).begins_with("ui_"):
			for e: InputEvent in InputMap.action_get_events(id):
				if e is InputEventJoypadButton or e is InputEventJoypadMotion:
					InputMap.action_erase_event(id, e)
	Input.joy_connection_changed.connect(func(which: int, there: bool) -> void:
		if not there and which == device and seen:
			_let_go()
			seen = false
			_play_with(false))

## The last thing somebody touched decides what the hints on the screen say.
func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.4):
		device = event.device
		seen = true
		_play_with(true)
	elif Controls.on_pad and event.device != OURS:
		if event is InputEventKey or event is InputEventMouseButton or (event is InputEventMouseMotion and event.relative.length() > 4.0 and not pointing):
			_play_with(false)

func _play_with(yes: bool) -> void:
	if Controls.on_pad != yes:
		Controls.on_pad = yes
		var maker := Input.get_joy_name(device).to_lower()
		Controls.sony = ["ps3", "ps4", "ps5", "playstation", "dualshock", "dualsense", "sony"].any(func(s: String) -> bool: return s in maker)
		Controls.fresh()
		var g := get_tree().current_scene
		if g and g.get("hud") and g.hud.has_method("name_keys"):
			g.hud.name_keys()

func _situation() -> String:
	var g := get_tree().current_scene
	if g == null or g.get("rides") == null:
		return "foot"
	match str(g.rides.mode):
		"", "bike": return "bike" if g.rides.mode == "bike" else "foot"
		"chute": return "chute"
		"pilot": return "heli" if g.city.pilot.mine.get("kind", "") == "heli" else "fly"
	return "drive"

func _process(delta: float) -> void:
	if not seen:
		return
	for id in loose:
		_send(id, 0.0)
	loose.clear()
	var where := _situation()
	var points := menu == 1 if menu >= 0 else Input.mouse_mode == Input.MOUSE_MODE_VISIBLE
	if where != Controls.situation or points != pointing or table.is_empty():
		_let_go()
		table = Controls.PAD[where]
		Controls.situation = where
		Controls.fresh()
		pointing = points
		if points:
			at = get_viewport().get_screen_transform() * get_viewport().get_mouse_position()
	var left := _stick(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)
	var right := _stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)
	var held := {}
	for b: String in BUTTONS:
		held[b] = Input.is_joy_button_pressed(device, BUTTONS[b])
	var pull := {"LT": Input.get_joy_axis(device, JOY_AXIS_TRIGGER_LEFT), "RT": Input.get_joy_axis(device, JOY_AXIS_TRIGGER_RIGHT)}
	for b: String in pull:
		held[b] = pull[b] > (0.25 if down.has(b) or stale.has(b) else 0.4)
	if pointing:
		_point(delta, left, right, held)
		return
	# --- Playing ---
	var ways := {"L-": maxf(-left.x, 0.0), "L+": maxf(left.x, 0.0), "Lu": maxf(-left.y, 0.0), "Ld": maxf(left.y, 0.0)}
	for b: String in ways:
		if table.has(b):
			_lean(table[b], ways[b])
	for b: String in pull:
		if str(table.get(b, "")) in Controls.SMOOTH and not stale.has(b):
			_lean(table[b], clampf((pull[b] - 0.06) / 0.9, 0.0, 1.0))
	_buttons(delta, held)
	if where == "foot":
		if left.length() < 0.3:
			running = false
		if running != (float(sent.get("run", 0.0)) > 0.0):
			_send("run", 1.0 if running else 0.0)
	if right != Vector2.ZERO:
		_mouse(get_window().size / 2.0, right * right.length() * TURN * delta)

func _stick(x: JoyAxis, y: JoyAxis) -> Vector2:
	var v := Vector2(Input.get_joy_axis(device, x), Input.get_joy_axis(device, y))
	return v.normalized() * clampf((v.length() - 0.18) / 0.75, 0.0, 1.0) if v.length() > 0.18 else Vector2.ZERO

func _buttons(delta: float, held: Dictionary) -> void:
	for b: String in held:
		if stale.has(b):
			if not held[b]:
				stale.erase(b)
			continue
		var what: Variant = table.get(b, "")
		if what is String and (what == "" or what in Controls.SMOOTH and b in ["LT", "RT"]):
			continue
		var two: bool = what is Array
		if held[b] and not down.has(b):
			down[b] = 0.0
			if what is String:
				if what == "run" and b == "L3":
					running = not running
				else:
					_send(what, 1.0)
		elif held[b]:
			var was: float = down[b]
			down[b] = was + delta
			if two and was < LONG and down[b] >= LONG:
				_send(what[1], 1.0)
		elif down.has(b):
			if two and down[b] < LONG:
				_send(what[0], 1.0)
				loose.append(what[0])
			elif two:
				_send(what[1], 0.0)
			elif not (what == "run" and b == "L3"):
				_send(what, 0.0)
			down.erase(b)

## A menu: the left stick moves the pointer, A clicks, X is the right mouse button, B goes back, the right stick scrolls.
func _point(delta: float, left: Vector2, right: Vector2, held: Dictionary) -> void:
	var size := Vector2(get_window().size)
	var round_ := get_tree().get_first_node_in_group("wheel") as Control
	if round_ and round_.visible:  # The wheel of actions: the stick points at a field.
		if left.length() > 0.45:
			_mouse(round_.get_viewport().get_screen_transform() * (round_.size / 2.0 + left.normalized() * 126.0), Vector2.ZERO)
	elif left != Vector2.ZERO:
		var to := (at + left * left.length() * size.y * 1.25 * delta).clamp(Vector2.ONE, size - Vector2.ONE)
		_mouse(to, to - at)
	rolled += absf(right.y) * delta * 14.0
	while rolled >= 1.0:
		rolled -= 1.0
		var wheel := MOUSE_BUTTON_WHEEL_UP if right.y < 0.0 else MOUSE_BUTTON_WHEEL_DOWN
		_click(wheel, true)
		_click(wheel, false)
	for b: String in held:
		if stale.has(b):
			if not held[b]:
				stale.erase(b)
				if b == "LB" and round_ and round_.visible:
					_event("wheel", false, 0.0)  # Held, pointed, let go: that picks.
			continue
		if held[b] == down.has(b):
			continue
		if held[b]:
			down[b] = 0.0
		else:
			down.erase(b)
		match b:
			"A":
				dragging = held[b]
				_click(MOUSE_BUTTON_LEFT, held[b])
			"X": _click(MOUSE_BUTTON_RIGHT, held[b])
			"B", "Start": _event("ui_cancel", held[b], 1.0)

func _mouse(to: Vector2, by: Vector2) -> void:
	if pointing:
		at = to
		if menu < 0 and get_window().has_focus():
			Input.warp_mouse(to)
	var e := InputEventMouseMotion.new()
	e.device = OURS
	e.position = to
	e.global_position = to
	e.relative = by
	e.screen_relative = by
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if dragging else 0
	Input.parse_input_event(e)

func _click(which: MouseButton, on: bool) -> void:
	var e := InputEventMouseButton.new()
	e.device = OURS
	e.button_index = which
	e.pressed = on
	e.position = at
	e.global_position = at
	Input.parse_input_event(e)

func _event(id: String, on: bool, strength: float) -> void:
	var e := InputEventAction.new()
	e.device = OURS
	e.action = id
	e.pressed = on
	e.strength = strength if on else 0.0
	Input.parse_input_event(e)

## On or off.
func _send(id: String, strength: float) -> void:
	if float(sent.get(id, 0.0)) == strength:
		return
	if strength > 0.0:
		sent[id] = strength
	else:
		sent.erase(id)
	_event(id, strength > 0.0, strength)

## By degrees: the start and the end are told like a key, how far it goes is set quietly, or every tremble would count as a new press.
func _lean(id: String, strength: float) -> void:
	var was: float = sent.get(id, 0.0)
	if strength == was:
		return
	if strength <= 0.0:
		sent.erase(id)
		Input.action_release(id)
		_event(id, false, 0.0)
		return
	sent[id] = strength
	if was <= 0.0:
		_event(id, true, 0.01)
	Input.action_press(id, strength)

func _let_go() -> void:
	for id: String in sent.keys():
		Input.action_release(id)
		_event(id, false, 0.0)
	if dragging:
		dragging = false
		_click(MOUSE_BUTTON_LEFT, false)
	sent.clear()
	loose.clear()
	running = false
	for b: String in down:
		stale[b] = true
	down.clear()

## A blow or a crash is felt in the hands. `force` as for the shaking view.
static func rumble(force: float) -> void:
	if Controls.on_pad and Options.on("rumble") and force > 0.05:
		for which in Input.get_connected_joypads():
			Input.start_joy_vibration(which, clampf(force * 0.8, 0.0, 1.0), clampf(force * 0.6, 0.0, 1.0), clampf(0.12 + force * 0.25, 0.1, 0.6))
