extends Control

@onready var bg_rect: TextureRect = $BgRect
@onready var viewport_container: SubViewportContainer = $ViewportContainer
@onready var sub_viewport: SubViewport = $ViewportContainer/SubViewport
@onready var camera: Camera3D = $ViewportContainer/SubViewport/World3D/Camera3D
@onready var board: Board3D = $ViewportContainer/SubViewport/World3D/Board3D
@onready var koro_anchor: Control = $KoroLayer/KoroRimAnchor
@onready var koro_shadow: TextureRect = $KoroLayer/KoroRimAnchor/KoroContactShadow
@onready var koro_sprite: TextureRect = $KoroLayer/KoroRimAnchor/KoroSprite

@onready var safe_margin: MarginContainer = $HUD/SafeMargin
@onready var header_banner: TextureRect = $HUD/SafeMargin/RootVBox/TopRow/HeaderBanner
@onready var chapter_label: Control = $HUD/SafeMargin/RootVBox/TopRow/HeaderBanner/ChapterLabel
@onready var key_energy_row: HBoxContainer = $HUD/SafeMargin/RootVBox/KeyEnergyRow
@onready var key_progress_bar: ProgressBar = $HUD/SafeMargin/RootVBox/KeyEnergyRow/KeyProgressBar
@onready var sound_btn: Button = $HUD/SafeMargin/RootVBox/TopRow/SoundBtn
@onready var mechanic_label: Label = $HUD/SafeMargin/RootVBox/MechanicHint
@onready var bottom_dock: PanelContainer = $HUD/SafeMargin/RootVBox/BottomDock
@onready var bottom_bar: HBoxContainer = $HUD/SafeMargin/RootVBox/BottomDock/BottomBar
@onready var guide_btn: Button = $HUD/SafeMargin/RootVBox/BottomDock/BottomBar/GuideCol/GuideBtn
@onready var hint_btn: Button = $HUD/SafeMargin/RootVBox/BottomDock/BottomBar/HintCol/HintBtn
@onready var hint_count_label: Label = $HUD/SafeMargin/RootVBox/BottomDock/BottomBar/HintCol/HintBtn/HintBadge/HintCountLabel
@onready var auto_solve_btn: Button = $HUD/SafeMargin/RootVBox/BottomDock/BottomBar/AutoSolveCol/AutoSolveBtn
@onready var undo_btn: Button = $HUD/SafeMargin/RootVBox/BottomDock/BottomBar/UndoCol/UndoBtn
@onready var reset_btn: Button = $HUD/SafeMargin/RootVBox/BottomDock/BottomBar/ResetCol/ResetBtn

@onready var guide_overlay: Control = $HUD/GuideOverlay
@onready var guide_title: Label = $HUD/GuideOverlay/Card/VBox/GuideTitle
@onready var guide_body: RichTextLabel = $HUD/GuideOverlay/Card/VBox/GuideBody
@onready var close_guide_btn: Button = $HUD/GuideOverlay/Card/VBox/CloseGuideBtn

@onready var ad_hint_overlay: Control = $HUD/AdHintOverlay
@onready var victory_panel: ColorRect = $HUD/VictoryOverlay
@onready var victory_card: Panel = $HUD/VictoryOverlay/Card
@onready var victory_ribbon: TextureRect = $HUD/VictoryOverlay/Card/VBox/VictoryRibbon
@onready var victory_title: Control = $HUD/VictoryOverlay/Card/VBox/VictoryRibbon/Title
@onready var victory_stats: Label = $HUD/VictoryOverlay/Card/VBox/StatsLabel
@onready var key_reward_box: Control = $HUD/VictoryOverlay/Card/VBox/KeyRewardBox
@onready var key_reward_label: Label = $HUD/VictoryOverlay/Card/VBox/KeyRewardBox/KeyHBox/KeyLabel
@onready var next_btn: Button = $HUD/VictoryOverlay/Card/VBox/NextBtn
@onready var celebration_fx: Control = $HUD/VictoryOverlay/CelebrationFX

const KORO_METRICS_PATH: String = "res://data/koro_sprite_metrics.tres"
const KORO_FOOT_PLANT_PX: float = 3.0         # Gentle positive Y sink so soles sit firmly on the rim face
const KORO_BOUNCE_PX: float = 10.0            # Upward-only idle bounce amplitude
const KORO_TOP_CLEARANCE_PX: float = 20.0     # Minimum gap between Koro's antler tips and KeyEnergyRow
const BOARD_5X5_BOTTOM_GAP_PX: float = 30.0   # 24-36px clearance above BottomDock for enlarged 5x5 board
const BOARD_STD_BOTTOM_GAP_PX: float = 34.0   # Clearance above BottomDock for 3x3 & 4x4 boards
const KORO_LAYOUT_EPSILON_PX: float = 0.5     # Minimum Y/size delta required to restart Koro idle bob tween
const MAX_HUD_LAYOUT_RETRIES: int = 4         # Max deferred frames to wait for HUD control rects to settle

var _koro_metrics: KoroSpriteMetrics = null
var _hud_layout_retries: int = 0

var _koro_idle_tex: Texture2D
var _koro_cheer_tex: Texture2D
var _sound_on_tex: Texture2D
var _sound_off_tex: Texture2D
var _bg_cache: Dictionary = {}
var _ribbon_cache: Dictionary = {}
var _koro_base_y: float = 0.0
var _koro_size_px: float = 240.0
var _koro_is_cheering: bool = false
var _koro_layout_initialized: bool = false
var _koro_tween: Tween
var _koro_jump_tween: Tween
var _layout_dirty: bool = false
var _pending_ending: bool = false
var _pending_planet_map: bool = false
var _advance_gen: int = 0
var cached_hint_path: Array[Vector2i] = []
var is_auto_solving: bool = false


func _load_tex_safe(path: String) -> Texture2D:
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


