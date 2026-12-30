extends SceneTree

const Main = preload("res://main.tscn")
const Texts = preload("res://resources/localization.gd")
const Preferences = preload("res://preferences.gd")
const Settings = preload("res://scene_settings.gd")
const CONFIG := "res://.godot/test_localization.cfg"
const MIDI := "res://.godot/language_test.mid"
var app
var bar


func _init() -> void:
	call_deferred("_run")


func _start() -> void:
	app = Main.instantiate()
	app.preferences = Preferences.new(CONFIG)
	root.add_child(app)
	bar = app.toolbar


func _placeholders(text: String, regex: RegEx) -> Array[String]:
	var names: Array[String] = []
	for match_ in regex.search_all(text):
		names.append(match_.get_string())
	names.sort()
	return names


func _check_packs() -> void:
	var regex := RegEx.create_from_string("\\{[^{}]+\\}")
	var base: Dictionary = Texts.PACKS[Texts.DEFAULT]
	for code in Texts.PACKS:
		var pack: Dictionary = Texts.PACKS[code]
		assert(pack.size() == base.size(), code)
		for group in base:
			var resource: Resource = pack[group]
			assert(resource.get_script() == base[group].get_script(), group)
			for property in resource.get_property_list():
				if not property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
					continue
				var key: String = property.name
				var value: String = resource.get(key)
				var location := "%s/%s.%s" % [code, group, key]
				assert(not value.strip_edges().is_empty(), location)
				assert(_placeholders(value, regex) == _placeholders(base[group].get(key), regex), location)
		for scene in app.scene_types:
			for item in [scene] + scene.categories:
				var title: String = item.title if code == Texts.DEFAULT else item.localized_titles.get(code, "")
				assert(not title.strip_edges().is_empty(), "%s/%s.%s" % [code, scene.id, item.id])


func _button(parent: Node, text: String) -> Button:
	for button in parent.find_children("*", "Button", true, false):
		if button.text == text:
			return button
	assert(false, text)
	return null


func _select(code: String) -> void:
	if bar._scene.has_setting("show_guides"):
		bar.prefs.expanded.background = true
	bar._set_tab(0)
	_button(bar._panel, Texts.PACKS[code].labels.language_name).pressed.emit()
	assert(app.preferences.language == code and Texts.locale == code)
	assert(bar._menu == "settings" and bar._tab == 0)
	var gear: Button = bar._settings_button
	assert(gear.text.is_empty() and gear.icon == bar.style.icon("settings"))
	assert(gear.icon_alignment == HORIZONTAL_ALIGNMENT_CENTER and gear.get_child_count() == 0)
	assert(gear.accessibility_name == Texts.labels.settings and gear.tooltip_text == Texts.tooltips.settings)
	assert(_button(bar._panel, Texts.labels.ui).tooltip_text == Texts.tooltips.ui)
	var controls := _button(bar._panel, Texts.labels.controls)
	assert(not bar._controls_open and controls.tooltip_text == Texts.tooltips.category)
	controls.pressed.emit()
	assert(bar._controls_open and bar._sections.get_child(-1).visible)
	var help := PackedStringArray()
	for hint: Label in bar._sections.get_child(-1).find_children("*", "Label", true, false):
		help.append(hint.text)
	for tip in [Texts.tooltips.hide, Texts.tooltips.start, Texts.tooltips.play, Texts.tooltips.controls_back,
			Texts.tooltips.controls_crop, Texts.tooltips.controls_bars, Texts.tooltips.controls_offset]:
		assert(tip in help)
	assert(Texts.tooltips.hide_touch not in help and Texts.tooltips.controls_bars_touch not in help)
	controls.pressed.emit()
	assert(not bar._controls_open and not bar._sections.get_child(-1).visible)
	var scene_tab := _button(bar._panel, Texts.labels.visual)
	assert(scene_tab.tooltip_text == Texts.tooltips.visual)
	scene_tab.pressed.emit()
	if bar._scene.has_setting("show_guides"):
		var guides := _button(bar._sections, Texts.labels.show_guides)
		assert(guides.tooltip_text == Texts.tooltips.show_guides and not guides.button_pressed)
		guides.button_pressed = true
		assert(_button(bar._sections, Texts.labels.auto_color).tooltip_text == Texts.tooltips.guide_color)
		guides.button_pressed = false
	for section in bar._scene.categories:
		var title: String = section.title if code == Texts.DEFAULT else section.localized_titles[code]
		assert(_button(bar._sections, title))
	_button(bar._panel, Texts.labels.ui).pressed.emit()
	assert(bar.key_modes.values()[0] == Texts.labels.tile_color)
	assert(app._save_dialog.title == Texts.messages.save_midi)
	assert(Texts.messages.preset_filter in app._preset_dialog.filters[0])
	assert(root.title == Texts.labels.window_title)


