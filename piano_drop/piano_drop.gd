extends Control

const Song = preload("res://music/song.gd")
const SceneSettings = preload("res://scene_settings.gd")
const FONT = preload("res://assets/font/GhostyRoundGhost-Regular.ttf")
const BLACK := [1, 3, 6, 8, 10]
const BASE_LOOKAHEAD := 3.9
const TRAIL := 0.65
const KEY_PRESS := 0.035
const KEY_RELEASE := 0.09

var song: Song
var prefs: SceneSettings
var time := 0.0
var visible_seconds: float:
	get:
		return BASE_LOOKAHEAD / prefs.fall_speed
var _keys := {}
var _white_width := 0.0
var _strike := 0.0
var _glow: GradientTexture2D
var _shade: GradientTexture2D
var _key_face := StyleBoxFlat.new()
var _tile := StyleBoxFlat.new()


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
	resized.connect(_layout)


func set_song(value: Song) -> void:
	song = value
	time = 0
	_layout()


func _layout() -> void:
	if not song:
		return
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
	queue_redraw()


func _draw() -> void:
	if not song or _keys.is_empty():
		return
	_draw_background()
	var hits := {}
	var depths := {}
	var sparks: Array[Song.Note] = []
	# Change the window of upcoming notes, keeping the strike line at MIDI time.
	var horizon := visible_seconds
	var pixels := _strike / horizon
	for i in range(song.first_at(time - TRAIL), song.notes.size()):
		var note := song.notes[i]
		if note.start > time + horizon:
			break
		if prefs.muted.has(note.track) or note.end < time - TRAIL:
			continue
		if note.start <= time and time < note.end:
			hits[note.pitch] = note
		if prefs.key_depth and note.start <= time and time < note.end + KEY_RELEASE:
			# Overlapping notes share a key. A release must not lift a held key.
			depths[note.pitch] = maxf(depths.get(note.pitch, 0.0), _key_depth(note))
		if time >= note.start and time < note.start + TRAIL:
			sparks.append(note)
		if note.end > time:
			_draw_tile(note, pixels)
	_draw_piano(hits, depths)
	for key in hits:
		var note: Song.Note = hits[key]
		var center: float = _keys[key].get_center().x
		var color := prefs.tile_color(note.track)
		var intensity := (1.0 - prefs.tile_transparency) * (0.62 + 0.38 * note.velocity / 127.0)
		_halo(Vector2(center, _strike), Vector2(160, 118), color, intensity * 0.47)
		_halo(Vector2(center, _strike), Vector2(78, 15), color.lightened(0.5), intensity)
	for note in sparks:
		_draw_sparks(note)


func _draw_background() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
	var alpha := 1.0 - prefs.background_transparency
	if prefs.use_photo and prefs.photo:
		var image_size := prefs.photo.get_size()
		var cover := image_size * maxf(size.x / image_size.x, size.y / image_size.y)
		draw_texture_rect(prefs.photo, Rect2((size - cover) / 2.0, cover), false, Color(1, 1, 1, alpha))
	else:
		draw_rect(Rect2(Vector2.ZERO, size), Color(prefs.background, alpha))
		_halo(Vector2(size.x / 2, _strike), Vector2(size.x * 1.6, _strike * 2.1), Color.WHITE, 0.065 * alpha)
	var guide := Color.BLACK if prefs.background.get_luminance() * alpha > 0.5 and not prefs.use_photo else Color.WHITE
	for pitch in _keys:
		if pitch % 12 == 0:
			var x: float = roundf(_keys[pitch].position.x)
			draw_line(Vector2(x, 0), Vector2(x, _strike), Color(guide, 0.055), 1.0)


func _draw_tile(note: Song.Note, pixels: float) -> void:
	var key: Rect2 = _keys[note.pitch]
	var w := key.size.x - 2.6
	var bottom := _strike - (note.start - time) * pixels
	var top := bottom - maxf((note.end - note.start) * pixels - 2, 5.0)
	var rect := Rect2(key.get_center().x - w / 2.0, top, w, bottom - top)
	var color := prefs.tile_color(note.track)
	var alpha := 1.0 - prefs.tile_transparency
	if alpha <= 0:
		return
	_tile.bg_color = Color(color, alpha)
	_tile.set_corner_radius_all(roundi(minf(6, minf(w, rect.size.y) * 0.35)))
	_tile.shadow_size = 8
	_tile.shadow_color = Color(color, 0.095 * alpha)
	_tile.set_border_width_all(1)
	_tile.border_color = Color(color.lightened(0.3), alpha)
	draw_style_box(_tile, rect)


func _key_depth(note: Song.Note) -> float:
	# Use the MIDI clock so pausing, seeking and looping need no animation state.
	var press := clampf((minf(time, note.end) - note.start) / KEY_PRESS, 0.0, 1.0)
	var release := smoothstep(note.end, note.end + KEY_RELEASE, time)
	return press * (2.0 - press) * (1.0 - release)


