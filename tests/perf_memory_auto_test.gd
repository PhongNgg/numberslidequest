extends Node

## Automated Performance, Memory Leak, Orphan Nodes, FPS, Draw Calls & VRAM Compression Audit.
## Run in Godot Editor (F6) or CLI:
##   godot4 --path . tests/perf_memory_auto_test.tscn -- --auto-quit --test-save

const STORY_SCENE := "res://scenes/story/story_intro.tscn"
const MAP_SCENE := "res://scenes/map/planet_map_3d.tscn"
const GAMEPLAY_SCENE := "res://scenes/gameplay/gameplay_3d.tscn"
const ENDING_SCENE := "res://scenes/ending/ending_revive.tscn"

const LEAK_CYCLES: int = 5
const STRESS_FRAMES: int = 90
const MAX_RAM_DELTA_MB: float = 8.0
const MAX_VRAM_DELTA_MB: float = 8.0
const MIN_AVG_FPS: float = 52.0
const MAX_DRAW_CALLS: int = 200

@onready var scene_host: Node = $SceneHost
@onready var status_label: Label = $Overlay/Panel/StatusLabel

var _lines: Array[String] = []
var _all_passed: bool = true
var _auto_quit: bool = false


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--auto-quit":
			_auto_quit = true

	# Isolate automated tests to a dedicated test save file so player progress is never touched
	GameState.set_save_path(GameState.TEST_SAVE_PATH)

	_log("=== KORO PERF & MEMORY AUTO-TEST ===")
	call_deferred("_run_all_tests")


func _log(msg: String) -> void:
	_lines.append(msg)
	print(msg)
	if status_label != null:
		status_label.text = "\n".join(_lines)


func _wait_frames(count: int) -> void:
	for _i in range(count):
		await get_tree().process_frame


func _load_into_host(scene_path: String) -> Node:
	var packed := load(scene_path) as PackedScene
	if packed == null:
		return null
	var inst := packed.instantiate()
	scene_host.add_child(inst)
	return inst


func _clear_host() -> void:
	for c in scene_host.get_children():
		scene_host.remove_child(c)
		c.free()
	await _wait_frames(4)


func _prepare_scene_state(scene_path: String) -> void:
	if scene_path == STORY_SCENE:
		GameState.progress["seen_intro"] = false
	elif scene_path == GAMEPLAY_SCENE:
		# Mark guide seen so gameplay runs directly without blocking modal
		GameState.current_planet_id = "tho"
		GameState.current_level_num = 1
		var seen: Array = GameState.progress.get("seen_guides", [])
		for k in ["tho", "tho_easy", "tho_hard", "kim", "kim_easy", "kim_hard"]:
			if not seen.has(k):
				seen.append(k)
		GameState.progress["seen_guides"] = seen


func _cycle_main_scenes() -> void:
	for path in [STORY_SCENE, MAP_SCENE, GAMEPLAY_SCENE, ENDING_SCENE]:
		_prepare_scene_state(path)
		var inst := _load_into_host(path)
		if inst == null:
			_all_passed = false
			_log("[FAIL] Could not instantiate %s" % path)
			continue
		await _wait_frames(5)
		await _clear_host()


