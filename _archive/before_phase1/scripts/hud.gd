extends Control

@onready var marker: ColorRect = $HonorPanel/Marker
@onready var honor_label: Label = $HonorLabel
@onready var chapter_label: Label = $ChapterBadgePanel/ChapterLabel
@onready var items_container: VBoxContainer = $ChecklistPanel/VBoxContainer/ItemsContainer

var good_bad_label: Label
var prompt_label: Label
var toast_label: Label
var toast_timer: Timer

func _ready() -> void:
	add_to_group("hud")
	
	if HonorManager:
		HonorManager.honor_changed.connect(_on_honor_changed)
		_update_honor_ui(HonorManager.honor_score)
	
	if ChapterManager:
		ChapterManager.chapter_changed.connect(_on_chapter_changed)
		ChapterManager.task_completed.connect(_on_task_completed)
		_update_checklist()
		
	if MizanState:
		MizanState.balance_changed.connect(_on_balance_changed)
		_update_balance_ui(MizanState.good_deeds, MizanState.bad_deeds)

	_setup_dynamic_ui_elements()

func _setup_dynamic_ui_elements() -> void:
	if not has_node("GoodBadPanel"):
		var gb_panel = Panel.new()
		gb_panel.name = "GoodBadPanel"
		gb_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT, Control.PRESET_MODE_MINSIZE, 20)
		gb_panel.position = Vector2(20, 70)
		gb_panel.size = Vector2(240, 45)
		
		var gb_bg = ColorRect.new()
		gb_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		gb_bg.color = Color(0.1, 0.1, 0.1, 0.8)
		gb_panel.add_child(gb_bg)
		
		good_bad_label = Label.new()
		good_bad_label.name = "GoodBadLabel"
		good_bad_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		good_bad_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		good_bad_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		good_bad_label.text = "Good: 0 | Bad: 0"
		good_bad_label.add_theme_font_size_override("font_size", 14)
		good_bad_label.add_theme_color_override("font_color", Color(0.9, 0.9, 0.9, 1))
		gb_panel.add_child(good_bad_label)
		add_child(gb_panel)
	else:
		good_bad_label = $GoodBadPanel/GoodBadLabel

	if not has_node("PromptLabel"):
		prompt_label = Label.new()
		prompt_label.name = "PromptLabel"
		prompt_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		prompt_label.anchor_top = 0.82
		prompt_label.anchor_bottom = 0.88
		prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		prompt_label.text = ""
		prompt_label.visible = false
		prompt_label.add_theme_font_size_override("font_size", 22)
		prompt_label.add_theme_color_override("font_color", Color(1, 1, 0.2, 1))
		prompt_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
		prompt_label.add_theme_constant_override("outline_size", 6)
		add_child(prompt_label)
	else:
		prompt_label = $PromptLabel

func show_prompt(text: String) -> void:
	if prompt_label:
		prompt_label.text = text
		prompt_label.visible = true

func hide_prompt() -> void:
	if prompt_label:
		prompt_label.visible = false
		prompt_label.text = ""

func show_toast(text: String) -> void:
	if not has_node("ToastLabel"):
		toast_label = Label.new()
		toast_label.name = "ToastLabel"
		toast_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		toast_label.anchor_top = 0.15
		toast_label.anchor_bottom = 0.22
		toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		toast_label.text = ""
		toast_label.visible = false
		toast_label.add_theme_font_size_override("font_size", 20)
		toast_label.add_theme_color_override("font_color", Color(0.2, 1.0, 0.4, 1))
		toast_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
		toast_label.add_theme_constant_override("outline_size", 5)
		add_child(toast_label)
	else:
		toast_label = $ToastLabel
		
	if toast_label:
		toast_label.text = text
		toast_label.visible = true
		if toast_timer:
			toast_timer.stop()
			toast_timer.queue_free()
		toast_timer = Timer.new()
		toast_timer.wait_time = 3.5
		toast_timer.one_shot = true
		toast_timer.timeout.connect(func():
			if toast_label:
				toast_label.visible = false
		)
		add_child(toast_timer)
		toast_timer.start()

func _on_balance_changed(good: int, bad: int) -> void:
	_update_balance_ui(good, bad)

func _update_balance_ui(good: int, bad: int) -> void:
	if good_bad_label:
		good_bad_label.text = "Good Deeds: %d | Bad: %d" % [good, bad]

func _on_honor_changed(new_score: float) -> void:
	_update_honor_ui(new_score)

func _update_honor_ui(score: float) -> void:
	var normalized = (score + 100.0) / 200.0
	var panel_width = 300.0
	marker.position.x = normalized * panel_width - (marker.size.x / 2.0)
	
	if score < 0:
		marker.color = Color(0.9, 0.2, 0.2)
	else:
		marker.color = Color(0.1, 0.8, 0.3)
		
	honor_label.text = "Honor: %+.1f" % score

func _on_chapter_changed(chapter_id: int, title: String, age: int) -> void:
	chapter_label.text = "Ch %d: %s | Age %d" % [chapter_id, title, age]
	_update_checklist()

func _on_task_completed(task_id: String, chose_good: bool) -> void:
	_update_checklist()

func _update_checklist() -> void:
	if not items_container:
		return
	
	for child in items_container.get_children():
		child.queue_free()
		
	if not ChapterManager:
		return
		
	var chapter = ChapterManager.get_current_chapter()
	if chapter.is_empty():
		return
		
	var tasks = []
	if chapter.has("main_missions"):
		tasks.append_array(chapter["main_missions"])
	if chapter.has("daily_activities"):
		tasks.append_array(chapter["daily_activities"])
		
	for task in tasks:
		var lbl = Label.new()
		var completed = task.get("completed", false)
		var checkmark = "[x]" if completed else "[ ]"
		var short_title = task.get("title", "Task")
		if short_title.length() > 24:
			short_title = short_title.substr(0, 22) + "..."
		lbl.text = "%s %s" % [checkmark, short_title]
		lbl.add_theme_font_size_override("font_size", 13)
		if completed:
			lbl.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6, 1))
		else:
			lbl.add_theme_color_override("font_color", Color(1, 1, 1, 1))
		items_container.add_child(lbl)
