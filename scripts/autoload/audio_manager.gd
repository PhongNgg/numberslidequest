extends Node

const SFX_PATHS: Dictionary = {
	"slide_1": "res://assets/audio/sfx_slide_1.wav",
	"slide_2": "res://assets/audio/sfx_slide_2.wav",
	"slide_3": "res://assets/audio/sfx_slide_3.wav",
	"snap": "res://assets/audio/sfx_snap.wav",
	"blocked": "res://assets/audio/sfx_blocked.wav",
	"hint": "res://assets/audio/sfx_hint.wav",
	"undo": "res://assets/audio/sfx_undo.wav",
	"new_level": "res://assets/audio/sfx_new_level.wav",
	"star": "res://assets/audio/sfx_star.wav",
	"win": "res://assets/audio/sfx_win.wav",
	"key": "res://assets/audio/sfx_key.wav",
	"surge": "res://assets/audio/sfx_surge.wav",
	"type": "res://assets/audio/sfx_type.wav",
	"revive": "res://assets/audio/sfx_revive.wav",
}

const BGM_PATHS: Dictionary = {
	"space": "res://assets/audio/bgm_space_story.ogg",
	"puzzle": "res://assets/audio/bgm_puzzle_chill.ogg",
}

const PENTATONIC_PITCHES: Array[float] = [1.0, 1.122, 1.260, 1.498, 1.682]

var _sfx_streams: Dictionary = {}
var _bgm_streams: Dictionary = {}
var _sfx_players: Array[AudioStreamPlayer] = []
var _bgm_a: AudioStreamPlayer
var _bgm_b: AudioStreamPlayer
var _bgm_tween: Tween
var _using_a: bool = true
var _current_bgm: String = ""
var _next_idx: int = 0
var _last_slide_variant: int = 0
var audio_muted: bool = false
var _paused: bool = false
var _unfocused: bool = false
var _ad_audio_paused: bool = false
var _prewarm_queue: Array[String] = ["slide_1", "slide_2", "slide_3", "snap", "blocked", "hint", "undo"]
var _prewarm_bgm_queue: Array[String] = ["space", "puzzle"]
var _prewarm_cooldown: int = 4


func _ready() -> void:
	for i in range(10):
		var p := AudioStreamPlayer.new()
		p.bus = &"SFX"
		add_child(p)
		_sfx_players.append(p)

	_bgm_a = AudioStreamPlayer.new()
	_bgm_a.bus = &"Music"
	add_child(_bgm_a)

	_bgm_b = AudioStreamPlayer.new()
	_bgm_b.bus = &"Music"
	add_child(_bgm_b)
	set_process(true)


func _exit_tree() -> void:
	if _bgm_tween != null and _bgm_tween.is_running():
		_bgm_tween.kill()
	_bgm_tween = null
	if _bgm_a != null:
		_bgm_a.stop()
		_bgm_a.stream = null
	if _bgm_b != null:
		_bgm_b.stop()
		_bgm_b.stream = null
	for p in _sfx_players:
		if p != null:
			p.stop()
			p.stream = null
	_sfx_streams.clear()
	_bgm_streams.clear()


func _process(_delta: float) -> void:
	# Gently prewarm common gameplay SFX then BGM one-per-idle-frames after first render
	if _prewarm_queue.is_empty() and _prewarm_bgm_queue.is_empty():
		set_process(false)
		return
	if _prewarm_cooldown > 0:
		_prewarm_cooldown -= 1
		return
	_prewarm_cooldown = 2
	if not _prewarm_queue.is_empty():
		var key: String = _prewarm_queue.pop_front()
		_get_sfx_stream(key)
	elif not _prewarm_bgm_queue.is_empty():
		var bgm_key: String = _prewarm_bgm_queue.pop_front()
		_get_bgm_stream(bgm_key)


func _get_sfx_stream(sfx_name: String) -> AudioStream:
	if _sfx_streams.has(sfx_name):
		return _sfx_streams[sfx_name]
	if not SFX_PATHS.has(sfx_name):
		return null
	var path: String = SFX_PATHS[sfx_name]
	if not ResourceLoader.exists(path):
		return null
	var s := load(path) as AudioStream
	if s != null:
		_sfx_streams[sfx_name] = s
	return s


