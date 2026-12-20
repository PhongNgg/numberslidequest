extends CanvasLayer

## Debug-only floating AdMob Test Panel (Banner / Interstitial / Rewarded + Ad Inspector).
## Instantiated automatically by AdService ONLY when OS.is_debug_build().

const MAX_LOG_LINES: int = 5
const REFRESH_INTERVAL_SEC: float = 0.4

var _ad_service: Node = null
var _toggle_btn: Button
var _panel_root: PanelContainer
var _status_label: Label
var _banner_status_label: Label
var _interstitial_status_label: Label
var _rewarded_status_label: Label
var _iap_status_label: Label
var _soft_offer_status_label: Label
var _log_label: Label
var _refresh_timer: Timer
var _logs: PackedStringArray = PackedStringArray()


func bind_ad_service(svc: Node) -> void:
	_ad_service = svc


func _ready() -> void:
	layer = 120
	if not OS.is_debug_build():
		queue_free()
		return

	if _ad_service == null:
		var tree := get_tree()
		_ad_service = tree.root.get_node_or_null("AdService") if tree != null else null

	_build_ui()

	_refresh_timer = Timer.new()
	_refresh_timer.wait_time = REFRESH_INTERVAL_SEC
	_refresh_timer.one_shot = false
	_refresh_timer.timeout.connect(_refresh_status)
	add_child(_refresh_timer)

	if _ad_service != null and _ad_service.has_signal("debug_ad_event"):
		_ad_service.connect("debug_ad_event", _on_debug_ad_event)

	var vp := get_viewport()
	if vp != null:
		vp.size_changed.connect(_position_controls)
	_position_controls()
	_refresh_status()


func _exit_tree() -> void:
	if _refresh_timer != null:
		_refresh_timer.stop()
	var vp := get_viewport()
	if vp != null and vp.size_changed.is_connected(_position_controls):
		vp.size_changed.disconnect(_position_controls)
	if _ad_service != null and is_instance_valid(_ad_service) and _ad_service.has_signal("debug_ad_event"):
		if _ad_service.is_connected("debug_ad_event", _on_debug_ad_event):
			_ad_service.disconnect("debug_ad_event", _on_debug_ad_event)


