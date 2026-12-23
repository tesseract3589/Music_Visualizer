extends SceneTree

## Run with a graphics backend to check pixels produced by both canvas shaders.
const Field = preload("res://frequency_bars/bar_field.gd")
const Settings = preload("res://scene_settings.gd")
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
	print("Bar shader pixel checks passed")
	quit()
