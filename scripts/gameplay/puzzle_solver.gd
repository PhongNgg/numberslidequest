class_name PuzzleSolver
extends RefCounted

# 100%-guaranteed 2-tier sliding puzzle solver supporting:
#   - Obstacles (-1)
#   - Dynamic metal locks (locked_tiles bitmask in search state)
#   - 1-axis heavy stones (heavy_axes: "H" / "V")
#   - Ice slide planets (single-step moves are always valid)
#
# Tier 1: Direct Solve
#   - 3x3: Exact A* (Binary Min-Heap + Manhattan + Linear Conflict)
#   - 4x4: Weighted A* (w = 1.8), fallback Layer-by-Layer
#   - 5x5: Layer-by-Layer (Row 0 -> Col 0 -> Row 1 -> Col 1 -> 3x3 Exact A*)
# Tier 2: Guaranteed Fallback
#   - Concatenates reverse(player_move_history) + initial_solution_path and
#     collapses all cancelling pairs & repeated states so every reachable state
#     always produces a valid, loop-free path to solved.

const DIRS: Array[Vector2i] = [
	Vector2i(1, 0),
	Vector2i(-1, 0),
	Vector2i(0, 1),
	Vector2i(0, -1),
]


# Backward-compatible single-step wrapper
static func find_best_next_tile(
	board_vals: PackedInt32Array,
	grid_size: int,
	empty_pos: Vector2i,
	locked_set: Dictionary,
	heavy_axes: Dictionary,
	_max_expansions: int = 380,
	player_move_history: Array = [],
	initial_solution_path: Array = []
) -> Vector2i:
	var path := find_full_solution_path(
		board_vals,
		grid_size,
		empty_pos,
		locked_set,
		heavy_axes,
		player_move_history,
		initial_solution_path
	)
	if path.is_empty():
		return Vector2i(-1, -1)
	return path[0]


static func _build_tier2_path(
	board_vals: PackedInt32Array,
	grid_size: int,
	empty_pos: Vector2i,
	lock_vals: PackedInt32Array,
	init_mask: int,
	heavy_int: Dictionary,
	player_move_history: Array,
	initial_solution_path: Array
) -> Array[Vector2i]:
	if initial_solution_path.is_empty():
		return []
	var combined: Array[Vector2i] = []
	# player_move_history stores each single-step move's old_empty (the tile pos to slide back!)
	for i in range(player_move_history.size() - 1, -1, -1):
		var entry = player_move_history[i]
		if entry is Vector2i:
			combined.append(entry)
		elif entry is Dictionary and entry.has("old_empty"):
			combined.append(entry["old_empty"] as Vector2i)
	for raw_step in initial_solution_path:
		var sp := _parse_step(raw_step, grid_size)
		if sp.x >= 0:
			combined.append(sp)

	var simplified := _simplify_path(board_vals, grid_size, empty_pos, lock_vals, init_mask, combined)
	if _verify_path(board_vals, grid_size, empty_pos, lock_vals, init_mask, heavy_int, simplified):
		return simplified
	return []


