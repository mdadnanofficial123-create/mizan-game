extends Node
## Benches, chairs and the sofa. One prompt moves to the nearest free seat, and the player really sits on it.

const Interactable := preload("res://scripts/interactable.gd")

var game: Node3D
var spot: Area3D
var near := {}

func _ready() -> void:
	spot = Interactable.new()
	spot.place_id = "seat"
	spot.radius = 1.25
	spot.minor = true
	spot.prompt_source = func() -> String: return "" if game.busy or near.is_empty() else "Sit down"
	spot.used.connect(func(_s: Area3D) -> void: game.player.sit(near))
	game.add_child(spot)

var turn := 0

func _physics_process(_delta: float) -> void:
	turn += 1
	if turn % 6 != 0:  # Ten times a second is soon enough for a hint on the screen.
		return
	near = nearest(1.25)
	spot.global_position = near["pos"] if not near.is_empty() else Vector3(0, -50, 0)

## The closest seat nobody is using, or nothing.
func nearest(reach: float) -> Dictionary:
	var best := {}
	var far := reach
	var here: Vector3 = game.player.global_position
	for s: Dictionary in game.world.seats:
		var d := Vector2(s["pos"].x - here.x, s["pos"].z - here.z).length()
		if d < far and not _taken(s["pos"]):
			far = d
			best = s
	return best

func _taken(at: Vector3) -> bool:
	return game.crowd.everyone().any(func(n: Node3D) -> bool: return n.visible and n.global_position.distance_to(at) < 0.5)
