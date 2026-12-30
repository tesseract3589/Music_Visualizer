extends Control

signal changed

const SceneSettings = preload("res://scene_settings.gd")
const HANDLE := 10.0
const LABEL_SPACE := 40.0
const WHEEL_STEP := 1.1
const TOUCH_HANDLE := 22.0
const TouchGesture = preload("res://ui/touch_gesture.gd")

var prefs: SceneSettings
var _touch := TouchGesture.new()
var _dragging := false
var _outline := false
var _start: Vector2
var _original: Rect2
var _edge := Vector2.ZERO


func _ready() -> void:
	_touch.started.connect(_begin_drag.bind(TOUCH_HANDLE))
	_touch.dragged.connect(func(point: Vector2):
		if _dragging:
			_drag(point - _start)
	)
	_touch.pinched.connect(zoom)
	_touch.ended.connect(func():
		_dragging = false
		_highlight(false)
	)
	mouse_exited.connect(func():
		if not _dragging:
			_highlight(false)
	)
	visibility_changed.connect(_touch.reset)
	get_window().focus_exited.connect(_touch.reset)


func bounds() -> Rect2:
	var extent := size * Vector2(prefs.display_width, prefs.display_height)
	return Rect2(size * prefs.display_origin(), extent)


func _gui_input(event: InputEvent) -> void:
	if _touch.handle(event):
		return
	if event is InputEventMouseButton and zoom_with_wheel(event):
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = false
		if event.pressed:
			_begin_drag(event.position, HANDLE)
		else:
			_hover(event.position)
	elif event is InputEventMouseMotion:
		if _dragging and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_drag(event.position - _start)
		else:
			_dragging = false
			_hover(event.position)


func _begin_drag(point: Vector2, handle: float) -> void:
	_hover(point, handle)
	if bounds().grow(handle).has_point(point):
		_dragging = true
		_start = point
		_original = bounds()
		_highlight(true)


func zoom_with_wheel(event: InputEventMouseButton) -> bool:
	if not event.pressed or _dragging or not is_visible_in_tree():
		return false
	if event.button_index not in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		return false
	var steps := event.factor if event.factor > 0 else 1.0
	if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		steps = -steps
	if not zoom(event.position, event.position, pow(WHEEL_STEP, steps)):
		return false
	_hover(event.position)
	return true


func zoom(previous: Vector2, center: Vector2, ratio: float) -> bool:
	var area := bounds()
	if not is_visible_in_tree() or not area.has_point(previous):
		return false
	var extent := (area.size * ratio).clamp(
		size * SceneSettings.MIN_DISPLAY, size * SceneSettings.MAX_DISPLAY)
	if not extent.is_equal_approx(area.size) or center != previous:
		var anchor := (previous - area.position) / area.size
		_apply(Rect2(center - anchor * extent, extent))
	return true


func _hover(point: Vector2, handle := HANDLE) -> void:
	var area := bounds()
	if not area.grow(handle).has_point(point):
		mouse_default_cursor_shape = CURSOR_ARROW
		_highlight(false)
		return
	_edge = Vector2.ZERO
	for axis in 2:
		if absf(point[axis] - area.position[axis]) <= handle:
			_edge[axis] = -1
		elif absf(point[axis] - area.end[axis]) <= handle:
			_edge[axis] = 1
	_highlight(_edge != Vector2.ZERO)
	if _edge.x and _edge.y:
		mouse_default_cursor_shape = CURSOR_FDIAGSIZE if _edge.x == _edge.y else CURSOR_BDIAGSIZE
	elif _edge.x:
		mouse_default_cursor_shape = CURSOR_HSIZE
	elif _edge.y:
		mouse_default_cursor_shape = CURSOR_VSIZE
	else:
		mouse_default_cursor_shape = CURSOR_MOVE


func _drag(delta: Vector2) -> void:
	var area := _original
	if _edge == Vector2.ZERO:
		area.position += delta
	else:
		var first := area.position
		var last := area.end
		for axis in 2:
			var minimum := size[axis] * SceneSettings.MIN_DISPLAY
			var maximum := size[axis] * SceneSettings.MAX_DISPLAY
			if _edge[axis] < 0:
				first[axis] = clampf(first[axis] + delta[axis], last[axis] - maximum, last[axis] - minimum)
			elif _edge[axis] > 0:
				last[axis] = clampf(last[axis] + delta[axis], first[axis] + minimum, first[axis] + maximum)
		area = Rect2(first, last - first)
	_apply(area)


func _apply(area: Rect2) -> void:
	prefs.display_width = area.size.x / size.x
	prefs.display_height = area.size.y / size.y
	prefs.set_display_origin(area.position / size)
	changed.emit()
	queue_redraw()


func _highlight(active: bool) -> void:
	if active != _outline:
		_outline = active
		queue_redraw()


func _draw() -> void:
	if not _outline:
		return
	var area := bounds()
	draw_rect(area, Color(0, 0, 0, 0.28), false, 3.0)
	draw_rect(area, Color(1, 1, 1, 0.7), false, 1.0)
	for x in [0.0, 0.5, 1.0]:
		for y in [0.0, 0.5, 1.0]:
			if x == 0.5 and y == 0.5:
				continue
			var point := area.position + area.size * Vector2(x, y)
			draw_circle(point, 5.0, Color(0, 0, 0, 0.6), true, -1, true)
			draw_circle(point, 3.5, Color.WHITE, true, -1, true)
