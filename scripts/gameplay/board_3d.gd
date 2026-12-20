class_name Board3D
extends Node3D

signal move_made(moves: int, remaining_limit: int)
signal player_slid(tile_pos: Vector2i, chain_len: int)
signal board_solved(moves: int)
signal board_failed_limit()
signal board_layout_changed()

const BOARD_WORLD_SPAN: float = 6.1
const FRAME_METRICS_DIR: String = "res://data/frame_metrics/"
const MAX_UNDO_STACK_SIZE: int = 200

var grid_size: int = 4
var tile_size: float = 1.5
var moves_count: int = 0
var par_moves: int = 20
var move_limit: int = -1
var is_ice_planet: bool = false
var input_enabled: bool = true
var is_auto_solving: bool = false

var _grid: Array = []
var _empty_pos: Vector2i = Vector2i.ZERO
var _tiles_root: Node3D
var _frame_root: Node3D
var _particles: GPUParticles3D
var _planet_meta: Dictionary = {}
var _current_planet_id: String = ""
var _tile_base_colors: Dictionary = {}
var _tile_base_textures: Dictionary = {}
var _tex_cache: Dictionary = {}
var _frame_metrics_cache: Dictionary = {}

var _touch_active: bool = false
var _active_touch_index: int = -1
var _touch_start_screen: Vector2 = Vector2.ZERO
var _touch_tile_pos: Vector2i = Vector2i(-1, -1)
var _hint_tile: Tile3D = null
var _undo_stack: Array = []
var _player_move_history: Array[Vector2i] = []
var _initial_solution_path: Array = []
var undo_charges: int = -1  # -1 = unlimited, 3 = limited on Fire/Gaia move-limit stages
var _load_gen: int = 0
var _frame_planet_id: String = ""
var _target_beacon: MeshInstance3D = null
var _target_beacon_mat: StandardMaterial3D = null
var _target_beacon_tween: Tween = null
var _puzzle_solver_script: Script = null


var _pending_particle_accent: Color = Color(1.0, 0.9, 0.45)


func _ready() -> void:
	_frame_root = Node3D.new()
	add_child(_frame_root)
	_tiles_root = Node3D.new()
	add_child(_tiles_root)


func _ensure_particles() -> void:
	if _particles != null:
		return
	_setup_particles()
	if _particles.draw_pass_1 and _particles.draw_pass_1.material:
		_particles.draw_pass_1.material.emission = _pending_particle_accent


func _setup_particles() -> void:
	_particles = GPUParticles3D.new()
	_particles.emitting = false
	_particles.one_shot = true
	_particles.amount = 32
	_particles.lifetime = 0.6
	_particles.explosiveness = 0.9
	var pmat := ParticleProcessMaterial.new()
	pmat.direction = Vector3(0, 1, 0)
	pmat.spread = 68.0
	pmat.initial_velocity_min = 1.8
	pmat.initial_velocity_max = 4.2
	pmat.gravity = Vector3(0, -5.5, 0)
	pmat.scale_min = 0.08
	pmat.scale_max = 0.19
	_particles.process_material = pmat
	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	sphere.radial_segments = 8
	sphere.rings = 4
	var smat := StandardMaterial3D.new()
	smat.emission_enabled = true
	smat.emission = Color(1.0, 0.9, 0.45)
	smat.emission_energy_multiplier = 2.4
	sphere.material = smat
	_particles.draw_pass_1 = sphere
	add_child(_particles)


func _exit_tree() -> void:
	Tile3D.clear_shared_caches()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_touch_active = false
		_active_touch_index = -1


func _load_tex(path: String, check_threaded: bool = false) -> Texture2D:
	if path.is_empty():
		return null
	if not _tex_cache.has(path):
		var loaded: Texture2D = null
		if check_threaded:
			var st := ResourceLoader.load_threaded_get_status(path)
			if st == ResourceLoader.THREAD_LOAD_LOADED or st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				loaded = ResourceLoader.load_threaded_get(path) as Texture2D
		if loaded == null and ResourceLoader.exists(path):
			loaded = load(path) as Texture2D
		_tex_cache[path] = loaded
	return _tex_cache[path] as Texture2D


