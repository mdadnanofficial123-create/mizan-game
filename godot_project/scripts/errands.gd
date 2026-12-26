extends Node
## Small paid jobs for the corner shop, one a day. Data in data/errands.json.

var game: Node3D
var list: Array = GameState.load_json("res://data/errands.json")["errands"]
var active := {}

func done_today() -> bool:
	return GameState.steps.get("used_today", {}).has("errand")

func talk() -> void:
	var keeper := "Shopkeeper"
	if not active.is_empty():
		await game.popup.ask(keeper, "\"%s is waiting for it. Take your time on the road.\"" % active["who"], ["On my way"])
		return
	if done_today():
		await game.popup.ask(keeper, "\"You have done enough for one day. Go and play.\"", ["Salam, uncle"])
		return
	if game.missions.carrying() != "":
		await game.popup.ask(keeper, "\"Your hands are full already. Finish that first.\"", ["I will"])
		return
	var e: Dictionary = list[GameState.day % list.size()] if not GameState.explore else list.pick_random()
	if await game.popup.ask(keeper, "\"%s\"  (%d coins)" % [e["ask"], int(e["coins"])], ["I will take it", "Not today, uncle"]) != 0:
		return
	active = e
	game.show_carried("parcel")
	game.hud.show_toast("%s. The gold marker shows the way." % e["hint"], 5.0)
	game.hud.refresh_tasks()

func deliver() -> void:
	var e := active
	active = {}
	game.show_carried("")
	GameState.steps.get_or_add("used_today", {})["errand"] = true
	await game.popup.ask(e["who"], "\"%s\"" % e["thanks"], ["As-salamu alaykum"])
	GameState.record("Ran an errand for the shop", 2.0, 1.0, int(e["coins"]))
	GameState.remember("errand_" + str(e["id"]), "delivered", true, ["shopkeeper"])
	game.hud.refresh_tasks()

func drop() -> void:
	active = {}
