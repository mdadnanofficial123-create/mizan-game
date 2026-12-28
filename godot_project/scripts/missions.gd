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

## Those of the family and the neighbours whom something you are doing now is about: only they stand on the map.
func people_now() -> Array:
	var out := []
	for t: Dictionary in ChapterManager.open_missions():
		if not t["completed"]:
			for id: String in t.get("who", []) + [str(current_step(t).get("at", ""))]:
				if not out.has(id):
					out.append(id)
	return out

func run(t: Dictionary) -> void:
	var s := current_step(t)
	if s.has("lesson"):
		await Lesson.run(game.popup, s["lesson"])
		if s["lesson"] == "wudu":
			GameState.wudu_learned = true
			GameState.wudu = true
		GameState.record(t["title"], float(s.get("deen", 0)), float(s.get("barakah", 0)))
		GameState.remember(t["id"], "learned_" + str(s["lesson"]), true, t.get("who", []))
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
	GameState.remember(t["id"], o["id"], o["good"], t.get("who", []))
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
		"parcel":
			Kit.box(n, Vector3(0.32, 0.24, 0.24), Vector3.ZERO, Kit.mat(Color("b58d5c")))
			Kit.box(n, Vector3(0.05, 0.245, 0.245), Vector3.ZERO, Kit.mat(Color("e9dcc6")))
		"bread":
			Kit.blob(n, Vector3.ZERO, Vector3(0.15, 0.035, 0.15), Kit.mat(Color("d39a55")), 11)
		"cat_food":
			Kit.box(n, Vector3(0.24, 0.32, 0.12), Vector3.ZERO, Kit.mat(Color("d9772f")))
			Kit.box(n, Vector3(0.18, 0.12, 0.125), Vector3(0, 0.02, 0), Kit.mat(Color("f7f3ea")))
		"water":
			Kit.put(n, Kit.lathe([Vector2(0, -0.18), Vector2(0.12, -0.18), Vector2(0.12, 0.08), Vector2(0.04, 0.15), Vector2(0.04, 0.2), Vector2(0, 0.2)], 12), Kit.mat(Color("7fc4dd"), 0.15))
			Kit.put(n, Kit.lathe([Vector2(0.05, 0.18), Vector2(0.05, 0.23), Vector2(0, 0.23)], 10), Kit.mat(Color("2a62a8")))
		"toy":
			Kit.box(n, Vector3(0.09, 0.04, 0.2), Vector3(0, -0.08, 0), Kit.mat(Color("c23b2e"), 0.35))
			Kit.box(n, Vector3(0.075, 0.035, 0.1), Vector3(0, -0.045, -0.01), Kit.mat(Color("bfe0ea"), 0.2))
			for x: float in [-0.045, 0.045]:
				for z: float in [-0.06, 0.06]:
					Kit.blob(n, Vector3(x, -0.1, z), Vector3(0.012, 0.024, 0.024), Kit.mat(Color("22252b")), 8)
	return n
