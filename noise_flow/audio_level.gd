extends RefCounted

const BeatDetector = preload("res://noise_flow/beat_detector.gd")
const CACHE := &"_noise_flow_map"
const STEP := 1.0 / BeatDetector.FPS
const MIN_FLASH := 0.04

var stream: AudioStream
var beats: BeatDetector.Map
var _worker := Thread.new()
var _job: BeatDetector


func _init(recording: AudioStream) -> void:
	stream = recording
	if stream.has_meta(CACHE):
		beats = stream.get_meta(CACHE)
		return
	beats = BeatDetector.Map.new()
	_job = BeatDetector.new()
	if _worker.start(_job.run.bind(stream)) != OK:
		_job.run(stream)


func poll() -> bool:
	if not _job:
		return false
	if _worker.is_alive():
		return _job.collect(beats)
	if _worker.is_started():
		_worker.wait_to_finish()
	var changed := _job.collect(beats)
	_job = null
	if beats.blocks > 0:
		stream.set_meta(CACHE, beats)
	return changed


func close() -> void:
	if _job:
		_job.cancel()
		if _worker.is_started():
			_worker.wait_to_finish()
		_job = null


# Evaluate on the source clock so pausing, seeking and changing the sliders
# all reproduce the same envelope. Overlapping peaks never sum to saturation.
static func event_level(times: PackedFloat64Array, intensities: PackedFloat32Array,
		seconds: float, attack: int, release: int) -> float:
	var rise := attack * 0.001
	var peak := maxf(MIN_FLASH, rise)
	var end := peak + release * 0.001
	var level := 0.0
	for i in range(times.bsearch(seconds, false) - 1, -1, -1):
		var age := seconds - times[i]
		if age >= end:
			break
		var strength := intensities[i]
		if age < rise:
			strength *= smoothstep(0.0, rise, age)
		elif age > peak:
			strength *= 1.0 - smoothstep(peak, end, age)
		level = maxf(level, strength)
	return level
