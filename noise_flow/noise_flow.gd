extends Control

const Song = preload("res://music/song.gd")
const Settings = preload("res://scene_settings.gd")
const Background = preload("res://effects/background.gd")
const AudioLevel = preload("res://noise_flow/audio_level.gd")
const FastRandom = preload("res://effects/fast_random.gd")
const TRAILS = preload("res://noise_flow/trails.gdshader")
const BurstPlan = preload("res://noise_flow/burst_plan.gd")
const GROUP_SIZE := BurstPlan.GROUP_SIZE
const SEED_OFFSET := (FastRandom.MASK + 1) >> 1
const MAX_GROUPS := 576
const SEGMENTS := 36
const LIFE := 2.4
const STAGGER := 0.45
const WINDOW := LIFE + STAGGER
const MAX_PARTICLES := MAX_GROUPS * GROUP_SIZE

var prefs: Settings
var song: Song
var time := 0.0:
	set(value):
		time = value
		_post_roll = 0.0
var _post_roll := 0.0
var _plan := BurstPlan.new()
var _group_size := GROUP_SIZE
var _strip := -1
var _batch := MultiMesh.new()
var _shader := ShaderMaterial.new()
var _level: AudioLevel
var _use_beats := false
static var _field: ImageTexture
static var _meshes: Dictionary[Vector2i, ArrayMesh] = {}


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	if not _field:
		# Bake the slope once. The shader rotates it 90 degrees to follow contours.
		var noise := FastNoiseLite.new()
		noise.seed = FastRandom.word(0)
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.fractal_type = FastNoiseLite.FRACTAL_NONE
		noise.frequency = 0.018
		var image := noise.get_seamless_image(256, 256)
		image.bump_map_to_normal_map(18.0)
		_field = ImageTexture.create_from_image(image)
	_shader.shader = TRAILS
	_shader.set_shader_parameter("field", _field)
	_shader.set_shader_parameter("noise_table", FastRandom.texture())
	_shader.set_shader_parameter("life", LIFE)
	_shader.set_shader_parameter("stagger", STAGGER)
	_shader.set_shader_parameter("segments", SEGMENTS)
	_shader.set_shader_parameter("seed_offset", SEED_OFFSET)
	_batch.transform_format = MultiMesh.TRANSFORM_2D
	_batch.use_custom_data = true
	_batch.use_colors = true
	_select_mesh(GROUP_SIZE, _strip_length())
	_batch.instance_count = MAX_PARTICLES
	_batch.visible_instance_count = 0
	for i in MAX_PARTICLES:
		_batch.set_instance_transform_2d(i, Transform2D.IDENTITY)
	var trails := MultiMeshInstance2D.new()
	trails.multimesh = _batch
	trails.material = _shader
	add_child(trails)


func _strip_length() -> int:
	if not prefs.flow_trail_ms:
		return 0
	# Keep one extra interval for the fractional step at the moving head.
	# Bucket by six intervals to avoid rebuilding meshes while scrubbing.
	var steps := ceili(prefs.flow_trail_ms * 0.001 * SEGMENTS / LIFE) + 1
	return mini(SEGMENTS, ceili(steps / 6.0) * 6)


func _select_mesh(group_size: int, strip: int) -> void:
	if _group_size == group_size and _strip == strip:
		return
	_group_size = group_size
	_strip = strip
	var key := Vector2i(group_size, strip)
	if not _meshes.has(key):
		_meshes[key] = _particle_mesh(group_size, strip)
	_batch.mesh = _meshes[key]
	_shader.set_shader_parameter("group_size", group_size)
	_shader.set_shader_parameter("strip_segments", strip)


