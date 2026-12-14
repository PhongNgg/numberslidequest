extends SceneTree

## Headless unit tests for AdService (Poing AdMob v5.1.0 state machine).
## Run: godot --headless --path . -s tests/test_ad_service.gd

const AdServiceScript = preload("res://scripts/autoload/ad_service.gd")

var _passed: int = 0
var _failed: int = 0


class MockAudioManager extends Node:
	var paused: bool = false
	var pause_calls: int = 0
	var resume_calls: int = 0

	func set_ad_audio_paused(p: bool) -> void:
		paused = p
		if p:
			pause_calls += 1
		else:
			resume_calls += 1


class MockGameState extends Node:
	var hints_added: int = 0
	var auto_solves_added: int = 0

	func add_hints(amount: int) -> void:
		hints_added += amount

	func add_auto_solves(amount: int) -> void:
		auto_solves_added += amount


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


func _init() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var mock_audio := MockAudioManager.new()
	var mock_gs := MockGameState.new()

	var ad_svc: Node = AdServiceScript.new()
	ad_svc.name = "TestAdService"
	ad_svc._audio_manager_override = mock_audio
	ad_svc._game_state_override = mock_gs
	root.add_child(ad_svc)
	await process_frame

	# Drive SDK callbacks deterministically without auto-simulating
	ad_svc._force_manual_sdk_mode = true

	var hints_signals: Array[int] = []
	var revive_signals: Array[int] = []
	var auto_solve_signals: Array[int] = []
	var fail_signals: Array[String] = []
	var dismiss_count: Array[int] = [0]

	ad_svc.rewarded_ad_completed.connect(func(n: int) -> void: hints_signals.append(n))
	ad_svc.rewarded_revive_completed.connect(func(n: int) -> void: revive_signals.append(n))
	ad_svc.rewarded_auto_solve_completed.connect(func(n: int) -> void: auto_solve_signals.append(n))
	ad_svc.rewarded_ad_failed.connect(func(r: String) -> void: fail_signals.append(r))
	ad_svc.rewarded_ad_dismissed.connect(func() -> void: dismiss_count[0] += 1)

	# --- Case 1: showed -> reward_earned -> dismissed ---
	ad_svc.request_rewarded_hints()
	_assert(ad_svc.is_ad_in_progress(), "Case 1: ad_in_progress true after request")
	_assert(mock_audio.paused, "Case 1: audio paused on request")

	ad_svc.on_sdk_ad_showed()
	ad_svc.on_sdk_reward_earned()
	_assert_eq(hints_signals.size(), 0, "Case 1: does NOT emit reward early while ad is still showing")
	_assert(mock_audio.paused, "Case 1: audio remains paused until ad dismissed")

	ad_svc.on_sdk_ad_dismissed()
	_assert_eq(hints_signals.size(), 1, "Case 1: emits rewarded_ad_completed once after dismiss")
	_assert_eq(hints_signals[0], 3, "Case 1: reward amount is 3 hints")
	_assert_eq(mock_gs.hints_added, 3, "Case 1: GameState.add_hints called with 3")
	_assert(not mock_audio.paused, "Case 1: audio resumed after dismiss")
	_assert(not ad_svc.is_ad_in_progress(), "Case 1: ad_in_progress reset to false")
	_assert_eq(dismiss_count[0], 0, "Case 1: dismissed signal not emitted when reward granted")

	# --- Case 2: showed -> dismissed -> reward_earned late (+0.1s within 0.6s grace) ---
	ad_svc.request_rewarded_auto_solve()
	ad_svc.on_sdk_ad_showed()
	ad_svc.on_sdk_ad_dismissed()
	_assert_eq(auto_solve_signals.size(), 0, "Case 2: no auto_solve emitted yet before late reward")
	_assert_eq(dismiss_count[0], 0, "Case 2: no dismissed emitted during 0.6s grace window")
	_assert(ad_svc.is_ad_in_progress(), "Case 2: remains in progress during grace window")

	await create_timer(0.1).timeout
	ad_svc.on_sdk_reward_earned()
	_assert_eq(auto_solve_signals.size(), 1, "Case 2: late reward grants auto_solve once")
	_assert_eq(mock_gs.auto_solves_added, 1, "Case 2: GameState.add_auto_solves called with 1")
	_assert_eq(dismiss_count[0], 0, "Case 2: no dismissed emitted after late reward")
	_assert(not mock_audio.paused, "Case 2: audio resumed after late reward")
	_assert(not ad_svc.is_ad_in_progress(), "Case 2: ad_in_progress false after late reward")

	# Ensure grace timer was cancelled and doesn't fire later
	await create_timer(0.65).timeout
	_assert_eq(dismiss_count[0], 0, "Case 2: cancelled grace timer does not emit dismissed later")

	# --- Case 3: showed -> dismissed without reward -> grace timeout emits dismissed ---
	var hints_before := mock_gs.hints_added
	ad_svc.request_rewarded_hints()
	ad_svc.on_sdk_ad_showed()
	ad_svc.on_sdk_ad_dismissed()
	_assert_eq(dismiss_count[0], 0, "Case 3: waiting for grace period before emitting dismissed")

	await create_timer(0.7).timeout
	_assert_eq(dismiss_count[0], 1, "Case 3: emits rewarded_ad_dismissed once after 0.6s grace")
	_assert_eq(hints_signals.size(), 1, "Case 3: no extra hint reward emitted")
	_assert_eq(mock_gs.hints_added, hints_before, "Case 3: hints unchanged on early dismiss")
	_assert(not mock_audio.paused, "Case 3: audio resumed after grace dismiss")
	_assert(not ad_svc.is_ad_in_progress(), "Case 3: ad_in_progress false after grace dismiss")

	# --- Case 4: showed stops _load_timeout_timer (long ad never times out) ---
	ad_svc.request_rewarded_revive()
	_assert(not ad_svc._load_timeout_timer.is_stopped(), "Case 4: load timeout timer running while waiting to show")
	ad_svc.on_sdk_ad_showed()
	_assert(ad_svc._load_timeout_timer.is_stopped(), "Case 4: load timeout timer stopped immediately on ad showed")
	ad_svc.on_sdk_reward_earned()
	ad_svc.on_sdk_ad_dismissed()
	_assert_eq(revive_signals.size(), 1, "Case 4: revive reward emitted cleanly")
	_assert_eq(revive_signals[0], 8, "Case 4: revive grants 8 moves")

	# --- Case 5: load timeout emits rewarded_ad_failed("timeout") ---
	ad_svc.request_rewarded_hints()
	ad_svc._load_timeout_timer.start(0.08)
	await create_timer(0.18).timeout
	_assert_eq(fail_signals.size(), 1, "Case 5: timeout emits rewarded_ad_failed once")
	_assert_eq(fail_signals[0], "timeout", "Case 5: fail reason is 'timeout'")
	_assert(not ad_svc.is_ad_in_progress(), "Case 5: ad_in_progress reset after timeout")
	_assert(not mock_audio.paused, "Case 5: audio resumed after timeout")

	# --- Case 6: on_sdk_ad_failed("ad_show_failed") resets state & resumes audio ---
	ad_svc.request_rewarded_hints()
	_assert(mock_audio.paused, "Case 6: audio paused during ad request")
	ad_svc.on_sdk_ad_failed("ad_show_failed")
	_assert_eq(fail_signals.size(), 2, "Case 6: emits rewarded_ad_failed for ad_show_failed")
	_assert_eq(fail_signals[1], "ad_show_failed", "Case 6: fail reason is 'ad_show_failed'")
	_assert(not ad_svc.is_ad_in_progress(), "Case 6: ad_in_progress reset after ad_show_failed")
	_assert(not mock_audio.paused, "Case 6: audio resumed after ad_show_failed")

	# --- Case 7: Double-tap guard ignores concurrent requests ---
	ad_svc.request_rewarded_hints()
	var gen_before: int = ad_svc._ad_gen
	var kind_before: int = int(ad_svc._active_reward_kind)
	ad_svc.request_rewarded_auto_solve()
	ad_svc.request_rewarded_revive()
	_assert_eq(ad_svc._ad_gen, gen_before, "Case 7: concurrent requests do not increment _ad_gen")
	_assert_eq(int(ad_svc._active_reward_kind), kind_before, "Case 7: concurrent requests do not overwrite active reward kind")
	ad_svc.on_sdk_ad_showed()
	ad_svc.on_sdk_reward_earned()
	ad_svc.on_sdk_ad_dismissed()
	_assert_eq(hints_signals.size(), 2, "Case 7: original hints request completed")
	_assert_eq(auto_solve_signals.size(), 1, "Case 7: ignored auto_solve did not emit")
	_assert_eq(revive_signals.size(), 1, "Case 7: ignored revive did not emit")

	# --- Case 8: Banner default auto-visible & show / hide / destroy ---
	var banner_heights: Array[int] = []
	ad_svc.banner_height_changed.connect(func(h: int) -> void: banner_heights.append(h))

	_assert(ad_svc.is_banner_visible(), "Case 8: banner auto-enabled by default")
	_assert_eq(ad_svc.get_banner_safe_height(), AdServiceScript.BANNER_SAFE_HEIGHT_PX, "Case 8: default safe height reserves BANNER_SAFE_HEIGHT_PX")

	ad_svc.hide_banner()
	_assert(not ad_svc.is_banner_visible(), "Case 8: banner hidden after hide_banner()")
	_assert_eq(ad_svc.get_banner_safe_height(), 0, "Case 8: safe height is 0 after hide_banner()")
	_assert_eq(banner_heights.size(), 1, "Case 8: hide_banner emits banner_height_changed")
	_assert_eq(banner_heights[0], 0, "Case 8: hide_banner emits 0")

	ad_svc.show_banner()
	_assert(ad_svc.is_banner_visible(), "Case 8: banner visible after show_banner()")
	_assert_eq(ad_svc.get_banner_safe_height(), AdServiceScript.BANNER_SAFE_HEIGHT_PX, "Case 8: safe height matches BANNER_SAFE_HEIGHT_PX")
	_assert_eq(banner_heights.size(), 2, "Case 8: show_banner emits banner_height_changed")
	_assert_eq(banner_heights[1], AdServiceScript.BANNER_SAFE_HEIGHT_PX, "Case 8: emitted height is BANNER_SAFE_HEIGHT_PX")

	ad_svc.destroy_banner()
	_assert(not ad_svc.is_banner_visible(), "Case 8: banner not visible after destroy_banner()")
	_assert(not ad_svc.is_banner_loaded(), "Case 8: banner_loaded false after destroy_banner()")
	_assert_eq(ad_svc.get_banner_safe_height(), 0, "Case 8: safe height is 0 after destroy_banner()")
	_assert_eq(banner_heights[banner_heights.size() - 1], 0, "Case 8: destroy_banner emits 0")

	# --- Case 9: try_show_interstitial rules (grace level < 4, watched rewarded, pacing + cooldown) ---
	var inter_closed_events: Array[bool] = []
	ad_svc.interstitial_ad_closed.connect(func(shown: bool) -> void: inter_closed_events.append(shown))

	# 9a. Grace period: completed_level_index < 4 must NOT show, must still call on_closed
	ad_svc.on_level_started()
	var cb_calls: Array[int] = [0]
	ad_svc.try_show_interstitial(2, func() -> void: cb_calls[0] += 1)
	_assert_eq(cb_calls[0], 1, "Case 9a: grace level < 4 still invokes on_closed immediately")
	_assert(not ad_svc.is_interstitial_showing(), "Case 9a: grace level < 4 does not show interstitial")
	_assert_eq(inter_closed_events.size(), 0, "Case 9a: no interstitial_ad_closed emitted when skipped")

	# 9b. Watched rewarded this level must NOT show interstitial, must still call on_closed
	ad_svc.on_level_started()
	ad_svc._watched_rewarded_this_level = true
	ad_svc._levels_since_interstitial = AdServiceScript.INTERSTITIAL_EVERY_N_LEVELS
	ad_svc._last_interstitial_time_sec = -9999.0
	ad_svc.try_show_interstitial(10, func() -> void: cb_calls[0] += 1)
	_assert_eq(cb_calls[0], 2, "Case 9b: watched_rewarded_this_level still invokes on_closed")
	_assert(not ad_svc.is_interstitial_showing(), "Case 9b: watched_rewarded_this_level skips interstitial")

	# 9c. Eligible level (>= 4, pacing met, cooldown met, no rewarded watched) shows interstitial and calls on_closed on dismiss
	ad_svc.on_level_started()
	ad_svc._levels_since_interstitial = AdServiceScript.INTERSTITIAL_EVERY_N_LEVELS - 1
	ad_svc._last_interstitial_time_sec = -9999.0
	ad_svc.try_show_interstitial(5, func() -> void: cb_calls[0] += 1)
	_assert(ad_svc.is_interstitial_showing(), "Case 9c: eligible try_show_interstitial starts showing")
	_assert(ad_svc.is_ad_in_progress(), "Case 9c: is_ad_in_progress true while interstitial showing")
	_assert(mock_audio.paused, "Case 9c: audio paused while interstitial showing")
	_assert_eq(cb_calls[0], 2, "Case 9c: on_closed not called before dismiss")
	ad_svc.on_sdk_interstitial_showed()
	ad_svc.on_sdk_interstitial_dismissed()
	_assert_eq(cb_calls[0], 3, "Case 9c: on_closed called once on dismiss")
	_assert(not ad_svc.is_interstitial_showing(), "Case 9c: interstitial_showing reset after dismiss")
	_assert(not mock_audio.paused, "Case 9c: audio resumed after interstitial dismiss")
	_assert_eq(inter_closed_events.size(), 1, "Case 9c: interstitial_ad_closed emitted once")
	_assert(inter_closed_events[0], "Case 9c: interstitial_ad_closed(true) on dismiss")

	# --- Case 10: force_show_interstitial pauses/resumes audio and calls on_closed once ---
	var force_cb_calls: Array[int] = [0]
	ad_svc.force_show_interstitial(func() -> void: force_cb_calls[0] += 1)
	_assert(ad_svc.is_interstitial_showing(), "Case 10: force_show_interstitial bypasses cooldown/pacing")
	_assert(mock_audio.paused, "Case 10: audio paused on force_show_interstitial")
	ad_svc.on_sdk_interstitial_showed()
	ad_svc.on_sdk_interstitial_dismissed()
	_assert_eq(force_cb_calls[0], 1, "Case 10: force_show_interstitial invokes on_closed exactly once")
	_assert(not mock_audio.paused, "Case 10: audio resumed after force_show_interstitial dismiss")
	_assert(not ad_svc.is_ad_in_progress(), "Case 10: is_ad_in_progress false after force dismiss")

	# --- Case 11: Double dismiss guard during 0.6s grace window ---
	var dismiss_before_c11: int = dismiss_count[0]
	ad_svc.request_rewarded_hints()
	ad_svc.on_sdk_ad_showed()
	ad_svc.on_sdk_ad_dismissed()
	ad_svc.on_sdk_ad_dismissed()
	await create_timer(0.7).timeout
	_assert_eq(dismiss_count[0], dismiss_before_c11 + 1, "Case 11: double dismiss in grace window emits rewarded_ad_dismissed only once")
	_assert(not ad_svc.is_ad_in_progress(), "Case 11: ad_in_progress reset after grace dismiss")

	# --- Case 12: Timeout guards (Rewarded after showed & Interstitial show timeout) ---
	var hints_before_c12: int = hints_signals.size()
	var fails_before_c12: int = fail_signals.size()
	ad_svc.request_rewarded_hints()
	ad_svc.on_sdk_ad_showed()
	ad_svc._on_load_timeout()
	_assert_eq(fail_signals.size(), fails_before_c12, "Case 12a: _on_load_timeout after showed is no-op")
	_assert(ad_svc.is_ad_in_progress(), "Case 12a: rewarded stays in progress after no-op timeout")
	ad_svc.on_sdk_reward_earned()
	ad_svc.on_sdk_ad_dismissed()
	_assert_eq(hints_signals.size(), hints_before_c12 + 1, "Case 12a: rewarded still grants reward after no-op timeout")

	var inter_events_before_c12: int = inter_closed_events.size()
	var timeout_cb_calls: Array[int] = [0]
	ad_svc.force_show_interstitial(func() -> void: timeout_cb_calls[0] += 1)
	_assert(ad_svc.is_interstitial_showing(), "Case 12b: interstitial showing before timeout")
	_assert(mock_audio.paused, "Case 12b: audio paused while waiting for interstitial show")
	ad_svc._on_interstitial_show_timeout()
	_assert_eq(timeout_cb_calls[0], 1, "Case 12b: interstitial show timeout invokes callback once")
	_assert(not mock_audio.paused, "Case 12b: audio resumed on interstitial show timeout")
	_assert(not ad_svc.is_ad_in_progress(), "Case 12b: is_ad_in_progress false after interstitial show timeout")
	_assert_eq(inter_closed_events.size(), inter_events_before_c12 + 1, "Case 12b: interstitial_ad_closed emitted once")
	_assert(not inter_closed_events[inter_closed_events.size() - 1], "Case 12b: interstitial_ad_closed(false) on show timeout")

	# --- Case 13: 3 consecutive wins (lv 4 -> lv 5 -> lv 6, cooldown elapsed) triggers interstitial on 3rd win ---
	ad_svc._levels_since_interstitial = 0
	ad_svc._last_interstitial_time_sec = -9999.0
	var seq_cb_calls: Array[int] = [0]

	# Win 1: lv 4 (1/3 -> skip, invoke on_closed immediately)
	ad_svc.on_level_started()
	ad_svc.try_show_interstitial(4, func() -> void: seq_cb_calls[0] += 1)
	_assert(not ad_svc.is_interstitial_showing(), "Case 13: lv 4 (1/3) does not show interstitial")
	_assert_eq(seq_cb_calls[0], 1, "Case 13: lv 4 invokes on_closed immediately")

	# Win 2: lv 5 (2/3 -> skip, invoke on_closed immediately)
	ad_svc.on_level_started()
	ad_svc.try_show_interstitial(5, func() -> void: seq_cb_calls[0] += 1)
	_assert(not ad_svc.is_interstitial_showing(), "Case 13: lv 5 (2/3) does not show interstitial")
	_assert_eq(seq_cb_calls[0], 2, "Case 13: lv 5 invokes on_closed immediately")

	var stats_before_win3: Dictionary = ad_svc.get_interstitial_debug_stats()
	_assert_eq(int(stats_before_win3["levels"]), 2, "Case 13: debug stats reports levels=2 before 3rd win")
	_assert_eq(int(stats_before_win3["every_n"]), 3, "Case 13: debug stats reports every_n=3")

	# Win 3: lv 6 (3/3 -> show interstitial, invoke on_closed once after dismiss)
	ad_svc.on_level_started()
	ad_svc.try_show_interstitial(6, func() -> void: seq_cb_calls[0] += 1)
	_assert(ad_svc.is_interstitial_showing(), "Case 13: lv 6 (3/3) triggers interstitial")
	_assert_eq(seq_cb_calls[0], 2, "Case 13: lv 6 waits for dismiss before calling on_closed")
	ad_svc.on_sdk_interstitial_showed()
	ad_svc.on_sdk_interstitial_dismissed()
	_assert_eq(seq_cb_calls[0], 3, "Case 13: lv 6 invokes on_closed exactly once after dismiss")
	_assert(not ad_svc.is_interstitial_showing(), "Case 13: interstitial reset after lv 6 dismiss")

	# Cleanup
	ad_svc.free()
	mock_gs.free()
	mock_audio.free()

	print("AdService unit tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
