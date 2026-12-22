extends RefCounted

const FFT = preload("res://music/windowed_fft.gd")
const MIN_HZ := 20.0
const MAX_HZ := 20000.0
const FLOOR_DB := -66.0
const RATE := 44100.0
const DEPTH := 5
const WINDOW := FFT.N << DEPTH
const RMS_FRAMES := 2048
const STAGES := [5, 4, 2, 0]

var overall := 0.0
var silent := true
var _fft := FFT.new()
var _stream: AudioStream
var _decoder: AudioStreamPlayback
var _center := -WINDOW
var _buffers: Array[PackedVector2Array] = []
var _power := PackedFloat32Array()
var _low_bins := PackedFloat64Array()
var _high_bins := PackedFloat64Array()
var _ends := PackedInt32Array()


func _init(stream: AudioStream) -> void:
	_stream = stream
	_decoder = stream.instantiate_playback()
	_power.resize(FFT.HALF + 1)
	for level in DEPTH + 1:
		var buffer := PackedVector2Array()
		buffer.resize((WINDOW >> level) + 4)
		_buffers.append(buffer)


static func frequency(fraction: float) -> float:
	return MIN_HZ * pow(MAX_HZ / MIN_HZ, fraction)


static func fraction_at(hz: float) -> float:
	return log(hz / MIN_HZ) / log(MAX_HZ / MIN_HZ)


static func _level(power: float) -> float:
	if power <= 0.0:
		return 0.0
	return clampf((linear_to_db(sqrt(power)) - FLOOR_DB) / -FLOOR_DB, 0.0, 1.0)


func _plan_bands(count: int) -> void:
	# The logarithmic edges and FFT windows only depend on the bar count.
	_low_bins.resize(count)
	_high_bins.resize(count)
	_ends.clear()
	var band := 0
	var low := MIN_HZ
	for level: int in STAGES:
		var rate := RATE / (1 << level)
		var limit := MAX_HZ if level == 0 else rate * 0.2
		while band < count:
			var high := frequency(float(band + 1) / count)
			if high > limit:
				break
			_low_bins[band] = low * FFT.N / rate
			_high_bins[band] = high * FFT.N / rate
			low = high
			band += 1
		_ends.append(band)


func measure(seconds: float, count: int) -> PackedFloat32Array:
	var levels := PackedFloat32Array()
	levels.resize(count)
	if not _decoder:
		return levels
	_read_window(roundi(seconds * RATE / (1 << DEPTH)) << DEPTH)
	# Short-term stereo RMS is independent of how many bars are displayed.
	var first := 4 + ((WINDOW - RMS_FRAMES) >> 1)
	var energy := 0.0
	for i in range(first, first + RMS_FRAMES):
		energy += _buffers[0][i].length_squared()
	overall = _level(energy / (2.0 * RMS_FRAMES))
	silent = energy == 0.0
	if silent:
		return levels
	if _low_bins.size() != count:
		_plan_bands(count)
	# Bass needs finer bins, treble needs shorter transients. All four
	# windows are centered on the same playback time, including paused seeks.
	var band := 0
	for stage in STAGES.size():
		var level: int = STAGES[stage]
		var end := _ends[stage]
		if end == band:
			continue
		var samples := _buffers[level]
		_fft.transform(samples, 4 + (((WINDOW >> level) - FFT.N) >> 1))
		# L + iR packs both channels into one FFT. Summing mirrored powers
		# keeps stereo energy even when the channels are opposite in phase.
		for k in range(floori(_low_bins[band]), ceili(_high_bins[end - 1]) + 1):
			_power[k] = (_fft.bins[k].length_squared() + _fft.bins[FFT.N - k].length_squared()) \
				* (4.0 / (FFT.N * FFT.N))
		while band < end:
			levels[band] = _level(_band_power(_low_bins[band], _high_bins[band]))
			band += 1
	return levels


func _band_power(low: float, high: float) -> float:
	# Interpolate bands narrower than one bin instead of rounding several
	# neighboring bars to the same frequency.
	if high - low < 1.0:
		var center := (low + high) * 0.5
		var k := floori(center)
		return lerpf(_power[k], _power[k + 1], center - k)
	var peak := 0.0
	for k in range(ceili(low), ceili(high)):
		peak = maxf(peak, _power[k])
	return peak


func _read_window(center: int) -> void:
	var count := center - _center
	if count == 0:
		return
	var audio := PackedVector2Array()
	if count < 0 or count >= WINDOW:
		# The look-ahead window can exhaust the decoder before playback ends.
		# A spent decoder may return an empty first block on restart.
		if _center != -WINDOW and not _decoder.is_playing():
			_decoder = _stream.instantiate_playback()
		var start := center - (WINDOW >> 1)
		for buffer in _buffers:
			buffer.fill(Vector2.ZERO)
		_decoder.start(maxi(start, 0) / RATE)
		audio.resize(maxi(-start, 0))
		count = WINDOW
	_center = center
	# A separate decoder never changes the audible voice. Keep only the
	# overlapping samples, and zero-pad outside the file at both ends.
	audio.append_array(_decoder.mix_audio(AudioServer.get_mix_rate() / RATE, count - audio.size()))
	audio.resize(count)
	var samples := _buffers[0].slice(count)
	samples.append_array(audio)
	_buffers[0] = samples
	for level in range(1, DEPTH + 1):
		# Low-pass before each 2:1 decimation. The extra four samples in
		# each buffer carry the filter history across consecutive reads.
		var start := samples.size() - count
		count >>= 1
		var reduced := _buffers[level].slice(count)
		var offset := reduced.size()
		reduced.resize(offset + count)
		for j in count:
			var i := start + j * 2
			reduced[offset + j] = (samples[i] + samples[i - 4] + (samples[i - 1] + samples[i - 3]) * 4.0
				+ samples[i - 2] * 6.0) / 16.0
		_buffers[level] = reduced
		samples = reduced
