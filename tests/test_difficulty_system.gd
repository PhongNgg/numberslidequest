extends SceneTree

## Unit tests for Playliner difficulty rewards, star rating, attempt history, and LevelTelemetry.
## Run: godot4 --headless --path . -s res://tests/test_difficulty_system.gd

const GameStateScript := preload("res://scripts/autoload/game_state.gd")
const TelemetryScript := preload("res://scripts/debug/level_telemetry.gd")

const TEST_SAVE := "user://test_difficulty_unit_save.json"
const TEST_LOG := "user://test_difficulty_unit_telemetry.jsonl"

var _passed: int = 0
var _failed: int = 0


func _assert_eq(actual, expected, name: String) -> void:
	if actual == expected:
		_passed += 1
	else:
		_failed += 1
		printerr("[FAIL] %s: expected %s, got %s" % [name, str(expected), str(actual)])


func _assert_true(cond: bool, name: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("[FAIL] %s: condition was false" % name)


func _cleanup_file(user_path: String) -> void:
	if FileAccess.file_exists(user_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(user_path))


func _init() -> void:
	_cleanup_file(TEST_SAVE)
	_cleanup_file(TEST_LOG)

	# 1) Star rating calculation
	_assert_eq(GameStateScript.compute_star_rating(20, 20), 3, "exact par is 3 stars")
	_assert_eq(GameStateScript.compute_star_rating(23, 20), 3, "within 1.15x par is 3 stars")
	_assert_eq(GameStateScript.compute_star_rating(24, 20), 2, "above 1.15x par is 2 stars")
	_assert_eq(GameStateScript.compute_star_rating(32, 20), 2, "within 1.60x par is 2 stars")
	_assert_eq(GameStateScript.compute_star_rating(33, 20), 1, "above 1.60x par is 1 star")

	# 2) Tier reward scaling (Challenge > Normal on spike tiers)
	var norm_n: Dictionary = GameStateScript.get_tier_reward("normal", "easy")
	var hard_e: Dictionary = GameStateScript.get_tier_reward("hard", "easy")
	var hard_h: Dictionary = GameStateScript.get_tier_reward("hard", "hard")
	var sh_e: Dictionary = GameStateScript.get_tier_reward("super_hard", "easy")
	var sh_h: Dictionary = GameStateScript.get_tier_reward("super_hard", "hard")
	var uh_e: Dictionary = GameStateScript.get_tier_reward("ultra_hard", "easy")
	var uh_h: Dictionary = GameStateScript.get_tier_reward("ultra_hard", "hard")
	_assert_eq(int(norm_n["hints"]), 0, "normal tier gives 0 bonus hints")
	_assert_true(int(hard_h["hints"]) > int(hard_e["hints"]), "challenge hard hints > normal hard hints")
	_assert_true(int(sh_h["surges"]) > int(sh_e["surges"]), "challenge super_hard surges > normal super_hard surges")
	_assert_true(int(uh_h["hints"]) > int(uh_e["hints"]), "challenge ultra_hard hints > normal ultra_hard hints")

	# 3) GameState attempt history + first-clear-only rewards + Challenge 2x key reward
	var gs = GameStateScript.new()
	gs.set_save_path(TEST_SAVE)
	gs._init_default_progress()
	gs.set_difficulty("hard")

	# Ch.1 Kim Lv 30 in Challenge is Boss + super_hard
	var lvl30: Dictionary = gs.get_level_data("kim", 30)
	_assert_eq(str(lvl30.get("tier", "")), "super_hard", "Challenge Kim Lv30 tier is super_hard")

	var a1: int = gs.record_level_attempt("kim", 30, false)
	var a2: int = gs.record_level_attempt("kim", 30, false)
	_assert_eq(a1, 1, "first attempt count is 1")
	_assert_eq(a2, 2, "second attempt count is 2")

	var hints_before: int = gs.get_hints_remaining()
	var surges_before: int = gs.get_surge_charges()
	var auto_before: int = gs.get_auto_solves_remaining()
	_assert_eq(auto_before, GameStateScript.DEFAULT_AUTO_SOLVES, "default auto_solves_remaining matches constant")
	var res1: Dictionary = gs.complete_level("kim", 30, 22)
	_assert_true(bool(res1["first_clear"]), "first clear flag true")
	_assert_true(bool(res1["awarded_key"]), "boss awards chapter key")
	# Challenge super_hard (3 hints, 2 surges) + Challenge chapter key (4 hints, 4 surges, 2 auto_solves)
	_assert_eq(int(res1["reward_hints"]), 7, "Challenge Kim Lv30 awards 3+4=7 hints")
	_assert_eq(int(res1["reward_surges"]), 6, "Challenge Kim Lv30 awards 2+4=6 surges")
	_assert_eq(int(res1["reward_auto_solves"]), 2, "Challenge Kim Lv30 awards 2 auto_solves")
	_assert_eq(gs.get_hints_remaining(), hints_before + 7, "hints balance updated")
	_assert_eq(gs.get_surge_charges(), surges_before + 6, "surges balance updated")
	_assert_eq(gs.get_auto_solves_remaining(), auto_before + 2, "auto_solves balance updated")
	_assert_eq(int(res1["best_moves"]), 22, "best_moves recorded")
	_assert_eq(int(res1["attempts"]), 2, "attempts preserved in completion result")

	# Replaying the same level must NOT re-grant rewards, but should update best_moves
	var res2: Dictionary = gs.complete_level("kim", 30, 18)
	_assert_true(not bool(res2["first_clear"]), "replay first_clear is false")
	_assert_eq(int(res2["reward_hints"]), 0, "replay grants 0 hints")
	_assert_eq(int(res2["reward_surges"]), 0, "replay grants 0 surges")
	_assert_eq(int(res2["reward_auto_solves"]), 0, "replay grants 0 auto_solves")
	_assert_eq(int(res2["best_moves"]), 18, "replay improves best_moves")
	var st30: Dictionary = gs.get_level_stats("kim", 30)
	_assert_eq(int(st30["clears"]), 2, "clears count incremented to 2")

	# Energy (surge_charges) is tracked independently per mode (easy vs hard)
	_assert_eq(gs.get_surge_charges("hard"), surges_before + 6, "hard mode surge balance preserved")
	_assert_eq(gs.get_surge_charges("easy"), 0, "easy mode surge balance isolated at 0")
	gs.set_difficulty("easy")
	_assert_eq(gs.get_surge_charges(), 0, "switching to easy reads easy surge balance")
	gs.add_surge_charges(3)
	_assert_eq(gs.get_surge_charges("easy"), 3, "easy mode surge incremented independently")
	_assert_eq(gs.get_surge_charges("hard"), surges_before + 6, "hard mode surge untouched by easy add")
	_assert_true(gs.consume_surge_charge(), "consume surge in easy succeeds")
	_assert_eq(gs.get_surge_charges("easy"), 2, "easy mode surge decremented to 2")
	_assert_true(not gs.consume_surge_charge(3), "consume 3 surges fails when only 2 left")
	_assert_eq(gs.get_surge_charges("easy"), 2, "easy mode surge unchanged after failed multi-consume")
	gs.add_surge_charges(2)
	_assert_true(gs.consume_surge_charge(3), "consume 3 surges succeeds when 4 available")
	_assert_eq(gs.get_surge_charges("easy"), 1, "easy mode surge decremented by 3 to 1")
	_assert_eq(gs.get_surge_charges("hard"), surges_before + 6, "hard mode surge untouched by easy consume")

	# Normal chapter finale awards +1 auto_solve and hints/auto_solves are isolated per mode (easy vs hard)
	_assert_eq(gs.get_hints_remaining("hard"), hints_before + 7, "hard mode hints balance preserved")
	_assert_eq(gs.get_hints_remaining("easy"), GameStateScript.DEFAULT_HINTS, "easy mode hints isolated at default")
	_assert_eq(gs.get_auto_solves_remaining("hard"), auto_before + 2, "hard mode auto_solves balance preserved")
	_assert_eq(gs.get_auto_solves_remaining("easy"), GameStateScript.DEFAULT_AUTO_SOLVES, "easy mode auto_solves isolated at default")

	var hints_before_easy: int = gs.get_hints_remaining()
	var auto_before_easy: int = gs.get_auto_solves_remaining()
	var res_easy: Dictionary = gs.complete_level("kim", 30, 12)
	_assert_eq(int(res_easy["reward_auto_solves"]), 1, "Normal Kim Lv30 awards 1 auto_solve")
	_assert_eq(gs.get_auto_solves_remaining(), auto_before_easy + 1, "auto_solves incremented by 1 on Normal chapter clear")
	_assert_eq(gs.get_hints_remaining(), hints_before_easy + int(res_easy["reward_hints"]), "easy mode hints incremented on Normal chapter clear")
	_assert_eq(gs.get_hints_remaining("hard"), hints_before + 7, "hard mode hints untouched by easy clear")
	_assert_eq(gs.get_auto_solves_remaining("hard"), auto_before + 2, "hard mode auto_solves untouched by easy clear")
	_assert_true(gs.consume_hint(), "consume_hint succeeds in easy")
	_assert_eq(gs.get_hints_remaining("hard"), hints_before + 7, "hard mode hints untouched by easy consume")
	_assert_true(gs.consume_auto_solve(), "consume_auto_solve succeeds when > 0")
	_assert_eq(gs.get_auto_solves_remaining(), auto_before_easy, "auto_solves decremented by 1")
	_assert_eq(gs.get_auto_solves_remaining("hard"), auto_before + 2, "hard mode auto_solves untouched by easy consume")

	# Final level (trai_dat Lv40) triggers ending and grants no bonus consumables
	var res_end: Dictionary = gs.complete_level("trai_dat", 40, 45)
	_assert_true(bool(res_end["triggered_ending"]), "trai_dat Lv40 triggers ending")
	_assert_eq(int(res_end["reward_hints"]), 0, "ending level grants 0 hints")
	_assert_eq(int(res_end["reward_surges"]), 0, "ending level grants 0 surges")
	_assert_eq(int(res_end["reward_auto_solves"]), 0, "ending level grants 0 auto_solves")

	# Resetting current mode (easy) clears easy progress without touching hard mode
	gs.reset_current_mode_progress()
	_assert_eq(gs.get_unlocked_planet_index(), 0, "easy unlocked planet reset to 0")
	_assert_eq(gs.get_keys_collected().size(), 0, "easy keys reset to 0")
	_assert_eq(gs.get_surge_charges("easy"), 0, "easy surges reset to 0")
	_assert_eq(gs.get_hints_remaining("easy"), GameStateScript.DEFAULT_HINTS, "easy hints reset to default")
	_assert_eq(gs.get_auto_solves_remaining("easy"), GameStateScript.DEFAULT_AUTO_SOLVES, "easy auto_solves reset to default")
	gs.set_difficulty("hard")
	_assert_eq(gs.get_keys_collected().size(), 1, "hard keys untouched by easy reset")
	_assert_eq(gs.get_surge_charges("hard"), surges_before + 6, "hard surges untouched by easy reset")
	gs.free()

	# 4) LevelTelemetry logging & blocker detection
	for _i in range(12):
		TelemetryScript.log_event("level_start", "hard", "hoa", 20, "super_hard", {}, TEST_LOG)
	for _i in range(9):
		TelemetryScript.log_event("level_fail_limit", "hard", "hoa", 20, "super_hard", {"remaining_md": 4}, TEST_LOG)
	TelemetryScript.log_event("ad_revive_used", "hard", "hoa", 20, "super_hard", {"extra_moves": 8}, TEST_LOG)
	TelemetryScript.log_event("level_complete", "hard", "hoa", 20, "super_hard", {"attempts": 12, "moves": 45}, TEST_LOG)

	TelemetryScript.log_event("level_start", "easy", "kim", 1, "normal", {}, TEST_LOG)
	TelemetryScript.log_event("level_complete", "easy", "kim", 1, "normal", {"attempts": 1, "moves": 2}, TEST_LOG)

	var report: Dictionary = TelemetryScript.compute_blocker_report(TEST_LOG, 10.0)
	var blockers: Array = report["blockers"]
	_assert_eq(blockers.size(), 1, "exactly 1 blocker level detected")
	if blockers.size() == 1:
		var blk: Dictionary = blockers[0]
		_assert_eq(str(blk["planet"]), "hoa", "blocker planet is hoa")
		_assert_eq(int(blk["level"]), 20, "blocker level is 20")
		_assert_eq(float(blk["avg_attempts"]), 12.0, "blocker avg_attempts is 12.0")
		_assert_eq(float(blk["avg_fail_md"]), 4.0, "blocker avg_fail_md is 4.0")
		_assert_eq(int(blk["revives"]), 1, "blocker revives count is 1")

	_cleanup_file(TEST_SAVE)
	_cleanup_file(TEST_LOG)

	print("DifficultySystem unit tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
