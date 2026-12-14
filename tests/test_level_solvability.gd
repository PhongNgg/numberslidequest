extends SceneTree

## Comprehensive level solvability & PuzzleSolver regression test for all 440 levels
## (data/levels_easy.json + data/levels_hard.json).
##
## Run:
##   godot --headless --path . -s tests/test_level_solvability.gd

const LEVEL_FILES: Array[String] = [
	"res://data/levels_easy.json",
	"res://data/levels_hard.json",
]

var _passed_levels: int = 0
var _failed_levels: int = 0
var _failures: Array[String] = []


func _init() -> void:
	var t_start := Time.get_ticks_msec()
	for fp in LEVEL_FILES:
		_verify_level_file(fp)
	var elapsed_sec := float(Time.get_ticks_msec() - t_start) / 1000.0
	print("LevelSolvability tests: %d passed, %d failed (%.2fs)" % [_passed_levels, _failed_levels, elapsed_sec])
	if not _failures.is_empty():
		for f in _failures.slice(0, 30):
			printerr("[FAIL] " + f)
	quit(0 if _failed_levels == 0 else 1)


func _verify_level_file(fp: String) -> void:
	if not FileAccess.file_exists(fp):
		_failed_levels += 1
		_failures.append("%s: file not found" % fp)
		return

	var parsed = JSON.parse_string(FileAccess.get_file_as_string(fp))
	if not (parsed is Dictionary) or not parsed.has("planets"):
		_failed_levels += 1
		_failures.append("%s: invalid JSON schema" % fp)
		return

	var planets: Dictionary = parsed["planets"]
	var total := 0
	var file_fail := 0
	var solver_longer_than_init := 0
	var max_ms := 0.0
	var max_ms_tag := ""
	var rng := RandomNumberGenerator.new()
	rng.seed = 424242

	for pid in planets.keys():
		var levels: Array = planets[pid].get("levels", [])
		for lv in levels:
			total += 1
			var errs: Array[String] = []
			var tag := "%s:%s L%d(%dx%d)" % [fp.get_file(), str(pid), int(lv.get("level", -1)), int(lv.get("size", 0)), int(lv.get("size", 0))]
			var size := int(lv.get("size", 0))
			var n := size * size
			var raw_board: Array = lv.get("board", [])
			var mods: Dictionary = lv.get("modifiers", {})

			if size < 2 or raw_board.size() != n:
				errs.append("invalid size/board_len (%d vs %d)" % [raw_board.size(), n])
				_record_level_result(tag, errs)
				file_fail += 1
				continue

			var board := PackedInt32Array()
			board.resize(n)
			var empty_idx := -1
			var empty_count := 0
			var seen: Dictionary = {}
			var obstacles: Dictionary = {}
			for i in range(n):
				var v := int(raw_board[i])
				board[i] = v
				if v == 0:
					empty_count += 1
					empty_idx = i
				elif v == -1:
					obstacles[i] = true
					if i == n - 1:
						errs.append("obstacle at goal empty slot")
				else:
					if v < 1 or v > n - 1:
						errs.append("tile value out of range: %d" % v)
					if seen.has(v):
						errs.append("duplicate tile value: %d" % v)
					seen[v] = i

			if empty_count != 1:
				errs.append("expected 1 empty slot, got %d" % empty_count)
			for i in range(n - 1):
				if obstacles.has(i):
					if seen.has(i + 1):
						errs.append("tile %d exists despite obstacle at slot %d" % [i + 1, i])
				elif not seen.has(i + 1):
					errs.append("missing tile %d" % (i + 1))

			if PuzzleSolver._is_solved(board):
				errs.append("board starts already solved")

			# Verify modifiers.obstacles matches -1 cells on board
			if mods.has("obstacles"):
				var mod_obs: Array = mods["obstacles"]
				var board_obs: Array[int] = []
				for idx_k in obstacles.keys():
					board_obs.append(int(idx_k))
				board_obs.sort()
				var sorted_mod_obs: Array[int] = []
				for mo_v in mod_obs:
					sorted_mod_obs.append(int(mo_v))
				sorted_mod_obs.sort()
				if board_obs != sorted_mod_obs:
					errs.append("modifiers.obstacles mismatch with board -1 positions")

			# Verify parity on obstacle-free boards
			if obstacles.is_empty() and empty_idx >= 0:
				var inv := 0
				var vals: Array[int] = []
				for v in board:
					if v > 0:
						vals.append(v)
				for i in range(vals.size()):
					for j in range(i + 1, vals.size()):
						if vals[i] > vals[j]:
							inv += 1
				var empty_row_from_bottom := size - (empty_idx / size)
				var parity_ok := (inv % 2 == 0) if (size % 2 == 1) else ((inv + empty_row_from_bottom) % 2 == 1)
				if not parity_ok:
					errs.append("unsolvable parity (inv=%d, erfb=%d)" % [inv, empty_row_from_bottom])

			# Verify heavy_axes reachability
			var heavy_map: Dictionary = {}
			var raw_heavy: Dictionary = mods.get("heavy_axes", {})
			for k in raw_heavy.keys():
				var hv_val := int(k)
				var ax := str(raw_heavy[k])
				heavy_map[hv_val] = ax
				if ax != "H" and ax != "V":
					errs.append("invalid heavy_axis %s for tile %d" % [ax, hv_val])
				elif not seen.has(hv_val):
					errs.append("heavy tile %d missing from board" % hv_val)
				else:
					var pos_i: int = seen[hv_val]
					if ax == "H" and (pos_i / size) != ((hv_val - 1) / size):
						errs.append("heavy H tile %d not on target row" % hv_val)
					if ax == "V" and (pos_i % size) != ((hv_val - 1) % size):
						errs.append("heavy V tile %d not on target col" % hv_val)

			# Verify locked_tiles invariants
			var locked_set: Dictionary = {}
			for raw_lv in mods.get("locked_tiles", []):
				var lv_val := int(raw_lv)
				if not LockRules.is_valid_locked_tile(lv_val):
					errs.append("invalid locked tile %d" % lv_val)
				elif not seen.has(lv_val):
					errs.append("locked tile %d missing from board" % lv_val)
				elif not seen.has(lv_val - 1):
					errs.append("locked tile %d predecessor %d missing (blocked by obstacle?)" % [lv_val, lv_val - 1])
				elif LockRules.is_unlock_satisfied(board, size, lv_val):
					errs.append("locked tile %d starts already unlocked" % lv_val)
				else:
					locked_set[lv_val] = true

			var epos := Vector2i(empty_idx % size, empty_idx / size)
			var lock_vals := PuzzleSolver._extract_lock_vals(locked_set)
			var init_mask := PuzzleSolver._compute_initial_lock_mask(board, size, lock_vals)
			var heavy_int := PuzzleSolver._normalize_heavy_axes(heavy_map)
			var init_sol_raw: Array = lv.get("solution_path", [])
			var move_limit := int(mods.get("move_limit", -1))

			# Verify stored solution_path
			if init_sol_raw.is_empty():
				errs.append("missing solution_path")
			else:
				var parsed_sol: Array[Vector2i] = []
				for raw_step in init_sol_raw:
					parsed_sol.append(PuzzleSolver._parse_step(raw_step, size))
				if not PuzzleSolver._verify_path(board, size, epos, lock_vals, init_mask, heavy_int, parsed_sol):
					errs.append("stored solution_path fails _verify_path")
				else:
					if move_limit > 0 and parsed_sol.size() > move_limit:
						errs.append("solution_path (%d) exceeds move_limit (%d)" % [parsed_sol.size(), move_limit])
					var grouped := _count_grouped_moves(epos, parsed_sol)
					var par_moves := int(lv.get("par_moves", 0))
					if par_moves > 0 and par_moves < grouped:
						errs.append("par_moves (%d) < grouped_moves (%d)" % [par_moves, grouped])

			# Verify PuzzleSolver from initial state
			if errs.is_empty():
				var t0 := Time.get_ticks_usec()
				var solved_path := PuzzleSolver.find_full_solution_path(board, size, epos, locked_set, heavy_map, [], init_sol_raw)
				var dt_ms := float(Time.get_ticks_usec() - t0) / 1000.0
				if dt_ms > max_ms:
					max_ms = dt_ms
					max_ms_tag = "%s (%.1fms, len=%d, init=%d)" % [tag, dt_ms, solved_path.size(), init_sol_raw.size()]
				if solved_path.is_empty() or not PuzzleSolver._verify_path(board, size, epos, lock_vals, init_mask, heavy_int, solved_path):
					errs.append("PuzzleSolver failed from initial state")
				else:
					if solved_path.size() > init_sol_raw.size():
						solver_longer_than_init += 1
					if move_limit > 0 and solved_path.size() > move_limit:
						errs.append("PuzzleSolver path (%d) exceeds move_limit (%d)" % [solved_path.size(), move_limit])

			# Chaos test: 8 random valid slides (including multi-tile chains) + 2 undos -> PuzzleSolver must still solve
			if errs.is_empty():
				var chaos_err := _run_chaos_check(board, size, epos, locked_set, heavy_map, heavy_int, init_sol_raw, rng)
				if not chaos_err.is_empty():
					errs.append(chaos_err)

			if not errs.is_empty():
				file_fail += 1
			_record_level_result(tag, errs)

	print("[INFO] %s: %d/%d OK | solver>init_sol=%d | max_solve=%s" % [
		fp.get_file(),
		total - file_fail,
		total,
		solver_longer_than_init,
		max_ms_tag,
	])


