extends Node

const MAX_TABLET_CONTENT_WIDTH: float = 980.0
const MIN_BODY_FONT_PX: int = 24
const MIN_TITLE_FONT_PX: int = 34

const FONT_DISPLAY_PATH: String = "res://assets/fonts/Tektur-ExtraBold.ttf"
const FONT_DISPLAY_BOLD_PATH: String = "res://assets/fonts/Tektur-Bold.ttf"
const FONT_RIBBON_PATH: String = "res://assets/fonts/ChakraPetch-Bold.ttf"
const FONT_HUD_PATH: String = "res://assets/fonts/ChakraPetch-SemiBold.ttf"
const FONT_DIALOG_PATH: String = "res://assets/fonts/Exo2-SemiBold.ttf"
const FONT_DIALOG_BOLD_PATH: String = "res://assets/fonts/Exo2-Bold.ttf"

var _display_font: Font
var _ribbon_font: Font
var _ui_bold_font: Font
var _dialog_font: Font
var _dialog_bold_font: Font


func _load_font_or_fallback(path: String, fallback_weight: int = 700) -> Font:
	if ResourceLoader.exists(path):
		var loaded := load(path)
		if loaded is Font:
			return loaded as Font
	var sys := SystemFont.new()
	sys.font_names = PackedStringArray(["Segoe UI", "Roboto", "Noto Sans", "Arial", "sans-serif"])
	sys.font_weight = fallback_weight
	sys.multichannel_signed_distance_field = true
	return sys


func get_display_font() -> Font:
	if _display_font == null:
		_display_font = _load_font_or_fallback(FONT_DISPLAY_PATH, 900)
	return _display_font


func get_ribbon_font() -> Font:
	if _ribbon_font == null:
		_ribbon_font = _load_font_or_fallback(FONT_RIBBON_PATH, 800)
	return _ribbon_font


func get_ui_bold_font() -> Font:
	if _ui_bold_font == null:
		_ui_bold_font = _load_font_or_fallback(FONT_HUD_PATH, 700)
	return _ui_bold_font


func get_dialog_font() -> Font:
	if _dialog_font == null:
		_dialog_font = _load_font_or_fallback(FONT_DIALOG_PATH, 600)
	return _dialog_font


func get_dialog_bold_font() -> Font:
	if _dialog_bold_font == null:
		_dialog_bold_font = _load_font_or_fallback(FONT_DIALOG_BOLD_PATH, 700)
	return _dialog_bold_font


func fit_label_to_width(lbl: Label, max_width: float, max_size: int, min_size: int = 24) -> void:
	if lbl == null or max_width <= 40.0:
		return
	var font: Font = lbl.get_theme_font("font")
	if font == null:
		font = get_ribbon_font()
	var outline_pad := float(lbl.get_theme_constant("outline_size"))
	var lo := min_size
	var hi := max_size
	var target_fs := min_size
	var display_text := lbl.tr(lbl.text)
	while lo <= hi:
		var mid := (lo + hi) >> 1
		var measured := font.get_string_size(display_text, HORIZONTAL_ALIGNMENT_LEFT, -1, mid).x + outline_pad
		if measured <= max_width:
			target_fs = mid
			lo = mid + 1
		else:
			hi = mid - 1
	lbl.set_meta("_base_font_size", target_fs)
	lbl.add_theme_font_size_override("font_size", target_fs)


