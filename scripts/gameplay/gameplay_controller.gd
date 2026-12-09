extends Control

@onready var bg_rect: TextureRect = $BgRect
@onready var camera: Camera3D = $ViewportContainer/SubViewport/World3D/Camera3D
@onready var board: Board3D = $ViewportContainer/SubViewport/World3D/Board3D
@onready var koro_sprite: Sprite3D = $ViewportContainer/SubViewport/World3D/KoroSprite3D

@onready var safe_margin: MarginContainer = $HUD/SafeMargin
@onready var header_banner: TextureRect = $HUD/SafeMargin/RootVBox/TopRow/HeaderBanner
@onready var chapter_label: Control = $HUD/SafeMargin/RootVBox/TopRow/HeaderBanner/ChapterLabel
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

var _koro_idle_tex: Texture2D
var _koro_cheer_tex: Texture2D
var _sound_on_tex: Texture2D
var _sound_off_tex: Texture2D
var _bg_cache: Dictionary = {}
var _ribbon_cache: Dictionary = {}
var _koro_base_pos: Vector3
var _koro_tween: Tween
var _pending_ending: bool = false
var _pending_planet_map: bool = false
var _advance_gen: int = 0
var cached_hint_path: Array[Vector2i] = []
var is_auto_solving: bool = false


func _ready() -> void:
	AudioManager.play_bgm("puzzle")
	_koro_idle_tex = load("res://assets/textures/02_characters_props/koro_idle.webp")
	_koro_cheer_tex = load("res://assets/textures/02_characters_props/koro_celebrate.webp")
	_sound_on_tex = load("res://assets/textures/02_icon_buttons/btn_icon_sound_on.webp")
	_sound_off_tex = load("res://assets/textures/02_icon_buttons/btn_icon_sound_off.webp")
	if _koro_idle_tex != null:
		koro_sprite.offset = Vector2(0.0, float(_koro_idle_tex.get_height()) * 0.42)
	_koro_base_pos = koro_sprite.position

	_on_viewport_resized()
	get_viewport().size_changed.connect(_on_viewport_resized)

	board.move_made.connect(_on_move_made)
	board.player_slid.connect(_on_player_slid)
	board.board_solved.connect(_on_board_solved)
	board.board_failed_limit.connect(_on_board_failed)
	board.status_toast.connect(_on_status_toast)
	AdService.rewarded_ad_completed.connect(_on_ad_reward_received)

	victory_panel.visible = false
	celebration_fx.stop_and_hide()
	guide_overlay.visible = false
	ad_hint_overlay.visible = false

	_start_level(GameState.current_planet_id, GameState.current_level_num, false)
	_start_koro_idle_bob()


func _unhandled_input(event: InputEvent) -> void:
	if not is_auto_solving and not victory_panel.visible and not guide_overlay.visible and not ad_hint_overlay.visible:
		board.handle_screen_input(event, camera)


func _on_viewport_resized() -> void:
	var vp := get_viewport()
	ResponsiveUI.apply_safe_and_responsive_margins(safe_margin, vp, 24, 28, 36)
	ResponsiveUI.apply_adaptive_text_rules($HUD, vp)
	_fit_chapter_label_to_ribbon()
	_resize_bottom_hud_buttons(vp)
	_adjust_camera_for_large_board()
	if victory_panel != null and victory_panel.visible:
		celebration_fx.sync_to_card(victory_card if victory_card.visible else null)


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


func _position_koro_on_board_rim() -> void:
	_koro_base_pos = Vector3(0.0, 0.24, board.get_top_rim_world_z())
	koro_sprite.position = _koro_base_pos
	_start_koro_idle_bob()


func _adjust_camera_for_large_board() -> void:
	var vp := get_viewport().get_visible_rect().size
	var aspect := vp.x / maxf(1.0, vp.y)
	# Fit full 3D board + ornate planet frame (effective span ~8.2) with clean side margins
	# and angled 3D perspective showing tile bevels, tray depth, and Koro standing above
	var half_board_w := (Board3D.BOARD_WORLD_SPAN + 2.0) * 0.5
	var tan_half_v := tan(deg_to_rad(camera.fov * 0.5))
	var dist_horiz := (half_board_w / 0.88) / maxf(0.05, tan_half_v * aspect)
	var base_dist := maxf(19.6, dist_horiz)
	camera.position = Vector3(0.0, base_dist * 0.87, base_dist * 0.49)
	camera.look_at(Vector3(0.0, 0.0, -0.35), Vector3.UP)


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
	if not _bg_cache.has(bg_path) and ResourceLoader.exists(bg_path):
		_bg_cache.clear()
		_bg_cache[bg_path] = load(bg_path)
	if _bg_cache.has(bg_path):
		bg_rect.texture = _bg_cache[bg_path]

	var lvl_data := GameState.get_level_data(planet_id, level_num)
	board.load_level(planet_id, lvl_data, animate)
	_position_koro_on_board_rim()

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
	if not _ribbon_cache.has(ribbon_path) and ResourceLoader.exists(ribbon_path):
		_ribbon_cache.clear()
		_ribbon_cache[ribbon_path] = load(ribbon_path)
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
	if _koro_tween and _koro_tween.is_running():
		_koro_tween.kill()
	_koro_tween = create_tween().set_loops()
	_koro_tween.tween_property(koro_sprite, "position:y", _koro_base_pos.y + 0.14, 1.1).set_trans(Tween.TRANS_SINE)
	_koro_tween.tween_property(koro_sprite, "position:y", _koro_base_pos.y, 1.1).set_trans(Tween.TRANS_SINE)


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

	koro_sprite.texture = _koro_cheer_tex
	if _koro_tween and _koro_tween.is_running():
		_koro_tween.kill()
	var jump := create_tween()
	jump.tween_property(koro_sprite, "position:y", _koro_base_pos.y + 0.60, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	jump.tween_property(koro_sprite, "position:y", _koro_base_pos.y, 0.26).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)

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

	# Project 3D Koro's exact visual center and on-screen height on the board rim for a seamless 3D -> 2D leap
	var cam_up := camera.global_transform.basis.y.normalized()
	var tex_h := float(_koro_idle_tex.get_height()) if _koro_idle_tex != null else 512.0
	var koro_bottom_3d := koro_sprite.global_position
	var koro_center_3d := koro_bottom_3d + cam_up * (koro_sprite.offset.y * koro_sprite.pixel_size)
	var koro_top_3d := koro_bottom_3d + cam_up * (tex_h * koro_sprite.pixel_size)

	var start_screen_pos := _project_world_to_hud(koro_center_3d)
	var bottom_2d := _project_world_to_hud(koro_bottom_3d)
	var top_2d := _project_world_to_hud(koro_top_3d)
	var vp_w := maxf(get_viewport().get_visible_rect().size.x, 720.0)
	var target_koro_sz := minf(680.0, vp_w * 0.66)
	var start_px := clampf(absf(bottom_2d.y - top_2d.y), 110.0, 260.0)
	var start_scale := clampf(start_px / maxf(1.0, target_koro_sz), 0.18, 0.48)

	# Hide 3D Koro on the board rim the exact instant 2D celebrating Koro leaps off that spot
	koro_sprite.visible = false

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
