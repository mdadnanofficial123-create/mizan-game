extends Control
## A small bar over the head of anybody close who is hurt. It lies under the rest of the screen, gives way to
## text and map, and fades with distance.

const Style := preload("res://scripts/ui/style.gd")
const FAR := 16.0

var harm: Node

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _process(_delta: float) -> void:
	visible = not harm.list.is_empty() and not harm.game.busy
	if visible:
		queue_redraw()

func _draw() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var taken: Array = harm.game.hud.taken()
	for n: Node3D in harm.game.crowd.around(harm.game.player.global_position) + ([harm.dying["n"]] if not harm.dying.is_empty() else []):
		var id: String = harm.game.actions.id_of(n)
		if not harm.list.has(id) or not n.visible or n == harm.game.fight.foe:
			continue
		var head: Vector3 = n.global_position + Vector3(0, n.tall + 0.22 if not n.has_meta("down") else 0.75, 0)
		if cam.is_position_behind(head):
			continue
		var at := cam.unproject_position(head)
		var box := Rect2(at.x - 24, at.y - 3, 48, 5)
		if taken.any(func(r: Rect2) -> bool: return r.intersects(box.grow(4))):
			continue
		var dying := n.has_meta("dying")
		var share: float = float(harm.dying.get("left", 0.0)) / harm.SAVED_IN if dying else float(harm.list[id]["hp"]) / 100.0
		var clear := 1.0 if dying else clampf((FAR - n.global_position.distance_to(harm.game.player.global_position)) / 5.0, 0.0, 1.0)
		if clear > 0.0:
			Style.gauge(self, box, share, Color(Color("f0b152") if dying else Color("f0685f"), clear))
