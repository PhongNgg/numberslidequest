class_name RemoveAdsPopup
extends ColorRect

signal closed()

const BTN_NO_ADS_ICON_TEX: Texture2D = preload("res://assets/textures/02_icon_buttons/btn_icon_no_ads.webp")
const POPUP_FRAME_PATH: String = "res://assets/textures/popup_hint_frame.webp"
const BTN_GREEN_PILL_PATH: String = "res://assets/textures/04_ui_ribbons_buttons/ui_button_green_pill.webp"
const BTN_BLUE_PILL_PATH: String = "res://assets/textures/04_ui_ribbons_buttons/ui_button_blue_pill.webp"
const CLOSE_X_PATH: String = "res://assets/textures/02_icon_buttons/btn_icon_close.webp"
const FONT_CHAKRA_BOLD_PATH: String = "res://assets/fonts/ChakraPetch-Bold.ttf"
const FONT_EXO_SEMIBOLD_PATH: String = "res://assets/fonts/Exo2-SemiBold.ttf"

const NO_ADS_BTN_SIZE: Vector2 = Vector2(92.0, 92.0)

var _card: Panel = null
var _title_label: Label = null
var _desc_label: Label = null
var _buy_btn: Button = null
var _close_btn: Button = null
var _close_x_btn: Button = null
var _status_label: Label = null
var _is_soft_offer: bool = false
var _ui_built: bool = false


static func create_no_ads_button() -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = NO_ADS_BTN_SIZE
	btn.size = NO_ADS_BTN_SIZE
	btn.focus_mode = Control.FOCUS_NONE
	btn.text = ""

	var sb_normal := StyleBoxTexture.new()
	sb_normal.texture = BTN_NO_ADS_ICON_TEX
	var sb_pressed := StyleBoxTexture.new()
	sb_pressed.texture = BTN_NO_ADS_ICON_TEX
	sb_pressed.modulate_color = Color(0.84, 0.78, 0.68, 1.0)
	var sb_disabled := StyleBoxTexture.new()
	sb_disabled.texture = BTN_NO_ADS_ICON_TEX
	sb_disabled.modulate_color = Color(0.55, 0.58, 0.62, 0.72)

	btn.add_theme_stylebox_override("normal", sb_normal)
	btn.add_theme_stylebox_override("hover", sb_normal)
	btn.add_theme_stylebox_override("pressed", sb_pressed)
	btn.add_theme_stylebox_override("disabled", sb_disabled)
	return btn


func _ready() -> void:
	_build_ui()
	if GameState != null and not GameState.ads_removed_changed.is_connected(_on_ads_removed_changed):
		GameState.ads_removed_changed.connect(_on_ads_removed_changed)
	if BillingManager != null:
		if not BillingManager.purchase_succeeded.is_connected(_on_iap_purchase_succeeded):
			BillingManager.purchase_succeeded.connect(_on_iap_purchase_succeeded)
		if not BillingManager.purchase_pending.is_connected(_on_iap_purchase_pending):
			BillingManager.purchase_pending.connect(_on_iap_purchase_pending)
		if not BillingManager.purchase_cancelled.is_connected(_on_iap_purchase_cancelled):
			BillingManager.purchase_cancelled.connect(_on_iap_purchase_cancelled)
		if not BillingManager.purchase_failed.is_connected(_on_iap_purchase_failed):
			BillingManager.purchase_failed.connect(_on_iap_purchase_failed)
		if not BillingManager.product_price_updated.is_connected(_on_iap_price_updated):
			BillingManager.product_price_updated.connect(_on_iap_price_updated)
	refresh_ui()


func _exit_tree() -> void:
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


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _ui_built:
		refresh_ui()
	elif what == NOTIFICATION_RESIZED and _ui_built:
		_sync_card_center()


func _sync_layout_to_viewport() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var vp := get_viewport()
	if vp != null:
		var vp_sz := vp.get_visible_rect().size
		if vp_sz.x > 10.0 and vp_sz.y > 10.0:
			position = Vector2.ZERO
			size = vp_sz
	_sync_card_center()


