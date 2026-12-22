extends SceneTree

const Reader = preload("res://music/midi_reader.gd")
const Writer = preload("res://music/midi_writer.gd")
const Sync = preload("res://music/auto_sync.gd")


func _init() -> void:
	var reader := Reader.new()
	# Two channels, running status, zero velocity note-off and sustain.
	var file := ("4d546864000000060000000101e0" +
		"4d54726b0000001d" +
		"00903c64003e500091404000b0407f8360803c00003e008360b0400000ff2f00")
	var data := file.hex_decode()
	data[21] = data.size() - 22
	var song := reader.parse(data)
	assert(song != null, reader.error)
	assert(song.notes.size() == 3 and song.tracks.size() == 2)
	for note in song.notes:
		assert(is_equal_approx(note.end, 0.5 if note.track == 0 else 1.0))
	assert(song.first_at(0.4) == 0)
	assert(song.first_at(1.1) == 3)
	_check_parts()
	# A tempo change halfway through a held note on another track.
	var timed := ("4d546864000000060001000201e0" +
		"4d54726b0000000c8360ff51030f424000ff2f00" +
		"4d54726b0000000d00903c408740803c0000ff2f00").hex_decode()
	song = reader.parse(timed)
	assert(song != null, reader.error)
	assert(song.tracks.size() == 1)
	assert(is_equal_approx(song.notes[0].end, 1.5))
	# A change from 4/4 to 3/4 on tick 1920 changes bar lines only.
	# The note crosses that boundary at the original 120 BPM.
	var meter := ("4d546864000000060001000201e0" +
		"4d54726b0000001500ff5804040218088f00ff58040302180800ff2f00" +
		"4d54726b0000000e8b20903c408740803c0000ff2f00").hex_decode()
	song = reader.parse(meter)
	assert(song != null, reader.error)
	assert(is_equal_approx(song.notes[0].start, 1.5))
	assert(is_equal_approx(song.notes[0].end, 2.5))
	for cut in data.size():
		assert(reader.parse(data.slice(0, cut)) == null)
	assert(reader.parse(PackedByteArray()) == null)
	assert(_check_export(timed, 0.25))
	assert(_check_export(meter, -0.35))
	# Manual delay follows automatic alignment. Include sub-tick delays,
	# events before the recording, and both signs of the initial alignment.
	assert(_check_export(timed, 0.0, -0.001))
	assert(_check_export(timed, 0.001, 0.001))
	assert(_check_export(timed, 0.25, 0.249))
	assert(_check_export(timed, 0.25, 0.321))
	assert(_check_export(timed, -0.08, -0.121))
	assert(_check_export(meter, -0.35, 0.254))
	assert(_check_export(meter, -0.35, -10.0))
	var sync := Sync.new()
	sync.offsets = PackedFloat32Array([0.0])
	var writer := Writer.new()
	assert(reader.parse(timed))
	assert(writer.encode(reader, sync, 10.0).is_empty() and writer.error == writer.messages.midi_before_start)
	assert(not writer.encode(reader, sync).is_empty())
	# The inserted tempo changes must not break running status. Track names,
	# program changes, pedal, SysEx and pitch bend should all survive export.
	var events := ("4d546864000000060000000101e04d54726b00000000" +
		"00ff03044b65797300c30a00b3407f00f0030102f700933c64" +
		"81703e5000e300408170833c0081703e0000b3400000ff2f00").hex_decode()
	events[21] = events.size() - 22
	assert(_check_export(events, 0.32))
	# A fixed SMPTE clock must become beat-based for tempo events to work.
	events[12] = 0xe7
	events[13] = 40
	assert(_check_export(events, 0.12))

	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		song = reader.read_file(args[0])
		assert(song != null, reader.error)
		print("Sample: ", song.tracks.size(), " tracks, ", song.notes.size(),
			" notes, high ", song.high, ", ", song.duration, " seconds with release")
		assert(song.tracks.size() == 14 and song.notes.size() == 2525)
		assert(song.high == 110 and is_equal_approx(song.duration, 159.7))
		assert(is_equal_approx(song.notes[0].start, 0.8))
	print("MIDI checks passed")
	quit()


