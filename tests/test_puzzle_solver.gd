extends SceneTree

## Headless unit tests for PuzzleSolver (3x3 exact A*, constraints, parity,
## Tier-2 fallback & history cancellation, 4x4/5x5 path verification).
## Run: godot --headless --path . -s tests/test_puzzle_solver.gd

const PuzzleSolverScript = preload("res://scripts/gameplay/puzzle_solver.gd")
const GameStateScript = preload("res://scripts/autoload/game_state.gd")

var _passed: int = 0
var _failed: int = 0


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


func _find_empty(board: PackedInt32Array, size: int) -> Vector2i:
	for i in range(board.size()):
		if board[i] == 0:
			return Vector2i(i % size, i / size)
	return Vector2i(-1, -1)


func _is_solved(board: PackedInt32Array) -> bool:
	for i in range(board.size()):
		var v := board[i]
		if v > 0 and v != i + 1:
			return false
	return true


func _simulate_path(
	start_board: PackedInt32Array,
	size: int,
	locked_set: Dictionary,
	heavy_axes: Dictionary,
	path: Array[Vector2i]
) -> bool:
	var b := start_board.duplicate()
	var empty := _find_empty(b, size)
	for step in path:
		if step.x < 0 or step.x >= size or step.y < 0 or step.y >= size:
			return false
		var d := empty - step
		if absi(d.x) + absi(d.y) != 1:
			return false
		var idx := step.y * size + step.x
		var val := b[idx]
		if val <= 0:
			return false
		# Heavy axis check
		if heavy_axes.has(val):
			var ax := str(heavy_axes[val])
			if (ax == "H" and d.y != 0) or (ax == "V" and d.x != 0):
				return false
		# Lock check (tile locked while its required predecessor isn't in place)
		if locked_set.has(val):
			var req := int(locked_set[val])
			if req > 0 and req <= b.size() and b[req - 1] != req:
				return false
		b[empty.y * size + empty.x] = val
		b[idx] = 0
		empty = step
	return _is_solved(b)


