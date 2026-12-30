extends SceneTree

const Main = preload("res://main.tscn")
const Reader = preload("res://music/midi_reader.gd")
const Writer = preload("res://music/midi_writer.gd")
const Preferences = preload("res://preferences.gd")
const CONFIG := "res://.godot/test_messages.cfg"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	# Modify only this process's resource cache, as if the inspector values changed.
	var messages = load("res://resources/messages.tres")
	var labels = load("res://resources/labels.tres")
	var formats = load("res://resources/formats.tres")
	var tips = load("res://resources/tooltips.tres")
	for resource in [messages, labels, formats, tips]:
		for property in resource.get_property_list():
			if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
				assert(property.usage & PROPERTY_USAGE_EDITOR)
				assert(property.type == TYPE_STRING)
				assert(not resource.get(property.name).is_empty(), property.name)
	labels.window_title = "Translated window"
	labels.hide_toolbar = "Hide"
	formats.playback_time = "{seconds}s {minutes}m"
	formats.decimal_separator = ","
	formats.positive_sign = "＋"
	formats.negative_sign = "−"
	formats.hex_prefix = "0x"
	formats.percent = "%{value}"
	formats.fall_speed = "x{value}"
	formats.track_count = "{total} ({visible})"
	formats.pixels = "px {value}"
	formats.hertz = "Hz {value}"
	formats.kilohertz = "kHz {value}"
	tips.reset_setting = "Default {value}"
	messages.midi_name = "Score"
	messages.restore_pair = "{audio} + {midi}"
	messages.choose_file = "Choose a test file"
	messages.preview_left = "Left"
	messages.sync_cancel = "Cancel {percent}%"
	messages.preset_mismatch = "{source} / {scene}"
	messages.midi_invalid = "Test read error"
	messages.midi_no_result = "Test write error"
	messages.midi_track = ""
	labels.reset_scene = "Test reset"
	var reader := Reader.new()
	assert(reader.parse([]) == null and reader.error == messages.midi_invalid)
	# A missing second track still fails when the matching message is blank.
	var truncated := "4d546864000000060001000201e04d54726b0000000d00903c408740803c0000ff2f00"
	assert(reader.parse(truncated.hex_decode()) == null)
	var writer := Writer.new()
	assert(writer.encode(null, null).is_empty() and writer.error == messages.midi_no_result)
	assert(ConfigFile.new().save(CONFIG) == OK)
	var app = Main.instantiate()
	app.preferences = Preferences.new(CONFIG)
	root.add_child(app)
	var bar = app.toolbar
	assert(bar._file_button.text == messages.choose_file and app.roll.song.tracks[0] == messages.preview_left)
	assert(root.title == labels.window_title)
	assert(bar._hide_button.text.is_empty() and bar._hide_button.accessibility_name == labels.hide_toolbar)
	assert(bar._hide_button.icon == bar.style.icon("hidden"))
	assert(bar._time.text == "00s 0m" and formats.time_text(125.8) == "05s 2m")
	assert(messages.midi_name in app._save_dialog.filters[0])
	app._dialog.use_native_dialog = false
	app.open_dialog("midi")
	app._dialog.hide()
	assert(messages.midi_name in app._dialog.filters[0])
	_check_filenames(app, messages)
	bar.prefs.expanded.tiles = true
	bar._set_tab(1)
	assert(bar._settings_scroll.get_parent().get_child(-1).text == labels.reset_scene)
	assert(_has_text(bar._sections, "Label", "x1,0"))
	assert(_has_text(bar._sections, "Label", "%0"))
	assert(bar._track_count.text == "2 (2)")
	assert(formats.percent_text(32, true) == "%＋32")
	assert(formats.color_text(Color.RED) == "0xFF0000")
	var preset = app.ScenePreset.new()
	var path := "res://.godot/test_message_preset.json"
	assert(preset.save_file(path, app.scene_types[0], bar.prefs))
	assert(not preset.load_file(path, app.scene_types[1], 2))
	assert(preset.message == app.scene_types[0].title + " / " + app.scene_types[1].title)
	app.playback.stream = AudioStreamWAV.new()
	bar.set_song(app.roll.song.tracks, "test.mid")
	bar.show_files()
	assert(_has_text(bar._panel, "Button", "＋0,001"))
	bar._offset_field.text = "−0,125"
	bar._commit_offset()
	assert(is_equal_approx(app.playback.offset, -0.125) and bar._offset_field.text == "−0,125")
	bar._offset_field.text = "+0.25"
	bar._commit_offset()
	assert(is_equal_approx(app.playback.offset, 0.25) and bar._offset_field.text == "＋0,250")
	bar.set_sync_status(false, 38)
	assert(bar._sync_button.text == "Cancel 38%")
	bar.show_error(messages.midi_invalid)
	assert(bar._panel.find_children("*", "Label", true, false)[0].text == messages.midi_invalid)
	app.switch_scene(app.scene_types[1])
	assert(app.roll._frequency_text(50) == "Hz 50" and app.roll._frequency_text(2000) == "kHz 2")
	bar.prefs.expanded.bars = true
	bar._set_tab(1)
	assert(_has_text(bar._sections, "Label", "px 6"))
	bar.prefs.bar_root = 20
	for button in bar._sections.find_children("*", "Button", true, false):
		if button.tooltip_text == "Default px 6":
			button.pressed.emit()
			break
	assert(bar.prefs.bar_root == 6)
	app.preferences.midi_path = "res://.godot/missing.mid"
	app.preferences.audio_path = "res://.godot/missing.wav"
	app._restore_files()
	var missing: String = messages.audio_name + " + " + messages.midi_name
	assert(_has_text(bar._panel, "Label", messages.restore_failed.format({"files": missing})))
	app.free()
	print("Editable message checks passed")
	quit()


func _has_text(parent: Node, type: String, expected: String) -> bool:
	for control in parent.find_children("*", type, true, false):
		if control.text == expected:
			return true
	return false


func _check_filenames(app, messages) -> void:
	var file := FileAccess.create_temp(FileAccess.WRITE, "visualizer", "mid")
	var path := file.get_path_absolute()
	file.close()
	app.preferences.midi_path = path
	messages.synced_midi_name = "Sync {filename}"
	var base := "Sync " + path.get_file().get_basename()
	assert(app._suggested_midi_path() == path.get_base_dir().path_join(base + ".mid"))
	# Force a collision with the empty test file, then omit the counter.
	messages.synced_midi_name = "{filename}"
	messages.numbered_midi_name = "{number} {filename}"
	assert(app._suggested_midi_path() == path.get_base_dir().path_join("2 " + path.get_file()))
	messages.numbered_midi_name = "{filename}"
	assert(app._suggested_midi_path() == path.get_basename() + "2.mid")
	app.preferences.midi_path = ""
