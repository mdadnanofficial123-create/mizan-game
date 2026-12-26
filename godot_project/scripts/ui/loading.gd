extends CanvasLayer
## The screen between the menu and the world. The city is built in one go, without a frame in between, so the bar is
## drawn straight to the screen after every part. Loading.go(path) starts it, Loading.step(share, what) moves it on.

const Style := preload("res://scripts/ui/style.gd")
const TIPS := ["Hold Q to greet, shake hands, give, or sit down.", "M opens the map. Click on it to set a mark of your own.", "Space climbs a low wall. E climbs a ladder.", "Calming somebody down works more often than you think.",
	"Eat, drink and sleep. The body has a right over you.", "Promises are written down in your journal, on J.", "Rain makes the road slippery, for your feet as well as for tyres.", "People remember what you did, and they talk to each other.",
	"A missed prayer waits for you until you make it up.", "Raise your guard just in time and the blow is turned aside.", "Your vehicle needs fuel and care. The garage does the rest."]

static var now: CanvasLayer
static var trace: Variant = null  # For the test: [time, share, words] of every step.
static var keep := ""  # For the test: a folder for pictures.

var bar: RID  # Drawn by hand, because nothing else reaches the screen while the city is being built.
var share := 0.0
var last := 0
var sheet: Control
var path := ""
var said := ""

static func go(tree: SceneTree, to: String, heading := "Mizan") -> void:
	if now and is_instance_valid(now):
		return
	now = load("res://scripts/ui/loading.gd").new()
	now.path = to
	now.layer = 120
	now.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child(now)
	now._begin(heading)

## Called from inside the building work. Does nothing when no loading screen is up.
static func step(to: float, what := "") -> void:
	if now and is_instance_valid(now):
		now._move(to, what)

func _begin(heading: String) -> void:
	sheet = Control.new()
	sheet.theme = Style.theme()
	sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(sheet)
	sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.set_color(0, Color("3a1f2b"))
	g.gradient.set_color(1, Color("150b10"))
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.42)
	g.fill_to = Vector2(1.15, 0.42)
	var back := TextureRect.new()
	back.texture = g
	back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sheet.add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	sheet.add_child(v)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_bottom = -150
	var t := Style.title(heading, 62)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var tip := Style.label(TIPS.pick_random(), 15, Style.SOFT)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sheet.add_child(tip)
	tip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	tip.offset_top = -64
	tip.offset_bottom = -36
	bar = RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(bar, sheet.get_canvas_item())
	RenderingServer.canvas_item_set_z_index(bar, 1)
	_paint()
	sheet.resized.connect(_paint)
	if DisplayServer.get_name() == "headless":
		get_tree().change_scene_to_file(path)
		_done.call_deferred()
		return
	await get_tree().process_frame
	await get_tree().process_frame
	# Files come from the disk on another thread, so the bar moves by itself here.
	ResourceLoader.load_threaded_request(path)
	var how := []
	while ResourceLoader.load_threaded_get_status(path, how) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		_move(0.01 + 0.03 * float(how[0]), "Opening the gate")
		await get_tree().process_frame
	var scene := ResourceLoader.load_threaded_get(path) as PackedScene
	_move(0.05, "Laying the streets")
	get_tree().root.disable_3d = true
	if scene == null or get_tree().change_scene_to_packed(scene) != OK:
		push_error("Could not open " + path)
		get_tree().root.disable_3d = false
		_done()
		return
	await get_tree().scene_changed
	_move(0.97, "Opening your eyes")
	get_tree().root.disable_3d = false
	# The first pictures of a new place take longest. They stay behind the screen.
	for i in 5:
		await get_tree().process_frame
	_move(1.0, "Bismillah")
	await get_tree().process_frame
	var t2 := create_tween()
	t2.tween_property(sheet, "modulate:a", 0.0, 0.45)
	await t2.finished
	_done()

func _done() -> void:
	if now == self:
		now = null
	queue_free()

func _exit_tree() -> void:
	if bar.is_valid():
		RenderingServer.free_rid(bar)
		bar = RID()

func _move(to: float, what: String) -> void:
	if to <= share and what in ["", said]:
		return
	share = maxf(share, to)
	said = what if what != "" else said
	if trace != null:
		trace.append([Time.get_ticks_msec(), share, said])
	if DisplayServer.get_name() == "headless":
		return
	_paint()
	# Not more often than the eye can follow, so that loading is not slowed down.
	if get_tree().root.disable_3d and Time.get_ticks_msec() - last > 90:
		last = Time.get_ticks_msec()
		RenderingServer.force_draw(true, 0.016)
		if keep != "" and absf(share - 0.50) < 0.01:
			get_viewport().get_texture().get_image().save_png(keep + "/loading_mid.png")

func _paint() -> void:
	if not bar.is_valid():
		return
	var size := sheet.size
	var wide := minf(560.0, size.x * 0.7)
	var at := Vector2((size.x - wide) / 2.0, size.y - 140.0)
	RenderingServer.canvas_item_clear(bar)
	_round(Rect2(at - Vector2(2, 2), Vector2(wide + 4, 12)), Color(1, 1, 1, 0.13), 6)
	_round(Rect2(at, Vector2(maxf(8.0, wide * share), 8)), Style.BRASS, 4)
	var font := ThemeDB.fallback_font
	font.draw_string(bar, at + Vector2(0, -12), said, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Style.CREAM)
	font.draw_string(bar, at + Vector2(wide - 60, -12), "%d%%" % roundi(share * 100.0), HORIZONTAL_ALIGNMENT_RIGHT, 60, 15, Style.SOFT)

func _round(box: Rect2, color: Color, round: int) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(round)
	s.draw(bar, box)
