extends Control

@onready var map_canvas: Control = $MapCanvas
@onready var safe_margin: MarginContainer = $SafeMargin
@onready var header_banner: TextureRect = $SafeMargin/VBox/HeaderBanner
@onready var title_label: Control = $SafeMargin/VBox/HeaderBanner/TitleLabel
@onready var koro_marker: TextureRect = $MapCanvas/KoroMarker
@onready var aura_glow: ColorRect = $MapCanvas/ActiveAura
@onready var revive_btn: Button = $SafeMargin/VBox/BottomBar/ReviveBtn
@onready var keys_label: Label = $SafeMargin/VBox/TopSubBar/KeysBadge/KeysHBox/KeysLabel
@onready var ice_planet_rect: TextureRect = $MapCanvas/IceHomePlanet
@onready var ice_label: Label = $MapCanvas/IceHomePlanet/IceLabel

# Normalized anchor positions (x, y) along the winding stardust path from bottom to top
const PLANET_POSITIONS: Dictionary = {
	"kim": Vector2(0.28, 0.67),
	"moc": Vector2(0.74, 0.57),
	"thuy": Vector2(0.27, 0.47),
	"hoa": Vector2(0.73, 0.375),
	"tho": Vector2(0.28, 0.285),
	"trai_dat": Vector2(0.68, 0.20),
}

var _planet_nodes: Dictionary = {}
var _active_planet_id: String = "kim"
var _pulse_tween: Tween


func _ready() -> void:
	AudioManager.play_bgm("space")
	var unlocked_idx := clampi(int(GameState.progress.get("unlocked_planet_index", 0)), 0, GameState.PLANET_ORDER.size() - 1)
	_active_planet_id = GameState.PLANET_ORDER[unlocked_idx]

	var keys_count: int = GameState.progress.get("keys_collected", []).size()
	keys_label.text = "Chìa khóa: %d / 6" % keys_count
	_update_ice_planet_thaw(keys_count)
	revive_btn.visible = bool(GameState.progress.get("life_restored", false))

	_build_planet_nodes()
	await get_tree().process_frame
	_layout_planets()
	get_viewport().size_changed.connect(_layout_planets)
	_start_active_glow_animation()


func _build_planet_nodes() -> void:
	var key_tex: Texture2D = load("res://assets/textures/02_characters_props/key_elemental.webp")
	var keys_owned: Array = GameState.progress.get("keys_collected", [])

	for pid in GameState.PLANET_ORDER:
		var meta := GameState.get_planet_meta(pid)
		var unlocked := GameState.is_planet_unlocked(pid)
		var is_active := (pid == _active_planet_id)
		var has_key := keys_owned.has(pid)

		var holder := Control.new()
		holder.custom_minimum_size = Vector2(260, 290)
		holder.size = Vector2(260, 290)
		holder.pivot_offset = Vector2(130, 130)

		var btn := TextureButton.new()
		btn.texture_normal = load(str(meta["planet_sprite"]))
		btn.ignore_texture_size = true
		btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		btn.size = Vector2(236, 236)
		btn.position = Vector2(12, 0)
		btn.disabled = not unlocked
		if not unlocked:
			btn.modulate = Color(0.42, 0.46, 0.58, 0.82)
		elif is_active:
			btn.modulate = Color(1.18, 1.15, 1.08, 1.0)
		btn.pressed.connect(func(): _travel_and_enter(pid))
		holder.add_child(btn)

		# Golden key badge on completed planets
		if has_key:
			var key_icon := TextureRect.new()
			key_icon.texture = key_tex
			key_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			key_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			key_icon.size = Vector2(72, 72)
			key_icon.position = Vector2(182, -8)
			key_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			holder.add_child(key_icon)

		map_canvas.add_child(holder)
		_planet_nodes[pid] = holder

	# Ensure Koro marker & Active Aura layer nicely (aura behind planets, Koro in front)
	map_canvas.move_child(aura_glow, 1)
	map_canvas.move_child(koro_marker, map_canvas.get_child_count() - 1)


