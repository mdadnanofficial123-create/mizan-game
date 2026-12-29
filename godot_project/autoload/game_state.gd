extends Node
## One life: who the player is, their stats, and the ledger of deeds.
## Deen itself lives in HonorManager (-100..100) so the original honor bar keeps working.

signal stats_changed
signal deed_recorded(entry: Dictionary)
signal practised(skill: String, points: float)
signal learned(skill: String, level: int)

const SAVE_VERSION := 5

var stages: Dictionary = load_json("res://data/life_stages.json")
var fiqh: Dictionary = load_json("res://data/fiqh_rules.json")
var lessons: Dictionary = load_json("res://data/lessons.json")

var save_path := "user://mizan_save.json"
var profile: Dictionary = {}
var stage_id := "childhood"
var day := 0
var barakah := 50.0
var coins := 0
var wudu := false
var wudu_learned := false
var prayed: Array = []
var prayer_total := 0
var streak := 0
var ledger: Array = []
var steps: Dictionary = {}
## Every choice of this life by fixed id: what, when, and who it touched. Later phases read this.
var memory: Array = []
var outfit := "everyday"
var head_on := true  # Cap or scarf.
var body := {}  # Chosen looks: skin, face, eyes, hair, hairstyle, top. Empty means the usual ones.
var explore := false  # Open city: an adult life with its own save and no story missions.
var city := {}  # Everything only the open city needs: body, bag, home, phone, skills. Empty in the story.

func _ready() -> void:
	new_life({})
	add_child(load("res://scripts/pad.gd").new())  # The controller, in every scene.

