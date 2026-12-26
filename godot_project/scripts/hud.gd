extends Control
## In-game HUD: stats, prayer strip, missions, prompt, toasts and the adhan banner.

const Style := preload("res://scripts/ui/style.gd")

var who: Label
var deen_text: Label
var deen_low: ProgressBar
var deen_high: ProgressBar
var barakah: ProgressBar
var purse: Label
var clock: Label
var next_label: Label
var pips: Dictionary = {}
var tasks: VBoxContainer
var prompt_box: PanelContainer
var prompt_label: Label
var toast_box: PanelContainer
var toast_label: Label
var banner: PanelContainer
var banner_ar: Label
var banner_tr: Label
var banner_en: Label
var fade: ColorRect
var card_title: Label
var card_text: Label
var toast_tween: Tween
var adhan_run := 0
var missions: Node

func _ready() -> void:
	add_to_group("hud")
	theme = Style.theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_stats()
	_build_clock()
	_build_tasks()
	_build_bottom()
	_build_fade()
	HonorManager.honor_changed.connect(func(_s: float) -> void: refresh())
	GameState.stats_changed.connect(refresh)
	GameState.deed_recorded.connect(_on_deed)
	refresh()

func _panel(preset: int, offset: Vector2, width: float) -> VBoxContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.custom_minimum_size.x = width
	add_child(p)
	p.set_anchors_and_offsets_preset(preset as Control.LayoutPreset)
	p.grow_horizontal = Control.GROW_DIRECTION_BEGIN if preset == Control.PRESET_TOP_RIGHT else (Control.GROW_DIRECTION_BOTH if preset == Control.PRESET_CENTER_TOP else Control.GROW_DIRECTION_END)
	p.position += offset
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	p.add_child(v)
	return v

func _build_stats() -> void:
	var v := _panel(Control.PRESET_TOP_LEFT, Vector2(16, 16), 250)
	who = Style.title("", 21)
	who.autowrap_mode = TextServer.AUTOWRAP_OFF
	v.add_child(who)
	deen_text = Style.label("", 15, Style.SOFT)
	v.add_child(deen_text)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	deen_low = Style.bar(Style.ROSE)
	deen_low.fill_mode = ProgressBar.FILL_END_TO_BEGIN
	deen_high = Style.bar(Style.TILE)
	for b: ProgressBar in [deen_low, deen_high]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	v.add_child(row)
	v.add_child(Style.label("Barakah", 15, Style.SOFT))
	barakah = Style.bar(Style.BRASS)
	v.add_child(barakah)
	purse = Style.label("", 15, Style.SOFT)
	v.add_child(purse)

func _build_clock() -> void:
	var v := _panel(Control.PRESET_CENTER_TOP, Vector2(0, 16), 390)
	var top := HBoxContainer.new()
	clock = Style.title("", 21)
	clock.autowrap_mode = TextServer.AUTOWRAP_OFF
	clock.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	next_label = Style.label("", 15, Style.SOFT)
	top.add_child(clock)
	top.add_child(next_label)
	v.add_child(top)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	for p in PrayerClock.PRAYERS:
		var l := Style.label(p["name"], 14)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		pips[p["id"]] = l
	v.add_child(row)

func _build_tasks() -> void:
	tasks = _panel(Control.PRESET_TOP_RIGHT, Vector2(-16, 16), 290)

func _build_bottom() -> void:
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.alignment = BoxContainer.ALIGNMENT_END
	col.add_theme_constant_override("separation", 10)
	add_child(col)
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.offset_bottom = -30
	banner = _pill(self, 0.88)
	banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	banner.position.y += 112
	var v := VBoxContainer.new()
	banner.add_child(v)
	banner_ar = Style.label("", 36, Style.BRASS)
	banner_tr = Style.label("", 20)
	banner_en = Style.label("", 16, Style.SOFT)
	for l: Label in [banner_ar, banner_tr, banner_en]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	toast_box = _pill(col, 0.86)
	toast_label = Style.label("", 17, Style.CREAM, true)
	toast_label.custom_minimum_size.x = 520
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_box.add_child(toast_label)
	prompt_box = _pill(col, 0.92)
	prompt_label = Style.label("", 19)
	prompt_box.add_child(prompt_label)
	var keys := Style.label("WASD move   Shift run   Space jump   E interact   Esc pause", 14, Color(Style.CREAM, 0.85))
	keys.add_theme_color_override("font_outline_color", Color(Style.INK, 0.8))
	keys.add_theme_constant_override("outline_size", 5)
	add_child(keys)
	keys.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	keys.position += Vector2(16, -12)

