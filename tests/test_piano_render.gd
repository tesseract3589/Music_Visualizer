extends SceneTree

## Exercise the actual shaders and the sliding note window on a graphics backend.
const Piano = preload("res://piano_drop/piano_drop.tscn")
const Song = preload("res://music/song.gd")
const Settings = preload("res://scene_settings.gd")
const PITCH := 64
var prefs := Settings.new()
var roll
var x: int
var bottom: int
var height: int
var radius: int


func _init() -> void:
	call_deferred("_run")


func _frame() -> Image:
	roll.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


func _sample(image: Image, offset: int, up: int) -> Color:
	return image.get_pixel(x + offset, bottom - up)


func _peak(image: Image, up: int) -> float:
	var peak := 0.0
	for i in range(-radius, radius + 1):
		peak = maxf(peak, _sample(image, i, up).v)
	return peak


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		print("Run without --headless for piano pixel checks.")
		quit()
		return
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	roll = Piano.instantiate()
	prefs.background_transparency = 1.0
	prefs.single = Color("eb532d")
	roll.prefs = prefs
	root.add_child(roll)
	var song := Song.new()
	song.notes.append(Song.Note.new(PITCH, 0, 90, 0.5, 2.9))
	song.notes.append(Song.Note.new(61, 1, 80, 9.0, 11.0))
	song.prepare()
	roll.set_song(song)
	await process_frame
	var pixels: float = roll._strike / roll.visible_seconds
	bottom = roundi(roll._strike - 0.5 * pixels)
	x = floori(roll._keys[PITCH].get_center().x)
	height = roundi(2.4 * pixels)
	radius = roundi(roll._tile_width(PITCH) * 0.5)
	prefs.tile_rect_roundness = 0.0
	var image := await _frame()
	var guide := Rect2i(roundi(roll._keys[36].position.x) - 2, 10, 5, 40)
	prefs.show_guides = false
	var clean := await _frame()
	assert(image.get_region(guide).get_data() != clean.get_region(guide).get_data())
	prefs.show_guides = true
	assert((await _frame()).get_data() == image.get_data())
	prefs.guide_auto = false
	prefs.guide_color = Color.RED
	prefs.guide_width = 5
	prefs.guide_transparency = 0.5
	var colored := await _frame()
	var painted := 0
	for dx in range(-5, 6):
		var pixel := colored.get_pixel(guide.position.x + 2 + dx, 20)
		if pixel.r > 0.01:
			painted += 1
			assert(absf(pixel.r - 0.5) < 0.02 and pixel.g < 0.01, str(pixel))
	assert(painted == 5, str(painted))
	prefs.guide_transparency = 1.0
	assert((await _frame()).get_data() == clean.get_data())
	prefs.guide_auto = true
	prefs.guide_width = 1
	prefs.guide_transparency = 0.94
	assert(_sample(image, radius - 2, 2).r > 0.75)
	prefs.tile_rect_roundness = 1.0
	image = await _frame()
	assert(_sample(image, radius - 2, 2).r < 0.3)
	prefs.tile_shape = Settings.TileShape.DIAMOND
	image = await _frame()
	assert(_sample(image, radius - 2, height / 2).r > 0.75)
	assert(_sample(image, radius / 2, height / 8).r < 0.3)
	prefs.tile_diamond_roundness = 1.0
	image = await _frame()
	assert(_sample(image, radius / 2, height / 8).r > 0.65)

	prefs.tile_shape = Settings.TileShape.DROP
	for tail in Settings.TileTail.values():
		prefs.tile_tail = tail
		image = await _frame()
		# No seam, highlight or colour change across the head and tail.
		for y in [radius - 1, radius, radius + 1, radius * 2]:
			var tint := _sample(image, radius - 3, y)
			for channel in 3:
				assert(absf(tint[channel] - prefs.single[channel]) < 0.04)
		for side in [-1, 1]:
			assert(_sample(image, side * (radius - 2), radius * 2).v > 0.7, "No thin stem above the head")
		assert(_peak(image, height / 4) > _peak(image, height * 3 / 4))
		assert(_peak(image, height + 4) < 0.06)
		assert(image.get_data() == (await _frame()).get_data(), "Paused tails must stay still")
		if tail == Settings.TileTail.SMOKE:
			var peak := _peak(image, radius)
			for part in [0.25, 0.5, 0.75, 0.95]:
				var next := _peak(image, roundi(height * part))
				assert(next < peak)
				peak = next
			prefs.smoke_wavelength = 40
			assert(image.get_data() != (await _frame()).get_data())
			prefs.smoke_wavelength = 96
			roll.time = 0.25
			var moved := await _frame()
			prefs.smoke_period_ms = 350
			assert(moved.get_data() != (await _frame()).get_data())
			roll.time = 0.0
			prefs.smoke_period_ms = 1500
		elif tail == Settings.TileTail.LIGHTNING:
			prefs.bolt_spacing = 80
			var wide := await _frame()
			assert(wide.get_data() != image.get_data())
			prefs.bolt_variation = 0.0
			assert(wide.get_data() != (await _frame()).get_data())
			prefs.bolt_spacing = 4
			prefs.bolt_variation = 1.0
			var tight := await _frame()
			for y in range(radius, height / 2):
				assert(_peak(tight, y) > 0.35, "The dense bolt must remain continuous")
			prefs.bolt_spacing = 16
			prefs.bolt_variation = 0.45
			roll.time = 0.25
			prefs.bolt_period_ms = 260
			var before := await _frame()
			prefs.bolt_period_ms = 2000
			assert(before.get_data() == (await _frame()).get_data())
			prefs.bolt_period_ms = 250
			assert(before.get_data() != (await _frame()).get_data())
			prefs.bolt_period_ms = 140
		roll.time = 10.0
		await _frame()
		assert(roll._hits.has(61) and not roll._hits.has(PITCH))
		roll.time = 0.0
		assert(image.get_data() == (await _frame()).get_data(), "Seek must restore the same pattern")

	prefs.mode = Settings.Mode.TRACK
	prefs.colors[0] = Color.BLUE
	assert(_sample(await _frame(), 0, radius).b > 0.9)
	prefs.colors[0] = Color.GREEN
	assert(_sample(await _frame(), 0, radius).g > 0.9)
	prefs.tile_width = 0
	assert(_peak(await _frame(), radius) < 0.06)
	roll.time = 0.65
	await _frame()
	assert(roll._hits.has(PITCH) and not roll._tiles.visible)
	prefs.muted[0] = true
	await _frame()
	assert(roll._hits.is_empty() and not roll._sparks.visible)
	prefs.muted.clear()
	prefs.tile_width = 1.0
	await _frame()
	assert(roll._hits.has(PITCH) and roll._tiles.visible and roll._sparks.visible)
	# Advance in small steps across batches. A held key outlives many short notes.
	song.notes.append(Song.Note.new(48, 2, 80, 0.0, 12.0))
	song.prepare()
	roll.set_song(song)
	for step in 23:
		roll.time = step * 0.5
		await _frame()
		assert(roll._hits.has(48))
		assert(roll._hits.has(PITCH) == (step >= 1 and step < 6))
		assert(roll._hits.has(61) == (step >= 18 and step < 22))
	roll.time = 12.1
	await _frame()
	assert(roll._hits.is_empty())
	await _check_variation(pixels)
	await _check_diamond_tips(pixels)
	await _check_sparks()
	print("Piano render checks passed")
	quit()