func fit_label_in_ribbon(
	banner: TextureRect,
	lbl: Label,
	safe_anchors: Array,
	max_size: int,
	min_size: int = 18,
	fallback_size: Vector2 = Vector2.ZERO
) -> void:
	if banner == null or lbl == null or safe_anchors.size() != 4:
		return
	var box_size := banner.size
	if box_size.x < 10.0 or box_size.y < 10.0:
		if fallback_size.x >= 10.0 and fallback_size.y >= 10.0:
			box_size = fallback_size
		else:
			box_size = Vector2(
				maxf(banner.custom_minimum_size.x, banner.offset_right - banner.offset_left),
				maxf(banner.custom_minimum_size.y, banner.offset_bottom - banner.offset_top)
			)
	if box_size.x < 10.0 or box_size.y < 10.0:
		return

	var dx := 0.0
	var dy := 0.0
	var dw := box_size.x
	var dh := box_size.y
	if banner.texture != null and banner.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED:
		var tex_size := banner.texture.get_size()
		if tex_size.x > 0.0 and tex_size.y > 0.0:
			var tex_aspect := tex_size.x / tex_size.y
			var box_aspect := box_size.x / box_size.y
			if tex_aspect > box_aspect:
				dw = box_size.x
				dh = box_size.x / tex_aspect
			else:
				dh = box_size.y
				dw = box_size.y * tex_aspect
			dx = (box_size.x - dw) * 0.5
			dy = (box_size.y - dh) * 0.5

	var sl := float(safe_anchors[0])
	var st := float(safe_anchors[1])
	var sr := float(safe_anchors[2])
	var sb := float(safe_anchors[3])

	lbl.anchor_left = (dx + dw * sl) / box_size.x
	lbl.anchor_top = (dy + dh * st) / box_size.y
	lbl.anchor_right = (dx + dw * sr) / box_size.x
	lbl.anchor_bottom = (dy + dh * sb) / box_size.y
	lbl.offset_left = 0.0
	lbl.offset_top = 0.0
	lbl.offset_right = 0.0
	lbl.offset_bottom = 0.0

	var avail_w := maxf(40.0, dw * (sr - sl) - 18.0)
	var avail_h := maxf(20.0, dh * (sb - st) - 4.0)
	var font: Font = lbl.get_theme_font("font")
	if font == null:
		font = get_ribbon_font()
	var outline_pad := float(lbl.get_theme_constant("outline_size"))
	var lo := min_size
	var hi := max_size
	var target_fs := min_size
	var display_text := lbl.tr(lbl.text)
	while lo <= hi:
		var mid := (lo + hi) >> 1
		var sz := font.get_string_size(display_text, HORIZONTAL_ALIGNMENT_LEFT, -1, mid)
		if sz.x * 1.08 + outline_pad <= avail_w and sz.y <= avail_h * 1.12:
			target_fs = mid
			lo = mid + 1
		else:
			hi = mid - 1
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.set_meta("_base_font_size", target_fs)
	lbl.add_theme_font_size_override("font_size", target_fs)


func fit_curved_ribbon_label(
	banner: TextureRect,
	curved_lbl: Control,
	safe_anchors: Array,
	max_size: int,
	min_size: int = 22,
	arch_ratio: float = 0.18,
	fallback_size: Vector2 = Vector2.ZERO
) -> void:
	if banner == null or curved_lbl == null or safe_anchors.size() != 4:
		return
	var box_size := banner.size
	if box_size.x < 10.0 or box_size.y < 10.0:
		if fallback_size.x >= 10.0 and fallback_size.y >= 10.0:
			box_size = fallback_size
		else:
			box_size = Vector2(
				maxf(banner.custom_minimum_size.x, banner.offset_right - banner.offset_left),
				maxf(banner.custom_minimum_size.y, banner.offset_bottom - banner.offset_top)
			)
	if box_size.x < 10.0 or box_size.y < 10.0:
		return

	var dx := 0.0
	var dy := 0.0
	var dw := box_size.x
	var dh := box_size.y
	if banner.texture != null and banner.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED:
		var tex_size := banner.texture.get_size()
		if tex_size.x > 0.0 and tex_size.y > 0.0:
			var tex_aspect := tex_size.x / tex_size.y
			var box_aspect := box_size.x / box_size.y
			if tex_aspect > box_aspect:
				dw = box_size.x
				dh = box_size.x / tex_aspect
			else:
				dh = box_size.y
				dw = box_size.y * tex_aspect
			dx = (box_size.x - dw) * 0.5
			dy = (box_size.y - dh) * 0.5

	var sl := float(safe_anchors[0])
	var st := float(safe_anchors[1])
	var sr := float(safe_anchors[2])
	var sb := float(safe_anchors[3])

	curved_lbl.anchor_left = (dx + dw * sl) / box_size.x
	curved_lbl.anchor_top = (dy + dh * st) / box_size.y
	curved_lbl.anchor_right = (dx + dw * sr) / box_size.x
	curved_lbl.anchor_bottom = (dy + dh * sb) / box_size.y
	curved_lbl.offset_left = 0.0
	curved_lbl.offset_top = 0.0
	curved_lbl.offset_right = 0.0
	curved_lbl.offset_bottom = 0.0
	curved_lbl.set("max_font_size", max_size)
	curved_lbl.set("min_font_size", min_size)
	curved_lbl.set("arch_ratio", arch_ratio)
	curved_lbl.queue_redraw()


