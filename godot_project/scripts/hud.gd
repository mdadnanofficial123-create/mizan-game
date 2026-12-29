extends Control
## In-game HUD. Goals sit top right, who you are top left, the map and time bottom left,
## and everything spoken or shown as text shares the subtitle area at the bottom.

const GuidePanel := preload("res://scripts/ui/guide_panel.gd")
const Vitals := preload("res://scripts/ui/vitals.gd")
const Style := preload("res://scripts/ui/style.gd")
const Minimap := preload("res://scripts/ui/minimap.gd")
const Options := preload("res://scripts/options.gd")
const CityMap := preload("res://scripts/ui/city_map.gd")
const PrayerDots := preload("res://scripts/ui/prayer_dots.gd")
const SHORT_LIST := 3

const Controls := preload("res://scripts/controls.gd")

var who: Label
var deen_text: Label
var deen_low: ProgressBar
var deen_high: ProgressBar
var barakah: ProgressBar
var purse: Label
var clock: Label
var soon: Label
var half_day: Label
var date: Label
var dots: Control
var map: Control
var city: Control
var tasks: VBoxContainer
var bottom: VBoxContainer
var prompt_box: HBoxContainer
var prompt_label: Label
var key_cap: Label
var toast_box: Label
var banner: VBoxContainer
var banner_ar: Label
var banner_tr: Label
var banner_en: Label
var heard: HBoxContainer  # What people say to each other: who, and the words.
var heard_name: Label
var heard_text: Label
var shade: TextureRect
var fade: ColorRect
var mind := 0.0  # The sign that says why the car brakes by itself.
var mind_text := ""
var card_title: Label
var card_text: Label
var toast_tween: Tween
var adhan_run := 0
var signs: HBoxContainer
var signs_shown := ""
var missions: Node
var show_all := false
var notes := 0
var meter_box: VBoxContainer
var vitals: Control
var guide_panel: Control
var stats: VBoxContainer
var corner: VBoxContainer  # Hour, prayers, small map and body.
var calm_edge: TextureRect
var meter_text: Label
var meter_big: Label
var meter_ring: Control
var ring_speed := 0.0
var rows := {}
var show_for := {"coins": 8.0, "deen": 8.0, "barakah": 8.0}
var gain: Label
var coins_shown := 0.0
var tasks_for := 8.0
var tasks_were := ""
var all_for := 0.0
var place_box: VBoxContainer
var place_small: Label
var place_big: Label
var place_tween: Tween
var stats_were := {}
var meter_bar: ProgressBar

func _ready() -> void:
	add_to_group("hud")
	theme = Style.theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade = Style.shade()
	add_child(shade)
	add_child(Style.corner(false))
	add_child(Style.corner(true))
	calm_edge = Style.edges()
	calm_edge.modulate.a = 0.0
	add_child(calm_edge)
	_build_stats()
	_build_map()
	tasks = _column(Control.PRESET_TOP_RIGHT, Vector2(-20, 18), 255)
	tasks.add_theme_constant_override("separation", 6)
	_build_bottom()
	_build_place()
	city = CityMap.new()
	add_child(city)
	_build_fade()
	HonorManager.honor_changed.connect(func(_s: float) -> void: refresh())
	GameState.stats_changed.connect(refresh)
	GameState.deed_recorded.connect(_on_deed)
	refresh()

func _column(preset: int, offset: Vector2, width: float) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.custom_minimum_size.x = width
	v.add_theme_constant_override("separation", 2)
	add_child(v)
	v.set_anchors_and_offsets_preset(preset as Control.LayoutPreset)
	if preset == Control.PRESET_TOP_RIGHT:
		v.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	if preset == Control.PRESET_BOTTOM_LEFT:
		v.grow_vertical = Control.GROW_DIRECTION_BEGIN
	v.position += offset
	return v

func _text(text: String, size: int, color := Style.CREAM, wrap := false) -> Label:
	var l := Style.label(text, size, color, wrap)
	Style.outline(l)
	return l

