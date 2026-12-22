extends MultiMeshInstance2D

## One quad per connected region on the strike line. White key centres and
## black keys occupy alternating half-key slots, with gaps at E/F and B/C.
const SHADER = preload("res://piano_drop/impact_light.gdshader")
const SLOT_COUNT := 150 # 75 white keys in MIDI pitches 0..127.
const MAX_RADIUS := 68.0
const REACH := 5.0
var _slot := PackedInt32Array()
var _lights := PackedColorArray()
var _weights := PackedFloat32Array()
var _previous := PackedColorArray()
var _image := Image.create_empty(SLOT_COUNT, 1, false, Image.FORMAT_RGBAF)
var _texture := ImageTexture.create_from_image(_image)
var _step := 0.0
var _base_radius := 0.0
var _radii := Vector2.ZERO
var _brightness := 1.0


func _init() -> void:
	_slot.resize(128)
	_lights.resize(SLOT_COUNT)
	_weights.resize(SLOT_COUNT)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_2D
	multimesh.use_custom_data = true
	multimesh.use_colors = true
	multimesh.mesh = QuadMesh.new()
	multimesh.instance_count = 128
	multimesh.visible_instance_count = 0
	for i in multimesh.instance_count:
		multimesh.set_instance_transform_2d(i, Transform2D.IDENTITY)
	material = ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("lights", _texture)


func layout(keys: Dictionary, white_width: float, strike: float, area: Vector2) -> void:
	_step = maxf(white_width * 0.5, 0.001)
	_base_radius = minf(MAX_RADIUS, REACH * _step)
	for pitch in keys:
		_slot[pitch] = roundi(keys[pitch].get_center().x / _step)
	multimesh.custom_aabb = AABB(Vector3.ZERO, Vector3(area.x, area.y, 1.0))
	material.set_shader_parameter("strike", strike)
	material.set_shader_parameter("key_step", _step)
	_previous.clear()


func begin_frame(brightness: float, extent: Vector2) -> bool:
	_lights.fill(Color.TRANSPARENT)
	if brightness <= 0.0 or extent.x <= 0.0 or extent.y <= 0.0:
		return false
	var radii := extent * _base_radius
	if radii != _radii:
		# A horizontal resize can join or split regions even on a paused frame.
		if radii.x != _radii.x:
			_previous.clear()
		_radii = radii
		material.set_shader_parameter("radii", radii)
	if _brightness != brightness:
		_brightness = brightness
		material.set_shader_parameter("brightness", brightness)
	_weights.fill(0.0)
	return true


func add_light(pitch: int, tint: Color, power: float) -> void:
	if power <= 0.0:
		return
	var slot := _slot[pitch]
	var current := _lights[slot]
	if current.a == 0.0:
		_lights[slot] = Color(tint, power)
		_weights[slot] = power
		return
	# Repeated strikes share one centre. Crossfade different tracks but
	# never brighten a held note by stacking its own release on top.
	var peak := maxf(current.a, power)
	if Color(current, 1.0) == Color(tint, 1.0):
		_weights[slot] = maxf(_weights[slot], power)
		_lights[slot] = Color(tint, peak)
	else:
		_weights[slot] += power
		_lights[slot] = Color(current.lerp(tint, power / _weights[slot]), peak)


func finish_frame() -> void:
	if _lights == _previous:
		return
	_previous = _lights.duplicate()
	var first := -1
	var last := -1
	var mixed := false
	var count := 0
	var needs_texture := false
	for slot in SLOT_COUNT:
		if _lights[slot].a <= 0.0:
			continue
		if first >= 0 and (slot - last) * _step >= _radii.x * 2.0:
			_region(count, first, last, mixed)
			count += 1
			first = -1
		if first < 0:
			first = slot
			mixed = false
		else:
			needs_texture = true
			mixed = mixed or Color(_lights[first], 1.0) != Color(_lights[slot], 1.0)
		last = slot
	if first >= 0:
		_region(count, first, last, mixed)
		count += 1
	if needs_texture:
		_image.set_data(SLOT_COUNT, 1, false, Image.FORMAT_RGBAF, _lights.to_byte_array())
		_texture.update(_image)
	multimesh.visible_instance_count = count
	visible = count > 0


func _region(index: int, first: int, last: int, mixed: bool) -> void:
	multimesh.set_instance_custom_data(index, Color(first, last, float(mixed), _lights[first].a))
	multimesh.set_instance_color(index, Color(_lights[first], 1.0))
