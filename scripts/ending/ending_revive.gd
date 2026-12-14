extends Node3D

@onready var camera: Camera3D = $Camera3D
@onready var planet_mesh: MeshInstance3D = $IcePlanet3D
@onready var orbs_ring: Node3D = $ElementalOrbs
@onready var bg_frozen: TextureRect = $UI/BgFrozen
@onready var bg_revived: TextureRect = $UI/BgRevived
@onready var revive_flash: ColorRect = $UI/ReviveFlash
@onready var seed_rect: TextureRect = $UI/SeedOrbRect
@onready var koro_rect: TextureRect = $UI/KoroRect
@onready var epilogue_label: RichTextLabel = $UI/BannerPanel/VBox/EpilogueLabel
@onready var banner_panel: PanelContainer = $UI/BannerPanel
@onready var finish_btn: Button = $UI/BannerPanel/VBox/FinishBtn

const BG_WIPE_DURATION_S: float = 3.4
const BG_WIPE_END_PROGRESS: float = 1.08
const TING_LEAD_BEFORE_END_S: float = 1.0
const TING_SECOND_DELAY_S: float = 0.14

var _bg_wipe_mat: ShaderMaterial
var _epilogue_stage: int = 0


func _ready() -> void:
	AdService.hide_banner()
	AudioManager.play_bgm("space")
	# Hide 3D planet behind the full-screen Ice -> Revived backdrop transformation to avoid redundant mobile GPU draws
	planet_mesh.visible = false
	orbs_ring.visible = false
	set_process(false)

	bg_frozen.visible = true
	bg_frozen.modulate = Color(1.0, 1.0, 1.0, 1.0)
	bg_revived.visible = true
	bg_revived.modulate = Color(1.0, 1.0, 1.0, 1.0)
	_bg_wipe_mat = bg_revived.material as ShaderMaterial
	if _bg_wipe_mat != null:
		_bg_wipe_mat.set_shader_parameter("progress", 0.0)
	revive_flash.color = Color(0.92, 1.0, 0.84, 0.0)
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


