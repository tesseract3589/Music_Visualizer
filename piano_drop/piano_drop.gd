extends Control

const Song = preload("res://music/song.gd")
const SceneSettings = preload("res://scene_settings.gd")
const NoteBatch = preload("res://piano_drop/note_batch.gd")
const FastRandom = preload("res://effects/fast_random.gd")
const Keyboard = preload("res://piano_drop/keyboard.gd")
const ImpactLight = preload("res://piano_drop/impact_light.gd")
const BLACK := [1, 3, 6, 8, 10]
const BASE_LOOKAHEAD := 3.9
const BATCH_SECONDS := 0.5
const KEY_PRESS := 0.035
const KEY_RELEASE := 0.09

var song: Song
var prefs: SceneSettings
var time := 0.0:
	set(value):
		time = value
		_post_roll = 0.0
var _post_roll := 0.0
var visible_seconds: float:
	get:
		return BASE_LOOKAHEAD / prefs.fall_speed
var _keys := {}
var _white_width := 0.0
var _strike := 0.0
var _glow: GradientTexture2D
var _shade: GradientTexture2D
var _tiles := NoteBatch.new()
var _sparks := NoteBatch.new(true)
var _keyboard := Keyboard.new()
var _effects := Node2D.new()
var _impact := ImpactLight.new()
var _hits := {}
# Song indices stay stable across batch changes, track muting and seeks.
var _note_indices := PackedInt32Array()
var _next := 0
var _base_time := 0.0
var _config := []


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_glow = GradientTexture2D.new()
	_glow.width = 128
	_glow.height = 128
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(0.5, 0.5)
	_glow.fill_to = Vector2(1.0, 0.5)
	_glow.gradient = Gradient.new()
	_glow.gradient.offsets = PackedFloat32Array([0.0, 0.24, 0.6, 1.0])
	_glow.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.54),
		Color(1, 1, 1, 0.12), Color(1, 1, 1, 0)])
	_shade = GradientTexture2D.new()
	_shade.width = 4
	_shade.height = 256
	_shade.fill_to = Vector2.DOWN
	_shade.gradient = Gradient.new()
	_shade.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	add_child(_tiles)
	add_child(_impact)
	add_child(_sparks)
	add_child(_keyboard)
	add_child(_effects)
	_effects.draw.connect(_draw_effects)
	resized.connect(_layout)
	_layout()


func set_song(value: Song) -> void:
	song = value
	time = 0
	_layout()


func _layout() -> void:
	if not song or not is_node_ready():
		return
	_config.clear()
	_keys.clear()
	var low := song.low
	var high := song.high
	if low % 12 in BLACK:
		low -= 1
	if high % 12 in BLACK:
		high += 1
	var whites := 0
	for pitch in range(low, high + 1):
		if pitch % 12 not in BLACK:
			whites += 1
	_white_width = size.x / whites
	var height := clampf(_white_width * 5.25, size.y * 0.14, size.y * 0.22)
	_strike = size.y - height
	var x := 0.0
	for pitch in range(low, high + 1):
		if pitch % 12 in BLACK:
			var w := _white_width * 0.61
			_keys[pitch] = Rect2(x - w * 0.5, _strike, w, height * 0.61)
		else:
			_keys[pitch] = Rect2(x, _strike, _white_width, height)
			x += _white_width
	_keyboard.layout(_keys, BLACK, size)
	_impact.layout(_keys, _white_width, _strike, size)
	_effects.queue_redraw()
	queue_redraw()


func _draw() -> void:
	if not song or _keys.is_empty():
		return
	_draw_background()
	draw_rect(Rect2(0, _strike - 3, size.x, size.y - _strike + 3), Color("101114"))
	_sparks.configure_sparks(prefs)
	var config := [song, size, visible_seconds, prefs.mode, prefs.single, prefs.colors,
		prefs.muted, prefs.tile_width, prefs.tile_transparency, prefs.impact_release_ms, prefs.spark_lifetime]
	var changed := config != _config
	if changed or time < _base_time or time >= _base_time + BATCH_SECONDS:
		_rebuild(changed or time < _base_time or time > _base_time + visible_seconds)
		if changed:
			_config = config.duplicate(true)
	_tiles.configure(prefs, _strike / visible_seconds)
	_tiles.animate(time - _base_time, time, prefs)
	_sparks.animate_sparks(time + _post_roll - _base_time)
	_update_keys()


func finish_effects(delta: float) -> void:
	# Let just the last release finish after playback, without extending the song.
	if _impact.visible or (_sparks.visible and _post_roll < prefs.spark_lifetime):
		_post_roll += delta
		queue_redraw()