func _sync_card_center() -> void:
	if _card == null:
		return
	var card_sz := Vector2(940.0, 860.0)
	_card.anchor_left = 0.5
	_card.anchor_top = 0.5
	_card.anchor_right = 0.5
	_card.anchor_bottom = 0.5
	_card.offset_left = -card_sz.x * 0.5
	_card.offset_top = -card_sz.y * 0.5
	_card.offset_right = card_sz.x * 0.5
	_card.offset_bottom = card_sz.y * 0.5
	_card.size = card_sz
	if size.x > 10.0 and size.y > 10.0:
		_card.position = (size - card_sz) * 0.5


func _build_ui() -> void:
	if _ui_built:
		return
	_ui_built = true

	name = "RemoveAdsOverlay"
	visible = false
	z_index = 20
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color(0.02, 0.04, 0.09, 0.78)

	var popup_tex := load(POPUP_FRAME_PATH) as Texture2D if ResourceLoader.exists(POPUP_FRAME_PATH) else null
	var green_tex := load(BTN_GREEN_PILL_PATH) as Texture2D if ResourceLoader.exists(BTN_GREEN_PILL_PATH) else null
	var blue_tex := load(BTN_BLUE_PILL_PATH) as Texture2D if ResourceLoader.exists(BTN_BLUE_PILL_PATH) else null
	var close_x_tex := load(CLOSE_X_PATH) as Texture2D if ResourceLoader.exists(CLOSE_X_PATH) else null
	var font_title := load(FONT_CHAKRA_BOLD_PATH) as FontFile if ResourceLoader.exists(FONT_CHAKRA_BOLD_PATH) else null
	var font_desc := load(FONT_EXO_SEMIBOLD_PATH) as FontFile if ResourceLoader.exists(FONT_EXO_SEMIBOLD_PATH) else null

	var green_sb := StyleBoxTexture.new()
	green_sb.texture = green_tex
	green_sb.content_margin_left = 24.0
	green_sb.content_margin_top = 14.0
	green_sb.content_margin_right = 24.0
	green_sb.content_margin_bottom = 18.0

	var green_pressed_sb := StyleBoxTexture.new()
	green_pressed_sb.texture = green_tex
	green_pressed_sb.content_margin_left = 24.0
	green_pressed_sb.content_margin_top = 16.0
	green_pressed_sb.content_margin_right = 24.0
	green_pressed_sb.content_margin_bottom = 16.0
	green_pressed_sb.modulate_color = Color(0.84, 0.94, 0.84, 1.0)

	var green_disabled_sb := StyleBoxTexture.new()
	green_disabled_sb.texture = green_tex
	green_disabled_sb.content_margin_left = 24.0
	green_disabled_sb.content_margin_top = 14.0
	green_disabled_sb.content_margin_right = 24.0
	green_disabled_sb.content_margin_bottom = 18.0
	green_disabled_sb.modulate_color = Color(0.55, 0.58, 0.62, 0.72)

	var blue_sb := StyleBoxTexture.new()
	blue_sb.texture = blue_tex
	blue_sb.content_margin_left = 24.0
	blue_sb.content_margin_top = 14.0
	blue_sb.content_margin_right = 24.0
	blue_sb.content_margin_bottom = 18.0

	var blue_pressed_sb := StyleBoxTexture.new()
	blue_pressed_sb.texture = blue_tex
	blue_pressed_sb.content_margin_left = 24.0
	blue_pressed_sb.content_margin_top = 16.0
	blue_pressed_sb.content_margin_right = 24.0
	blue_pressed_sb.content_margin_bottom = 16.0
	blue_pressed_sb.modulate_color = Color(0.82, 0.90, 1.0, 1.0)

	var blue_disabled_sb := StyleBoxTexture.new()
	blue_disabled_sb.texture = blue_tex
	blue_disabled_sb.content_margin_left = 24.0
	blue_disabled_sb.content_margin_top = 14.0
	blue_disabled_sb.content_margin_right = 24.0
	blue_disabled_sb.content_margin_bottom = 18.0
	blue_disabled_sb.modulate_color = Color(0.55, 0.58, 0.62, 0.72)

	_card = Panel.new()
	_card.name = "Card"
	_card.set_anchors_preset(Control.PRESET_CENTER)
	_card.offset_left = -470.0
	_card.offset_top = -430.0
	_card.offset_right = 470.0
	_card.offset_bottom = 430.0
	_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_card.grow_vertical = Control.GROW_DIRECTION_BOTH
	if popup_tex != null:
		var card_sb := StyleBoxTexture.new()
		card_sb.texture = popup_tex
		_card.add_theme_stylebox_override("panel", card_sb)
	add_child(_card)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.offset_left = 108.0
	vbox.offset_top = 110.0
	vbox.offset_right = -108.0
	vbox.offset_bottom = -110.0
	vbox.grow_horizontal = Control.GROW_DIRECTION_BOTH
	vbox.grow_vertical = Control.GROW_DIRECTION_BOTH
	vbox.add_theme_constant_override("separation", 16)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_card.add_child(vbox)

	_title_label = Label.new()
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if font_title != null:
		_title_label.add_theme_font_override("font", font_title)
	_title_label.add_theme_font_size_override("font_size", 42)
	_title_label.add_theme_color_override("font_color", Color(1.0, 0.902, 0.6, 1.0))
	_title_label.add_theme_color_override("font_shadow_color", Color(0.035, 0.078, 0.157, 0.8))
	_title_label.add_theme_color_override("font_outline_color", Color(0.369, 0.263, 0.118, 1.0))
	_title_label.add_theme_constant_override("shadow_offset_x", 0)
	_title_label.add_theme_constant_override("shadow_offset_y", 3)
	_title_label.add_theme_constant_override("outline_size", 7)
	vbox.add_child(_title_label)

	_desc_label = Label.new()
	_desc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if font_desc != null:
		_desc_label.add_theme_font_override("font", font_desc)
	_desc_label.add_theme_font_size_override("font_size", 30)
	_desc_label.add_theme_color_override("font_color", Color(0.949, 0.98, 1.0, 1.0))
	_desc_label.add_theme_color_override("font_shadow_color", Color(0.031, 0.071, 0.141, 0.69))
	_desc_label.add_theme_constant_override("shadow_offset_x", 0)
	_desc_label.add_theme_constant_override("shadow_offset_y", 2)
	_desc_label.add_theme_constant_override("line_spacing", 4)
	vbox.add_child(_desc_label)

	var buttons_row := VBoxContainer.new()
	buttons_row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	buttons_row.add_theme_constant_override("separation", 18)
	buttons_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(buttons_row)

	_buy_btn = Button.new()
	_buy_btn.focus_mode = Control.FOCUS_NONE
	_buy_btn.custom_minimum_size = Vector2(520.0, 108.0)
	_buy_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if font_title != null:
		_buy_btn.add_theme_font_override("font", font_title)
	_buy_btn.add_theme_font_size_override("font_size", 30)
	_buy_btn.add_theme_color_override("font_color", Color.WHITE)
	_buy_btn.add_theme_color_override("font_outline_color", Color(0.06, 0.26, 0.10, 1.0))
	_buy_btn.add_theme_constant_override("outline_size", 6)
	_buy_btn.add_theme_stylebox_override("normal", green_sb)
	_buy_btn.add_theme_stylebox_override("hover", green_sb)
	_buy_btn.add_theme_stylebox_override("pressed", green_pressed_sb)
	_buy_btn.add_theme_stylebox_override("disabled", green_disabled_sb)
	_buy_btn.pressed.connect(_on_buy_pressed)
	buttons_row.add_child(_buy_btn)

	_close_btn = Button.new()
	_close_btn.focus_mode = Control.FOCUS_NONE
	_close_btn.custom_minimum_size = Vector2(520.0, 104.0)
	_close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if font_title != null:
		_close_btn.add_theme_font_override("font", font_title)
	_close_btn.add_theme_font_size_override("font_size", 30)
	_close_btn.add_theme_color_override("font_color", Color.WHITE)
	_close_btn.add_theme_color_override("font_outline_color", Color(0.05, 0.14, 0.32, 1.0))
	_close_btn.add_theme_constant_override("outline_size", 6)
	_close_btn.add_theme_stylebox_override("normal", blue_sb)
	_close_btn.add_theme_stylebox_override("hover", blue_sb)
	_close_btn.add_theme_stylebox_override("pressed", blue_pressed_sb)
	_close_btn.add_theme_stylebox_override("disabled", blue_disabled_sb)
	_close_btn.text = tr("UI_NEW_GAME_CANCEL")
	_close_btn.pressed.connect(_on_close_pressed)
	buttons_row.add_child(_close_btn)

	_status_label = Label.new()
	_status_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_status_label.offset_left = 112.0
	_status_label.offset_top = 0.0
	_status_label.offset_right = -112.0
	_status_label.offset_bottom = 64.0
	_status_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.text = ""
	_status_label.visible = false
	if font_desc != null:
		_status_label.add_theme_font_override("font", font_desc)
	_status_label.add_theme_font_size_override("font_size", 24)
	_status_label.add_theme_color_override("font_color", Color(0.62, 0.96, 0.72, 1.0))
	_card.add_child(_status_label)

	_close_x_btn = Button.new()
	_close_x_btn.name = "CloseXBtn"
	_close_x_btn.focus_mode = Control.FOCUS_NONE
	_close_x_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_close_x_btn.offset_left = -104.0
	_close_x_btn.offset_top = 18.0
	_close_x_btn.offset_right = -18.0
	_close_x_btn.offset_bottom = 104.0
	_close_x_btn.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_close_x_btn.text = ""
	if close_x_tex != null:
		var cx_sb := StyleBoxTexture.new()
		cx_sb.texture = close_x_tex
		var cx_pressed_sb := StyleBoxTexture.new()
		cx_pressed_sb.texture = close_x_tex
		cx_pressed_sb.modulate_color = Color(0.84, 0.78, 0.72, 1.0)
		_close_x_btn.add_theme_stylebox_override("normal", cx_sb)
		_close_x_btn.add_theme_stylebox_override("hover", cx_sb)
		_close_x_btn.add_theme_stylebox_override("pressed", cx_pressed_sb)
		_close_x_btn.add_theme_stylebox_override("disabled", cx_pressed_sb)
	else:
		_close_x_btn.text = "X"
	_close_x_btn.pressed.connect(_on_close_pressed)
	_card.add_child(_close_x_btn)
	_sync_layout_to_viewport()


