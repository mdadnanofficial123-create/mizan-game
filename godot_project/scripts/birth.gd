extends Node3D
## The first scene of every life: a hospital room before dawn, the adhan, a name and the aqeeqah.

const Kit := preload("res://scripts/world/kit.gd")
const Furnish := preload("res://scripts/world/furnish.gd")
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

## A hospital room before dawn, with the city outside the window.
func _room() -> void:
	var wall := Kit.mat(Color("d9d3c4"))
	var low := Kit.mat(Color("8fb3ac"))
	var white := Kit.mat(Color("eceae4"), 0.6)
	var steel := Kit.mat(Color("b4bbbf"), 0.35)
	var wood := Kit.mat(Color("a57a52"), 0.6)
	Kit.box(self, Vector3(8, 0.1, 7), Vector3(0, -0.05, 0), Kit.mat(Color("a9aba4"), 0.5))
	for x: float in [-3.4, 3.4]:
		Kit.box(self, Vector3(0.2, 3.2, 7), Vector3(x, 1.6, 0), wall)
		Kit.box(self, Vector3(0.22, 1.0, 7), Vector3(x, 0.5, 0), low)
	Kit.box(self, Vector3(8, 0.1, 7), Vector3(0, 3.15, 0), wall)
	# The back wall leaves a wide window open.
	Kit.box(self, Vector3(7, 1.0, 0.2), Vector3(0, 0.5, -2.3), low)
	Kit.box(self, Vector3(7, 0.6, 0.2), Vector3(0, 2.85, -2.3), wall)
	Kit.box(self, Vector3(1.2, 1.6, 0.2), Vector3(-2.9, 1.8, -2.3), wall)
	Kit.box(self, Vector3(3.1, 1.6, 0.2), Vector3(1.95, 1.8, -2.3), wall)
	Kit.box(self, Vector3(6.8, 0.06, 0.03), Vector3(0, 1.03, -2.18), wood)
	for x: float in [-2.3, -0.95, 0.4]:
		Kit.box(self, Vector3(0.06, 1.6, 0.08), Vector3(x, 1.8, -2.28), white)
	for y: float in [1.03, 2.55]:
		Kit.box(self, Vector3(2.76, 0.06, 0.14), Vector3(-0.95, y, -2.26), white)
	for x: float in [-2.45, 0.55]:
		for i in 4:
			Kit.limb(self, Vector3(x - 0.15 + i * 0.1, 0.75, -2.1), Vector3(x - 0.15 + i * 0.1, 2.72, -2.1), 0.055, 0.05, Kit.mat(Color("c98f5a")), 7)
	Kit.limb(self, Vector3(-2.7, 2.73, -2.1), Vector3(0.8, 2.73, -2.1), 0.015, 0.015, steel, 6)
	_view()
	# The bed, with its back raised.
	var bed := Vector3(-1.4, 0, -1.2)
	for x: float in [-0.85, 0.85]:
		for z: float in [-0.4, 0.4]:
			Kit.limb(self, bed + Vector3(x, 0, z), bed + Vector3(x, 0.4, z), 0.025, 0.025, steel, 6)
	Kit.box(self, Vector3(2.1, 0.08, 1.0), bed + Vector3(0, 0.42, 0), steel)
	Kit.box(self, Vector3(1.9, 0.34, 0.96), bed + Vector3(0, 0.23, 0), Kit.mat(Color("cfd6d4")))
	Kit.box(self, Vector3(2.0, 0.16, 0.94), bed + Vector3(0, 0.54, 0), white)
	Kit.box(self, Vector3(1.1, 0.05, 0.98), bed + Vector3(0.46, 0.63, 0), Kit.mat(Color("5f8f9c")))
	var back := Kit.box(self, Vector3(0.14, 0.75, 0.9), bed + Vector3(-0.9, 0.9, 0), white)
	back.rotation.z = 0.3
	Kit.blob(self, bed + Vector3(-0.78, 1.05, 0), Vector3(0.1, 0.2, 0.32), Kit.mat(Color("f7f5ef")), 12)
	Kit.box(self, Vector3(0.05, 0.75, 1.0), bed + Vector3(1.05, 0.55, 0), wood)
	for x: float in [-0.3, 0.1]:
		Kit.limb(self, bed + Vector3(x, 0.5, 0.52), bed + Vector3(x, 0.82, 0.52), 0.012, 0.012, steel, 6)
	Kit.limb(self, bed + Vector3(-0.35, 0.82, 0.52), bed + Vector3(0.15, 0.82, 0.52), 0.014, 0.014, steel, 6)
	# Beside it: a drip stand, a monitor and a call light.
	Kit.limb(self, Vector3(-2.75, 0, -1.8), Vector3(-2.75, 2.0, -1.8), 0.015, 0.015, steel, 6)
	Kit.blob(self, Vector3(-2.68, 1.8, -1.75), Vector3(0.07, 0.13, 0.03), Kit.mat(Color("dcebee"), 0.2), 8)
	# The cot, with clear sides.
	var cot := Vector3(1.75, 0, -1.5)
	for x: float in [-0.35, 0.35]:
		Kit.limb(self, cot + Vector3(x, 0, 0), cot + Vector3(x, 0.8, 0), 0.02, 0.02, steel, 6)
	Kit.box(self, Vector3(0.9, 0.05, 0.5), cot + Vector3(0, 0.8, 0), white)
	Kit.box(self, Vector3(0.8, 0.07, 0.42), cot + Vector3(0, 0.86, 0), Kit.mat(Color("f2dfae")))
	var clear := StandardMaterial3D.new()
	clear.albedo_color = Color(0.8, 0.92, 0.95, 0.28)
	clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for z: float in [-0.25, 0.25]:
		Kit.box(self, Vector3(0.9, 0.26, 0.015), cot + Vector3(0, 0.95, z), clear)
	for x: float in [-0.45, 0.45]:
		Kit.box(self, Vector3(0.015, 0.26, 0.5), cot + Vector3(x, 0.95, 0), clear)
	# A chair, flowers from the family, a clock and a wall lamp.
	Furnish.put(self, "loungeChair", Vector3(2.65, 0, -0.3), -PI / 2.0, 0.85, {}, false)
	Furnish.put(self, "sideTable", Vector3(2.75, 0, -1.5), 0.0, 0.55, {}, false)
	Kit.put(self, Kit.lathe([Vector2(0, 0), Vector2(0.06, 0), Vector2(0.08, 0.12), Vector2(0.05, 0.2), Vector2(0.06, 0.22)], 12), Kit.mat(Color("5f8f9c"), 0.3), Vector3(0.1, 1.06, -2.12))
	for i in 7:
		var tip := Vector3(0.1 + cos(i * 0.9) * 0.11, 1.42 + 0.03 * (i % 3), -2.1 + sin(i * 0.9) * 0.05)
		Kit.limb(self, Vector3(0.1, 1.24, -2.12), tip, 0.005, 0.005, Kit.mat(Color("55803f")), 4)
		Kit.blob(self, tip, Vector3.ONE * 0.045, Kit.mat([Color("e8736a"), Color("f4efe4"), Color("e3ab4a")][i % 3]), 8)
	Kit.box(self, Vector3(0.5, 0.1, 0.1), Vector3(1.5, 2.25, -2.15), Kit.mat(Color("ffe3b0"), 0.5, false, 1.6))
	Kit.box(self, Vector3(1.0, 0.45, 0.03), Vector3(2.4, 1.75, -2.18), Kit.mat(Color("1f7a78")))
	var sign := Label3D.new()
	sign.text = "Noor Clinic\nMothers and newborns"
	sign.font_size = 40
	sign.pixel_size = 0.0022
	sign.outline_size = 0
	sign.position = Vector3(2.4, 1.75, -2.155)
	add_child(sign)

