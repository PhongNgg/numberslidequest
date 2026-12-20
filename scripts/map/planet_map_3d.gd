extends Control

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
var _iap_overlay: ColorRect = null
var _iap_card: PanelContainer = null
var _iap_buy_btn: Button = null
var _iap_restore_btn: Button = null
var _iap_close_btn: Button = null
var _iap_status_label: Label = null
var _iap_title_label: Label = null
var _iap_desc_label: Label = null
var _no_ads_active_sb: StyleBoxFlat = null
var _no_ads_ads_removed_sb: StyleBoxFlat = null
var _iap_btn_disabled_sb: StyleBoxFlat = null

const NO_ADS_BTN_FIXED_SIZE: Vector2 = Vector2(150.0, 82.0)


func _ready() -> void:
	AudioManager.play_bgm("space")
	_bg_normal_tex = bg_rect.texture
	_apply_mode_backdrop(false)
	_refresh_difficulty_buttons(false)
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
	AdService.show_banner()
	GameState.ads_removed_changed.connect(_on_ads_removed_changed)
	if BillingManager != null:
		BillingManager.purchase_succeeded.connect(_on_iap_purchase_succeeded)
		BillingManager.purchase_pending.connect(_on_iap_purchase_pending)
		BillingManager.purchase_cancelled.connect(_on_iap_purchase_cancelled)
		BillingManager.purchase_failed.connect(_on_iap_purchase_failed)
		BillingManager.restore_completed.connect(_on_iap_restore_completed)
		BillingManager.product_price_updated.connect(_on_iap_price_updated)
	_start_active_glow_animation()
	# Preload the alternate mode backdrop in the background only if not yet loaded
	var is_hard := (GameState.get_difficulty() == GameState.DIFFICULTY_HARD)
	if is_hard and _bg_normal_tex == null:
		ResourceLoader.load_threaded_request(BG_MAP_NORMAL_PATH)
	elif not is_hard and _bg_challenge_tex == null:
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
	if AdService != null and AdService.banner_height_changed.is_connected(_on_banner_height_changed):
		AdService.banner_height_changed.disconnect(_on_banner_height_changed)
	if GameState != null and GameState.ads_removed_changed.is_connected(_on_ads_removed_changed):
		GameState.ads_removed_changed.disconnect(_on_ads_removed_changed)
	if BillingManager != null:
		if BillingManager.purchase_succeeded.is_connected(_on_iap_purchase_succeeded):
			BillingManager.purchase_succeeded.disconnect(_on_iap_purchase_succeeded)
		if BillingManager.purchase_pending.is_connected(_on_iap_purchase_pending):
			BillingManager.purchase_pending.disconnect(_on_iap_purchase_pending)
		if BillingManager.purchase_cancelled.is_connected(_on_iap_purchase_cancelled):
			BillingManager.purchase_cancelled.disconnect(_on_iap_purchase_cancelled)
		if BillingManager.purchase_failed.is_connected(_on_iap_purchase_failed):
			BillingManager.purchase_failed.disconnect(_on_iap_purchase_failed)
		if BillingManager.restore_completed.is_connected(_on_iap_restore_completed):
			BillingManager.restore_completed.disconnect(_on_iap_restore_completed)
		if BillingManager.product_price_updated.is_connected(_on_iap_price_updated):
			BillingManager.product_price_updated.disconnect(_on_iap_price_updated)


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
		var ribbon_left_x := banner_rect.position.x + banner_rect.size.x * 0.5 - drawn_w * 0.5
		var btn_sz := NO_ADS_BTN_FIXED_SIZE
		_no_ads_btn.custom_minimum_size = btn_sz
		_no_ads_btn.size = btn_sz
		var left_cx := ribbon_left_x * 0.5
		var min_left_cx := btn_sz.x * 0.5 + ENERGY_BADGE_EDGE_PAD_PX
		var max_left_cx := ribbon_left_x - btn_sz.x * 0.5 - ENERGY_BADGE_RIBBON_GAP_PX
		if min_left_cx <= max_left_cx:
			left_cx = clampf(left_cx, min_left_cx, max_left_cx)
		else:
			left_cx = min_left_cx
		_no_ads_btn.position = Vector2(left_cx, target_cy) - parent_ctrl.global_position - btn_sz * 0.5


