extends Control

signal layout_changed

const Song = preload("res://music/song.gd")
const Playback = preload("res://music/playback.gd")
const SceneSettings = preload("res://scene_settings.gd")
const Spectrum = preload("res://frequency_bars/spectrum.gd")
const BarField = preload("res://frequency_bars/bar_field.gd")
const DisplayLayout = preload("res://frequency_bars/display_layout.gd")
const FONT = preload("res://assets/font/GhostyRoundGhost-Regular.ttf")
const TICKS := [20, 50, 100, 200, 500, 1000, 2000, 5000, 10000, 20000]
const CIRCULAR_GLOW_SCALE := 1.4

const Texts = preload("res://resources/localization.gd")
var messages: Texts.Messages:
	get: return Texts.messages
var formats: Texts.Formats:
	get: return Texts.formats
var prefs: SceneSettings
var song: Song
var time := 0.0
var layout := DisplayLayout.new()
var preview_top := 0.0
var levels := PackedFloat32Array()
var overall := 0.0
var curve_levels := PackedFloat32Array()
var curve_overall := 0.0
var _stream: AudioStream
var _spectrum: Spectrum
var _target := PackedFloat32Array()
var _measured_at := -1.0
var _releasing := false
var _settled := true
var field := BarField.new()
var _cover := TextureRect.new()
var _overlay := Node2D.new()
var _overlay_key := []
var _bolt_cycles := 0.0
var _glow := GradientTexture2D.new()
var _ring_glow: GradientTexture2D


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_cover.mouse_filter = MOUSE_FILTER_IGNORE
	_cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cover.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var mask := ShaderMaterial.new()
	mask.shader = preload("res://ui/image_crop.gdshader")
	_cover.material = mask
	# The parent draws the diffuse glow. Only the spectrum and its reflection
	# should be composited over the artwork.
	add_child(_cover)
	add_child(field)
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)
	layout.prefs = prefs
	add_child(layout)
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout.changed.connect(layout_changed.emit)
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(0.5, 0.5)
	_glow.fill_to = Vector2(1.0, 0.5)
	_glow.width = 256
	_glow.height = 128
	_glow.gradient = Gradient.new()
	_glow.gradient.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	_glow.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.38), Color(1, 1, 1, 0)])
	# Keep the entire inner disc free of glow even for translucent artwork.
	_ring_glow = _glow.duplicate(true)
	var inner := BarField.RADIUS_RATIO / CIRCULAR_GLOW_SCALE
	_ring_glow.gradient.set_color(0, Color.TRANSPARENT)
	_ring_glow.gradient.add_point(inner + 0.01, Color(1, 1, 1, 0))
	_ring_glow.gradient.add_point(inner + 0.08, _glow.gradient.sample(inner + 0.08))


func set_song(value: Song) -> void:
	# Keep the MIDI selection available for switching back to Piano Drop.
	song = value


func update_audio(player: Playback, editing: bool, delta: float) -> void:
	if layout.visible != editing:
		layout.visible = editing
		queue_redraw()
	var animate := _releasing or (player.running and not _settled) or (editing and not player.stream)
	if prefs.bar_width > 0 and prefs.bar_shape == SceneSettings.BarShape.LIGHTNING:
		if animate:
			_bolt_cycles += delta * 1000.0 / prefs.bolt_period_ms
		field.set_pattern(_bolt_cycles, prefs.bolt_async)
	var changed := _stream != player.stream or levels.size() != prefs.bar_count
	if _stream != player.stream:
		_stream = player.stream
		_spectrum = Spectrum.new(_stream) if _stream else null
	var previous := time
	time = player.audio_time
	if not changed and time == previous and not _releasing:
		return
	if not _stream or time >= player.duration:
		# At EOF the audio clock stops. Keep advancing the envelopes toward
		# silence with frame time until both have settled, without decoding.
		if not _releasing or changed:
			_target.resize(prefs.bar_count)
			_target.fill(0.0)
		_measured_at = -1.0
		if changed or not _stream:
			_reset_levels(0.0)
			_releasing = false
		else:
			_releasing = _follow_levels(0.0, delta)
	else:
		_releasing = false
		var jump := changed or not player.running or time < previous or time - previous > 0.15
		if jump or time - _measured_at >= 1.0 / 60.0:
			_target = _spectrum.measure(time, prefs.bar_count)
			_measured_at = time
		if jump:
			_reset_levels(_spectrum.overall)
			_settled = _spectrum.silent
		elif _settled and _spectrum.silent:
			# Continue checking new audio without redrawing a stationary spectrum.
			return
		else:
			_settled = not _follow_levels(_spectrum.overall, delta)
	queue_redraw()


