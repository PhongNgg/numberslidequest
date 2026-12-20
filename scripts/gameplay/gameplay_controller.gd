extends Control

const RemoveAdsPopupScript := preload("res://scripts/ui/remove_ads_popup.gd")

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
@onready var difficulty_badge: TextureRect = $HUD/SafeMargin/RootVBox/KeyEnergyRow/KeyProgressBar/DifficultyBadge
@onready var right_buttons_col: VBoxContainer = $HUD/SafeMargin/RootVBox/TopRow/RightButtonsCol
@onready var sound_btn: Button = $HUD/SafeMargin/RootVBox/TopRow/RightButtonsCol/SoundBtn
@onready var mechanic_label: Label = $HUD/SafeMargin/RootVBox/MechanicHint
@onready var bottom_dock: PanelContainer = $HUD/SafeMargin/RootVBox/BottomDock
@onready var bottom_bar: HBoxContainer = $HUD/SafeMargin/RootVBox/BottomDock/BottomBar
@onready var guide_btn: Button = $HUD/SafeMargin/RootVBox/BottomDock/BottomBar/GuideCol/GuideBtn
@onready var hint_btn: Button = $HUD/SafeMargin/RootVBox/BottomDock/BottomBar/HintCol/HintBtn
@onready var hint_count_label: Label = $HUD/SafeMargin/RootVBox/BottomDock/BottomBar/HintCol/HintBtn/HintBadge/HintCountLabel
@onready var auto_solve_btn: Button = $HUD/SafeMargin/RootVBox/BottomDock/BottomBar/AutoSolveCol/AutoSolveBtn
@onready var auto_solve_count_label: Label = $HUD/SafeMargin/RootVBox/BottomDock/BottomBar/AutoSolveCol/AutoSolveBtn/AutoSolveBadge/AutoSolveCountLabel
@onready var undo_btn: Button = $HUD/SafeMargin/RootVBox/BottomDock/BottomBar/UndoCol/UndoBtn
@onready var reset_btn: Button = $HUD/SafeMargin/RootVBox/BottomDock/BottomBar/ResetCol/ResetBtn

@onready var guide_overlay: Control = $HUD/GuideOverlay
@onready var guide_title: Label = $HUD/GuideOverlay/Card/VBox/GuideTitle
@onready var guide_body: RichTextLabel = $HUD/GuideOverlay/Card/VBox/GuideBody
@onready var close_guide_btn: Button = $HUD/GuideOverlay/Card/VBox/CloseGuideBtn

@onready var ad_hint_overlay: Control = $HUD/AdHintOverlay
@onready var ad_hint_title: Label = $HUD/AdHintOverlay/Card/VBox/Title
@onready var ad_hint_desc: Label = $HUD/AdHintOverlay/Card/VBox/Desc
@onready var ad_hint_status: Label = $HUD/AdHintOverlay/Card/StatusLabel
@onready var ad_hint_watch_btn: Button = $HUD/AdHintOverlay/Card/VBox/WatchAdBtn
@onready var ad_hint_buy_btn: Button = $HUD/AdHintOverlay/Card/VBox/BuyAutoSolveBtn
@onready var ad_hint_close_btn: Button = $HUD/AdHintOverlay/Card/CloseXBtn
@onready var victory_panel: ColorRect = $HUD/VictoryOverlay
@onready var victory_card: Panel = $HUD/VictoryOverlay/Card
@onready var victory_ribbon: TextureRect = $HUD/VictoryOverlay/Card/VBox/VictoryRibbon
@onready var victory_title: Control = $HUD/VictoryOverlay/Card/VBox/VictoryRibbon/Title
@onready var victory_stats: Label = $HUD/VictoryOverlay/Card/VBox/StatsLabel
@onready var key_reward_box: Control = $HUD/VictoryOverlay/Card/VBox/KeyRewardBox
@onready var key_reward_hbox: HBoxContainer = $HUD/VictoryOverlay/Card/VBox/KeyRewardBox/KeyHBox
@onready var next_btn: Button = $HUD/VictoryOverlay/Card/VBox/NextBtn
@onready var celebration_fx: Control = $HUD/VictoryOverlay/CelebrationFX

const KORO_METRICS_PATH: String = "res://data/koro_sprite_metrics.tres"
const KORO_FOOT_PLANT_PX: float = 3.0         # Gentle positive Y sink so soles sit firmly on the rim face
const KORO_BOUNCE_PX: float = 10.0            # Upward-only idle bounce amplitude
const KORO_TOP_CLEARANCE_PX: float = 20.0     # Minimum gap between Koro's antler tips and KeyEnergyRow
const BOARD_5X5_BOTTOM_GAP_PX: float = 18.0   # Compact clearance above BottomDock so 5x5 blocks stay large
const BOARD_5X5_TILE_EDGE_MIN_PAD_PX: float = 10.0  # Safety margin so bottom-row 5x5 tiles never clip offscreen
const BOARD_5X5_TABLET_MAX_W: float = 1120.0  # Full 1080px phone width; caps width gently on wide tablets
const BOARD_5X5_MIN_CAM_DIST: float = 8.5     # Allow camera closer zoom for maximum 5x5 tile readability
const BOARD_STD_BOTTOM_GAP_PX: float = 34.0   # Clearance above BottomDock for 3x3 & 4x4 boards
const KORO_LAYOUT_EPSILON_PX: float = 0.5     # Minimum Y/size delta required to restart Koro idle bob tween
const MAX_HUD_LAYOUT_RETRIES: int = 4         # Max deferred frames to wait for HUD control rects to settle
const LOW_MOVES_WARNING_THRESHOLD: int = 5    # Switch move counter to urgent warning color
const NEAR_MISS_MAX_MANHATTAN: int = 8        # Board Manhattan distance threshold considered a Near-Miss
const REVIVE_SURGE_COST: int = 3              # Energy cost to revive for extra moves
const REVIVE_SURGE_EXTRA_MOVES: int = 10      # Extra moves granted when spending REVIVE_SURGE_COST energy
const MAX_REVIVES_PER_ATTEMPT: int = 2        # Cap revives per attempt so move-limit tension stays meaningful
const REWARD_ICON_SIZE_PX: float = 68.0         # Uniform icon size inside the gold reward plaque (<=3 chips)
const REWARD_ICON_SIZE_COMPACT_PX: float = 56.0 # Compact icon size so 4 chips fit comfortably in one row
const REWARD_CHIP_SEPARATION_PX: int = 10       # Spacing between reward icon and its "+N" count
const REWARD_CHIP_SEPARATION_COMPACT_PX: int = 6
const REWARD_BOX_SEPARATION_DEFAULT: int = 34   # Spacing between reward chips when <=3 items
const REWARD_BOX_SEPARATION_COMPACT: int = 18   # Spacing between reward chips when >=4 items
const REWARD_FONT_SIZE_DEFAULT: int = 38
const REWARD_FONT_SIZE_COMPACT: int = 34
const VICTORY_RIBBON_FALLBACK_SIZE: Vector2 = Vector2(620.0, 196.0)
const QUICK_CELEBRATION_WAIT_S: float = 1.42  # Normal level quick celebration hold before advancing
const REWARD_CELEBRATION_WAIT_S: float = 2.15 # Extended hold so flying Koro rewards land & bounce HintBtn before fade

const MECHANIC_COLOR_DEFAULT: Color = Color(1.0, 0.96, 0.82, 0.96)
const MECHANIC_COLOR_WARN: Color = Color(1.0, 0.22, 0.18, 1.0)
const MECHANIC_WARN_BLINK_MIN_ALPHA: float = 0.28
const MECHANIC_WARN_BLINK_HALF_PERIOD_S: float = 0.34

const BLUE_PILL_BTN_PATH: String = "res://assets/textures/04_ui_ribbons_buttons/ui_button_blue_pill.webp"

const PLANET_MOVE_LIMIT_TEXT: Dictionary = {
	"kim": {
		"countdown": "MOVE_LIMIT_KIM_COUNTDOWN",
		"fail": "MOVE_LIMIT_KIM_FAIL",
	},
	"moc": {
		"countdown": "MOVE_LIMIT_MOC_COUNTDOWN",
		"fail": "MOVE_LIMIT_MOC_FAIL",
	},
	"thuy": {
		"countdown": "MOVE_LIMIT_THUY_COUNTDOWN",
		"fail": "MOVE_LIMIT_THUY_FAIL",
	},
	"hoa": {
		"countdown": "MOVE_LIMIT_HOA_COUNTDOWN",
		"fail": "MOVE_LIMIT_HOA_FAIL",
	},
	"tho": {
		"countdown": "MOVE_LIMIT_THO_COUNTDOWN",
		"fail": "MOVE_LIMIT_THO_FAIL",
	},
	"trai_dat": {
		"countdown": "MOVE_LIMIT_TRAI_DAT_COUNTDOWN",
		"fail": "MOVE_LIMIT_TRAI_DAT_FAIL",
	},
}

const DIFF_BADGE_HARD_PATH: String = "res://assets/textures/tile_modifiers/diff_hard.webp"
const DIFF_BADGE_SUPER_HARD_PATH: String = "res://assets/textures/tile_modifiers/diff_super_hard.webp"
const DIFF_BADGE_EXTREME_PATH: String = "res://assets/textures/tile_modifiers/diff_extreme.webp"
const DIFF_BADGE_SUPER_HARD_SCALE: Vector2 = Vector2(1.07, 1.07)
const DIFF_BADGE_SUPER_HARD_HALF_PERIOD_S: float = 0.60   # 1.2s full breath cycle
const DIFF_BADGE_EXTREME_SCALE: Vector2 = Vector2(1.10, 1.10)
const DIFF_BADGE_EXTREME_HALF_PERIOD_S: float = 0.475     # 0.95s full pulse cycle
const DIFF_BADGE_EXTREME_GLOW_MODULATE: Color = Color(1.20, 1.15, 1.26, 1.0)

var _koro_metrics: KoroSpriteMetrics = null
var _hud_layout_retries: int = 0
var _revive_box: VBoxContainer = null
var _revive_ad_btn: Button = null
var _revive_surge_btn: Button = null
var _revive_surge_cost_label: Label = null
var _revive_surge_moves_label: Label = null
var _ad_energy_exchange_btn: Button = null
var _revives_used: int = 0
var _is_fail_modal: bool = false
var _current_tier: String = "normal"
var _current_attempts: int = 1
var _used_auto_solve: bool = false
var _ad_modal_mode: String = "hint"

