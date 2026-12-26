extends Node
## What the player wears. Outfits come from data/outfits.json and are changed at the wardrobe. C takes
## a cap off or puts it on. A girl may take her scarf off at home, and wears it outside and in prayer.

const HOME_ROOMS := 2  # The first rooms in the world list are the family's flat.

var game: Node3D
var outfits: Dictionary = GameState.load_json("res://data/outfits.json")
var remarks := {}  # People who have something to say about the new clothes.

func group() -> String:
	if GameState.explore:
		return "woman" if GameState.is_girl() else "man"
	return "girl" if GameState.is_girl() else "boy"

func current() -> Dictionary:
	for o: Dictionary in outfits[group()]:
		if o["id"] == GameState.outfit:
			return o
	return outfits[group()][0]

func wear() -> void:
	var look: Dictionary = current()["look"].duplicate()
	if not GameState.head_on:
		look.erase("head")
		look.erase("kufi")
		look["bare"] = true
	var body: Dictionary = GameState.body.duplicate()
	if GameState.outfit != "everyday":
		body.erase("top")  # The favourite colour is for everyday clothes.
	look.merge(body, true)
	if GameState.explore and game.city and game.city.physique:
		look["shape"] = (game.city.physique.shape() * 10.0).round() / 10.0
	var kind: String = {"man": "adult", "woman": "young_adult"}.get(group(), "child")
	game.player.dress(kind, look)

func at_home() -> bool:
	var p: Vector3 = game.player.global_position
	return game.world.rooms.slice(0, HOME_ROOMS).any(func(r: Rect2) -> bool: return r.has_point(Vector2(p.x, p.z)))

func toggle_head() -> void:
	if GameState.is_girl() and GameState.head_on and not at_home():
		game.hud.show_toast("You keep your scarf on outside the house.")
		return
	if not GameState.is_girl() and not (current()["look"].has("head") or current()["look"].has("kufi")):
		game.hud.show_toast("There is no cap with these clothes.")
		return
	if game.player.carrying:
		game.hud.show_toast("Your hands are full.")
		return
	GameState.head_on = not GameState.head_on
	# The hands go up first, and the cap or scarf changes when they get there.
	game.player.act("cap_on" if GameState.head_on else "cap_off")
	await get_tree().create_timer(0.75 if GameState.head_on else 0.5).timeout
	wear()

## Before prayer, and when leaving the house.
func cover() -> void:
	if GameState.is_girl() and not GameState.head_on:
		GameState.head_on = true
		wear()

func _process(_delta: float) -> void:
	if GameState.is_girl() and not GameState.head_on and not at_home():
		cover()
		game.hud.show_toast("You put your scarf on at the door.")

func change() -> void:
	var list: Array = outfits[group()]
	var pick: int = await game.popup.ask("Wardrobe", "What will you wear?", list.map(func(o: Dictionary) -> String: return o["name"]) + ["Leave it"])
	if pick >= list.size():
		game.hud.show_toast("You close the door again.")
		return
	if list[pick]["id"] == GameState.outfit:
		game.hud.show_toast("You are already wearing these.")
		return
	await game.hud.fade_to(1.0, 0.25)
	GameState.outfit = list[pick]["id"]
	GameState.head_on = true
	wear()
	remarks = list[pick].get("remarks", {}).duplicate()
	await game.hud.fade_to(0.0, 0.25)
	game.hud.show_toast(list[pick]["line"])

## What this person says about the new clothes, once.
func remark(id: String) -> String:
	var said := str(remarks.get(id, ""))
	remarks.erase(id)
	return said