func _pill(parent: Control, alpha: float) -> PanelContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", Style.panel(alpha, 13))
	p.visible = false
	parent.add_child(p)
	return p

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
	card_title = Style.title("", 46)
	card_text = Style.label("", 20, Style.SOFT, true)
	for l: Label in [card_title, card_text]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)

func fade_to(alpha: float, seconds := 0.45) -> void:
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
	who.text = "%s, age %d" % [GameState.profile["name"], GameState.age()]
	var d := HonorManager.honor_score
	deen_text.text = "Deen  %+d" % int(d)
	deen_low.value = maxf(-d, 0.0)
	deen_high.value = maxf(d, 0.0)
	barakah.value = GameState.barakah
	purse.text = "Coins  %d      Good  %d      Slips  %d" % [GameState.coins, MizanState.good_deeds, MizanState.bad_deeds]
	refresh_tasks()

func refresh_tasks() -> void:
	if tasks == null:
		return
	for c in tasks.get_children():
		tasks.remove_child(c)
		c.queue_free()
	tasks.add_child(Style.title("Today", 21))
	var due := PrayerClock.due()
	if not due.is_empty():
		_task("Pray " + str(due["name"]), "At the masjid, or on the mat at home" if GameState.wudu else "Make wudu at the taps by the masjid first", true)
	for t: Dictionary in ChapterManager.open_missions():
		if t["completed"]:
			continue
		var hint: String = missions.call("hint", t) if missions else str(t.get("hint", ""))
		_task(t["title"], hint, false)
	if tasks.get_child_count() == 1:
		_task("All done for today", "Rest on the bench, pray, then sleep", false)

func _task(heading: String, hint: String, urgent: bool) -> void:
	tasks.add_child(Style.label(heading, 16, Style.BRASS if urgent else Style.CREAM, true))
	if hint != "":
		var h := Style.label(hint, 14, Style.SOFT, true)
		tasks.add_child(h)

func _process(_delta: float) -> void:
	clock.text = PrayerClock.clock_text()
	var now := PrayerClock.current()
	var up := PrayerClock.upcoming()
	next_label.text = "" if up.is_empty() else "%s at %s" % [up["name"], PrayerClock.clock_text(up["start"])]
	for p in PrayerClock.PRAYERS:
		var l: Label = pips[p["id"]]
		var color := Color(Style.SOFT, 0.55)
		if GameState.prayed.has(p["id"]):
			color = Style.TILE
		elif not now.is_empty() and now["id"] == p["id"]:
			color = Style.BRASS
		elif PrayerClock.hour >= p["end"]:
			color = Style.ROSE
		l.add_theme_color_override("font_color", color)

func show_prompt(text: String) -> void:
	prompt_label.text = "E   " + text
	prompt_box.visible = text != ""

func hide_prompt() -> void:
	prompt_box.visible = false

func show_toast(text: String, seconds := 4.0) -> void:
	toast_label.text = text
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
	if e["coins"] != 0:
		parts.append("%+d coins" % int(e["coins"]))
	if parts.size() > 0:
		_float_text("   ".join(parts), Style.TILE if e["good"] else Style.ROSE)

func _float_text(text: String, color: Color) -> void:
	var l := Style.label(text, 24, color)
	l.add_theme_color_override("font_outline_color", Color(Style.INK, 0.9))
	l.add_theme_constant_override("outline_size", 8)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(l)
	l.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	l.grow_horizontal = Control.GROW_DIRECTION_BOTH
	l.position.y -= 110
	var t := create_tween()
	t.tween_property(l, "position:y", l.position.y - 60, 2.2)
	t.parallel().tween_property(l, "modulate:a", 0.0, 0.7).set_delay(1.5)
	t.tween_callback(l.queue_free)

func show_lines(ar: String, tr_text: String, en: String) -> void:
	banner_ar.text = ar
	banner_ar.visible = ar != ""
	banner_tr.text = tr_text
	banner_en.text = en
	banner_en.visible = en != ""
	banner.visible = true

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
		show_lines(l["ar"], l["tr"], l["en"])
		await get_tree().create_timer(per_line, false).timeout
		if run != adhan_run or not is_inside_tree():
			return
	hide_lines()
