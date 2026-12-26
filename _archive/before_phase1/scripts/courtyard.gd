extends Node3D

@onready var encounter_popup = $HUD/EncounterPopup

func _ready() -> void:
	if encounter_popup:
		print("Courtyard ready. Press R to trigger a random encounter.")

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_R:
			trigger_random_encounter()

func trigger_random_encounter() -> void:
	if not ChapterManager or not encounter_popup:
		return
		
	var chapter = ChapterManager.get_current_chapter()
	if chapter.is_empty() or not chapter.has("random_encounters"):
		print("No random encounters found in current chapter.")
		return
		
	var uncompleted = []
	for enc in chapter["random_encounters"]:
		if not enc.get("completed", false):
			uncompleted.append(enc)
			
	if uncompleted.is_empty():
		print("All random encounters for this chapter are already completed!")
		return
		
	uncompleted.shuffle()
	var selected_encounter = uncompleted[0]
	print("Triggering random encounter: ", selected_encounter.get("title"))
	encounter_popup.show_encounter(selected_encounter)