func _run_all_tests() -> void:
	# 0) Warmup + Baseline
	_log("[INFO] Warmup cycle (stabilizing font/shader/audio caches)...")
	await _cycle_main_scenes()
	await _wait_frames(10)

	var base_ram_mb := Performance.get_monitor(Performance.MEMORY_STATIC) / (1024.0 * 1024.0)
	var base_vram_mb := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / (1024.0 * 1024.0)
	var base_orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	_log("[BASE] RAM=%.2f MB | VRAM=%.2f MB | Orphans=%d" % [base_ram_mb, base_vram_mb, base_orphans])

	# 1) Test 1 — Memory Leak & Orphan Nodes (5 cycles)
	_log("\n--- Test 1: Memory Leak & Orphan Nodes (%d cycles) ---" % LEAK_CYCLES)
	for i in range(LEAK_CYCLES):
		await _cycle_main_scenes()
		var cur_ram := Performance.get_monitor(Performance.MEMORY_STATIC) / (1024.0 * 1024.0)
		var cur_vram := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / (1024.0 * 1024.0)
		var cur_orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
		_log("  Cycle %d/%d: RAM=%.2f MB (d=%+.2f) | VRAM=%.2f MB (d=%+.2f) | Orphans=%d (d=%+d)" % [
			i + 1, LEAK_CYCLES, cur_ram, cur_ram - base_ram_mb, cur_vram, cur_vram - base_vram_mb, cur_orphans, cur_orphans - base_orphans
		])

	await _wait_frames(8)
	var end_ram_mb := Performance.get_monitor(Performance.MEMORY_STATIC) / (1024.0 * 1024.0)
	var end_vram_mb := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / (1024.0 * 1024.0)
	var end_orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var ram_delta := end_ram_mb - base_ram_mb
	var vram_delta := end_vram_mb - base_vram_mb
	var orphan_delta := end_orphans - base_orphans
	if orphan_delta > 0:
		print_orphan_nodes()
	var test1_ok := (orphan_delta == 0 and ram_delta <= MAX_RAM_DELTA_MB and vram_delta <= MAX_VRAM_DELTA_MB)
	if not test1_ok:
		_all_passed = false
	_log("[%s] Test 1: orphan_delta=%d (expect 0), ram_delta=%.2f MB (<= %.1f MB), vram_delta=%.2f MB (<= %.1f MB)" % [
		"PASS" if test1_ok else "FAIL", orphan_delta, ram_delta, MAX_RAM_DELTA_MB, vram_delta, MAX_VRAM_DELTA_MB
	])

	var is_headless := (DisplayServer.get_name() == "headless")

	# 2) Test 2 — Planet Map Stress (90 frames, alternating modes)
	_log("\n--- Test 2: Planet Map Stress (%d frames) ---" % STRESS_FRAMES)
	if is_headless:
		_log("[SKIP] Test 2 (Map): headless mode has no GPU rendering/draw calls")
	else:
		var map_node := _load_into_host(MAP_SCENE)
		await _wait_frames(6)
		var map_stats := await _measure_frames(STRESS_FRAMES, func(frame_i: int):
			if map_node != null and frame_i % 30 == 15:
				var next_mode := GameState.DIFFICULTY_HARD if GameState.get_difficulty() == GameState.DIFFICULTY_EASY else GameState.DIFFICULTY_EASY
				if map_node.has_method("_switch_difficulty"):
					map_node.call("_switch_difficulty", next_mode)
		)
		await _clear_host()
		var map_draws: int = int(map_stats["max_draws"])
		var map_fps: float = float(map_stats["avg_fps"])
		var test2_ok: bool = (map_draws <= MAX_DRAW_CALLS) and (map_fps >= MIN_AVG_FPS)
		if not test2_ok:
			_all_passed = false
		_log("[%s] Test 2 (Map): avg_fps=%.1f (min %.0f) | max_draws=%d (limit <= %d) | VRAM=%.1f MB" % [
			"PASS" if test2_ok else "FAIL",
			map_stats["avg_fps"], MIN_AVG_FPS,
			map_stats["max_draws"], MAX_DRAW_CALLS,
			map_stats["vram_mb"]
		])

	# 3) Test 3 — Gameplay 5x5 Stress (90 frames)
	_log("\n--- Test 3: Gameplay 5x5 Stress (%d frames) ---" % STRESS_FRAMES)
	if is_headless:
		_log("[SKIP] Test 3 (Gameplay 5x5): headless mode has no GPU rendering/draw calls")
	else:
		_prepare_scene_state(GAMEPLAY_SCENE)
		var _gp_node := _load_into_host(GAMEPLAY_SCENE)
		await _wait_frames(8)
		var gp_stats := await _measure_frames(STRESS_FRAMES, Callable())
		await _clear_host()
		var gp_draws: int = int(gp_stats["max_draws"])
		var gp_fps: float = float(gp_stats["avg_fps"])
		var test3_ok: bool = (gp_draws <= MAX_DRAW_CALLS) and (gp_fps >= MIN_AVG_FPS)
		if not test3_ok:
			_all_passed = false
		_log("[%s] Test 3 (Gameplay 5x5): avg_fps=%.1f (min %.0f) | max_draws=%d (limit <= %d) | VRAM=%.1f MB" % [
			"PASS" if test3_ok else "FAIL",
			gp_stats["avg_fps"], MIN_AVG_FPS,
			gp_stats["max_draws"], MAX_DRAW_CALLS,
			gp_stats["vram_mb"]
		])

	# 4) Test 4 — VRAM Compression & 3D Mipmaps Check
	_log("\n--- Test 4: Mobile VRAM ETC2/ASTC & 3D Mipmaps ---")
	var vram_res := _check_vram_imports()
	var test4_ok: bool = bool(vram_res["ok"])
	if not test4_ok:
		_all_passed = false
	_log("[%s] Test 4 (VRAM): etc2_astc=%s | bad_large=%d | bad_ui_small=%d | bad_3d_mip=%d" % [
		"PASS" if test4_ok else "FAIL",
		str(vram_res["etc2_astc"]),
		int(vram_res["bad_large"]),
		int(vram_res["bad_ui_small"]),
		int(vram_res["bad_3d_mip"])
	])
	for detail in vram_res["issues"]:
		_log("  - " + str(detail))

	# 5) Test 5 — Multi-planet Board3D.load_level, VictoryCelebrationFX & 5x5 PuzzleSolver Stress
	_log("\n--- Test 5: Board3D Reload, VictoryCelebrationFX & 5x5 PuzzleSolver ---")
	var stress_res := await _run_board_fx_solver_stress()
	var test5_ok: bool = bool(stress_res["ok"])
	if not test5_ok:
		_all_passed = false
	_log("[%s] Test 5: planets=%d | fx_ok=%s | solver_5x5=%.2f ms (moves=%d) | orphan_delta=%d" % [
		"PASS" if test5_ok else "FAIL",
		int(stress_res["planets_loaded"]),
		str(stress_res["fx_ok"]),
		float(stress_res["solver_ms"]),
		int(stress_res["solver_moves"]),
		int(stress_res["orphan_delta"])
	])

	# Clean up temporary test save file (real player save was never touched)
	if FileAccess.file_exists(GameState.TEST_SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.TEST_SAVE_PATH))

	_log("\n========================================")
	_log("OVERALL RESULT: %s" % ("PASSED" if _all_passed else "FAILED"))
	_log("========================================")

	if _auto_quit:
		await _wait_frames(2)
		get_tree().quit(0 if _all_passed else 1)


