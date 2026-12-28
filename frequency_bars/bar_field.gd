extends Control

## The same axis positions the bars, curve, reflections and frequency ticks.
const Settings = preload("res://scene_settings.gd")
const FastRandom = preload("res://effects/fast_random.gd")
const DisplayLayout = preload("res://frequency_bars/display_layout.gd")
const SHADER = preload("res://frequency_bars/bar_field.gdshader")
const CURVE_SHADER = preload("res://frequency_bars/bar_curve.gdshader")
const SCALE_GAP := 6.0
const RADIUS_RATIO := 0.52

var circular := false
var centered := false
var origin := Vector2.ZERO
var radius := 0.0
var cover_radius := 0.0
var direction := 1.0
var available := 0.0
var pitch := 0.0
var bars := ColorRect.new()
var curve := MeshInstance2D.new()
var _shader := ShaderMaterial.new()
var _line := ShaderMaterial.new()
var _segments := 0
var _samples := 0
var _closed := false
var _mirrored := false
var _config := []
var _pattern_tick := 0
var _reflect_on_cover := false
# RGBA on row 0, length, reflection strength and independent curve level on row 1.
var _data := Image.create_empty(Settings.MAX_BARS, 2, false, Image.FORMAT_RGBAF)
var _bands := ImageTexture.create_from_image(_data)


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	bars.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(bars)
	bars.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(curve)
	_shader.shader = SHADER
	_shader.set_shader_parameter("bands", _bands)
	_shader.set_shader_parameter("noise_table", FastRandom.texture())
	_shader.set_shader_parameter("default_roundness", Settings.DEFAULT_RECT_ROUNDNESS)
	bars.material = _shader
	_line.shader = CURVE_SHADER
	_line.set_shader_parameter("bands", _bands)
	curve.material = _line


func set_pattern(cycles: float, staggered: bool) -> void:
	var tick := FastRandom.bolt_tick(cycles, staggered)
	if tick != _pattern_tick:
		_pattern_tick = tick
		_shader.set_shader_parameter("pattern_tick", tick)


func configure(area: Rect2, prefs: Settings) -> void:
	centered = prefs.bars_centered()
	var inner := centered and prefs.show_inner_curve
	var outer := not centered or prefs.show_outer_curve
	curve.visible = prefs.show_curve and (inner or outer) and (prefs.curve_peak_height > 0 or prefs.bar_root > 0)
	var config := [area, prefs.bar_type, prefs.bar_rotation, prefs.bar_inverted, prefs.bar_count,
		prefs.bar_width, prefs.bar_shape, prefs.bar_peak_height, prefs.bar_root, prefs.show_reflection,
		prefs.rect_roundness, prefs.triangle_roundness, prefs.diamond_roundness, prefs.bolt_spacing,
		prefs.bolt_variation, curve.visible, inner, outer, prefs.curve_samples, prefs.cover_size if prefs.cover else 0.0]
	if config == _config:
		return
	_config = config
	_place(area, prefs)
	bars.visible = prefs.bar_width > 0 and (prefs.bar_peak_height > 0 or prefs.bar_root > 0)
	if curve.visible:
		_prepare_curve(prefs.bar_count if circular else prefs.bar_count - 1, prefs.curve_samples, inner and outer)
		RenderingServer.canvas_item_set_custom_rect(curve.get_canvas_item(), true, Rect2(Vector2.ZERO, size))
		_line.set_shader_parameter("origin", origin - position)
		_line.set_shader_parameter("radius", radius)
		_line.set_shader_parameter("direction", direction if outer else -direction)
		_line.set_shader_parameter("count", prefs.bar_count)
		_line.set_shader_parameter("half_step", 0.5 / prefs.curve_samples)
		_line.set_shader_parameter("pitch", pitch)
		_line.set_shader_parameter("half_stroke", clampf(pitch * 0.14, 1.25, 2.5) * 0.5)
	if not bars.visible:
		return
	_shader.set_shader_parameter("extent", size)
	_shader.set_shader_parameter("origin", origin - position)
	_shader.set_shader_parameter("radius", radius)
	_shader.set_shader_parameter("direction", direction)
	_shader.set_shader_parameter("centered", centered)
	_shader.set_shader_parameter("count", prefs.bar_count)
	_shader.set_shader_parameter("thickness", prefs.bar_width)
	_shader.set_shader_parameter("shape", prefs.bar_shape)
	# Centered bars already fill both sides of the axis. Keep only the background glow.
	var reflect := prefs.show_reflection and not centered
	_shader.set_shader_parameter("reflection", reflect)
	_reflect_on_cover = reflect and cover_radius > 0 and direction > 0
	var gap := radius - cover_radius if _reflect_on_cover else 12.0
	_shader.set_shader_parameter("reflection_gap", gap)
	if prefs.bar_shape == Settings.BarShape.LIGHTNING:
		_shader.set_shader_parameter("spacing", prefs.bolt_spacing)
		_shader.set_shader_parameter("variation", prefs.bolt_variation)
	else:
		_shader.set_shader_parameter("roundness", prefs.get(Settings.ROUNDNESS_KEYS[prefs.bar_shape]))


