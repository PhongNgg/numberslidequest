extends SceneTree

## Headless unit tests for GameState persistence, migration, mode isolation,
## star rating, chapter progression, ending rules, and locale resolution.
## Run: godot --headless --path . -s tests/test_game_state.gd

const GameStateScript = preload("res://scripts/autoload/game_state.gd")

const TMP_SAVE := "user://test_game_state_unit.json"
const TMP_CORRUPT := "user://test_game_state_corrupt.json"
const TMP_LEGACY := "user://test_game_state_legacy.json"

var _passed: int = 0
var _failed: int = 0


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


func _remove_user_file(path: String) -> void:
	var abs_p := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(abs_p)


func _init() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	_remove_user_file(TMP_SAVE)
	_remove_user_file(TMP_CORRUPT)
	_remove_user_file(TMP_LEGACY)

	# --- Case 1: Locale resolution ---
	_assert_eq(GameStateScript.resolve_device_locale("vi_VN"), "vi", "Case 1: vi_VN -> vi")
	_assert_eq(GameStateScript.resolve_device_locale("vi-VN"), "vi", "Case 1: vi-VN -> vi")
	_assert_eq(GameStateScript.resolve_device_locale("VI"), "vi", "Case 1: VI -> vi")
	_assert_eq(GameStateScript.resolve_device_locale("en_US"), "en", "Case 1: en_US -> en")
	_assert_eq(GameStateScript.resolve_device_locale("ja_JP"), "en", "Case 1: ja_JP fallback -> en")

	# --- Case 2: Star rating boundaries ---
	_assert_eq(GameStateScript.compute_star_rating(0, 20), 3, "Case 2: 0 moves -> 3 stars")
	_assert_eq(GameStateScript.compute_star_rating(20, 0), 3, "Case 2: 0 par -> 3 stars")
	_assert_eq(GameStateScript.compute_star_rating(20, 20), 3, "Case 2: exact par -> 3 stars")
	_assert_eq(GameStateScript.compute_star_rating(int(ceil(20.0 * GameStateScript.STAR_3_PAR_RATIO)), 20), 3, "Case 2: exact 3-star threshold -> 3 stars")
	_assert_eq(GameStateScript.compute_star_rating(int(ceil(20.0 * GameStateScript.STAR_3_PAR_RATIO)) + 1, 20), 2, "Case 2: +1 over 3-star threshold -> 2 stars")
	_assert_eq(GameStateScript.compute_star_rating(int(ceil(20.0 * GameStateScript.STAR_2_PAR_RATIO)), 20), 2, "Case 2: exact 2-star threshold -> 2 stars")
	_assert_eq(GameStateScript.compute_star_rating(int(ceil(20.0 * GameStateScript.STAR_2_PAR_RATIO)) + 1, 20), 1, "Case 2: +1 over 2-star threshold -> 1 star")

	# --- Case 3: Save/Load round-trip & atomic file ---
	var gs: Node = GameStateScript.new()
	gs.set_save_path(TMP_SAVE)
	gs._init_default_progress()
	gs.add_hints(4, GameStateScript.DIFFICULTY_EASY)
	gs.add_surge_charges(2, GameStateScript.DIFFICULTY_EASY)
	gs.mark_guide_seen("kim")
	gs.set_ads_removed(true)
	gs.grant_auto_solves_for_token(3, "tok_rt_1")
	gs.save_game()

	var gs2: Node = GameStateScript.new()
	gs2.set_save_path(TMP_SAVE)
	gs2._init_default_progress()
	gs2.load_save()
	_assert_eq(gs2.get_hints_remaining(GameStateScript.DIFFICULTY_EASY), GameStateScript.DEFAULT_HINTS + 4, "Case 3: hints persisted")
	_assert_eq(gs2.get_surge_charges(GameStateScript.DIFFICULTY_EASY), 2, "Case 3: surges persisted")
	_assert(gs2.has_seen_guide("kim"), "Case 3: seen_guides persisted")
	_assert(gs2.is_ads_removed(), "Case 3: remove_ads persisted")
	_assert_eq(gs2.get_purchased_auto_solves(), 3, "Case 3: purchased_auto_solves persisted")
	_assert(gs2.has_granted_purchase_token("tok_rt_1"), "Case 3: consumed token persisted")
	_assert(not FileAccess.file_exists(TMP_SAVE + ".tmp"), "Case 3: no lingering .tmp file after atomic save")

	# --- Case 4: Corrupted JSON save recovery ---
	var cf := FileAccess.open(TMP_CORRUPT, FileAccess.WRITE)
	cf.store_string("{not valid json!!!")
	cf.close()
	var gsc: Node = GameStateScript.new()
	gsc.set_save_path(TMP_CORRUPT)
	gsc._init_default_progress()
	gsc.load_save()
	_assert_eq(gsc.get_unlocked_planet_index(), 0, "Case 4: corrupt save keeps safe defaults")
	_assert_eq(gsc.get_hints_remaining(), GameStateScript.DEFAULT_HINTS, "Case 4: corrupt save keeps default hints")

	# --- Case 5: Legacy flat save migration ---
	var lf := FileAccess.open(TMP_LEGACY, FileAccess.WRITE)
	lf.store_string(JSON.stringify({
		"unlocked_planet_index": 2,
		"keys_collected": ["kim", "moc"],
		"highest_level": {"kim": 5, "moc": 4, "thuy": 1, "hoa": 1, "tho": 1, "trai_dat": 1},
		"stars": {"kim_1": 3, "kim_2": 2},
		"surge_charges": 3,
		"hints_remaining": 7,
		"auto_solves_remaining": 4,
		"seen_intro": true,
	}))
	lf.close()
	var gsl: Node = GameStateScript.new()
	gsl.set_save_path(TMP_LEGACY)
	gsl._init_default_progress()
	gsl.load_save()
	_assert_eq(gsl.get_unlocked_planet_index(), 2, "Case 5: legacy unlocked_planet_index migrated")
	_assert_eq(gsl.get_keys_collected().size(), 2, "Case 5: legacy keys_collected migrated")
	_assert_eq(gsl.get_hints_remaining(GameStateScript.DIFFICULTY_EASY), 7, "Case 5: legacy hints migrated to easy")
	_assert_eq(gsl.get_hints_remaining(GameStateScript.DIFFICULTY_HARD), GameStateScript.DEFAULT_HINTS, "Case 5: hard bucket gets clean default hints")
	_assert_eq(gsl.get_auto_solves_remaining(GameStateScript.DIFFICULTY_EASY), 4, "Case 5: legacy auto_solves migrated to easy")
	_assert(bool(gsl.progress["easy"]["completed_levels"].get("kim_1", false)), "Case 5: legacy stars converted to completed_levels")

	# --- Case 6: Easy vs Hard isolation & consumable bounds ---
	gs.set_difficulty(GameStateScript.DIFFICULTY_HARD)
	_assert_eq(gs.get_difficulty(), GameStateScript.DIFFICULTY_HARD, "Case 6: switched to hard")
	_assert_eq(gs.get_hints_remaining(), GameStateScript.DEFAULT_HINTS, "Case 6: hard hints isolated from easy")
	_assert_eq(gs.get_surge_charges(), 0, "Case 6: hard surges isolated from easy")
	var hints_before_neg: int = gs.get_hints_remaining()
	gs.add_hints(-5)
	_assert_eq(gs.get_hints_remaining(), hints_before_neg, "Case 6: add_hints ignores negative amount")
	while gs.consume_hint():
		pass
	_assert_eq(gs.get_hints_remaining(), 0, "Case 6: consume_hint drains cleanly to 0")
	_assert(not gs.consume_hint(), "Case 6: consume_hint returns false at 0")

	# --- Case 7: Level completion, first clear vs replay, best_moves, stars ---
	gs.set_difficulty(GameStateScript.DIFFICULTY_EASY)
	gs.reset_current_mode_progress(GameStateScript.DIFFICULTY_EASY)
	_assert_eq(gs.get_purchased_auto_solves(), 3, "Case 7: reset preserves purchased_auto_solves")
	_assert(gs.is_ads_removed(), "Case 7: reset preserves remove_ads")

	var att1: int = gs.record_level_attempt("kim", 1)
	var att2: int = gs.record_level_attempt("kim", 1)
	_assert_eq(att1, 1, "Case 7: first attempt recorded as 1")
	_assert_eq(att2, 2, "Case 7: second attempt recorded as 2")

	var res1: Dictionary = gs.complete_level("kim", 1, 999)
	_assert(bool(res1["first_clear"]), "Case 7: first clear flag true")
	_assert_eq(int(res1["stars"]), 1, "Case 7: high move count gives 1 star")
	_assert_eq(int(res1["best_moves"]), 999, "Case 7: initial best_moves recorded")
	_assert_eq(gs.get_highest_level("kim"), 2, "Case 7: highest_level advanced to 2")
	_assert(gs.get_planet_key_energy_ratio("kim") > 0.0, "Case 7: planet key energy increased")

	var res2: Dictionary = gs.complete_level("kim", 1, 1)
	_assert(not bool(res2["first_clear"]), "Case 7: replay first_clear is false")
	_assert_eq(int(res2["reward_hints"]), 0, "Case 7: replay does NOT grant first-clear hints")
	_assert_eq(int(res2["reward_surges"]), 0, "Case 7: replay does NOT grant first-clear surges")
	_assert_eq(int(res2["best_moves"]), 1, "Case 7: replay updates best_moves to lower value")
	_assert_eq(int(gs.get_level_stats("kim", 1)["stars"]), 3, "Case 7: best stars upgraded to 3")
	_assert_eq(int(gs.get_level_stats("kim", 1)["clears"]), 2, "Case 7: clears incremented to 2")

	var res3: Dictionary = gs.complete_level("kim", 1, 50)
	_assert_eq(int(res3["best_moves"]), 1, "Case 7: worse replay does NOT overwrite best_moves")
	_assert_eq(int(gs.get_level_stats("kim", 1)["stars"]), 3, "Case 7: worse replay does NOT downgrade stars")

	# --- Case 8: Chapter unlock & final ending ---
	_assert(gs.is_planet_unlocked("kim"), "Case 8: kim initially unlocked")
	_assert(not gs.is_planet_unlocked("moc"), "Case 8: moc initially locked")
	var total_kim: int = gs.get_total_levels("kim")
	var k_res: Dictionary = gs.complete_level("kim", total_kim, 20)
	_assert(bool(k_res["awarded_key"]), "Case 8: clearing final kim level awards key")
	_assert(gs.is_planet_unlocked("moc"), "Case 8: clearing kim unlocks moc")
	_assert_eq(gs.get_planet_key_energy_ratio("kim"), 1.0, "Case 8: kim energy ratio is 1.0 with key")
	var k_res_replay: Dictionary = gs.complete_level("kim", total_kim, 20)
	_assert(not bool(k_res_replay["awarded_key"]), "Case 8: replaying final kim level does NOT re-award key")

	var total_earth: int = gs.get_total_levels("trai_dat")
	var end_res: Dictionary = gs.complete_level("trai_dat", total_earth, 25)
	_assert(bool(end_res["triggered_ending"]), "Case 8: final trai_dat level triggers ending")
	_assert(gs.is_life_restored(), "Case 8: life_restored becomes true")
	_assert_eq(int(end_res["reward_hints"]), 0, "Case 8: ending grants 0 bonus hints")
	_assert_eq(int(end_res["reward_surges"]), 0, "Case 8: ending grants 0 bonus surges")
	_assert_eq(int(end_res["reward_auto_solves"]), 0, "Case 8: ending grants 0 bonus auto_solves")

	# --- Case 9: Remove Ads soft-offer after interstitials & 24h cooldown ---
	var gs_so: Node = GameStateScript.new()
	gs_so.set_save_path(TMP_SAVE)
	gs_so._init_default_progress()
	var t0: int = 1700000000
	_assert(not gs_so.can_show_remove_ads_soft_offer(t0), "Case 9: 0 interstitials -> false")
	_assert_eq(gs_so.record_interstitial_shown(), 1, "Case 9: record_interstitial_shown -> 1")
	_assert(gs_so.can_show_remove_ads_soft_offer(t0), "Case 9: 1 interstitial -> true")

	gs_so.mark_remove_ads_soft_offer_shown(t0)
	_assert(not gs_so.can_show_remove_ads_soft_offer(t0 + GameStateScript.REMOVE_ADS_SOFT_OFFER_COOLDOWN_SEC - 1), "Case 9: within 24h cooldown -> false")
	_assert(gs_so.can_show_remove_ads_soft_offer(t0 + GameStateScript.REMOVE_ADS_SOFT_OFFER_COOLDOWN_SEC), "Case 9: at >= 24h cooldown -> true")

	var gs_so_reload: Node = GameStateScript.new()
	gs_so_reload.set_save_path(TMP_SAVE)
	gs_so_reload._init_default_progress()
	gs_so_reload.load_save()
	_assert_eq(int(gs_so_reload.progress.get("last_remove_ads_offer_unix", 0)), t0, "Case 9: last_remove_ads_offer_unix persisted across save/load")
	gs_so_reload.session_interstitials_shown = GameStateScript.REMOVE_ADS_SOFT_OFFER_AFTER_INTERSTITIALS
	_assert(not gs_so_reload.can_show_remove_ads_soft_offer(t0 + 1000), "Case 9: persisted cooldown blocks soft offer")
	_assert(gs_so_reload.can_show_remove_ads_soft_offer(t0 + GameStateScript.REMOVE_ADS_SOFT_OFFER_COOLDOWN_SEC), "Case 9: persisted cooldown expires after 24h")

	gs_so.reset_remove_ads_soft_offer_state()
	_assert_eq(gs_so.session_interstitials_shown, 0, "Case 9: reset_remove_ads_soft_offer_state clears counter")
	_assert_eq(int(gs_so.progress.get("last_remove_ads_offer_unix", -1)), 0, "Case 9: reset_remove_ads_soft_offer_state clears cooldown")
	gs_so.record_interstitial_shown()
	_assert(gs_so.can_show_remove_ads_soft_offer(t0 + 10), "Case 9: eligible immediately after reset + 1 interstitial")

	gs_so.set_ads_removed(true)
	_assert(not gs_so.can_show_remove_ads_soft_offer(t0 + GameStateScript.REMOVE_ADS_SOFT_OFFER_COOLDOWN_SEC + 100), "Case 9: ads_removed=true -> always false")
	gs_so.free()
	gs_so_reload.free()

	# --- Case 10: Energy Exchange (Hints & Auto-Solve, mode separation, signal, save/load) ---
	var gs_ex: Node = GameStateScript.new()
	gs_ex.set_save_path(TMP_SAVE)
	gs_ex._init_default_progress()
	var emitted_surges: Array[int] = []
	gs_ex.surge_charges_changed.connect(func(amt: int) -> void: emitted_surges.append(amt))

	# Insufficient energy -> returns false, no change, no signal
	gs_ex.set_difficulty(GameStateScript.DIFFICULTY_EASY)
	var base_hints: int = gs_ex.get_hints_remaining()
	var base_autos: int = gs_ex.get_auto_solves_remaining()
	_assert(not gs_ex.exchange_energy_for_hints(), "Case 10: 0 energy -> exchange hints false")
	_assert(not gs_ex.exchange_energy_for_auto_solve(), "Case 10: 0 energy -> exchange auto_solve false")
	_assert_eq(gs_ex.get_hints_remaining(), base_hints, "Case 10: hints unchanged on failed exchange")
	_assert_eq(gs_ex.get_auto_solves_remaining(), base_autos, "Case 10: auto_solves unchanged on failed exchange")
	_assert_eq(emitted_surges.size(), 0, "Case 10: no signal on failed exchange")

	# Add 7 energy in Normal mode -> exchange hints (-2, +3) and auto_solve (-5, +1)
	gs_ex.add_surge_charges(7, GameStateScript.DIFFICULTY_EASY)
	_assert_eq(emitted_surges.size(), 1, "Case 10: add_surge_charges emits signal")
	_assert_eq(emitted_surges[0], 7, "Case 10: signal reports 7 surges")

	_assert(gs_ex.exchange_energy_for_hints(GameStateScript.DIFFICULTY_EASY), "Case 10: exchange hints succeeds")
	_assert_eq(gs_ex.get_surge_charges(GameStateScript.DIFFICULTY_EASY), 5, "Case 10: 7 - 2 = 5 surges")
	_assert_eq(gs_ex.get_hints_remaining(GameStateScript.DIFFICULTY_EASY), base_hints + GameStateScript.ENERGY_EXCHANGE_HINTS_AMOUNT, "Case 10: hints += 3")
	_assert_eq(emitted_surges.size(), 2, "Case 10: exchange hints emits signal")
	_assert_eq(emitted_surges[1], 5, "Case 10: signal reports 5 surges")

	_assert(gs_ex.exchange_energy_for_auto_solve(GameStateScript.DIFFICULTY_EASY), "Case 10: exchange auto_solve succeeds")
	_assert_eq(gs_ex.get_surge_charges(GameStateScript.DIFFICULTY_EASY), 0, "Case 10: 5 - 5 = 0 surges")
	_assert_eq(gs_ex.get_auto_solves_remaining(GameStateScript.DIFFICULTY_EASY), base_autos + GameStateScript.ENERGY_EXCHANGE_AUTO_SOLVE_AMOUNT, "Case 10: auto_solves += 1")
	_assert_eq(emitted_surges.size(), 3, "Case 10: exchange auto_solve emits signal")
	_assert_eq(emitted_surges[2], 0, "Case 10: signal reports 0 surges")

	# Challenge mode remains isolated from Normal mode exchanges
	_assert_eq(gs_ex.get_surge_charges(GameStateScript.DIFFICULTY_HARD), 0, "Case 10: Challenge surges unaffected")
	_assert_eq(gs_ex.get_hints_remaining(GameStateScript.DIFFICULTY_HARD), GameStateScript.DEFAULT_HINTS, "Case 10: Challenge hints unaffected")
	_assert_eq(gs_ex.get_auto_solves_remaining(GameStateScript.DIFFICULTY_HARD), GameStateScript.DEFAULT_AUTO_SOLVES, "Case 10: Challenge auto_solves unaffected")

	gs_ex.add_surge_charges(3, GameStateScript.DIFFICULTY_HARD)
	_assert(gs_ex.exchange_energy_for_hints(GameStateScript.DIFFICULTY_HARD), "Case 10: Challenge exchange hints succeeds")
	_assert_eq(gs_ex.get_surge_charges(GameStateScript.DIFFICULTY_HARD), 1, "Case 10: Challenge 3 - 2 = 1 surge")
	_assert_eq(gs_ex.get_hints_remaining(GameStateScript.DIFFICULTY_HARD), GameStateScript.DEFAULT_HINTS + GameStateScript.ENERGY_EXCHANGE_HINTS_AMOUNT, "Case 10: Challenge hints += 3")
	_assert(not gs_ex.exchange_energy_for_auto_solve(GameStateScript.DIFFICULTY_HARD), "Case 10: Challenge 1 surge < 5 -> false")

	# Verify persistence via save/load
	var gs_ex_reload: Node = GameStateScript.new()
	gs_ex_reload.set_save_path(TMP_SAVE)
	gs_ex_reload._init_default_progress()
	gs_ex_reload.load_save()
	_assert_eq(gs_ex_reload.get_surge_charges(GameStateScript.DIFFICULTY_EASY), 0, "Case 10: reload Normal surges == 0")
	_assert_eq(gs_ex_reload.get_hints_remaining(GameStateScript.DIFFICULTY_EASY), base_hints + GameStateScript.ENERGY_EXCHANGE_HINTS_AMOUNT, "Case 10: reload Normal hints persisted")
	_assert_eq(gs_ex_reload.get_auto_solves_remaining(GameStateScript.DIFFICULTY_EASY), base_autos + GameStateScript.ENERGY_EXCHANGE_AUTO_SOLVE_AMOUNT, "Case 10: reload Normal auto_solves persisted")
	_assert_eq(gs_ex_reload.get_surge_charges(GameStateScript.DIFFICULTY_HARD), 1, "Case 10: reload Challenge surges == 1")
	_assert_eq(gs_ex_reload.get_hints_remaining(GameStateScript.DIFFICULTY_HARD), GameStateScript.DEFAULT_HINTS + GameStateScript.ENERGY_EXCHANGE_HINTS_AMOUNT, "Case 10: reload Challenge hints persisted")
	gs_ex.free()
	gs_ex_reload.free()

	# Cleanup
	gs.free()
	gs2.free()
	gsc.free()
	gsl.free()
	_remove_user_file(TMP_SAVE)
	_remove_user_file(TMP_CORRUPT)
	_remove_user_file(TMP_LEGACY)

	print("==== GameState Tests: %d passed, %d failed ====" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
