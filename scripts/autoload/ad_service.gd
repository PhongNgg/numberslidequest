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

# Placeholder hook for future AdMob / Google Play Ads integration.
# Connect real SDK callbacks to on_sdk_reward_earned / on_sdk_ad_failed / on_sdk_ad_dismissed.
const REWARD_HINTS_PER_AD: int = 3
const REWARD_REVIVE_MOVES_PER_AD: int = 8
const REWARD_AUTO_SOLVES_PER_AD: int = 1
const DEV_SIM_AD_DELAY_SEC: float = 0.35
const AD_TIMEOUT_SEC: float = 45.0

var _ad_in_progress: bool = false
var _ad_gen: int = 0
var _active_reward_kind: AdRewardKind = AdRewardKind.HINTS
var _timeout_timer: Timer


func _ready() -> void:
	_timeout_timer = Timer.new()
	_timeout_timer.one_shot = true
	_timeout_timer.wait_time = AD_TIMEOUT_SEC
	_timeout_timer.timeout.connect(_on_ad_timeout)
	add_child(_timeout_timer)


func request_rewarded_hints() -> void:
	_start_rewarded_ad(AdRewardKind.HINTS)


func request_rewarded_revive() -> void:
	_start_rewarded_ad(AdRewardKind.REVIVE_MOVES)


func request_rewarded_auto_solve() -> void:
	_start_rewarded_ad(AdRewardKind.AUTO_SOLVE)


func _start_rewarded_ad(kind: AdRewardKind) -> void:
	if _ad_in_progress:
		return
	_ad_in_progress = true
	_active_reward_kind = kind
	_ad_gen += 1
	var my_gen := _ad_gen
	# Pause game audio while fullscreen ad plays (Android audio focus safety)
	AudioManager.set_ad_audio_paused(true)
	if _timeout_timer != null:
		_timeout_timer.start(AD_TIMEOUT_SEC)
	_simulate_rewarded_ad(my_gen)


func _on_ad_timeout() -> void:
	if not is_inside_tree() or not _ad_in_progress:
		return
	on_sdk_ad_failed("timeout")


func _simulate_rewarded_ad(gen: int) -> void:
	# Clean dev-mode grant so gameplay loop can be tested immediately without external SDK
	await get_tree().create_timer(DEV_SIM_AD_DELAY_SEC).timeout
	if not is_inside_tree() or not _ad_in_progress or gen != _ad_gen:
		return
	on_sdk_reward_earned()


func on_sdk_reward_earned() -> void:
	_finish_ad(true)


func on_sdk_ad_failed(reason: String = "ad_load_failed") -> void:
	_finish_ad(false, reason)


func on_sdk_ad_dismissed() -> void:
	_finish_ad(false)


func _finish_ad(granted: bool, fail_reason: String = "") -> void:
	if not _ad_in_progress:
		return
	_ad_in_progress = false
	if _timeout_timer != null:
		_timeout_timer.stop()
	AudioManager.set_ad_audio_paused(false)
	if granted:
		if _active_reward_kind == AdRewardKind.REVIVE_MOVES:
			rewarded_revive_completed.emit(REWARD_REVIVE_MOVES_PER_AD)
		elif _active_reward_kind == AdRewardKind.AUTO_SOLVE:
			GameState.add_auto_solves(REWARD_AUTO_SOLVES_PER_AD)
			rewarded_auto_solve_completed.emit(REWARD_AUTO_SOLVES_PER_AD)
		else:
			GameState.add_hints(REWARD_HINTS_PER_AD)
			rewarded_ad_completed.emit(REWARD_HINTS_PER_AD)
	elif not fail_reason.is_empty():
		rewarded_ad_failed.emit(fail_reason)
	else:
		rewarded_ad_dismissed.emit()
