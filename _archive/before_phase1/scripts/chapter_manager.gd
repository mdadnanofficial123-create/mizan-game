extends Node

signal chapter_changed(chapter_id: int, title: String, age: int)
signal task_completed(task_id: String, chose_good: bool)

var chapters_data: Dictionary = {}
var current_chapter_index: int = 0
var current_age: int = 7
var current_chapter_id: int = 1

func _ready() -> void:
	load_chapters()

func load_chapters() -> void:
	var file = FileAccess.open("res://CHAPTERS.json", FileAccess.READ)
	if file:
		var json = JSON.new()
		var error = json.parse(file.get_as_text())
		if error == OK:
			chapters_data = json.get_data()
			if chapters_data.has("chapters") and chapters_data["chapters"].size() > 0:
				var ch = chapters_data["chapters"][0]
				current_chapter_id = ch.get("id", 1)
				current_age = ch.get("age_range", [7, 10])[0]
				emit_signal("chapter_changed", current_chapter_id, ch.get("title", "Childhood"), current_age)
				print("ChapterManager: Loaded Chapter 1 - Childhood successfully.")
		else:
			print("ChapterManager Error: Failed to parse CHAPTERS.json")
	else:
		print("ChapterManager Error: Could not open res://CHAPTERS.json")

func get_current_chapter() -> Dictionary:
	if chapters_data.has("chapters") and current_chapter_index < chapters_data["chapters"].size():
		return chapters_data["chapters"][current_chapter_index]
	return {}

func complete_task(task_id: String, chose_good: bool) -> void:
	var chapter = get_current_chapter()
	if chapter.is_empty():
		return
	
	# Search across task arrays
	for cat in ["main_missions", "side_missions", "daily_activities", "random_encounters"]:
		if chapter.has(cat):
			for task in chapter[cat]:
				if task["id"] == task_id:
					task["completed"] = true
					var delta = task["honor_good"] if chose_good else task["honor_bad"]
					if HonorManager:
						HonorManager.add_honor(delta)
					emit_signal("task_completed", task_id, chose_good)
					print("Task completed: ", task_id, " | Chose good: ", chose_good, " | Honor delta: ", delta)
					return
	print("Task not found in current chapter: ", task_id)