func _place(area: Rect2, prefs: Settings) -> void:
	circular = prefs.bars_circular()
	direction = -1.0 if prefs.bar_inverted and not centered else 1.0
	rotation = deg_to_rad(prefs.bar_rotation % 360) + (PI if circular else 0.0)
	var center := area.get_center()
	cover_radius = 0.0
	if circular:
		origin = center
		var outer := minf(area.size.x, area.size.y) * 0.5
		radius = outer * RADIUS_RATIO
		if prefs.cover:
			cover_radius = radius * prefs.cover_size
		# Keep the far corners inside the display even for ten wide bars.
		available = outer * cos(PI / prefs.bar_count) - radius
		pitch = TAU * radius / prefs.bar_count
		position = origin - Vector2.ONE * outer
		size = Vector2.ONE * outer * 2.0
	else:
		radius = 0.0
		# Fit the rotated axis inside the display. At a quarter turn the
		# local width and height swap, using the full display again.
		var axes := Vector2.from_angle(rotation).abs()
		var local := area.size.lerp(Vector2(area.size.y, area.size.x), axes.y * axes.y)
		var bounds := Vector2(axes.dot(local), axes.dot(Vector2(local.y, local.x)))
		local *= minf(area.size.x / bounds.x, area.size.y / bounds.y)
		area = Rect2(center - local * 0.5, local)
		var margin := minf(DisplayLayout.LABEL_SPACE + SCALE_GAP, area.size.y * 0.5)
		available = maxf(0, area.size.y - margin)
		pitch = area.size.x / prefs.bar_count
		if centered:
			origin = Vector2(area.position.x, center.y)
			position = area.position
			size = area.size
		else:
			origin = area.position + Vector2.DOWN * (margin if prefs.bar_inverted else available)
			# Leave room for long reflections extending past the label strip.
			var extra := maxf(0, available * 0.20 + 12.0 - margin)
			position = area.position - Vector2.DOWN * (extra if prefs.bar_inverted else 0.0)
			size = area.size + Vector2.DOWN * extra
	pivot_offset = center - position


func point(fraction: float, distance: float) -> Vector2:
	if circular:
		return origin + Vector2.UP.rotated(rotation + fraction * TAU) * (radius + direction * distance)
	return get_transform() * (origin - position + Vector2(fraction * size.x, -direction * distance))


func _prepare_curve(segments: int, samples: int, mirrored: bool) -> void:
	if _segments == segments and _samples == samples and _closed == circular and _mirrored == mirrored:
		return
	_closed = circular
	_mirrored = mirrored
	_segments = segments
	_samples = samples
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var strip := curve_strip(segments, samples)
	if circular:
		# Join the normals at the first tip as well as the intermediate tips.
		strip.append(strip[0])
		strip.append(strip[1])
	arrays[Mesh.ARRAY_VERTEX] = strip
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, arrays)
	if mirrored:
		# Encode the opposite strip as -(segment + 1), including segment zero.
		var opposite := Transform2D(Vector2.LEFT, Vector2.DOWN, Vector2.LEFT)
		arrays[Mesh.ARRAY_VERTEX] = opposite * strip
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, arrays)
	curve.mesh = mesh


static func curve_strip(segments: int, samples: int) -> PackedVector2Array:
	# Keep both endpoint normals at each joint so even a two-sample curve
	# maintains its stroke width on steep peaks. The sign selects the side.
	var strip := PackedVector2Array()
	strip.resize(segments * (samples + 1) * 2)
	var index := 0
	for i in segments:
		for j in samples + 1:
			var parameter := 1.0 + float(j) / samples
			strip[index] = Vector2(i, -parameter)
			strip[index + 1] = Vector2(i, parameter)
			index += 2
	return strip


func set_curve(prefs: Settings, heights: Vector2, volume: float) -> void:
	_line.set_shader_parameter("heights", heights * 0.5 if centered else heights)
	_line.set_shader_parameter("low_color", prefs.curve_tint(0.0, volume))
	_line.set_shader_parameter("high_color", prefs.curve_tint(1.0, volume))
	var edge := Color.BLACK if prefs.curve_tint(1.0, 1.0).get_luminance() > 0.4 else Color.WHITE
	_line.set_shader_parameter("edge_color", Color(edge, 0.38))


func set_band(index: int, height: float, color: Color, active_level: float, tip: float) -> void:
	_data.set_pixel(index, 0, color)
	# Keep quiet reflections legible on detailed art, preserving silence and peak opacity.
	var strength := sqrt(active_level) if _reflect_on_cover else active_level
	_data.set_pixel(index, 1, Color(height * 0.5 if centered else height, strength, tip))


func upload() -> void:
	_bands.update(_data)
