extends SceneTree

const Main = preload("res://main.tscn")
const Preferences = preload("res://preferences.gd")
const Texts = preload("res://resources/localization.gd")
const Palette = preload("res://ui/palette.gd")
const MediaPath = preload("res://media_path.gd")
const Artwork = preload("res://artwork.gd")
const CONFIG := "res://.godot/mobile.cfg"
const PHOTO := "res://.godot/mobile.png"
var app
var bar


func _init() -> void:
	call_deferred("_run")


func _frame() -> void:
	await process_frame
	await process_frame
	await process_frame


func _touch(point: Vector2, pressed: bool, index := 0) -> void:
	var event := InputEventScreenTouch.new()
	event.position = root.get_final_transform() * point
	event.index = index
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _drag(point: Vector2, delta: Vector2, index := 0) -> void:
	var event := InputEventScreenDrag.new()
	event.position = root.get_final_transform() * (point + delta)
	event.relative = root.get_final_transform().basis_xform(delta)
	event.index = index
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap(control: Control) -> void:
	var point := control.get_global_rect().get_center()
	_touch(point, true)
	_touch(point, false)
	await _frame()


func _button(text: String) -> Button:
	for button in bar._panel.find_children("*", "Button", true, false):
		if button.text == text:
			return button
	assert(false, text)
	return null


func _fits(control: Control) -> void:
	var area: Rect2 = bar.get_global_rect()
	assert(area.grow(1).encloses(control.get_global_rect()), str([area, control.get_global_rect()]))


func _capture(name: String) -> void:
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		assert(image.save_png("res://.godot/mobile_" + name + ".png") == OK)


func _check_controls() -> void:
	await _tap(bar._settings_button)
	assert(bar._menu == "settings" and not bar._controls_open)
	await _tap(_button(Texts.labels.controls))
	assert(bar._controls_open)
	for code in ["ko", "en"]:
		if Texts.locale != code:
			await _tap(_button(Texts.PACKS[code].labels.language_name))
		assert(Texts.locale == code and bar._controls_open)
		_fits(bar._panel)
		var body: Control = bar._sections.get_child(-1)
		assert(body.visible)
		var hints := PackedStringArray()
		for item: Label in body.find_children("*", "Label", true, false):
			hints.append(item.text)
			assert(item.size.y >= item.get_minimum_size().y and item.size.x > 0)
		assert(Texts.tooltips.hide_touch in hints and Texts.tooltips.controls_bars_touch in hints)
		assert(Texts.tooltips.hide not in hints and Texts.tooltips.play not in hints)
		await _capture("help_" + code)
		var point: Vector2 = bar._settings_scroll.get_global_rect().get_center()
		_touch(point, true)
		_drag(point, Vector2(0, -125))
		_touch(point - Vector2(0, 125), false)
		await _frame()
		assert(bar._settings_scroll.scroll_vertical > 0)
		bar._settings_scroll.scroll_vertical = 10000
		await _frame()
		assert(body.get_global_rect().end.y <= bar._settings_scroll.get_global_rect().end.y + 2)
		await _capture("help_end_" + code)
		bar._settings_scroll.scroll_vertical = 0
		await _frame()
	await _tap(_button(Texts.labels.controls))
	assert(not bar._controls_open)
	app.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert(not bar.has_menu())
	await _tap(bar._scene_picker)
	assert(bar._menu == "scene")
	for scene in app.scene_types:
		assert(not _button(scene.display_title).clip_text)
	await _tap(_button(app.scene_types[0].display_title))


func _check_playback() -> void:
	await _tap(bar._play)
	assert(app.playback.running)
	var point: Vector2 = bar._seek.get_global_rect().get_center()
	_touch(point, true)
	_drag(point, Vector2(60, 0))
	_touch(point + Vector2(60, 0), false)
	await _frame()
	assert(app.playback.running and app.playback.time > app.playback.duration * 0.5)
	app.preferences.light = true
	app.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	assert(not app.playback.running)
	var config := ConfigFile.new()
	assert(config.load(CONFIG) == OK and config.get_value("session", "light"))
	app.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	assert(not app.playback.running)
	app.playback.stream = AudioStreamWAV.new()
	bar.set_song(app.roll.song.tracks, "test.mid")
	bar.show_files()
	bar.show_file_message(Texts.messages.midi_before_start)
	await _frame()
	_fits(bar._panel)
	await _capture("offset")
	bar._fit_keyboard(root.size.y)
	assert(bar._panel.position.y < bar.CONTENT_TOP)
	bar._fit_keyboard(0)
	assert(is_equal_approx(bar._panel.position.y, bar.CONTENT_TOP))
	await _tap(_button(bar.formats.decimal_text(-0.001, -1, true)))
	assert(is_equal_approx(app.playback.offset, -0.001))
	await _tap(_button(bar.formats.decimal_text(0.001, -1, true)))
	assert(is_zero_approx(app.playback.offset))
	bar.close_menu()
	app.playback.detach()


func _check_files() -> void:
	var uri := "content://provider/document/primary%3AMusic%2Ffirst%20song.mid"
	assert(MediaPath.stored(uri) == uri and MediaPath.filename(uri) == "first song.mid")
	app.preferences.midi_path = uri
	assert(app._suggested_midi_path() == Texts.messages.synced_midi_name.format({"filename": "first song"}) + ".mid")
	app.preferences.midi_path = ""
	app._dialog.use_native_dialog = false
	for kind in ["audio", "photo", "cover"]:
		app.open_dialog(kind)
		var filter: String = app._dialog.filters[0]
		app._dialog.hide()
		if kind == "audio":
			assert(Texts.messages.audio_formats_mobile in filter and "*.wav" in filter)
			assert("*.flac" not in filter and "*.opus" not in filter)
		else:
			assert("*.png" in filter and "*.avif" not in filter and "*.gif" not in filter)
	var image := Image.create_empty(3072, 384, false, Image.FORMAT_RGB8)
	assert(image.save_png(PHOTO) == OK)
	assert(MediaPath.document_format(PHOTO) == "png")
	assert(Artwork.read(PHOTO, true).get_size() == Vector2i(2048, 256))


