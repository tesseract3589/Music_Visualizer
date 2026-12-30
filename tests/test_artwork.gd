extends SceneTree

const Main = preload("res://main.tscn")
const Preferences = preload("res://preferences.gd")
const Settings = preload("res://scene_settings.gd")
const Artwork = preload("res://artwork.gd")
const Samples := "res://DevSamples/CoverSamples"
const CONFIG := "res://.godot/test_artwork.cfg"
const PHOTO := "res://.godot/test_wall.png"
const COVER := "res://.godot/test_cover.png"
var app
var bar


func _init() -> void:
	call_deferred("_run")


func _button(tip: String) -> Button:
	for button in bar._panel.find_children("*", "Button", true, false):
		if button.tooltip_text == tip:
			return button
	return null


func _cover_slider() -> HSlider:
	for slider in bar._panel.find_children("*", "HSlider", true, false):
		if slider.tooltip_text == bar.TIPS.cover_size:
			return slider
	return null


func _mouse(position: Vector2, index: MouseButton, pressed: bool) -> void:
	var click := InputEventMouseButton.new()
	click.position = position
	click.button_index = index
	click.pressed = pressed
	root.push_input(click, true)


func _click(button: Button) -> void:
	var point := button.get_global_rect().get_center()
	_mouse(point, MOUSE_BUTTON_LEFT, true)
	_mouse(point, MOUSE_BUTTON_LEFT, false)


func _wait_for_image() -> void:
	while bar.is_cropping() and not bar._crop.source:
		await process_frame
	assert(bar.is_cropping())
	await process_frame
	await process_frame
	assert(bar._crop.size.x > 100 and bar._crop.size.y > 100)
	assert(not bar._apply_crop.disabled and bar._apply_crop.text.is_empty() and bar._cancel_crop.text.is_empty())
	assert(bar._apply_crop.icon == bar.style.icon("check") and bar._cancel_crop.icon == bar.style.icon("close"))


func _open(tip: String, kind: String, path: String) -> void:
	_button(tip).pressed.emit()
	var dialog: FileDialog = app._dialog
	assert(dialog.visible and app._file_kind == kind)
	for extension in Artwork.EXTENSIONS:
		assert(("*." + extension) in dialog.filters[0])
	dialog.hide()
	dialog.file_selected.emit(path)
	await _wait_for_image()


func _background_option(index: int) -> Button:
	return _button(bar.TIPS.use_background.format({"scene": app.scene_types[index].display_title}))


func _check_other_backgrounds() -> void:
	var source: Settings = bar.prefs
	source.background_transparency = 0.35
	var crop := source.photo_crop
	var full_size := source.photo.get_size()
	app.switch_scene(app.scene_types[0])
	bar.prefs.background = Color.CORAL
	bar.prefs.background_transparency = 0.2
	app.switch_scene(app.scene_types[2])
	var flow: Settings = bar.prefs
	flow.flow_speed = 1.45
	flow.expanded.background = true
	bar._set_tab(1)
	_button(bar.TIPS.other_background).pressed.emit()
	assert(not _background_option(2) and _background_option(0))
	var photo := _background_option(1)
	while photo.disabled and photo.tooltip_text != bar.messages.photo_failed:
		await process_frame
	assert(not photo.disabled and not flow.use_photo)
	await process_frame
	await process_frame
	var point := photo.global_position + Vector2(54, 40)
	_mouse(point, MOUSE_BUTTON_LEFT, true)
	_mouse(point, MOUSE_BUTTON_LEFT, false)
	assert(bar._menu == "settings" and bar.prefs == flow and flow.flow_speed == 1.45)
	assert(flow.use_photo and flow.photo.get_size() == full_size and full_size.x > 384)
	assert(flow.photo_crop.is_equal_approx(crop) and flow.photo_path == source.photo_path)
	assert(is_equal_approx(flow.photo_luminance, source.photo_luminance))
	assert(is_equal_approx(flow.background_transparency, 0.35) and not flow.cover)
	_button(bar.TIPS.other_background).pressed.emit()
	_background_option(0).pressed.emit()
	assert(not flow.use_photo and flow.background.is_equal_approx(Color.CORAL))
	assert(is_equal_approx(flow.background_transparency, 0.2))
	flow.background = Color.RED
	app.switch_scene(app.scene_types[0])
	assert(bar.prefs.background.is_equal_approx(Color.CORAL))
	app.switch_scene(app.scene_types[1])
	assert(bar.prefs.use_photo and bar.prefs.photo_crop.is_equal_approx(crop))
	bar.prefs.photo_path = "res://.godot/missing_background.png"
	app.switch_scene(app.scene_types[0])
	bar.prefs.expanded.background = true
	bar._set_tab(1)
	_button(bar.TIPS.other_background).pressed.emit()
	while not _button(bar.messages.photo_failed):
		await process_frame
	assert(_button(bar.messages.photo_failed).disabled and not _background_option(2).disabled)
	bar.go_back()
	assert(bar.prefs.background.is_equal_approx(Color.CORAL))