func _ready() -> void:
	AudioManager.play_bgm("puzzle")
	if ResourceLoader.exists(KORO_METRICS_PATH):
		_koro_metrics = load(KORO_METRICS_PATH) as KoroSpriteMetrics
	if _koro_metrics == null:
		_koro_metrics = KoroSpriteMetrics.new()
	_koro_idle_tex = _load_tex_safe("res://assets/textures/02_characters_props/koro_idle.webp")
	_koro_cheer_tex = _load_tex_safe("res://assets/textures/02_characters_props/koro_celebrate.webp")
	_sound_on_tex = _load_tex_safe("res://assets/textures/02_icon_buttons/btn_icon_sound_on.webp")
	_sound_off_tex = _load_tex_safe("res://assets/textures/02_icon_buttons/btn_icon_sound_off.webp")
	_setup_koro_contact_shadow()

	_on_viewport_resized()
	get_viewport().size_changed.connect(_on_viewport_resized)
	if viewport_container != null:
		viewport_container.resized.connect(_on_viewport_resized)

	board.move_made.connect(_on_move_made)
	board.player_slid.connect(_on_player_slid)
	board.board_solved.connect(_on_board_solved)
	board.board_failed_limit.connect(_on_board_failed)
	board.status_toast.connect(_on_status_toast)
	board.board_layout_changed.connect(_on_board_layout_changed)
	AdService.rewarded_ad_completed.connect(_on_ad_reward_received)
	AdService.rewarded_ad_failed.connect(_on_ad_failed)
	AdService.rewarded_ad_dismissed.connect(_on_ad_dismissed)

	victory_panel.visible = false
	celebration_fx.stop_and_hide()
	guide_overlay.visible = false
	ad_hint_overlay.visible = false

	_start_level(GameState.current_planet_id, GameState.current_level_num, false)
	_request_layout()


func _exit_tree() -> void:
	if AdService != null:
		if AdService.rewarded_ad_completed.is_connected(_on_ad_reward_received):
			AdService.rewarded_ad_completed.disconnect(_on_ad_reward_received)
		if AdService.rewarded_ad_failed.is_connected(_on_ad_failed):
			AdService.rewarded_ad_failed.disconnect(_on_ad_failed)
		if AdService.rewarded_ad_dismissed.is_connected(_on_ad_dismissed):
			AdService.rewarded_ad_dismissed.disconnect(_on_ad_dismissed)


func _setup_koro_contact_shadow() -> void:
	if koro_shadow == null:
		return
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.45, 0.78, 1.0])
	grad.colors = PackedColorArray([
		Color(0.02, 0.05, 0.12, 0.36),
		Color(0.02, 0.05, 0.12, 0.24),
		Color(0.02, 0.05, 0.12, 0.07),
		Color(0.02, 0.05, 0.12, 0.0),
	])
	var gtex := GradientTexture2D.new()
	gtex.width = 128
	gtex.height = 64
	gtex.fill = GradientTexture2D.FILL_RADIAL
	gtex.fill_from = Vector2(0.5, 0.5)
	gtex.fill_to = Vector2(0.5, 0.0)
	gtex.gradient = grad
	koro_shadow.texture = gtex


func _unhandled_input(event: InputEvent) -> void:
	if not is_auto_solving and not victory_panel.visible and not guide_overlay.visible and not ad_hint_overlay.visible:
		board.handle_screen_input(event, camera)


func _on_viewport_resized() -> void:
	var vp := get_viewport()
	ResponsiveUI.apply_safe_and_responsive_margins(safe_margin, vp, 24, 28, 36)
	ResponsiveUI.apply_adaptive_text_rules($HUD, vp)
	_fit_chapter_label_to_ribbon()
	_resize_bottom_hud_buttons(vp)
	_request_layout()
	if victory_panel != null and victory_panel.visible:
		celebration_fx.sync_to_card(victory_card if victory_card.visible else null)


func _on_board_layout_changed() -> void:
	_request_layout()


func _request_layout() -> void:
	if _layout_dirty:
		return
	_layout_dirty = true
	call_deferred("_flush_layout")


func _flush_layout() -> void:
	if not _layout_dirty:
		return
	_layout_dirty = false
	_refresh_board_and_koro_layout()


func _refresh_board_and_koro_layout() -> void:
	if not is_inside_tree() or camera == null or board == null:
		return
	var vp_size := get_viewport().get_visible_rect().size
	if vp_size.x <= 10.0 or vp_size.y <= 10.0:
		return
	var hud_bounds := _get_hud_vertical_bounds(vp_size)
	if not bool(hud_bounds.get("ready", false)):
		if _hud_layout_retries < MAX_HUD_LAYOUT_RETRIES:
			_hud_layout_retries += 1
			var tree := get_tree()
			if tree != null and not tree.process_frame.is_connected(_request_layout):
				tree.process_frame.connect(_request_layout, CONNECT_ONE_SHOT)
			return
	_hud_layout_retries = 0
	_adjust_camera_for_large_board(hud_bounds)
	_position_koro_on_board_rim(hud_bounds)


func _resize_bottom_hud_buttons(vp: Viewport) -> void:
	if vp == null or bottom_bar == null:
		return
	var vp_w := vp.get_visible_rect().size.x
	var side_pad := float(safe_margin.get_theme_constant("margin_left")) + float(safe_margin.get_theme_constant("margin_right"))
	var avail_w := maxf(480.0, vp_w - side_pad - 20.0)
	var sep := clampi(int(round(avail_w * 0.012)), 8, 16)
	bottom_bar.add_theme_constant_override("separation", sep)
	var btn_sz := clampf(floor((avail_w - float(sep * 4)) / 5.0), 116.0, 188.0)
	for b in [guide_btn, hint_btn, auto_solve_btn, undo_btn, reset_btn]:
		if b != null:
			b.custom_minimum_size = Vector2(btn_sz, btn_sz)


func _sync_subviewport_size(vp_size: Vector2) -> void:
	if sub_viewport == null:
		return
	# When SubViewportContainer.stretch is enabled, Godot manages SubViewport.size automatically.
	if viewport_container != null and viewport_container.stretch:
		return
	var target_sz := Vector2i(
		maxi(1, int(round(vp_size.x))),
		maxi(1, int(round(vp_size.y)))
	)
	if viewport_container != null and viewport_container.size.x > 10.0 and viewport_container.size.y > 10.0:
		target_sz = Vector2i(
			maxi(1, int(round(viewport_container.size.x))),
			maxi(1, int(round(viewport_container.size.y)))
		)
	if sub_viewport.size != target_sz:
		sub_viewport.size = target_sz