func _layout_planets() -> void:
	ResponsiveUI.apply_safe_and_responsive_margins(safe_margin, get_viewport(), 28, 28, 36)
	ResponsiveUI.apply_adaptive_text_rules(self, get_viewport())
	ResponsiveUI.fit_curved_ribbon_label(
		header_banner,
		title_label,
		[0.16, 0.34, 0.84, 0.76],
		50,
		24,
		0.14,
		Vector2(920.0, 260.0)
	)

	var area := map_canvas.size
	# Keep planet corridor centered within <= 960px on wide tablets so winding path looks identical to phone
	var usable_w := minf(area.x, 960.0)
	var offset_x := (area.x - usable_w) * 0.5
	var planet_scale := clampf(usable_w / 1080.0, 0.78, 1.05)

	for pid in _planet_nodes.keys():
		var norm: Vector2 = PLANET_POSITIONS[pid]
		var holder: Control = _planet_nodes[pid]
		holder.scale = Vector2(planet_scale, planet_scale)
		holder.position = Vector2(offset_x + norm.x * usable_w - holder.size.x * 0.5, norm.y * area.y - holder.size.y * 0.5)

	if _planet_nodes.has(_active_planet_id):
		var active_node: Control = _planet_nodes[_active_planet_id]
		var center := active_node.position + Vector2(active_node.size.x * 0.5, active_node.size.y * 0.42)
		aura_glow.position = center - aura_glow.size * 0.5
		koro_marker.position = center + Vector2(74 * planet_scale, -64 * planet_scale)


func _start_active_glow_animation() -> void:
	if _pulse_tween and _pulse_tween.is_running():
		_pulse_tween.kill()
	if _planet_nodes.has(_active_planet_id):
		var active_node: Control = _planet_nodes[_active_planet_id]
		_pulse_tween = create_tween().set_loops()
		_pulse_tween.tween_property(active_node, "scale", Vector2(1.08, 1.08), 1.0).set_trans(Tween.TRANS_SINE)
		_pulse_tween.tween_property(active_node, "scale", Vector2(1.0, 1.0), 1.0).set_trans(Tween.TRANS_SINE)

	var k_tw := create_tween().set_loops()
	k_tw.tween_property(koro_marker, "rotation_degrees", 4.0, 1.1).set_trans(Tween.TRANS_SINE)
	k_tw.tween_property(koro_marker, "rotation_degrees", -4.0, 1.1).set_trans(Tween.TRANS_SINE)


func _travel_and_enter(pid: String) -> void:
	AudioManager.play_sfx("snap", 1.1, -4.0)
	if _planet_nodes.has(pid):
		var target_node: Control = _planet_nodes[pid]
		var center := target_node.position + Vector2(target_node.size.x * 0.5, target_node.size.y * 0.42)
		var tw := create_tween().set_parallel(true)
		tw.tween_property(koro_marker, "position", center + Vector2(68, -64), 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(aura_glow, "position", center - aura_glow.size * 0.5, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		await tw.finished

	GameState.current_planet_id = pid
	var highest: int = int(GameState.progress.get("highest_level", {}).get(pid, 1))
	GameState.current_level_num = highest
	SceneTransition.change_scene("res://scenes/gameplay/gameplay_3d.tscn")


func _on_continue_btn_pressed() -> void:
	_travel_and_enter(_active_planet_id)


func _on_story_btn_pressed() -> void:
	SceneTransition.change_scene("res://scenes/story/story_intro.tscn")


func _on_revive_btn_pressed() -> void:
	SceneTransition.change_scene("res://scenes/ending/ending_revive.tscn")


func _update_ice_planet_thaw(keys_count: int) -> void:
	var stages := [
		["Hành tinh Băng (Đóng băng)", Color(0.75, 0.88, 1.0, 1.0)],
		["Hành tinh Băng (Cực quang Kim)", Color(0.88, 0.94, 0.86, 1.0)],
		["Hành tinh Băng (Nảy mầm xanh)", Color(0.84, 1.0, 0.86, 1.0)],
		["Hành tinh Băng (Suối băng tan)", Color(0.78, 1.0, 0.96, 1.0)],
		["Hành tinh Băng (Ánh nắng ấm)", Color(1.0, 0.96, 0.82, 1.0)],
		["Hành tinh Băng (Sắp hồi sinh!)", Color(0.95, 1.0, 0.78, 1.0)],
		["Hành tinh Băng (Đã hồi sinh!)", Color(0.85, 1.0, 0.72, 1.0)],
	]
	var idx := clampi(keys_count, 0, stages.size() - 1)
	ice_label.text = str(stages[idx][0])
	ice_planet_rect.modulate = stages[idx][1]
