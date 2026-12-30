extends SceneTree

## Run with a graphics backend to check pixels produced by both canvas shaders.
const Field = preload("res://frequency_bars/bar_field.gd")
const Settings = preload("res://scene_settings.gd")
const Bars = preload("res://frequency_bars/frequency_bars.gd")
const AREA := Rect2(20, 20, 800, 400)

var field: Field
var prefs := Settings.new()


func _init() -> void:
	call_deferred("_run")


func _frame() -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


func _lit(image: Image, fraction: float, height: float, offset := 0.0) -> bool:
	var point := field.point(fraction, height) + Vector2(offset, 0)
	return image.get_pixelv(Vector2i(point)).r > 0.5


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		print("Pixel checks require a graphics backend. Run without --headless.")
		quit()
		return
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var background := ColorRect.new()
	background.size = Vector2(root.size)
	background.color = Color.BLACK
	root.add_child(background)
	var background_pixels := (await _frame()).get_data()
	field = Field.new()
	root.add_child(field)
	prefs.bar_count = 10
	prefs.bar_width = 1.0
	prefs.rect_roundness = 0.0
	prefs.show_reflection = true
	field.configure(AREA, prefs)
	for i in prefs.bar_count:
		field.set_band(i, 200, Color.WHITE, 1.0, float(i % 2))
	field.upload()
	var image := await _frame()
	for x in range(1, 800):
		assert(_lit(image, x / 800.0, 80), "Gap between full-width bars")
	assert(_lit(image, 0.05, 196, 35))
	prefs.rect_roundness = 1.0
	field.configure(AREA, prefs)
	image = await _frame()
	assert(not _lit(image, 0.05, 196, 35) and _lit(image, 0.05, 196))
	for shape in [Settings.BarShape.TRIANGLE, Settings.BarShape.DIAMOND]:
		prefs.bar_shape = shape
		var key: String = Settings.ROUNDNESS_KEYS[shape]
		prefs.set(key, 0.0)
		field.configure(AREA, prefs)
		image = await _frame()
		assert(not _lit(image, 0.05, 160, 20))
		assert(_lit(image, 0.05, 10, 22) == (shape == Settings.BarShape.TRIANGLE))
		prefs.set(key, 1.0)
		field.configure(AREA, prefs)
		image = await _frame()
		assert(_lit(image, 0.05, 160, 20) and not _lit(image, 0.05, 195, 30))
	prefs.bar_shape = Settings.BarShape.LIGHTNING
	field.configure(AREA, prefs)
	image = await _frame()
	var first_band := image.get_region(Rect2i(20, 220, 80, 200))
	var second_band := image.get_region(Rect2i(100, 220, 80, 200))
	assert(first_band.get_data() != second_band.get_data(), "Equal-height bolts must have different bends")
	assert(image.get_data() == (await _frame()).get_data())
	field.set_pattern(0.99, false)
	assert(image.get_data() == (await _frame()).get_data())
	field.set_pattern(1.0, false)
	var next := await _frame()
	# Each of the first eight bands advances once, on a different eighth.
	var previous := image
	for step in range(1, 9):
		field.set_pattern(step / 8.0, true)
		var current := await _frame()
		var changed := 0
		for band in 8:
			var area := Rect2i(22 + band * 80, 220, 76, 160)
			if current.get_region(area).get_data() != previous.get_region(area).get_data():
				changed += 1
				assert(current.get_region(area).get_data() == next.get_region(area).get_data())
		assert(changed == 1)
		previous = current
	assert(previous.get_data() == next.get_data())
	field.set_pattern(4096.0, true)
	assert(image.get_data() == (await _frame()).get_data())
	field.set_pattern(0.0, true)
	assert(image.get_data() == (await _frame()).get_data())
	prefs.bar_width = 0
	field.configure(AREA, prefs)
	image = await _frame()
	assert(image.get_data() == background_pixels)

	# The first cubic segment goes from 0 to 1 with flat endpoint tangents.
	prefs.show_curve = true
	prefs.curve_overrides.curve_color = Color.WHITE
	prefs.curve_samples = 12
	field.configure(AREA, prefs)
	field.set_curve(prefs, Vector2(0, 200), 1.0)
	image = await _frame()
	assert(_lit(image, 0.075, 200 * 0.15625))
	assert(not _lit(image, 0.075, 200 * 0.25))
	# A saturated curve must fade to the background without a contrasting outline.
	prefs.curve_overrides.curve_color = Color.RED
	for width in [2, 8, 10]:
		prefs.curve_width = width
		field.configure(AREA, prefs)
		field.set_curve(prefs, Vector2(60, 60), 1.0)
		image = await _frame()
		var center := Vector2i(field.point(0.5, 60))
		for y in range(-12, 12):
			var ink := image.get_pixelv(center + Vector2i(0, y))
			assert(ink.g < 0.01 and ink.b < 0.01)
			assert((ink.r > 0.5) == (absf(y + 0.5) < width * 0.5))
	prefs.curve_width = 2
	prefs.curve_overrides.curve_color = Color.WHITE
	prefs.bar_type = Settings.BarType.CIRCULAR
	for angle in [0, 65, 180, 270]:
		prefs.bar_rotation = angle
		for inverted in [false, true]:
			prefs.bar_inverted = inverted
			field.configure(AREA, prefs)
			field.set_curve(prefs, Vector2(0, 64), 1.0)
			image = await _frame()
			# The closing segment passes halfway between the first and last tips.
			assert(_lit(image, 0.0, 32), "Open seam at %d degrees" % angle)
	prefs.show_curve = false
	prefs.bar_width = 1.0
	prefs.bar_shape = Settings.BarShape.RECTANGLE
	prefs.rect_roundness = 0.0
	prefs.bar_count = 200
	field.configure(AREA, prefs)
	for i in prefs.bar_count:
		field.set_band(i, 72, Color.WHITE, 0, 0)
	field.upload()
	image = await _frame()
	for i in 1000:
		assert(_lit(image, i / 1000.0, 35))
		assert(not _lit(image, i / 1000.0, -20))
	await _check_centered()
	field.free()
	await _check_cover()
	print("Bar shader pixel checks passed")
	quit()