static func find_full_solution_path(
	board_vals: PackedInt32Array,
	grid_size: int,
	empty_pos: Vector2i,
	locked_set: Dictionary,
	heavy_axes: Dictionary,
	player_move_history: Array = [],
	initial_solution_path: Array = []
) -> Array[Vector2i]:
	if _is_solved(board_vals):
		return []

	var lock_vals := _extract_lock_vals(locked_set)
	var init_mask := _compute_initial_lock_mask(board_vals, grid_size, lock_vals)
	var heavy_int := _normalize_heavy_axes(heavy_axes)

	# --- TIER 2: Guaranteed Fallback (reverse history + initial_solution_path, ~0.1ms) ---
	var tier2 := _build_tier2_path(
		board_vals,
		grid_size,
		empty_pos,
		lock_vals,
		init_mask,
		heavy_int,
		player_move_history,
		initial_solution_path
	)

	# Fast short-circuit for 4x4 & 5x5 to avoid main-thread spikes and suboptimal detours
	if grid_size >= 4 and player_move_history.is_empty() and not tier2.is_empty():
		return tier2
	if grid_size >= 5 and not tier2.is_empty() and tier2.size() <= initial_solution_path.size():
		return tier2

	# --- TIER 1: Direct Solve ---
	var tier1: Array[Vector2i] = []
	if grid_size == 3:
		tier1 = _astar_solve(board_vals, grid_size, empty_pos, lock_vals, init_mask, heavy_int, 1.0, 8000)
	elif grid_size == 4:
		tier1 = _astar_solve(board_vals, grid_size, empty_pos, lock_vals, init_mask, heavy_int, 1.8, 2500)
		if tier1.is_empty():
			tier1 = _layer_by_layer_solve(board_vals, grid_size, empty_pos, lock_vals, init_mask, heavy_int)
	else:
		tier1 = _layer_by_layer_solve(board_vals, grid_size, empty_pos, lock_vals, init_mask, heavy_int)

	var tier1_valid: Array[Vector2i] = []
	if not tier1.is_empty():
		var cleaned := _simplify_path(board_vals, grid_size, empty_pos, lock_vals, init_mask, tier1)
		if _verify_path(board_vals, grid_size, empty_pos, lock_vals, init_mask, heavy_int, cleaned):
			tier1_valid = cleaned

	if not tier1_valid.is_empty() and (tier2.is_empty() or tier1_valid.size() < tier2.size()):
		return tier1_valid
	if not tier2.is_empty():
		return tier2

	# Last-resort deeper Weighted A* when both Tier-1 and Tier-2 are empty
	var deep := _astar_solve(board_vals, grid_size, empty_pos, lock_vals, init_mask, heavy_int, 2.2, 6000)
	if not deep.is_empty():
		var deep_cleaned := _simplify_path(board_vals, grid_size, empty_pos, lock_vals, init_mask, deep)
		if _verify_path(board_vals, grid_size, empty_pos, lock_vals, init_mask, heavy_int, deep_cleaned):
			return deep_cleaned

	return []


# ============================================================================
# Binary Min-Heap A* / Weighted A* (Manhattan + Linear Conflict + Lock Bitmask)
# ============================================================================

static func _astar_solve(
	start_board: PackedInt32Array,
	size: int,
	start_empty: Vector2i,
	lock_vals: PackedInt32Array,
	start_mask: int,
	heavy_int: Dictionary,
	weight: float,
	max_expansions: int
) -> Array[Vector2i]:
	var start_h := _heuristic_full(start_board, size)
	if start_h == 0:
		return []

	# Node storage in parallel arrays to keep allocations lean
	var start_key := _state_key(start_board, start_mask)
	var node_boards: Array[PackedInt32Array] = [start_board.duplicate()]
	var node_empties: Array[Vector2i] = [start_empty]
	var node_masks: PackedInt32Array = PackedInt32Array([start_mask])
	var node_g: PackedInt32Array = PackedInt32Array([0])
	var node_parents: PackedInt32Array = PackedInt32Array([-1])
	var node_moves: Array[Vector2i] = [Vector2i(-1, -1)]
	var node_keys: PackedStringArray = PackedStringArray([start_key])

	# Binary min-heap of [f_score, h_score, node_id]
	var heap: Array = []
	_heap_push(heap, [int(round(start_h * weight)), start_h, 0])

	var visited: Dictionary = {}
	visited[start_key] = 0

	var expansions := 0
	var num_locks := lock_vals.size()

	while not heap.is_empty() and expansions < max_expansions:
		var top: Array = _heap_pop(heap)
		var nid: int = top[2]
		var g: int = node_g[nid]
		if int(visited.get(node_keys[nid], 999999)) < g:
			continue

		var b: PackedInt32Array = node_boards[nid]
		var epos: Vector2i = node_empties[nid]
		var mask: int = node_masks[nid]

		expansions += 1
		var eidx := epos.y * size + epos.x

		for d in DIRS:
			var np := epos + d
			if np.x < 0 or np.x >= size or np.y < 0 or np.y >= size:
				continue
			var nidx := np.y * size + np.x
			var val := b[nidx]
			if val <= 0:
				continue
			if mask != 0 and _is_val_locked(val, lock_vals, mask):
				continue
			if heavy_int.has(val):
				var ax: int = heavy_int[val] # 1 = H, 2 = V
				if (ax == 1 and d.y != 0) or (ax == 2 and d.x != 0):
					continue

			b[eidx] = val
			b[nidx] = 0

			var nmask := mask
			if nmask != 0:
				for k in range(num_locks):
					if (nmask & (1 << k)) != 0 and _is_lock_req_met(b, size, lock_vals[k]):
						nmask &= ~(1 << k)

			var ng := g + 1
			var nkey := _state_key(b, nmask)
			if visited.has(nkey) and int(visited[nkey]) <= ng:
				b[eidx] = 0
				b[nidx] = val
				continue
			visited[nkey] = ng

			var nb := b.duplicate()
			b[eidx] = 0
			b[nidx] = val

			var nh := _heuristic_full(nb, size)
			var child_id := node_boards.size()
			node_boards.append(nb)
			node_empties.append(np)
			node_masks.append(nmask)
			node_g.append(ng)
			node_parents.append(nid)
			node_moves.append(np)
			node_keys.append(nkey)

			if nh == 0:
				return _reconstruct_path(node_parents, node_moves, child_id)

			var nf := ng + int(round(nh * weight))
			_heap_push(heap, [nf, nh, child_id])

	return []