func _check_sparks() -> void:
	# A short, released note isolates the particles from tiles and contact light.
	var song := Song.new()
	song.notes.append(Song.Note.new(PITCH, 0, 100, 0.5, 0.52))
	song.prepare()
	roll.set_song(song)
	roll.time = 1.0
	prefs.tile_width = 0.0
	prefs.impact_release_ms = 0
	prefs.mode = Settings.Mode.SINGLE
	prefs.single = Color.RED
	prefs.spark_count = 0
	prefs.spark_lifetime_ms = 2000
	prefs.spark_height = 160
	prefs.spark_spread = 0
	var area := Rect2i(x - 90, floori(roll._strike) - 180, 180, 172)
	var blank := (await _frame()).get_region(area).get_data()
	assert(not roll._sparks.visible)
	prefs.spark_count = 64
	var upright := (await _frame()).get_region(area)
	assert(upright.get_data() != blank)
	var mesh: ArrayMesh = roll._sparks.multimesh.mesh
	assert(mesh.surface_get_array_len(0) == 64 * 4)
	# Compare the column of stationary particles, independent of their random heights.
	prefs.spark_color_mode = Settings.EffectColorMode.CUSTOM
	prefs.spark_color = Color.BLUE
	prefs.tile_transparency = 1.0
	var custom := (await _frame()).get_region(area)
	prefs.spark_transparency = 0.7
	var faded := (await _frame()).get_region(area)
	var full_blue := 0.0
	var faint_blue := 0.0
	for row in area.size.y:
		var tile_pixel := upright.get_pixel(90, row)
		var blue_pixel := custom.get_pixel(90, row)
		assert(tile_pixel.b < 0.01 and blue_pixel.r < 0.01)
		assert(absf(tile_pixel.r - blue_pixel.b) < 0.01)
		full_blue += blue_pixel.b
		faint_blue += faded.get_pixel(90, row).b
	assert(faint_blue > 0.0 and faint_blue < full_blue)
	prefs.spark_transparency = 1.0
	assert((await _frame()).get_region(area).get_data() == blank and not roll._sparks.visible)
	prefs.spark_transparency = 0.0
	prefs.tile_transparency = 0.0
	prefs.spark_color_mode = Settings.EffectColorMode.TILE
	assert((await _frame()).get_region(area).get_data() == upright.get_data())
	prefs.spark_size = 18
	var large := (await _frame()).get_region(area)
	assert(upright.get_data() != large.get_data())
	var side := Rect2i(100, 0, 80, 172)
	assert(upright.get_region(side).get_data() == large.get_region(side).get_data())
	prefs.spark_spread = 200
	var wide := (await _frame()).get_region(area)
	assert(wide.get_region(side).get_data() != large.get_region(side).get_data())
	prefs.spark_height = 0
	prefs.spark_size = 4
	assert((await _frame()).get_region(area).get_data() == blank)
	prefs.spark_height = 160
	prefs.spark_lifetime_ms = 100
	assert((await _frame()).get_region(area).get_data() == blank)
	roll.time = 1.54
	await _frame()
	prefs.spark_lifetime_ms = 2000
	assert((await _frame()).get_region(area).get_data() != blank, "A long trail must survive seeking")
	assert(roll._sparks.multimesh.mesh == mesh)
	prefs.spark_count = 1
	await _frame()
	assert(roll._sparks.multimesh.mesh.surface_get_array_len(0) == 4)
	prefs.spark_count = 0
	prefs.impact_release_ms = 420
	roll.time = 0.6
	await _frame()
	assert(not roll._sparks.visible and roll._impact.visible)