func _check_centered() -> void:
	prefs = Settings.new()
	prefs.bar_inverted = true
	prefs.bar_count = 16
	prefs.bar_width = 0.8
	prefs.curve_overrides.curve_color = Color.WHITE
	var fraction := 0.5 / prefs.bar_count
	for layout in [Settings.BarType.LINEAR_CENTERED, Settings.BarType.CIRCULAR_CENTERED]:
		prefs.bar_type = layout
		prefs.show_curve = false
		prefs.bar_width = 0.8
		for shape in Settings.BarShape.values():
			prefs.bar_shape = shape
			field.configure(AREA, prefs)
			for i in prefs.bar_count:
				field.set_band(i, 80.0 if i == 0 else 0.0, Color.WHITE, 1.0, 1.0)
			field.upload()
			var image := await _frame()
			for sign_ in [-1, 1]:
				assert(not _lit(image, fraction, sign_ * 44), "Centered bar exceeded half its length")
				if shape == Settings.BarShape.LIGHTNING:
					assert(_lit(image, fraction, sign_ * 40), "Missing bolt endpoint")
				else:
					assert(_lit(image, fraction, sign_ * 20) and _lit(image, fraction, sign_ * 35))
			if shape == Settings.BarShape.RECTANGLE:
				assert(_lit(image, fraction, 0), "Gap at the centered root")
		prefs.bar_width = 0.0
		prefs.show_curve = true
		for inner in [true, false]:
			for outer in [true, false]:
				prefs.show_inner_curve = inner
				prefs.show_outer_curve = outer
				field.configure(AREA, prefs)
				field.set_curve(prefs, Vector2(4, 80), 1.0)
				var curve := await _frame()
				var sample_point := 0.0 if field.circular else 0.5
				assert(field.curve.visible == (inner or outer))
				assert(_lit(curve, sample_point, -40) == inner)
				assert(_lit(curve, sample_point, 40) == outer)
				assert(not _lit(curve, sample_point, 80) and not _lit(curve, sample_point, -80))
		prefs.bar_type = Settings.BarType.CIRCULAR if field.circular else Settings.BarType.LINEAR
		field.configure(AREA, prefs)
		field.set_curve(prefs, Vector2(4, 80), 1.0)
		var single := await _frame()
		assert(_lit(single, 0.5, 80) and not _lit(single, 0.5, -40))