func load_level(planet_id: String, level_data: Dictionary, animate_transition: bool = false) -> void:
	_load_gen += 1
	var my_gen := _load_gen
	is_auto_solving = false
	input_enabled = false
	_touch_active = false
	_active_touch_index = -1
	_hint_tile = null
	if planet_id != _current_planet_id:
		_current_planet_id = planet_id
		_tex_cache.clear()
		Tile3D.clear_material_cache()
	_planet_meta = GameState.get_planet_meta(planet_id)
	_tile_base_colors.clear()
	_tile_base_textures.clear()

	if animate_transition and _tiles_root.get_child_count() > 0:
		var idx := 0
		for child in _tiles_root.get_children():
			if child is Tile3D:
				child.play_flip_out(idx * 0.008)
				idx += 1
		await get_tree().create_timer(0.28).timeout
		if not is_inside_tree() or my_gen != _load_gen:
			return

	var need_frame_rebuild := (planet_id != _frame_planet_id) or (_frame_root.get_child_count() == 0)
	_clear_board(need_frame_rebuild)

	grid_size = int(level_data.get("size", 4))
	tile_size = BOARD_WORLD_SPAN / float(grid_size)
	par_moves = int(level_data.get("par_moves", 20))
	var mods: Dictionary = level_data.get("modifiers", {})
	move_limit = int(mods.get("move_limit", -1))
	is_ice_planet = bool(mods.get("ice_slide", false))
	moves_count = 0
	_undo_stack.clear()
	_player_move_history.clear()
	_initial_solution_path = level_data.get("solution_path", [])
	undo_charges = 3 if move_limit > 0 else -1

	var locked_set: Dictionary = {}
	for lv in mods.get("locked_tiles", []):
		var lv_int := int(lv)
		assert(LockRules.is_valid_locked_tile(lv_int), "Tile %d cannot be locked (must be >= 2)" % lv_int)
		if not LockRules.is_valid_locked_tile(lv_int):
			push_warning("[Board3D] Ignoring invalid locked tile %d in %s" % [lv_int, planet_id])
			continue
		locked_set[lv_int] = true
	var heavy_axes: Dictionary = mods.get("heavy_axes", {})

	if need_frame_rebuild:
		_build_board_frame()
		_frame_planet_id = planet_id
	board_layout_changed.emit()

	var raw_board: Array = level_data.get("board", [])
	_grid.resize(grid_size * grid_size)
	var palette: Array = _planet_meta.get("tile_palette", [Color(0.8, 0.7, 0.4)])
	var tile_tex_paths: Array = _planet_meta.get("tile_textures", [])
	var heavy_tex: Texture2D = null
	if not heavy_axes.is_empty():
		heavy_tex = _load_tex(str(_planet_meta.get("heavy_texture", "res://assets/textures/05_tho/tile_tho_heavy_rune.webp")))
	var num_col: Color = _planet_meta.get("number_color", Color(1.0, 0.98, 0.90))
	var num_outline: Color = _planet_meta.get("number_outline", Color(0.14, 0.08, 0.03, 0.98))
	var accent: Color = _planet_meta.get("accent", Color(1, 0.9, 0.4))
	var metallic: float = float(_planet_meta.get("metallic", 0.2))
	var roughness: float = float(_planet_meta.get("roughness", 0.35))

	for i in range(grid_size * grid_size):
		var val := int(raw_board[i]) if i < raw_board.size() else 0
		var gx := i % grid_size
		var gy := i / grid_size
		var gpos := Vector2i(gx, gy)
		if val == 0:
			_grid[i] = null
			_empty_pos = gpos
		else:
			var tile := Tile3D.new()
			var col: Color = palette[(val + gx + gy) % palette.size()]
			_tile_base_colors[val] = col
			var base_tex: Texture2D = null
			if not tile_tex_paths.is_empty():
				var tidx := absi(val + gx + gy) % tile_tex_paths.size()
				base_tex = _load_tex(str(tile_tex_paths[tidx]))
			_tile_base_textures[val] = base_tex
			var ax: String = str(heavy_axes.get(str(val), ""))
			var is_obs := (val == -1)
			var is_lck := locked_set.has(val)
			var chosen_tex: Texture2D = base_tex
			if is_obs and base_tex == null:
				var obs_tex := _load_tex(str(_planet_meta.get("obstacle_texture", "res://assets/textures/02_moc/tile_moc_stump_obstacle.webp")))
				if obs_tex != null:
					chosen_tex = obs_tex
			elif ax != "" and heavy_tex != null:
				chosen_tex = heavy_tex
			tile.setup(
				val,
				gpos,
				grid_size,
				tile_size,
				col,
				accent,
				metallic,
				roughness,
				is_obs,
				is_lck,
				ax,
				chosen_tex,
				num_col,
				num_outline,
				planet_id
			)
			_tiles_root.add_child(tile)
			_grid[i] = tile
			tile.play_drop_in(grid_to_world(gpos), float(gx + gy) * 0.032)

	_pending_particle_accent = accent
	if _particles != null and _particles.draw_pass_1 and _particles.draw_pass_1.material:
		_particles.draw_pass_1.material.emission = accent

	AudioManager.play_sfx("new_level", 1.0, -4.0)
	_check_metal_unlocks()
	move_made.emit(moves_count, move_limit)
	await get_tree().create_timer(0.38).timeout
	if not is_inside_tree() or my_gen != _load_gen:
		return
	input_enabled = true


