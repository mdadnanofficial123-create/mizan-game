extends "res://scripts/interactable.gd"
## An everyday object from data/props.json. What it does is decided in scripts/props.gd.

var info: Dictionary = {}
var on := false
var lamps: Array[OmniLight3D] = []
var lid: Node3D
var leaves: Array[Node3D] = []  # Doors on hinges, see hinged.gd.
var inside: Array[Node3D] = []  # What is only seen while they are open.
var glow: Light3D
var channel := 0
var next_line := 0

func setup(id: String, data: Dictionary) -> void:
	place_id = id
	info = data
	minor = true
	radius = float(data["radius"])
	position = Vector3(data["pos"][0], data["pos"][1], data["pos"][2])
	on = data["kind"] == "light"
