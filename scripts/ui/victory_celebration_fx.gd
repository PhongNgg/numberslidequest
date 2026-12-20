extends Control
class_name VictoryCelebrationFX

## 2D celebration animation layer rendered ON TOP OF VictoryOverlay/Card
## Supports two modes:
##   - Level Completed ("level"): Koro bounce + crystal-gold confetti burst + sparkle aura
##   - Planet Victory ("planet" / "ending"): Planet + Elemental Key + Koro + sunburst rays + multi-wave fireworks

const KORO_CHEER_PATH := "res://assets/textures/02_characters_props/koro_celebrate.webp"
const KORO_CHEER_VISUAL_CENTER := Vector2(0.445, 0.500)  # Visual body centroid inside 768x768 koro_celebrate.webp
const KORO_RECEIVE_KEY_PATH := "res://assets/textures/koro_receive_key.webp"
const KORO_SEED_OF_LIFE_PATH := "res://assets/textures/02_characters_props/koro_seed_of_life.webp"
const KEY_ICON_PATH := "res://assets/textures/02_characters_props/key_elemental.webp"
const SEED_ICON_PATH := "res://assets/textures/02_characters_props/seed_of_life.webp"
const HINT_ICON_PATH := "res://assets/textures/02_icon_buttons/btn_hint_lightbulb.webp"
const ENERGY_ICON_PATH := "res://assets/textures/02_icon_buttons/icon_energy.webp"
const AUTO_SOLVE_ICON_PATH := "res://assets/textures/02_icon_buttons/btn_icon_auto_solve.webp"

const REWARD_BURST_ICON_PX: float = 70.0
const REWARD_BURST_STAGGER_S: float = 0.09
const REWARD_BURST_POP_DUR_S: float = 0.34
const REWARD_BURST_HOLD_DUR_S: float = 0.44
const REWARD_BURST_FLY_DUR_S: float = 0.44
const REWARD_BURST_FONT_PX: int = 36

const SEED_CLIMAX_CONVERGE_S: float = 1.15
const SEED_CLIMAX_SEED_HOLD_S: float = 0.90
const SEED_CLIMAX_EMBRACE_S: float = 0.50
const SEED_CLIMAX_SHOWCASE_S: float = 2.40
const SEED_CLIMAX_ASCEND_S: float = 0.78
const SEED_CLIMAX_TOTAL_S: float = SEED_CLIMAX_CONVERGE_S + SEED_CLIMAX_SEED_HOLD_S + SEED_CLIMAX_EMBRACE_S + SEED_CLIMAX_SHOWCASE_S + SEED_CLIMAX_ASCEND_S
const SEED_CLIMAX_ORBIT_SPEED: float = 0.42  # Slow, majestic cosmic rotation (rad/s)
const FIVE_PLANET_PATHS: Array[String] = [
	"res://assets/textures/03_planets/planet_kim.webp",
	"res://assets/textures/03_planets/planet_moc.webp",
	"res://assets/textures/03_planets/planet_thuy.webp",
	"res://assets/textures/03_planets/planet_hoa.webp",
	"res://assets/textures/03_planets/planet_tho.webp",
]
const ELEMENTAL_ORB_COLORS: Array[Color] = [
	Color(1.0, 0.86, 0.30, 1.0),  # Kim (Metal)
	Color(0.32, 0.96, 0.50, 1.0), # Moc (Wood)
	Color(0.30, 0.88, 1.0, 1.0),  # Thuy (Water)
	Color(1.0, 0.44, 0.18, 1.0),  # Hoa (Fire)
	Color(0.96, 0.72, 0.36, 1.0), # Tho (Stone)
]

var _koro_tex: Texture2D
var _koro_receive_key_tex: Texture2D
var _koro_seed_of_life_tex: Texture2D
var _key_tex: Texture2D
var _seed_tex: Texture2D
var _hint_tex: Texture2D
var _energy_tex: Texture2D
var _auto_solve_tex: Texture2D
var _five_planet_texs: Array[Texture2D] = []

var _hero_layer: Control
var _reward_fx_layer: Control
var _flash_rect: ColorRect
var _planet_rect: TextureRect
var _key_rect: TextureRect
var _koro_rect: TextureRect
var _orbit_planet_rects: Array[TextureRect] = []

var _target_card: Control
var _active: bool = false
var _is_planet_mode: bool = false
var _is_ending_mode: bool = false
var _is_seed_climax: bool = false
var _elapsed: float = 0.0
var _wave_timer: float = 0.0
var _accent_color: Color = Color(1.0, 0.86, 0.38, 1.0)
var _hero_center: Vector2 = Vector2(540.0, 340.0)
var _card_rect_cached: Rect2 = Rect2(90.0, 380.0, 900.0, 1160.0)
var _ray_strength: float = 1.0
var _flash_alpha: float = 0.0
var _flash_color: Color = Color(0.96, 1.0, 0.90, 1.0)
var _orb_phase: int = 0  # 0=off, 1=converge, 2=orbit
var _orb_progress: float = 0.0
var _orb_orbit_rx: float = 360.0
var _orb_orbit_ry: float = 390.0
var _orb_radius_scale: float = 1.0
var _orb_angle_accum: float = 0.0
var _orb_orbit_alpha: float = 0.0

const MAX_PARTICLES: int = 140

var _p_pos := PackedVector2Array()
var _p_vel := PackedVector2Array()
var _p_gravity := PackedFloat32Array()
var _p_drag := PackedFloat32Array()
var _p_size := PackedFloat32Array()
var _p_rot := PackedFloat32Array()
var _p_vrot := PackedFloat32Array()
var _p_t := PackedFloat32Array()
var _p_life := PackedFloat32Array()
var _p_color := PackedColorArray()
var _p_kind := PackedInt32Array()
var _p_count: int = 0

var _tri_pts := PackedVector2Array()
var _tri_cols := PackedColorArray()
var _tri_indices := PackedInt32Array()

var _rings: Array[Dictionary] = []
var _hero_tweens: Array[Tween] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 20
	visible = false
	_rng.randomize()

	_five_planet_texs.clear()

	_hero_layer = Control.new()
	_hero_layer.name = "HeroShowcase"
	_hero_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hero_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hero_layer)

	_reward_fx_layer = Control.new()
	_reward_fx_layer.name = "RewardBurstLayer"
	_reward_fx_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_reward_fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_reward_fx_layer)

	_orbit_planet_rects.clear()
	for i in range(FIVE_PLANET_PATHS.size()):
		var op := _make_sprite_rect("OrbitPlanet_%d" % i, Vector2(160.0, 160.0))
		_hero_layer.add_child(op)
		_orbit_planet_rects.append(op)

	_planet_rect = _make_sprite_rect("PlanetHero", Vector2(216.0, 216.0))
	_hero_layer.add_child(_planet_rect)

	_koro_rect = _make_sprite_rect("KoroHero", Vector2(210.0, 210.0))
	_koro_rect.texture = _koro_tex
	_hero_layer.add_child(_koro_rect)

	_key_rect = _make_sprite_rect("KeyHero", Vector2(132.0, 168.0))
	_key_rect.texture = _key_tex
	_hero_layer.add_child(_key_rect)

	_flash_rect = ColorRect.new()
	_flash_rect.name = "FlashBloom"
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.color = Color(0.96, 1.0, 0.90, 0.0)
	_flash_rect.visible = false
	add_child(_flash_rect)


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


