extends Node
## Time of day and the five prayer windows. Runs only while a gameplay scene starts it.

signal prayer_started(prayer: Dictionary)
signal prayer_missed(prayer: Dictionary)

const PRAYERS: Array[Dictionary] = [
	{"id": "fajr", "name": "Fajr", "start": 5.0, "end": 6.4, "rakat": 2},
	{"id": "dhuhr", "name": "Dhuhr", "start": 12.25, "end": 15.5, "rakat": 4},
	{"id": "asr", "name": "Asr", "start": 15.5, "end": 18.25, "rakat": 4},
	{"id": "maghrib", "name": "Maghrib", "start": 18.25, "end": 19.6, "rakat": 3},
	{"id": "isha", "name": "Isha", "start": 19.6, "end": 24.0, "rakat": 4},
]
const WAKE := 4.9
const LATEST := 23.0

@export var seconds_per_hour := 40.0
var hour := WAKE
var running := false
var pace := 1.0  # Slower when a prayer is about to run out, so that there is time to reach a mat.

func start_day() -> void:
	hour = WAKE
	running = true

func _process(delta: float) -> void:
	if running:
		var p := due()
		pace = 0.5 if GameState.explore and not p.is_empty() and float(p["end"]) - hour < 0.35 else 1.0
		advance(delta / seconds_per_hour * pace)

func advance(hours: float) -> void:
	var before := hour
	hour = minf(hour + hours, LATEST)
	for p in PRAYERS:
		if before < p["end"] and hour >= p["end"] and not GameState.prayed.has(p["id"]):
			prayer_missed.emit(p)
	for p in PRAYERS:
		if before < p["start"] and hour >= p["start"]:
			prayer_started.emit(p)

## The prayer whose time it is now, or an empty dictionary.
func current() -> Dictionary:
	for p in PRAYERS:
		if hour >= p["start"] and hour < p["end"]:
			return p
	return {}

## The prayer whose time it is and which has not been prayed yet.
func due() -> Dictionary:
	var p := current()
	return {} if p.is_empty() or GameState.prayed.has(p["id"]) else p

func upcoming() -> Dictionary:
	for p in PRAYERS:
		if hour < p["start"]:
			return p
	return {}

func clock_text(h := -1.0) -> String:
	var t := hour if h < 0.0 else h
	var m := int(t * 60.0)
	@warning_ignore("integer_division")
	var hh := m / 60
	return "%d:%02d %s" % [12 if hh % 12 == 0 else hh % 12, m % 60, "am" if hh % 24 < 12 else "pm"]

func is_bedtime() -> bool:
	return hour >= PRAYERS[4]["start"]
