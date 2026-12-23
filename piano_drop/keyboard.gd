extends MultiMeshInstance2D

## White keys precede black keys in the same draw call. Only changed colours
## and press depths are uploaded. Octave captions retain their draw commands.
const Settings = preload("res://scene_settings.gd")
const FONT = preload("res://assets/font/GhostyRoundGhost-Regular.ttf")
const SHADER = preload("res://piano_drop/keyboard.gdshader")

const Texts = preload("res://resources/localization.gd")
var formats: Texts.Formats:
	get: return Texts.formats
var _labels := Node2D.new()
var _octaves := true
var _rects := {}
var _pitches: Array[int] = []
var _whites := 0
var _tints := PackedColorArray()
var _presses := PackedColorArray()


func _init() -> void:
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_2D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = QuadMesh.new()
	material = ShaderMaterial.new()
	material.shader = SHADER
	add_child(_labels)
	_labels.draw.connect(_draw_labels)


func layout(keys: Dictionary, black_notes: Array, area: Vector2) -> void:
	_rects = keys
	_pitches.clear()
	for black in [false, true]:
		for pitch in keys:
			if (pitch % 12 in black_notes) == black:
				_pitches.append(pitch)
		if not black:
			_whites = _pitches.size()
	multimesh.instance_count = _pitches.size()
	multimesh.custom_aabb = AABB(Vector3.ZERO, Vector3(area.x, area.y, 1.0))
	_tints.resize(_pitches.size())
	_tints.fill(Color.TRANSPARENT)
	_presses.resize(_pitches.size())
	_presses.fill(Color(-1, 0, 0, 0))
	for i in _pitches.size():
		var rect: Rect2 = keys[_pitches[i]]
		multimesh.set_instance_transform_2d(i, Transform2D(0.0, rect.position))
		if i == 0 or i == _whites:
			material.set_shader_parameter("white_size" if i == 0 else "black_size", rect.size)
	_labels.queue_redraw()


func update_keys(prefs: Settings, hits: Dictionary, depths: Dictionary) -> void:
	var dirty := _octaves != prefs.show_octaves
	_octaves = prefs.show_octaves
	for i in _pitches.size():
		var pitch := _pitches[i]
		var black := i >= _whites
		var color := prefs.key_color(black, hits[pitch].track if hits.has(pitch) else -1)
		var depth: float = depths.get(pitch, 0.0)
		var press := Color(depth, 0, 0, 1 if black else 0)
		if not black and depth > 0:
			if i > 0:
				press.g = maxf(0.0, depth - float(depths.get(_pitches[i - 1], 0.0)))
			if i + 1 < _whites:
				press.b = maxf(0.0, depth - float(depths.get(_pitches[i + 1], 0.0)))
		if _tints[i] != color:
			_tints[i] = color
			multimesh.set_instance_color(i, color)
			dirty = dirty or pitch % 12 == 0
		if _presses[i] != press:
			_presses[i] = press
			multimesh.set_instance_custom_data(i, press)
			dirty = dirty or pitch % 12 == 0
	if dirty:
		_labels.queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_inside_tree():
		_labels.queue_redraw()


func _draw_labels() -> void:
	if not _octaves:
		return
	for i in _whites:
		var pitch := _pitches[i]
		if pitch % 12 == 0:
			var rect: Rect2 = _rects[pitch]
			var caption := formats.octave.format({"number": floori(pitch / 12.0) - 1})
			var ink := Color(0.05, 0.06, 0.08, 0.53) if _tints[i].get_luminance() > 0.35 else Color(1, 1, 1, 0.8)
			_labels.draw_string(FONT, Vector2(rect.position.x, rect.end.y - 16.0 + 3.2 * _presses[i].r),
				caption, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 12, ink)