var _koro_idle_tex: Texture2D
var _koro_cheer_tex: Texture2D
var _sound_on_tex: Texture2D
var _sound_off_tex: Texture2D
var _sound_on_normal_sb: StyleBoxTexture
var _sound_on_pressed_sb: StyleBoxTexture
var _sound_off_normal_sb: StyleBoxTexture
var _sound_off_pressed_sb: StyleBoxTexture
var _reward_hint_tex: Texture2D
var _reward_key_tex: Texture2D
var _reward_seed_tex: Texture2D
var _reward_energy_tex: Texture2D
var _reward_auto_solve_tex: Texture2D
var _blue_pill_tex: Texture2D
var _diff_hard_tex: Texture2D
var _diff_super_hard_tex: Texture2D
var _diff_extreme_tex: Texture2D
var _bg_cache: Dictionary = {}
var _ribbon_cache: Dictionary = {}
var _koro_base_y: float = 0.0
var _koro_size_px: float = 240.0
var _koro_is_cheering: bool = false
var _koro_layout_initialized: bool = false
var _koro_tween: Tween
var _koro_jump_tween: Tween
var _mechanic_warn_tween: Tween
var _difficulty_badge_tween: Tween
var _layout_dirty: bool = false
var _pending_ending: bool = false
var _pending_planet_map: bool = false
var _advance_gen: int = 0
var cached_hint_path: Array[Vector2i] = []
var is_auto_solving: bool = false
var _no_ads_btn: Button = null
var _remove_ads_popup: Control = null
var _pending_soft_offer: bool = false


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
	_sound_on_tex = _load_tex_safe("res://assets/textures/02_icon_buttons/btn_icon_sound_on.webp")
	if _sound_on_tex != null:
		_sound_on_normal_sb = StyleBoxTexture.new()
		_sound_on_normal_sb.texture = _sound_on_tex
		_sound_on_pressed_sb = StyleBoxTexture.new()
		_sound_on_pressed_sb.texture = _sound_on_tex
		_sound_on_pressed_sb.modulate_color = Color(0.84, 0.78, 0.68, 1.0)
	_blue_pill_tex = _load_tex_safe(BLUE_PILL_BTN_PATH)
	_setup_koro_contact_shadow()
	_setup_revive_controls()
	_setup_ad_energy_exchange_button()
	_setup_no_ads_button()

	_on_viewport_resized()
	get_viewport().size_changed.connect(_on_viewport_resized)
	if viewport_container != null:
		viewport_container.resized.connect(_on_viewport_resized)

	board.move_made.connect(_on_move_made)
	board.player_slid.connect(_on_player_slid)
	board.board_solved.connect(_on_board_solved)
	board.board_failed_limit.connect(_on_board_failed)
	board.board_layout_changed.connect(_on_board_layout_changed)
	AdService.rewarded_ad_completed.connect(_on_ad_reward_received)
	AdService.rewarded_revive_completed.connect(_on_ad_revive_received)
	AdService.rewarded_auto_solve_completed.connect(_on_ad_auto_solve_received)
	AdService.rewarded_ad_failed.connect(_on_ad_failed)
	AdService.rewarded_ad_dismissed.connect(_on_ad_dismissed)
	AdService.banner_height_changed.connect(_on_banner_height_changed)
	AdService.interstitial_ad_closed.connect(_on_interstitial_ad_closed)
	AdService.show_banner()
	GameState.ads_removed_changed.connect(_on_ads_removed_changed)
	if BillingManager != null:
		BillingManager.purchase_succeeded.connect(_on_iap_purchase_succeeded)
		BillingManager.purchase_pending.connect(_on_iap_purchase_pending)
		BillingManager.purchase_cancelled.connect(_on_iap_purchase_cancelled)
		BillingManager.purchase_failed.connect(_on_iap_purchase_failed)
		BillingManager.product_price_updated.connect(_on_iap_price_updated)

	victory_panel.visible = false
	celebration_fx.stop_and_hide()
	guide_overlay.visible = false
	ad_hint_overlay.visible = false

	_start_level(GameState.current_planet_id, GameState.current_level_num, false)
	_request_layout()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		var meta := GameState.get_planet_meta(GameState.current_planet_id)
		chapter_label.set("text", str(meta["name"]).to_upper())
		if _revive_ad_btn != null:
			_revive_ad_btn.text = tr("UI_REVIVE_WATCH_AD") % AdService.REWARD_REVIVE_MOVES_PER_AD
		if _revive_surge_moves_label != null:
			_revive_surge_moves_label.text = tr("UI_REVIVE_SURGE_MOVES") % REVIVE_SURGE_EXTRA_MOVES
		if ad_hint_overlay != null and ad_hint_overlay.visible:
			_refresh_ad_energy_exchange_button()
		_on_viewport_resized()


func _exit_tree() -> void:
	_set_mechanic_warn_blink(false)
	_stop_difficulty_badge_tween()
	if AdService != null:
		if AdService.rewarded_ad_completed.is_connected(_on_ad_reward_received):
			AdService.rewarded_ad_completed.disconnect(_on_ad_reward_received)
		if AdService.rewarded_revive_completed.is_connected(_on_ad_revive_received):
			AdService.rewarded_revive_completed.disconnect(_on_ad_revive_received)
		if AdService.rewarded_auto_solve_completed.is_connected(_on_ad_auto_solve_received):
			AdService.rewarded_auto_solve_completed.disconnect(_on_ad_auto_solve_received)
		if AdService.rewarded_ad_failed.is_connected(_on_ad_failed):
			AdService.rewarded_ad_failed.disconnect(_on_ad_failed)
		if AdService.rewarded_ad_dismissed.is_connected(_on_ad_dismissed):
			AdService.rewarded_ad_dismissed.disconnect(_on_ad_dismissed)
		if AdService.banner_height_changed.is_connected(_on_banner_height_changed):
			AdService.banner_height_changed.disconnect(_on_banner_height_changed)
		if AdService.interstitial_ad_closed.is_connected(_on_interstitial_ad_closed):
			AdService.interstitial_ad_closed.disconnect(_on_interstitial_ad_closed)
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
		if BillingManager.product_price_updated.is_connected(_on_iap_price_updated):
			BillingManager.product_price_updated.disconnect(_on_iap_price_updated)


func _stop_difficulty_badge_tween() -> void:
	if _difficulty_badge_tween != null and _difficulty_badge_tween.is_valid():
		_difficulty_badge_tween.kill()
	_difficulty_badge_tween = null
	if difficulty_badge != null:
		difficulty_badge.scale = Vector2.ONE
		difficulty_badge.modulate = Color.WHITE


func _update_difficulty_badge(tier: String) -> void:
	_current_tier = tier
	_stop_difficulty_badge_tween()
	if difficulty_badge == null:
		return
	if difficulty_badge.size.x > 0.0 and difficulty_badge.size.y > 0.0:
		difficulty_badge.pivot_offset = difficulty_badge.size * 0.5
	match tier:
		"hard":
			if _diff_hard_tex == null:
				_diff_hard_tex = _load_tex_safe(DIFF_BADGE_HARD_PATH)
			if _diff_hard_tex == null:
				difficulty_badge.visible = false
				return
			difficulty_badge.texture = _diff_hard_tex
			difficulty_badge.visible = true
		"super_hard":
			if _diff_super_hard_tex == null:
				_diff_super_hard_tex = _load_tex_safe(DIFF_BADGE_SUPER_HARD_PATH)
			if _diff_super_hard_tex == null:
				difficulty_badge.visible = false
				return
			difficulty_badge.texture = _diff_super_hard_tex
			difficulty_badge.visible = true
			_difficulty_badge_tween = create_tween().set_loops()
			_difficulty_badge_tween.tween_property(
				difficulty_badge,
				"scale",
				DIFF_BADGE_SUPER_HARD_SCALE,
				DIFF_BADGE_SUPER_HARD_HALF_PERIOD_S
			).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			_difficulty_badge_tween.tween_property(
				difficulty_badge,
				"scale",
				Vector2.ONE,
				DIFF_BADGE_SUPER_HARD_HALF_PERIOD_S
			).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		"ultra_hard", "extreme", "boss":
			if _diff_extreme_tex == null:
				_diff_extreme_tex = _load_tex_safe(DIFF_BADGE_EXTREME_PATH)
			if _diff_extreme_tex == null:
				difficulty_badge.visible = false
				return
			difficulty_badge.texture = _diff_extreme_tex
			difficulty_badge.visible = true
			_difficulty_badge_tween = create_tween().set_loops()
			_difficulty_badge_tween.tween_property(
				difficulty_badge,
				"scale",
				DIFF_BADGE_EXTREME_SCALE,
				DIFF_BADGE_EXTREME_HALF_PERIOD_S
			).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			_difficulty_badge_tween.parallel().tween_property(
				difficulty_badge,
				"modulate",
				DIFF_BADGE_EXTREME_GLOW_MODULATE,
				DIFF_BADGE_EXTREME_HALF_PERIOD_S
			).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			_difficulty_badge_tween.tween_property(
				difficulty_badge,
				"scale",
				Vector2.ONE,
				DIFF_BADGE_EXTREME_HALF_PERIOD_S
			).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			_difficulty_badge_tween.parallel().tween_property(
				difficulty_badge,
				"modulate",
				Color.WHITE,
				DIFF_BADGE_EXTREME_HALF_PERIOD_S
			).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_:
			difficulty_badge.visible = false


func _setup_revive_controls() -> void:
	if next_btn == null:
		return
	var vbox := next_btn.get_parent()
	if vbox == null:
		return
	_revive_box = VBoxContainer.new()
	_revive_box.name = "ReviveActionsBox"
	_revive_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_revive_box.add_theme_constant_override("separation", 16)
	_revive_box.visible = false

	_revive_surge_btn = _create_revive_button("")
	_populate_revive_surge_button_content(_revive_surge_btn)
	_revive_surge_btn.pressed.connect(_on_revive_surge_pressed)
	_revive_box.add_child(_revive_surge_btn)

	_revive_ad_btn = _create_revive_button(
		tr("UI_REVIVE_WATCH_AD") % AdService.REWARD_REVIVE_MOVES_PER_AD
	)
	_revive_ad_btn.pressed.connect(_on_revive_ad_pressed)
	_revive_box.add_child(_revive_ad_btn)

	vbox.add_child(_revive_box)
	vbox.move_child(_revive_box, next_btn.get_index())