func _check_sizes() -> void:
	for area in [Rect2(60, 12, 1160, 590), Rect2(120, 36, 860, 660)]:
		bar.fit_mobile(area)
		for code in ["ko", "en"]:
			app._change_language(code)
			bar._set_tab(0)
			await _frame()
			_fits(bar._bar)
			_fits(bar._panel)
			assert(bar._bar.get_global_rect().encloses(bar._hide_button.get_global_rect()))
			bar._palette("background")
			await _frame()
			_fits(bar._panel)
			bar._set_tab(1)
			await _frame()
			_fits(bar._panel)
			_fits(_button(Texts.labels.reset_scene))
			bar.close_menu()
	app._fit_mobile()


func _pinch(center: Vector2, radius: float, delta: float) -> void:
	var left := center - Vector2(radius, 0)
	var right := center + Vector2(radius, 0)
	_touch(left, true)
	_touch(right, true, 1)
	_drag(right, Vector2(delta, 0), 1)
	_drag(left, Vector2(-delta, 0))
	_touch(left - Vector2(delta, 0), false)
	_drag(right + Vector2(delta, 0), Vector2(30, 0), 1)
	_touch(right + Vector2(delta + 30, 0), false, 1)


func _check_layout() -> void:
	app.switch_scene(app.scene_types[1])
	await _frame()
	var layout = app.roll.layout
	var area: Rect2 = layout.bounds()
	var center := area.get_center()
	var delta := Vector2(20, 30)
	_touch(center, true)
	_drag(center, delta)
	_touch(center + delta, false)
	assert(layout.bounds().position.is_equal_approx(area.position + delta))
	area = layout.bounds()
	_touch(area.end, true)
	_drag(area.end, -delta)
	_touch(area.end - delta, false)
	assert(layout.bounds().size.is_equal_approx(area.size - delta))
	area = layout.bounds()
	_pinch(area.get_center(), 100, 30)
	assert(layout.bounds().size.is_equal_approx(area.size * 1.3))
	assert(layout.bounds().get_center().is_equal_approx(area.get_center()))
	area = layout.bounds()
	bar._set_tab(1)
	await _frame()
	_pinch(Vector2(350, 350), 60, -12)
	assert(bar.has_menu() and layout.bounds().size.is_equal_approx(area.size * 0.8))
	bar.close_menu()
	await _tap(bar._hide_button)
	assert(not bar.visible and not layout.visible)
	area = layout.bounds()
	await _tap(bar._settings_button)
	assert(bar.visible and not bar.has_menu() and layout.bounds() == area)
	await _tap(bar._hide_button)
	app.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert(bar.visible)


func _check_artwork() -> void:
	bar._palette("background")
	await _frame()
	_fits(bar._panel)
	var picker: Control
	for child in bar._panel.find_children("*", "Control", true, false):
		if child is Palette:
			picker = child
	var point := picker.get_global_rect().get_center()
	_touch(point, true)
	var before: Color = bar.prefs.background
	_drag(point, Vector2(-60, -40))
	_touch(point - Vector2(60, 40), false)
	assert(before != bar.prefs.background)
	bar.go_back()
	var image := Image.create_empty(360, 180, false, Image.FORMAT_RGB8)
	assert(image.save_png(PHOTO) == OK)
	bar.crop_image("photo", PHOTO)
	while bar._crop and not bar._crop.source:
		await process_frame
	await _frame()
	_fits(bar._panel)
	assert(bar._crop_hint.text == Texts.messages.crop_hint_touch)
	await _capture("crop")
	var selection: Rect2 = bar._crop.selection
	point = bar._crop.get_global_rect().get_center()
	_pinch(point, 100, -40)
	assert(bar._crop.selection.size.is_equal_approx(selection.size * 0.6))
	selection = bar._crop.selection
	_touch(point, true)
	_drag(point, Vector2(60, 15))
	_touch(point + Vector2(60, 15), false)
	assert(bar._crop.selection.position.x > selection.position.x)
	await _tap(bar._apply_crop)
	assert(not bar.is_cropping() and bar.prefs.use_photo)


func _check_desktop() -> void:
	app = Main.instantiate()
	app.preferences = Preferences.new(CONFIG)
	root.add_child(app)
	bar = app.toolbar
	bar._set_tab(0)
	_button(Texts.labels.controls).pressed.emit()
	for code in ["ko", "en"]:
		app._change_language(code)
		await _frame()
		_fits(bar._panel)
		await _capture("desktop_" + code)
		bar._settings_scroll.scroll_vertical = 10000
		await _frame()
		await _capture("desktop_end_" + code)
	app.free()


func _run() -> void:
	assert(ConfigFile.new().save(CONFIG) == OK)
	app = Main.instantiate()
	app.mobile = true
	app.preferences = Preferences.new(CONFIG)
	root.add_child(app)
	bar = app.toolbar
	await _frame()
	assert(Input.emulate_mouse_from_touch)
	bar.fit_mobile(Rect2(40, 16, 1200, 680))
	await _frame()
	_fits(bar._bar)
	await _check_controls()
	_check_files()
	await _check_sizes()
	await _check_playback()
	await _check_layout()
	await _check_artwork()
	app.free()
	await _check_desktop()
	print("Mobile checks passed")
	quit()
