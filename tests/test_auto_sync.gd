extends SceneTree

## Default: an offline score and recording with known timing. Pass a transcoded
## copy of .godot/sync_test.wav after -- to verify another codec, or pass the
## original MIDI, recording and a separately aligned reference.
const Main = preload("res://main.tscn")
const Song = preload("res://music/song.gd")
const Reader = preload("res://music/midi_reader.gd")
const Preferences = preload("res://preferences.gd")
const AutoSync = preload("res://music/auto_sync.gd")

class TestPreferences extends Preferences:
	func load_preferences() -> void:
		pass

	func save_preferences() -> void:
		pass

var app
var bar
var player
var expected := PackedFloat64Array()


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	app = Main.instantiate()
	app.preferences = TestPreferences.new()
	root.add_child(app)
	bar = app.toolbar
	player = app.playback
	var args := OS.get_cmdline_user_args()
	var original: Song
	if args.size() == 3:
		assert(app.load_path("midi", args[0]))
		original = app.roll.song
		bar.show_files()
		assert(not bar._sync_button)
		app._file_kind = "audio"
		app._on_file_selected(args[1])
	else:
		var sound := _fixture()
		var filename := "res://.godot/sync_test.wav"
		if args.size() == 1:
			filename = args[0]
		else:
			assert(sound.save_to_wav(filename) == OK)
		assert(app.load_path("audio", filename))
		bar.show_files()
		assert(not bar._sync_button) # Built-in preview is not a selected MIDI.
		original = _score()
		app._set_song(original, "test.mid")
		bar.show_files()
	assert(bar._sync_button.text == bar.messages.sync_start)
	assert(not bar._save_button.visible)
	bar._adjust(-0.12)
	bar._sync_button.pressed.emit()
	assert(app._job and bar._sync_button.text == bar.messages.sync_cancel.format({"percent": 0}))
	assert(not bar._save_button.visible)
	bar._sync_button.pressed.emit()
	assert(not app._job and app.roll.song == original)
	assert(is_equal_approx(player.offset, -0.12))

	player.seek_to(1.0)
	player.toggle()
	var voice = player.get_stream_playback()
	var start := Time.get_ticks_msec()
	bar._sync_button.pressed.emit()
	bar.close_menu()
	await process_frame
	bar.show_files()
	while app._job:
		await process_frame
		assert(Time.get_ticks_msec() - start < 60000)
	print("Analysis time: ", Time.get_ticks_msec() - start, " ms")
	assert(player.playing and voice == player.get_stream_playback())
	assert(bar._sync_button.text == bar.messages.sync_undo, bar._file_message)
	assert(bar._save_button.visible and bar._save_button.text == bar.messages.save_midi)
	assert(is_zero_approx(player.offset))
	var aligned: Song = app.roll.song
	assert(aligned != original and aligned.tracks == original.tracks)
	assert(aligned.notes.size() == original.notes.size())
	if args.size() == 3:
		var reference := Reader.new().read_file(args[2])
		for note in reference.notes:
			expected.append(note.start)
	assert(_check_alignment(original, aligned))
	player.toggle()
	# Pressing Save commits the field even without Enter. Skip the native dialog.
	bar.save_requested.disconnect(app._open_save_dialog)
	bar._offset_field.grab_focus()
	bar._offset_field.text = "-0.375"
	bar._save_button.pressed.emit()
	assert(is_equal_approx(player.offset, -0.375))
	if args.size() == 3:
		for offset in [-0.375, 0.2, 0.001, -0.001, -10.0, 10.0, 0.0]:
			bar._adjust(offset)
			assert(_check_saved_midi(aligned))
	bar.save_requested.connect(app._open_save_dialog)
	bar._sync_button.pressed.emit()
	assert(app.roll.song == original and is_equal_approx(player.offset, -0.12))
	assert(not bar._save_button.visible and not app._alignment)

	# Detaching a source during analysis must discard any unfinished result.
	bar._sync_button.pressed.emit()
	bar._detach()
	assert(not app._job and not player.stream and not bar._sync_button)
	assert(app.roll.song == original)
	if args.is_empty():
		var wrong := _fixture(5)
		var other_file := "res://.godot/sync_mismatch.wav"
		assert(wrong.save_to_wav(other_file) == OK)
		assert(app.load_path("audio", other_file))
		bar.show_files()
		bar._adjust(0.25)
		bar._sync_button.pressed.emit()
		while app._job:
			await process_frame
		assert(not bar._file_message.is_empty() and app.roll.song == original)
		assert(not bar._save_button.visible)
		assert(is_equal_approx(player.offset, 0.25))
		var silent := PackedByteArray()
		silent.resize(wrong.data.size())
		wrong.data = silent
		assert(AutoSync.new().run(original, wrong) == null)
	await create_timer(0.15).timeout
	print("Automatic sync checks passed")
	quit()


