extends Control
## Dialogue and choices. ask() returns the index of the chosen option.
## Conversations appear in the subtitle area over the live world. menu() uses a panel and pauses.

signal chosen(index: int)

const Style := preload("res://scripts/ui/style.gd")

var box: VBoxContainer
var count := 0
var texts: Array[String] = []
var body := ""

var shade: TextureRect
var talk: VBoxContainer
var card: PanelContainer
var card_box: VBoxContainer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = Style.theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade = Style.shade()
	add_child(shade)
	talk = VBoxContainer.new()
	talk.add_theme_constant_override("separation", 3)
	talk.alignment = BoxContainer.ALIGNMENT_END
	add_child(talk)
	talk.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	talk.grow_vertical = Control.GROW_DIRECTION_BEGIN
	talk.offset_left = -290
	talk.offset_right = 290
	talk.offset_top = -30
	talk.offset_bottom = -30
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(centre)
	card = PanelContainer.new()
	card.custom_minimum_size = Vector2(480, 0)
	card.add_theme_stylebox_override("panel", Style.panel(0.8, 24))
	centre.add_child(card)
	card_box = VBoxContainer.new()
	card_box.add_theme_constant_override("separation", 8)
	card.add_child(card_box)
	hide()

func ask(heading: String, text: String, options: Array) -> int:
	_fill(talk, options)
	var name_tag := Style.label(heading, 13, Style.BRASS)
	var line := Style.label(text, 16, Style.CREAM, true)
	for l: Label in [name_tag, line]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		Style.outline(l)
	var gap := Control.new()
	gap.custom_minimum_size.y = 5
	for n: Control in [gap, line, name_tag]:
		talk.add_child(n)
		talk.move_child(n, 0)
	body = text
	card.hide()
	shade.show()
	talk.show()
	# The world keeps moving. Only the player and the clock wait.
	var player := get_tree().get_first_node_in_group("player")
	var was_frozen: bool = player != null and player.frozen
	var clock_ran: bool = PrayerClock.running
	PrayerClock.running = false
	if player and not was_frozen:
		player.set_frozen(true)
	get_tree().call_group("speech", "line", heading, text)
	var index := await _wait()
	get_tree().call_group("speech", "hush")
	PrayerClock.running = clock_ran
	if is_instance_valid(player) and not was_frozen:
		player.set_frozen(false)
	return index

## A panel in the middle of the screen, for the pause menu and the life review.
func menu(heading: String, text: String, options: Array, extra: Control = null) -> int:
	_fill(card_box, options)
	var at := 0
	for n: Control in [Style.title(heading, 23), Style.label(text, 14, Style.SOFT, true), extra]:
		if n:
			card_box.add_child(n)
			card_box.move_child(n, at)
			at += 1
	body = text
	talk.hide()
	shade.hide()
	card.show()
	card.reset_size()
	get_tree().paused = true
	var index := await _wait()
	get_tree().paused = false
	return index

func _fill(into: VBoxContainer, options: Array) -> void:
	for c in into.get_children():
		into.remove_child(c)
		c.queue_free()
	box = into
	count = options.size()
	texts.clear()
	for i in count:
		texts.append(str(options[i]))
		var b := Button.new()
		b.text = ("E    " if count == 1 else "%d    " % (i + 1)) + texts[i]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		Style.choice(b)
		b.pressed.connect(choose.bind(i))
		b.mouse_entered.connect(b.grab_focus)
		into.add_child(b)

func _wait() -> int:
	show()
	_tick("open")
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.15)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# A real choice starts with nothing selected, so a second press of E cannot pick by accident.
	if count == 1:
		_buttons()[0].grab_focus()
	var index: int = await chosen
	hide()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	return index

func _buttons() -> Array:
	return box.get_children().filter(func(c: Node) -> bool: return c is Button)

func _tick(id: String) -> void:
	get_tree().call_group("sound", "play", id)

func choose(i: int) -> void:
	if visible and i < count:
		_tick("click")
		chosen.emit.call_deferred(i)
		count = 0

func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	var n: int = event.keycode - KEY_1
	if n >= 0 and n < count:
		get_viewport().set_input_as_handled()
		choose(n)
		return
	var picked := get_viewport().gui_get_focus_owner() as Button
	if picked and picked.get_parent() != box:
		picked = null
	if count > 0 and event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		if picked:
			picked.pressed.emit()
	elif count > 0 and picked == null and (event.is_action_pressed("ui_down") or event.is_action_pressed("ui_up")):
		get_viewport().set_input_as_handled()
		_buttons()[0 if event.is_action_pressed("ui_down") else -1].grab_focus()