func _run() -> void:
	assert(ConfigFile.new().save(CONFIG) == OK)
	var fixture := Image.create_empty(600, 300, false, Image.FORMAT_RGB8)
	fixture.fill(Color.BLUE)
	assert(fixture.save_png(PHOTO) == OK)
	fixture.fill(Color.RED)
	fixture.fill_rect(Rect2i(300, 0, 300, 300), Color.GREEN)
	assert(fixture.save_png(COVER) == OK)
	app = Main.instantiate()
	app.preferences = Preferences.new(CONFIG)
	root.add_child(app)
	app.switch_scene(app.scene_types[1])
	app._dialog.use_native_dialog = false
	bar = app.toolbar
	var prefs: Settings = bar.prefs
	prefs.expanded.bars = true
	prefs.expanded.background = true
	bar._set_tab(1)
	assert(not _button(bar.TIPS.cover_art))
	await _open(bar.TIPS.photo, "photo", PHOTO)
	assert(not prefs.use_photo and not bar._crop.circular)
	var extent: Vector2 = bar._crop.selection.size * Vector2(fixture.get_size())
	assert(is_equal_approx(extent.aspect(), app.size.aspect()))
	_click(bar._apply_crop)
	assert(prefs.use_photo and prefs.photo and not prefs.cover)
	var wall := prefs.photo
	var wall_crop := prefs.photo_crop
	bar._choose_option(Settings.BarType.CIRCULAR_CENTERED, "bar_type")
	assert(not _cover_slider())
	await _open(bar.TIPS.cover_art, "cover", COVER)
	assert(not prefs.cover and bar._crop.circular)
	var old: Rect2 = bar._crop.selection
	var area: Rect2 = app.roll.layout.bounds()
	var point: Vector2 = bar._crop.global_position + bar._crop.image_rect().get_center()
	_mouse(point, MOUSE_BUTTON_WHEEL_UP, true)
	_mouse(point, MOUSE_BUTTON_WHEEL_UP, false)
	assert(bar._crop.selection.size.x < old.size.x and area == app.roll.layout.bounds())
	_mouse(point, MOUSE_BUTTON_LEFT, true)
	var motion := InputEventMouseMotion.new()
	motion.position = point + Vector2(800, 100)
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion, true)
	_mouse(motion.position, MOUSE_BUTTON_LEFT, false)
	var crop: Rect2 = bar._crop.selection
	assert(crop.get_center().x > 0.75 and is_equal_approx(crop.end.x, 1.0) and Artwork.valid(crop))
	_click(bar._apply_crop)
	assert(prefs.cover and prefs.cover_crop == crop and prefs.photo == wall and prefs.photo_crop == wall_crop)
	assert(prefs.cover.get_width() == prefs.cover.get_height())
	var cover := prefs.cover
	var slider := _cover_slider()
	assert(slider.min_value == 0 and slider.max_value == 100 and slider.value == 95 and slider.step == 1)
	slider.value = 0
	assert(prefs.cover_size == 0.0 and prefs.cover == cover and prefs.cover_crop == crop)
	slider.value = 100
	assert(prefs.cover_size == 1.0)
	slider.get_parent().get_child(-1).pressed.emit()
	assert(prefs.cover_size == 0.95 and slider.value == 95)
	slider.value = 72
	_button(bar._file_tip(COVER.get_file(), bar.TIPS.edit_crop)).pressed.emit()
	await _wait_for_image()
	assert(bar._crop.selection.is_equal_approx(crop))
	bar._crop._select(Vector2(0.2, 0.5), 0.4)
	_click(bar._cancel_crop)
	assert(prefs.cover_crop == crop and prefs.cover == cover and prefs.photo == wall)
	bar._choose_option(Settings.BarType.LINEAR, "bar_type")
	assert(not _button(bar.TIPS.cover_art) and not _cover_slider() and prefs.photo == wall)
	bar._choose_option(Settings.BarType.CIRCULAR, "bar_type")
	assert(_cover_slider().value == 72)
	bar._choose_option(Settings.BarType.LINEAR_CENTERED, "bar_type")
	assert(not _button(bar.TIPS.cover_art) and not _cover_slider())
	bar._choose_option(Settings.BarType.CIRCULAR_CENTERED, "bar_type")
	assert(_cover_slider().value == 72 and prefs.cover == cover and prefs.cover_crop == crop)
	prefs.show_curve = true
	prefs.show_outer_curve = false
	app.switch_scene(app.scene_types[0])
	assert(not app.roll.prefs.cover and not app.roll.prefs.photo)
	app.switch_scene(app.scene_types[1])
	prefs = bar.prefs
	assert(prefs.bar_type == Settings.BarType.CIRCULAR_CENTERED)
	assert(prefs.show_curve and prefs.show_inner_curve and not prefs.show_outer_curve)
	assert(prefs.cover and prefs.photo and prefs.cover_crop.is_equal_approx(crop))
	assert(prefs.photo_crop.is_equal_approx(wall_crop))
	prefs.expanded.bars = true
	bar._set_tab(1)
	assert(_cover_slider().value == 72 and prefs.cover_size == 0.72)
	_button(bar.TIPS.remove_cover).pressed.emit()
	assert(not prefs.cover and not _cover_slider() and prefs.cover_path.is_empty() and prefs.photo and prefs.use_photo)
	await _check_other_backgrounds()
	app.free()
	if DirAccess.dir_exists_absolute(Samples):
		for file in DirAccess.get_files_at(Samples):
			if file.get_extension().to_lower() in Artwork.EXTENSIONS:
				var path := Samples.path_join(file)
				var image := Artwork.read(path)
				assert(image and not image.is_empty(), file)
				if file.get_extension() in Artwork.MOBILE_EXTENSIONS:
					var format := Artwork.MediaPath.document_format(path)
					assert(Artwork._read_document(path, format).get_size() == image.get_size())
				else:
					assert(not Artwork.read(path, true))
				print(file, " ", image.get_size())
	print("Artwork checks passed")
	quit()
