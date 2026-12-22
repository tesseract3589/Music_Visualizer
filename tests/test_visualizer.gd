extends SceneTree

## Run with godot --headless -s tests/test_visualizer.gd --quit-after 600
## Pass a local MIDI path after -- to exercise the file-loading path as well.
const Main = preload("res://main.tscn")
const Preferences = preload("res://preferences.gd")
const SceneSettings = preload("res://scene_settings.gd")
const Song = preload("res://music/song.gd")
const WAV := "res://.godot/test_audio.wav"
const MP3 := "res://.godot/test_audio.mp3"
const PHOTO := "res://.godot/test_photo.png"

class TemporaryPreferences extends Preferences:
	func save_preferences() -> void:
		pass

	func load_preferences() -> void:
		pass

var app
var bar
var player
var requested := ""


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	app = Main.instantiate()
	app.preferences = TemporaryPreferences.new()
	root.add_child(app)
	bar = app.toolbar
	player = app.playback
	await process_frame
	await process_frame
	assert(app.roll._keys.size() == 88)
	assert(not player.stream)
	_check_key_motion()
	_key(KEY_F1)
	assert(not bar.visible)
	_key(KEY_F1)
	assert(bar.visible)
	_key(KEY_SPACE)
	await process_frame
	await process_frame
	assert(player.time > 0 and not player.playing)
	_key(KEY_SPACE)
	assert(not player.running)
	_key(KEY_HOME)
	assert(is_zero_approx(player.time))
	var args := OS.get_cmdline_user_args()
	if args.size():
		assert(app.load_path("midi", args[0]))
		assert(app.roll._keys.has(110))
		assert(not player.stream)
		assert(bar._tracks.size() == 14)
		player.seek_to(95.28)
		var hits := 0
		for note in app.roll.song.notes:
			if note.start <= player.time and player.time < note.end:
				hits += 1
		assert(hits < 25, "Sustain controller must not leave the keyboard stuck")
		player.seek_to(0.0)
	await _check_menus()
	await _check_audio()
	await _check_scene_reset()
	# Allow the mixer to release the last stopped voice before closing the tree.
	await create_timer(0.15).timeout
	print("Visualizer checks passed")
	quit()


func _check_scene_reset() -> void:
	player.seek_to(0.25)
	assert(app.load_path("audio", WAV))
	player.set_offset(-0.15)
	var song = app.roll.song
	var recording = player.stream
	var theme_light: bool = app.preferences.light
	var defaults := SceneSettings.new()
	app.roll.prefs.fall_speed = 2.5
	for index in [1, 0]:
		app.switch_scene(app.scene_types[index])
		var prefs: SceneSettings = app.roll.prefs
		if index == 1:
			prefs.bar_count = 23
			prefs.bar_peak_height = 0.1
			prefs.curve_peak_height = 0.0
			prefs.curve_release_ms = 500
			prefs.show_curve = true
			prefs.curve_overrides["curve_color"] = Color.RED
			prefs.display_width = 0.3
			prefs.expanded["curve"] = true
		else:
			assert(prefs.fall_speed == 2.5, "Reset must only affect the current scene")
			prefs.muted[0] = true
			prefs.expanded["tracks"] = true
		assert(prefs.load_photo(PHOTO))
		bar._set_tab(1)
		await process_frame
		await process_frame
		var reset := _find_button(bar.captions.reset_scene)
		var ink := reset.get_theme_color("font_color")
		assert(ink.r > ink.g and ink.r > ink.b)
		var footer := reset.get_global_rect()
		bar._settings_scroll.scroll_vertical = 10000
		var position: float = player.time
		await _click(reset)
		assert(_find_button(bar.captions.reset_scene).get_global_rect().end.y <= bar.size.y)
		assert(footer.position.y >= bar._settings_scroll.get_global_rect().end.y)
		assert(bar.prefs == prefs and app.roll.prefs == prefs and not prefs.photo)
		for key in SceneSettings.SAVED_KEYS:
			assert(prefs.get(key) == defaults.get(key), key)
		assert(app.preferences.light == theme_light and app.roll.song == song)
		assert(player.time == position and player.stream == recording and player.offset == -0.15)
		if index == 1:
			assert(app.roll.layout.prefs == prefs and app.roll.levels.size() == 64)
	bar.close_menu()
	player.detach()