func _clear_board(rebuild_frame: bool = true) -> void:
	if _target_beacon_tween and _target_beacon_tween.is_running():
		_target_beacon_tween.kill()
	if _target_beacon != null and is_instance_valid(_target_beacon):
		_target_beacon.visible = false
	for c in _tiles_root.get_children():
		_tiles_root.remove_child(c)
		c.queue_free()
	if rebuild_frame:
		for c in _frame_root.get_children():
			_frame_root.remove_child(c)
			c.queue_free()
		_frame_planet_id = ""
	_grid.clear()


func get_frame_metrics() -> Dictionary:
	if not _current_planet_id.is_empty():
		if not _frame_metrics_cache.has(_current_planet_id):
			var res_path := "%s%s.tres" % [FRAME_METRICS_DIR, _current_planet_id]
			if ResourceLoader.exists(res_path):
				var res := load(res_path) as PlanetFrameMetrics
				_frame_metrics_cache[_current_planet_id] = res.to_dict() if res != null else {}
			else:
				_frame_metrics_cache[_current_planet_id] = {}
		var cached: Dictionary = _frame_metrics_cache[_current_planet_id]
		if not cached.is_empty():
			return cached
	var inner_ratio := clampf(float(_planet_meta.get("frame_inner_ratio", 0.70)), 0.50, 0.92)
	var plane_span := (BOARD_WORLD_SPAN + 0.14) / inner_ratio
	var outer_half := plane_span * 0.485
	var inner_half := BOARD_WORLD_SPAN * 0.5 + 0.07
	return {
		"outer_half_x": outer_half,
		"top_outer_z": -outer_half,
		"top_rim_z": -lerpf(inner_half, outer_half, 0.52),
		"top_inner_z": -inner_half,
		"bottom_outer_z": outer_half,
	}


func get_top_rim_world_pos() -> Vector3:
	var m := get_frame_metrics()
	return to_global(Vector3(0.0, 0.20, float(m["top_rim_z"])))


func get_top_outer_world_pos() -> Vector3:
	var m := get_frame_metrics()
	return to_global(Vector3(0.0, 0.20, float(m["top_outer_z"])))


func get_top_inner_world_pos() -> Vector3:
	var m := get_frame_metrics()
	return to_global(Vector3(0.0, 0.20, float(m["top_inner_z"])))


func get_bottom_outer_world_pos() -> Vector3:
	var m := get_frame_metrics()
	return to_global(Vector3(0.0, 0.20, float(m["bottom_outer_z"])))


func get_frame_widest_left_world_pos() -> Vector3:
	var m := get_frame_metrics()
	# Bottom-side outer edge projects widest horizontally under the tilted perspective camera
	return to_global(Vector3(-float(m["outer_half_x"]), 0.20, float(m["bottom_outer_z"]) * 0.82))


func get_frame_widest_right_world_pos() -> Vector3:
	var m := get_frame_metrics()
	return to_global(Vector3(float(m["outer_half_x"]), 0.20, float(m["bottom_outer_z"]) * 0.82))


func get_frame_side_mid_left_world_pos() -> Vector3:
	var m := get_frame_metrics()
	var inner_half_x := BOARD_WORLD_SPAN * 0.5 + 0.07
	var side_mid_x := lerpf(inner_half_x, float(m["outer_half_x"]), 0.5)
	return to_global(Vector3(-side_mid_x, 0.20, 0.0))


func get_frame_side_mid_right_world_pos() -> Vector3:
	var m := get_frame_metrics()
	var inner_half_x := BOARD_WORLD_SPAN * 0.5 + 0.07
	var side_mid_x := lerpf(inner_half_x, float(m["outer_half_x"]), 0.5)
	return to_global(Vector3(side_mid_x, 0.20, 0.0))


func get_playable_bottom_left_world_pos() -> Vector3:
	var half_span := BOARD_WORLD_SPAN * 0.5
	return to_global(Vector3(-half_span, 0.20, half_span))


func get_playable_bottom_right_world_pos() -> Vector3:
	var half_span := BOARD_WORLD_SPAN * 0.5
	return to_global(Vector3(half_span, 0.20, half_span))


func get_top_rim_world_z() -> float:
	return get_top_rim_world_pos().z


