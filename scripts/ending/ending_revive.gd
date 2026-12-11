extends Node3D

@onready var camera: Camera3D = $Camera3D
@onready var planet_mesh: MeshInstance3D = $IcePlanet3D
@onready var orbs_ring: Node3D = $ElementalOrbs
@onready var bg_revived: TextureRect = $UI/BgRevived
@onready var seed_rect: TextureRect = $UI/SeedOrbRect
@onready var epilogue_label: RichTextLabel = $UI/BannerPanel/VBox/EpilogueLabel
@onready var banner_panel: PanelContainer = $UI/BannerPanel
@onready var finish_btn: Button = $UI/BannerPanel/VBox/FinishBtn

var _shader_mat: ShaderMaterial
var _epilogue_stage: int = 0


func _ready() -> void:
	AudioManager.play_bgm("space")
	_shader_mat = ShaderMaterial.new()
	const REVIVE_SHADER_PATH := "res://shaders/planet_revive.gdshader"
	if ResourceLoader.exists(REVIVE_SHADER_PATH):
		var sh := load(REVIVE_SHADER_PATH) as Shader
		if sh != null:
			_shader_mat.shader = sh
	_shader_mat.set_shader_parameter("life_progress", 0.0)
	planet_mesh.material_override = _shader_mat

	var orb_colors := {
		"OrbKim": Color(1.0, 0.84, 0.30),
		"OrbMoc": Color(0.32, 0.94, 0.48),
		"OrbThuy": Color(0.30, 0.88, 1.0),
		"OrbHoa": Color(1.0, 0.44, 0.16),
		"OrbTho": Color(0.95, 0.72, 0.36),
	}
	for orb_name in orb_colors.keys():
		var orb := orbs_ring.get_node_or_null(orb_name) as MeshInstance3D
		if orb != null:
			var omat := StandardMaterial3D.new()
			omat.albedo_color = orb_colors[orb_name]
			omat.emission_enabled = true
			omat.emission = orb_colors[orb_name]
			omat.emission_energy_multiplier = 2.2
			orb.material_override = omat

	bg_revived.modulate.a = 0.0
	finish_btn.visible = false
	_epilogue_stage = 1
	epilogue_label.text = tr("UI_ENDING_EPILOGUE_1")
	epilogue_label.visible_ratio = 0.0

	_apply_safe_area()
	get_viewport().size_changed.connect(_apply_safe_area)
	_run_revive_sequence()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		if _epilogue_stage == 1:
			epilogue_label.text = tr("UI_ENDING_EPILOGUE_1")
		elif _epilogue_stage == 2:
			epilogue_label.text = tr("UI_ENDING_EPILOGUE_2")
		_apply_safe_area()


func _process(delta: float) -> void:
	planet_mesh.rotate_y(delta * 0.35)
	orbs_ring.rotate_y(delta * 1.8)
	orbs_ring.rotate_z(delta * 0.6)


func _run_revive_sequence() -> void:
	AudioManager.play_sfx("revive", 1.0, -2.0)

	# Step 1: Typewriter opening + radial shader wave transforms Ice Planet -> Lush Green Life
	var tw := create_tween()
	tw.tween_property(epilogue_label, "visible_ratio", 1.0, 2.0)
	tw.parallel().tween_method(func(v: float):
		_shader_mat.set_shader_parameter("life_progress", v),
		0.0, 1.15, 3.6
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(seed_rect, "scale", Vector2(1.22, 1.22), 2.5).set_trans(Tween.TRANS_SINE)

	await tw.finished
	if not is_inside_tree():
		return

	# Step 2: Cross-fade to radiant golden sunrise revived Ice Planet panorama
	AudioManager.play_sfx("win", 1.0, -2.0)
	var tw2 := create_tween()
	tw2.tween_property(bg_revived, "modulate:a", 1.0, 1.4).set_trans(Tween.TRANS_SINE)
	await tw2.finished
	if not is_inside_tree():
		return

	_epilogue_stage = 2
	epilogue_label.text = tr("UI_ENDING_EPILOGUE_2")
	epilogue_label.visible_ratio = 0.0
	var tw3 := create_tween()
	tw3.tween_property(epilogue_label, "visible_ratio", 1.0, 2.2)
	await tw3.finished
	if not is_inside_tree():
		return
	finish_btn.visible = true


func _on_finish_btn_pressed() -> void:
	SceneTransition.change_scene("res://scenes/map/planet_map_3d.tscn")


func _apply_safe_area() -> void:
	var vp_size := get_viewport().get_visible_rect().size
	var aspect := vp_size.x / maxf(1.0, vp_size.y)
	var tan_half_v := tan(deg_to_rad(camera.fov * 0.5))
	# Keep reviving 3D planet + orbiting orbs (radius ~2.6) fully inside viewport on all ratios
	var dist_z := maxf(9.2, (2.65 / 0.86) / maxf(0.05, tan_half_v * aspect))
	camera.position = Vector3(0.0, 0.5, dist_z)

	var safe := DisplayServer.get_display_safe_area()
	var win_size := DisplayServer.window_get_size()
	var ending_ribbon := $UI/EndingRibbon as TextureRect
	var ending_title := $UI/EndingRibbon/EndingTitle as Label
	if win_size.y > 0:
		var scale_y := vp_size.y / float(win_size.y)
		var top_pad := maxf(48.0, float(safe.position.y) * scale_y + 20.0)
		var bottom_inset := maxf(0.0, float(win_size.y - (safe.position.y + safe.size.y))) * scale_y
		var vp_w := vp_size.x
		var side_pad := maxf(36.0, (vp_w - ResponsiveUI.MAX_TABLET_CONTENT_WIDTH) * 0.5)
		var ribbon_half_w := minf(440.0, (vp_w - side_pad * 2.0) * 0.5)
		ending_ribbon.offset_top = top_pad
		ending_ribbon.offset_bottom = top_pad + 216.0
		ending_ribbon.offset_left = -ribbon_half_w
		ending_ribbon.offset_right = ribbon_half_w
		banner_panel.offset_left = side_pad
		banner_panel.offset_right = -side_pad
		banner_panel.offset_bottom = -(64.0 + bottom_inset)
		banner_panel.offset_top = -(340.0 + bottom_inset)
	ResponsiveUI.apply_adaptive_text_rules($UI, get_viewport())
	ResponsiveUI.fit_label_in_ribbon(
		ending_ribbon,
		ending_title,
		[0.10, 0.24, 0.90, 0.76],
		48,
		24,
		Vector2(ending_ribbon.offset_right - ending_ribbon.offset_left, ending_ribbon.offset_bottom - ending_ribbon.offset_top)
	)
