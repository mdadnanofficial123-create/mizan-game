extends SceneTree
## What people say aloud, and what a computer voice must never say. Runs headless.
## With a window and SPEAK=1 it also tries the voices of this computer, without sound.

const Speech := preload("res://scripts/speech.gd")
var bad := 0

func check(ok: bool, what: String) -> void:
	print("PASS  " if ok else "FAIL  ", what)
	if not ok:
		bad += 1

func _initialize() -> void:
	await process_frame
	check(Speech.words("A nurse", "\"Sit on the stool.\" She waits. \"This will sting.\"") == "Sit on the stool. This will sting.", "only the words in quotation marks are spoken")
	check(Speech.words("Bench", "It is quiet here.") == "", "the storyteller stays silent")
	check(Speech.words("Bakr", "You say \"Salam\". \"Welcome!\"") == "Welcome!", "your own words are not spoken")
	for t: String in ["\"بِسْمِ اللَّهِ\"", "\"Listen to this verse: And speak to people good words.\"", "\"The Prophet, peace be upon him, taught us this.\"", "\"Indeed to Allah we belong, and to Him we return.\""]:
		check(Speech.words("Imam", t) == "", "never spoken by a computer: %s" % t.left(40))
	check(Speech.words("Bakr", "\"Open to the end") != "", "a missing quotation mark does no harm")
	check(Speech.manner("A police officer", "She leans down. \"Do you know why?\"", null)["female"], "she has a woman's voice")
	check(not Speech.manner("Rafiq", "He sighs. \"No.\" She laughs.", null)["female"], "he has a man's voice")
	check(Speech.manner("A little boy", "\"My ball!\"", null)["pitch"] > 1.3, "children have high voices")
	var own := {}
	for who: String in ["Bakr", "Yusuf", "Rafiq", "Omar", "Salim", "Harun", "Idris", "Tariq"]:
		own[Speech.manner(who, "", null)["pitch"]] = true
	check(own.size() >= 4 and Speech.manner("Bakr", "\"a\"", null) == Speech.manner("Bakr", "\"b\"", null), "voices differ, and everybody keeps their own (%d of 8)" % own.size())
	if OS.has_environment("SPEAK"):
		var voices := [Speech._voice(false), Speech._voice(true)]
		print("VOICES ", voices)
		check(voices[0] != "" and voices[1] != "" and voices[0] != voices[1], "this computer has a man's and a woman's voice")
		DisplayServer.tts_speak("One two three four five six seven", voices[0], 0, 0.9, 1.0)
		await create_timer(0.6).timeout
		check(DisplayServer.tts_is_speaking(), "it speaks")
		DisplayServer.tts_stop()
		await create_timer(0.3).timeout
		check(not DisplayServer.tts_is_speaking(), "it stops at once")
	quit(1 if bad > 0 else 0)
