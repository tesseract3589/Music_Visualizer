extends RefCounted

## Standard MIDI file export. Keep physical tracks and musical tick spacing.
## Only the global lead-in and the tempo map change.
const Reader = preload("res://music/midi_reader.gd")
const Sync = preload("res://music/auto_sync.gd")
const MediaPath = preload("res://media_path.gd")
const MAX_DELTA := 0x0fffffff
# A float32 alignment and the typed offset can cancel to a fraction of a
# microsecond. Treat that as zero to avoid encoding a zero-length tempo.
const TIME_EPSILON := 0.0000005

const Texts = preload("res://resources/localization.gd")
var messages: Texts.Messages:
	get: return Texts.messages
# Empty or customized messages must not change parsing or export decisions.
var _error_key := ""
var error: String:
	get:
		return messages.get(_error_key) if _error_key else ""

var _trim_ticks := 0
var _lead_ticks := 0
var _tempo_ticks := PackedInt64Array()
var _tempos := PackedInt32Array()


func save_new(path: String, source: Reader, sync: Sync, audio_offset := 0.0) -> bool:
	var document := MediaPath.is_document(path)
	if not document and path.get_extension().to_lower() not in ["mid", "midi"]:
		path += ".mid"
	if document:
		# ACTION_CREATE_DOCUMENT has already created an empty destination.
		# Never truncate an existing score, even if it was returned by a provider.
		var destination := FileAccess.open(path, FileAccess.READ)
		if not destination or destination.get_length() != 0:
			_error_key = "midi_exists" if destination else "midi_create"
			return false
		destination.close()
	elif FileAccess.file_exists(path):
		_error_key = "midi_exists"
		return false
	var data := encode(source, sync, audio_offset)
	if data.is_empty():
		return false
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not file:
		_error_key = "midi_create"
		return false
	file.store_buffer(data)
	file.flush()
	var ok := file.get_error() == OK and file.get_length() == data.size()
	file.close()
	if not ok:
		_error_key = "midi_incomplete"
	return ok


func encode(source: Reader, sync: Sync, audio_offset := 0.0) -> PackedByteArray:
	_error_key = ""
	_tempo_ticks.clear()
	_tempos.clear()
	if not source or not sync or sync.offsets.is_empty() or source.tracks.is_empty():
		_error_key = "midi_no_result"
		return []
	var ppqn := source.division
	if ppqn & 0x8000:
		# SMPTE files ignore tempo events. Use the same tick grid with a
		# beat-based header and a nominal 120 BPM before correction.
		ppqn = clampi(roundi(0.5 / source.seconds_at(1)), 1, 32767)
	_build_tempos(source, sync, ppqn, audio_offset)
	if not _error_key.is_empty():
		return []

	var output := StreamPeerBuffer.new()
	output.big_endian = true
	output.put_u32(0x4d546864) # MThd
	output.put_u32(6)
	output.put_u16(source.format)
	output.put_u16(source.tracks.size())
	output.put_u16(ppqn)
	for index in source.tracks.size():
		var data := _encode_track(source.tracks[index], index == 0)
		if not _error_key.is_empty():
			return []
		output.put_u32(0x4d54726b) # MTrk
		output.put_u32(data.size())
		output.put_data(data)
	return output.data_array


func _output_tick(original: int) -> int:
	return _lead_ticks + maxi(0, original - _trim_ticks)


func _find_trim(source: Reader, sync: Sync, last: int, threshold: float) -> int:
	# The preview clamps aligned events at zero before applying the manual delay.
	var low := 0
	var high := last + 1
	while high - low > 1:
		var mid := (low + high) >> 1
		if sync.map_seconds(source.seconds_at(mid)) <= threshold + TIME_EPSILON:
			low = mid
		else:
			high = mid
	return low


func _build_tempos(source: Reader, sync: Sync, ppqn: int, audio_offset: float) -> void:
	var last := 0
	for track in source.tracks:
		last = maxi(last, track.end_tick)
	# Relative to the recording, a positive audio delay advances every MIDI event.
	_trim_ticks = _find_trim(source, sync, last, maxf(0.0, audio_offset))
	if _trim_ticks >= last:
		_error_key = "midi_before_start"
		return
	var lead := maxf(0.0, sync.map_seconds(0.0)) - audio_offset
	_lead_ticks = maxi(1, roundi(lead / source.seconds_at(1))) if lead > TIME_EPSILON else 0
	# The composed timing curve is linear between changes in either clock.
	var boundaries := source.tempo_ticks()
	for i in sync.offsets.size():
		var tick := source.tick_at(float(i * Sync.STEP) / Sync.FPS)
		if tick >= last:
			break
		boundaries.append(tick)
	boundaries.append(last)
	boundaries.sort()

	var previous := 0
	var elapsed_us := 0.0
	for original in boundaries:
		var tick := _output_tick(original)
		if tick <= previous:
			continue
		var aligned := maxf(0.0, sync.map_seconds(source.seconds_at(original)))
		var target_us := (aligned - audio_offset) * 1000000.0
		# Use absolute time to carry rounding error into the next segment.
		var tempo := roundi((target_us - elapsed_us) * ppqn / (tick - previous))
		if tempo < 1 or tempo > 0xffffff:
			_error_key = "midi_tempo"
			return
		if _tempos.is_empty() or tempo != _tempos[-1]:
			_tempo_ticks.append(previous)
			_tempos.append(tempo)
		elapsed_us += float(tempo) * (tick - previous) / ppqn
		previous = tick
	if _tempos.is_empty():
		_error_key = "midi_empty"


func _encode_track(track: Reader.Track, conductor: bool) -> PackedByteArray:
	var data := PackedByteArray()
	var previous := 0
	var tempo_index := 0
	# A final sentinel flushes any changes past the conductor's original end.
	for i in track.ticks.size() + 1:
		var final := i == track.ticks.size()
		var tick := _output_tick(track.end_tick if final else track.ticks[i])
		var message: PackedByteArray
		if not final:
			message = track.message(i)
			if track.ticks[i] == 0 and message[0] == 0xff:
				tick = previous # Keep track names and initial signatures at the start.
		if conductor:
			while tempo_index < _tempos.size() and (final or _tempo_ticks[tempo_index] <= tick):
				var at := _tempo_ticks[tempo_index]
				_delta(data, at - previous)
				var us := _tempos[tempo_index]
				data.append_array(PackedByteArray([0xff, 0x51, 3, us >> 16, (us >> 8) & 255, us & 255]))
				previous = at
				tempo_index += 1
		if final:
			_delta(data, maxi(0, tick - previous))
			data.append_array(PackedByteArray([0xff, 0x2f, 0]))
		else:
			_delta(data, tick - previous)
			data.append_array(message)
			previous = tick
	return data


func _delta(data: PackedByteArray, ticks: int) -> void:
	if ticks < 0 or ticks > MAX_DELTA:
		_error_key = "midi_gap"
		return
	for shift in [21, 14, 7]:
		if ticks >= (1 << shift):
			data.append(0x80 | ((ticks >> shift) & 127))
	data.append(ticks & 127)
