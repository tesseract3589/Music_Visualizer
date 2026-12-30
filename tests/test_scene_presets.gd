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
	photo.fill(Color.WHITE)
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
	piano.tile_width = 0.37
	piano.tile_shape = Settings.TileShape.DROP
	piano.tile_tail = Settings.TileTail.SMOKE
	piano.smoke_wavelength = 130
	piano.smoke_period_ms = 800
	piano.bolt_spacing = 34
	piano.bolt_variation = 0.78
	piano.bolt_period_ms = 460
	piano.bolt_async = true
	piano.tile_rect_roundness = 0.27
	piano.tile_diamond_roundness = 0.55
	piano.mode = Settings.Mode.TRACK
	piano.colors[1] = Color("2a6cf3")
	piano.set_track_color(22, Color("fc307f"))
	piano.impact_width = 1.85
	piano.show_guides = false
	piano.guide_width = 7
	piano.guide_auto = false
	piano.guide_color = Color.CYAN
	piano.guide_transparency = 0.35
	piano.impact_height = 0.65
	piano.muted[1] = true
	piano.expanded.tracks = true
	piano.key_mode = Settings.KeyMode.CUSTOM
	piano.impact_attack_ms = 45
	piano.impact_release_ms = 1220
	piano.spark_count = 28
	piano.spark_size = 13
	piano.spark_height = 156
	piano.spark_spread = 70
	piano.spark_lifetime_ms = 1450
	piano.spark_color_mode = Settings.EffectColorMode.CUSTOM
	piano.spark_color = Color("e29c8b")
	piano.spark_transparency = 0.37
	piano.impact_color_mode = Settings.EffectColorMode.CUSTOM
	piano.impact_color = Color("6fcef5")
	piano.impact_brightness = 1.45
	piano.key_custom = Color("badefa")
	assert(piano.load_photo(PHOTO, Rect2(0.25, 0.25, 0.5, 0.5)))
	bar._set_tab(1)
	_select(true, PIANO)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PIANO))
	assert(data.scene_id == app.scene_types[0].id and data.version == Preset.VERSION)
	assert(data.settings.expanded.is_empty())
	assert(not data.settings.has("bar_count") and not data.settings.has("midi_path"))
	assert(_notice(MSG.preset_saved.format({"scene": app.scene_types[0].title})))
	bar._reset_scene_settings()
	assert(not piano.photo and piano.muted.is_empty())
	assert(is_equal_approx(piano.tile_width, 0.9))
	bar._light(true)
	_select(false, PIANO)
	assert(app.preferences.light and bar.prefs == piano and app.roll.prefs == piano)
	assert(piano.fall_speed == 2.5 and piano.tile_color(1) == Color("2a6cf3"))
	assert(piano.tile_color(22) == Color("fc307f"))
	assert(is_equal_approx(piano.impact_width, 1.85) and is_equal_approx(piano.impact_height, 0.65))
	assert(not piano.show_guides)
	assert(piano.guide_width == 7 and piano.guide_tint() == Color.CYAN and is_equal_approx(piano.guide_transparency, 0.35))
	assert(is_equal_approx(piano.tile_width, 0.37))
	assert(piano.tile_shape == Settings.TileShape.DROP and piano.tile_tail == Settings.TileTail.SMOKE)
	assert(piano.smoke_wavelength == 130 and piano.smoke_period_ms == 800)
	assert(piano.bolt_spacing == 34 and is_equal_approx(piano.bolt_variation, 0.78) and piano.bolt_period_ms == 460)
	assert(piano.bolt_async)
	assert(is_equal_approx(piano.tile_rect_roundness, 0.27) and is_equal_approx(piano.tile_diamond_roundness, 0.55))
	assert(piano.key_mode == Settings.KeyMode.CUSTOM and piano.key_custom == Color("badefa"))
	assert(piano.impact_attack_ms == 45 and piano.impact_release_ms == 1220)
	assert(piano.spark_count == 28 and piano.spark_size == 13 and piano.spark_height == 156)
	assert(piano.spark_spread == 70 and piano.spark_lifetime_ms == 1450)
	assert(piano.spark_color_mode == Settings.EffectColorMode.CUSTOM and piano.spark_color == Color("e29c8b"))
	assert(piano.impact_color_mode == Settings.EffectColorMode.CUSTOM and piano.impact_color == Color("6fcef5"))
	assert(is_equal_approx(piano.spark_transparency, 0.37) and is_equal_approx(piano.impact_brightness, 1.45))
	assert(piano.use_photo and piano.photo and piano.muted == {1: true} and piano.expanded.is_empty())
	assert(piano.photo.get_size() == Vector2(8, 6) and piano.photo_crop == Rect2(0.25, 0.25, 0.5, 0.5))
	piano.guide_auto = true
	assert(piano.guide_tint() == Color.BLACK)
	piano.background_transparency = 0.8
	assert(piano.guide_tint() == Color.WHITE)
	piano.guide_auto = false
	assert(piano.guide_tint() == Color.CYAN)
	piano.background_transparency = 0.0
	assert(Preset.new().load_file(PIANO, app.scene_types[0], 1).muted.is_empty())
	for change in [{"tile_width": 1.01}, {"tile_shape": 3}, {"tile_tail": -1}, {"smoke_period_ms": 0},
			{"impact_attack_ms": -1}, {"impact_release_ms": 3001},
			{"impact_width": -0.01}, {"impact_height": 2.01},
			{"guide_width": 0}, {"guide_width": 11}, {"guide_transparency": 1.01},
			{"spark_count": -1}, {"spark_size": 0}, {"spark_height": 481},
			{"spark_spread": -1}, {"spark_lifetime_ms": 0},
			{"spark_color_mode": -1}, {"impact_color_mode": 2},
			{"spark_transparency": 1.01}, {"impact_brightness": 2.01},
			{"bolt_spacing": 81}, {"bolt_variation": 1.01}, {"bolt_period_ms": 39}, {"bolt_async": 1},
			{"smoke_wavelength": 12}, {"tile_rect_roundness": -1}, {"tile_diamond_roundness": 2}]:
		var invalid := data.duplicate(true)
		invalid.settings.merge(change, true)
		_write(JSON.stringify(invalid))
		assert(not Preset.new().load_file(EDITED, app.scene_types[0], 2))
	var edited := data.duplicate(true)
	edited.settings.erase("photo_crop")
	for key in Settings.GUIDE_KEYS:
		edited.settings.erase(key)
	edited.version = 12
	_write(JSON.stringify(edited))
	var v12 := Preset.new().load_file(EDITED, app.scene_types[0], 2)
	assert(v12 and not v12.show_guides and v12.guide_auto and v12.guide_width == 1 and v12.guide_transparency == 0.94)
	edited.settings.erase("show_guides")
	edited.version = 11
	_write(JSON.stringify(edited))
	var v11 := Preset.new().load_file(EDITED, app.scene_types[0], 2)
	assert(v11 and v11.show_guides)
	edited.settings.erase("bolt_async")
	edited.version = 10
	_write(JSON.stringify(edited))
	var v10 := Preset.new().load_file(EDITED, app.scene_types[0], 2)
	assert(v10 and not v10.bolt_async and v10.bolt_period_ms == 460)
	for key in Settings.IMPACT_SIZE_KEYS:
		edited.settings.erase(key)
	edited.settings.colors.resize(16)
	edited.version = 9
	_write(JSON.stringify(edited))
	var v9 := Preset.new().load_file(EDITED, app.scene_types[0], 2)
	assert(v9 and v9.impact_width == 1.0 and v9.impact_height == 1.0)
	assert(v9.tile_color(1) == Color("2a6cf3") and v9.tile_color(16) != v9.tile_color(0))
	for key in Settings.EFFECT_COLOR_KEYS:
		edited.settings.erase(key)
	edited.version = 8
	edited.settings.tile_transparency = 0.25
	_write(JSON.stringify(edited))
	var v8 := Preset.new().load_file(EDITED, app.scene_types[0], 2)
	assert(v8 and v8.spark_color_mode == Settings.EffectColorMode.TILE and v8.impact_color_mode == Settings.EffectColorMode.TILE)
	assert(v8.spark_transparency == 0.25 and v8.impact_brightness == 0.75)
	for key in Settings.SPARK_KEYS:
		edited.settings.erase(key)
	edited.version = 7
	_write(JSON.stringify(edited))
	var v7 := Preset.new().load_file(EDITED, app.scene_types[0], 2)
	assert(v7 and v7.impact_attack_ms == 45 and v7.impact_release_ms == 1220)
	assert(v7.spark_count == 10 and v7.spark_size == 4 and v7.spark_height == 84)
	assert(v7.spark_spread == 48 and v7.spark_lifetime_ms == 650)
	for key in Settings.IMPACT_KEYS:
		edited.settings.erase(key)
	edited.version = 6
	_write(JSON.stringify(edited))
	var v6 := Preset.new().load_file(EDITED, app.scene_types[0], 2)
	assert(v6 and v6.impact_attack_ms == 20 and v6.impact_release_ms == 420 and v6.bolt_spacing == 34)
	for key in Settings.BOLT_KEYS:
		edited.settings.erase(key)
	edited.version = 5
	edited.settings.tile_tail = Settings.TileTail.LIGHTNING
	_write(JSON.stringify(edited))
	var previous := Preset.new().load_file(EDITED, app.scene_types[0], 2)
	assert(previous and previous.tile_shape == Settings.TileShape.DROP and previous.tile_tail == Settings.TileTail.LIGHTNING)
	assert(previous.bolt_spacing == 16 and previous.bolt_variation == 0.45 and previous.bolt_period_ms == 140)
	for key in Settings.TILE_SHAPE_KEYS:
		edited.settings.erase(key)
	for version in [4, 3, 2, 1]:
		if version < 4:
			edited.settings.erase("tile_width")
		edited.version = version
		_write(JSON.stringify(edited))
		var restored := Preset.new().load_file(EDITED, app.scene_types[0], 2)
		assert(restored and restored.fall_speed == 2.5 and is_equal_approx(restored.tile_width, 0.37 if version == 4 else 0.9))
		assert(restored.tile_shape == Settings.TileShape.RECTANGLE and restored.tile_tail == Settings.TileTail.BASIC)
		assert(is_equal_approx(restored.tile_rect_roundness, 0.7))

	app.switch_scene(app.scene_types[1])
	var bars: Settings = bar.prefs
	assert(not bars.bolt_async)
	bars.bolt_async = true
	assert(bars.bolt_spacing == 16 and bars.bolt_variation == 0.45 and bars.bolt_period_ms == 140)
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
	var crop := Rect2(0.25, 0.125, 0.5, 0.75)
	assert(bars.load_cover(PHOTO, crop))
	bars.cover_size = 0.73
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
	assert(bars.bolt_async)
	assert(is_equal_approx(bars.rect_roundness, 0.1) and is_equal_approx(bars.triangle_roundness, 0.35))
	assert(is_equal_approx(bars.diamond_roundness, 0.92))
	assert(bars.bar_mode == Settings.BarMode.GLOBAL and is_equal_approx(bars.bar_high_transparency, 0.42))
	assert(bars.show_curve and bars.curve_mode == Settings.BarMode.PER_BAR and bars.curve_release_ms == 390)
	assert(bars.curve_color("curve_low_color") == Color("3b8959"))
	assert(bars.curve_color("curve_high_color") == Color.MAGENTA)
	assert(bars.bar_peak_height == 0.0 and bars.bar_root == 0 and is_equal_approx(bars.curve_peak_height, 0.61))
	assert(is_equal_approx(bars.display_x, 0.63) and bars.expanded.is_empty())
	assert(bars.display_width == 3.0 and is_equal_approx(bars.display_height, 1.95))
	assert(bars.cover and bars.cover_crop == crop and bars.cover.get_width() == 8)
	assert(is_equal_approx(bars.cover_size, 0.73))
	assert(app.roll.song == song and bar._panel.get_global_rect().end.y <= bar.size.y)
	_check_invalid_files()
	app.switch_scene(app.scene_types[0])
	assert(bar.prefs.bolt_spacing == 34 and is_equal_approx(bar.prefs.bolt_variation, 0.78) and bar.prefs.bolt_period_ms == 460)
	bar._set_tab(1)
	_select(false, BARS)
	assert(bar.prefs.photo and bar.prefs.fall_speed == 2.5 and app.roll.song == song)
	data.scene_title = "Previous title"
	data.settings.photo_path = ProjectSettings.globalize_path("res://.godot/missing_preset_photo.png")
	_write(JSON.stringify(data))
	_select(false, EDITED)
	assert(not bar.prefs.use_photo and not bar.prefs.photo and bar.prefs.fall_speed == 2.5)
	assert(_notice(MSG.preset_photo_missing))
	_check_flow_preset()
	app.free()
	print("Scene preset checks passed")
	quit()


