extends SceneTree

const Flow = preload("res://noise_flow/noise_flow.tscn")
const Song = preload("res://music/song.gd")
const Settings = preload("res://scene_settings.gd")
var flow


func _init() -> void:
	call_deferred("_run")


func _frame(at: float) -> Image:
	flow.time = at
	flow.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


func _light(image: Image) -> Vector3:
	# Spatial center of the emitted light and total brightness above the background.
	var center := Vector2.ZERO
	var total := 0.0
	var background := Color("060718").get_luminance()
	for y in range(0, image.get_height(), 2):
		for x in range(0, image.get_width(), 2):
			var light := image.get_pixel(x, y).get_luminance() - background
			if light > 0.01:
				center += Vector2(x, y) * light
				total += light
	assert(total > 0.0)
	return Vector3(center.x / total, center.y / total, total)


func _check_background() -> void:
	var prefs: Settings = flow.prefs
	var song := Song.new()
	song.notes.append(Song.Note.new(60, 0, 120, 0.0, 0.4))
	song.prepare()
	flow.set_song(song)
	var navy := await _frame(-0.1)
	assert(navy.get_pixel(0, 0).to_html(false) == "060718")
	prefs.background = Color.WHITE
	var white := await _frame(-0.1)
	assert(white.get_pixel(0, 0) == Color.WHITE)
	assert((await _frame(0.5)).get_data() != white.get_data())
	var photo := Image.create_empty(80, 40, false, Image.FORMAT_RGB8)
	photo.fill(Color.GREEN)
	photo.fill_rect(Rect2i(20, 0, 40, 40), Color.BLUE)
	assert(prefs.set_image(false, "", photo, Rect2(0.25, 0, 0.5, 1)))
	var cropped := await _frame(-0.1)
	assert(cropped.get_pixel(0, 0) == Color.BLUE)
	assert(cropped.get_pixel(cropped.get_width() - 1, cropped.get_height() - 1) == Color.BLUE)
	assert((await _frame(0.5)).get_data() != cropped.get_data())
	prefs.background_transparency = 0.5
	var dim := (await _frame(-0.1)).get_pixel(0, 0)
	assert(dim.b > 0.0 and dim.b < 1.0 and dim.r == 0.0 and dim.g == 0.0)
	prefs.background_transparency = 1.0
	assert((await _frame(-0.1)).get_pixel(0, 0) == Color.BLACK)
	prefs.use_photo = false
	prefs.background_transparency = 0.0
	assert((await _frame(-0.1)).get_data() == white.get_data())
	flow.prefs = Settings.new("noise_flow")


func _check_positions() -> void:
	var song := Song.new()
	song.notes.append(Song.Note.new(26, 0, 22, 0.0, 0.4))
	song.notes.append(Song.Note.new(26, 0, 22, 3.0, 3.4))
	song.prepare()
	flow.set_song(song)
	var first := _light(await _frame(0.0))
	var soft_groups: int = flow._batch.visible_instance_count
	var second := _light(await _frame(3.0))
	assert(Vector2(first.x, first.y).distance_to(Vector2(second.x, second.y)) > 100)
	song.notes[0].pitch = 104
	song.notes[0].velocity = 120
	flow.set_song(song)
	var changed := _light(await _frame(0.0))
	assert(flow._batch.visible_instance_count > soft_groups)
	assert(absf(first.x - changed.x) < 30 and absf(first.y - changed.y) < 30)


func _analyze(wav: AudioStream, use_beats: bool) -> void:
	flow.update_audio_level(wav, 0.0, use_beats)
	while flow._level._job:
		await process_frame
		flow.update_audio_level(wav, 0.0, use_beats)


func _particle_count() -> int:
	var count := 0
	for i in flow._batch.visible_instance_count:
		var end := roundi(flow._batch.get_instance_custom_data(i).r)
		count += (end - 1) % flow._group_size + 1
	return count


