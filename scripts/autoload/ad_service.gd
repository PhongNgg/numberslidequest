extends Node

signal rewarded_ad_completed(reward_hints: int)
signal rewarded_revive_completed(extra_moves: int)
signal rewarded_auto_solve_completed(reward_auto_solves: int)
signal rewarded_ad_failed(reason: String)
signal rewarded_ad_dismissed()

signal banner_height_changed(height_px: int)
signal interstitial_ad_closed(shown: bool)
signal debug_ad_event(message: String)

enum AdRewardKind {
	HINTS,
	REVIVE_MOVES,
	AUTO_SOLVE,
}

const REWARD_HINTS_PER_AD: int = 3
const REWARD_REVIVE_MOVES_PER_AD: int = 8
const REWARD_AUTO_SOLVES_PER_AD: int = 1

const FORCE_TEST_ADS_IN_DEBUG: bool = true

# Google Official Test AdMob Unit IDs (Android)
const TEST_ANDROID_BANNER_ID: String = "ca-app-pub-3940256099942544/9214589741"
const TEST_ANDROID_INTERSTITIAL_ID: String = "ca-app-pub-3940256099942544/1033173712"
const TEST_ANDROID_REWARDED_ID: String = "ca-app-pub-3940256099942544/5224354917"

# AdMob Production Unit IDs for com.ngpdroid.numberslidequest
const PROD_ANDROID_BANNER_ID: String = "ca-app-pub-5728924803347821/2040355189"
const PROD_ANDROID_INTERSTITIAL_ID: String = "ca-app-pub-5728924803347821/3116954512"
const PROD_ANDROID_REWARDED_IDS: Dictionary = {
	AdRewardKind.HINTS: "ca-app-pub-5728924803347821/7327148912",
	AdRewardKind.REVIVE_MOVES: "ca-app-pub-5728924803347821/7327148912",
	AdRewardKind.AUTO_SOLVE: "ca-app-pub-5728924803347821/7327148912",
}

const BANNER_SAFE_HEIGHT_PX: int = 132

const MIN_LEVEL_FOR_INTERSTITIAL: int = 4
const INTERSTITIAL_EVERY_N_LEVELS: int = 3
const INTERSTITIAL_COOLDOWN_SEC: float = 120.0

const DEV_SIM_AD_DELAY_SEC: float = 0.35
const DEV_SIM_INTERSTITIAL_DELAY_SEC: float = 0.6
const UMP_TIMEOUT_SEC: float = 5.0
const INTERSTITIAL_SHOW_TIMEOUT_SEC: float = 5.0
const AD_LOAD_TIMEOUT_SEC: float = 12.0
const DISMISS_GRACE_SEC: float = 0.6
const RETRY_BACKOFF_SECS: Array[float] = [3.0, 6.0, 15.0, 30.0]
const INTERSTITIAL_RETRY_BACKOFF_SECS: Array[float] = [5.0, 15.0, 30.0]
const BANNER_RETRY_BACKOFF_SECS: Array[float] = [5.0, 15.0, 30.0]

const ADMOB_TEST_PANEL_PATH: String = "res://scripts/debug/admob_test_panel.gd"

var _is_android_runtime: bool = false
var _force_manual_sdk_mode: bool = false
var _audio_manager_override: Node = null
var _game_state_override: Node = null
var _mobile_ads_init_started: bool = false
var _ump_in_progress: bool = false
var _is_initialized: bool = false
var _is_loading: bool = false
var _retry_attempt: int = 0

var _ad_in_progress: bool = false
var _ad_showing: bool = false
var _show_when_loaded: bool = false
var _show_requested: bool = false
var _reward_earned_pending: bool = false
var _awaiting_dismiss_grace: bool = false
var _audio_paused_by_ad: bool = false
var _ad_gen: int = 0
var _dismiss_grace_gen: int = 0
var _active_reward_kind: AdRewardKind = AdRewardKind.HINTS
var _loaded_unit_id: String = ""
var _loading_unit_id: String = ""

var _load_timeout_timer: Timer
var _retry_timer: Timer
var _dismiss_grace_timer: Timer
var _interstitial_retry_timer: Timer
var _interstitial_show_timeout_timer: Timer
var _banner_retry_timer: Timer
var _ump_timeout_timer: Timer

# Banner state & Poing references (stored as members to prevent GC)
var _ad_view: AdView
var _banner_listener: AdListener
var _banner_visible: bool = true
var _banner_loaded: bool = false
var _banner_retry_attempt: int = 0

# Interstitial state & Poing references (stored as members to prevent GC)
var _interstitial_ad: InterstitialAd
var _interstitial_loader: InterstitialAdLoader
var _interstitial_load_cb: InterstitialAdLoadCallback
var _interstitial_content_cb: FullScreenContentCallback
var _interstitial_loading: bool = false
var _interstitial_showing: bool = false
var _interstitial_showed: bool = false
var _interstitial_retry_attempt: int = 0
var _pending_interstitial_cb: Callable = Callable()
var _watched_rewarded_this_level: bool = false
var _levels_since_interstitial: int = 0
var _last_interstitial_time_sec: float = -9999.0
var _interstitial_gen: int = 0

# Rewarded & UMP Poing Studios AdMob v5.1.0 references (stored as members to prevent GC)
var _rewarded_ad: RewardedAd
var _pending_destroy_ad: RewardedAd
var _ad_loader: RewardedAdLoader
var _consent_form: ConsentForm
var _init_listener: OnInitializationCompleteListener
var _load_callback: RewardedAdLoadCallback
var _content_callback: FullScreenContentCallback
var _reward_listener: OnUserEarnedRewardListener

