extends Node
## Broken things around the city. Two of them need hands each day. Data in data/repairs.json.

var game: Node3D
var list: Array = GameState.load_json("res://data/repairs.json")["repairs"]

func _ready() -> void:
	for r: Dictionary in list:
		game.place("repair_" + str(r["id"]), Vector3(r["pos"][0], r["pos"][1], r["pos"][2]), 1.5, func() -> String: return "Repair: %s" % str(r["name"]).to_lower() if broken(r) else "", func() -> void: await mend(r))

func broken(r: Dictionary) -> bool:
	if not GameState.explore:
		return false
	var fixed: Dictionary = GameState.city.get_or_add("mended", {})
	return absi(list.find(r) + GameState.day * 3) % list.size() < 3 and int(fixed.get(r["id"], -9)) != GameState.day

func mend(r: Dictionary) -> void:
	var bag: Node = game.city.bag
	if not bag.has("toolbox") or not bag.has(r["needs"]):
		game.hud.show_toast("%s. You would need a toolbox and %s. The household shop at the market has both." % [r["name"], bag.name_of(r["needs"]).to_lower()], 5.0)
		return
	var how: float = await game.hands.play(r["task"], r["name"], GameState.skill("mechanics"))
	GameState.practise("mechanics", 3.0 + 5.0 * how)
	game.city.needs.add("energy", -4.0)
	PrayerClock.advance(0.2)
	if how < 0.4:
		game.hud.show_toast("Not yet. It is a little worse than before, if you are honest.")
		return
	bag.take(r["needs"])
	GameState.city["mended"][r["id"]] = GameState.day
	GameState.deed("people", "repair_" + str(r["id"]), "Repaired something for everyone", 4.0, {"barakah": 3.0})
	game.hud.show_toast(r["line"], 5.0)
	game.city.good_name(1.5)