func _burst_count() -> int:
	var count := 0
	for i in flow._batch.visible_instance_count:
		if flow._batch.get_instance_custom_data(i).r <= flow._group_size:
			count += 1
	return count


func _check_tint(expected: Color) -> void:
	# Compatibility stores half floats, with spacing up to 1/2048 in [0, 1].
	for i in flow._batch.visible_instance_count:
		var actual: Color = flow._batch.get_instance_color(i)
		for channel in 3:
			assert(absf(actual[channel] - expected[channel]) <= 1.0 / 2048.0)


func _check_particle_settings() -> void:
	var prefs: Settings = flow.prefs
	assert(prefs.flow_low_color == prefs.bar_low_color and prefs.flow_high_color == prefs.bar_high_color)
	assert(prefs.flow_palette == PackedColorArray([Color("96caff"), Color("99a1ff"), Color("76e1ca")]))
	for i in 20:
		var slot: int = (flow.FastRandom.word(i) & 0xffffffff) % prefs.flow_palette.size()
		assert(flow._pulse_color(i, 0.3) == prefs.flow_palette[slot])
	var song := Song.new()
	song.notes.append(Song.Note.new(60, 0, 64, 0.0, 0.4))
	song.prepare()
	flow.set_song(song)
	prefs.flow_min_particles = 3
	prefs.flow_max_particles = 19
	prefs.flow_color_mode = Settings.FlowColorMode.GRADIENT
	prefs.flow_low_color = Color.RED
	prefs.flow_high_color = Color.BLUE
	assert(flow._pulse_color(0, 0.0) == Color.RED and flow._pulse_color(6, 1.0) == Color.BLUE)
	var gradient := await _frame(0.75)
	assert(_particle_count() == 11 and flow._batch.visible_instance_count == 2)
	var expected := Color.RED.lerp(Color.BLUE, 64.0 / 127.0)
	_check_tint(expected)
	prefs.flow_color_variation = 1.0
	assert((await _frame(0.75)).get_data() == gradient.get_data())
	# Every strand in this gradient must have zero green, including the heads.
	var bg := gradient.get_pixel(0, 0)
	for y in range(0, gradient.get_height(), 3):
		for x in range(0, gradient.get_width(), 3):
			assert(gradient.get_pixel(x, y).g == bg.g)
	prefs.flow_color_mode = Settings.FlowColorMode.PALETTE
	prefs.flow_palette = PackedColorArray([expected])
	prefs.flow_color_variation = 0.0
	assert((await _frame(0.75)).get_data() == gradient.get_data())
	prefs.flow_color_variation = 0.2
	var varied := (await _frame(0.75)).get_data()
	assert(varied != gradient.get_data() and (await _frame(0.75)).get_data() == varied)
	prefs.flow_min_particles = 1
	prefs.flow_max_particles = 1
	var one := (await _frame(0.75)).get_data()
	assert(_particle_count() == 1)
	prefs.flow_max_particles = 2
	prefs.flow_min_particles = 2
	assert((await _frame(0.75)).get_data() != one and _particle_count() == 2)
	prefs.flow_min_particles = Settings.MAX_FLOW_PARTICLES
	await _frame(0.75)
	assert(_particle_count() == Settings.MAX_FLOW_PARTICLES)
	for seed_index in [0, 2047, 2048, 4095]:
		var groups: int = flow._put_pulse(0, seed_index, 1.0, 1.0, 0.75, Settings.MAX_FLOW_PARTICLES)
		for i in groups:
			var data: Color = flow._batch.get_instance_custom_data(i)
			assert(data.r == mini((i + 1) * flow.GROUP_SIZE, Settings.MAX_FLOW_PARTICLES))
			assert(data.a + flow.SEED_OFFSET == seed_index)
	flow.prefs = Settings.new("noise_flow")


