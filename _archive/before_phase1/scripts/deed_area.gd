extends Area3D

@export var honor_delta: float = 10.0
@export var deed_name: String = "Good Deed (Cleaned up litter)"

var player_in_range: bool = false

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _on_body_entered(body: Node3D) -> void:
	if body.name == "Player":
		player_in_range = true
		print("Press E to interact: ", deed_name)

func _on_body_exited(body: Node3D) -> void:
	if body.name == "Player":
		player_in_range = false

func _unhandled_input(event: InputEvent) -> void:
	if player_in_range and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_E:
			HonorManager.add_honor(honor_delta)
			print("[DEED COMPLETED] ", deed_name, " | Honor added: ", honor_delta)
