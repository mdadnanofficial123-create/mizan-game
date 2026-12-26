extends RefCounted
## Teaches an ordered sequence (wudu, Al-Fatihah) by asking for each next step.
## A wrong answer costs nothing: this is learning.

const Style := preload("res://scripts/ui/style.gd")

static func run(popup: Control, id: String) -> void:
	var data: Dictionary = GameState.lessons[id]
	var steps: Array = data["steps"]
	await popup.ask(data["title"], "We begin with:\n\n" + str(steps[0]), ["Go on"])
	for i in range(1, steps.size()):
		var note := ""
		while true:
			var pool := steps.slice(i + 1)
			pool.shuffle()
			var options: Array = pool.slice(0, 2)
			if options.size() < 2:
				options.append(steps[i - 1])
			if options.size() < 2:
				options.append(steps[i - 2])
			options.append(steps[i])
			options.shuffle()
			var pick: int = await popup.ask("%s  (%d of %d)" % [data["title"], i + 1, steps.size()],
				note + "Last: " + str(steps[i - 1]) + "\n\n" + str(data["ask"]), options)
			if options[pick] == steps[i]:
				break
			note = "Not that one yet. Take your time.\n\n"
	await popup.ask(data["title"], data["done"], ["Alhamdulillah"])
