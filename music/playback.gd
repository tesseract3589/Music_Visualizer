extends AudioStreamPlayer

const AudioLoader = preload("res://music/audio_loader.gd")
const MediaPath = preload("res://media_path.gd")

## The MIDI timeline is silent. Only an explicitly attached recording can play.
var time := 0.0
var running := false
var audio_path := ""
var audio_name: String:
	get:
		return MediaPath.filename(audio_path)
var offset := 0.0
var audio_only := false
var _delay: float:
	get:
		return 0.0 if audio_only else maxf(offset, 0.0)
var midi_time: float:
	get:
		return time + minf(offset, 0.0)
var audio_time: float:
	get:
		return time - _delay
var duration: float:
	get:
		if audio_only:
			return stream.get_length() if stream else 0.0
		var end := _midi_duration - minf(offset, 0.0)
		return maxf(end, stream.get_length() + _delay if stream else 0.0)

var _midi_duration := 0.0
var _latency := 0.0


func set_audio_only(enabled: bool) -> void:
	if enabled == audio_only:
		return
	var position := audio_time
	audio_only = enabled
	# Translate the paused position between the audio and MIDI timelines.
	if not stream or position < 0.0 or position >= stream.get_length():
		seek_to(clampf(position, 0.0, duration))
	elif running or time > 0.0:
		time = position + _delay


func set_duration(seconds: float) -> void:
	running = false
	offset = 0.0
	_midi_duration = seconds
	seek_to(0.0)


## Switch visual timelines without restarting a playing recording. When
## removing a positive delay, keep the currently audible sample in place.
func update_timing(seconds: float, shift: float) -> void:
	var position := audio_time
	_midi_duration = seconds
	offset = shift
	if audio_only:
		return
	if position >= 0.0 and (running or time > 0.0):
		time = position + maxf(0.0, offset)
	if position < 0.0 or time >= duration:
		seek_to(clampf(position + maxf(0.0, offset), 0.0, duration))


func attach(path: String) -> bool:
	var recording := AudioLoader.load_file(path)
	if not recording or recording.get_length() <= 0:
		return false
	stop()
	stream = recording
	offset = 0.0
	audio_path = MediaPath.stored(path)
	_latency = AudioServer.get_output_latency()
	seek_to(0.0 if audio_only else time)
	return true


func detach() -> void:
	stop()
	stream = null
	offset = 0.0
	audio_path = ""
	seek_to(time)


func set_offset(seconds: float) -> void:
	var previous := offset
	offset = clampf(snappedf(seconds, 0.001), -10.0, 10.0) if stream else 0.0
	# A negative offset moves the visual playhead only. Keep audio continuous
	# while the user adjusts the tiles against a playing recording.
	if time >= duration or maxf(previous, 0.0) != maxf(offset, 0.0):
		seek_to(time)


func pause() -> void:
	# Cancel a delayed start as well as any sound already playing.
	running = false
	stop()


func toggle() -> void:
	if running:
		pause()
		return
	if stream and OS.has_feature("mobile"):
		# The output route may have changed while the app was suspended.
		_latency = AudioServer.get_output_latency()
	running = true
	seek_to(0.0 if time >= duration else time)


func seek_to(seconds: float) -> void:
	stop()
	time = clampf(seconds, 0.0, duration)
	if time >= duration:
		running = false
	if running and stream and audio_time >= 0 and audio_time < stream.get_length():
		play(audio_time)


func advance(delta: float) -> void:
	if not running:
		return
	if playing:
		# Mix callbacks advance in blocks. Interpolate between them and guard
		# against an older block being reported immediately after a seek.
		var clock := get_playback_position() + AudioServer.get_time_since_last_mix() - _latency
		time = maxf(time, clock + _delay)
	else:
		var waiting := audio_time < 0
		time += delta
		if waiting and audio_time >= 0 and stream and audio_time < stream.get_length():
			play(audio_time)
	if time >= duration:
		seek_to(duration)