func _run_chaos_check(
	board: PackedInt32Array,
	size: int,
	epos: Vector2i,
	locked_set: Dictionary,
	heavy_map: Dictionary,
	heavy_int: Dictionary,
	init_sol_raw: Array,
	rng: RandomNumberGenerator
) -> String:
	var sim_b := board.duplicate()
	var sim_e := epos
	var sim_locked := locked_set.duplicate()
	var hist: Array[Vector2i] = []
	var undo_lens: Array[int] = []
	var undo_states: Array = []

	for _m in range(8):
		var valid_targets: Array[Vector2i] = []
		for pos_i in range(size * size):
			var tp := Vector2i(pos_i % size, pos_i / size)
			if tp == sim_e or (tp.x != sim_e.x and tp.y != sim_e.y):
				continue
			var step := Vector2i(signi(sim_e.x - tp.x), signi(sim_e.y - tp.y))
			var cur := tp
			var ok_chain := true
			while cur != sim_e:
				var tv := sim_b[cur.y * size + cur.x]
				if tv <= 0 or sim_locked.has(tv):
					ok_chain = false
					break
				var ax := str(heavy_map.get(tv, ""))
				if (ax == "H" and step.y != 0) or (ax == "V" and step.x != 0):
					ok_chain = false
					break
				cur += step
			if ok_chain:
				valid_targets.append(tp)
		if valid_targets.is_empty():
			break

		var pick := valid_targets[rng.randi_range(0, valid_targets.size() - 1)]
		undo_states.append([sim_b.duplicate(), sim_e])
		var step := Vector2i(signi(sim_e.x - pick.x), signi(sim_e.y - pick.y))
		var chain: Array[Vector2i] = []
		var cur := pick
		while cur != sim_e:
			chain.append(cur)
			cur += step
		for ci in range(chain.size() - 1, -1, -1):
			var src := chain[ci]
			var dst := src + step
			sim_b[dst.y * size + dst.x] = sim_b[src.y * size + src.x]
			sim_b[src.y * size + src.x] = 0
		var se := sim_e
		for ci in range(chain.size() - 1, -1, -1):
			hist.append(se)
			se = chain[ci]
		undo_lens.append(chain.size())
		sim_e = pick

		for lv_k in sim_locked.keys():
			if LockRules.is_unlock_satisfied(sim_b, size, int(lv_k)):
				sim_locked.erase(lv_k)
		if PuzzleSolver._is_solved(sim_b):
			break

	# Simulate up to 2 undos (matches Board3D: unlocked tiles remain unlocked)
	for _u in range(mini(2, undo_lens.size())):
		var hl: int = undo_lens.pop_back()
		for _h in range(hl):
			hist.pop_back()
		var prev: Array = undo_states.pop_back()
		sim_b = prev[0]
		sim_e = prev[1]

	if PuzzleSolver._is_solved(sim_b):
		return ""

	var cpath := PuzzleSolver.find_full_solution_path(sim_b, size, sim_e, sim_locked, heavy_map, hist, init_sol_raw)
	var clv := PuzzleSolver._extract_lock_vals(sim_locked)
	var cmask := PuzzleSolver._compute_initial_lock_mask(sim_b, size, clv)
	if cpath.is_empty() or not PuzzleSolver._verify_path(sim_b, size, sim_e, clv, cmask, heavy_int, cpath):
		return "PuzzleSolver chaos check failed after random chain slides + undo"
	return ""


func _count_grouped_moves(start_empty: Vector2i, steps: Array[Vector2i]) -> int:
	var moves := 0
	var e := start_empty
	var prev_dir := Vector2i.ZERO
	for s in steps:
		var d := s - e
		if d != prev_dir:
			moves += 1
			prev_dir = d
		e = s
	return moves


func _record_level_result(tag: String, errs: Array[String]) -> void:
	if errs.is_empty():
		_passed_levels += 1
	else:
		_failed_levels += 1
		_failures.append("%s: %s" % [tag, "; ".join(errs)])
