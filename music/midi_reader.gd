extends RefCounted

## Standard MIDI file reader. All tracks are read in ticks before applying the
## global tempo map, including tempo changes from a separate conductor track.
const Song = preload("res://music/song.gd")
const MAX_BYTES := 64 * 1024 * 1024

## Retain the file's physical tracks, including empty and conductor tracks.
## Messages exclude delta times, tempo and end-of-track, which export rebuilds.
class Track:
	var ticks := PackedInt64Array()
	var offsets := PackedInt32Array([0])
	var data := PackedByteArray()
	var end_tick := 0

	func append(tick: int, message: PackedByteArray) -> void:
		ticks.append(tick)
		data.append_array(message)
		offsets.append(data.size())

	func message(index: int) -> PackedByteArray:
		return data.slice(offsets[index], offsets[index + 1])


var messages := preload("res://resources/messages.tres")
# Empty or customized messages must not change parsing or export decisions.
var _error_key := ""
var error: String:
	get:
		return messages.get(_error_key) if _error_key else ""

var tracks: Array[Track] = []
var format: int
var division: int
var _bytes: PackedByteArray
var _pos := 0
var _limit := 0
var _tempos: Array[Vector2i] = []
var _ticks := PackedInt64Array()
var _times := PackedFloat64Array()
var _rates := PackedFloat64Array()


func read_file(path: String) -> Song:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file:
		_error_key = "midi_open"
		return null
	if file.get_length() > MAX_BYTES:
		_error_key = "midi_size"
		return null
	return parse(file.get_buffer(file.get_length()))


func parse(data: PackedByteArray) -> Song:
	_error_key = ""
	_bytes = data
	_limit = data.size()
	_pos = 0
	_tempos.clear()
	tracks.clear()
	var song := Song.new()
	if _limit < 14 or _uint(4) != 0x4d546864: # MThd
		_error_key = "midi_invalid"
		return null
	var length := _uint(4)
	format = _uint(2)
	var count := _uint(2)
	division = _uint(2)
	if length < 6 or length + 8 > _limit or division == 0 or count == 0:
		_error_key = "midi_header"
		return null
	if format > 1:
		_error_key = "midi_format"
		return null
	_pos = 8 + length
	var part := 0
	while part < count and _error_key.is_empty():
		_limit = data.size()
		var kind := _uint(4)
		length = _uint(4)
		if not _error_key.is_empty() or _pos + length > _limit:
			_error_key = "midi_track"
			return null
		_limit = _pos + length
		if kind == 0x4d54726b: # MTrk
			_read_track(song)
			part += 1
		_pos = _limit
	if not _error_key.is_empty():
		return null
	if song.notes.is_empty():
		_error_key = "midi_no_notes"
		return null
	_build_clock()
	if not _error_key.is_empty():
		return null
	for note in song.notes:
		note.start = seconds_at(int(note.start))
		note.end = maxf(note.start + 0.025, seconds_at(int(note.end)))
	song.prepare()
	_bytes = PackedByteArray()
	return song


