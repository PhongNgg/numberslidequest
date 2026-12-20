extends SceneTree

## Headless unit tests for AudioManager, audio asset buffer/loop safety
## (OpenSL ES / libwilhelm.so regression checks), and script call-site coverage.
## Run: godot --headless --path . -s tests/test_audio_manager.gd

const AudioManagerScript = preload("res://scripts/autoload/audio_manager.gd")

var _passed: int = 0
var _failed: int = 0
var _warnings: int = 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] " + msg)
	else:
		_failed += 1
		push_error("[FAIL] " + msg)
		print("[FAIL] " + msg)


func _assert_eq(actual, expected, msg: String) -> void:
	_assert(actual == expected, "%s (actual=%s, expected=%s)" % [msg, str(actual), str(expected)])


func _warn(msg: String) -> void:
	_warnings += 1
	print("[WARN] " + msg)


func _init() -> void:
	call_deferred("_run_tests")


func _check_raw_wav_file(res_path: String, key: String) -> void:
	var f := FileAccess.open(res_path, FileAccess.READ)
	_assert(f != null, "WAV raw open [%s]: %s" % [key, res_path])
	if f == null:
		return
	var bytes := f.get_buffer(f.get_length())
	f.close()
	_assert(bytes.size() >= 44, "WAV min header size [%s]" % key)
	if bytes.size() < 44:
		return
	var riff := bytes.slice(0, 4).get_string_from_ascii()
	var wave := bytes.slice(8, 12).get_string_from_ascii()
	_assert_eq(riff, "RIFF", "WAV RIFF header [%s]" % key)
	_assert_eq(wave, "WAVE", "WAV WAVE header [%s]" % key)

	# Locate fmt and data chunks; ensure no embedded smpl loop chunk
	var pos := 12
	var sample_rate := 0
	var channels := 0
	var bits_per_sample := 0
	var data_off := -1
	var data_len := 0
	var has_smpl := false
	while pos <= bytes.size() - 8:
		var cid := bytes.slice(pos, pos + 4).get_string_from_ascii()
		var csz := bytes.decode_u32(pos + 4)
		if cid == "fmt " and csz >= 16 and pos + 8 + 16 <= bytes.size():
			channels = bytes.decode_u16(pos + 8 + 2)
			sample_rate = bytes.decode_u32(pos + 8 + 4)
			bits_per_sample = bytes.decode_u16(pos + 8 + 14)
		elif cid == "data":
			data_off = pos + 8
			data_len = csz
		elif cid == "smpl":
			has_smpl = true
		pos += 8 + csz + (csz & 1)

	_assert(not has_smpl, "WAV has no embedded smpl loop chunk [%s]" % key)
	_assert(sample_rate == 44100 or sample_rate == 48000, "WAV safe sample_rate=%d [%s]" % [sample_rate, key])
	_assert_eq(channels, 1, "WAV mono SFX [%s]" % key)
	_assert_eq(bits_per_sample, 16, "WAV 16-bit PCM source [%s]" % key)
	_assert(data_off > 0 and data_len >= 2 and data_off + data_len <= bytes.size(), "WAV valid data chunk [%s]" % key)
	if data_off > 0 and data_len >= 2 and data_off + data_len <= bytes.size():
		var first_s := bytes.decode_s16(data_off)
		var last_s := bytes.decode_s16(data_off + data_len - 2)
		_assert(absi(first_s) <= 256, "WAV starts near zero first=%d [%s]" % [first_s, key])
		_assert(absi(last_s) <= 256, "WAV ends near zero last=%d [%s]" % [last_s, key])
		var num_samples := data_len / 2
		if num_samples < 2048:
			_warn("Short WAV [%s]: %d samples (%.3fs)" % [key, num_samples, float(num_samples) / float(sample_rate)])


