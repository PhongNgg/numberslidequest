extends Control
class_name VictoryCelebrationFX

## 2D celebration animation layer rendered ON TOP OF VictoryOverlay/Card
## Supports two modes:
##   - Level Completed ("level"): Koro bounce + crystal-gold confetti burst + sparkle aura
##   - Planet Victory ("planet" / "ending"): Planet + Elemental Key + Koro + sunburst rays + multi-wave fireworks

const KORO_CHEER_PATH := "res://assets/textures/02_characters_props/koro_celebrate.webp"
const KORO_RECEIVE_KEY_PATH := "res://assets/textures/koro_receive_key.webp"
const KEY_ICON_PATH := "res://assets/textures/02_characters_props/key_elemental.webp"
const SEED_ICON_PATH := "res://assets/textures/02_characters_props/seed_of_life.webp"

var _koro_tex: Texture2D
var _koro_receive_key_tex: Texture2D
var _key_tex: Texture2D
var _seed_tex: Texture2D

var _hero_layer: Control
var _planet_rect: TextureRect
var _key_rect: TextureRect
var _koro_rect: TextureRect

var _target_card: Control
var _active: bool = false
var _is_planet_mode: bool = false
var _is_ending_mode: bool = false
var _elapsed: float = 0.0
var _wave_timer: float = 0.0
var _accent_color: Color = Color(1.0, 0.86, 0.38, 1.0)
var _hero_center: Vector2 = Vector2(540.0, 340.0)
var _card_rect_cached: Rect2 = Rect2(90.0, 380.0, 900.0, 1160.0)
var _ray_strength: float = 1.0

var _particles: Array[Dictionary] = []
var _rings: Array[Dictionary] = []
var _hero_tweens: Array[Tween] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 20
	visible = false
	_rng.randomize()

	_koro_tex = load(KORO_CHEER_PATH) as Texture2D if ResourceLoader.exists(KORO_CHEER_PATH) else null
	_koro_receive_key_tex = load(KORO_RECEIVE_KEY_PATH) as Texture2D if ResourceLoader.exists(KORO_RECEIVE_KEY_PATH) else _koro_tex
	_key_tex = load(KEY_ICON_PATH) as Texture2D if ResourceLoader.exists(KEY_ICON_PATH) else null
	_seed_tex = load(SEED_ICON_PATH) as Texture2D if ResourceLoader.exists(SEED_ICON_PATH) else null

	_hero_layer = Control.new()
	_hero_layer.name = "HeroShowcase"
	_hero_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hero_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hero_layer)

	_planet_rect = _make_sprite_rect("PlanetHero", Vector2(216.0, 216.0))
	_hero_layer.add_child(_planet_rect)

	_koro_rect = _make_sprite_rect("KoroHero", Vector2(210.0, 210.0))
	_koro_rect.texture = _koro_tex
	_hero_layer.add_child(_koro_rect)

	_key_rect = _make_sprite_rect("KeyHero", Vector2(132.0, 168.0))
	_key_rect.texture = _key_tex
	_hero_layer.add_child(_key_rect)


func _make_sprite_rect(node_name: String, sz: Vector2) -> TextureRect:
	var tr := TextureRect.new()
	tr.name = node_name
	tr.size = sz
	tr.custom_minimum_size = sz
	tr.pivot_offset = sz * 0.5
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.visible = false
	return tr