func _get_hud_vertical_bounds(vp_size: Vector2) -> Dictionary:
	var top_pad := float(safe_margin.get_theme_constant("margin_top")) if safe_margin != null else 0.0
	var bottom_pad := float(safe_margin.get_theme_constant("margin_bottom")) if safe_margin != null else 0.0

	var key_ready := key_energy_row != null and key_energy_row.size.y > 0.0
	var dock_ready := bottom_dock != null and bottom_dock.size.y > 0.0
	if key_ready and dock_ready:
		var live_key_bottom := key_energy_row.get_global_rect().end.y
		var live_dock_top := bottom_dock.get_global_rect().position.y
		if live_key_bottom > top_pad and live_dock_top > live_key_bottom and live_dock_top <= vp_size.y:
			return {
				"ready": true,
				"key_row_bottom": live_key_bottom,
				"bottom_dock_top": live_dock_top,
			}

	var est_key_bottom := top_pad
	if header_banner != null:
		est_key_bottom += maxf(header_banner.size.y, header_banner.custom_minimum_size.y)
	if key_energy_row != null:
		est_key_bottom += maxf(key_energy_row.size.y, key_energy_row.custom_minimum_size.y)
	var est_dock_h := 0.0
	if bottom_dock != null:
		est_dock_h = maxf(bottom_dock.size.y, bottom_dock.custom_minimum_size.y)
	elif guide_btn != null:
		est_dock_h = maxf(guide_btn.size.y, guide_btn.custom_minimum_size.y)
	return {
		"ready": false,
		"key_row_bottom": est_key_bottom,
		"bottom_dock_top": maxf(est_key_bottom + 1.0, vp_size.y - bottom_pad - est_dock_h),
	}


func _get_desired_koro_size(vp_size: Vector2) -> float:
	var ref_w := minf(vp_size.x, ResponsiveUI.MAX_TABLET_CONTENT_WIDTH)
	return clampf(ref_w * 0.275, 196.0, 268.0)


func _apply_camera_rig(dist: float, look_z: float) -> void:
	camera.position = Vector3(0.0, dist * 0.87, look_z + dist * 0.49)
	camera.look_at(Vector3(0.0, 0.0, look_z), Vector3.UP)


func _position_koro_on_board_rim(hud_bounds: Dictionary = {}) -> void:
	if koro_anchor == null or koro_sprite == null or camera == null or board == null:
		return
	var vp_size := get_viewport().get_visible_rect().size
	if vp_size.x <= 10.0 or vp_size.y <= 10.0:
		return
	_sync_subviewport_size(vp_size)
	if _koro_metrics == null:
		_koro_metrics = KoroSpriteMetrics.new()

	# 1. Dynamically project exact board top-rim center & inner edge from 3D world to screen space
	var rim_screen := _project_world_to_hud(board.get_top_rim_world_pos())
	var inner_top_screen := _project_world_to_hud(board.get_top_inner_world_pos())
	var board_center_x := rim_screen.x
	var board_top_rim_y := rim_screen.y

	var prev_size_px := _koro_size_px
	var prev_base_y := _koro_base_y
	var is_jumping := _koro_jump_tween != null and _koro_jump_tween.is_running()

	# 2. Verify vertical headroom below KeyEnergyRow so Koro's antlers never overlap the key bar
	var bounds := hud_bounds if not hud_bounds.is_empty() else _get_hud_vertical_bounds(vp_size)
	var key_row_bottom := float(bounds["key_row_bottom"])
	var desired_sz := _get_desired_koro_size(vp_size)
	var visible_ratio := 1.0 - _koro_metrics.bottom_pad_ratio - _koro_metrics.top_pad_ratio
	var avail_headroom := maxf(120.0, board_top_rim_y - (key_row_bottom + KORO_TOP_CLEARANCE_PX + KORO_BOUNCE_PX))
	var max_fit_sz := avail_headroom / maxf(0.5, visible_ratio)
	_koro_size_px = clampf(minf(desired_sz, max_fit_sz), 148.0, desired_sz)

	# 3. Anchor KoroRimAnchor at (board_center_x, board_top_rim_y)
	koro_anchor.position = Vector2(board_center_x, board_top_rim_y)

	# Positive Y offset compensates transparent bottom margin so feet rest firmly ON the rim face,
	# while staying strictly above row-1 tiles (inner_top_screen.y).
	var rim_half_band := maxf(6.0, inner_top_screen.y - board_top_rim_y)
	var foot_plant_px := clampf(KORO_FOOT_PLANT_PX, 1.5, rim_half_band * 0.25)

	# 4. Soft elliptical contact shadow (alpha ~0.35) directly under Koro's two feet on the top rim
	if koro_shadow != null:
		var shadow_w := _koro_size_px * 0.44
		var shadow_h := _koro_size_px * 0.115
		koro_shadow.size = Vector2(shadow_w, shadow_h)
		koro_shadow.pivot_offset = Vector2(shadow_w * 0.5, shadow_h * 0.5)
		koro_shadow.position = Vector2(-shadow_w * 0.5, -shadow_h * 0.48 + foot_plant_px)

	# 5. Bottom-center pivot at the midpoint of Koro's two feet
	var feet_x_ratio := _koro_metrics.feet_x_cheer if _koro_is_cheering else _koro_metrics.feet_x_idle
	koro_sprite.size = Vector2(_koro_size_px, _koro_size_px)
	koro_sprite.pivot_offset = Vector2(_koro_size_px * feet_x_ratio, _koro_size_px * (1.0 - _koro_metrics.bottom_pad_ratio))
	_koro_base_y = -_koro_size_px * (1.0 - _koro_metrics.bottom_pad_ratio) + foot_plant_px

	if is_jumping:
		return

	var layout_changed := (
		not _koro_layout_initialized
		or absf(_koro_base_y - prev_base_y) > KORO_LAYOUT_EPSILON_PX
		or absf(_koro_size_px - prev_size_px) > KORO_LAYOUT_EPSILON_PX
	)
	_koro_layout_initialized = true
	koro_sprite.position.x = -_koro_size_px * feet_x_ratio

	if _koro_is_cheering or not koro_anchor.visible:
		koro_sprite.position.y = _koro_base_y
		koro_sprite.scale = Vector2.ONE
		if koro_shadow != null:
			koro_shadow.scale = Vector2.ONE
			koro_shadow.modulate = Color(1.0, 1.0, 1.0, 1.0)
	elif layout_changed or _koro_tween == null or not _koro_tween.is_running():
		_start_koro_idle_bob()