# Debug-only mock preview & test panel
var _mock_banner_layer: CanvasLayer
var _mock_interstitial_layer: CanvasLayer
var _debug_test_panel: CanvasLayer


func _ready() -> void:
	_is_android_runtime = (OS.get_name() == "Android") and Engine.has_singleton("PoingGodotAdMob")

	_load_timeout_timer = Timer.new()
	_load_timeout_timer.one_shot = true
	_load_timeout_timer.wait_time = AD_LOAD_TIMEOUT_SEC
	_load_timeout_timer.timeout.connect(_on_load_timeout)
	add_child(_load_timeout_timer)

	_retry_timer = Timer.new()
	_retry_timer.one_shot = true
	_retry_timer.timeout.connect(_on_retry_timeout)
	add_child(_retry_timer)

	_dismiss_grace_timer = Timer.new()
	_dismiss_grace_timer.one_shot = true
	_dismiss_grace_timer.wait_time = DISMISS_GRACE_SEC
	_dismiss_grace_timer.timeout.connect(_on_dismiss_grace_timeout)
	add_child(_dismiss_grace_timer)

	_interstitial_retry_timer = Timer.new()
	_interstitial_retry_timer.one_shot = true
	_interstitial_retry_timer.timeout.connect(_on_interstitial_retry_timeout)
	add_child(_interstitial_retry_timer)

	_banner_retry_timer = Timer.new()
	_banner_retry_timer.one_shot = true
	_banner_retry_timer.timeout.connect(_on_banner_retry_timeout)
	add_child(_banner_retry_timer)

	_ump_timeout_timer = Timer.new()
	_ump_timeout_timer.one_shot = true
	_ump_timeout_timer.wait_time = UMP_TIMEOUT_SEC
	_ump_timeout_timer.timeout.connect(_on_ump_timeout)
	add_child(_ump_timeout_timer)

	_interstitial_show_timeout_timer = Timer.new()
	_interstitial_show_timeout_timer.one_shot = true
	_interstitial_show_timeout_timer.wait_time = INTERSTITIAL_SHOW_TIMEOUT_SEC
	_interstitial_show_timeout_timer.timeout.connect(_on_interstitial_show_timeout)
	add_child(_interstitial_show_timeout_timer)

	if _is_android_runtime:
		_setup_sdk_listeners()
		_request_ump_consent()
	elif OS.is_debug_build() and not _is_ads_removed():
		_setup_mock_banner_ui()
		_banner_loaded = true

	var gs := _get_game_state()
	if gs != null and gs.has_signal("ads_removed_changed") and not gs.is_connected("ads_removed_changed", _on_ads_removed_changed):
		gs.connect("ads_removed_changed", _on_ads_removed_changed)
	if _is_ads_removed():
		_banner_visible = false
		_banner_loaded = false

	if OS.is_debug_build():
		_setup_debug_test_panel()


func _exit_tree() -> void:
	if _load_timeout_timer != null:
		_load_timeout_timer.stop()
	if _retry_timer != null:
		_retry_timer.stop()
	if _dismiss_grace_timer != null:
		_dismiss_grace_timer.stop()
	if _interstitial_retry_timer != null:
		_interstitial_retry_timer.stop()
	if _interstitial_show_timeout_timer != null:
		_interstitial_show_timeout_timer.stop()
	if _banner_retry_timer != null:
		_banner_retry_timer.stop()
	if _ump_timeout_timer != null:
		_ump_timeout_timer.stop()
	if _ad_view != null:
		_ad_view.destroy()
		_ad_view = null
	if _interstitial_ad != null:
		_interstitial_ad.destroy()
		_interstitial_ad = null
	if _rewarded_ad != null:
		_rewarded_ad.destroy()
		_rewarded_ad = null
	_destroy_pending_ad()
	if _audio_paused_by_ad:
		_set_ad_audio_paused(false)
	var gs := _get_game_state()
	if gs != null and gs.has_signal("ads_removed_changed") and gs.is_connected("ads_removed_changed", _on_ads_removed_changed):
		gs.disconnect("ads_removed_changed", _on_ads_removed_changed)


func _get_game_state() -> Node:
	if _game_state_override != null:
		return _game_state_override
	var tree := get_tree()
	return tree.root.get_node_or_null("GameState") if tree != null else null


func _is_ads_removed() -> bool:
	var gs := _get_game_state()
	if gs != null and gs.has_method("is_ads_removed"):
		return bool(gs.call("is_ads_removed"))
	return false


func _on_ads_removed_changed(removed: bool) -> void:
	if removed:
		destroy_banner()
		_interstitial_loading = false
		if _interstitial_retry_timer != null:
			_interstitial_retry_timer.stop()
		if not _interstitial_showing and _interstitial_show_timeout_timer != null:
			_interstitial_show_timeout_timer.stop()
		if _interstitial_ad != null:
			_interstitial_ad.destroy()
			_interstitial_ad = null
		_emit_debug_event("Ads removed (banner & interstitial disabled)")


func _emit_debug_event(msg: String) -> void:
	debug_ad_event.emit(msg)


func _use_test_ads() -> bool:
	return FORCE_TEST_ADS_IN_DEBUG and OS.is_debug_build()


func _is_pc_mock_mode() -> bool:
	return (not _is_android_runtime) and (OS.has_feature("editor") or not OS.has_feature("android"))


func is_android_runtime() -> bool:
	return _is_android_runtime


func is_sdk_initialized() -> bool:
	return _is_initialized


