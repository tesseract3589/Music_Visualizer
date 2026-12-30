extends RefCounted

## Offline analysis. Publish complete sections, including a short look-ahead for
## peak picking, so the start of the song is available while the rest is scanned.
const FPS := 100
const SECTION := 2 * FPS
const HISTORY := 50
const MIN_GAP := 14
const RATE := 24000
const FRAMES := RATE / FPS


class Map:
	var blocks := 0
	var times := PackedFloat64Array()
	var strengths := PackedFloat32Array()
	var intensities := PackedFloat32Array()

	func append(section: Map) -> void:
		blocks += section.blocks
		times.append_array(section.times)
		strengths.append_array(section.strengths)
		intensities.append_array(section.intensities)


var _mutex := Mutex.new()
var _cancelled := false
var _pending: Array[Map] = []
var _low := Vector2.ZERO
var _mid := Vector2.ZERO
var _low_mix := 1.0 - exp(-TAU * 160.0 / RATE)
var _mid_mix := 1.0 - exp(-TAU * 2400.0 / RATE)
var _reference := Vector3.ZERO
var _flux := PackedFloat32Array()
var _previous_rms := 0.0


func cancel() -> void:
	_mutex.lock()
	_cancelled = true
	_mutex.unlock()


func collect(result: Map) -> bool:
	_mutex.lock()
	var sections := _pending
	_pending = []
	_mutex.unlock()
	for section in sections:
		result.append(section)
	return not sections.is_empty()


func run(source: AudioStream) -> void:
	var decoder := source.instantiate_playback()
	if not decoder:
		return
	decoder.start()
	var ratio := AudioServer.get_mix_rate() / RATE
	var blocks := ceili(source.get_length() * FPS)
	var levels := PackedFloat32Array()
	var scores := PackedFloat32Array()
	scores.resize(MIN_GAP)
	_flux.resize(HISTORY)
	for start in range(0, blocks, SECTION):
		var count := mini(SECTION, blocks - start)
		while levels.size() < count + MIN_GAP:
			var block := start + levels.size()
			var samples := PackedVector2Array()
			if block < blocks and decoder.is_playing():
				samples = decoder.mix_audio(ratio, FRAMES)
			scores.append(_score(samples, block))
			levels.append(_previous_rms / (_previous_rms + 0.19))
		var section := Map.new()
		section.blocks = count
		_pick_peaks(section, scores, levels, start, count)
		levels = levels.slice(count)
		scores = scores.slice(count)
		_mutex.lock()
		var stop := _cancelled
		if not stop:
			_pending.append(section)
		_mutex.unlock()
		if stop:
			break
	decoder.stop()


func _score(samples: PackedVector2Array, block: int) -> float:
	if samples.is_empty():
		_previous_rms = 0.0
		return 0.0
	# Keep both channels through the crossover so opposite phases cannot cancel.
	var power := Vector3.ZERO
	var total := 0.0
	var low := _low
	var mid := _mid
	for sample in samples:
		low += (sample - low) * _low_mix
		mid += (sample - mid) * _mid_mix
		power.x += low.length_squared()
		power.y += (mid - low).length_squared()
		power.z += (sample - mid).length_squared()
		total += sample.length_squared()
	_low = low
	_mid = mid
	power /= 2.0 * samples.size()
	var rms := Vector3(sqrt(power.x), sqrt(power.y), sqrt(power.z))
	var bands := Vector3(log(1.0 + 60.0 * rms.x), log(1.0 + 60.0 * rms.y), log(1.0 + 90.0 * rms.z))
	var rise := (bands - _reference).max(Vector3.ZERO)
	_reference = bands.max(_reference.lerp(bands, 0.22))
	var flux := rise.dot(Vector3(0.5, 0.3, 0.2))
	var level := sqrt(total / (2.0 * FRAMES))
	# A sharp cut to silence can also create a short high-frequency transient.
	if level < _previous_rms * 0.5:
		flux = 0.0
	_previous_rms = level
	var mean := 0.0
	var squares := 0.0
	for value in _flux:
		mean += value
		squares += value * value
	mean /= HISTORY
	var deviation := sqrt(maxf(0.0, squares / HISTORY - mean * mean))
	_flux[block % HISTORY] = minf(flux, 0.75)
	return maxf(0.0, flux - mean - 0.5 * deviation - 0.002)


func _pick_peaks(section: Map, scores: PackedFloat32Array, levels: PackedFloat32Array,
		start: int, count: int) -> void:
	var strongest := 0.0
	for i in range(MIN_GAP, count + MIN_GAP):
		var score := scores[i]
		if score <= 0.0:
			continue
		var peak := true
		for distance in range(1, MIN_GAP):
			if scores[i - distance] >= score or scores[i + distance] > score:
				peak = false
				break
		if peak:
			section.times.append(float(start + i - MIN_GAP) / FPS)
			section.strengths.append(score)
			strongest = maxf(strongest, score)
	# Every section with attacks retains at least one even at minimum sensitivity.
	for i in section.strengths.size():
		section.strengths[i] /= strongest
		# Size the burst once from local contrast and the unsmoothed onset volume.
		# A quiet passage can have a clear beat without filling the whole screen.
		var offset := roundi(section.times[i] * FPS) - start
		var volume := minf(1.0, levels[offset] / 0.65)
		section.intensities.append(sqrt(section.strengths[i] * volume))
