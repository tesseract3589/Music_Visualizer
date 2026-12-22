extends SceneTree

## Restart the main scene with a fresh preferences object and a private config.
const Main = preload("res://main.tscn")
const Preferences = preload("res://preferences.gd")
const SceneSettings = preload("res://scene_settings.gd")
const SceneType = preload("res://resources/scene_type.gd")
const Category = preload("res://resources/settings_category.gd")
const CONFIG := "res://.godot/test_session.cfg"
const MIDI := "res://.godot/test_session.mid"
const WAV := "res://.godot/test_session.wav"
const PHOTO := "res://.godot/test_session.png"

var app


func _init() -> void:
	call_deferred("_run")


func _start() -> void:
	app = Main.instantiate()
	app.preferences = Preferences.new(CONFIG)
	var extra := SceneType.new()
	extra.id = "second"
	extra.title = "테스트 장면"
	extra.renderer = app.scene_types[0].renderer
	var category := Category.new()
	category.id = "simple"
	category.title = "표시 설정"
	category.expanded_by_default = true
	category.settings = ["show_octaves"]
	extra.categories.append(category)
	app.scene_types.append(extra)
	root.add_child(app)


func _switch(title: String) -> void:
	app.toolbar._toggle("scene")
	for button in app.toolbar._panel.find_children("*", "Button", true, false):
		if button.text == title:
			button.pressed.emit()
			return
	assert(false, title)


