extends SceneTree

const Main = preload("res://main.tscn")
const Preferences = preload("res://preferences.gd")
const Features = preload("res://music/sync_features.gd")
const AudioLoader = preload("res://music/audio_loader.gd")
const MediaPath = preload("res://media_path.gd")
const CONFIG := "res://.godot/test_audio_formats.cfg"
const SAMPLES := "res://DevSamples/TestSamples"
const FORMATS := ["mp3", "wav", "ogg", "aac", "flac", "m4a", "opus"]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	assert(ConfigFile.new().save(CONFIG) == OK)
	var app = Main.instantiate()
	app.preferences = Preferences.new(CONFIG)
	root.add_child(app)
	var player = app.playback
	app._dialog.use_native_dialog = false
	app.open_dialog("audio")
	app._dialog.hide()
	for ext in FORMATS:
		assert(("*." + ext) in app._dialog.filters[0])
		assert(ext.to_upper() in app.messages.audio_formats)
	app.open_dialog("midi")
	app._dialog.hide()
	assert(app._dialog.filters.size() == 1 and "*.mid" in app._dialog.filters[0])
	assert(not ("*.aac" in app._dialog.filters[0]))
	if not DirAccess.dir_exists_absolute(SAMPLES):
		print("Audio filters passed. Skipping local samples.")
		app.free()
		quit()
		return

	app.switch_scene(app.scene_types[1])
	var files: Array[String] = []
	for ext in FORMATS:
		files.append("sample-3s." + ext)
	files.append("sample-3s-opus.ogg")
	files.append("sample-15s-alac.m4a")
	var opus_pcm := PackedByteArray()
	for filename in files:
		var path := SAMPLES.path_join(filename)
		assert(FileAccess.file_exists(path), path)
		var ext := filename.get_extension()
		if ext in AudioLoader.MOBILE_EXTENSIONS and filename != "sample-3s-opus.ogg":
			assert(MediaPath.document_format(path) == ext)
			assert(AudioLoader.load_file(path, true))
		else:
			assert(not AudioLoader.load_file(path, true))
		app._files_dropped(PackedStringArray([path]))
		assert(player.audio_path == ProjectSettings.globalize_path(path), path)
		assert(app.toolbar._file_button.text == path.get_file())
		if filename == "sample-15s-alac.m4a":
			assert(absf(player.duration - 845568.0 / 44100) < 0.001)
		else:
			assert(3.0 < player.duration and player.duration < 3.4)
		if filename == "sample-3s.ogg":
			assert(player.stream is AudioStreamOggVorbis)
		if filename in ["sample-3s.opus", "sample-3s-opus.ogg"]:
			# Both files contain the same packets, with 312 leading samples to skip.
			assert(player.stream is AudioStreamWAV and player.stream.mix_rate == 48000)
			assert(absf(player.duration - 153392.0 / 48000) < 0.00001)
			if opus_pcm.is_empty():
				opus_pcm = player.stream.data
			else:
				assert(player.stream.data == opus_pcm)
		player.seek_to(1.0)
		await process_frame
		await process_frame
		assert(app.roll.overall > 0.0 and Array(app.roll.levels).max() > 0.0, filename)
		player.toggle()
		await create_timer(0.1).timeout
		assert(player.playing and player.time > 1.0, filename)
		player.toggle()
		var features := Features.new().extract(player.stream, [60], func(_progress): return true)
		assert(Array(features[60]).max() > 0.0, filename)
		app.switch_scene(app.scene_types[2])
		player.seek_to(1.0)
		await process_frame
		await process_frame
		while app.roll._level._job:
			await process_frame
		assert(not app.roll._level.beats.times.is_empty(), filename)
		player.seek_to(app.roll._level.beats.times[0] + 0.03)
		await process_frame
		await process_frame
		assert(app.roll._shader.get_shader_parameter("glow") > 0.28, filename)
		assert(player.audio_only and player.duration == player.stream.get_length())
		assert(app.toolbar._file_button.text == filename)
		app.switch_scene(app.scene_types[1])
		print("%s %.3f s" % [filename, player.duration])

	# Exercise file selection in the MIDI scene, including Unicode and spaces.
	app.switch_scene(app.scene_types[0])
	var copy := ""
	for ext in ["flac", "opus"]:
		copy = "res://.godot/테스트 음원." + ext.to_upper()
		assert(DirAccess.copy_absolute(SAMPLES.path_join("sample-3s." + ext), copy) == OK)
		app._file_kind = "audio"
		app._on_file_selected(copy)
		assert(player.audio_name == copy.get_file())
	var previous: AudioStream = player.stream
	for ext in ["aac", "opus"]:
		var broken := "res://.godot/test_broken.%s" % ext
		var file := FileAccess.open(broken, FileAccess.WRITE)
		file.store_string("invalid")
		file.close()
		assert(not app.load_path("audio", broken))
		assert(player.stream == previous and player.audio_name == copy.get_file())
	app.free()
	app = Main.instantiate()
	app.preferences = Preferences.new(CONFIG)
	root.add_child(app)
	assert(app.playback.stream and app.playback.audio_path == ProjectSettings.globalize_path(copy))
	app.free()
	print("Audio format checks passed")
	quit()
