class_name CurvedRibbonLabel
extends Control

@export var text: String = "":
	set(v):
		text = v
		queue_redraw()

@export var max_font_size: int = 56:
	set(v):
		max_font_size = v
		queue_redraw()

@export var min_font_size: int = 22:
	set(v):
		min_font_size = v
		queue_redraw()

@export var font_color: Color = Color(0.847, 0.961, 1.0, 1.0):
	set(v):
		font_color = v
		queue_redraw()

@export var outline_color: Color = Color(0.369, 0.263, 0.118, 1.0):
	set(v):
		outline_color = v
		queue_redraw()

@export var outline_size: int = 8:
	set(v):
		outline_size = v
		queue_redraw()

@export var shadow_color: Color = Color(0.035, 0.078, 0.157, 0.80):
	set(v):
		shadow_color = v
		queue_redraw()

@export var shadow_offset: Vector2 = Vector2(0.0, 3.0):
	set(v):
		shadow_offset = v
		queue_redraw()

# Positive arch_ratio curves the center UPWARD along an arched ribbon.
# 0.0 draws flat centered text (straight ribbon).
@export var arch_ratio: float = 0.0:
	set(v):
		arch_ratio = v
		queue_redraw()

@export var letter_spacing: float = 1.5:
	set(v):
		letter_spacing = v
		queue_redraw()

@export var custom_font: Font = null:
	set(v):
		custom_font = v
		queue_redraw()

var _cached_key: Array = []
var _cached_fs: int = 0
var _cached_widths: PackedFloat32Array = PackedFloat32Array()
var _cached_total_w: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = false
	resized.connect(queue_redraw)
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		queue_redraw()


func _get_display_text() -> String:
	return "" if text.is_empty() else tr(text)


func _compute_char_widths(font: Font, fs: int, display_text: String) -> PackedFloat32Array:
	var widths := PackedFloat32Array()
	var n := display_text.length()
	widths.resize(n)
	for i in range(n):
		var ch := display_text.substr(i, 1)
		var raw_w := font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		if ch == " ":
			widths[i] = maxf(raw_w * 0.85, float(fs) * 0.26)
		else:
			widths[i] = raw_w * 1.04
	return widths


func _total_width(widths: PackedFloat32Array) -> float:
	var n := widths.size()
	if n == 0:
		return 0.0
	var total := 0.0
	for i in range(n):
		total += widths[i]
		if i < n - 1:
			total += letter_spacing
	return total


func _fits_font_size(font: Font, display_text: String, fs: int, avail_w: float, avail_h: float, is_straight: bool) -> bool:
	var tw := 0.0
	if is_straight:
		tw = font.get_string_size(display_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + float(outline_size)
	else:
		var widths := _compute_char_widths(font, fs, display_text)
		tw = _total_width(widths) + float(outline_size)
	var lh := font.get_height(fs)
	return tw <= avail_w and lh <= avail_h * 0.96


func _pick_font_size(font: Font, display_text: String) -> int:
	var avail_w := maxf(40.0, size.x - 12.0)
	var avail_h := maxf(24.0, size.y - 6.0)
	var lo := min_font_size
	var hi := maxi(min_font_size, max_font_size)
	var best := lo
	var is_straight := absf(arch_ratio) < 0.001
	while lo <= hi:
		var mid := (lo + hi) >> 1
		if _fits_font_size(font, display_text, mid, avail_w, avail_h, is_straight):
			best = mid
			lo = mid + 1
		else:
			hi = mid - 1
	return best


func _draw() -> void:
	var display_text := _get_display_text()
	if display_text.is_empty() or size.x < 10.0 or size.y < 10.0:
		return

	var font: Font = custom_font if custom_font != null else ResponsiveUI.get_ribbon_font()
	var is_straight := absf(arch_ratio) < 0.001
	var layout_key: Array = [
		display_text,
		size,
		arch_ratio,
		max_font_size,
		min_font_size,
		outline_size,
		letter_spacing,
		font,
	]
	if _cached_key != layout_key:
		_cached_key = layout_key
		_cached_fs = _pick_font_size(font, display_text)
		if is_straight:
			_cached_widths = PackedFloat32Array()
			_cached_total_w = font.get_string_size(display_text, HORIZONTAL_ALIGNMENT_LEFT, -1, _cached_fs).x
		else:
			_cached_widths = _compute_char_widths(font, _cached_fs, display_text)
			_cached_total_w = _total_width(_cached_widths)

	var fs := _cached_fs
	var ascent := font.get_ascent(fs)
	var descent := font.get_descent(fs)

	# Straight ribbon mode (arch_ratio == 0.0): render whole string centered horizontally & vertically
	if is_straight:
		var str_w := _cached_total_w
		var draw_x := (size.x - str_w) * 0.5
		var draw_y := size.y * 0.5 + (ascent - descent) * 0.5
		var base_pos := Vector2(draw_x, draw_y)
		if shadow_color.a > 0.01:
			font.draw_string_outline(
				get_canvas_item(),
				base_pos + shadow_offset,
				display_text,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				fs,
				outline_size + 2,
				shadow_color
			)
		if outline_size > 0:
			font.draw_string_outline(
				get_canvas_item(),
				base_pos,
				display_text,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				fs,
				outline_size,
				outline_color
			)
		font.draw_string(
			get_canvas_item(),
			base_pos,
			display_text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			fs,
			font_color
		)
		return

	var widths := _cached_widths
	var total_w := _cached_total_w
	if total_w <= 1.0:
		return

	var half_w := total_w * 0.5
	var center_x := size.x * 0.5
	var arch_px := clampf(size.y * arch_ratio, -size.y * 0.36, size.y * 0.36)
	# Visually center the arc envelope vertically inside the safe rect
	var baseline_center_y := size.y * 0.5 + (ascent - descent) * 0.5 + arch_px * 0.5

	var cursor_x := -half_w
	var n := display_text.length()
	for i in range(n):
		var ch := display_text.substr(i, 1)
		var cw := widths[i]
		var char_mid_x := cursor_x + cw * 0.5
		cursor_x += cw + letter_spacing

		if ch == " ":
			continue

		var t := clampf(char_mid_x / maxf(1.0, half_w), -1.0, 1.0)
		# Parabolic arch: center (t=0) rises by -arch_px; ends (t=+-1) sit at 0
		var y_off := -arch_px * (1.0 - t * t)
		# Derivative dy/dx = 2 * arch_px * t / half_w
		var slope := (2.0 * arch_px * t) / maxf(1.0, half_w)
		var angle := clampf(atan(slope), -0.34, 0.34)

		var pos := Vector2(center_x + char_mid_x, baseline_center_y + y_off)

		# 1. Soft drop shadow
		if shadow_color.a > 0.01:
			draw_set_transform(pos + shadow_offset, angle, Vector2.ONE)
			font.draw_string_outline(
				get_canvas_item(),
				Vector2(-cw * 0.5, 0.0),
				ch,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				fs,
				outline_size + 2,
				shadow_color
			)

		# 2. Crisp thick outline + bold fill
		draw_set_transform(pos, angle, Vector2.ONE)
		if outline_size > 0:
			font.draw_string_outline(
				get_canvas_item(),
				Vector2(-cw * 0.5, 0.0),
				ch,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				fs,
				outline_size,
				outline_color
			)
		font.draw_string(
			get_canvas_item(),
			Vector2(-cw * 0.5, 0.0),
			ch,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			fs,
			font_color
		)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