func _init() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	# --- Case 1: Already solved 3x3 returns empty ---
	var solved := PackedInt32Array([1, 2, 3, 4, 5, 6, 7, 8, 0])
	var p1: Array[Vector2i] = PuzzleSolverScript.find_full_solution_path(solved, 3, Vector2i(2, 2), {}, {})
	_assert(p1.is_empty(), "Case 1: already solved 3x3 returns empty path")
	var best1: Vector2i = PuzzleSolverScript.find_best_next_tile(solved, 3, Vector2i(2, 2), {}, {})
	_assert_eq(best1, Vector2i(-1, -1), "Case 1: find_best_next_tile returns (-1,-1) when solved")

	# --- Case 2: 1-move 3x3 ---
	var b2 := PackedInt32Array([1, 2, 3, 4, 5, 6, 7, 0, 8])
	var p2: Array[Vector2i] = PuzzleSolverScript.find_full_solution_path(b2, 3, Vector2i(1, 2), {}, {})
	_assert_eq(p2.size(), 1, "Case 2: 1-move 3x3 finds optimal length 1")
	_assert_eq(p2[0], Vector2i(2, 2), "Case 2: moves tile 8 from (2,2)")
	_assert(_simulate_path(b2, 3, {}, {}, p2), "Case 2: simulated path solves board")

	# --- Case 3: Multi-move scrambled 3x3 ---
	var b3 := PackedInt32Array([1, 2, 3, 0, 4, 6, 7, 5, 8])
	var p3: Array[Vector2i] = PuzzleSolverScript.find_full_solution_path(b3, 3, _find_empty(b3, 3), {}, {})
	_assert_eq(p3.size(), 3, "Case 3: 3-move 3x3 finds exact optimal path length 3")
	_assert(_simulate_path(b3, 3, {}, {}, p3), "Case 3: simulated 3-move path solves board")

	# --- Case 4: Unsolvable parity-swapped 3x3 returns empty cleanly ---
	var b4 := PackedInt32Array([1, 2, 3, 4, 5, 6, 8, 7, 0])
	var p4: Array[Vector2i] = PuzzleSolverScript.find_full_solution_path(b4, 3, Vector2i(2, 2), {}, {})
	_assert(p4.is_empty(), "Case 4: unsolvable parity 3x3 returns empty path without hang")

	# --- Case 5: Obstacle (-1) is never moved ---
	var b5 := PackedInt32Array([1, 2, 3, 4, -1, 6, 7, 0, 8])
	var p5: Array[Vector2i] = PuzzleSolverScript.find_full_solution_path(b5, 3, Vector2i(1, 2), {}, {})
	_assert_eq(p5.size(), 1, "Case 5: obstacle 3x3 solved in 1 move")
	_assert(_simulate_path(b5, 3, {}, {}, p5), "Case 5: path never moves obstacle")

	# --- Case 6: Dynamic lock constraint respected ---
	# Tile 8 is locked until tile 5 is in slot 4 (index 4). Start: 5 is at (2,1), 8 at (1,2), empty at (1,1)
	var b6 := PackedInt32Array([1, 2, 3, 4, 0, 5, 7, 8, 6])
	# Actually put 6 at (2,2) too: make tile 6 locked until 5 is placed
	# Let's construct a clean 2-step locked puzzle: empty=(1,1), tile 5=(2,1), tile 8=(2,2) wait:
	# [1,2,3, 4,0,5, 7,8,6] -> moving 5 left solves 5, then 6 up... wait 6 is at (2,2) and slot 8 is empty.
	# Even cleaner: [1,2,3, 4,0,5, 7,6,8] is parity? No, swap 5,empty,6 -> 5->(1,1), 6->(2,1), empty->(2,2):
	# [1,2,3, 4,5,0, 7,8,6] -> move 6 up: [1,2,3, 4,5,6, 7,8,0]
	var b6_clean := PackedInt32Array([1, 2, 3, 4, 0, 5, 7, 8, 6])
	var locks := {6: 5}
	var p6: Array[Vector2i] = PuzzleSolverScript.find_full_solution_path(b6_clean, 3, _find_empty(b6_clean, 3), locks, {})
	_assert(not p6.is_empty(), "Case 6: locked 3x3 finds valid path")
	_assert(_simulate_path(b6_clean, 3, locks, {}, p6), "Case 6: locked path respects unlock order and solves")

	# --- Case 7: Heavy axis ("H" and "V") respected ---
	# Tile 8 constrained to H only; solved in 1 horizontal move (2,2)->(1,2)
	var b7 := PackedInt32Array([1, 2, 3, 4, 5, 6, 7, 0, 8])
	var p7: Array[Vector2i] = PuzzleSolverScript.find_full_solution_path(b7, 3, Vector2i(1, 2), {}, {8: "H"})
	_assert_eq(p7.size(), 1, "Case 7a: H-constrained tile solves horizontally")
	_assert(_simulate_path(b7, 3, {}, {8: "H"}, p7), "Case 7a: simulated H move valid")

	# Same board but tile 8 constrained to V only -> cannot move left into (1,2)!
	var p7b: Array[Vector2i] = PuzzleSolverScript.find_full_solution_path(b7, 3, Vector2i(1, 2), {}, {8: "V"})
	_assert(p7b.is_empty(), "Case 7b: V-constrained tile blocking horizontal goal returns empty")

	# --- Case 8: Tier-2 history cancellation on 4x4 ---
	var b8_solved := PackedInt32Array([1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 0])
	# Simulate sliding 15 right (empty moves (3,3)->(2,3)), then sliding 14 right (empty (2,3)->(1,3))
	var b8 := b8_solved.duplicate()
	b8[15] = 15; b8[14] = 14; b8[13] = 0
	var init_sol := [[2, 3], [3, 3]]
	# Player makes a detour move: slide tile 13 right into (1,3) -> empty becomes (0,3)
	var b8_detour := b8.duplicate()
	b8_detour[13] = 13; b8_detour[12] = 0
	var player_hist := [Vector2i(1, 3)]
	var p8: Array[Vector2i] = PuzzleSolverScript.find_full_solution_path(b8_detour, 4, Vector2i(0, 3), {}, {}, player_hist, init_sol)
	_assert_eq(p8.size(), 3, "Case 8: 4x4 Tier-2 backtracks detour and completes in 3 moves")
	_assert(_simulate_path(b8_detour, 4, {}, {}, p8), "Case 8: 4x4 simulated path solves board")

	# --- Case 9: Real 5x5 level from levels_easy.json solves via Tier-2 ---
	var gs: Node = GameStateScript.new()
	gs._init_default_progress()
	var lvl_5x5: Dictionary = {}
	for pid in GameStateScript.PLANET_ORDER:
		for raw_lvl in gs.get_planet_levels(pid):
			var ld: Dictionary = raw_lvl
			if int(ld.get("size", 3)) == 5 and (ld.get("solution_path", []) as Array).size() > 0:
				lvl_5x5 = ld
				break
		if not lvl_5x5.is_empty():
			break
	gs.free()
	_assert(not lvl_5x5.is_empty(), "Case 9: found real 5x5 level in levels_easy.json")
	if not lvl_5x5.is_empty():
		var raw_board: Array = lvl_5x5["board"]
		var b5x5 := PackedInt32Array()
		for v in raw_board:
			b5x5.append(int(v))
		var mods: Dictionary = lvl_5x5.get("modifiers", {})
		var locked_map: Dictionary = {}
		if mods.has("locked_tiles") and mods["locked_tiles"] is Dictionary:
			for lk in mods["locked_tiles"].keys():
				locked_map[int(lk)] = int(mods["locked_tiles"][lk])
		var heavy_map: Dictionary = {}
		if mods.has("heavy_axes") and mods["heavy_axes"] is Dictionary:
			for hk in mods["heavy_axes"].keys():
				heavy_map[int(hk)] = str(mods["heavy_axes"][hk])
		var p9: Array[Vector2i] = PuzzleSolverScript.find_full_solution_path(
			b5x5, 5, _find_empty(b5x5, 5), locked_map, heavy_map, [], lvl_5x5["solution_path"]
		)
		_assert(not p9.is_empty(), "Case 9: real 5x5 level produces non-empty solution")
		_assert(_simulate_path(b5x5, 5, locked_map, heavy_map, p9), "Case 9: real 5x5 solution simulates cleanly to solved")

	print("==== PuzzleSolver Tests: %d passed, %d failed ====" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