func is_ad_in_progress() -> bool:
	return _ad_in_progress or _interstitial_showing


func is_rewarded_ready() -> bool:
	if _is_android_runtime:
		return _rewarded_ad != null
	return OS.has_feature("editor") or not OS.has_feature("android")


func is_rewarded_loading() -> bool:
	return _is_loading


func is_banner_visible() -> bool:
	return _banner_visible and not _is_ads_removed()


func is_banner_loaded() -> bool:
	return _banner_loaded and not _is_ads_removed()


func get_banner_safe_height() -> int:
	if _is_ads_removed():
		return 0
	return BANNER_SAFE_HEIGHT_PX if _banner_visible else 0


func is_interstitial_ready() -> bool:
	if _is_android_runtime:
		return _interstitial_ad != null
	return OS.has_feature("editor") or not OS.has_feature("android")


func is_interstitial_loading() -> bool:
	return _interstitial_loading


func is_interstitial_showing() -> bool:
	return _interstitial_showing


func get_interstitial_debug_stats() -> Dictionary:
	return {
		"levels": _levels_since_interstitial,
		"every_n": INTERSTITIAL_EVERY_N_LEVELS,
		"cooldown_left_sec": maxf(0.0, INTERSTITIAL_COOLDOWN_SEC - (Time.get_ticks_msec() / 1000.0 - _last_interstitial_time_sec)),
		"watched_rewarded": _watched_rewarded_this_level,
	}


func get_active_unit_ids() -> Dictionary:
	return {
		"banner": _resolve_banner_unit_id(),
		"interstitial": _resolve_interstitial_unit_id(),
		"rewarded": _resolve_rewarded_unit_id(_active_reward_kind),
	}


func open_ad_inspector() -> void:
	if _is_android_runtime:
		MobileAds.open_ad_inspector()
		_emit_debug_event("Opened Ad Inspector")
	else:
		_emit_debug_event("Ad Inspector unavailable (PC Mock)")


func show_banner() -> void:
	if _is_ads_removed():
		if _banner_visible or _ad_view != null:
			destroy_banner()
		return
	var prev_h := get_banner_safe_height()
	var was_visible := _banner_visible
	_banner_visible = true
	var new_h := get_banner_safe_height()
	if new_h != prev_h:
		banner_height_changed.emit(new_h)
	if _is_android_runtime:
		if _is_initialized:
			if _ad_view == null:
				_create_and_load_banner()
			elif not (was_visible and _banner_loaded):
				_ad_view.show()
		_emit_debug_event("Banner show requested")
	else:
		if _mock_banner_layer != null:
			_mock_banner_layer.visible = true
		_banner_loaded = true
		_emit_debug_event("Banner shown (PC Mock)")


func hide_banner() -> void:
	var prev_h := get_banner_safe_height()
	_banner_visible = false
	if _banner_retry_timer != null:
		_banner_retry_timer.stop()
	var new_h := get_banner_safe_height()
	if new_h != prev_h:
		banner_height_changed.emit(new_h)
	if _ad_view != null:
		_ad_view.hide()
	if _mock_banner_layer != null:
		_mock_banner_layer.visible = false
	_emit_debug_event("Banner hidden")


func destroy_banner() -> void:
	if _banner_retry_timer != null:
		_banner_retry_timer.stop()
	if _ad_view != null:
		_ad_view.destroy()
		_ad_view = null
	_banner_visible = false
	_banner_loaded = false
	_banner_retry_attempt = 0
	if _mock_banner_layer != null:
		_mock_banner_layer.visible = false
	banner_height_changed.emit(0)
	_emit_debug_event("Banner destroyed")


func on_level_started() -> void:
	_watched_rewarded_this_level = false


func reset_interstitial_timer() -> void:
	_last_interstitial_time_sec = Time.get_ticks_msec() / 1000.0
	_levels_since_interstitial = 0


func try_show_interstitial(completed_level_index: int, on_closed: Callable = Callable()) -> void:
	if _is_ads_removed():
		_emit_debug_event("Interstitial skipped (remove_ads active)")
		_invoke_callback(on_closed)
		return
	if is_ad_in_progress():
		_emit_debug_event("Interstitial skipped (ad busy)")
		_invoke_callback(on_closed)
		return
	if completed_level_index < MIN_LEVEL_FOR_INTERSTITIAL:
		_emit_debug_event("Interstitial skipped (grace lv %d < %d)" % [completed_level_index, MIN_LEVEL_FOR_INTERSTITIAL])
		_preload_interstitial()
		_invoke_callback(on_closed)
		return
	if _watched_rewarded_this_level:
		_emit_debug_event("Interstitial skipped (watched rewarded)")
		_preload_interstitial()
		_invoke_callback(on_closed)
		return

	_levels_since_interstitial += 1
	if _levels_since_interstitial < INTERSTITIAL_EVERY_N_LEVELS:
		_emit_debug_event("Interstitial skipped (pacing %d/%d)" % [_levels_since_interstitial, INTERSTITIAL_EVERY_N_LEVELS])
		_preload_interstitial()
		_invoke_callback(on_closed)
		return

	var now_sec := Time.get_ticks_msec() / 1000.0
	if (now_sec - _last_interstitial_time_sec) < INTERSTITIAL_COOLDOWN_SEC:
		_emit_debug_event("Interstitial skipped (cooldown)")
		_preload_interstitial()
		_invoke_callback(on_closed)
		return

	if not _force_manual_sdk_mode and not is_interstitial_ready():
		_emit_debug_event("Interstitial not ready -> preloading")
		_preload_interstitial()
		_invoke_callback(on_closed)
		return

	_show_interstitial_internal(on_closed)