## Name, coins, Deen and Barakah. The coins always stand there. The others come when they change, and with Tab.
func _build_stats() -> void:
	stats = _column(Control.PRESET_TOP_LEFT, Vector2(24, 18), 190)
	stats.add_theme_constant_override("separation", 6)
	who = _text("", 14, Style.SOFT)
	stats.add_child(who)
	var money := HBoxContainer.new()
	money.add_theme_constant_override("separation", 8)
	var coin := Control.new()
	coin.custom_minimum_size = Vector2(19, 19)
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coin.draw.connect(_draw_coin.bind(coin))
	money.add_child(coin)
	purse = _text("", 19)
	purse.add_theme_font_override("font", Style.plain(600))
	money.add_child(purse)
	gain = _text("", 13)
	gain.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	money.add_child(gain)
	stats.add_child(money)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 1)
	deen_text = _text("", 13)
	deen_text.custom_minimum_size.x = 68
	row.add_child(deen_text)
	deen_low = Style.bar(Style.ROSE)
	deen_low.fill_mode = ProgressBar.FILL_END_TO_BEGIN
	deen_high = Style.bar(Style.TILE)
	for b: ProgressBar in [deen_low, deen_high]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(b)
	stats.add_child(row)
	var second := HBoxContainer.new()
	second.add_theme_constant_override("separation", 1)
	var name_tag := _text("Barakah", 13)
	name_tag.custom_minimum_size.x = 68
	second.add_child(name_tag)
	barakah = Style.bar(Style.BRASS)
	barakah.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	barakah.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	second.add_child(barakah)
	stats.add_child(second)
	signs = HBoxContainer.new()
	signs.add_theme_constant_override("separation", 5)
	stats.add_child(signs)
	rows = {"coins": money, "deen": row, "barakah": second}

## A gold coin with an eight-pointed star.
func _draw_coin(on: Control) -> void:
	on.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * 19.0 / 26.0)
	var c := Vector2(13, 13)
	on.draw_circle(c + Vector2(0, 1.5), 12.0, Color(0, 0, 0, 0.35), true, -1.0, true)
	on.draw_circle(c, 11.5, Color("b97f22"), true, -1.0, true)
	on.draw_circle(c, 10.0, Color("f3c65a"), true, -1.0, true)
	on.draw_arc(c, 8.2, 0, TAU, 32, Color("c98f2c"), 1.0, true)
	for turn: float in [0.0, PI / 4.0]:
		var four := PackedVector2Array()
		for i in 4:
			four.append(c + Vector2.from_angle(turn + i * PI / 2.0) * 6.0)
		on.draw_colored_polygon(four, Color("a86f1a"))
	on.draw_circle(c, 2.2, Color("f3c65a"), true, -1.0, true)

static func grouped(n: int) -> String:
	var t := str(absi(n))
	var i := t.length() - 3
	while i > 0:
		t = t.insert(i, ",")
		i -= 3
	return ("-" if n < 0 else "") + t


func _build_map() -> void:
	corner = _column(Control.PRESET_BOTTOM_LEFT, Vector2(16, -14), 0)
	corner.add_theme_constant_override("separation", 4)
	guide_panel = GuidePanel.new()
	corner.add_child(guide_panel)
	# The time stands large, the date and the next prayer beside it, and the five prayers in a line below. No box behind them.
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clock = _text("", 22)
	clock.add_theme_font_override("font", Style.plain(600))
	row.add_child(clock)
	half_day = _text("", 12, Style.SOFT)
	half_day.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(half_day)
	var beside := VBoxContainer.new()
	beside.add_theme_constant_override("separation", -1)
	beside.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	beside.mouse_filter = Control.MOUSE_FILTER_IGNORE
	date = _text("", 12, Style.SOFT)
	soon = _text("", 13, Style.BRASS)
	beside.add_child(date)
	beside.add_child(soon)
	row.add_child(beside)
	corner.add_child(row)
	dots = PrayerDots.new()
	corner.add_child(dots)
	map = Minimap.new()
	corner.add_child(map)
	vitals = Vitals.new()
	corner.add_child(vitals)

## What lies in the world but is drawn on the screen goes here, under everything else.
func add_marks(c: Control) -> void:
	add_child(c)
	move_child(c, 0)

## The parts of the screen that hold something now. Marks in the world give way to them.
func taken() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for c: Control in [stats, corner, tasks, bottom, meter_box]:
		if c.is_visible_in_tree() and c.modulate.a > 0.1:
			out.append(c.get_global_rect())
	return out