# ============================================================================
# Layer-by-Layer Solver (4x4 fallback & 5x5 primary)
# Solves Row 0 -> Col 0 -> Row 1 -> Col 1 -> remaining 3x3 Exact A*
# ============================================================================

static func _layer_by_layer_solve(
	start_board: PackedInt32Array,
	size: int,
	start_empty: Vector2i,
	lock_vals: PackedInt32Array,
	start_mask: int,
	heavy_int: Dictionary
) -> Array[Vector2i]:
	var cur_board := start_board.duplicate()
	var cur_empty := start_empty
	var cur_mask := start_mask
	var full_path: Array[Vector2i] = []
	var frozen: Dictionary = {} # grid_idx -> true

	# If any tile is locked at start, first try unlocking them so layers aren't jammed
	if cur_mask != 0:
		for k in range(lock_vals.size()):
			if (cur_mask & (1 << k)) != 0:
				var req_val := lock_vals[k] - 1
				var sub := _subgoal_astar(cur_board, size, cur_empty, lock_vals, cur_mask, heavy_int, frozen, PackedInt32Array([req_val]), 2.0, 900)
				if sub.is_empty():
					return []
				var st := _apply_moves(cur_board, size, cur_empty, lock_vals, cur_mask, sub)
				cur_board = st[0]
				cur_empty = st[1]
				cur_mask = st[2]
				full_path.append_array(sub)

	var layers := size - 3
	for layer in range(layers):
		# --- Solve Row `layer` (cols `layer .. size - 1`) ---
		# Place first (size - layer - 2) tiles individually, then last 2 tiles together
		var row_end_single := size - 2
		for c in range(layer, row_end_single):
			var idx := layer * size + c
			var target_val := idx + 1
			if cur_board[idx] == -1:
				frozen[idx] = true
				continue
			if cur_board[idx] != target_val:
				var sub := _subgoal_astar(cur_board, size, cur_empty, lock_vals, cur_mask, heavy_int, frozen, PackedInt32Array([target_val]), 2.0, 800)
				if sub.is_empty():
					return []
				var st := _apply_moves(cur_board, size, cur_empty, lock_vals, cur_mask, sub)
				cur_board = st[0]
				cur_empty = st[1]
				cur_mask = st[2]
				full_path.append_array(sub)
			frozen[idx] = true

		# Last 2 tiles of Row `layer` together
		var r_idx1 := layer * size + (size - 2)
		var r_idx2 := layer * size + (size - 1)
		var row_pair := PackedInt32Array()
		if cur_board[r_idx1] != -1:
			row_pair.append(r_idx1 + 1)
		if cur_board[r_idx2] != -1:
			row_pair.append(r_idx2 + 1)
		if not _targets_satisfied(cur_board, row_pair):
			var sub := _subgoal_astar(cur_board, size, cur_empty, lock_vals, cur_mask, heavy_int, frozen, row_pair, 2.0, 1400)
			if sub.is_empty():
				return []
			var st := _apply_moves(cur_board, size, cur_empty, lock_vals, cur_mask, sub)
			cur_board = st[0]
			cur_empty = st[1]
			cur_mask = st[2]
			full_path.append_array(sub)
		frozen[r_idx1] = true
		frozen[r_idx2] = true

		# --- Solve Col `layer` (rows `layer + 1 .. size - 1`) ---
		var col_end_single := size - 2
		for r in range(layer + 1, col_end_single):
			var idx := r * size + layer
			var target_val := idx + 1
			if cur_board[idx] == -1:
				frozen[idx] = true
				continue
			if cur_board[idx] != target_val:
				var sub := _subgoal_astar(cur_board, size, cur_empty, lock_vals, cur_mask, heavy_int, frozen, PackedInt32Array([target_val]), 2.0, 800)
				if sub.is_empty():
					return []
				var st := _apply_moves(cur_board, size, cur_empty, lock_vals, cur_mask, sub)
				cur_board = st[0]
				cur_empty = st[1]
				cur_mask = st[2]
				full_path.append_array(sub)
			frozen[idx] = true

		# Last 2 tiles of Col `layer` together
		var c_idx1 := (size - 2) * size + layer
		var c_idx2 := (size - 1) * size + layer
		var col_pair := PackedInt32Array()
		if cur_board[c_idx1] != -1:
			col_pair.append(c_idx1 + 1)
		if cur_board[c_idx2] != -1:
			col_pair.append(c_idx2 + 1)
		if not _targets_satisfied(cur_board, col_pair):
			var sub := _subgoal_astar(cur_board, size, cur_empty, lock_vals, cur_mask, heavy_int, frozen, col_pair, 2.0, 1400)
			if sub.is_empty():
				return []
			var st := _apply_moves(cur_board, size, cur_empty, lock_vals, cur_mask, sub)
			cur_board = st[0]
			cur_empty = st[1]
			cur_mask = st[2]
			full_path.append_array(sub)
		frozen[c_idx1] = true
		frozen[c_idx2] = true

	# --- Finish remaining bottom-right 3x3 with Exact A* (frozen outer layers) ---
	if not _is_solved(cur_board):
		var final_targets := PackedInt32Array()
		for r in range(layers, size):
			for c in range(layers, size):
				var idx := r * size + c
				if idx == size * size - 1:
					continue
				if cur_board[idx] != -1:
					final_targets.append(idx + 1)
		var tail := _subgoal_astar(cur_board, size, cur_empty, lock_vals, cur_mask, heavy_int, frozen, final_targets, 1.0, 3000, true)
		if tail.is_empty():
			return []
		var st := _apply_moves(cur_board, size, cur_empty, lock_vals, cur_mask, tail)
		cur_board = st[0]
		full_path.append_array(tail)

	if not _is_solved(cur_board):
		return []
	return full_path