func _read_track(song: Song) -> void:
	var track := Track.new()
	tracks.append(track)
	var tick := 0
	var running := 0
	var title := ""
	var first_note := song.notes.size()
	var held := {} # port, channel and pitch -> queue of overlapping note-ons
	var port := 0
	var has_port := false
	var parts := {} # Only parts with note-ons get a visual row.
	while _pos < _limit and _error_key.is_empty():
		tick += _vlq()
		var start := _pos
		var status := _uint(1)
		if status < 0x80:
			if running == 0:
				_error_key = "midi_event"
				return
			status = running
			_pos -= 1
		elif status < 0xf0:
			running = status
		else:
			running = 0
		if status == 0xff:
			var meta := _uint(1)
			var size := _vlq()
			if _pos + size > _limit:
				_error_key = "midi_meta"
				return
			if meta == 0x2f:
				break
			if meta == 0x51 and size == 3:
				var tempo := _uint(3)
				if tempo > 0:
					_tempos.append(Vector2i(tick, tempo))
			else:
				if meta == 3:
					title = _bytes.slice(_pos, _pos + mini(size, 256)).get_string_from_ascii().strip_edges()
				elif meta == 0x21 and size == 1:
					port = _bytes[_pos]
					has_port = true
				_pos += size
				track.append(tick, _bytes.slice(start, _pos))
			continue
		if status == 0xf0 or status == 0xf7:
			var size := _vlq()
			_pos += size
			if _pos > _limit:
				_error_key = "midi_system"
				return
			track.append(tick, _bytes.slice(start, _pos))
			continue
		if status >= 0xf0:
			_error_key = "midi_status"
			return
		var event := status >> 4
		var part := (port << 4) | (status & 15)
		var key := _uint(1)
		var value := 0 if event == 12 or event == 13 else _uint(1)
		# Some exporters write an out-of-range instrument ID in the single
		# program byte. Keep its delta time, but never re-emit the invalid ID.
		if event == 12 and key > 127:
			continue
		if key > 127 or value > 127:
			_error_key = "midi_data"
			return
		# An inserted tempo message cancels running status in format 0.
		var message := PackedByteArray([status, key])
		if event != 12 and event != 13:
			message.append(value)
		track.append(tick, message)
		var id := part * 128 + key
		if event == 9 and value > 0:
			parts[part] = 0
			var note := Song.Note.new(key, part, value, tick, -1)
			song.notes.append(note)
			if not held.has(id):
				held[id] = []
			held[id].append(note)
		elif event == 8 or event == 9:
			# Tiles represent physical key holds. Sustain changes the sound of
			# the recording, not when the pianist releases each key.
			if held.has(id) and not held[id].is_empty():
				var note: Song.Note = held[id].pop_front()
				note.end = tick
		elif event == 11 and (key == 120 or key == 123):
			for k in held:
				if (k >> 7) == part:
					for note in held[k]:
						note.end = tick
					held[k].clear()
	track.end_tick = tick
	if first_note == song.notes.size():
		return
	# Keep physical tracks intact for export. Both formats may multiplex
	# several ports/channels in one track or reuse a channel in another.
	var ordered := parts.keys()
	ordered.sort()
	if title.is_empty() and format == 1 and ordered.size() > 1:
		title = messages.track_name.format({"number": tracks.size()})
	for part in ordered:
		parts[part] = song.tracks.size()
		var pattern := messages.port_channel_name if has_port else messages.channel_name
		var channel := pattern.format({"port": (part >> 4) + 1, "number": (part & 15) + 1})
		song.tracks.append(messages.track_channel_name.format({"name": title, "channel": channel}) if title else channel)
	for i in range(first_note, song.notes.size()):
		var note := song.notes[i]
		note.track = parts[note.track]
		if note.end < 0:
			note.end = tick


func _build_clock() -> void:
	_ticks = PackedInt64Array([0])
	_times = PackedFloat64Array([0.0])
	_rates = PackedFloat64Array([0.5 / division])
	if division & 0x8000: # SMPTE frames per second and ticks per frame
		var fps := 256 - (division >> 8)
		var sub := division & 255
		if fps not in [24, 25, 29, 30] or sub == 0:
			_error_key = "midi_timing"
			return
		_rates[0] = 1.0 / ((30000.0 / 1001.0 if fps == 29 else float(fps)) * sub)
		return
	_tempos.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x)
	for tempo in _tempos:
		if tempo.x > _ticks[-1]:
			_times.append(_times[-1] + (tempo.x - _ticks[-1]) * _rates[-1])
			_ticks.append(tempo.x)
			_rates.append(0)
		_rates[-1] = tempo.y / (1000000.0 * division)


func seconds_at(tick: int) -> float:
	var index := _ticks.bsearch(tick, false) - 1
	return _times[index] + (tick - _ticks[index]) * _rates[index]


func tick_at(seconds: float) -> int:
	var index := _times.bsearch(seconds, false) - 1
	return _ticks[index] + roundi((seconds - _times[index]) / _rates[index])


func tempo_ticks() -> PackedInt64Array:
	return _ticks.duplicate()


func _uint(size: int) -> int:
	if _pos + size > _limit:
		_error_key = "midi_truncated"
		return 0
	var result := 0
	for i in size:
		result = (result << 8) | _bytes[_pos]
		_pos += 1
	return result


func _vlq() -> int:
	var result := 0
	for i in 4:
		var byte := _uint(1)
		result = (result << 7) | (byte & 127)
		if byte < 128:
			return result
	_error_key = "midi_vlq"
	return 0
