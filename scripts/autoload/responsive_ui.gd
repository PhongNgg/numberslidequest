extends Node

const MAX_TABLET_CONTENT_WIDTH: float = 920.0
const MIN_BODY_FONT_PX: int = 24
const MIN_TITLE_FONT_PX: int = 34

var _ribbon_font: FontVariation
var _ui_bold_font: FontVariation


func get_ribbon_font() -> FontVariation:
	if _ribbon_font == null:
		var sys := SystemFont.new()
		sys.font_names = PackedStringArray(["Segoe UI", "Roboto", "Noto Sans", "Arial", "sans-serif"])
		sys.font_weight = 900
		sys.multichannel_signed_distance_field = true
		_ribbon_font = FontVariation.new()
		_ribbon_font.base_font = sys
		_ribbon_font.variation_embolden = 0.55
		_ribbon_font.spacing_glyph = 1
	return _ribbon_font


func get_ui_bold_font() -> FontVariation:
	if _ui_bold_font == null:
		var sys := SystemFont.new()
		sys.font_names = PackedStringArray(["Segoe UI", "Roboto", "Noto Sans", "Arial", "sans-serif"])
		sys.font_weight = 700
		sys.multichannel_signed_distance_field = true
		_ui_bold_font = FontVariation.new()
		_ui_bold_font.base_font = sys
		_ui_bold_font.variation_embolden = 0.25
	return _ui_bold_font


func fit_label_to_width(lbl: Label, max_width: float, max_size: int, min_size: int = 24) -> void:
	if lbl == null or max_width <= 40.0:
		return
	var font: Font = lbl.get_theme_font("font")
	if font == null:
		font = get_ribbon_font()
	var outline_pad := float(lbl.get_theme_constant("outline_size"))
	var target_fs := max_size
	while target_fs > min_size:
		var measured := font.get_string_size(lbl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, target_fs).x + outline_pad
		if measured <= max_width:
			break
		target_fs -= 1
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
	var target_fs := max_size
	while target_fs > min_size:
		var sz := font.get_string_size(lbl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, target_fs)
		if sz.x * 1.08 + outline_pad <= avail_w and sz.y <= avail_h * 1.12:
			break
		target_fs -= 1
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

	var scale := 1.0
	# Narrow tall phones (20:9, 21:9) slightly reduce horizontal crowding while keeping text readable
	if aspect < 0.48:
		scale = 0.92
	# Tablets / Foldables (4:3, 16:10): slight boost for viewing distance
	elif aspect > 0.65:
		scale = 1.06

	# Compensate very high-DPI small physical screens (> 440 DPI) with +6% readability bump
	if dpi >= 440 and aspect <= 0.60:
		scale *= 1.06
	return clampf(scale, 0.88, 1.14)


func apply_safe_and_responsive_margins(
	margin_box: MarginContainer,
	viewport: Viewport,
	base_h: int = 28,
	base_top: int = 44,
	base_bottom: int = 44
) -> void:
	if margin_box == null or viewport == null:
		return
	var vp_size := viewport.get_visible_rect().size
	var win_size := DisplayServer.window_get_size()
	var safe := DisplayServer.get_display_safe_area()

	var top_pad := base_top
	var bottom_pad := base_bottom
	if win_size.y > 0:
		var scale_y := vp_size.y / float(win_size.y)
		top_pad = int(maxf(float(base_top), float(safe.position.y) * scale_y + 18.0))
		var bottom_inset := maxf(0.0, float(win_size.y - (safe.position.y + safe.size.y)))
		bottom_pad = int(maxf(float(base_bottom), bottom_inset * scale_y + 20.0))

	# On tablets/wide screens, cap content width to MAX_TABLET_CONTENT_WIDTH so UI stays centered & ergonomic
	var side_pad := base_h
	if vp_size.x > MAX_TABLET_CONTENT_WIDTH + float(base_h * 2):
		side_pad = int((vp_size.x - MAX_TABLET_CONTENT_WIDTH) * 0.5)

	margin_box.add_theme_constant_override("margin_left", side_pad)
	margin_box.add_theme_constant_override("margin_right", side_pad)
	margin_box.add_theme_constant_override("margin_top", top_pad)
	margin_box.add_theme_constant_override("margin_bottom", bottom_pad)


