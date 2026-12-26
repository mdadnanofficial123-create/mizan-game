extends Area3D
## A spot the player can use. The player script finds the nearest one that has a prompt.
## Set `prompt_text` for a fixed prompt, or `prompt_source` for one that changes with the game.

signal used(spot: Area3D)

@export var prompt_text: String = "Interact"
@export var radius: float = 1.8

var prompt_source: Callable
var place_id := ""
var minor := false  # Everyday objects step aside for people, missions and doors.

func _ready() -> void:
	add_to_group("interactable")

func prompt() -> String:
	return str(prompt_source.call()) if prompt_source.is_valid() else prompt_text

func use() -> void:
	used.emit(self)
