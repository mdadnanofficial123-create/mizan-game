extends Node3D
## A family member: dressed rig, idle animation, turns to face the player when near.

const Look := preload("res://scripts/world/character_look.gd")
const Kit := preload("res://scripts/world/kit.gd")

var id := ""
var data: Dictionary = {}
var model: Node3D
var home := Transform3D.IDENTITY
var home_yaw := 0.0
var watch: Node3D
var line := 0
var busy := false

func setup(npc_id: String, info: Dictionary) -> void:
	id = npc_id
	data = info
	name = npc_id.capitalize()
	model = (load("res://assets/ready/characters/%s.glb" % data["model"]) as PackedScene).instantiate()
	add_child(model)
	Look.apply(model, data["model"], data)
	position = Vector3(data["pos"][0], data["pos"][1], data["pos"][2])
	home_yaw = deg_to_rad(float(data["yaw"]))
	rotation.y = home_yaw
	home = transform
	var tag := Kit.label(self, data["name"], Vector3(0, 1.6 if data["model"] == "child" else 2.08, 0), 40)
	tag.name = "Tag"
	Kit.block(self, Vector3(0.45, 1.5, 0.45), Vector3(0, 0.75, 0))
	Look.idle(model)

func next_line() -> String:
	var lines: Array = data["lines"]
	line += 1
	return lines[(line - 1) % lines.size()]

func _process(delta: float) -> void:
	if busy or watch == null:
		return
	var to := watch.global_position - global_position
	var yaw := atan2(to.x, to.z) if to.length() < 4.5 else home_yaw
	rotation.y = lerp_angle(rotation.y, yaw, delta * 4.0)
