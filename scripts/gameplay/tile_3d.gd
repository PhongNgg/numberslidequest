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
var _badge_label: Label3D
var _mat: ShaderMaterial
var _move_tween: Tween
var _tile_size: float = 1.0

static var _shared_tile_mesh: ArrayMesh = null
static var _shared_tile_shader: Shader = null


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
	num_outline: Color = Color(0.14, 0.08, 0.03, 0.98)
) -> void:
	tile_value = value
	grid_pos = start_pos
	is_obstacle = obstacle
	is_locked = locked
	heavy_axis = axis_lock
	_tile_size = tile_size

	if value > 0:
		target_grid_pos = Vector2i((value - 1) % board_size, (value - 1) / board_size)
	else:
		target_grid_pos = start_pos

	if _shared_tile_mesh == null:
		_shared_tile_mesh = _build_beveled_tile_mesh()

	_mesh_instance = MeshInstance3D.new()
	_mesh_instance.mesh = _shared_tile_mesh
	_mesh_instance.scale = Vector3(tile_size * 0.95, tile_size * 0.30, tile_size * 0.95)
	_mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(_mesh_instance)

	_mat = ShaderMaterial.new()
	if _shared_tile_shader == null:
		_shared_tile_shader = load("res://shaders/tile_highlight.gdshader")
	_mat.shader = _shared_tile_shader
	if tile_tex != null:
		_mat.set_shader_parameter("albedo_tex", tile_tex)
		_mat.set_shader_parameter("use_texture", 1.0)
		_mat.set_shader_parameter("base_color", Color(1.0, 1.0, 1.0, 1.0))
	else:
		var col := Color(0.32, 0.22, 0.14) if obstacle else (base_col.darkened(0.28) if locked else base_col)
		_mat.set_shader_parameter("use_texture", 0.0)
		_mat.set_shader_parameter("base_color", col)
	_mat.set_shader_parameter("accent_color", accent_col)
	_mat.set_shader_parameter("metallic_val", metallic * 0.65 if tile_tex != null else metallic)
	_mat.set_shader_parameter("roughness_val", roughness)
	_mesh_instance.material_override = _mat

	if not obstacle or tile_tex == null:
		_label = Label3D.new()
		_label.text = "✕" if obstacle else str(value)
		_label.font_size = 166
		_label.outline_size = 30
		_label.modulate = Color(0.95, 0.95, 0.90) if obstacle else num_col
		_label.outline_modulate = num_outline
		_label.pixel_size = tile_size * 0.0040
		_label.rotation_degrees = Vector3(-90, 0, 0)
		_label.position = Vector3(0, tile_size * 0.165, 0)
		add_child(_label)

	if locked or heavy_axis != "" or (obstacle and tile_tex != null):
		_badge_label = Label3D.new()
		if obstacle:
			_badge_label.text = "✕"
			_badge_label.modulate = Color(1.0, 0.85, 0.52, 0.92)
		elif locked:
			_badge_label.text = "🔒"
			_badge_label.modulate = accent_col
		elif heavy_axis == "H":
			_badge_label.text = "⇄"
			_badge_label.modulate = Color(0.45, 0.98, 1.0, 1.0)
		else:
			_badge_label.text = "⇅"
			_badge_label.modulate = Color(0.45, 0.98, 1.0, 1.0)
		_badge_label.font_size = 92 if heavy_axis != "" else 76
		_badge_label.outline_size = 20 if heavy_axis != "" else 16
		_badge_label.outline_modulate = Color(0.06, 0.06, 0.08, 0.96)
		_badge_label.pixel_size = tile_size * (0.0028 if heavy_axis != "" else 0.0024)
		_badge_label.rotation_degrees = Vector3(-90, 0, 0)
		var inset := 0.23 if heavy_axis != "" else 0.27
		_badge_label.position = Vector3(tile_size * inset, tile_size * 0.175, -tile_size * inset)
		add_child(_badge_label)

	update_correct_feedback(false)


func unlock_metal_seal(restored_color: Color, restored_tex: Texture2D = null) -> void:
	if not is_locked:
		return
	is_locked = false
	if _mat:
		if restored_tex != null:
			_mat.set_shader_parameter("albedo_tex", restored_tex)
			_mat.set_shader_parameter("use_texture", 1.0)
			_mat.set_shader_parameter("base_color", Color(1.0, 1.0, 1.0, 1.0))
		else:
			_mat.set_shader_parameter("base_color", restored_color)
		_mat.set_shader_parameter("glow_strength", 1.8)
	if _badge_label:
		_badge_label.text = "🔓"
		var tw := create_tween()
		tw.tween_property(_badge_label, "scale", Vector3(1.5, 1.5, 1.5), 0.18)
		tw.tween_property(_badge_label, "modulate:a", 0.0, 0.25)
		tw.tween_callback(func():
			if is_instance_valid(_badge_label):
				_badge_label.queue_free()
				_badge_label = null
			update_correct_feedback(false)
		)
	AudioManager.play_sfx("key", 1.25, -5.0)