func _check_cover() -> void:
	var bars := Bars.new()
	bars.prefs = Settings.new()
	bars.size = Vector2(root.size)
	var settings := bars.prefs
	settings.bar_type = Settings.BarType.CIRCULAR
	settings.show_frequencies = false
	settings.show_reflection = false
	var source := Image.create_empty(128, 64, false, Image.FORMAT_RGB8)
	source.fill(Color.BLUE)
	assert(settings.set_image(false, "", source, Rect2(0, 0, 1, 1)))
	source.fill_rect(Rect2i(64, 0, 64, 64), Color.RED)
	assert(settings.set_image(true, "", source, Rect2(0.5, 0, 0.5, 1)))
	root.add_child(bars)
	var image := await _frame()
	var center := Vector2i(bars.field.origin)
	var corner := Vector2i(bars._cover.size * 0.41)
	assert(image.get_pixelv(center).r > 0.95)
	assert(image.get_pixelv(center + corner).b > 0.95, "Cover must be circular")
	var original := bars._cover.get_rect()
	var radius := bars.field.radius
	assert(original.size.is_equal_approx(Vector2.ONE * 2.0 * radius * 0.95))
	settings.show_frequencies = true
	# Count white label pixels on the red cover and blue background, excluding bars.
	settings.bar_width = 0
	for inverted in [false, true]:
		settings.bar_inverted = inverted
		bars.queue_redraw()
		image = await _frame()
		assert(bars._cover.get_rect().is_equal_approx(original))
		for outside in [false, true]:
			var lettering := 0
			var side := 1 if outside else -1
			for offset in range(14, 37):
				for x in range(center.x - 46, center.x + 46):
					if image.get_pixel(x, center.y + int(radius) + side * offset).g > 0.5:
						lettering += 1
			assert((lettering > 30) == (outside == inverted), "Scale did not follow bar inversion")
	settings.bar_inverted = false
	settings.bar_width = 0.78
	settings.show_frequencies = false
	for scale: float in [0.0, 0.38, 1.0]:
		settings.cover_size = scale
		bars.queue_redraw()
		image = await _frame()
		assert(bars._cover.visible == (scale > 0) and bars.field.radius == radius)
		if scale > 0:
			assert(bars._cover.get_rect().get_center().is_equal_approx(bars.field.origin))
			assert(bars._cover.size.is_equal_approx(Vector2.ONE * 2.0 * radius * scale))
	assert(image.get_pixel(center.x, center.y + int(radius) - 2).r > 0.95)
	settings.cover_size = 0.95
	settings.background_transparency = 1
	settings.bar_rotation = 121
	settings.display_x = 0.55
	settings.bar_count = 16
	settings.bar_width = 0.6
	settings.bar_color = Color.GREEN
	settings.rect_roundness = 0
	# Hold the bar levels at a peak while switching the live signal on and off.
	bars._stream = AudioStreamWAV.new()
	bars._target.resize(settings.bar_count)
	var fraction := 0.5 / settings.bar_count
	for labels in [false, true]:
		settings.show_frequencies = labels
		settings.bar_inverted = false
		settings.show_curve = false
		settings.show_reflection = true
		bars._target.fill(1.0)
		bars._reset_levels(1.0)
		bars.queue_redraw()
		image = await _frame()
		var cover_rect := bars._cover.get_rect()
		var peak := bars.field.available
		var inset := bars.field.radius - cover_rect.size.x * 0.5
		var reflected := Vector2i(bars.field.point(fraction, -inset - 6.0))
		var color := image.get_pixelv(reflected)
		assert(color.g > 0.06 and color.g < 0.25 and color.r > 0.7, "Missing reflection over art")
		assert(image.get_pixelv(Vector2i(bars.field.origin)).r > 0.95 and image.get_pixel(5, 5).b < 0.05)
		bars.levels.fill(0.25)
		bars.queue_redraw()
		var rim := Vector2i(bars.field.point(fraction, -inset - 2.0))
		var quiet := (await _frame()).get_pixelv(rim)
		assert(quiet.g > 0.05 and quiet.g < color.g)
		bars.levels.fill(1.0)
		settings.show_reflection = false
		bars.queue_redraw()
		assert((await _frame()).get_pixelv(reflected).g < 0.01)
		settings.show_reflection = true
		bars._target.fill(0.0)
		bars.queue_redraw()
		assert((await _frame()).get_pixelv(reflected).g < 0.01, "Reflection lingered during release")
		settings.bar_inverted = true
		settings.show_curve = true
		settings.curve_peak_height = 0.85
		settings.curve_overrides.curve_color = Color.BLUE
		bars.queue_redraw()
		image = await _frame()
		assert(bars._cover.get_rect().is_equal_approx(cover_rect) and bars.field.available == peak)
		var overlap := bars.field.point(fraction, 0.78 * peak)
		assert(overlap.distance_to(bars.field.origin) < cover_rect.size.x * 0.5)
		assert(image.get_pixelv(Vector2i(overlap)).g > 0.95, "Cover obscures inward bars")
		var tip := bars.field.point(fraction, settings.curve_peak_height * peak)
		assert(image.get_pixelv(Vector2i(tip)).b > 0.5, "Cover obscures the curve")
		settings.bar_type = Settings.BarType.CIRCULAR_CENTERED
		bars.queue_redraw()
		image = await _frame()
		assert(bars._cover.get_rect().is_equal_approx(cover_rect) and bars.field.available == peak)
		assert(image.get_pixelv(Vector2i(bars.field.origin)).r > 0.95)
		for sign_ in [-1, 1]:
			# Sample between the cover rim and the frequency scale drawn over the bars.
			var half_bar := bars.field.point(fraction, sign_ * 0.2 * peak)
			var half_tip := bars.field.point(fraction, sign_ * 0.5 * settings.curve_peak_height * peak)
			assert((half_bar.distance_to(bars.field.origin) < cover_rect.size.x * 0.5) == (sign_ < 0))
			assert(image.get_pixelv(Vector2i(half_bar)).g > 0.95)
			assert(image.get_pixelv(Vector2i(half_tip)).b > 0.5)
		settings.bar_type = Settings.BarType.CIRCULAR

	# Enable the preview's diffuse glow over a solid background, with translucent art.
	bars._stream = null
	settings.bar_inverted = false
	settings.show_curve = false
	settings.show_frequencies = false
	settings.use_photo = false
	settings.background = Color.BLACK
	settings.background_transparency = 0
	var translucent := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	translucent.fill(Color(1, 0, 0, 0.5))
	assert(settings.set_image(true, "", translucent, Rect2(0, 0, 1, 1)))
	bars.queue_redraw()
	image = await _frame()
	center = Vector2i(bars.field.origin)
	assert(image.get_pixelv(center).g < 0.005, "Diffuse glow tinted the cover")
	assert(image.get_pixelv(Vector2i(bars.field.point(0.0, 30.0))).g > 0.01, "Missing outer glow")
	settings.bar_type = Settings.BarType.LINEAR
	settings.use_photo = true
	bars.queue_redraw()
	image = await _frame()
	assert(not bars._cover.visible and image.get_pixel(5, 5).b > 0.95)
	bars.free()