func _build_bottom() -> void:
	bottom = VBoxContainer.new()
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.alignment = BoxContainer.ALIGNMENT_END
	bottom.add_theme_constant_override("separation", 8)
	add_child(bottom)
	bottom.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom.offset_left = -290
	bottom.offset_right = 290
	bottom.offset_top = -38
	bottom.offset_bottom = -38
	# Speed and what goes with it, in the corner at the right. It stays while somebody talks.
	meter_box = VBoxContainer.new()
	meter_box.add_theme_constant_override("separation", 1)
	meter_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meter_big = _text("", 34)
	meter_big.add_theme_font_override("font", Style.plain(600))
	meter_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	meter_box.add_child(meter_big)
	meter_text = _text("", 12, Style.SOFT)
	meter_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	meter_bar = Style.bar(Style.CREAM)
	meter_bar.max_value = 1.0
	meter_bar.step = 0.001
	meter_box.add_child(meter_text)
	meter_box.add_child(meter_bar)
	meter_box.hide()
	meter_box.draw.connect(func() -> void:
		if not meter_ring.visible:
			Style.pane(meter_box, Rect2(Vector2(-12, -8), meter_box.size + Vector2(24, 18)), 0.56, 12))
	add_child(meter_box)
	meter_ring = Control.new()  # Drawn behind the number: speed on the outside, fuel on the inside.
	meter_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meter_ring.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	meter_ring.draw.connect(_draw_ring)
	meter_ring.hide()
	add_child(meter_ring)
	move_child(meter_ring, meter_box.get_index())
	meter_box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	meter_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	meter_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	meter_box.offset_left = -190
	meter_box.offset_right = -26
	meter_box.offset_top = -40
	meter_box.offset_bottom = -40
	prompt_box = HBoxContainer.new()
	prompt_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	prompt_box.add_theme_constant_override("separation", 8)
	prompt_box.hide()
	var key := PanelContainer.new()
	var cap := Style.panel(0.9, 0, Style.CREAM)
	cap.set_corner_radius_all(4)
	cap.content_margin_left = 7
	cap.content_margin_right = 7
	key.add_theme_stylebox_override("panel", cap)
	key_cap = Style.label("E", 13, Style.INK)
	key.add_child(key_cap)
	prompt_box.add_child(key)
	prompt_label = _text("", 14)
	prompt_box.add_child(prompt_label)
	bottom.add_child(prompt_box)
	banner = VBoxContainer.new()
	banner.add_theme_constant_override("separation", 0)
	banner.hide()
	banner_ar = _text("", 20, Style.BRASS)
	banner_tr = _text("", 14, Style.CREAM, true)
	banner_en = _text("", 13, Style.SOFT, true)
	for l: Label in [banner_ar, banner_tr, banner_en]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		banner.add_child(l)
	bottom.add_child(banner)
	heard = HBoxContainer.new()
	heard.alignment = BoxContainer.ALIGNMENT_CENTER
	heard.add_theme_constant_override("separation", 5)
	heard.hide()
	heard_name = _text("", 12, Style.BRASS)
	heard_text = _text("", 12, Style.CREAM)
	for l: Label in [heard_name, heard_text]:
		heard.add_child(l)
	bottom.add_child(heard)
	toast_box = _text("", 13, Style.CREAM, true)
	toast_box.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	toast_box.hide()
	bottom.add_child(toast_box)
	# Words over the picture stand free, without a box. A firmer edge keeps them readable.
	for l: Label in [prompt_label, banner_ar, banner_tr, banner_en, toast_box, heard_name, heard_text]:
		l.add_theme_constant_override("outline_size", 5)
		l.add_theme_color_override("font_outline_color", Color(Style.INK, 0.8))

## Names of places and vehicles: bottom right, above the speed if there is one, for a few seconds.
func _build_place() -> void:
	place_box = VBoxContainer.new()
	place_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place_box.add_theme_constant_override("separation", -2)
	add_child(place_box)
	place_box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	place_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	place_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	place_box.offset_left = -430
	place_box.offset_right = -30
	place_small = _right(_text("", 11, Style.BRASS))
	place_big = _right(_text("", 16, Style.CREAM, true))
	place_big.add_theme_font_override("font", Style.plain(600))
	place_box.add_child(place_small)
	place_box.add_child(place_big)
	place_box.modulate.a = 0.0

func show_place(big: String, small := "", seconds := 4.0) -> void:
	place_big.text = big
	place_small.text = small
	if place_tween:
		place_tween.kill()
	place_tween = create_tween()
	place_tween.tween_property(place_box, "modulate:a", 1.0, 0.3)
	place_tween.tween_interval(seconds)
	place_tween.tween_property(place_box, "modulate:a", 0.0, 0.8)

