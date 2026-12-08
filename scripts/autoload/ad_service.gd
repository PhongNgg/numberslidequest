extends Node

signal rewarded_ad_completed(reward_hints: int)

# Placeholder hook for future AdMob / Google Play Ads integration.
# Replace _simulate_rewarded_ad() with real AdMob RewardedAd callback when ready to publish.
const REWARD_HINTS_PER_AD: int = 3


func request_rewarded_hints() -> void:
	# Clean dev-mode grant so gameplay loop can be tested immediately without external SDK
	await get_tree().create_timer(0.35).timeout
	GameState.add_hints(REWARD_HINTS_PER_AD)
	rewarded_ad_completed.emit(REWARD_HINTS_PER_AD)
