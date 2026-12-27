extends SceneTree
## Works out the solid shapes of all furniture that is not yet in assets/ready/solids.json and writes them there.
## godot --headless --path godot_project -s tests/solids.gd        Env: AGAIN=1 works all of them out anew.
const Fitted := preload("res://scripts/world/fitted.gd")
const Joinery := preload("res://scripts/world/joinery.gd")

func _initialize() -> void:
	await process_frame
	if OS.get_environment("AGAIN") == "1":
		Fitted._read = true
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_solids.json"
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	var t := Time.get_ticks_msec()
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.0).timeout
	var all := {}
	if FileAccess.file_exists(Fitted.FILE) and OS.get_environment("AGAIN") != "1":
		all = JSON.parse_string(FileAccess.get_file_as_string(Fitted.FILE))
	var many := 0
	for id: String in Fitted.fresh:
		all[id] = Fitted.fresh[id]
	for id: String in all:
		many += all[id].size()
	all.sort()
	var out := FileAccess.open(Fitted.FILE, FileAccess.WRITE)
	out.store_string(JSON.stringify(all, "", true).replace("]],", "]],\n"))
	out.close()
	if OS.get_environment("AGAIN") == "1":
		var mark := FileAccess.open(Fitted.MADE_FROM, FileAccess.WRITE)
		mark.store_string(Fitted.models() + "\n")
		mark.close()
	print("SOLIDS %d new, %d in all, %.1f boxes each, city ready after %d ms" % [Fitted.fresh.size(), all.size(), many / maxf(1.0, all.size()), Time.get_ticks_msec() - t])
	quit()