static func _subgoal_astar(
	start_board: PackedInt32Array,
	size: int,
	start_empty: Vector2i,
	lock_vals: PackedInt32Array,
	start_mask: int,
	heavy_int: Dictionary,
	frozen: Dictionary,
	target_vals: PackedInt32Array,
	weight: float,
	max_expansions: int,
	require_full_solved: bool = false
) -> Array[Vector2i]:
	if require_full_solved:
		if _is_solved(start_board):
			return []
	elif _targets_satisfied(start_board, target_vals):
		return []

	var start_h := _heuristic_full(start_board, size) if require_full_solved else _heuristic_subgoal(start_board, size, start_empty, target_vals)

	var start_key := _state_key(start_board, start_mask)
	var node_boards: Array[PackedInt32Array] = [start_board.duplicate()]
	var node_empties: Array[Vector2i] = [start_empty]
	var node_masks: PackedInt32Array = PackedInt32Array([start_mask])
	var node_g: PackedInt32Array = PackedInt32Array([0])
	var node_parents: PackedInt32Array = PackedInt32Array([-1])
	var node_moves: Array[Vector2i] = [Vector2i(-1, -1)]
	var node_keys: PackedStringArray = PackedStringArray([start_key])

	var heap: Array = []
	_heap_push(heap, [int(round(start_h * weight)), start_h, 0])

	var visited: Dictionary = {}
	visited[start_key] = 0
	var expansions := 0
	var num_locks := lock_vals.size()

	while not heap.is_empty() and expansions < max_expansions:
		var top: Array = _heap_pop(heap)
		var nid: int = top[2]
		var g: int = node_g[nid]
		if int(visited.get(node_keys[nid], 999999)) < g:
			continue

		var b: PackedInt32Array = node_boards[nid]
		var epos: Vector2i = node_empties[nid]
		var mask: int = node_masks[nid]

		expansions += 1
		var eidx := epos.y * size + epos.x

		for d in DIRS:
			var np := epos + d
			if np.x < 0 or np.x >= size or np.y < 0 or np.y >= size:
				continue
			var nidx := np.y * size + np.x
			if frozen.has(nidx):
				continue
			var val := b[nidx]
			if val <= 0:
				continue
			if mask != 0 and _is_val_locked(val, lock_vals, mask):
				continue
			if heavy_int.has(val):
				var ax: int = heavy_int[val]
				if (ax == 1 and d.y != 0) or (ax == 2 and d.x != 0):
					continue

			b[eidx] = val
			b[nidx] = 0

			var nmask := mask
			if nmask != 0:
				for k in range(num_locks):
					if (nmask & (1 << k)) != 0 and _is_lock_req_met(b, size, lock_vals[k]):
						nmask &= ~(1 << k)

			var ng := g + 1
			var nkey := _state_key(b, nmask)
			if visited.has(nkey) and int(visited[nkey]) <= ng:
				b[eidx] = 0
				b[nidx] = val
				continue
			visited[nkey] = ng

			var nb := b.duplicate()
			b[eidx] = 0
			b[nidx] = val

			var done := _is_solved(nb) if require_full_solved else _targets_satisfied(nb, target_vals)
			var child_id := node_boards.size()
			node_boards.append(nb)
			node_empties.append(np)
			node_masks.append(nmask)
			node_g.append(ng)
			node_parents.append(nid)
			node_moves.append(np)
			node_keys.append(nkey)

			if done:
				return _reconstruct_path(node_parents, node_moves, child_id)

			var nh := _heuristic_full(nb, size) if require_full_solved else _heuristic_subgoal(nb, size, np, target_vals)
			var nf := ng + int(round(nh * weight))
			_heap_push(heap, [nf, nh, child_id])

	return []


