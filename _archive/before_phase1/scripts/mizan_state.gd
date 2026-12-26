extends Node
## MizanState Autoload: Tracks good and bad deeds and emits balance updates.

var good_deeds: int = 0
var bad_deeds: int = 0

signal balance_changed(good: int, bad: int)
signal choice_recorded(label: String, is_good: bool)

func _ready() -> void:
	print("MizanState initialized. Good deeds: %d, Bad deeds: %d" % [good_deeds, bad_deeds])

func record_choice(label: String, is_good: bool) -> void:
	if is_good:
		good_deeds += 1
		print("[MIZAN STATE] Recorded Good Deed: ", label)
		if HonorManager:
			HonorManager.add_honor(10.0)
	else:
		bad_deeds += 1
		print("[MIZAN STATE] Recorded Bad Deed / Choice: ", label)
		if HonorManager:
			HonorManager.add_honor(-10.0)
			
	emit_signal("balance_changed", good_deeds, bad_deeds)
	emit_signal("choice_recorded", label, is_good)
