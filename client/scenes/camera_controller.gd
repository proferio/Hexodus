class_name CameraController
extends Camera2D

signal board_tapped(world_pos: Vector2)
signal board_right_clicked(world_pos: Vector2)
signal board_long_pressed(world_pos: Vector2)
signal board_long_press_released()
signal zoom_changed(new_zoom: float)
signal camera_moved()

const MIN_ZOOM := 0.32
const MAX_ZOOM := 2.4
const DRAG_THRESHOLD := 12.0
const LONG_PRESS_SECONDS := 0.32
const KEY_PAN_SPEED := 720.0
const EDGE_SCROLL_MARGIN := 18.0
const EDGE_SCROLL_SPEED := 640.0

var edge_scroll_enabled: bool = true
var input_blocked: bool = false
var arrow_pan_blocked: bool = false

var _dragging := false
var _panning := false
var _rmb_dragging := false
var _rmb_panning := false
var _rmb_press_screen_pos := Vector2.ZERO
var _mmb_panning := false
var _pinch_active := false
var _shake_time := 0.0
var _shake_duration := 0.0
var _shake_intensity := 0.0
var _press_hold_time := 0.0
var _long_press_fired := false
var _press_screen_pos := Vector2.ZERO
var min_bounds := Vector2(-1200.0, -200.0)
var max_bounds := Vector2(1200.0, 1400.0)
var _touches: Dictionary = {}
var _last_pinch_dist := 0.0

func shake(intensity: float = 5.0, duration: float = 0.16) -> void:
	if DisplayServer.get_name() == "headless":
		return
	_shake_intensity = maxf(_shake_intensity, intensity)
	_shake_duration = maxf(duration, 0.01)
	_shake_time = _shake_duration

func _process(delta: float) -> void:
	if _shake_time > 0.0:
		_shake_time = maxf(0.0, _shake_time - delta)
		if _shake_time <= 0.0:
			offset = Vector2.ZERO
			_shake_intensity = 0.0
		else:
			var t := _shake_time / maxf(_shake_duration, 0.01)
			var amp := _shake_intensity * t
			offset = Vector2(randf_range(-amp, amp), randf_range(-amp, amp))

	if _dragging and not _panning and not _pinch_active and not _long_press_fired:
		_press_hold_time += delta
		if _press_hold_time >= LONG_PRESS_SECONDS:
			_long_press_fired = true
			board_long_pressed.emit(get_global_mouse_position())

	if input_blocked or OS.get_name() in ["iOS", "Android"] or DisplayServer.get_name() == "headless":
		return
	var win := get_window()
	if win == null or not win.has_focus():
		return

	var pan_dir := Vector2.ZERO
	if not Input.is_key_pressed(KEY_CTRL) and not Input.is_key_pressed(KEY_META) and not Input.is_key_pressed(KEY_ALT):
		if Input.is_key_pressed(KEY_A) or (not arrow_pan_blocked and Input.is_key_pressed(KEY_LEFT)):
			pan_dir.x -= 1.0
		if Input.is_key_pressed(KEY_D) or (not arrow_pan_blocked and Input.is_key_pressed(KEY_RIGHT)):
			pan_dir.x += 1.0
		if Input.is_key_pressed(KEY_W) or (not arrow_pan_blocked and Input.is_key_pressed(KEY_UP)):
			pan_dir.y -= 1.0
		if Input.is_key_pressed(KEY_S) or (not arrow_pan_blocked and Input.is_key_pressed(KEY_DOWN)):
			pan_dir.y += 1.0

	if pan_dir != Vector2.ZERO:
		var boost := 1.7 if Input.is_key_pressed(KEY_SHIFT) else 1.0
		var step := pan_dir.normalized() * (KEY_PAN_SPEED * boost / maxf(zoom.x, 0.25)) * delta
		position = (position + step).clamp(min_bounds, max_bounds)
		camera_moved.emit()
		return

	if edge_scroll_enabled and not _dragging and not _rmb_dragging and not _mmb_panning:
		var vp := get_viewport()
		if vp == null:
			return
		var vrect := vp.get_visible_rect().size
		var mpos := vp.get_mouse_position()
		if mpos.x >= 0.0 and mpos.y >= 0.0 and mpos.x <= vrect.x and mpos.y <= vrect.y:
			var edge_dir := Vector2.ZERO
			if mpos.x <= EDGE_SCROLL_MARGIN:
				edge_dir.x -= 1.0
			elif mpos.x >= vrect.x - EDGE_SCROLL_MARGIN:
				edge_dir.x += 1.0
			if mpos.y <= EDGE_SCROLL_MARGIN:
				edge_dir.y -= 1.0
			elif mpos.y >= vrect.y - EDGE_SCROLL_MARGIN:
				edge_dir.y += 1.0
			if edge_dir != Vector2.ZERO:
				var estep := edge_dir.normalized() * (EDGE_SCROLL_SPEED / maxf(zoom.x, 0.25)) * delta
				position = (position + estep).clamp(min_bounds, max_bounds)
				camera_moved.emit()

