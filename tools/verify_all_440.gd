extends SceneTree

const PLANET_ORDER: Array[String] = ["kim", "moc", "thuy", "hoa", "tho", "trai_dat"]
const VALID_TIERS: Array[String] = ["relief", "normal", "hard", "super_hard", "ultra_hard"]
const DIRS: Array[Vector2i] = [
	Vector2i(1, 0),
	Vector2i(-1, 0),
	Vector2i(0, 1),
	Vector2i(0, -1),
]

const PuzzleSolverScript := preload("res://scripts/gameplay/puzzle_solver.gd")
const LockRulesScript := preload("res://scripts/gameplay/lock_rules.gd")


func _init() -> void:
	var t_start := Time.get_ticks_msec()
	var easy_db := _load_json("res://data/levels_easy.json")
	var hard_db := _load_json("res://data/levels_hard.json")

	if easy_db.is_empty() or hard_db.is_empty():
		printerr("FAIL: Could not load levels_easy.json or levels_hard.json")
		quit(1)
		return

	var rng := RandomNumberGenerator.new()
	rng.seed = 987654321

	var easy_stats := _test_mode(easy_db, "easy", rng)
	var hard_stats := _test_mode(hard_db, "hard", rng)

	# Assert monotonic difficulty within each mode & Hard > Easy in every chapter
	var assertions_ok := true
	for mode_name in ["easy", "hard"]:
		var st: Dictionary = easy_stats if mode_name == "easy" else hard_stats
		if not (st["ch_avg"]["moc"] > st["ch_avg"]["kim"]):
			printerr("ASSERT FAIL [%s]: Ch.2 (%.2f) <= Ch.1 (%.2f)" % [mode_name, st["ch_avg"]["moc"], st["ch_avg"]["kim"]])
			assertions_ok = false
		if not (st["ch_avg"]["hoa"] > st["ch_avg"]["thuy"]):
			printerr("ASSERT FAIL [%s]: Ch.4 (%.2f) <= Ch.3 (%.2f)" % [mode_name, st["ch_avg"]["hoa"], st["ch_avg"]["thuy"]])
			assertions_ok = false
		if not (st["ch_avg"]["trai_dat"] > st["ch_avg"]["tho"]):
			printerr("ASSERT FAIL [%s]: Ch.6 (%.2f) <= Ch.5 (%.2f)" % [mode_name, st["ch_avg"]["trai_dat"], st["ch_avg"]["tho"]])
			assertions_ok = false

	for pid in PLANET_ORDER:
		if not (hard_stats["ch_avg"][pid] > easy_stats["ch_avg"][pid]):
			printerr("ASSERT FAIL: Hard %s (%.2f) <= Easy %s (%.2f)" % [pid, hard_stats["ch_avg"][pid], pid, easy_stats["ch_avg"][pid]])
			assertions_ok = false

	var easy_move_limits: int = int(easy_stats["move_limit_count"])
	var hard_move_limits: int = int(hard_stats["move_limit_count"])
	var total_limit_violations: int = int(easy_stats["limit_violations"]) + int(hard_stats["limit_violations"])
	var total_tier_errors: int = int(easy_stats["tier_errors"]) + int(hard_stats["tier_errors"])

	if total_limit_violations > 0:
		printerr("ASSERT FAIL: %d levels have solution_path longer than move_limit!" % total_limit_violations)
		assertions_ok = false
	if total_tier_errors > 0:
		printerr("ASSERT FAIL: %d levels have missing/invalid tier or early-phase violation!" % total_tier_errors)
		assertions_ok = false
	if int(easy_stats["rows"]["hoa"]["limit_count"]) <= 0:
		printerr("ASSERT FAIL: Easy Ch.4 Hoa has 0 move_limit levels!")
		assertions_ok = false
	if int(hard_stats["rows"]["hoa"]["limit_count"]) <= 0:
		printerr("ASSERT FAIL: Hard Ch.4 Hoa has 0 move_limit levels!")
		assertions_ok = false
	if hard_move_limits <= 0:
		printerr("ASSERT FAIL: Hard mode has 0 move_limit levels (expected spike/Ch.4 limits)!")
		assertions_ok = false

	var total_levels: int = easy_stats["total"] + hard_stats["total"]
	var total_solved: int = easy_stats["solved"] + hard_stats["solved"]
	var total_deadlocks: int = easy_stats["deadlocks"] + hard_stats["deadlocks"]
	var total_loops: int = easy_stats["loops"] + hard_stats["loops"]
	var total_illegal: int = easy_stats["illegal"] + hard_stats["illegal"]
	var total_timeouts: int = easy_stats["timeouts"] + hard_stats["timeouts"]

	var elapsed_ms := Time.get_ticks_msec() - t_start

	print("\n===============================================================================")
	print("  KORO: NUMBER SLIDE QUEST — 440-LEVEL VERIFICATION REPORT (PLAYLINER CURVE)")
	print("===============================================================================")
	print("Mode  | Chapter  | Grid | Lvs | Metric (min..max, avg) | Limits | Solved  | AvgSteps | MaxMs")
	print("------+----------+------+-----+------------------------+--------+---------+----------+------")
	for mode_pair in [["EASY", easy_stats], ["HARD", hard_stats]]:
		var mlabel: String = mode_pair[0]
		var st: Dictionary = mode_pair[1]
		for pid in PLANET_ORDER:
			var r: Dictionary = st["rows"][pid]
			print("%-5s | %-8s | %dx%d  | %3d | %-3s %2d..%-2d (avg %5.1f)  | %6d | %3d/%-3d | %8.1f | %5d" % [
				mlabel, pid, r["size"], r["size"], r["count"],
				r["metric"], r["min"], r["max"], r["avg"],
				r["limit_count"], r["solved"], r["count"], r["avg_steps"], r["max_ms"]
			])
	print("===============================================================================")
	print("TOTAL SOLVED      : %d / %d" % [total_solved, total_levels])
	print("DEADLOCKS         : %d" % total_deadlocks)
	print("LOOPS             : %d" % total_loops)
	print("ILLEGAL MOVES     : %d" % total_illegal)
	print("TIMEOUTS          : %d" % total_timeouts)
	print("LIMIT VIOLATIONS  : %d" % total_limit_violations)
	print("TIER ERRORS       : %d" % total_tier_errors)
	print("MOVE LIMITS       : easy=%d, hard=%d" % [easy_move_limits, hard_move_limits])
	print("EASY TIERS        : %s" % str(easy_stats["tier_counts"]))
	print("HARD TIERS        : %s" % str(hard_stats["tier_counts"]))
	print("PLAYLINER/MONO    : %s" % ("PASS" if assertions_ok else "FAIL"))
	print("ELAPSED TIME      : %d ms" % elapsed_ms)
	print("===============================================================================\n")

	var all_pass := (
		assertions_ok
		and total_levels == 440
		and total_solved == 440
		and total_deadlocks == 0
		and total_loops == 0
		and total_illegal == 0
		and total_timeouts == 0
	)
	quit(0 if all_pass else 1)