func _setup_remove_ads_ui() -> void:
	if _no_ads_btn != null:
		return
	var header_row := header_banner.get_parent() as Control
	if header_row == null:
		return

	_no_ads_active_sb = StyleBoxFlat.new()
	_no_ads_active_sb.set_corner_radius_all(24)
	_no_ads_active_sb.set_border_width_all(3)
	_no_ads_active_sb.border_width_bottom = 5
	_no_ads_active_sb.bg_color = Color(0.58, 0.18, 0.18, 0.94)
	_no_ads_active_sb.border_color = Color(1.0, 0.84, 0.36, 0.95)

	_no_ads_ads_removed_sb = StyleBoxFlat.new()
	_no_ads_ads_removed_sb.set_corner_radius_all(24)
	_no_ads_ads_removed_sb.set_border_width_all(3)
	_no_ads_ads_removed_sb.border_width_bottom = 5
	_no_ads_ads_removed_sb.bg_color = Color(0.10, 0.28, 0.20, 0.90)
	_no_ads_ads_removed_sb.border_color = Color(0.46, 0.94, 0.62, 0.92)

	_iap_btn_disabled_sb = StyleBoxFlat.new()
	_iap_btn_disabled_sb.set_corner_radius_all(24)
	_iap_btn_disabled_sb.set_border_width_all(2)
	_iap_btn_disabled_sb.border_width_bottom = 4
	_iap_btn_disabled_sb.bg_color = Color(0.16, 0.20, 0.26, 0.80)
	_iap_btn_disabled_sb.border_color = Color(0.42, 0.48, 0.56, 0.72)
	_iap_btn_disabled_sb.content_margin_top = 14.0
	_iap_btn_disabled_sb.content_margin_bottom = 14.0

	_no_ads_btn = Button.new()
	_no_ads_btn.name = "NoAdsBtn"
	_no_ads_btn.custom_minimum_size = NO_ADS_BTN_FIXED_SIZE
	_no_ads_btn.size = NO_ADS_BTN_FIXED_SIZE
	_no_ads_btn.add_theme_font_size_override("font_size", 22)
	_no_ads_btn.pressed.connect(_on_no_ads_btn_pressed)
	header_row.add_child(_no_ads_btn)

	_iap_overlay = ColorRect.new()
	_iap_overlay.name = "RemoveAdsOverlay"
	_iap_overlay.visible = false
	_iap_overlay.z_index = 20
	_iap_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_iap_overlay.color = Color(0.02, 0.04, 0.09, 0.80)
	add_child(_iap_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_iap_overlay.add_child(center)

	_iap_card = PanelContainer.new()
	_iap_card.custom_minimum_size = Vector2(820.0, 0.0)
	var card_sb := StyleBoxFlat.new()
	card_sb.bg_color = Color(0.07, 0.14, 0.25, 0.96)
	card_sb.border_color = Color(0.98, 0.82, 0.34, 0.95)
	card_sb.set_border_width_all(4)
	card_sb.border_width_bottom = 8
	card_sb.set_corner_radius_all(32)
	card_sb.content_margin_left = 48.0
	card_sb.content_margin_right = 48.0
	card_sb.content_margin_top = 42.0
	card_sb.content_margin_bottom = 42.0
	card_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	card_sb.shadow_size = 18
	_iap_card.add_theme_stylebox_override("panel", card_sb)
	center.add_child(_iap_card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 22)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_iap_card.add_child(vbox)

	_iap_title_label = Label.new()
	_iap_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_iap_title_label.add_theme_font_size_override("font_size", 42)
	_iap_title_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.58, 1.0))
	vbox.add_child(_iap_title_label)

	_iap_desc_label = Label.new()
	_iap_desc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_iap_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_iap_desc_label.add_theme_font_size_override("font_size", 28)
	_iap_desc_label.add_theme_color_override("font_color", Color(0.92, 0.97, 1.0, 1.0))
	vbox.add_child(_iap_desc_label)

	_iap_status_label = Label.new()
	_iap_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_iap_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_iap_status_label.visible = false
	_iap_status_label.add_theme_font_size_override("font_size", 24)
	_iap_status_label.add_theme_color_override("font_color", Color(0.62, 0.96, 0.72, 1.0))
	vbox.add_child(_iap_status_label)

	var buy_sb := StyleBoxFlat.new()
	buy_sb.bg_color = Color(0.14, 0.62, 0.30, 1.0)
	buy_sb.border_color = Color(0.76, 1.0, 0.70, 0.95)
	buy_sb.set_border_width_all(3)
	buy_sb.border_width_bottom = 6
	buy_sb.set_corner_radius_all(28)
	buy_sb.content_margin_top = 18.0
	buy_sb.content_margin_bottom = 18.0

	_iap_buy_btn = Button.new()
	_iap_buy_btn.custom_minimum_size = Vector2(540.0, 96.0)
	_iap_buy_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_iap_buy_btn.add_theme_font_size_override("font_size", 30)
	_iap_buy_btn.add_theme_color_override("font_color", Color.WHITE)
	_iap_buy_btn.add_theme_stylebox_override("normal", buy_sb)
	_iap_buy_btn.add_theme_stylebox_override("hover", buy_sb)
	_iap_buy_btn.add_theme_stylebox_override("pressed", buy_sb)
	_iap_buy_btn.add_theme_stylebox_override("disabled", _iap_btn_disabled_sb)
	_iap_buy_btn.pressed.connect(_on_iap_buy_remove_ads_pressed)
	vbox.add_child(_iap_buy_btn)

	var restore_sb := StyleBoxFlat.new()
	restore_sb.bg_color = Color(0.13, 0.34, 0.58, 1.0)
	restore_sb.border_color = Color(0.56, 0.84, 1.0, 0.90)
	restore_sb.set_border_width_all(2)
	restore_sb.border_width_bottom = 5
	restore_sb.set_corner_radius_all(24)
	restore_sb.content_margin_top = 14.0
	restore_sb.content_margin_bottom = 14.0

	_iap_restore_btn = Button.new()
	_iap_restore_btn.custom_minimum_size = Vector2(460.0, 82.0)
	_iap_restore_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_iap_restore_btn.add_theme_font_size_override("font_size", 24)
	_iap_restore_btn.add_theme_color_override("font_color", Color(0.92, 0.98, 1.0, 1.0))
	_iap_restore_btn.add_theme_stylebox_override("normal", restore_sb)
	_iap_restore_btn.add_theme_stylebox_override("hover", restore_sb)
	_iap_restore_btn.add_theme_stylebox_override("pressed", restore_sb)
	_iap_restore_btn.add_theme_stylebox_override("disabled", _iap_btn_disabled_sb)
	_iap_restore_btn.pressed.connect(_on_iap_restore_pressed)
	vbox.add_child(_iap_restore_btn)

	_iap_close_btn = Button.new()
	_iap_close_btn.custom_minimum_size = Vector2(260.0, 70.0)
	_iap_close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_iap_close_btn.add_theme_font_size_override("font_size", 24)
	_iap_close_btn.text = tr("UI_NEW_GAME_CANCEL")
	_iap_close_btn.pressed.connect(_on_iap_close_pressed)
	vbox.add_child(_iap_close_btn)