func _build_board_frame() -> void:
	var frame_col: Color = _planet_meta.get("frame_color", Color(0.7, 0.55, 0.25))
	var tray_col: Color = _planet_meta.get("tray_color", frame_col.darkened(0.62))
	var accent_col: Color = _planet_meta.get("accent", Color(1.0, 0.85, 0.4))
	var frame_tex := _load_tex(str(_planet_meta.get("frame_texture", "")), true)

	var base_mat := StandardMaterial3D.new()
	base_mat.albedo_color = tray_col
	base_mat.roughness = 0.78

	# Recessed dark tray floor visible in the empty sliding slot
	var tray := MeshInstance3D.new()
	var tmesh := BoxMesh.new()
	tmesh.size = Vector3(BOARD_WORLD_SPAN + 0.24, 0.26, BOARD_WORLD_SPAN + 0.24)
	tray.mesh = tmesh
	tray.material_override = base_mat
	tray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tray.position = Vector3(0, -0.22, 0)
	_frame_root.add_child(tray)

	if frame_tex != null:
		# Subtle 3D outer skirt underneath for sculptural depth & shadow from tilted camera
		var skirt_mat := StandardMaterial3D.new()
		skirt_mat.albedo_color = frame_col.darkened(0.45)
		skirt_mat.metallic = float(_planet_meta.get("metallic", 0.2)) * 0.5
		skirt_mat.roughness = 0.55
		var skirt := MeshInstance3D.new()
		var smesh := BoxMesh.new()
		smesh.size = Vector3(BOARD_WORLD_SPAN + 0.88, 0.34, BOARD_WORLD_SPAN + 0.88)
		skirt.mesh = smesh
		skirt.material_override = skirt_mat
		skirt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		skirt.position = Vector3(0, -0.27, 0)
		_frame_root.add_child(skirt)

		# Hand-painted ornate planet frame overlay sized so its transparent cutout hugs BOARD_WORLD_SPAN
		var inner_ratio := clampf(float(_planet_meta.get("frame_inner_ratio", 0.70)), 0.50, 0.92)
		var plane_span := (BOARD_WORLD_SPAN + 0.14) / inner_ratio
		var frame_plane := MeshInstance3D.new()
		var pmesh := PlaneMesh.new()
		pmesh.size = Vector2(plane_span, plane_span)
		frame_plane.mesh = pmesh
		var ftex_mat := StandardMaterial3D.new()
		ftex_mat.albedo_texture = frame_tex
		ftex_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ftex_mat.metallic = float(_planet_meta.get("metallic", 0.2)) * 0.4
		ftex_mat.roughness = 0.42
		ftex_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		frame_plane.material_override = ftex_mat
		frame_plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		frame_plane.position = Vector3(0, 0.20, 0)
		_frame_root.add_child(frame_plane)
		return

	# Fallback procedural 3D rails if no frame texture is provided
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = frame_col
	fmat.metallic = float(_planet_meta.get("metallic", 0.3))
	fmat.roughness = float(_planet_meta.get("roughness", 0.35))
	var corner_mat := StandardMaterial3D.new()
	corner_mat.albedo_color = accent_col
	corner_mat.metallic = 0.65
	corner_mat.roughness = 0.25

	var total_w := BOARD_WORLD_SPAN + 0.62
	var rail_t := 0.31
	var rail_h := 0.38
	var half := BOARD_WORLD_SPAN * 0.5 + rail_t * 0.5
	var rails := [
		[Vector3(total_w, rail_h, rail_t), Vector3(0, -0.02, -half)],
		[Vector3(total_w, rail_h, rail_t), Vector3(0, -0.02, half)],
		[Vector3(rail_t, rail_h, BOARD_WORLD_SPAN), Vector3(-half, -0.02, 0)],
		[Vector3(rail_t, rail_h, BOARD_WORLD_SPAN), Vector3(half, -0.02, 0)],
	]
	for r in rails:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = r[0]
		mi.mesh = bm
		mi.material_override = fmat
		mi.position = r[1]
		_frame_root.add_child(mi)

	var stud_mesh := BoxMesh.new()
	stud_mesh.size = Vector3(0.42, 0.44, 0.42)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var stud := MeshInstance3D.new()
			stud.mesh = stud_mesh
			stud.material_override = corner_mat
			stud.position = Vector3(sx * half, 0.0, sz * half)
			_frame_root.add_child(stud)


func grid_to_world(gpos: Vector2i) -> Vector3:
	var origin := -BOARD_WORLD_SPAN * 0.5 + tile_size * 0.5
	return Vector3(origin + float(gpos.x) * tile_size, 0.08, origin + float(gpos.y) * tile_size)


func world_to_grid(wpos: Vector3) -> Vector2i:
	var half := BOARD_WORLD_SPAN * 0.5
	var gx := int(floor((wpos.x + half) / tile_size))
	var gy := int(floor((wpos.z + half) / tile_size))
	if gx < 0 or gx >= grid_size or gy < 0 or gy >= grid_size:
		return Vector2i(-1, -1)
	return Vector2i(gx, gy)


func handle_screen_input(event: InputEvent, cam: Camera3D) -> void:
	if not input_enabled or is_auto_solving or cam == null:
		return

	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and not _touch_active:
			var hit := _raycast_board(cam, touch.position)
			if hit != Vector2i(-1, -1):
				_touch_active = true
				_active_touch_index = touch.index
				_touch_start_screen = touch.position
				_touch_tile_pos = hit
		elif (not touch.pressed) and _touch_active and touch.index == _active_touch_index:
			_try_slide_from(_touch_tile_pos)
			_touch_active = false
			_active_touch_index = -1

	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if _touch_active and drag.index == _active_touch_index:
			var delta := drag.position - _touch_start_screen
			if delta.length() >= 36.0:
				_try_slide_from(_touch_tile_pos)
				_touch_active = false
				_active_touch_index = -1