func _load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}


func _test_mode(db: Dictionary, mode_name: String, rng: RandomNumberGenerator) -> Dictionary:
	var total := 0
	var solved := 0
	var deadlocks := 0
	var loops := 0
	var illegal := 0
	var timeouts := 0
	var move_limit_count := 0
	var limit_violations := 0
	var tier_errors := 0
	var tier_counts: Dictionary = {"relief": 0, "normal": 0, "hard": 0, "super_hard": 0, "ultra_hard": 0}
	var ch_avg: Dictionary = {}
	var rows: Dictionary = {}

	for pid in PLANET_ORDER:
		var lvls: Array = db["planets"][pid]["levels"]
		var ch_count := lvls.size()
		var ch_solved := 0
		var ch_limit_count := 0
		var metric_sum := 0.0
		var metric_min := 999999
		var metric_max := -1
		var step_sum := 0.0
		var max_ms := 0
		var grid_sz := int(lvls[0]["size"])
		var metric_name := "opt" if grid_sz == 3 else "MD"

		for lvl_data in lvls:
			total += 1
			var lv: int = int(lvl_data["level"])
			var global_lv: int = int(lvl_data.get("global_level", total))
			var tier: String = str(lvl_data.get("tier", ""))
			if not VALID_TIERS.has(tier):
				tier_errors += 1
				printerr("INVALID TIER [%s %s lv %d]: '%s'" % [mode_name, pid, lv, tier])
			else:
				tier_counts[tier] = int(tier_counts.get(tier, 0)) + 1
				if mode_name == "easy" and global_lv <= 20 and tier in ["hard", "super_hard", "ultra_hard"]:
					tier_errors += 1
					printerr("EARLY SPIKE [%s %s lv %d (global %d)]: unexpected tier '%s'" % [mode_name, pid, lv, global_lv, tier])

			var size: int = int(lvl_data["size"])
			var raw_board: Array = lvl_data["board"]
			var mods: Dictionary = lvl_data.get("modifiers", {})
			var init_sol: Array = lvl_data.get("solution_path", [])
			var lim: int = int(mods.get("move_limit", 0))
			if lim > 0:
				move_limit_count += 1
				ch_limit_count += 1
				if init_sol.size() > lim:
					limit_violations += 1
					printerr("LIMIT VIOLATION [%s %s lv %d]: solution_path (%d) > move_limit (%d)" % [mode_name, pid, lv, init_sol.size(), lim])

			var metric_val: int = int(lvl_data.get("opt_moves", lvl_data.get("manhattan", 0))) if size == 3 else int(lvl_data.get("manhattan", 0))
			metric_sum += float(metric_val)
			metric_min = mini(metric_min, metric_val)
			metric_max = maxi(metric_max, metric_val)

			var board := PackedInt32Array()
			board.resize(raw_board.size())
			var empty_pos := Vector2i.ZERO
			for i in range(raw_board.size()):
				var v := int(raw_board[i])
				board[i] = v
				if v == 0:
					empty_pos = Vector2i(i % size, i / size)

			var locked_set: Dictionary = {}
			var invalid_lock := false
			for lv_tile in mods.get("locked_tiles", []):
				var lv_int := int(lv_tile)
				if not LockRulesScript.is_valid_locked_tile(lv_int):
					illegal += 1
					invalid_lock = true
					printerr("INVALID LOCK [%s %s lv %d]: tile %d cannot be locked (must be >= 2)" % [mode_name, pid, lv, lv_int])
					break
				locked_set[lv_int] = true
			if invalid_lock:
				continue
			var heavy_axes: Dictionary = mods.get("heavy_axes", {})

			# 1) Verify initial solution_path has 0 deadlocks
			if not _verify_forward(board, size, empty_pos, locked_set, heavy_axes, init_sol):
				deadlocks += 1
				printerr("DEADLOCK [%s %s lv %d]: initial solution_path invalid!" % [mode_name, pid, lv])
				continue

			# 2) Simulate 25-40 random legal slides from initial board
			var sim_board := board.duplicate()
			var sim_empty := empty_pos
			var sim_locked := locked_set.duplicate()
			_update_locks(sim_board, size, sim_locked)
			var history: Array[Vector2i] = []
			var prev_empty := Vector2i(-1, -1)
			var rand_steps := rng.randi_range(25, 40)

			for _s in range(rand_steps):
				var cands: Array[Vector2i] = []
				for d in DIRS:
					var np := sim_empty + d
					if np.x < 0 or np.x >= size or np.y < 0 or np.y >= size:
						continue
					var val := sim_board[np.y * size + np.x]
					if val <= 0 or sim_locked.has(val):
						continue
					var ax := str(heavy_axes.get(str(val), ""))
					if (ax == "H" and d.y != 0) or (ax == "V" and d.x != 0):
						continue
					cands.append(np)
				if cands.is_empty():
					break
				# Prefer not immediately backtracking when possible
				var filtered: Array[Vector2i] = []
				for cp in cands:
					if cp != prev_empty:
						filtered.append(cp)
				var pool := filtered if not filtered.is_empty() else cands
				var pick: Vector2i = pool[rng.randi() % pool.size()]
				var pval := sim_board[pick.y * size + pick.x]
				sim_board[sim_empty.y * size + sim_empty.x] = pval
				sim_board[pick.y * size + pick.x] = 0
				history.append(sim_empty)
				prev_empty = sim_empty
				sim_empty = pick
				_update_locks(sim_board, size, sim_locked)

			# 3) Solve from the randomly scrambled state using PuzzleSolver
			var t0 := Time.get_ticks_msec()
			var sol_path: Array[Vector2i] = PuzzleSolverScript.find_full_solution_path(
				sim_board,
				size,
				sim_empty,
				sim_locked,
				heavy_axes,
				history,
				init_sol
			)
			var dt := Time.get_ticks_msec() - t0
			if dt > max_ms:
				max_ms = dt
			if dt > 5000:
				timeouts += 1
				printerr("TIMEOUT [%s %s lv %d]: %d ms" % [mode_name, pid, lv, dt])

			# 4) Execute returned path step-by-step, checking legality, loops, and goal
			var exec_res := _execute_and_check(sim_board, size, sim_empty, sim_locked, heavy_axes, sol_path)
			if not exec_res["ok"]:
				if exec_res["loop"]:
					loops += 1
				if exec_res["illegal"]:
					illegal += 1
				printerr("SOLVE FAIL [%s %s lv %d]: %s" % [mode_name, pid, lv, exec_res["reason"]])
			else:
				solved += 1
				ch_solved += 1
				step_sum += float(sol_path.size())

		var avg_m := metric_sum / float(maxi(1, ch_count))
		ch_avg[pid] = avg_m
		rows[pid] = {
			"size": grid_sz,
			"count": ch_count,
			"metric": metric_name,
			"min": metric_min,
			"max": metric_max,
			"avg": avg_m,
			"solved": ch_solved,
			"limit_count": ch_limit_count,
			"avg_steps": step_sum / float(maxi(1, ch_solved)),
			"max_ms": max_ms,
		}

	return {
		"total": total,
		"solved": solved,
		"deadlocks": deadlocks,
		"loops": loops,
		"illegal": illegal,
		"timeouts": timeouts,
		"move_limit_count": move_limit_count,
		"limit_violations": limit_violations,
		"tier_errors": tier_errors,
		"tier_counts": tier_counts,
		"ch_avg": ch_avg,
		"rows": rows,
	}