func _check_trail_capacity() -> void:
	var song := Song.new()
	flow.prefs.flow_min_particles = Settings.MAX_FLOW_PARTICLES
	for voices in [12, 24, 49]:
		while song.notes.size() < voices:
			var i := song.notes.size()
			song.notes.append(Song.Note.new(32 + i, i, 127, 0.0, 4.0))
		song.prepare()
		flow.set_song(song)
		var previous := {}
		# The oldest burst is still alive when the next two repeats arrive.
		for at in [0.99, 1.01, 1.99, 2.01]:
			await _frame(at)
			var current := {}
			for i in flow._batch.visible_instance_count:
				var data: Color = flow._batch.get_instance_custom_data(i)
				current[data.a] = data.r
			assert(current.size() == voices * (floori(at) + 1))
			for key in previous:
				assert(current[key] == previous[key])
			assert(_particle_count() <= flow.MAX_PARTICLES)
			if voices == 12:
				assert(_particle_count() == current.size() * Settings.MAX_FLOW_PARTICLES)
			else:
				assert(_particle_count() < current.size() * Settings.MAX_FLOW_PARTICLES)
			previous = current
	for i in 48:
		flow.prefs.muted[i] = true
	await _frame(2.01)
	assert(_particle_count() == 3 * Settings.MAX_FLOW_PARTICLES)
	flow.prefs = Settings.new("noise_flow")


func _check_density_boundary() -> void:
	# An upcoming chord must already be accounted for before we cross the
	# planning boundary, even if the onset is currently the only visible one.
	var song := Song.new()
	song.notes.append(Song.Note.new(60, 0, 127, 11.0, 11.1))
	for i in 120:
		song.notes.append(Song.Note.new(40 + i % 55, 1, 32 if i % 2 else 127, 12.1, 12.2))
	song.notes.append(Song.Note.new(60, 0, 127, 16.0, 16.1))
	song.prepare()
	flow.set_song(song)
	var before := (await _frame(11.9)).get_data()
	var amount := _particle_count()
	assert(amount > 0 and amount < flow.prefs.flow_max_particles)
	await _frame(12.2)
	assert(_burst_count() == 121 and _particle_count() <= flow.MAX_PARTICLES)
	var oldest: Color = flow._batch.get_instance_custom_data(flow._batch.visible_instance_count - 1)
	assert(oldest.r == amount)
	for event in flow._plan.events:
		if event.start == 12.1 and event.intensity < 0.5:
			assert(event.amount > 0 and event.amount < amount)
	await _frame(16.1)
	assert(_particle_count() == flow.prefs.flow_max_particles)
	assert((await _frame(11.9)).get_data() == before)