func _run_board_fx_solver_stress() -> Dictionary:
	var pre_orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var seen: Array = GameState.progress.get("seen_guides", [])
	for pid in GameState.PLANET_ORDER:
		for suffix in ["", "_easy", "_hard"]:
			var gk := "%s%s" % [pid, suffix]
			if not seen.has(gk):
				seen.append(gk)
	GameState.progress["seen_guides"] = seen

	_prepare_scene_state(GAMEPLAY_SCENE)
	var gp_node := _load_into_host(GAMEPLAY_SCENE)
	await _wait_frames(4)

	var planets_loaded := 0
	var fx_ok := false
	if gp_node != null:
		var board := gp_node.get_node_or_null("ViewportContainer/SubViewport/World3D/Board3D")
		if board != null and board.has_method("load_level"):
			for pid in GameState.PLANET_ORDER:
				var lvl_data := GameState.get_level_data(pid, 1)
				board.call("load_level", pid, lvl_data, false)
				planets_loaded += 1
				await _wait_frames(2)

		var fx := gp_node.get_node_or_null("HUD/VictoryOverlay/CelebrationFX")
		if fx != null and fx.has_method("play_level_clear_jump"):
			var reward_items: Array[Dictionary] = [
				{"kind": "hint", "amount": 1, "target_pos": Vector2(400.0, 1400.0)}
			]
			fx.call("play_level_clear_jump", Vector2(540.0, 480.0), 1.0, Color(1.0, 0.85, 0.35), reward_items)
			await _wait_frames(10)
			if fx.has_method("stop_and_hide"):
				fx.call("stop_and_hide")
			fx_ok = true

	await _clear_host()

	# Measure 5x5 PuzzleSolver.find_full_solution_path()
	var solver_ms := 0.0
	var solver_moves := 0
	var sample_lvl: Dictionary = {}
	for pid in ["tho", "thuy", "hoa", "trai_dat"]:
		var lvls := GameState.get_planet_levels(pid)
		for lvl in lvls:
			if int(lvl.get("size", 0)) == 5:
				sample_lvl = lvl
				break
		if not sample_lvl.is_empty():
			break

	if not sample_lvl.is_empty():
		var raw_board: Array = sample_lvl.get("board", [])
		var board_arr := PackedInt32Array()
		board_arr.resize(raw_board.size())
		var empty_pos := Vector2i(4, 4)
		for i in range(raw_board.size()):
			var v := int(raw_board[i])
			board_arr[i] = v
			if v == 0:
				empty_pos = Vector2i(i % 5, i / 5)
		var mods: Dictionary = sample_lvl.get("modifiers", {})
		var locked_set: Dictionary = {}
		for lv in mods.get("locked_values", []):
			locked_set[int(lv)] = true
		var heavy_axes: Dictionary = {}
		var raw_heavy: Dictionary = mods.get("heavy_axes", {})
		for hk in raw_heavy.keys():
			heavy_axes[int(hk)] = str(raw_heavy[hk])
		var t0 := Time.get_ticks_usec()
		var sol := PuzzleSolver.find_full_solution_path(board_arr, 5, empty_pos, locked_set, heavy_axes)
		solver_ms = float(Time.get_ticks_usec() - t0) / 1000.0
		solver_moves = sol.size()

	await _wait_frames(4)
	var post_orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var orphan_delta := post_orphans - pre_orphans
	if orphan_delta > 0:
		print_orphan_nodes()
	return {
		"ok": planets_loaded == GameState.PLANET_ORDER.size() and fx_ok and solver_moves > 0 and orphan_delta == 0,
		"planets_loaded": planets_loaded,
		"fx_ok": fx_ok,
		"solver_ms": solver_ms,
		"solver_moves": solver_moves,
		"orphan_delta": orphan_delta,
	}