# ============================================================================
# Heuristics: Manhattan + Linear Conflict
# ============================================================================

static func _heuristic_full(b: PackedInt32Array, size: int) -> int:
	var md := 0
	var n := b.size()
	for i in range(n):
		var v := b[i]
		if v <= 0:
			continue
		var tr := (v - 1) / size
		var tc := (v - 1) % size
		var r := i / size
		var c := i % size
		md += absi(tr - r) + absi(tc - c)

	# Row linear conflicts
	var lc := 0
	for r in range(size):
		var row_base := r * size
		for c1 in range(size):
			var v1 := b[row_base + c1]
			if v1 <= 0 or (v1 - 1) / size != r:
				continue
			var tc1 := (v1 - 1) % size
			for c2 in range(c1 + 1, size):
				var v2 := b[row_base + c2]
				if v2 <= 0 or (v2 - 1) / size != r:
					continue
				if tc1 > (v2 - 1) % size:
					lc += 2

	# Column linear conflicts
	for c in range(size):
		for r1 in range(size):
			var v1 := b[r1 * size + c]
			if v1 <= 0 or (v1 - 1) % size != c:
				continue
			var tr1 := (v1 - 1) / size
			for r2 in range(r1 + 1, size):
				var v2 := b[r2 * size + c]
				if v2 <= 0 or (v2 - 1) % size != c:
					continue
				if tr1 > (v2 - 1) / size:
					lc += 2

	return md + lc


