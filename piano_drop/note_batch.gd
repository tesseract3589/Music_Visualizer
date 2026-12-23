extends MultiMeshInstance2D

## One quad per note or one group of spark quads per onset. The shader
## advances all instances from the same MIDI clock, including while seeking.
const Settings = preload("res://scene_settings.gd")
const FastRandom = preload("res://effects/fast_random.gd")
const TILE = preload("res://piano_drop/tile.gdshader")
const SPARKS = preload("res://piano_drop/sparks.gdshader")

var _shader := ShaderMaterial.new()
var _style := []
var _spark_count := 0


func _init(sparks := false) -> void:
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_2D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	_shader.shader = SPARKS if sparks else TILE
	_shader.set_shader_parameter("noise_table", FastRandom.texture())
	if not sparks:
		multimesh.mesh = QuadMesh.new()
		_shader.set_shader_parameter("default_roundness", Settings.DEFAULT_TILE_ROUNDNESS)
	material = _shader


func configure_sparks(prefs: Settings) -> void:
	if prefs.spark_lifetime <= 0.0:
		return
	# Every onset reuses this mesh. Changing the other sliders needs only uniforms.
	if _spark_count != prefs.spark_count:
		_spark_count = prefs.spark_count
		multimesh.mesh = _spark_mesh(_spark_count)
	var style := [prefs.spark_size, prefs.spark_height, prefs.spark_spread, prefs.spark_lifetime_ms,
		prefs.spark_color_mode, prefs.spark_color, prefs.spark_transparency]
	if style == _style:
		return
	_style = style
	_shader.set_shader_parameter("use_custom_color", prefs.spark_color_mode == Settings.EffectColorMode.CUSTOM)
	_shader.set_shader_parameter("custom_color", prefs.spark_color)
	_shader.set_shader_parameter("opacity", 1.0 - prefs.spark_transparency)
	_shader.set_shader_parameter("diameter", float(prefs.spark_size))
	_shader.set_shader_parameter("max_height", float(prefs.spark_height))
	_shader.set_shader_parameter("spread", float(prefs.spark_spread))
	_shader.set_shader_parameter("lifetime", prefs.spark_lifetime)


func _spark_mesh(count: int) -> ArrayMesh:
	var vertices := PackedVector2Array()
	var indices := PackedInt32Array()
	for i in count:
		vertices.append_array(PackedVector2Array([Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]))
		for corner in [0, 1, 2, 0, 2, 3]:
			indices.append(i * 4 + corner)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func reserve(count: int, area: Vector2) -> void:
	# Bounds include the shader's motion, not just the unit quads at the keys.
	multimesh.custom_aabb = AABB(Vector3.ZERO, Vector3(area.x, area.y, 1.0))
	if count > multimesh.instance_count or count * 8 + 256 < multimesh.instance_count:
		multimesh.instance_count = nearest_po2(maxi(16, count))
	multimesh.visible_instance_count = count
	visible = count > 0


func put(index: int, center: Vector2, color: Color, data: Color) -> void:
	multimesh.set_instance_transform_2d(index, Transform2D(0.0, center))
	multimesh.set_instance_color(index, color)
	multimesh.set_instance_custom_data(index, data)


func configure(prefs: Settings, pixels: float) -> void:
	var roundness := prefs.tile_diamond_roundness if prefs.tile_shape == Settings.TileShape.DIAMOND else prefs.tile_rect_roundness
	var style := [pixels, prefs.tile_shape, prefs.tile_tail, prefs.smoke_wavelength, roundness,
		prefs.bolt_spacing, prefs.bolt_variation]
	if _style == style:
		return
	_style = style
	_shader.set_shader_parameter("pixels_per_second", pixels)
	_shader.set_shader_parameter("shape", prefs.tile_shape)
	_shader.set_shader_parameter("tail", prefs.tile_tail)
	_shader.set_shader_parameter("wavelength", float(prefs.smoke_wavelength))
	_shader.set_shader_parameter("spacing", prefs.bolt_spacing)
	_shader.set_shader_parameter("variation", prefs.bolt_variation)
	_shader.set_shader_parameter("roundness", roundness)


func animate(elapsed: float, time: float, prefs: Settings) -> void:
	_shader.set_shader_parameter("elapsed", elapsed)
	if prefs.tile_shape == Settings.TileShape.DROP:
		if prefs.tile_tail == Settings.TileTail.SMOKE:
			_shader.set_shader_parameter("phase", fposmod(time * 1000.0 / prefs.smoke_period_ms, 1.0))
		elif prefs.tile_tail == Settings.TileTail.LIGHTNING:
			var cycles := time * 1000.0 / prefs.bolt_period_ms
			_shader.set_shader_parameter("pattern_tick", FastRandom.bolt_tick(cycles, prefs.bolt_async))


func animate_sparks(elapsed: float) -> void:
	if visible:
		_shader.set_shader_parameter("elapsed", elapsed)