func _run() -> void:
	var presets := ConfigFile.new()
	presets.set_value("legacy_layout", "display_x", 0.8)
	presets.set_value("legacy_layout", "display_width", 0.7)
	presets.set_value("legacy_layout", "display_height", 1.0)
	var layout := SceneSettings.new()
	layout.load_from(presets, "legacy_layout")
	assert(layout.display_origin().is_equal_approx(Vector2(0.24, 0.0)))
	layout.save_to(presets, "legacy_layout")
	layout.load_from(presets, "legacy_layout")
	assert(layout.display_origin().is_equal_approx(Vector2(0.24, 0.0)))
	for old_mode in [0, 1, 2, 3, 4]:
		presets.set_value("old", "key_mode", old_mode)
		var settings := SceneSettings.new()
		settings.load_from(presets, "old")
		assert(settings.key_mode == (0 if old_mode < 3 else old_mode))
		assert(is_equal_approx(settings.key_brightness, [0.0, -0.35, 0.35, 0.0, 0.0][old_mode]))
	var midi := FileAccess.open(MIDI, FileAccess.WRITE)
	midi.store_buffer(("4d546864000000060000000101e0" +
		"4d54726b0000000d00903c408740803c0000ff2f00").hex_decode())
	midi.close()
	var audio := AudioStreamWAV.new()
	var samples := PackedByteArray()
	samples.resize(44100)
	audio.data = samples
	assert(audio.save_to_wav(WAV) == OK)
	var image := Image.create_empty(24, 32, false, Image.FORMAT_RGB8)
	image.fill(Color.RED)
	assert(image.save_png(PHOTO) == OK)
	var config := ConfigFile.new()
	config.set_value("visualizer", "light", true)
	config.set_value("visualizer", "fall_speed", 1.7)
	config.set_value("visualizer", "single", Color.BLUE)
	assert(config.save(CONFIG) == OK)
	_start()
	assert(app.preferences.light and app.preferences.scene_id == "piano_drop")
	assert(app.roll.prefs.single == Color.BLUE and is_equal_approx(app.roll.prefs.fall_speed, 1.7))
	assert(app.load_path("midi", MIDI) and app.load_path("audio", WAV))
	assert(app.load_path("photo", PHOTO))
	app.playback.set_offset(-0.25)
	app.playback.seek_to(0.5)
	app.playback.toggle()
	var song = app.roll.song
	assert(app.playback.playing)
	var first: SceneSettings = app.roll.prefs
	assert(is_equal_approx(first.tile_width, 0.9))
	first.tile_width = 0.32
	first.impact_attack_ms = 75
	first.impact_release_ms = 1800
	first.spark_count = 0
	first.spark_size = 9
	first.spark_spread = 96
	first.spark_height = 212
	first.spark_lifetime_ms = 1550
	first.spark_color_mode = SceneSettings.EffectColorMode.CUSTOM
	first.spark_color = Color("6fcbf5")
	first.spark_transparency = 0.6
	first.impact_color = Color("e29c8b")
	first.impact_brightness = 1.75
	first.impact_width = 1.25
	first.impact_height = 0.5
	first.set_track_color(18, Color.CYAN)
	first.tile_shape = SceneSettings.TileShape.DROP
	first.tile_tail = SceneSettings.TileTail.SMOKE
	first.smoke_wavelength = 150
	first.smoke_period_ms = 1200
	first.muted[0] = true
	first.expanded["tiles"] = false
	first.key_mode = SceneSettings.KeyMode.MONOCHROME
	first.key_depth = false
	first.key_brightness = -0.61
	first.monochrome_strength = 0.42
	first.key_custom = Color.RED
	first.colors[0] = Color.GREEN
	_switch("테스트 장면")
	assert(not app.playback.running and not app.playback.playing)
	assert(app.playback.time == 0.5 and app.playback.stream)
	assert(app.roll.song == song and app.roll.time == app.playback.midi_time)
	assert(app.roll.prefs != first and not app.roll.prefs.use_photo)
	assert(app.roll.prefs.key_depth)
	assert(app.roll.prefs.muted.is_empty() and app.roll.prefs.expanded.is_empty())
	assert(is_zero_approx(app.roll.prefs.key_brightness))
	assert(is_equal_approx(app.roll.prefs.monochrome_strength, 0.18))
	assert(app.roll.prefs.fall_speed == 1.0 and app.roll.prefs.colors[0] != Color.GREEN)
	app.toolbar._set_tab(1)
	assert(app.toolbar._sections.get_child_count() == 2)
	assert(app.toolbar._sections.get_child(0).text == "표시 설정")
	assert(app.toolbar._sections.find_children("*", "CheckBox", true, false).size() == 1)
	assert(app.toolbar._sections.find_children("*", "HSlider", true, false).is_empty())
	app.roll.prefs.show_octaves = false
	app.roll.prefs.key_brightness = 0.72
	_switch(app.scene_types[0].title)
	assert(app.roll.prefs.show_octaves and app.roll.prefs.muted.has(0))
	assert(not app.roll.prefs.key_depth)
	assert(is_equal_approx(app.roll.prefs.key_brightness, -0.61))
	assert(app.roll.prefs.use_photo and app.roll.prefs.photo)
	assert(is_equal_approx(app.roll.prefs.monochrome_strength, 0.42))
	_switch("테스트 장면")
	assert(not app.roll.prefs.show_octaves)
	app.free() # Exit without waiting for the debounce timer.
	_start()
	assert(app.preferences.scene_id == "second" and app.preferences.light)
	assert(app.toolbar._scene.title == "테스트 장면" and not app.roll.prefs.show_octaves)
	assert(is_equal_approx(app.roll.prefs.key_brightness, 0.72))
	assert(app.toolbar._filename == MIDI.get_file() and app.roll.song.notes.size() == 1)
	assert(app.playback.stream and app.playback.audio_name == WAV.get_file())
	assert(is_equal_approx(app.playback.offset, -0.25) and not app.playback.running)
	_switch(app.scene_types[0].title)
	first = app.roll.prefs
	assert(first.use_photo and first.photo and first.photo_path == ProjectSettings.globalize_path(PHOTO))
	assert(first.muted.has(0) and not first.expanded.tiles)
	assert(first.colors[0] == Color.GREEN and first.key_custom == Color.RED)
	assert(first.key_mode == SceneSettings.KeyMode.MONOCHROME)
	assert(is_equal_approx(first.tile_width, 0.32))
	assert(first.impact_attack_ms == 75 and first.impact_release_ms == 1800)
	assert(first.spark_count == 0 and first.spark_size == 9 and first.spark_spread == 96)
	assert(first.spark_height == 212 and first.spark_lifetime_ms == 1550)
	assert(first.spark_color_mode == SceneSettings.EffectColorMode.CUSTOM and first.spark_color.is_equal_approx(Color("6fcbf5")))
	assert(first.impact_color_mode == SceneSettings.EffectColorMode.TILE and first.impact_color.is_equal_approx(Color("e29c8b")))
	assert(is_equal_approx(first.spark_transparency, 0.6) and first.impact_brightness == 1.75)
	assert(first.impact_width == 1.25 and first.impact_height == 0.5)
	assert(first.colors[18] == Color.CYAN)
	assert(first.tile_shape == SceneSettings.TileShape.DROP and first.tile_tail == SceneSettings.TileTail.SMOKE)
	assert(first.smoke_wavelength == 150 and first.smoke_period_ms == 1200)
	assert(not first.key_depth)
	assert(is_equal_approx(first.key_brightness, -0.61))
	assert(is_equal_approx(first.monochrome_strength, 0.42))
	app._detach_audio()
	app.free()
	_start()
	assert(not app.playback.stream and app.preferences.audio_path.is_empty())
	app.free()

	# One missing asset must not prevent other imports from being restored.
	assert(config.load(CONFIG) == OK)
	config.set_value("session", "scene_id", "removed")
	config.set_value("session", "midi_path", "res://.godot/missing.mid")
	config.set_value("session", "audio_path", WAV)
	config.set_value("scene.piano_drop", "photo_path", "res://.godot/missing.png")
	assert(config.save(CONFIG) == OK)
	_start()
	assert(app.preferences.scene_id == "piano_drop")
	assert(not app._original and app.playback.stream and not app.roll.prefs.use_photo)
	assert(app.roll.prefs.muted.is_empty() and app.toolbar._menu == "error")
	app.free()
	await create_timer(0.25).timeout
	print("Session checks passed")
	quit()
