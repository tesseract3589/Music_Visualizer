extends SceneTree

const Main = preload("res://main.tscn")
const Preferences = preload("res://preferences.gd")
const Settings = preload("res://scene_settings.gd")
const Preset = preload("res://scene_preset.gd")
const MSG = preload("res://resources/messages.tres")
const PIANO := "res://.godot/test_piano_preset.json"
const BARS := "res://.godot/test_bars_preset.json"
const EDITED := "res://.godot/test_edited_preset.json"
const PHOTO := "res://.godot/test_preset_photo.png"
const CONFIG := "res://.godot/test_preset.cfg"

var app
var bar


func _init() -> void:
	call_deferred("_run")


func _select(saving: bool, path: String) -> void:
	# Exercise the footer and dialog, substituting only the path chosen by the user.
	var tip: String = bar.TIPS.save_preset if saving else bar.TIPS.load_preset
	for button in bar._panel.find_children("*", "Button", true, false):
		if button.tooltip_text == tip:
			button.pressed.emit()
			break
	var dialog: FileDialog = app._preset_dialog
	var fields := {"scene": bar._scene.title}
	assert(dialog.visible and dialog.filters[0].begins_with("*.json"))
	if saving:
		assert(dialog.file_mode == FileDialog.FILE_MODE_SAVE_FILE)
		assert(dialog.title == MSG.preset_save_title.format(fields))
		assert(dialog.current_file == MSG.preset_name.format(fields).validate_filename() + ".json")
	else:
		assert(dialog.file_mode == FileDialog.FILE_MODE_OPEN_FILE)
		assert(dialog.title == MSG.preset_load_title.format(fields))
		assert(dialog.current_file.is_empty())
	dialog.hide()
	dialog.file_selected.emit(path)


func _notice(text: String) -> bool:
	for label in bar._panel.find_children("*", "Label", true, false):
		if label.text == text:
			return true
	return false


func _run() -> void:
	var photo := Image.create_empty(16, 12, false, Image.FORMAT_RGB8)
	photo.fill(Color.BLUE)
	assert(photo.save_png(PHOTO) == OK)
	assert(ConfigFile.new().save(CONFIG) == OK)
	app = Main.instantiate()
	app.preferences = Preferences.new(CONFIG)
	root.add_child(app)
	bar = app.toolbar
	app._preset_dialog.use_native_dialog = false
	var song = app.roll.song
	var piano: Settings = app.roll.prefs
	piano.fall_speed = 2.5
	piano.mode = Settings.Mode.TRACK
	piano.colors[1] = Color("2a6cf3")
	piano.muted[1] = true
	piano.expanded.tracks = true
	piano.key_mode = Settings.KeyMode.CUSTOM
	piano.key_custom = Color("badefa")
	assert(piano.load_photo(PHOTO))
	bar._set_tab(1)
	_select(true, PIANO)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PIANO))
	assert(data.scene_id == app.scene_types[0].id and data.version == Preset.VERSION)
	assert(not data.settings.has("bar_count") and not data.settings.has("midi_path"))
	assert(_notice(MSG.preset_saved.format({"scene": app.scene_types[0].title})))
	bar._reset_scene_settings()
	assert(not piano.photo and piano.muted.is_empty())
	bar._light(true)
	_select(false, PIANO)
	assert(app.preferences.light and bar.prefs == piano and app.roll.prefs == piano)
	assert(piano.fall_speed == 2.5 and piano.tile_color(1) == Color("2a6cf3"))
	assert(piano.key_mode == Settings.KeyMode.CUSTOM and piano.key_custom == Color("badefa"))
	assert(piano.use_photo and piano.photo and piano.muted == {1: true} and piano.expanded.tracks)
	assert(Preset.new().load_file(PIANO, app.scene_types[0], 1).muted.is_empty())

	app.switch_scene(app.scene_types[1])
	var bars: Settings = bar.prefs
	bars.bar_count = 123
	bars.bar_type = Settings.BarType.CIRCULAR
	bars.bar_rotation = 94
	bars.bar_inverted = true
	bars.bar_shape = Settings.BarShape.LIGHTNING
	bars.rect_roundness = 0.1
	bars.triangle_roundness = 0.35
	bars.diamond_roundness = 0.92
	bars.bolt_period_ms = 320
	bars.bolt_variation = 0.65
	bars.bolt_spacing = 22
	bars.bar_width = 0.84
	bars.bar_mode = Settings.BarMode.GLOBAL
	bars.bar_high_transparency = 0.42
	bars.bar_low_color = Color("3b8959")
	bars.show_curve = true
	bars.curve_mode = Settings.BarMode.PER_BAR
	bars.curve_overrides.curve_high_color = Color.MAGENTA
	bars.curve_release_ms = 390
	bars.bar_peak_height = 0.0
	bars.bar_root = 0
	bars.curve_peak_height = 0.61
	bars.display_x = 0.63
	bars.display_width = 3.0
	bars.display_height = 1.95
	bars.expanded.curve = true
	bar._set_tab(1)
	_select(true, BARS)
	_select(false, PIANO)
	assert(_notice(MSG.preset_mismatch.format({"scene": app.scene_types[1].title, "source": data.scene_title})))
	assert(bars.bar_count == 123 and not bars.use_photo)
	bar._reset_scene_settings()
	_select(false, BARS)
	await process_frame
	await process_frame
	assert(app.roll.layout.prefs == bars and app.roll.levels.size() == 123)
	assert(bars.bar_type == Settings.BarType.CIRCULAR and bars.bar_inverted and bars.bar_rotation == 94)
	assert(bars.bar_shape == Settings.BarShape.LIGHTNING and is_equal_approx(bars.bar_width, 0.84))
	assert(bars.bolt_period_ms == 320 and bars.bolt_spacing == 22 and is_equal_approx(bars.bolt_variation, 0.65))
	assert(is_equal_approx(bars.rect_roundness, 0.1) and is_equal_approx(bars.triangle_roundness, 0.35))
	assert(is_equal_approx(bars.diamond_roundness, 0.92))
	assert(bars.bar_mode == Settings.BarMode.GLOBAL and is_equal_approx(bars.bar_high_transparency, 0.42))
	assert(bars.show_curve and bars.curve_mode == Settings.BarMode.PER_BAR and bars.curve_release_ms == 390)
	assert(bars.curve_color("curve_low_color") == Color("3b8959"))
	assert(bars.curve_color("curve_high_color") == Color.MAGENTA)
	assert(bars.bar_peak_height == 0.0 and bars.bar_root == 0 and is_equal_approx(bars.curve_peak_height, 0.61))
	assert(is_equal_approx(bars.display_x, 0.63) and bars.expanded.curve)
	assert(bars.display_width == 3.0 and is_equal_approx(bars.display_height, 1.95))
	assert(app.roll.song == song and bar._panel.get_global_rect().end.y <= bar.size.y)
	_check_invalid_files()
	app.switch_scene(app.scene_types[0])
	bar._set_tab(1)
	_select(false, BARS)
	assert(bar.prefs.photo and bar.prefs.fall_speed == 2.5 and app.roll.song == song)
	data.scene_title = "Previous title"
	data.settings.photo_path = ProjectSettings.globalize_path("res://.godot/missing_preset_photo.png")
	_write(JSON.stringify(data))
	_select(false, EDITED)
	assert(not bar.prefs.use_photo and not bar.prefs.photo and bar.prefs.fall_speed == 2.5)
	assert(_notice(MSG.preset_photo_missing))
	app.free()
	print("Scene preset checks passed")
	quit()