func _check_saved_midi(aligned: Song) -> bool:
	# Exercise the save callback without displaying a native dialog.
	var path := "res://.godot/test_export_%d.mid" % Time.get_ticks_usec()
	assert(not FileAccess.file_exists(path))
	assert(not FileAccess.file_exists(app._suggested_midi_path()))
	var offset: float = player.offset
	var audio_origin: float = player.midi_time - player.audio_time
	app.preferences.scene.muted[0] = true
	app._save_dialog.file_selected.emit(path.get_basename())
	assert(FileAccess.file_exists(path), bar._file_message)
	assert(player.offset == offset and app.roll.song == aligned)
	var check := Reader.new()
	var saved := check.read_file(path)
	assert(saved, check.error)
	var bytes := FileAccess.get_file_as_bytes(path)
	app._save_dialog.file_selected.emit(path)
	assert(bar._file_message == bar.messages.midi_exists and FileAccess.get_file_as_bytes(path) == bytes)
	assert(DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK)
	assert(saved.tracks == aligned.tracks and saved.notes.size() == aligned.notes.size())
	assert(check.tempo_ticks().size() > 1)
	var max_error := 0.0
	for i in saved.notes.size():
		var onset := maxf(0.0, aligned.notes[i].start - audio_origin)
		max_error = maxf(max_error, absf(onset - saved.notes[i].start))
	# Simultaneous notes can sort differently after earlier events move to zero.
	# Compare each note-on, note-off and controller in its original track order.
	var source: Reader = app._source
	assert(check.tracks.size() == source.tracks.size())
	for i in source.tracks.size():
		var a := source.tracks[i]
		var b := check.tracks[i]
		assert(a.data == b.data and a.offsets == b.offsets)
		for j in a.ticks.size():
			if a.ticks[j] == 0 and a.data[a.offsets[j]] == 0xff:
				continue
			var preview := maxf(0.0, app._alignment.map_seconds(source.seconds_at(a.ticks[j])))
			var target := maxf(0.0, preview - audio_origin)
			max_error = maxf(max_error, absf(target - check.seconds_at(b.ticks[j])))
	print("Export at %+.3f s: " % offset, check.tempo_ticks().size(), " tempo changes, max difference ", max_error * 1000, " ms")
	return max_error < 0.001


func _check_alignment(original: Song, aligned: Song) -> bool:
	assert(expected.size() == original.notes.size())
	var before: Array[float] = []
	var after: Array[float] = []
	for i in original.notes.size():
		var a := original.notes[i]
		var b := aligned.notes[i]
		assert(a.pitch == b.pitch and a.velocity == b.velocity and a.track == b.track)
		assert(b.end > b.start)
		assert(i == 0 or b.start >= aligned.notes[i - 1].start)
		before.append(absf(a.start - expected[i]))
		after.append(absf(b.start - expected[i]))
	before.sort()
	after.sort()
	for quantile in [0.5, 0.95, 1.0]:
		var index := roundi((after.size() - 1) * quantile)
		print("Absolute onset difference (ms) p", quantile * 100, " ",
			roundi(before[index] * 1000), " -> ", roundi(after[index] * 1000))
	return after[roundi(0.95 * after.size())] < 0.08 and after[-1] < 0.16


func _pitch(i: int) -> int:
	return 48 + (i * 13 + i * i * 11) % 32


func _score() -> Song:
	var song := Song.new()
	song.tracks.append("Test")
	for i in 96:
		var t := 0.20 + 0.28 * i
		song.notes.append(Song.Note.new(_pitch(i), 0, 100, t, t + 0.20))
	song.prepare()
	return song


func _fixture(transpose := 0) -> AudioStreamWAV:
	var rate := 22050
	var data := PackedByteArray()
	data.resize(rate * 2 * 30)
	var t := 0.75
	for i in 96:
		var frequency := 440.0 * pow(2.0, (_pitch(i) - 69 + transpose) / 12.0)
		var begin := roundi(t * rate)
		for j in roundi(0.18 * rate):
			var wave := sin(TAU * frequency * j / rate) * exp(-12.0 * j / rate)
			data.encode_s16(2 * (begin + j), roundi(15000 * wave))
		if transpose == 0:
			expected.append(t)
		t += 0.28 * (0.95 if i < 24 else (1.14 if i < 64 else 0.90))
	var audio := AudioStreamWAV.new()
	audio.format = AudioStreamWAV.FORMAT_16_BITS
	audio.mix_rate = rate
	audio.data = data
	return audio
