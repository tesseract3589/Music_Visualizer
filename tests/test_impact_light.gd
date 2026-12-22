extends SceneTree

const Piano = preload("res://piano_drop/piano_drop.tscn")
const Song = preload("res://music/song.gd")
const Settings = preload("res://scene_settings.gd")
var prefs := Settings.new()
var roll
var left: int
var right: int
var y: int


func _init() -> void:
	call_deferred("_run")


func _frame(at: float) -> Image:
	roll.time = at
	roll.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


func _song(second := -1) -> void:
	var song := Song.new()
	song.notes.append(Song.Note.new(64, 0, 127, 0.5, 1.5))
	if second >= 0:
		song.notes.append(Song.Note.new(second, 1, 127, 0.8, 1.2))
	song.prepare()
	roll.set_song(song)


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		print("Impact light checks require a graphics backend.")
		quit()
		return
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	prefs.tile_width = 0.0
	prefs.background_transparency = 1.0
	prefs.mode = Settings.Mode.TRACK
	prefs.colors[0] = Color.RED
	prefs.colors[1] = Color.BLUE
	prefs.impact_attack_ms = 100
	prefs.impact_release_ms = 1000
	roll = Piano.instantiate()
	roll.prefs = prefs
	root.add_child(roll)
	roll._sparks.modulate.a = 0.0
	_song()
	await process_frame
	left = floori(roll._keys[64].get_center().x)
	right = floori(roll._keys[67].get_center().x)
	y = floori(roll._strike) - 8
	var middle := (left + right) / 2
	var start := (await _frame(0.5)).get_pixel(left, y).r
	var rising := (await _frame(0.55)).get_pixel(left, y).r
	var single := await _frame(0.95)
	var peak := single.get_pixel(left, y).r
	assert(start < 0.005 and rising > 0.2 and rising < peak and peak > 0.75)
	assert(roll._impact.get_index() < roll._keyboard.get_index())
	# Change either radius on the same frame. The other axis keeps its falloff.
	prefs.impact_width = 2.0
	var wide := await _frame(0.95)
	assert(wide.get_pixel(left + 45, y).r > single.get_pixel(left + 45, y).r + 0.1)
	assert(absf(wide.get_pixel(left, y - 25).r - single.get_pixel(left, y - 25).r) < 0.01)
	prefs.impact_width = 1.0
	prefs.impact_height = 2.0
	var tall := await _frame(0.95)
	assert(tall.get_pixel(left, y - 37).r > single.get_pixel(left, y - 37).r + 0.1)
	assert(absf(tall.get_pixel(left + 45, y).r - single.get_pixel(left + 45, y).r) < 0.01)
	prefs.impact_height = 0.0
	await _frame(0.95)
	assert(not roll._impact.visible)
	prefs.impact_height = 1.0
	prefs.impact_width = 0.0
	await _frame(0.95)
	assert(not roll._impact.visible)
	prefs.impact_width = 1.0
	# During release the light remains above the strike, but cannot tint the released key.
	var released := await _frame(1.65)
	var dark := await _frame(2.6)
	assert(released.get_pixel(left, y).r > 0.5)
	var key_area := Rect2i(left - 6, y + 10, 12, 38)
	assert(released.get_region(key_area).get_data() == dark.get_region(key_area).get_data())
	assert(single.get_pixel(left, y - 25).r < peak)
	assert(absf((await _frame(1.5)).get_pixel(left, y).r - peak) < 0.01)
	assert(absf((await _frame(2.0)).get_pixel(left, y).r - rising) < 0.01)
	assert((await _frame(2.25)).get_pixel(left, y).r > 0.02)
	assert((await _frame(2.5)).get_pixel(left, y).r < 0.005)
	assert(not roll._impact.visible)
	await _frame(roll.song.duration)
	roll.finish_effects(0.55)
	await process_frame
	await RenderingServer.frame_post_draw
	assert(not roll._impact.visible and roll.time == roll.song.duration)
	prefs.impact_attack_ms = 0
	prefs.impact_release_ms = 0
	assert(absf((await _frame(0.5)).get_pixel(left, y).r - peak) < 0.01)
	assert((await _frame(1.5)).get_pixel(left, y).r < 0.005)

	# Adjacent sources share a quad. Matching colours do not add brightness.
	prefs.impact_attack_ms = 100
	prefs.impact_release_ms = 200
	prefs.colors[1] = Color.RED
	_song(67)
	var same := await _frame(0.95)
	var mesh: MultiMesh = roll._impact.multimesh
	assert(mesh.visible_instance_count == 1 and mesh.get_instance_custom_data(0).b == 0.0)
	assert(absf(same.get_pixel(middle, y).r - single.get_pixel(middle, y).r) < 0.02)
	prefs.colors[1] = Color.BLUE
	var joined := await _frame(0.95)
	assert(mesh.visible_instance_count == 1 and mesh.get_instance_custom_data(0).b == 1.0)
	var blend := joined.get_pixel(middle, y)
	assert(blend.r > 0.07 and blend.b > 0.07 and absf(blend.r - blend.b) < 0.04)
	assert(absf(blend.r + blend.b - same.get_pixel(middle, y).r) < 0.02)
	prefs.impact_width = 0.25
	var narrow := await _frame(0.95)
	assert(mesh.visible_instance_count == 2 and narrow.get_pixel(middle, y).v < 0.01)
	prefs.impact_width = 1.0
	assert((await _frame(0.95)).get_data() == joined.get_data())
	assert(mesh.visible_instance_count == 1)
	prefs.impact_color_mode = Settings.EffectColorMode.CUSTOM
	prefs.impact_color = Color.GREEN
	var custom := (await _frame(0.95)).get_pixel(middle, y)
	assert(mesh.visible_instance_count == 1 and mesh.get_instance_custom_data(0).b == 0.0)
	assert(custom.r < 0.01 and custom.b < 0.01 and absf(custom.g - same.get_pixel(middle, y).r) < 0.02)
	prefs.impact_color_mode = Settings.EffectColorMode.TILE
	assert(joined.get_pixel(left - 20, y).b < 0.005 and joined.get_pixel(right + 20, y).r < 0.005)
	assert((await _frame(0.8)).get_pixel(middle, y).b < 0.005)
	var beginning := (await _frame(0.85)).get_pixel(middle, y).b
	assert(beginning > 0.0 and beginning < blend.b)
	assert(absf((await _frame(1.3)).get_pixel(middle, y).b - beginning) < 0.01)
	assert((await _frame(1.4)).get_pixel(middle, y).b < 0.005)
	assert(joined.get_data() == (await _frame(0.95)).get_data())
	prefs.muted[1] = true
	assert(single.get_data() == (await _frame(0.95)).get_data())
	prefs.muted.clear()
	_song(64)
	var overlap := (await _frame(0.95)).get_pixel(left, y)
	assert(absf(overlap.r - overlap.b) < 0.02 and absf(overlap.r + overlap.b - peak) < 0.02)
	prefs.colors[1] = Color.RED
	assert((await _frame(0.95)).get_data() == single.get_data())
	prefs.tile_transparency = 1.0
	assert(absf((await _frame(0.95)).get_pixel(left, y).r - peak) < 0.01)
	prefs.impact_brightness = 0.5
	assert(absf((await _frame(0.95)).get_pixel(left, y).r - peak * 0.5) < 0.01)
	prefs.impact_brightness = 2.0
	assert((await _frame(0.95)).get_pixel(left, y - 25).r > single.get_pixel(left, y - 25).r)
	prefs.tile_transparency = 0.0
	_song(83)
	await _frame(0.95)
	assert(mesh.visible_instance_count == 2)
	prefs.impact_brightness = 0.0
	await _frame(0.95)
	assert(not roll._impact.visible)
	print("Impact light checks passed")
	quit()
