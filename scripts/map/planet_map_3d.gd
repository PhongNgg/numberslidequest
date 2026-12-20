extends Control

const RemoveAdsPopupScript := preload("res://scripts/ui/remove_ads_popup.gd")
const EnergyExchangePopupScript := preload("res://scripts/ui/energy_exchange_popup.gd")

@onready var bg_rect: TextureRect = $BgRect
@onready var bg_rect_fade: TextureRect = $BgRectFade
@onready var map_canvas: Control = $MapCanvas
@onready var safe_margin: MarginContainer = $SafeMargin
@onready var header_banner: TextureRect = $SafeMargin/VBox/HeaderRow/HeaderBanner
@onready var title_label: Control = $SafeMargin/VBox/HeaderRow/HeaderBanner/TitleLabel
@onready var top_sub_bar: HBoxContainer = $SafeMargin/VBox/TopSubBar
@onready var koro_marker: TextureRect = $MapCanvas/KoroMarker
@onready var aura_glow: ColorRect = $MapCanvas/ActiveAura
@onready var new_game_btn: Button = $SafeMargin/VBox/BottomBar/NewGameBtn
@onready var continue_btn: Button = $SafeMargin/VBox/BottomBar/ContinueBtn
@onready var new_game_overlay: ColorRect = $NewGameConfirmOverlay
@onready var new_game_desc: Label = $NewGameConfirmOverlay/Card/VBox/Desc
@onready var normal_active_bg: TextureRect = $SafeMargin/VBox/TopSubBar/DifficultyToggle/NormalActiveBg
@onready var challenge_active_bg: TextureRect = $SafeMargin/VBox/TopSubBar/DifficultyToggle/ChallengeActiveBg
@onready var easy_btn: Button = $SafeMargin/VBox/TopSubBar/DifficultyToggle/DiffHBox/EasyBtn
@onready var easy_icon: TextureRect = $SafeMargin/VBox/TopSubBar/DifficultyToggle/DiffHBox/EasyBtn/Content/Icon
@onready var easy_label: Label = $SafeMargin/VBox/TopSubBar/DifficultyToggle/DiffHBox/EasyBtn/Content/Label
@onready var hard_btn: Button = $SafeMargin/VBox/TopSubBar/DifficultyToggle/DiffHBox/HardBtn
@onready var hard_icon: TextureRect = $SafeMargin/VBox/TopSubBar/DifficultyToggle/DiffHBox/HardBtn/Content/Icon
@onready var hard_label: Label = $SafeMargin/VBox/TopSubBar/DifficultyToggle/DiffHBox/HardBtn/Content/Label
@onready var energy_badge: PanelContainer = $SafeMargin/VBox/HeaderRow/EnergyBadge
@onready var energy_count_label: Label = $SafeMargin/VBox/HeaderRow/EnergyBadge/EnergyHBox/EnergyCountLabel
@onready var ice_planet_rect: TextureRect = $MapCanvas/IceHomePlanet
@onready var ice_label: Label = $MapCanvas/IceHomePlanet/IceLabel

const BG_MAP_NORMAL_PATH := "res://assets/textures/01_backdrops_2_modes/bg_planet_map_normal.webp"
const BG_MAP_CHALLENGE_PATH := "res://assets/textures/01_backdrops_2_modes/bg_planet_map_challenge.webp"
const HEADER_RIBBON_FALLBACK_ASPECT: float = 1280.0 / 603.0
const HEADER_RIBBON_VISUAL_CENTER_Y_RATIO: float = 0.54
const ENERGY_BADGE_EDGE_PAD_PX: float = 12.0
const ENERGY_BADGE_RIBBON_GAP_PX: float = 8.0
const ENERGY_BADGE_FIXED_SIZE: Vector2 = Vector2(216.0, 78.0)

# Normalized positions: x in usable corridor [0..1], y in safe vertical band [0..1]
# (0.0 = top just below DifficultyToggle, 1.0 = bottom just above IceHomePlanet)
const PLANET_POSITIONS: Dictionary = {
	"kim": Vector2(0.28, 1.00),
	"moc": Vector2(0.74, 0.80),
	"thuy": Vector2(0.27, 0.60),
	"hoa": Vector2(0.73, 0.40),
	"tho": Vector2(0.28, 0.20),
	"trai_dat": Vector2(0.68, 0.00),
}