func _adjust_camera_for_large_board(hud_bounds: Dictionary = {}) -> void:
	var vp_size := get_viewport().get_visible_rect().size
	if vp_size.x <= 10.0 or vp_size.y <= 10.0:
		return
	_sync_subviewport_size(vp_size)
	if _koro_metrics == null:
		_koro_metrics = KoroSpriteMetrics.new()

	var aspect := vp_size.x / maxf(1.0, vp_size.y)
	var tan_half_v := tan(deg_to_rad(camera.fov * 0.5))
	var bounds := hud_bounds if not hud_bounds.is_empty() else _get_hud_vertical_bounds(vp_size)
	var key_row_bottom := float(bounds["key_row_bottom"])
	var bottom_dock_top := float(bounds["bottom_dock_top"])

	var desired_koro_sz := _get_desired_koro_size(vp_size)
	var visible_koro_h := desired_koro_sz * (1.0 - _koro_metrics.bottom_pad_ratio - _koro_metrics.top_pad_ratio)
	var min_top_rim_y := key_row_bottom + KORO_TOP_CLEARANCE_PX + KORO_BOUNCE_PX + visible_koro_h

	if board.grid_size >= 5:
		# 5x5 boards (Ch.5 Tho, Ch.6 Trai Dat, Challenge 5x5):
		# Expand board edge-to-edge (~96-98% width on phones with 6-10px safe margins),
		# capped cleanly on tablets via ResponsiveUI.MAX_TABLET_CONTENT_WIDTH so it never overflows vertically.
		var side_margin_px := clampf(vp_size.x * 0.0085, 6.0, 10.0)
		var tablet_max_w := ResponsiveUI.MAX_TABLET_CONTENT_WIDTH * 1.152  # ~1060px max on wide tablets
		var target_board_w := minf(vp_size.x - side_margin_px * 2.0, tablet_max_w)
		var max_board_bottom_y := bottom_dock_top - BOARD_5X5_BOTTOM_GAP_PX
		var avail_board_h := maxf(320.0, max_board_bottom_y - min_top_rim_y)

		var metrics := board.get_frame_metrics()
		var half_w := float(metrics["outer_half_x"])
		var fill_ratio := clampf(target_board_w / vp_size.x, 0.45, 0.99)
		var dist := maxf(11.5, (half_w / fill_ratio) / maxf(0.05, tan_half_v * aspect))
		var look_z := board.global_position.z - 0.55

		var p_left_w := board.get_frame_widest_left_world_pos()
		var p_right_w := board.get_frame_widest_right_world_pos()
		var p_rim_w := board.get_top_rim_world_pos()
		var p_bot_w := board.get_bottom_outer_world_pos()
		var rim_to_bot_z := maxf(1.0, p_bot_w.z - p_rim_w.z)

		for _iter in range(4):
			_apply_camera_rig(dist, look_z)
			var cur_w := absf(_project_world_to_hud(p_right_w).x - _project_world_to_hud(p_left_w).x)
			var cur_rim_y := _project_world_to_hud(p_rim_w).y
			var cur_bot_y := _project_world_to_hud(p_bot_w).y
			var cur_h := maxf(1.0, cur_bot_y - cur_rim_y)

			var scale_h := cur_w / maxf(1.0, target_board_w)
			var scale_v := cur_h / avail_board_h
			dist = maxf(10.5, dist * maxf(scale_h, scale_v))

			_apply_camera_rig(dist, look_z)
			cur_rim_y = _project_world_to_hud(p_rim_w).y
			cur_bot_y = _project_world_to_hud(p_bot_w).y
			cur_h = maxf(1.0, cur_bot_y - cur_rim_y)

			# Vertically balance the (Koro + 5x5 board) composition between KeyEnergyRow and BottomDock
			# while strictly honoring bottom clearance (>= 30px) and Koro top headroom.
			var extra_v := maxf(0.0, avail_board_h - cur_h)
			var desired_bot_y := minf(max_board_bottom_y, min_top_rim_y + cur_h + extra_v * 0.58)
			var px_per_z := maxf(10.0, cur_h / rim_to_bot_z)
			look_z -= (desired_bot_y - cur_bot_y) / px_per_z

		_apply_camera_rig(dist, look_z)
		return

	# Keep existing clean proportions for 3x3 & 4x4 boards, with safe top/bottom clearance check
	var half_board_w := (Board3D.BOARD_WORLD_SPAN + 2.0) * 0.5
	var dist_horiz := (half_board_w / 0.88) / maxf(0.05, tan_half_v * aspect)
	var base_dist := maxf(19.6, dist_horiz)
	var look_z_std := -0.35
	camera.position = Vector3(0.0, base_dist * 0.87, base_dist * 0.49)
	camera.look_at(Vector3(0.0, 0.0, look_z_std), Vector3.UP)

	var p_rim_std := board.get_top_rim_world_pos()
	var p_bot_std := board.get_bottom_outer_world_pos()
	var max_bot_std := bottom_dock_top - BOARD_STD_BOTTOM_GAP_PX
	var avail_std_h := maxf(280.0, max_bot_std - min_top_rim_y)
	var rim_to_bot_std := maxf(1.0, p_bot_std.z - p_rim_std.z)

	for _std_iter in range(3):
		var rim_y := _project_world_to_hud(p_rim_std).y
		var bot_y := _project_world_to_hud(p_bot_std).y
		var board_h := maxf(1.0, bot_y - rim_y)
		if board_h > avail_std_h:
			base_dist *= (board_h / avail_std_h)
			_apply_camera_rig(base_dist, look_z_std)
			rim_y = _project_world_to_hud(p_rim_std).y
			bot_y = _project_world_to_hud(p_bot_std).y
			board_h = maxf(1.0, bot_y - rim_y)
		if rim_y < min_top_rim_y or bot_y > max_bot_std:
			var px_per_z_std := maxf(10.0, board_h / rim_to_bot_std)
			var target_bot := clampf(bot_y, min_top_rim_y + board_h, max_bot_std)
			look_z_std -= (target_bot - bot_y) / px_per_z_std
			_apply_camera_rig(base_dist, look_z_std)
		else:
			break


