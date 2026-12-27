class_name ReleaseSessionService
extends Node
## Temporary session routing and versioned deterministic saves.
const SAVE_PATH := "user://partie_v1.save"
## Written automatically at the start of every hero turn; WEITERSPIELEN takes the newer
## of this and the manual save. A finished match removes it.
const AUTOSAVE_PATH := "user://autosave_v1.save"
## Where the two saves go (tests point them elsewhere, never at a player's saves).
var save_path := SAVE_PATH
var autosave_path := AUTOSAVE_PATH
const AUDIO_CONFIG := "user://sound_settings.cfg"
var next_gauntlet: Dictionary = {}
var open_gauntlet := false
## The same for the Phoenix Five campaign (phoenix_campaign.gd).
var next_phoenix: Dictionary = {}
var open_phoenix := false
var restart_challenges := {}
var restart_campaign: Dictionary = {}
var restart_ids: Array = []
var restart_villain := ""
var restart_training := false
var restart_solo := false
var restart_location_pool: Array = []
var training_replay: Dictionary = {}
## Training tables before a villain change ({seed, scenario, journal}); undo returns to them.
var training_epochs: Array = []
## Training room drawer to reopen after the table was rebuilt (TrainingRoom.state()).
var training_panel: Dictionary = {}
var resume_error := ""
## Replay viewer: {"seed", "scenario", "journal", "position"}; empty when not watching.
var watch: Dictionary = {}
var resume_requested := false
var sound_volume := 0.35
var _sounds: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
const FILES := ["rescue", "turn", "card_flip", "card_swish", "card_set", "pawn_lift", "pawn_set", "symbol_set", "plan_slam", "turn_crash", "glass_break", "dock_tick", "dock_press", "dock_open"]
## Enough for several actions at once, so that none cuts off the sound of another.
const VOICES := 10
var _voice := 0
var _punches: Array[AudioStream] = []
var _last_punch := -1
var _retired_texture_requests: Array[String] = []

func retire_texture_request(path: String) -> void:
	_retired_texture_requests.append(path)

func _process(_delta: float) -> void:
	for path in _retired_texture_requests.duplicate():
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			ResourceLoader.load_threaded_get(path)
		_retired_texture_requests.erase(path)


func _ready() -> void:
	var config := ConfigFile.new()
	if config.load(AUDIO_CONFIG) == OK:
		sound_volume = clampf(float(config.get_value("audio", "effects", 0.35)), 0.0, 1.0)
	if DisplayServer.get_name() == "headless":
		return
	if not SecondWindow.is_this():
		preload("res://scripts/view/display_preferences.gd").restore(get_tree().root)
	for i in VOICES:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)
	for key in ["card", "hit", "rescue", "bam", "mission", "click", "whoosh"]:
		_sounds[key] = _make_sound(key)
	_load_punches()
	_load_action_sounds()

func set_sound_volume(value: float) -> void:
	sound_volume = clampf(value, 0.0, 1.0)
	var config := ConfigFile.new()
	config.set_value("audio", "effects", sound_volume)
	if config.save(AUDIO_CONFIG) != OK:
		push_warning("Soundeffektlautstärke konnte nicht gespeichert werden.")
	for player in _players:
		player.volume_db = -80.0 if sound_volume <= 0.0 else linear_to_db(sound_volume) - 8.0
		if sound_volume <= 0.0:
			player.stop()
	sound("click")

## offset_db: quieter (negative) or louder than the common effect level.
## `pitch` also changes the length: below 1 deeper and longer.
func sound(key: String, offset_db := 0.0, pitch := 1.0) -> void:
	if _players.is_empty() or sound_volume <= 0.0 or not _sounds.has(key):
		return
	var player := _players[_voice]
	_voice = (_voice + 1) % _players.size()
	player.stream = _sounds[key]
	player.volume_db = linear_to_db(sound_volume) - 8.0 + offset_db
	player.pitch_scale = pitch
	player.play()

func _load_punches() -> void:
	_punches.clear()
	_last_punch = -1
	for i in range(1,4):
		for base in ["user://custom_assets","res://assets/audio"]:
			var path := "%s/punch_%d.mp3" % [base,i]
			var clip: AudioStream
			if base.begins_with("res://") and ResourceLoader.exists(path):
				clip = load(path) as AudioStream
			elif FileAccess.file_exists(path):
				var mp3 := AudioStreamMP3.new()
				mp3.data = FileAccess.get_file_as_bytes(path)
				clip = mp3
			if clip != null:
				_punches.append(clip)
				break

## Sounds kept as files. The computed placeholders come from tools/make_sounds.py; a
## recording under the same name (mp3, ogg or wav) takes their place.
func _load_action_sounds() -> void:
	for key: String in FILES:
		for ending: String in ["mp3","ogg","wav"]:
			var path := "res://assets/audio/%s.%s" % [key,ending]
			var clip := load(path) as AudioStream if ResourceLoader.exists(path) else null
			if clip != null:
				_sounds[key] = clip
				break