func _reset_levels(volume: float) -> void:
	levels = _target.duplicate()
	curve_levels = _target.duplicate()
	overall = volume
	curve_overall = volume


func _follow_levels(volume: float, delta: float) -> bool:
	# Both envelopes follow the same FFT frame, never one another.
	var attack := 1.0 - exp(-delta / 0.022)
	var bar_release := _release_weight(prefs.bar_release_ms, delta)
	var curve_release := _release_weight(prefs.curve_release_ms, delta)
	overall = _follow(overall, volume, attack, bar_release)
	curve_overall = _follow(curve_overall, volume, attack, curve_release)
	var active := overall > 0.0 or curve_overall > 0.0
	for i in levels.size():
		levels[i] = _follow(levels[i], _target[i], attack, bar_release)
		curve_levels[i] = _follow(curve_levels[i], _target[i], attack, curve_release)
		active = active or levels[i] > 0.0 or curve_levels[i] > 0.0
	return active


static func _release_weight(ms: int, delta: float) -> float:
	return 1.0 if ms == 0 else 1.0 - exp(-delta * 1000.0 / ms)


static func _follow(current: float, target: float, attack: float, release: float) -> float:
	var value := lerpf(current, target, attack if target > current else release)
	return 0.0 if target == 0.0 and value < 0.001 else value


func _height(level: float, available: float, peak: float) -> float:
	# The peak is measured from the baseline, with a fixed pixel floor.
	var root := minf(prefs.bar_root, available)
	return lerpf(root, maxf(root, available * peak), level)


func bar_height(level: float, available: float) -> float:
	return _height(level, available, prefs.bar_peak_height)


func curve_height(level: float, available: float) -> float:
	return _height(level, available, prefs.curve_peak_height)


func _draw() -> void:
	var area := layout.bounds()
	field.configure(area, prefs)
	var preview := not _stream and layout.visible
	var volume := 0.5 if preview else overall
	var audible := preview or (_measured_at >= 0.0 and _spectrum.overall > 0.0)
	_draw_background(volume if audible and field.bars.visible else 0.0)
	if field.bars.visible or field.curve.visible:
		var low := prefs.bar_tint(0.0, volume)
		var high := prefs.bar_tint(1.0, volume)
		var has_curve := false
		for i in prefs.bar_count:
			var value := levels[i] if i < levels.size() else 0.0
			var tip := curve_levels[i] if i < curve_levels.size() else 0.0
			if preview:
				value = _preview((i + 0.5) / prefs.bar_count)
				tip = value
			has_curve = has_curve or tip > 0
			# The release envelope outlasts the signal, but reflections do not.
			var active := preview or (i < _target.size() and _target[i] > 0.0)
			field.set_band(i, bar_height(value, field.available), low.lerp(high, value), value if active else 0.0, tip)
		if field.curve.visible:
			var heights := Vector2(curve_height(0, field.available), curve_height(1, field.available))
			field.curve.visible = has_curve or heights.x > 0
			field.set_curve(prefs, heights, volume if preview else curve_overall)
		field.upload()
	# Retain the text and scale draw commands between layout changes.
	var key := [area, preview, prefs.show_frequencies, prefs.bar_type, prefs.bar_inverted, prefs.use_photo, prefs.cover, field.cover_radius,
		prefs.background, prefs.background_transparency, prefs.bar_root, prefs.bar_rotation, prefs.bar_count]
	if key != _overlay_key:
		_overlay_key = key
		_place_cover()
		_overlay.queue_redraw()