func force_show_interstitial(on_closed: Callable = Callable()) -> void:
	if _is_ads_removed():
		_emit_debug_event("Interstitial force skipped (remove_ads active)")
		_invoke_callback(on_closed)
		return
	if is_ad_in_progress():
		_emit_debug_event("Interstitial force skipped (ad busy)")
		_invoke_callback(on_closed)
		return
	if _is_android_runtime and not _force_manual_sdk_mode and _interstitial_ad == null:
		_emit_debug_event("Interstitial not ready -> preloading")
		_preload_interstitial()
		_invoke_callback(on_closed)
		return
	_show_interstitial_internal(on_closed)


func request_rewarded_hints() -> void:
	_start_rewarded_ad(AdRewardKind.HINTS)


func request_rewarded_revive() -> void:
	_start_rewarded_ad(AdRewardKind.REVIVE_MOVES)


func request_rewarded_auto_solve() -> void:
	_start_rewarded_ad(AdRewardKind.AUTO_SOLVE)


func _resolve_banner_unit_id() -> String:
	if _use_test_ads():
		return TEST_ANDROID_BANNER_ID
	var prod_id := PROD_ANDROID_BANNER_ID.strip_edges()
	if prod_id.is_empty():
		push_error("AdService: Missing Production Android Banner Unit ID")
		return ""
	return prod_id


func _resolve_interstitial_unit_id() -> String:
	if _use_test_ads():
		return TEST_ANDROID_INTERSTITIAL_ID
	var prod_id := PROD_ANDROID_INTERSTITIAL_ID.strip_edges()
	if prod_id.is_empty():
		push_error("AdService: Missing Production Android Interstitial Unit ID")
		return ""
	return prod_id


func _resolve_rewarded_unit_id(kind: AdRewardKind) -> String:
	if _use_test_ads():
		return TEST_ANDROID_REWARDED_ID
	var prod_id := str(PROD_ANDROID_REWARDED_IDS.get(kind, "")).strip_edges()
	if prod_id.is_empty():
		push_error("AdService: Missing Production Android Rewarded Unit ID for kind=%d" % int(kind))
		return ""
	return prod_id


func _setup_sdk_listeners() -> void:
	_init_listener = OnInitializationCompleteListener.new()
	_init_listener.on_initialization_complete = func(_status: InitializationStatus) -> void:
		call_deferred("_on_sdk_init_complete")

	_banner_listener = AdListener.new()
	_banner_listener.on_ad_loaded = func() -> void:
		call_deferred("_on_sdk_banner_loaded")
	_banner_listener.on_ad_failed_to_load = func(err: LoadAdError) -> void:
		var msg := ("code=%d msg=%s" % [err.code, err.message]) if err != null else "banner_load_failed"
		if OS.is_debug_build():
			push_warning("AdService Banner load failed: %s" % msg)
		call_deferred("_on_sdk_banner_failed", msg)

	_interstitial_load_cb = InterstitialAdLoadCallback.new()
	_interstitial_load_cb.on_ad_loaded = func(ad: InterstitialAd) -> void:
		call_deferred("_on_sdk_interstitial_loaded", ad)
	_interstitial_load_cb.on_ad_failed_to_load = func(err: LoadAdError) -> void:
		var msg := ("code=%d msg=%s" % [err.code, err.message]) if err != null else "interstitial_load_failed"
		if OS.is_debug_build():
			push_warning("AdService Interstitial load failed: %s" % msg)
		call_deferred("_on_sdk_interstitial_failed_to_load", msg)

	_interstitial_content_cb = FullScreenContentCallback.new()
	_interstitial_content_cb.on_ad_showed_full_screen_content = func() -> void:
		call_deferred("on_sdk_interstitial_showed")
	_interstitial_content_cb.on_ad_failed_to_show_full_screen_content = func(_err: AdError) -> void:
		call_deferred("on_sdk_interstitial_failed", "ad_show_failed")
	_interstitial_content_cb.on_ad_dismissed_full_screen_content = func() -> void:
		call_deferred("on_sdk_interstitial_dismissed")

	_load_callback = RewardedAdLoadCallback.new()
	_load_callback.on_ad_loaded = func(ad: RewardedAd) -> void:
		call_deferred("_on_sdk_ad_loaded", ad)
	_load_callback.on_ad_failed_to_load = func(err: LoadAdError) -> void:
		var msg := ("code=%d msg=%s" % [err.code, err.message]) if err != null else "ad_load_failed"
		if OS.is_debug_build():
			push_warning("AdService Rewarded load failed: %s" % msg)
		call_deferred("_on_sdk_ad_failed_to_load", msg)

	_content_callback = FullScreenContentCallback.new()
	_content_callback.on_ad_showed_full_screen_content = func() -> void:
		call_deferred("on_sdk_ad_showed")
	_content_callback.on_ad_failed_to_show_full_screen_content = func(_err: AdError) -> void:
		call_deferred("on_sdk_ad_failed", "ad_show_failed")
	_content_callback.on_ad_dismissed_full_screen_content = func() -> void:
		call_deferred("on_sdk_ad_dismissed")

	_reward_listener = OnUserEarnedRewardListener.new()
	_reward_listener.on_user_earned_reward = func(_item: RewardedItem) -> void:
		call_deferred("on_sdk_reward_earned")


