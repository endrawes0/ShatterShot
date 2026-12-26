extends Node

const MUSIC: MusicConfig = preload("res://data/music.tres")
const PHASE_FADE: float = 0.20
const BOUNCE_BASE_FREQ: float = 200.0
const BOUNCE_FREQ_VARIANCE: float = 20.0
const BOSS_DROP_FREQ_START: float = 60.0
const BOSS_DROP_FREQ_END: float = 20.0
const MUSIC_ATTENUATION: float = 0.5

var _music_players: Dictionary[String, AudioStreamPlayer] = {}
var _music_tweens: Dictionary[String, Tween] = {}
var _active_key: String = ""
var _active_track: MusicTrackConfig
var _settings_audio_master: float = 1.0
var _settings_audio_music: float = 1.0
var _settings_audio_sfx: float = 1.0
static var _bounce_stream: AudioStreamWAV = null
static var _boss_drop_stream: AudioStreamWAV = null

var impacts: ImpactAudio = ImpactAudio.new()

func _ready() -> void:
	# Godot 4.5 polls PulseAudio for changes to "Default" while holding the mixer lock.
	# Pin WSLg's sole output so a stalled server can't block gameplay or shutdown.
	if OS.get_environment("PULSE_SERVER") == "unix:/mnt/wslg/PulseServer" and AudioServer.get_driver_name() == "PulseAudio":
		var devices: PackedStringArray = AudioServer.get_output_device_list()
		if devices.size() == 2 and devices[0] == "Default":
			AudioServer.output_device = devices[1]
	_ensure_audio_buses()
	add_child(impacts)

func set_audio_levels(master: float, music: float, sfx: float) -> void:
	_settings_audio_master = clampf(master, 0.0, 1.0)
	_settings_audio_music = clampf(music, 0.0, 1.0)
	_settings_audio_sfx = clampf(sfx, 0.0, 1.0)
	_apply_audio_settings()

func get_audio_master() -> float:
	return _settings_audio_master

func get_audio_music() -> float:
	return _settings_audio_music

func get_audio_sfx() -> float:
	return _settings_audio_sfx

func play_music(room: String, planning: bool = false) -> void:
	var track: MusicTrackConfig = MUSIC.tracks.get(room)
	if track == null or track.stream == null:
		push_error("Missing soundtrack entry for " + room)
		return
	var quiet: bool = planning and track.planning != null
	var key: String = room + "_planning" if quiet else room
	var player: AudioStreamPlayer = _ensure_music_player(key, track.planning if quiet else track.stream)
	if key == _active_key and player.playing:
		return

	# Each encounter has two arrangements with identical bar lines and loop
	# lengths. Carry the playhead across a phase change, even between volleys.
	var same_room: bool = track == _active_track
	var offset: float = 0.0
	if _active_track != null:
		var previous: AudioStreamPlayer = _music_players[_active_key]
		if same_room and previous.playing:
			offset = fposmod(previous.get_playback_position(), player.stream.get_length())
		_fade_music(_active_key, false, PHASE_FADE if same_room else _active_track.fade_out)
	_active_track = track
	_active_key = key
	if not player.playing:
		player.volume_linear = 0.0001
		player.play(offset)
	_fade_music(key, true, PHASE_FADE if same_room else track.fade_in)

func stop_all_music() -> void:
	_active_key = ""
	_active_track = null
	for key: String in _music_players:
		_kill_music_tween(key)
		_music_players[key].stop()

func play_bounce_sfx(player: AudioStreamPlayer) -> void:
	if player == null:
		return
	_ensure_bounce_stream()
	if player.stream == null:
		player.stream = _bounce_stream
	var min_ratio: float = (BOUNCE_BASE_FREQ - BOUNCE_FREQ_VARIANCE) / BOUNCE_BASE_FREQ
	var max_ratio: float = (BOUNCE_BASE_FREQ + BOUNCE_FREQ_VARIANCE) / BOUNCE_BASE_FREQ
	player.pitch_scale = randf_range(min_ratio, max_ratio)
	player.play()

func play_boss_drop_sfx(player: AudioStreamPlayer) -> void:
	if player == null:
		return
	_ensure_boss_drop_stream()
	if player.stream == null:
		player.stream = _boss_drop_stream
	player.play()

func _ensure_audio_buses() -> void:
	_ensure_audio_bus("Music")
	_ensure_audio_bus("SFX")

