extends CanvasLayer

var _rect: ColorRect
var _busy: bool = false


func _ready() -> void:
	layer = 100
	_rect = ColorRect.new()
	_rect.color = Color(0.04, 0.06, 0.12, 0.0)
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rect)


func change_scene(path: String) -> void:
	if _busy:
		return
	_busy = true
	_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	# Start threaded background load immediately if not already requested/loaded
	var initial_status := ResourceLoader.load_threaded_get_status(path)
	var use_threaded := (initial_status == ResourceLoader.THREAD_LOAD_IN_PROGRESS or initial_status == ResourceLoader.THREAD_LOAD_LOADED)
	if initial_status == ResourceLoader.THREAD_LOAD_FAILED:
		push_warning("[SceneTransition] Threaded load failed for %s, falling back to sync load." % path)
	elif initial_status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		use_threaded = (ResourceLoader.load_threaded_request(path, "PackedScene", false) == OK)
	var tw := create_tween()
	tw.tween_property(_rect, "color:a", 1.0, 0.20).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await tw.finished
	if not is_inside_tree():
		_busy = false
		return

	var switched := false
	if use_threaded:
		var status := ResourceLoader.load_threaded_get_status(path)
		while status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
			if not is_inside_tree():
				_busy = false
				return
			status = ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			var packed := ResourceLoader.load_threaded_get(path) as PackedScene
			if packed != null:
				get_tree().change_scene_to_packed(packed)
				switched = true
	if not switched:
		get_tree().change_scene_to_file(path)

	await get_tree().process_frame
	if not is_inside_tree():
		_busy = false
		return
	var tw2 := create_tween()
	tw2.tween_property(_rect, "color:a", 0.0, 0.26).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await tw2.finished
	if not is_inside_tree():
		_busy = false
		return
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_busy = false
