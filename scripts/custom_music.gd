extends Node

signal track_changed(track_name: String)
## Local map playlists. Future maps call MusicManager.set_map("New York"), etc.
const DEFAULT_MAP := "Standard"
const EXTENSIONS := ["mp3", "ogg", "wav"]
const MAX_FILE_BYTES := 256 * 1024 * 1024
const MUSIC_SETTINGS_PATH := "user://music_settings.cfg"
var music_volume := 20.0
var active_map := DEFAULT_MAP
var _player: AudioStreamPlayer
var _last_track := ""
var _idle_snapshot: Array[String] = []
var _playlist: Array[String] = []
var _known_tracks: Array[String] = []
var _map_started := false
var _shuffle_rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player = AudioStreamPlayer.new()
	var config := ConfigFile.new()
	if config.load(MUSIC_SETTINGS_PATH) == OK:
		music_volume = clampf(float(config.get_value("music", "volume", 20.0)), 0.0, 100.0)
	_apply_volume()
	add_child(_player)
	_player.finished.connect(_play_next)
	var timer := Timer.new()
	timer.wait_time = 5.0
	timer.timeout.connect(_check_idle)
	add_child(timer)
	timer.start()
	_shuffle_rng.randomize()
	DirAccess.make_dir_recursive_absolute(map_folder())


func _apply_volume() -> void:
	if _player != null:
		_player.volume_db = -80.0 if music_volume <= 0.0 else linear_to_db(music_volume / 100.0)


func set_music_volume(percent: float) -> void:
	music_volume = clampf(percent, 0.0, 100.0)
	_apply_volume()
	var config := ConfigFile.new()
	config.set_value("music", "volume", music_volume)
	if config.save(MUSIC_SETTINGS_PATH) != OK:
		push_warning("Could not save music volume.")


func current_track_name() -> String:
	if _player == null or _player.stream == null:
		return ""
	return _last_track.get_basename()


func skip_track() -> void:
	if _player == null or not _map_started:
		return
	_player.stop()
	_play_next()


func open_music_folder() -> Error:
	var err := DirAccess.make_dir_recursive_absolute(map_folder())
	if err != OK:
		return err
	return OS.shell_open(map_folder())


func music_root() -> String:
	var base := OS.get_data_dir()
	if OS.get_name() == "Windows":
		var roaming := OS.get_environment("APPDATA")
		if not roaming.is_empty():
			base = roaming
	if base.is_empty():
		base = OS.get_user_data_dir()
	return base.path_join("Marvel United").path_join("Custom Music").path_join("Maps")


func map_folder() -> String:
	return music_root().path_join(active_map)


func set_map(map_name: String) -> void:
	# Map names must be a single directory component.
	var clean := map_name.strip_edges().validate_filename()
	if clean.is_empty() or clean == "." or clean == "..":
		clean = DEFAULT_MAP
	if clean != active_map:
		_last_track = ""
	active_map = clean
	_map_started = true
	_player.stop()
	_player.stream = null
	_playlist.clear()
	_known_tracks.clear()
	_idle_snapshot.clear()
	var err := DirAccess.make_dir_recursive_absolute(map_folder())
	if err != OK:
		push_warning("Could not create custom music folder: " + map_folder())
		return
	_play_next()


func stop_map() -> void:
	_map_started = false
	if _player != null:
		_player.stop()
		_player.stream = null
	_playlist.clear()
	_known_tracks.clear()
	_idle_snapshot.clear()
	track_changed.emit("")


func _tracks() -> Array[String]:
	var tracks: Array[String] = []
	var directory := DirAccess.open(map_folder())
	if directory == null:
		return tracks
	for name in directory.get_files():
		if name.get_extension().to_lower() in EXTENSIONS:
			tracks.append(name)
	tracks.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
	return tracks


func _check_idle() -> void:
	if not _map_started or _player.playing:
		return
	var tracks := _tracks()
	# Retry newly added or replaced files, but do not spam errors for bad files.
	var snapshot: Array[String] = []
	for track in tracks:
		snapshot.append(track + ":" + str(FileAccess.get_modified_time(map_folder().path_join(track))))
	if snapshot != _idle_snapshot:
		_play_next()


## Shuffle a complete round without immediately replaying the previous track.
func _shuffle_round(tracks: Array[String], previous: String) -> Array[String]:
	var shuffled: Array[String] = tracks.duplicate()
	for i in range(shuffled.size() - 1, 0, -1):
		var j := _shuffle_rng.randi_range(0, i)
		var tmp := shuffled[i]
		shuffled[i] = shuffled[j]
		shuffled[j] = tmp
	if shuffled.size() > 1 and shuffled[0] == previous:
		var j := _shuffle_rng.randi_range(1, shuffled.size() - 1)
		shuffled[0] = shuffled[j]
		shuffled[j] = previous
	return shuffled