func _build_fade() -> void:
	fade = ColorRect.new()
	fade.color = Style.INK
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fade)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	fade.add_child(v)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card_title = Style.title("", 36)
	card_text = Style.label("", 16, Style.SOFT, true)
	for l: Label in [card_title, card_text]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)

## Gives the minimap what it draws. `goals` returns the place ids to mark.
func setup_map(world: Node3D, player: CharacterBody3D, people: Dictionary, goals: Callable) -> void:
	map.world = world
	map.player = player
	map.people = people
	map.goals = goals
	city.world = world
	vitals.game = player.get_parent()
	city.player = player
	city.goals = goals
	city.people = people

func show_guide(g: Node) -> void:
	map.guide = g
	city.guide = g
	guide_panel.guide = g

## For a scene: nothing on the screen but what is said, and the darkness. Works whatever else shows or hides those parts meanwhile.
func bare(on: bool) -> void:
	for c: Node in get_children():
		if c is Control and c != fade and c != banner.get_parent():
			(c as Control).visibility_layer = 0 if on else 1

var stands := Callable()  # Whether the city round the player is there.

func fade_to(alpha: float, seconds := 0.45) -> void:
	# After a jump to another place the picture opens only when the houses stand, and after 6 s in any case.
	if alpha == 0.0 and fade.modulate.a > 0.95 and stands.is_valid():
		await get_tree().process_frame
		await get_tree().process_frame
		var late := Time.get_ticks_msec() + 6000
		while is_inside_tree() and not stands.call() and Time.get_ticks_msec() < late:
			await get_tree().process_frame
	var t := create_tween()
	t.tween_property(fade, "modulate:a", alpha, seconds)
	await t.finished

func title_card(heading: String, text: String, seconds := 2.4) -> void:
	card_title.text = heading
	card_text.text = text
	await fade_to(1.0)
	await get_tree().create_timer(seconds).timeout
	await fade_to(0.0, 0.9)
	card_title.text = ""
	card_text.text = ""

func refresh() -> void:
	who.text = str(GameState.profile["name"]) if GameState.explore else "%s, %d" % [GameState.profile["name"], GameState.age()]
	var d := HonorManager.honor_score
	deen_text.text = "Deen %+d" % int(d)
	deen_low.value = maxf(-d, 0.0)
	deen_high.value = maxf(d, 0.0)
	barakah.value = GameState.barakah
	var now := {"coins": GameState.coins, "deen": int(d), "barakah": int(GameState.barakah)}
	for id: String in now:
		if stats_were.has(id) and stats_were[id] != now[id]:
			show_for[id] = 6.0
			if id == "coins":
				var more: int = now[id] - stats_were[id]
				gain.text = "%s%s" % ["+" if more > 0 else "-", grouped(absi(more))]
				gain.add_theme_color_override("font_color", Color("7fd6a0") if more > 0 else Style.ROSE)
		elif id == "coins" and not stats_were.has(id):
			coins_shown = now[id]
	stats_were = now
	refresh_tasks()

func refresh_tasks() -> void:
	if tasks == null:
		return
	for c in tasks.get_children():
		tasks.remove_child(c)
		c.queue_free()
	var due := PrayerClock.due()
	var list := []
	if not due.is_empty():
		list.append(["Pray " + str(due["name"]), "At the masjid, or on the mat at home" if GameState.wudu else "Make wudu at the taps by the masjid first", true])
	for t: Dictionary in ChapterManager.open_missions():
		if not t["completed"]:
			list.append([t["title"], missions.call("hint", t) if missions else str(t.get("hint", "")), false])
	if missions and missions.game.errands and not missions.game.errands.active.is_empty():
		list.append([missions.game.errands.active["title"], missions.game.errands.active["hint"], false])
	if GameState.explore and missions:
		list.append_array(missions.game.city.goals_list())
	if list.is_empty() and GameState.explore:
		pass  # Nothing to do now, so nothing on the screen. All keys stand on the page Keys of the settings.
	elif list.is_empty():
		list.append(["All done for today", "Rest on the bench, pray, then sleep", false])
	# Only what is new brings the list back. A number that counts, like the metres to go, does not.
	var digits := RegEx.create_from_string("[0-9]+")
	var are := digits.sub(str(list), "", true)
	if are != tasks_were:
		tasks_were = are
		tasks_for = 8.0
	for i in list.size():
		if i < SHORT_LIST or show_all:
			_task(list[i][0], list[i][1], list[i][2])
	if list.size() > SHORT_LIST and not show_all:
		tasks.add_child(_right(_text("%d more    %s" % [list.size() - SHORT_LIST, Controls.named("goals")], 11, Style.SOFT)))

