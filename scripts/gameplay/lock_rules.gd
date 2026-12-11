class_name LockRules
extends RefCounted

## Single source of truth for metal-lock unlock conditions shared across
## Board3D, PuzzleSolver, and level verification tools.
##
## Rule: Tile `val` (must be >= 2; tile 1 is never allowed to be locked) unlocks when
## its predecessor (`val - 1`) is either:
##   1. Placed in its target slot (`board[val - 2] == val - 1`), OR
##   2. Directly to the left of `val` on the same row.


static func is_valid_locked_tile(val: int) -> bool:
	return val >= 2


static func is_unlock_satisfied(board: PackedInt32Array, size: int, val: int) -> bool:
	if val <= 1 or size <= 0:
		return true
	var req := val - 1
	var req_idx := req - 1
	if req_idx < board.size() and board[req_idx] == req:
		return true
	var lidx := board.find(val)
	if lidx >= 0 and (lidx % size) > 0 and board[lidx - 1] == req:
		return true
	return false
