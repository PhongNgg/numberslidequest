extends Control

@onready var bg_rect: TextureRect = $BgRect
@onready var story_ribbon: TextureRect = $StoryRibbon
@onready var story_title: Label = $StoryRibbon/StoryTitle
@onready var skip_btn: Button = $SkipBtn
@onready var dialogue_panel: TextureRect = $DialoguePanel
@onready var koro_rect: TextureRect = $KoroRect
@onready var story_label: RichTextLabel = $DialoguePanel/TextVBox/StoryLabel
@onready var continue_hint: Label = $DialoguePanel/TextVBox/ContinueHint

const STORY_LINE_KEYS: Array[String] = [
	"STORY_LINE_1",
	"STORY_LINE_2",
	"STORY_LINE_3",
	"STORY_LINE_4",
]

var _line_idx: int = 0
var _type_tween: Tween
var _koro_float_tween: Tween
var _hint_fade_tween: Tween
var _is_typing: bool = false
var _last_visible_chars: int = 0


func _ready() -> void:
	AdService.hide_banner()
	if bool(GameState.progress.get("seen_intro", false)):
		get_tree().call_deferred("change_scene_to_file", "res://scenes/map/planet_map_3d.tscn")
		return
	GameState.progress["seen_intro"] = true
	GameState.save_game()
	AudioManager.play_bgm("space")
	# Gentle Ken Burns motion on background (centered pivot)
	bg_rect.pivot_offset = bg_rect.size * 0.5
	var bg_tw := create_tween().set_loops()
	bg_tw.tween_property(bg_rect, "scale", Vector2(1.06, 1.06), 7.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	bg_tw.tween_property(bg_rect, "scale", Vector2(1.0, 1.0), 7.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	_apply_safe_area()
	get_viewport().size_changed.connect(_apply_safe_area)
	_play_line(0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		if _line_idx >= 0 and _line_idx < STORY_LINE_KEYS.size():
			story_label.text = tr(STORY_LINE_KEYS[_line_idx])
		_apply_safe_area()


func _play_line(idx: int) -> void:
	if _hint_fade_tween != null and _hint_fade_tween.is_running():
		_hint_fade_tween.kill()
	_line_idx = idx
	story_label.text = tr(STORY_LINE_KEYS[idx])
	story_label.visible_ratio = 0.0
	_last_visible_chars = 0
	_is_typing = true
	set_process(true)
	continue_hint.visible = false

	var total_chars := maxi(1, story_label.get_total_character_count())
	var duration := maxf(0.35, float(total_chars) / 36.0)
	if _type_tween and _type_tween.is_running():
		_type_tween.kill()
	_type_tween = create_tween()
	_type_tween.tween_property(story_label, "visible_ratio", 1.0, duration)
	_type_tween.finished.connect(func():
		_is_typing = false
		set_process(false)
		continue_hint.modulate.a = 0.0
		continue_hint.visible = true
		if _hint_fade_tween != null and _hint_fade_tween.is_running():
			_hint_fade_tween.kill()
		_hint_fade_tween = create_tween()
		_hint_fade_tween.tween_property(continue_hint, "modulate:a", 1.0, 0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	)


func _process(_delta: float) -> void:
	if _is_typing:
		var vc := story_label.visible_characters
		if vc > _last_visible_chars and vc % 3 == 0:
			AudioManager.play_sfx("type", randf_range(0.95, 1.12), -14.0)
		_last_visible_chars = vc


func _gui_input(event: InputEvent) -> void:
	# Project has emulate_touch_from_mouse=true; only handle InputEventScreenTouch when enabled to prevent double-advance on tap/click
	if event is InputEventScreenTouch and event.pressed:
		accept_event()
		_advance()
	elif not bool(ProjectSettings.get_setting("input_devices/pointing/emulate_touch_from_mouse", false)) \
			and event is InputEventMouseButton \
			and event.button_index == MOUSE_BUTTON_LEFT \
			and event.pressed:
		accept_event()
		_advance()


func _advance() -> void:
	if _hint_fade_tween != null and _hint_fade_tween.is_running():
		_hint_fade_tween.kill()
	if _is_typing:
		if _type_tween and _type_tween.is_running():
			_type_tween.kill()
		story_label.visible_ratio = 1.0
		_is_typing = false
		set_process(false)
		continue_hint.modulate.a = 1.0
		continue_hint.visible = true
		return

	if _line_idx + 1 < STORY_LINE_KEYS.size():
		_play_line(_line_idx + 1)
	else:
		_finish_intro()


func _on_skip_pressed() -> void:
	_finish_intro()


func _finish_intro() -> void:
	GameState.progress["seen_intro"] = true
	GameState.save_game()
	SceneTransition.change_scene("res://scenes/map/planet_map_3d.tscn")


func _apply_safe_area() -> void:
	var vp := get_viewport()
	if vp == null:
		return
	var vp_size := vp.get_visible_rect().size
	bg_rect.pivot_offset = vp_size * 0.5
	var safe := DisplayServer.get_display_safe_area()
	var win_size := DisplayServer.window_get_size()
	if win_size.y > 0:
		var scale_y := vp_size.y / float(win_size.y)
		var top_pad := maxf(32.0, float(safe.position.y) * scale_y + 14.0)
		var bottom_inset := maxf(0.0, float(win_size.y - (safe.position.y + safe.size.y))) * scale_y
		var vp_w := vp_size.x
		var side_pad := maxf(36.0, (vp_w - ResponsiveUI.MAX_TABLET_CONTENT_WIDTH) * 0.5)
		var ribbon_half_w := minf(430.0, (vp_w - side_pad * 2.0) * 0.5)
		story_ribbon.offset_top = top_pad
		story_ribbon.offset_bottom = top_pad + 216.0
		story_ribbon.offset_left = -ribbon_half_w
		story_ribbon.offset_right = ribbon_half_w
		dialogue_panel.offset_left = side_pad
		dialogue_panel.offset_right = -side_pad
		dialogue_panel.offset_bottom = -(140.0 + bottom_inset)
		dialogue_panel.offset_top = -(550.0 + bottom_inset)
		skip_btn.offset_right = -side_pad
		skip_btn.offset_left = -(side_pad + 300.0)
		skip_btn.offset_bottom = -(36.0 + bottom_inset)
		skip_btn.offset_top = -(124.0 + bottom_inset)

		# Anchor Koro cleanly behind DialoguePanel across all phone/tablet aspect ratios (9:16, 20:9, 21:9, 4:3)
		var dlg_top_y := vp_size.y - (550.0 + bottom_inset)
		var koro_h := 680.0
		var koro_bottom_y := dlg_top_y + 82.0
		var koro_top_y := maxf(top_pad + 190.0, koro_bottom_y - koro_h)
		koro_rect.anchor_top = 0.0
		koro_rect.anchor_bottom = 0.0
		koro_rect.offset_top = koro_top_y
		koro_rect.offset_bottom = koro_top_y + koro_h
		if _koro_float_tween != null and _koro_float_tween.is_running():
			_koro_float_tween.kill()
		_koro_float_tween = create_tween().set_loops()
		_koro_float_tween.tween_property(koro_rect, "position:y", koro_top_y - 14.0, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_koro_float_tween.tween_property(koro_rect, "position:y", koro_top_y, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	ResponsiveUI.apply_adaptive_text_rules(self, get_viewport())
	ResponsiveUI.fit_label_in_ribbon(
		story_ribbon,
		story_title,
		[0.10, 0.24, 0.90, 0.76],
		52,
		26,
		Vector2(story_ribbon.offset_right - story_ribbon.offset_left, story_ribbon.offset_bottom - story_ribbon.offset_top)
	)