func _task(heading: String, hint: String, urgent: bool) -> void:
	var in_it := VBoxContainer.new()
	in_it.add_theme_constant_override("separation", 1)
	in_it.add_child(_text(heading, 14, Style.BRASS if urgent else Style.CREAM, true))
	if hint != "":
		in_it.add_child(_text(hint, 12, Style.SOFT, true))
	var box := PanelContainer.new()
	var back := Style.panel(0.56, 8, Color("0d1216"))
	back.content_margin_left = 14
	back.content_margin_right = 12
	box.add_theme_stylebox_override("panel", back)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.draw.connect(func() -> void: Style.pane(box, Rect2(5, 9, 3, box.size.y - 18), 1.0, 1, Style.BRASS if urgent else Style.TILE))
	box.add_child(in_it)
	tasks.add_child(box)

func _right(l: Label) -> Label:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return l

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("goals"):
		show_all = not show_all
		all_for = 9.0
		tasks_for = 0.0
		refresh_tasks()
	elif event.is_action_pressed("map") and city.world:
		city.visible = not city.visible

var slow := 0.0

func _process(_delta: float) -> void:
	var up := PrayerClock.upcoming()
	var told := PrayerClock.clock_text()
	clock.text = told.get_slice(" ", 0)
	half_day.text = told.get_slice(" ", 1)
	soon.text = "" if up.is_empty() else "%s  %s" % [up["name"], PrayerClock.clock_text(up["start"])]
	soon.visible = soon.text != ""
	slow -= _delta
	if slow <= 0.0:
		slow = 0.3
		_show_date()
		dots.queue_redraw()
		_show_signs()
	# Dialogue uses the same area, so these lines step aside for it.
	var popup := get_node_or_null("../EncounterPopup") as Control
	var talking := popup != null and popup.visible
	bottom.visible = not talking
	# A list covers the left side, so the map and the numbers make room.
	var listing: bool = missions != null and is_instance_valid(missions.game) and missions.game.sheet != null and missions.game.sheet.visible
	stats.visible = not listing
	if show_all:
		all_for -= _delta
		if all_for <= 0.0:
			show_all = false
			refresh_tasks()
	var calm := 1.0 - calm_edge.modulate.a
	var always: bool = show_all or not GameState.explore
	who.visible = always
	for id: String in rows:
		show_for[id] -= _delta
		var row: Control = rows[id]
		row.modulate.a = move_toward(row.modulate.a, 1.0 if always or id == "coins" or show_for[id] > 0.0 else 0.0, _delta * 2.5)
		row.visible = row.modulate.a > 0.01
	coins_shown = move_toward(coins_shown, GameState.coins, _delta * maxf(30.0, absf(coins_shown - GameState.coins) * 5.0))
	purse.text = grouped(roundi(coins_shown))
	gain.visible = show_for["coins"] > 1.5 and gain.text != ""
	if show_for["coins"] <= 0.0:
		gain.text = ""
	stats.modulate.a = calm
	tasks_for -= _delta
	tasks.modulate.a = move_toward(tasks.modulate.a, 1.0 if show_all or tasks_for > 0.0 else 0.0, _delta * 2.5)
	place_box.offset_bottom = -196.0 if meter_box.visible else -30.0
	place_box.offset_top = place_box.offset_bottom
	corner.visible = not listing
	tasks.visible = not listing or missions.game.sheet.skin != "book"
	bottom.offset_left = -170 if listing else -290
	bottom.offset_right = 410 if listing else 290
	shade.visible = not talking and (banner.visible or toast_box.visible or prompt_box.visible)

func _show_date() -> void:
	var g: Node = missions.game if missions != null and is_instance_valid(missions.game) else null
	date.text = "" if g == null else (g.city.date_text() if GameState.explore and g.city else "Age %d" % GameState.age())
	date.visible = date.text != ""

