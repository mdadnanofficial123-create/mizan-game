extends "res://scripts/interactable.gd"
## A door in an opening `width` wide. Hinged doors open away from the player with E.
## Automatic doors slide apart when the player comes near.

const Kit := preload("res://scripts/world/kit.gd")
const Joinery := preload("res://scripts/world/joinery.gd")
const Hinged := preload("res://scripts/world/hinged.gd")

signal moved
signal knocked

var lock := Callable()  # For a private home: the words of the prompt while it is locked, or "".

var is_open := false
var automatic := false
var held := false  # Someone else is walking through.
var leaves: Array[Node3D] = []
var shapes: Array[CollisionShape3D] = []
var width := 1.4
var tween: Tween
var side_open := 1.0

func setup(id: String, opening: float, height: float, count: int, m: Material, open := false, auto := false) -> void:
	place_id = id
	width = opening
	automatic = auto
	minor = true  # Someone standing in the doorway comes first.
	radius = 1.2 + opening * 0.25
	var each := opening / count
	for i in count:
		# A leaf hangs from its own side of the opening and reaches towards the middle.
		var side := -1.0 if i == 0 else 1.0
		var leaf := Hinged.new()
		leaf.position = Vector3(side * opening / 2.0, 0, 0)
		add_child(leaf)
		var size := Vector3(each - 0.02, height - 0.03, 0.06)
		var plain := m as StandardMaterial3D
		if plain and plain.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and height < 3.0:
			Joinery.stamp(leaf, "door %s %s %s" % [size, plain.albedo_color, side], Vector3(-side * each / 2.0, height / 2.0, 0), 0.0, func(q: Node3D) -> void: Joinery.door_leaf(q, size, plain.albedo_color, -side))
		else:
			Kit.box(leaf, size, Vector3(-side * each / 2.0, height / 2.0, 0), m)
			for z: float in [-0.07, 0.07]:
				Kit.box(leaf, Vector3(0.04, 0.22, 0.04), Vector3(-side * (each - 0.14), 1.05, z), Kit.mat(Color("c9ced2"), 0.3))
		var body := AnimatableBody3D.new()
		body.sync_to_physics = false
		body.set_meta("door", true)
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		cs.shape = box
		body.position = Vector3(-side * each / 2.0, height / 2.0, 0)
		body.add_child(cs)
		leaf.add_child(body)
		leaves.append(leaf)
		shapes.append(cs)
	used.connect(func(_s: Area3D) -> void:
		if locked() != "":
			knocked.emit()
		else:
			toggle())
	if open:
		_place_leaves(1.0, 1.0)
		is_open = true

func locked() -> String:
	return "" if is_open or not lock.is_valid() else str(lock.call())

func prompt() -> String:
	if locked() != "":
		return locked()
	return "" if automatic else ("Close the door" if is_open else "Open the door")

## Where the hand goes: the handle on the side of the person.
func handle(from: Vector3) -> Vector3:
	var each := width / leaves.size()
	var side := -1.0 if to_local(from).z < 0.0 else 1.0
	return leaves[0].to_global(Vector3(each - 0.14, 1.05, side * 0.09))

func toggle() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var from := 1.0
	if player and to_local(player.global_position).z < 0.0:
		from = -1.0
	_move(not is_open, from)

func _physics_process(_delta: float) -> void:
	if not automatic:
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	var near := global_position.distance_to(player.global_position) < 2.6 or held
	if near != is_open:
		_move(near, 1.0)

## The leaves stay solid while they move. Hinged ones push people back a step, and wait where there is no room (hinged.gd).
func _move(open: bool, from: float) -> void:
	is_open = open
	moved.emit()
	if tween:
		tween.kill()
	if not automatic:
		if absf(leaves[0].rotation.y) < 0.01:
			side_open = from  # It closes from the side to which it was opened.
		for i in leaves.size():
			leaves[i].wide = _swing(i, side_open)
			leaves[i].swing(1.0 if open else 0.0)
		return
	tween = create_tween()
	var start := (absf(leaves[0].position.x) - width / 2.0) / (width * 0.48)
	tween.tween_method(_place_leaves.bind(from), start, 1.0 if open else 0.0, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)

func _swing(i: int, from: float) -> float:
	return deg_to_rad(96.0) * from * (1.0 if i == 0 else -1.0)

func _place_leaves(k: float, from: float) -> void:
	for i in leaves.size():
		if automatic:
			leaves[i].position.x = (-1.0 if i == 0 else 1.0) * (width / 2.0 + width * 0.48 * k)
		else:
			leaves[i].rotation.y = _swing(i, from) * k
			leaves[i].goal = leaves[i].rotation.y