func _get_bgm_stream(track_name: String) -> AudioStream:
	if _bgm_streams.has(track_name):
		return _bgm_streams[track_name]
	if not BGM_PATHS.has(track_name):
		return null
	var path: String = BGM_PATHS[track_name]
	if not ResourceLoader.exists(path):
		return null
	var s := load(path) as AudioStream
	if s is AudioStreamOggVorbis:
		s.loop = true
	if s != null:
		_bgm_streams[track_name] = s
	return s


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED:
			_paused = true
			_apply_pause_state()
		NOTIFICATION_APPLICATION_RESUMED:
			_paused = false
			_apply_pause_state()
		NOTIFICATION_APPLICATION_FOCUS_OUT:
			if OS.has_feature("mobile"):
				_unfocused = true
				_apply_pause_state()
		NOTIFICATION_APPLICATION_FOCUS_IN:
			if OS.has_feature("mobile"):
				_unfocused = false
				_apply_pause_state()


func set_ad_audio_paused(paused: bool) -> void:
	if _ad_audio_paused == paused:
		return
	_ad_audio_paused = paused
	_apply_pause_state()


func _is_audio_suspended() -> bool:
	return _paused or _unfocused or _ad_audio_paused


func _apply_pause_state() -> void:
	var suspended := _is_audio_suspended()
	if _bgm_a != null:
		_bgm_a.stream_paused = suspended
	if _bgm_b != null:
		_bgm_b.stream_paused = suspended
	if suspended:
		for p in _sfx_players:
			if p != null and p.playing:
				p.stop()


func play_bgm(track_name: String, fade_time: float = 1.0) -> void:
	if track_name == _current_bgm:
		return
	var stream := _get_bgm_stream(track_name)
	if stream == null:
		return
	_current_bgm = track_name
	if _bgm_tween != null and _bgm_tween.is_running():
		_bgm_tween.kill()
	var incoming := _bgm_a if _using_a else _bgm_b
	var outgoing := _bgm_b if _using_a else _bgm_a
	_using_a = not _using_a

	if incoming.playing:
		incoming.stop()
	incoming.stream = stream
	incoming.volume_db = -36.0
	incoming.stream_paused = false
	incoming.play()
	if _is_audio_suspended():
		incoming.stream_paused = true

	_bgm_tween = create_tween().set_parallel(true)
	_bgm_tween.tween_property(incoming, "volume_db", 0.0, fade_time).set_trans(Tween.TRANS_SINE)
	if outgoing.playing:
		_bgm_tween.tween_property(outgoing, "volume_db", -36.0, fade_time).set_trans(Tween.TRANS_SINE)
		_bgm_tween.chain().tween_callback(outgoing.stop)


func play_sfx(sfx_name: String, pitch_scale: float = 1.0, volume_db: float = -2.0) -> void:
	if audio_muted or _is_audio_suspended():
		return
	var stream := _get_sfx_stream(sfx_name)
	if stream == null:
		return
	var safe_pitch := pitch_scale if is_finite(pitch_scale) else 1.0
	var safe_volume := clampf(volume_db, -80.0, 6.0) if is_finite(volume_db) else -2.0
	var p: AudioStreamPlayer = null
	var count := _sfx_players.size()
	for i in range(count):
		var idx := (_next_idx + i) % count
		var cand := _sfx_players[idx]
		if cand != null and not cand.playing:
			p = cand
			_next_idx = (idx + 1) % count
			break
	if p == null:
		p = _sfx_players[_next_idx]
		_next_idx = (_next_idx + 1) % count
	if p.playing:
		p.stop()
	p.stream = stream
	p.pitch_scale = clampf(safe_pitch, 0.5, 1.8)
	p.volume_db = safe_volume
	p.play()


func play_slide(fast_ice: bool = false) -> void:
	# Rotate across 3 tactile wood/ceramic variants to prevent ear fatigue
	_last_slide_variant = (_last_slide_variant + randi_range(1, 2)) % 3
	var key := "slide_%d" % (_last_slide_variant + 1)
	var pitch := randf_range(1.04, 1.14) if fast_ice else randf_range(0.96, 1.05)
	play_sfx(key, pitch, -2.5)


func play_snap(tile_num: int) -> void:
	var p := PENTATONIC_PITCHES[tile_num % PENTATONIC_PITCHES.size()]
	play_sfx("snap", p, -4.0)


func toggle_mute() -> bool:
	audio_muted = not audio_muted
	var master_idx := AudioServer.get_bus_index(&"Master")
	if master_idx >= 0:
		AudioServer.set_bus_mute(master_idx, audio_muted)
	return audio_muted