func punch() -> void:
	if _punches.is_empty():
		sound("hit")
		return
	var choices: Array[int] = []
	for i in _punches.size():
		if i != _last_punch or _punches.size() == 1:
			choices.append(i)
	_last_punch = int(choices.pick_random())
	_sounds["punch"] = _punches[_last_punch]
	sound("punch")

func on_log(line: String) -> void:
	if "Mission erfuellt" in line:
		sound("mission")
	elif "BAM!" in line:
		# The blow (BamBlow) makes its own noise, in the impact.
		if not WipSettings.enabled(WipSettings.BAM_BLOW):
			sound("bam")
	elif "gerettet." in line:
		sound("rescue")
	elif " spielt " in line:
		if not _thrown(line):
			sound("card")

## Is this about a card that is thrown and heard where it lands (PlayedCard, PlanSlam)?
func _thrown(line: String) -> bool:
	if "Schurkenzug:" in line:
		return WipSettings.enabled(WipSettings.PLAN_SLAM)
	if "zusätzlichen Masterplan" in line:
		return false
	return WipSettings.enabled(WipSettings.STORY_PLAY) and WipSettings.enabled(WipSettings.PLAY_ANIMATION)

func _make_sound(key: String) -> AudioStreamWAV:
	var rate := 22050
	var duration := 0.16
	var base := 420.0
	match key:
		"hit":
			base = 150.0
		"bam":
			base = 88.0
			duration = 0.27
		"rescue":
			base = 660.0
		"mission":
			base = 523.0
			duration = 0.42
		"card":
			base = 310.0
		"click":
			base = 520.0
			duration = 0.07
		"whoosh":
			base = 880.0
			duration = 0.2
	var samples := PackedByteArray()
	var n := int(rate * duration)
	samples.resize(n * 2)
	for i in n:
		var t := float(i) / rate
		var f := base * (1.0 + floorf(t / 0.12) * 0.25) if key == "mission" else base * (1.0 - 0.55 * t / duration)
		var env := minf(t / 0.008, 1.0) * pow(1.0 - t / duration, 2.0)
		var v := sin(TAU * f * t) + 0.25 * sin(TAU * f * 2.0 * t)
		if key == "whoosh":
			# A soft air sweep: a falling tone blurred by a fixed pseudo-noise.
			env = sin(PI * t / duration) * 0.55
			v = sin(TAU * f * t * 0.5 + 6.0 * sin(TAU * 37.0 * t)) * (0.6 + 0.4 * sin(TAU * 1731.0 * t * t))
		samples.encode_s16(i * 2, int(clampf(v * env * 10000.0, -32767, 32767)))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.data = samples
	return stream

func has_save() -> bool:
	return FileAccess.file_exists(save_path) or FileAccess.file_exists(autosave_path)

func save_game(game: GameController) -> bool:
	return _write(game, save_path)

## The automatic save; the caller picks a stable moment (start of a hero turn).
func autosave(game: GameController) -> bool:
	return _write(game, autosave_path)

func clear_autosave() -> void:
	if FileAccess.file_exists(autosave_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(autosave_path))

func _write(game: GameController, path: String) -> bool:
	if game.is_busy() or game.training_mode():
		return false
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return false
	# Version 2 adds the full state (StateCodec): a later version that replays the
	# journal differently continues from it instead of discarding the save.
	file.store_var({"version": 2, "seed": game.initial_seed, "scenario": game.scenario.duplicate(true), "journal": game.journal.duplicate(true), "log": game.log_lines.duplicate(), "elapsed_ms": game.elapsed_ms(), "bot_moves": game.bot_moves, "state": StateCodec.encode(game)}, false)
	file.close()
	return DirAccess.rename_absolute(path + ".tmp", path) == OK

## The newer of the manual save and the autosave.
func load_save() -> Dictionary:
	var paths: Array = [save_path, autosave_path].filter(func(p: String) -> bool: return FileAccess.file_exists(p))
	paths.sort_custom(func(a: String, b: String) -> bool: return FileAccess.get_modified_time(a) > FileAccess.get_modified_time(b))
	for path: String in paths:
		var data := _read(path)
		if not data.is_empty():
			return data
	return {}

func _read(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var data = file.get_var(false)
	return data if data is Dictionary and int(data.get("version", 0)) in [1, 2] and data.get("scenario") is Dictionary and data.get("journal") is Array and data.has("seed") else {}


static func lookup(node: Node) -> ReleaseSessionService:
	var service := node.get_node_or_null("/root/ReleaseSession") as ReleaseSessionService
	if service == null and node.get_parent() != null:
		service = node.get_parent().get_node_or_null("ReleaseSession") as ReleaseSessionService
	return service
