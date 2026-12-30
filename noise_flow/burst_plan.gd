extends RefCounted

## Plan the full lifetime of each burst, including repeated notes, before drawing it.
const Song = preload("res://music/song.gd")
const Settings = preload("res://scene_settings.gd")
const FastRandom = preload("res://effects/fast_random.gd")
const AudioLevel = preload("res://noise_flow/audio_level.gd")
const REPEAT := 1.0
const SPAN := 12.0
const GROUP_SIZE := 8


class Pulse:
	var start: float
	var seed_index: int
	var intensity: float
	var amount: int

	func _init(at: float, index: int, strength: float) -> void:
		start = at
		seed_index = index & FastRandom.MASK
		intensity = strength


var events: Array[Pulse] = []
var times := PackedFloat64Array()
var intensities := PackedFloat32Array()
var group_totals := PackedInt32Array()
var begin := INF
var end := -INF
var limits := Vector2i.ZERO
var muted := {}
var sensitivity := -1.0


func build(now: float, window: float, capacity: int, song: Song, beats: AudioLevel.BeatDetector.Map,
		prefs: Settings) -> void:
	begin = floorf(now / SPAN) * SPAN
	end = begin + SPAN
	limits = Vector2i(prefs.flow_min_particles, prefs.flow_max_particles)
	muted = prefs.muted.duplicate()
	sensitivity = prefs.flow_sensitivity
	events.clear()
	# One extra lifetime on either side gives every visible event the same
	# neighbors, including after a seek or when crossing a planning boundary.
	var first := begin - 2.0 * window
	var last := end + window
	if beats:
		_add_beats(beats, first, last)
	else:
		_add_notes(song, first, last)
	times.resize(events.size())
	intensities.resize(events.size())
	for i in events.size():
		var event := events[i]
		times[i] = event.start
		intensities[i] = event.intensity
		event.amount = roundi(lerpf(limits.x, limits.y, event.intensity))
	_allocate(window, capacity)
	group_totals.resize(events.size() + 1)
	for i in events.size():
		group_totals[i + 1] = group_totals[i] + ceili(float(events[i].amount) / GROUP_SIZE)


func _add_notes(song: Song, first: float, last: float) -> void:
	for i in range(song.first_at(first), song.notes.size()):
		var note := song.notes[i]
		if note.start >= last:
			break
		if muted.has(note.track):
			continue
		var start_index := maxi(0, ceili((first - note.start) / REPEAT))
		var until := ceili((minf(note.end, last) - note.start) / REPEAT)
		for k in range(start_index, until):
			events.append(Pulse.new(note.start + k * REPEAT, i * 131 + k * 769, note.velocity / 127.0))
	events.sort_custom(func(a: Pulse, b: Pulse):
		return a.start < b.start or (a.start == b.start and a.seed_index < b.seed_index)
	)


func _add_beats(beats: AudioLevel.BeatDetector.Map, first: float, last: float) -> void:
	var threshold := lerpf(0.90, 0.025, pow(sensitivity, 0.6))
	for i in range(beats.times.bsearch(first), beats.times.bsearch(last)):
		if beats.strengths[i] >= threshold:
			var block := roundi(beats.times[i] / AudioLevel.STEP)
			events.append(Pulse.new(beats.times[i], block * 131, beats.intensities[i]))


func _allocate(window: float, capacity: int) -> void:
	# At every onset reserve one particle per event, then share the remainder
	# in proportion to each event's requested extras. Only a completely full
	# screen of single particles can exhaust the first reservation.
	var scales := PackedFloat64Array()
	scales.resize(events.size())
	var first := 0
	var active := 0
	var extras := 0
	for i in events.size():
		while first < i and times[first] <= times[i] - window:
			if events[first].amount:
				active -= 1
				extras -= events[first].amount - 1
			first += 1
		if active == capacity:
			events[i].amount = 0
		else:
			active += 1
			extras += events[i].amount - 1
		scales[i] = minf(1.0, float(capacity - active) / extras) if extras else 1.0

	# Sliding minimum across each burst's *future* lifetime. Fix its size once
	# at birth, so a later chord never removes a strand that's already visible.
	var queue := PackedInt32Array()
	queue.resize(events.size())
	var head := 0
	var tail := 0
	for i in range(events.size() - 1, -1, -1):
		while head < tail and times[i] <= times[queue[head]] - window:
			head += 1
		while head < tail and scales[queue[tail - 1]] >= scales[i]:
			tail -= 1
		queue[tail] = i
		tail += 1
		var event := events[i]
		if event.amount > 1:
			event.amount = 1 + floori((event.amount - 1) * scales[queue[head]])