var _planet_nodes: Dictionary = {}
var _active_planet_id: String = "kim"
var _planet_scale: float = 1.0
var _pulse_tween: Tween
var _koro_bob_tween: Tween
var _bg_fade_tween: Tween
var _bg_normal_tex: Texture2D
var _bg_challenge_tex: Texture2D
var _planet_tex_cache: Dictionary = {}
var _key_tex_cache: Texture2D
var _is_traveling: bool = false
var _no_ads_btn: Button = null
var _remove_ads_popup: Control = null
var _energy_popup: Control = null
var _energy_badge_btn: Button = null


func _ready() -> void:
	AudioManager.play_bgm("space")
	_bg_normal_tex = bg_rect.texture
	_apply_mode_backdrop(false)
	_refresh_difficulty_buttons(false)
	_setup_energy_badge_button()
	_refresh_energy_badge(false)
	_setup_remove_ads_ui()
	_refresh_remove_ads_ui()
	_refresh_map_for_current_mode()
	await get_tree().process_frame
	if not is_inside_tree():
		return
	_layout_planets()
	get_viewport().size_changed.connect(_on_viewport_resized)
	AdService.banner_height_changed.connect(_on_banner_height_changed)
	AdService.interstitial_ad_closed.connect(_on_interstitial_ad_closed)
	AdService.show_banner()
	GameState.ads_removed_changed.connect(_on_ads_removed_changed)
	GameState.surge_charges_changed.connect(_on_surge_charges_changed)
	_start_active_glow_animation()
	# Prioritize preloading gameplay scene in the background
	var gp_path := "res://scenes/gameplay/gameplay_3d.tscn"
	var gp_status := ResourceLoader.load_threaded_get_status(gp_path)
	if gp_status != ResourceLoader.THREAD_LOAD_IN_PROGRESS and gp_status != ResourceLoader.THREAD_LOAD_LOADED:
		ResourceLoader.load_threaded_request(gp_path, "PackedScene", false)
	# Preload the alternate mode backdrop in the background only if not yet loaded
	var is_hard := (GameState.get_difficulty() == GameState.DIFFICULTY_HARD)
	if is_hard and _bg_normal_tex == null:
		if ResourceLoader.load_threaded_get_status(BG_MAP_NORMAL_PATH) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			ResourceLoader.load_threaded_request(BG_MAP_NORMAL_PATH)
	elif not is_hard and _bg_challenge_tex == null:
		if ResourceLoader.load_threaded_get_status(BG_MAP_CHALLENGE_PATH) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			ResourceLoader.load_threaded_request(BG_MAP_CHALLENGE_PATH)


func _refresh_map_for_current_mode() -> void:
	var unlocked_idx := clampi(GameState.get_unlocked_planet_index(), 0, GameState.PLANET_ORDER.size() - 1)
	_active_planet_id = GameState.PLANET_ORDER[unlocked_idx]

	var keys_count: int = GameState.get_keys_collected().size()
	_update_ice_planet_thaw(keys_count)

	for pid in _planet_nodes.keys():
		var old_holder: Control = _planet_nodes[pid]
		if is_instance_valid(old_holder):
			if old_holder.get_parent() != null:
				old_holder.get_parent().remove_child(old_holder)
			old_holder.queue_free()
	_planet_nodes.clear()

	_build_planet_nodes()


func _get_mode_backdrop(is_hard: bool) -> Texture2D:
	if is_hard:
		if _bg_challenge_tex == null:
			if ResourceLoader.load_threaded_get_status(BG_MAP_CHALLENGE_PATH) == ResourceLoader.THREAD_LOAD_LOADED:
				_bg_challenge_tex = ResourceLoader.load_threaded_get(BG_MAP_CHALLENGE_PATH) as Texture2D
			else:
				_bg_challenge_tex = load(BG_MAP_CHALLENGE_PATH) as Texture2D
		return _bg_challenge_tex
	if _bg_normal_tex == null:
		if ResourceLoader.load_threaded_get_status(BG_MAP_NORMAL_PATH) == ResourceLoader.THREAD_LOAD_LOADED:
			_bg_normal_tex = ResourceLoader.load_threaded_get(BG_MAP_NORMAL_PATH) as Texture2D
		else:
			_bg_normal_tex = load(BG_MAP_NORMAL_PATH) as Texture2D
	return _bg_normal_tex