func _check_key_motion() -> void:
	var roll = app.roll
	var note := Song.Note.new(60, 0, 100, 1.0, 1.5)
	for t in [0.9, 1.0, 1.6]:
		roll.time = t
		assert(is_zero_approx(roll._key_depth(note)))
	roll.time = 1.0 + roll.KEY_PRESS * 0.5
	var halfway: float = roll._key_depth(note)
	assert(halfway > 0.0 and halfway < 1.0)
	for t in [1.05, 1.4, 1.5]:
		roll.time = t
		assert(is_equal_approx(roll._key_depth(note), 1.0))
	roll.time = 1.5 + roll.KEY_RELEASE * 0.5
	assert(is_equal_approx(roll._key_depth(note), 0.5))
	# Seeking backwards reproduces the same position, even for a short black key.
	note = Song.Note.new(61, 0, 100, 1.0, 1.0 + roll.KEY_PRESS * 0.5)
	roll.time = note.end
	assert(is_equal_approx(roll._key_depth(note), halfway))
	roll.time += 0.01
	assert(roll._key_depth(note) < halfway)
	roll.time = player.midi_time


func _check_menus() -> void:
	bar.open_requested.disconnect(app.open_dialog)
	bar.open_requested.connect(func(kind: String): requested = kind)
	await _click(bar._file_button)
	assert(bar._menu == "file")
	await _click(_find_button(bar.messages.audio_formats))
	assert(requested == "audio")
	bar.close_menu()
	await _click(_find_button(bar.captions.settings, bar._bar))
	await _click(_find_button(bar.captions.light), MOUSE_BUTTON_WHEEL_DOWN)
	assert(bar._menu == "settings", "Scrolling must not dismiss settings")
	await _click(_find_button(bar.captions.light))
	assert(app.preferences.light)
	await _click(_find_button(bar.captions.visual))
	var speed := _find_slider(bar.TIPS.fall_speed)
	var opacity := _find_slider(bar.TIPS.tile_opacity)
	speed.value = 2.5
	opacity.value = 75
	await _reset_slider(speed, "1.0×")
	assert(bar.prefs.fall_speed == 1.0 and bar.prefs.tile_transparency == 0.75)
	await _reset_slider(opacity, "0%")
	assert(is_zero_approx(bar.prefs.tile_transparency))
	await _click(_find_button("타일 설정"))
	assert(not _find_button(bar.captions.single_color).is_visible_in_tree())
	await _click(_find_button("타일 설정"))
	await _click(_find_button(bar.captions.single_color))
	await _click(_find_button(bar.captions.track_color), MOUSE_BUTTON_WHEEL_UP)
	assert(bar._menu == "mode")
	await _click(_find_button(bar.captions.track_color))
	assert(bar._menu == "settings" and bar.prefs.expanded.tracks)
	await _click(_find_button("타일 설정"), MOUSE_BUTTON_WHEEL_UP)
	assert(bar._menu == "settings" and bar._settings_scroll.scroll_vertical == 0)
	await _click(_find_button("트랙 설정"), MOUSE_BUTTON_WHEEL_DOWN)
	assert(bar._menu == "settings" and bar._settings_scroll.scroll_vertical > 0)
	assert(bar._panel.get_global_rect().end.y <= bar.size.y)
	bar._settings_scroll.scroll_vertical = 0
	var eye = _find_tip(bar.TIPS.toggle_track)
	await _click(eye)
	assert(bar.prefs.muted.has(0))
	await _click(_find_button(bar.captions.all_tracks))
	assert(bar.prefs.muted.is_empty())
	await _click(_find_tip(bar.TIPS.track_swatch))
	assert(bar._menu == "palette")
	bar._set_color(Color.RED)
	assert(bar.prefs.tile_color(0) == Color.RED)
	bar.go_back()
	assert(bar._menu == "settings")
	await _check_keyboard()
	bar._settings_scroll.scroll_vertical = 0
	await _click(_find_button("트랙 설정"))
	bar._settings_scroll.scroll_vertical = 10000
	await _click(_find_button("배경 설정"))
	bar._settings_scroll.scroll_vertical = 10000
	var background := _find_slider(bar.TIPS.background_opacity)
	background.value = 47
	await _reset_slider(background, "0%")
	assert(is_zero_approx(bar.prefs.background_transparency))
	await _click(_find_button(bar.captions.photo))
	assert(requested == "photo")
	var photo := Image.create_empty(24, 32, false, Image.FORMAT_RGB8)
	photo.fill(Color.RED)
	assert(photo.save_png(PHOTO) == OK)
	assert(app.load_path("photo", PHOTO))
	assert(bar.prefs.photo and bar.prefs.use_photo)
	await _click(_find_button(bar.captions.color))
	assert(not bar.prefs.use_photo)
	_key(KEY_F1)
	assert(not bar.visible and not bar._panel)
	_key(KEY_F1)


