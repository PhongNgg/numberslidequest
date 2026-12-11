extends Node

signal rewarded_ad_completed(reward_hints: int)
signal rewarded_ad_failed(reason: String)
signal rewarded_ad_dismissed()

# Placeholder hook for future AdMob / Google Play Ads integration.
# Connect real SDK callbacks to on_sdk_reward_earned / on_sdk_ad_failed / on_sdk_ad_dismissed.
const REWARD_HINTS_PER_AD: int = 3
const DEV_SIM_AD_DELAY_SEC: float = 0.35

var _ad_in_progress: bool = false


func request_rewarded_hints() -> void:
	if _ad_in_progress:
		return
	_ad_in_progress = true
	# Pause game audio while fullscreen ad plays (Android audio focus safety)
	AudioManager.set_ad_audio_paused(true)
	_simulate_rewarded_ad()


func _simulate_rewarded_ad() -> void:
	# Clean dev-mode grant so gameplay loop can be tested immediately without external SDK
	await get_tree().create_timer(DEV_SIM_AD_DELAY_SEC).timeout
	on_sdk_reward_earned()


func on_sdk_reward_earned() -> void:
	_finish_ad(true)


func on_sdk_ad_failed(reason: String = "ad_load_failed") -> void:
	_finish_ad(false, reason)


func on_sdk_ad_dismissed() -> void:
	_finish_ad(false)


func _finish_ad(granted: bool, fail_reason: String = "") -> void:
	_ad_in_progress = false
	AudioManager.set_ad_audio_paused(false)
	if granted:
		GameState.add_hints(REWARD_HINTS_PER_AD)
		rewarded_ad_completed.emit(REWARD_HINTS_PER_AD)
	elif not fail_reason.is_empty():
		rewarded_ad_failed.emit(fail_reason)
	else:
		rewarded_ad_dismissed.emit()