func _apply_mode_backdrop(animate: bool) -> void:
	var is_hard := (GameState.get_difficulty() == GameState.DIFFICULTY_HARD)
	var target_tex: Texture2D = _get_mode_backdrop(is_hard)
	if target_tex == null:
		return
	if not animate or bg_rect.texture == target_tex:
		bg_rect.texture = target_tex
		bg_rect_fade.visible = false
		return
	if _bg_fade_tween and _bg_fade_tween.is_running():
		_bg_fade_tween.kill()
	bg_rect_fade.texture = bg_rect.texture
	bg_rect_fade.modulate = Color(1, 1, 1, 1)
	bg_rect_fade.visible = true
	bg_rect.texture = target_tex
	_bg_fade_tween = create_tween()
	_bg_fade_tween.tween_property(bg_rect_fade, "modulate:a", 0.0, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_bg_fade_tween.tween_callback(func(): bg_rect_fade.visible = false)


func _refresh_difficulty_buttons(animate: bool = false) -> void:
	var is_hard := (GameState.get_difficulty() == GameState.DIFFICULTY_HARD)
	normal_active_bg.visible = not is_hard
	challenge_active_bg.visible = is_hard

	var active_normal_col := Color(0.847, 0.961, 1.0, 1.0)
	var active_hard_col := Color(1.0, 0.902, 0.60, 1.0)
	var inactive_font_col := Color(0.76, 0.80, 0.88, 0.80)
	easy_label.add_theme_color_override("font_color", inactive_font_col if is_hard else active_normal_col)
	hard_label.add_theme_color_override("font_color", active_hard_col if is_hard else inactive_font_col)
	title_label.set("font_color", active_hard_col if is_hard else active_normal_col)
	easy_icon.modulate = Color(0.62, 0.66, 0.76, 0.72) if is_hard else Color(1.0, 1.0, 1.0, 1.0)
	hard_icon.modulate = Color(1.0, 1.0, 1.0, 1.0) if is_hard else Color(0.62, 0.56, 0.58, 0.72)

	if animate:
		var active_bg: TextureRect = challenge_active_bg if is_hard else normal_active_bg
		active_bg.pivot_offset = active_bg.size * 0.5
		active_bg.scale = Vector2(0.92, 0.92)
		var tw := create_tween()
		tw.tween_property(active_bg, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _refresh_energy_badge(animate: bool = false) -> void:
	if energy_badge == null or energy_count_label == null:
		return
	var txt := str(GameState.get_surge_charges())
	energy_count_label.text = txt
	var fsize := 34
	if txt.length() >= 5:
		fsize = 24
	elif txt.length() == 4:
		fsize = 28
	energy_count_label.add_theme_font_size_override("font_size", fsize)
	call_deferred("_position_energy_badge")
	if animate:
		energy_badge.pivot_offset = ENERGY_BADGE_FIXED_SIZE * 0.5
		energy_badge.scale = Vector2(0.86, 0.86)
		var tw := create_tween()
		tw.tween_property(energy_badge, "scale", Vector2.ONE, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_easy_btn_pressed() -> void:
	_switch_difficulty(GameState.DIFFICULTY_EASY)


func _on_hard_btn_pressed() -> void:
	_switch_difficulty(GameState.DIFFICULTY_HARD)


func _switch_difficulty(mode: String) -> void:
	if GameState.get_difficulty() == mode:
		return
	AudioManager.play_sfx("snap", 1.15 if mode == GameState.DIFFICULTY_HARD else 0.96, -4.0)
	GameState.set_difficulty(mode)
	_apply_mode_backdrop(true)
	_refresh_difficulty_buttons(true)
	_refresh_energy_badge(true)
	_refresh_map_for_current_mode()
	_layout_planets()
	_start_active_glow_animation()


func _build_planet_nodes() -> void:
	if _key_tex_cache == null:
		const KEY_PATH := "res://assets/textures/02_characters_props/key_elemental.webp"
		if ResourceLoader.exists(KEY_PATH):
			_key_tex_cache = load(KEY_PATH) as Texture2D
	var key_tex: Texture2D = _key_tex_cache
	var keys_owned: Array = GameState.get_keys_collected()

	for pid in GameState.PLANET_ORDER:
		var meta := GameState.get_planet_meta(pid)
		var unlocked := GameState.is_planet_unlocked(pid)
		var is_active := (pid == _active_planet_id)
		var has_key := keys_owned.has(pid)

		var holder := Control.new()
		holder.custom_minimum_size = Vector2(260, 290)
		holder.size = Vector2(260, 290)
		holder.pivot_offset = Vector2(130, 130)
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var btn := TextureButton.new()
		var sprite_path := str(meta["planet_sprite"])
		if not _planet_tex_cache.has(sprite_path) and ResourceLoader.exists(sprite_path):
			var ptex := load(sprite_path) as Texture2D
			if ptex != null:
				_planet_tex_cache[sprite_path] = ptex
		if _planet_tex_cache.has(sprite_path):
			btn.texture_normal = _planet_tex_cache[sprite_path]
		btn.ignore_texture_size = true
		btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		btn.size = Vector2(236, 236)
		btn.position = Vector2(12, 0)
		btn.disabled = not unlocked
		if not unlocked:
			btn.modulate = Color(0.42, 0.46, 0.58, 0.82)
		elif is_active:
			btn.modulate = Color(1.18, 1.15, 1.08, 1.0)
		btn.pressed.connect(func(): _travel_and_enter(pid))
		holder.add_child(btn)

		# Golden key badge on completed planets
		if has_key and key_tex != null:
			var key_icon := TextureRect.new()
			key_icon.texture = key_tex
			key_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			key_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			key_icon.size = Vector2(72, 72)
			key_icon.position = Vector2(182, -8)
			key_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			holder.add_child(key_icon)

		map_canvas.add_child(holder)
		_planet_nodes[pid] = holder

	# Ensure Koro marker & Active Aura layer nicely (aura behind planets, Koro in front)
	map_canvas.move_child(aura_glow, 1)
	map_canvas.move_child(koro_marker, map_canvas.get_child_count() - 1)


func _exit_tree() -> void:
	if AdService != null:
		if AdService.banner_height_changed.is_connected(_on_banner_height_changed):
			AdService.banner_height_changed.disconnect(_on_banner_height_changed)
		if AdService.interstitial_ad_closed.is_connected(_on_interstitial_ad_closed):
			AdService.interstitial_ad_closed.disconnect(_on_interstitial_ad_closed)
	if GameState != null:
		if GameState.ads_removed_changed.is_connected(_on_ads_removed_changed):
			GameState.ads_removed_changed.disconnect(_on_ads_removed_changed)
		if GameState.surge_charges_changed.is_connected(_on_surge_charges_changed):
			GameState.surge_charges_changed.disconnect(_on_surge_charges_changed)


func _on_banner_height_changed(_height_px: int) -> void:
	_on_viewport_resized()


func _on_viewport_resized() -> void:
	_layout_planets()


func _layout_planets() -> void:
	ResponsiveUI.apply_safe_and_responsive_margins(safe_margin, get_viewport(), 28, 28, 36 + AdService.get_banner_safe_height())
	ResponsiveUI.apply_adaptive_text_rules(self, get_viewport())
	ResponsiveUI.fit_curved_ribbon_label(
		header_banner,
		title_label,
		[0.15, 0.34, 0.85, 0.74],
		50,
		24,
		0.0,
		Vector2(920.0, 260.0)
	)

	var area := map_canvas.size
	# Keep planet corridor centered within <= 960px on wide tablets so winding path looks identical to phone
	var usable_w := minf(area.x, 960.0)
	var offset_x := (area.x - usable_w) * 0.5

	# Compute vertical safe band strictly below DifficultyToggle (including Challenge glow overflow)
	# and above IceHomePlanet so Earth is never obscured by the mode toggle on any aspect ratio/notch.
	var safe_top := float(safe_margin.get_theme_constant("margin_top"))
	var est_top_edge := safe_top + maxf(header_banner.size.y, header_banner.custom_minimum_size.y) + 4.0 + maxf(top_sub_bar.size.y, 102.0) + 20.0
	var actual_top_edge := top_sub_bar.global_position.y + top_sub_bar.size.y + 20.0
	var top_edge := maxf(est_top_edge, actual_top_edge)
	var bottom_edge := minf(ice_planet_rect.position.y + 20.0, area.y - 220.0)
	var avail_h := maxf(320.0, bottom_edge - top_edge)

	var scale_w := clampf(usable_w / 1080.0, 0.72, 1.02)
	var scale_h := clampf(avail_h / 1060.0, 0.68, 1.02)
	_planet_scale = minf(scale_w, scale_h)

	var planet_radius := 118.0 * _planet_scale
	var y_top := top_edge + planet_radius
	var y_bottom := maxf(y_top + 120.0, bottom_edge - planet_radius)

	for pid in _planet_nodes.keys():
		var norm: Vector2 = PLANET_POSITIONS[pid]
		var holder: Control = _planet_nodes[pid]
		holder.scale = Vector2(_planet_scale, _planet_scale)
		var cx := offset_x + norm.x * usable_w
		var cy := lerpf(y_top, y_bottom, norm.y)
		holder.position = Vector2(cx - holder.size.x * 0.5, cy - 118.0)

	if _planet_nodes.has(_active_planet_id):
		var active_node: Control = _planet_nodes[_active_planet_id]
		var center := active_node.position + Vector2(active_node.size.x * 0.5, active_node.size.y * 0.42)
		aura_glow.position = center - aura_glow.size * 0.5
		koro_marker.position = center + Vector2(74.0 * _planet_scale, -64.0 * _planet_scale)

	_position_energy_badge()
	call_deferred("_position_energy_badge")


func _position_energy_badge() -> void:
	if not is_inside_tree() or energy_badge == null or header_banner == null:
		return
	var parent_ctrl := energy_badge.get_parent() as Control
	if parent_ctrl == null:
		return
	var vp_w := get_viewport().get_visible_rect().size.x
	var banner_rect := header_banner.get_global_rect()
	if banner_rect.size.x <= 1.0 or banner_rect.size.y <= 1.0:
		return

	var tex_aspect := HEADER_RIBBON_FALLBACK_ASPECT
	if header_banner.texture != null and header_banner.texture.get_height() > 0:
		tex_aspect = float(header_banner.texture.get_width()) / float(header_banner.texture.get_height())
	var drawn_w := minf(banner_rect.size.x, banner_rect.size.y * tex_aspect)
	var ribbon_right_x := banner_rect.position.x + banner_rect.size.x * 0.5 + drawn_w * 0.5

	var badge_sz := ENERGY_BADGE_FIXED_SIZE
	energy_badge.custom_minimum_size = badge_sz
	energy_badge.size = badge_sz
	energy_badge.pivot_offset = badge_sz * 0.5

	# Horizontally centered between the visible ribbon's right edge and the right edge of the screen
	var target_cx := (ribbon_right_x + vp_w) * 0.5
	var min_cx := ribbon_right_x + badge_sz.x * 0.5 + ENERGY_BADGE_RIBBON_GAP_PX
	var max_cx := vp_w - badge_sz.x * 0.5 - ENERGY_BADGE_EDGE_PAD_PX
	if min_cx <= max_cx:
		target_cx = clampf(target_cx, min_cx, max_cx)
	else:
		target_cx = max_cx

	# Vertically aligned straight through the ribbon plaque's visual center
	var target_cy := banner_rect.position.y + banner_rect.size.y * HEADER_RIBBON_VISUAL_CENTER_Y_RATIO
	energy_badge.position = Vector2(target_cx, target_cy) - parent_ctrl.global_position - badge_sz * 0.5

	if _no_ads_btn != null:
		var btn_sz := _no_ads_btn.custom_minimum_size
		_no_ads_btn.size = btn_sz
		var diff_toggle := top_sub_bar.get_node_or_null("DifficultyToggle") as Control
		var toggle_rect := (
			diff_toggle.get_global_rect()
			if (diff_toggle != null and diff_toggle.size.x > 1.0)
			else top_sub_bar.get_global_rect()
		)
		var energy_rect := energy_badge.get_global_rect()
		var no_ads_cx := energy_rect.position.x + energy_rect.size.x * 0.5
		var min_no_ads_cx := toggle_rect.end.x + btn_sz.x * 0.5 + 12.0
		var max_no_ads_cx := vp_w - btn_sz.x * 0.5 - ENERGY_BADGE_EDGE_PAD_PX
		if min_no_ads_cx <= max_no_ads_cx:
			no_ads_cx = clampf(no_ads_cx, min_no_ads_cx, max_no_ads_cx)
		else:
			no_ads_cx = max_no_ads_cx
		var no_ads_cy := (
			toggle_rect.position.y + toggle_rect.size.y * 0.5
			if toggle_rect.size.y > 1.0
			else (energy_rect.end.y + 12.0 + btn_sz.y * 0.5)
		)
		no_ads_cy = maxf(no_ads_cy, energy_rect.end.y + 10.0 + btn_sz.y * 0.5)
		_no_ads_btn.position = Vector2(no_ads_cx, no_ads_cy) - global_position - btn_sz * 0.5


func _setup_remove_ads_ui() -> void:
	if _no_ads_btn != null:
		return
	_no_ads_btn = RemoveAdsPopupScript.create_no_ads_button()
	_no_ads_btn.name = "NoAdsBtn"
	_no_ads_btn.z_index = 6
	_no_ads_btn.pressed.connect(_on_no_ads_btn_pressed)
	add_child(_no_ads_btn)


func _refresh_remove_ads_ui() -> void:
	var ads_removed := GameState.is_ads_removed()
	if _no_ads_btn != null:
		_no_ads_btn.visible = not ads_removed
		_no_ads_btn.disabled = ads_removed


func _setup_energy_badge_button() -> void:
	if energy_badge == null or _energy_badge_btn != null:
		return
	energy_badge.mouse_filter = Control.MOUSE_FILTER_PASS
	var energy_hbox := energy_badge.get_node_or_null("EnergyHBox") as HBoxContainer
	if energy_hbox != null and energy_hbox.get_node_or_null("PlusHint") == null:
		var plus_lbl := Label.new()
		plus_lbl.name = "PlusHint"
		plus_lbl.text = "+"
		plus_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if energy_count_label != null:
			var f := energy_count_label.get_theme_font("font")
			if f != null:
				plus_lbl.add_theme_font_override("font", f)
		plus_lbl.add_theme_font_size_override("font_size", 28)
		plus_lbl.add_theme_color_override("font_color", Color(0.58, 1.0, 0.72, 1.0))
		plus_lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.24, 0.14, 1.0))
		plus_lbl.add_theme_constant_override("outline_size", 6)
		energy_hbox.add_child(plus_lbl)
	_energy_badge_btn = Button.new()
	_energy_badge_btn.name = "EnergyBadgeBtn"
	_energy_badge_btn.flat = true
	_energy_badge_btn.focus_mode = Control.FOCUS_NONE
	_energy_badge_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	_energy_badge_btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_energy_badge_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_energy_badge_btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var empty_sb := StyleBoxEmpty.new()
	_energy_badge_btn.add_theme_stylebox_override("normal", empty_sb)
	_energy_badge_btn.add_theme_stylebox_override("hover", empty_sb)
	_energy_badge_btn.add_theme_stylebox_override("pressed", empty_sb)
	_energy_badge_btn.add_theme_stylebox_override("focus", empty_sb)
	_energy_badge_btn.button_down.connect(_on_energy_badge_down)
	_energy_badge_btn.button_up.connect(_on_energy_badge_up)
	_energy_badge_btn.pressed.connect(_on_energy_badge_pressed)
	energy_badge.add_child(_energy_badge_btn)


func _on_energy_badge_down() -> void:
	if energy_badge == null:
		return
	energy_badge.pivot_offset = energy_badge.size * 0.5
	var tw := create_tween()
	tw.tween_property(energy_badge, "scale", Vector2(0.94, 0.94), 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _on_energy_badge_up() -> void:
	if energy_badge == null:
		return
	energy_badge.pivot_offset = energy_badge.size * 0.5
	var tw := create_tween()
	tw.tween_property(energy_badge, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_energy_badge_pressed() -> void:
	if _is_traveling or AdService.is_ad_in_progress() or (new_game_overlay != null and new_game_overlay.visible) or (_remove_ads_popup != null and _remove_ads_popup.visible):
		return
	AudioManager.play_sfx("snap", 1.0, -4.0)
	if _energy_popup == null:
		_energy_popup = EnergyExchangePopupScript.new()
		add_child(_energy_popup)
	_energy_popup.call("open")


func _on_surge_charges_changed(_amount: int) -> void:
	_refresh_energy_badge(true)


func _on_no_ads_btn_pressed() -> void:
	if _is_traveling or GameState.is_ads_removed() or (new_game_overlay != null and new_game_overlay.visible) or (_energy_popup != null and _energy_popup.visible):
		return
	AudioManager.play_sfx("snap", 1.0, -4.0)
	if _remove_ads_popup == null:
		_remove_ads_popup = RemoveAdsPopupScript.new()
		add_child(_remove_ads_popup)
	_remove_ads_popup.call("open", false)


func _on_ads_removed_changed(_removed: bool) -> void:
	_refresh_remove_ads_ui()


func _on_interstitial_ad_closed(shown: bool) -> void:
	if not shown or not is_inside_tree():
		return
	if not GameState.can_show_remove_ads_soft_offer():
		return
	var tree := get_tree()
	if tree == null:
		return
	tree.create_timer(0.45).timeout.connect(func() -> void:
		if not is_inside_tree() or _is_traveling or GameState.is_ads_removed():
			return
		if new_game_overlay != null and new_game_overlay.visible:
			return
		if _remove_ads_popup != null and _remove_ads_popup.visible:
			return
		if _energy_popup != null and _energy_popup.visible:
			return
		if AdService.is_ad_in_progress():
			return
		if BillingManager == null or BillingManager.is_busy():
			return
		if not BillingManager.is_store_ready() and not OS.is_debug_build():
			return
		if not GameState.can_show_remove_ads_soft_offer():
			return
		GameState.mark_remove_ads_soft_offer_shown()
		if _remove_ads_popup == null:
			_remove_ads_popup = RemoveAdsPopupScript.new()
			add_child(_remove_ads_popup)
		_remove_ads_popup.call("open", true)
	, CONNECT_ONE_SHOT)


func _start_active_glow_animation() -> void:
	if _pulse_tween and _pulse_tween.is_running():
		_pulse_tween.kill()
	if _planet_nodes.has(_active_planet_id):
		var active_node: Control = _planet_nodes[_active_planet_id]
		var base_s := Vector2(_planet_scale, _planet_scale)
		var peak_s := base_s * 1.08
		_pulse_tween = create_tween().set_loops()
		_pulse_tween.tween_property(active_node, "scale", peak_s, 1.0).set_trans(Tween.TRANS_SINE)
		_pulse_tween.tween_property(active_node, "scale", base_s, 1.0).set_trans(Tween.TRANS_SINE)

	if _koro_bob_tween and _koro_bob_tween.is_running():
		_koro_bob_tween.kill()
	_koro_bob_tween = create_tween().set_loops()
	_koro_bob_tween.tween_property(koro_marker, "rotation_degrees", 4.0, 1.1).set_trans(Tween.TRANS_SINE)
	_koro_bob_tween.tween_property(koro_marker, "rotation_degrees", -4.0, 1.1).set_trans(Tween.TRANS_SINE)


func _travel_and_enter(pid: String) -> void:
	if _is_traveling:
		return
	_is_traveling = true
	AudioManager.play_sfx("snap", 1.1, -4.0)
	# Kick off threaded preloads for target planet & gameplay scene before Koro's 450ms flight
	var gp_path := "res://scenes/gameplay/gameplay_3d.tscn"
	var gp_status := ResourceLoader.load_threaded_get_status(gp_path)
	if gp_status != ResourceLoader.THREAD_LOAD_IN_PROGRESS and gp_status != ResourceLoader.THREAD_LOAD_LOADED:
		ResourceLoader.load_threaded_request(gp_path, "PackedScene", false)
	var meta := GameState.get_planet_meta(pid)
	for key in ["bg_texture", "ribbon_texture", "frame_texture"]:
		var res_path := str(meta.get(key, ""))
		if not res_path.is_empty() and ResourceLoader.exists(res_path):
			var st := ResourceLoader.load_threaded_get_status(res_path)
			if st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				ResourceLoader.load_threaded_request(res_path, "Texture2D", false)
	if _planet_nodes.has(pid):
		var target_node: Control = _planet_nodes[pid]
		var center := target_node.position + Vector2(target_node.size.x * 0.5, target_node.size.y * 0.42)
		var p0 := koro_marker.position
		var p2 := center + Vector2(68, -64)
		var dist := p0.distance_to(p2)
		var arc_h := clampf(dist * 0.22, 42.0, 130.0)
		var p1 := p0.lerp(p2, 0.5) + Vector2(0.0, -arc_h)
		var tw := create_tween().set_parallel(true)
		tw.tween_method(func(t: float):
			var u := 1.0 - t
			koro_marker.position = (u * u) * p0 + (2.0 * u * t) * p1 + (t * t) * p2,
			0.0, 1.0, 0.45
		).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(aura_glow, "position", center - aura_glow.size * 0.5, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		await get_tree().create_timer(0.45).timeout
		if not is_inside_tree():
			return

	GameState.current_planet_id = pid
	GameState.current_level_num = GameState.get_highest_level(pid)
	SceneTransition.change_scene(gp_path)


func _on_continue_btn_pressed() -> void:
	_travel_and_enter(_active_planet_id)


func _refresh_new_game_confirm_text() -> void:
	if new_game_desc == null:
		return
	var mode_key := "UI_MODE_CHALLENGE" if GameState.get_difficulty() == GameState.DIFFICULTY_HARD else "UI_MODE_NORMAL"
	new_game_desc.text = tr("UI_NEW_GAME_CONFIRM_DESC") % tr(mode_key)


func _on_new_game_btn_pressed() -> void:
	if _is_traveling or new_game_overlay == null:
		return
	AudioManager.play_sfx("snap", 1.0, -4.0)
	_refresh_new_game_confirm_text()
	ResponsiveUI.animate_modal_open(new_game_overlay, new_game_overlay.get_node_or_null("Card") as Control, false)


func _on_new_game_cancel_pressed() -> void:
	if new_game_overlay != null:
		ResponsiveUI.animate_modal_close(new_game_overlay, new_game_overlay.get_node_or_null("Card") as Control)


func _on_new_game_confirm_pressed() -> void:
	if ResponsiveUI.is_modal_closing(new_game_overlay):
		return
	if new_game_overlay != null:
		ResponsiveUI.hide_modal_immediate(new_game_overlay, new_game_overlay.get_node_or_null("Card") as Control)
	GameState.reset_current_mode_progress()
	_refresh_energy_badge(false)
	_refresh_map_for_current_mode()
	_layout_planets()
	_start_active_glow_animation()
	_travel_and_enter("kim")


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_update_ice_planet_thaw(GameState.get_keys_collected().size())
		if new_game_overlay != null and new_game_overlay.visible:
			_refresh_new_game_confirm_text()
		_refresh_remove_ads_ui()
		_layout_planets()


func _update_ice_planet_thaw(keys_count: int) -> void:
	var stages := [
		["UI_ICE_STAGE_0", Color(0.75, 0.88, 1.0, 1.0)],
		["UI_ICE_STAGE_1", Color(0.88, 0.94, 0.86, 1.0)],
		["UI_ICE_STAGE_2", Color(0.84, 1.0, 0.86, 1.0)],
		["UI_ICE_STAGE_3", Color(0.78, 1.0, 0.96, 1.0)],
		["UI_ICE_STAGE_4", Color(1.0, 0.96, 0.82, 1.0)],
		["UI_ICE_STAGE_5", Color(0.95, 1.0, 0.78, 1.0)],
		["UI_ICE_STAGE_6", Color(0.85, 1.0, 0.72, 1.0)],
	]
	var idx := clampi(keys_count, 0, stages.size() - 1)
	ice_label.text = tr(str(stages[idx][0]))
	ice_planet_rect.modulate = stages[idx][1]