static func load_json(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		return parsed
	push_error("Could not read " + path)
	return {}

func new_life(choice: Dictionary) -> void:
	profile = {"name": "Musa", "gender": "boy", "ruleset": "strict", "custom": {}, "ironman": false, "household": "teacher"}
	profile.merge(choice, true)
	day = 0
	barakah = 50.0
	coins = 0
	wudu = false
	wudu_learned = false
	prayed = []
	prayer_total = 0
	streak = 0
	ledger = []
	steps = {}
	memory = []
	outfit = "everyday"
	head_on = true
	body = choice.get("body", {}).duplicate()
	profile.erase("body")
	explore = false
	city = {}
	stage_id = "childhood"
	HonorManager.honor_score = 0.0
	MizanState.good_deeds = 0
	MizanState.bad_deeds = 0
	ChapterManager.load_chapters()
	_set_age()
	stats_changed.emit()

func stage() -> Dictionary:
	return stages["stages"][stage_id]

func age() -> int:
	var ages: Array = stage()["ages"]
	return int(ages[mini(day, ages.size() - 1)])

func is_last_day() -> bool:
	return day >= (stage()["ages"] as Array).size() - 1

func is_girl() -> bool:
	return profile["gender"] == "girl"

func household() -> Dictionary:
	for h: Dictionary in stages["households"]:
		if h["id"] == profile["household"]:
			return h
	return stages["households"][0]

## Value of a disputed ruling under the ruleset picked at the start of this life.
func rule(id: String) -> float:
	var r: Dictionary = fiqh["rules"][id]
	var set_name: String = profile["ruleset"]
	if set_name == "custom":
		set_name = "custom_on" if profile["custom"].get(id, true) else "custom_off"
	return float(r[set_name])

## Records a deed. Raw deen is scaled for the life stage; other values apply as given.
func record(label: String, deen: float, barakah_delta := 0.0, coin_delta := 0) -> Dictionary:
	var scaled := 0.0
	if deen != 0.0:
		scaled = signf(deen) * maxf(1.0, roundf(absf(deen) * float(stage()["deen_scale"])))
	barakah = clampf(barakah + barakah_delta, 0.0, 100.0)
	var earned := coin_delta
	if coin_delta > 0 and barakah >= 60.0:
		earned += 1
	coins = maxi(0, coins + earned)
	var entry := {"label": label, "deen": scaled, "barakah": barakah_delta, "coins": earned,
		"age": age(), "good": deen >= 0.0, "repaired": false, "accountable": bool(stage()["accountable"])}
	if deen != 0.0:
		ledger.append(entry)
		MizanState.record_choice(label, deen > 0.0, scaled)
	deed_recorded.emit(entry)
	stats_changed.emit()
	return entry

## Remembers a choice by id, so people and later events can refer back to it.
func remember(id: String, choice: String, good: bool, who: Array = []) -> void:
	memory.append({"id": id, "choice": choice, "good": good, "who": who, "stage": stage_id, "age": age(), "day": day})

func open_faults() -> Array:
	return ledger.filter(func(e: Dictionary) -> bool: return not e["good"] and not e["repaired"] and not e.has("harmed"))

## Harm done to one person. Only that person can forgive it.
func wrongs(id: String) -> Array:
	return ledger.filter(func(e: Dictionary) -> bool: return e.get("harmed", "") == id and not e["repaired"])

func forgiven(id: String) -> void:
	var back := 0.0
	for e: Dictionary in wrongs(id):
		e["repaired"] = true
		back += absf(e["deen"]) * 0.6
	HonorManager.add_honor(ceilf(back))
	stats_changed.emit()

## How far somebody trusts the player, from -100 to 100. Kept with the steps, so older saves need no change.
func trust(id: String) -> float:
	return float(steps.get("trust", {}).get(id, 0.0))

func change_trust(id: String, by: float) -> void:
	steps.get_or_add("trust", {})[id] = clampf(trust(id) + by, -100.0, 100.0)

## Making amends restores most of what was lost, but the entry stays in the book.
func make_amends() -> int:
	var back := 0.0
	var faults := open_faults()
	for e: Dictionary in faults:
		e["repaired"] = true
		back += absf(e["deen"]) * 0.6
	if faults.size() > 0:
		HonorManager.add_honor(ceilf(back))
		stats_changed.emit()
	return faults.size()

func mark_prayed(id: String, deen: float) -> void:
	prayed.append(id)
	prayer_total += 1
	record("Prayed " + id.capitalize(), deen, 1.0)

func next_day() -> void:
	streak = streak + 1 if prayed.size() == 5 else 0
	day += 1
	prayed = []
	wudu = false
	steps.erase("used_today")
	_set_age()
	stats_changed.emit()

## Starts an adult life in the open city. The saved story is not touched.
func start_exploring(gender: String, chosen := {}) -> void:
	new_life({"gender": gender, "body": chosen, "name": "Musa" if gender == "boy" else "Maryam"})
	explore = true
	stage_id = "open_city"
	wudu_learned = true
	coins = 60
	city = new_city()
	_set_age()

func new_city() -> Dictionary:
	return {"energy": 85.0, "food": 70.0, "water": 75.0, "stress": 15.0, "bag": [["bread", 1, 0], ["water_bottle", 1, 0], ["dates", 3, 0]],
		"store": [["rice", 2, 0], ["lentils", 2, 0], ["eggs", 4, 0], ["onion", 3, 0], ["oil", 1, 0], ["tea", 2, 0], ["spices", 1, 0]],
		"skills": {}, "promises": [], "leads": [], "messages": [], "axes": {}, "qada": [], "income": {"clean": 0, "doubtful": 0, "wrong": 0}, "photos": 0, "screen": 0.0, "done": {}}

func skill(id: String) -> int:
	return int(sqrt(float(city.get("skills", {}).get(id, 0.0)) / 8.0))

## Skills grow by doing. Level 1 needs 8 points, level 2 needs 32, level 3 needs 72.
func practise(id: String, points: float) -> void:
	if not city.has("skills"):
		return
	practised.emit(id, points)
	var before := skill(id)
	city["skills"][id] = float(city["skills"].get(id, 0.0)) + points
	if skill(id) > before:
		learned.emit(id, skill(id))

## A deed with everything that later phases need: which part of the scale, who it touched and who saw it.
## Axes: allah, people, barakah, intention, self.
func deed(axis: String, id: String, label: String, deen: float, more := {}) -> Dictionary:
	var e := record(label, deen, float(more.get("barakah", 0.0)), int(more.get("coins", 0)))
	e["axis"] = axis
	if more.has("harmed"):
		e["harmed"] = more["harmed"]
	if city.has("axes"):
		city["axes"][axis] = float(city["axes"].get(axis, 0.0)) + deen
	remember(id, str(more.get("choice", id)), deen >= 0.0, more.get("who", []))
	memory[-1]["axis"] = axis
	memory[-1]["seen"] = int(more.get("seen", 0))
	return e

## Money that comes in, and where it came from: clean, doubtful or wrong.
func earn(amount: int, source := "clean") -> void:
	coins += amount
	if city.has("income"):
		city["income"][source] = int(city["income"][source]) + amount
	stats_changed.emit()

func spend(amount: int) -> bool:
	if coins < amount:
		return false
	coins -= amount
	stats_changed.emit()
	return true

func _set_age() -> void:
	ChapterManager.set_chapter(int(stage()["chapter"]))
	ChapterManager.set_age(age())

func city_path() -> String:
	return save_path.replace(".json", "_city.json")

func has_city() -> bool:
	return FileAccess.file_exists(city_path())

func clear_city() -> void:
	if has_city():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(city_path()))