func _measure_frames(frame_count: int, step_cb: Callable) -> Dictionary:
	# Hide the test status panel during measurement so we measure the actual game scene's draw calls
	var overlay := $Overlay as CanvasLayer
	if overlay != null:
		overlay.visible = false
	var max_draws := 0
	var max_vram := 0.0
	var t0 := Time.get_ticks_usec()
	for i in range(frame_count):
		if step_cb.is_valid():
			step_cb.call(i)
		await get_tree().process_frame
		max_draws = maxi(max_draws, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		max_vram = maxf(max_vram, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / (1024.0 * 1024.0))
	if overlay != null:
		overlay.visible = true
	var elapsed_sec := maxf(0.001, float(Time.get_ticks_usec() - t0) / 1000000.0)
	var measured_fps := float(frame_count) / elapsed_sec
	return {
		"avg_fps": measured_fps,
		"max_draws": max_draws,
		"vram_mb": max_vram,
	}


func _check_vram_imports() -> Dictionary:
	var etc2 := bool(ProjectSettings.get_setting("rendering/textures/vram_compression/import_etc2_astc", false))
	var issues: Array[String] = []
	var bad_large := 0
	var bad_ui_small := 0
	var bad_3d_mip := 0
	_scan_vram_dir("res://assets/textures", issues)
	for item in issues:
		if item.begins_with("LARGE_UNCOMP:"):
			bad_large += 1
		elif item.begins_with("UI_SMALL_VRAM:"):
			bad_ui_small += 1
		elif item.begins_with("3D_NO_MIP:"):
			bad_3d_mip += 1
	return {
		"ok": etc2 and bad_large == 0 and bad_ui_small == 0 and bad_3d_mip == 0,
		"etc2_astc": etc2,
		"bad_large": bad_large,
		"bad_ui_small": bad_ui_small,
		"bad_3d_mip": bad_3d_mip,
		"issues": issues,
	}


func _scan_vram_dir(dir_path: String, issues: Array[String]) -> void:
	var da := DirAccess.open(dir_path)
	if da == null:
		return
	da.list_dir_begin()
	var fn := da.get_next()
	while fn != "":
		if not fn.begins_with("."):
			var full := dir_path + "/" + fn
			if da.current_is_dir():
				_scan_vram_dir(full, issues)
			elif fn.ends_with(".webp") or fn.ends_with(".png") or fn.ends_with(".jpg"):
				var imp_path := full + ".import"
				if FileAccess.file_exists(imp_path):
					var txt := FileAccess.get_file_as_string(imp_path)
					var mode := -1
					var mip := false
					var high_q := false
					for line in txt.split("\n"):
						if line.begins_with("compress/mode="):
							mode = int(line.split("=")[1].strip_edges())
						elif line.begins_with("mipmaps/generate="):
							mip = (line.split("=")[1].strip_edges() == "true")
						elif line.begins_with("compress/high_quality="):
							high_q = (line.split("=")[1].strip_edges() == "true")
					var is_3d := (
						full.contains("/01_kim/") or full.contains("/02_moc/") or full.contains("/03_thuy/")
						or full.contains("/04_hoa/") or full.contains("/05_tho/") or full.contains("/06_trai_dat/")
						or (full.contains("/tile_modifiers/") and not fn.begins_with("diff_"))
					)
					var is_2d_ui := (
						full.contains("/01_chat_box/") or full.contains("/03_chapter_ribbons/")
						or full.contains("/04_story_map_victory_ribbons/") or full.contains("/04_ui_ribbons_buttons/")
						or fn.begins_with("popup_")
						or (full.contains("/tile_modifiers/") and fn.begins_with("diff_"))
					)
					if is_3d:
						if mode != 2 or not mip:
							issues.append("3D_NO_MIP: %s (mode=%d, mip=%s)" % [full, mode, str(mip)])
					else:
						var tex := load(full) as Texture2D
						if tex != null:
							var sz := tex.get_size()
							var raw_vram_bytes := sz.x * sz.y * 4.0
							var is_large := (sz.x >= 1024.0 or sz.y >= 1024.0 or (sz.x >= 768.0 and sz.y >= 768.0) or raw_vram_bytes > 1572864.0)
							if is_large and mode != 2:
								issues.append("LARGE_UNCOMP: %s (%dx%d, mode=%d)" % [full, int(sz.x), int(sz.y), mode])
							elif is_2d_ui and is_large and not high_q:
								issues.append("LARGE_UNCOMP: %s (%dx%d, UI VRAM missing high_quality)" % [full, int(sz.x), int(sz.y)])
							elif is_2d_ui and not is_large and mode == 2:
								issues.append("UI_SMALL_VRAM: %s (%dx%d, small 2D UI should not use VRAM ETC2)" % [full, int(sz.x), int(sz.y)])
		fn = da.get_next()
	da.list_dir_end()
