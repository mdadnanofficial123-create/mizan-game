extends Control
## A list on the left of the screen, used by the bag, shops, phone, kitchen, bank and garage.
## open() waits for a choice and returns its index, or -1 when it is closed with Esc.

signal picked(index: int)

const Style := preload("res://scripts/ui/style.gd")
const Snapshots := preload("res://scripts/ui/snapshots.gd")

var skin := ""  # "phone", "bag" or "book", "fridge", "stove" or "wardrobe" while one of them is open. Then that screen shows the list.
var pictures: Node  # pictures.of(item) is a picture of any item.
var skins := {}
var card: PanelContainer
var box: VBoxContainer
var rows: VBoxContainer
var scroll: ScrollContainer
var head: Label
var info: Label
var foot: Label
var texts: Array[String] = []
var offs: Array[bool] = []

func _ready() -> void:
	theme = Style.theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card = PanelContainer.new()
	card.add_theme_stylebox_override("panel", Style.panel(0.84, 18))
	add_child(card)
	card.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	card.offset_left = 28
	card.offset_right = 448
	card.offset_top = 70
	card.offset_bottom = -70
	box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	card.add_child(box)
	head = Style.title("", 22)
	info = Style.label("", 13, Style.SOFT, true)
	box.add_child(head)
	box.add_child(info)
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	box.add_child(scroll)
	rows = VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 2)
	scroll.add_child(rows)
	foot = Style.label("Arrows and Enter or the mouse. Esc closes.", 11, Style.SOFT)
	box.add_child(foot)
	pictures = Snapshots.new()
	add_child(pictures)
	for id: String in ["phone", "bag", "book", "fridge", "stove", "wardrobe"]:
		skins[id] = load("res://scripts/ui/%s_screen.gd" % id).new()
		add_child(skins[id])
	hide()

## Where the list stands on the screen.
func frame() -> Rect2:
	return skins[skin].frame() if skins.has(skin) else card.get_global_rect()

## Each row is {text, note, right, off}. `off` gives the reason it cannot be chosen now.
func open(heading: String, about: String, list: Array, layout := "") -> int:
	head.text = heading
	info.text = about
	info.visible = about != ""
	for c in rows.get_children():
		rows.remove_child(c)
		c.queue_free()
	texts.clear()
	offs.clear()
	var first: Control = null
	var other: Control = skins.get(skin)
	card.visible = other == null
	for i in list.size():
		var r: Dictionary = list[i]
		var b: Control = null
		if other == null:
			b = _row(r, i)
			rows.add_child(b)
		texts.append(str(r["text"]))
		offs.append(str(r.get("off", "")) != "")
		if first == null and not offs[i]:
			first = b
	for id: String in skins:
		if skins[id] != other:
			skins[id].hide()
	if other:
		first = other.fill(self, heading, about, list, layout)
		other.show()
	var player := get_tree().get_first_node_in_group("player")
	var was_frozen: bool = player != null and player.frozen
	var ran: bool = PrayerClock.running
	PrayerClock.running = false
	if player and not was_frozen:
		player.set_frozen(true)
	show()
	_tick("open")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if first:
		first.grab_focus()
	var i: int = await picked
	hide()
	_let_go.call_deferred()  # When the next page opens at once, the mouse stays where it is.
	PrayerClock.running = ran
	if is_instance_valid(player) and not was_frozen:
		player.set_frozen(false)
	return i

func _let_go() -> void:
	if not visible:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _row(r: Dictionary, i: int) -> Button:
	var b := Button.new()
	Style.choice(b)
	b.disabled = str(r.get("off", "")) != ""
	b.custom_minimum_size.y = 46 if r.has("note") or b.disabled else 30
	b.pressed.connect(choose.bind(i))
	b.mouse_entered.connect(func() -> void:
		if not b.disabled:
			b.grab_focus())
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(line)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	line.offset_left = 14
	line.offset_right = -12
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", -2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(v)
	v.add_child(Style.label(r["text"], 15, Color(Style.CREAM, 0.5) if b.disabled else Style.CREAM))
	var note := str(r.get("off", "")) if b.disabled else str(r.get("note", ""))
	if note != "":
		var l := Style.label(note, 11, Style.SOFT, true)
		l.custom_minimum_size.x = 240
		v.add_child(l)
		b.custom_minimum_size.y = 46 if note.length() < 62 else 60
	if r.has("right"):
		line.add_child(Style.label(str(r["right"]), 14, Style.BRASS))
	return b

func _tick(id: String) -> void:
	get_tree().call_group("sound", "play", id)

func choose(i: int) -> void:
	if visible and (i < 0 or (i < offs.size() and not offs[i])):
		_tick("click" if i >= 0 else "close")
		picked.emit.call_deferred(i)

func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("ui_cancel") or (not event.is_echo() and ["bag", "phone", "notes"].any(func(a: String) -> bool: return event.is_action_pressed(a)))):
		get_viewport().set_input_as_handled()
		choose(-1)
