extends RefCounted

## Common time base for the renderer, player and seek bar, in seconds.
class Note:
	var pitch: int
	var track: int
	var velocity: int
	var start: float
	var end: float

	func _init(key: int, part: int, strength: int, onset: float, release: float) -> void:
		pitch = key
		track = part
		velocity = strength
		start = onset
		end = release


const Texts = preload("res://resources/localization.gd")

# Keep names from the file separate from the generated part of the caption.
# The sync worker can share this metadata without reading the active language.
class TrackPart:
	var title: String
	var fallback_number: int
	var port: int
	var channel: int

	func display_name(messages: Texts.Messages) -> String:
		var name := title
		if fallback_number:
			name = messages.track_name.format({"number": fallback_number})
		var pattern := messages.port_channel_name if port else messages.channel_name
		var part := pattern.format({"port": port, "number": channel})
		return messages.track_channel_name.format({"channel": part, "name": name}) if name else part


var notes: Array[Note] = []
var parts: Array[TrackPart] = []
var _preview := false
var tracks := PackedStringArray():
	get:
		if _preview:
			return PackedStringArray([Texts.messages.preview_left, Texts.messages.preview_right])
		if parts.is_empty():
			return tracks
		var names := PackedStringArray()
		for part in parts:
			names.append(part.display_name(Texts.messages))
		return names
var duration := 0.0
var low := 21
var high := 108
var _latest_ends := PackedFloat64Array()


func prepare() -> void:
	notes.sort_custom(func(a: Note, b: Note) -> bool: return a.start < b.start)
	index_sorted_notes()


func index_sorted_notes() -> void:
	_latest_ends.clear()
	var latest := 0.0
	for note in notes:
		low = mini(low, note.pitch)
		high = maxi(high, note.pitch)
		latest = maxf(latest, note.end)
		_latest_ends.append(latest)
	duration = latest + 0.5


## The prefix maximum keeps sustained notes in view after a seek.
func first_at(seconds: float) -> int:
	return _latest_ends.bsearch(seconds)


func make_preview() -> void:
	_preview = true
	var chords := [
		[38, 45, 53, 60, 65, 69, 76, 81], [34, 41, 53, 62, 65, 70, 77, 84],
		[41, 48, 57, 60, 64, 69, 76, 81], [36, 43, 52, 59, 64, 67, 74, 79],
		[38, 45, 53, 60, 65, 69, 77, 81], [34, 41, 50, 57, 62, 65, 74, 77],
		[31, 38, 46, 53, 58, 62, 70, 74], [33, 40, 52, 55, 61, 64, 69, 76],
	]
	var pattern := [3, 4, 5, 6, 7, 6, 5, 4]
	for i in chords.size():
		var chord: Array = chords[i]
		var t := i * 2.4
		notes.append(Note.new(chord[0], 0, 78, t, t + 1.05))
		notes.append(Note.new(chord[1], 0, 58, t + 0.3, t + 1.08))
		notes.append(Note.new(chord[2], 0, 66, t + 0.6, t + 1.62))
		notes.append(Note.new(chord[1], 0, 60, t + 1.5, t + 2.26))
		notes.append(Note.new(chord[0] + 12, 0, 56, t + 1.8, t + 2.34))
		notes.append(Note.new(chord[6], 1, 72, t, t + 0.74))
		for j in pattern.size():
			var key: int = chord[pattern[j]]
			var onset := t + 0.3 * j
			notes.append(Note.new(key, 1, 75 if j % 4 == 0 else 60, onset, onset + 0.44))
	notes.append(Note.new(38, 0, 65, 19.2, 21.2))
	for key in [45, 53, 60, 65, 69, 76]:
		notes.append(Note.new(key, 1, 52, 19.2, 21.2))
	prepare()