func _ensure_common_textures() -> void:
	if _koro_tex == null and ResourceLoader.exists(KORO_CHEER_PATH):
		_koro_tex = load(KORO_CHEER_PATH) as Texture2D
	if _key_tex == null and ResourceLoader.exists(KEY_ICON_PATH):
		_key_tex = load(KEY_ICON_PATH) as Texture2D
	if _hint_tex == null and ResourceLoader.exists(HINT_ICON_PATH):
		_hint_tex = load(HINT_ICON_PATH) as Texture2D
	if _energy_tex == null and ResourceLoader.exists(ENERGY_ICON_PATH):
		_energy_tex = load(ENERGY_ICON_PATH) as Texture2D
	if _auto_solve_tex == null and ResourceLoader.exists(AUTO_SOLVE_ICON_PATH):
		_auto_solve_tex = load(AUTO_SOLVE_ICON_PATH) as Texture2D
	if _koro_rect != null and _koro_rect.texture == null:
		_koro_rect.texture = _koro_tex
	if _key_rect != null and _key_rect.texture == null:
		_key_rect.texture = _key_tex


func play_level_clear_jump(start_screen_pos: Vector2, start_scale: float, accent: Color, reward_items: Array[Dictionary] = [], on_reward_arrived: Callable = Callable()) -> void:
	_ensure_common_textures()
	_prepare_common(null, accent, false, false)
	_ray_strength = 0.0

	_planet_rect.visible = false
	_key_rect.visible = false
	_koro_rect.visible = true
	_koro_rect.texture = _koro_tex
	var vp_w := maxf(get_viewport_rect().size.x, 720.0)
	var koro_sz := minf(680.0, vp_w * 0.66)
	_koro_rect.size = Vector2(koro_sz, koro_sz)
	var koro_pivot := _get_koro_visual_pivot()
	_koro_rect.pivot_offset = koro_pivot

	_update_anchor_geometry()
	_layout_hero_sprites()

	var end_center := _hero_center
	var p0 := start_screen_pos
	var p2 := end_center
	# High graceful parabolic leap off the top of the 3D board toward screen center
	var p1 := Vector2(lerpf(p0.x, p2.x, 0.5), minf(p0.y, p2.y) - maxf(140.0, vp_w * 0.16))

	var s0 := clampf(start_scale, 0.18, 0.50)
	_koro_rect.position = p0 - koro_pivot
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
		_koro_rect.position = pt - koro_pivot,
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

		if not reward_items.is_empty():
			spawn_koro_reward_burst(reward_items, _hero_center, on_reward_arrived)

		var final_pos := _hero_center - koro_pivot
		var bob := create_tween().set_loops()
		bob.tween_property(_koro_rect, "position:y", final_pos.y - 16.0, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		bob.parallel().tween_property(_koro_rect, "rotation_degrees", 4.5, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		bob.tween_property(_koro_rect, "position:y", final_pos.y + 4.0, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		bob.parallel().tween_property(_koro_rect, "rotation_degrees", -4.5, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_hero_tweens.append(bob)
	)


func play_level_clear(card_node: Control, accent: Color) -> void:
	_ensure_common_textures()
	_prepare_common(card_node, accent, false, false)
	_ray_strength = 1.0

	_planet_rect.visible = false
	_key_rect.visible = false
	_koro_rect.visible = true
	_koro_rect.texture = _koro_tex
	var vp_w := maxf(get_viewport_rect().size.x, 720.0)
	var koro_sz := minf(432.0, vp_w * 0.44)
	_koro_rect.size = Vector2(koro_sz, koro_sz)
	_koro_rect.pivot_offset = _get_koro_visual_pivot()

	_update_anchor_geometry()
	_layout_hero_sprites()
	var final_pos := _koro_rect.position
	_koro_rect.position = final_pos + Vector2(0.0, 76.0)
	_koro_rect.scale = Vector2(0.25, 0.25)
	_koro_rect.modulate.a = 0.0

	var pop_tw := create_tween().set_parallel(true)
	pop_tw.tween_property(_koro_rect, "position", final_pos, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop_tw.tween_property(_koro_rect, "scale", Vector2.ONE, 0.44).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop_tw.tween_property(_koro_rect, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_hero_tweens.append(pop_tw)

	pop_tw.finished.connect(func():
		if not _active or _is_planet_mode:
			return
		var bob := create_tween().set_loops()
		bob.tween_property(_koro_rect, "position:y", final_pos.y - 14.0, 0.52).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		bob.parallel().tween_property(_koro_rect, "rotation_degrees", 4.5, 0.52).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		bob.tween_property(_koro_rect, "position:y", final_pos.y + 4.0, 0.52).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		bob.parallel().tween_property(_koro_rect, "rotation_degrees", -4.5, 0.52).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_hero_tweens.append(bob)
	)

	_spawn_ring(_hero_center, 36.0, 260.0, _accent_color, 0.65, 7.0)
	_spawn_ring(_hero_center, 24.0, 200.0, Color(0.85, 0.96, 1.0, 1.0), 0.50, 4.0)
	_spawn_confetti_burst(_hero_center, 38, 500.0, 1.05)
	_spawn_confetti_burst(_hero_center + Vector2(-190.0, -40.0), 14, 360.0, 0.88)
	_spawn_confetti_burst(_hero_center + Vector2(190.0, -40.0), 14, 360.0, 0.88)


func _ensure_koro_receive_key_tex() -> Texture2D:
	if _koro_receive_key_tex == null:
		_koro_receive_key_tex = load(KORO_RECEIVE_KEY_PATH) as Texture2D if ResourceLoader.exists(KORO_RECEIVE_KEY_PATH) else _koro_tex
	return _koro_receive_key_tex


func _ensure_koro_seed_of_life_tex() -> Texture2D:
	if _koro_seed_of_life_tex == null:
		_koro_seed_of_life_tex = load(KORO_SEED_OF_LIFE_PATH) as Texture2D if ResourceLoader.exists(KORO_SEED_OF_LIFE_PATH) else null
	return _koro_seed_of_life_tex


func _ensure_seed_tex() -> Texture2D:
	if _seed_tex == null:
		_seed_tex = load(SEED_ICON_PATH) as Texture2D if ResourceLoader.exists(SEED_ICON_PATH) else null
	return _seed_tex


func _ensure_five_planet_texs() -> void:
	if not _five_planet_texs.is_empty():
		return
	for p_path in FIVE_PLANET_PATHS:
		var p_tex := load(p_path) as Texture2D if ResourceLoader.exists(p_path) else null
		_five_planet_texs.append(p_tex)


func play_planet_clear(card_node: Control, planet_tex: Texture2D, accent: Color, is_ending: bool = false, reward_items: Array[Dictionary] = [], on_reward_arrived: Callable = Callable()) -> void:
	_ensure_common_textures()
	_prepare_common(card_node, accent, true, is_ending)
	_ray_strength = 1.0

	if is_ending:
		_ensure_koro_seed_of_life_tex()
		_ensure_seed_tex()
	else:
		_ensure_koro_receive_key_tex()
	var use_combined_hero := (_koro_seed_of_life_tex != null) if is_ending else (_koro_receive_key_tex != null)
	var vp_w := maxf(get_viewport_rect().size.x, 720.0)

	_planet_rect.visible = true
	_planet_rect.texture = planet_tex
	_planet_rect.size = Vector2(236.0, 236.0) if use_combined_hero else Vector2(228.0, 228.0)
	_planet_rect.pivot_offset = _planet_rect.size * 0.5

	_koro_rect.visible = true
	if use_combined_hero:
		_koro_rect.texture = _koro_seed_of_life_tex if is_ending else _koro_receive_key_tex
	else:
		_koro_rect.texture = _koro_tex
	var koro_sz := minf(552.0, vp_w * 0.54) if use_combined_hero else minf(376.0, vp_w * 0.38)
	_koro_rect.size = Vector2(koro_sz, koro_sz)
	_koro_rect.pivot_offset = _koro_rect.size * 0.5

	_key_rect.visible = not use_combined_hero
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
	_koro_rect.position = k_pos + (Vector2(24.0, 78.0) if use_combined_hero else Vector2(-46.0, 74.0))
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
		if not reward_items.is_empty():
			var koro_origin := _koro_rect.position + _koro_rect.size * 0.5
			spawn_koro_reward_burst(reward_items, koro_origin, on_reward_arrived)
		var p_idle := create_tween().set_loops()
		p_idle.tween_property(_planet_rect, "scale", Vector2(1.06, 1.06), 1.05).set_trans(Tween.TRANS_SINE)
		p_idle.tween_property(_planet_rect, "scale", Vector2(0.98, 0.98), 1.05).set_trans(Tween.TRANS_SINE)
		_hero_tweens.append(p_idle)

		var k_idle := create_tween().set_loops()
		var k_tilt_l := -3.5 if (is_ending and use_combined_hero) else (-4.5 if use_combined_hero else -6.0)
		var k_tilt_r := 3.5 if (is_ending and use_combined_hero) else (4.5 if use_combined_hero else 4.0)
		k_idle.tween_property(_koro_rect, "position:y", k_pos.y - 16.0, 0.50).set_trans(Tween.TRANS_SINE)
		k_idle.parallel().tween_property(_koro_rect, "rotation_degrees", k_tilt_l, 0.50).set_trans(Tween.TRANS_SINE)
		k_idle.tween_property(_koro_rect, "position:y", k_pos.y + 4.0, 0.50).set_trans(Tween.TRANS_SINE)
		k_idle.parallel().tween_property(_koro_rect, "rotation_degrees", k_tilt_r, 0.50).set_trans(Tween.TRANS_SINE)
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


func play_seed_of_life_climax(
	start_screen_pos: Vector2,
	_planet_tex: Texture2D,
	accent: Color,
	reward_items: Array[Dictionary] = [],
	on_reward_arrived: Callable = Callable()
) -> void:
	_ensure_common_textures()
	_prepare_common(null, accent, true, true)
	_is_seed_climax = true
	_ray_strength = 0.0
	_flash_alpha = 0.0
	_flash_color = Color(0.96, 1.0, 0.90, 1.0)
	_orb_phase = 1
	_orb_progress = 0.0
	_orb_radius_scale = 1.0
	_orb_angle_accum = 0.0
	_orb_orbit_alpha = 1.0

	var vp := get_viewport_rect().size
	var vp_w := maxf(vp.x, 720.0)
	var vp_h := maxf(vp.y, 1280.0)
	_hero_center = Vector2(vp_w * 0.5, vp_h * 0.48)
	_orb_orbit_rx = minf(405.0, vp_w * 0.385)
	_orb_orbit_ry = minf(485.0, vp_h * 0.275)

	# Hide single planet & heroes until choreographed entrances (5 real planets orbit around Koro instead)
	_planet_rect.visible = false
	_koro_rect.visible = false
	_key_rect.visible = false

	# Lazy-load ending climax textures only when needed
	_ensure_five_planet_texs()
	_ensure_seed_tex()
	_ensure_koro_seed_of_life_tex()

	# Prepare the 5 actual Wu Xing planet sprites for slow cosmic orbit
	var orbit_planet_sz := minf(164.0, vp_w * 0.155)
	for i in range(_orbit_planet_rects.size()):
		var op := _orbit_planet_rects[i]
		if i < _five_planet_texs.size():
			op.texture = _five_planet_texs[i]
		op.size = Vector2(orbit_planet_sz, orbit_planet_sz)
		op.pivot_offset = op.size * 0.5
		op.scale = Vector2(0.76, 0.76)
		op.modulate = Color(1.0, 1.0, 1.0, 0.0)
		op.visible = true
		var op_fade := create_tween().set_parallel(true)
		op_fade.tween_property(op, "modulate:a", 1.0, 0.35).set_trans(Tween.TRANS_SINE)
		op_fade.tween_property(op, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_hero_tweens.append(op_fade)
	_update_orbit_planet_positions()

	# Setup glowing Seed of Life centerpiece for Beat 2
	_key_rect.texture = _seed_tex if _seed_tex != null else _key_tex
	var seed_sz := minf(360.0, vp_w * 0.35)
	_key_rect.size = Vector2(seed_sz, seed_sz)
	_key_rect.pivot_offset = _key_rect.size * 0.5
	var seed_center_pos := _hero_center - _key_rect.size * 0.5

	# Setup LARGER heroic Koro cradling Seed of Life at dead center for Beat 4
	var hero_tex := _koro_seed_of_life_tex if _koro_seed_of_life_tex != null else _koro_tex
	var koro_sz := minf(800.0, vp_w * 0.76)
	_koro_rect.texture = hero_tex
	_koro_rect.size = Vector2(koro_sz, koro_sz)
	_koro_rect.pivot_offset = _koro_rect.size * 0.5
	var koro_center_pos := _hero_center - _koro_rect.size * 0.5

	# Beat 1: 5 real planets slowly spiral inward to forge the Seed of Life
	AudioManager.play_sfx("key", 0.92, -1.0)
	_spawn_ring(_hero_center, 22.0, 280.0, Color(0.56, 1.0, 0.76, 1.0), 0.78, 6.0)
	var seq := create_tween()
	seq.tween_method(func(t: float):
		_orb_progress = t
		if _rng.randf() < 0.35:
			var idx := _rng.randi_range(0, _orbit_planet_rects.size() - 1)
			if idx >= 0 and idx < _orbit_planet_rects.size():
				var p_center := _orbit_planet_rects[idx].position + _orbit_planet_rects[idx].size * 0.5
				_spawn_confetti_burst(p_center, 1, 140.0, 0.68),
		0.0, 1.0, SEED_CLIMAX_CONVERGE_S
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	seq.parallel().tween_method(func(v: float): _ray_strength = v, 0.0, 0.85, SEED_CLIMAX_CONVERGE_S).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	# Beat 2: Supernova convergence spawns the Seed of Life while the 5 planets glide smoothly outward into slow orbit
	seq.tween_callback(func():
		if not _active or not _is_seed_climax:
			return
		AudioManager.play_sfx("star", 1.18, -1.5)
		_orb_phase = 2
		_orb_radius_scale = 0.34
		var expand_tw := create_tween()
		expand_tw.tween_method(func(v: float): _orb_radius_scale = v, 0.34, 1.0, 0.85).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_hero_tweens.append(expand_tw)

		_flash_color = Color(0.92, 1.0, 0.88, 1.0)
		_flash_alpha = 0.72
		var fl := create_tween()
		fl.tween_method(func(v: float): _flash_alpha = v, 0.72, 0.0, 0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_hero_tweens.append(fl)

		_spawn_ring(_hero_center, 36.0, 480.0, Color(1.0, 0.96, 0.74, 1.0), 0.78, 12.0)
		_spawn_ring(_hero_center, 24.0, 390.0, Color(0.46, 1.0, 0.68, 1.0), 0.68, 9.0)
		_spawn_ring(_hero_center, 18.0, 310.0, Color(0.42, 0.92, 1.0, 1.0), 0.56, 6.5)
		_spawn_confetti_burst(_hero_center, 64, 680.0, 1.32)

		_key_rect.visible = true
		_key_rect.position = seed_center_pos
		_key_rect.scale = Vector2(0.12, 0.12)
		_key_rect.rotation_degrees = -16.0
		_key_rect.modulate.a = 1.0
		var seed_tw := create_tween().set_parallel(true)
		seed_tw.tween_property(_key_rect, "scale", Vector2(1.14, 1.14), 0.44).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		seed_tw.tween_property(_key_rect, "rotation_degrees", 0.0, 0.54).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		seed_tw.chain().tween_property(_key_rect, "scale", Vector2.ONE, 0.34).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_hero_tweens.append(seed_tw)
	)
	seq.tween_method(func(v: float): _ray_strength = v, 0.85, 1.25, SEED_CLIMAX_SEED_HOLD_S).set_trans(Tween.TRANS_SINE)

	# Beat 3: Koro leaps up to embrace the Seed of Life
	seq.tween_callback(func():
		if not _active or not _is_seed_climax:
			return
		_koro_rect.visible = true
		_koro_rect.texture = _koro_tex if _koro_tex != null else hero_tex
		var p0 := start_screen_pos if start_screen_pos.length() > 10.0 else Vector2(_hero_center.x, vp_h * 0.78)
		var p2 := _hero_center
		var p1 := Vector2(lerpf(p0.x, p2.x, 0.5), minf(p0.y, p2.y) - 120.0)
		_koro_rect.position = p0 - _koro_rect.size * 0.5
		_koro_rect.scale = Vector2(0.28, 0.28)
		_koro_rect.modulate.a = 1.0

		var leap_tw := create_tween().set_parallel(true)
		leap_tw.tween_method(func(t: float):
			var u := 1.0 - t
			var pt := (u * u) * p0 + (2.0 * u * t) * p1 + (t * t) * p2
			_koro_rect.position = pt - _koro_rect.size * 0.5,
			0.0, 1.0, SEED_CLIMAX_EMBRACE_S
		).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		leap_tw.tween_property(_koro_rect, "scale", Vector2(0.88, 0.88), SEED_CLIMAX_EMBRACE_S).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		leap_tw.tween_property(_key_rect, "scale", Vector2(0.32, 0.32), SEED_CLIMAX_EMBRACE_S).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		leap_tw.tween_property(_key_rect, "modulate:a", 0.0, SEED_CLIMAX_EMBRACE_S * 0.85).set_delay(SEED_CLIMAX_EMBRACE_S * 0.15)
		_hero_tweens.append(leap_tw)
	)
	seq.tween_interval(SEED_CLIMAX_EMBRACE_S)

	# Beat 4: Prism flash -> LARGER Koro cradling Seed of Life at center, 5 real planets slowly orbiting around Koro
	seq.tween_callback(func():
		if not _active or not _is_seed_climax:
			return
		AudioManager.play_sfx("win", 1.0, -1.0)
		_key_rect.visible = false
		_flash_color = Color(1.0, 0.99, 0.88, 1.0)
		_flash_alpha = 0.82
		var fl2 := create_tween()
		fl2.tween_method(func(v: float): _flash_alpha = v, 0.82, 0.0, 0.54).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_hero_tweens.append(fl2)

		_koro_rect.texture = hero_tex
		_koro_rect.position = koro_center_pos
		_koro_rect.scale = Vector2(0.82, 0.82)
		_koro_rect.rotation_degrees = 0.0
		var k_pop := create_tween()
		k_pop.tween_property(_koro_rect, "scale", Vector2(1.06, 1.06), 0.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		k_pop.tween_property(_koro_rect, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_hero_tweens.append(k_pop)

		var k_bob := create_tween().set_loops()
		k_bob.tween_property(_koro_rect, "position:y", koro_center_pos.y - 16.0, 0.58).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		k_bob.parallel().tween_property(_koro_rect, "rotation_degrees", -2.8, 0.58).set_trans(Tween.TRANS_SINE)
		k_bob.tween_property(_koro_rect, "position:y", koro_center_pos.y + 6.0, 0.58).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		k_bob.parallel().tween_property(_koro_rect, "rotation_degrees", 2.8, 0.58).set_trans(Tween.TRANS_SINE)
		_hero_tweens.append(k_bob)

		_spawn_ring(_hero_center, 48.0, 540.0, Color(1.0, 0.94, 0.54, 1.0), 0.92, 12.0)
		_spawn_ring(_hero_center, 32.0, 460.0, Color(0.46, 1.0, 0.68, 1.0), 0.80, 9.0)
		_spawn_ring(_hero_center, 22.0, 370.0, Color(0.54, 0.94, 1.0, 1.0), 0.66, 6.5)
		_spawn_confetti_burst(_hero_center, 74, 740.0, 1.40)
		_spawn_confetti_burst(_hero_center + Vector2(-vp_w * 0.28, -90.0), 26, 500.0, 1.12)
		_spawn_confetti_burst(_hero_center + Vector2(vp_w * 0.28, -90.0), 26, 500.0, 1.12)

		if not reward_items.is_empty():
			spawn_koro_reward_burst(reward_items, _hero_center + Vector2(0.0, koro_sz * 0.14), on_reward_arrived, true)
	)
	seq.tween_interval(SEED_CLIMAX_SHOWCASE_S)

	# Beat 5: Radiant light bloom swells cleanly into the Ice Planet revival scene
	seq.tween_callback(func():
		if not _active or not _is_seed_climax:
			return
		AudioManager.play_sfx("revive", 1.0, -2.0)
		_spawn_ring(_hero_center, 40.0, 620.0, Color(1.0, 0.98, 0.84, 1.0), 0.78, 14.0)
		_flash_color = Color(0.96, 1.0, 0.92, 1.0)
		var ascend := create_tween().set_parallel(true)
		ascend.tween_method(func(v: float): _ray_strength = v, 1.25, 2.05, SEED_CLIMAX_ASCEND_S).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		ascend.tween_method(func(v: float): _flash_alpha = v, 0.0, 0.95, SEED_CLIMAX_ASCEND_S).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		ascend.tween_property(_koro_rect, "scale", Vector2(1.12, 1.12), SEED_CLIMAX_ASCEND_S).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_hero_tweens.append(ascend)
	)
	_hero_tweens.append(seq)


func _update_orbit_planet_positions() -> void:
	if not _is_seed_climax or _orb_phase <= 0:
		return
	var count := _orbit_planet_rects.size()
	for i in range(count):
		var op := _orbit_planet_rects[i]
		var base_ang := float(i) * (TAU / float(count)) - PI * 0.5
		var pos: Vector2
		if _orb_phase == 1:
			var ang := base_ang + _orb_angle_accum
			var r_scale := lerpf(1.12, 0.34, _orb_progress)
			pos = _hero_center + Vector2(cos(ang) * _orb_orbit_rx * r_scale, sin(ang) * _orb_orbit_ry * r_scale)
		else:
			var ang := base_ang + _orb_angle_accum
			var pulse := 1.0 + 0.03 * sin(_elapsed * 1.6 + float(i))
			pos = _hero_center + Vector2(
				cos(ang) * _orb_orbit_rx * _orb_radius_scale * pulse,
				sin(ang) * _orb_orbit_ry * _orb_radius_scale * pulse
			)
		op.position = pos - op.size * 0.5


func spawn_koro_reward_burst(reward_items: Array[Dictionary], origin_pos: Vector2, on_reward_arrived: Callable = Callable(), fan_below: bool = false) -> void:
	if not _active or _reward_fx_layer == null or reward_items.is_empty():
		return
	_ensure_common_textures()
	var vp := get_viewport_rect().size
	var item_count := reward_items.size()
	var spread_x := minf(240.0, vp.x * 0.24) if fan_below else minf(185.0, vp.x * 0.19)
	var lift_y := minf(310.0, vp.y * 0.185) if fan_below else minf(250.0, vp.y * 0.15)

	_spawn_ring(origin_pos, 26.0, 210.0, Color(1.0, 0.88, 0.36, 1.0), 0.48, 6.0)
	_spawn_confetti_burst(origin_pos, 18, 380.0, 0.95)

	for i in range(item_count):
		var item: Dictionary = reward_items[i]
		var kind := str(item.get("kind", "hint"))
		var amount := int(item.get("amount", 0))
		if amount <= 0:
			continue
		var target_pos: Vector2 = item.get("target_pos", origin_pos + Vector2(0.0, -lift_y - 120.0))
		var accent_col := Color(0.36, 0.88, 1.0, 1.0) if kind == "surge" else (Color(0.44, 0.96, 0.68, 1.0) if kind == "auto_solve" else Color(1.0, 0.86, 0.30, 1.0))

		var badge := _build_flying_reward_badge(kind, "+%d" % amount)
		_reward_fx_layer.add_child(badge)
		var badge_sz := badge.get_combined_minimum_size()
		badge.size = badge_sz
		badge.pivot_offset = badge_sz * 0.5

		var fan_t := 0.0 if item_count == 1 else (float(i) / float(item_count - 1) * 2.0 - 1.0)
		var raw_apex_y := (origin_pos.y + lift_y - absf(fan_t) * 18.0) if fan_below else (origin_pos.y - lift_y + absf(fan_t) * 22.0)
		var apex_pos := Vector2(
			clampf(origin_pos.x + fan_t * spread_x, badge_sz.x * 0.5 + 24.0, vp.x - badge_sz.x * 0.5 - 24.0),
			clampf(raw_apex_y, badge_sz.y * 0.5 + 90.0, vp.y - badge_sz.y * 0.5 - 240.0)
		)
		var pop_ctrl := Vector2(
			lerpf(origin_pos.x, apex_pos.x, 0.55),
			(lerpf(origin_pos.y, apex_pos.y, 0.35) + 34.0) if fan_below else (minf(origin_pos.y, apex_pos.y) - 96.0)
		)

		badge.position = origin_pos - badge_sz * 0.5
		badge.scale = Vector2(0.18, 0.18)
		badge.modulate.a = 0.0

		var delay := float(i) * REWARD_BURST_STAGGER_S
		var tw := create_tween()
		if delay > 0.0:
			tw.tween_interval(delay)

		# Phase 1: Explosive pop-out arc from Koro
		tw.tween_callback(func():
			if not _active or not is_instance_valid(badge):
				return
			_spawn_ring(origin_pos, 18.0, 120.0, accent_col, 0.34, 4.5)
		)
		tw.tween_method(func(t: float):
			if not is_instance_valid(badge):
				return
			var u := 1.0 - t
			var pt := (u * u) * origin_pos + (2.0 * u * t) * pop_ctrl + (t * t) * apex_pos
			badge.position = pt - badge_sz * 0.5,
			0.0, 1.0, REWARD_BURST_POP_DUR_S
		).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(badge, "scale", Vector2(1.16, 1.16), REWARD_BURST_POP_DUR_S * 0.70).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(badge, "modulate:a", 1.0, REWARD_BURST_POP_DUR_S * 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

		# Settle bounce & hold so player clearly sees "+N"
		tw.tween_property(badge, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(badge, "position:y", apex_pos.y - badge_sz.y * 0.5 - 10.0, REWARD_BURST_HOLD_DUR_S).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

		# Phase 2: Curved flight into target (Hint button / Key bar / Reward plaque)
		var fly_start := apex_pos + Vector2(0.0, -10.0)
		var fly_ctrl := Vector2(
			lerpf(fly_start.x, target_pos.x, 0.5) + (fan_t * 110.0 if absf(fan_t) > 0.1 else 95.0),
			lerpf(fly_start.y, target_pos.y, 0.35) - 65.0
		)
		tw.tween_method(func(t: float):
			if not is_instance_valid(badge):
				return
			var u := 1.0 - t
			var pt := (u * u) * fly_start + (2.0 * u * t) * fly_ctrl + (t * t) * target_pos
			badge.position = pt - badge_sz * 0.5,
			0.0, 1.0, REWARD_BURST_FLY_DUR_S
		).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(badge, "scale", Vector2(0.56, 0.56), REWARD_BURST_FLY_DUR_S).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(badge, "modulate:a", 0.15, REWARD_BURST_FLY_DUR_S * 0.35).set_delay(REWARD_BURST_FLY_DUR_S * 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

		tw.tween_callback(func():
			if is_instance_valid(badge):
				badge.queue_free()
			if not _active:
				return
			_spawn_ring(target_pos, 18.0, 128.0, accent_col, 0.38, 5.0)
			_spawn_confetti_burst(target_pos, 12, 240.0, 0.78)
			if on_reward_arrived.is_valid():
				on_reward_arrived.call(kind, amount)
		)
		_hero_tweens.append(tw)


func _build_flying_reward_badge(kind: String, amount_text: String) -> PanelContainer:
	var pill := PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var sb := StyleBoxFlat.new()
	if kind == "surge":
		sb.bg_color = Color(0.14, 0.32, 0.56, 0.95)
		sb.border_color = Color(0.52, 0.92, 1.0, 1.0)
		sb.shadow_color = Color(0.24, 0.78, 1.0, 0.42)
	elif kind == "auto_solve":
		sb.bg_color = Color(0.14, 0.44, 0.34, 0.95)
		sb.border_color = Color(0.56, 0.98, 0.72, 1.0)
		sb.shadow_color = Color(0.24, 0.88, 0.56, 0.42)
	else:
		sb.bg_color = Color(0.54, 0.38, 0.14, 0.95)
		sb.border_color = Color(1.0, 0.86, 0.40, 1.0)
		sb.shadow_color = Color(0.95, 0.72, 0.20, 0.42)
	sb.border_width_left = 4
	sb.border_width_top = 4
	sb.border_width_right = 4
	sb.border_width_bottom = 5
	sb.corner_radius_top_left = 40
	sb.corner_radius_top_right = 40
	sb.corner_radius_bottom_right = 40
	sb.corner_radius_bottom_left = 40
	sb.content_margin_left = 18.0
	sb.content_margin_top = 10.0
	sb.content_margin_right = 24.0
	sb.content_margin_bottom = 10.0
	sb.shadow_size = 12
	pill.add_theme_stylebox_override("panel", sb)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 10)
	pill.add_child(hbox)

	var icon_ctrl: Control
	if kind == "surge" and _energy_tex == null:
		var e_icon := RewardEnergyIcon.new()
		e_icon.custom_minimum_size = Vector2(REWARD_BURST_ICON_PX, REWARD_BURST_ICON_PX)
		e_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon_ctrl = e_icon
	else:
		var t_icon := TextureRect.new()
		t_icon.custom_minimum_size = Vector2(REWARD_BURST_ICON_PX, REWARD_BURST_ICON_PX)
		t_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		t_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if kind == "surge":
			t_icon.texture = _energy_tex
		elif kind == "auto_solve":
			t_icon.texture = _auto_solve_tex
		elif kind == "hint":
			t_icon.texture = _hint_tex
		else:
			t_icon.texture = _key_tex
		t_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_ctrl = t_icon
	hbox.add_child(icon_ctrl)

	var lbl := Label.new()
	lbl.text = amount_text
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", REWARD_BURST_FONT_PX)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.98, 0.90, 1.0))
	lbl.add_theme_color_override("font_outline_color", Color(0.20, 0.10, 0.02, 1.0))
	lbl.add_theme_constant_override("outline_size", 7)
	lbl.add_theme_color_override("font_shadow_color", Color(0.08, 0.04, 0.0, 0.72))
	lbl.add_theme_constant_override("shadow_offset_x", 0)
	lbl.add_theme_constant_override("shadow_offset_y", 3)
	hbox.add_child(lbl)

	return pill


func _clear_reward_fx() -> void:
	if _reward_fx_layer == null:
		return
	for child in _reward_fx_layer.get_children():
		_reward_fx_layer.remove_child(child)
		child.queue_free()


func stop_and_hide() -> void:
	_active = false
	_is_seed_climax = false
	_flash_alpha = 0.0
	_orb_phase = 0
	visible = false
	_clear_tweens()
	_clear_reward_fx()
	_clear_particles()
	_rings.clear()
	if _flash_rect != null:
		_flash_rect.visible = false
		_flash_rect.color.a = 0.0
	_planet_rect.visible = false
	_planet_rect.texture = null
	_key_rect.visible = false
	_key_rect.texture = _key_tex
	_koro_rect.visible = false
	_koro_rect.texture = _koro_tex
	for op in _orbit_planet_rects:
		op.visible = false
		op.texture = null
	_five_planet_texs.clear()
	_koro_seed_of_life_tex = null
	_koro_receive_key_tex = null
	_seed_tex = null
	set_process(false)
	queue_redraw()


func sync_to_card(card_node: Control) -> void:
	_target_card = card_node
	if not _active or _is_seed_climax:
		return
	_update_anchor_geometry()
	_layout_hero_sprites()
	queue_redraw()


func _prepare_common(card_node: Control, accent: Color, planet_mode: bool, ending_mode: bool) -> void:
	_clear_tweens()
	_clear_reward_fx()
	_clear_particles()
	_rings.clear()

	_target_card = card_node
	_accent_color = accent
	_is_planet_mode = planet_mode
	_is_ending_mode = ending_mode
	_is_seed_climax = false
	_flash_alpha = 0.0
	if _flash_rect != null:
		_flash_rect.visible = false
		_flash_rect.color.a = 0.0
	_orb_phase = 0
	for op in _orbit_planet_rects:
		op.visible = false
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
		# Standalone Koro celebration (no popup card): center Koro hero right over screen center
		var cw := minf(840.0, vp.x * 0.84)
		var ch := minf(840.0, vp.y * 0.50)
		_card_rect_cached = Rect2((vp.x - cw) * 0.5, (vp.y - ch) * 0.5, cw, ch)
		_hero_center = Vector2(vp.x * 0.5, vp.y * 0.5)


func _get_koro_visual_pivot() -> Vector2:
	if _koro_rect != null and _koro_rect.texture == _koro_tex:
		return Vector2(_koro_rect.size.x * KORO_CHEER_VISUAL_CENTER.x, _koro_rect.size.y * KORO_CHEER_VISUAL_CENTER.y)
	return (_koro_rect.size * 0.5) if _koro_rect != null else Vector2.ZERO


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
		var pivot := _get_koro_visual_pivot()
		_koro_rect.pivot_offset = pivot
		_koro_rect.position = _hero_center - pivot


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


func _clear_particles() -> void:
	_p_count = 0
	_p_pos.resize(0)
	_p_vel.resize(0)
	_p_gravity.resize(0)
	_p_drag.resize(0)
	_p_size.resize(0)
	_p_rot.resize(0)
	_p_vrot.resize(0)
	_p_t.resize(0)
	_p_life.resize(0)
	_p_color.resize(0)
	_p_kind.resize(0)


func _resize_particle_arrays(n: int) -> void:
	_p_pos.resize(n)
	_p_vel.resize(n)
	_p_gravity.resize(n)
	_p_drag.resize(n)
	_p_size.resize(n)
	_p_rot.resize(n)
	_p_vrot.resize(n)
	_p_t.resize(n)
	_p_life.resize(n)
	_p_color.resize(n)
	_p_kind.resize(n)


func _swap_remove_particle(i: int) -> void:
	var last := _p_count - 1
	if i != last:
		_p_pos[i] = _p_pos[last]
		_p_vel[i] = _p_vel[last]
		_p_gravity[i] = _p_gravity[last]
		_p_drag[i] = _p_drag[last]
		_p_size[i] = _p_size[last]
		_p_rot[i] = _p_rot[last]
		_p_vrot[i] = _p_vrot[last]
		_p_t[i] = _p_t[last]
		_p_life[i] = _p_life[last]
		_p_color[i] = _p_color[last]
		_p_kind[i] = _p_kind[last]
	_p_count = last


func _spawn_confetti_burst(origin: Vector2, count: int, speed_max: float, scale_mult: float) -> void:
	var to_add := mini(count, MAX_PARTICLES - _p_count)
	if to_add <= 0:
		return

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
	var pal_size := palette.size()

	var start_idx := _p_count
	_p_count += to_add
	_resize_particle_arrays(_p_count)

	for k in range(to_add):
		var idx := start_idx + k
		var angle := _rng.randf_range(-PI * 0.95, -PI * 0.05) if _rng.randf() < 0.72 else _rng.randf_range(0.0, TAU)
		var spd := _rng.randf_range(speed_max * 0.30, speed_max)
		_p_pos[idx] = origin + Vector2(_rng.randf_range(-24.0, 24.0), _rng.randf_range(-16.0, 16.0))
		_p_vel[idx] = Vector2(cos(angle) * spd, sin(angle) * spd - _rng.randf_range(40.0, 140.0))
		_p_gravity[idx] = _rng.randf_range(340.0, 560.0)
		_p_drag[idx] = _rng.randf_range(0.965, 0.985)
		_p_size[idx] = _rng.randf_range(9.0, 20.0) * scale_mult
		_p_rot[idx] = _rng.randf_range(0.0, TAU)
		_p_vrot[idx] = _rng.randf_range(-7.5, 7.5)
		_p_t[idx] = 0.0
		_p_life[idx] = _rng.randf_range(1.15, 2.35)
		_p_color[idx] = palette[_rng.randi() % pal_size]
		_p_kind[idx] = _rng.randi_range(0, 2) # 0 = 4-point star, 1 = crystal diamond, 2 = confetti ribbon


func _process(delta: float) -> void:
	if not _active:
		return
	_elapsed += delta
	_wave_timer += delta
	if _is_seed_climax and _orb_phase > 0:
		var ang_speed := (SEED_CLIMAX_ORBIT_SPEED * 1.45) if _orb_phase == 1 else SEED_CLIMAX_ORBIT_SPEED
		_orb_angle_accum += delta * ang_speed
		_update_orbit_planet_positions()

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

	# Update particles (SoA + swap-remove, zero per-frame allocations)
	var dt60 := delta * 60.0
	var i := _p_count - 1
	while i >= 0:
		var nt := _p_t[i] + delta
		if nt >= _p_life[i]:
			_swap_remove_particle(i)
			i -= 1
			continue
		_p_t[i] = nt
		var vel := _p_vel[i] * pow(_p_drag[i], dt60)
		vel.y += _p_gravity[i] * delta
		_p_vel[i] = vel
		_p_pos[i] += vel * delta
		_p_rot[i] += _p_vrot[i] * delta
		i -= 1
	if _p_count != _p_pos.size():
		_resize_particle_arrays(_p_count)

	# Update overlay flash bloom above hero sprites
	if _flash_rect != null:
		if _flash_alpha > 0.005:
			_flash_rect.visible = true
			_flash_rect.color = Color(_flash_color.r, _flash_color.g, _flash_color.b, clampf(_flash_alpha, 0.0, 1.0))
		elif _flash_rect.visible:
			_flash_rect.visible = false
			_flash_rect.color.a = 0.0

	queue_redraw()


func _draw() -> void:
	if not _active:
		return

	# 1. Rotating cosmic sunburst glow behind the hero showcase (drawn above the popup card)
	var ray_count := 20 if _is_seed_climax else (18 if _is_ending_mode else (14 if _is_planet_mode else 10))
	var ray_outer := (360.0 + _ray_strength * 110.0) if _is_seed_climax else (300.0 if _is_ending_mode else (260.0 if _is_planet_mode else 175.0))
	var ray_inner := 28.0
	var ray_alpha := clampf((0.36 if _is_ending_mode else (0.28 if _is_planet_mode else 0.20)) * (0.85 + 0.15 * sin(_elapsed * 3.2)) * _ray_strength, 0.0, 0.72)
	var base_rot := _elapsed * (0.56 if _is_seed_climax else (0.48 if _is_ending_mode else (0.42 if _is_planet_mode else 0.28)))
	var ray_base := Color(0.56, 1.0, 0.72, 1.0).lerp(_accent_color, 0.45) if _is_ending_mode else _accent_color
	var ray_col := Color(ray_base.r, ray_base.g, ray_base.b, ray_alpha)
	var ray_tip := Color(ray_base.r, ray_base.g, ray_base.b, 0.0)
	var half_wedge := (TAU / float(ray_count)) * 0.24

	if _ray_strength > 0.01:
		var v_need := ray_count * 4
		var i_need := ray_count * 6
		_tri_pts.resize(v_need)
		_tri_cols.resize(v_need)
		_tri_indices.resize(i_need)
		var step_a := TAU / float(ray_count)
		for i in range(ray_count):
			var a := base_rot + float(i) * step_a
			var v0 := i * 4
			var idx0 := i * 6
			_tri_pts[v0] = _hero_center + Vector2(cos(a - half_wedge), sin(a - half_wedge)) * ray_inner
			_tri_pts[v0 + 1] = _hero_center + Vector2(cos(a + half_wedge), sin(a + half_wedge)) * ray_inner
			_tri_pts[v0 + 2] = _hero_center + Vector2(cos(a + half_wedge * 1.45), sin(a + half_wedge * 1.45)) * ray_outer
			_tri_pts[v0 + 3] = _hero_center + Vector2(cos(a - half_wedge * 1.45), sin(a - half_wedge * 1.45)) * ray_outer
			_tri_cols[v0] = ray_col
			_tri_cols[v0 + 1] = ray_col
			_tri_cols[v0 + 2] = ray_tip
			_tri_cols[v0 + 3] = ray_tip
			_tri_indices[idx0] = v0
			_tri_indices[idx0 + 1] = v0 + 1
			_tri_indices[idx0 + 2] = v0 + 2
			_tri_indices[idx0 + 3] = v0
			_tri_indices[idx0 + 4] = v0 + 2
			_tri_indices[idx0 + 5] = v0 + 3
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), _tri_indices, _tri_pts, _tri_cols)

		# Soft radiant halo disk
		var halo_r := (190.0 + _ray_strength * 44.0) if _is_seed_climax else (142.0 if _is_ending_mode else (124.0 if _is_planet_mode else 96.0))
		draw_circle(_hero_center, halo_r, Color(ray_base.r, ray_base.g, ray_base.b, clampf((0.24 if _is_ending_mode else 0.18) * _ray_strength, 0.0, 0.52)))
		draw_circle(_hero_center, halo_r * 0.56, Color(1.0, 0.99, 0.90, clampf((0.26 if _is_ending_mode else 0.20) * _ray_strength, 0.0, 0.58)))

	# 1b. Soft elemental aura halos behind each of the 5 slowly orbiting real planet sprites
	if _is_seed_climax and _orb_phase > 0:
		for i in range(mini(_orbit_planet_rects.size(), ELEMENTAL_ORB_COLORS.size())):
			var op := _orbit_planet_rects[i]
			if not op.visible:
				continue
			var col: Color = ELEMENTAL_ORB_COLORS[i]
			var p_center := op.position + op.size * 0.5
			var halo_rad := op.size.x * 0.66 * (0.95 + 0.08 * sin(_elapsed * 2.4 + float(i)))
			draw_circle(p_center, halo_rad, Color(col.r, col.g, col.b, 0.13 * _orb_orbit_alpha * op.modulate.a))
			draw_circle(p_center, halo_rad * 0.65, Color(col.r, col.g, col.b, 0.11 * _orb_orbit_alpha * op.modulate.a))

	# 2. Expanding shockwave rings
	for r in _rings:
		var k := clampf(float(r["t"]) / maxf(0.001, float(r["dur"])), 0.0, 1.0)
		var eased := 1.0 - pow(1.0 - k, 3.0)
		var rad := lerpf(float(r["r_start"]), float(r["r_end"]), eased)
		var col: Color = r["color"]
		col.a = (1.0 - k) * 0.85
		draw_arc(Vector2(r["pos"]), rad, 0.0, TAU, 48, col, maxf(1.5, float(r["width"]) * (1.0 - k * 0.6)), true)

	# 3. Confetti, crystal shards, and 4-point stars (batched into 1 triangle array)
	if _p_count > 0:
		var total_v := 0
		var total_idx := 0
		for i in range(_p_count):
			if _p_kind[i] == 0:
				total_v += 9
				total_idx += 24
			else:
				total_v += 4
				total_idx += 6
		_tri_pts.resize(total_v)
		_tri_cols.resize(total_v)
		_tri_indices.resize(total_idx)

		var vc := 0
		var ic := 0
		for i in range(_p_count):
			var pt := _p_t[i]
			var k := clampf(pt / maxf(0.001, _p_life[i]), 0.0, 1.0)
			var col := _p_color[i]
			col.a = 1.0 - smoothstep(0.65, 1.0, k)
			var pos := _p_pos[i]
			var sz := _p_size[i] * (1.0 - k * 0.25)
			var rot := _p_rot[i]
			var kind := _p_kind[i]

			if kind == 0:
				var inner := sz * 0.30
				_tri_pts[vc] = pos
				_tri_cols[vc] = col
				var ring_v := vc + 1
				for j in range(8):
					var a := rot + float(j) * (PI * 0.25)
					var rad := sz if (j % 2 == 0) else inner
					_tri_pts[ring_v + j] = pos + Vector2(cos(a) * rad, sin(a) * rad)
					_tri_cols[ring_v + j] = col
					_tri_indices[ic] = vc
					_tri_indices[ic + 1] = ring_v + j
					_tri_indices[ic + 2] = ring_v + ((j + 1) & 7)
					ic += 3
				vc += 9
			elif kind == 1:
				var radius := sz * 0.85
				var c := cos(rot)
				var s := sin(rot)
				var rx := radius * 0.55
				var ry := radius
				_tri_pts[vc] = pos + Vector2(-s * ry, c * ry)
				_tri_pts[vc + 1] = pos + Vector2(c * rx, s * rx)
				_tri_pts[vc + 2] = pos + Vector2(s * ry, -c * ry)
				_tri_pts[vc + 3] = pos + Vector2(-c * rx, -s * rx)
				_tri_cols[vc] = col
				_tri_cols[vc + 1] = col
				_tri_cols[vc + 2] = col
				_tri_cols[vc + 3] = col
				_tri_indices[ic] = vc
				_tri_indices[ic + 1] = vc + 1
				_tri_indices[ic + 2] = vc + 2
				_tri_indices[ic + 3] = vc
				_tri_indices[ic + 4] = vc + 2
				_tri_indices[ic + 5] = vc + 3
				vc += 4
				ic += 6
			else:
				var flutter := 0.35 + 0.65 * absf(cos(pt * 9.0 + rot))
				var w := sz * 0.95
				var h := sz * 0.42 * flutter
				var c := cos(rot)
				var s := sin(rot)
				var hw := Vector2(c, s) * (w * 0.5)
				var hh := Vector2(-s, c) * (h * 0.5)
				_tri_pts[vc] = pos - hw - hh
				_tri_pts[vc + 1] = pos + hw - hh
				_tri_pts[vc + 2] = pos + hw + hh
				_tri_pts[vc + 3] = pos - hw + hh
				_tri_cols[vc] = col
				_tri_cols[vc + 1] = col
				_tri_cols[vc + 2] = col
				_tri_cols[vc + 3] = col
				_tri_indices[ic] = vc
				_tri_indices[ic + 1] = vc + 1
				_tri_indices[ic + 2] = vc + 2
				_tri_indices[ic + 3] = vc
				_tri_indices[ic + 4] = vc + 2
				_tri_indices[ic + 5] = vc + 3
				vc += 4
				ic += 6
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), _tri_indices, _tri_pts, _tri_cols)