func _check_glow() -> void:
	# The two simultaneous MIDI notes have velocities of 32 and 108.
	await _frame(0.03)
	var peak: float = flow._shader.get_shader_parameter("glow")
	assert(is_equal_approx(peak, 0.28 + 2.25 * 108.0 / 127.0))
	flow.prefs.muted[1] = true
	await _frame(0.03)
	assert(is_equal_approx(flow._shader.get_shader_parameter("glow"), 0.28 + 2.25 * 32.0 / 127.0))
	flow.prefs.muted.clear()
	flow.prefs.flow_attack_ms = 200
	await _frame(0.03)
	assert(flow._shader.get_shader_parameter("glow") < peak * 0.5)
	flow.prefs.flow_attack_ms = 20
	# Opposite channels must not cancel. Hold MIDI still while moving the audio clock.
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 48000
	wav.stereo = true
	var samples := PackedByteArray()
	samples.resize(4 * wav.mix_rate)
	for i in range(12000, 36000):
		var level := 1100 if i < 24000 else 11000
		samples.encode_s16(4 * i, level)
		samples.encode_s16(4 * i + 2, -level)
	wav.data = samples
	var trail_ms: int = flow.prefs.flow_trail_ms
	flow.prefs.flow_trail_ms = 0
	var original := (await _frame(0.84)).get_data()
	await _analyze(wav, false)
	flow.update_audio_level(wav, -0.1)
	var silent := _light(await _frame(0.84)).z
	flow.update_audio_level(wav, 0.28)
	var quiet := _light(await _frame(0.84)).z
	flow.update_audio_level(wav, 0.53)
	var loud := await _frame(0.84)
	assert(_burst_count() == 2 and not flow._use_beats)
	var mixed: float = flow._shader.get_shader_parameter("glow")
	assert(is_equal_approx(mixed, 0.28 + 2.25 * flow._level.beats.intensities[1]))
	flow.update_audio_level(wav, 0.53, true)
	await _frame(0.28)
	assert(_burst_count() == 1 and flow._shader.get_shader_parameter("glow") == mixed)
	assert(quiet > silent * 1.3 and _light(loud).z > quiet * 1.5)
	flow.update_audio_level(wav, 0.53)
	assert((await _frame(0.84)).get_data() == loud.get_data())
	flow.update_audio_level(wav, 1.2)
	assert(is_equal_approx(_light(await _frame(0.84)).z, silent))
	flow.update_audio_level(wav, 0.53)
	assert((await _frame(0.84)).get_data() == loud.get_data())
	flow.update_audio_level(null, 0.65)
	assert((await _frame(0.84)).get_data() == original)
	flow.prefs.flow_trail_ms = trail_ms
	await _frame(0.84)
	# Drop the head triangles from a copy of the mesh to compare only the trails.
	var original_mesh: Mesh = flow._batch.mesh
	var arrays := original_mesh.surface_get_arrays(0)
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in indices.size():
		if arrays[Mesh.ARRAY_VERTEX][indices[i]].x < 0.0:
			indices[i] = 0
	arrays[Mesh.ARRAY_INDEX] = indices
	var trails := ArrayMesh.new()
	trails.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	flow._batch.mesh = trails
	flow.update_audio_level(wav, 0.53)
	var bright := await _frame(0.84)
	flow.update_audio_level(wav, -0.1)
	var dim := await _frame(0.84)
	assert(_light(bright).z > 0.0 and bright.get_data() == dim.get_data())
	flow._batch.mesh = original_mesh
	flow.update_audio_level(null, 0.0)