## Towers with a few lights on, seen through the glass.
func _view() -> void:
	for i in 16:
		var tall := 3.0 + float((i * 37) % 7)
		var at := Vector3(-15.0 + i * 1.75, tall / 2.0 - 3.0, -13.0 - float((i * 5) % 4) * 1.6)
		Kit.box(self, Vector3(1.5, tall, 1.2), at, Kit.mat(Color("39456a").lerp(Color("55608a"), float((i * 5) % 4) / 4.0)))
		for k in 12:
			if (k * 7 + i * 3) % 5 < 2:
				Kit.box(self, Vector3(0.18, 0.24, 0.02), at + Vector3(-0.45 + (k % 3) * 0.45, tall / 2.0 - 0.5 - (k / 3) * 0.6, 0.62), Kit.mat(Color("ffd38a"), 0.5, false, 1.4))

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
	_person("young_adult", family["mother"], Vector3(-1.3, 0.64, -1.2), 0.9, "sit")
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
	lines.offset_bottom = -34
	ar = Style.label("", 28, Style.BRASS)
	tr_label = Style.label("", 17)
	en = Style.label("", 14, Style.SOFT)
	for l: Label in [ar, tr_label, en]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lines.add_child(l)
	var tip := Style.label("E to move on", 11, Color(Style.CREAM, 0.7))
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
