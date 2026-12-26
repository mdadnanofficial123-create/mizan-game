extends Node
## Runs the steps written in CHAPTERS.json. A step names a place, and may hold a choice,
## a lesson, something to carry or things to collect. New missions need data, not code.

const Kit := preload("res://scripts/world/kit.gd")
const Lesson := preload("res://scripts/lesson.gd")

var game: Node3D

func _index(t: Dictionary) -> int:
	return int(GameState.steps.get(t["id"], 0))

func current_step(t: Dictionary) -> Dictionary:
	var list: Array = t.get("steps", [])
	var i := _index(t)
	return list[i] if i < list.size() else {}

func hint(t: Dictionary) -> String:
	var s := current_step(t)
	if s.is_empty():
		return str(t.get("hint", ""))
	if s.has("collect"):
		return "%s (%d of %d)" % [s["hint"], int(GameState.steps.get("litter_count", 0)), int(s["collect"])]
	return s["hint"]

## The first open mission whose current step happens at this place.
func at_place(place: String) -> Dictionary:
	for t: Dictionary in ChapterManager.open_missions():
		if not t["completed"]:
			var s := current_step(t)
			if not s.is_empty() and s["at"] == place and not (s.has("carry") and carrying() != ""):
				return t
	return {}

func hands_full_at(place: String) -> bool:
	if carrying() == "":
		return false
	return ChapterManager.open_missions().any(func(t: Dictionary) -> bool:
		var s := current_step(t)
		return not t["completed"] and s.has("carry") and s["at"] == place)

func carrying() -> String:
	return str(GameState.steps.get("carrying", ""))

func active_places() -> Array:
	var out := []
	for t: Dictionary in ChapterManager.open_missions():
		var s := current_step(t)
		if not t["completed"] and not s.is_empty() and not out.has(s["at"]):
			out.append(s["at"])
	return out

func run(t: Dictionary) -> void:
	var s := current_step(t)
	if s.has("lesson"):
		await Lesson.run(game.popup, s["lesson"])
		if s["lesson"] == "wudu":
			GameState.wudu_learned = true
			GameState.wudu = true
		GameState.record(t["title"], float(s.get("deen", 0)), float(s.get("barakah", 0)))
	elif s.has("options"):
		if not await _choose(t, s):
			GameState.steps["carrying"] = ""
			game.show_carried("")
			ChapterManager.complete_task(t["id"], false)
			game.hud.refresh_tasks()
			return
	else:
		game.player.act("pick_up")
	if s.get("drop", false):
		GameState.steps["carrying"] = ""
		game.show_carried("")
	if s.has("carry"):
		GameState.steps["carrying"] = s["carry"]
		game.show_carried(s["carry"])
	GameState.steps[t["id"]] = _index(t) + 1
	if _index(t) >= (t["steps"] as Array).size():
		ChapterManager.complete_task(t["id"], true)
	game.hud.refresh_tasks()

func _choose(t: Dictionary, s: Dictionary) -> bool:
	var opts: Array = s["options"].duplicate()
	opts.shuffle()
	var texts := opts.map(func(o: Dictionary) -> String: return o["text"])
	var o: Dictionary = opts[await game.popup.ask(s.get("title", t["title"]), s["text"], texts)]
	var label: String = t["title"] if o["good"] else "%s: %s" % [t["title"], o["text"]]
	if o["deen"] != 0 or o["barakah"] != 0 or o["coins"] != 0:
		GameState.record(label, o["deen"], o["barakah"], int(o["coins"]))
	game.hud.show_toast(o["reply"], 5.0)
	return o["good"]

func encounter(t: Dictionary) -> void:
	var good := await _choose(t, t)
	ChapterManager.complete_task(t["id"], good)

func picked_litter() -> void:
	var t := ChapterManager.find_task("s1_clean_courtyard")
	var n := int(GameState.steps.get("litter_count", 0)) + 1
	GameState.steps["litter_count"] = n
	if n >= int(t["steps"][0]["collect"]):
		GameState.steps[t["id"]] = 1
	game.hud.refresh_tasks()

static func carried_mesh(item: String) -> Node3D:
	var n := Node3D.new()
	match item:
		"sack":
			Kit.blob(n, Vector3.ZERO, Vector3(0.2, 0.24, 0.15), Kit.mat(Color("cdb084")), 9, 0.05)
			Kit.limb(n, Vector3(0, 0.2, 0), Vector3(0, 0.3, 0), 0.05, 0.08, Kit.mat(Color("cdb084")), 7)
		"bread":
			Kit.blob(n, Vector3.ZERO, Vector3(0.15, 0.035, 0.15), Kit.mat(Color("d39a55")), 11)
		"hay":
			Kit.blob(n, Vector3.ZERO, Vector3(0.24, 0.15, 0.17), Kit.mat(Color("d9b14a")), 9, 0.15)
		"bucket":
			Kit.put(n, Kit.lathe([Vector2(0, -0.13), Vector2(0.1, -0.13), Vector2(0.14, 0.12), Vector2(0.12, 0.12), Vector2(0, 0.08)], 10), Kit.mat(Color("6b452b")))
			Kit.put(n, Kit.lathe([Vector2(0.121, 0.1), Vector2(0, 0.101)], 10), Kit.mat(Color("2f8c94"), 0.1))
		"toy":
			var wood := Kit.mat(Color("8a5a34"))
			Kit.blob(n, Vector3.ZERO, Vector3(0.04, 0.045, 0.08), wood)
			Kit.blob(n, Vector3(0, 0.05, 0), Vector3(0.028, 0.035, 0.035), wood)
			Kit.limb(n, Vector3(0, 0.01, 0.06), Vector3(0, 0.1, 0.11), 0.02, 0.014, wood, 5)
			Kit.blob(n, Vector3(0, 0.11, 0.125), Vector3(0.018, 0.018, 0.03), wood, 6)
			for x: float in [-0.025, 0.025]:
				for z: float in [-0.045, 0.045]:
					Kit.limb(n, Vector3(x, -0.02, z), Vector3(x, -0.12, z), 0.012, 0.01, wood, 5)
	return n
