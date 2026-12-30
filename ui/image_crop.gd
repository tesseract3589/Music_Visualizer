extends Control

## Keep the unmodified image and normalized selection local until confirmation.
const Artwork = preload("res://artwork.gd")
const MASK = preload("res://ui/image_crop.gdshader")
const TouchGesture = preload("res://ui/touch_gesture.gd")
signal loaded(success: bool)

var path: String
var circular: bool
var source: Image
var selection := Artwork.FULL
var _texture: ImageTexture
var _mask := ShaderMaterial.new()
var _reader := Thread.new()
var _dragging := false
var _grab := Vector2.ZERO
var _fraction := 1.0
var _touch := TouchGesture.new()


func start(file: String, is_cover: bool, previous: Rect2) -> void:
	path = file
	circular = is_cover
	selection = previous
	mouse_force_pass_scroll_events = false
	_mask.shader = MASK
	_mask.set_shader_parameter("preview", true)
	_mask.set_shader_parameter("circular", circular)
	material = _mask
	get_viewport().size_changed.connect(_fit_selection)
	_touch.started.connect(_grab_at)
	_touch.dragged.connect(_move_to)
	_touch.ended.connect(func(): _dragging = false)
	_touch.pinched.connect(_pinch)
	get_window().focus_exited.connect(_touch.reset)
	if _reader.start(Artwork.read.bind(file)) != OK:
		set_process(false)
		loaded.emit(false)


func _process(_delta: float) -> void:
	if not _reader.is_started() or _reader.is_alive():
		return
	set_process(false)
	source = _reader.wait_to_finish()
	if source:
		_texture = ImageTexture.create_from_image(source)
		if selection.has_area():
			var relative := selection.size / _limit()
			_select(selection.get_center(), minf(relative.x, relative.y))
		else:
			_select(Vector2(0.5, 0.5), 0.86 if circular else 1.0)
		queue_redraw()
	loaded.emit(source != null)


func _exit_tree() -> void:
	if _reader.is_started():
		_reader.wait_to_finish()


func image_rect() -> Rect2:
	var extent := Artwork.fit(size, _texture.get_size().aspect())
	return Rect2((size - extent) * 0.5, extent)


func _limit() -> Vector2:
	var pixels := _texture.get_size()
	return Artwork.fit(pixels, 1.0 if circular else get_viewport_rect().size.aspect()) / pixels


func _fit_selection() -> void:
	if _texture:
		_select(selection.get_center(), _fraction)


func _select(center: Vector2, scale: float) -> void:
	_fraction = clampf(scale, 0.1, 1.0)
	var extent := _limit() * _fraction
	var start := (center - extent * 0.5).clamp(Vector2.ZERO, Vector2.ONE - extent)
	selection = Rect2(start, extent)
	_mask.set_shader_parameter("selection", Vector4(start.x, start.y, extent.x, extent.y))


func _uv(point: Vector2) -> Vector2:
	var rect := image_rect()
	return (point - rect.position) / rect.size


func _inside(uv: Vector2) -> bool:
	if circular:
		return ((uv - selection.get_center()) / selection.size).length_squared() <= 0.25
	return selection.has_point(uv)


func _grab_at(point: Vector2) -> void:
	_dragging = image_rect().has_point(point)
	var uv := _uv(point)
	_grab = uv - selection.get_center() if _inside(uv) else Vector2.ZERO
	_move_to(point)


func _move_to(point: Vector2) -> void:
	if _dragging:
		_select(_uv(point) - _grab, _fraction)


func _pinch(previous: Vector2, center: Vector2, ratio: float) -> void:
	if image_rect().has_point(previous):
		_select(selection.get_center() + _uv(center) - _uv(previous), _fraction * ratio)


func _gui_input(event: InputEvent) -> void:
	if not _texture or _touch.handle(event) or not event is InputEventMouse:
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_grab_at(event.position)
			else:
				_dragging = false
		elif event.pressed and image_rect().has_point(event.position) and event.button_index in [
				MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var step := -1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1
			var factor: float = event.factor if event.factor > 0 else 1.0
			_select(selection.get_center(), _fraction * pow(1.1, step * factor))
			accept_event()
	elif event is InputEventMouseMotion:
		_move_to(event.position)
	mouse_default_cursor_shape = CURSOR_MOVE if _dragging or _inside(_uv(event.position)) else CURSOR_ARROW


func _draw() -> void:
	if _texture:
		draw_texture_rect(_texture, image_rect(), false)
