extends Node
## Holds the Deen score, from -100 to +100.

var honor_score: float = 0.0

signal honor_changed(new_score: float)

func add_honor(delta: float) -> void:
	honor_score = clampf(honor_score + delta, -100.0, 100.0)
	honor_changed.emit(honor_score)
