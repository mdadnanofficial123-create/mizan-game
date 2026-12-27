extends Node
## The walking stick of the player's old age. It is a thing in the bag like any other: "Lean on it" takes it into the hand,
## "Put it away" gives the hand back. A life that reaches old age as a man begins with one, as it always did.

const Look := preload("res://scripts/world/character_look.gd")

var game: Node3D

func start() -> void:
	game.city.uses["stick"] = ["Lean on it, or put it away", use]

func has_legs_for_it() -> bool:
	return Look.skeleton_of(game.player.model).has_node("Stick")

## Is it in the hand?
func out() -> bool:
	return has_legs_for_it() and GameState.city.get("leans", true) and game.city.bag.has("stick")

func use() -> void:
	if not has_legs_for_it():
		game.city.arms.take_up("stick")  # For younger hands it is only a piece of wood.
		return
	lean(not out())
	game.hud.comment("You lean on your stick." if out() else "The stick goes into the bag. Your hands are free.", 3.0)

func lean(on: bool) -> void:
	GameState.city["leans"] = on
	game.city.arms.put_away()
	game.sound.play("cloth", null, -4.0)

func _process(_delta: float) -> void:
	if not GameState.explore or not has_legs_for_it():
		return
	if not GameState.city.has("stick_given"):
		GameState.city["stick_given"] = true
		if not game.city.bag.has("stick"):
			game.city.bag.add("stick")
	Look.show_stick(game.player.model, out() and not game.salah.active and game.city.arms.hand == "")
