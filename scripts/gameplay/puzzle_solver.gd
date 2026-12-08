class_name PuzzleSolver
extends RefCounted

# Bounded Best-First / A* lookahead solver (respects obstacles, locks, and 1-axis heavy stones).
# Runs fast (< 8ms on Android) and returns the best next tile grid position to slide.
static func find_best_next_tile(
	board_vals: PackedInt32Array,
	grid_size: int,
	empty_pos: Vector2i,
	locked_set: Dictionary,
	heavy_axes: Dictionary,
	max_expansions: int = 380
) -> Vector2i:
	var start_h := _heuristic(board_vals, grid_size)
	if start_h == 0:
		return Vector2i(-1, -1)

	# Node: [f_score, g_score, h_score, board_vals, empty_pos, first_move_pos]
	var open: Array = []
	var visited: Dictionary = {}
	var start_key := _board_key(board_vals)
	visited[start_key] = 0
	open.append([start_h, 0, start_h, board_vals, empty_pos, Vector2i(-1, -1)])

	var best_fallback_h := 999999
	var best_fallback_move := Vector2i(-1, -1)
	var expansions := 0

	while open.size() > 0 and expansions < max_expansions:
		# Pop lowest f_score
		var best_i := 0
		var best_f: int = open[0][0]
		for i in range(1, open.size()):
			if open[i][0] < best_f:
				best_f = open[i][0]
				best_i = i
		var cur: Array = open[best_i]
		open.remove_at(best_i)
		expansions += 1

		var g: int = cur[1]
		var h: int = cur[2]
		var b: PackedInt32Array = cur[3]
		var epos: Vector2i = cur[4]
		var first_mv: Vector2i = cur[5]

		if h == 0 and first_mv != Vector2i(-1, -1):
			return first_mv
		if first_mv != Vector2i(-1, -1) and h < best_fallback_h:
			best_fallback_h = h
			best_fallback_move = first_mv

		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var np: Vector2i = epos + d
			if np.x < 0 or np.x >= grid_size or np.y < 0 or np.y >= grid_size:
				continue
			var nidx := np.y * grid_size + np.x
			var val := b[nidx]
			if val <= 0:
				continue
			if locked_set.has(val):
				continue
			if heavy_axes.has(val):
				var ax: String = str(heavy_axes[val])
				if (ax == "H" and d.y != 0) or (ax == "V" and d.x != 0):
					continue

			var nb := b.duplicate()
			var eidx := epos.y * grid_size + epos.x
			nb[eidx] = val
			nb[nidx] = 0

			var key := _board_key(nb)
			var ng := g + 1
			if visited.has(key) and int(visited[key]) <= ng:
				continue
			visited[key] = ng

			var nh := _heuristic(nb, grid_size)
			var fmv := np if first_mv == Vector2i(-1, -1) else first_mv
			# Weighted A* (w = 1.6) converges very quickly on 4x4 and 5x5
			open.append([ng + int(nh * 1.6), ng, nh, nb, np, fmv])

	return best_fallback_move


static func _heuristic(b: PackedInt32Array, size: int) -> int:
	# Manhattan distance + priority weight for upper-left rows (Layer-by-layer bias)
	var score := 0
	for i in range(b.size()):
		var v := b[i]
		if v <= 0:
			continue
		var tr := (v - 1) / size
		var tc := (v - 1) % size
		var r := i / size
		var c := i % size
		var d := absi(tr - r) + absi(tc - c)
		# Weight top rows slightly more so solver locks row 1 -> row 2 -> etc.
		var row_weight := 2 if tr < size - 2 else 1
		score += d * row_weight
	return score


static func _board_key(b: PackedInt32Array) -> String:
	var out := ""
	for i in range(b.size()):
		out += char(b[i] + 48)
	return out
