extends Control
## Dialogue and choices. ask() returns the index of the chosen option.
## Conversations appear in the subtitle area over the live world. menu() uses a panel and pauses.

signal chosen(index: int)

const Style := preload("res://scripts/ui/style.gd")

var box: Container
var count := 0
var texts: Array[String] = []
var body := ""

const HOLD := -1  # The player stands still until there is an answer.
const STAY := -2  # The same, also when there is only one answer.
const LAST := 99
const FAR := 5.0  # Metres. Whoever walks further has left the talk.

var goes := HOLD  # The answer that is given by leaving. HOLD while the player is held.
var walked := false
var limit := 0.0
var left := 0.0
var from := Vector3.INF
var timer: ColorRect
var line: VBoxContainer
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
	talk.add_theme_constant_override("separation", 7)
	talk.alignment = BoxContainer.ALIGNMENT_END
	add_child(talk)
	talk.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	talk.grow_vertical = Control.GROW_DIRECTION_BEGIN
	talk.offset_left = -380
	talk.offset_right = 380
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

## With `leave` the player may walk or drive on while the question stands: going away, Esc or the end of `seconds` gives
## that answer (LAST is the last one). Without it the player stands still and has to answer. The world never waits.
func ask(heading: String, text: String, options: Array, leave := HOLD, seconds := 0.0) -> int:
	var player := get_tree().get_first_node_in_group("player")
	var open: bool = GameState.explore and player != null
	if options.size() == 1 and leave == HOLD and open:
		leave = 0
	goes = mini(leave, options.size() - 1) if open and leave != STAY else HOLD
	var free := goes >= 0
	line = VBoxContainer.new()
	line.add_theme_constant_override("separation", 1)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in talk.get_children():
		talk.remove_child(c)
		c.queue_free()
	var name_tag := Style.label(heading, 13, Style.BRASS)
	var said := Style.label(text, 17, Style.CREAM, true)
	for l: Label in [name_tag, said]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		Style.outline(l)
		line.add_child(l)
	talk.add_child(line)
	timer = ColorRect.new()
	timer.color = Style.BRASS
	timer.custom_minimum_size = Vector2(0, 2)
	timer.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	talk.add_child(timer)
	var row := HFlowContainer.new()
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("h_separation", 6)
	row.add_theme_constant_override("v_separation", 5)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	talk.add_child(row)
	_fill(row, options, true, free)
	body = text
	card.hide()
	shade.visible = not free  # The map and the road stay clear while you move.
	talk.show()
	var on_foot: bool = open and player.get_parent().get("rides") != null and player.get_parent().rides.mode == "" and not player.down
	limit = seconds
	if free and limit <= 0.0:
		limit = clampf(4.0 + text.length() / 16.0, 6.0, 12.0) if options.size() == 1 else (0.0 if on_foot else 14.0)
	left = limit
	from = player.global_position if free and on_foot else Vector3.INF
	var was_frozen: bool = player != null and player.frozen
	var clock_ran: bool = PrayerClock.running
	if free:
		if on_foot and was_frozen:
			player.set_frozen(false)
	else:
		PrayerClock.running = false
		if player and not was_frozen:
			player.set_frozen(true)
	get_tree().call_group("speech", "line", heading, text)
	var index := await _wait(free)
	goes = HOLD
	get_tree().call_group("speech", "hush")
	if free:
		if on_foot and was_frozen and not walked and is_instance_valid(player):
			player.set_frozen(true)
	else:
		PrayerClock.running = clock_ran
		if is_instance_valid(player) and not was_frozen:
			player.set_frozen(false)
	return index

func _process(delta: float) -> void:
	timer_width(delta)
	if goes < 0 or count == 0 or not visible or get_tree().paused:
		return
	left -= delta
	var player := get_tree().get_first_node_in_group("player")
	if (limit > 0.0 and left <= 0.0) or (from != Vector3.INF and player and from.distance_to(player.global_position) > FAR):
		walked = true
		choose(goes)

func timer_width(_delta: float) -> void:
	if is_instance_valid(timer) and talk.visible:
		timer.custom_minimum_size.x = 180.0 * clampf(left / limit, 0.0, 1.0) if limit > 0.0 and count > 1 else 0.0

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

func _fill(into: Container, options: Array, pills := false, free := false) -> void:
	for c in into.get_children():
		into.remove_child(c)
		c.queue_free()
	box = into
	count = options.size()
	texts.clear()
	for i in count:
		texts.append(str(options[i]))
		var b := Button.new()
		var key := "E" if count == 1 else str(i + 1)
		if pills:
			into.add_child(b)
			_pill(b, key, texts[i])
		else:
			b.text = key + "    " + texts[i]
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			Style.choice(b)
			into.add_child(b)
		b.pressed.connect(choose.bind(i))
		if free:
			b.focus_mode = Control.FOCUS_NONE
			b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		else:
			b.mouse_entered.connect(b.grab_focus)

## A small answer: the key in a light cap, and a few words.
func _pill(b: Button, key: String, text: String) -> void:
	Style.pill(b)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(Style.cap(key))
	row.add_child(Style.label(text, 14))
	b.add_child(row)
	b.custom_minimum_size = row.get_combined_minimum_size() + Vector2(18, 8)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 6

func _wait(free := false) -> int:
	walked = false
	show()
	_tick("open")
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.15)
	if not free:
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
	if goes >= 0 and count > 0 and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		walked = true
		choose(goes)
		return
	if n >= 0 and n < count:
		get_viewport().set_input_as_handled()
		choose(n)
		return
	if goes >= 0:
		if count == 1 and event.is_action_pressed("interact"):
			get_viewport().set_input_as_handled()
			choose(0)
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
