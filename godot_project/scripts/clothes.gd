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
	game.player.dress(_kind(), look_of(current(), GameState.head_on))

func _kind() -> String:
	return {"man": "adult", "woman": "young_adult"}.get(group(), "child")

## How the player looks in this outfit. `dye` is a colour that is only tried on.
func look_of(o: Dictionary, head: bool, dye := "") -> Dictionary:
	var look: Dictionary = o["look"].duplicate()
	if not head:
		look.erase("head")
		look.erase("kufi")
		look["bare"] = true
	var body: Dictionary = GameState.body.duplicate()
	var dyes: Dictionary = body.get("dyes", {})
	body.erase("dyes")
	if o["id"] != "everyday":
		body.erase("top")  # The favourite colour is for everyday clothes.
	look.merge(body, true)
	var own := dye if dye != "" else str(dyes.get(_key(o), ""))
	if own != "":
		look[_piece(o)] = own
	if GameState.explore and game.city and game.city.physique:
		look["shape"] = (game.city.physique.shape() * 10.0).round() / 10.0
	return look

## The main piece of an outfit, the one that can be dyed.
func _piece(o: Dictionary) -> String:
	return "thobe" if o["look"].has("thobe") else "top"

func _key(o: Dictionary) -> String:
	return "%s_%s" % [group(), o["id"]]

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

func _process(delta: float) -> void:
	if trying:
		spin += Input.get_axis("move_left", "move_right") * delta * 2.6
		game.player.model.rotation.y = lerp_angle(game.player.model.rotation.y, spin, minf(1.0, delta * 12.0))
		return
	if GameState.is_girl() and not GameState.head_on and not at_home():
		cover()
		game.hud.comment("You put your scarf on at the door.")

## Colours for the main piece. The first is always the one it was bought in.
const DYES := {"thobe": ["#f1ece0", "#d8c9a8", "#8f9aa3", "#8fb0a6", "#33506e", "#4b4038"],
	"top": ["#3f5d7a", "#b0473c", "#c98a2e", "#6b7f4a", "#7a5a96", "#5b6470"],
	"dress": ["#b5476a", "#33506e", "#4f7a55", "#7a5a96", "#a9835f", "#3a3d45"]}

var trying := false
var spin := 0.0
var still := false  # The list has just been laid out again: what was chosen stays on until one looks at something else.

## The wardrobe: the person turns to the room, a camera stands in front, and what is looked at is worn at once. Nothing is kept until it is chosen.
func change() -> void:
	var before := GameState.outfit
	var screen: Control = game.sheet.skins["wardrobe"]
	var p: CharacterBody3D = game.player
	var was_frozen: bool = p.frozen
	var turned: float = p.model.rotation.y
	p.set_frozen(true)
	var eye := _stand(p)
	var rows: Array = []
	var show_it := func(i: int) -> void: _try_on(rows[i])
	screen.looked.connect(show_it)
	game.sheet.skin = "wardrobe"
	trying = true
	var at := -1
	while true:
		rows.assign(_rows())
		if at < 0:
			at = maxi(0, rows.find_custom(func(r: Dictionary) -> bool: return r["worn"] and r["part"] == "outfit"))
		still = true
		set_deferred("still", false)
		var i: int = await game.sheet.open("Wardrobe", current()["line"], rows, str(at))
		if i < 0:
			break
		at = i
		_keep(rows[i])
	trying = false
	screen.looked.disconnect(show_it)
	game.sheet.skin = ""
	screen.hide()
	wear()
	if is_instance_valid(eye):
		p.get_node("SpringArm3D/Camera3D").make_current()
		eye.queue_free()
	p.model.rotation.y = turned
	p.set_frozen(was_frozen)
	if GameState.outfit != before:
		remarks = current().get("remarks", {}).duplicate()
		game.hud.show_toast(current()["line"])
	else:
		game.hud.show_toast("You close the door again.", 1.5)

