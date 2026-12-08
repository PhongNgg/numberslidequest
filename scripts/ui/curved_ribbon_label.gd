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

@export var font_color: Color = Color(1.0, 0.96, 0.76, 1.0):
	set(v):
		font_color = v
		queue_redraw()

@export var outline_color: Color = Color(0.06, 0.13, 0.20, 1.0):
	set(v):
		outline_color = v
		queue_redraw()

@export var outline_size: int = 12:
	set(v):
		outline_size = v
		queue_redraw()

@export var shadow_color: Color = Color(0.0, 0.0, 0.0, 0.55):
	set(v):
		shadow_color = v
		queue_redraw()

@export var shadow_offset: Vector2 = Vector2(0.0, 4.0):
	set(v):
		shadow_offset = v
		queue_redraw()

# Positive arch_ratio curves the center UPWARD along an arched ribbon.
# 0.0 draws flat centered text.
@export var arch_ratio: float = 0.18:
	set(v):
		arch_ratio = v
		queue_redraw()

@export var letter_spacing: float = 1.5:
	set(v):
		letter_spacing = v
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = false
	resized.connect(queue_redraw)
	queue_redraw()


func _compute_char_widths(font: Font, fs: int) -> PackedFloat32Array:
	var widths := PackedFloat32Array()
	var n := text.length()
	widths.resize(n)
	for i in range(n):
		var ch := text.substr(i, 1)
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


func _pick_font_size(font: Font) -> int:
	var avail_w := maxf(40.0, size.x - 10.0)
	var avail_h := maxf(24.0, size.y - 4.0)
	var fs := max_font_size
	while fs > min_font_size:
		var widths := _compute_char_widths(font, fs)
		var tw := _total_width(widths) + float(outline_size)
		var lh := font.get_height(fs)
		if tw <= avail_w and lh <= avail_h * 1.08:
			return fs
		fs -= 1
	return min_font_size


func _draw() -> void:
	if text.is_empty() or size.x < 10.0 or size.y < 10.0:
		return

	var font: Font = ResponsiveUI.get_ribbon_font()
	var fs := _pick_font_size(font)
	var widths := _compute_char_widths(font, fs)
	var total_w := _total_width(widths)
	if total_w <= 1.0:
		return

	var half_w := total_w * 0.5
	var center_x := size.x * 0.5
	var arch_px := clampf(size.y * arch_ratio, -size.y * 0.36, size.y * 0.36)
	var ascent := font.get_ascent(fs)
	var descent := font.get_descent(fs)
	# Visually center the arc envelope vertically inside the safe rect
	var baseline_center_y := size.y * 0.5 + (ascent - descent) * 0.38 + arch_px * 0.32

	var cursor_x := -half_w
	var n := text.length()
	for i in range(n):
		var ch := text.substr(i, 1)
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