## Short words for what the body says, like a heavy bag. Nothing is shown while all is well.
func _show_signs() -> void:
	if missions == null or missions.game.city == null or not missions.game.city.on:
		return
	var now: Array = missions.game.city.needs.signs()
	if str(now) == signs_shown:
		return
	signs_shown = str(now)
	for c in signs.get_children():
		c.queue_free()
	for s: Array in now:
		var chip := PanelContainer.new()
		var back := Style.panel(0.62, 0, Color("0d1216"))
		back.set_corner_radius_all(7)
		back.content_margin_left = 7
		back.content_margin_right = 7
		chip.add_theme_stylebox_override("panel", back)
		chip.add_child(Style.label(s[0], 11, Style.ROSE if s[1] else Style.BRASS))
		signs.add_child(chip)

## After the player has chosen other keys.
func name_keys() -> void:
	key_cap.text = Controls.named("interact")

func show_prompt(text: String) -> void:
	prompt_label.text = text
	prompt_box.visible = text != ""

## Speed in large figures with the rest below it, or any other measure, over a thin bar from 0 to 1. An empty text takes it away.
func meter(text: String, value: float) -> void:
	meter_box.visible = text != ""
	meter_ring.visible = false
	var at := text.find(" km/h")
	if not text.left(maxi(at, 0)).strip_edges().is_valid_int():
		at = -1  # Only a speed is written large.
	meter_big.visible = at > 0
	meter_big.text = text.left(maxi(at, 0))
	meter_text.text = "km/h" + text.substr(at + 5).replace("    ", "   ·   ") if at > 0 else text
	meter_bar.value = value
	var round_ := at > 0 and text.contains("Fuel")
	meter_ring.visible = round_
	meter_box.queue_redraw()
	meter_bar.modulate.a = 0.0 if round_ else 1.0
	var how := HORIZONTAL_ALIGNMENT_CENTER if round_ else HORIZONTAL_ALIGNMENT_RIGHT
	meter_big.horizontal_alignment = how
	meter_text.horizontal_alignment = how
	if round_:
		meter_text.text = "km/h\n" + text.get_slice("Fuel", 1).strip_edges()
		ring_speed = lerpf(ring_speed, float(meter_big.text.to_int()), 0.25)
		meter_ring.queue_redraw()

## The car stops for somebody by itself. This says why.
func minds(who: String, delta: float) -> void:
	if who != "":
		mind_text = who
	mind = move_toward(mind, 1.0 if who != "" else 0.0, delta * (8.0 if who != "" else 1.2))

func _draw_mind(c: Vector2) -> void:
	var a := minf(mind, 1.0)
	var at := c + Vector2(0, -112)
	var tri := PackedVector2Array([at + Vector2(0, -21), at + Vector2(24, 20), at + Vector2(-24, 20)])
	meter_ring.draw_colored_polygon(tri, Color(1, 1, 1, a))
	tri.append(tri[0])
	meter_ring.draw_polyline(tri, Color(0.84, 0.18, 0.16, a), 5.0, true)
	for one: Vector2 in [Vector2(-5, 1), Vector2(5, 3)]:  # Two small people.
		meter_ring.draw_circle(at + one, 2.6, Color(0.1, 0.1, 0.12, a), true, -1.0, true)
		meter_ring.draw_line(at + one + Vector2(0, 3), at + one + Vector2(0, 9), Color(0.1, 0.1, 0.12, a), 3.0, true)
		for s: float in [-1.0, 1.0]:
			meter_ring.draw_line(at + one + Vector2(0, 8), at + one + Vector2(s * 2.6, 13), Color(0.1, 0.1, 0.12, a), 2.0, true)
	var font := get_theme_default_font()
	meter_ring.draw_string_outline(font, at + Vector2(-90, 36), mind_text, HORIZONTAL_ALIGNMENT_CENTER, 180, 13, 4, Color(0.05, 0.05, 0.06, a * 0.8))
	meter_ring.draw_string(font, at + Vector2(-90, 36), mind_text, HORIZONTAL_ALIGNMENT_CENTER, 180, 13, Color(1, 1, 1, a))

