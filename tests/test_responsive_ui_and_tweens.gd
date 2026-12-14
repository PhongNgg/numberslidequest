extends SceneTree

## Unit tests for ResponsiveUI margins/modals, Tile3D motion tweens, and Board3D solved stagger math.
## Run: godot --headless --path . -s tests/test_responsive_ui_and_tweens.gd

const ResponsiveUIScript := preload("res://scripts/autoload/responsive_ui.gd")
const Tile3DScript := preload("res://scripts/gameplay/tile_3d.gd")

var _passed: int = 0
var _failed: int = 0


func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] " + label)
	else:
		_failed += 1
		push_error("[FAIL] " + label)
		printerr("[FAIL] " + label)


func _initialize() -> void:
	_run_all_tests()


func _run_all_tests() -> void:
	var rui: Node = ResponsiveUIScript.new()
	root.add_child(rui)

	_test_responsive_margins(rui)
	await _test_modal_tweens(rui)
	await _test_tile_motion_tweens()
	_test_board_stagger_math()

	rui.queue_free()
	await process_frame
	print("ResponsiveUI & Tweens tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _test_responsive_margins(rui: Node) -> void:
	# 1a. 9:16 phone with no notch and base_h < 12 (verifies +12.0 is NOT forced when inset == 0)
	var m_phone: Dictionary = rui.compute_safe_and_responsive_margins(
		Vector2(720.0, 1280.0),
		Vector2i(720, 1280),
		Rect2i(0, 0, 720, 1280),
		8, 44, 44
	)
	_check(int(m_phone["left"]) == 8 and int(m_phone["right"]) == 8, "9:16 no-notch keeps base_h < 12 without forcing 12px")
	_check(int(m_phone["top"]) == 44 and int(m_phone["bottom"]) == 44, "9:16 no-notch keeps base_top/base_bottom")

	# 1b. 20:9 tall phone with top & bottom insets
	var m_tall: Dictionary = rui.compute_safe_and_responsive_margins(
		Vector2(900.0, 2000.0),
		Vector2i(900, 2000),
		Rect2i(0, 80, 900, 1860),
		28, 44, 44
	)
	_check(int(m_tall["top"]) == 98, "20:9 top inset applies safe.position.y + 18 (80 + 18 = 98)")
	_check(int(m_tall["bottom"]) == 80, "20:9 bottom inset applies bottom_inset + 20 (60 + 20 = 80)")
	_check(int(m_tall["left"]) == 28 and int(m_tall["right"]) == 28, "20:9 keeps base_h when horizontal insets are 0")

	# 1c. Landscape with asymmetric left/right notch (left_inset = 120, right_inset = 0)
	var m_asym: Dictionary = rui.compute_safe_and_responsive_margins(
		Vector2(960.0, 540.0),
		Vector2i(960, 540),
		Rect2i(120, 0, 840, 540),
		8, 24, 24
	)
	_check(int(m_asym["left"]) == 132, "landscape asymmetric notch adds +12 only on notched left side (120 + 12 = 132)")
	_check(int(m_asym["right"]) == 8, "landscape asymmetric notch keeps base_h on unnotched right side (8)")

	# 1d. Tablet 4:3 (vp_w = 1440) caps content width <= MAX_TABLET_CONTENT_WIDTH (980px)
	var m_tablet: Dictionary = rui.compute_safe_and_responsive_margins(
		Vector2(1440.0, 1080.0),
		Vector2i(1440, 1080),
		Rect2i(0, 0, 1440, 1080),
		28, 44, 44
	)
	var content_w: float = 1440.0 - float(int(m_tablet["left"]) + int(m_tablet["right"]))
	_check(content_w <= ResponsiveUIScript.MAX_TABLET_CONTENT_WIDTH, "tablet 4:3 (vp_w=1440) keeps content width <= 980px")
	_check(int(m_tablet["left"]) == 230 and int(m_tablet["right"]) == 230, "tablet 4:3 centers content symmetrically (230px each side)")

	# 1e. Smoke-test apply_safe_and_responsive_margins on a real MarginContainer
	var mc := MarginContainer.new()
	root.add_child(mc)
	rui.apply_safe_and_responsive_margins(mc, root, 28, 44, 44)
	_check(mc.has_theme_constant_override("margin_left") and mc.has_theme_constant_override("margin_right"), "apply_safe_and_responsive_margins writes MarginContainer overrides")
	mc.queue_free()


func _test_modal_tweens(rui: Node) -> void:
	var overlay := ColorRect.new()
	var card := Control.new()
	card.custom_minimum_size = Vector2(400.0, 300.0)
	var btn := Button.new()
	card.add_child(btn)
	overlay.add_child(card)
	root.add_child(overlay)

	# 2a. Open modal (with card.size == ZERO -> fallback pivot_offset from combined minimum size)
	rui.animate_modal_open(overlay, card, true)
	_check(overlay.visible, "animate_modal_open makes overlay visible")
	_check(not rui.is_modal_closing(overlay), "is_modal_closing is false after animate_modal_open")
	_check(overlay.mouse_filter == Control.MOUSE_FILTER_STOP, "animate_modal_open sets MOUSE_FILTER_STOP")
	_check(card.pivot_offset.is_equal_approx(Vector2(200.0, 150.0)), "animate_modal_open falls back to combined minimum size for pivot_offset")

	# 2b. Double-call animate_modal_close does not reset tween; blocks button interaction while closing
	rui.animate_modal_close(overlay, card)
	_check(rui.is_modal_closing(overlay), "is_modal_closing is true during animate_modal_close")
	_check(btn.mouse_filter == Control.MOUSE_FILTER_IGNORE, "child button is non-interactable while modal is closing")
	var first_close_tw = overlay.get_meta("_modal_tween")
	await process_frame
	rui.animate_modal_close(overlay, card)
	var second_close_tw = overlay.get_meta("_modal_tween")
	_check(second_close_tw == first_close_tw, "double-call animate_modal_close does not restart tween")

	# Wait for close animation (0.18s) to finish
	await create_timer(0.26).timeout
	_check(not rui.is_modal_closing(overlay), "is_modal_closing becomes false after close finishes")
	_check(not overlay.visible, "overlay becomes hidden after close finishes")
	_check(is_equal_approx(overlay.modulate.a, 1.0), "overlay modulate.a resets to 1.0 after close finishes")
	_check(card.scale.is_equal_approx(Vector2.ONE), "card.scale resets to Vector2.ONE after close finishes")
	_check(btn.mouse_filter == Control.MOUSE_FILTER_STOP, "child button mouse_filter restored after close finishes")

	# 2c. animate_modal_open interrupts closing state and clears is_modal_closing
	rui.animate_modal_open(overlay, card, false)
	rui.animate_modal_close(overlay, card)
	_check(rui.is_modal_closing(overlay), "is_modal_closing true before interrupt")
	rui.animate_modal_open(overlay, card, false)
	_check(not rui.is_modal_closing(overlay), "animate_modal_open clears is_modal_closing")
	_check(btn.mouse_filter == Control.MOUSE_FILTER_STOP, "animate_modal_open restores child button interaction")

	# 2d. hide_modal_immediate kills running tween and restores visual state
	rui.animate_modal_close(overlay, card)
	var closing_tw: Tween = overlay.get_meta("_modal_tween")
	_check(closing_tw != null and closing_tw.is_running(), "closing tween is running before hide_modal_immediate")
	await process_frame
	rui.hide_modal_immediate(overlay, card)
	_check(not closing_tw.is_running(), "hide_modal_immediate kills running modal tween")
	_check(not rui.is_modal_closing(overlay), "hide_modal_immediate resets is_modal_closing to false")
	_check(not overlay.visible, "hide_modal_immediate hides overlay")
	_check(is_equal_approx(overlay.modulate.a, 1.0), "hide_modal_immediate restores modulate.a == 1.0")
	_check(card.scale.is_equal_approx(Vector2.ONE), "hide_modal_immediate restores card.scale == Vector2.ONE")
	_check(btn.mouse_filter == Control.MOUSE_FILTER_STOP, "hide_modal_immediate restores child button mouse_filter")

	overlay.queue_free()


func _test_tile_motion_tweens() -> void:
	var tile: Node3D = Tile3DScript.new()
	root.add_child(tile)
	tile.position = Vector3.ZERO

	# 3a. Consecutive slide_to() calls kill previous move/hop/rot tweens
	tile.slide_to(Vector3(1.0, 0.0, 0.0), Vector2i(1, 0), false, 0.4)
	var move1: Tween = tile._move_tween
	var hop1: Tween = tile._hop_tween
	var rot1: Tween = tile._rot_tween
	_check(move1 != null and move1.is_running() and hop1 != null and hop1.is_running() and rot1 != null and rot1.is_running(), "first slide_to starts move, hop, and rot tweens")

	await process_frame
	tile.slide_to(Vector3(2.0, 0.0, 0.0), Vector2i(0, 1), false, 0.4)
	var move2: Tween = tile._move_tween
	var hop2: Tween = tile._hop_tween
	var rot2: Tween = tile._rot_tween
	_check(not move1.is_running() and not hop1.is_running() and not rot1.is_running(), "second slide_to kills all tweens from first slide_to")
	_check(move2 != null and move2.is_running() and hop2 != null and hop2.is_running() and rot2 != null and rot2.is_running(), "second slide_to starts fresh move, hop, and rot tweens")

	# 3b. fly_to_solved_slot kills active slide tweens and resets rotation_degrees
	await process_frame
	tile.fly_to_solved_slot(Vector3(3.0, 0.0, 0.0), 0.05)
	_check(not move2.is_running() and not hop2.is_running() and not rot2.is_running(), "fly_to_solved_slot kills prior slide tweens")
	_check(tile.rotation_degrees.is_equal_approx(Vector3.ZERO), "fly_to_solved_slot resets rotation_degrees to ZERO")

	# 3c. play_flip_out kills active slide tweens
	tile.slide_to(Vector3(4.0, 0.0, 0.0), Vector2i(-1, 0), false, 0.4)
	var move3: Tween = tile._move_tween
	var hop3: Tween = tile._hop_tween
	var rot3: Tween = tile._rot_tween
	await process_frame
	tile.play_flip_out(0.05)
	_check(not move3.is_running() and not hop3.is_running() and not rot3.is_running(), "play_flip_out kills prior slide tweens")

	# 3d. play_victory_ripple kills active slide tweens before capturing base_y
	tile.slide_to(Vector3(5.0, 0.0, 0.0), Vector2i(1, 0), false, 0.4)
	var move4: Tween = tile._move_tween
	var hop4: Tween = tile._hop_tween
	var rot4: Tween = tile._rot_tween
	await process_frame
	tile.play_victory_ripple(0.05)
	_check(not move4.is_running() and not hop4.is_running() and not rot4.is_running(), "play_victory_ripple kills prior slide tweens")

	tile.queue_free()


func _test_board_stagger_math() -> void:
	# Matches Board3D._snap_all_tiles_to_solved:
	#   stagger_step = minf(0.025, 0.36 / maxf(1.0, float(movable_count)))
	#   last tile fly total = (movable_count - 1) * stagger_step + 0.46  (0.18 + 0.28)
	#   victory await timer = 0.55 + movable_count * stagger_step
	var cases: Array[Dictionary] = [
		{"label": "3x3 standard", "movable": 8},
		{"label": "4x4 standard", "movable": 15},
		{"label": "5x5 standard", "movable": 24},
		{"label": "6x6 standard", "movable": 35},
		{"label": "3x3 with 1 obstacle", "movable": 7},
		{"label": "4x4 with 2 obstacles", "movable": 13},
		{"label": "5x5 with 3 obstacles", "movable": 21},
		{"label": "6x6 with 4 obstacles", "movable": 31},
		{"label": "1 movable tile edge case", "movable": 1},
	]
	for c in cases:
		var movable_count: int = int(c["movable"])
		var stagger_step: float = minf(0.025, 0.36 / maxf(1.0, float(movable_count)))
		var last_tile_end: float = float(movable_count - 1) * stagger_step + 0.46
		var await_budget: float = 0.55 + float(movable_count) * stagger_step
		_check(
			last_tile_end <= await_budget,
			"Board3D stagger math (%s): %.4fs <= %.4fs" % [str(c["label"]), last_tile_end, await_budget]
		)