func _setup_mock_banner_ui() -> void:
	if _mock_banner_layer != null:
		return
	_mock_banner_layer = CanvasLayer.new()
	_mock_banner_layer.name = "MockBannerLayer"
	_mock_banner_layer.layer = 90
	_mock_banner_layer.visible = _banner_visible

	var panel := PanelContainer.new()
	panel.name = "MockBannerPanel"
	panel.anchor_left = 0.0
	panel.anchor_right = 1.0
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = 0.0
	panel.offset_right = 0.0
	panel.offset_top = -float(BANNER_SAFE_HEIGHT_PX)
	panel.offset_bottom = 0.0
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.08, 0.14, 0.92)
	sb.border_width_top = 3
	sb.border_color = Color(0.22, 0.85, 0.96, 0.95)
	panel.add_theme_stylebox_override("panel", sb)

	var lbl := Label.new()
	lbl.text = "ADMOB TEST BANNER | %s" % TEST_ANDROID_BANNER_ID
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", 24)
	lbl.add_theme_color_override("font_color", Color(0.75, 0.95, 1.0, 1.0))
	panel.add_child(lbl)

	_mock_banner_layer.add_child(panel)
	add_child(_mock_banner_layer)


func _setup_debug_test_panel() -> void:
	if _debug_test_panel != null or not ResourceLoader.exists(ADMOB_TEST_PANEL_PATH):
		return
	var panel_script := load(ADMOB_TEST_PANEL_PATH) as GDScript
	if panel_script == null:
		return
	var inst: Variant = panel_script.new()
	if inst is CanvasLayer:
		_debug_test_panel = inst as CanvasLayer
		_debug_test_panel.name = "AdMobTestPanel"
		if _debug_test_panel.has_method("bind_ad_service"):
			_debug_test_panel.call("bind_ad_service", self)
		add_child(_debug_test_panel)


func _show_mock_interstitial_overlay(visible_flag: bool) -> void:
	if not OS.is_debug_build():
		return
	if visible_flag:
		if _mock_interstitial_layer == null:
			_mock_interstitial_layer = CanvasLayer.new()
			_mock_interstitial_layer.name = "MockInterstitialLayer"
			_mock_interstitial_layer.layer = 115

			var bg := ColorRect.new()
			bg.set_anchors_preset(Control.PRESET_FULL_RECT)
			bg.color = Color(0.03, 0.05, 0.10, 0.88)
			bg.mouse_filter = Control.MOUSE_FILTER_STOP
			_mock_interstitial_layer.add_child(bg)

			var center := CenterContainer.new()
			center.set_anchors_preset(Control.PRESET_FULL_RECT)
			center.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_mock_interstitial_layer.add_child(center)

			var lbl := Label.new()
			lbl.text = "ADMOB TEST INTERSTITIAL\n%s\n(Closing automatically...)" % TEST_ANDROID_INTERSTITIAL_ID
			lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lbl.add_theme_font_size_override("font_size", 32)
			lbl.add_theme_color_override("font_color", Color(0.82, 0.96, 1.0, 1.0))
			center.add_child(lbl)

			add_child(_mock_interstitial_layer)
		_mock_interstitial_layer.visible = true
	elif _mock_interstitial_layer != null:
		_mock_interstitial_layer.visible = false


func _request_ump_consent() -> void:
	if not Engine.has_singleton("PoingGodotAdMobConsentInformation") or not Engine.has_singleton("PoingGodotAdMobUserMessagingPlatform"):
		_initialize_mobile_ads()
		return
	_ump_in_progress = true
	if _ump_timeout_timer != null:
		_ump_timeout_timer.start(UMP_TIMEOUT_SEC)
	var request := ConsentRequestParameters.new()
	UserMessagingPlatform.consent_information.update(
		request,
		_on_ump_update_success,
		_on_ump_update_failure
	)


func _finish_ump_and_init() -> void:
	_ump_in_progress = false
	if _ump_timeout_timer != null:
		_ump_timeout_timer.stop()
	_initialize_mobile_ads()


func _on_ump_timeout() -> void:
	if not is_inside_tree() or not _ump_in_progress:
		return
	_emit_debug_event("UMP timeout -> init SDK")
	_finish_ump_and_init()


func _on_ump_update_success() -> void:
	if UserMessagingPlatform.consent_information.get_is_consent_form_available():
		UserMessagingPlatform.load_consent_form(_on_ump_form_loaded, _on_ump_form_failed)
	else:
		_finish_ump_and_init()


func _on_ump_update_failure(_error: FormError) -> void:
	_finish_ump_and_init()


func _on_ump_form_loaded(form: ConsentForm) -> void:
	_consent_form = form
	var status := UserMessagingPlatform.consent_information.get_consent_status()
	if status == ConsentInformation.ConsentStatus.REQUIRED:
		if _ump_timeout_timer != null:
			_ump_timeout_timer.stop()
		form.show(_on_ump_form_dismissed)
	else:
		_consent_form = null
		_finish_ump_and_init()


func _on_ump_form_failed(_error: FormError) -> void:
	_consent_form = null
	_finish_ump_and_init()


func _on_ump_form_dismissed(_error: FormError) -> void:
	_consent_form = null
	_finish_ump_and_init()


func _initialize_mobile_ads() -> void:
	if _mobile_ads_init_started or not _is_android_runtime:
		return
	_mobile_ads_init_started = true
	MobileAds.initialize(_init_listener)


func _on_sdk_init_complete() -> void:
	_is_initialized = true
	_emit_debug_event("SDK initialized")
	_preload_rewarded(_active_reward_kind)
	if not _is_ads_removed():
		_preload_interstitial()
		if _banner_visible:
			if _ad_view == null:
				_create_and_load_banner()
			else:
				_ad_view.show()


