extends Node3D
## The first scene of every life: a lamplit room before dawn, the adhan, a name and the aqeeqah.

const Kit := preload("res://scripts/world/kit.gd")
const Look := preload("res://scripts/world/character_look.gd")
const Postures := preload("res://scripts/world/postures.gd")
const Soundscape := preload("res://scripts/soundscape.gd")
const Style := preload("res://scripts/ui/style.gd")

@onready var hud_layer: CanvasLayer = $UI
@onready var popup: Control = $UI/EncounterPopup

var lines: VBoxContainer
var ar: Label
var tr_label: Label
var en: Label
var fade: ColorRect
var skip := false

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_room()
	_family()
	_ui()
	var sound := Soundscape.new()
	add_child(sound)
	$Camera3D.position = Vector3(0.95, 1.6, 2.5)
	$Camera3D.look_at(Vector3(0.0, 0.62, -0.7))
	var cam := create_tween()
	cam.tween_property($Camera3D, "position", Vector3(0.7, 1.5, 1.75), 26.0).set_trans(Tween.TRANS_SINE)
	await _fade(0.0, 1.6)
	await _say("", "A child is born", "Your father takes you in his arms and turns to your right ear.", 4.0)
	sound.adhan()
	for l: Dictionary in GameState.lessons["adhan"]:
		if not l.has("only"):
			await _say(l["ar"], l["tr"], l["en"], 2.9)
	await _naming()

func _room() -> void:
	var wall := Kit.mat(Color("cfa57a"), 0.95, true)
	var wood := Kit.mat(Color("6b452b"))
	Kit.box(self, Vector3(8, 0.1, 7), Vector3(0, -0.05, 0), Kit.mat(Color("a9825c"), 0.95, true))
	Kit.box(self, Vector3(0.2, 3.4, 7), Vector3(-3.4, 1.7, 0), wall)
	Kit.box(self, Vector3(0.2, 3.4, 7), Vector3(3.4, 1.7, 0), wall)
	Kit.put(self, Kit.arch_wall(7, 1.9, 0.3, [Vector3(-1.5, 1.1, 1.5)]), wall, Vector3(0, 1.1, -2.2))
	Kit.box(self, Vector3(7, 1.1, 0.3), Vector3(0, 0.55, -2.2), wall)
	Kit.box(self, Vector3(1.3, 0.08, 0.5), Vector3(-1.5, 1.12, -2.1), wood)
	for i in 7:
		Kit.limb(self, Vector3(-3 + i, 3.0, -2.2), Vector3(-3 + i, 3.0, 3), 0.09, 0.09, wood, 6)
	Kit.box(self, Vector3(8, 0.1, 7), Vector3(0, 3.15, 0), wall)
	Kit.box(self, Vector3(3.6, 0.02, 2.4), Vector3(0, 0.01, -0.3), Kit.mat(Color("8c2438")))
	for z: float in [-1.35, 0.75]:
		Kit.box(self, Vector3(3.4, 0.022, 0.12), Vector3(0, 0.012, z), Kit.mat(Color("d9a441")))
	for i in 5:
		Kit.box(self, Vector3(0.28, 0.022, 0.28), Vector3(-1.2 + i * 0.6, 0.013, -0.3), Kit.mat(Color("1f7a78"))).rotation.y = PI / 4
	Kit.box(self, Vector3(1.7, 0.24, 1.0), Vector3(-1.35, 0.13, -1.45), Kit.mat(Color("efe2c8")))
	for i in 3:
		Kit.blob(self, Vector3(-2.0 + i * 0.62, 0.45, -1.85), Vector3(0.32, 0.2, 0.14), Kit.mat([Color("1f7a78"), Color("d9a441"), Color("a3263b")][i]), 9)
	Kit.put(self, Kit.lathe([Vector2(0, 0), Vector2(0.13, 0), Vector2(0.26, 0.25), Vector2(0.24, 0.45), Vector2(0.11, 0.6), Vector2(0.15, 0.68), Vector2(0, 0.6)], 11), Kit.mat(Color("a8623d")), Vector3(2.4, 0, -1.6))
	Kit.put(self, Kit.lathe([Vector2(0, 0.2), Vector2(0.09, 0.12), Vector2(0.1, -0.1), Vector2(0, -0.18)], 6), Kit.mat(Color("ffcf7d"), 0.5, false, 2.0), Vector3(1.55, 2.3, -1.2))
	Kit.limb(self, Vector3(1.55, 2.5, -1.2), Vector3(1.55, 3.1, -1.2), 0.012, 0.012, wood, 4)

