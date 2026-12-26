extends Control
## A small bar over the head of anybody close who is hurt.

const Style := preload("res://scripts/ui/style.gd")

var harm: Node

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)

func _process(_delta: float) -> void:
	visible = not harm.list.is_empty() and not harm.game.busy
	if visible:
		queue_redraw()

func _draw() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	for n: Node3D in harm.game.crowd.around(harm.game.player.global_position) + ([harm.dying["n"]] if not harm.dying.is_empty() else []):
		var id: String = harm.game.actions.id_of(n)
		if not harm.list.has(id) or not n.visible or n == harm.game.fight.foe:
			continue
		var head: Vector3 = n.global_position + Vector3(0, n.tall + 0.22 if not n.has_meta("down") else 0.75, 0)
		if cam.is_position_behind(head):
			continue
		var at := cam.unproject_position(head)
		var share: float = float(harm.list[id]["hp"]) / 100.0
		if n.has_meta("dying"):
			share = float(harm.dying.get("left", 0.0)) / harm.SAVED_IN
		draw_rect(Rect2(at.x - 27, at.y - 1, 54, 6), Color(0.04, 0.06, 0.08, 0.7))
		draw_rect(Rect2(at.x - 26, at.y, 52 * clampf(share, 0.0, 1.0), 4), Color("e6c33a") if n.has_meta("dying") else Style.ROSE)