func get_ui_font_scale(viewport: Viewport) -> float:
	if viewport == null:
		return 1.0
	var vp_size := viewport.get_visible_rect().size
	var aspect := vp_size.x / maxf(1.0, vp_size.y)
	var dpi := DisplayServer.screen_get_dpi()

	# Scale smoothly with viewport resolution relative to 1080x1920 baseline
	var res_scale := clampf(minf(vp_size.x / 1080.0, vp_size.y / 1920.0), 0.78, 1.15)
	var scale := res_scale
	# Narrow tall phones (20:9, 21:9) slightly reduce horizontal crowding while keeping text readable
	if aspect < 0.48:
		scale *= 0.93
	# Tablets / Foldables (4:3, 16:10): slight boost for viewing distance
	elif aspect > 0.65:
		scale *= 1.06

	# Compensate very high-DPI small physical screens (> 440 DPI) with +5% readability bump
	if dpi >= 440 and aspect <= 0.60:
		scale *= 1.05
	return clampf(scale, 0.80, 1.14)


func compute_safe_and_responsive_margins(
	vp_size: Vector2,
	win_size: Vector2i,
	safe: Rect2i,
	base_h: int = 28,
	base_top: int = 44,
	base_bottom: int = 44
) -> Dictionary:
	var top_pad := base_top
	var bottom_pad := base_bottom
	var side_pad_l := base_h
	var side_pad_r := base_h
	if win_size.y > 0:
		var scale_y := vp_size.y / float(win_size.y)
		top_pad = int(maxf(float(base_top), float(safe.position.y) * scale_y + 18.0))
		var bottom_inset := maxf(0.0, float(win_size.y - (safe.position.y + safe.size.y)))
		bottom_pad = int(maxf(float(base_bottom), bottom_inset * scale_y + 20.0))
	if win_size.x > 0:
		var scale_x := vp_size.x / float(win_size.x)
		var left_inset := maxf(0.0, float(safe.position.x) * scale_x)
		var right_inset := maxf(0.0, float(win_size.x - (safe.position.x + safe.size.x)) * scale_x)
		if left_inset > 0.0:
			side_pad_l = int(maxf(float(base_h), left_inset + 12.0))
		if right_inset > 0.0:
			side_pad_r = int(maxf(float(base_h), right_inset + 12.0))

	# On tablets/wide screens, cap content width to MAX_TABLET_CONTENT_WIDTH so UI stays centered & ergonomic
	if vp_size.x > MAX_TABLET_CONTENT_WIDTH + float(side_pad_l + side_pad_r):
		var tablet_pad := int((vp_size.x - MAX_TABLET_CONTENT_WIDTH) * 0.5)
		side_pad_l = maxi(side_pad_l, tablet_pad)
		side_pad_r = maxi(side_pad_r, tablet_pad)

	return {
		"left": side_pad_l,
		"right": side_pad_r,
		"top": top_pad,
		"bottom": bottom_pad,
	}