func _create_revive_button(label_text: String) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(470, 108)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.add_theme_font_size_override("font_size", 28)
	btn.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
	btn.add_theme_color_override("font_outline_color", Color(0.05, 0.14, 0.32, 1.0))
	btn.add_theme_constant_override("outline_size", 6)

	if _blue_pill_tex != null:
		var normal_sb := StyleBoxTexture.new()
		normal_sb.texture = _blue_pill_tex
		normal_sb.content_margin_left = 34.0
		normal_sb.content_margin_top = 12.0
		normal_sb.content_margin_right = 34.0
		normal_sb.content_margin_bottom = 16.0

		var pressed_sb := StyleBoxTexture.new()
		pressed_sb.texture = _blue_pill_tex
		pressed_sb.content_margin_left = 34.0
		pressed_sb.content_margin_top = 14.0
		pressed_sb.content_margin_right = 34.0
		pressed_sb.content_margin_bottom = 14.0
		pressed_sb.modulate_color = Color(0.82, 0.90, 1.0, 1.0)

		var disabled_sb := StyleBoxTexture.new()
		disabled_sb.texture = _blue_pill_tex
		disabled_sb.content_margin_left = 34.0
		disabled_sb.content_margin_top = 12.0
		disabled_sb.content_margin_right = 34.0
		disabled_sb.content_margin_bottom = 16.0
		disabled_sb.modulate_color = Color(0.62, 0.68, 0.78, 0.85)

		btn.add_theme_stylebox_override("normal", normal_sb)
		btn.add_theme_stylebox_override("hover", normal_sb)
		btn.add_theme_stylebox_override("pressed", pressed_sb)
		btn.add_theme_stylebox_override("disabled", disabled_sb)
	return btn


func _populate_revive_surge_button_content(btn: Button) -> void:
	var content := HBoxContainer.new()
	content.name = "Content"
	content.set_anchors_preset(Control.PRESET_FULL_RECT)
	content.offset_left = 28.0
	content.offset_top = 10.0
	content.offset_right = -28.0
	content.offset_bottom = -14.0
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 8)

	var cost_lbl := Label.new()
	cost_lbl.name = "Label"
	cost_lbl.text = str(REVIVE_SURGE_COST)
	_revive_surge_cost_label = cost_lbl
	cost_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cost_lbl.add_theme_font_size_override("font_size", 32)
	cost_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.56, 1.0))
	cost_lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.14, 0.32, 1.0))
	cost_lbl.add_theme_constant_override("outline_size", 6)
	content.add_child(cost_lbl)

	var icon_ctrl: Control
	if _reward_energy_tex == null:
		_reward_energy_tex = _load_tex_safe("res://assets/textures/02_icon_buttons/icon_energy.webp")
	if _reward_energy_tex != null:
		var tr := TextureRect.new()
		tr.texture = _reward_energy_tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_ctrl = tr
	else:
		icon_ctrl = RewardEnergyIcon.new()
	icon_ctrl.custom_minimum_size = Vector2(46.0, 46.0)
	icon_ctrl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(icon_ctrl)

	var moves_lbl := Label.new()
	moves_lbl.name = "LabelMoves"
	moves_lbl.text = tr("UI_REVIVE_SURGE_MOVES") % REVIVE_SURGE_EXTRA_MOVES
	_revive_surge_moves_label = moves_lbl
	moves_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	moves_lbl.add_theme_font_size_override("font_size", 30)
	moves_lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
	moves_lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.14, 0.32, 1.0))
	moves_lbl.add_theme_constant_override("outline_size", 6)
	content.add_child(moves_lbl)

	btn.add_child(content)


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
	if not is_auto_solving and not victory_panel.visible and not guide_overlay.visible and not ad_hint_overlay.visible and not (_remove_ads_popup != null and _remove_ads_popup.visible):
		board.handle_screen_input(event, camera)


func _on_banner_height_changed(_height_px: int) -> void:
	_on_viewport_resized()


func _on_viewport_resized() -> void:
	var vp := get_viewport()
	ResponsiveUI.apply_safe_and_responsive_margins(safe_margin, vp, 24, 28, 36 + AdService.get_banner_safe_height())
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


func _setup_no_ads_button() -> void:
	if _no_ads_btn != null or right_buttons_col == null:
		return
	_no_ads_btn = RemoveAdsPopupScript.create_no_ads_button()
	_no_ads_btn.name = "NoAdsBtn"
	_no_ads_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var ads_removed := GameState.is_ads_removed()
	_no_ads_btn.visible = not ads_removed
	_no_ads_btn.disabled = ads_removed
	_no_ads_btn.pressed.connect(_on_no_ads_btn_pressed)
	right_buttons_col.add_child(_no_ads_btn)


func _on_no_ads_btn_pressed() -> void:
	if GameState.is_ads_removed() or is_auto_solving or victory_panel.visible or guide_overlay.visible or ad_hint_overlay.visible:
		return
	if (board != null and not board.input_enabled) or _pending_ending or _pending_planet_map:
		return
	if AdService.is_ad_in_progress():
		return
	if BillingManager != null and BillingManager.is_busy():
		return
	AudioManager.play_sfx("snap", 1.0, -4.0)
	_open_remove_ads_popup(false)


func _open_remove_ads_popup(is_soft_offer: bool) -> void:
	if GameState.is_ads_removed():
		return
	if _remove_ads_popup == null:
		var hud := get_node_or_null("HUD")
		if hud == null:
			return
		_remove_ads_popup = RemoveAdsPopupScript.new()
		hud.add_child(_remove_ads_popup)
		_remove_ads_popup.connect("closed", _on_remove_ads_popup_closed)
	if board != null:
		board.input_enabled = false
	_remove_ads_popup.call("open", is_soft_offer)


func _on_remove_ads_popup_closed() -> void:
	if board == null:
		return
	if is_auto_solving or victory_panel.visible or guide_overlay.visible or ad_hint_overlay.visible or _pending_ending or _pending_planet_map:
		return
	board.input_enabled = true


func _on_ads_removed_changed(removed: bool) -> void:
	if _no_ads_btn != null:
		_no_ads_btn.visible = not removed
		_no_ads_btn.disabled = removed
	if removed:
		_pending_soft_offer = false


func _on_interstitial_ad_closed(shown: bool) -> void:
	if not shown:
		return
	if GameState.can_show_remove_ads_soft_offer():
		_pending_soft_offer = true
		call_deferred("_schedule_pending_soft_offer")
	elif OS.is_debug_build():
		print("[SoftOffer] not eligible after interstitial: inter=%d/%d ads_removed=%s" % [
			GameState.session_interstitials_shown,
			GameState.REMOVE_ADS_SOFT_OFFER_AFTER_INTERSTITIALS,
			str(GameState.is_ads_removed()),
		])


func _schedule_pending_soft_offer() -> void:
	if not _pending_soft_offer or not is_inside_tree():
		return
	var gen := _advance_gen
	var tree := get_tree()
	if tree == null:
		return
	tree.create_timer(0.55).timeout.connect(func() -> void:
		if not is_inside_tree() or gen != _advance_gen:
			return
		_try_show_pending_soft_offer()
	, CONNECT_ONE_SHOT)


func _try_show_pending_soft_offer() -> void:
	if not _pending_soft_offer or not is_inside_tree():
		return
	_pending_soft_offer = false
	if GameState.is_ads_removed():
		if OS.is_debug_build():
			print("[SoftOffer] skipped: ads_removed")
		return
	if _pending_ending or _pending_planet_map:
		if OS.is_debug_build():
			print("[SoftOffer] skipped: pending_transition")
		return
	if is_auto_solving:
		if OS.is_debug_build():
			print("[SoftOffer] skipped: auto_solving")
		return
	if victory_panel.visible or guide_overlay.visible or ad_hint_overlay.visible:
		if OS.is_debug_build():
			print("[SoftOffer] skipped: modal_open (victory=%s guide=%s ad_hint=%s)" % [
				str(victory_panel.visible), str(guide_overlay.visible), str(ad_hint_overlay.visible)
			])
		return
	if AdService.is_ad_in_progress():
		if OS.is_debug_build():
			print("[SoftOffer] skipped: ad_in_progress")
		return
	if BillingManager == null:
		if OS.is_debug_build():
			print("[SoftOffer] skipped: billing_null")
		return
	if not BillingManager.is_store_ready() and not OS.is_debug_build():
		return
	if BillingManager.is_busy():
		if OS.is_debug_build():
			print("[SoftOffer] skipped: billing_busy")
		return
	if _remove_ads_popup != null and _remove_ads_popup.visible:
		if OS.is_debug_build():
			print("[SoftOffer] skipped: popup_already_open")
		return
	if OS.is_debug_build():
		print("[SoftOffer] showing soft-offer popup (session_interstitials=%d)" % GameState.session_interstitials_shown)
	GameState.mark_remove_ads_soft_offer_shown()
	_log_telemetry("iap_remove_ads_soft_offer_shown", {"session_interstitials": GameState.session_interstitials_shown})
	_open_remove_ads_popup(true)


