extends Control

signal picked(value: Color)

var square_height := 182.0
var _strip: float:
	get: return square_height + 18.0
var color := Color.WHITE
var _hue := 0.0
var _drag := ""
var _white := GradientTexture2D.new()
var _black := GradientTexture2D.new()
var _spectrum := GradientTexture2D.new()


func _ready() -> void:
	custom_minimum_size = Vector2(280, _strip + 24)
	get_window().focus_exited.connect(func(): _drag = "")
	mouse_default_cursor_shape = CURSOR_CROSS
	_white.gradient = Gradient.new()
	_white.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	_black.fill_to = Vector2.DOWN
	_black.gradient = Gradient.new()
	_black.gradient.colors = PackedColorArray([Color(0, 0, 0, 0), Color.BLACK])
	_spectrum.gradient = Gradient.new()
	_spectrum.gradient.offsets = PackedFloat32Array([0, 1.0/6, 2.0/6, 0.5, 4.0/6, 5.0/6, 1])
	var colors := PackedColorArray()
	for i in 7:
		colors.append(Color.from_hsv(i / 6.0, 1, 1))
	_spectrum.gradient.colors = colors


func set_color(value: Color) -> void:
	color = value
	_hue = value.h
	queue_redraw()


func _draw() -> void:
	var square := Rect2(0, 0, size.x, square_height)
	draw_rect(square, Color.from_hsv(_hue, 1, 1))
	draw_texture_rect(_white, square, false)
	draw_texture_rect(_black, square, false)
	draw_texture_rect(_spectrum, Rect2(0, _strip, size.x, 18), false)
	_marker(Vector2(_hue * size.x, _strip + 9), Color.from_hsv(_hue, 1, 1))
	_marker(Vector2(color.s * size.x, (1 - color.v) * square_height), color)


func _marker(position: Vector2, value: Color) -> void:
	draw_circle(position, 9, Color(0, 0, 0, 0.5), true, -1, true)
	draw_circle(position, 8, Color.WHITE, true, -1, true)
	draw_circle(position, 6, value, true, -1, true)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if not event.pressed:
			_drag = ""
			return
		_drag = "square" if event.position.y < square_height + 8 else "hue"
	if not _drag or not event is InputEventMouse:
		return
	var x := clampf(event.position.x / size.x, 0, 1)
	if _drag == "hue":
		_hue = x
		color = Color.from_hsv(_hue, color.s, color.v)
	else:
		var y := clampf(event.position.y / square_height, 0, 1)
		color = Color.from_hsv(_hue, x, 1 - y)
	queue_redraw()
	picked.emit(color)