func _place_cover() -> void:
	_cover.texture = prefs.cover if field.cover_radius > 0 else null
	_cover.visible = _cover.texture != null
	if not _cover.visible:
		return
	_cover.size = Vector2.ONE * (field.cover_radius * 2.0)
	_cover.position = field.origin - _cover.size * 0.5


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_inside_tree():
		_overlay.queue_redraw()


func _draw_overlay() -> void:
	var ink := Color.WHITE
	if not _cover.visible and not prefs.use_photo and prefs.background.get_luminance() * (1.0 - prefs.background_transparency) > 0.5:
		ink = Color.BLACK
	if prefs.show_frequencies:
		_draw_scale(ink)
	if not _stream and layout.visible and not _cover.visible:
		_draw_hint(layout.bounds(), ink)


func _draw_hint(area: Rect2, ink: Color) -> void:
	if area.size.x <= 300 or area.size.y - prefs.bar_root < 160:
		return
	var text := messages.drop_audio
	var width := minf(minf(area.size.x, size.x), 420.0)
	var inner_radius := 0.0
	var anchor := field.point(0.5, field.available * (0.41 if field.centered else 0.82))
	var font_size := 17
	if field.circular:
		if field.radius < 90:
			return
		font_size = 14
		var clearance := field.radius - _scale_inset() - (68.0 if prefs.show_frequencies else 20.0)
		if field.direction < 0:
			anchor = field.origin - Vector2.DOWN * (field.radius + 76)
		elif field.centered and clearance < 48:
			anchor = field.origin + Vector2.UP * (field.radius + field.available * 0.5 + 24)
		else:
			inner_radius = clearance
			width = minf(width, 2.0 * inner_radius)
			if width < 96:
				return
			text = messages.drop_audio_circular
			anchor = field.origin
	if not Rect2(Vector2.ZERO, size).has_point(anchor):
		return
	var text_size := FONT.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, width, font_size)
	# Only draw the drop hint where it fits below the toolbar and inside the view.
	var top := preview_top + text_size.y * 0.5
	var bottom := size.y - text_size.y * 0.5
	anchor.x = clampf(anchor.x, width * 0.5, size.x - width * 0.5)
	if inner_radius > 0:
		anchor.y = clampf(anchor.y, top, bottom)
		if ((anchor - field.origin).abs() + text_size * 0.5).length() > inner_radius:
			return
	elif anchor.y < top or anchor.y > bottom:
		return
	var origin := anchor - Vector2(width, text_size.y) * 0.5 + Vector2.DOWN * FONT.get_ascent(font_size)
	_overlay.draw_multiline_string(FONT, origin, text, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, 3, Color(ink, 0.78))


func _preview(x: float) -> float:
	var envelope := sin(PI * x) * (0.32 + 0.16 * sin(16 * x) + 0.09 * sin(32 * x))
	return 0.04 + envelope * (0.86 + 0.14 * cos(124 * x))


func _draw_background(volume: float) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
	var alpha := 1.0 - prefs.background_transparency
	if prefs.use_photo and prefs.photo:
		var image_size := prefs.photo.get_size()
		var cover := image_size * maxf(size.x / image_size.x, size.y / image_size.y)
		draw_texture_rect(prefs.photo, Rect2((size - cover) / 2.0, cover), false, Color(1, 1, 1, alpha))
	else:
		draw_rect(Rect2(Vector2.ZERO, size), Color(prefs.background, alpha))
		if not prefs.show_reflection or volume <= 0:
			return
		var glow_size := field.size * Vector2(1.45, 1.6)
		var center := field.point(0.5, 0.0)
		if field.circular:
			center = field.origin
			glow_size = field.size * CIRCULAR_GLOW_SCALE
		var tint := prefs.bar_tint(volume, volume)
		tint.a *= 0.12 * alpha * volume
		draw_set_transform(center, 0.0 if field.circular else field.rotation)
		var glow := _ring_glow if field.cover_radius > 0 else _glow
		draw_texture_rect(glow, Rect2(-glow_size / 2, glow_size), false, tint)
		draw_set_transform(Vector2.ZERO)


