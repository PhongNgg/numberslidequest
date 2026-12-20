extends SceneTree

## Headless unit tests for BillingManager (GodotGooglePlayBilling v3.3.0)
## and AdService remove_ads integration.
## Run: godot --headless --path . -s tests/test_billing_manager.gd

const BillingManagerScript = preload("res://scripts/autoload/billing_manager.gd")
const AdServiceScript = preload("res://scripts/autoload/ad_service.gd")
const GameStateScript = preload("res://scripts/autoload/game_state.gd")

var _passed: int = 0
var _failed: int = 0


class MockGameState extends Node:
	signal ads_removed_changed(removed: bool)

	var ads_removed: bool = false
	var auto_solves: int = 0
	var granted_tokens: Array[String] = []
	var grant_calls: int = 0

	func is_ads_removed() -> bool:
		return ads_removed

	func set_ads_removed(removed: bool, _save_immediately: bool = true) -> void:
		if ads_removed == removed:
			return
		ads_removed = removed
		ads_removed_changed.emit(removed)

	func add_auto_solves(amount: int) -> void:
		auto_solves += amount

	func grant_auto_solves_for_token(amount: int, token: String, _mode: String = "") -> bool:
		grant_calls += 1
		if not token.is_empty() and granted_tokens.has(token):
			return false
		auto_solves += maxi(0, amount)
		if not token.is_empty():
			granted_tokens.append(token)
		return true

	func has_granted_purchase_token(token: String) -> bool:
		return granted_tokens.has(token)

	func mark_purchase_token_granted(token: String, _save_immediately: bool = true) -> void:
		if not granted_tokens.has(token):
			granted_tokens.append(token)


class MockBillingClient extends Node:
	signal connected
	signal disconnected
	signal connect_error(response_code: int, debug_message: String)
	signal query_product_details_response(response: Dictionary)
	signal query_purchases_response(response: Dictionary)
	signal on_purchase_updated(response: Dictionary)
	signal consume_purchase_response(response: Dictionary)
	signal acknowledge_purchase_response(response: Dictionary)

	var acknowledged_tokens: Array[String] = []
	var consumed_tokens: Array[String] = []
	var query_purchases_calls: int = 0

	func acknowledge_purchase(token: String) -> void:
		acknowledged_tokens.append(token)

	func consume_purchase(token: String) -> void:
		consumed_tokens.append(token)

	func query_purchases(_product_type: int) -> void:
		query_purchases_calls += 1

	func end_connection() -> void:
		pass