func _collect_gd_files(dir_path: String, out: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var name := dir.get_next()
	while not name.is_empty():
		if not name.begins_with("."):
			var full := dir_path.path_join(name)
			if dir.current_is_dir():
				_collect_gd_files(full, out)
			elif name.ends_with(".gd"):
				out.append(full)
		name = dir.get_next()
	dir.list_dir_end()


func _run_tests() -> void:
	var audio: Node = AudioManagerScript.new()
	audio.name = "TestAudioManager"
	root.add_child(audio)
	await process_frame

	# --- 1. Player pool & bus layout ---
	_assert_eq(audio._sfx_players.size(), 10, "Pool has exactly 10 SFX players")
	_assert(audio._bgm_a != null and audio._bgm_b != null, "Dual BGM players initialized")
	var music_idx := AudioServer.get_bus_index(&"Music")
	var sfx_idx := AudioServer.get_bus_index(&"SFX")
	_assert(music_idx >= 0, "Music bus exists")
	_assert(sfx_idx >= 0, "SFX bus exists")
	if sfx_idx >= 0:
		var has_limiter := false
		for i in range(AudioServer.get_bus_effect_count(sfx_idx)):
			if AudioServer.get_bus_effect(sfx_idx, i) is AudioEffectLimiter and AudioServer.is_bus_effect_enabled(sfx_idx, i):
				has_limiter = true
		_assert(has_limiter, "SFX bus has enabled AudioEffectLimiter")

	# --- 2. All SFX assets exist, load cleanly, safe loop/buffer settings ---
	for key_v in AudioManagerScript.SFX_PATHS.keys():
		var key := str(key_v)
		var path: String = AudioManagerScript.SFX_PATHS[key]
		_assert(ResourceLoader.exists(path), "SFX resource exists [%s]: %s" % [key, path])
		var stream: AudioStream = audio._get_sfx_stream(key)
		_assert(stream != null, "SFX loads non-null [%s]" % key)
		_assert(stream is AudioStreamWAV, "SFX is AudioStreamWAV [%s]" % key)
		if stream is AudioStreamWAV:
			var wav := stream as AudioStreamWAV
			_assert_eq(wav.loop_mode, AudioStreamWAV.LOOP_DISABLED, "SFX loop disabled [%s]" % key)
			_assert(wav.mix_rate == 44100 or wav.mix_rate == 48000, "SFX safe mix_rate=%d [%s]" % [wav.mix_rate, key])
			_assert(wav.data.size() > 0, "SFX non-empty stream.data (%d bytes) [%s]" % [wav.data.size(), key])
			_assert(wav.get_length() > 0.0, "SFX positive length (%.3fs) [%s]" % [wav.get_length(), key])
			_assert(wav.loop_begin >= 0 and (wav.loop_end <= 0 or wav.loop_end >= wav.loop_begin), "SFX loop bounds sane begin=%d end=%d [%s]" % [wav.loop_begin, wav.loop_end, key])
			# Check .import uses QOA or PCM (not looping)
			var imp_path := path + ".import"
			if FileAccess.file_exists(imp_path):
				var imp_txt := FileAccess.get_file_as_string(imp_path)
				_assert(imp_txt.contains("edit/loop_mode=0"), "SFX .import loop_mode=0 [%s]" % key)
				if imp_txt.contains("compress/mode=2"):
					_assert_eq(wav.format, AudioStreamWAV.FORMAT_QOA, "SFX imported as QOA [%s]" % key)
		_check_raw_wav_file(path, key)

	# --- 3. All BGM assets exist, load cleanly, loop enabled at runtime ---
	for key_v in AudioManagerScript.BGM_PATHS.keys():
		var key := str(key_v)
		var path: String = AudioManagerScript.BGM_PATHS[key]
		_assert(ResourceLoader.exists(path), "BGM resource exists [%s]: %s" % [key, path])
		var stream: AudioStream = audio._get_bgm_stream(key)
		_assert(stream is AudioStreamOggVorbis, "BGM is AudioStreamOggVorbis [%s]" % key)
		if stream is AudioStreamOggVorbis:
			var ogg := stream as AudioStreamOggVorbis
			_assert(ogg.loop, "BGM loop=true enabled at runtime [%s]" % key)
			_assert(ogg.get_length() > 1.0, "BGM length > 1s (%.2fs) [%s]" % [ogg.get_length(), key])
			_assert(ogg.loop_offset >= 0.0 and ogg.loop_offset < ogg.get_length(), "BGM loop_offset within track length [%s]" % key)

	# --- 4. Scan all scripts/ for play_sfx("key") & play_bgm("key") literals ---
	var gd_files: Array[String] = []
	_collect_gd_files("res://scripts", gd_files)
	var re_sfx := RegEx.new()
	re_sfx.compile('play_sfx\\(\\s*"([^"]+)"')
	var re_bgm := RegEx.new()
	re_bgm.compile('play_bgm\\(\\s*"([^"]+)"')
	var found_sfx_refs := 0
	var found_bgm_refs := 0
	for gf in gd_files:
		var src := FileAccess.get_file_as_string(gf)
		for m in re_sfx.search_all(src):
			found_sfx_refs += 1
			var k := m.get_string(1)
			_assert(AudioManagerScript.SFX_PATHS.has(k), "Valid SFX key '%s' in %s" % [k, gf])
		for m in re_bgm.search_all(src):
			found_bgm_refs += 1
			var k := m.get_string(1)
			_assert(AudioManagerScript.BGM_PATHS.has(k), "Valid BGM key '%s' in %s" % [k, gf])
	_assert(found_sfx_refs >= 10, "Scanned >=10 play_sfx literal call sites (%d)" % found_sfx_refs)
	_assert(found_bgm_refs >= 3, "Scanned >=3 play_bgm literal call sites (%d)" % found_bgm_refs)

	# --- 5. Unknown keys are safe no-ops ---
	audio.play_sfx("nonexistent_sfx_key")
	audio.play_bgm("nonexistent_bgm_key")
	_assert_eq(audio._current_bgm, "", "Unknown BGM key does not alter _current_bgm")

	# --- 6. Rapid SFX loop / pool wrap stress test + pitch clamping ---
	for i in range(60):
		audio.play_slide(i % 2 == 0)
		audio.play_snap(i)
		audio.play_sfx("type", 0.05 if i % 3 == 0 else 5.0, -10.0)
	_assert_eq(audio._sfx_players.size(), 10, "Rapid 180 SFX calls do NOT grow player pool")
	for p in audio._sfx_players:
		_assert(p.pitch_scale >= 0.5 and p.pitch_scale <= 1.8, "Player pitch_scale clamped [0.5, 1.8] (actual=%.3f)" % p.pitch_scale)

	# Check NaN pitch_scale and volume_db sanitization directly on AudioManager.play_sfx
	audio.play_sfx("snap", NAN, -6.0)
	var last_p: AudioStreamPlayer = audio._sfx_players[(audio._next_idx - 1 + audio._sfx_players.size()) % audio._sfx_players.size()]
	_assert(is_finite(last_p.pitch_scale) and last_p.pitch_scale >= 0.5 and last_p.pitch_scale <= 1.8, "NaN pitch sanitized within [0.5, 1.8] (actual=%s)" % str(last_p.pitch_scale))
	audio.play_sfx("snap", 1.0, NAN)
	var vol_nan_p: AudioStreamPlayer = audio._sfx_players[(audio._next_idx - 1 + audio._sfx_players.size()) % audio._sfx_players.size()]
	_assert(is_finite(vol_nan_p.volume_db) and vol_nan_p.volume_db >= -80.0 and vol_nan_p.volume_db <= 6.0, "NaN volume_db sanitized within [-80.0, 6.0] (actual=%s)" % str(vol_nan_p.volume_db))
	audio.play_sfx("snap", 1.0, 99.0)
	var vol_hi_p: AudioStreamPlayer = audio._sfx_players[(audio._next_idx - 1 + audio._sfx_players.size()) % audio._sfx_players.size()]
	_assert(is_finite(vol_hi_p.volume_db) and vol_hi_p.volume_db >= -80.0 and vol_hi_p.volume_db <= 6.0, "volume_db=99.0 clamped within [-80.0, 6.0] (actual=%s)" % str(vol_hi_p.volume_db))

	# --- 7. Mute & pause/resume & ad audio focus ---
	var master_idx := AudioServer.get_bus_index(&"Master")
	var orig_muted := AudioServer.is_bus_mute(master_idx) if master_idx >= 0 else false
	var m1: bool = audio.toggle_mute()
	_assert(m1, "toggle_mute turns mute on")
	var m2: bool = audio.toggle_mute()
	_assert(not m2, "toggle_mute turns mute off")
	if master_idx >= 0:
		AudioServer.set_bus_mute(master_idx, orig_muted)

	audio.play_bgm("space", 0.05)
	_assert_eq(audio._current_bgm, "space", "play_bgm('space') sets current track")
	audio.play_bgm("space", 0.05)
	_assert_eq(audio._current_bgm, "space", "play_bgm same track is idempotent")
	audio.play_bgm("puzzle", 0.05)
	_assert_eq(audio._current_bgm, "puzzle", "play_bgm('puzzle') switches track")
	audio.play_bgm("space", 0.05)
	_assert_eq(audio._current_bgm, "space", "Rapid BGM switch back to 'space' succeeds")

	audio.set_ad_audio_paused(true)
	_assert(audio._is_audio_suspended(), "set_ad_audio_paused(true) suspends audio")
	_assert(audio._bgm_a.stream_paused and audio._bgm_b.stream_paused, "Both BGM players paused during ad")
	audio.set_ad_audio_paused(false)
	_assert(not audio._is_audio_suspended(), "set_ad_audio_paused(false) resumes audio")

	audio._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	_assert(audio._is_audio_suspended(), "NOTIFICATION_APPLICATION_PAUSED suspends audio")
	audio._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	_assert(not audio._is_audio_suspended(), "NOTIFICATION_APPLICATION_RESUMED resumes audio")

	# Clean exit frees streams & stops tweens
	audio.free()
	await process_frame

	print("==== AudioManager Tests: %d passed, %d failed, %d warnings ====" % [_passed, _failed, _warnings])
	quit(0 if _failed == 0 else 1)