func _update_locks(b: PackedInt32Array, size: int, locked_set: Dictionary) -> void:
	for v in locked_set.keys():
		if LockRulesScript.is_unlock_satisfied(b, size, int(v)):
			locked_set.erase(v)


func _is_solved(b: PackedInt32Array) -> bool:
	for i in range(b.size() - 1):
		if b[i] != -1 and b[i] != i + 1:
			return false
	return b[b.size() - 1] == 0


func _verify_forward(board: PackedInt32Array, size: int, epos: Vector2i, locked_set: Dictionary, heavy_axes: Dictionary, raw_path: Array) -> bool:
	var moves: Array[Vector2i] = []
	for s in raw_path:
		if s is Array and s.size() >= 2:
			moves.append(Vector2i(int(s[0]), int(s[1])))
		elif s is Vector2i:
			moves.append(s)
	var res := _execute_and_check(board, size, epos, locked_set, heavy_axes, moves)
	return bool(res["ok"])


func _execute_and_check(board: PackedInt32Array, size: int, epos: Vector2i, locked_set: Dictionary, heavy_axes: Dictionary, moves: Array[Vector2i]) -> Dictionary:
	var b := board.duplicate()
	var e := epos
	var lck := locked_set.duplicate()
	_update_locks(b, size, lck)

	if _is_solved(b):
		return {"ok": true, "loop": false, "illegal": false, "reason": ""}

	if moves.is_empty():
		return {"ok": false, "loop": false, "illegal": false, "reason": "Empty path for unsolved board"}

	var seen_states: Dictionary = {}
	seen_states[_sig(b, lck)] = true

	for i in range(moves.size()):
		var mv := moves[i]
		if mv.x < 0 or mv.x >= size or mv.y < 0 or mv.y >= size:
			return {"ok": false, "loop": false, "illegal": true, "reason": "Out of bounds at step %d" % i}
		var d := e - mv
		if absi(d.x) + absi(d.y) != 1:
			return {"ok": false, "loop": false, "illegal": true, "reason": "Non-adjacent move at step %d" % i}
		var val := b[mv.y * size + mv.x]
		if val <= 0:
			return {"ok": false, "loop": false, "illegal": true, "reason": "Moved obstacle/empty at step %d" % i}
		if lck.has(val):
			return {"ok": false, "loop": false, "illegal": true, "reason": "Moved locked tile %d at step %d" % [val, i]}
		var ax := str(heavy_axes.get(str(val), ""))
		if (ax == "H" and d.y != 0) or (ax == "V" and d.x != 0):
			return {"ok": false, "loop": false, "illegal": true, "reason": "Heavy axis %s violated on tile %d at step %d" % [ax, val, i]}

		b[e.y * size + e.x] = val
		b[mv.y * size + mv.x] = 0
		e = mv
		_update_locks(b, size, lck)

		var sg := _sig(b, lck)
		if seen_states.has(sg):
			return {"ok": false, "loop": true, "illegal": false, "reason": "Loop detected at step %d" % i}
		seen_states[sg] = true

	if not _is_solved(b):
		return {"ok": false, "loop": false, "illegal": false, "reason": "Path ended without solving board"}
	return {"ok": true, "loop": false, "illegal": false, "reason": ""}


func _sig(b: PackedInt32Array, lck: Dictionary) -> String:
	var s := ""
	for i in range(b.size()):
		s += char(b[i] + 49)
	if not lck.is_empty():
		var keys := lck.keys()
		keys.sort()
		s += "|" + str(keys)
	return s
