extends Node
## MizanState autoload: counts good and bad deeds and passes their weight to HonorManager.

var good_deeds: int = 0
var bad_deeds: int = 0

signal balance_changed(good: int, bad: int)
signal choice_recorded(label: String, is_good: bool)

func record_choice(label: String, is_good: bool, weight := 0.0) -> void:
	if is_good:
		good_deeds += 1
	else:
		bad_deeds += 1
	HonorManager.add_honor(weight if weight != 0.0 else (10.0 if is_good else -10.0))
	balance_changed.emit(good_deeds, bad_deeds)
	choice_recorded.emit(label, is_good)
