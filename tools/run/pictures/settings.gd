extends SceneTree
## One page of the settings as on the title screen: PAGE=Credits, DOWN=pixels scrolled.

func _initialize() -> void:
	var s: Control = load("res://scripts/ui/settings.gd").new()
	root.add_child(s)
	await process_frame
	var page := OS.get_environment("PAGE")
	s.open(null, page if page != "" else "Credits")
	for i in 5:
		await process_frame
	s.scroll.scroll_vertical = int(OS.get_environment("DOWN"))
	for i in 5:
		await process_frame
	root.get_texture().get_image().save_png(OS.get_environment("OUT"))
	quit()