func _check_flow_preset() -> void:
	var scene = app.scene_types[2]
	app.switch_scene(scene)
	var flow: Settings = bar.prefs
	flow.flow_speed = 1.35
	flow.flow_noise = 0.4
	flow.flow_trail_ms = 725
	flow.flow_attack_ms = 70
	flow.flow_release_ms = 550
	flow.flow_sensitivity = 0.7
	flow.flow_min_particles = 37
	flow.flow_max_particles = 91
	flow.flow_color_mode = Settings.FlowColorMode.GRADIENT
	flow.flow_color_variation = 0.21
	flow.flow_palette = PackedColorArray([Color.RED, Color.GREEN])
	flow.flow_low_color = Color.BLUE
	flow.flow_high_color = Color.GOLD
	flow.muted[1] = true
	flow.background = Color.MAROON
	flow.background_transparency = 0.4
	assert(flow.load_photo(PHOTO, Rect2(0.25, 0.25, 0.5, 0.5)))
	bar._set_tab(1)
	_select(true, EDITED)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(EDITED))
	assert(data.scene_id == "noise_flow" and data.version == Preset.VERSION)
	assert(data.settings.size() == Settings.FLOW_KEYS.size() + Settings.BACKGROUND_KEYS.size() + 2)
	assert(data.settings.has_all(Settings.BACKGROUND_KEYS) and not data.settings.has("bolt_spacing"))
	assert(not Preset.new().load_file(EDITED, app.scene_types[0], 2))
	bar._reset_scene_settings()
	assert(not flow.use_photo and not flow.photo and flow.background == Color("060718"))
	assert(flow.background_transparency == 0.0)
	assert(flow.flow_speed == 1.0 and flow.flow_noise == 0.65 and flow.flow_trail_ms == 1500)
	assert(flow.flow_attack_ms == 20 and flow.flow_release_ms == 200)
	assert(flow.flow_sensitivity == 0.5)
	assert(flow.flow_min_particles == 24 and flow.flow_max_particles == 96)
	assert(flow.flow_color_mode == Settings.FlowColorMode.PALETTE and flow.flow_palette.size() == 3)
	_select(false, EDITED)
	assert(flow.flow_speed == 1.35 and flow.flow_noise == 0.4 and flow.flow_trail_ms == 725)
	assert(flow.flow_attack_ms == 70 and flow.flow_release_ms == 550)
	assert(is_equal_approx(flow.flow_sensitivity, 0.7))
	assert(flow.flow_min_particles == 37 and flow.flow_max_particles == 91)
	assert(flow.flow_color_mode == Settings.FlowColorMode.GRADIENT and flow.flow_color_variation == 0.21)
	assert(flow.flow_palette == PackedColorArray([Color.RED, Color.GREEN]))
	assert(flow.flow_low_color == Color.BLUE and flow.flow_high_color == Color.GOLD)
	assert(flow.muted.has(1))
	assert(flow.background == Color.MAROON and flow.background_transparency == 0.4)
	assert(flow.use_photo and flow.photo.get_size() == Vector2(8, 6))
	assert(flow.photo_crop == Rect2(0.25, 0.25, 0.5, 0.5))
	var legacy := data.duplicate(true)
	legacy.version = 21
	for key in Settings.BACKGROUND_KEYS:
		legacy.settings.erase(key)
	_write(JSON.stringify(legacy))
	var old_flow := Preset.new().load_file(EDITED, scene, 2)
	assert(old_flow.background == Color("060718") and not old_flow.use_photo)
	assert(old_flow.flow_speed == 1.35 and old_flow.flow_palette == flow.flow_palette)
	legacy.version = 20
	legacy.settings.flow_max_particles = 192
	_write(JSON.stringify(legacy))
	var capped := Preset.new().load_file(EDITED, scene, 2)
	assert(capped.flow_min_particles == 37 and capped.flow_max_particles == 100)
	assert(capped.flow_palette == flow.flow_palette and capped.flow_speed == 1.35)
	legacy.settings.flow_min_particles = 150
	_write(JSON.stringify(legacy))
	capped = Preset.new().load_file(EDITED, scene, 2)
	assert(capped.flow_min_particles == 100 and capped.flow_max_particles == 100)
	legacy.version = 19
	for key in Settings.FLOW_PARTICLE_KEYS:
		legacy.settings.erase(key)
	_write(JSON.stringify(legacy))
	var previous := Preset.new().load_file(EDITED, scene, 2)
	assert(previous.flow_min_particles == 24 and previous.flow_max_particles == 96)
	assert(previous.flow_palette == Settings.new().flow_palette and previous.flow_attack_ms == 70)
	legacy.version = 18
	legacy.settings.erase("flow_attack_ms")
	legacy.settings.erase("flow_release_ms")
	legacy.settings.erase("flow_sensitivity")
	_write(JSON.stringify(legacy))
	var restored := Preset.new().load_file(EDITED, scene, 2)
	assert(restored.flow_attack_ms == 20 and restored.flow_release_ms == 200 and restored.flow_trail_ms == 725)
	assert(restored.flow_sensitivity == 0.5)
	for change in [{"background_transparency": 1.1}, {"photo_crop": [0, 0, 0, 0]},
			{"flow_speed": 2.1}, {"flow_noise": -0.1}, {"flow_trail_ms": 2401},
			{"flow_attack_ms": -1}, {"flow_release_ms": 3001}, {"flow_sensitivity": 1.01},
			{"flow_min_particles": 0}, {"flow_max_particles": Settings.MAX_FLOW_PARTICLES + 1},
			{"flow_min_particles": 92}, {"flow_color_mode": 2}, {"flow_palette": []},
			{"flow_palette": [[0, 1, 2, 1]]}, {"flow_high_color": [0, 0, 2, 1]}, {"flow_color_variation": -0.1}]:
		var invalid := data.duplicate(true)
		invalid.settings.merge(change, true)
		_write(JSON.stringify(invalid))
		assert(not Preset.new().load_file(EDITED, scene, 2))


