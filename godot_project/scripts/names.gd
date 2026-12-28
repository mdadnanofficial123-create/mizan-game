extends RefCounted
## What people are called. Nobody in the street wears a name: one sees a student, a baker, an elderly man. Only the family and people of
## a story have one, and whoever told you theirs (GameState.city "names", by the hidden key; the ledger will write it).
## What you did to somebody hangs on that key, never on the words here.

## The names one was told. Looked up by hand, because checks load this script without a running game.
static func _told() -> Dictionary:
	var state := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("GameState")
	return state.city.get("names", {}) if state else {}

## As a heading or before what they say: "Student", "Yusuf".
static func head(n: Node3D) -> String:
	if "data" in n:
		return str(n.data["name"])
	var told: String = str(_told().get(n.get_meta("key", ""), ""))
	return told if told != "" else str(n.get_meta("who", "Somebody"))

## Without what follows the comma: "Hajj Yunus" of "Hajj Yunus, a patient".
static func short(n: Node3D) -> String:
	return head(n).get_slice(",", 0)

static func has_name(n: Node3D) -> bool:
	return "data" in n or not n.has_meta("role") or _told().has(n.get_meta("key", ""))

## Inside a sentence: "the student", "Yusuf".
static func mid(n: Node3D) -> String:
	return short(n) if has_name(n) else "the " + short(n).to_lower()

## At its beginning: "The student", "Yusuf".
static func start(n: Node3D) -> String:
	return short(n) if has_name(n) else "The " + short(n).to_lower()

## What somebody is called whose name nobody told: "city worker" becomes "City worker".
static func role(n: Node3D, words: String) -> void:
	n.set_meta("who", words.left(1).to_upper() + words.substr(1))
	n.set_meta("role", true)
