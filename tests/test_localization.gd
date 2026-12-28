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
	bar._set_tab(0)
	_button(bar._panel, Texts.PACKS[code].labels.language_name).pressed.emit()
	assert(app.preferences.language == code and Texts.locale == code)
	assert(bar._menu == "settings" and bar._tab == 0)
	var gear: Button = bar._settings_button
	assert(gear.text.is_empty() and gear.icon == bar.style.icon("settings"))
	assert(gear.icon_alignment == HORIZONTAL_ALIGNMENT_CENTER and gear.get_child_count() == 0)
	assert(gear.accessibility_name == Texts.labels.settings and gear.tooltip_text == Texts.tooltips.settings)
	assert(_button(bar._panel, Texts.labels.ui).tooltip_text == Texts.tooltips.ui)
	var scene_tab := _button(bar._panel, Texts.labels.visual)
	assert(scene_tab.tooltip_text == Texts.tooltips.visual)
	scene_tab.pressed.emit()
	if not bar._scene.audio_only:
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
	bar._set_tab(1)
	var together := _button(bar._sections, Texts.labels.bolt_sync)
	var separate := _button(bar._sections, Texts.labels.bolt_async)
	assert(together.tooltip_text == Texts.tooltips.bolt_sync)
	assert(separate.tooltip_text == Texts.tooltips.bolt_async)
	assert(separate.button_pressed and not together.button_pressed and bar.prefs.bolt_async)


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
	app.free()
	print("Localization checks passed")
	quit()
