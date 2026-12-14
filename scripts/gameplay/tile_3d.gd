class_name Tile3D
extends Node3D

var tile_value: int = 1
var grid_pos: Vector2i = Vector2i.ZERO
var target_grid_pos: Vector2i = Vector2i.ZERO
var is_obstacle: bool = false
var is_locked: bool = false
var heavy_axis: String = ""  # "", "H", or "V"

var _mesh_instance: MeshInstance3D
var _label: Label3D
var _overlay_sprite: Sprite3D
var _badge_sprite: Sprite3D
var _move_tween: Tween
var _hop_tween: Tween
var _rot_tween: Tween
var _shake_tween: Tween
var _flash_tween: Tween
var _shake_origin_x: float = 0.0
var _is_shaking: bool = false
var _accent_color: Color = Color(1.0, 0.86, 0.38)
var _tile_size: float = 1.0
var _metallic: float = 0.2
var _roughness: float = 0.35

const TEX_WOOD_OBSTACLE := "res://assets/textures/tile_modifiers/tile_wood_obstacle.webp"
const PLANET_OBSTACLE_TEXTURES: Dictionary = {
	"hoa": "res://assets/textures/tile_modifiers/tile_obstacle_hoa.webp",
	"trai_dat": "res://assets/textures/tile_modifiers/tile_obstacle_trai_dat.webp",
}
const PLANET_OBSTACLE_BASE_TINTS: Dictionary = {
	"hoa": Color(0.24, 0.14, 0.12, 1.0),
	"trai_dat": Color(0.16, 0.24, 0.20, 1.0),
}
const TEX_LOCK_FRAME := "res://assets/textures/tile_modifiers/tile_lock_frame.webp"
const TEX_BADGE_LOCK_CLOSED := "res://assets/textures/tile_modifiers/badge_lock_closed.webp"
const TEX_BADGE_LOCK_OPEN := "res://assets/textures/tile_modifiers/badge_lock_open.webp"
const TEX_BADGE_HEAVY_H := "res://assets/textures/tile_modifiers/badge_heavy_h.webp"
const TEX_BADGE_HEAVY_V := "res://assets/textures/tile_modifiers/badge_heavy_v.webp"

const CENTER_LOCK_BADGE_RATIO: float = 0.68   # Centered padlock sized to match tile number height
const CENTER_HEAVY_BADGE_RATIO: float = 0.74  # Centered axis arrow sized to match text with visible tips

static var _shared_tile_mesh: ArrayMesh = null
static var _shared_tile_shader: Shader = null
static var _shared_tile_font: Font = null
static var _mod_tex_cache: Dictionary = {}
static var _shared_mat_cache: Dictionary = {}


static func clear_material_cache() -> void:
	_shared_mat_cache.clear()


static func clear_shared_caches() -> void:
	_shared_mat_cache.clear()
	_mod_tex_cache.clear()
	_shared_tile_mesh = null
	_shared_tile_shader = null
	_shared_tile_font = null


static func _get_shared_material(tile_tex: Texture2D, metallic: float, roughness: float) -> ShaderMaterial:
	if _shared_tile_shader == null:
		_shared_tile_shader = load("res://shaders/tile_highlight.gdshader")
	var tex_id: int = tile_tex.get_instance_id() if tile_tex != null else 0
	var met := metallic * 0.65 if tile_tex != null else metallic
	var key := "%d_%d_%d" % [tex_id, int(round(met * 100.0)), int(round(roughness * 100.0))]
	if _shared_mat_cache.has(key):
		return _shared_mat_cache[key] as ShaderMaterial
	var mat := ShaderMaterial.new()
	mat.shader = _shared_tile_shader
	if tile_tex != null:
		mat.set_shader_parameter("albedo_tex", tile_tex)
		mat.set_shader_parameter("use_texture", 1.0)
	else:
		mat.set_shader_parameter("use_texture", 0.0)
	mat.set_shader_parameter("metallic_val", met)
	mat.set_shader_parameter("roughness_val", roughness)
	_shared_mat_cache[key] = mat
	return mat


static func get_obstacle_texture_path(planet_id: String) -> String:
	var candidate := str(PLANET_OBSTACLE_TEXTURES.get(planet_id, TEX_WOOD_OBSTACLE))
	if not candidate.is_empty() and ResourceLoader.exists(candidate):
		return candidate
	return TEX_WOOD_OBSTACLE