func _build_ui() -> void:
	# Floating compact toggle button (placed below PerfOverlay on top-left to avoid overlapping Map/Sound)
	_toggle_btn = Button.new()
	_toggle_btn.name = "AdTestToggleBtn"
	_toggle_btn.text = "AD TEST"
	_toggle_btn.custom_minimum_size = Vector2(124.0, 52.0)
	_toggle_btn.add_theme_font_size_override("font_size", 20)
	_toggle_btn.add_theme_stylebox_override("normal", _make_btn_style(Color(0.08, 0.16, 0.28, 0.90), Color(0.26, 0.84, 0.98, 0.95)))
	_toggle_btn.add_theme_stylebox_override("hover", _make_btn_style(Color(0.12, 0.24, 0.38, 0.95), Color(0.40, 0.92, 1.0, 1.0)))
	_toggle_btn.add_theme_stylebox_override("pressed", _make_btn_style(Color(0.05, 0.11, 0.20, 0.95), Color(0.20, 0.72, 0.88, 1.0)))
	_toggle_btn.pressed.connect(_toggle_panel)
	add_child(_toggle_btn)

	# Main test panel (hidden by default)
	_panel_root = PanelContainer.new()
	_panel_root.name = "AdTestPanelRoot"
	_panel_root.visible = false
	var panel_sb := StyleBoxFlat.new()
	panel_sb.bg_color = Color(0.05, 0.08, 0.15, 0.94)
	panel_sb.border_width_left = 2
	panel_sb.border_width_top = 2
	panel_sb.border_width_right = 2
	panel_sb.border_width_bottom = 2
	panel_sb.border_color = Color(0.28, 0.82, 0.98, 0.95)
	panel_sb.set_corner_radius_all(14)
	panel_sb.content_margin_left = 16.0
	panel_sb.content_margin_top = 14.0
	panel_sb.content_margin_right = 16.0
	panel_sb.content_margin_bottom = 14.0
	_panel_root.add_theme_stylebox_override("panel", panel_sb)
	add_child(_panel_root)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_panel_root.add_child(scroll)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 10)
	scroll.add_child(vbox)

	# Header bar with title + Close X
	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 8)
	vbox.add_child(header_row)

	var title := Label.new()
	title.text = "ADMOB DEBUG TEST PANEL"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(0.55, 0.92, 1.0, 1.0))
	header_row.add_child(title)

	var close_btn := _make_action_btn("X", Color(0.45, 0.14, 0.18, 0.95), Vector2(52.0, 48.0))
	close_btn.pressed.connect(_toggle_panel)
	header_row.add_child(close_btn)

	# 1. Realtime status header
	_status_label = Label.new()
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.add_theme_font_size_override("font_size", 18)
	_status_label.add_theme_color_override("font_color", Color(0.86, 0.92, 0.98, 1.0))
	vbox.add_child(_status_label)

	vbox.add_child(HSeparator.new())

	# 2. Banner status (auto-loaded & always visible with safe bottom margin)
	_banner_status_label = _make_section_label("BANNER")
	vbox.add_child(_banner_status_label)

	vbox.add_child(HSeparator.new())

	# 3. Interstitial group
	_interstitial_status_label = _make_section_label("INTERSTITIAL")
	vbox.add_child(_interstitial_status_label)

	var inter_row := HBoxContainer.new()
	inter_row.add_theme_constant_override("separation", 8)
	vbox.add_child(inter_row)
	var btn_force_inter := _make_action_btn("Show Interstitial (Force)", Color(0.32, 0.20, 0.50, 0.95))
	btn_force_inter.pressed.connect(func() -> void:
		if _ad_service != null:
			if _panel_root != null and _panel_root.visible:
				_toggle_panel()
			_ad_service.call("force_show_interstitial", func() -> void:
				if is_inside_tree():
					_refresh_status()
			)
	)
	var btn_try_inter := _make_action_btn("Try Interstitial (Rules)", Color(0.22, 0.24, 0.40, 0.95))
	btn_try_inter.pressed.connect(func() -> void:
		if _ad_service != null:
			if _panel_root != null and _panel_root.visible:
				_toggle_panel()
			_ad_service.call("try_show_interstitial", 10, func() -> void:
				if is_inside_tree():
					_refresh_status()
			)
	)
	inter_row.add_child(btn_force_inter)
	inter_row.add_child(btn_try_inter)

	vbox.add_child(HSeparator.new())

	# 4. Rewarded group
	_rewarded_status_label = _make_section_label("REWARDED")
	vbox.add_child(_rewarded_status_label)

	var rew_row := HBoxContainer.new()
	rew_row.add_theme_constant_override("separation", 8)
	vbox.add_child(rew_row)
	var btn_rew_hints := _make_action_btn("+3 Hints", Color(0.14, 0.38, 0.24, 0.95))
	btn_rew_hints.pressed.connect(func() -> void:
		if _ad_service != null:
			_ad_service.call("request_rewarded_hints")
			if is_inside_tree():
				_refresh_status()
	)
	var btn_rew_revive := _make_action_btn("+8 Revive", Color(0.14, 0.36, 0.34, 0.95))
	btn_rew_revive.pressed.connect(func() -> void:
		if _ad_service != null:
			_ad_service.call("request_rewarded_revive")
			if is_inside_tree():
				_refresh_status()
	)
	var btn_rew_auto := _make_action_btn("+1 Auto", Color(0.38, 0.30, 0.12, 0.95))
	btn_rew_auto.pressed.connect(func() -> void:
		if _ad_service != null:
			_ad_service.call("request_rewarded_auto_solve")
			if is_inside_tree():
				_refresh_status()
	)
	rew_row.add_child(btn_rew_hints)
	rew_row.add_child(btn_rew_revive)
	rew_row.add_child(btn_rew_auto)

	vbox.add_child(HSeparator.new())

	# 4b. IAP Mock Test group (Editor / Debug builds)
	_iap_status_label = _make_section_label("IAP MOCK: OK")
	vbox.add_child(_iap_status_label)

	_soft_offer_status_label = Label.new()
	_soft_offer_status_label.text = "SoftOffer: inter=0/1 | cooldown=0s | store=N/A"
	_soft_offer_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_soft_offer_status_label.add_theme_font_size_override("font_size", 17)
	_soft_offer_status_label.add_theme_color_override("font_color", Color(0.84, 0.92, 1.0, 1.0))
	vbox.add_child(_soft_offer_status_label)

	var iap_outcome_row := HBoxContainer.new()
	iap_outcome_row.add_theme_constant_override("separation", 6)
	vbox.add_child(iap_outcome_row)
	var iap_outcomes := [
		["OK", "ok", Color(0.14, 0.38, 0.22, 0.95)],
		["FAIL", "failed", Color(0.46, 0.16, 0.16, 0.95)],
		["UNAVAIL", "unavailable", Color(0.42, 0.22, 0.14, 0.95)],
		["CANCEL", "cancelled", Color(0.24, 0.28, 0.36, 0.95)],
		["PENDING", "pending", Color(0.42, 0.34, 0.12, 0.95)],
	]
	for item in iap_outcomes:
		var lbl_txt: String = item[0]
		var mode_val: String = item[1]
		var bg_col: Color = item[2]
		var obtn := _make_action_btn(lbl_txt, bg_col)
		obtn.pressed.connect(func() -> void:
			var bm := _get_billing_manager()
			if bm != null:
				bm.set("debug_mock_outcome", mode_val)
				_on_debug_ad_event("IAP mock outcome -> %s" % mode_val)
				_refresh_status()
		)
		iap_outcome_row.add_child(obtn)

	var iap_helper_row := HBoxContainer.new()
	iap_helper_row.add_theme_constant_override("separation", 8)
	vbox.add_child(iap_helper_row)
	var btn_open_autosolve := _make_action_btn("Open Auto-Solve Popup", Color(0.16, 0.30, 0.50, 0.95))
	btn_open_autosolve.pressed.connect(func() -> void:
		var tree := get_tree()
		var cur := tree.current_scene if tree != null else null
		if cur != null and cur.has_method("_open_ad_modal"):
			_toggle_panel()
			cur.call("_open_ad_modal", "auto_solve")
		else:
			_on_debug_ad_event("Open a Gameplay scene first to test Auto-Solve popup")
	)
	var btn_reset_noads := _make_action_btn("Reset No-Ads", Color(0.32, 0.20, 0.42, 0.95))
	btn_reset_noads.pressed.connect(func() -> void:
		var tree := get_tree()
		var gs := tree.root.get_node_or_null("GameState") if tree != null else null
		if gs != null:
			if gs.has_method("set_ads_removed"):
				gs.call("set_ads_removed", false)
			if gs.has_method("reset_remove_ads_soft_offer_state"):
				gs.call("reset_remove_ads_soft_offer_state")
			_on_debug_ad_event("Reset ads_removed & soft-offer state")
			_refresh_status()
	)
	iap_helper_row.add_child(btn_open_autosolve)
	iap_helper_row.add_child(btn_reset_noads)

	vbox.add_child(HSeparator.new())

	# 5. Debug utilities: Ad Inspector + Event Log
	var btn_inspector := _make_action_btn("Open Ad Inspector", Color(0.16, 0.28, 0.48, 0.95))
	btn_inspector.pressed.connect(func() -> void:
		if _ad_service != null:
			_ad_service.call("open_ad_inspector")
	)
	vbox.add_child(btn_inspector)

	var log_title := _make_section_label("EVENT LOG (LAST 5)")
	vbox.add_child(log_title)

	var log_panel := PanelContainer.new()
	var log_sb := StyleBoxFlat.new()
	log_sb.bg_color = Color(0.02, 0.04, 0.08, 0.90)
	log_sb.set_corner_radius_all(8)
	log_sb.content_margin_left = 10.0
	log_sb.content_margin_top = 8.0
	log_sb.content_margin_right = 10.0
	log_sb.content_margin_bottom = 8.0
	log_panel.add_theme_stylebox_override("panel", log_sb)
	vbox.add_child(log_panel)

	_log_label = Label.new()
	_log_label.text = "(no events yet)"
	_log_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_log_label.add_theme_font_size_override("font_size", 17)
	_log_label.add_theme_color_override("font_color", Color(0.74, 0.96, 0.80, 1.0))
	log_panel.add_child(_log_label)