class MockInterstitialAd extends InterstitialAd:
	var destroyed: bool = false

	func _init() -> void:
		super(0)

	func register_callbacks() -> void:
		pass

	func destroy() -> void:
		destroyed = true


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
	var mock_gs := MockGameState.new()
	var billing: Node = BillingManagerScript.new()
	billing.name = "TestBillingManager"
	billing._game_state_override = mock_gs
	root.add_child(billing)

	var ad_svc: Node = AdServiceScript.new()
	ad_svc.name = "TestAdServiceForIAP"
	ad_svc._game_state_override = mock_gs
	root.add_child(ad_svc)
	await process_frame

	var succeeded: Array[String] = []
	var pending: Array[String] = []
	var cancelled: Array[String] = []
	var failed: Array[Dictionary] = []
	var restores: Array[Dictionary] = []
	var prices: Dictionary = {}
	billing.purchase_succeeded.connect(func(pid: String) -> void: succeeded.append(pid))
	billing.purchase_pending.connect(func(pid: String) -> void: pending.append(pid))
	billing.purchase_cancelled.connect(func(pid: String) -> void: cancelled.append(pid))
	billing.purchase_failed.connect(func(pid: String, reason: String) -> void: failed.append({"pid": pid, "reason": reason}))
	billing.restore_completed.connect(func(status: int, reason: String) -> void: restores.append({"status": status, "reason": reason}))
	billing.product_price_updated.connect(func(pid: String, p: String) -> void: prices[pid] = p)

	# --- Case 1: Mock prices & store ready ---
	_assert(billing.is_store_ready(), "Case 1: store ready in mock mode")
	_assert_eq(billing.get_formatted_price(BillingManagerScript.PRODUCT_REMOVE_ADS), "$2.99", "Case 1: mock price for remove_ads")
	_assert_eq(billing.get_formatted_price(BillingManagerScript.PRODUCT_AUTO_SOLVE_PACK), "$0.99", "Case 1: mock price for auto_solve_pack_3")

	# --- Case 2: Mock purchase auto_solve_pack_3 grants +3 ---
	billing.purchase_auto_solve_pack()
	_assert_eq(mock_gs.auto_solves, 3, "Case 2: mock auto_solve_pack_3 grants +3")
	_assert_eq(succeeded.back(), BillingManagerScript.PRODUCT_AUTO_SOLVE_PACK, "Case 2: emitted purchase_succeeded for auto_solve_pack_3")

	# --- Case 3: Mock purchase remove_ads disables banner & interstitial, keeps rewarded ---
	_assert(ad_svc.is_banner_visible(), "Case 3: banner initially visible before remove_ads")
	billing.purchase_remove_ads()
	_assert(mock_gs.is_ads_removed(), "Case 3: remove_ads persisted in GameState")
	_assert(not ad_svc.is_banner_visible(), "Case 3: banner disabled after remove_ads")
	_assert_eq(ad_svc.get_banner_safe_height(), 0, "Case 3: banner safe height is 0 after remove_ads")

	ad_svc.show_banner()
	_assert(not ad_svc.is_banner_visible(), "Case 3: show_banner ignored when remove_ads active")

	var inter_closed: Array[bool] = [false]
	ad_svc.force_show_interstitial(func() -> void: inter_closed[0] = true)
	_assert(inter_closed[0], "Case 3: force_show_interstitial skips cleanly & invokes callback when remove_ads active")

	# Rewarded Auto-Solve should still work even with remove_ads = true
	ad_svc._force_manual_sdk_mode = true
	var auto_before := mock_gs.auto_solves
	ad_svc.request_rewarded_auto_solve()
	_assert(ad_svc.is_ad_in_progress(), "Case 3: rewarded ad still runs when remove_ads active")
	ad_svc.on_sdk_ad_showed()
	ad_svc.on_sdk_reward_earned()
	ad_svc.on_sdk_ad_dismissed()
	_assert_eq(mock_gs.auto_solves, auto_before + 1, "Case 3: rewarded auto_solve still grants +1 when remove_ads active")

	# --- Case 4: Billing Library 9.x price payload extraction ---
	var mock_client := MockBillingClient.new()
	billing._client = mock_client
	billing.add_child(mock_client)
	billing._is_mock_mode = false
	billing._is_android_runtime = true
	billing._on_query_product_details_response({
		"response_code": 0,
		"product_details": [
			{
				"product_id": BillingManagerScript.PRODUCT_REMOVE_ADS,
				"one_time_purchase_offer_details_list": [{"formatted_price": "49.000 ₫"}],
			},
			{
				"product_id": BillingManagerScript.PRODUCT_AUTO_SOLVE_PACK,
				"one_time_purchase_offer_details_list": [{"formatted_price": "25.000 ₫"}],
			},
		],
	})
	_assert_eq(billing.get_formatted_price(BillingManagerScript.PRODUCT_REMOVE_ADS), "49.000 ₫", "Case 4: extracts v9.x price for remove_ads")
	_assert_eq(billing.get_formatted_price(BillingManagerScript.PRODUCT_AUTO_SOLVE_PACK), "25.000 ₫", "Case 4: extracts v9.x price for auto_solve_pack_3")

	# --- Case 5: Consumable token dedupe & consume_purchase ---
	var solves_before := mock_gs.auto_solves
	billing._on_purchase_updated({
		"response_code": 0,
		"purchases": [{
			"product_ids": [BillingManagerScript.PRODUCT_AUTO_SOLVE_PACK],
			"purchase_state": 1,
			"purchase_token": "tok_auto_123",
			"is_acknowledged": false,
		}],
	})
	_assert_eq(mock_gs.auto_solves, solves_before + 3, "Case 5: grants +3 on valid consumable purchase")
	_assert(mock_client.consumed_tokens.has("tok_auto_123"), "Case 5: calls consume_purchase for consumable")

	# Re-deliver same token via query_purchases -> must NOT double-grant
	billing._on_query_purchases_response({
		"response_code": 0,
		"purchases": [{
			"product_ids": [BillingManagerScript.PRODUCT_AUTO_SOLVE_PACK],
			"purchase_state": 1,
			"purchase_token": "tok_auto_123",
			"is_acknowledged": false,
		}],
	})
	_assert_eq(mock_gs.auto_solves, solves_before + 3, "Case 5: does NOT double-grant already granted consumable token")

	# --- Case 6: Non-consumable acknowledge_purchase ---
	mock_gs.set_ads_removed(false)
	billing._on_purchase_updated({
		"response_code": 0,
		"purchases": [{
			"product_ids": [BillingManagerScript.PRODUCT_REMOVE_ADS],
			"purchase_state": 1,
			"purchase_token": "tok_noads_456",
			"is_acknowledged": false,
		}],
	})
	_assert(mock_gs.is_ads_removed(), "Case 6: sets ads_removed true on purchased non-consumable")
	_assert(mock_client.acknowledged_tokens.has("tok_noads_456"), "Case 6: calls acknowledge_purchase for non-consumable")

	# --- Case 7: Cancelled & pending states ---
	billing._active_purchase_product_id = BillingManagerScript.PRODUCT_AUTO_SOLVE_PACK
	billing._on_purchase_updated({"response_code": 1})
	_assert_eq(cancelled.back(), BillingManagerScript.PRODUCT_AUTO_SOLVE_PACK, "Case 7: emits purchase_cancelled on USER_CANCELED")

	billing._on_purchase_updated({
		"response_code": 0,
		"purchases": [{
			"product_ids": [BillingManagerScript.PRODUCT_AUTO_SOLVE_PACK],
			"purchase_state": 2,
			"purchase_token": "tok_pending_789",
			"is_acknowledged": false,
		}],
	})
	_assert_eq(pending.back(), BillingManagerScript.PRODUCT_AUTO_SOLVE_PACK, "Case 7: emits purchase_pending on PENDING")

	# --- Case 8: ITEM_ALREADY_OWNED with empty _active_purchase_product_id must NOT set ads_removed = true ---
	mock_gs.set_ads_removed(false)
	billing._active_purchase_product_id = ""
	var queries_before := mock_client.query_purchases_calls
	billing._on_purchase_updated({"response_code": 7})
	_assert(not mock_gs.is_ads_removed(), "Case 8: ITEM_ALREADY_OWNED with empty product id does NOT set ads_removed = true")
	_assert_eq(mock_client.query_purchases_calls, queries_before + 1, "Case 8: ITEM_ALREADY_OWNED triggers query_purchases to verify")

	# --- Case 9: Consumable PURCHASED with empty token must NOT grant ---
	var solves_before_empty_tok := mock_gs.auto_solves
	var succeeded_before_empty_tok := succeeded.size()
	billing._on_purchase_updated({
		"response_code": 0,
		"purchases": [{
			"product_ids": [BillingManagerScript.PRODUCT_AUTO_SOLVE_PACK],
			"purchase_state": 1,
			"purchase_token": "",
			"is_acknowledged": false,
		}],
	})
	_assert_eq(mock_gs.auto_solves, solves_before_empty_tok, "Case 9: empty token consumable does NOT grant")
	_assert_eq(succeeded.size(), succeeded_before_empty_tok, "Case 9: empty token consumable does NOT emit purchase_succeeded")

	# --- Case 10: Purchase & Restore timeouts clear busy state and emit timeout ---
	billing._purchase_in_flight = true
	billing._active_purchase_product_id = BillingManagerScript.PRODUCT_AUTO_SOLVE_PACK
	billing._on_purchase_timeout()
	_assert(not billing.is_busy(), "Case 10a: purchase timeout clears is_busy()")
	_assert_eq(failed.back()["pid"], BillingManagerScript.PRODUCT_AUTO_SOLVE_PACK, "Case 10a: purchase timeout emits product id")
	_assert_eq(failed.back()["reason"], "timeout", "Case 10a: purchase timeout emits reason 'timeout'")

	billing._restore_in_flight = true
	billing._on_restore_timeout()
	_assert(not billing.is_busy(), "Case 10b: restore timeout clears is_busy()")
	_assert_eq(restores.back()["status"], BillingManagerScript.RestoreResult.ERROR, "Case 10b: restore timeout emits ERROR")
	_assert_eq(restores.back()["reason"], "timeout", "Case 10b: restore timeout emits reason 'timeout'")

	# --- Case 11: ack/consume failures keep token pending, clear in-flight, and schedule retry ---
	billing._pending_ack_tokens["tok_ack_fail"] = true
	billing._ack_in_flight_tokens["tok_ack_fail"] = true
	billing._on_acknowledge_purchase_response({"response_code": 2, "token": "tok_ack_fail"})
	_assert(billing._pending_ack_tokens.has("tok_ack_fail"), "Case 11a: failed ack keeps token in _pending_ack_tokens")
	_assert(not billing._ack_in_flight_tokens.has("tok_ack_fail"), "Case 11a: failed ack removes token from _ack_in_flight_tokens")
	_assert(billing._ack_retry_timer != null and not billing._ack_retry_timer.is_stopped(), "Case 11a: failed ack schedules retry timer")

	billing._pending_consume_tokens["tok_con_fail"] = true
	billing._consume_in_flight_tokens["tok_con_fail"] = true
	billing._on_consume_purchase_response({"response_code": 2, "token": "tok_con_fail"})
	_assert(billing._pending_consume_tokens.has("tok_con_fail"), "Case 11b: failed consume keeps token in _pending_consume_tokens")
	_assert(not billing._consume_in_flight_tokens.has("tok_con_fail"), "Case 11b: failed consume removes token from _consume_in_flight_tokens")
	_assert(billing._consume_retry_timer != null and not billing._consume_retry_timer.is_stopped(), "Case 11b: failed consume schedules retry timer")

	# --- Case 12: Real GameState atomic grant_auto_solves_for_token & New Game preservation ---
	var real_gs: Node = GameStateScript.new()
	real_gs.save_path = "user://test_billing_gs.json"
	real_gs._init_default_progress()
	var g1: bool = real_gs.grant_auto_solves_for_token(3, "atomic_tok_1")
	var g2: bool = real_gs.grant_auto_solves_for_token(3, "atomic_tok_1")
	_assert(g1, "Case 12: first atomic grant returns true")
	_assert(not g2, "Case 12: duplicate atomic grant returns false")
	_assert_eq(real_gs.get_purchased_auto_solves(), 3, "Case 12: purchased_auto_solves incremented once")
	real_gs.reset_current_mode_progress()
	_assert_eq(real_gs.get_purchased_auto_solves(), 3, "Case 12: purchased_auto_solves survives New Game reset")
	var tmp_abs := ProjectSettings.globalize_path("user://test_billing_gs.json")
	if FileAccess.file_exists("user://test_billing_gs.json"):
		DirAccess.remove_absolute(tmp_abs)

	# --- Case 13: AdService discards interstitial that finishes loading after remove_ads ---
	mock_gs.set_ads_removed(false)
	ad_svc._interstitial_loading = true
	mock_gs.set_ads_removed(true)
	_assert(not ad_svc._interstitial_loading, "Case 13: _interstitial_loading reset when ads removed")
	var late_ad := MockInterstitialAd.new()
	ad_svc._on_sdk_interstitial_loaded(late_ad)
	_assert(late_ad.destroyed, "Case 13: late interstitial ad destroyed immediately when ads removed")
	_assert(ad_svc._interstitial_ad == null, "Case 13: _interstitial_ad remains null after discarding late load")

	# --- Case 14: Chapter reward does NOT duplicate purchased_auto_solves & consume order ---
	var dup_gs: Node = GameStateScript.new()
	dup_gs.save_path = "user://test_billing_dup.json"
	dup_gs._init_default_progress()
	var dup_granted: bool = dup_gs.grant_auto_solves_for_token(3, "atomic_tok_dup_check")
	_assert(dup_granted, "Case 14: grant_auto_solves_for_token returns true")
	var free_before := int(dup_gs.get_mode_progress()["auto_solves_remaining"])
	var total_kim: int = int(dup_gs.get_total_levels("kim"))
	var chapter_res: Dictionary = dup_gs.complete_level("kim", total_kim, 20)
	var reward_auto := int(chapter_res.get("reward_auto_solves", 0))
	_assert(reward_auto > 0, "Case 14: clearing final level of kim awards reward_auto_solves > 0")
	_assert_eq(dup_gs.get_purchased_auto_solves(), 3, "Case 14: purchased_auto_solves stays 3 after chapter reward")
	_assert_eq(int(dup_gs.get_mode_progress()["auto_solves_remaining"]), free_before + reward_auto, "Case 14: free auto_solves_remaining does NOT absorb purchased_auto_solves")
	_assert_eq(dup_gs.get_auto_solves_remaining(), free_before + reward_auto + 3, "Case 14: total auto_solves equals free + reward + purchased")

	# Consume all free auto-solves first, then verify purchased_auto_solves is decremented
	var expected_free := free_before + reward_auto
	for _i in range(expected_free):
		_assert(dup_gs.consume_auto_solve(), "Case 14: consume_auto_solve succeeds for free charge")
	_assert_eq(int(dup_gs.get_mode_progress()["auto_solves_remaining"]), 0, "Case 14: free bucket drained to 0 first")
	_assert_eq(dup_gs.get_purchased_auto_solves(), 3, "Case 14: purchased bucket untouched while free remains")
	_assert(dup_gs.consume_auto_solve(), "Case 14: consume_auto_solve falls back to purchased bucket")
	_assert_eq(dup_gs.get_purchased_auto_solves(), 2, "Case 14: purchased bucket decremented after free drained")

	dup_gs.free()
	var dup_abs := ProjectSettings.globalize_path("user://test_billing_dup.json")
	if FileAccess.file_exists("user://test_billing_dup.json"):
		DirAccess.remove_absolute(dup_abs)

	# --- Case 15: ack/consume permanent errors drop token & retry exhaustion stops scheduling ---
	billing._pending_ack_tokens.clear()
	billing._ack_in_flight_tokens.clear()
	billing._ack_retry_attempt = 0
	billing._stop_ack_retry_timer()
	billing._pending_ack_tokens["tok_ack_perm"] = true
	billing._ack_in_flight_tokens["tok_ack_perm"] = true
	billing._on_acknowledge_purchase_response({"response_code": 8, "token": "tok_ack_perm"})
	_assert(not billing._pending_ack_tokens.has("tok_ack_perm"), "Case 15a: permanent ack error (ITEM_NOT_OWNED) removes token")
	_assert(billing._ack_retry_timer.is_stopped(), "Case 15a: permanent ack error does NOT schedule retry timer")

	billing._pending_consume_tokens.clear()
	billing._consume_in_flight_tokens.clear()
	billing._consume_retry_attempt = 0
	billing._stop_consume_retry_timer()
	billing._pending_consume_tokens["tok_con_perm"] = true
	billing._consume_in_flight_tokens["tok_con_perm"] = true
	billing._on_consume_purchase_response({"response_code": 5, "token": "tok_con_perm"})
	_assert(not billing._pending_consume_tokens.has("tok_con_perm"), "Case 15b: permanent consume error (DEVELOPER_ERROR) removes token")
	_assert(billing._consume_retry_timer.is_stopped(), "Case 15b: permanent consume error does NOT schedule retry timer")

	billing._pending_ack_tokens["tok_ack_max"] = true
	billing._ack_in_flight_tokens["tok_ack_max"] = true
	billing._ack_retry_attempt = BillingManagerScript.MAX_ACK_RETRY_ATTEMPTS
	billing._on_acknowledge_purchase_response({"response_code": 2, "token": "tok_ack_max"})
	_assert(billing._ack_retry_timer.is_stopped(), "Case 15c: transient ack error stops retrying at MAX_ACK_RETRY_ATTEMPTS")
	_assert(not billing._pending_ack_tokens.has("tok_ack_max"), "Case 15c: exhausted ack token cleared cleanly")

	# --- Case 16: restore_purchases reuses active background query & retry dedupe ---
	billing._restore_in_flight = false
	billing._stop_restore_timeout()
	billing._query_in_flight = true
	billing._store_ready = true
	var q_before := mock_client.query_purchases_calls
	billing.restore_purchases()
	_assert_eq(mock_client.query_purchases_calls, q_before, "Case 16a: restore_purchases reuses active _query_in_flight without duplicate query")
	_assert(billing._restore_in_flight, "Case 16a: restore_purchases sets _restore_in_flight = true")
	_assert(not billing._restore_timeout_timer.is_stopped(), "Case 16a: restore_purchases starts _restore_timeout_timer")
	billing._query_in_flight = false
	billing._restore_in_flight = false
	billing._stop_restore_timeout()

	billing._pending_ack_tokens.clear()
	billing._ack_in_flight_tokens.clear()
	billing._ack_retry_attempt = 0
	billing._stop_ack_retry_timer()
	billing._pending_ack_tokens["tok_ack_dup_1"] = true
	billing._pending_ack_tokens["tok_ack_dup_2"] = true
	billing._ack_in_flight_tokens["tok_ack_dup_1"] = true
	billing._ack_in_flight_tokens["tok_ack_dup_2"] = true
	billing._on_acknowledge_purchase_response({"response_code": 2, "token": "tok_ack_dup_1"})
	billing._on_acknowledge_purchase_response({"response_code": 2, "token": "tok_ack_dup_2"})
	_assert_eq(billing._ack_retry_attempt, 1, "Case 16b: concurrent transient ack errors do NOT double-increment _ack_retry_attempt")
	_assert(not billing._ack_retry_timer.is_stopped(), "Case 16b: _ack_retry_timer remains running")

	# Clean up all created nodes to prevent leaks
	real_gs.free()
	ad_svc.free()
	billing.free()
	mock_gs.free()
	await process_frame

	print("==== BillingManager Tests: %d passed, %d failed ====" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