func _check_parts() -> void:
	var reader := Reader.new()
	# Two out-of-range program bytes, including one with a nonzero delta.
	# Identical pitches overlap on separate ports. A zero-velocity event
	# on an unused channel must not create a row.
	var keys := ("00ff03044b65797300ff21010000cb83009b3c64" +
		"00ff210101009b3c6478cb83008b3c0000ff210100788b3c00" +
		"0099000000913f6478813f0000ff2f00").hex_decode()
	var ensemble := PackedByteArray()
	for channel in 16:
		ensemble.append_array(PackedByteArray([0, 0x90 | channel, 64, 90, 120, 0x80 | channel, 64, 0]))
	ensemble.append_array("00ff2f00".hex_decode())
	var file := "4d546864000000060001000301e0".hex_decode()
	for track in ["00ff2f00".hex_decode(), keys, ensemble]:
		file.append_array("4d54726b000000".hex_decode())
		file.append(track.size())
		file.append_array(track)
	var song := reader.parse(file)
	assert(song and song.tracks.size() == 19 and song.notes.size() == 19)
	assert(reader.tracks.size() == 3 and reader.tracks[1].end_tick == 360)
	assert(song.tracks[0].begins_with("Keys") and song.tracks[1] != song.tracks[2])
	for index in 16:
		var label := reader.messages.channel_name.format({"number": index + 1})
		var title := reader.messages.track_name.format({"number": 3})
		assert(song.tracks[3 + index] == reader.messages.track_channel_name.format({"name": title, "channel": label}))
	var ends := {}
	for note in song.notes:
		ends[note.track] = note.end
	assert(ends.size() == 19 and ends[1] == 0.25 and ends[2] == 0.125)
	assert(ends[0] == 0.375 and ends[18] == 2.0)
	assert("cb83" not in reader.tracks[1].data.hex_encode())
	assert(_check_export(file, 0.25))
	# Continue rejecting out-of-range note data and truncated messages.
	var bad_note := "4d546864000000060000000101e04d54726b0000000800903c8300ff2f00".hex_decode()
	assert(not reader.parse(bad_note) and reader.error == reader.messages.midi_data)
	assert(not reader.parse("4d546864000000060000000101e04d54726b0000000600903c6400cb".hex_decode()))


func _check_export(input: PackedByteArray, lead: float, audio_offset := 0.0) -> bool:
	var reader := Reader.new()
	var original := reader.parse(input)
	assert(original, reader.error)
	var sync := Sync.new()
	sync.offsets = PackedFloat32Array([lead, lead, lead + 0.04, lead + 0.07, lead + 0.06])
	var writer := Writer.new()
	var output := writer.encode(reader, sync, audio_offset)
	assert(not output.is_empty(), writer.error)
	var check := Reader.new()
	var song := check.parse(output)
	assert(song, check.error)
	assert(check.format == reader.format and check.tracks.size() == reader.tracks.size())
	assert(check.division < 0x8000 and check.tempo_ticks().size() > 1)
	for i in reader.tracks.size():
		assert(reader.tracks[i].data == check.tracks[i].data)
		assert(reader.tracks[i].offsets == check.tracks[i].offsets)
	assert(song.notes.size() == original.notes.size())
	for i in song.notes.size():
		var start := maxf(0.0, sync.map_seconds(original.notes[i].start))
		var end := maxf(0.0, sync.map_seconds(original.notes[i].end))
		assert(absf(song.notes[i].start - maxf(0.0, start - audio_offset)) < 0.001)
		assert(absf(song.notes[i].end - maxf(0.0, end - audio_offset)) < 0.001)
	return true
