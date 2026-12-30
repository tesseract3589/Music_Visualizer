extends RefCounted

## Track only fingers captured by the owning Control. After a pinch, wait for
## both releases so lifting one finger cannot start an unintended drag.
signal started(point: Vector2)
signal tapped
signal dragged(point: Vector2)
signal pinched(previous: Vector2, center: Vector2, ratio: float)
signal ended

var _points: Dictionary[int, Vector2] = {}
var _multi := false
var _start: Vector2


func reset() -> void:
	_points.clear()
	_multi = false
	ended.emit()


func handle(event: InputEvent) -> bool:
	# Godot sends an emulated mouse event before the original touch event.
	if event is InputEventMouse:
		return event.device == InputEvent.DEVICE_ID_EMULATION
	if event is InputEventScreenTouch:
		if event.pressed and not event.canceled:
			_points[event.index] = event.position
			if _points.size() == 1:
				_start = event.position
				started.emit(event.position)
			elif not _multi:
				_multi = true
				ended.emit()
		else:
			var tap: bool = not _multi and not event.canceled and _points.has(event.index) \
				and _start.distance_to(event.position) < 10.0
			_points.erase(event.index)
			if _points.is_empty():
				reset()
			if tap:
				tapped.emit()
		return true
	if event is InputEventScreenDrag and _points.has(event.index):
		var previous := _points[event.index]
		_points[event.index] = event.position
		if not _multi:
			dragged.emit(event.position)
		elif _points.size() == 2:
			var keys := _points.keys()
			var other := _points[keys[1] if keys[0] == event.index else keys[0]]
			var before := previous.distance_to(other)
			var after := other.distance_to(event.position)
			if minf(before, after) > 1.0:
				pinched.emit((previous + other) * 0.5, (event.position + other) * 0.5, after / before)
		return true
	return false
