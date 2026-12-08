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
@onready var surge_btn: Button = $HUD/SafeMargin/RootVBox/BottomDock/BottomBar/SurgeBtn
@onready var hint_btn: Button = $HUD/SafeMargin/RootVBox/BottomDock/BottomBar/HintCol/HintBtn
@onready var hint_count_label: Label = $HUD/SafeMargin/RootVBox/BottomDock/BottomBar/HintCol/HintBtn/HintBadge/HintCountLabel

@onready var guide_overlay: Control = $HUD/GuideOverlay
@onready var guide_title: Label = $HUD/GuideOverlay/Card/VBox/GuideTitle
@onready var guide_body: RichTextLabel = $HUD/GuideOverlay/Card/VBox/GuideBody

@onready var ad_hint_overlay: Control = $HUD/AdHintOverlay
@onready var victory_panel: Control = $HUD/VictoryOverlay
@onready var victory_ribbon: TextureRect = $HUD/VictoryOverlay/Card/VBox/VictoryRibbon
@onready var victory_title: Control = $HUD/VictoryOverlay/Card/VBox/VictoryRibbon/Title
@onready var victory_stars: Label = $HUD/VictoryOverlay/Card/VBox/StarsLabel
@onready var victory_stats: Label = $HUD/VictoryOverlay/Card/VBox/StatsLabel
@onready var key_reward_box: Control = $HUD/VictoryOverlay/Card/VBox/KeyRewardBox
@onready var key_reward_label: Label = $HUD/VictoryOverlay/Card/VBox/KeyRewardBox/KeyHBox/KeyLabel
@onready var next_btn: Button = $HUD/VictoryOverlay/Card/VBox/NextBtn

var _koro_idle_tex: Texture2D
var _koro_cheer_tex: Texture2D
var _bg_cache: Dictionary = {}
var _ribbon_cache: Dictionary = {}
var _koro_base_pos: Vector3
var _koro_tween: Tween
var _surge_pulse_tween: Tween
var _pending_ending: bool = false
var _pending_planet_map: bool = false


func _ready() -> void:
	AudioManager.play_bgm("puzzle")
	_koro_idle_tex = load("res://assets/textures/02_characters_props/koro_idle.webp")
	_koro_cheer_tex = load("res://assets/textures/02_characters_props/koro_celebrate.webp")
	_koro_base_pos = koro_sprite.position

	_on_viewport_resized()
	get_viewport().size_changed.connect(_on_viewport_resized)

	board.move_made.connect(_on_move_made)
	board.board_solved.connect(_on_board_solved)
	board.board_failed_limit.connect(_on_board_failed)
	board.status_toast.connect(_on_status_toast)
	AdService.rewarded_ad_completed.connect(_on_ad_reward_received)

	victory_panel.visible = false
	guide_overlay.visible = false
	ad_hint_overlay.visible = false

	_start_level(GameState.current_planet_id, GameState.current_level_num, false)
	_start_koro_idle_bob()


func _unhandled_input(event: InputEvent) -> void:
	if not victory_panel.visible and not guide_overlay.visible and not ad_hint_overlay.visible:
		board.handle_screen_input(event, camera)