func apply_adaptive_text_rules(root: Node, viewport: Viewport) -> void:
	if root == null or viewport == null:
		return
	var fscale := get_ui_font_scale(viewport)
	_walk_and_adapt_text(root, fscale)


func _walk_and_adapt_text(node: Node, fscale: float) -> void:
	if node is Label:
		var lbl := node as Label
		if not lbl.has_meta("_base_font_size"):
			var fs := lbl.get_theme_font_size("font_size")
			lbl.set_meta("_base_font_size", fs if fs > 0 else 28)
		var base_fs: int = int(lbl.get_meta("_base_font_size"))
		var is_ribbon_title := lbl.name in ["ChapterLabel", "TitleLabel", "Title", "StoryTitle", "EndingTitle", "GuideTitle"]
		var is_title := is_ribbon_title or base_fs >= 36
		lbl.add_theme_font_override("font", get_ribbon_font() if is_title else get_ui_bold_font())
		var min_floor := MIN_TITLE_FONT_PX if is_title else MIN_BODY_FONT_PX
		var adapted := maxi(min_floor, int(round(float(base_fs) * fscale)))
		lbl.add_theme_font_size_override("font_size", adapted)

		# Prevent text overflow on narrow phones or long Vietnamese strings
		# Never apply autowrap or ellipsis to shrink-wrapped badge/pill labels (e.g. inside PanelContainer)
		var in_shrink_panel := (lbl.get_parent() is PanelContainer) and ((lbl.get_parent() as Control).size_flags_horizontal & Control.SIZE_EXPAND) == 0
		if lbl.autowrap_mode == TextServer.AUTOWRAP_OFF and not in_shrink_panel:
			if lbl.name in ["MechanicHint", "KeyLabel", "StatsLabel"]:
				lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			elif lbl.name in ["ChapterLabel", "TitleLabel", "StoryTitle", "EndingTitle"]:
				lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

	elif node is RichTextLabel:
		var rtl := node as RichTextLabel
		rtl.add_theme_font_override("normal_font", get_ui_bold_font())
		rtl.add_theme_font_override("bold_font", get_ribbon_font())
		if not rtl.has_meta("_base_font_size"):
			var fs := rtl.get_theme_font_size("normal_font_size")
			rtl.set_meta("_base_font_size", fs if fs > 0 else 32)
		var base_fs: int = int(rtl.get_meta("_base_font_size"))
		var adapted := maxi(MIN_BODY_FONT_PX + 2, int(round(float(base_fs) * fscale)))
		rtl.add_theme_font_size_override("normal_font_size", adapted)
		rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	elif node is Button:
		var btn := node as Button
		btn.add_theme_font_override("font", get_ui_bold_font())
		if not btn.has_meta("_base_font_size"):
			var fs := btn.get_theme_font_size("font_size")
			btn.set_meta("_base_font_size", fs if fs > 0 else 30)
		var base_fs: int = int(btn.get_meta("_base_font_size"))
		var adapted := maxi(MIN_BODY_FONT_PX + 2, int(round(float(base_fs) * fscale)))
		btn.add_theme_font_size_override("font_size", adapted)
		btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_bind_button_juice(btn)

	for child in node.get_children():
		_walk_and_adapt_text(child, fscale)


func _bind_button_juice(btn: Button) -> void:
	if btn.has_meta("_juice_bound"):
		return
	btn.set_meta("_juice_bound", true)
	btn.button_down.connect(func():
		btn.pivot_offset = btn.size * 0.5
		btn.create_tween().tween_property(btn, "scale", Vector2(0.92, 0.92), 0.06).set_trans(Tween.TRANS_QUAD)
	)
	btn.button_up.connect(func():
		btn.pivot_offset = btn.size * 0.5
		btn.create_tween().tween_property(btn, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	)