func _start_level(planet_id: String, level_num: int, animate: bool) -> void:
	_advance_gen += 1
	is_auto_solving = false
	cached_hint_path.clear()
	_set_action_buttons_disabled(false)
	GameState.current_planet_id = planet_id
	GameState.current_level_num = level_num
	victory_panel.visible = false
	victory_card.visible = true
	celebration_fx.stop_and_hide()
	ad_hint_overlay.visible = false
	_pending_ending = false
	_pending_planet_map = false

	_koro_is_cheering = false
	_koro_layout_initialized = false
	if _koro_jump_tween != null and _koro_jump_tween.is_running():
		_koro_jump_tween.kill()
	koro_anchor.visible = true
	koro_sprite.visible = true
	koro_sprite.texture = _koro_idle_tex
	var meta := GameState.get_planet_meta(planet_id)

	# Planet name ONLY (big curved ribbon title, no chapter/level numbers)
	chapter_label.set("text", str(meta["name"]).to_upper())
	mechanic_label.text = ""
	_apply_planet_hud_theme(meta)
	_update_key_energy_bar(planet_id)
	_refresh_hint_button()
	_refresh_sound_button()

	var bg_path: String = str(meta.get("bg_texture", "res://assets/textures/01_backdrops/bg_planet_kim.webp"))
	if not _bg_cache.has(bg_path):
		var bg_tex := _load_tex_safe(bg_path)
		if bg_tex != null:
			_bg_cache.clear()
			_bg_cache[bg_path] = bg_tex
	if _bg_cache.has(bg_path):
		bg_rect.texture = _bg_cache[bg_path]

	var lvl_data := GameState.get_level_data(planet_id, level_num)
	board.load_level(planet_id, lvl_data, animate)
	_request_layout()

	var guide_key := _get_chapter_guide_key(planet_id)
	if not GameState.has_seen_guide(guide_key):
		if GameState.get_difficulty() != GameState.DIFFICULTY_EASY or not GameState.has_seen_guide(planet_id):
			_open_guide(planet_id)


var _current_ribbon_anchors: Array = [0.16, 0.30, 0.84, 0.70]
var _current_ribbon_arch: float = 0.18


func _apply_planet_hud_theme(meta: Dictionary) -> void:
	var accent: Color = meta.get("accent", Color(1.0, 0.84, 0.28))

	# Swap per-chapter ornate ribbon + adapt curved bold text color, outline, arch, and safe anchor rect
	var ribbon_path: String = str(meta.get("ribbon_texture", "res://assets/textures/03_chapter_ribbons/ribbon_ch1_kim.webp"))
	if not _ribbon_cache.has(ribbon_path):
		var rtex := _load_tex_safe(ribbon_path)
		if rtex != null:
			_ribbon_cache.clear()
			_ribbon_cache[ribbon_path] = rtex
	if _ribbon_cache.has(ribbon_path):
		header_banner.texture = _ribbon_cache[ribbon_path]

	var anchors: Array = meta.get("ribbon_safe_anchors", [0.16, 0.30, 0.84, 0.70])
	if anchors.size() == 4:
		_current_ribbon_anchors = anchors
	_current_ribbon_arch = float(meta.get("ribbon_arch_ratio", 0.18))

	var txt_col: Color = meta.get("ribbon_text_color", Color(1.0, 0.96, 0.76, 1.0))
	var out_col: Color = meta.get("ribbon_outline_color", Color(0.06, 0.13, 0.20, 1.0))
	var out_sz: int = int(meta.get("ribbon_outline_size", 12))
	chapter_label.set("font_color", txt_col)
	chapter_label.set("outline_color", out_col)
	chapter_label.set("outline_size", out_sz)
	_fit_chapter_label_to_ribbon()
	call_deferred("_fit_chapter_label_to_ribbon")

	var fill_sb := key_progress_bar.get_theme_stylebox("fill")
	if fill_sb is StyleBoxFlat:
		var dup_fill := fill_sb.duplicate() as StyleBoxFlat
		dup_fill.bg_color = accent
		key_progress_bar.add_theme_stylebox_override("fill", dup_fill)
	var dock_sb := bottom_dock.get_theme_stylebox("panel")
	if dock_sb is StyleBoxFlat:
		var dup_dock := dock_sb.duplicate() as StyleBoxFlat
		dup_dock.border_color = Color(accent.r, accent.g, accent.b, 0.82)
		bottom_dock.add_theme_stylebox_override("panel", dup_dock)


func _fit_chapter_label_to_ribbon() -> void:
	var vp_w := get_viewport().get_visible_rect().size.x
	var content_w := minf(vp_w - 48.0, ResponsiveUI.MAX_TABLET_CONTENT_WIDTH)
	var banner_w := maxf(360.0, content_w - 192.0)
	var banner_h := maxf(236.0, header_banner.custom_minimum_size.y)
	ResponsiveUI.fit_curved_ribbon_label(
		header_banner,
		chapter_label,
		_current_ribbon_anchors,
		56,
		26,
		_current_ribbon_arch,
		Vector2(banner_w, banner_h)
	)


func _update_key_energy_bar(planet_id: String) -> void:
	var target_ratio := GameState.get_planet_key_energy_ratio(planet_id) * 100.0
	create_tween().tween_property(key_progress_bar, "value", target_ratio, 0.45).set_trans(Tween.TRANS_CUBIC)


func _refresh_hint_button() -> void:
	var left := GameState.get_hints_remaining()
	hint_btn.text = ""
	hint_count_label.text = str(left) if left > 0 else "+3"