func _check_keyboard() -> void:
	await process_frame
	await process_frame
	bar._settings_scroll.scroll_vertical = 10000
	await _click(_find_button("건반 설정"), MOUSE_BUTTON_WHEEL_DOWN)
	assert(bar._menu == "settings")
	await _click(_find_button("건반 설정"))
	assert(not _find_tip(bar.TIPS.key_mode).is_visible_in_tree())
	await _click(_find_button("건반 설정"))
	bar._settings_scroll.scroll_vertical = 10000
	var depth := _find_tip(bar.TIPS.key_depth)
	assert(depth is CheckBox and depth.button_pressed and app.roll.prefs.key_depth)
	# A checked box uses hover_pressed when the pointer enters the row.
	var normal := depth.get_theme_stylebox("normal")
	for state in ["hover", "pressed", "hover_pressed"]:
		var box := depth.get_theme_stylebox(state)
		assert(box.get_offset() == normal.get_offset() and box.get_minimum_size() == normal.get_minimum_size())
	await _click(depth)
	assert(not app.roll.prefs.key_depth and app.roll.prefs.show_octaves)
	var check := _find_tip(bar.TIPS.show_octaves)
	assert(check is CheckBox and check.button_pressed)
	await _click(check)
	assert(not bar.prefs.show_octaves and not app.roll.prefs.show_octaves)
	var tile: Color = bar.prefs.tile_color(0)
	var brightness := _find_slider(bar.TIPS.key_brightness)
	assert(brightness and brightness.min_value == -100 and brightness.max_value == 100)
	assert(brightness.value == 0 and bar.prefs.key_color(false, 0) == tile)
	var label: Label = brightness.get_parent().get_child(-2)
	for percent in [-100, -35, 0, 100, 27]:
		brightness.value = percent
		var expected := tile.darkened(-percent / 100.0) if percent < 0 else tile.lightened(percent / 100.0)
		assert(app.roll.prefs.key_color(false, 0).is_equal_approx(expected))
		assert(app.roll.prefs.key_color(true, 0).is_equal_approx(expected))
		assert(bar.prefs.tile_color(0) == tile)
		assert(label.text == ("+" if percent > 0 else "") + str(percent) + "%")
	assert(bar.key_modes.values() == [bar.captions.tile_color, bar.captions.key_custom, bar.captions.key_mono])
	for index in [SceneSettings.KeyMode.MONOCHROME, SceneSettings.KeyMode.TILE, SceneSettings.KeyMode.CUSTOM]:
		await _click(_find_tip(bar.TIPS.key_mode))
		assert(bar._menu == "mode")
		var option := _find_button(bar.key_modes[index])
		await _click(option)
		assert(bar._menu == "settings" and bar.prefs.key_mode == index)
		brightness = _find_slider(bar.TIPS.key_brightness)
		var color: Color = bar.prefs.key_color(false, 0)
		match index:
			SceneSettings.KeyMode.TILE:
				assert(brightness and brightness.value == 27 and color.is_equal_approx(tile.lightened(0.27)))
				assert(brightness.get_parent().get_child(-2).text == "+27%")
				await _reset_slider(brightness, "0%")
				assert(is_zero_approx(bar.prefs.key_brightness) and app.roll.prefs.key_color(false, 0) == tile)
			SceneSettings.KeyMode.CUSTOM:
				assert(not brightness)
			SceneSettings.KeyMode.MONOCHROME:
				assert(not brightness)
				var black: Color = bar.prefs.key_color(true, 0)
				assert(color.is_equal_approx(Color("eeeff0").darkened(0.18)))
				assert(black.is_equal_approx(Color("18191b").lightened(0.18)))
				assert(black == bar.prefs.key_color(true, 1) and color == bar.prefs.key_color(false, 1))
				var slider := _find_slider(bar.TIPS.monochrome_strength)
				assert(slider and slider.value == 18.0)
				bar.prefs.tile_transparency = 0.5
				for strength in [0, 37, 100]:
					slider.value = strength
					var ratio: float = strength / 100.0
					assert(app.roll.prefs.key_color(false, 0).is_equal_approx(Color("eeeff0").darkened(ratio)))
					assert(app.roll.prefs.key_color(true, 0).is_equal_approx(Color("18191b").lightened(ratio)))
				bar.prefs.tile_transparency = 0.0
				await _reset_slider(slider, "18%")
				assert(is_equal_approx(bar.prefs.monochrome_strength, 0.18))
				assert(is_equal_approx(bar.prefs.key_brightness, 0.27))
	assert(not _find_slider(bar.TIPS.monochrome_strength))
	depth = _find_tip(bar.TIPS.key_depth)
	assert(not depth.button_pressed)
	await _click(depth)
	assert(app.roll.prefs.key_depth and not app.roll.prefs.show_octaves)
	var swatch := _find_tip(bar.TIPS.key_mode).get_parent().get_child(-1)
	await _click(swatch)
	assert(bar._menu == "palette" and bar._color_target == "key")
	await _click(_find_tip(bar.TIPS.back), MOUSE_BUTTON_WHEEL_DOWN)
	assert(bar._menu == "palette")
	bar._set_color(Color.BLUE)
	assert(bar.prefs.key_color(false, 0) == Color.BLUE and bar.prefs.tile_color(0) == tile)
	await _click(_find_tip(bar.TIPS.back))
	assert(bar._settings_scroll.scroll_vertical > 0)