static func _get_mod_tex(path: String) -> Texture2D:
	if _mod_tex_cache.has(path):
		return _mod_tex_cache[path]
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_mod_tex_cache[path] = tex
	return tex


func _make_tile_sprite(tex: Texture2D, world_span: float, local_pos: Vector3, priority: int) -> Sprite3D:
	var sp := Sprite3D.new()
	if tex != null:
		sp.texture = tex
		var tex_w := maxf(float(tex.get_width()), 1.0)
		sp.pixel_size = world_span / tex_w
	sp.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	sp.position = local_pos
	sp.no_depth_test = false
	sp.shaded = false
	sp.transparent = true
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sp.render_priority = priority
	return sp


func setup(
	value: int,
	start_pos: Vector2i,
	board_size: int,
	tile_size: float,
	base_col: Color,
	accent_col: Color,
	metallic: float,
	roughness: float,
	obstacle: bool = false,
	locked: bool = false,
	axis_lock: String = "",
	tile_tex: Texture2D = null,
	num_col: Color = Color(1.0, 0.98, 0.90),
	num_outline: Color = Color(0.14, 0.08, 0.03, 0.98),
	planet_id: String = ""
) -> void:
	tile_value = value
	grid_pos = start_pos
	is_obstacle = obstacle
	is_locked = locked
	heavy_axis = axis_lock
	_tile_size = tile_size
	_accent_color = accent_col
	_metallic = metallic
	_roughness = roughness

	if value > 0:
		target_grid_pos = Vector2i((value - 1) % board_size, (value - 1) / board_size)
	else:
		target_grid_pos = start_pos

	if _shared_tile_mesh == null:
		_shared_tile_mesh = _build_beveled_tile_mesh()

	_mesh_instance = MeshInstance3D.new()
	_mesh_instance.mesh = _shared_tile_mesh
	_mesh_instance.scale = Vector3(tile_size * 0.95, tile_size * 0.30, tile_size * 0.95)
	_mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh_instance.material_override = _get_shared_material(tile_tex, metallic, roughness)
	if tile_tex != null:
		if obstacle:
			var obs_tint: Color = PLANET_OBSTACLE_BASE_TINTS.get(planet_id, Color(0.28, 0.22, 0.16, 1.0))
			_mesh_instance.set_instance_shader_parameter("base_color", obs_tint)
		elif locked:
			_mesh_instance.set_instance_shader_parameter("base_color", Color(0.76, 0.78, 0.82, 1.0))
		else:
			_mesh_instance.set_instance_shader_parameter("base_color", Color(1.0, 1.0, 1.0, 1.0))
	else:
		var col := Color(0.24, 0.17, 0.11) if obstacle else (base_col.darkened(0.28) if locked else base_col)
		_mesh_instance.set_instance_shader_parameter("base_color", col)
	_mesh_instance.set_instance_shader_parameter("accent_color", accent_col)
	_mesh_instance.set_instance_shader_parameter("glow_strength", 0.0)
	_mesh_instance.set_instance_shader_parameter("pulse_speed", 0.0)
	add_child(_mesh_instance)

	var obstacle_sprite_tex := _get_mod_tex(get_obstacle_texture_path(planet_id)) if obstacle else null
	var lock_frame_tex := _get_mod_tex(TEX_LOCK_FRAME) if locked else null
	var lock_closed_tex := _get_mod_tex(TEX_BADGE_LOCK_CLOSED) if locked else null
	var heavy_badge_tex: Texture2D = null
	if heavy_axis == "H":
		heavy_badge_tex = _get_mod_tex(TEX_BADGE_HEAVY_H)
	elif heavy_axis == "V":
		heavy_badge_tex = _get_mod_tex(TEX_BADGE_HEAVY_V)

	if not obstacle:
		if _shared_tile_font == null and ResourceLoader.exists("res://assets/fonts/Tektur-ExtraBold.ttf"):
			_shared_tile_font = load("res://assets/fonts/Tektur-ExtraBold.ttf")
		_label = Label3D.new()
		_label.text = str(value)
		if _shared_tile_font != null:
			_label.font = _shared_tile_font
		_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_label.font_size = 148 if value >= 10 else 168
		_label.outline_size = 32
		_label.modulate = num_col
		_label.outline_modulate = Color(0.149, 0.094, 0.039, 0.98)
		_label.pixel_size = tile_size * (0.0038 if locked else 0.0040)
		_label.rotation_degrees = Vector3(-90, 0, 0)
		_label.position = Vector3(0, tile_size * 0.165, 0)
		_label.render_priority = 2
		add_child(_label)
	elif obstacle_sprite_tex != null:
		_overlay_sprite = _make_tile_sprite(obstacle_sprite_tex, tile_size * 0.95, Vector3(0, tile_size * 0.168, 0), 2)
		add_child(_overlay_sprite)

	if locked:
		if lock_frame_tex != null:
			_overlay_sprite = _make_tile_sprite(lock_frame_tex, tile_size * 0.96, Vector3(0, tile_size * 0.156, 0), 1)
			add_child(_overlay_sprite)
		if lock_closed_tex != null:
			_badge_sprite = _make_tile_sprite(
				lock_closed_tex,
				tile_size * CENTER_LOCK_BADGE_RATIO,
				Vector3(0.0, tile_size * 0.178, 0.0),
				3
			)
			add_child(_badge_sprite)
	elif heavy_axis != "":
		if heavy_badge_tex != null:
			_badge_sprite = _make_tile_sprite(
				heavy_badge_tex,
				tile_size * CENTER_HEAVY_BADGE_RATIO,
				Vector3(0.0, tile_size * 0.178, 0.0),
				3
			)
			add_child(_badge_sprite)

	update_correct_feedback(false)


