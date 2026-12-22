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
	for resource in [messages, labels]:
		for property in resource.get_property_list():
			if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
				assert(property.usage & PROPERTY_USAGE_EDITOR)
				assert(property.type == TYPE_STRING)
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
	bar._set_tab(1)
	assert(bar._settings_scroll.get_parent().get_child(-1).text == labels.reset_scene)
	var preset = app.ScenePreset.new()
	var path := "res://.godot/test_message_preset.json"
	assert(preset.save_file(path, app.scene_types[0], bar.prefs))
	assert(not preset.load_file(path, app.scene_types[1], 2))
	assert(preset.message == app.scene_types[0].title + " / " + app.scene_types[1].title)
	app.playback.stream = AudioStreamWAV.new()
	bar.set_song(app.roll.song.tracks, "test.mid")
	bar.show_files()
	bar.set_sync_status(false, 38)
	assert(bar._sync_button.text == "Cancel 38%")
	bar.show_error(messages.midi_invalid)
	assert(bar._panel.find_children("*", "Label", true, false)[0].text == messages.midi_invalid)
	app.free()
	print("Editable message checks passed")
	quit()