func _write(content: String) -> void:
	var file := FileAccess.open(EDITED, FileAccess.WRITE)
	assert(file)
	file.store_string(content)
	file.close()


func _check_invalid_files() -> void:
	var original: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BARS))
	assert(not original.settings.has("key_mode") and not original.settings.has("light"))
	var prefs: Settings = bar.prefs
	var legacy := original.duplicate(true)
	legacy.version = 2
	legacy.settings.display_width = 0.8
	legacy.settings.display_height = 0.6
	_write(JSON.stringify(legacy))
	var restored := Preset.new().load_file(EDITED, app.scene_types[1], 2)
	assert(restored.display_origin().is_equal_approx(Vector2(0.126, 0.2)))
	legacy.version = 1
	for key in Settings.SHAPE_KEYS:
		legacy.settings.erase(key)
	_write(JSON.stringify(legacy))
	restored = Preset.new().load_file(EDITED, app.scene_types[1], 2)
	assert(restored.display_origin().is_equal_approx(Vector2(0.126, 0.2)))
	assert(restored and restored.bar_count == 123 and restored.bar_type == Settings.BarType.LINEAR)
	assert(not restored.bar_inverted and restored.bar_shape == Settings.BarShape.RECTANGLE)
	prefs.bar_count = 75
	_write("{")
	_select(false, EDITED)
	assert(_notice(MSG.preset_invalid) and prefs.bar_count == 75)
	var invalid := original.duplicate(true)
	invalid.version = 99
	_write(JSON.stringify(invalid))
	_select(false, EDITED)
	assert(_notice(MSG.preset_version) and prefs.bar_count == 75)
	invalid = original.duplicate(true)
	invalid.scene_id = "other_audio_scene"
	_write(JSON.stringify(invalid))
	_select(false, EDITED)
	assert(prefs.bar_count == 75, "Matching titles or audio modes must not bypass the ID check")
	for change in [{"bar_count": 201}, {"curve_mode": 4}, {"curve_samples": 2.4},
			{"bar_width": 1.1}, {"bar_shape": 5}, {"bolt_spacing": 0}, {"bar_rotation": -30}, {"bar_type": 2},
			{"bar_low_color": [1, 2, 3]}, {"curve_overrides": {"unknown": [1, 0, 0, 1]}},
			{"show_curve": "true"}, {"expanded": {"bars": 0}}, {"display_width": -1}, {"display_height": 3.01}, {}]:
		invalid = original.duplicate(true)
		if change.is_empty():
			invalid.settings.erase("curve_release_ms")
		else:
			invalid.settings.merge(change, true)
		_write(JSON.stringify(invalid))
		_select(false, EDITED)
		assert(_notice(MSG.preset_settings_invalid), str(change))
		assert(prefs.bar_count == 75 and bar.prefs == prefs and prefs.show_curve)
		assert(prefs.curve_color("curve_high_color") == Color.MAGENTA)
