extends Node
## Gives people a voice. What stands between quotation marks in a conversation is spoken aloud by the voices of the
## computer the game runs on. Each person keeps a pitch and pace of their own.
## Qur'an, hadith, prayers and anything in Arabic letters are never spoken here: they need real recordings.
## Later, recordings or better voices can take the place of `_utter` without touching the rest.

const Names := preload("res://scripts/names.gd")
const Options := preload("res://scripts/options.gd")
const Look := preload("res://scripts/world/character_look.gd")
## Words a computer must not recite.
const SACRED := ["qur'an", "quran", "surah", "ayah", " verse", "hadith", "prophet", "messenger of allah", "allah says", "recite", "supplication", "bismillah", "shahada", "to allah we belong"]
## How an English voice comes closest to Arabic greetings and names.
const SOUNDS_LIKE := {"wa alaykumu s-salam": "wa alaikum assalaam", "as-salamu alaykum": "assalaamu alaikum", "in sha' allah": "in shaa allah", "in sha allah": "in shaa allah", "alhamdulillah": "al-hum-doo-lillaah", "ma sha allah": "maa shaa allah", "jazak allahu khayran": "jazaak allahu khairan", "ustadh": "oostaaz", "hajj ": "haaj ", "fajr": "fudger", "dhuhr": "zuhur", "dua": "doo-aa"}
const HERS := ["she", "her", "nurse", "mother", "grandmother", "sister", "aunt", "woman", "girl", "lady", "umm", "daughter", "wife"]
const YOUNG := ["boy", "girl", "child", "little"]

static var _voices := {}

var game: Node3D
var speaker: Node3D
var saying := false

func _ready() -> void:
	add_to_group("speech")
	process_mode = Node.PROCESS_MODE_ALWAYS

func _exit_tree() -> void:
	hush()

## What is said aloud: only the words in quotation marks, and nothing the player says or a computer must not recite.
static func words(heading: String, text: String) -> String:
	var low := (heading + " " + text).to_lower()
	for w: String in SACRED:
		if low.contains(w):
			return ""
	for i in text.length():
		var c := text.unicode_at(i)
		if c >= 0x600 and c <= 0x6FF or c >= 0xFB50 and c <= 0xFEFC:
			return ""
	var parts := text.split("\"")
	var out := PackedStringArray()
	for i in range(1, parts.size(), 2):
		var before := parts[i - 1].strip_edges().to_lower()
		if before.ends_with("you say,") or before.ends_with("you say:") or before.ends_with("you say") or before.contains("writing") or before.contains("on it"):
			continue
		out.append(parts[i].strip_edges())
	var said := " ".join(out)
	for k: String in SOUNDS_LIKE:
		said = said.replacen(k, SOUNDS_LIKE[k])
	return said

## Voice of a person: woman or man, pitch and pace. `n` may be null, then the texts tell who it is.
static func manner(heading: String, text: String, n: Node3D) -> Dictionary:
	var female := false
	var kind := "adult"
	if n:
		female = bool(n.get_meta("female", false))
		kind = str(n.model.get_meta("kind", "adult"))
	else:
		var narration := ""
		var parts := text.split("\"")
		for i in range(0, parts.size(), 2):
			narration += " " + parts[i]
		var all := (heading + narration).to_lower().replace(",", " ").replace(".", " ").replace(":", " ").split(" ", false)
		for w: String in all:
			if w in HERS:
				female = true
				break
			if w in ["he", "his", "him"]:
				break
		if Array(heading.to_lower().split(" ")).any(func(w: String) -> bool: return w in YOUNG):
			kind = "child"
		elif heading.to_lower().contains("old") or heading.to_lower().contains("grand") or heading.begins_with("Hajj"):
			kind = "elder"
	var own := absi(hash(str(n.get_meta("key")) if n and n.has_meta("key") else heading.get_slice(",", 0)))
	var pitch: float = {"child": 1.45, "elder": 0.84, "young_adult": 1.06}.get(kind, 0.96) + (own % 9 - 4) * 0.022
	var rate: float = {"child": 1.1, "elder": 0.84}.get(kind, 0.98) + (own / 9 % 5 - 2) * 0.03
	return {"female": female or kind == "child", "pitch": pitch, "rate": rate}

## Called by the dialogue when a line appears.
func line(heading: String, text: String) -> void:
	hush()
	if not Options.on("voices"):
		return
	var said := words(heading, text)
	if said == "":
		return
	speaker = _who(heading)
	var m := manner(heading, text, speaker)
	if speaker:
		Look.talk(speaker.model, true)
	saying = true
	_utter(said, m)

## Whether a voice is heard now. The city lowers itself for it.
func sounding() -> bool:
	return saying and (DisplayServer.get_name() == "headless" or DisplayServer.tts_is_speaking())

func hush() -> void:
	saying = false
	if DisplayServer.get_name() != "headless" and DisplayServer.tts_is_speaking():
		DisplayServer.tts_stop()
	if is_instance_valid(speaker):
		Look.talk(speaker.model, false)
	speaker = null

func _process(_delta: float) -> void:
	# The mouth closes when the last word has been said.
	if is_instance_valid(speaker) and Engine.get_process_frames() % 12 == 0 and DisplayServer.get_name() != "headless" and not DisplayServer.tts_is_speaking():
		Look.talk(speaker.model, false)
		speaker = null

## The person named in the heading, if there is one close by.
func _who(heading: String) -> Node3D:
	if game == null or game.crowd == null:
		return null
	var best: Node3D = null
	var near := 9.0
	for n: Node3D in game.crowd.everyone():
		if not is_instance_valid(n) or not n.visible:
			continue
		var named: String = Names.head(n) if n.has_meta("who") or "data" in n else ""
		var d: float = n.global_position.distance_to(game.player.global_position)
		if d < near and named != "" and (named == heading or named.get_slice(",", 0) == heading.get_slice(",", 0)):
			best = n
			near = d
	return best

func _utter(said: String, m: Dictionary) -> void:
	if DisplayServer.get_name() == "headless" or not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		return
	var voice := _voice(m["female"])
	if voice != "":
		var loud: float = float(Options.volumes.get("Master", 0.8)) * Options.value("voice")
		DisplayServer.tts_speak(said, voice, roundi(clampf(loud, 0.0, 1.0) * 100.0), m["pitch"], m["rate"])

## An English voice of this computer. Windows does not say which are women, so the names decide.
static func _voice(female: bool) -> String:
	if _voices.has(female):
		return _voices[female]
	var all := DisplayServer.tts_get_voices()
	var english := all.filter(func(v: Dictionary) -> bool: return str(v["language"]).to_lower().begins_with("en"))
	var hers := ["zira", "hazel", "susan", "heera", "catherine", "linda", "eva", "jenny", "aria", "sonia", "samantha", "victoria", "karen", "moira", "female"]
	var fit := english.filter(func(v: Dictionary) -> bool: return hers.any(func(h: String) -> bool: return str(v["name"]).to_lower().contains(h)) == female)
	var from: Array = fit if fit.size() > 0 else english
	_voices[female] = str(from[0]["id"]) if from.size() > 0 else ""
	return _voices[female]