func _ensure_audio_bus(bus_name: String) -> void:
	var index: int = AudioServer.get_bus_index(bus_name)
	if index != -1:
		return
	AudioServer.add_bus(AudioServer.get_bus_count())
	index = AudioServer.get_bus_count() - 1
	AudioServer.set_bus_name(index, bus_name)
	AudioServer.set_bus_send(index, "Master")

func _ensure_music_player(key: String, stream: AudioStream) -> AudioStreamPlayer:
	if _music_players.has(key):
		return _music_players[key]
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	player.stream = stream
	player.bus = "Music"
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	if stream is AudioStreamOggVorbis:
		stream.loop = true
	elif stream is AudioStreamWAV:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	player.finished.connect(_on_music_finished.bind(key))
	add_child(player)
	_music_players[key] = player
	return player

func _on_music_finished(key: String) -> void:
	if key == _active_key:
		_music_players[key].play()

func _fade_music(key: String, rising: bool, seconds: float) -> void:
	_kill_music_tween(key)
	var player: AudioStreamPlayer = _music_players[key]
	var tween: Tween = create_tween()
	# Fade amplitude so the midpoint stays audible through short transitions.
	tween.tween_property(player, "volume_linear", 1.0 if rising else 0.0001, seconds)
	if not rising:
		tween.tween_callback(player.stop)
	_music_tweens[key] = tween

func _kill_music_tween(key: String) -> void:
	var tween: Tween = _music_tweens.get(key)
	if tween and tween.is_valid():
		tween.kill()
	_music_tweens.erase(key)

func _apply_audio_settings() -> void:
	_apply_bus_volume("Master", _settings_audio_master)
	_apply_bus_volume("Music", _settings_audio_music * MUSIC_ATTENUATION)
	_apply_bus_volume("SFX", _settings_audio_sfx)

func _apply_bus_volume(bus_name: String, value: float) -> void:
	var index: int = AudioServer.get_bus_index(bus_name)
	if index == -1:
		return
	var db: float = -80.0 if value <= 0.0 else linear_to_db(value)
	AudioServer.set_bus_volume_db(index, db)

func _ensure_bounce_stream() -> void:
	if _bounce_stream != null:
		return
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.stereo = false
	stream.mix_rate = 22050
	var freq: float = BOUNCE_BASE_FREQ
	var duration: float = 0.1
	var samples: int = int(stream.mix_rate * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	for i in range(samples):
		var t: float = float(i) / float(stream.mix_rate)
		var env: float = exp(-18.0 * t)
		var sample: float = sin(TAU * freq * t) * env * 0.5
		var value: int = int(clamp(sample, -1.0, 1.0) * 32767.0)
		data[i * 2] = value & 0xFF
		data[i * 2 + 1] = (value >> 8) & 0xFF
	stream.data = data
	_bounce_stream = stream

func _ensure_boss_drop_stream() -> void:
	if _boss_drop_stream != null:
		return
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.stereo = false
	stream.mix_rate = 22050
	var duration: float = 0.48
	var samples: int = int(stream.mix_rate * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var rumble: float = 0.0
	for i in range(samples):
		var t: float = float(i) / float(stream.mix_rate)
		var env: float = exp(-5.5 * t)
		var lerp_t: float = clamp(t / duration, 0.0, 1.0)
		var freq: float = lerp(BOSS_DROP_FREQ_START, BOSS_DROP_FREQ_END, lerp_t)
		var base: float = sin(TAU * freq * t)
		var sub: float = sin(TAU * freq * 0.5 * t)
		var third: float = sin(TAU * freq * 1.5 * t)
		var high: float = sin(TAU * (freq * 2.5) * t)
		var white: float = randf() * 2.0 - 1.0
		rumble = rumble * 0.985 + white * 0.015
		var noise_env: float = exp(-2.4 * t)
		var noise: float = rumble * noise_env
		var echo_t: float = max(0.0, t - 0.07)
		var echo: float = sin(TAU * freq * echo_t) * 0.25 * exp(-7.0 * echo_t)
		var sample: float = (
			base * 0.7
			+ sub * 0.4
			+ third * 0.25
			+ high * 0.12
			+ noise * 0.45
			+ echo
		) * env
		var value: int = int(clamp(sample, -1.0, 1.0) * 32767.0)
		data[i * 2] = value & 0xFF
		data[i * 2 + 1] = (value >> 8) & 0xFF
	stream.data = data
	_boss_drop_stream = stream