func _resize_bottom_hud_buttons(vp: Viewport) -> void:
	if vp == null or bottom_bar == null:
		return
	var vp_w := vp.get_visible_rect().size.x
	var side_pad := float(safe_margin.get_theme_constant("margin_left")) + float(safe_margin.get_theme_constant("margin_right"))
	var dock_pad := 52.0
	if bottom_dock != null:
		var dock_sb := bottom_dock.get_theme_stylebox("panel")
		if dock_sb != null:
			dock_pad = dock_sb.get_margin(SIDE_LEFT) + dock_sb.get_margin(SIDE_RIGHT) + 8.0
	var avail_w := maxf(480.0, vp_w - side_pad - dock_pad)
	var sep := clampi(int(round(avail_w * 0.012)), 8, 16)
	bottom_bar.add_theme_constant_override("separation", sep)
	var btn_sz := clampf(floor((avail_w - float(sep * 4)) / 5.0), 116.0, 180.0)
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
		# Push the left/right midpoints of the board frame flush against the screen edges to maximize tile size,
		# while guaranteeing bottom-row playable tiles stay safely inside the viewport and above BottomDock.
		var target_board_w := minf(vp_size.x, BOARD_5X5_TABLET_MAX_W)
		var max_play_w := maxf(1.0, target_board_w - BOARD_5X5_TILE_EDGE_MIN_PAD_PX * 2.0)
		var max_board_bottom_y := bottom_dock_top - BOARD_5X5_BOTTOM_GAP_PX
		var avail_board_h := maxf(320.0, max_board_bottom_y - min_top_rim_y)

		var metrics := board.get_frame_metrics()
		var inner_half_x := Board3D.BOARD_WORLD_SPAN * 0.5 + 0.07
		var side_mid_half_w := lerpf(inner_half_x, float(metrics["outer_half_x"]), 0.5)
		var fill_ratio := clampf(target_board_w / vp_size.x, 0.45, 1.0)
		var dist := maxf(BOARD_5X5_MIN_CAM_DIST, (side_mid_half_w / fill_ratio) / maxf(0.05, tan_half_v * aspect))
		var look_z := board.global_position.z - 0.55

		var p_left_w := board.get_frame_side_mid_left_world_pos()
		var p_right_w := board.get_frame_side_mid_right_world_pos()
		var p_play_l_w := board.get_playable_bottom_left_world_pos()
		var p_play_r_w := board.get_playable_bottom_right_world_pos()
		var p_rim_w := board.get_top_rim_world_pos()
		var p_bot_w := board.get_bottom_outer_world_pos()
		var rim_to_bot_z := maxf(1.0, p_bot_w.z - p_rim_w.z)

		for _iter in range(5):
			_apply_camera_rig(dist, look_z)
			var cur_w := absf(_project_world_to_hud(p_right_w).x - _project_world_to_hud(p_left_w).x)
			var play_w := absf(_project_world_to_hud(p_play_r_w).x - _project_world_to_hud(p_play_l_w).x)
			var cur_rim_y := _project_world_to_hud(p_rim_w).y
			var cur_bot_y := _project_world_to_hud(p_bot_w).y
			var cur_h := maxf(1.0, cur_bot_y - cur_rim_y)

			var scale_h := maxf(cur_w / maxf(1.0, target_board_w), play_w / max_play_w)
			var scale_v := cur_h / avail_board_h
			dist = maxf(BOARD_5X5_MIN_CAM_DIST, dist * maxf(scale_h, scale_v))

			_apply_camera_rig(dist, look_z)
			cur_rim_y = _project_world_to_hud(p_rim_w).y
			cur_bot_y = _project_world_to_hud(p_bot_w).y
			cur_h = maxf(1.0, cur_bot_y - cur_rim_y)

			# Vertically balance the (Koro + 5x5 board) composition between KeyEnergyRow and BottomDock
			# while strictly honoring bottom clearance and Koro top headroom.
			var extra_v := maxf(0.0, avail_board_h - cur_h)
			var desired_bot_y := minf(max_board_bottom_y, min_top_rim_y + cur_h + extra_v * 0.56)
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
	AdService.on_level_started()
	is_auto_solving = false
	cached_hint_path.clear()
	_set_action_buttons_disabled(false)
	GameState.current_planet_id = planet_id
	GameState.current_level_num = level_num
	ResponsiveUI.hide_modal_immediate(victory_panel, victory_card)
	victory_card.visible = true
	celebration_fx.stop_and_hide()
	ResponsiveUI.hide_modal_immediate(ad_hint_overlay, ad_hint_overlay.get_node_or_null("Card") as Control)
	if _revive_box != null:
		_revive_box.visible = false
	_revives_used = 0
	_is_fail_modal = false
	_used_auto_solve = false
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
	_set_mechanic_warn_blink(false)
	mechanic_label.text = ""
	_apply_planet_hud_theme(meta)
	_update_key_energy_bar(planet_id)
	_refresh_hint_button()
	_refresh_auto_solve_button()
	_refresh_sound_button()

	var bg_path: String = str(meta.get("bg_texture", "res://assets/textures/01_backdrops/bg_planet_kim.webp"))
	if not _bg_cache.has(bg_path):
		var bg_tex: Texture2D = null
		var bg_st := ResourceLoader.load_threaded_get_status(bg_path)
		if bg_st == ResourceLoader.THREAD_LOAD_LOADED or bg_st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			bg_tex = ResourceLoader.load_threaded_get(bg_path) as Texture2D
		if bg_tex == null:
			bg_tex = _load_tex_safe(bg_path)
		if bg_tex != null:
			_bg_cache.clear()
			_bg_cache[bg_path] = bg_tex
	if _bg_cache.has(bg_path):
		bg_rect.texture = _bg_cache[bg_path]

	var lvl_data := GameState.get_level_data(planet_id, level_num)
	_update_difficulty_badge(str(lvl_data.get("tier", "normal")))
	_current_attempts = GameState.record_level_attempt(planet_id, level_num, false)
	_log_telemetry("level_start", {
		"attempt": _current_attempts,
		"par_moves": int(lvl_data.get("par_moves", 0)),
		"move_limit": int(lvl_data.get("modifiers", {}).get("move_limit", 0)),
	})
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
		var rtex: Texture2D = null
		var rb_st := ResourceLoader.load_threaded_get_status(ribbon_path)
		if rb_st == ResourceLoader.THREAD_LOAD_LOADED or rb_st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			rtex = ResourceLoader.load_threaded_get(ribbon_path) as Texture2D
		if rtex == null:
			rtex = _load_tex_safe(ribbon_path)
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

	if key_progress_bar.has_theme_stylebox_override("fill"):
		var cur_fill := key_progress_bar.get_theme_stylebox("fill")
		if cur_fill is StyleBoxFlat:
			(cur_fill as StyleBoxFlat).bg_color = accent
	else:
		var fill_sb := key_progress_bar.get_theme_stylebox("fill")
		if fill_sb is StyleBoxFlat:
			var dup_fill := fill_sb.duplicate() as StyleBoxFlat
			dup_fill.bg_color = accent
			key_progress_bar.add_theme_stylebox_override("fill", dup_fill)
	if bottom_dock.has_theme_stylebox_override("panel"):
		var cur_dock := bottom_dock.get_theme_stylebox("panel")
		if cur_dock is StyleBoxFlat:
			(cur_dock as StyleBoxFlat).border_color = Color(accent.r, accent.g, accent.b, 0.82)
	else:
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
	hint_count_label.text = str(left) if left > 0 else "+%d" % AdService.REWARD_HINTS_PER_AD


func _refresh_auto_solve_button() -> void:
	var left := GameState.get_auto_solves_remaining()
	auto_solve_btn.text = ""
	if auto_solve_count_label != null:
		auto_solve_count_label.text = str(left) if left > 0 else "+%d" % AdService.REWARD_AUTO_SOLVES_PER_AD


const HUD_BUTTON_GUIDES: Dictionary = {
	"hud_hint": {
		"title": "HUD_GUIDE_HINT_TITLE",
		"body": "HUD_GUIDE_HINT_BODY",
	},
	"hud_auto_solve": {
		"title": "HUD_GUIDE_AUTO_SOLVE_TITLE",
		"body": "HUD_GUIDE_AUTO_SOLVE_BODY",
	},
	"hud_undo": {
		"title": "HUD_GUIDE_UNDO_TITLE",
		"body": "HUD_GUIDE_UNDO_BODY",
	},
	"hud_reset": {
		"title": "HUD_GUIDE_RESET_TITLE",
		"body": "HUD_GUIDE_RESET_BODY",
	},
}


func _get_chapter_guide_key(planet_id: String) -> String:
	return "%s_%s" % [planet_id, GameState.get_difficulty()]


func _open_guide(planet_id: String) -> void:
	var guide := GameState.get_chapter_guide(planet_id)
	guide_title.text = str(guide.get("title", tr("GUIDE_DEFAULT_TITLE")))
	guide_body.text = str(guide.get("body", ""))
	close_guide_btn.text = tr("UI_GUIDE_START_BTN")
	ResponsiveUI.animate_modal_open(guide_overlay, guide_overlay.get_node_or_null("Card") as Control, true)
	GameState.mark_guide_seen(_get_chapter_guide_key(planet_id))


func _show_hud_guide_if_first_time(guide_key: String) -> bool:
	if GameState.has_seen_guide(guide_key):
		return false
	var info: Dictionary = HUD_BUTTON_GUIDES.get(guide_key, {})
	if info.is_empty():
		return false
	guide_title.text = tr(str(info["title"]))
	guide_body.text = tr(str(info["body"]))
	close_guide_btn.text = tr("UI_GUIDE_OK_BTN")
	ResponsiveUI.animate_modal_open(guide_overlay, guide_overlay.get_node_or_null("Card") as Control, true)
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


func _get_move_limit_text(key: String, fallback_key: String) -> String:
	var cfg: Dictionary = PLANET_MOVE_LIMIT_TEXT.get(GameState.current_planet_id, {})
	return tr(str(cfg.get(key, fallback_key)))


func _set_mechanic_warn_blink(active: bool) -> void:
	if mechanic_label == null:
		return
	if active:
		mechanic_label.add_theme_color_override("font_color", MECHANIC_COLOR_WARN)
		if _mechanic_warn_tween == null or not _mechanic_warn_tween.is_running():
			mechanic_label.modulate = Color.WHITE
			_mechanic_warn_tween = create_tween().set_loops()
			_mechanic_warn_tween.tween_property(mechanic_label, "modulate:a", MECHANIC_WARN_BLINK_MIN_ALPHA, MECHANIC_WARN_BLINK_HALF_PERIOD_S).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			_mechanic_warn_tween.tween_property(mechanic_label, "modulate:a", 1.0, MECHANIC_WARN_BLINK_HALF_PERIOD_S).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:
		if _mechanic_warn_tween != null and _mechanic_warn_tween.is_running():
			_mechanic_warn_tween.kill()
		_mechanic_warn_tween = null
		mechanic_label.modulate = Color.WHITE
		mechanic_label.add_theme_color_override("font_color", MECHANIC_COLOR_DEFAULT)


func _on_move_made(_moves: int, remaining_limit: int) -> void:
	if is_auto_solving:
		return
	if remaining_limit >= 0:
		mechanic_label.text = _get_move_limit_text("countdown", "MOVE_LIMIT_DEFAULT_COUNTDOWN") % remaining_limit
		_set_mechanic_warn_blink(remaining_limit <= LOW_MOVES_WARNING_THRESHOLD)
	else:
		_set_mechanic_warn_blink(false)


func _on_player_slid(tile_pos: Vector2i, chain_len: int) -> void:
	if not cached_hint_path.is_empty():
		if chain_len == 1 and cached_hint_path[0] == tile_pos:
			cached_hint_path.pop_front()
		else:
			cached_hint_path.clear()