func play_blocked_shake() -> void:
	var orig_x := position.x
	var tw := create_tween()
	tw.tween_property(self, "position:x", orig_x - 0.09, 0.04)
	tw.tween_property(self, "position:x", orig_x + 0.09, 0.04)
	tw.tween_property(self, "position:x", orig_x, 0.04)
	AudioManager.play_sfx("blocked", randf_range(0.94, 1.05), -3.0)
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(25)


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
	if _mat == null or is_obstacle:
		return
	if is_in_correct_slot():
		_mat.set_shader_parameter("glow_strength", 0.58)
		_mat.set_shader_parameter("pulse_speed", 0.0)
		if play_sound:
			AudioManager.play_snap(tile_value)
	else:
		_mat.set_shader_parameter("glow_strength", 0.0)
		_mat.set_shader_parameter("pulse_speed", 0.0)


func set_hint_highlight(active: bool) -> void:
	if _mat == null:
		return
	if active:
		_mat.set_shader_parameter("glow_strength", 2.1)
		_mat.set_shader_parameter("pulse_speed", 8.0)
	else:
		update_correct_feedback(false)


func slide_to(world_pos: Vector3, dir_2d: Vector2i, fast_ice: bool = false) -> void:
	if _move_tween and _move_tween.is_running():
		_move_tween.kill()
	var dur := 0.075 if fast_ice else 0.095
	var tilt := Vector3(float(dir_2d.y) * 5.0, 0.0, float(-dir_2d.x) * 5.0)
	_move_tween = create_tween().set_parallel(true)
	_move_tween.tween_property(self, "position:x", world_pos.x, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_move_tween.tween_property(self, "position:z", world_pos.z, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	var hop := create_tween()
	hop.tween_property(self, "position:y", world_pos.y + _tile_size * 0.08, dur * 0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	hop.tween_property(self, "position:y", world_pos.y, dur * 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	var rot_tw := create_tween()
	rot_tw.tween_property(self, "rotation_degrees", tilt, dur * 0.48)
	rot_tw.tween_property(self, "rotation_degrees", Vector3.ZERO, dur * 0.6)

	_move_tween.finished.connect(func(): update_correct_feedback(true))


func play_drop_in(target_world_pos: Vector3, delay: float) -> void:
	position = target_world_pos + Vector3(0, 2.2, 0)
	scale = Vector3(0.05, 0.05, 0.05)
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.set_parallel(true)
	tw.tween_property(self, "position", target_world_pos, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "scale", Vector3.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func play_victory_ripple(delay: float) -> void:
	var base_y := position.y
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_callback(func():
		if _mat:
			_mat.set_shader_parameter("glow_strength", 1.7)
	)
	tw.tween_property(self, "position:y", base_y + _tile_size * 0.28, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "position:y", base_y, 0.20).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func play_flip_out(delay: float) -> void:
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.set_parallel(true)
	tw.tween_property(self, "rotation_degrees:x", 180.0, 0.22).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(self, "scale", Vector3.ZERO, 0.22).set_trans(Tween.TRANS_QUAD)


func melt_heavy_axis(glow_col: Color) -> void:
	if heavy_axis == "":
		return
	heavy_axis = ""
	if _mat:
		_mat.set_shader_parameter("accent_color", glow_col)
		_mat.set_shader_parameter("glow_strength", 1.6)
	if _badge_label:
		var tw := create_tween()
		tw.tween_property(_badge_label, "scale", Vector3(1.6, 1.6, 1.6), 0.16)
		tw.tween_property(_badge_label, "modulate:a", 0.0, 0.22)
		tw.tween_callback(func():
			if is_instance_valid(_badge_label):
				_badge_label.queue_free()
				_badge_label = null
			update_correct_feedback(false)
		)


func fly_to_solved_slot(target_world_pos: Vector3, delay: float) -> void:
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_property(self, "position:y", target_world_pos.y + 0.9, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "position", target_world_pos, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func(): update_correct_feedback(false))