func _make_btn_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 2
	sb.border_color = border
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 10.0
	sb.content_margin_top = 6.0
	sb.content_margin_right = 10.0
	sb.content_margin_bottom = 6.0
	return sb


func _make_action_btn(label_text: String, bg: Color, min_sz: Vector2 = Vector2(0.0, 52.0)) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = min_sz
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_font_size_override("font_size", 18)
	btn.add_theme_stylebox_override("normal", _make_btn_style(bg, bg.lightened(0.35)))
	btn.add_theme_stylebox_override("hover", _make_btn_style(bg.lightened(0.12), bg.lightened(0.5)))
	btn.add_theme_stylebox_override("pressed", _make_btn_style(bg.darkened(0.18), bg.lightened(0.2)))
	return btn


func _make_section_label(txt: String) -> Label:
	var lbl := Label.new()
	lbl.text = txt
	lbl.add_theme_font_size_override("font_size", 19)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.52, 1.0))
	return lbl


func _position_controls() -> void:
	var vp := get_viewport()
	if vp == null:
		return
	var vp_sz := vp.get_visible_rect().size
	if vp_sz.x <= 10.0 or vp_sz.y <= 10.0:
		return

	var top_safe := 0.0
	var win_sz := Vector2(DisplayServer.window_get_size())
	var safe_rect := DisplayServer.get_display_safe_area()
	if win_sz.y > 0.0 and safe_rect.size.y > 0:
		top_safe = maxf(0.0, float(safe_rect.position.y) * (vp_sz.y / win_sz.y))

	if _toggle_btn != null:
		# Place on left edge below PerfOverlay & Top HUD buttons
		_toggle_btn.position = Vector2(14.0, top_safe + 148.0)

	if _panel_root != null:
		var panel_w := minf(vp_sz.x - 28.0, 760.0)
		var panel_h := minf(vp_sz.y - top_safe - 180.0, 820.0)
		_panel_root.size = Vector2(panel_w, maxf(360.0, panel_h))
		_panel_root.position = Vector2((vp_sz.x - panel_w) * 0.5, top_safe + 76.0)


