extends SceneTree

## Unit tests for LockRules (metal-lock unlock invariants).
## Run: godot --headless --path . -s tests/test_lock_rules.gd

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	_run_tests()
	print("LockRules tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] " + label)
	else:
		_failed += 1
		push_error("[FAIL] " + label)


func _run_tests() -> void:
	# 1. Tile <= 1 is invalid as a locked tile and always treated as unlocked
	_check(not LockRules.is_valid_locked_tile(1), "tile 1 is not a valid locked tile")
	_check(not LockRules.is_valid_locked_tile(0), "tile 0 is not a valid locked tile")
	_check(not LockRules.is_valid_locked_tile(-2), "negative tile is not a valid locked tile")
	_check(LockRules.is_valid_locked_tile(2), "tile 2 is a valid locked tile")
	_check(LockRules.is_unlock_satisfied(PackedInt32Array([2, 1, 3, 0]), 2, 1), "tile 1 always unlocked")

	# 2. Predecessor (val - 1) is in its target slot (index val - 2)
	# 3x3 board: tile 4 is at index 3 (target slot for 4), tile 5 is at index 8 -> tile 5 unlocks
	var b_target := PackedInt32Array([
		1, 2, 3,
		4, 7, 6,
		8, 0, 5,
	])
	_check(LockRules.is_unlock_satisfied(b_target, 3, 5), "unlocks when predecessor is in target slot")

	# 3. Predecessor is directly to the left on the same row (not in target slot)
	# 3x3 board: tile 4 is at index 7 (row 2, col 1), tile 5 is at index 8 (row 2, col 2) -> unlocks
	var b_left := PackedInt32Array([
		2, 1, 3,
		6, 7, 8,
		0, 4, 5,
	])
	_check(LockRules.is_unlock_satisfied(b_left, 3, 5), "unlocks when predecessor is directly left on same row")

	# 4. Row-wrap edge case: predecessor at lidx - 1 on previous row MUST NOT unlock
	# 3x3 board: tile 4 is at index 2 (row 0, col 2), tile 5 is at index 3 (row 1, col 0)
	var b_wrap := PackedInt32Array([
		2, 1, 4,
		5, 7, 8,
		6, 3, 0,
	])
	_check(not LockRules.is_unlock_satisfied(b_wrap, 3, 5), "stays locked when predecessor wraps from previous row")

	# 5. Predecessor is neither in target slot nor directly left
	var b_locked := PackedInt32Array([
		2, 1, 3,
		7, 5, 4,
		6, 8, 0,
	])
	_check(not LockRules.is_unlock_satisfied(b_locked, 3, 5), "stays locked when predecessor is to the right")

	# 6. Locked tile not present on board & predecessor not in target slot
	var b_missing := PackedInt32Array([
		2, 1, 3,
		7, 6, 4,
		8, 0, 9,
	])
	_check(not LockRules.is_unlock_satisfied(b_missing, 3, 5), "stays locked when tile missing and predecessor displaced")

	# 7. Degenerate size <= 0
	_check(LockRules.is_unlock_satisfied(b_locked, 0, 5), "size <= 0 safely returns true")