func unlock_metal_seal(restored_color: Color, restored_tex: Texture2D = null) -> void:
	if not is_locked:
		return
	is_locked = false
	if _mesh_instance != null:
		if restored_tex != null:
			_mesh_instance.material_override = _get_shared_material(restored_tex, _metallic, _roughness)
			_mesh_instance.set_instance_shader_parameter("base_color", Color(1.0, 1.0, 1.0, 1.0))
		else:
			_mesh_instance.set_instance_shader_parameter("base_color", restored_color)
		_mesh_instance.set_instance_shader_parameter("glow_strength", 1.8)
	if _label:
		_label.pixel_size = _tile_size * 0.0040
	if _overlay_sprite:
		var frame_ref := _overlay_sprite
		_overlay_sprite = null
		var ftw := create_tween().set_parallel(true)
		ftw.tween_property(frame_ref, "scale", Vector3(1.18, 1.18, 1.18), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		ftw.tween_property(frame_ref, "modulate:a", 0.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		ftw.chain().tween_callback(func():
			if is_instance_valid(frame_ref):
				frame_ref.queue_free()
		)
	if _badge_sprite:
		var badge_ref := _badge_sprite
		_badge_sprite = null
		var open_tex := _get_mod_tex(TEX_BADGE_LOCK_OPEN)
		if open_tex != null:
			badge_ref.texture = open_tex
		var btw := create_tween().set_parallel(true)
		btw.tween_property(badge_ref, "scale", Vector3(1.38, 1.38, 1.38), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		btw.tween_property(badge_ref, "modulate:a", 0.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		btw.chain().tween_callback(func():
			if is_instance_valid(badge_ref):
				badge_ref.queue_free()
			update_correct_feedback(false)
		)
	else:
		update_correct_feedback(false)
	AudioManager.play_sfx("key", 1.25, -5.0)


func play_blocked_shake() -> void:
	if _shake_tween and _shake_tween.is_running():
		_shake_tween.kill()
		position.x = _shake_origin_x
	else:
		_shake_origin_x = position.x
	_is_shaking = true
	var orig_x := _shake_origin_x
	_shake_tween = create_tween()
	_shake_tween.tween_property(self, "position:x", orig_x - 0.09, 0.045).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_shake_tween.tween_property(self, "position:x", orig_x + 0.09, 0.045).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_shake_tween.tween_property(self, "position:x", orig_x - 0.045, 0.045).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_shake_tween.tween_property(self, "position:x", orig_x, 0.045).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_shake_tween.tween_callback(func(): _is_shaking = false)
	AudioManager.play_sfx("blocked", randf_range(0.94, 1.05), -3.0)
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(25)


func flash_gold_highlight(duration: float = 0.6) -> void:
	if _mesh_instance == null:
		return
	if _flash_tween and _flash_tween.is_running():
		_flash_tween.kill()
	_mesh_instance.set_instance_shader_parameter("accent_color", Color(1.0, 0.86, 0.22, 1.0))
	_mesh_instance.set_instance_shader_parameter("glow_strength", 2.4)
	_mesh_instance.set_instance_shader_parameter("pulse_speed", 12.0)
	_flash_tween = create_tween()
	_flash_tween.tween_interval(duration)
	_flash_tween.tween_callback(func():
		if _mesh_instance != null:
			_mesh_instance.set_instance_shader_parameter("accent_color", _accent_color)
		update_correct_feedback(false)
	)


static func _build_beveled_tile_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := 0.50
	var b := 0.43
	var h := 0.50
	var hb := 0.36
	# Inset planar UV [0.045..0.955] so rounded alpha corners of tile_*.webp never bleed onto opaque mesh
	var uv_of := func(v: Vector3) -> Vector2:
		var u := clampf(0.045 + ((v.x + r) / (2.0 * r)) * 0.91, 0.045, 0.955)
		var w := clampf(0.045 + ((v.z + r) / (2.0 * r)) * 0.91, 0.045, 0.955)
		return Vector2(u, w)
	var add_quad := func(a: Vector3, c_pt: Vector3, d: Vector3, e: Vector3):
		var n := (c_pt - a).cross(e - a).normalized()
		st.set_normal(n)
		st.set_uv(uv_of.call(a)); st.add_vertex(a)
		st.set_uv(uv_of.call(c_pt)); st.add_vertex(c_pt)
		st.set_uv(uv_of.call(d)); st.add_vertex(d)
		st.set_uv(uv_of.call(a)); st.add_vertex(a)
		st.set_uv(uv_of.call(d)); st.add_vertex(d)
		st.set_uv(uv_of.call(e)); st.add_vertex(e)
	add_quad.call(Vector3(-b, h, -b), Vector3(b, h, -b), Vector3(b, h, b), Vector3(-b, h, b))
	add_quad.call(Vector3(-r, -h, b), Vector3(r, -h, b), Vector3(r, -h, -r), Vector3(-r, -h, -r))
	add_quad.call(Vector3(-r, hb, -r), Vector3(r, hb, -r), Vector3(b, h, -b), Vector3(-b, h, -b))
	add_quad.call(Vector3(r, hb, -r), Vector3(r, hb, r), Vector3(b, h, b), Vector3(b, h, -b))
	add_quad.call(Vector3(r, hb, r), Vector3(-r, hb, r), Vector3(-b, h, b), Vector3(b, h, b))
	add_quad.call(Vector3(-r, hb, r), Vector3(-r, hb, -r), Vector3(-b, h, -b), Vector3(-b, h, b))
	add_quad.call(Vector3(-r, -h, -r), Vector3(r, -h, -r), Vector3(r, hb, -r), Vector3(-r, hb, -r))
	add_quad.call(Vector3(r, -h, -r), Vector3(r, -h, r), Vector3(r, hb, r), Vector3(r, hb, -r))
	add_quad.call(Vector3(r, -h, r), Vector3(-r, -h, r), Vector3(-r, hb, r), Vector3(r, hb, r))
	add_quad.call(Vector3(-r, -h, r), Vector3(-r, -h, -r), Vector3(-r, hb, -r), Vector3(-r, hb, r))
	st.generate_normals()
	return st.commit()


func is_in_correct_slot() -> bool:
	return (not is_obstacle) and grid_pos == target_grid_pos


func update_correct_feedback(play_sound: bool = true) -> void:
	if _mesh_instance == null or is_obstacle:
		return
	if is_in_correct_slot():
		_mesh_instance.set_instance_shader_parameter("glow_strength", 0.58)
		_mesh_instance.set_instance_shader_parameter("pulse_speed", 0.0)
		if play_sound:
			AudioManager.play_snap(tile_value)
	else:
		_mesh_instance.set_instance_shader_parameter("glow_strength", 0.0)
		_mesh_instance.set_instance_shader_parameter("pulse_speed", 0.0)


func set_hint_highlight(active: bool) -> void:
	if _mesh_instance == null:
		return
	if active:
		_mesh_instance.set_instance_shader_parameter("glow_strength", 2.1)
		_mesh_instance.set_instance_shader_parameter("pulse_speed", 8.0)
	else:
		update_correct_feedback(false)


func has_active_motion() -> bool:
	return (
		(_move_tween != null and _move_tween.is_running())
		or (_hop_tween != null and _hop_tween.is_running())
		or (_rot_tween != null and _rot_tween.is_running())
	)


func _kill_motion_tweens() -> void:
	if _move_tween != null and _move_tween.is_running():
		_move_tween.kill()
	if _hop_tween != null and _hop_tween.is_running():
		_hop_tween.kill()
	if _rot_tween != null and _rot_tween.is_running():
		_rot_tween.kill()
	if _shake_tween != null and _shake_tween.is_running():
		_shake_tween.kill()
	_is_shaking = false


func slide_to(world_pos: Vector3, dir_2d: Vector2i, fast_ice: bool = false, custom_duration: float = -1.0) -> Tween:
	_kill_motion_tweens()
	var dur := custom_duration if custom_duration > 0.0 else (0.075 if fast_ice else 0.095)
	var tilt := Vector3(float(dir_2d.y) * 5.0, 0.0, float(-dir_2d.x) * 5.0)
	_move_tween = create_tween().set_parallel(true)
	_move_tween.tween_property(self, "position:x", world_pos.x, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_move_tween.tween_property(self, "position:z", world_pos.z, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	_hop_tween = create_tween()
	_hop_tween.tween_property(self, "position:y", world_pos.y + _tile_size * 0.08, dur * 0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_hop_tween.tween_property(self, "position:y", world_pos.y, dur * 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	_rot_tween = create_tween()
	_rot_tween.tween_property(self, "rotation_degrees", tilt, dur * 0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_rot_tween.tween_property(self, "rotation_degrees", Vector3.ZERO, dur * 0.62).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	_move_tween.finished.connect(func(): update_correct_feedback(true))
	return _move_tween


func play_drop_in(target_world_pos: Vector3, delay: float) -> void:
	position = target_world_pos + Vector3(0, 2.2, 0)
	scale = Vector3(0.05, 0.05, 0.05)
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.set_parallel(true)
	tw.tween_property(self, "position", target_world_pos, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "scale", Vector3.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func play_victory_ripple(delay: float, rest_world_pos: Vector3 = Vector3.INF) -> void:
	_kill_motion_tweens()
	if rest_world_pos.is_finite():
		position = rest_world_pos
	rotation_degrees = Vector3.ZERO
	update_correct_feedback(false)
	var base_y := position.y
	var tw := create_tween()
	_hop_tween = tw
	tw.tween_interval(delay)
	tw.tween_callback(func():
		if _mesh_instance != null:
			_mesh_instance.set_instance_shader_parameter("glow_strength", 1.7)
	)
	tw.tween_property(self, "position:y", base_y + _tile_size * 0.28, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "position:y", base_y, 0.20).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func play_flip_out(delay: float) -> void:
	_kill_motion_tweens()
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.set_parallel(true)
	tw.tween_property(self, "rotation_degrees:x", 180.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "scale", Vector3.ZERO, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func melt_heavy_axis(glow_col: Color) -> void:
	if heavy_axis == "":
		return
	heavy_axis = ""
	if _mesh_instance != null:
		_mesh_instance.set_instance_shader_parameter("accent_color", glow_col)
		_mesh_instance.set_instance_shader_parameter("glow_strength", 1.6)
	if _badge_sprite:
		var badge_ref := _badge_sprite
		_badge_sprite = null
		var btw := create_tween().set_parallel(true)
		btw.tween_property(badge_ref, "scale", Vector3(1.55, 1.55, 1.55), 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		btw.tween_property(badge_ref, "modulate:a", 0.0, 0.20).set_delay(0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		btw.chain().tween_callback(func():
			if is_instance_valid(badge_ref):
				badge_ref.queue_free()
			update_correct_feedback(false)
		)


func fly_to_solved_slot(target_world_pos: Vector3, delay: float) -> void:
	_kill_motion_tweens()
	rotation_degrees = Vector3.ZERO
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_property(self, "position:y", target_world_pos.y + 0.9, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "position", target_world_pos, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func(): update_correct_feedback(false))