func _draw_piano(hits: Dictionary, depths: Dictionary) -> void:
	draw_rect(Rect2(0, _strike - 3, size.x, size.y - _strike + 3), Color("101114"))
	for black in [false, true]:
		for pitch in _keys:
			if (pitch % 12 in BLACK) != black:
				continue
			var rect: Rect2 = _keys[pitch]
			var color := prefs.key_color(black, hits[pitch].track if hits.has(pitch) else -1)
			if black:
				_black_key(rect, color, depths.get(pitch, 0.0))
			else:
				_white_key(rect, color, pitch, depths)
	var shadow := Rect2(0, _strike, size.x, 16.0)
	draw_texture_rect(_shade, shadow, false, Color(0, 0, 0, 0.32))
	draw_line(Vector2(0, _strike - 2), Vector2(size.x, _strike - 2), Color("8b8d93"), 1.2)


func _white_key(rect: Rect2, color: Color, pitch: int, depths: Dictionary) -> void:
	var depth: float = depths.get(pitch, 0.0)
	var r := rect.grow_individual(-0.7, 0, -0.7, -1)
	_face(r, color.darkened(0.33), 3)
	# The back stays on the strike line as the top covers more of the front lip.
	r.size.y -= 4.0 - 3.2 * depth
	_face(r, color, 3)
	draw_texture_rect(_shade, Rect2(r.position, Vector2(r.size.x, r.size.y * 0.8)), false, Color(0, 0, 0, 0.09))
	if depth > 0.0:
		draw_texture_rect(_shade, Rect2(r.position, Vector2(r.size.x, -r.size.y)), false, Color(0, 0, 0, 0.08 * depth))
		for side in [-1, 1]:
			var neighbor: int = pitch + side
			if neighbor % 12 in BLACK:
				neighbor += side
			var step := depth - float(depths.get(neighbor, 0.0))
			if step > 0.0 and _keys.has(neighbor):
				_edge_shadow(r, side, step)
	if prefs.show_octaves and pitch % 12 == 0:
		var caption := "C%d" % (floori(pitch / 12.0) - 1)
		var ink := Color(0.05, 0.06, 0.08, 0.53) if color.get_luminance() > 0.35 else Color(1, 1, 1, 0.8)
		draw_string(FONT, Vector2(r.position.x, r.end.y - 11), caption,
			HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 12, ink)


func _edge_shadow(rect: Rect2, side: int, depth: float) -> void:
	# A higher white key casts a tapered shadow on the lower key beside it.
	var x := rect.position.x if side < 0 else rect.end.x
	var edge := Vector2(x, rect.end.y - 1.5)
	var width := minf(rect.size.x * 0.22, 4.0)
	draw_polygon(PackedVector2Array([Vector2(x, rect.position.y), edge, edge - Vector2(side * width, 0)]),
		PackedColorArray([Color.TRANSPARENT, Color(0, 0, 0, 0.32 * depth), Color.TRANSPARENT]))


func _black_key(rect: Rect2, color: Color, depth: float) -> void:
	var shadow := rect.grow_individual(1.0 - 0.6 * depth, 0, 2.0 - depth, 3.0 - 2.0 * depth)
	_face(shadow, Color(0, 0, 0, 0.17 - 0.08 * depth), 4)
	_face(rect, Color("090a0b"), 3)
	var face := rect.grow_individual(-1.5, 0, -1.5, -5.0 + 3.2 * depth)
	_face(face, color.lightened(0.11 - 0.05 * depth), 2)
	face.size.y -= 2.0 - 0.8 * depth
	_face(face, color, 2)


func _face(rect: Rect2, color: Color, radius: int) -> void:
	_key_face.bg_color = color
	_key_face.corner_radius_bottom_left = radius
	_key_face.corner_radius_bottom_right = radius
	draw_style_box(_key_face, rect)


func _halo(center: Vector2, extent: Vector2, color: Color, alpha: float) -> void:
	draw_texture_rect(_glow, Rect2(center - extent / 2, extent), false, Color(color, alpha))


func _draw_sparks(note: Song.Note) -> void:
	var t := (time - note.start) / TRAIL
	var center: float = _keys[note.pitch].get_center().x
	var color := prefs.tile_color(note.track)
	for i in 10:
		var seed_value := note.pitch * 13 + i * 7
		var x := center + sin(seed_value * 2.4) * (6.0 + t * 36.0)
		var y := _strike - 2.0 - t * (76.0 + 42.0 * cos(seed_value)) + 34.0 * t * t
		var alpha := (1.0 - t) * (1.0 - prefs.tile_transparency)
		draw_circle(Vector2(x, y), 1.6 - t, Color(color, alpha), true, -1, true)