func _person(kind: String, look: Dictionary, pos: Vector3, yaw: float, pose: String) -> Node3D:
	var m := (load("res://assets/ready/characters/%s.glb" % kind) as PackedScene).instantiate() as Node3D
	add_child(m)
	m.position = pos
	m.rotation.y = yaw
	Look.apply(m, kind, look)
	Postures.apply(m, pose, 0.01)
	return m

func _family() -> void:
	var family: Dictionary = GameState.load_json("res://data/family.json")
	var father := _person("adult", family["father"], Vector3(0.35, 0, -0.55), 0.25, "cradle")
	_person("young_adult", family["mother"], Vector3(-1.0, 0.1, -1.25), 0.75, "sit")
	var baby := Node3D.new()
	baby.position = Vector3(0.0, 1.2, 0.34)
	baby.rotation = Vector3(0, 0, 0.22)
	father.add_child(baby)
	var cloth := Kit.mat(Color("d9808f") if GameState.is_girl() else Color("5fa8a3"))
	Kit.limb(baby, Vector3(0.2, 0, 0), Vector3(-0.12, 0, 0), 0.055, 0.095, cloth, 10)
	Kit.blob(baby, Vector3(-0.2, 0.01, 0), Vector3(0.09, 0.09, 0.085), cloth, 11)
	Kit.blob(baby, Vector3(-0.21, 0.035, 0.04), Vector3(0.066, 0.07, 0.07), Kit.mat(Color("c98a62")), 11)
	for x: float in [-0.02, 0.08]:
		Kit.limb(baby, Vector3(x, -0.02, 0.09), Vector3(x + 0.03, 0.06, 0.07), 0.018, 0.018, Kit.mat(Color("f7efe0")), 5)

func _ui() -> void:
	var root := Control.new()
	root.theme = Style.theme()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(root)
	hud_layer.move_child(root, 0)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := TextureRect.new()
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.set_color(0, Color(Style.INK, 0.0))
	g.gradient.set_color(1, Color(Style.INK, 0.95))
	g.fill_to = Vector2(0, 1)
	shade.texture = g
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	root.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.anchor_top = 0.55
	lines = VBoxContainer.new()
	lines.alignment = BoxContainer.ALIGNMENT_END
	root.add_child(lines)
	lines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lines.offset_bottom = -52
	ar = Style.label("", 46, Style.BRASS)
	tr_label = Style.title("", 27)
	en = Style.label("", 18, Style.SOFT)
	for l: Label in [ar, tr_label, en]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lines.add_child(l)
	var tip := Style.label("E to move on", 14, Color(Style.CREAM, 0.7))
	root.add_child(tip)
	tip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	tip.position -= Vector2(20, 14)
	fade = ColorRect.new()
	fade.color = Style.INK
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fade)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _fade(a: float, s: float) -> void:
	var t := create_tween()
	t.tween_property(fade, "modulate:a", a, s)
	await t.finished

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		skip = true

func _say(a: String, t: String, e: String, seconds: float) -> void:
	ar.text = a
	ar.visible = a != ""
	tr_label.text = t
	en.text = e
	lines.modulate.a = 0.0
	create_tween().tween_property(lines, "modulate:a", 1.0, 0.4)
	skip = false
	var left := seconds
	while left > 0.0 and not skip:
		await get_tree().process_frame
		left -= get_process_delta_time()

func _naming() -> void:
	lines.visible = false
	var girl := GameState.is_girl()
	var who: String = GameState.profile["name"]
	var home := GameState.household()
	await popup.ask("The seventh day", "Your family gathers and gives you your name: %s, %s of this house. A little of your hair is shaved and its weight in silver goes to the poor." % [who, "daughter" if girl else "son"], ["Bismillah"])
	var pick: int = await popup.ask("The aqeeqah", "By the sunnah, %s offered for a %s, and the meat is shared with family, neighbours and those in need. How shall your family do it?" % ["one sheep is" if girl else "two sheep are", "girl" if girl else "boy"],
		["Hold it today and send the first plates to the poorest homes", "Wait until the family can afford it"])
	if pick == 0:
		GameState.record("Aqeeqah on the seventh day", 0.0, 5.0)
	await popup.ask(home["name"], home["text"], ["Grow up here"])
	GameState.barakah = clampf(GameState.barakah + float(home["barakah"]), 0, 100)
	GameState.coins += int(home["coins"])
	HonorManager.add_honor(float(home["deen"]))
	await _fade(1.0, 0.9)
	get_tree().change_scene_to_file("res://scenes/courtyard.tscn")