func _create_and_load_banner() -> void:
	if _is_ads_removed() or not _is_android_runtime or not _is_initialized or not _banner_visible:
		return
	var unit_id := _resolve_banner_unit_id()
	if unit_id.is_empty():
		_emit_debug_event("Banner not configured")
		return
	if _banner_retry_timer != null:
		_banner_retry_timer.stop()
	if _ad_view != null:
		_ad_view.destroy()
		_ad_view = null
	_banner_loaded = false
	var ad_size := AdSize.get_current_orientation_anchored_adaptive_banner_ad_size(AdSize.FULL_WIDTH)
	_ad_view = AdView.new(unit_id, ad_size, AdPosition.BOTTOM)
	_ad_view.ad_listener = _banner_listener
	_ad_view.load_ad(AdRequest.new())


func _on_sdk_banner_loaded() -> void:
	_banner_loaded = true
	_banner_retry_attempt = 0
	if _banner_retry_timer != null:
		_banner_retry_timer.stop()
	if not _banner_visible and _ad_view != null:
		_ad_view.hide()
	_emit_debug_event("Banner loaded")


func _on_sdk_banner_failed(reason: String) -> void:
	_banner_loaded = false
	_emit_debug_event("Banner load failed: %s" % reason)
	if _is_ads_removed():
		return
	if _is_android_runtime and _is_initialized and _banner_visible and _banner_retry_timer != null:
		var idx := mini(_banner_retry_attempt, BANNER_RETRY_BACKOFF_SECS.size() - 1)
		_banner_retry_attempt += 1
		_banner_retry_timer.start(BANNER_RETRY_BACKOFF_SECS[idx])


func _on_banner_retry_timeout() -> void:
	if not is_inside_tree() or not _is_android_runtime or not _is_initialized or not _banner_visible:
		return
	if not _banner_loaded:
		_create_and_load_banner()


func _preload_interstitial() -> void:
	if _is_ads_removed() or not _is_android_runtime or not _is_initialized or _interstitial_loading or _interstitial_ad != null:
		return
	var unit_id := _resolve_interstitial_unit_id()
	if unit_id.is_empty():
		return
	if _interstitial_retry_timer != null:
		_interstitial_retry_timer.stop()
	_interstitial_loading = true
	_interstitial_loader = InterstitialAdLoader.new()
	_interstitial_loader.load(unit_id, AdRequest.new(), _interstitial_load_cb)


func _on_sdk_interstitial_loaded(ad: InterstitialAd) -> void:
	_interstitial_loading = false
	if _is_ads_removed():
		if ad != null:
			ad.destroy()
		_emit_debug_event("Interstitial discarded on load (remove_ads active)")
		return
	_interstitial_retry_attempt = 0
	if _interstitial_ad != null:
		_interstitial_ad.destroy()
	ad.full_screen_content_callback = _interstitial_content_cb
	_interstitial_ad = ad
	_emit_debug_event("Interstitial loaded")


func _on_sdk_interstitial_failed_to_load(reason: String) -> void:
	_interstitial_loading = false
	_emit_debug_event("Interstitial load failed: %s" % reason)
	if _is_ads_removed():
		return
	if _is_android_runtime and _is_initialized and _interstitial_retry_timer != null:
		var idx := mini(_interstitial_retry_attempt, INTERSTITIAL_RETRY_BACKOFF_SECS.size() - 1)
		_interstitial_retry_attempt += 1
		_interstitial_retry_timer.start(INTERSTITIAL_RETRY_BACKOFF_SECS[idx])


func _on_interstitial_retry_timeout() -> void:
	if not is_inside_tree() or not _is_android_runtime or not _is_initialized:
		return
	if _interstitial_ad == null and not _interstitial_loading:
		_preload_interstitial()


func _show_interstitial_internal(on_closed: Callable) -> void:
	_interstitial_showing = true
	_interstitial_showed = false
	_pending_interstitial_cb = on_closed
	_interstitial_gen += 1
	var my_gen := _interstitial_gen
	_set_ad_audio_paused(true)

	if _force_manual_sdk_mode:
		if _interstitial_show_timeout_timer != null:
			_interstitial_show_timeout_timer.start(INTERSTITIAL_SHOW_TIMEOUT_SEC)
		_emit_debug_event("Interstitial showing (manual)")
		return

	if _is_android_runtime:
		if _interstitial_ad != null:
			if _interstitial_show_timeout_timer != null:
				_interstitial_show_timeout_timer.start(INTERSTITIAL_SHOW_TIMEOUT_SEC)
			_interstitial_ad.show()
		else:
			on_sdk_interstitial_failed("not_loaded")
		return

	if OS.has_feature("editor") or not OS.has_feature("android"):
		_simulate_interstitial_ad(my_gen)
		return

	on_sdk_interstitial_failed("sdk_unavailable")


func _on_interstitial_show_timeout() -> void:
	if is_inside_tree() and _interstitial_showing and not _interstitial_showed:
		on_sdk_interstitial_failed("show_timeout")


func _simulate_interstitial_ad(gen: int) -> void:
	_show_mock_interstitial_overlay(true)
	on_sdk_interstitial_showed()
	await get_tree().create_timer(DEV_SIM_INTERSTITIAL_DELAY_SEC).timeout
	if not is_inside_tree() or not _interstitial_showing or gen != _interstitial_gen:
		return
	_show_mock_interstitial_overlay(false)
	on_sdk_interstitial_dismissed()


func on_sdk_interstitial_showed() -> void:
	if not _interstitial_showing:
		return
	_interstitial_showed = true
	if _interstitial_show_timeout_timer != null:
		_interstitial_show_timeout_timer.stop()
	_emit_debug_event("Interstitial showed")