func _rebuild(reset: bool) -> void:
	# Only revisit the full history after a seek or configuration change.
	# A sustained bass note must not force a rescan from its onset every frame.
	_base_time = time
	var spark_start := time - prefs.spark_lifetime
	var earliest := minf(spark_start, time - maxf(KEY_RELEASE, prefs.impact_release_ms * 0.001))
	var latest := time + visible_seconds + BATCH_SECONDS
	if reset:
		_note_indices.clear()
		_next = song.first_at(earliest)
	else:
		var keep := 0
		for note_index in _note_indices:
			if song.notes[note_index].end >= earliest:
				_note_indices[keep] = note_index
				keep += 1
		_note_indices.resize(keep)
	while _next < song.notes.size():
		var note := song.notes[_next]
		if note.start > latest:
			break
		if note.end >= earliest and not prefs.muted.has(note.track):
			_note_indices.append(_next)
		_next += 1

	var tile_alpha := 1.0 - prefs.tile_transparency
	var emit_sparks := prefs.spark_lifetime > 0.0
	var tiles := _note_indices.size()
	var sparks := 0
	for note_index in _note_indices:
		var note := song.notes[note_index]
		if note.start >= time + BATCH_SECONDS:
			break
		if note.end <= time:
			tiles -= 1
		if emit_sparks and note.start >= spark_start:
			sparks += 1
	_tiles.reserve(tiles if prefs.tile_width > 0.0 and tile_alpha > 0.0 else 0, size)
	_sparks.reserve(sparks, size)
	if not _tiles.visible and not _sparks.visible:
		return
	var index := 0
	var tile_index := 0
	for i in _note_indices.size():
		var note_index := _note_indices[i]
		var note := song.notes[note_index]
		var spark := _sparks.visible and note.start >= spark_start and note.start < time + BATCH_SECONDS
		var tile := _tiles.visible and note.end > time
		if not spark and not tile:
			continue
		var origin := Vector2(_keys[note.pitch].get_center().x, _strike)
		var tint := prefs.tile_color(note.track)
		var data := Color(_tile_width(note.pitch), note.end - note.start, note_index & FastRandom.MASK, note.start - time)
		if tile:
			_tiles.put(tile_index, origin, Color(tint, tile_alpha), data)
			tile_index += 1
		if spark:
			_sparks.put(index, origin, Color(tint, 1.0), data)
			index += 1


func _update_keys() -> void:
	_hits.clear()
	var depths := {}
	var attack := prefs.impact_attack_ms * 0.001
	var release := prefs.impact_release_ms * 0.001
	var clock := time + _post_roll
	var show_light := _impact.begin_frame(prefs.impact_brightness, Vector2(prefs.impact_width, prefs.impact_height))
	for note_index in _note_indices:
		var note := song.notes[note_index]
		if note.start > time:
			break
		if time < note.end:
			_hits[note.pitch] = note
		if prefs.key_depth and time < note.end + KEY_RELEASE:
			depths[note.pitch] = maxf(depths.get(note.pitch, 0.0), _key_depth(note))
		if show_light and clock < note.end + release:
			var level := 1.0
			if attack > 0.0:
				level = smoothstep(0.0, attack, minf(clock, note.end) - note.start)
			if clock >= note.end:
				level *= 1.0 - smoothstep(0.0, release, clock - note.end)
			var tint := prefs.impact_color if prefs.impact_color_mode == SceneSettings.EffectColorMode.CUSTOM else prefs.tile_color(note.track)
			_impact.add_light(note.pitch, tint, level * (0.62 + 0.38 * note.velocity / 127.0))
	_impact.finish_frame()
	_keyboard.update_keys(prefs, _hits, depths)


func _draw_effects() -> void:
	var shadow := Rect2(0, _strike, size.x, 16.0)
	_effects.draw_texture_rect(_shade, shadow, false, Color(0, 0, 0, 0.32))
	_effects.draw_line(Vector2(0, _strike - 2), Vector2(size.x, _strike - 2), Color("8b8d93"), 1.2)


func _draw_background() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
	var alpha := 1.0 - prefs.background_transparency
	if prefs.use_photo and prefs.photo:
		var image_size := prefs.photo.get_size()
		var cover := image_size * maxf(size.x / image_size.x, size.y / image_size.y)
		draw_texture_rect(prefs.photo, Rect2((size - cover) / 2.0, cover), false, Color(1, 1, 1, alpha))
	else:
		draw_rect(Rect2(Vector2.ZERO, size), Color(prefs.background, alpha))
		_halo(self, Vector2(size.x / 2, _strike), Vector2(size.x * 1.6, _strike * 2.1), Color.WHITE, 0.065 * alpha)
	if not prefs.show_guides or prefs.guide_transparency >= 1.0:
		return
	var guide := Color(prefs.guide_tint(), 1.0 - prefs.guide_transparency)
	for pitch in _keys:
		if pitch % 12 == 0:
			var x: float = roundf(_keys[pitch].position.x - prefs.guide_width * 0.5)
			draw_rect(Rect2(x, 0, prefs.guide_width, _strike), guide)


func _tile_width(pitch: int) -> float:
	var width := _white_width * prefs.tile_width
	if pitch % 12 in BLACK:
		# Keep the original 1.3 px inset on either side of a black key.
		return minf(width, maxf(0.0, _keys[pitch].size.x - 2.6))
	return width


func _key_depth(note: Song.Note) -> float:
	# Use the MIDI clock so pausing, seeking and looping need no animation state.
	var press := clampf((minf(time, note.end) - note.start) / KEY_PRESS, 0.0, 1.0)
	var release := smoothstep(note.end, note.end + KEY_RELEASE, time)
	return press * (2.0 - press) * (1.0 - release)


func _halo(canvas: CanvasItem, center: Vector2, extent: Vector2, color: Color, alpha: float) -> void:
	canvas.draw_texture_rect(_glow, Rect2(center - extent / 2, extent), false, Color(color, alpha))
