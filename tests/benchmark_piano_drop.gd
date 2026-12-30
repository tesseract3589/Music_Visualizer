extends SceneTree

## Run with --resolution 1280x720 --disable-vsync. No user files or audio.
const Piano = preload("res://piano_drop/piano_drop.tscn")
const Bars = preload("res://frequency_bars/frequency_bars.tscn")
const Flow = preload("res://noise_flow/noise_flow.tscn")
const Playback = preload("res://music/playback.gd")
const Song = preload("res://music/song.gd")
const Settings = preload("res://scene_settings.gd")
const FRAMES := 120
const WARMUP := 30
var roll


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		print("Run with a graphics backend to measure frame times.")
		quit()
		return
	roll = Piano.instantiate()
	roll.prefs = Settings.new()
	roll.prefs.mode = Settings.Mode.AUTO
	root.add_child(roll)
	var preview := Song.new()
	preview.make_preview()
	await _sample("Preview", preview, 3.0)
	var dense := Song.new()
	for i in 18000:
		var t := i / 180.0
		dense.notes.append(Song.Note.new(28 + (i * 19) % 76, i % 8, 90, t, t + 0.125))
	dense.prepare()
	await _sample("180 onsets/s", dense, 80.0)
	dense.notes.append(Song.Note.new(24, 0, 100, 0.0, 99.0))
	dense.prepare()
	await _sample("Same + held bass", dense, 80.0)
	roll.prefs.tile_shape = Settings.TileShape.DIAMOND
	await _sample("Diamond", dense, 80.0)
	roll.prefs.tile_shape = Settings.TileShape.DROP
	for tail in Settings.TileTail.values():
		roll.prefs.tile_tail = tail
		await _sample("Drop " + Settings.TileTail.keys()[tail], dense, 80.0)
		if tail == Settings.TileTail.LIGHTNING:
			roll.prefs.bolt_async = true
			await _sample("Drop LIGHTNING async", dense, 80.0)
			roll.prefs.bolt_async = false
	roll.free()
	roll = Bars.instantiate()
	roll.prefs = Settings.new()
	roll.prefs.bar_count = Settings.MAX_BARS
	roll.prefs.bar_shape = Settings.BarShape.LIGHTNING
	roll.prefs.bar_width = 1.0
	root.add_child(roll)
	var player := Playback.new()
	await _sample("Bars LIGHTNING", null, 0.0, player)
	roll.prefs.bolt_async = true
	await _sample("Bars LIGHTNING async", null, 0.0, player)
	player.free()
	roll.free()
	roll = Flow.instantiate()
	roll.prefs = Settings.new()
	root.add_child(roll)
	await _sample("Noise Flow preview", preview, 3.0)
	await _sample("Noise Flow dense", dense, 80.0)
	quit()


func _sample(label: String, song: Song, start: float, player: Playback = null) -> void:
	roll.set_song(song)
	var frames := PackedFloat64Array()
	var preparation := PackedFloat64Array()
	var calls := 0
	var primitives := 0
	await process_frame
	for i in FRAMES + WARMUP:
		var before := Time.get_ticks_usec()
		if player:
			roll.update_audio(player, true, 1.0 / 60.0)
		else:
			roll.time = start + i / 60.0
		roll.queue_redraw()
		await RenderingServer.frame_pre_draw
		var prepared := Time.get_ticks_usec()
		await process_frame
		if i >= WARMUP:
			frames.append((Time.get_ticks_usec() - before) / 1000.0)
			preparation.append((prepared - before) / 1000.0)
			calls += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
			primitives += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	frames.sort()
	preparation.sort()
	print("%s: frame p50 %.3f ms, p95 %.3f ms, prepare p50 %.3f ms, draws %.1f, primitives %.0f" % [
		label, frames[FRAMES / 2], frames[int(FRAMES * 0.95)], preparation[FRAMES / 2],
		float(calls) / FRAMES, float(primitives) / FRAMES])