func apply_safe_and_responsive_margins(
	margin_box: MarginContainer,
	viewport: Viewport,
	base_h: int = 28,
	base_top: int = 44,
	base_bottom: int = 44
) -> void:
	if margin_box == null or viewport == null:
		return
	var margins := compute_safe_and_responsive_margins(
		viewport.get_visible_rect().size,
		DisplayServer.window_get_size(),
		DisplayServer.get_display_safe_area(),
		base_h,
		base_top,
		base_bottom
	)
	margin_box.add_theme_constant_override("margin_left", int(margins["left"]))
	margin_box.add_theme_constant_override("margin_right", int(margins["right"]))
	margin_box.add_theme_constant_override("margin_top", int(margins["top"]))
	margin_box.add_theme_constant_override("margin_bottom", int(margins["bottom"]))


func apply_adaptive_text_rules(root: Node, viewport: Viewport) -> void:
	if root == null or viewport == null:
		return
	var fscale := get_ui_font_scale(viewport)
	var locale := TranslationServer.get_locale()
	var base_sig := "%d|%s" % [int(round(fscale * 1000.0)), locale]
	_walk_and_adapt_text(root, fscale, base_sig)


func _walk_and_adapt_text(node: Node, fscale: float, base_sig: String = "") -> void:
	if node is Label:
		var lbl := node as Label
		if lbl.get_meta("_last_adapted_sig", "") != base_sig:
			lbl.set_meta("_last_adapted_sig", base_sig)
			if not lbl.has_meta("_base_font_size"):
				var fs := lbl.get_theme_font_size("font_size")
				if lbl.label_settings != null and lbl.label_settings.font_size > 0:
					fs = lbl.label_settings.font_size
				lbl.set_meta("_base_font_size", fs if fs > 0 else 28)
			var base_fs: int = int(lbl.get_meta("_base_font_size"))
			var is_count_badge := lbl.name in ["HintCountLabel", "AutoSolveCountLabel"]
			var is_display_title := lbl.name in ["StoryTitle", "EndingTitle"] or is_count_badge
			var is_ribbon_title := lbl.name in ["ChapterLabel", "TitleLabel", "Title", "GuideTitle", "SpeakerLabel"]
			var is_toggle_lbl := (lbl.name.begins_with("Label") and lbl.get_parent() != null and lbl.get_parent().name == "Content")
			var is_title := is_display_title or is_ribbon_title or base_fs >= 36
			if lbl.label_settings == null:
				if is_display_title:
					lbl.add_theme_font_override("font", get_display_font())
				elif is_ribbon_title or is_toggle_lbl:
					lbl.add_theme_font_override("font", get_ribbon_font())
				else:
					lbl.add_theme_font_override("font", get_dialog_font())
			var min_floor := MIN_TITLE_FONT_PX if (is_title and not is_count_badge) else (18 if is_count_badge else MIN_BODY_FONT_PX)
			var adapted := maxi(min_floor, int(round(float(base_fs) * fscale)))
			if lbl.label_settings == null:
				lbl.add_theme_font_size_override("font_size", adapted)
				lbl.add_theme_constant_override("line_spacing", 4)
			lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

			# Prevent text overflow on narrow phones or long Vietnamese strings
			# Never apply autowrap or ellipsis to shrink-wrapped badge/pill labels (e.g. inside PanelContainer)
			var in_shrink_panel := (lbl.get_parent() is PanelContainer) and ((lbl.get_parent() as Control).size_flags_horizontal & Control.SIZE_EXPAND) == 0
			if lbl.autowrap_mode == TextServer.AUTOWRAP_OFF and not in_shrink_panel:
				if lbl.name in ["MechanicHint", "KeyLabel", "StatsLabel", "Desc", "ContinueHint"]:
					lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				elif lbl.name in ["ChapterLabel", "TitleLabel", "StoryTitle", "EndingTitle"]:
					lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

	elif node is RichTextLabel:
		var rtl := node as RichTextLabel
		if rtl.get_meta("_last_adapted_sig", "") != base_sig:
			rtl.set_meta("_last_adapted_sig", base_sig)
			rtl.add_theme_font_override("normal_font", get_dialog_font())
			rtl.add_theme_font_override("bold_font", get_dialog_bold_font())
			rtl.add_theme_constant_override("line_separation", 4)
			if not rtl.has_meta("_base_font_size"):
				var fs := rtl.get_theme_font_size("normal_font_size")
				rtl.set_meta("_base_font_size", fs if fs > 0 else 32)
			var base_fs: int = int(rtl.get_meta("_base_font_size"))
			var adapted := maxi(MIN_BODY_FONT_PX, int(round(float(base_fs) * fscale)))
			rtl.add_theme_font_size_override("normal_font_size", adapted)
			rtl.add_theme_font_size_override("bold_font_size", adapted)
			rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			rtl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			rtl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	elif node is Button:
		var btn := node as Button
		var avail_w_i := int(round(maxf(btn.size.x, btn.custom_minimum_size.x)))
		var btn_sig := "%s|%d|%s" % [base_sig, avail_w_i, btn.text]
		if btn.get_meta("_last_adapted_sig", "") != btn_sig:
			btn.set_meta("_last_adapted_sig", btn_sig)
			var btn_font := get_ribbon_font()
			btn.add_theme_font_override("font", btn_font)
			btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
			if not btn.has_meta("_base_font_size"):
				var fs := btn.get_theme_font_size("font_size")
				btn.set_meta("_base_font_size", fs if fs > 0 else 30)
			var base_fs: int = int(btn.get_meta("_base_font_size"))
			var adapted := maxi(20, int(round(float(base_fs) * fscale)))
			if not btn.text.is_empty():
				var btn_display_text := btn.tr(btn.text)
				var avail_w := maxf(btn.size.x, btn.custom_minimum_size.x)
				if avail_w > 60.0:
					var sb := btn.get_theme_stylebox("normal")
					var h_pad := 48.0
					if sb != null:
						h_pad = maxf(24.0, sb.content_margin_left + sb.content_margin_right + 16.0)
					var max_text_w := maxf(40.0, avail_w - h_pad)
					var outline_pad := float(btn.get_theme_constant("outline_size"))
					if btn_font.get_string_size(btn_display_text, HORIZONTAL_ALIGNMENT_LEFT, -1, adapted).x + outline_pad > max_text_w:
						var lo := 20
						var hi := adapted - 1
						var best := 20
						while lo <= hi:
							var mid := (lo + hi) >> 1
							if btn_font.get_string_size(btn_display_text, HORIZONTAL_ALIGNMENT_LEFT, -1, mid).x + outline_pad <= max_text_w:
								best = mid
								lo = mid + 1
							else:
								hi = mid - 1
						adapted = best
			btn.add_theme_font_size_override("font_size", adapted)
			btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			_bind_button_juice(btn)

	for child in node.get_children():
		_walk_and_adapt_text(child, fscale, base_sig)