func open(is_soft_offer: bool = false) -> void:
	if GameState != null and GameState.is_ads_removed():
		return
	if not _ui_built:
		_build_ui()
	_is_soft_offer = is_soft_offer
	if BillingManager != null:
		BillingManager.sync_purchases_if_needed()
	if _status_label != null:
		_status_label.text = ""
		_status_label.visible = false
	refresh_ui()
	_sync_layout_to_viewport()
	var vp := get_viewport()
	if vp != null:
		ResponsiveUI.apply_adaptive_text_rules(self, vp)
	ResponsiveUI.animate_modal_open(self, _card, true)
	call_deferred("_position_status_label")


func refresh_ui() -> void:
	if not _ui_built:
		return
	var ads_removed := GameState != null and GameState.is_ads_removed()
	var billing_busy := BillingManager != null and BillingManager.is_busy()
	if _title_label != null:
		_title_label.text = tr("UI_IAP_SOFT_OFFER_TITLE") if _is_soft_offer else tr("UI_IAP_REMOVE_ADS_TITLE")
	if _desc_label != null:
		_desc_label.text = tr("UI_IAP_SOFT_OFFER_DESC") if _is_soft_offer else tr("UI_IAP_REMOVE_ADS_DESC")
	if billing_busy:
		if _buy_btn != null:
			_buy_btn.disabled = true
			_buy_btn.text = tr("UI_IAP_PROCESSING")
		if _close_btn != null:
			_close_btn.disabled = true
		if _close_x_btn != null:
			_close_x_btn.disabled = true
		return
	if _buy_btn != null:
		var price := BillingManager.get_formatted_price(BillingManager.PRODUCT_REMOVE_ADS) if BillingManager != null else ""
		_buy_btn.text = (tr("UI_IAP_BUY_REMOVE_ADS") % price) if not price.is_empty() else tr("UI_IAP_BUY_REMOVE_ADS_NO_PRICE")
		_buy_btn.disabled = ads_removed
	if _close_btn != null:
		_close_btn.text = tr("UI_IAP_CLOSE") if ads_removed else tr("UI_NEW_GAME_CANCEL")
		_close_btn.disabled = false
	if _close_x_btn != null:
		_close_x_btn.disabled = false