func _on_viewport_resized() -> void:
	var vp := get_viewport()
	ResponsiveUI.apply_safe_and_responsive_margins(safe_margin, vp, 24, 28, 36)
	ResponsiveUI.apply_adaptive_text_rules($HUD, vp)
	_fit_chapter_label_to_ribbon()
	_adjust_camera_for_large_board()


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
	GameState.current_planet_id = planet_id
	GameState.current_level_num = level_num
	victory_panel.visible = false
	ad_hint_overlay.visible = false
	_pending_ending = false
	_pending_planet_map = false

	koro_sprite.texture = _koro_idle_tex
	var meta := GameState.get_planet_meta(planet_id)

	# Planet name ONLY (big curved ribbon title, no chapter/level numbers)
	chapter_label.set("text", str(meta["name"]).to_upper())
	mechanic_label.text = ""
	_apply_planet_hud_theme(meta)
	_update_key_energy_bar(planet_id)
	_refresh_hint_button()
	_refresh_surge_button(planet_id)
	sound_btn.text = "🔇" if AudioManager.audio_muted else "🔊"

	var bg_path: String = str(meta.get("bg_texture", "res://assets/textures/01_backdrops/bg_planet_kim.webp"))
	if not _bg_cache.has(bg_path) and ResourceLoader.exists(bg_path):
		_bg_cache.clear()
		_bg_cache[bg_path] = load(bg_path)
	if _bg_cache.has(bg_path):
		bg_rect.texture = _bg_cache[bg_path]

	var lvl_data := GameState.get_level_data(planet_id, level_num)
	board.load_level(planet_id, lvl_data, animate)

	if not GameState.has_seen_guide(planet_id):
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


func _open_guide(planet_id: String) -> void:
	var meta := GameState.get_planet_meta(planet_id)
	guide_title.text = str(meta.get("guide_title", "HƯỚNG DẪN"))
	guide_body.text = str(meta.get("guide_body", ""))
	guide_overlay.visible = true
	GameState.mark_guide_seen(planet_id)


func _start_koro_idle_bob() -> void:
	if _koro_tween and _koro_tween.is_running():
		_koro_tween.kill()
	_koro_tween = create_tween().set_loops()
	_koro_tween.tween_property(koro_sprite, "position:y", _koro_base_pos.y + 0.14, 1.1).set_trans(Tween.TRANS_SINE)
	_koro_tween.tween_property(koro_sprite, "position:y", _koro_base_pos.y, 1.1).set_trans(Tween.TRANS_SINE)


func _on_move_made(_moves: int, remaining_limit: int) -> void:
	if remaining_limit >= 0:
		mechanic_label.text = "🔥 Còn %d lượt trước khi dung nham tràn!" % remaining_limit


func _on_status_toast(msg: String) -> void:
	mechanic_label.text = msg


func _on_board_solved(moves: int, stars: int) -> void:
	var result := GameState.complete_level(GameState.current_planet_id, GameState.current_level_num, stars)
	var meta := GameState.get_planet_meta(GameState.current_planet_id)
	_update_key_energy_bar(GameState.current_planet_id)
	_refresh_hint_button()

	koro_sprite.texture = _koro_cheer_tex
	if _koro_tween and _koro_tween.is_running():
		_koro_tween.kill()
	var jump := create_tween()
	jump.tween_property(koro_sprite, "position:y", _koro_base_pos.y + 0.60, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	jump.tween_property(koro_sprite, "position:y", _koro_base_pos.y, 0.26).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)

	victory_title.set("text", "HOÀN THÀNH!")
	ResponsiveUI.fit_curved_ribbon_label(victory_ribbon, victory_title, [0.19, 0.26, 0.81, 0.58], 54, 26, 0.22, Vector2(636.0, 196.0))
	victory_stars.text = "★".repeat(stars) + "☆".repeat(3 - stars)
	AudioManager.play_sfx("star", 1.0 + float(stars) * 0.08, -3.0)
	victory_stats.text = "Hoàn thành sau %d lượt đi" % moves

	if result["triggered_ending"]:
		AudioManager.play_sfx("key", 1.0, -1.0)
		key_reward_box.visible = true
		key_reward_label.text = "Nhận " + str(meta["key_name"]) + "!"
		next_btn.text = "HỒI SINH HÀNH TINH BĂNG ▶"
		_pending_ending = true
	elif result["is_planet_finished"]:
		AudioManager.play_sfx("key", 1.0, -1.0)
		key_reward_box.visible = true
		key_reward_label.text = "Nhận " + str(meta["key_name"]) + " & Quyền Năng ⚡ (+2)!"
		next_btn.text = "ĐI TỚI HÀNH TINH KẾ TIẾP ▶"
		_pending_planet_map = true
	else:
		key_reward_box.visible = false
		next_btn.text = "TIẾP TỤC ▶"

	victory_panel.visible = true
	victory_panel.modulate.a = 0.0
	create_tween().tween_property(victory_panel, "modulate:a", 1.0, 0.25)