func _raycast_board(cam: Camera3D, screen_pos: Vector2) -> Vector2i:
	var vp_pos := screen_pos
	var sub_vp := cam.get_viewport()
	if sub_vp != null:
		var container := sub_vp.get_parent() as Control
		if container != null and container.size.x > 0.0 and container.size.y > 0.0:
			var local_in_container := screen_pos - container.global_position
			var sub_size := Vector2(sub_vp.size)
			vp_pos = Vector2(
				local_in_container.x * (sub_size.x / container.size.x),
				local_in_container.y * (sub_size.y / container.size.y)
			)
	var ray_origin := cam.project_ray_origin(vp_pos)
	var ray_dir := cam.project_ray_normal(vp_pos)
	var scale_y := maxf(0.001, global_transform.basis.get_scale().y)
	var plane_y := global_position.y + (0.08 + tile_size * 0.145) * scale_y
	var plane := Plane(Vector3.UP, plane_y)
	var hit = plane.intersects_ray(ray_origin, ray_dir)
	if hit == null:
		return Vector2i(-1, -1)
	var local_hit := to_local(hit as Vector3)
	return world_to_grid(local_hit)




func _flash_target_slot_beacon(target_gpos: Vector2i) -> void:
	if target_gpos.x < 0 or target_gpos.x >= grid_size or target_gpos.y < 0 or target_gpos.y >= grid_size:
		return
	if _target_beacon_tween and _target_beacon_tween.is_running():
		_target_beacon_tween.kill()

	if _target_beacon == null or not is_instance_valid(_target_beacon):
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(1.0, 1.0)
		mi.mesh = pm
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = mat
		add_child(mi)
		_target_beacon = mi
		_target_beacon_mat = mat

	var wpos := grid_to_world(target_gpos)
	var beacon_span := tile_size * 0.96
	_target_beacon.scale = Vector3(beacon_span, 1.0, beacon_span)
	_target_beacon.position = Vector3(wpos.x, wpos.y + tile_size * 0.195, wpos.z)
	_target_beacon_mat.albedo_color = Color(1.0, 0.86, 0.20, 0.58)
	_target_beacon.visible = true

	_target_beacon_tween = create_tween()
	_target_beacon_tween.tween_property(_target_beacon_mat, "albedo_color:a", 0.16, 0.24).set_trans(Tween.TRANS_SINE)
	_target_beacon_tween.tween_property(_target_beacon_mat, "albedo_color:a", 0.62, 0.24).set_trans(Tween.TRANS_SINE)
	_target_beacon_tween.tween_property(_target_beacon_mat, "albedo_color:a", 0.16, 0.24).set_trans(Tween.TRANS_SINE)
	_target_beacon_tween.tween_property(_target_beacon_mat, "albedo_color:a", 0.0, 0.32).set_trans(Tween.TRANS_QUAD)
	_target_beacon_tween.tween_callback(func():
		if _target_beacon != null and is_instance_valid(_target_beacon):
			_target_beacon.visible = false
	)


func _notify_locked_tile_blocked(locked_tile: Tile3D) -> void:
	locked_tile.play_blocked_shake()
	var prereq_val: int = maxi(1, locked_tile.tile_value - 1)
	var target_idx := prereq_val - 1
	var target_gpos := Vector2i(target_idx % grid_size, target_idx / grid_size)
	_flash_target_slot_beacon(target_gpos)
	for candidate in _grid:
		if candidate is Tile3D and candidate.tile_value == prereq_val:
			candidate.flash_gold_highlight(0.95)
			break