func _check_beats(blank: Image) -> void:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 48000
	wav.stereo = true
	var samples := PackedByteArray()
	samples.resize(4 * wav.mix_rate * 6)
	# Two short pulses, a sustained sound and a final pair after a long silence.
	for span in [[200, 240], [700, 740], [1200, 2000], [4200, 4240], [4700, 4740]]:
		var level := 12000
		if span[0] == 700:
			level = 1700
		elif span[0] > 4000:
			level = 300
		for i in range(span[0] * 48, span[1] * 48):
			samples.encode_s16(i * 4, level)
			samples.encode_s16(i * 4 + 2, -level)
	wav.data = samples
	flow.prefs.muted[0] = true
	flow.prefs.muted[1] = true
	await _analyze(wav, true)
	flow.update_audio_level(wav, 0.18, true)
	assert((await _frame(0.18)).get_data() == blank.get_data())
	flow.update_audio_level(wav, 0.22, true)
	assert((await _frame(0.22)).get_data() != blank.get_data())
	var strong: int = flow._batch.visible_instance_count
	assert(strong > 0 and strong * flow.GROUP_SIZE <= Settings.MAX_FLOW_PARTICLES)
	var detector = flow._level.beats
	assert(_particle_count() == roundi(lerpf(24, 96, detector.intensities[0])))
	flow.prefs.flow_min_particles = 13
	flow.prefs.flow_max_particles = 47
	flow.prefs.flow_color_mode = Settings.FlowColorMode.GRADIENT
	await _frame(0.22)
	assert(_particle_count() == roundi(lerpf(13, 47, detector.intensities[0])))
	var tint: Color = flow.prefs.flow_low_color.lerp(flow.prefs.flow_high_color, detector.intensities[0])
	_check_tint(tint)
	flow.prefs.flow_min_particles = 24
	flow.prefs.flow_max_particles = 96
	flow.prefs.flow_color_mode = Settings.FlowColorMode.PALETTE
	flow.prefs.flow_attack_ms = 0
	flow.prefs.flow_release_ms = 0
	flow.update_audio_level(wav, 0.22, true)
	var instant: float = flow._shader.get_shader_parameter("glow")
	flow.prefs.flow_attack_ms = 1000
	flow.update_audio_level(wav, 0.22, true)
	assert(flow._shader.get_shader_parameter("glow") < instant * 0.5)
	flow.prefs.flow_attack_ms = 0
	flow.update_audio_level(wav, 0.28, true)
	assert(is_equal_approx(flow._shader.get_shader_parameter("glow"), 0.28))
	flow.prefs.flow_release_ms = 3000
	flow.update_audio_level(wav, 0.28, true)
	assert(flow._shader.get_shader_parameter("glow") > instant * 0.8)
	assert(flow._level.beats == detector and detector.times.size() == 5)
	flow.prefs.flow_attack_ms = 20
	flow.prefs.flow_release_ms = 200
	for i in 3:
		assert(absf(detector.times[i] - (0.2 + i * 0.5)) <= 0.011)
	flow.prefs.flow_sensitivity = 1.0
	# The detector's minimum gap normally keeps audio below the hardware
	# limit. Use a smaller budget to exercise sharing on real detected peaks.
	var plan := preload("res://noise_flow/burst_plan.gd").new()
	plan.build(0.0, flow.WINDOW, 36, null, detector, flow.prefs)
	assert(plan.events.size() == 5)
	var total := 0
	for i in 3:
		assert(plan.events[i].amount > 0)
		total += plan.events[i].amount
	assert(total <= 36 and plan.events[0].amount > plan.events[1].amount)
	flow.update_audio_level(wav, 0.9, true)
	await _frame(0.9)
	var soft: int = flow._batch.visible_instance_count - strong
	assert(soft > 0 and soft < strong)
	# Refilter the same map while paused. Softer beats must only add bursts.
	flow.update_audio_level(wav, 1.5, true)
	# The long tone still has high RMS, but its onset envelope has ended.
	assert(is_equal_approx(flow._shader.get_shader_parameter("glow"), 0.28))
	flow.prefs.flow_sensitivity = 0.0
	var minimum := (await _frame(1.5)).get_data()
	var count: int = flow._batch.visible_instance_count
	assert(count >= strong)
	var strong_only := count
	for sensitivity in [0.25, 0.5, 0.75, 1.0]:
		flow.prefs.flow_sensitivity = sensitivity
		await _frame(1.5)
		assert(flow._batch.visible_instance_count >= count)
		count = flow._batch.visible_instance_count
	assert(count == strong_only + soft)
	flow.prefs.flow_sensitivity = 0.0
	assert((await _frame(1.5)).get_data() == minimum)
	assert(flow._level.beats == detector and not flow._level._job)
	flow.update_audio_level(wav, 4.1, true)
	assert((await _frame(4.1)).get_data() == blank.get_data())
	flow.update_audio_level(wav, 4.9, true)
	assert((await _frame(4.9)).get_data() != blank.get_data())
	flow.prefs.flow_sensitivity = 0.5
	var pair := (await _frame(4.9)).get_data()
	assert(flow._batch.visible_instance_count > 0 and flow._batch.visible_instance_count < 2 * strong)
	flow.update_audio_level(wav, 4.9, true)
	assert((await _frame(4.9)).get_data() == pair)
	flow.update_audio_level(wav, 5.8, true)
	flow.update_audio_level(wav, 4.9, true)
	assert((await _frame(4.9)).get_data() == pair)
	flow.update_audio_level(null, 0.0)
	flow.update_audio_level(wav, 4.9, true)
	assert(flow._level.beats == detector and not flow._level._job)
	flow.update_audio_level(null, 0.0)
	flow.prefs.muted.clear()