const HUD_BUTTON_GUIDES: Dictionary = {
	"hud_hint": {
		"title": "NÚT GỢI Ý",
		"body": "[color=#FFE699][b]Gợi ý bước tiếp theo:[/b][/color]\nLàm sáng khối số nên trượt tiếp theo để đưa bàn cờ về đích.\n\n[color=#80E8FF]Nhấn thêm 1 lần nữa để dùng ngay![/color]",
	},
	"hud_auto_solve": {
		"title": "NÚT TỰ GIẢI",
		"body": "[color=#FFE699][b]Tự động giải màn:[/b][/color]\nKoro sẽ tự trượt từng khối một cho đến khi hoàn thành bàn cờ.\n\n[color=#80E8FF]Nhấn thêm 1 lần nữa để bắt đầu![/color]",
	},
	"hud_undo": {
		"title": "NÚT HOÀN TÁC",
		"body": "[color=#FFE699][b]Lùi lại 1 bước:[/b][/color]\nĐưa khối số quay về vị trí ngay trước đó nếu bạn trượt nhầm.\n\n[color=#80E8FF]Nhấn thêm 1 lần nữa để hoàn tác![/color]",
	},
	"hud_reset": {
		"title": "NÚT LÀM LẠI",
		"body": "[color=#FFE699][b]Chơi lại từ đầu:[/b][/color]\nSắp xếp lại bàn cờ về trạng thái ban đầu của màn hiện tại.\n\n[color=#80E8FF]Nhấn thêm 1 lần nữa để làm lại![/color]",
	},
}


func _get_chapter_guide_key(planet_id: String) -> String:
	return "%s_%s" % [planet_id, GameState.get_difficulty()]


func _open_guide(planet_id: String) -> void:
	var guide := GameState.get_chapter_guide(planet_id)
	guide_title.text = str(guide.get("title", "HƯỚNG DẪN"))
	guide_body.text = str(guide.get("body", ""))
	close_guide_btn.text = "ĐÃ HIỂU, BẮT ĐẦU!"
	guide_overlay.visible = true
	GameState.mark_guide_seen(_get_chapter_guide_key(planet_id))


func _show_hud_guide_if_first_time(guide_key: String) -> bool:
	if GameState.has_seen_guide(guide_key):
		return false
	var info: Dictionary = HUD_BUTTON_GUIDES.get(guide_key, {})
	if info.is_empty():
		return false
	guide_title.text = str(info["title"])
	guide_body.text = str(info["body"])
	close_guide_btn.text = "ĐÃ HIỂU!"
	guide_overlay.visible = true
	GameState.mark_guide_seen(guide_key)
	return true


func _start_koro_idle_bob() -> void:
	if koro_sprite == null:
		return
	if _koro_tween and _koro_tween.is_running():
		_koro_tween.kill()
	koro_sprite.position.y = _koro_base_y
	koro_sprite.scale = Vector2.ONE
	if koro_shadow != null:
		koro_shadow.scale = Vector2.ONE
		koro_shadow.modulate.a = 1.0
	# Strictly upward bounce from board_top_rim_y (never dips down onto row-1 tiles)
	_koro_tween = create_tween().set_loops()
	_koro_tween.tween_property(koro_sprite, "position:y", _koro_base_y - KORO_BOUNCE_PX, 1.05).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_koro_tween.parallel().tween_property(koro_sprite, "scale", Vector2(0.985, 1.022), 1.05).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if koro_shadow != null:
		_koro_tween.parallel().tween_property(koro_shadow, "scale", Vector2(0.88, 0.88), 1.05).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_koro_tween.parallel().tween_property(koro_shadow, "modulate:a", 0.72, 1.05).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_koro_tween.tween_property(koro_sprite, "position:y", _koro_base_y, 1.05).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_koro_tween.parallel().tween_property(koro_sprite, "scale", Vector2.ONE, 1.05).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if koro_shadow != null:
		_koro_tween.parallel().tween_property(koro_shadow, "scale", Vector2.ONE, 1.05).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_koro_tween.parallel().tween_property(koro_shadow, "modulate:a", 1.0, 1.05).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _on_move_made(_moves: int, remaining_limit: int) -> void:
	if remaining_limit >= 0 and not is_auto_solving:
		mechanic_label.text = "Còn %d lượt trước khi dung nham tràn!" % remaining_limit


func _on_player_slid(tile_pos: Vector2i, chain_len: int) -> void:
	if not cached_hint_path.is_empty():
		if chain_len == 1 and cached_hint_path[0] == tile_pos:
			cached_hint_path.pop_front()
		else:
			cached_hint_path.clear()


func _on_status_toast(msg: String) -> void:
	mechanic_label.text = msg