func on_sdk_interstitial_dismissed() -> void:
	if not _interstitial_showing:
		return
	_interstitial_showing = false
	_interstitial_showed = false
	if _interstitial_show_timeout_timer != null:
		_interstitial_show_timeout_timer.stop()
	_show_mock_interstitial_overlay(false)
	reset_interstitial_timer()
	if _interstitial_ad != null:
		_interstitial_ad.destroy()
		_interstitial_ad = null
	_preload_interstitial()
	_set_ad_audio_paused(false)
	_emit_debug_event("Interstitial dismissed")
	var cb := _pending_interstitial_cb
	_pending_interstitial_cb = Callable()
	var gs := _get_game_state()
	if gs != null and gs.has_method("record_interstitial_shown"):
		gs.call("record_interstitial_shown")
	interstitial_ad_closed.emit(true)
	_invoke_callback(cb)


func on_sdk_interstitial_failed(reason: String = "ad_show_failed") -> void:
	if not _interstitial_showing:
		return
	_interstitial_showing = false
	_interstitial_showed = false
	if _interstitial_show_timeout_timer != null:
		_interstitial_show_timeout_timer.stop()
	_show_mock_interstitial_overlay(false)
	if _interstitial_ad != null:
		_interstitial_ad.destroy()
		_interstitial_ad = null
	_preload_interstitial()
	_set_ad_audio_paused(false)
	_emit_debug_event("Interstitial failed: %s" % reason)
	var cb := _pending_interstitial_cb
	_pending_interstitial_cb = Callable()
	interstitial_ad_closed.emit(false)
	_invoke_callback(cb)


func _invoke_callback(cb: Callable) -> void:
	if cb.is_valid():
		cb.call()


func _preload_rewarded(kind: AdRewardKind = AdRewardKind.HINTS) -> void:
	if not _is_android_runtime or not _is_initialized or _is_loading:
		return
	var unit_id := _resolve_rewarded_unit_id(kind)
	if unit_id.is_empty():
		if _ad_in_progress and _show_when_loaded:
			_show_when_loaded = false
			on_sdk_ad_failed("ad_not_configured")
		return
	if _retry_timer != null:
		_retry_timer.stop()
	_is_loading = true
	_loading_unit_id = unit_id
	_ad_loader = RewardedAdLoader.new()
	_ad_loader.load(unit_id, AdRequest.new(), _load_callback)


func _on_sdk_ad_loaded(ad: RewardedAd) -> void:
	_is_loading = false
	_retry_attempt = 0
	if _rewarded_ad != null:
		_rewarded_ad.destroy()
	ad.full_screen_content_callback = _content_callback
	_rewarded_ad = ad
	_loaded_unit_id = _loading_unit_id
	_emit_debug_event("Rewarded loaded")
	if _ad_in_progress and _show_when_loaded:
		var target_unit_id := _resolve_rewarded_unit_id(_active_reward_kind)
		if _loaded_unit_id == target_unit_id:
			_show_when_loaded = false
			_show_requested = true
			_rewarded_ad.show(_reward_listener)
		else:
			_rewarded_ad.destroy()
			_rewarded_ad = null
			_loaded_unit_id = ""
			_preload_rewarded(_active_reward_kind)


func _on_sdk_ad_failed_to_load(reason: String) -> void:
	_is_loading = false
	_emit_debug_event("Rewarded load failed: %s" % reason)
	if _ad_in_progress and _show_when_loaded:
		_show_when_loaded = false
		on_sdk_ad_failed("ad_load_failed")
	if _is_android_runtime and _is_initialized and _retry_timer != null:
		var idx := mini(_retry_attempt, RETRY_BACKOFF_SECS.size() - 1)
		_retry_attempt += 1
		_retry_timer.start(RETRY_BACKOFF_SECS[idx])


func _on_retry_timeout() -> void:
	if not is_inside_tree() or not _is_android_runtime or not _is_initialized:
		return
	if _rewarded_ad == null and not _is_loading:
		_preload_rewarded(_active_reward_kind)


func _start_rewarded_ad(kind: AdRewardKind) -> void:
	if is_ad_in_progress():
		return
	_ad_in_progress = true
	_ad_showing = false
	_show_when_loaded = false
	_show_requested = false
	_reward_earned_pending = false
	_awaiting_dismiss_grace = false
	_active_reward_kind = kind
	_ad_gen += 1
	var my_gen := _ad_gen
	if _dismiss_grace_timer != null:
		_dismiss_grace_timer.stop()
	_set_ad_audio_paused(true)

	if _force_manual_sdk_mode:
		if _load_timeout_timer != null:
			_load_timeout_timer.start(AD_LOAD_TIMEOUT_SEC)
		return

	if _is_android_runtime:
		var target_unit_id := _resolve_rewarded_unit_id(kind)
		if target_unit_id.is_empty():
			on_sdk_ad_failed("ad_not_configured")
			return
		if _load_timeout_timer != null:
			_load_timeout_timer.start(AD_LOAD_TIMEOUT_SEC)
		if _rewarded_ad != null and _loaded_unit_id == target_unit_id:
			_show_requested = true
			_rewarded_ad.show(_reward_listener)
		else:
			if _rewarded_ad != null:
				_rewarded_ad.destroy()
				_rewarded_ad = null
				_loaded_unit_id = ""
			_show_when_loaded = true
			if not _mobile_ads_init_started and not _ump_in_progress:
				_initialize_mobile_ads()
			else:
				_preload_rewarded(kind)
		return

	if OS.has_feature("editor") or not OS.has_feature("android"):
		if _load_timeout_timer != null:
			_load_timeout_timer.start(AD_LOAD_TIMEOUT_SEC)
		_simulate_rewarded_ad(my_gen)
		return

	# Real Android build without PoingGodotAdMob singleton: fail safely, never grant free reward
	on_sdk_ad_failed("sdk_unavailable")