func _check_bolt_timing() -> void:
	if bar._scene.audio_only:
		bar.prefs.expanded.bars = true
		bar.prefs.expanded.bar_shape = true
	else:
		bar.prefs.expanded.tile_shape = true
	bar._set_tab(1)
	var together := _button(bar._sections, Texts.labels.bolt_sync)
	var separate := _button(bar._sections, Texts.labels.bolt_async)
	assert(together.tooltip_text == Texts.tooltips.bolt_sync)
	assert(separate.tooltip_text == Texts.tooltips.bolt_async)
	assert(separate.button_pressed and not together.button_pressed and bar.prefs.bolt_async)


func _flow_button(tip: String) -> Button:
	for button in bar._sections.find_children("*", "Button", true, false):
		if button.tooltip_text == tip:
			return button
	assert(false, tip)
	return null


func _check_flow_colors() -> void:
	var add := _flow_button(Texts.tooltips.flow_add_color)
	assert(add.text.is_empty() and add.icon == bar.style.icon("plus"))
	add.pressed.emit()
	assert(bar._menu == "palette" and bar.prefs.flow_palette.size() == 4)
	bar._set_color(Color.CORAL)
	bar.go_back()
	assert(bar.prefs.flow_palette[3] == Color.CORAL)
	_flow_button(Texts.tooltips.flow_edit_color.format({"number": 2})).pressed.emit()
	bar._set_color(Color.RED)
	bar.go_back()
	assert(bar.prefs.flow_palette[1] == Color.RED)
	for i in 3:
		var remove := _flow_button(Texts.tooltips.flow_remove_color.format({"number": 1}))
		assert(remove.text.is_empty() and remove.icon == bar.style.icon("trash") and not remove.disabled)
		remove.pressed.emit()
	assert(bar.prefs.flow_palette == PackedColorArray([Color.CORAL]))
	assert(_flow_button(Texts.tooltips.flow_last_color).disabled)
	_button(bar._sections, Texts.labels.flow_palette).pressed.emit()
	_button(bar._panel, Texts.labels.flow_gradient).pressed.emit()
	assert(bar.prefs.flow_color_mode == Settings.FlowColorMode.GRADIENT)
	var sliders: Array = bar._sections.find_children("*", "HSlider", true, false)
	for slider in sliders:
		assert(slider.tooltip_text != Texts.tooltips.flow_color_variation)
	_flow_button(Texts.tooltips.flow_low_color).pressed.emit()
	bar._set_color(Color.RED)
	bar.go_back()
	_flow_button(Texts.tooltips.flow_high_color).pressed.emit()
	bar._set_color(Color.BLUE)
	bar.go_back()
	assert(bar.prefs.flow_low_color == Color.RED and bar.prefs.flow_high_color == Color.BLUE)
	_button(bar._sections, Texts.labels.flow_gradient).pressed.emit()
	_button(bar._panel, Texts.labels.flow_palette).pressed.emit()
	assert(bar.prefs.flow_palette == PackedColorArray([Color.CORAL]))