func _try_slide_from(tile_pos: Vector2i) -> bool:
	if tile_pos == _empty_pos or tile_pos.x < 0 or tile_pos.y < 0:
		return false
	var clicked_idx := tile_pos.y * grid_size + tile_pos.x
	if clicked_idx >= 0 and clicked_idx < _grid.size():
		var clicked_tile = _grid[clicked_idx]
		if clicked_tile is Tile3D:
			if clicked_tile.is_locked:
				_notify_locked_tile_blocked(clicked_tile)
				return false
			if clicked_tile.is_obstacle:
				clicked_tile.play_blocked_shake()
				return false
	if tile_pos.x != _empty_pos.x and tile_pos.y != _empty_pos.y:
		return false

	if _hint_tile != null:
		_hint_tile.set_hint_highlight(false)
		_hint_tile = null

	var step := Vector2i(sign(_empty_pos.x - tile_pos.x), sign(_empty_pos.y - tile_pos.y))
	var chain: Array[Vector2i] = []
	var cur := tile_pos
	while cur != _empty_pos:
		var t: Tile3D = _grid[cur.y * grid_size + cur.x]
		if t == null:
			return false
		if t.is_obstacle:
			t.play_blocked_shake()
			return false
		if t.is_locked:
			_notify_locked_tile_blocked(t)
			return false
		if t.heavy_axis == "H" and step.y != 0:
			t.play_blocked_shake()
			return false
		if t.heavy_axis == "V" and step.x != 0:
			t.play_blocked_shake()
			return false
		chain.append(cur)
		cur += step

	for i in range(chain.size() - 1, -1, -1):
		var src := chain[i]
		var dst := src + step
		var tile: Tile3D = _grid[src.y * grid_size + src.x]
		_grid[dst.y * grid_size + dst.x] = tile
		_grid[src.y * grid_size + src.x] = null
		tile.grid_pos = dst
		tile.slide_to(grid_to_world(dst), step, is_ice_planet)

	# Record single-step reverse positions (old_empty) so Tier-2 solver can always unwind
	var step_empty := _empty_pos
	for i in range(chain.size() - 1, -1, -1):
		_player_move_history.append(step_empty)
		step_empty = chain[i]

	_undo_stack.append({"from": tile_pos, "old_empty": _empty_pos, "step": step, "hist_len": chain.size()})
	if _undo_stack.size() > MAX_UNDO_STACK_SIZE:
		_undo_stack.pop_front()
	_empty_pos = tile_pos
	moves_count += 1
	AudioManager.play_slide(is_ice_planet)
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(12)

	_check_metal_unlocks()

	var remaining := -1 if move_limit < 0 else maxi(0, move_limit - moves_count)
	move_made.emit(moves_count, remaining)
	player_slid.emit(tile_pos, chain.size())

	var slide_dur := 0.075 if is_ice_planet else 0.095
	var finish_wait := slide_dur * 1.12 + 0.02

	if _check_solved():
		input_enabled = false
		_trigger_victory(finish_wait)
	elif (not is_auto_solving) and move_limit > 0 and moves_count >= move_limit:
		input_enabled = false
		_emit_limit_failed_after_slide(finish_wait)

	return true


func _to_board_values() -> PackedInt32Array:
	var vals := PackedInt32Array()
	vals.resize(_grid.size())
	for i in range(_grid.size()):
		var t = _grid[i]
		vals[i] = t.tile_value if t is Tile3D else 0
	return vals


func get_current_manhattan() -> int:
	var md := 0
	for i in range(_grid.size()):
		var tile := _grid[i] as Tile3D
		if tile != null and not tile.is_obstacle and tile.tile_value > 0:
			var tv: int = tile.tile_value
			var tr: int = (tv - 1) / grid_size
			var tc: int = (tv - 1) % grid_size
			var r: int = i / grid_size
			var c: int = i % grid_size
			md += absi(tr - r) + absi(tc - c)
	return md


func grant_extra_moves(amount: int) -> void:
	if amount <= 0 or move_limit <= 0:
		return
	move_limit += amount
	input_enabled = true
	AudioManager.play_sfx("star", 1.12, -3.0)
	var remaining := maxi(0, move_limit - moves_count)
	move_made.emit(moves_count, remaining)


func _is_metal_unlock_satisfied(locked_tile: Tile3D, board_vals: PackedInt32Array = PackedInt32Array()) -> bool:
	var vals := board_vals if not board_vals.is_empty() else _to_board_values()
	return LockRules.is_unlock_satisfied(vals, grid_size, locked_tile.tile_value)


func _check_metal_unlocks() -> void:
	# Unlock any metal-locked tile when its predecessor (val - 1) is in its target slot OR directly left of it
	var board_vals := PackedInt32Array()
	for t in _grid:
		if t is Tile3D and t.is_locked:
			if board_vals.is_empty():
				board_vals = _to_board_values()
			if _is_metal_unlock_satisfied(t, board_vals):
				t.unlock_metal_seal(
					_tile_base_colors.get(t.tile_value, Color(0.88, 0.72, 0.32)),
					_tile_base_textures.get(t.tile_value, null)
				)


func _check_solved() -> bool:
	for i in range(grid_size * grid_size - 1):
		var t: Tile3D = _grid[i]
		if t == null:
			return false
		if not t.is_obstacle and t.tile_value != i + 1:
			return false
	return _grid[grid_size * grid_size - 1] == null


func _emit_limit_failed_after_slide(wait_sec: float) -> void:
	var my_gen := _load_gen
	if wait_sec > 0.0 and is_inside_tree():
		await get_tree().create_timer(wait_sec).timeout
	if is_inside_tree() and my_gen == _load_gen:
		board_failed_limit.emit()


func _has_any_active_tile_motion() -> bool:
	for item in _grid:
		if item is Tile3D and (item as Tile3D).has_active_motion():
			return true
	return false