func _check_short_strips() -> void:
	var default_trail: int = flow.prefs.flow_trail_ms
	for length in [0, 125, 700, 1500]:
		flow.prefs.flow_trail_ms = length
		var trimmed := await _frame(1.95)
		var mesh: ArrayMesh = flow._batch.mesh
		var full: ArrayMesh = flow._particle_mesh(flow._group_size, flow.SEGMENTS)
		assert(mesh.surface_get_array_len(0) < full.surface_get_array_len(0))
		flow._batch.mesh = full
		flow._shader.set_shader_parameter("strip_segments", flow.SEGMENTS)
		assert((await _frame(1.95)).get_data() == trimmed.get_data())
		flow._batch.mesh = mesh
		flow._shader.set_shader_parameter("strip_segments", flow._strip)
	flow.prefs.flow_trail_ms = default_trail


func _run() -> void:
	seed(12345)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	flow = Flow.instantiate()
	flow.prefs = Settings.new("noise_flow")
	root.add_child(flow)
	assert(flow._shader.get_shader_parameter("noise_table") == flow.FastRandom.texture())
	await _check_background()
	await _check_positions()
	await _check_particle_settings()
	await _check_trail_capacity()
	await _check_density_boundary()
	var song := Song.new()
	song.notes.append(Song.Note.new(38, 0, 32, 0.0, 0.25))
	song.notes.append(Song.Note.new(90, 1, 108, 0.0, 0.5))
	song.prepare()
	flow.set_song(song)
	var blank := await _frame(-0.1)
	var start := await _frame(0.08)
	assert(start.get_data() != blank.get_data())
	flow.prefs.muted[0] = true
	var solo := await _frame(0.08)
	assert(solo.get_data() != blank.get_data() and solo.get_data() != start.get_data())
	flow.prefs.muted[1] = true
	assert((await _frame(0.08)).get_data() == blank.get_data())
	flow.prefs.muted.clear()
	await _check_glow()
	await _check_beats(blank)
	await _check_short_strips()
	var trails := (await _frame(0.84)).get_data()
	await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().get_data() == trails)
	assert((await _frame(1.25)).get_data() != trails)
	assert((await _frame(0.84)).get_data() == trails)
	flow.prefs.flow_trail_ms = 0
	var heads := (await _frame(0.84)).get_data()
	assert(heads != trails and heads != blank.get_data())
	flow.prefs.flow_noise = 0.0
	var straight := (await _frame(0.84)).get_data()
	assert(straight != heads)
	flow.prefs.flow_speed = 1.75
	assert((await _frame(0.84)).get_data() != straight)
	flow.finish_effects(3.0)
	await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().get_data() == blank.get_data())
	song.notes.append(Song.Note.new(69, 0, 95, 4.0, 50.0))
	song.prepare()
	flow.set_song(song)
	assert((await _frame(48.5)).get_data() != blank.get_data())
	# At 180 notes/s the budget should still include trails older than a second.
	for i in 900:
		var start_time := 52.0 + i / 180.0
		song.notes.append(Song.Note.new(40 + i % 55, 0, 72, start_time, start_time + 0.1))
	song.prepare()
	flow.set_song(song)
	await _frame(55.0)
	var last: int = flow._batch.visible_instance_count - 1
	assert(last > 0 and flow._batch.get_instance_custom_data(last).b > 1.0)
	assert(_burst_count() == 513 and _particle_count() <= flow.MAX_PARTICLES)
	for i in 600:
		song.notes.append(Song.Note.new(40 + i % 55, 0, 72, 49.0, 49.2))
	song.prepare()
	flow.set_song(song)
	await _frame(49.2)
	assert(_burst_count() == 603 and _particle_count() <= flow.MAX_PARTICLES)
	print("Noise Flow checks passed")
	quit()