# Each group shares one mesh of strips and individual particle heads.
static func _particle_mesh(group_size: int, strip: int) -> ArrayMesh:
	var vertices := PackedVector2Array()
	var indices := PackedInt32Array()
	for particle in group_size:
		for step in (strip + 1 if strip else 0):
			var base := vertices.size()
			vertices.append(Vector2(step, -1))
			vertices.append(Vector2(step, 1))
			if step < strip:
				indices.append_array(PackedInt32Array([base, base + 1, base + 2, base + 2, base + 1, base + 3]))
		var head := vertices.size()
		for x in [-2, -1]:
			vertices.append(Vector2(x, -1))
			vertices.append(Vector2(x, 1))
		indices.append_array(PackedInt32Array([head, head + 1, head + 2, head + 2, head + 1, head + 3]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func set_song(value: Song) -> void:
	song = value
	time = 0.0
	_plan = BurstPlan.new()
	queue_redraw()


func _exit_tree() -> void:
	if _level:
		_level.close()


func update_audio_level(stream: AudioStream, seconds: float, use_beats := false) -> void:
	use_beats = use_beats and stream != null
	if _level and _level.stream != stream:
		_level.close()
		_level = null
		_shader.set_shader_parameter("audio_glow", false)
		if _use_beats:
			_plan = BurstPlan.new()
		queue_redraw()
	if use_beats != _use_beats:
		_use_beats = use_beats
		_plan = BurstPlan.new()
		_shader.set_shader_parameter("stagger", 0.1 if use_beats else STAGGER)
		queue_redraw()
	if not stream:
		return
	if not _level:
		_level = AudioLevel.new(stream)
		_shader.set_shader_parameter("audio_glow", true)
		queue_redraw()
	if _level.poll() and _use_beats:
		_plan = BurstPlan.new()
		queue_redraw()
	_update_glow(_level.beats.times, _level.beats.intensities, seconds + _post_roll)


func _update_glow(times: PackedFloat64Array, intensities: PackedFloat32Array, seconds: float) -> void:
	var level := AudioLevel.event_level(times, intensities, seconds, prefs.flow_attack_ms, prefs.flow_release_ms)
	_shader.set_shader_parameter("glow", 0.28 + 2.25 * level)


func finish_effects(delta: float) -> void:
	if _post_roll < WINDOW and _batch.visible_instance_count > 0:
		_post_roll += delta
		queue_redraw()


func _draw() -> void:
	Background.draw(self, prefs)
	_shader.set_shader_parameter("background_light", smoothstep(0.25, 0.85, prefs.background_luminance()))
	var now := time + _post_roll
	_shader.set_shader_parameter("area", size)
	_shader.set_shader_parameter("clock", now)
	_shader.set_shader_parameter("speed", prefs.flow_speed)
	_shader.set_shader_parameter("strength", prefs.flow_noise)
	_shader.set_shader_parameter("trail", prefs.flow_trail_ms * 0.001)
	var use_palette := prefs.flow_color_mode == Settings.FlowColorMode.PALETTE
	_shader.set_shader_parameter("color_variation", prefs.flow_color_variation if use_palette else 0.0)
	_batch.custom_aabb = AABB(Vector3.ZERO, Vector3(size.x, size.y, 1))
	_batch.visible_instance_count = _fill_events(now) if song or _use_beats else 0


func _fill_events(now: float) -> int:
	# Audio drives bursts only without a MIDI score, but always drives the
	# heads on its own playback clock when present.
	var beats := _level.beats if _use_beats else null
	if (now < _plan.begin or now >= _plan.end or _plan.muted != prefs.muted
			or _plan.limits != Vector2i(prefs.flow_min_particles, prefs.flow_max_particles)
			or (beats and _plan.sensitivity != prefs.flow_sensitivity)):
		_plan.build(now, WINDOW, MAX_PARTICLES, song, beats, prefs)
	if not _level:
		_update_glow(_plan.times, _plan.intensities, now)

	var first := _plan.times.bsearch(now - WINDOW, false)
	var end := _plan.times.bsearch(now, false)
	# For many small bursts the padding in groups of eight would exceed
	# the vertex budget. Switch meshes without changing any strand IDs.
	var groups := _plan.group_totals[end] - _plan.group_totals[first]
	var group_size := GROUP_SIZE if groups <= MAX_GROUPS else 1
	_select_mesh(group_size, _strip_length())
	var count := 0
	for i in range(end - 1, first - 1, -1):
		var event := _plan.events[i]
		if event.amount:
			var velocity := 0.75 if beats else event.intensity
			count = _put_pulse(count, event.seed_index, event.intensity, velocity,
					now - event.start, event.amount)
	return count


func _pulse_color(seed_index: int, intensity: float) -> Color:
	if prefs.flow_color_mode == Settings.FlowColorMode.GRADIENT:
		return prefs.flow_low_color.lerp(prefs.flow_high_color, intensity)
	var index := (FastRandom.word(seed_index) & 0xffffffff) % prefs.flow_palette.size()
	return prefs.flow_palette[index]


func _put_pulse(count: int, seed_index: int, intensity: float, velocity: float, age: float, amount: int) -> int:
	var groups := ceili(float(amount) / _group_size)
	assert(count + groups <= _batch.instance_count)
	var tint := _pulse_color(seed_index, intensity)
	# Compatibility stores half floats. Center the table index in [-2048, 2047]
	# and store the exclusive particle end separately so both are exact.
	for group in groups:
		var end := mini(amount, (group + 1) * _group_size)
		_batch.set_instance_color(count, tint)
		_batch.set_instance_custom_data(count, Color(end, velocity, age, seed_index - SEED_OFFSET))
		count += 1
	return count
