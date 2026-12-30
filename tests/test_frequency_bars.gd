extends SceneTree

const Main = preload("res://main.tscn")
const Preferences = preload("res://preferences.gd")
const Settings = preload("res://scene_settings.gd")
const Spectrum = preload("res://frequency_bars/spectrum.gd")
const Bars = preload("res://frequency_bars/frequency_bars.gd")
const CONFIG := "res://.godot/test_frequency_bars.cfg"
const WAV := "res://.godot/test_bands.wav"

var app
var bar
var player
var requested := ""


func _init() -> void:
	call_deferred("_run")


func _fixture() -> AudioStreamWAV:
	# Opposite polarities catch accidental cancellation from mixing to mono.
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 48000
	stream.stereo = true
	var data := PackedByteArray()
	data.resize(stream.mix_rate * 4 * 2)
	for i in stream.mix_rate * 2:
		var t := i / float(stream.mix_rate)
		var hz := 80.0 if t < 0.5 else 4400.0
		var gain := 0.5 if t < 1.0 else (0.05 if t < 1.5 else 0.0)
		var sample := roundi(32767 * gain * sin(TAU * hz * t))
		data.encode_s16(i * 4, sample)
		data.encode_s16(i * 4 + 2, -sample)
	stream.data = data
	return stream


func _check_spectrum(stream: AudioStreamWAV) -> void:
	var spectrum := Spectrum.new(stream)
	assert(is_equal_approx(Spectrum.frequency(1.0 / 3), 200.0))
	assert(is_equal_approx(Spectrum.frequency(2.0 / 3), 2000.0))
	for count in [10, 64, 200]:
		for point in [[0.25, 80.0], [0.75, 4400.0]]:
			var values := spectrum.measure(point[0], count)
			assert(values.size() == count)
			var peak := values.find(Array(values).max())
			assert(absi(peak - floori(Spectrum.fraction_at(point[1]) * count)) <= 1)
			assert(values[peak] > 0.8)
		var overall := spectrum.overall
		var loud: float = Array(spectrum.measure(0.75, count)).max()
		var quiet: float = Array(spectrum.measure(1.25, count)).max()
		assert(absf((loud - quiet) * -Spectrum.FLOOR_DB - 20.0) < 0.5)
		assert(absf((overall - spectrum.overall) * -Spectrum.FLOOR_DB - 20.0) < 0.5)
		assert(Array(spectrum.measure(1.75, count)).max() == 0.0 and spectrum.overall == 0.0)


func _start() -> void:
	app = Main.instantiate()
	app.preferences = Preferences.new(CONFIG)
	root.add_child(app)
	bar = app.toolbar
	player = app.playback