func _log_telemetry(event_name: String, extra: Dictionary = {}) -> void:
	var is_test := GameState.save_path == GameState.TEST_SAVE_PATH
	var path := LevelTelemetry.resolve_log_path(is_test)
	LevelTelemetry.log_event(
		event_name,
		GameState.get_difficulty(),
		GameState.current_planet_id,
		GameState.current_level_num,
		_current_tier,
		extra,
		path
	)


func _format_reward_summary(result: Dictionary) -> String:
	var parts: Array[String] = []
	var rh := int(result.get("reward_hints", 0))
	var rs := int(result.get("reward_surges", 0))
	var ra := int(result.get("reward_auto_solves", 0))
	if rh > 0:
		parts.append(tr("UI_REWARD_HINTS") % rh)
	if rs > 0:
		parts.append(tr("UI_REWARD_ENERGY") % rs)
	if ra > 0:
		parts.append(tr("UI_REWARD_AUTO_SOLVE") % ra)
	return ", ".join(parts)


func _populate_victory_reward_box(result: Dictionary, is_ending: bool) -> bool:
	if key_reward_hbox == null:
		return false
	for child in key_reward_hbox.get_children():
		key_reward_hbox.remove_child(child)
		child.queue_free()

	var awarded_key := bool(result.get("awarded_key", false))
	var rh := int(result.get("reward_hints", 0))
	var rs := int(result.get("reward_surges", 0))
	var ra := int(result.get("reward_auto_solves", 0))
	_ensure_reward_textures()
	if is_ending and _reward_seed_tex == null:
		_reward_seed_tex = _load_tex_safe("res://assets/textures/02_characters_props/seed_of_life.webp")
	var key_tex := _reward_seed_tex if (is_ending and _reward_seed_tex != null) else _reward_key_tex

	var total_chips := (1 if awarded_key else 0) + (1 if rh > 0 else 0) + (1 if rs > 0 else 0) + (1 if ra > 0 else 0)
	var compact := total_chips >= 4
	key_reward_hbox.add_theme_constant_override(
		"separation",
		REWARD_BOX_SEPARATION_COMPACT if compact else REWARD_BOX_SEPARATION_DEFAULT
	)

	if awarded_key:
		_add_reward_chip_texture(key_tex, "+1", compact)
	if rh > 0:
		_add_reward_chip_texture(_reward_hint_tex, "+%d" % rh, compact)
	if rs > 0:
		_add_reward_chip_energy("+%d" % rs, compact)
	if ra > 0:
		_add_reward_chip_texture(_reward_auto_solve_tex, "+%d" % ra, compact)

	if total_chips == 0:
		# Chapter finale replay: rewards already claimed, show owned planet key badge instead of hiding the plaque
		_add_reward_chip_texture(key_tex, "1/1", false)
		key_reward_box.modulate = Color(1.0, 0.96, 0.88, 0.88)
		return true

	key_reward_box.modulate = Color.WHITE
	return true


func _add_reward_chip_texture(tex: Texture2D, amount_text: String, compact: bool = false) -> void:
	var icon_px := REWARD_ICON_SIZE_COMPACT_PX if compact else REWARD_ICON_SIZE_PX
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(icon_px, icon_px)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.texture = tex
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_append_reward_chip(icon, amount_text, compact)


func _add_reward_chip_energy(amount_text: String, compact: bool = false) -> void:
	if _reward_energy_tex != null:
		_add_reward_chip_texture(_reward_energy_tex, amount_text, compact)
		return
	var icon_px := REWARD_ICON_SIZE_COMPACT_PX if compact else REWARD_ICON_SIZE_PX
	var icon := RewardEnergyIcon.new()
	icon.custom_minimum_size = Vector2(icon_px, icon_px)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_append_reward_chip(icon, amount_text, compact)


func _append_reward_chip(icon_ctrl: Control, amount_text: String, compact: bool = false) -> void:
	var chip := HBoxContainer.new()
	chip.alignment = BoxContainer.ALIGNMENT_CENTER
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_theme_constant_override(
		"separation",
		REWARD_CHIP_SEPARATION_COMPACT_PX if compact else REWARD_CHIP_SEPARATION_PX
	)

	var lbl := Label.new()
	lbl.text = amount_text
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	lbl.add_theme_font_size_override("font_size", REWARD_FONT_SIZE_COMPACT if compact else REWARD_FONT_SIZE_DEFAULT)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.98, 0.88, 1.0))
	lbl.add_theme_color_override("font_outline_color", Color(0.24, 0.12, 0.02, 1.0))
	lbl.add_theme_constant_override("outline_size", 7)
	lbl.add_theme_color_override("font_shadow_color", Color(0.14, 0.06, 0.0, 0.72))
	lbl.add_theme_constant_override("shadow_offset_x", 0)
	lbl.add_theme_constant_override("shadow_offset_y", 3)

	chip.add_child(icon_ctrl)
	chip.add_child(lbl)
	key_reward_hbox.add_child(chip)