func _refresh_remove_ads_ui() -> void:
	var ads_removed := GameState.is_ads_removed()
	var billing_busy := BillingManager != null and BillingManager.is_busy()
	if _no_ads_btn != null:
		var btn_sb: StyleBoxFlat = _no_ads_ads_removed_sb if ads_removed else _no_ads_active_sb
		if ads_removed:
			_no_ads_btn.text = tr("UI_IAP_AD_FREE_SHORT")
			_no_ads_btn.add_theme_color_override("font_color", Color(0.76, 1.0, 0.82, 1.0))
			_no_ads_btn.disabled = true
		else:
			_no_ads_btn.text = tr("UI_IAP_REMOVE_ADS_SHORT")
			_no_ads_btn.add_theme_color_override("font_color", Color(1.0, 0.96, 0.82, 1.0))
			_no_ads_btn.disabled = false
		if btn_sb != null:
			_no_ads_btn.add_theme_stylebox_override("normal", btn_sb)
			_no_ads_btn.add_theme_stylebox_override("hover", btn_sb)
			_no_ads_btn.add_theme_stylebox_override("pressed", btn_sb)
			_no_ads_btn.add_theme_stylebox_override("disabled", btn_sb)

	if _iap_title_label != null:
		_iap_title_label.text = tr("UI_IAP_REMOVE_ADS_TITLE")
	if _iap_desc_label != null:
		_iap_desc_label.text = tr("UI_IAP_REMOVE_ADS_DESC")
	if billing_busy:
		if _iap_buy_btn != null:
			_iap_buy_btn.disabled = true
		if _iap_restore_btn != null:
			_iap_restore_btn.disabled = true
		if _iap_close_btn != null:
			_iap_close_btn.disabled = true
		return
	if _iap_buy_btn != null:
		var price := BillingManager.get_formatted_price(BillingManager.PRODUCT_REMOVE_ADS) if BillingManager != null else ""
		_iap_buy_btn.text = (tr("UI_IAP_BUY_REMOVE_ADS") % price) if not price.is_empty() else tr("UI_IAP_BUY_REMOVE_ADS_NO_PRICE")
		_iap_buy_btn.disabled = ads_removed
	if _iap_restore_btn != null:
		_iap_restore_btn.text = tr("UI_IAP_RESTORE")
		_iap_restore_btn.disabled = false
	if _iap_close_btn != null:
		_iap_close_btn.text = tr("UI_IAP_CLOSE") if ads_removed else tr("UI_NEW_GAME_CANCEL")
		_iap_close_btn.disabled = false


