extends RefCounted

const Song = preload("res://music/song.gd")
const Features = preload("res://music/sync_features.gd")
const FPS := Features.FPS
const STEP := 10 # Audio frames per alignment knot
const RADIUS := 10 * FPS
const WIDTH := 2 * RADIUS + 1
const MAX_CHANGE := 3

const MAX_WORK_BYTES := 160 * 1024 * 1024
const BACK_BIAS := 8 # Encode signed column changes in one byte.

const Texts = preload("res://resources/localization.gd")
var _error_key := ""
var error: String:
	get: return Texts.messages.get(_error_key) if _error_key else ""
var _mutex := Mutex.new()
var _percent := 0
var _cancelled := false
var offsets := PackedFloat32Array()


func cancel() -> void:
	_mutex.lock()
	_cancelled = true
	_mutex.unlock()


func percent() -> int:
	_mutex.lock()
	var result := _percent
	_mutex.unlock()
	return result


func _report(value: float) -> bool:
	_mutex.lock()
	_percent = int(value * 100)
	var proceed := not _cancelled
	_mutex.unlock()
	return proceed


## One instance per background job. The input song and audio stream are
## shared read-only. Only the newly timed copy is passed back to the player.
func run(song: Song, source: AudioStream) -> Song:
	var frames := ceili(source.get_length() * FPS)
	var rows := ceili(song.duration * FPS / STEP) + 1
	var pitches := {}
	var validation := {}
	var previous_row := -1
	var groups := 0
	for note in song.notes:
		pitches[note.pitch] = true
		var row := _row(note.start)
		if row != previous_row:
			groups += 1
			previous_row = row
			if groups % 4 == 2:
				validation[row] = true
	if groups < 16 or frames <= 0:
		_error_key = "sync_few_notes"
		return null
	if frames * pitches.size() * 4 + rows * WIDTH > MAX_WORK_BYTES:
		_error_key = "sync_memory"
		return null

	var features := Features.new().extract(source, pitches.keys(), _report)
	if features.is_empty():
		_error_key = "sync_audio"
		return null
	# Reserve entire time groups, so notes in the same chord cannot leak
	# into the check. Only refit with all attacks if withheld notes agree.
	if not _fit(song, features, frames, rows, validation):
		return null
	if not _consistent(song, features, validation):
		_error_key = "sync_mismatch"
		return null
	if not _fit(song, features, frames, rows, {}):
		return null
	var adjusted := Song.new()
	adjusted.parts = song.parts
	if song.parts.is_empty():
		adjusted.tracks = song.tracks.duplicate()
	for note in song.notes:
		var onset := maxf(0.0, map_seconds(note.start))
		var end := maxf(onset + 0.01, map_seconds(note.end))
		adjusted.notes.append(Song.Note.new(note.pitch, note.track, note.velocity, onset, end))
	# The mapping is strictly increasing. Sorting a second time could
	# shuffle notes within a chord and change which track is drawn on top.
	adjusted.index_sorted_notes()
	return adjusted


func _row(time: float) -> int:
	return floori((roundi(time * FPS) + STEP * 0.5) / STEP)


func _fit(song: Song, features: Array[PackedFloat32Array], frames: int,
		rows: int, withheld: Dictionary) -> bool:
	# Banded dynamic programming: one row for each group of attacks, one
	# column for each possible offset from the duration-based diagonal.
	var phase := 0.90 if withheld.is_empty() else 0.80
	var drift := clampf(frames - song.duration * FPS, -rows * 2, rows * 2)
	var back := PackedByteArray()
	back.resize(rows * WIDTH)
	var previous := PackedFloat32Array()
	previous.resize(WIDTH)
	var cursor := 0
	var base := 0
	for row in rows:
		if row % 8 == 0 and not _report(phase + 0.095 * row / rows):
			return false
		var center := roundi(drift * row / rows)
		var delta := center - base
		base = center
		var scores := PackedFloat32Array()
		scores.resize(WIDTH)
		var weight := 0.0
		while cursor < song.notes.size():
			var note := song.notes[cursor]
			if _row(note.start) != row:
				break
			cursor += 1
			if withheld.has(row):
				continue
			var frame := roundi(note.start * FPS)
			var values := features[note.pitch]
			if values.is_empty():
				continue
			var strength := sqrt(note.velocity / 127.0)
			weight += strength
			var first := frame + center - RADIUS
			for col in range(maxi(-first, 0), mini(frames - first, WIDTH)):
				scores[col] += values[first + col] * strength
		var scale := 1.0 / maxf(weight, 1.0)
		for col in WIDTH:
			var middle := col + delta
			var best := -INF
			var step := 0
			for d in range(maxi(-MAX_CHANGE, -middle), mini(MAX_CHANGE, WIDTH - 1 - middle) + 1):
				var candidate := previous[middle + d] - 0.20 * absi(d) - 0.06 * d * d
				if candidate > best:
					best = candidate
					step = d
			back[row * WIDTH + col] = step + delta + BACK_BIAS
			scores[col] = best + scores[col] * scale
		previous = scores
	var index := 0
	for col in WIDTH:
		if previous[col] > previous[index]:
			index = col
	var raw := PackedFloat32Array()
	raw.resize(rows)
	for row in range(rows - 1, -1, -1):
		raw[row] = index - RADIUS + roundi(drift * row / rows)
		index += back[row * WIDTH + index] - BACK_BIAS
	offsets.clear()
	# Smooth isolated 20 ms fluctuations and retain accelerando/ritardando.
	for row in rows:
		var total := 0.0
		for k in range(-2, 3):
			total += raw[clampi(row + k, 0, rows - 1)] * (3 - absi(k))
		offsets.append(total / (9.0 * FPS))
	return true


## Shared by preview and MIDI export. Trailing events can outlast the notes.
func map_seconds(time: float) -> float:
	var index := minf(time * FPS / STEP, offsets.size() - 1)
	var left := floori(index)
	return time + lerpf(offsets[left], offsets[mini(left + 1, offsets.size() - 1)], index - left)


func _consistent(song: Song, features: Array[PackedFloat32Array], validation: Dictionary) -> bool:
	var matches := 0.0
	var shifted := 0.0
	var count := 0
	var in_bounds := 0
	for note in song.notes:
		if not validation.has(_row(note.start)):
			continue
		var values := features[note.pitch]
		if values.is_empty():
			continue
		count += 1
		var i := roundi(map_seconds(note.start) * FPS)
		if i < 0 or i >= values.size():
			continue
		in_bounds += 1
		matches += values[i]
		# A strong attack must stand out against the same pitch at nearby
		# times. These thresholds are conservative heuristics, not probabilities.
		for dt in [-27, -14, -6, 6, 14, 27]:
			if i + dt >= 0 and i + dt < values.size():
				shifted += values[i + dt] / 6.0
	return count >= 4 and in_bounds >= 0.9 * count and matches > 0.5 * count \
		and matches - shifted > 0.38 * count