func _check_audio() -> void:
	# Self-contained fixtures. The MP3 has zero-filled MPEG-1 Layer III frames.
	var raw := PackedByteArray()
	raw.resize(44100 * 2)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 22050
	stream.data = raw
	assert(stream.save_to_wav(WAV) == OK)
	var frame := PackedByteArray([0xff, 0xfb, 0x90, 0x64])
	frame.resize(417)
	var file := FileAccess.open(MP3, FileAccess.WRITE)
	for i in 80:
		file.store_buffer(frame)
	file.close()
	assert(app.load_path("audio", MP3))
	assert(player.stream is AudioStreamMP3)
	player.toggle()
	await create_timer(0.15).timeout
	assert(player.time > 0 and player.playing)
	player.toggle()
	player.seek_to(0.0)
	assert(app.load_path("audio", WAV))
	assert(player.stream is AudioStreamWAV)
	var duration: float = player.duration
	await _click(bar._file_button)
	await _click(_find_button("+0.1"))
	await _click(_find_button("+0.01"))
	await _click(_find_button("+0.001"))
	assert(is_equal_approx(player.offset, 0.111))
	await _click(_find_button("+0.001"), MOUSE_BUTTON_RIGHT)
	assert(is_equal_approx(player.offset, 0.11))
	bar._offset_field.grab_focus()
	bar._offset_field.text = "-2.345"
	bar._offset_field.text_submitted.emit("-2.345")
	assert(is_equal_approx(player.offset, -2.345))
	assert(is_equal_approx(player.duration, duration + 2.345))
	assert(is_equal_approx(player.midi_time, -2.345) and is_zero_approx(player.audio_time))
	player.toggle()
	await create_timer(0.15).timeout
	assert(player.playing and player.midi_time < 0)
	bar._set_tab(1)
	_check_fall_speed()
	bar.close_menu()
	player.seek_to(0)
	player.set_offset(1.001)
	assert(not player.playing)
	assert(is_zero_approx(player.midi_time) and is_equal_approx(player.audio_time, -1.001))
	player.seek_to(1.0)
	await create_timer(0.15).timeout
	assert(player.playing and player.audio_time > 0)
	player.seek_to(5.0)
	assert(not player.playing and player.running)
	player.set_offset(12)
	assert(is_equal_approx(player.offset, 10.0))
	player.set_offset(-22)
	assert(is_equal_approx(player.offset, -10.0))
	player.detach()
	assert(not player.stream and is_zero_approx(player.offset))
	player.seek_to(player.duration)
	assert(not player.running)


func _check_fall_speed() -> void:
	var slider := _find_slider(bar.TIPS.fall_speed)
	assert(slider and is_equal_approx(slider.value, 1.0))
	var midi_time: float = player.midi_time
	var audio_time: float = player.audio_time
	var duration: float = player.duration
	var playback = player.get_stream_playback()
	for speed in [0.5, 2.0, 3.0, 1.0]:
		slider.value = speed
		assert(is_equal_approx(app.roll.visible_seconds, 3.9 / speed))
		assert(player.playing and player.get_stream_playback() == playback)
		assert(player.pitch_scale == 1.0 and player.duration == duration)
		assert(player.audio_time == audio_time and player.midi_time == midi_time)


func _reset_slider(slider: HSlider, expected: String) -> void:
	var row := slider.get_parent()
	var reset: Button = row.get_child(-1)
	assert(reset.tooltip_text == bar.TIPS.reset_setting.format({"value": expected}))
	await _click(reset)
	assert(bar._menu == "settings" and row.get_child(-2).text == expected)


func _find_slider(tip: String) -> HSlider:
	for slider in bar._panel.find_children("*", "HSlider", true, false):
		if slider.tooltip_text == tip:
			return slider
	return null


func _find_button(text: String, parent = null) -> Button:
	if not parent:
		parent = bar._panel
	for button in parent.find_children("*", "Button", true, false):
		if button.text == text:
			return button
	assert(false, "Button not found: " + text)
	return null


func _find_tip(tip: String) -> Button:
	for button in bar._panel.find_children("*", "Button", true, false):
		if button.tooltip_text == tip:
			return button
	assert(false, "Missing control")
	return null


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = pressed
		root.push_input(event, true)


func _click(button: Button, mouse_button := MOUSE_BUTTON_LEFT) -> void:
	await process_frame
	await process_frame
	var center := button.get_global_rect().get_center()
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = center
		event.button_index = mouse_button
		event.pressed = pressed
		root.push_input(event, true)
	await process_frame
