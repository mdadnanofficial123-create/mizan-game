extends Node
## One life: who the player is, their stats, and the ledger of deeds.
## Deen itself lives in HonorManager (-100..100) so the original honor bar keeps working.

signal stats_changed
signal deed_recorded(entry: Dictionary)

const STAGE := "childhood"

var stages: Dictionary = load_json("res://data/life_stages.json")
var fiqh: Dictionary = load_json("res://data/fiqh_rules.json")
var lessons: Dictionary = load_json("res://data/lessons.json")

var save_path := "user://mizan_save.json"
var profile: Dictionary = {}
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

func _ready() -> void:
	new_life({})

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
	HonorManager.honor_score = 0.0
	MizanState.good_deeds = 0
	MizanState.bad_deeds = 0
	ChapterManager.load_chapters()
	_set_age()
	stats_changed.emit()

func stage() -> Dictionary:
	return stages["stages"][STAGE]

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

func open_faults() -> Array:
	return ledger.filter(func(e: Dictionary) -> bool: return not e["good"] and not e["repaired"])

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
	_set_age()
	stats_changed.emit()

func _set_age() -> void:
	ChapterManager.set_age(age())

func has_save() -> bool:
	return FileAccess.file_exists(save_path)

func clear_save() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))

func save_game() -> void:
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f == null:
		push_error("Could not write the save file")
		return
	f.store_string(JSON.stringify({"profile": profile, "day": day, "barakah": barakah, "coins": coins,
		"deen": HonorManager.honor_score, "wudu_learned": wudu_learned, "prayer_total": prayer_total,
		"streak": streak, "ledger": ledger, "steps": steps, "done": ChapterManager.completed_ids()}))

func load_game() -> bool:
	if not has_save():
		return false
	var d := load_json(save_path)
	if not d.has("profile"):
		return false
	new_life(d["profile"])
	day = int(d["day"])
	barakah = float(d["barakah"])
	coins = int(d["coins"])
	wudu_learned = bool(d["wudu_learned"])
	prayer_total = int(d["prayer_total"])
	streak = int(d["streak"])
	ledger = d["ledger"]
	steps = d["steps"]
	MizanState.good_deeds = ledger.filter(func(e: Dictionary) -> bool: return e["good"]).size()
	MizanState.bad_deeds = ledger.size() - MizanState.good_deeds
	ChapterManager.restore(d["done"])
	HonorManager.honor_score = float(d["deen"])
	_set_age()
	stats_changed.emit()
	return true