func _rows() -> Array:
	var out: Array = []
	var girl := GameState.is_girl()
	for o: Dictionary in outfits[group()]:
		var look := look_of(o, true)
		out.append({"part": "outfit", "id": o["id"], "text": o["name"], "note": o["line"], "worn": o["id"] == current()["id"], "cut": "long" if girl or look.has("thobe") else "top",
			"colors": [look.get(_piece(o), "#8a8f96"), look.get("pants", "#3a3d45"), look.get("scarf", "") if girl else (look.get("head_color", look.get("kufi", "")) if look.has("head") or look.has("kufi") else "")]})
	var now := current()
	var piece := _piece(now)
	var bought := str(now["look"].get(piece, GameState.body.get("top", "")))
	var worn := str(look_of(now, true).get(piece, ""))
	var dyes: Array = DYES["dress" if girl else piece].duplicate()
	if bought != "":
		dyes.erase(bought)
		dyes.push_front(bought)
	for c: String in dyes:
		out.append({"part": "dye", "id": c, "text": "As it was bought" if c == bought else "Dyed", "note": "%s in this colour." % now["name"], "colors": [c], "worn": Color(c).is_equal_approx(Color(worn)) if worn != "" else false})
	if girl or now["look"].has("head") or now["look"].has("kufi"):
		var what := "scarf" if girl else "cap"
		out.append({"part": "head", "id": "head", "text": "Take the %s off" % what if GameState.head_on else "Put the %s on" % what, "note": "At home. You put it on at the door." if girl else "Also with %s, anywhere." % preload("res://scripts/controls.gd").named("head"), "worn": false})
	return out

func _try_on(r: Dictionary) -> void:
	if not trying or still:
		return
	var o := current()
	match r["part"]:
		"outfit":
			for x: Dictionary in outfits[group()]:
				if x["id"] == r["id"]:
					o = x
			game.player.dress(_kind(), look_of(o, true))
		"dye": game.player.dress(_kind(), look_of(o, GameState.head_on, r["id"]))
		"head": game.player.dress(_kind(), look_of(o, not GameState.head_on))

func _keep(r: Dictionary) -> void:
	match r["part"]:
		"outfit":
			GameState.outfit = r["id"]
			GameState.head_on = true
		"dye": GameState.body.get_or_add("dyes", {})[_key(current())] = r["id"]
		"head": GameState.head_on = not GameState.head_on
	game.sound.play("cloth", game.player.global_position)
	wear()

## Turns the person to where the room is widest and puts a camera there. The person stands right of the middle, beside the list.
func _stand(p: CharacterBody3D) -> Camera3D:
	var space := p.get_world_3d().direct_space_state
	var from := p.global_position + Vector3(0, p.tall * 0.62, 0)
	var way := Vector3.BACK
	var free := 0.0
	for i in 16:
		var d := Vector3.BACK.rotated(Vector3.UP, TAU * i / 16.0)
		var least := 3.0
		for side: float in [-0.35, 0.0, 0.35]:  # The camera needs some room beside it too.
			var q := PhysicsRayQueryParameters3D.create(from, from + d.rotated(Vector3.UP, side) * 3.0, 1, [p.get_rid()])
			var hit := space.intersect_ray(q)
			if hit:
				least = minf(least, from.distance_to(hit["position"]))
		if least > free:
			free = least
			way = d
	var eye := Camera3D.new()
	game.add_child(eye)
	eye.fov = 42.0 if free > 2.6 else 58.0
	var off := minf(free - 0.25, 2.75)
	eye.global_position = p.global_position + way * off + Vector3(0, p.tall * 0.62, 0)
	eye.look_at(p.global_position + Vector3(0, p.tall * 0.50, 0))
	eye.h_offset = -0.22 * off  # Moves the person to the right in the picture.
	eye.make_current()
	spin = atan2(way.x, way.z)
	p.model.rotation.y = spin
	return eye

func _input(event: InputEvent) -> void:
	if trying and event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		spin += event.relative.x * 0.01

## What this person says about the new clothes, once.
func remark(id: String) -> String:
	var said := str(remarks.get(id, ""))
	remarks.erase(id)
	return said