func _position_status_label() -> void:
	if _status_label == null or _close_btn == null or _card == null:
		return
	var buttons_row := _close_btn.get_parent() as Control
	var vbox := buttons_row.get_parent() as Control if buttons_row != null else null
	var base_y := (vbox.position.y if vbox != null else 0.0) + (buttons_row.position.y if buttons_row != null else 0.0)
	_status_label.position.y = base_y + _close_btn.position.y + _close_btn.size.y + 12.0


func _show_status(msg: String, status_color: Color = Color(0.62, 0.96, 0.72, 1.0)) -> void:
	if _status_label == null:
		return
	_status_label.text = msg
	_status_label.add_theme_color_override("font_color", status_color)
	_status_label.visible = true
	_position_status_label()


func _on_buy_pressed() -> void:
	if BillingManager == null or BillingManager.is_busy():
		return
	if GameState != null and GameState.is_ads_removed():
		return
	if _status_label != null:
		_status_label.text = ""
		_status_label.visible = false
	if _buy_btn != null:
		_buy_btn.disabled = true
		_buy_btn.text = tr("UI_IAP_PROCESSING")
	if _close_btn != null:
		_close_btn.disabled = true
	if _close_x_btn != null:
		_close_x_btn.disabled = true
	BillingManager.purchase_remove_ads()


