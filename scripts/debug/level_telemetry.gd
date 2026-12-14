class_name LevelTelemetry
extends RefCounted

## Lightweight local JSONL telemetry for Playliner-style difficulty tuning & blocker detection.
## Events recorded:
##   level_start, level_reset, level_fail_limit, hint_used,
##   ad_revive_used, surge_revive_used, level_complete

const DEFAULT_LOG_PATH: String = "user://level_telemetry.jsonl"
const TEST_LOG_PATH: String = "user://test_telemetry.jsonl"
const MAX_LOG_BYTES: int = 262144  # 256 KB rolling cap on mobile storage

static var enabled: bool = OS.is_debug_build()


static func resolve_log_path(is_test_save: bool = false) -> String:
	return TEST_LOG_PATH if is_test_save else DEFAULT_LOG_PATH


static func log_event(
	event_name: String,
	mode: String,
	planet_id: String,
	level_num: int,
	tier: String,
	extra: Dictionary = {},
	log_path: String = ""
) -> void:
	if not enabled or event_name.is_empty():
		return
	var target_path := log_path if not log_path.is_empty() else DEFAULT_LOG_PATH

	var payload: Dictionary = {
		"ts": Time.get_unix_time_from_system(),
		"event": event_name,
		"mode": mode,
		"planet": planet_id,
		"level": level_num,
		"tier": tier,
	}
	for k in extra.keys():
		payload[k] = extra[k]

	var file := FileAccess.open(target_path, FileAccess.READ_WRITE)
	if file == null:
		file = FileAccess.open(target_path, FileAccess.WRITE)
	if file == null:
		return
	if file.get_length() >= MAX_LOG_BYTES:
		file.close()
		_rotate_if_oversized(target_path)
		file = FileAccess.open(target_path, FileAccess.READ_WRITE)
		if file == null:
			return
	file.seek_end()
	file.store_line(JSON.stringify(payload))
	file.close()


static func _rotate_if_oversized(path: String) -> void:
	if not FileAccess.file_exists(path):
		return
	var rf := FileAccess.open(path, FileAccess.READ)
	if rf == null:
		return
	var length := rf.get_length()
	if length < MAX_LOG_BYTES:
		rf.close()
		return
	# Keep the newest half of lines so recent playtests remain available
	var content := rf.get_as_text()
	rf.close()
	var lines := content.split("\n", false)
	var keep_from := lines.size() / 2
	var wf := FileAccess.open(path, FileAccess.WRITE)
	if wf == null:
		return
	for i in range(keep_from, lines.size()):
		wf.store_line(lines[i])
	wf.close()


static func compute_blocker_report(log_path: String = DEFAULT_LOG_PATH, min_attempts_flag: float = 10.0) -> Dictionary:
	var by_key: Dictionary = {}
	if not FileAccess.file_exists(log_path):
		return {"levels": by_key, "blockers": []}

	var rf := FileAccess.open(log_path, FileAccess.READ)
	if rf == null:
		return {"levels": by_key, "blockers": []}

	while not rf.eof_reached():
		var line := rf.get_line().strip_edges()
		if line.is_empty():
			continue
		var parsed = JSON.parse_string(line)
		if typeof(parsed) != TYPE_DICTIONARY:
			continue
		var rec: Dictionary = parsed
		var key := "%s:%s:%d" % [
			str(rec.get("mode", "easy")),
			str(rec.get("planet", "")),
			int(rec.get("level", 0)),
		]
		if not by_key.has(key):
			by_key[key] = {
				"mode": str(rec.get("mode", "easy")),
				"planet": str(rec.get("planet", "")),
				"level": int(rec.get("level", 0)),
				"tier": str(rec.get("tier", "normal")),
				"starts": 0,
				"completes": 0,
				"fails": 0,
				"resets": 0,
				"hints": 0,
				"revives": 0,
				"fail_md_sum": 0,
				"attempts_to_clear_sum": 0,
			}
		var st: Dictionary = by_key[key]
		var ev := str(rec.get("event", ""))
		match ev:
			"level_start":
				st["starts"] = int(st["starts"]) + 1
			"level_complete":
				st["completes"] = int(st["completes"]) + 1
				st["attempts_to_clear_sum"] = int(st["attempts_to_clear_sum"]) + maxi(1, int(rec.get("attempts", 1)))
			"level_fail_limit":
				st["fails"] = int(st["fails"]) + 1
				st["fail_md_sum"] = int(st["fail_md_sum"]) + int(rec.get("remaining_md", 0))
			"level_reset":
				st["resets"] = int(st["resets"]) + 1
			"hint_used":
				st["hints"] = int(st["hints"]) + 1
			"ad_revive_used", "surge_revive_used":
				st["revives"] = int(st["revives"]) + 1
	rf.close()

	var blockers: Array = []
	for key in by_key.keys():
		var st: Dictionary = by_key[key]
		var completes: int = int(st["completes"])
		var starts: int = maxi(1, int(st["starts"]))
		var fails: int = int(st["fails"])
		var avg_attempts: float = float(st["attempts_to_clear_sum"]) / float(completes) if completes > 0 else float(starts)
		var avg_fail_md: float = float(st["fail_md_sum"]) / float(fails) if fails > 0 else 0.0
		var clear_rate: float = float(completes) / float(starts)
		st["avg_attempts"] = avg_attempts
		st["avg_fail_md"] = avg_fail_md
		st["clear_rate"] = clear_rate
		if avg_attempts >= min_attempts_flag or (starts >= 5 and clear_rate < 0.25):
			blockers.append(st)

	blockers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("avg_attempts", 0.0)) > float(b.get("avg_attempts", 0.0))
	)
	return {"levels": by_key, "blockers": blockers}
