extends Control

@onready var bg_rect: TextureRect = $BgRect
@onready var story_ribbon: TextureRect = $StoryRibbon
@onready var story_title: Label = $StoryRibbon/StoryTitle
@onready var skip_btn: Button = $SkipBtn
@onready var dialogue_panel: TextureRect = $DialoguePanel
@onready var koro_rect: TextureRect = $KoroRect
@onready var story_label: RichTextLabel = $DialoguePanel/TextVBox/StoryLabel
@onready var continue_hint: Label = $DialoguePanel/TextVBox/ContinueHint

const STORY_LINES: Array[String] = [
	"Hành tinh Băng — quê hương của Koro — đang dần chìm vào giá lạnh vĩnh cửu...",
	"Trên bầu trời sao, 6 hành tinh Ngũ Hành và Trái Đất tỏa sáng nguồn năng lượng sự sống.",
	"Koro quyết định lên đường vượt qua Kim, Mộc, Thủy, Hỏa, Thổ để thu thập đủ 5 chiếc Chìa Khóa Nguyên Tố...",
	"...và tiến tới Trái Đất nhận Quyền Năng Hồi Sinh, mang màu xanh trở lại cho quê hương mình!",
]

var _line_idx: int = 0
var _type_tween: Tween
var _is_typing: bool = false
var _last_visible_chars: int = 0


func _ready() -> void:
	if bool(GameState.progress.get("seen_intro", false)):
		get_tree().call_deferred("change_scene_to_file", "res://scenes/map/planet_map_3d.tscn")
		return
	GameState.progress["seen_intro"] = true
	GameState.save_game()
	AudioManager.play_bgm("space")
	# Gentle Ken Burns motion on background
	var bg_tw := create_tween().set_loops()
	bg_tw.tween_property(bg_rect, "scale", Vector2(1.06, 1.06), 7.0).set_trans(Tween.TRANS_SINE)
	bg_tw.tween_property(bg_rect, "scale", Vector2(1.0, 1.0), 7.0).set_trans(Tween.TRANS_SINE)

	# Koro gentle breathing float
	var k_tw := create_tween().set_loops()
	k_tw.tween_property(koro_rect, "position:y", koro_rect.position.y - 14.0, 1.4).set_trans(Tween.TRANS_SINE)
	k_tw.tween_property(koro_rect, "position:y", koro_rect.position.y, 1.4).set_trans(Tween.TRANS_SINE)

	_apply_safe_area()
	get_viewport().size_changed.connect(_apply_safe_area)
	_play_line(0)


func _play_line(idx: int) -> void:
	_line_idx = idx
	story_label.text = STORY_LINES[idx]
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
		continue_hint.visible = true
	)


func _process(_delta: float) -> void:
	if _is_typing:
		var vc := story_label.visible_characters
		if vc > _last_visible_chars and vc % 3 == 0:
			AudioManager.play_sfx("type", randf_range(0.95, 1.12), -14.0)
		_last_visible_chars = vc


func _gui_input(event: InputEvent) -> void:
	if (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed):
		_advance()


func _advance() -> void:
	if _is_typing:
		if _type_tween and _type_tween.is_running():
			_type_tween.kill()
		story_label.visible_ratio = 1.0
		_is_typing = false
		set_process(false)
		continue_hint.visible = true
		return

	if _line_idx + 1 < STORY_LINES.size():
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
		dialogue_panel.offset_bottom = -(132.0 + bottom_inset)
		dialogue_panel.offset_top = -(542.0 + bottom_inset)
		skip_btn.offset_right = -side_pad
		skip_btn.offset_left = -(side_pad + 300.0)
		skip_btn.offset_bottom = -(40.0 + bottom_inset)
		skip_btn.offset_top = -(114.0 + bottom_inset)
	ResponsiveUI.apply_adaptive_text_rules(self, get_viewport())
	ResponsiveUI.fit_label_in_ribbon(
		story_ribbon,
		story_title,
		[0.10, 0.24, 0.90, 0.76],
		52,
		26,
		Vector2(story_ribbon.offset_right - story_ribbon.offset_left, story_ribbon.offset_bottom - story_ribbon.offset_top)
	)