func _scale_inset() -> float:
	if not field.centered:
		return 0.0
	# Place the linear scale below the lower tips. On a ring, keep the ticks
	# midway through the inward reach so the labels still fit around the art.
	return field.available * (0.25 if field.circular else 0.5)


func _draw_scale(ink: Color) -> void:
	# Negative distances follow the opposite side of the bar axis, including after a flip.
	var offset := _scale_inset()
	var baseline := -offset - BarField.SCALE_GAP
	if field.circular:
		var scale_radius := field.radius + field.direction * baseline
		if _cover.visible:
			_overlay.draw_arc(field.origin, scale_radius, 0, TAU, 192, Color(0, 0, 0, 0.28), 2.0, true)
		_overlay.draw_arc(field.origin, scale_radius, 0, TAU, 192, Color(ink, 0.25), 1.0, true)
	else:
		_overlay.draw_line(field.point(0, baseline), field.point(1, baseline), Color(ink, 0.2), 1.0, true)
	var occupied: Array[Rect2] = []
	var viewport_rect := Rect2(Vector2.ZERO, size).grow(1.0)
	for hz: int in TICKS:
		if field.circular and hz == TICKS.back():
			break # Both ends share a tick.
		var fraction := Spectrum.fraction_at(hz)
		var point := field.point(fraction, baseline)
		var tick := field.point(fraction, baseline - 5)
		if _cover.visible:
			_overlay.draw_line(point, tick, Color(0, 0, 0, 0.45), 2.0, true)
		_overlay.draw_line(point, tick, Color(ink, 0.5), 1.0, true)
		if not viewport_rect.has_point(point) or (field.circular and field.radius - offset < 48):
			continue
		var normal := (tick - point).normalized()
		var label := _frequency_text(hz)
		var second := ""
		if field.circular and hz == TICKS.front():
			if absf(normal.x) > 0.4:
				second = _frequency_text(TICKS.back())
			else:
				label = formats.frequency_pair.format({"low": label, "high": _frequency_text(TICKS.back())})
		var extent := FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
		if second:
			extent.x = maxf(extent.x, FONT.get_string_size(second, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x)
			extent.y *= 2.0
		var margin := offset + 15 + normal.abs().dot(extent) * 0.5
		var rect := Rect2(field.point(fraction, -margin) - extent * 0.5, extent)
		rect.position = rect.position.clamp(Vector2.ONE * 2, size - extent - Vector2.ONE * 2)
		var overlaps := false
		for other in occupied:
			if other.intersects(rect):
				overlaps = true
				break
		if not overlaps:
			occupied.append(rect.grow(4))
			var origin := rect.position + Vector2.DOWN * FONT.get_ascent(14)
			_frequency_label(label, origin, ink)
			if second:
				_frequency_label(second, origin + Vector2.DOWN * extent.y * 0.5, ink)


func _frequency_text(hz: int) -> String:
	if hz < 1000:
		return formats.hertz.format({"value": hz})
	return formats.kilohertz.format({"value": floori(hz / 1000.0)})


func _frequency_label(label: String, origin: Vector2, ink: Color) -> void:
	if prefs.use_photo or _cover.visible or (field.circular and field.centered):
		var outline := Color.WHITE if ink == Color.BLACK else Color.BLACK
		_overlay.draw_string_outline(FONT, origin, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color(outline, 0.65))
	_overlay.draw_string(FONT, origin, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(ink, 0.92 if _cover.visible else 0.72))
