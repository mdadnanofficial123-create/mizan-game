extends Control

signal encounter_finished(task_id: String, chose_good: bool)

@onready var title_label: Label = $CenterPanel/VBoxContainer/TitleLabel
@onready var prompt_label: Label = $CenterPanel/VBoxContainer/PromptLabel
@onready var good_button: Button = $CenterPanel/VBoxContainer/GoodButton
@onready var bad_button: Button = $CenterPanel/VBoxContainer/BadButton

var current_encounter: Dictionary = {}

func _ready() -> void:
	hide()
	good_button.pressed.connect(_on_good_pressed)
	bad_button.pressed.connect(_on_bad_pressed)

func show_encounter(encounter: Dictionary) -> void:
	current_encounter = encounter
	title_label.text = encounter.get("title", "Moral Choice")
	prompt_label.text = "You encounter a situation: \"%s\". How do you respond?" % encounter.get("title", "")
	
	good_button.text = "Good choice (+%.0f Honor)" % abs(encounter.get("honor_good", 10.0))
	bad_button.text = "Bad choice (%.0f Honor)" % encounter.get("honor_bad", -10.0)
	
	show()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _on_good_pressed() -> void:
	var task_id = current_encounter.get("id", "")
	if ChapterManager and task_id != "":
		ChapterManager.complete_task(task_id, true)
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	hide()
	emit_signal("encounter_finished", task_id, true)

func _on_bad_pressed() -> void:
	var task_id = current_encounter.get("id", "")
	if ChapterManager and task_id != "":
		ChapterManager.complete_task(task_id, false)
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	hide()
	emit_signal("encounter_finished", task_id, false)

