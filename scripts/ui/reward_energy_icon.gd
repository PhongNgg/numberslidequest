extends Control
class_name RewardEnergyIcon

## Crisp vector-drawn golden-rimmed cyan energy medallion used in victory reward plaques
## and flying Koro reward animations. Zero extra texture RAM and crisp at any scale.


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.47
	if r <= 2.0:
		return
	draw_circle(c + Vector2(0.0, 2.0), r, Color(0.24, 0.12, 0.02, 0.50))
	draw_circle(c, r, Color(0.62, 0.40, 0.10, 1.0))
	draw_circle(c, r * 0.90, Color(0.98, 0.80, 0.30, 1.0))
	draw_circle(c, r * 0.77, Color(0.42, 0.25, 0.06, 1.0))
	draw_circle(c, r * 0.71, Color(0.10, 0.48, 0.88, 1.0))
	draw_circle(c + Vector2(0.0, -r * 0.05), r * 0.55, Color(0.24, 0.78, 1.0, 0.72))
	draw_arc(c, r * 0.56, deg_to_rad(205.0), deg_to_rad(265.0), 14, Color(1.0, 1.0, 1.0, 0.42), maxf(2.0, r * 0.10), true)

	var bolt := PackedVector2Array([
		c + Vector2(0.08, -0.54) * r,
		c + Vector2(-0.30, 0.06) * r,
		c + Vector2(-0.02, 0.06) * r,
		c + Vector2(-0.14, 0.56) * r,
		c + Vector2(0.32, -0.06) * r,
		c + Vector2(0.04, -0.06) * r,
	])
	var outline := PackedVector2Array(bolt)
	outline.append(bolt[0])
	draw_polyline(outline, Color(0.24, 0.10, 0.02, 0.95), maxf(2.5, r * 0.13), true)
	draw_colored_polygon(bolt, Color(1.0, 0.94, 0.46, 1.0))
	var inner_bolt := PackedVector2Array()
	for pt in bolt:
		inner_bolt.append(c + (pt - c) * 0.54)
	draw_colored_polygon(inner_bolt, Color(1.0, 1.0, 0.92, 0.85))