func _write(content: String) -> void:
	var file := FileAccess.open(EDITED, FileAccess.WRITE)
	assert(file)
	file.store_string(content)
	file.close()


func _check_invalid_files() -> void:
	var original: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BARS))
	assert(not original.settings.has("key_mode") and not original.settings.has("tile_width") and not original.settings.has("light"))
	var prefs: Settings = bar.prefs
	var missing := original.duplicate(true)
	missing.settings.cover_path = ProjectSettings.globalize_path("res://.godot/missing_cover.png")
	_write(JSON.stringify(missing))
	var preset := Preset.new()
	var partial := preset.load_file(EDITED, app.scene_types[1], 2)
	assert(partial and not partial.cover and partial.bar_count == 123 and preset.message == MSG.preset_cover_missing)
	var centered := preset.load_file(BARS, app.scene_types[1], 2)
	for layout in [Settings.BarType.LINEAR_CENTERED, Settings.BarType.CIRCULAR_CENTERED]:
		centered.bar_type = layout
		centered.curve_width = 10
		centered.show_inner_curve = centered.bars_circular()
		centered.show_outer_curve = not centered.show_inner_curve
		assert(preset.save_file(EDITED, app.scene_types[1], centered))
		var loaded := preset.load_file(EDITED, app.scene_types[1], 2)
		assert(loaded and loaded.bar_type == layout and loaded.bar_inverted)
		assert(loaded.curve_width == 10)
		assert(loaded.show_inner_curve == centered.show_inner_curve and loaded.show_outer_curve == centered.show_outer_curve)
		assert(loaded.cover and loaded.cover_crop == prefs.cover_crop and is_equal_approx(loaded.cover_size, 0.73))
	var legacy := original.duplicate(true)
	legacy.version = 17
	legacy.settings.curve_width = 11
	_write(JSON.stringify(legacy))
	var v17 := preset.load_file(EDITED, app.scene_types[1], 2)
	assert(v17 and v17.curve_width == 2 and v17.bar_count == 123)
	legacy.version = 16
	legacy.settings.erase("curve_width")
	var damaged := legacy.duplicate(true)
	damaged.settings.erase("show_outer_curve")
	damaged.settings.erase("use_photo")
	damaged.settings.bar_width = 12
	damaged.settings.bar_color = "bad"
	damaged.settings.cover_path = missing.settings.cover_path
	damaged.settings.obsolete = true
	_write(JSON.stringify(damaged))
	var recovered := preset.load_file(EDITED, app.scene_types[1], 2)
	var defaults := Settings.new()
	assert(recovered and recovered.curve_width == 2 and recovered.show_outer_curve and recovered.bar_count == 123)
	assert(recovered.bar_width == defaults.bar_width and recovered.bar_color == defaults.bar_color)
	assert(not recovered.cover and preset.message == MSG.preset_cover_missing)
	damaged.erase("settings")
	damaged.erase("scene_title")
	_write(JSON.stringify(damaged))
	var empty := preset.load_file(EDITED, app.scene_types[1], 2)
	assert(empty and empty.bar_count == defaults.bar_count and empty.curve_width == defaults.curve_width)
	assert(not preset.load_file(EDITED, app.scene_types[0], 2))
	legacy.version = 15
	legacy.settings.erase("show_inner_curve")
	legacy.settings.erase("show_outer_curve")
	_write(JSON.stringify(legacy))
	var v15 := preset.load_file(EDITED, app.scene_types[1], 2)
	assert(v15 and v15.bar_type == Settings.BarType.CIRCULAR and v15.show_inner_curve and v15.show_outer_curve)
	legacy.settings.bar_type = Settings.BarType.LINEAR_CENTERED
	_write(JSON.stringify(legacy))
	assert(preset.load_file(EDITED, app.scene_types[1], 2).bar_type == defaults.bar_type)
	legacy.settings.bar_type = Settings.BarType.CIRCULAR
	legacy.settings.erase("cover_size")
	legacy.version = 14
	_write(JSON.stringify(legacy))
	var v14 := preset.load_file(EDITED, app.scene_types[1], 2)
	assert(v14 and v14.cover and v14.cover_size == 0.95 and v14.cover_crop == prefs.cover_crop)
	for key in ["cover_path", "cover_crop", "photo_crop"]:
		legacy.settings.erase(key)
	legacy.version = 13
	_write(JSON.stringify(legacy))
	var v13 := Preset.new().load_file(EDITED, app.scene_types[1], 2)
	assert(v13 and not v13.cover and v13.photo_crop == Rect2(0, 0, 1, 1))
	legacy.settings.erase("bolt_async")
	legacy.version = 10
	_write(JSON.stringify(legacy))
	var v10 := Preset.new().load_file(EDITED, app.scene_types[1], 2)
	assert(v10 and not v10.bolt_async and v10.bolt_period_ms == 320)
	legacy.version = 2
	legacy.settings.display_width = 0.8
	legacy.settings.display_height = 0.6
	_write(JSON.stringify(legacy))
	var restored := Preset.new().load_file(EDITED, app.scene_types[1], 2)
	assert(restored.display_origin().is_equal_approx(Vector2(0.126, 0.2)))
	legacy.version = 1
	for key in Settings.SHAPE_KEYS + Settings.BOLT_KEYS:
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
			{"cover_size": -0.01}, {"cover_size": 1.01}, {"curve_width": 0}, {"curve_width": 11},
			{"cover_crop": [0, 0, 0.7, 1.1]}, {"photo_crop": [0.8, 0, 0.5, 0.5]}, {"cover_crop": [0, 1, 0, 0]},
			{"bar_width": 1.1}, {"bar_shape": 5}, {"bolt_spacing": 0}, {"bar_rotation": -30}, {"bar_type": 4},
			{"bar_low_color": [1, 2, 3]}, {"curve_overrides": {"unknown": [1, 0, 0, 1]}},
			{"show_curve": "true"}, {"show_inner_curve": 1}, {"show_outer_curve": "false"},
			{"expanded": {"bars": 0}}, {"display_width": -1}, {"display_height": 3.01}, {}]:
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