func _play_next() -> void:
	if not _map_started:
		return
	var tracks := _tracks()
	_idle_snapshot.clear()
	for track in tracks:
		_idle_snapshot.append(track + ":" + str(FileAccess.get_modified_time(map_folder().path_join(track))))
	if tracks.is_empty():
		_playlist.clear()
		_known_tracks.clear()
		_player.stream = null
		_last_track = ""
		track_changed.emit("")
		return
	# Keep the rest of the shuffled round, but account for added/deleted files.
	var remaining: Array[String] = []
	for track in _playlist:
		if track in tracks:
			remaining.append(track)
	for track in tracks:
		if track not in _known_tracks:
			remaining.insert(_shuffle_rng.randi_range(0, remaining.size()), track)
	_playlist = remaining
	_known_tracks = tracks.duplicate()
	var attempted: Dictionary = {}
	var refilled := false
	while attempted.size() < tracks.size():
		if _playlist.is_empty():
			if refilled:
				break
			_playlist = _shuffle_round(tracks, _last_track)
			refilled = true
		if _playlist.is_empty():
			break
		# Newly inserted files must not create an immediate repeat either.
		if _playlist.size() > 1 and _playlist[0] == _last_track:
			var tmp := _playlist[0]
			_playlist[0] = _playlist[1]
			_playlist[1] = tmp
		var track: String = _playlist.pop_front()
		if attempted.has(track):
			continue
		attempted[track] = true
		var stream := _load_track(map_folder().path_join(track))
		if stream == null:
			push_warning("Skipping unsupported or unreadable music file: " + track)
			continue
		_last_track = track
		_player.stream = stream
		_player.play()
		track_changed.emit(current_track_name())
		return
	_player.stream = null
	track_changed.emit("")


func _load_track(path: String) -> AudioStream:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() <= 0 or file.get_length() > MAX_FILE_BYTES:
		return null
	match path.get_extension().to_lower():
		"ogg":
			var ogg := AudioStreamOggVorbis.load_from_file(path)
			if ogg != null:
				ogg.loop = false
			return ogg
		"mp3":
			var mp3 := AudioStreamMP3.new()
			mp3.data = file.get_buffer(file.get_length())
			mp3.loop = false
			if mp3.get_length() <= 0.0:
				return null
			return mp3
		"wav":
			return _load_wav(file.get_buffer(file.get_length()))
	return null


# Godot 4.3 has no AudioStreamWAV.load_from_file. Read RIFF chunks, supporting
# mono/stereo integer PCM (8/16/24/32-bit) and 32-bit IEEE float WAV.
func _load_wav(bytes: PackedByteArray) -> AudioStreamWAV:
	if bytes.size() < 12 or bytes.slice(0, 4).get_string_from_ascii() != "RIFF" or bytes.slice(8, 12).get_string_from_ascii() != "WAVE":
		return null
	var limit := mini(bytes.size(), 8 + bytes.decode_u32(4))
	var pos := 12
	var encoding := 0
	var channels := 0
	var rate := 0
	var bits := 0
	var align := 0
	var data_start := -1
	var data_size := 0
	while pos + 8 <= limit:
		var tag := bytes.slice(pos, pos + 4).get_string_from_ascii()
		var size := bytes.decode_u32(pos + 4)
		var body := pos + 8
		if size > limit - body:
			return null
		if tag == "fmt " and size >= 16:
			encoding = bytes.decode_u16(body)
			channels = bytes.decode_u16(body + 2)
			rate = bytes.decode_u32(body + 4)
			align = bytes.decode_u16(body + 12)
			bits = bytes.decode_u16(body + 14)
			if encoding == 65534 and size >= 40 and bytes.decode_u16(body + 16) >= 22:
				# WAVE_FORMAT_EXTENSIBLE, PCM or IEEE-float subformat GUID.
				var guid := bytes.slice(body + 24, body + 40)
				var tail := PackedByteArray([0, 0, 16, 0, 128, 0, 0, 170, 0, 56, 155, 113])
				if guid.slice(4, 16) != tail:
					return null
				encoding = guid.decode_u32(0)
		elif tag == "data" and data_start < 0:
			data_start = body
			data_size = size
		pos = body + size + (size & 1)
	if data_start < 0 or channels not in [1, 2] or rate < 1 or rate > 384000:
		return null
	if not ((encoding == 1 and bits in [8, 16, 24, 32]) or (encoding == 3 and bits == 32)):
		return null
	var width := bits >> 3
	if align != channels * width or data_size < align or data_size % align != 0:
		return null
	var pcm := bytes.slice(data_start, data_start + data_size)
	var wav := AudioStreamWAV.new()
	wav.mix_rate = rate
	wav.stereo = channels == 2
	wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	if bits == 8:
		# WAV PCM8 is unsigned, Godot PCM8 is signed.
		for i in pcm.size():
			pcm[i] = pcm[i] ^ 128
		wav.format = AudioStreamWAV.FORMAT_8_BITS
		wav.data = pcm
		return wav
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	if bits == 16:
		wav.data = pcm
		return wav
	# Convert high bit depths to signed 16-bit PCM for Godot 4.3.
	var samples := pcm.size() / width
	var converted := PackedByteArray()
	converted.resize(samples * 2)
	for i in samples:
		var offset := i * width
		var sample := 0
		if encoding == 3:
			var value := pcm.decode_float(offset)
			if not is_nan(value) and not is_inf(value):
				sample = clampi(roundi(clampf(value, -1.0, 1.0) * 32768.0), -32768, 32767)
		elif bits == 24:
			sample = pcm.decode_s16(offset + 1)
		else:
			sample = pcm.decode_s32(offset) >> 16
		converted.encode_s16(i * 2, sample)
	wav.data = converted
	return wav