func has_save() -> bool:
	return FileAccess.file_exists(save_path)

func clear_save() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))

func save_game() -> void:
	var f := FileAccess.open(city_path() if explore else save_path, FileAccess.WRITE)
	if f == null:
		push_error("Could not write the save file")
		return
	f.store_string(JSON.stringify({"version": SAVE_VERSION, "stage": stage_id, "memory": memory, "outfit": outfit, "head_on": head_on, "body": body, "profile": profile, "day": day, "barakah": barakah, "coins": coins,
		"deen": HonorManager.honor_score, "wudu_learned": wudu_learned, "prayer_total": prayer_total,
		"streak": streak, "ledger": ledger, "steps": steps, "city": city, "prayed": prayed if explore else [], "wudu": wudu and explore, "done": ChapterManager.completed_ids()}))

func load_game(open_city := false) -> bool:
	if not (has_city() if open_city else has_save()):
		return false
	var d := load_json(city_path() if open_city else save_path)
	if not d.has("profile") or not _upgrade(d):
		return false
	new_life(d["profile"])
	stage_id = d["stage"]
	memory = d["memory"]
	outfit = d["outfit"]
	head_on = bool(d["head_on"])
	body = d["body"]
	ChapterManager.set_chapter(int(stage()["chapter"]))
	day = int(d["day"])
	barakah = float(d["barakah"])
	coins = int(d["coins"])
	wudu_learned = bool(d["wudu_learned"])
	prayer_total = int(d["prayer_total"])
	streak = int(d["streak"])
	ledger = d["ledger"]
	steps = d["steps"]
	explore = open_city
	city = d["city"]
	if open_city:
		city.merge(new_city())
		prayed = d["prayed"]
		wudu = bool(d["wudu"])
	MizanState.good_deeds = ledger.filter(func(e: Dictionary) -> bool: return e["good"]).size()
	MizanState.bad_deeds = ledger.size() - MizanState.good_deeds
	ChapterManager.restore(d["done"])
	HonorManager.honor_score = float(d["deen"])
	_set_age()
	stats_changed.emit()
	return true

## Brings an older save up to date in place. Returns false for one this game cannot read.
func _upgrade(d: Dictionary) -> bool:
	var version := int(d.get("version", 1))
	if version > SAVE_VERSION:
		return false
	if version < 2:
		d["stage"] = "childhood"
		d["memory"] = []
		var renamed := {"hay": "cat_food", "bucket": "water"}
		var held := str(d["steps"].get("carrying", ""))
		if renamed.has(held):
			d["steps"]["carrying"] = renamed[held]
	if version < 3:
		d["outfit"] = "everyday"
		d["head_on"] = true
	if version < 4:
		d["body"] = {}
	if version < 5:
		d["city"] = {}
		d["prayed"] = []
		d["wudu"] = false
	d["version"] = SAVE_VERSION
	return stages["stages"].has(d["stage"])