func _check_diamond_tips(pixels: float) -> void:
	# Reproduce the short note where a square halo used to flare out at each tip.
	const TILE_HEIGHT := 30
	var song := Song.new()
	song.notes.append(Song.Note.new(PITCH, 0, 90, 0.5, 0.5 + (TILE_HEIGHT + 2) / pixels))
	song.prepare()
	roll.set_song(song)
	prefs.tile_width = 0.9
	prefs.tile_shape = Settings.TileShape.DIAMOND
	prefs.tile_diamond_roundness = 0.0
	var sharp := await _frame()
	prefs.tile_diamond_roundness = 1.0
	var oval := await _frame()
	for y in [-4, TILE_HEIGHT + 5]:
		assert(_sample(sharp, 0, y).v > 0.012, "The glow should extend past both tips")
		for dx in [-5, 5]:
			assert(_sample(sharp, dx, y).v < 0.006, "No glow outside the outer diamond")
			assert(_sample(oval, dx, y).v > 0.008, "Rounded tiles retain a rounded glow")


func _check_variation(pixels: float) -> void:
	# Same pitch, colour, length and velocity. Align the three tails on exact
	# pixel rows to compare their shapes in a single paused frame.
	var song := Song.new()
	song.notes.append(Song.Note.new(40, 1, 90, 0.25, 0.4))
	const GAP := 168
	for i in 3:
		var start := 0.5 + i * GAP / pixels
		song.notes.append(Song.Note.new(PITCH, 0, 90, start, start + 135.0 / pixels))
	song.prepare()
	roll.set_song(song)
	prefs.mode = Settings.Mode.SINGLE
	for tail in [Settings.TileTail.SMOKE, Settings.TileTail.LIGHTNING]:
		prefs.tile_tail = tail
		prefs.muted.clear()
		var image := await _frame()
		var distinct := 0
		for y in range(18, 100, 2):
			for dx in range(-radius, radius + 1):
				var a := _sample(image, dx, y).r
				if absf(a - _sample(image, dx, y + GAP).r) > 0.1 or absf(a - _sample(image, dx, y + 2 * GAP).r) > 0.1:
					distinct += 1
		assert(distinct > 20, "Repeated notes must have different paused tails")
		prefs.muted[1] = true
		var area := Rect2i(x - 18, 0, 36, bottom + 1)
		var stable := image.get_region(area).get_data()
		assert((await _frame()).get_region(area).get_data() == stable, "Muting must not reseed other notes")
		roll.time = 4.0
		await _frame()
		roll.time = 0.0
		assert((await _frame()).get_region(area).get_data() == stable)

	# Keep the notes still and compare half a cycle with both sync endpoints.
	# Start both captures from the same batch origin for pixel-exact positions.
	roll.time = 4.0
	await _frame()
	roll.time = 0.1
	prefs.bolt_period_ms = 200
	var before := await _frame()
	prefs.bolt_period_ms = 100
	var after := await _frame()
	prefs.bolt_period_ms = 200
	prefs.bolt_async = true
	var staggered := await _frame()
	var advanced := 0
	for i in 3:
		var region := Rect2i(x - radius, bottom - i * GAP - 80, radius * 2, 64)
		var tail := staggered.get_region(region).get_data()
		assert(before.get_region(region).get_data() != after.get_region(region).get_data())
		if tail == after.get_region(region).get_data():
			advanced += 1
		else:
			assert(tail == before.get_region(region).get_data())
	assert(advanced > 0 and advanced < 3)
	roll.time = 4.0
	await _frame()
	roll.time = 0.1
	assert(staggered.get_data() == (await _frame()).get_data())

	# Compare two strikes at the same age with tiles hidden.
	prefs.tile_width = 0.0
	roll.time = song.notes[1].start + 0.25
	var first := (await _frame()).get_data()
	assert((await _frame()).get_data() == first)
	roll.time = song.notes[2].start + 0.25
	assert((await _frame()).get_data() != first, "Repeated strikes must scatter differently")
	roll.time = song.notes[1].start + 0.25
	assert((await _frame()).get_data() == first, "Seek must restore particle trajectories")