func play_level_clear_jump(start_screen_pos: Vector2, start_scale: float, accent: Color) -> void:
	_prepare_common(null, accent, false, false)
	_ray_strength = 0.0

	_planet_rect.visible = false
	_key_rect.visible = false
	_koro_rect.visible = true
	_koro_rect.texture = _koro_tex
	var vp_w := maxf(get_viewport_rect().size.x, 720.0)
	var koro_sz := minf(680.0, vp_w * 0.66)
	_koro_rect.size = Vector2(koro_sz, koro_sz)
	_koro_rect.pivot_offset = _koro_rect.size * 0.5

	_update_anchor_geometry()
	_layout_hero_sprites()

	var end_center := _hero_center
	var half_sz := _koro_rect.size * 0.5
	var p0 := start_screen_pos
	var p2 := end_center
	# High graceful parabolic leap off the top of the 3D board toward screen center
	var p1 := Vector2(lerpf(p0.x, p2.x, 0.5), minf(p0.y, p2.y) - maxf(140.0, vp_w * 0.16))

	var s0 := clampf(start_scale, 0.18, 0.50)
	_koro_rect.position = p0 - half_sz
	_koro_rect.scale = Vector2(s0, s0)
	_koro_rect.rotation_degrees = -6.0
	_koro_rect.modulate.a = 1.0

	# Takeoff sparkle puff right on the board rim where Koro launches
	_spawn_ring(p0, 18.0, 115.0, Color(0.85, 0.96, 1.0, 1.0), 0.36, 4.5)
	_spawn_confetti_burst(p0, 14, 260.0, 0.72)

	var jump_dur := 0.46
	var jump_tw := create_tween().set_parallel(true)
	jump_tw.tween_method(func(t: float):
		var u := 1.0 - t
		var pt := (u * u) * p0 + (2.0 * u * t) * p1 + (t * t) * p2
		_koro_rect.position = pt - half_sz,
		0.0, 1.0, jump_dur
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# Grow smoothly to full hero size by the apex and HOLD that exact size (no shrink-back!)
	jump_tw.tween_property(_koro_rect, "scale", Vector2.ONE, jump_dur * 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	jump_tw.tween_property(_koro_rect, "rotation_degrees", 0.0, jump_dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	jump_tw.tween_method(func(v: float): _ray_strength = v, 0.0, 1.0, jump_dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_hero_tweens.append(jump_tw)

	jump_tw.finished.connect(func():
		if not _active or _is_planet_mode:
			return
		_koro_rect.scale = Vector2.ONE
		# Big celebratory burst at full Koro size at screen center
		_spawn_ring(_hero_center, 48.0, 340.0, _accent_color, 0.62, 8.5)
		_spawn_ring(_hero_center, 28.0, 250.0, Color(0.85, 0.96, 1.0, 1.0), 0.48, 5.0)
		_spawn_confetti_burst(_hero_center, 44, 560.0, 1.12)
		_spawn_confetti_burst(_hero_center + Vector2(-220.0, -40.0), 16, 380.0, 0.92)
		_spawn_confetti_burst(_hero_center + Vector2(220.0, -40.0), 16, 380.0, 0.92)

		var final_pos := _hero_center - half_sz
		var bob := create_tween().set_loops()
		bob.tween_property(_koro_rect, "position:y", final_pos.y - 16.0, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		bob.parallel().tween_property(_koro_rect, "rotation_degrees", 4.5, 0.42).set_trans(Tween.TRANS_SINE)
		bob.tween_property(_koro_rect, "position:y", final_pos.y + 4.0, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		bob.parallel().tween_property(_koro_rect, "rotation_degrees", -4.5, 0.42).set_trans(Tween.TRANS_SINE)
		_hero_tweens.append(bob)
	)


func play_level_clear(card_node: Control, accent: Color) -> void:
	_prepare_common(card_node, accent, false, false)
	_ray_strength = 1.0

	_planet_rect.visible = false
	_key_rect.visible = false
	_koro_rect.visible = true
	_koro_rect.texture = _koro_tex
	var vp_w := maxf(get_viewport_rect().size.x, 720.0)
	var koro_sz := minf(432.0, vp_w * 0.44)
	_koro_rect.size = Vector2(koro_sz, koro_sz)
	_koro_rect.pivot_offset = _koro_rect.size * 0.5

	_update_anchor_geometry()
	_layout_hero_sprites()
	var final_pos := _koro_rect.position
	_koro_rect.position = final_pos + Vector2(0.0, 76.0)
	_koro_rect.scale = Vector2(0.25, 0.25)
	_koro_rect.modulate.a = 0.0

	var pop_tw := create_tween().set_parallel(true)
	pop_tw.tween_property(_koro_rect, "position", final_pos, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop_tw.tween_property(_koro_rect, "scale", Vector2.ONE, 0.44).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop_tw.tween_property(_koro_rect, "modulate:a", 1.0, 0.20)
	_hero_tweens.append(pop_tw)

	pop_tw.finished.connect(func():
		if not _active or _is_planet_mode:
			return
		var bob := create_tween().set_loops()
		bob.tween_property(_koro_rect, "position:y", final_pos.y - 14.0, 0.52).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		bob.parallel().tween_property(_koro_rect, "rotation_degrees", 4.5, 0.52).set_trans(Tween.TRANS_SINE)
		bob.tween_property(_koro_rect, "position:y", final_pos.y + 4.0, 0.52).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		bob.parallel().tween_property(_koro_rect, "rotation_degrees", -4.5, 0.52).set_trans(Tween.TRANS_SINE)
		_hero_tweens.append(bob)
	)

	_spawn_ring(_hero_center, 36.0, 260.0, _accent_color, 0.65, 7.0)
	_spawn_ring(_hero_center, 24.0, 200.0, Color(0.85, 0.96, 1.0, 1.0), 0.50, 4.0)
	_spawn_confetti_burst(_hero_center, 38, 500.0, 1.05)
	_spawn_confetti_burst(_hero_center + Vector2(-190.0, -40.0), 14, 360.0, 0.88)
	_spawn_confetti_burst(_hero_center + Vector2(190.0, -40.0), 14, 360.0, 0.88)


func play_planet_clear(card_node: Control, planet_tex: Texture2D, accent: Color, is_ending: bool = false) -> void:
	_prepare_common(card_node, accent, true, is_ending)
	_ray_strength = 1.0

	var use_combined_koro_key := (not is_ending) and _koro_receive_key_tex != null
	var vp_w := maxf(get_viewport_rect().size.x, 720.0)

	_planet_rect.visible = true
	_planet_rect.texture = planet_tex
	_planet_rect.size = Vector2(236.0, 236.0) if use_combined_koro_key else Vector2(228.0, 228.0)
	_planet_rect.pivot_offset = _planet_rect.size * 0.5

	_koro_rect.visible = true
	_koro_rect.texture = _koro_receive_key_tex if use_combined_koro_key else _koro_tex
	var koro_sz := minf(552.0, vp_w * 0.54) if use_combined_koro_key else minf(376.0, vp_w * 0.38)
	_koro_rect.size = Vector2(koro_sz, koro_sz)
	_koro_rect.pivot_offset = _koro_rect.size * 0.5

	_key_rect.visible = not use_combined_koro_key
	if _key_rect.visible:
		_key_rect.texture = _seed_tex if is_ending and _seed_tex != null else _key_tex
		_key_rect.size = Vector2(162.0, 162.0) if is_ending else Vector2(144.0, 174.0)
		_key_rect.pivot_offset = _key_rect.size * 0.5

	_update_anchor_geometry()
	_layout_hero_sprites()

	var p_pos := _planet_rect.position
	var k_pos := _koro_rect.position
	var key_pos := _key_rect.position

	_planet_rect.scale = Vector2(0.18, 0.18)
	_planet_rect.modulate.a = 0.0
	_koro_rect.position = k_pos + (Vector2(24.0, 78.0) if use_combined_koro_key else Vector2(-46.0, 74.0))
	_koro_rect.scale = Vector2(0.25, 0.25)
	_koro_rect.modulate.a = 0.0
	if _key_rect.visible:
		_key_rect.position = key_pos + Vector2(42.0, 68.0)
		_key_rect.scale = Vector2(0.22, 0.22)
		_key_rect.modulate.a = 0.0

	var p_tw := create_tween().set_parallel(true)
	p_tw.tween_property(_planet_rect, "scale", Vector2.ONE, 0.52).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	p_tw.tween_property(_planet_rect, "modulate:a", 1.0, 0.24)
	_hero_tweens.append(p_tw)

	var k_tw := create_tween().set_parallel(true)
	k_tw.tween_interval(0.10)
	k_tw.chain().tween_property(_koro_rect, "position", k_pos, 0.46).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	k_tw.parallel().tween_property(_koro_rect, "scale", Vector2.ONE, 0.46).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	k_tw.parallel().tween_property(_koro_rect, "modulate:a", 1.0, 0.20)
	_hero_tweens.append(k_tw)

	var finish_anchor_tw: Tween = k_tw
	if _key_rect.visible:
		var key_tw := create_tween().set_parallel(true)
		key_tw.tween_interval(0.16)
		key_tw.chain().tween_property(_key_rect, "position", key_pos, 0.48).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		key_tw.parallel().tween_property(_key_rect, "scale", Vector2.ONE, 0.48).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		key_tw.parallel().tween_property(_key_rect, "modulate:a", 1.0, 0.22)
		_hero_tweens.append(key_tw)
		finish_anchor_tw = key_tw

	finish_anchor_tw.finished.connect(func():
		if not _active or not _is_planet_mode:
			return
		var p_idle := create_tween().set_loops()
		p_idle.tween_property(_planet_rect, "scale", Vector2(1.06, 1.06), 1.05).set_trans(Tween.TRANS_SINE)
		p_idle.tween_property(_planet_rect, "scale", Vector2(0.98, 0.98), 1.05).set_trans(Tween.TRANS_SINE)
		_hero_tweens.append(p_idle)

		var k_idle := create_tween().set_loops()
		k_idle.tween_property(_koro_rect, "position:y", k_pos.y - 16.0, 0.50).set_trans(Tween.TRANS_SINE)
		k_idle.parallel().tween_property(_koro_rect, "rotation_degrees", -4.5 if use_combined_koro_key else -6.0, 0.50).set_trans(Tween.TRANS_SINE)
		k_idle.tween_property(_koro_rect, "position:y", k_pos.y + 4.0, 0.50).set_trans(Tween.TRANS_SINE)
		k_idle.parallel().tween_property(_koro_rect, "rotation_degrees", 4.5 if use_combined_koro_key else 4.0, 0.50).set_trans(Tween.TRANS_SINE)
		_hero_tweens.append(k_idle)

		if _key_rect.visible:
			var key_idle := create_tween().set_loops()
			key_idle.tween_property(_key_rect, "position:y", key_pos.y - 14.0, 0.72).set_trans(Tween.TRANS_SINE)
			key_idle.parallel().tween_property(_key_rect, "rotation_degrees", 8.0, 0.72).set_trans(Tween.TRANS_SINE)
			key_idle.tween_property(_key_rect, "position:y", key_pos.y + 6.0, 0.72).set_trans(Tween.TRANS_SINE)
			key_idle.parallel().tween_property(_key_rect, "rotation_degrees", -6.0, 0.72).set_trans(Tween.TRANS_SINE)
			_hero_tweens.append(key_idle)
	)

	_spawn_ring(_hero_center, 44.0, 360.0, _accent_color, 0.85, 9.0)
	_spawn_ring(_hero_center, 28.0, 290.0, Color(1.0, 0.92, 0.56, 1.0), 0.72, 6.0)
	_spawn_ring(_hero_center, 18.0, 220.0, Color(0.85, 0.97, 1.0, 1.0), 0.56, 4.0)

	_spawn_confetti_burst(_hero_center, 52, 620.0, 1.25)
	_spawn_confetti_burst(Vector2(_card_rect_cached.position.x + 64.0, _card_rect_cached.position.y + 80.0), 22, 460.0, 1.0)
	_spawn_confetti_burst(Vector2(_card_rect_cached.end.x - 64.0, _card_rect_cached.position.y + 80.0), 22, 460.0, 1.0)


func stop_and_hide() -> void:
	_active = false
	visible = false
	_clear_tweens()
	_particles.clear()
	_rings.clear()
	_planet_rect.visible = false
	_key_rect.visible = false
	_koro_rect.visible = false
	set_process(false)
	queue_redraw()


func sync_to_card(card_node: Control) -> void:
	_target_card = card_node
	if not _active:
		return
	_update_anchor_geometry()
	_layout_hero_sprites()
	queue_redraw()


func _prepare_common(card_node: Control, accent: Color, planet_mode: bool, ending_mode: bool) -> void:
	_clear_tweens()
	_particles.clear()
	_rings.clear()

	_target_card = card_node
	_accent_color = accent
	_is_planet_mode = planet_mode
	_is_ending_mode = ending_mode
	_elapsed = 0.0
	_wave_timer = 0.0
	_active = true
	visible = true
	set_process(true)
	_update_anchor_geometry()
	queue_redraw()


func _clear_tweens() -> void:
	for tw in _hero_tweens:
		if tw != null and tw.is_running():
			tw.kill()
	_hero_tweens.clear()
	_planet_rect.rotation_degrees = 0.0
	_koro_rect.rotation_degrees = 0.0
	_key_rect.rotation_degrees = 0.0


func _update_anchor_geometry() -> void:
	var vp := get_viewport_rect().size
	if _target_card != null and is_instance_valid(_target_card) and _target_card.visible and _target_card.size.x > 10.0:
		_card_rect_cached = _target_card.get_rect()
		# Position hero crest right on top of the popup card's upper rim, clamped safely inside viewport
		var min_hero_y := maxf(_koro_rect.size.y * 0.5 + 16.0, 180.0)
		var hero_y := clampf(_card_rect_cached.position.y - 68.0, min_hero_y, maxf(min_hero_y, vp.y * 0.36))
		_hero_center = Vector2(_card_rect_cached.position.x + _card_rect_cached.size.x * 0.5, hero_y)
	else:
		# Standalone Koro celebration (no popup card): center Koro hero right over the board
		var cw := minf(840.0, vp.x * 0.84)
		var ch := minf(840.0, vp.y * 0.50)
		_card_rect_cached = Rect2((vp.x - cw) * 0.5, (vp.y - ch) * 0.5, cw, ch)
		_hero_center = Vector2(vp.x * 0.5, vp.y * 0.48)


func _layout_hero_sprites() -> void:
	if _is_planet_mode:
		if not _key_rect.visible:
			_planet_rect.position = _hero_center + Vector2(-184.0, 20.0) - _planet_rect.size * 0.5
			_koro_rect.position = _hero_center + Vector2(68.0, -8.0) - _koro_rect.size * 0.5
		else:
			_planet_rect.position = _hero_center - _planet_rect.size * 0.5
			_koro_rect.position = _hero_center + Vector2(-214.0, 10.0) - _koro_rect.size * 0.5
			_key_rect.position = _hero_center + Vector2(188.0, 8.0) - _key_rect.size * 0.5
	else:
		_koro_rect.position = _hero_center - _koro_rect.size * 0.5


func _spawn_ring(origin: Vector2, r_start: float, r_end: float, col: Color, dur: float, width: float) -> void:
	_rings.append({
		"pos": origin,
		"r_start": r_start,
		"r_end": r_end,
		"color": col,
		"t": 0.0,
		"dur": dur,
		"width": width,
	})


func _spawn_confetti_burst(origin: Vector2, count: int, speed_max: float, scale_mult: float) -> void:
	var palette: Array[Color] = [
		_accent_color,
		Color(1.0, 0.90, 0.42, 1.0),
		Color(0.84, 0.96, 1.0, 1.0),
		Color(1.0, 1.0, 1.0, 1.0),
		Color(0.46, 0.88, 1.0, 1.0),
	]
	if _is_planet_mode:
		palette.append(Color(1.0, 0.58, 0.24, 1.0))
		palette.append(Color(0.54, 1.0, 0.64, 1.0))

	for _i in range(count):
		var angle := _rng.randf_range(-PI * 0.95, -PI * 0.05) if _rng.randf() < 0.72 else _rng.randf_range(0.0, TAU)
		var spd := _rng.randf_range(speed_max * 0.30, speed_max)
		var kind := _rng.randi_range(0, 2) # 0 = 4-point star, 1 = crystal diamond, 2 = confetti ribbon
		_particles.append({
			"pos": origin + Vector2(_rng.randf_range(-24.0, 24.0), _rng.randf_range(-16.0, 16.0)),
			"vel": Vector2(cos(angle) * spd, sin(angle) * spd - _rng.randf_range(40.0, 140.0)),
			"gravity": _rng.randf_range(340.0, 560.0),
			"drag": _rng.randf_range(0.965, 0.985),
			"size": _rng.randf_range(9.0, 20.0) * scale_mult,
			"rot": _rng.randf_range(0.0, TAU),
			"vrot": _rng.randf_range(-7.5, 7.5),
			"t": 0.0,
			"life": _rng.randf_range(1.15, 2.35),
			"color": palette[_rng.randi() % palette.size()],
			"kind": kind,
		})


func _process(delta: float) -> void:
	if not _active:
		return
	_elapsed += delta
	_wave_timer += delta

	# Periodic celebratory firework pops while popup stays open
	var wave_interval := 1.25 if _is_planet_mode else 1.85
	if _wave_timer >= wave_interval:
		_wave_timer = 0.0
		var burst_x := _rng.randf_range(_card_rect_cached.position.x + 70.0, _card_rect_cached.end.x - 70.0)
		var burst_y := _rng.randf_range(maxf(120.0, _hero_center.y - 40.0), _card_rect_cached.position.y + 220.0)
		var burst_pos := Vector2(burst_x, burst_y)
		if _is_planet_mode:
			_spawn_ring(burst_pos, 14.0, 150.0, _accent_color, 0.55, 4.5)
			_spawn_confetti_burst(burst_pos, 22, 380.0, 0.95)
		else:
			_spawn_confetti_burst(burst_pos, 10, 240.0, 0.78)

	# Update rings
	for i in range(_rings.size() - 1, -1, -1):
		var r: Dictionary = _rings[i]
		r["t"] = float(r["t"]) + delta
		if float(r["t"]) >= float(r["dur"]):
			_rings.remove_at(i)

	# Update particles
	for i in range(_particles.size() - 1, -1, -1):
		var p: Dictionary = _particles[i]
		p["t"] = float(p["t"]) + delta
		if float(p["t"]) >= float(p["life"]):
			_particles.remove_at(i)
			continue
		var vel: Vector2 = p["vel"]
		vel *= pow(float(p["drag"]), delta * 60.0)
		vel.y += float(p["gravity"]) * delta
		p["vel"] = vel
		p["pos"] = Vector2(p["pos"]) + vel * delta
		p["rot"] = float(p["rot"]) + float(p["vrot"]) * delta

	queue_redraw()


func _draw() -> void:
	if not _active:
		return

	# 1. Rotating cosmic sunburst glow behind the hero showcase (drawn above the popup card)
	var ray_count := 14 if _is_planet_mode else 10
	var ray_outer := 260.0 if _is_planet_mode else 175.0
	var ray_inner := 28.0
	var ray_alpha := (0.28 if _is_planet_mode else 0.20) * (0.85 + 0.15 * sin(_elapsed * 3.2)) * _ray_strength
	var base_rot := _elapsed * (0.42 if _is_planet_mode else 0.28)
	var ray_col := Color(_accent_color.r, _accent_color.g, _accent_color.b, ray_alpha)
	var ray_tip := Color(_accent_color.r, _accent_color.g, _accent_color.b, 0.0)
	var half_wedge := (TAU / float(ray_count)) * 0.24

	if _ray_strength > 0.01:
		for i in range(ray_count):
			var a := base_rot + float(i) * (TAU / float(ray_count))
			var p0 := _hero_center + Vector2(cos(a - half_wedge), sin(a - half_wedge)) * ray_inner
			var p1 := _hero_center + Vector2(cos(a + half_wedge), sin(a + half_wedge)) * ray_inner
			var p2 := _hero_center + Vector2(cos(a + half_wedge * 1.45), sin(a + half_wedge * 1.45)) * ray_outer
			var p3 := _hero_center + Vector2(cos(a - half_wedge * 1.45), sin(a - half_wedge * 1.45)) * ray_outer
			draw_polygon(
				PackedVector2Array([p0, p1, p2, p3]),
				PackedColorArray([ray_col, ray_col, ray_tip, ray_tip])
			)

		# Soft radiant halo disk
		draw_circle(_hero_center, 124.0 if _is_planet_mode else 96.0, Color(_accent_color.r, _accent_color.g, _accent_color.b, 0.18 * _ray_strength))
		draw_circle(_hero_center, 74.0 if _is_planet_mode else 58.0, Color(1.0, 0.98, 0.88, 0.20 * _ray_strength))

	# 2. Expanding shockwave rings
	for r in _rings:
		var k := clampf(float(r["t"]) / maxf(0.001, float(r["dur"])), 0.0, 1.0)
		var eased := 1.0 - pow(1.0 - k, 3.0)
		var rad := lerpf(float(r["r_start"]), float(r["r_end"]), eased)
		var col: Color = r["color"]
		col.a = (1.0 - k) * 0.85
		draw_arc(Vector2(r["pos"]), rad, 0.0, TAU, 48, col, maxf(1.5, float(r["width"]) * (1.0 - k * 0.6)), true)

	# 3. Confetti, crystal shards, and 4-point stars
	for p in _particles:
		var k := clampf(float(p["t"]) / maxf(0.001, float(p["life"])), 0.0, 1.0)
		var alpha := 1.0 - smoothstep(0.65, 1.0, k)
		var col: Color = p["color"]
		col.a = alpha
		var pos: Vector2 = p["pos"]
		var sz: float = float(p["size"]) * (1.0 - k * 0.25)
		var rot: float = float(p["rot"])
		var kind: int = int(p["kind"])

		if kind == 0:
			_draw_four_point_star(pos, sz, rot, col)
		elif kind == 1:
			_draw_diamond(pos, sz * 0.85, rot, col)
		else:
			_draw_confetti_strip(pos, sz, rot, col, float(p["t"]))


func _draw_four_point_star(center: Vector2, radius: float, rot: float, col: Color) -> void:
	var pts := PackedVector2Array()
	pts.resize(8)
	var inner := radius * 0.30
	for i in range(8):
		var a := rot + float(i) * (PI * 0.25)
		var r := radius if (i % 2 == 0) else inner
		pts[i] = center + Vector2(cos(a) * r, sin(a) * r)
	draw_colored_polygon(pts, col)


func _draw_diamond(center: Vector2, radius: float, rot: float, col: Color) -> void:
	var c := cos(rot)
	var s := sin(rot)
	var rx := radius * 0.55
	var ry := radius
	var pts := PackedVector2Array([
		center + Vector2(-s * ry, c * ry),
		center + Vector2(c * rx, s * rx),
		center + Vector2(s * ry, -c * ry),
		center + Vector2(-c * rx, -s * rx),
	])
	draw_colored_polygon(pts, col)


func _draw_confetti_strip(center: Vector2, sz: float, rot: float, col: Color, t: float) -> void:
	var flutter := 0.35 + 0.65 * absf(cos(t * 9.0 + rot))
	var w := sz * 0.95
	var h := sz * 0.42 * flutter
	var c := cos(rot)
	var s := sin(rot)
	var hw := Vector2(c, s) * (w * 0.5)
	var hh := Vector2(-s, c) * (h * 0.5)
	draw_colored_polygon(PackedVector2Array([
		center - hw - hh,
		center + hw - hh,
		center + hw + hh,
		center - hw + hh,
	]), col)