func _draw_ring() -> void:
	var c := Vector2(-108, -92)
	if mind > 0.01:
		_draw_mind(c)
	var from := PI * 0.75
	var all := PI * 1.5
	meter_ring.draw_circle(c, 74.0, Color(0.05, 0.07, 0.09, 0.42), true, -1.0, true)
	meter_ring.draw_arc(c, 67.0, from, from + all, 72, Color(1, 1, 1, 0.13), 5.0, true)
	var share := clampf(ring_speed / 160.0, 0.0, 1.0)
	if share > 0.004:
		var tone := Color("f2f6f8").lerp(Color("ff8a5c"), smoothstep(0.55, 0.95, share))
		meter_ring.draw_arc(c, 67.0, from, from + all * share, 72, tone, 5.0, true)
		meter_ring.draw_circle(c + Vector2.from_angle(from + all * share) * 67.0, 4.2, tone, true, -1.0, true)
	var fuel: float = meter_bar.value
	meter_ring.draw_arc(c, 58.5, from, from + all, 64, Color(1, 1, 1, 0.08), 2.5, true)
	meter_ring.draw_arc(c, 58.5, from, from + all * clampf(fuel, 0.004, 1.0), 64, Style.ROSE if fuel < 0.15 else Color("7fc9a8"), 2.5, true)

## Dark, soft edges around the view while the player is still in prayer.
func vignette(alpha: float) -> void:
	calm_edge.modulate.a = alpha
	for c: Control in [corner, tasks]:
		c.modulate.a = 1.0 - alpha  # Goals and numbers can wait.

func hide_prompt() -> void:
	prompt_box.visible = false

## A small remark on what just happened. The screen stays free of them, unless the player wants them (settings, Content).
func comment(text: String, seconds := 4.0) -> void:
	if Options.on("remarks"):
		show_toast(text, seconds)

func show_toast(text: String, seconds := 4.0) -> void:
	toast_box.text = Controls.words(text)
	# As wide as its words, and only what is long goes on a second line.
	var wide := toast_box.get_theme_font("font").get_string_size(toast_box.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 40.0
	toast_box.custom_minimum_size.x = minf(wide, 560.0)
	toast_box.visible = true
	toast_box.modulate.a = 1.0
	if toast_tween:
		toast_tween.kill()
	toast_tween = create_tween()
	toast_tween.tween_interval(seconds)
	toast_tween.tween_property(toast_box, "modulate:a", 0.0, 0.5)
	toast_tween.tween_callback(toast_box.hide)

func _on_deed(e: Dictionary) -> void:
	var parts: Array[String] = []
	if e["deen"] != 0.0:
		parts.append("%+d Deen" % int(e["deen"]))
	if e["barakah"] != 0.0:
		parts.append("%+d Barakah" % int(e["barakah"]))
	if parts.size() > 0:
		_float_text("   ".join(parts), Style.TILE if e["good"] else Style.ROSE)

## A small note under the stats that drifts up and fades.
func _float_text(text: String, color: Color) -> void:
	var l := _text(text, 13, color)
	add_child(l)
	var y := stats.position.y + stats.get_combined_minimum_size().y + 4.0 + notes * 18.0
	notes += 1
	l.position = Vector2(24 if stats.visible else 480, y + 14.0)
	var t := create_tween()
	t.tween_property(l, "position:y", y, 2.4)
	t.parallel().tween_property(l, "modulate:a", 0.0, 0.7).set_delay(1.7)
	t.tween_callback(func() -> void:
		notes -= 1
		l.queue_free())

func show_lines(ar: String, tr_text: String, en: String, small := false) -> void:
	for one: Array in [[banner_ar, 20, 16], [banner_tr, 14, 12], [banner_en, 12, 11]]:
		one[0].add_theme_font_size_override("font_size", one[2] if small else one[1])
	banner_ar.text = ar
	banner_ar.visible = ar != ""
	banner_tr.text = tr_text
	banner_en.text = Controls.words(en)
	banner_en.visible = en != ""
	banner.visible = true

## People nearby talk with each other: "Idris: Has the bread come?" Fades with the distance, and gives way to anything meant for you.
func overhear(who: String, text: String, near: float) -> void:
	heard.visible = near > 0.02 and not banner.visible
	heard.modulate.a = near
	heard_name.text = who + ":"
	heard_text.text = text

func hide_lines() -> void:
	adhan_run += 1
	banner.visible = false

## Shows the adhan line by line. Returns early if something else takes the banner.
func adhan(prayer_id: String, per_line := 2.6) -> void:
	adhan_run += 1
	var run := adhan_run
	for l: Dictionary in GameState.lessons["adhan"]:
		if l.has("only") and l["only"] != prayer_id:
			continue
		show_lines(l["ar"], l["tr"], l["en"], true)
		await get_tree().create_timer(per_line, false).timeout
		if run != adhan_run or not is_inside_tree():
			return
	hide_lines()
