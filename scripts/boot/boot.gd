extends Control

const INTRO_SCENE := "res://scenes/story/story_intro.tscn"
const MAP_SCENE := "res://scenes/map/planet_map_3d.tscn"

@onready var loading_bar: ProgressBar = $LoadingBar

var _target_scene: String = ""
var _switched: bool = false
var _display_pct: float = 8.0
var _progress_arr: Array = []


func _ready() -> void:
	AdService.hide_banner()
	var seen_intro := bool(GameState.progress.get("seen_intro", false))
	_target_scene = MAP_SCENE if seen_intro else INTRO_SCENE
	loading_bar.value = _display_pct
	var err := ResourceLoader.load_threaded_request(_target_scene, "PackedScene", false)
	if err != OK:
		_switched = true
		call_deferred("_fallback_to_target")


func _fallback_to_target() -> void:
	if is_inside_tree() and not _target_scene.is_empty():
		get_tree().change_scene_to_file(_target_scene)


func _process(delta: float) -> void:
	if _switched or _target_scene.is_empty():
		return

	var status := ResourceLoader.load_threaded_get_status(_target_scene, _progress_arr)
	var target_pct := 100.0 if status == ResourceLoader.THREAD_LOAD_LOADED else clampf(float(_progress_arr[0]) * 100.0 if _progress_arr.size() > 0 else _display_pct, 12.0, 95.0)
	_display_pct = move_toward(_display_pct, target_pct, maxf(180.0, (target_pct - _display_pct) * 12.0) * delta)
	loading_bar.value = _display_pct

	if status == ResourceLoader.THREAD_LOAD_LOADED and _display_pct >= 99.5:
		_switched = true
		loading_bar.value = 100.0
		var packed := ResourceLoader.load_threaded_get(_target_scene) as PackedScene
		if packed != null:
			get_tree().change_scene_to_packed(packed)
		else:
			get_tree().change_scene_to_file(_target_scene)
	elif status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		_switched = true
		get_tree().change_scene_to_file(_target_scene)
