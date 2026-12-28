extends Node3D
## A line of washing. Modelled in Blender (tools/blender/outdoors.py), swinging in the wind like leaves do.
## systems/washing.gd takes it in before the rain and hangs it out again.

const Kit := preload("res://scripts/world/kit.gd")
const Things := preload("res://scripts/world/things.gd")
const PIECES := [["wash_shirt", 0], ["wash_trousers", 0], ["wash_towel", 0], ["wash_shirt", 1], ["wash_towel", 2], ["wash_shirt", 2], ["wash_trousers", 1], ["wash_towel", 1]]
const SOFT := 1.4  # Seconds that one piece takes to go or to come.

var out := true

## `many` pieces between two points of a line, always the same ones on the same line.
static func hang(w: Node3D, a: Vector3, b: Vector3, many: int) -> void:
	var line: Node3D = load("res://scripts/world/washing.gd").new()
	line.add_to_group("washing")
	line.position = (a + b) / 2.0
	var way := b - a
	line.rotation.y = atan2(-way.z, way.x)
	w.add_child(line)
	var first := absi(roundi(a.x * 3.0 + a.z * 7.0))
	for i in many:
		var k := (i + 0.5) / many
		var what: Array = PIECES[(first + i * 3) % PIECES.size()]
		var n := Node3D.new()
		n.position = Vector3((k - 0.5) * Vector2(way.x, way.z).length(), way.y * (k - 0.5), 0)
		n.rotation.y = PI if (first + i) % 2 else 0.0
		line.add_child(n)
		var colors: Array = Things.kinds(what[0])
		var parts := Things.parts(what[0])
		for part: String in ["cloth", "pegs"]:
			var mi := MeshInstance3D.new()
			mi.mesh = parts[part]
			# It hangs still where the pegs hold it. In steps, so that few materials are needed.
			mi.material_override = Kit.leaf(colors[what[1] % colors.size()], snappedf(line.position.y + n.position.y, 0.1)) if part == "cloth" else Things.material("wood")
			Kit.fade_far(mi, 75.0 if part == "cloth" else 18.0, 22.0 if part == "cloth" else 4.0)
			n.add_child(mi)

## Taken in, or hung out again. `soft` when somebody may be looking from afar: then one piece goes after the other.
func set_out(on: bool, soft: bool) -> void:
	out = on
	for i in get_child_count():
		var n := get_child(i) as Node3D
		if n.has_meta("tween"):
			(n.get_meta("tween") as Tween).kill()
		if not soft:
			n.visible = on
			_clear(0.0, n)
			continue
		var t := create_tween()
		n.set_meta("tween", t)
		t.tween_interval(i * 0.9)
		if on:
			t.tween_callback(n.show)
		t.tween_method(_clear.bind(n), 1.0 if on else 0.0, 0.0 if on else 1.0, SOFT)
		if not on:
			t.tween_callback(n.hide)

func _clear(k: float, n: Node3D) -> void:
	for mi: MeshInstance3D in n.get_children():
		mi.transparency = k