func set_iso_bounds(width: int, height: int, tile_w: float, tile_h: float) -> void:
	min_bounds = Vector2(-height * tile_w * 0.5 - 100.0, -100.0)
	max_bounds = Vector2(width * tile_w * 0.5 + 100.0, (width + height) * tile_h * 0.5 + 120.0)

func zoom_by(factor: float) -> void:
	zoom = (zoom * factor).clamp(Vector2(MIN_ZOOM, MIN_ZOOM), Vector2(MAX_ZOOM, MAX_ZOOM))
	zoom_changed.emit(zoom.x)

func zoom_at_screen_pos(factor: float, _screen_pos: Vector2) -> void:
	var before_world := get_global_mouse_position()
	var old_zoom := zoom
	zoom = (zoom * factor).clamp(Vector2(MIN_ZOOM, MIN_ZOOM), Vector2(MAX_ZOOM, MAX_ZOOM))
	if zoom != old_zoom:
		var after_world := get_global_mouse_position()
		position = (position + (before_world - after_world)).clamp(min_bounds, max_bounds)
		zoom_changed.emit(zoom.x)
		camera_moved.emit()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = event.position
			if _touches.size() >= 2:
				_pinch_active = true
				_dragging = false
				_panning = false
				_press_hold_time = 0.0
				if _long_press_fired:
					_long_press_fired = false
					board_long_press_released.emit()
		else:
			_touches.erase(event.index)
			if _touches.is_empty():
				_pinch_active = false
		if _touches.size() < 2:
			_last_pinch_dist = 0.0
		return

	if event is InputEventScreenDrag and _touches.size() >= 2:
		_touches[event.index] = event.position
		var pts := _touches.values()
		var dist: float = (pts[0] - pts[1]).length()
		if _last_pinch_dist > 0.0 and dist > 10.0:
			zoom_by(dist / _last_pinch_dist)
		_last_pinch_dist = dist
		return

	if event is InputEventMagnifyGesture:
		zoom_by(event.factor)
		return

	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if _pinch_active:
				_dragging = false
				_panning = false
				_press_hold_time = 0.0
				return
			if event.pressed:
				_dragging = true
				_panning = false
				_press_hold_time = 0.0
				_long_press_fired = false
				_press_screen_pos = event.position
			else:
				if _long_press_fired:
					board_long_press_released.emit()
				elif _dragging and not _panning:
					board_tapped.emit(get_global_mouse_position())
				_dragging = false
				_panning = false
				_press_hold_time = 0.0
				_long_press_fired = false
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			if event.pressed:
				_rmb_dragging = true
				_rmb_panning = false
				_rmb_press_screen_pos = event.position
			else:
				if _rmb_dragging and not _rmb_panning:
					board_right_clicked.emit(get_global_mouse_position())
				_rmb_dragging = false
				_rmb_panning = false
		elif event.button_index == MOUSE_BUTTON_MIDDLE:
			_mmb_panning = event.pressed
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			zoom_at_screen_pos(1.12, event.position)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			zoom_at_screen_pos(0.89, event.position)

	elif event is InputEventMouseMotion:
		if _mmb_panning:
			position = (position - event.relative / zoom).clamp(min_bounds, max_bounds)
			camera_moved.emit()
			return
		if _rmb_dragging:
			if not _rmb_panning and (event.position - _rmb_press_screen_pos).length() >= DRAG_THRESHOLD:
				_rmb_panning = true
			if _rmb_panning:
				position = (position - event.relative / zoom).clamp(min_bounds, max_bounds)
				camera_moved.emit()
			return
		if not _dragging or _pinch_active:
			return
		if not _panning and (event.position - _press_screen_pos).length() >= DRAG_THRESHOLD:
			_panning = true
			if _long_press_fired:
				_long_press_fired = false
				board_long_press_released.emit()
		if _panning:
			position = (position - event.relative / zoom).clamp(min_bounds, max_bounds)
			camera_moved.emit()