func _on_close_pressed() -> void:
	if BillingManager != null and BillingManager.is_busy():
		return
	if ResponsiveUI.is_modal_closing(self):
		return
	ResponsiveUI.animate_modal_close(self, _card)
	closed.emit()


func _on_ads_removed_changed(_removed: bool) -> void:
	refresh_ui()


func _on_iap_price_updated(product_id: String, _formatted_price: String) -> void:
	if BillingManager == null:
		return
	if product_id == BillingManager.PRODUCT_REMOVE_ADS and not BillingManager.is_busy():
		refresh_ui()


func _on_iap_purchase_succeeded(product_id: String) -> void:
	if BillingManager == null or product_id != BillingManager.PRODUCT_REMOVE_ADS:
		return
	refresh_ui()
	if visible:
		_show_status(tr("UI_IAP_REMOVE_ADS_OK"), Color(0.56, 1.0, 0.68, 1.0))


func _on_iap_purchase_pending(product_id: String) -> void:
	if BillingManager == null or product_id != BillingManager.PRODUCT_REMOVE_ADS:
		return
	refresh_ui()
	if visible:
		_show_status(tr("UI_IAP_PENDING"), Color(1.0, 0.88, 0.45, 1.0))


func _on_iap_purchase_cancelled(product_id: String) -> void:
	if BillingManager == null or product_id != BillingManager.PRODUCT_REMOVE_ADS:
		return
	refresh_ui()
	if visible:
		_show_status(tr("UI_IAP_CANCELLED"), Color(0.86, 0.90, 0.96, 1.0))


func _on_iap_purchase_failed(product_id: String, reason: String) -> void:
	if BillingManager == null or product_id != BillingManager.PRODUCT_REMOVE_ADS:
		return
	refresh_ui()
	if visible:
		var msg := tr("UI_IAP_UNAVAILABLE") if reason == "unavailable" else tr("UI_IAP_FAILED")
		_show_status(msg, Color(1.0, 0.56, 0.52, 1.0))