func _hover(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	root.push_input(motion, true)
	await create_timer(0.22).timeout
	await process_frame


func _select_bars() -> void:
	await process_frame
	await process_frame
	var picker: Button = bar._scene_picker
	var compact := picker.size.x
	var file_rect: Rect2 = bar._file_button.get_global_rect()
	var play_rect: Rect2 = bar._play.get_global_rect()
	assert(picker.icon == app.scene_types[0].icon)
	assert(picker.icon.resource_path == "res://assets/icons/piano_drop.svg")
	assert(picker.text.is_empty() and picker.tooltip_text.is_empty())
	await _hover(picker.get_global_rect().get_center())
	assert(picker.size.x == compact and picker.text.is_empty())
	assert(bar._file_button.get_global_rect() == file_rect and bar._play.get_global_rect() == play_rect)
	picker.pressed.emit()
	await process_frame
	await process_frame
	var piano := _button(app.scene_types[0].title)
	var bars := _button(app.scene_types[1].title)
	assert(piano.icon == picker.icon and bars.icon == app.scene_types[1].icon)
	assert(bars.icon.resource_path == "res://assets/icons/frequency_bars.svg")
	var menu_width: float = bar._panel.size.x
	await _hover(bars.get_global_rect().get_center())
	assert(picker.size.x == compact and piano.size.x == compact)
	assert(bars.size.x > compact and bar._panel.size.x > menu_width)
	assert(bar._file_button.get_global_rect() == file_rect and bar._play.get_global_rect() == play_rect)
	await _hover(Vector2(400, 300))
	assert(bars.size.x == compact and bar._panel.size.x == menu_width)
	bars.pressed.emit()
	assert(not bar._panel and bar._scene_picker.icon == app.scene_types[1].icon)


func _run() -> void:
	_check_shapes()
	_check_peak_defaults()
	var stream := _fixture()
	_check_spectrum(stream)
	assert(stream.save_to_wav(WAV) == OK)
	assert(ConfigFile.new().save(CONFIG) == OK)
	_start()
	var shared_table: ImageTexture = app.roll._tiles.material.get_shader_parameter("noise_table")
	assert(shared_table and shared_table.get_size() == Vector2(256, 16))
	assert(app.roll._sparks.material.get_shader_parameter("noise_table") == shared_table)
	await _select_bars()
	await process_frame
	assert(app.roll.field.bars.material.get_shader_parameter("noise_table") == shared_table)
	assert(player.audio_only and player.duration == 0 and bar._play.disabled)
	_check_shape_controls()
	bar.open_requested.disconnect(app.open_dialog)
	bar.open_requested.connect(func(kind: String): requested = kind)
	bar._file_button.pressed.emit()
	assert(requested == "audio")
	app._files_dropped(PackedStringArray([WAV]))
	assert(player.duration == stream.get_length() and player.time == 0)
	assert(bar._file_button.text == WAV.get_file())
	bar.show_files()
	assert(not bar._sync_button and not _button(bar.messages.midi_name))
	bar.close_menu()
	player.seek_to(0.75)
	await process_frame
	await process_frame
	assert(app.roll.levels.size() == 64 and app.roll.overall > 0.7)
	_check_settings()
	await _check_layout()
	player.seek_to(1.75)
	await process_frame
	await process_frame
	assert(Array(app.roll.levels).max() == 0 and app.roll.overall == 0.0)
	assert(Array(app.roll.curve_levels).max() == 0 and app.roll.curve_overall == 0.0)
	player.seek_to(0.25)
	player.toggle()
	await create_timer(0.06).timeout
	var area: Rect2 = app.roll.layout.bounds()
	var song = app.roll.song
	var recording = player.stream
	var position: float = player.audio_time
	var voice = player.get_stream_playback()
	app.switch_scene(app.scene_types[1])
	assert(player.playing and player.get_stream_playback() == voice)
	app.switch_scene(app.scene_types[0])
	assert(not player.running and not player.playing)
	assert(app.roll._tiles.material.get_shader_parameter("noise_table") == shared_table)
	assert(app.roll.song == song and not player.audio_only and player.duration > 2.0)
	await create_timer(0.08).timeout
	assert(player.audio_time == position and player.stream == recording)
	player.set_offset(0.1)
	bar._play.pressed.emit()
	assert(player.playing and player.get_stream_playback() != voice)
	voice = null
	position = player.audio_time
	app.switch_scene(app.scene_types[1])
	assert(not player.running and not player.playing)
	await create_timer(0.08).timeout
	assert(player.time == position and player.duration == stream.get_length())
	assert(app.roll.layout.bounds().is_equal_approx(area))
	app.switch_scene(app.scene_types[0])
	assert(is_equal_approx(player.audio_time, position) and not player.running)
	# Switching during a positive offset must also cancel the pending audio start.
	player.seek_to(0.0)
	player.toggle()
	assert(player.running and not player.playing)
	app.switch_scene(app.scene_types[1])
	await create_timer(0.15).timeout
	assert(not player.running and not player.playing and is_zero_approx(player.time))
	app.free()
	_start()
	assert(player.audio_only and not player.running and player.audio_name == WAV.get_file())
	assert(app.roll.layout.bounds().is_equal_approx(area))
	assert(not app.roll.prefs.show_frequencies and not app.roll.prefs.show_reflection)
	assert(app.roll.prefs.bar_count == 200 and app.roll.prefs.bar_root == 0)
	assert(app.roll.prefs.bar_mode == Settings.BarMode.PER_BAR)
	assert(app.roll.prefs.show_curve and app.roll.prefs.curve_samples == 24 and app.roll.prefs.curve_width == 6)
	assert(app.roll.prefs.curve_mode == Settings.BarMode.GLOBAL)
	assert(app.roll.prefs.bar_release_ms == 230 and app.roll.prefs.curve_release_ms == 850)
	assert(app.roll.prefs.bar_peak_height == 0.42 and app.roll.prefs.curve_peak_height == 0.73)
	assert(app.roll.prefs.curve_tint(0.0, 1.0) == Color.YELLOW)
	assert(app.roll.prefs.curve_tint(1.0, 0.0) == Color.RED)
	assert(app.roll.prefs.bar_low_color == Color.RED and app.roll.prefs.bar_high_color == Color.BLUE)
	assert(is_equal_approx(app.roll.prefs.bar_high_transparency, 0.2))
	await _check_end_release()
	bar.show_files()
	bar._detach()
	await process_frame
	await process_frame
	assert(not player.stream and player.duration == 0.0 and not player.running)
	assert(bar._file_button.text == bar.messages.choose_file and app.roll.overall == 0.0)
	app.free()
	await create_timer(0.15).timeout
	print("Frequency bar checks passed")
	quit()


func _check_peak_defaults() -> void:
	var config := ConfigFile.new()
	config.set_value("old", "curve_release_ms", 390)
	var prefs := Settings.new()
	prefs.load_from(config, "old")
	assert(prefs.curve_release_ms == 1000)
	config.set_value("old", "curve_release_ms", 620)
	prefs.load_from(config, "old")
	assert(prefs.curve_release_ms == 620)
	prefs.curve_release_ms = 390
	prefs.save_to(config, "current")
	var restored := Settings.new()
	restored.load_from(config, "current")
	assert(restored.curve_release_ms == 390)
	restored.bar_peak_height = -0.5
	restored.curve_peak_height = 1.5
	assert(restored.bar_peak_height == 0.0 and restored.curve_peak_height == 1.0)


func _check_end_release() -> void:
	var roll: Bars = app.roll
	player.seek_to(1.35)
	await process_frame
	await process_frame
	var paused := roll.levels.duplicate()
	roll.update_audio(player, true, 0.1)
	assert(roll.levels == paused and Array(paused).max() > 0.0)
	player.toggle()
	while player.running:
		await process_frame
	assert(player.time == player.duration and roll._releasing)
	var last_bar: float = Array(roll.levels).max()
	var last_curve: float = Array(roll.curve_levels).max()
	assert(last_curve > last_bar and last_bar > 0.0)
	roll.update_audio(player, true, 0.1)
	assert(is_equal_approx(Array(roll.levels).max(), last_bar * exp(-100.0 / 230)))
	assert(is_equal_approx(Array(roll.curve_levels).max(), last_curve * exp(-100.0 / 850)))
	for i in 80:
		roll.update_audio(player, true, 0.1)
	assert(not roll._releasing and roll.overall == 0.0 and roll.curve_overall == 0.0)
	assert(Array(roll.levels).max() == 0.0 and Array(roll.curve_levels).max() == 0.0)
	player.toggle()
	await process_frame
	await process_frame
	assert(player.running and player.time < 1.0 and Array(roll.levels).max() > 0.0)
	player.toggle()


func _check_shapes() -> void:
	var prefs := Settings.new()
	var field := Bars.BarField.new()
	var area := Rect2(40, 60, 960, 480)
	assert(prefs.bar_type == Settings.BarType.LINEAR and prefs.bar_rotation == 0 and not prefs.bar_inverted)
	assert(prefs.bar_shape == Settings.BarShape.RECTANGLE and prefs.rect_roundness == 0.68)
	prefs.show_curve = true
	for samples: int in [2, 12, 32]:
		for circular in [false, true]:
			prefs.curve_samples = samples
			prefs.bar_type = Settings.BarType.CIRCULAR if circular else Settings.BarType.LINEAR
			field.configure(area, prefs)
			var segments := prefs.bar_count if circular else prefs.bar_count - 1
			var strip := field.curve_strip(segments, samples)
			assert(strip.size() == 2 * segments * (samples + 1))
			for i in segments:
				for j in samples + 1:
					var index := 2 * (i * (samples + 1) + j)
					var t := float(j) / samples
					assert(strip[index].is_equal_approx(Vector2(i, -1.0 - t)))
					assert(strip[index + 1].is_equal_approx(Vector2(i, 1.0 + t)))
			var cached := field.curve.mesh
			field.configure(area, prefs)
			assert(field.curve.mesh == cached)
	var center := area.get_center()
	assert(field.point(0, 0).is_equal_approx(center + Vector2.DOWN * field.radius))
	assert(field.point(0, 20).is_equal_approx(field.point(1, 20)))
	assert(field.point(0, 20).distance_to(center) > field.radius)
	prefs.bar_rotation = 90
	prefs.bar_inverted = true
	field.configure(area, prefs)
	assert(field.point(0, 0).is_equal_approx(center + Vector2.LEFT * field.radius))
	assert(field.point(0.5, 20).distance_to(center) < field.radius)
	var radius := field.radius
	var peak := field.available
	prefs.bar_type = Settings.BarType.CIRCULAR_CENTERED
	field.configure(area, prefs)
	assert(field.circular and field.centered and field.direction == 1)
	assert(field.radius == radius and field.available == peak and field.curve.mesh.get_surface_count() == 2)
	assert(field.point(0, 0).is_equal_approx(center + Vector2.LEFT * radius))
	assert(field.point(0, peak * 0.5).distance_to(center) > radius)
	for angle in [0, 25, 90, 170, 180, 270, 360]:
		prefs.bar_type = Settings.BarType.LINEAR
		prefs.bar_rotation = angle
		field.configure(area, prefs)
		assert(field.direction == -1 and field.curve.mesh.get_surface_count() == 1)
		peak = field.available
		var axis := field.point(1, 0) - field.point(0, 0)
		assert(axis.normalized().is_equal_approx(Vector2.RIGHT.rotated(deg_to_rad(angle))))
		for end in [0, 1]:
			assert(area.grow(0.01).has_point(field.point(end, field.available)))
			assert(area.grow(0.01).has_point(field.point(end, 0)))
		prefs.bar_type = Settings.BarType.LINEAR_CENTERED
		field.configure(area, prefs)
		assert(field.point(0.5, 0).is_equal_approx(center) and field.available == peak)
		assert(field.direction == 1 and field.curve.mesh.get_surface_count() == 2)
		for end in [0, 1]:
			assert(area.grow(0.01).has_point(field.point(end, peak * 0.5)))
			assert(area.grow(0.01).has_point(field.point(end, -peak * 0.5)))
	prefs.bar_width = 0
	field.configure(area, prefs)
	assert(not field.bars.visible and field.curve.visible)
	field.free()


func _check_shape_controls() -> void:
	bar.prefs.expanded.merge({"bars": true, "bar_shape": true, "bar_colors": true})
	bar._set_tab(1)
	var prefs: Settings = bar.prefs
	var roll: Bars = app.roll
	_choose_mode(bar.TIPS.bar_type, bar.captions.circular)
	var rotation: HSlider = _control(bar.TIPS.bar_rotation)
	assert(rotation.min_value == 0 and rotation.max_value == 360 and rotation.step == 1)
	rotation.value = 225
	_button(bar.captions.bar_inverted).button_pressed = true
	assert(prefs.bar_type == Settings.BarType.CIRCULAR and prefs.bar_inverted and prefs.bar_rotation == 225)
	_choose_mode(bar.TIPS.bar_type, bar.captions.linear_centered)
	assert(prefs.bar_type == Settings.BarType.LINEAR_CENTERED and not _has_tip(bar.TIPS.bar_inverted))
	assert(not _has_tip(bar.TIPS.cover_art))
	_category_button("curve").pressed.emit()
	var master := _button(bar.captions.show_curve)
	var inner := _button(bar.captions.show_lower_curve)
	var outer := _button(bar.captions.show_upper_curve)
	assert(inner.tooltip_text == bar.TIPS.show_lower_curve and outer.tooltip_text == bar.TIPS.show_upper_curve)
	assert(not master.button_pressed and not inner.is_visible_in_tree() and not outer.is_visible_in_tree())
	master.button_pressed = true
	assert(inner.is_visible_in_tree() and outer.is_visible_in_tree() and inner.button_pressed and outer.button_pressed)
	inner.button_pressed = false
	assert(not prefs.show_inner_curve and prefs.show_outer_curve)
	_choose_mode(bar.TIPS.bar_type, bar.captions.circular_centered)
	assert(prefs.bar_type == Settings.BarType.CIRCULAR_CENTERED and not _has_tip(bar.TIPS.bar_inverted))
	assert(_has_tip(bar.TIPS.cover_art))
	assert(not _button(bar.captions.show_inner_curve).button_pressed)
	_button(bar.captions.show_outer_curve).button_pressed = false
	assert(not prefs.show_inner_curve and not prefs.show_outer_curve)
	_choose_mode(bar.TIPS.bar_type, bar.captions.circular)
	assert(not _has_tip(bar.TIPS.show_inner_curve) and not _has_tip(bar.TIPS.show_outer_curve))
	assert(_button(bar.captions.bar_inverted).button_pressed and prefs.bar_rotation == 225)
	var width: HSlider = _control(bar.TIPS.bar_width)
	assert(width.min_value == 0 and width.max_value == 100)
	width.value = 0
	assert(prefs.bar_width == 0.0)
	width.value = 100
	assert(prefs.bar_width == 1.0)
	_control(bar.TIPS.bar_roundness).value = 30
	_choose_mode(bar.TIPS.bar_shape, bar.captions.triangle)
	_control(bar.TIPS.bar_roundness).value = 85
	_choose_mode(bar.TIPS.bar_shape, bar.captions.diamond)
	_control(bar.TIPS.bar_roundness).value = 100
	_choose_mode(bar.TIPS.bar_shape, bar.captions.lightning)
	assert(not _has_tip(bar.TIPS.bar_roundness))
	_control(bar.TIPS.bolt_spacing).value = 24
	_control(bar.TIPS.bolt_variation).value = 45
	_control(bar.TIPS.bolt_period_ms).value = 200
	assert(prefs.bolt_spacing == 24 and prefs.bolt_variation == 0.45 and prefs.bolt_period_ms == 200)
	var before := roll.field._pattern_tick
	roll.update_audio(player, true, 0.19)
	assert(roll.field._pattern_tick == before)
	_button(bar.captions.bolt_async).button_pressed = true
	roll.update_audio(player, true, 0.0)
	assert(prefs.bolt_async and roll.field._pattern_tick == before + 7)
	_button(bar.captions.bolt_sync).button_pressed = true
	roll.update_audio(player, true, 0.02)
	assert(not prefs.bolt_async and roll.field._pattern_tick == before + 8)
	_choose_mode(bar.TIPS.bar_shape, bar.captions.rectangle)
	assert(not _has_tip(bar.TIPS.bolt_spacing) and not _has_tip(bar.TIPS.bolt_period_ms))
	assert(not _has_tip(bar.TIPS.bolt_async) and not _has_tip(bar.TIPS.bolt_sync))
	assert(_control(bar.TIPS.bar_roundness).value == 30)
	assert(prefs.triangle_roundness == 0.85 and prefs.diamond_roundness == 1.0)
	bar._reset_scene_settings()
	assert(prefs.show_inner_curve and prefs.show_outer_curve)
	assert(prefs.bar_rotation == 0 and prefs.bar_width == 0.78 and prefs.rect_roundness == 0.68)
	bar.close_menu()


func _category_button(id: String) -> Button:
	for category in bar._scene.categories:
		if category.id == id:
			return _button(category.title)
	assert(false, id)
	return null


func _button(title: String) -> Button:
	for button in bar._panel.find_children("*", "Button", true, false):
		if button.text == title:
			return button
	return null


func _control(tip: String, index := 0) -> Control:
	for item in bar._panel.find_children("*", "Control", true, false):
		if item.tooltip_text == tip:
			if not index:
				return item
			index -= 1
	assert(false, "Missing control " + tip)
	return null


func _check_settings() -> void:
	bar.prefs.expanded.merge({"bars": true, "bar_shape": true, "bar_colors": true})
	bar._set_tab(1)
	var prefs: Settings = bar.prefs
	var count: HSlider = _control(bar.TIPS.bar_count)
	assert(count.min_value == 10 and count.max_value == 200 and count.value == 64 and count.step == 1)
	count.value = 10
	assert(prefs.bar_count == 10)
	count.value = 200
	var length: HSlider = _control(bar.TIPS.bar_root)
	assert(length.value == 6 and length.min_value == 0 and length.max_value == 100)
	var peak: HSlider = _control(bar.TIPS.bar_peak_height)
	assert(peak.min_value == 0 and peak.max_value == 100 and peak.value == 100)
	length.value = 100
	assert(app.roll.bar_height(0, 400) == 100 and app.roll.bar_height(1, 400) == 400)
	peak.value = 50
	assert(app.roll.bar_height(1, 400) == 200 and app.roll.bar_height(0.5, 400) == 150)
	peak.value = 0
	assert(app.roll.bar_height(1, 400) == 100)
	length.value = 0
	assert(app.roll.bar_height(0, 400) == 0 and app.roll.bar_height(1, 400) == 0)
	assert(app.roll.curve_height(1, 400) == 400)
	peak.get_parent().get_child(-1).pressed.emit()
	assert(prefs.bar_peak_height == 1.0)
	peak.value = 42
	var area: Rect2 = app.roll.layout.bounds()
	var scale := _button(bar.captions.show_frequencies)
	assert(scale is CheckBox and scale.button_pressed)
	scale.button_pressed = false
	assert(not prefs.show_frequencies and prefs.show_reflection)
	scale.button_pressed = true
	assert(prefs.show_frequencies)
	scale.button_pressed = false
	_button(bar.captions.show_reflection).button_pressed = false
	assert(area == app.roll.layout.bounds())
	assert(not prefs.show_frequencies and not prefs.show_reflection)
	_control(bar.TIPS.bar_opacity).value = 55
	assert(prefs.bar_tint(0.1, 1.0).is_equal_approx(Color(prefs.bar_color, 0.45)))
	_choose_mode(bar.TIPS.bar_mode, bar.captions.global_color)
	_pick_color(bar.TIPS.bar_low, "#ff0000")
	_pick_color(bar.TIPS.bar_high, "#0000ff")
	_control(bar.TIPS.bar_opacity).value = 80
	_control(bar.TIPS.bar_opacity, 1).value = 20
	var middle := Color(0.5, 0.0, 0.5, 0.5)
	assert(prefs.bar_tint(0.0, 0.5).is_equal_approx(middle))
	assert(prefs.bar_tint(1.0, 0.5).is_equal_approx(middle))
	_choose_mode(bar.TIPS.bar_mode, bar.captions.per_bar)
	assert(prefs.bar_tint(0.0, 0.5).is_equal_approx(Color(1, 0, 0, 0.2)))
	assert(prefs.bar_tint(0.5, 1.0).is_equal_approx(middle))
	assert(prefs.bar_tint(1.0, 0.5).is_equal_approx(Color(0, 0, 1, 0.8)))
	_check_curve_settings()
	_category_button("layout").pressed.emit()
	var width: HSlider = _control(bar.TIPS.display_size)
	var height: HSlider = _control(bar.TIPS.display_size, 1)
	for slider in [width, height]:
		assert(slider.min_value == 10 and slider.max_value == 300)
	width.value = 300
	assert(prefs.display_width == 3.0 and prefs.display_height == 0.68)
	width.value = 60
	height.value = 300
	assert(prefs.display_width == 0.6 and prefs.display_height == 3.0)
	height.value = 68
	_control(bar.TIPS.display_position, 1).value = 55
	assert(prefs.display_y == 0.55)
	bar.close_menu()


func _choose_mode(tip: String, title: String) -> void:
	_control(tip).pressed.emit()
	for option in bar._panel.get_child(-1).find_children("*", "Button", true, false):
		if option.text == title:
			option.pressed.emit()
			return
	assert(false, title)


func _pick_color(tip: String, hex: String) -> void:
	_control(tip).pressed.emit()
	_control(bar.TIPS.hex_color).text_submitted.emit(hex)
	bar.go_back()


func _has_tip(tip: String) -> bool:
	for item in bar._panel.find_children("*", "Control", true, false):
		if item.tooltip_text == tip:
			return true
	return false


func _check_curve_settings() -> void:
	var prefs: Settings = bar.prefs
	_category_button("curve").pressed.emit()
	var check := _button(bar.captions.show_curve)
	assert(check is CheckBox and not check.button_pressed and not prefs.show_curve)
	check.button_pressed = true
	var width: HSlider = _control(bar.TIPS.curve_width)
	assert(width.min_value == 1 and width.max_value == 10 and width.value == 2)
	width.value = 6
	assert(prefs.curve_width == 6)
	var samples: HSlider = _control(bar.TIPS.curve_samples)
	assert(samples.min_value == 2 and samples.max_value == 32 and samples.value == 12)
	samples.value = 24
	assert(prefs.show_curve and prefs.curve_samples == 24)
	var peak: HSlider = _control(bar.TIPS.curve_peak_height)
	assert(peak.min_value == 0 and peak.max_value == 100 and peak.value == 100)
	peak.value = 0
	assert(app.roll.curve_height(1, 400) == 0 and app.roll.bar_height(1, 400) == 168)
	peak.value = 73
	assert(app.roll.curve_height(1, 400) == 292 and app.roll.curve_height(1, 200) == 146)
	var bars: HSlider = _control(bar.TIPS.bar_release_ms)
	var curve: HSlider = _control(bar.TIPS.curve_release_ms)
	assert(bars.value == 130 and curve.value == 1000)
	var roll: Bars = app.roll
	roll._target.fill(1.0)
	roll._reset_levels(1.0)
	roll._target.fill(0.0)
	roll._follow_levels(0.0, 0.13)
	assert(is_equal_approx(roll.levels[0], exp(-1.0)))
	assert(is_equal_approx(roll.curve_levels[0], exp(-0.13)))
	assert(roll.curve_overall > roll.overall)
	curve.value = 0
	roll._follow_levels(0.0, 0.02)
	assert(roll.curve_levels[0] == 0 and roll.levels[0] > 0)
	bars.value = 230
	curve.value = 850

	assert(not _has_tip(bar.TIPS.curve_high_color) and _has_tip(bar.TIPS.bar_high))
	assert(prefs.curve_tint(0.0, 0.0) == Color.BLUE)
	_pick_color(bar.TIPS.curve_color, "#ffffff")
	assert(prefs.curve_tint(0.0, 1.0) == Color.WHITE)
	_control(bar.TIPS.reset_curve_color).pressed.emit()
	assert(prefs.curve_tint(1.0, 0.0) == Color.BLUE)
	_choose_mode(bar.TIPS.curve_mode, bar.captions.per_bar)
	_choose_mode(bar.TIPS.bar_mode, bar.captions.single)
	assert(not _has_tip(bar.TIPS.bar_low) and not _has_tip(bar.TIPS.bar_high))
	assert(_has_tip(bar.TIPS.curve_low_color) and _has_tip(bar.TIPS.curve_high_color))
	assert(prefs.curve_tint(0.5, 0.0).is_equal_approx(Color(0.5, 0, 0.5)))
	_pick_color(bar.TIPS.curve_high_color, "#ffff00")
	_pick_color(bar.TIPS.curve_low_color, "#00ff00")
	assert(prefs.curve_tint(0.5, 0.0).is_equal_approx(Color(0.5, 1, 0)))
	_control(bar.TIPS.reset_curve_color, 1).pressed.emit()
	assert(prefs.curve_tint(1.0, 0.0) == Color.BLUE and prefs.curve_tint(0.0, 1.0) == Color.GREEN)
	_control(bar.TIPS.reset_curve_color).pressed.emit()
	_choose_mode(bar.TIPS.bar_mode, bar.captions.per_bar)
	_pick_color(bar.TIPS.bar_high, "#ffffff")
	assert(prefs.curve_tint(1.0, 0.0) == Color.WHITE)
	_pick_color(bar.TIPS.curve_high_color, "#ffff00")
	_pick_color(bar.TIPS.bar_high, "#0000ff")
	assert(prefs.curve_tint(1.0, 0.0) == Color.YELLOW)
	_choose_mode(bar.TIPS.curve_mode, bar.captions.single)
	assert(not _has_tip(bar.TIPS.curve_high_color) and not _has_tip(bar.TIPS.curve_low_color))
	_choose_mode(bar.TIPS.curve_mode, bar.captions.global_color)
	assert(prefs.curve_tint(1.0, 0.5) == prefs.curve_tint(0.0, 0.5))
	assert(prefs.curve_tint(0.0, 1.0) == Color.YELLOW and prefs.bar_high_color == Color.BLUE)


func _check_layout() -> void:
	await process_frame
	await process_frame
	assert(app.roll.levels.size() == 200)
	var area: Rect2 = app.roll.layout.bounds()
	var shift := Vector2(31, -17)
	_drag(area.get_center(), shift)
	var moved: Rect2 = app.roll.layout.bounds()
	assert(moved.position.is_equal_approx(area.position + shift))
	_drag(moved.end, Vector2(-80, -30))
	var smaller: Rect2 = app.roll.layout.bounds()
	assert(smaller.position.is_equal_approx(moved.position))
	assert(smaller.size.is_equal_approx(area.size - Vector2(80, 30)))
	bar.hide()
	await process_frame
	await process_frame
	_drag(smaller.get_center(), shift)
	_wheel(smaller.get_center(), MOUSE_BUTTON_WHEEL_UP)
	assert(smaller == app.roll.layout.bounds())
	bar.show()
	await process_frame
	await process_frame
	await _check_zoom(smaller)


func _check_zoom(area: Rect2) -> void:
	var layout = app.roll.layout
	var canvas: Vector2 = layout.size
	var anchor := Vector2(0.3, 0.68)
	var point := area.position + area.size * anchor
	_wheel(Vector2(5, 200), MOUSE_BUTTON_WHEEL_UP)
	assert(layout.bounds() == area)
	_wheel(point, MOUSE_BUTTON_WHEEL_UP)
	var zoomed: Rect2 = layout.bounds()
	assert(zoomed.size.is_equal_approx(area.size * 1.1))
	assert((zoomed.position + zoomed.size * anchor).is_equal_approx(point))
	_wheel(point, MOUSE_BUTTON_WHEEL_DOWN, 0.5)
	_wheel(point, MOUSE_BUTTON_WHEEL_DOWN, 0.5)
	assert(layout.bounds().is_equal_approx(area))
	_wheel(point, MOUSE_BUTTON_WHEEL_UP, 10)
	zoomed = layout.bounds()
	assert(zoomed.size.x > canvas.x and zoomed.size.y > canvas.y)
	assert((zoomed.position + zoomed.size * anchor).is_equal_approx(point))
	_wheel(point, MOUSE_BUTTON_WHEEL_UP, 60)
	zoomed = layout.bounds()
	assert(zoomed.size == canvas * 3)
	assert((zoomed.position + zoomed.size * anchor).is_equal_approx(point))
	var shift := Vector2(-37, 53)
	_drag(point, shift)
	assert(layout.bounds().position.is_equal_approx(zoomed.position + shift))

	# Only scrolls over the exposed display should affect the open settings.
	bar._set_tab(1)
	await process_frame
	await process_frame
	zoomed = layout.bounds()
	_wheel(bar._settings_scroll.get_global_rect().get_center(), MOUSE_BUTTON_WHEEL_DOWN)
	_wheel(bar._bar.get_global_rect().get_center(), MOUSE_BUTTON_WHEEL_DOWN)
	assert(layout.bounds() == zoomed)
	_wheel(point, MOUSE_BUTTON_WHEEL_DOWN)
	assert(layout.bounds().size.is_equal_approx(zoomed.size / 1.1))
	assert(_control(bar.TIPS.display_size).value == 273 and _control(bar.TIPS.display_size, 1).value == 273)
	assert(_control(bar.TIPS.display_position).value == roundi(bar.prefs.display_x * 100))
	_control(bar.TIPS.display_size).value = 300
	_control(bar.TIPS.display_size, 1).value = 100
	_wheel(point, MOUSE_BUTTON_WHEEL_UP)
	assert(layout.bounds().size.is_equal_approx(canvas * Vector2(3.0, 1.1)))
	bar.close_menu()
	_wheel(point, MOUSE_BUTTON_WHEEL_DOWN, 80)
	assert(layout.bounds().size.is_equal_approx(canvas * 0.1))
	var minimum: Rect2 = layout.bounds()
	_drag(minimum.end, canvas * 4)
	assert(layout.bounds().size == canvas * 3)
	assert(layout.bounds().position.is_equal_approx(minimum.position))
	_drag(minimum.position + Vector2(40, 40), -canvas * 4)
	assert(layout.bounds().end.is_equal_approx(canvas * Settings.MIN_VISIBLE))
	_drag(canvas * 0.02, minimum.position - layout.bounds().position)
	_wheel(point, MOUSE_BUTTON_WHEEL_DOWN, 80)
	_wheel(point, MOUSE_BUTTON_WHEEL_UP, 80)
	assert(layout.bounds().size == canvas * 3)


func _wheel(point: Vector2, direction: MouseButton, factor := 1.0) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.button_index = direction
	event.factor = factor
	for pressed in [true, false]:
		event.pressed = pressed
		root.push_input(event, true)


func _drag(start: Vector2, delta: Vector2) -> void:
	var button := InputEventMouseButton.new()
	button.position = start
	button.button_index = MOUSE_BUTTON_LEFT
	button.pressed = true
	root.push_input(button, true)
	var motion := InputEventMouseMotion.new()
	motion.position = start + delta
	motion.relative = delta
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion, true)
	button.position = motion.position
	button.pressed = false
	root.push_input(button, true)