func _check_flow() -> void:
	app.switch_scene(app.scene_types[2])
	var song = app.roll.song
	bar.prefs.expanded.tracks = true
	bar.prefs.expanded.flow = true
	bar.prefs.expanded.particles = true
	for code in ["en", "ko"]:
		_select(code)
		bar._set_tab(1)
		assert(bar._scene_picker.accessibility_description == bar._scene.display_title)
		var sliders: Array = bar._sections.find_children("*", "HSlider", true, false)
		assert(sliders.size() == Settings.FLOW_MOTION_KEYS.size() - 1 + 3)
		assert(sliders[0].tooltip_text == Texts.tooltips.flow_min_particles)
		assert(sliders[1].tooltip_text == Texts.tooltips.flow_max_particles)
		assert(sliders[2].tooltip_text == Texts.tooltips.flow_color_variation)
		assert(sliders[0].max_value == 100 and sliders[1].max_value == 100)
		if code == "en":
			sliders[0].value = 100
			assert(sliders[1].value == 100 and bar.prefs.flow_max_particles == 100)
			sliders[1].value = 11
			assert(sliders[0].value == 11 and bar.prefs.flow_min_particles == 11)
			sliders[1].value = 73
			sliders[2].value = 16
		assert(bar.prefs.flow_min_particles == 11 and bar.prefs.flow_max_particles == 73)
		assert(is_equal_approx(bar.prefs.flow_color_variation, 0.16))
		sliders = sliders.slice(3)
		for i in sliders.size():
			var key: String = Settings.FLOW_MOTION_KEYS[i]
			assert(sliders[i].tooltip_text == Texts.tooltips.get(key))
			assert(sliders[i].get_parent().get_child(0).text == Texts.labels.get(key))
		if code == "en":
			sliders[0].value = 125
			sliders[1].value = 32
			sliders[2].value = 850
			sliders[3].value = 70
			sliders[4].value = 550
		assert(app.roll.song == song and not app.playback.audio_only)
		assert(bar.prefs.flow_speed == 1.25 and is_equal_approx(bar.prefs.flow_noise, 0.32))
		assert(bar.prefs.flow_trail_ms == 850)
		assert(bar.prefs.flow_attack_ms == 70 and bar.prefs.flow_release_ms == 550)
		var eyes := 0
		for button in bar._sections.find_children("*", "Button", true, false):
			assert(button.tooltip_text != Texts.tooltips.track_swatch)
			if button.tooltip_text == Texts.tooltips.toggle_track:
				eyes += 1
		assert(eyes == song.tracks.size())
		app.playback.set_audio_only(true)
		bar._settings()
		sliders = bar._sections.find_children("*", "HSlider", true, false)
		assert(sliders.size() == Settings.FLOW_MOTION_KEYS.size() + 3)
		var sensitivity: HSlider = sliders[-1]
		assert(sensitivity.tooltip_text == Texts.tooltips.flow_sensitivity)
		assert(sensitivity.get_parent().get_child(0).text == Texts.labels.flow_sensitivity)
		if code == "en":
			sensitivity.value = 65
		assert(is_equal_approx(bar.prefs.flow_sensitivity, 0.65))
		var background := _button(bar._sections, Texts.labels.background)
		background.pressed.emit()
		assert(_button(bar._sections, Texts.labels.color).tooltip_text == Texts.tooltips.color)
		assert(_button(bar._sections, Texts.labels.photo).tooltip_text == Texts.tooltips.photo)
		var opacity: HSlider = bar._sections.find_children("*", "HSlider", true, false)[0]
		assert(opacity.tooltip_text == Texts.tooltips.background_opacity)
		if code == "en":
			opacity.value = 42
		assert(is_equal_approx(bar.prefs.background_transparency, 0.42))
		var browse := _button(bar._sections, Texts.labels.other_background)
		assert(browse.tooltip_text == Texts.tooltips.other_background)
		browse.pressed.emit()
		assert(bar._menu == "backgrounds")
		var options := 0
		for button in bar._panel.find_children("*", "Button", true, false):
			if button.tooltip_text == Texts.tooltips.back:
				continue
			assert(button.accessibility_name != bar._scene.display_title)
			assert(button.tooltip_text == Texts.tooltips.use_background.format({"scene": button.accessibility_name}))
			options += 1
		assert(options == 2)
		bar.go_back()
		assert(bar._menu == "settings" and is_equal_approx(bar.prefs.background_transparency, 0.42))
		_button(bar._sections, Texts.labels.background).pressed.emit()
		app.playback.set_audio_only(false)
		if code == "ko":
			_check_flow_colors()


func _check_image_text() -> void:
	var path := "res://.godot/localized_cover.png"
	var image := Image.create_empty(80, 60, false, Image.FORMAT_RGB8)
	assert(image.save_png(path) == OK)
	bar._choose_option(Settings.BarType.CIRCULAR, "bar_type")
	assert(_button(bar._sections, Texts.labels.choose_image).tooltip_text == Texts.tooltips.cover_art)
	bar.crop_image("cover", path)
	while bar._crop and not bar._crop.source:
		await process_frame
	var area: Rect2 = bar._crop.selection
	for code in ["ko", "en"]:
		app._change_language(code)
		assert(bar._crop_title.text == Texts.labels.crop_cover)
		assert(bar._crop_hint.text == Texts.messages.crop_hint)
		assert(bar._apply_crop.tooltip_text == Texts.tooltips.apply_crop)
		assert(bar._cancel_crop.accessibility_name == Texts.tooltips.cancel_crop)
		assert(bar._crop.selection == area)
	bar.go_back()
	assert(not bar.prefs.cover)
	bar.crop_image("photo", path)
	assert(bar._crop_title.text == Texts.labels.crop_photo)
	bar.go_back()
	assert(bar.prefs.load_cover(path))
	bar.prefs.cover_size = 0.78
	bar.prefs.expanded.curve = true
	bar.prefs.show_curve = true
	bar.prefs.show_inner_curve = false
	bar._choose_option(Settings.BarType.CIRCULAR_CENTERED, "bar_type")
	for code in ["ko", "en"]:
		app._change_language(code)
		var mode := _button(bar._sections, Texts.labels.circular_centered)
		assert(mode.tooltip_text == Texts.tooltips.bar_type)
		var inner := _button(bar._sections, Texts.labels.show_inner_curve)
		var outer := _button(bar._sections, Texts.labels.show_outer_curve)
		assert(inner.tooltip_text == Texts.tooltips.show_inner_curve and not inner.button_pressed)
		assert(outer.tooltip_text == Texts.tooltips.show_outer_curve and outer.button_pressed)
		bar._choose_option(Settings.BarType.LINEAR_CENTERED, "bar_type")
		var lower := _button(bar._sections, Texts.labels.show_lower_curve)
		var upper := _button(bar._sections, Texts.labels.show_upper_curve)
		assert(lower.tooltip_text == Texts.tooltips.show_lower_curve and not lower.button_pressed)
		assert(upper.tooltip_text == Texts.tooltips.show_upper_curve and upper.button_pressed)
		bar._choose_option(Settings.BarType.CIRCULAR_CENTERED, "bar_type")
		mode = _button(bar._sections, Texts.labels.circular_centered)
		mode.pressed.emit()
		var menu: Node = bar._panel.get_child(-1)
		assert(_button(menu, Texts.labels.linear_centered).tooltip_text == Texts.tooltips.linear_centered)
		assert(_button(menu, Texts.labels.circular_centered).tooltip_text == Texts.tooltips.circular_centered)
		bar.go_back()
		var found := false
		for slider in bar._sections.find_children("*", "HSlider", true, false):
			if slider.tooltip_text == Texts.tooltips.cover_size:
				assert(slider.get_parent().get_child(0).text == Texts.labels.cover_size)
				assert(slider.value == 78)
				found = true
		assert(found)


