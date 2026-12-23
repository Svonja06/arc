extends Node

## Procedural sound effects via AudioStreamGenerator. No external audio files.

const MIX_RATE := 22050.0

var _players: Dictionary = {}
var _engine_player: AudioStreamPlayer
var _engine_playback: AudioStreamGeneratorPlayback
var _engine_phase: float = 0.0
var _engine_level: float = 0.0
var _engine_target: float = 0.0
var audio_enabled: bool = true


func _ready() -> void:
	audio_enabled = SaveManager.audio_enabled()
	_engine_player = _make_player("engine", 0.18)
	_engine_player.play()
	_engine_playback = _engine_player.get_stream_playback()
	_prime_engine()
	set_process(true)


func _prime_engine() -> void:
	_prime_playback(_engine_playback)


func _prime_playback(playback: AudioStreamGeneratorPlayback) -> void:
	if playback == null:
		return
	var frames := playback.get_frames_available()
	for _i in frames:
		playback.push_frame(Vector2.ZERO)


func _exit_tree() -> void:
	_engine_playback = null
	if _engine_player:
		_engine_player.stop()


func set_enabled(enabled: bool) -> void:
	audio_enabled = enabled
	SaveManager.set_audio_enabled(enabled)
	if not enabled:
		_engine_target = 0.0


func set_engine_intensity(amount: float) -> void:
	_engine_target = clampf(amount, 0.0, 1.0) if audio_enabled else 0.0


func play_crystal() -> void:
	_play_chime([880.0, 1320.0, 1760.0], 0.18, 0.22)


func play_flip() -> void:
	_play_chime([523.25, 659.25, 783.99, 1046.5], 0.28, 0.24)


func play_upgrade() -> void:
	_play_chime([440.0, 554.37, 659.25], 0.22, 0.22)


func play_crash() -> void:
	_play_noise_burst(0.28, 0.35)
	set_engine_intensity(0.0)


func play_land() -> void:
	_play_chime([220.0, 330.0], 0.08, 0.12)


func _process(_delta: float) -> void:
	_fill_engine()


func _fill_engine() -> void:
	if _engine_playback == null:
		if _engine_player:
			_engine_playback = _engine_player.get_stream_playback()
		if _engine_playback == null:
			return
	_engine_level = lerpf(_engine_level, _engine_target, 0.08)
	var frames := _engine_playback.get_frames_available()
	var freq := 70.0 + _engine_level * 140.0
	var increment := freq / MIX_RATE
	for _i in frames:
		var sample := 0.0
		if audio_enabled and _engine_level > 0.01:
			sample = sin(_engine_phase * TAU) * 0.18 * _engine_level
			sample += sin(_engine_phase * TAU * 2.0) * 0.05 * _engine_level
		_engine_playback.push_frame(Vector2(sample, sample))
		_engine_phase = fmod(_engine_phase + increment, 1.0)


func _play_chime(freqs: Array, duration: float, volume: float) -> void:
	if not audio_enabled:
		return
	var player := _make_player("sfx_%s" % Time.get_ticks_msec(), duration + 0.05)
	player.play()
	var playback: AudioStreamGeneratorPlayback = player.get_stream_playback()
	if playback == null:
		player.queue_free()
		return
	_prime_playback(playback)
	var total := int(MIX_RATE * duration)
	var frames := mini(playback.get_frames_available(), total)
	for i in frames:
		var t := float(i) / MIX_RATE
		var env := 1.0 - (float(i) / float(maxi(total, 1)))
		env *= env
		var sample := 0.0
		for f in freqs:
			sample += sin(TAU * float(f) * t)
		sample = (sample / float(freqs.size())) * volume * env
		playback.push_frame(Vector2(sample, sample))
	player.finished.connect(player.queue_free)


func _play_noise_burst(duration: float, volume: float) -> void:
	if not audio_enabled:
		return
	var player := _make_player("crash_%s" % Time.get_ticks_msec(), duration + 0.05)
	player.play()
	var playback: AudioStreamGeneratorPlayback = player.get_stream_playback()
	if playback == null:
		player.queue_free()
		return
	_prime_playback(playback)
	var total := int(MIX_RATE * duration)
	var frames := mini(playback.get_frames_available(), total)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in frames:
		var env := 1.0 - (float(i) / float(maxi(total, 1)))
		var sample := rng.randf_range(-1.0, 1.0) * volume * env * env
		playback.push_frame(Vector2(sample, sample))
	player.finished.connect(player.queue_free)


func _make_player(player_name: String, buffer_length: float) -> AudioStreamPlayer:
	var stream := AudioStreamGenerator.new()
	stream.mix_rate = MIX_RATE
	stream.buffer_length = maxf(buffer_length, 0.1)
	var player := AudioStreamPlayer.new()
	player.name = player_name
	player.stream = stream
	player.bus = "Master"
	add_child(player)
	return player