func _on_no_ads_btn_pressed() -> void:
	if _is_traveling or GameState.is_ads_removed() or _iap_overlay == null:
		return
	AudioManager.play_sfx("snap", 1.0, -4.0)
	_refresh_remove_ads_ui()
	if _iap_status_label != null:
		_iap_status_label.visible = false
	ResponsiveUI.animate_modal_open(_iap_overlay, _iap_card, true)


func _on_iap_buy_remove_ads_pressed() -> void:
	if BillingManager == null or BillingManager.is_busy() or GameState.is_ads_removed():
		return
	if _iap_buy_btn != null:
		_iap_buy_btn.disabled = true
		_iap_buy_btn.text = tr("UI_IAP_PROCESSING")
	if _iap_restore_btn != null:
		_iap_restore_btn.disabled = true
	if _iap_close_btn != null:
		_iap_close_btn.disabled = true
	BillingManager.purchase_remove_ads()


func _on_iap_restore_pressed() -> void:
	if BillingManager == null or BillingManager.is_busy():
		return
	if _iap_restore_btn != null:
		_iap_restore_btn.disabled = true
		_iap_restore_btn.text = tr("UI_IAP_PROCESSING")
	if _iap_buy_btn != null:
		_iap_buy_btn.disabled = true
	if _iap_close_btn != null:
		_iap_close_btn.disabled = true
	BillingManager.restore_purchases()


func _on_iap_close_pressed() -> void:
	if BillingManager != null and BillingManager.is_busy():
		return
	if _iap_overlay != null:
		ResponsiveUI.animate_modal_close(_iap_overlay, _iap_card)


func _show_iap_status(msg: String, color: Color = Color(0.62, 0.96, 0.72, 1.0)) -> void:
	if _iap_status_label == null:
		return
	_iap_status_label.text = msg
	_iap_status_label.add_theme_color_override("font_color", color)
	_iap_status_label.visible = true


func _on_ads_removed_changed(_removed: bool) -> void:
	_refresh_remove_ads_ui()


func _on_iap_price_updated(product_id: String, _formatted_price: String) -> void:
	if BillingManager == null:
		return
	if product_id == BillingManager.PRODUCT_REMOVE_ADS and not BillingManager.is_busy():
		_refresh_remove_ads_ui()


func _on_iap_purchase_succeeded(product_id: String) -> void:
	if BillingManager == null:
		return
	if product_id != BillingManager.PRODUCT_REMOVE_ADS:
		return
	_refresh_remove_ads_ui()
	_show_iap_status(tr("UI_IAP_REMOVE_ADS_OK"), Color(0.56, 1.0, 0.68, 1.0))


func _on_iap_purchase_pending(product_id: String) -> void:
	if BillingManager == null:
		return
	if product_id != BillingManager.PRODUCT_REMOVE_ADS:
		return
	_refresh_remove_ads_ui()
	_show_iap_status(tr("UI_IAP_PENDING"), Color(1.0, 0.88, 0.45, 1.0))


func _on_iap_purchase_cancelled(product_id: String) -> void:
	if BillingManager == null:
		return
	if product_id != BillingManager.PRODUCT_REMOVE_ADS:
		return
	_refresh_remove_ads_ui()
	_show_iap_status(tr("UI_IAP_CANCELLED"), Color(0.86, 0.90, 0.96, 1.0))


func _on_iap_purchase_failed(product_id: String, reason: String) -> void:
	if BillingManager == null:
		return
	if product_id != BillingManager.PRODUCT_REMOVE_ADS:
		return
	_refresh_remove_ads_ui()
	var msg := tr("UI_IAP_UNAVAILABLE") if reason == "unavailable" else tr("UI_IAP_FAILED")
	_show_iap_status(msg, Color(1.0, 0.56, 0.52, 1.0))


func _on_iap_restore_completed(status: int, _reason: String) -> void:
	if BillingManager == null:
		return
	_refresh_remove_ads_ui()
	if status == BillingManager.RestoreResult.FOUND:
		_show_iap_status(tr("UI_IAP_RESTORE_FOUND"), Color(0.56, 1.0, 0.68, 1.0))
	elif status == BillingManager.RestoreResult.EMPTY:
		_show_iap_status(tr("UI_IAP_RESTORE_EMPTY"), Color(0.86, 0.90, 0.96, 1.0))
	else:
		_show_iap_status(tr("UI_IAP_RESTORE_ERROR"), Color(1.0, 0.56, 0.52, 1.0))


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
	SceneTransition.change_scene("res://scenes/gameplay/gameplay_3d.tscn")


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