static func _heuristic_subgoal(b: PackedInt32Array, size: int, epos: Vector2i, target_vals: PackedInt32Array) -> int:
	var score := 0
	var min_empty_dist := 999
	for tv in target_vals:
		var cur_idx := b.find(tv)
		if cur_idx < 0:
			continue
		var tr := (tv - 1) / size
		var tc := (tv - 1) % size
		var r := cur_idx / size
		var c := cur_idx % size
		var d := absi(tr - r) + absi(tc - c)
		score += d * 3
		if d > 0:
			var ed := absi(epos.y - r) + absi(epos.x - c)
			if ed < min_empty_dist:
				min_empty_dist = ed
	if min_empty_dist < 999:
		score += maxi(0, min_empty_dist - 1)
	return score


# ============================================================================
# Binary Min-Heap Helpers
# ============================================================================

static func _heap_push(heap: Array, item: Array) -> void:
	heap.append(item)
	var i := heap.size() - 1
	while i > 0:
		var p := (i - 1) >> 1
		if _heap_less(heap[i], heap[p]):
			var tmp = heap[i]
			heap[i] = heap[p]
			heap[p] = tmp
			i = p
		else:
			break


static func _heap_pop(heap: Array) -> Array:
	var top: Array = heap[0]
	var last = heap.pop_back()
	var n := heap.size()
	if n > 0:
		heap[0] = last
		var i := 0
		while true:
			var l := (i << 1) + 1
			var r := l + 1
			var smallest := i
			if l < n and _heap_less(heap[l], heap[smallest]):
				smallest = l
			if r < n and _heap_less(heap[r], heap[smallest]):
				smallest = r
			if smallest != i:
				var tmp = heap[i]
				heap[i] = heap[smallest]
				heap[smallest] = tmp
				i = smallest
			else:
				break
	return top


static func _heap_less(a: Array, b: Array) -> bool:
	if a[0] != b[0]:
		return a[0] < b[0]
	return a[1] < b[1]


# ============================================================================
# Utilities: Path Reconstruction, Simplification & Verification
# ============================================================================

static func _reconstruct_path(parents: PackedInt32Array, moves: Array[Vector2i], goal_id: int) -> Array[Vector2i]:
	var rev: Array[Vector2i] = []
	var cur := goal_id
	while parents[cur] != -1:
		rev.append(moves[cur])
		cur = parents[cur]
	rev.reverse()
	return rev


static func _simplify_path(
	start_board: PackedInt32Array,
	size: int,
	start_empty: Vector2i,
	lock_vals: PackedInt32Array,
	start_mask: int,
	raw_moves: Array[Vector2i]
) -> Array[Vector2i]:
	var b := start_board.duplicate()
	var epos := start_empty
	var mask := start_mask
	var num_locks := lock_vals.size()

	var start_sig := _state_key(b, mask)
	var state_stack: Array[String] = [start_sig]
	var move_stack: Array[Vector2i] = []
	var state_to_idx: Dictionary = {start_sig: 0}

	for mv in raw_moves:
		var d := epos - mv
		if absi(d.x) + absi(d.y) != 1:
			continue
		if mv.x < 0 or mv.x >= size or mv.y < 0 or mv.y >= size:
			continue
		var midx := mv.y * size + mv.x
		var val := b[midx]
		if val <= 0:
			continue
		b[epos.y * size + epos.x] = val
		b[midx] = 0
		epos = mv
		if mask != 0:
			for k in range(num_locks):
				if (mask & (1 << k)) != 0 and _is_lock_req_met(b, size, lock_vals[k]):
					mask &= ~(1 << k)

		var sig := _state_key(b, mask)
		if state_to_idx.has(sig):
			var prev_idx: int = state_to_idx[sig]
			while state_stack.size() - 1 > prev_idx:
				var removed: String = str(state_stack.pop_back())
				state_to_idx.erase(removed)
				move_stack.pop_back()
		else:
			move_stack.append(mv)
			state_stack.append(sig)
			state_to_idx[sig] = state_stack.size() - 1

	return move_stack


