extends Node

var honor_score: float = 0.0

signal honor_changed(new_score: float)

func add_honor(delta: float) -> void:
	honor_score = clamp(honor_score + delta, -100.0, 100.0)
	emit_signal("honor_changed", honor_score)
	print("Honor changed by ", delta, ". New score: ", honor_score)