func _trigger_victory(wait_for_slide_sec: float = 0.0) -> void:
	var my_gen := _load_gen
	var settle_wait := wait_for_slide_sec
	if settle_wait <= 0.0 and _has_any_active_tile_motion():
		settle_wait = 0.04
	if settle_wait > 0.0 and is_inside_tree():
		await get_tree().create_timer(settle_wait).timeout
	if not is_inside_tree() or my_gen != _load_gen:
		return

	AudioManager.play_sfx("win", 1.0, -2.0)
	_ensure_particles()
	_particles.position = Vector3(0, 0.5, 0)
	_particles.restart()
	_particles.emitting = true

	for gy in range(grid_size):
		for gx in range(grid_size):
			var t: Tile3D = _grid[gy * grid_size + gx]
			if t != null:
				t.play_victory_ripple(float(gx + gy) * 0.045, grid_to_world(Vector2i(gx, gy)))

	await get_tree().create_timer(0.55 + float(grid_size) * 0.08).timeout
	if is_inside_tree() and my_gen == _load_gen:
		board_solved.emit(moves_count)


func compute_solution_path() -> Array[Vector2i]:
	var vals := PackedInt32Array()
	vals.resize(_grid.size())
	var locked_set: Dictionary = {}
	var heavy_map: Dictionary = {}
	for i in range(_grid.size()):
		var t = _grid[i]
		if t == null:
			vals[i] = 0
		elif t.is_obstacle:
			vals[i] = -1
		else:
			vals[i] = t.tile_value
			if t.is_locked:
				locked_set[t.tile_value] = true
			if t.heavy_axis != "":
				heavy_map[t.tile_value] = t.heavy_axis

	if _puzzle_solver_script == null:
		_puzzle_solver_script = load("res://scripts/gameplay/puzzle_solver.gd") as Script
	if _puzzle_solver_script == null:
		push_warning("[Board3D] Failed to load puzzle_solver.gd")
		return []
	return _puzzle_solver_script.find_full_solution_path(
		vals,
		grid_size,
		_empty_pos,
		locked_set,
		heavy_map,
		_player_move_history,
		_initial_solution_path
	)


func highlight_tile_at(pos: Vector2i, play_hint_sfx: bool = true) -> bool:
	if pos.x < 0 or pos.x >= grid_size or pos.y < 0 or pos.y >= grid_size:
		return false
	var target_tile: Tile3D = _grid[pos.y * grid_size + pos.x]
	if target_tile == null:
		return false
	if _hint_tile != null and is_instance_valid(_hint_tile):
		_hint_tile.set_hint_highlight(false)
	_hint_tile = target_tile
	_hint_tile.set_hint_highlight(true)
	if play_hint_sfx:
		AudioManager.play_sfx("hint", 1.0, -3.0)
	return true


func clear_hint_highlight() -> void:
	if _hint_tile != null and is_instance_valid(_hint_tile):
		_hint_tile.set_hint_highlight(false)
	_hint_tile = null


func execute_auto_slide_step(tile_pos: Vector2i, slide_duration: float, pitch_scale: float) -> bool:
	if tile_pos.x < 0 or tile_pos.x >= grid_size or tile_pos.y < 0 or tile_pos.y >= grid_size:
		return false
	var d := _empty_pos - tile_pos
	if absi(d.x) + absi(d.y) != 1:
		return false
	var tile: Tile3D = _grid[tile_pos.y * grid_size + tile_pos.x]
	if tile == null or tile.is_obstacle or tile.is_locked:
		return false
	if tile.heavy_axis == "H" and d.y != 0:
		return false
	if tile.heavy_axis == "V" and d.x != 0:
		return false

	highlight_tile_at(tile_pos, false)
	var old_empty := _empty_pos
	_grid[old_empty.y * grid_size + old_empty.x] = tile
	_grid[tile_pos.y * grid_size + tile_pos.x] = null
	tile.grid_pos = old_empty
	_player_move_history.append(old_empty)
	_empty_pos = tile_pos
	moves_count += 1

	var my_gen := _load_gen
	tile.slide_to(grid_to_world(old_empty), d, is_ice_planet, slide_duration)
	AudioManager.play_sfx("slide_1", pitch_scale, -2.5)
	_check_metal_unlocks()

	var remaining := -1 if move_limit < 0 else maxi(0, move_limit - moves_count)
	move_made.emit(moves_count, remaining)

	if slide_duration > 0.0 and is_inside_tree():
		await get_tree().create_timer(slide_duration).timeout
	if not is_inside_tree() or my_gen != _load_gen:
		return false
	clear_hint_highlight()
	return true


func finish_auto_solve_victory() -> void:
	if _check_solved():
		input_enabled = false
		_trigger_victory(0.04)


func show_smart_hint() -> bool:
	if not input_enabled or is_auto_solving:
		return false
	var path := compute_solution_path()
	if path.is_empty():
		return false
	return highlight_tile_at(path[0], true)