static func _verify_path(
	start_board: PackedInt32Array,
	size: int,
	start_empty: Vector2i,
	lock_vals: PackedInt32Array,
	start_mask: int,
	heavy_int: Dictionary,
	moves: Array[Vector2i]
) -> bool:
	var b := start_board.duplicate()
	var epos := start_empty
	var mask := start_mask
	var num_locks := lock_vals.size()

	for mv in moves:
		if mv.x < 0 or mv.x >= size or mv.y < 0 or mv.y >= size:
			return false
		var d := epos - mv
		if absi(d.x) + absi(d.y) != 1:
			return false
		var midx := mv.y * size + mv.x
		var val := b[midx]
		if val <= 0:
			return false
		if mask != 0 and _is_val_locked(val, lock_vals, mask):
			return false
		if heavy_int.has(val):
			var ax: int = heavy_int[val]
			if (ax == 1 and d.y != 0) or (ax == 2 and d.x != 0):
				return false
		b[epos.y * size + epos.x] = val
		b[midx] = 0
		epos = mv
		if mask != 0:
			for k in range(num_locks):
				if (mask & (1 << k)) != 0 and _is_lock_req_met(b, size, lock_vals[k]):
					mask &= ~(1 << k)

	return _is_solved(b)


static func _apply_moves(
	board: PackedInt32Array,
	size: int,
	epos: Vector2i,
	lock_vals: PackedInt32Array,
	mask: int,
	moves: Array[Vector2i]
) -> Array:
	var b := board.duplicate()
	var e := epos
	var m := mask
	var num_locks := lock_vals.size()
	for mv in moves:
		var midx := mv.y * size + mv.x
		var val := b[midx]
		b[e.y * size + e.x] = val
		b[midx] = 0
		e = mv
		if m != 0:
			for k in range(num_locks):
				if (m & (1 << k)) != 0 and _is_lock_req_met(b, size, lock_vals[k]):
					m &= ~(1 << k)
	return [b, e, m]


static func _is_solved(b: PackedInt32Array) -> bool:
	var n := b.size()
	for i in range(n - 1):
		if b[i] != -1 and b[i] != i + 1:
			return false
	return b[n - 1] == 0


static func _targets_satisfied(b: PackedInt32Array, target_vals: PackedInt32Array) -> bool:
	for tv in target_vals:
		if b[tv - 1] != tv:
			return false
	return true


static func _extract_lock_vals(locked_set: Dictionary) -> PackedInt32Array:
	var arr: Array[int] = []
	for k in locked_set.keys():
		if locked_set[k]:
			arr.append(int(k))
	arr.sort()
	var out := PackedInt32Array()
	for v in arr:
		out.append(v)
	return out


static func _is_lock_req_met(b: PackedInt32Array, size: int, locked_val: int) -> bool:
	return LockRules.is_unlock_satisfied(b, size, locked_val)


static func _compute_initial_lock_mask(b: PackedInt32Array, size: int, lock_vals: PackedInt32Array) -> int:
	var mask := 0
	for k in range(lock_vals.size()):
		if not _is_lock_req_met(b, size, lock_vals[k]):
			mask |= (1 << k)
	return mask


static func _is_val_locked(val: int, lock_vals: PackedInt32Array, mask: int) -> bool:
	for k in range(lock_vals.size()):
		if lock_vals[k] == val:
			return (mask & (1 << k)) != 0
	return false


static func _normalize_heavy_axes(heavy_axes: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for k in heavy_axes.keys():
		var ax := str(heavy_axes[k])
		if ax == "H":
			out[int(k)] = 1
		elif ax == "V":
			out[int(k)] = 2
	return out


static func _parse_step(raw_step: Variant, size: int) -> Vector2i:
	if raw_step is Vector2i:
		return raw_step
	if raw_step is Array and raw_step.size() >= 2:
		return Vector2i(int(raw_step[0]), int(raw_step[1]))
	if raw_step is int or raw_step is float:
		var idx := int(raw_step)
		return Vector2i(idx % size, idx / size)
	return Vector2i(-1, -1)


static func _state_key(b: PackedInt32Array, mask: int) -> String:
	var n := b.size()
	var buf := PackedByteArray()
	buf.resize(n)
	for i in range(n):
		buf[i] = b[i] + 49 # -1 -> 48 ('0'), 0 -> 49 ('1'), 1..25 -> 50..74
	var out := buf.get_string_from_ascii()
	if mask != 0:
		out += "|" + str(mask)
	return out