func _bind_button_juice(btn: Button) -> void:
	if btn.has_meta("_juice_bound"):
		return
	btn.set_meta("_juice_bound", true)
	btn.button_down.connect(func():
		if btn.has_meta("_juice_tween"):
			var prev = btn.get_meta("_juice_tween")
			if prev is Tween and prev.is_running():
				prev.kill()
		btn.pivot_offset = btn.size * 0.5
		var tw := btn.create_tween()
		tw.tween_property(btn, "scale", Vector2(1.03, 0.93), 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		btn.set_meta("_juice_tween", tw)
	)
	btn.button_up.connect(func():
		if btn.has_meta("_juice_tween"):
			var prev = btn.get_meta("_juice_tween")
			if prev is Tween and prev.is_running():
				prev.kill()
		btn.pivot_offset = btn.size * 0.5
		var tw := btn.create_tween()
		tw.tween_property(btn, "scale", Vector2.ONE, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		btn.set_meta("_juice_tween", tw)
	)
	btn.hidden.connect(func():
		if btn.has_meta("_juice_tween"):
			var prev = btn.get_meta("_juice_tween")
			if prev is Tween and prev.is_running():
				prev.kill()
		btn.scale = Vector2.ONE
	)


func is_modal_closing(overlay: CanvasItem) -> bool:
	return overlay != null and bool(overlay.get_meta("_modal_closing", false))


func _set_modal_controls_interactable(root: Node, interactable: bool) -> void:
	if root == null:
		return
	if root is BaseButton:
		var btn := root as BaseButton
		if not interactable:
			if not btn.has_meta("_pre_close_mouse_filter"):
				btn.set_meta("_pre_close_mouse_filter", btn.mouse_filter)
			btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
		elif btn.has_meta("_pre_close_mouse_filter"):
			btn.mouse_filter = btn.get_meta("_pre_close_mouse_filter")
			btn.remove_meta("_pre_close_mouse_filter")
	for child in root.get_children():
		_set_modal_controls_interactable(child, interactable)


func hide_modal_immediate(overlay: CanvasItem, card: Control = null) -> void:
	if overlay == null:
		return
	if overlay.has_meta("_modal_tween"):
		var prev = overlay.get_meta("_modal_tween")
		if prev is Tween and prev.is_running():
			prev.kill()
	overlay.set_meta("_modal_closing", false)
	overlay.visible = false
	overlay.modulate.a = 1.0
	if overlay is Control:
		(overlay as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	_set_modal_controls_interactable(overlay, true)
	if card != null:
		if not overlay.is_ancestor_of(card):
			_set_modal_controls_interactable(card, true)
		card.scale = Vector2.ONE


func animate_modal_open(overlay: CanvasItem, card: Control = null, playful: bool = true) -> void:
	if overlay == null:
		return
	if overlay.has_meta("_modal_tween"):
		var prev = overlay.get_meta("_modal_tween")
		if prev is Tween and prev.is_running():
			prev.kill()
	overlay.set_meta("_modal_closing", false)
	if overlay is Control:
		(overlay as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	_set_modal_controls_interactable(overlay, true)
	if card != null and not overlay.is_ancestor_of(card):
		_set_modal_controls_interactable(card, true)
	overlay.visible = true
	overlay.modulate.a = 0.0
	var tw := overlay.create_tween().set_parallel(true)
	tw.tween_property(overlay, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if card != null:
		var card_sz := card.size if card.size.x > 0.0 else card.get_combined_minimum_size()
		card.pivot_offset = card_sz * 0.5
		card.scale = Vector2(0.88, 0.88)
		var trans := Tween.TRANS_BACK if playful else Tween.TRANS_CUBIC
		tw.tween_property(card, "scale", Vector2.ONE, 0.32).set_trans(trans).set_ease(Tween.EASE_OUT)
	overlay.set_meta("_modal_tween", tw)


func animate_modal_close(overlay: CanvasItem, card: Control = null) -> void:
	if overlay == null or not overlay.visible or is_modal_closing(overlay):
		return
	if overlay.has_meta("_modal_tween"):
		var prev = overlay.get_meta("_modal_tween")
		if prev is Tween and prev.is_running():
			prev.kill()
	overlay.set_meta("_modal_closing", true)
	if overlay is Control:
		(overlay as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	_set_modal_controls_interactable(overlay, false)
	if card != null and not overlay.is_ancestor_of(card):
		_set_modal_controls_interactable(card, false)
	var tw := overlay.create_tween().set_parallel(true)
	tw.tween_property(overlay, "modulate:a", 0.0, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	if card != null:
		var card_sz := card.size if card.size.x > 0.0 else card.get_combined_minimum_size()
		card.pivot_offset = card_sz * 0.5
		tw.tween_property(card, "scale", Vector2(0.92, 0.92), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(func():
		if is_instance_valid(overlay):
			overlay.set_meta("_modal_closing", false)
			overlay.visible = false
			overlay.modulate.a = 1.0
			if overlay is Control:
				(overlay as Control).mouse_filter = Control.MOUSE_FILTER_STOP
			_set_modal_controls_interactable(overlay, true)
		if card != null and is_instance_valid(card):
			if not is_instance_valid(overlay) or not overlay.is_ancestor_of(card):
				_set_modal_controls_interactable(card, true)
			card.scale = Vector2.ONE
	)
	overlay.set_meta("_modal_tween", tw)
