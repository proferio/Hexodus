class_name CameraController
extends Camera2D

signal board_tapped(world_pos: Vector2)
signal board_long_pressed(world_pos: Vector2)
signal board_long_press_released()
signal zoom_changed(new_zoom: float)
signal camera_moved()

const MIN_ZOOM := 0.32
const MAX_ZOOM := 2.4
const DRAG_THRESHOLD := 12.0
const LONG_PRESS_SECONDS := 0.32

var _dragging := false
var _panning := false
var _pinch_active := false
var _press_hold_time := 0.0
var _long_press_fired := false
var _press_screen_pos := Vector2.ZERO
var min_bounds := Vector2(-1200.0, -200.0)
var max_bounds := Vector2(1200.0, 1400.0)
var _touches: Dictionary = {}
var _last_pinch_dist := 0.0

func _process(delta: float) -> void:
	if _dragging and not _panning and not _pinch_active and not _long_press_fired:
		_press_hold_time += delta
		if _press_hold_time >= LONG_PRESS_SECONDS:
			_long_press_fired = true
			board_long_pressed.emit(get_global_mouse_position())

func set_iso_bounds(width: int, height: int, tile_w: float, tile_h: float) -> void:
	min_bounds = Vector2(-height * tile_w * 0.5 - 100.0, -100.0)
	max_bounds = Vector2(width * tile_w * 0.5 + 100.0, (width + height) * tile_h * 0.5 + 120.0)

func zoom_by(factor: float) -> void:
	zoom = (zoom * factor).clamp(Vector2(MIN_ZOOM, MIN_ZOOM), Vector2(MAX_ZOOM, MAX_ZOOM))
	zoom_changed.emit(zoom.x)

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
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			zoom_by(1.12)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			zoom_by(0.89)

	elif event is InputEventMouseMotion and _dragging:
		if _pinch_active:
			return
		if not _panning and (event.position - _press_screen_pos).length() >= DRAG_THRESHOLD:
			_panning = true
			if _long_press_fired:
				_long_press_fired = false
				board_long_press_released.emit()
		if _panning:
			position = (position - event.relative / zoom).clamp(min_bounds, max_bounds)
			camera_moved.emit()