func _on_load_timeout() -> void:
	if not is_inside_tree() or not _ad_in_progress or _ad_showing:
		return
	on_sdk_ad_failed("timeout")


func _on_dismiss_grace_timeout() -> void:
	if not is_inside_tree() or not _ad_in_progress or not _awaiting_dismiss_grace or _dismiss_grace_gen != _ad_gen:
		return
	_awaiting_dismiss_grace = false
	_destroy_pending_ad()
	_finish_ad(false)


func _simulate_rewarded_ad(gen: int) -> void:
	# Clean dev-mode grant so gameplay loop can be tested immediately on desktop/editor
	await get_tree().create_timer(DEV_SIM_AD_DELAY_SEC).timeout
	if not is_inside_tree() or not _ad_in_progress or gen != _ad_gen:
		return
	on_sdk_ad_showed()
	on_sdk_reward_earned()
	on_sdk_ad_dismissed()


func on_sdk_ad_showed() -> void:
	if not _ad_in_progress:
		return
	_ad_showing = true
	_show_when_loaded = false
	if _load_timeout_timer != null:
		_load_timeout_timer.stop()
	_emit_debug_event("Rewarded showed")


func on_sdk_reward_earned() -> void:
	if not _ad_in_progress:
		return
	_reward_earned_pending = true
	_emit_debug_event("Rewarded earned")
	if _awaiting_dismiss_grace:
		_awaiting_dismiss_grace = false
		if _dismiss_grace_timer != null:
			_dismiss_grace_timer.stop()
		_destroy_pending_ad()
		_finish_ad(true)


func on_sdk_ad_failed(reason: String = "ad_load_failed") -> void:
	if not _ad_in_progress:
		return
	_ad_showing = false
	_show_when_loaded = false
	_awaiting_dismiss_grace = false
	if (reason == "ad_show_failed" or _show_requested) and _rewarded_ad != null:
		_rewarded_ad.destroy()
		_rewarded_ad = null
		_loaded_unit_id = ""
		_preload_rewarded(_active_reward_kind)
	_destroy_pending_ad()
	_finish_ad(false, reason)


func on_sdk_ad_dismissed() -> void:
	if not _ad_in_progress or _awaiting_dismiss_grace:
		return
	_ad_showing = false
	_show_when_loaded = false
	if _load_timeout_timer != null:
		_load_timeout_timer.stop()
	if _rewarded_ad != null:
		_destroy_pending_ad()
		_pending_destroy_ad = _rewarded_ad
		_rewarded_ad = null
		_loaded_unit_id = ""
		_preload_rewarded(_active_reward_kind)
	if _reward_earned_pending:
		_destroy_pending_ad()
		_finish_ad(true)
	else:
		_awaiting_dismiss_grace = true
		_dismiss_grace_gen = _ad_gen
		if _dismiss_grace_timer != null:
			_dismiss_grace_timer.start(DISMISS_GRACE_SEC)


func _destroy_pending_ad() -> void:
	if _pending_destroy_ad != null:
		_pending_destroy_ad.destroy()
		_pending_destroy_ad = null


func _set_ad_audio_paused(paused: bool) -> void:
	_audio_paused_by_ad = paused
	var audio_mgr := _audio_manager_override
	if audio_mgr == null:
		var tree := get_tree()
		audio_mgr = tree.root.get_node_or_null("AudioManager") if tree != null else null
	if audio_mgr != null and audio_mgr.has_method("set_ad_audio_paused"):
		audio_mgr.call("set_ad_audio_paused", paused)


func _finish_ad(granted: bool, fail_reason: String = "") -> void:
	if not _ad_in_progress:
		return
	_ad_in_progress = false
	_ad_showing = false
	_show_when_loaded = false
	_show_requested = false
	_reward_earned_pending = false
	_awaiting_dismiss_grace = false
	if _load_timeout_timer != null:
		_load_timeout_timer.stop()
	if _dismiss_grace_timer != null:
		_dismiss_grace_timer.stop()
	_set_ad_audio_paused(false)
	if granted:
		_watched_rewarded_this_level = true
		reset_interstitial_timer()
		var gs := _get_game_state()
		if _active_reward_kind == AdRewardKind.REVIVE_MOVES:
			rewarded_revive_completed.emit(REWARD_REVIVE_MOVES_PER_AD)
		elif _active_reward_kind == AdRewardKind.AUTO_SOLVE:
			if gs != null and gs.has_method("add_auto_solves"):
				gs.call("add_auto_solves", REWARD_AUTO_SOLVES_PER_AD)
			rewarded_auto_solve_completed.emit(REWARD_AUTO_SOLVES_PER_AD)
		else:
			if gs != null and gs.has_method("add_hints"):
				gs.call("add_hints", REWARD_HINTS_PER_AD)
			rewarded_ad_completed.emit(REWARD_HINTS_PER_AD)
	elif not fail_reason.is_empty():
		_emit_debug_event("Rewarded failed: %s" % fail_reason)
		rewarded_ad_failed.emit(fail_reason)
	else:
		_emit_debug_event("Rewarded dismissed (no reward)")
		rewarded_ad_dismissed.emit()
