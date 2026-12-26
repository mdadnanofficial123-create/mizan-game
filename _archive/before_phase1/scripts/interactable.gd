extends Area3D
## Reusable Interactable: Handles player proximity, context prompt, and choice recording.

@export var prompt_text: String = "Interact"
@export var choice_title: String = "Did a deed"
@export var is_good_deed: bool = true
@export var one_shot: bool = true

var player_in_range: bool = false
var used: bool = false

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	monitoring = true
	monitorable = true

func _on_body_entered(body: Node3D) -> void:
	if used and one_shot:
		return
	if body.name == "Player" or body.is_in_group("player"):
		player_in_range = true
		# Notify HUD to show prompt
		var hud = get_tree().get_first_node_in_group("hud")
		if hud and hud.has_method("show_prompt"):
			hud.show_prompt("[E] " + prompt_text)
		print("Player entered range of interactable: ", choice_title)

func _on_body_exited(body: Node3D) -> void:
	if body.name == "Player" or body.is_in_group("player"):
		player_in_range = false
		var hud = get_tree().get_first_node_in_group("hud")
		if hud and hud.has_method("hide_prompt"):
			hud.hide_prompt()
		print("Player exited range of interactable: ", choice_title)

func _unhandled_input(event: InputEvent) -> void:
	if not player_in_range or (used and one_shot):
		return
		
	var pressed_interact = false
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_E or event.keycode == KEY_ENTER:
			pressed_interact = true
	elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		pressed_interact = true
		
	if pressed_interact:
		_trigger_interaction()

func _trigger_interaction() -> void:
	if used and one_shot:
		return
	used = true
	
	if MizanState:
		MizanState.record_choice(choice_title, is_good_deed)
		
	var hud = get_tree().get_first_node_in_group("hud")
	if hud and hud.has_method("hide_prompt"):
		hud.hide_prompt()
		
	if hud and hud.has_method("show_toast"):
		var prefix = "+1 Good Deed: " if is_good_deed else "+1 Choice Recorded: "
		hud.show_toast(prefix + choice_title)
		
	if one_shot:
		# Disable collision / hide visual
		monitoring = false
		monitorable = false
		queue_free()