func _toggle_panel() -> void:
	if _panel_root == null:
		return
	_panel_root.visible = not _panel_root.visible
	if _panel_root.visible:
		_position_controls()
		_refresh_status()
		if _refresh_timer != null:
			_refresh_timer.start()
	else:
		if _refresh_timer != null:
			_refresh_timer.stop()


func _shorten_unit_id(unit_id: String) -> String:
	if unit_id.is_empty():
		return "(empty)"
	var slash := unit_id.rfind("/")
	if slash >= 0 and slash + 1 < unit_id.length():
		return ".../" + unit_id.substr(slash + 1)
	return unit_id


func _get_billing_manager() -> Node:
	var tree := get_tree()
	return tree.root.get_node_or_null("BillingManager") if tree != null else null


func _refresh_status() -> void:
	if _iap_status_label != null:
		var bm := _get_billing_manager()
		var outcome := str(bm.get("debug_mock_outcome")).to_upper() if bm != null else "N/A"
		_iap_status_label.text = "IAP MOCK: %s" % outcome
	if _soft_offer_status_label != null:
		var tree := get_tree()
		var gs := tree.root.get_node_or_null("GameState") if tree != null else null
		var bm := _get_billing_manager()
		var inter_cnt := int(gs.get("session_interstitials_shown")) if gs != null else 0
		var inter_req := int(gs.get("REMOVE_ADS_SOFT_OFFER_AFTER_INTERSTITIALS")) if gs != null else 1
		var cd_left := 0
		if gs != null:
			var prog: Variant = gs.get("progress")
			if prog is Dictionary:
				var last_unix := int((prog as Dictionary).get("last_remove_ads_offer_unix", 0))
				if last_unix > 0:
					var cd_total := int(gs.get("REMOVE_ADS_SOFT_OFFER_COOLDOWN_SEC"))
					cd_left = maxi(0, cd_total - (int(Time.get_unix_time_from_system()) - last_unix))
		var store_txt := "Ready" if (bm != null and bm.has_method("is_store_ready") and bool(bm.call("is_store_ready"))) else "NotReady"
		_soft_offer_status_label.text = "SoftOffer: inter=%d/%d | cooldown=%ds | store=%s" % [
			inter_cnt, inter_req, cd_left, store_txt
		]
	if _ad_service == null or not is_instance_valid(_ad_service):
		return
	var is_android: bool = bool(_ad_service.call("is_android_runtime"))
	var sdk_init: bool = bool(_ad_service.call("is_sdk_initialized"))
	var units: Dictionary = _ad_service.call("get_active_unit_ids")

	if _status_label != null:
		var mode_txt := "Android SDK" if is_android else "PC Mock"
		var init_txt := "OK" if (sdk_init or not is_android) else "Pending"
		_status_label.text = (
			"Mode: %s  |  SDK Init: %s\n" % [mode_txt, init_txt]
			+ "Banner: %s  |  Inter: %s  |  Rew: %s" % [
				_shorten_unit_id(str(units.get("banner", ""))),
				_shorten_unit_id(str(units.get("interstitial", ""))),
				_shorten_unit_id(str(units.get("rewarded", ""))),
			]
		)

	if _banner_status_label != null:
		var b_vis: bool = bool(_ad_service.call("is_banner_visible"))
		var b_loaded: bool = bool(_ad_service.call("is_banner_loaded"))
		var b_h: int = int(_ad_service.call("get_banner_safe_height"))
		_banner_status_label.text = "BANNER: %s | %s | SafeH=%dpx" % [
			"Visible" if b_vis else "Hidden",
			"Loaded" if b_loaded else "Not Loaded",
			b_h,
		]

	if _interstitial_status_label != null:
		var i_ready: bool = bool(_ad_service.call("is_interstitial_ready"))
		var i_loading: bool = bool(_ad_service.call("is_interstitial_loading"))
		var i_showing: bool = bool(_ad_service.call("is_interstitial_showing"))
		var i_state := "Showing" if i_showing else ("Ready" if i_ready else ("Loading" if i_loading else "Not Ready"))
		var stats: Dictionary = _ad_service.call("get_interstitial_debug_stats")
		var cd_sec := int(ceil(float(stats.get("cooldown_left_sec", 0.0))))
		var rew_tag := " | Rew" if bool(stats.get("watched_rewarded", false)) else ""
		_interstitial_status_label.text = "INTERSTITIAL: %s | Lv %d/%d | CD %ds%s" % [
			i_state,
			int(stats.get("levels", 0)),
			int(stats.get("every_n", 3)),
			cd_sec,
			rew_tag,
		]

	if _rewarded_status_label != null:
		var r_busy: bool = bool(_ad_service.call("is_ad_in_progress"))
		var r_ready: bool = bool(_ad_service.call("is_rewarded_ready"))
		var r_loading: bool = bool(_ad_service.call("is_rewarded_loading"))
		var r_state := "Busy" if r_busy else ("Ready" if r_ready else ("Loading" if r_loading else "Not Ready"))
		_rewarded_status_label.text = "REWARDED: %s" % r_state


func _on_debug_ad_event(msg: String) -> void:
	var dt := Time.get_time_dict_from_system()
	var ts := "%02d:%02d:%02d" % [int(dt.get("hour", 0)), int(dt.get("minute", 0)), int(dt.get("second", 0))]
	_logs.append("[%s] %s" % [ts, msg])
	while _logs.size() > MAX_LOG_LINES:
		_logs.remove_at(0)
	if _log_label != null:
		_log_label.text = "\n".join(_logs)
	if _panel_root != null and _panel_root.visible:
		_refresh_status()
