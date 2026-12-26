extends RefCounted
## Keys added in phase 2. Kept here so the project file stays small.

const KEYS := {"crouch": KEY_CTRL, "wheel": KEY_Q, "push": KEY_X, "hold_back": KEY_V}
const MOUSE := {"strike": MOUSE_BUTTON_LEFT, "block": MOUSE_BUTTON_RIGHT}

static func add() -> void:
	for id: String in KEYS:
		if not InputMap.has_action(id):
			InputMap.add_action(id)
			var e := InputEventKey.new()
			e.physical_keycode = KEYS[id]
			InputMap.action_add_event(id, e)
	for id: String in MOUSE:
		if not InputMap.has_action(id):
			InputMap.add_action(id)
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE[id]
			InputMap.action_add_event(id, e)
