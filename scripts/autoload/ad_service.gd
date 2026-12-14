extends Node

signal rewarded_ad_completed(reward_hints: int)
signal rewarded_revive_completed(extra_moves: int)
signal rewarded_auto_solve_completed(reward_auto_solves: int)
signal rewarded_ad_failed(reason: String)
signal rewarded_ad_dismissed()

enum AdRewardKind {
	HINTS,
	REVIVE_MOVES,
	AUTO_SOLVE,
}

const REWARD_HINTS_PER_AD: int = 3
const REWARD_REVIVE_MOVES_PER_AD: int = 8
const REWARD_AUTO_SOLVES_PER_AD: int = 1

const TEST_ANDROID_REWARDED_ID: String = "ca-app-pub-3940256099942544/5224354917"
# TODO: fill AdMob Production Unit IDs for com.ngpdroid.numberslidequest before release
const PROD_ANDROID_REWARDED_IDS: Dictionary = {
	AdRewardKind.HINTS: "",
	AdRewardKind.REVIVE_MOVES: "",
	AdRewardKind.AUTO_SOLVE: "",
}

const DEV_SIM_AD_DELAY_SEC: float = 0.35
const AD_LOAD_TIMEOUT_SEC: float = 12.0
const DISMISS_GRACE_SEC: float = 0.6
const RETRY_BACKOFF_SECS: Array[float] = [3.0, 6.0, 15.0, 30.0]

var _is_android_runtime: bool = false
var _force_manual_sdk_mode: bool = false
var _audio_manager_override: Node = null
var _game_state_override: Node = null
var _mobile_ads_init_started: bool = false
var _is_initialized: bool = false
var _is_loading: bool = false
var _retry_attempt: int = 0

var _ad_in_progress: bool = false
var _ad_showing: bool = false
var _show_when_loaded: bool = false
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

# Poing Studios AdMob v5.1.0 references (stored as members to prevent GC)
var _rewarded_ad: RewardedAd
var _pending_destroy_ad: RewardedAd
var _ad_loader: RewardedAdLoader
var _consent_form: ConsentForm
var _init_listener: OnInitializationCompleteListener
var _load_callback: RewardedAdLoadCallback
var _content_callback: FullScreenContentCallback
var _reward_listener: OnUserEarnedRewardListener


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

	if _is_android_runtime:
		_setup_sdk_listeners()
		_request_ump_consent()


func _exit_tree() -> void:
	if _load_timeout_timer != null:
		_load_timeout_timer.stop()
	if _retry_timer != null:
		_retry_timer.stop()
	if _dismiss_grace_timer != null:
		_dismiss_grace_timer.stop()
	if _rewarded_ad != null:
		_rewarded_ad.destroy()
		_rewarded_ad = null
	_destroy_pending_ad()
	if _audio_paused_by_ad:
		_set_ad_audio_paused(false)


func is_ad_in_progress() -> bool:
	return _ad_in_progress


func is_rewarded_ready() -> bool:
	if _is_android_runtime:
		return _rewarded_ad != null
	return OS.has_feature("editor") or not OS.has_feature("android")


func request_rewarded_hints() -> void:
	_start_rewarded_ad(AdRewardKind.HINTS)


func request_rewarded_revive() -> void:
	_start_rewarded_ad(AdRewardKind.REVIVE_MOVES)


func request_rewarded_auto_solve() -> void:
	_start_rewarded_ad(AdRewardKind.AUTO_SOLVE)


func _resolve_rewarded_unit_id(kind: AdRewardKind) -> String:
	if OS.is_debug_build():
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

	_load_callback = RewardedAdLoadCallback.new()
	_load_callback.on_ad_loaded = func(ad: RewardedAd) -> void:
		call_deferred("_on_sdk_ad_loaded", ad)
	_load_callback.on_ad_failed_to_load = func(err: LoadAdError) -> void:
		var msg := err.message if err != null else "ad_load_failed"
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


func _request_ump_consent() -> void:
	if UserMessagingPlatform.consent_information == null:
		_initialize_mobile_ads()
		return
	var request := ConsentRequestParameters.new()
	UserMessagingPlatform.consent_information.update(
		request,
		_on_ump_update_success,
		_on_ump_update_failure
	)


func _on_ump_update_success() -> void:
	if UserMessagingPlatform.consent_information.get_is_consent_form_available():
		UserMessagingPlatform.load_consent_form(_on_ump_form_loaded, _on_ump_form_failed)
	else:
		_initialize_mobile_ads()


func _on_ump_update_failure(_error: FormError) -> void:
	_initialize_mobile_ads()


func _on_ump_form_loaded(form: ConsentForm) -> void:
	_consent_form = form
	var status := UserMessagingPlatform.consent_information.get_consent_status()
	if status == ConsentInformation.ConsentStatus.REQUIRED:
		form.show(_on_ump_form_dismissed)
	else:
		_consent_form = null
		_initialize_mobile_ads()


func _on_ump_form_failed(_error: FormError) -> void:
	_consent_form = null
	_initialize_mobile_ads()


func _on_ump_form_dismissed(_error: FormError) -> void:
	_consent_form = null
	_initialize_mobile_ads()


func _initialize_mobile_ads() -> void:
	if _mobile_ads_init_started or not _is_android_runtime:
		return
	_mobile_ads_init_started = true
	MobileAds.initialize(_init_listener)


func _on_sdk_init_complete() -> void:
	_is_initialized = true
	_preload_rewarded(_active_reward_kind)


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
	if _ad_in_progress and _show_when_loaded:
		_show_when_loaded = false
		_rewarded_ad.show(_reward_listener)


func _on_sdk_ad_failed_to_load(_reason: String) -> void:
	_is_loading = false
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
	if _ad_in_progress:
		return
	_ad_in_progress = true
	_ad_showing = false
	_show_when_loaded = false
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
			_rewarded_ad.show(_reward_listener)
		else:
			if _rewarded_ad != null:
				_rewarded_ad.destroy()
				_rewarded_ad = null
				_loaded_unit_id = ""
			_show_when_loaded = true
			if not _mobile_ads_init_started:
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


func on_sdk_reward_earned() -> void:
	if not _ad_in_progress:
		return
	_reward_earned_pending = true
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
	if reason == "ad_show_failed" and _rewarded_ad != null:
		_rewarded_ad.destroy()
		_rewarded_ad = null
		_loaded_unit_id = ""
		_preload_rewarded(_active_reward_kind)
	_destroy_pending_ad()
	_finish_ad(false, reason)


func on_sdk_ad_dismissed() -> void:
	if not _ad_in_progress:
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
	_reward_earned_pending = false
	_awaiting_dismiss_grace = false
	if _load_timeout_timer != null:
		_load_timeout_timer.stop()
	if _dismiss_grace_timer != null:
		_dismiss_grace_timer.stop()
	_set_ad_audio_paused(false)
	if granted:
		var gs := _game_state_override
		if gs == null:
			var tree := get_tree()
			gs = tree.root.get_node_or_null("GameState") if tree != null else null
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
		rewarded_ad_failed.emit(fail_reason)
	else:
		rewarded_ad_dismissed.emit()
