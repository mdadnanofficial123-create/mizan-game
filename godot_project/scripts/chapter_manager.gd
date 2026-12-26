extends Node
## Loads CHAPTERS.json and tracks which missions are open and done.

signal chapter_changed(chapter_id: int, title: String, age: int)
signal task_completed(task_id: String, chose_good: bool)

const CATEGORIES := ["main_missions", "side_missions", "daily_activities", "random_encounters"]

var chapters_data: Dictionary = {}
var current_chapter_index: int = 0
var current_age: int = 7
var current_chapter_id: int = 1

func _ready() -> void:
	load_chapters()

func load_chapters() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://CHAPTERS.json"))
	if not parsed is Dictionary:
		push_error("ChapterManager: could not read CHAPTERS.json")
		return
	chapters_data = parsed

func set_chapter(id: int) -> void:
	var list: Array = chapters_data.get("chapters", [])
	for i in list.size():
		if int(list[i]["id"]) == id:
			current_chapter_index = i

func set_age(age: int) -> void:
	current_age = age
	var ch := get_current_chapter()
	current_chapter_id = int(ch.get("id", 1))
	chapter_changed.emit(current_chapter_id, str(ch.get("title", "")), age)

func get_current_chapter() -> Dictionary:
	var list: Array = chapters_data.get("chapters", [])
	return list[current_chapter_index] if current_chapter_index < list.size() else {}

## Missions already introduced at this age. Encounters are listed separately.
func open_missions() -> Array:
	var out: Array = []
	if GameState.explore:
		return out
	for cat: String in CATEGORIES.slice(0, 3):
		for t: Dictionary in get_current_chapter().get(cat, []):
			if int(t.get("age", 0)) <= current_age:
				out.append(t)
	return out

func encounters_now(hour: float) -> Array:
	if GameState.explore:
		return []
	return get_current_chapter().get("random_encounters", []).filter(func(t: Dictionary) -> bool:
		return not t["completed"] and int(t.get("age", 0)) <= current_age and hour >= float(t.get("hour", 0)))

func find_task(task_id: String) -> Dictionary:
	for cat: String in CATEGORIES:
		for t: Dictionary in get_current_chapter().get(cat, []):
			if t["id"] == task_id:
				return t
	return {}

## Marks a task finished. The deed itself is scored through GameState.record().
func complete_task(task_id: String, chose_good: bool) -> void:
	var t := find_task(task_id)
	if t.is_empty():
		push_warning("Task not found in current chapter: " + task_id)
		return
	t["completed"] = true
	t["chose_good"] = chose_good
	task_completed.emit(task_id, chose_good)

func reset_daily() -> void:
	for t: Dictionary in get_current_chapter().get("daily_activities", []):
		t["completed"] = false

func completed_ids() -> Dictionary:
	var out := {}
	for cat: String in CATEGORIES:
		for t: Dictionary in get_current_chapter().get(cat, []):
			if t["completed"]:
				out[t["id"]] = t.get("chose_good", true)
	return out

func restore(done: Dictionary) -> void:
	for id: String in done:
		var t := find_task(id)
		if not t.is_empty():
			t["completed"] = true
			t["chose_good"] = done[id]