func _run() -> void:
	var config := ConfigFile.new()
	config.set_value("session", "light", true)
	assert(config.save(CONFIG) == OK)
	_start()
	_check_packs()
	assert(app.preferences.language == "ko")
	var preview = app.roll.song
	bar.prefs.expanded.background = true
	bar.prefs.show_guides = false
	bar.prefs.tile_shape = Settings.TileShape.DROP
	bar.prefs.tile_tail = Settings.TileTail.LIGHTNING
	bar.prefs.bolt_async = true
	_select("en")
	_check_bolt_timing()
	assert(app.roll.song == preview and bar._tracks[0] == Texts.messages.preview_left)
	assert(bar._file_button.text == Texts.messages.choose_file)
	assert(bar._scene_picker.accessibility_description == bar._scene.localized_titles.en)
	assert(bar.formats == Texts.PACKS.en.formats)
	assert(config.load(CONFIG) == OK and config.get_value("session", "language") == "en")
	app.free()

	_start()
	assert(Texts.locale == "en" and app.preferences.light)
	_check_bolt_timing()
	assert(bar._tracks[0] == Texts.messages.preview_left)
	var file := FileAccess.open(MIDI, FileAccess.WRITE)
	# The track named Keys uses MIDI port 3 and channel 1.
	file.store_buffer(("4d546864000000060000000101e04d54726b0000001a" +
		"00ff03044b65797300ff21010200903c408740803c0000ff2f00").hex_decode())
	file.close()
	assert(app.load_path("midi", MIDI))
	var song = app.roll.song
	var original_name: String = bar._tracks[0]
	assert("Keys" in original_name and Texts.messages.port_channel_name.format({"port": 3, "number": 1}) in original_name)
	var scene = app.roll
	bar.prefs.muted[0] = true
	app.playback.seek_to(0.25)
	app.playback.toggle()
	_select("ko")
	_check_bolt_timing()
	assert(app.roll == scene and app.roll.song == song and bar.prefs.muted.has(0))
	assert(app.playback.running and app.playback.time == 0.25)
	assert(bar._tracks == song.tracks and "Keys" in bar._tracks[0] and bar._tracks[0] != original_name)
	assert(bar._file_button.text == MIDI.get_file())
	_select("en")
	assert(bar._tracks[0] == original_name)
	app.switch_scene(app.scene_types[1])
	assert(not bar.prefs.bolt_async)
	bar.prefs.bar_shape = Settings.BarShape.LIGHTNING
	bar.prefs.bolt_async = true
	_select("ko")
	_check_bolt_timing()
	assert(bar._scene_picker.accessibility_description == bar._scene.title)
	_select("en")
	_check_bolt_timing()
	assert(app.roll.messages == Texts.PACKS.en.messages and app.roll.formats == Texts.PACKS.en.formats)
	await _check_image_text()
	bar._set_tab(1)
	bar._reset_scene_settings()
	assert(app.preferences.language == "en")
	app.free()

	_start()
	assert(Texts.locale == "en" and app.playback.audio_only and bar._tracks[0] == original_name)
	_select("ko")
	app.free()
	assert(config.load(CONFIG) == OK and config.get_value("session", "language") == "ko")
	config.set_value("session", "language", "unsupported")
	assert(config.save(CONFIG) == OK)
	_start()
	assert(Texts.locale == "ko" and app.preferences.language == "ko" and app.preferences.light)
	_check_flow()
	app.free()
	print("Localization checks passed")
	quit()