func _on_board_solved(moves: int) -> void:
	is_auto_solving = false
	board.is_auto_solving = false
	cached_hint_path.clear()
	_set_action_buttons_disabled(false)

	var result := GameState.complete_level(GameState.current_planet_id, GameState.current_level_num)
	var meta := GameState.get_planet_meta(GameState.current_planet_id)
	_update_key_energy_bar(GameState.current_planet_id)
	_refresh_hint_button()

	var is_ending := bool(result["triggered_ending"])
	var is_planet_finished := bool(result["is_planet_finished"])
	var accent: Color = meta.get("accent", Color(1.0, 0.86, 0.38))
	AudioManager.play_sfx("star", 1.16, -3.0)

	# Normal level clear (not chapter finale): Koro leaps off the board rim & blooms big at screen center, then auto-advances!
	if not is_planet_finished and not is_ending:
		_play_quick_level_celebration_and_advance(accent)
		return

	_koro_is_cheering = true
	koro_sprite.texture = _koro_cheer_tex
	if _koro_tween and _koro_tween.is_running():
		_koro_tween.kill()
	if _koro_jump_tween and _koro_jump_tween.is_running():
		_koro_jump_tween.kill()
	_position_koro_on_board_rim()
	_koro_jump_tween = create_tween()
	_koro_jump_tween.tween_property(koro_sprite, "position:y", _koro_base_y - 54.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if koro_shadow != null:
		_koro_jump_tween.parallel().tween_property(koro_shadow, "scale", Vector2(0.68, 0.68), 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_koro_jump_tween.parallel().tween_property(koro_shadow, "modulate:a", 0.45, 0.22)
	_koro_jump_tween.tween_property(koro_sprite, "position:y", _koro_base_y, 0.28).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	if koro_shadow != null:
		_koro_jump_tween.parallel().tween_property(koro_shadow, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		_koro_jump_tween.parallel().tween_property(koro_shadow, "modulate:a", 1.0, 0.28)
	_koro_jump_tween.finished.connect(_request_layout)

	if is_ending:
		victory_title.set("text", "HỒI SINH!")
	else:
		victory_title.set("text", "CHIẾN THẮNG!")
	ResponsiveUI.fit_curved_ribbon_label(victory_ribbon, victory_title, [0.16, 0.26, 0.84, 0.64], 54, 26, 0.20, Vector2(636.0, 196.0))
	victory_stats.visible = false
	victory_stats.text = ""

	if is_ending:
		AudioManager.play_sfx("key", 1.0, -1.0)
		key_reward_box.visible = true
		key_reward_label.text = "Nhận " + str(meta["key_name"]) + "!"
		next_btn.text = "HỒI SINH HÀNH TINH BĂNG ▶"
		_pending_ending = true
	else:
		AudioManager.play_sfx("key", 1.0, -1.0)
		key_reward_box.visible = true
		key_reward_label.text = "Nhận " + str(meta["key_name"]) + "!"
		next_btn.text = "ĐI TỚI HÀNH TINH KẾ TIẾP ▶"
		_pending_planet_map = true

	victory_panel.color = Color(0.02, 0.04, 0.09, 0.76)
	victory_card.visible = true
	victory_panel.visible = true
	call_deferred("_fit_victory_title")
	victory_panel.modulate.a = 0.0
	victory_card.pivot_offset = victory_card.size * 0.5
	victory_card.scale = Vector2(0.86, 0.86)
	var popup_tw := create_tween().set_parallel(true)
	popup_tw.tween_property(victory_panel, "modulate:a", 1.0, 0.24)
	popup_tw.tween_property(victory_card, "scale", Vector2.ONE, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	var planet_sprite_path: String = str(meta.get("planet_sprite", ""))
	call_deferred("_play_victory_celebration_overlay", true, is_ending, planet_sprite_path, accent)


func _project_world_to_hud(world_pos: Vector3) -> Vector2:
	var hud_pos := camera.unproject_position(world_pos)
	var sub_vp := camera.get_viewport()
	if sub_vp != null:
		var container := sub_vp.get_parent() as Control
		if container != null and sub_vp.size.x > 0 and sub_vp.size.y > 0:
			hud_pos = container.global_position + Vector2(
				hud_pos.x * (container.size.x / float(sub_vp.size.x)),
				hud_pos.y * (container.size.y / float(sub_vp.size.y))
			)
	return hud_pos


func _play_quick_level_celebration_and_advance(accent: Color) -> void:
	_advance_gen += 1
	var my_gen := _advance_gen
	_set_action_buttons_disabled(true)

	if _koro_tween and _koro_tween.is_running():
		_koro_tween.kill()

	# Read exact 2D Koro visual center & on-screen size on the board rim for a seamless takeoff leap
	var koro_rect := koro_sprite.get_global_rect()
	var start_screen_pos := koro_rect.get_center()
	var vp_w := maxf(get_viewport().get_visible_rect().size.x, 720.0)
	var target_koro_sz := minf(680.0, vp_w * 0.66)
	var start_px := clampf(koro_rect.size.y, 120.0, 300.0)
	var start_scale := clampf(start_px / maxf(1.0, target_koro_sz), 0.18, 0.50)

	# Hide anchored Koro + contact shadow the exact instant celebrating Koro leaps off the rim
	koro_anchor.visible = false

	victory_card.visible = false
	victory_panel.color = Color(0.02, 0.04, 0.09, 0.42)
	victory_panel.modulate.a = 0.0
	victory_panel.visible = true
	create_tween().tween_property(victory_panel, "modulate:a", 1.0, 0.22)

	celebration_fx.play_level_clear_jump(start_screen_pos, start_scale, accent)

	await get_tree().create_timer(1.42).timeout
	if not is_inside_tree() or my_gen != _advance_gen:
		return

	var fade_tw := create_tween()
	fade_tw.tween_property(victory_panel, "modulate:a", 0.0, 0.22)
	await fade_tw.finished
	if not is_inside_tree() or my_gen != _advance_gen:
		return

	celebration_fx.stop_and_hide()
	victory_panel.visible = false
	victory_panel.modulate.a = 1.0
	victory_card.visible = true
	koro_anchor.visible = true
	koro_sprite.visible = true

	var next_lv := GameState.current_level_num + 1
	var total := GameState.get_total_levels(GameState.current_planet_id)
	if next_lv <= total:
		_start_level(GameState.current_planet_id, next_lv, true)
	else:
		var cur_idx := GameState.PLANET_ORDER.find(GameState.current_planet_id)
		if cur_idx >= 0 and cur_idx + 1 < GameState.PLANET_ORDER.size():
			_start_level(GameState.PLANET_ORDER[cur_idx + 1], 1, true)
		else:
			SceneTransition.change_scene("res://scenes/ending/ending_revive.tscn")


func _play_victory_celebration_overlay(is_planet_clear: bool, is_ending: bool, planet_sprite_path: String, accent: Color) -> void:
	if not is_inside_tree() or not victory_panel.visible:
		return
	victory_card.pivot_offset = victory_card.size * 0.5
	if is_planet_clear:
		var planet_tex: Texture2D = load(planet_sprite_path) if ResourceLoader.exists(planet_sprite_path) else null
		celebration_fx.play_planet_clear(victory_card, planet_tex, accent, is_ending)
	else:
		celebration_fx.play_level_clear(victory_card, accent)


func _fit_victory_title() -> void:
	ResponsiveUI.apply_adaptive_text_rules(victory_panel, get_viewport())
	ResponsiveUI.fit_curved_ribbon_label(victory_ribbon, victory_title, [0.16, 0.26, 0.84, 0.64], 54, 26, 0.20, Vector2(636.0, 196.0))


func _on_board_failed() -> void:
	if is_auto_solving:
		return
	cached_hint_path.clear()
	celebration_fx.stop_and_hide()
	victory_panel.color = Color(0.02, 0.04, 0.09, 0.76)
	victory_card.visible = true
	victory_card.scale = Vector2.ONE
	victory_title.set("text", "HẾT LƯỢT ĐI!")
	ResponsiveUI.fit_curved_ribbon_label(victory_ribbon, victory_title, [0.16, 0.26, 0.84, 0.64], 54, 26, 0.20, Vector2(636.0, 196.0))
	victory_stats.text = "Dung nham quá nhiệt — thử lại nhé!"
	key_reward_box.visible = false
	next_btn.text = "CHƠI LẠI"
	victory_panel.visible = true
	call_deferred("_fit_victory_title")


func _on_hint_pressed() -> void:
	if is_auto_solving or not board.input_enabled:
		return
	if _show_hud_guide_if_first_time("hud_hint"):
		return
	if GameState.get_hints_remaining() <= 0:
		ad_hint_overlay.visible = true
		return
	if cached_hint_path.is_empty():
		cached_hint_path = board.compute_solution_path()
	if not cached_hint_path.is_empty() and board.highlight_tile_at(cached_hint_path[0], true):
		GameState.consume_hint()
		_refresh_hint_button()


func _set_action_buttons_disabled(disabled: bool) -> void:
	hint_btn.disabled = disabled
	auto_solve_btn.disabled = disabled
	undo_btn.disabled = disabled
	reset_btn.disabled = disabled


func _on_auto_solve_pressed() -> void:
	if is_auto_solving or not board.input_enabled:
		return
	if _show_hud_guide_if_first_time("hud_auto_solve"):
		return
	start_auto_solve()


func start_auto_solve() -> void:
	if is_auto_solving or not board.input_enabled:
		return
	is_auto_solving = true
	board.is_auto_solving = true
	board.input_enabled = false
	cached_hint_path.clear()
	_set_action_buttons_disabled(true)

	var path: Array[Vector2i] = board.compute_solution_path()
	if path.is_empty():
		is_auto_solving = false
		board.is_auto_solving = false
		board.input_enabled = true
		_set_action_buttons_disabled(false)
		return

	var slide_dur := 0.11 if board.grid_size >= 5 else 0.15
	for i in range(path.size()):
		if not is_inside_tree() or not is_auto_solving:
			return
		var pitch := clampf(0.95 + float(i) * 0.015, 0.95, 1.55)
		await board.execute_auto_slide_step(path[i], slide_dur, pitch)
		if not is_inside_tree() or not is_auto_solving:
			return

	is_auto_solving = false
	board.is_auto_solving = false
	if is_inside_tree():
		board.finish_auto_solve_victory()


func _on_watch_ad_btn_pressed() -> void:
	AdService.request_rewarded_hints()


func _on_ad_reward_received(reward_hints: int) -> void:
	ad_hint_overlay.visible = false
	_refresh_hint_button()
	mechanic_label.text = "Đã nhận thêm +%d lượt Gợi ý!" % reward_hints


func _on_ad_failed(reason: String) -> void:
	ad_hint_overlay.visible = false
	if reason == "timeout":
		mechanic_label.text = "Quảng cáo phản hồi quá lâu, vui lòng thử lại!"
	else:
		mechanic_label.text = "Không tải được quảng cáo, vui lòng thử lại sau!"


func _on_ad_dismissed() -> void:
	ad_hint_overlay.visible = false
	mechanic_label.text = "Bạn cần xem hết quảng cáo để nhận lượt Gợi ý."


func _on_close_ad_modal_pressed() -> void:
	ad_hint_overlay.visible = false


func _on_guide_btn_pressed() -> void:
	_open_guide(GameState.current_planet_id)


func _on_close_guide_pressed() -> void:
	guide_overlay.visible = false


func _on_reset_pressed() -> void:
	if is_auto_solving or not board.input_enabled:
		return
	if _show_hud_guide_if_first_time("hud_reset"):
		return
	cached_hint_path.clear()
	_start_level(GameState.current_planet_id, GameState.current_level_num, true)


func _on_map_pressed() -> void:
	_advance_gen += 1
	is_auto_solving = false
	board.is_auto_solving = false
	cached_hint_path.clear()
	celebration_fx.stop_and_hide()
	SceneTransition.change_scene("res://scenes/map/planet_map_3d.tscn")


func _on_next_btn_pressed() -> void:
	celebration_fx.stop_and_hide()
	if _pending_ending:
		SceneTransition.change_scene("res://scenes/ending/ending_revive.tscn")
	elif _pending_planet_map:
		var cur_idx := GameState.PLANET_ORDER.find(GameState.current_planet_id)
		if cur_idx >= 0 and cur_idx + 1 < GameState.PLANET_ORDER.size():
			var next_planet := GameState.PLANET_ORDER[cur_idx + 1]
			_start_level(next_planet, 1, true)
		else:
			SceneTransition.change_scene("res://scenes/ending/ending_revive.tscn")
	elif victory_title.text == "HẾT LƯỢT ĐI!":
		_start_level(GameState.current_planet_id, GameState.current_level_num, true)
	else:
		var next_lv := GameState.current_level_num + 1
		var total := GameState.get_total_levels(GameState.current_planet_id)
		if next_lv <= total:
			_start_level(GameState.current_planet_id, next_lv, true)
		else:
			var cur_idx := GameState.PLANET_ORDER.find(GameState.current_planet_id)
			if cur_idx >= 0 and cur_idx + 1 < GameState.PLANET_ORDER.size():
				_start_level(GameState.PLANET_ORDER[cur_idx + 1], 1, true)
			else:
				SceneTransition.change_scene("res://scenes/ending/ending_revive.tscn")


func _on_undo_pressed() -> void:
	if is_auto_solving:
		return
	if _show_hud_guide_if_first_time("hud_undo"):
		return
	if board.undo_last_move():
		cached_hint_path.clear()


func _refresh_sound_button() -> void:
	var tex: Texture2D = _sound_off_tex if AudioManager.audio_muted else _sound_on_tex
	if tex == null:
		return
	var normal_sb := StyleBoxTexture.new()
	normal_sb.texture = tex
	var pressed_sb := StyleBoxTexture.new()
	pressed_sb.texture = tex
	pressed_sb.modulate_color = Color(0.84, 0.78, 0.68, 1.0)
	sound_btn.text = ""
	sound_btn.add_theme_stylebox_override("normal", normal_sb)
	sound_btn.add_theme_stylebox_override("hover", normal_sb)
	sound_btn.add_theme_stylebox_override("pressed", pressed_sb)


func _on_sound_btn_pressed() -> void:
	AudioManager.toggle_mute()
	_refresh_sound_button()
