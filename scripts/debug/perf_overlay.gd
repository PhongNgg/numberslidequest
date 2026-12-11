extends CanvasLayer

## Live Debug Performance HUD (auto-freed in Release builds).
## Hotkeys: F9 = toggle overlay visibility, F10 = print_orphan_nodes() to Output.
## Mobile touch: simultaneous 3-finger tap toggles overlay visibility.

const POLL_INTERVAL: float = 0.25
const TOGGLE_TOUCH_FINGERS: int = 3

var _panel: PanelContainer
var _label: Label
var _elapsed: float = 0.0
var _hud_visible: bool = true
var _active_touches: Dictionary = {}
var _three_finger_latched: bool = false


func _ready() -> void:
	layer = 120
	if not OS.is_debug_build():
		queue_free()
		return

	_panel = PanelContainer.new()
	_panel.name = "PerfPanel"
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.position = Vector2(14.0, 14.0)

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.07, 0.14, 0.78)
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 2
	sb.border_color = Color(0.32, 0.72, 0.96, 0.85)
	sb.corner_radius_top_left = 10
	sb.corner_radius_top_right = 10
	sb.corner_radius_bottom_right = 10
	sb.corner_radius_bottom_left = 10
	sb.content_margin_left = 12.0
	sb.content_margin_top = 8.0
	sb.content_margin_right = 12.0
	sb.content_margin_bottom = 8.0
	_panel.add_theme_stylebox_override("panel", sb)

	_label = Label.new()
	_label.name = "PerfLabel"
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_size_override("font_size", 20)
	_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	_label.add_theme_constant_override("outline_size", 4)
	_panel.add_child(_label)

	add_child(_panel)
	# Default hidden on mobile touch builds until toggled with F9, visible on desktop debug
	_hud_visible = not OS.has_feature("mobile")
	_panel.visible = _hud_visible
	_update_metrics()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		_active_touches.clear()
		_three_finger_latched = false


func _toggle_overlay() -> void:
	_hud_visible = not _hud_visible
	if _panel != null:
		_panel.visible = _hud_visible


func _input(event: InputEvent) -> void:
	if not OS.is_debug_build():
		return
	if event is InputEventScreenTouch:
		var tev := event as InputEventScreenTouch
		if tev.pressed:
			_active_touches[tev.index] = true
			if _active_touches.size() >= TOGGLE_TOUCH_FINGERS and not _three_finger_latched:
				_three_finger_latched = true
				_toggle_overlay()
		else:
			_active_touches.erase(tev.index)
			if _active_touches.is_empty():
				_three_finger_latched = false


func _unhandled_key_input(event: InputEvent) -> void:
	if not OS.is_debug_build():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kev := event as InputEventKey
		if kev.keycode == KEY_F9:
			_toggle_overlay()
		elif kev.keycode == KEY_F10:
			print("[PerfOverlay] Active Orphan Nodes: %d" % int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)))
			print_orphan_nodes()


func _process(delta: float) -> void:
	if _panel == null or not _panel.visible:
		return
	_elapsed += delta
	if _elapsed < POLL_INTERVAL:
		return
	_elapsed = 0.0
	_update_metrics()


func _update_metrics() -> void:
	if _label == null:
		return
	var fps := Performance.get_monitor(Performance.TIME_FPS)
	var cpu_ms := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var draws := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var ram_mb := Performance.get_monitor(Performance.MEMORY_STATIC) / (1024.0 * 1024.0)
	var vram_mb := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / (1024.0 * 1024.0)
	var nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	_label.text = (
		"FPS: %.0f | CPU: %.2f ms\n" % [fps, cpu_ms]
		+ "Draws: %d | Nodes: %d | Orphan: %d\n" % [draws, nodes, orphans]
		+ "RAM: %.1f MB | VRAM: %.1f MB\n" % [ram_mb, vram_mb]
		+ "[F9] Toggle  [F10] Orphans"
	)

	var col := Color(0.42, 0.98, 0.56, 1.0)
	if fps < 50.0 or draws > 200 or orphans > 0:
		col = Color(1.0, 0.36, 0.36, 1.0)
	elif fps < 56.0 or draws > 140 or cpu_ms > 12.0:
		col = Color(1.0, 0.86, 0.34, 1.0)
	_label.add_theme_color_override("font_color", col)
