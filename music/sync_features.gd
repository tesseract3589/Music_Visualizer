extends RefCounted

## Read-only, offline spectral analysis. One FFT every 20 ms. Store only
## pitches in the score, including the first overtone where available.
const RATE := 8000
const FPS := 50
const FFT = preload("res://music/windowed_fft.gd")
const N := FFT.N
const HOP := int(RATE / FPS)
const HALF := N >> 1
const BLOCK := 128

var _fft := FFT.new()
var _frequencies := PackedInt32Array()
var _pitches := PackedInt32Array()
var _history := PackedFloat32Array()


func extract(source: AudioStream, pitches: Array, report: Callable) -> Array[PackedFloat32Array]:
	var frames := ceili(source.get_length() * FPS)
	var features: Array[PackedFloat32Array] = []
	features.resize(128)
	for pitch: int in pitches:
		var bin := roundi(440.0 * pow(2.0, (pitch - 69) / 12.0) * N / RATE)
		if bin < 2 or bin >= HALF - 1:
			continue
		_pitches.append(pitch)
		_frequencies.append(bin)
		features[pitch].resize(frames)
	_history.resize(4 * 128)
	var decoder := source.instantiate_playback()
	if not decoder:
		return []
	decoder.start()
	var ratio := AudioServer.get_mix_rate() / RATE
	var samples := PackedVector2Array()
	samples.resize(HALF)
	for block in range(0, frames + 2, BLOCK):
		if not report.call(block * 0.8 / frames):
			decoder.stop()
			return []
		var count := mini(BLOCK, frames + 2 - block)
		var length := (count - 1) * HOP + N
		var audio := decoder.mix_audio(ratio, length - samples.size())
		for point in audio:
			samples.append(Vector2((point.x + point.y) * 0.5, 0.0))
		samples.resize(length)
		for i in count:
			_fft.transform(samples, i * HOP)
			_measure(features, block + i, _fft.bins)
		samples = samples.slice(count * HOP)
	decoder.stop()
	return features


func _measure(features: Array[PackedFloat32Array], frame: int, bins: PackedVector2Array) -> void:
	# Compare energy 40 ms before/after the putative attack. Log compression
	# makes soft attacks usable in a mastered mix.
	var slot := (frame % 4) * 128
	var floor_energy := 0.0
	for k in range(3, HALF, 4):
		floor_energy += bins[k].length()
	floor_energy *= 1.45 / (HALF / 4.0)
	for i in _pitches.size():
		var pitch := _pitches[i]
		var bin := _frequencies[i]
		var energy := bins[bin].length()
		if bin * 2 < HALF:
			energy += 0.45 * bins[bin * 2].length()
		var value := log(1.0 + 6.0 * energy)
		var rise := value - _history[slot + pitch]
		_history[slot + pitch] = value
		if frame >= 2 and rise > 0.0:
			# Broad attacks raise many frequencies regardless of pitch. Prefer
			# onsets whose fundamental stands out from nearby spectral bins.
			var gap := mini(bin - 1, maxi(3, roundi(bin * 0.16)))
			var sides := bins[bin - gap].length() + bins[mini(HALF, bin + gap)].length()
			var tone := bins[bin].length() / (0.08 + maxf(sides * 0.5, floor_energy))
			var clarity := smoothstep(0.65, 2.2, tone)
			features[pitch][frame - 2] = minf(rise, 2.5) * (0.18 + 0.82 * clarity)