func _run_revive_sequence() -> void:
	# Step 1: Start on frozen Ice Planet backdrop; typewriter opens & Seed of Life pulses brightly
	if bg_frozen != null:
		bg_frozen.pivot_offset = bg_frozen.size * 0.5
		bg_frozen.scale = Vector2(1.04, 1.04)
	if bg_revived != null:
		bg_revived.pivot_offset = bg_revived.size * 0.5
		bg_revived.scale = Vector2(1.04, 1.04)

	var intro_tw := create_tween().set_parallel(true)
	intro_tw.tween_property(epilogue_label, "visible_ratio", 1.0, 1.9)
	intro_tw.tween_property(seed_rect, "scale", Vector2(1.26, 1.26), 1.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if bg_frozen != null:
		intro_tw.tween_property(bg_frozen, "scale", Vector2(1.01, 1.01), 1.9).set_trans(Tween.TRANS_SINE)
	await get_tree().create_timer(1.9).timeout
	if not is_inside_tree():
		return

	# Step 2: Radiant emerald-gold Wave of Life sweeps outward from the Seed, transforming Ice backdrop -> Revived Ending backdrop
	AudioManager.play_sfx("revive", 1.0, -2.0)
	var flash_tw := create_tween()
	flash_tw.tween_property(revive_flash, "color:a", 0.42, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	flash_tw.tween_property(revive_flash, "color:a", 0.0, 0.90).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	var wipe_tw := create_tween().set_parallel(true)
	if _bg_wipe_mat != null:
		wipe_tw.tween_method(func(v: float):
			_bg_wipe_mat.set_shader_parameter("progress", v),
			0.0, BG_WIPE_END_PROGRESS, BG_WIPE_DURATION_S
		).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:
		bg_revived.modulate.a = 0.0
		wipe_tw.tween_property(bg_revived, "modulate:a", 1.0, BG_WIPE_DURATION_S).set_trans(Tween.TRANS_SINE)
	if bg_revived != null:
		wipe_tw.tween_property(bg_revived, "scale", Vector2.ONE, BG_WIPE_DURATION_S).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	wipe_tw.tween_property(seed_rect, "scale", Vector2(1.08, 1.08), BG_WIPE_DURATION_S - TING_LEAD_BEFORE_END_S).set_trans(Tween.TRANS_SINE)

	# Fire crisp "ting ting" chime 1.0s before the wipe finishes and dissolve the Seed into the revived planet
	var chime_tw := create_tween()
	chime_tw.tween_interval(maxf(0.0, BG_WIPE_DURATION_S - TING_LEAD_BEFORE_END_S))
	chime_tw.tween_callback(func():
		if is_inside_tree():
			AudioManager.play_sfx("star", 1.06, -1.0)
			AudioManager.play_sfx("win", 1.0, -2.5)
			if seed_rect != null:
				var seed_out := create_tween().set_parallel(true)
				seed_out.tween_property(seed_rect, "scale", Vector2(1.36, 1.36), 0.72).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
				seed_out.tween_property(seed_rect, "modulate:a", 0.0, 0.72).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
				seed_out.chain().tween_callback(func():
					if is_inside_tree() and seed_rect != null:
						seed_rect.visible = false
				)
	)
	chime_tw.tween_interval(TING_SECOND_DELAY_S)
	chime_tw.tween_callback(func():
		if is_inside_tree():
			AudioManager.play_sfx("star", 1.32, -1.0)
	)

	await get_tree().create_timer(BG_WIPE_DURATION_S).timeout
	if not is_inside_tree():
		return
	if bg_frozen != null:
		bg_frozen.visible = false
	if bg_revived != null:
		bg_revived.material = null
	_bg_wipe_mat = null
	if seed_rect != null:
		seed_rect.visible = false

	_epilogue_stage = 2
	epilogue_label.text = tr("UI_ENDING_EPILOGUE_2")
	epilogue_label.visible_ratio = 0.0
	var tw3 := create_tween()
	tw3.tween_property(epilogue_label, "visible_ratio", 1.0, 2.0)
	await get_tree().create_timer(2.0).timeout
	if not is_inside_tree():
		return
	finish_btn.visible = true
	var btn_sz := finish_btn.size if finish_btn.size.x > 0.0 else finish_btn.get_combined_minimum_size()
	finish_btn.pivot_offset = btn_sz * 0.5
	finish_btn.scale = Vector2(0.86, 0.86)
	finish_btn.modulate.a = 0.0
	var btn_tw := create_tween().set_parallel(true)
	btn_tw.tween_property(finish_btn, "scale", Vector2.ONE, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	btn_tw.tween_property(finish_btn, "modulate:a", 1.0, 0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _on_finish_btn_pressed() -> void:
	SceneTransition.change_scene("res://scenes/map/planet_map_3d.tscn")


func _apply_safe_area() -> void:
	var vp_size := get_viewport().get_visible_rect().size
	var aspect := vp_size.x / maxf(1.0, vp_size.y)
	if bg_frozen != null:
		bg_frozen.pivot_offset = vp_size * 0.5
	if bg_revived != null:
		bg_revived.pivot_offset = vp_size * 0.5
	if _bg_wipe_mat != null:
		_bg_wipe_mat.set_shader_parameter("aspect_ratio", aspect)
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

		# Position Koro directly above BannerPanel and SeedOrb centered in the upper stage across all aspect ratios
		var banner_top_y := vp_size.y - (340.0 + bottom_inset)
		var ribbon_bottom_y := top_pad + 216.0
		var koro_h := 560.0
		var koro_top_y := maxf(ribbon_bottom_y + 220.0, banner_top_y - koro_h + 30.0)
		koro_rect.anchor_top = 0.0
		koro_rect.anchor_bottom = 0.0
		koro_rect.offset_top = koro_top_y
		koro_rect.offset_bottom = koro_top_y + koro_h

		var seed_h := 240.0
		var seed_center_y := lerpf(ribbon_bottom_y, koro_top_y, 0.52)
		seed_rect.anchor_top = 0.0
		seed_rect.anchor_bottom = 0.0
		seed_rect.offset_top = seed_center_y - seed_h * 0.5
		seed_rect.offset_bottom = seed_center_y + seed_h * 0.5
		if _bg_wipe_mat != null and vp_size.x > 10.0 and vp_size.y > 10.0:
			_bg_wipe_mat.set_shader_parameter("origin", Vector2(
				0.5,
				clampf(seed_center_y / vp_size.y, 0.1, 0.9)
			))
	elif _bg_wipe_mat != null and seed_rect != null and vp_size.x > 10.0 and vp_size.y > 10.0:
		var seed_center := seed_rect.get_global_rect().get_center()
		_bg_wipe_mat.set_shader_parameter("origin", Vector2(
			clampf(seed_center.x / vp_size.x, 0.1, 0.9),
			clampf(seed_center.y / vp_size.y, 0.1, 0.9)
		))
	ResponsiveUI.apply_adaptive_text_rules($UI, get_viewport())
	ResponsiveUI.fit_label_in_ribbon(
		ending_ribbon,
		ending_title,
		[0.10, 0.24, 0.90, 0.76],
		48,
		24,
		Vector2(ending_ribbon.offset_right - ending_ribbon.offset_left, ending_ribbon.offset_bottom - ending_ribbon.offset_top)
	)