func undo_last_move() -> bool:
	if not input_enabled or is_auto_solving or _undo_stack.is_empty():
		return false
	if undo_charges == 0:
		return false
	clear_hint_highlight()

	var rec: Dictionary = _undo_stack.pop_back()
	var hist_len: int = int(rec.get("hist_len", 1))
	for _h in range(mini(hist_len, _player_move_history.size())):
		_player_move_history.pop_back()
	var old_tile_pos: Vector2i = rec["from"]
	var old_empty: Vector2i = rec["old_empty"]
	var step: Vector2i = rec["step"]
	var rev_step := -step

	# Slide tiles back from old_empty toward old_tile_pos (current _empty_pos)
	var cur := old_empty
	var chain: Array[Vector2i] = []
	while cur != _empty_pos:
		chain.append(cur)
		cur += rev_step

	for i in range(chain.size() - 1, -1, -1):
		var src := chain[i]
		var dst := src + rev_step
		var tile: Tile3D = _grid[src.y * grid_size + src.x]
		_grid[dst.y * grid_size + dst.x] = tile
		_grid[src.y * grid_size + src.x] = null
		if tile != null:
			tile.grid_pos = dst
			tile.slide_to(grid_to_world(dst), rev_step, is_ice_planet)

	_empty_pos = old_empty
	moves_count = maxi(0, moves_count - 1)
	if undo_charges > 0:
		undo_charges -= 1
	AudioManager.play_sfx("undo", 1.0, -3.5)
	var remaining := -1 if move_limit < 0 else maxi(0, move_limit - moves_count)
	move_made.emit(moves_count, remaining)
	return true


func activate_key_surge(planet_id: String) -> bool:
	if not input_enabled or is_auto_solving:
		return false
	input_enabled = false
	AudioManager.play_sfx("surge", 1.0, -2.0)

	_ensure_particles()
	_particles.position = Vector3(0, 0.6, 0)
	_particles.restart()
	_particles.emitting = true

	# Chapter-specific elemental counter-power (uses the Key earned from the PREVIOUS chapter!)
	if planet_id == "hoa" and move_limit > 0:
		move_limit += 12
		move_made.emit(moves_count, max(0, move_limit - moves_count))

	elif planet_id == "tho":
		for t in _grid:
			if t is Tile3D and t.heavy_axis != "":
				t.melt_heavy_axis(Color(1.0, 0.55, 0.18))

	# For Moc / Thuy / Hoa / Tho: execute rapid animated auto-slides using guaranteed path
	var my_gen := _load_gen
	var auto_steps := 6 if planet_id in ["moc", "thuy"] else 5
	await _run_auto_slides(auto_steps, 0.11)

	if not is_inside_tree() or my_gen != _load_gen:
		return false
	if _check_solved():
		_trigger_victory()
	else:
		input_enabled = true
	return true


func _run_auto_slides(steps: int, step_delay: float) -> void:
	var my_gen := _load_gen
	var path := compute_solution_path()
	var count := mini(steps, path.size())
	for s in range(count):
		if not is_inside_tree() or my_gen != _load_gen or _check_solved():
			return
		var pitch := clampf(0.96 + float(s) * 0.04, 0.96, 1.45)
		await execute_auto_slide_step(path[s], step_delay, pitch)
		if not is_inside_tree() or my_gen != _load_gen:
			return


func _snap_all_tiles_to_solved() -> void:
	var new_grid: Array = []
	new_grid.resize(grid_size * grid_size)
	for i in range(new_grid.size()):
		new_grid[i] = null

	var movable_count := 0
	for t in _grid:
		if t is Tile3D and not (t as Tile3D).is_obstacle:
			movable_count += 1
	var stagger_step := minf(0.025, 0.36 / maxf(1.0, float(movable_count)))
	var delay_idx := 0
	for t in _grid:
		if t is Tile3D:
			var tile := t as Tile3D
			if tile.is_obstacle:
				new_grid[tile.grid_pos.y * grid_size + tile.grid_pos.x] = tile
			else:
				var target_idx := tile.tile_value - 1
				var target_pos := Vector2i(target_idx % grid_size, target_idx / grid_size)
				tile.is_locked = false
				tile.heavy_axis = ""
				tile.grid_pos = target_pos
				new_grid[target_idx] = tile
				tile.fly_to_solved_slot(grid_to_world(target_pos), float(delay_idx) * stagger_step)
				delay_idx += 1

	_grid = new_grid
	_empty_pos = Vector2i(grid_size - 1, grid_size - 1)
	var my_gen := _load_gen
	AudioManager.play_sfx("revive", 1.15, -3.0)
	await get_tree().create_timer(0.55 + float(delay_idx) * stagger_step).timeout
	if not is_inside_tree() or my_gen != _load_gen:
		return
	_trigger_victory()
