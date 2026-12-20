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
	var query_product_details_calls: int = 0
	var start_connection_calls: int = 0
	var next_purchase_response: Variant = null

	func acknowledge_purchase(token: String) -> void:
		acknowledged_tokens.append(token)

	func consume_purchase(token: String) -> void:
		consumed_tokens.append(token)

	func query_purchases(_product_type: int) -> void:
		query_purchases_calls += 1

	func query_product_details(_products: PackedStringArray, _product_type: int) -> void:
		query_product_details_calls += 1

	func start_connection() -> void:
		start_connection_calls += 1

	func purchase(_product_id: String) -> Variant:
		return next_purchase_response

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

	# --- Case 17: _launch_purchase synchronous return codes ---
	billing._stop_all_timers()
	billing._purchase_in_flight = false
	billing._restore_in_flight = false
	billing._active_purchase_product_id = ""
	billing._store_ready = true
	billing._is_mock_mode = false
	billing._is_android_runtime = true
	billing._loaded_products[BillingManagerScript.PRODUCT_REMOVE_ADS] = true
	billing._loaded_products[BillingManagerScript.PRODUCT_AUTO_SOLVE_PACK] = true

	mock_gs.set_ads_removed(false)
	mock_client.next_purchase_response = {"response_code": 1}
	billing.purchase_remove_ads()
	_assert(not billing.is_busy(), "Case 17a: sync USER_CANCELED clears busy")
	_assert_eq(cancelled.back(), BillingManagerScript.PRODUCT_REMOVE_ADS, "Case 17a: sync USER_CANCELED emits purchase_cancelled")

	var q_sync := mock_client.query_purchases_calls
	var succ_sync := succeeded.size()
	mock_client.next_purchase_response = {"response_code": 7}
	billing.purchase_remove_ads()
	_assert(mock_gs.is_ads_removed(), "Case 17b: sync ITEM_ALREADY_OWNED on remove_ads sets ads_removed")
	_assert_eq(mock_client.query_purchases_calls, q_sync + 1, "Case 17b: sync ITEM_ALREADY_OWNED triggers query_purchases")
	_assert_eq(succeeded.size(), succ_sync + 1, "Case 17b: sync ITEM_ALREADY_OWNED emits purchase_succeeded")

	var pend_sync := pending.size()
	var q_sync2 := mock_client.query_purchases_calls
	var solves_sync := mock_gs.auto_solves
	mock_client.next_purchase_response = {"response_code": 7}
	billing.purchase_auto_solve_pack()
	_assert_eq(mock_gs.auto_solves, solves_sync, "Case 17c: sync ITEM_ALREADY_OWNED on consumable does NOT grant directly")
	_assert_eq(mock_client.query_purchases_calls, q_sync2 + 1, "Case 17c: sync ITEM_ALREADY_OWNED on consumable queries purchases")
	_assert_eq(pending.size(), pend_sync + 1, "Case 17c: sync ITEM_ALREADY_OWNED on consumable emits purchase_pending")

	mock_client.next_purchase_response = {"response_code": 6}
	billing.purchase_auto_solve_pack()
	_assert(not billing.is_busy(), "Case 17d: sync ERROR clears busy")
	_assert_eq(failed.back()["reason"], "code_6", "Case 17d: sync ERROR emits code_6")
	mock_client.next_purchase_response = null

	# --- Case 18: sync_purchases_if_needed gating & cooldown ---
	billing._query_in_flight = false
	billing._ack_in_flight_tokens.clear()
	billing._consume_in_flight_tokens.clear()
	billing._last_sync_msec = -1
	var q_gate := mock_client.query_purchases_calls
	billing.sync_purchases_if_needed()
	_assert_eq(mock_client.query_purchases_calls, q_gate + 1, "Case 18a: sync_purchases_if_needed runs when idle & no cooldown")
	billing._query_in_flight = false
	billing.sync_purchases_if_needed()
	_assert_eq(mock_client.query_purchases_calls, q_gate + 1, "Case 18b: sync_purchases_if_needed respects cooldown")

	billing._last_sync_msec = -1
	billing._ack_in_flight_tokens["tok_inflight"] = true
	billing.sync_purchases_if_needed()
	_assert_eq(mock_client.query_purchases_calls, q_gate + 1, "Case 18c: sync skipped while ack is in-flight")
	billing._ack_in_flight_tokens.clear()

	billing._consume_in_flight_tokens["tok_inflight"] = true
	billing.sync_purchases_if_needed()
	_assert_eq(mock_client.query_purchases_calls, q_gate + 1, "Case 18d: sync skipped while consume is in-flight")
	billing._consume_in_flight_tokens.clear()

	billing._purchase_in_flight = true
	billing.sync_purchases_if_needed()
	_assert_eq(mock_client.query_purchases_calls, q_gate + 1, "Case 18e: sync skipped while purchase in-flight")
	billing._purchase_in_flight = false

	# NOTIFICATION_APPLICATION_RESUMED triggers sync when eligible
	billing._last_sync_msec = -1
	billing._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	_assert_eq(mock_client.query_purchases_calls, q_gate + 2, "Case 18f: NOTIFICATION_APPLICATION_RESUMED triggers sync")
	billing._query_in_flight = false

	# --- Case 19: disconnected & connect_error clear state and schedule reconnect ---
	billing._restore_in_flight = true
	billing._purchase_in_flight = true
	billing._active_purchase_product_id = BillingManagerScript.PRODUCT_AUTO_SOLVE_PACK
	billing._ack_in_flight_tokens["t1"] = true
	billing._consume_in_flight_tokens["t2"] = true
	billing._reconnect_attempt = 0
	var r_disc := restores.size()
	billing._on_billing_disconnected()
	_assert(not billing.is_store_ready(), "Case 19a: disconnected sets store_ready=false")
	_assert(not billing.is_busy(), "Case 19a: disconnected clears busy")
	_assert(billing._ack_in_flight_tokens.is_empty() and billing._consume_in_flight_tokens.is_empty(), "Case 19a: disconnected clears in-flight ack/consume")
	_assert_eq(restores.size(), r_disc + 1, "Case 19a: disconnected emits restore_completed ERROR when restore active")
	_assert_eq(restores.back()["reason"], "unavailable", "Case 19a: disconnected restore reason is unavailable")
	_assert(not billing._reconnect_timer.is_stopped(), "Case 19a: disconnected schedules reconnect timer")
	_assert_eq(billing._reconnect_attempt, 1, "Case 19a: reconnect attempt incremented")

	billing._restore_in_flight = true
	billing._on_billing_connect_error(2, "net down")
	_assert_eq(billing._reconnect_attempt, 2, "Case 19b: connect_error increments reconnect attempt")
	_assert_eq(restores.back()["status"], BillingManagerScript.RestoreResult.ERROR, "Case 19b: connect_error emits RestoreResult.ERROR")

	billing._on_billing_connected()
	_assert(billing.is_store_ready(), "Case 19c: connected restores store_ready=true")
	_assert_eq(billing._reconnect_attempt, 0, "Case 19c: connected resets reconnect_attempt")
	_assert(billing._reconnect_timer.is_stopped(), "Case 19c: connected stops reconnect timer")
	billing._query_in_flight = false

	# --- Case 20: _extract_formatted_price legacy fallback & malformed payloads ---
	_assert_eq(billing._extract_formatted_price({"one_time_purchase_offer_details": {"formatted_price": "9.99 USD"}}), "9.99 USD", "Case 20a: legacy single-offer price extracted")
	_assert_eq(billing._extract_formatted_price({"one_time_purchase_offer_details_list": []}), "", "Case 20b: empty offer list returns empty string")
	_assert_eq(billing._extract_formatted_price({"one_time_purchase_offer_details_list": ["bad"]}), "", "Case 20c: malformed offer list element returns empty string")
	billing._on_query_product_details_response({"response_code": 0, "product_details": "not_an_array"})
	billing._on_query_product_details_response({"response_code": 2, "product_details": []})
	_assert(true, "Case 20d: malformed/error product details handled without crash")

	# --- Case 21: PackedStringArray product_ids, already-ack cleanup & silent consumable recovery ---
	billing._pending_ack_tokens["tok_acked_77"] = true
	billing._ack_in_flight_tokens["tok_acked_77"] = true
	var ack_count_before := mock_client.acknowledged_tokens.size()
	var silent_solves_before := mock_gs.auto_solves
	var silent_succ_before := succeeded.size()
	billing._on_query_purchases_response({
		"response_code": 0,
		"purchases": [
			{
				"product_ids": PackedStringArray([BillingManagerScript.PRODUCT_REMOVE_ADS]),
				"purchase_state": 1,
				"purchase_token": "tok_acked_77",
				"is_acknowledged": true,
			},
			{
				"product_ids": PackedStringArray([BillingManagerScript.PRODUCT_AUTO_SOLVE_PACK]),
				"purchase_state": 1,
				"purchase_token": "tok_silent_recover_1",
				"is_acknowledged": false,
			},
		],
	})
	_assert(not billing._pending_ack_tokens.has("tok_acked_77"), "Case 21a: acknowledged remove_ads clears pending ack token")
	_assert_eq(mock_client.acknowledged_tokens.size(), ack_count_before, "Case 21a: acknowledged remove_ads does NOT re-ack")
	_assert_eq(mock_gs.auto_solves, silent_solves_before + 3, "Case 21b: silent restore recovers ungranted consumable")
	_assert_eq(succeeded.size(), silent_succ_before + 1, "Case 21b: silent restore emits purchase_succeeded for recovered consumable")
	_assert(mock_client.consumed_tokens.has("tok_silent_recover_1"), "Case 21b: silent restore consumes recovered token")

	# --- Case 22: Retry timeout re-dispatch & consume exhaustion & empty-token ack ---
	billing._pending_ack_tokens.clear()
	billing._ack_in_flight_tokens.clear()
	billing._pending_ack_tokens["tok_retry_dispatch"] = true
	var ack_before_retry := mock_client.acknowledged_tokens.size()
	billing._on_ack_retry_timeout()
	_assert_eq(mock_client.acknowledged_tokens.size(), ack_before_retry + 1, "Case 22a: _on_ack_retry_timeout dispatches pending ack")
	_assert(billing._ack_in_flight_tokens.has("tok_retry_dispatch"), "Case 22a: dispatched ack marked in-flight")

	# Calling retry timeout again while in-flight must NOT double-send
	billing._on_ack_retry_timeout()
	_assert_eq(mock_client.acknowledged_tokens.size(), ack_before_retry + 1, "Case 22b: retry timeout skips already in-flight ack token")

	# Empty-token OK clears in-flight & pending ack
	billing._on_acknowledge_purchase_response({"response_code": 0})
	_assert(billing._pending_ack_tokens.is_empty() and billing._ack_in_flight_tokens.is_empty(), "Case 22c: empty-token OK clears pending & in-flight acks")

	# Consume retry timeout & exhaustion
	billing._pending_consume_tokens.clear()
	billing._consume_in_flight_tokens.clear()
	billing._consume_retry_attempt = 0
	billing._stop_consume_retry_timer()
	billing._pending_consume_tokens["tok_con_retry"] = true
	var con_before_retry := mock_client.consumed_tokens.size()
	billing._on_consume_retry_timeout()
	_assert_eq(mock_client.consumed_tokens.size(), con_before_retry + 1, "Case 22d: _on_consume_retry_timeout dispatches pending consume")

	billing._consume_retry_attempt = BillingManagerScript.MAX_ACK_RETRY_ATTEMPTS
	billing._on_consume_purchase_response({"response_code": 2, "token": "tok_con_retry"})
	_assert(not billing._pending_consume_tokens.has("tok_con_retry"), "Case 22e: exhausted consume token cleared cleanly")
	_assert(billing._consume_retry_timer.is_stopped(), "Case 22e: exhausted consume stops retry timer")

	# --- Case 23: restore_purchases result variants & unavailable purchase errors ---
	mock_gs.set_ads_removed(false)
	billing._restore_in_flight = true
	billing._on_query_purchases_response({"response_code": 0, "purchases": []})
	_assert_eq(restores.back()["status"], BillingManagerScript.RestoreResult.EMPTY, "Case 23a: empty query returns RestoreResult.EMPTY")

	billing._restore_in_flight = true
	billing._on_query_purchases_response({"response_code": 2})
	_assert_eq(restores.back()["status"], BillingManagerScript.RestoreResult.ERROR, "Case 23b: SERVICE_UNAVAILABLE returns RestoreResult.ERROR")
	_assert_eq(restores.back()["reason"], "unavailable", "Case 23b: SERVICE_UNAVAILABLE reason is unavailable")

	billing._active_purchase_product_id = BillingManagerScript.PRODUCT_AUTO_SOLVE_PACK
	billing._on_purchase_updated({"response_code": 3})
	_assert_eq(failed.back()["reason"], "unavailable", "Case 23c: BILLING_UNAVAILABLE emits unavailable")

	billing._active_purchase_product_id = BillingManagerScript.PRODUCT_AUTO_SOLVE_PACK
	billing._on_purchase_updated({"response_code": 5})
	_assert_eq(failed.back()["reason"], "code_5", "Case 23d: DEVELOPER_ERROR emits code_5")

	# --- Case 24: Busy guards & mock restore FOUND/EMPTY ---
	billing._is_mock_mode = true
	billing._is_android_runtime = false
	billing._store_ready = true
	billing._purchase_in_flight = true
	var solves_busy := mock_gs.auto_solves
	var r_busy := restores.size()
	billing.purchase_auto_solve_pack()
	billing.restore_purchases()
	_assert_eq(mock_gs.auto_solves, solves_busy, "Case 24a: purchase_auto_solve_pack ignored while busy")
	_assert_eq(restores.size(), r_busy, "Case 24a: restore_purchases ignored while busy")
	billing._purchase_in_flight = false

	mock_gs.set_ads_removed(false)
	billing.restore_purchases()
	_assert_eq(restores.back()["status"], BillingManagerScript.RestoreResult.EMPTY, "Case 24b: mock restore returns EMPTY when not owned")
	mock_gs.set_ads_removed(true)
	billing.restore_purchases()
	_assert_eq(restores.back()["status"], BillingManagerScript.RestoreResult.FOUND, "Case 24b: mock restore returns FOUND when owned")
	var succ_owned := succeeded.size()
	billing.purchase_remove_ads()
	_assert_eq(succeeded.size(), succ_owned, "Case 24c: purchase_remove_ads ignored when already owned")

	# --- Case 25: Unavailable store blocks purchases & restore (no free grant) ---
	billing._is_mock_mode = false
	billing._is_android_runtime = false
	billing._set_store_ready(false)
	mock_gs.set_ads_removed(false)
	var solves_unavail := mock_gs.auto_solves
	billing.purchase_remove_ads()
	_assert(not mock_gs.is_ads_removed(), "Case 25a: unavailable store does NOT grant remove_ads")
	_assert_eq(failed.back()["reason"], "unavailable", "Case 25a: unavailable store emits purchase_failed unavailable")
	billing.purchase_auto_solve_pack()
	_assert_eq(mock_gs.auto_solves, solves_unavail, "Case 25b: unavailable store does NOT grant auto_solve_pack")
	billing.restore_purchases()
	_assert_eq(restores.back()["status"], BillingManagerScript.RestoreResult.ERROR, "Case 25c: unavailable store restore emits ERROR")
	_assert_eq(restores.back()["reason"], "unavailable", "Case 25c: unavailable store restore reason is unavailable")

	# --- Case 26: Token ring-buffer cap in GameState ---
	var cap_gs: Node = GameStateScript.new()
	cap_gs.save_path = "user://test_billing_tok_cap.json"
	cap_gs._init_default_progress()
	var cap: int = GameStateScript.MAX_STORED_PURCHASE_TOKENS
	for i in range(cap + 5):
		cap_gs.mark_purchase_token_granted("tok_%d" % i, false)
	var stored_tokens: Array = cap_gs.progress.get("consumed_purchase_tokens", [])
	_assert_eq(stored_tokens.size(), cap, "Case 26: consumed_purchase_tokens capped at MAX_STORED_PURCHASE_TOKENS")
	_assert(not cap_gs.has_granted_purchase_token("tok_0"), "Case 26: oldest token evicted")
	_assert(cap_gs.has_granted_purchase_token("tok_%d" % (cap + 4)), "Case 26: newest token retained")
	cap_gs.free()
	var cap_abs := ProjectSettings.globalize_path("user://test_billing_tok_cap.json")
	if FileAccess.file_exists("user://test_billing_tok_cap.json"):
		DirAccess.remove_absolute(cap_abs)

	# Clean up all created nodes to prevent leaks
	real_gs.free()
	ad_svc.free()
	billing.free()
	mock_gs.free()
	await process_frame

	print("==== BillingManager Tests: %d passed, %d failed ====" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