func _on_board_failed() -> void:
	victory_title.set("text", "HẾT LƯỢT ĐI!")
	ResponsiveUI.fit_curved_ribbon_label(victory_ribbon, victory_title, [0.19, 0.26, 0.81, 0.58], 54, 26, 0.22, Vector2(636.0, 196.0))
	victory_stars.text = "☆☆☆"
	victory_stats.text = "Dung nham quá nhiệt — thử lại nhé!"
	key_reward_box.visible = false
	next_btn.text = "CHƠI LẠI"
	victory_panel.visible = true


func _on_hint_pressed() -> void:
	if GameState.get_hints_remaining() <= 0:
		ad_hint_overlay.visible = true
		return
	if board.show_smart_hint():
		GameState.consume_hint()
		_refresh_hint_button()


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
	_start_level(GameState.current_planet_id, GameState.current_level_num, true)


func _on_map_pressed() -> void:
	SceneTransition.change_scene("res://scenes/map/planet_map_3d.tscn")


func _on_next_btn_pressed() -> void:
	if _pending_ending:
		SceneTransition.change_scene("res://scenes/ending/ending_revive.tscn")
	elif _pending_planet_map:
		SceneTransition.change_scene("res://scenes/map/planet_map_3d.tscn")
	elif victory_title.text == "HẾT LƯỢT ĐI!":
		_start_level(GameState.current_planet_id, GameState.current_level_num, true)
	else:
		var next_lv := GameState.current_level_num + 1
		var total := GameState.get_total_levels(GameState.current_planet_id)
		if next_lv <= total:
			_start_level(GameState.current_planet_id, next_lv, true)
		else:
			SceneTransition.change_scene("res://scenes/map/planet_map_3d.tscn")


func _on_undo_pressed() -> void:
	board.undo_last_move()


func _refresh_surge_button(planet_id: String) -> void:
	var power := GameState.get_chapter_key_power(planet_id)
	var charges := GameState.get_surge_charges()
	if power.is_empty():
		surge_btn.visible = false
		return
	surge_btn.visible = true
	surge_btn.text = "%s (%d)" % [str(power["title"]), charges]
	surge_btn.disabled = charges <= 0

	if _surge_pulse_tween and _surge_pulse_tween.is_running():
		_surge_pulse_tween.kill()
	surge_btn.scale = Vector2.ONE
	surge_btn.pivot_offset = surge_btn.size * 0.5

	# Highlight & nudge player to immediately fire their new Key Power on entering the new chapter!
	if charges > 0 and GameState.current_level_num == 1:
		mechanic_label.text = str(power["prompt"])
		_surge_pulse_tween = create_tween().set_loops()
		_surge_pulse_tween.tween_property(surge_btn, "scale", Vector2(1.07, 1.07), 0.55).set_trans(Tween.TRANS_SINE)
		_surge_pulse_tween.tween_property(surge_btn, "scale", Vector2(1.0, 1.0), 0.55).set_trans(Tween.TRANS_SINE)


func _on_surge_pressed() -> void:
	if GameState.get_surge_charges() <= 0:
		return
	var pid := GameState.current_planet_id
	var power := GameState.get_chapter_key_power(pid)
	if GameState.consume_surge_charge():
		_refresh_surge_button(pid)
		if not power.is_empty():
			mechanic_label.text = str(power["toast"])
		board.activate_key_surge(pid)


func _on_sound_btn_pressed() -> void:
	var muted := AudioManager.toggle_mute()
	sound_btn.text = "🔇" if muted else "🔊"
