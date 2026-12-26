extends Control
## Modal choice card. Await ask(); it returns the index of the chosen option.

signal chosen(index: int)

const Style := preload("res://scripts/ui/style.gd")

var card: PanelContainer
var box: VBoxContainer
var count := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = Style.theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.08, 0.03, 0.05, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	card = PanelContainer.new()
	card.custom_minimum_size = Vector2(620, 0)
	card.add_theme_stylebox_override("panel", Style.panel(0.96, 28))
	centre.add_child(card)
	box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	card.add_child(box)
	hide()

func ask(heading: String, text: String, options: Array, extra: Control = null) -> int:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
	box.add_child(Style.title(heading, 28))
	if text != "":
		box.add_child(Style.label(text, 18, Style.SOFT, true))
	if extra:
		box.add_child(extra)
	var gap := Control.new()
	gap.custom_minimum_size.y = 4
	box.add_child(gap)
	count = options.size()
	for i in count:
		var b := Button.new()
		b.text = str(options[i]) if count == 1 else "%d.  %s" % [i + 1, options[i]]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.pressed.connect(choose.bind(i))
		box.add_child(b)
	card.reset_size()
	show()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	(box.get_child(-1 if count == 1 else -count) as Button).grab_focus()
	var index: int = await chosen
	hide()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	return index

func choose(i: int) -> void:
	if visible and i < count:
		chosen.emit.call_deferred(i)
		count = 0

func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo:
		var n: int = event.keycode - KEY_1
		if n >= 0 and n < count:
			get_viewport().set_input_as_handled()
			choose(n)