func _on_board_solved(moves: int) -> void:
	var solved_by_auto := _used_auto_solve
	is_auto_solving = false
	board.is_auto_solving = false
	_is_fail_modal = false
	_set_mechanic_warn_blink(false)
	if _revive_box != null:
		_revive_box.visible = false
	cached_hint_path.clear()
	_set_action_buttons_disabled(false)

	var result := GameState.complete_level(GameState.current_planet_id, GameState.current_level_num, moves)
	var meta := GameState.get_planet_meta(GameState.current_planet_id)
	_update_key_energy_bar(GameState.current_planet_id)

	var reward_hints := int(result.get("reward_hints", 0))
	var reward_surges := int(result.get("reward_surges", 0))
	var reward_auto_solves := int(result.get("reward_auto_solves", 0))
	var is_ending := bool(result["triggered_ending"])
	var is_planet_finished := bool(result["is_planet_finished"])

	# For quick level clears with hint rewards, wait to update the hint counter until the flying icon lands on HintBtn
	if is_planet_finished or is_ending or reward_hints <= 0:
		_refresh_hint_button()
	_refresh_auto_solve_button()

	_log_telemetry("level_complete", {
		"moves": moves,
		"par_moves": board.par_moves,
		"attempts": int(result.get("attempts", _current_attempts)),
		"stars": int(result.get("stars", 3)),
		"auto_solved": solved_by_auto,
		"revives_used": _revives_used,
	})

	var accent: Color = meta.get("accent", Color(1.0, 0.86, 0.38))
	AudioManager.play_sfx("star", 1.16, -3.0)

	var rew_txt := _format_reward_summary(result)
	var attempts_n := int(result.get("attempts", _current_attempts))

	# Normal level clear (not chapter finale): Koro leaps off the board rim & blooms big at screen center, then auto-advances!
	if not is_planet_finished and not is_ending:
		_play_quick_level_celebration_and_advance(accent, reward_hints, reward_surges)
		return

	# Final chapter (Planet Earth finale): epic full-screen Seed of Life reception climax -> auto-revive Ice Planet!
	if is_ending:
		var end_planet_path: String = str(meta.get("planet_sprite", ""))
		_play_ending_seed_cinematic(end_planet_path, accent)
		return

	_koro_is_cheering = true
	if _koro_cheer_tex == null:
		_koro_cheer_tex = _load_tex_safe("res://assets/textures/02_characters_props/koro_celebrate.webp")
	if _koro_cheer_tex != null:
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
		_koro_jump_tween.parallel().tween_property(koro_shadow, "modulate:a", 0.45, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_koro_jump_tween.tween_property(koro_sprite, "position:y", _koro_base_y, 0.28).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	if koro_shadow != null:
		_koro_jump_tween.parallel().tween_property(koro_shadow, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		_koro_jump_tween.parallel().tween_property(koro_shadow, "modulate:a", 1.0, 0.28).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	_koro_jump_tween.finished.connect(_request_layout)

	if is_ending:
		victory_title.set("text", tr("UI_VICTORY_REVIVED"))
	else:
		victory_title.set("text", tr("UI_VICTORY_WIN"))
	ResponsiveUI.fit_curved_ribbon_label(victory_ribbon, victory_title, [0.16, 0.26, 0.84, 0.64], 54, 26, 0.20, VICTORY_RIBBON_FALLBACK_SIZE)
	var best_m := int(result.get("best_moves", moves))
	victory_stats.visible = true
	victory_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	victory_stats.text = tr("UI_VICTORY_STATS") % [moves, best_m, attempts_n]

	var has_rewards := _populate_victory_reward_box(result, is_ending)
	key_reward_box.visible = has_rewards
	if is_ending:
		AudioManager.play_sfx("key", 1.0, -1.0)
		next_btn.text = tr("UI_NEXT_REVIVE_ICE")
		_pending_ending = true
	else:
		AudioManager.play_sfx("key", 1.0, -1.0)
		next_btn.text = tr("UI_NEXT_PLANET")
		_pending_planet_map = true

	victory_panel.color = Color(0.02, 0.04, 0.09, 0.76)
	victory_card.visible = true
	victory_panel.visible = true
	call_deferred("_fit_victory_title")
	victory_panel.modulate.a = 0.0
	victory_card.pivot_offset = victory_card.size * 0.5
	victory_card.scale = Vector2(0.86, 0.86)
	var popup_tw := create_tween().set_parallel(true)
	popup_tw.tween_property(victory_panel, "modulate:a", 1.0, 0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	popup_tw.tween_property(victory_card, "scale", Vector2.ONE, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	var planet_sprite_path: String = str(meta.get("planet_sprite", ""))
	call_deferred("_play_victory_celebration_overlay", true, is_ending, planet_sprite_path, accent, reward_hints, reward_surges, reward_auto_solves)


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


func _build_koro_reward_burst_items(reward_hints: int, reward_surges: int, target_plaque: bool, reward_auto_solves: int = 0) -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	var vp := get_viewport().get_visible_rect().size
	var plaque_center := key_reward_box.get_global_rect().get_center() if (key_reward_box != null and key_reward_box.visible) else Vector2(vp.x * 0.5, vp.y * 0.60)
	if reward_hints > 0:
		var hint_target := plaque_center if target_plaque else (hint_btn.get_global_rect().get_center() if hint_btn != null else Vector2(vp.x * 0.38, vp.y - 110.0))
		items.append({"kind": "hint", "amount": reward_hints, "target_pos": hint_target})
	if reward_surges > 0:
		var surge_target := plaque_center if target_plaque else (key_energy_row.get_global_rect().get_center() if key_energy_row != null else Vector2(vp.x * 0.5, 220.0))
		items.append({"kind": "surge", "amount": reward_surges, "target_pos": surge_target})
	if reward_auto_solves > 0:
		var auto_target := plaque_center if target_plaque else (auto_solve_btn.get_global_rect().get_center() if auto_solve_btn != null else Vector2(vp.x * 0.50, vp.y - 110.0))
		items.append({"kind": "auto_solve", "amount": reward_auto_solves, "target_pos": auto_target})
	return items


func _on_koro_reward_arrived(kind: String, _amount: int, target_plaque: bool) -> void:
	if not is_inside_tree():
		return
	AudioManager.play_sfx("star", 1.32 if kind == "surge" else 1.24, -4.0)
	if target_plaque:
		if key_reward_box != null and key_reward_box.visible:
			key_reward_box.pivot_offset = key_reward_box.size * 0.5
			var pop := create_tween()
			pop.tween_property(key_reward_box, "scale", Vector2(1.07, 1.07), 0.11).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			pop.tween_property(key_reward_box, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	elif kind == "hint":
		_refresh_hint_button()
		if hint_btn != null:
			hint_btn.pivot_offset = hint_btn.size * 0.5
			var hb := create_tween()
			hb.tween_property(hint_btn, "scale", Vector2(1.18, 1.18), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			hb.tween_property(hint_btn, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _play_quick_level_celebration_and_advance(accent: Color, reward_hints: int = 0, reward_surges: int = 0) -> void:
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
	create_tween().tween_property(victory_panel, "modulate:a", 1.0, 0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	var reward_items := _build_koro_reward_burst_items(reward_hints, reward_surges, false)
	var on_arrived := func(kind: String, amt: int): _on_koro_reward_arrived(kind, amt, false)
	celebration_fx.play_level_clear_jump(start_screen_pos, start_scale, accent, reward_items, on_arrived)

	var hold_time := REWARD_CELEBRATION_WAIT_S if not reward_items.is_empty() else QUICK_CELEBRATION_WAIT_S
	await get_tree().create_timer(hold_time).timeout
	if not is_inside_tree() or my_gen != _advance_gen:
		return

	_refresh_hint_button()
	var fade_tw := create_tween()
	fade_tw.tween_property(victory_panel, "modulate:a", 0.0, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await get_tree().create_timer(0.18).timeout
	if not is_inside_tree() or my_gen != _advance_gen:
		return

	celebration_fx.stop_and_hide()
	victory_panel.visible = false
	victory_panel.modulate.a = 1.0
	victory_card.visible = true
	koro_anchor.visible = true
	koro_sprite.visible = true

	var completed_idx := _get_global_completed_level_index()
	var advance_to_next := func() -> void:
		if not is_inside_tree() or my_gen != _advance_gen:
			return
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
	AdService.try_show_interstitial(completed_idx, advance_to_next)


func _play_ending_seed_cinematic(planet_sprite_path: String, accent: Color) -> void:
	_advance_gen += 1
	var my_gen := _advance_gen
	_pending_ending = true
	_set_action_buttons_disabled(true)

	if _koro_tween and _koro_tween.is_running():
		_koro_tween.kill()
	if _koro_jump_tween and _koro_jump_tween.is_running():
		_koro_jump_tween.kill()

	var start_screen_pos := koro_sprite.get_global_rect().get_center() if koro_sprite != null else Vector2(get_viewport().get_visible_rect().size.x * 0.5, get_viewport().get_visible_rect().size.y * 0.35)
	koro_anchor.visible = false

	victory_card.visible = false
	victory_panel.color = Color(0.02, 0.06, 0.09, 0.84)
	victory_panel.modulate.a = 0.0
	victory_panel.visible = true
	create_tween().tween_property(victory_panel, "modulate:a", 1.0, 0.32)

	var planet_tex: Texture2D = load(planet_sprite_path) if ResourceLoader.exists(planet_sprite_path) else null
	celebration_fx.play_seed_of_life_climax(start_screen_pos, planet_tex, accent)

	await get_tree().create_timer(VictoryCelebrationFX.SEED_CLIMAX_TOTAL_S).timeout
	if not is_inside_tree() or my_gen != _advance_gen:
		return

	celebration_fx.stop_and_hide()
	SceneTransition.change_scene("res://scenes/ending/ending_revive.tscn")


func _play_victory_celebration_overlay(is_planet_clear: bool, is_ending: bool, planet_sprite_path: String, accent: Color, reward_hints: int = 0, reward_surges: int = 0, reward_auto_solves: int = 0) -> void:
	if not is_inside_tree() or not victory_panel.visible:
		return
	victory_card.pivot_offset = victory_card.size * 0.5
	if is_planet_clear:
		var planet_tex: Texture2D = load(planet_sprite_path) if ResourceLoader.exists(planet_sprite_path) else null
		var reward_items := _build_koro_reward_burst_items(reward_hints, reward_surges, true, reward_auto_solves)
		var on_arrived := func(kind: String, amt: int): _on_koro_reward_arrived(kind, amt, true)
		celebration_fx.play_planet_clear(victory_card, planet_tex, accent, is_ending, reward_items, on_arrived)
	else:
		celebration_fx.play_level_clear(victory_card, accent)


func _fit_victory_title() -> void:
	ResponsiveUI.apply_adaptive_text_rules(victory_panel, get_viewport())
	ResponsiveUI.fit_curved_ribbon_label(victory_ribbon, victory_title, [0.16, 0.26, 0.84, 0.64], 54, 26, 0.20, VICTORY_RIBBON_FALLBACK_SIZE)


func _on_board_failed() -> void:
	if is_auto_solving:
		return
	cached_hint_path.clear()
	celebration_fx.stop_and_hide()
	_set_mechanic_warn_blink(false)
	_is_fail_modal = true
	victory_panel.color = Color(0.02, 0.04, 0.09, 0.76)
	victory_card.visible = true
	victory_card.scale = Vector2.ONE
	var remaining_md := board.get_current_manhattan()
	var is_near_miss := remaining_md <= NEAR_MISS_MAX_MANHATTAN
	GameState.save_game()
	_log_telemetry("level_fail_limit", {
		"moves": board.moves_count,
		"move_limit": board.move_limit,
		"remaining_md": remaining_md,
		"near_miss": is_near_miss,
		"attempt": _current_attempts,
	})
	victory_title.set("text", tr("UI_FAIL_NEAR_MISS_TITLE") if is_near_miss else tr("UI_FAIL_OUT_OF_MOVES_TITLE"))
	ResponsiveUI.fit_curved_ribbon_label(victory_ribbon, victory_title, [0.16, 0.26, 0.84, 0.64], 54, 26, 0.20, VICTORY_RIBBON_FALLBACK_SIZE)
	victory_stats.visible = true
	victory_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if is_near_miss:
		victory_stats.text = tr("UI_FAIL_NEAR_MISS_DESC")
	else:
		victory_stats.text = _get_move_limit_text("fail", "MOVE_LIMIT_DEFAULT_FAIL")
	key_reward_box.visible = false
	if _revive_box != null:
		var can_revive := _revives_used < MAX_REVIVES_PER_ATTEMPT
		_revive_box.visible = can_revive
		if can_revive:
			var surges := GameState.get_surge_charges()
			if _revive_surge_btn != null:
				_revive_surge_btn.visible = true
				_revive_surge_btn.disabled = (surges < REVIVE_SURGE_COST)
				if _revive_surge_cost_label != null:
					_revive_surge_cost_label.text = str(REVIVE_SURGE_COST) if surges >= REVIVE_SURGE_COST else ("%d/%d" % [surges, REVIVE_SURGE_COST])
			if _revive_ad_btn != null:
				_revive_ad_btn.visible = true
				_revive_ad_btn.disabled = false
	next_btn.text = tr("UI_TRY_AGAIN")
	ResponsiveUI.animate_modal_open(victory_panel, victory_card, false)
	call_deferred("_fit_victory_title")


func _on_revive_surge_pressed() -> void:
	if ResponsiveUI.is_modal_closing(victory_panel) or AdService.is_ad_in_progress():
		return
	if _revives_used >= MAX_REVIVES_PER_ATTEMPT:
		return
	if not GameState.consume_surge_charge(REVIVE_SURGE_COST):
		if _revive_surge_btn != null:
			var surges := GameState.get_surge_charges()
			_revive_surge_btn.disabled = (surges < REVIVE_SURGE_COST)
			if _revive_surge_cost_label != null:
				_revive_surge_cost_label.text = str(REVIVE_SURGE_COST) if surges >= REVIVE_SURGE_COST else ("%d/%d" % [surges, REVIVE_SURGE_COST])
		return
	_revives_used += 1
	_is_fail_modal = false
	ResponsiveUI.hide_modal_immediate(victory_panel, victory_card)
	if _revive_box != null:
		_revive_box.visible = false
	_log_telemetry("surge_revive_used", {"cost": REVIVE_SURGE_COST, "extra_moves": REVIVE_SURGE_EXTRA_MOVES, "revives_used": _revives_used})
	board.grant_extra_moves(REVIVE_SURGE_EXTRA_MOVES)


func _on_revive_ad_pressed() -> void:
	if ResponsiveUI.is_modal_closing(victory_panel) or AdService.is_ad_in_progress():
		return
	if _revives_used >= MAX_REVIVES_PER_ATTEMPT:
		return
	if _revive_ad_btn != null:
		_revive_ad_btn.disabled = true
		_revive_ad_btn.text = tr("UI_AD_LOADING")
	if _revive_surge_btn != null:
		_revive_surge_btn.disabled = true
	if next_btn != null:
		next_btn.disabled = true
	AdService.request_rewarded_revive()


func _on_ad_revive_received(extra_moves: int) -> void:
	_restore_ad_modal_buttons()
	_revives_used += 1
	_is_fail_modal = false
	ResponsiveUI.hide_modal_immediate(victory_panel, victory_card)
	if _revive_box != null:
		_revive_box.visible = false
	_log_telemetry("ad_revive_used", {"extra_moves": extra_moves, "revives_used": _revives_used})
	board.grant_extra_moves(extra_moves)


func _format_buy_auto_solve_label() -> String:
	var amount := BillingManager.AUTO_SOLVE_PACK_AMOUNT if BillingManager != null else 3
	var price := BillingManager.get_formatted_price(BillingManager.PRODUCT_AUTO_SOLVE_PACK) if BillingManager != null else ""
	if not price.is_empty():
		return tr("UI_IAP_BUY_AUTO_SOLVE") % [amount, price]
	return tr("UI_IAP_BUY_AUTO_SOLVE_NO_PRICE") % amount


func _setup_ad_energy_exchange_button() -> void:
	if ad_hint_overlay == null or _ad_energy_exchange_btn != null:
		return
	var vbox := ad_hint_overlay.get_node_or_null("Card/VBox") as VBoxContainer
	if vbox == null:
		return
	var btn := Button.new()
	btn.name = "EnergyExchangeBtn"
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(540.0, 92.0)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.add_theme_font_size_override("font_size", 28)
	btn.add_theme_color_override("font_color", Color(1.0, 0.96, 0.84, 1.0))
	btn.add_theme_color_override("font_disabled_color", Color(0.82, 0.86, 0.92, 0.85))
	btn.add_theme_color_override("font_outline_color", Color(0.05, 0.16, 0.32, 1.0))
	btn.add_theme_constant_override("outline_size", 6)
	if ad_hint_buy_btn != null:
		for sb_name in ["normal", "hover", "pressed", "disabled"]:
			var sb := ad_hint_buy_btn.get_theme_stylebox(sb_name)
			if sb != null:
				btn.add_theme_stylebox_override(sb_name, sb)
	btn.pressed.connect(_on_ad_energy_exchange_pressed)
	vbox.add_child(btn)
	_ad_energy_exchange_btn = btn


func _refresh_ad_energy_exchange_button() -> void:
	if _ad_energy_exchange_btn == null:
		return
	var surges := GameState.get_surge_charges()
	var busy := AdService.is_ad_in_progress() or (BillingManager != null and BillingManager.is_busy())
	if _ad_modal_mode == "auto_solve":
		var cost := GameState.ENERGY_EXCHANGE_AUTO_SOLVE_COST
		var amt := GameState.ENERGY_EXCHANGE_AUTO_SOLVE_AMOUNT
		var enough := surges >= cost
		_ad_energy_exchange_btn.text = (
			(tr("UI_ENERGY_EXCHANGE_AUTO") % [cost, amt])
			if enough
			else (tr("UI_ENERGY_EXCHANGE_AUTO_LOW") % [surges, cost, amt])
		)
		_ad_energy_exchange_btn.disabled = busy or not enough
	else:
		var cost := GameState.ENERGY_EXCHANGE_HINTS_COST
		var amt := GameState.ENERGY_EXCHANGE_HINTS_AMOUNT
		var enough := surges >= cost
		_ad_energy_exchange_btn.text = (
			(tr("UI_ENERGY_EXCHANGE_HINTS") % [cost, amt])
			if enough
			else (tr("UI_ENERGY_EXCHANGE_HINTS_LOW") % [surges, cost, amt])
		)
		_ad_energy_exchange_btn.disabled = busy or not enough
	_ad_energy_exchange_btn.visible = true


func _on_ad_energy_exchange_pressed() -> void:
	if ResponsiveUI.is_modal_closing(ad_hint_overlay) or AdService.is_ad_in_progress() or (BillingManager != null and BillingManager.is_busy()):
		return
	if _ad_modal_mode == "auto_solve":
		if not GameState.exchange_energy_for_auto_solve():
			_refresh_ad_energy_exchange_button()
			return
		_refresh_auto_solve_button()
	else:
		if not GameState.exchange_energy_for_hints():
			_refresh_ad_energy_exchange_button()
			return
		_refresh_hint_button()
	_log_telemetry("energy_exchange_used", {"mode": _ad_modal_mode})
	AudioManager.play_sfx("key", 1.05, -3.0)
	ResponsiveUI.hide_modal_immediate(ad_hint_overlay, ad_hint_overlay.get_node_or_null("Card") as Control)


func _restore_ad_modal_buttons() -> void:
	if ad_hint_watch_btn != null:
		ad_hint_watch_btn.disabled = false
		ad_hint_watch_btn.text = tr("UI_AD_AUTO_SOLVE_BTN") if _ad_modal_mode == "auto_solve" else tr("UI_AD_HINT_BTN")
	if ad_hint_buy_btn != null:
		ad_hint_buy_btn.visible = (_ad_modal_mode == "auto_solve")
		ad_hint_buy_btn.disabled = false
		ad_hint_buy_btn.text = _format_buy_auto_solve_label()
	_refresh_ad_energy_exchange_button()
	if ad_hint_close_btn != null:
		ad_hint_close_btn.disabled = false
	if _revive_ad_btn != null:
		_revive_ad_btn.disabled = false
		_revive_ad_btn.text = tr("UI_REVIVE_WATCH_AD") % AdService.REWARD_REVIVE_MOVES_PER_AD
	if _revive_surge_btn != null:
		var surges := GameState.get_surge_charges()
		_revive_surge_btn.disabled = (surges < REVIVE_SURGE_COST)
		if _revive_surge_cost_label != null:
			_revive_surge_cost_label.text = str(REVIVE_SURGE_COST) if surges >= REVIVE_SURGE_COST else ("%d/%d" % [surges, REVIVE_SURGE_COST])
	if next_btn != null:
		next_btn.disabled = false


func _open_ad_modal(mode: String) -> void:
	_ad_modal_mode = mode
	var vbox := ad_hint_overlay.get_node_or_null("Card/VBox") as VBoxContainer if ad_hint_overlay != null else null
	if mode == "auto_solve":
		if vbox != null:
			vbox.add_theme_constant_override("separation", 12)
		if ad_hint_title != null:
			ad_hint_title.text = tr("UI_AD_AUTO_SOLVE_TITLE")
		if ad_hint_desc != null:
			ad_hint_desc.text = tr("UI_AD_AUTO_SOLVE_DESC")
		if ad_hint_watch_btn != null:
			ad_hint_watch_btn.custom_minimum_size = Vector2(540.0, 92.0)
			ad_hint_watch_btn.text = tr("UI_AD_AUTO_SOLVE_BTN")
		if ad_hint_buy_btn != null:
			ad_hint_buy_btn.custom_minimum_size = Vector2(540.0, 92.0)
			ad_hint_buy_btn.visible = true
			ad_hint_buy_btn.disabled = false
			ad_hint_buy_btn.text = _format_buy_auto_solve_label()
		if _ad_energy_exchange_btn != null:
			_ad_energy_exchange_btn.custom_minimum_size = Vector2(540.0, 92.0)
	else:
		if vbox != null:
			vbox.add_theme_constant_override("separation", 16)
		if ad_hint_title != null:
			ad_hint_title.text = tr("UI_AD_HINT_TITLE")
		if ad_hint_desc != null:
			ad_hint_desc.text = tr("UI_AD_HINT_DESC")
		if ad_hint_watch_btn != null:
			ad_hint_watch_btn.custom_minimum_size = Vector2(540.0, 104.0)
			ad_hint_watch_btn.text = tr("UI_AD_HINT_BTN")
		if ad_hint_buy_btn != null:
			ad_hint_buy_btn.visible = false
		if _ad_energy_exchange_btn != null:
			_ad_energy_exchange_btn.custom_minimum_size = Vector2(540.0, 104.0)
	if ad_hint_watch_btn != null:
		ad_hint_watch_btn.disabled = false
	_refresh_ad_energy_exchange_button()
	if ad_hint_close_btn != null:
		ad_hint_close_btn.disabled = false
	if ad_hint_status != null:
		ad_hint_status.visible = (mode == "auto_solve")
		ad_hint_status.text = ""
	ResponsiveUI.animate_modal_open(ad_hint_overlay, ad_hint_overlay.get_node_or_null("Card") as Control, true)
	call_deferred("_position_ad_modal_status")


func _on_hint_pressed() -> void:
	if is_auto_solving or not board.input_enabled:
		return
	if _show_hud_guide_if_first_time("hud_hint"):
		return
	if GameState.get_hints_remaining() <= 0:
		_open_ad_modal("hint")
		return
	if cached_hint_path.is_empty():
		cached_hint_path = board.compute_solution_path()
	if not cached_hint_path.is_empty() and board.highlight_tile_at(cached_hint_path[0], true):
		GameState.consume_hint()
		_log_telemetry("hint_used", {"moves": board.moves_count})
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
	if GameState.get_auto_solves_remaining() <= 0:
		_open_ad_modal("auto_solve")
		return
	start_auto_solve()


func start_auto_solve() -> void:
	if is_auto_solving or not board.input_enabled:
		return
	var path: Array[Vector2i] = board.compute_solution_path()
	if path.is_empty():
		return
	if not GameState.consume_auto_solve():
		_refresh_auto_solve_button()
		_open_ad_modal("auto_solve")
		return
	_refresh_auto_solve_button()
	_used_auto_solve = true
	is_auto_solving = true
	board.is_auto_solving = true
	board.input_enabled = false
	cached_hint_path.clear()
	_set_action_buttons_disabled(true)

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
	if ResponsiveUI.is_modal_closing(ad_hint_overlay) or AdService.is_ad_in_progress() or (BillingManager != null and BillingManager.is_busy()):
		return
	if ad_hint_status != null:
		ad_hint_status.text = ""
	if ad_hint_watch_btn != null:
		ad_hint_watch_btn.disabled = true
		ad_hint_watch_btn.text = tr("UI_AD_LOADING")
	if ad_hint_buy_btn != null:
		ad_hint_buy_btn.disabled = true
	if _ad_energy_exchange_btn != null:
		_ad_energy_exchange_btn.disabled = true
	if ad_hint_close_btn != null:
		ad_hint_close_btn.disabled = true
	if _ad_modal_mode == "auto_solve":
		AdService.request_rewarded_auto_solve()
	else:
		AdService.request_rewarded_hints()


func _on_buy_auto_solve_btn_pressed() -> void:
	if ResponsiveUI.is_modal_closing(ad_hint_overlay) or AdService.is_ad_in_progress() or BillingManager == null or BillingManager.is_busy():
		return
	if ad_hint_status != null:
		ad_hint_status.text = ""
	if ad_hint_buy_btn != null:
		ad_hint_buy_btn.disabled = true
		ad_hint_buy_btn.text = tr("UI_IAP_PROCESSING")
	if ad_hint_watch_btn != null:
		ad_hint_watch_btn.disabled = true
	if _ad_energy_exchange_btn != null:
		_ad_energy_exchange_btn.disabled = true
	if ad_hint_close_btn != null:
		ad_hint_close_btn.disabled = true
	BillingManager.purchase_auto_solve_pack()


func _on_iap_price_updated(product_id: String, _formatted_price: String) -> void:
	if product_id == BillingManager.PRODUCT_AUTO_SOLVE_PACK and ad_hint_buy_btn != null and _ad_modal_mode == "auto_solve" and not BillingManager.is_busy():
		ad_hint_buy_btn.text = _format_buy_auto_solve_label()


func _is_auto_solve_modal_interactive() -> bool:
	return ad_hint_overlay != null and ad_hint_overlay.visible and _ad_modal_mode == "auto_solve" and not AdService.is_ad_in_progress()


func _position_ad_modal_status() -> void:
	if ad_hint_status == null or ad_hint_overlay == null:
		return
	var vbox := ad_hint_overlay.get_node_or_null("Card/VBox") as Control
	if vbox == null:
		return
	var anchor_btn: Control = null
	for child in vbox.get_children():
		if child is Button and (child as Button).visible:
			anchor_btn = child as Control
	if anchor_btn == null:
		return
	ad_hint_status.position.y = vbox.position.y + anchor_btn.position.y + anchor_btn.size.y + 12.0


func _show_ad_modal_status(msg: String, color: Color = Color(0.62, 0.96, 0.72, 1.0)) -> void:
	if ad_hint_status == null:
		return
	ad_hint_status.text = msg
	ad_hint_status.add_theme_color_override("font_color", color)
	ad_hint_status.visible = true
	_position_ad_modal_status()


func _on_iap_purchase_succeeded(product_id: String) -> void:
	if product_id != BillingManager.PRODUCT_AUTO_SOLVE_PACK:
		return
	_refresh_auto_solve_button()
	if _is_auto_solve_modal_interactive():
		_restore_ad_modal_buttons()
		ResponsiveUI.hide_modal_immediate(ad_hint_overlay, ad_hint_overlay.get_node_or_null("Card") as Control)
	_log_telemetry("iap_auto_solve_purchased", {"amount": BillingManager.AUTO_SOLVE_PACK_AMOUNT})


func _on_iap_purchase_pending(product_id: String) -> void:
	if product_id != BillingManager.PRODUCT_AUTO_SOLVE_PACK:
		return
	if _is_auto_solve_modal_interactive():
		_restore_ad_modal_buttons()
		_show_ad_modal_status(tr("UI_IAP_PENDING"), Color(1.0, 0.88, 0.45, 1.0))


func _on_iap_purchase_cancelled(product_id: String) -> void:
	if product_id != BillingManager.PRODUCT_AUTO_SOLVE_PACK:
		return
	if _is_auto_solve_modal_interactive():
		_restore_ad_modal_buttons()
		_show_ad_modal_status(tr("UI_IAP_CANCELLED"), Color(0.86, 0.90, 0.96, 1.0))


func _on_iap_purchase_failed(product_id: String, reason: String) -> void:
	if product_id != BillingManager.PRODUCT_AUTO_SOLVE_PACK:
		return
	if _is_auto_solve_modal_interactive():
		_restore_ad_modal_buttons()
		var msg := tr("UI_IAP_UNAVAILABLE") if reason == "unavailable" else tr("UI_IAP_FAILED")
		_show_ad_modal_status(msg, Color(1.0, 0.56, 0.52, 1.0))


func _on_ad_reward_received(reward_hints: int) -> void:
	_restore_ad_modal_buttons()
	ResponsiveUI.hide_modal_immediate(ad_hint_overlay, ad_hint_overlay.get_node_or_null("Card") as Control)
	_refresh_hint_button()
	_log_telemetry("ad_hint_used", {"reward_hints": reward_hints})


func _on_ad_auto_solve_received(reward_auto_solves: int) -> void:
	_restore_ad_modal_buttons()
	ResponsiveUI.hide_modal_immediate(ad_hint_overlay, ad_hint_overlay.get_node_or_null("Card") as Control)
	_refresh_auto_solve_button()
	_log_telemetry("ad_auto_solve_used", {"reward_auto_solves": reward_auto_solves})


func _on_ad_failed(reason: String) -> void:
	_restore_ad_modal_buttons()
	ResponsiveUI.hide_modal_immediate(ad_hint_overlay, ad_hint_overlay.get_node_or_null("Card") as Control)
	var ad_mode := "revive" if (_is_fail_modal and victory_panel.visible) else _ad_modal_mode
	_log_telemetry("ad_failed", {"reason": reason, "mode": ad_mode})
	var msg := tr("UI_AD_TIMEOUT") if reason == "timeout" else tr("UI_AD_LOAD_FAILED")
	if _is_fail_modal and victory_panel.visible:
		victory_stats.text = msg


func _on_ad_dismissed() -> void:
	_restore_ad_modal_buttons()
	ResponsiveUI.hide_modal_immediate(ad_hint_overlay, ad_hint_overlay.get_node_or_null("Card") as Control)
	var ad_mode := "revive" if (_is_fail_modal and victory_panel.visible) else _ad_modal_mode
	_log_telemetry("ad_dismissed", {"mode": ad_mode})
	if _is_fail_modal and victory_panel.visible:
		victory_stats.text = tr("UI_AD_DISMISSED_REVIVE")


func _on_close_ad_modal_pressed() -> void:
	if AdService.is_ad_in_progress() or (BillingManager != null and BillingManager.is_busy()):
		return
	ResponsiveUI.animate_modal_close(ad_hint_overlay, ad_hint_overlay.get_node_or_null("Card") as Control)


func _on_guide_btn_pressed() -> void:
	_open_guide(GameState.current_planet_id)


func _on_close_guide_pressed() -> void:
	ResponsiveUI.animate_modal_close(guide_overlay, guide_overlay.get_node_or_null("Card") as Control)


func _on_reset_pressed() -> void:
	if AdService.is_ad_in_progress() or is_auto_solving or not board.input_enabled:
		return
	if _show_hud_guide_if_first_time("hud_reset"):
		return
	_log_telemetry("level_reset", {"moves": board.moves_count, "attempt": _current_attempts})
	cached_hint_path.clear()
	_start_level(GameState.current_planet_id, GameState.current_level_num, true)


func _on_map_pressed() -> void:
	if AdService.is_ad_in_progress():
		return
	_advance_gen += 1
	is_auto_solving = false
	board.is_auto_solving = false
	cached_hint_path.clear()
	celebration_fx.stop_and_hide()
	SceneTransition.change_scene("res://scenes/map/planet_map_3d.tscn")


func _get_global_completed_level_index() -> int:
	var idx := 0
	for pid in GameState.PLANET_ORDER:
		if pid == GameState.current_planet_id:
			return idx + GameState.current_level_num
		idx += GameState.get_total_levels(pid)
	return GameState.current_level_num


func _on_next_btn_pressed() -> void:
	if AdService.is_ad_in_progress():
		return
	celebration_fx.stop_and_hide()
	if _pending_ending:
		SceneTransition.change_scene("res://scenes/ending/ending_revive.tscn")
	elif _pending_planet_map:
		var completed_idx := _get_global_completed_level_index()
		var go_next_planet := func() -> void:
			if not is_inside_tree():
				return
			var cur_idx := GameState.PLANET_ORDER.find(GameState.current_planet_id)
			if cur_idx >= 0 and cur_idx + 1 < GameState.PLANET_ORDER.size():
				var next_planet := GameState.PLANET_ORDER[cur_idx + 1]
				_start_level(next_planet, 1, true)
			else:
				SceneTransition.change_scene("res://scenes/ending/ending_revive.tscn")
		AdService.try_show_interstitial(completed_idx, go_next_planet)
	elif _is_fail_modal:
		_is_fail_modal = false
		_start_level(GameState.current_planet_id, GameState.current_level_num, true)
	else:
		var completed_idx := _get_global_completed_level_index()
		var go_next_level := func() -> void:
			if not is_inside_tree():
				return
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
		AdService.try_show_interstitial(completed_idx, go_next_level)


func _on_undo_pressed() -> void:
	if is_auto_solving:
		return
	if _show_hud_guide_if_first_time("hud_undo"):
		return
	if board.undo_last_move():
		cached_hint_path.clear()


func _ensure_reward_textures() -> void:
	if _reward_hint_tex == null:
		_reward_hint_tex = _load_tex_safe("res://assets/textures/02_icon_buttons/btn_hint_lightbulb.webp")
	if _reward_key_tex == null:
		_reward_key_tex = _load_tex_safe("res://assets/textures/02_characters_props/key_elemental.webp")
	if _reward_energy_tex == null:
		_reward_energy_tex = _load_tex_safe("res://assets/textures/02_icon_buttons/icon_energy.webp")
	if _reward_auto_solve_tex == null:
		_reward_auto_solve_tex = _load_tex_safe("res://assets/textures/02_icon_buttons/btn_icon_auto_solve.webp")


func _ensure_sound_off_styleboxes() -> void:
	if _sound_off_normal_sb != null and _sound_off_pressed_sb != null:
		return
	if _sound_off_tex == null:
		_sound_off_tex = _load_tex_safe("res://assets/textures/02_icon_buttons/btn_icon_sound_off.webp")
	if _sound_off_tex != null:
		_sound_off_normal_sb = StyleBoxTexture.new()
		_sound_off_normal_sb.texture = _sound_off_tex
		_sound_off_pressed_sb = StyleBoxTexture.new()
		_sound_off_pressed_sb.texture = _sound_off_tex
		_sound_off_pressed_sb.modulate_color = Color(0.84, 0.78, 0.68, 1.0)


func _refresh_sound_button() -> void:
	if AudioManager.audio_muted:
		_ensure_sound_off_styleboxes()
	var normal_sb: StyleBoxTexture = _sound_off_normal_sb if AudioManager.audio_muted else _sound_on_normal_sb
	var pressed_sb: StyleBoxTexture = _sound_off_pressed_sb if AudioManager.audio_muted else _sound_on_pressed_sb
	if normal_sb == null or pressed_sb == null:
		return
	sound_btn.text = ""
	sound_btn.add_theme_stylebox_override("normal", normal_sb)
	sound_btn.add_theme_stylebox_override("hover", normal_sb)
	sound_btn.add_theme_stylebox_override("pressed", pressed_sb)


func _on_sound_btn_pressed() -> void:
	AudioManager.toggle_mute()
	_refresh_sound_button()
