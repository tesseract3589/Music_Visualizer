extends Control

signal open_requested(kind: String)
signal sync_requested
signal save_requested
signal preset_requested(saving: bool)
signal detach_requested
signal detach_midi_requested
signal scene_requested(scene: SceneType)
signal language_requested(code: String)
signal display_wheel(event: InputEventMouseButton)
signal display_pinch(previous: Vector2, center: Vector2, ratio: float)
signal updated

const Style = preload("res://ui/style.gd")
const SceneButton = preload("res://ui/scene_button.gd")
const Preferences = preload("res://preferences.gd")
const SceneType = preload("res://resources/scene_type.gd")
const Category = preload("res://resources/settings_category.gd")
const SceneSettings = preload("res://scene_settings.gd")
const Playback = preload("res://music/playback.gd")
const Palette = preload("res://ui/palette.gd")
const ImageCrop = preload("res://ui/image_crop.gd")
const BackgroundPreview = preload("res://ui/background_preview.gd")
const TouchGesture = preload("res://ui/touch_gesture.gd")
const MediaPath = preload("res://media_path.gd")
const DIRECT_COLORS := ["bar_color", "bar_low_color", "bar_high_color", "spark_color", "impact_color",
	"flow_low_color", "flow_high_color"]
const CURVE_COLORS := ["curve_color", "curve_low_color", "curve_high_color"]
const PANEL_WIDTH := 390
const CONTENT_TOP := 94.0
const EXPAND := Control.SIZE_EXPAND_FILL

# Read editable strings from the resource, without folding them into script constants.
const Texts = preload("res://resources/localization.gd")
var TIPS: Texts.Tooltips:
	get: return Texts.tooltips
var messages: Texts.Messages:
	get: return Texts.messages
var captions: Texts.Labels:
	get: return Texts.labels
var formats: Texts.Formats:
	get: return Texts.formats
var _tile_modes: Array:
	get: return [captions.auto_color, captions.single_color, captions.track_color]
var _color_modes: Array:
	get: return [captions.single, captions.global_color, captions.per_bar]
var key_modes: Dictionary:
	get:
		return {
			SceneSettings.KeyMode.TILE: captions.tile_color,
			SceneSettings.KeyMode.CUSTOM: captions.key_custom,
			SceneSettings.KeyMode.MONOCHROME: captions.key_mono,
		}

var preferences: Preferences
var mobile := OS.has_feature("mobile")
var _backdrop := TouchGesture.new()
var _controls_open := false
var _scroll_tab := 0
var _audio_formats: String:
	get: return messages.audio_formats_mobile if mobile else messages.audio_formats
var _audio_tip: String:
	get: return TIPS.audio_only_touch if mobile else TIPS.audio_only
var prefs: SceneSettings
var _defaults := SceneSettings.new()
var _scenes: Array[SceneType]
var _scene: SceneType
var player: Playback
var style := Style.new()
var _bar: PanelContainer
var _panel: PanelContainer
var _shade: ColorRect
var _crop: ImageCrop
var _crop_title: Label
var _crop_hint: Label
var _cancel_crop: Button
var _apply_crop: Button
var _return_to_settings := false
var _menu := ""
var _tab := 0
var _tracks := PackedStringArray()
var _filename := ""
var _scene_picker: Button
var _file_button: Button
var _settings_button: Button
var _hide_button: Button
var _play: Button
var _time: Label
var _end: Label
var _seek: HSlider
var _dragging := false
var _resume := false
var _scroll := 0
var _settings_scroll: ScrollContainer
var _display_updates: Array[Callable] = []
var _sections: VBoxContainer
var _track_count: Label
var _offset_field: LineEdit
var _keyboard_field: LineEdit
var _offset_slider: HSlider
var _sync_button: Button
var _save_button: Button
var _sync_applied := false
var _sync_percent := -1
var _file_message := ""
var _color_target := ""
var _track_slot := -1
var _flow_slot := -1


func configure(session: Preferences, playback: Playback, scenes: Array[SceneType]) -> void:
	preferences = session
	player = playback
	_scenes = scenes
	mouse_filter = MOUSE_FILTER_IGNORE
	_backdrop.tapped.connect(close_menu)
	_backdrop.pinched.connect(func(previous: Vector2, center: Vector2, ratio: float):
		if _menu == "settings" and _scene.audio_only:
			display_pinch.emit(get_transform() * previous, get_transform() * center, ratio)
	)
	resized.connect(_fit_settings)
	resized.connect(_fit_crop)


func fit_mobile(area: Rect2) -> void:
	# Scale the controls independently so the visualizer still fills the screen.
	if not area.has_area():
		return
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	var factor := minf(area.size.x / 760.0, area.size.y / 520.0)
	scale = Vector2.ONE * factor
	size = (area.size / factor).floor()
	position = area.position


func set_scene_type(scene: SceneType) -> void:
	_scene = scene
	prefs = preferences.scene
	_scroll = 0
	_build_bar()


func refresh_language(tracks: PackedStringArray) -> void:
	_tracks = tracks
	_file_message = ""
	_build_bar()
	if _crop:
		move_child(_bar, 0)
		_refresh_crop_text()
	elif _menu == "backgrounds":
		_backgrounds()
	else:
		_settings()


func set_song(tracks: PackedStringArray, filename: String) -> void:
	close_menu()
	_tracks = tracks
	for index in prefs.muted.keys():
		if not index is int or index < 0 or index >= tracks.size():
			prefs.muted.erase(index)
	_filename = filename
	_scroll = 0
	refresh_file_label()


func refresh_file_label() -> void:
	var filename := player.audio_name if player.audio_only else _filename
	_file_button.text = messages.choose_file if filename.is_empty() else filename
	_file_button.clip_text = not filename.is_empty()
	_file_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS if filename else TextServer.OVERRUN_NO_TRIMMING
	var hint := _audio_tip if _scene.audio_only else TIPS.file
	_file_button.tooltip_text = _file_tip(filename, TIPS.flow_audio if _scene.detect_beats else hint)
	_file_button.custom_minimum_size.x = 120 if not filename or mobile else 240


func _build_bar() -> void:
	if _bar:
		remove_child(_bar)
		_bar.queue_free()
	theme = style.make_theme(preferences.light)
	_bar = PanelContainer.new()
	_bar.mouse_force_pass_scroll_events = false
	add_child(_bar)
	_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_bar.offset_left = 20
	_bar.offset_right = -20
	_bar.offset_top = 18
	_bar.offset_bottom = CONTENT_TOP - 10
	var row := _row(_margin(_bar, 12, 10), 10)
	_scene_picker = _scene_button(row, _scene, _toggle.bind("scene"))
	_scene_picker.accessibility_name = TIPS.scene
	_scene_picker.accessibility_description = _scene.display_title
	_chevron(_scene_picker)
	_file_button = _button(row, "", _toggle.bind("file"), TIPS.file, "folder")
	_file_button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	refresh_file_label()
	_divider(row)
	_button(row, "", player.seek_to.bind(0.0), TIPS.start_touch if mobile else TIPS.start, "start")
	_play = _button(row, "", player.toggle, TIPS.play_touch if mobile else TIPS.play, "play", "Inverted")
	_play.custom_minimum_size = Vector2(44, 44)
	_time = _label(row, "", true)
	_time.custom_minimum_size.x = 52
	_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_seek = _slider(row, 0, 1, 0.001, 0, TIPS.seek)
	_seek.scrollable = false
	_seek.drag_started.connect(func():
		_dragging = true
		_resume = player.running
		if _resume:
			player.toggle()
	)
	_seek.value_changed.connect(func(value: float): player.seek_to(value))
	_seek.drag_ended.connect(func(_was_changed: bool):
		_dragging = false
		if _resume and player.time < player.duration and not player.running:
			player.toggle()
	)
	_end = _label(row, "", true)
	_end.custom_minimum_size.x = 52
	_end.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_divider(row)
	_settings_button = _button(row, "", _toggle.bind("settings"), TIPS.settings, "settings")
	_settings_button.accessibility_name = captions.settings
	_hide_button = _button(row, "", _hide_bar, TIPS.hide_touch if mobile else TIPS.hide, "hidden")
	_hide_button.accessibility_name = captions.hide_toolbar
	refresh_playback()


func _hide_bar() -> void:
	close_menu()
	hide()


func cancel_gestures() -> void:
	_backdrop.reset()
	_resume = false
	_dragging = false
	if _crop:
		_crop._touch.reset()


func refresh_playback() -> void:
	if mobile and _keyboard_field:
		var height := DisplayServer.virtual_keyboard_get_height() if _keyboard_field.has_focus() else 0
		_fit_keyboard(height)
	_play.disabled = player.duration <= 0
	_seek.editable = not _play.disabled
	_play.icon = style.icon("pause" if player.running else "play")
	_time.text = formats.time_text(player.time)
	_end.text = formats.time_text(player.duration)
	if not _dragging:
		_seek.max_value = maxf(0.001, player.duration)
		_seek.set_value_no_signal(player.time)


func _fit_keyboard(height: int) -> void:
	# Move only the file or palette popup. Restore its anchor when editing ends.
	var top := CONTENT_TOP
	if height > 0:
		var bottom := get_window().size.y - height
		var field_bottom := _keyboard_field.get_screen_transform() * _keyboard_field.size
		var pixels := get_screen_transform().get_scale().y
		var limit := _panel.position.y + (bottom - field_bottom.y) / pixels - 8
		top = clampf(limit, 0.0, CONTENT_TOP)
	if not is_equal_approx(_panel.position.y, top):
		_panel.position.y = top


func _gui_input(event: InputEvent) -> void:
	if _backdrop.handle(event):
		return
	if _is_click(event):
		close_menu()
	elif _menu == "settings" and _scene.audio_only and event is InputEventMouseButton \
			and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		# The settings backdrop covers the canvas. Its panels consume their own scrolls.
		display_wheel.emit(event.xformed_by(get_transform()))


func _is_click(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		return event.pressed
	# Godot also sends wheel events as mouse buttons, even through STOP controls.
	return event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION \
		and event.pressed and event.button_index in [
		MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]


func _scene_button(parent: Control, scene: SceneType, action: Callable, in_menu := false) -> Button:
	var button := SceneButton.new()
	button.icon = scene.icon if scene.icon else preload("res://assets/icons/piano_drop.svg")
	if in_menu:
		button.text = scene.display_title
		button.always_show_title = mobile or DisplayServer.is_touchscreen_available()
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _toggle(key: String) -> void:
	if key == _menu or (key == "settings" and _menu in ["mode", "palette", "backgrounds"]):
		close_menu()
		return
	match key:
		"scene":
			var list := _popup("scene", 0)
			for scene in _scenes:
				var option := _scene_button(list, scene, scene_requested.emit.bind(scene), true)
				if scene == _scene:
					_chevron(option, "check")
		"file":
			if _scene.audio_only and not player.stream:
				close_menu()
				open_requested.emit("audio")
			else:
				show_files()
		"settings":
			_settings()


func close_menu() -> void:
	_backdrop.reset()
	_display_updates.clear()
	if _shade:
		remove_child(_shade)
		_shade.queue_free()
		_shade = null
		_crop = null
	if _settings_scroll:
		if _scroll_tab == 1:
			_scroll = _settings_scroll.scroll_vertical
		_settings_scroll = null
		_sections = null
		_track_count = null
	_sync_button = null
	_save_button = null
	_keyboard_field = null
	if _panel:
		remove_child(_panel)
		_panel.queue_free()
		_panel = null
	_menu = ""
	mouse_filter = MOUSE_FILTER_IGNORE


func has_menu() -> bool:
	return not _menu.is_empty()


func go_back() -> void:
	if _menu in ["palette", "mode", "backgrounds"] or (_crop and _return_to_settings):
		_settings()
	else:
		close_menu()


func _popup(key: String, width := PANEL_WIDTH) -> VBoxContainer:
	close_menu()
	_menu = key
	mouse_filter = MOUSE_FILTER_STOP
	_panel = PanelContainer.new()
	add_child(_panel)
	_panel.mouse_filter = MOUSE_FILTER_STOP
	_panel.mouse_force_pass_scroll_events = false
	_panel.custom_minimum_size.x = width
	if key == "crop":
		_shade = ColorRect.new()
		_shade.color = Color(0, 0, 0, 0.64)
		_shade.mouse_force_pass_scroll_events = false
		add_child(_shade)
		move_child(_shade, _panel.get_index())
		_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
		return _column(_margin(_panel, 20, 16), 12)
	if key == "scene":
		_panel.position = Vector2(20, CONTENT_TOP)
		_panel.minimum_size_changed.connect(_panel.reset_size)
		return _column(_margin(_panel, 12, 12), 8)
	if key == "file":
		_panel.position = Vector2(20 + _scene_picker.get_combined_minimum_size().x + 10, CONTENT_TOP)
	else:
		_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		_panel.offset_left = -20 - width
		_panel.offset_right = -20
		_panel.offset_top = CONTENT_TOP
		_panel.offset_bottom = CONTENT_TOP
	if mobile and key == "file":
		return _column(_margin(_panel, 16, 10), 5)
	return _column(_margin(_panel, 16, 16), 8 if mobile else 12)


func show_error(message: String) -> void:
	var list := _popup("error", 440)
	var row := _row(list)
	_notice(row, message)
	_button(row, "", close_menu, TIPS.close_touch if mobile else TIPS.close, "close")


func _notice(parent: Control, message: String, subtle := false) -> void:
	var label := _label(parent, message, subtle)
	label.size_flags_horizontal = EXPAND
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.max_lines_visible = 3
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.tooltip_text = message
	label.mouse_filter = MOUSE_FILTER_STOP


func show_files() -> void:
	var list := _popup("file", 405)
	if _scene.audio_only:
		_file_row(list, messages.audio_name, player.audio_name, "audio", "audio", _audio_tip)
		return
	if _scene.detect_beats:
		_file_row(list, messages.audio_name, player.audio_name, "audio", "audio", TIPS.flow_audio)
	_file_row(list, messages.midi_name, _filename, "midi", "piano", TIPS.midi)
	if not _scene.detect_beats:
		_file_row(list, messages.audio_name, player.audio_name, "audio", "audio", TIPS.audio)
	if not player.stream or player.audio_only:
		return
	if not _filename.is_empty():
		var actions := _row(list)
		_sync_button = _button(actions, "", _request_sync, TIPS.sync, "sync", "Inverted")
		_sync_button.size_flags_horizontal = EXPAND
		_sync_button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_save_button = _button(actions, messages.save_midi, _request_save, TIPS.save_midi, "save", "Inverted")
		_save_button.size_flags_horizontal = EXPAND
		_refresh_sync_button()
		if not _file_message.is_empty():
			_notice(list, _file_message, true)
	_line(list)
	var row := _row(list)
	var title := _label(row, captions.offset)
	title.size_flags_horizontal = EXPAND
	title.tooltip_text = TIPS.offset
	title.mouse_filter = MOUSE_FILTER_STOP
	_offset_field = _edit(row, formats.decimal_text(player.offset, 3, true), TIPS.edit_offset, 110)
	_offset_field.text_submitted.connect(func(_value: String): _offset_field.release_focus())
	_offset_field.focus_exited.connect(_commit_offset)
	_label(row, formats.offset_seconds, true)
	_button(row, "", _adjust.bind(0.0), TIPS.reset, "reset", "Raised")
	_offset_slider = _slider(list, -10, 10, 0.001, player.offset, TIPS.offset)
	_offset_slider.value_changed.connect(_adjust)
	_nudge_row(list, 1.0)
	if mobile or DisplayServer.is_touchscreen_available():
		_nudge_row(list, -1.0)


func _nudge_row(list: Control, direction: float) -> void:
	var nudges := _row(list)
	for step in [0.1, 0.01, 0.001]:
		var value: float = direction * step
		var tip := TIPS.controls_offset_touch if mobile else TIPS.nudge
		var button := _button(nudges, formats.decimal_text(value, -1, true), _nudge.bind(value), tip, "", "Raised")
		button.size_flags_horizontal = EXPAND
		if direction > 0:
			button.gui_input.connect(_right_click.bind(step))


func _request_sync() -> void:
	if not _file_message.is_empty():
		_file_message = ""
		show_files()
	sync_requested.emit()


func _request_save() -> void:
	if _offset_field.has_focus():
		_offset_field.release_focus() # Commit any typed offset before opening the dialog.
	save_requested.emit()


func set_sync_status(applied: bool, percent := -1) -> void:
	_file_message = ""
	if applied == _sync_applied and percent == _sync_percent:
		return
	_sync_applied = applied
	_sync_percent = percent
	if _sync_button:
		_refresh_sync_button()
		if percent < 0:
			_offset_field.text = formats.decimal_text(player.offset, 3, true)
			_offset_slider.set_value_no_signal(player.offset)


func show_file_message(message: String) -> void:
	_file_message = message
	if _menu == "file":
		show_files()


func _refresh_sync_button() -> void:
	_save_button.visible = _sync_applied
	_sync_button.theme_type_variation = "Raised" if _sync_applied else "Inverted"
	if _sync_percent >= 0:
		_sync_button.text = messages.sync_cancel.format({"percent": _sync_percent})
		_sync_button.icon = style.icon("close")
		_sync_button.tooltip_text = TIPS.cancel_sync
	elif _sync_applied:
		_sync_button.text = messages.sync_undo
		_sync_button.icon = style.icon("check")
		_sync_button.tooltip_text = TIPS.undo_sync
	else:
		_sync_button.text = messages.sync_start
		_sync_button.icon = style.icon("sync")
		_sync_button.tooltip_text = TIPS.sync


func _file_tip(filename: String, hint: String) -> String:
	hint = hint.format({"formats": _audio_formats})
	return TIPS.selected_file.format({"filename": filename, "hint": hint}) if filename else hint


func _file_row(parent: Control, title: String, filename: String, kind: String, icon: String, tip: String) -> void:
	var row := _row(parent)
	var label := _label(row, title)
	label.custom_minimum_size.x = 60
	var text := filename if filename else (messages.choose_file if kind == "midi" else _audio_formats)
	var file := _button(row, text, open_requested.emit.bind(kind), _file_tip(filename, tip), icon, "Raised")
	file.alignment = HORIZONTAL_ALIGNMENT_LEFT
	if filename:
		file.clip_text = true
		file.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	file.size_flags_horizontal = EXPAND
	if kind == "audio" and filename:
		_button(row, "", _detach, TIPS.detach, "close")
	elif kind == "midi" and filename and _scene.detect_beats:
		_button(row, "", detach_midi_requested.emit, TIPS.detach_midi, "close")


func _detach() -> void:
	detach_requested.emit()
	_file_message = ""
	if _scene.audio_only:
		close_menu()
	else:
		show_files()


func _commit_offset() -> void:
	if not is_instance_valid(_offset_field) or not _offset_field.is_inside_tree():
		return
	_adjust(formats.parse_offset(_offset_field.text, player.offset))


func _right_click(event: InputEvent, step: float) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		_nudge(-step)


func _nudge(step: float) -> void:
	_adjust(player.offset + step)


func _adjust(seconds: float) -> void:
	player.set_offset(seconds)
	_offset_field.text = formats.decimal_text(player.offset, 3, true)
	_offset_slider.set_value_no_signal(player.offset)
	updated.emit()


func _settings(notice := "") -> void:
	var list := _popup("settings")
	var tabs := _row(list)
	_segment(tabs, captions.ui, _tab == 0, _set_tab.bind(0), TIPS.ui)
	_segment(tabs, captions.visual, _tab == 1, _set_tab.bind(1), TIPS.visual)
	_line(list)
	_scroll_tab = _tab
	_settings_scroll = ScrollContainer.new()
	list.add_child(_settings_scroll)
	_settings_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_sections = _column(_settings_scroll, 8)
	_sections.size_flags_horizontal = EXPAND
	_sections.minimum_size_changed.connect(_fit_settings)
	if _tab == 0:
		var languages := _setting_row(_sections, captions.language)
		for code: String in Texts.PACKS:
			var label: String = Texts.PACKS[code].labels.language_name
			_segment(languages, label, code == preferences.language, language_requested.emit.bind(code), TIPS.language)
		var themes := _setting_row(_sections, captions.theme)
		_segment(themes, captions.light, preferences.light, _light.bind(true), TIPS.theme, "sun")
		_segment(themes, captions.dark, not preferences.light, _light.bind(false), TIPS.theme, "moon")
		_controls_category()
		_fit_settings()
		return

	for category in _scene.categories:
		if player.audio_only and "tracks" in category.settings:
			continue
		_category(category)
	_line(list)
	if notice:
		_notice(list, notice, true)
	var actions := _row(list)
	var save := _button(actions, messages.preset_save, preset_requested.emit.bind(true), TIPS.save_preset, "save", "Raised")
	var load_button := _button(actions, messages.preset_load, preset_requested.emit.bind(false), TIPS.load_preset, "folder", "Raised")
	save.size_flags_horizontal = EXPAND
	load_button.size_flags_horizontal = EXPAND
	_button(list, captions.reset_scene, _reset_scene_settings, TIPS.reset_scene, "", "ResetAll")
	_fit_settings()
	_settings_scroll.set_deferred("scroll_vertical", _scroll)


func _controls_category() -> void:
	var header := _button(_sections, captions.controls, Callable(), TIPS.category, "", "Raised")
	var arrow := _chevron(header, "down" if _controls_open else "right")
	var body := _column(_sections, 8)
	body.visible = _controls_open
	header.pressed.connect(func():
		_controls_open = not _controls_open
		body.visible = _controls_open
		arrow.texture = style.icon("down" if _controls_open else "right")
	)
	_control_hint(body, "hidden", TIPS.hide_touch if mobile else TIPS.hide)
	_control_hint(body, "play", TIPS.play_touch if mobile else TIPS.play)
	_control_hint(body, "start", TIPS.start_touch if mobile else TIPS.start)
	_control_hint(body, "audio", TIPS.seek)
	_control_hint(body, "back", TIPS.controls_back_touch if mobile else TIPS.controls_back)
	_control_hint(body, "sync", TIPS.controls_bars_touch if mobile else TIPS.controls_bars)
	_control_hint(body, "crop", TIPS.controls_crop_touch if mobile else TIPS.controls_crop)
	_control_hint(body, "tracks", TIPS.controls_offset_touch if mobile else TIPS.controls_offset)


func _control_hint(parent: Control, icon: String, text: String) -> void:
	var row := _row(_margin(parent, 8, 0), 12)
	var image := TextureRect.new()
	row.add_child(image)
	image.texture = style.icon(icon)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.custom_minimum_size = Vector2(20, 20)
	image.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	image.modulate = style.dim
	image.mouse_filter = MOUSE_FILTER_IGNORE
	var label := _label(row, text)
	label.size_flags_horizontal = EXPAND
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func show_preset_result(message: String, applied := false) -> void:
	if applied and _settings_scroll:
		_settings_scroll.scroll_vertical = 0
	_tab = 1
	_settings(message)


func _reset_scene_settings() -> void:
	prefs.expanded.clear()
	preferences.apply_scene_settings(SceneSettings.new(_scene.id))
	_settings_scroll.scroll_vertical = 0
	_settings()
	updated.emit()


func _fit_settings() -> void:
	if not _settings_scroll:
		return
	var fixed_height := _panel.get_combined_minimum_size().y - _settings_scroll.get_combined_minimum_size().y
	var available := size.y - _panel.position.y - fixed_height - 20
	_settings_scroll.custom_minimum_size.y = minf(_sections.get_combined_minimum_size().y, maxf(80, available))
	_panel.reset_size()


func _category(category: Category) -> void:
	var header := _button(_sections, category.display_title, Callable(), TIPS.category, "", "Raised")
	var body := _margin(_sections, 8, 0)
	body.visible = prefs.expanded.get(category.id, false)
	var arrow := _chevron(header, "down" if body.visible else "right")
	if "tracks" in category.settings:
		header.tooltip_text = TIPS.tracks
		_track_count = _label(header, "", true)
		_track_count.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
		_track_count.offset_left = -130
		_track_count.offset_right = -38
		_track_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_update_track_count()
	if body.visible:
		_fill_category(body, category)
	header.pressed.connect(func():
		body.visible = not body.visible
		if body.visible and not body.get_child_count():
			_fill_category(body, category)
		prefs.expanded[category.id] = body.visible
		arrow.texture = style.icon("down" if body.visible else "right")
	)


func _fill_category(body: Control, category: Category) -> void:
	var rows := _column(body, 8)
	for setting in category.settings:
		_add_setting(rows, setting)


func _uses_lightning() -> bool:
	if _scene.audio_only:
		return prefs.bar_shape == SceneSettings.BarShape.LIGHTNING
	return prefs.tile_shape == SceneSettings.TileShape.DROP and prefs.tile_tail == SceneSettings.TileTail.LIGHTNING


func _add_setting(parent: Control, setting: String) -> void:
	match setting:
		"flow_particles":
			var low := _integer_setting(parent, captions.flow_min_particles, "flow_min_particles",
				1, SceneSettings.MAX_FLOW_PARTICLES, formats.spark_count, TIPS.flow_min_particles)
			var high := _integer_setting(parent, captions.flow_max_particles, "flow_max_particles",
				1, SceneSettings.MAX_FLOW_PARTICLES, formats.spark_count, TIPS.flow_max_particles)
			low.value_changed.connect(func(_value): high.value = prefs.flow_max_particles)
			high.value_changed.connect(func(_value): low.value = prefs.flow_min_particles)
		"flow_color_mode":
			_flow_colors(parent)
		"flow_speed":
			_percent_setting(parent, captions.flow_speed, setting, TIPS.flow_speed,
				roundi(SceneSettings.MIN_FLOW_SPEED * 100), roundi(SceneSettings.MAX_FLOW_SPEED * 100))
		"flow_noise":
			_percent_setting(parent, captions.flow_noise, setting, TIPS.flow_noise)
		"flow_trail_ms":
			_integer_setting(parent, captions.flow_trail_ms, setting, 0, SceneSettings.MAX_FLOW_TRAIL_MS,
				formats.milliseconds, TIPS.flow_trail_ms, 25)
		"flow_attack_ms":
			_integer_setting(parent, captions.flow_attack_ms, setting, 0, SceneSettings.MAX_FLOW_ATTACK_MS,
				formats.milliseconds, TIPS.flow_attack_ms, 10)
		"flow_release_ms":
			_integer_setting(parent, captions.flow_release_ms, setting, 0, SceneSettings.MAX_RELEASE_MS,
				formats.milliseconds, TIPS.flow_release_ms, 25)
		"flow_sensitivity":
			if player.audio_only:
				_percent_setting(parent, captions.flow_sensitivity, setting, TIPS.flow_sensitivity)
		"bar_type":
			var row := _setting_row(parent, captions.bar_type)
			_mode_button(row, [captions.linear, captions.circular, captions.linear_centered, captions.circular_centered],
				prefs.bar_type, TIPS.bar_type, [TIPS.linear, TIPS.circular, TIPS.linear_centered, TIPS.circular_centered],
				_choose_option.bind(setting))
		"cover_art":
			if prefs.bars_circular():
				_image_row(_setting_row(parent, captions.cover_art), true)
		"cover_size":
			if prefs.bars_circular() and prefs.cover:
				_percent_setting(parent, captions.cover_size, setting, TIPS.cover_size)
		"bar_inverted":
			if not prefs.bars_centered():
				_checkbox(parent, captions.bar_inverted, setting, TIPS.bar_inverted)
		"bar_rotation":
			_integer_setting(parent, captions.bar_rotation, setting, 0, 360, formats.degrees, TIPS.bar_rotation)
		"bar_width":
			_percent_setting(parent, captions.bar_width, setting, TIPS.bar_width)
		"bar_shape":
			var row := _setting_row(parent, captions.bar_shape)
			var shapes := [captions.rectangle, captions.triangle, captions.diamond, captions.lightning]
			_mode_button(row, shapes, prefs.bar_shape, TIPS.bar_shape,
				[TIPS.rectangle, TIPS.triangle, TIPS.diamond, TIPS.lightning], _choose_option.bind(setting))
		"bar_roundness":
			if prefs.bar_shape != SceneSettings.BarShape.LIGHTNING:
				var key: String = SceneSettings.ROUNDNESS_KEYS[prefs.bar_shape]
				_percent_setting(parent, captions.bar_roundness, key, TIPS.bar_roundness)
		"bolt_spacing":
			if _uses_lightning():
				_integer_setting(parent, captions.bolt_spacing, setting, SceneSettings.MIN_BOLT_SPACING,
					SceneSettings.MAX_BOLT_SPACING, formats.pixels, TIPS.bolt_spacing)
		"bolt_variation":
			if _uses_lightning():
				_percent_setting(parent, captions.bolt_variation, setting, TIPS.bolt_variation)
		"bolt_period_ms":
			if _uses_lightning():
				_integer_setting(parent, captions.bolt_period_ms, setting, SceneSettings.MIN_BOLT_PERIOD,
					SceneSettings.MAX_BOLT_PERIOD, formats.milliseconds, TIPS.bolt_period_ms, 10)
		"bolt_async":
			if _uses_lightning():
				_bolt_timing(parent)
		"bar_count":
			_integer_setting(parent, captions.bar_count, setting, SceneSettings.MIN_BARS, SceneSettings.MAX_BARS, formats.bar_count, TIPS.bar_count)
		"bar_root":
			_integer_setting(parent, captions.bar_root, setting, 0, SceneSettings.MAX_ROOT, formats.pixels, TIPS.bar_root)
		"bar_peak_height", "curve_peak_height":
			_percent_setting(parent, captions.peak_height, setting, TIPS.get(setting))
		"bar_release_ms", "curve_release_ms":
			var title: String = captions.get(setting)
			_integer_setting(parent, title, setting, 0, SceneSettings.MAX_RELEASE_MS, formats.milliseconds, TIPS.get(setting), 10)
		"bar_color":
			_bar_colors(parent)
		"show_frequencies":
			_checkbox(parent, captions.show_frequencies, setting, TIPS.show_frequencies)
		"show_reflection":
			_checkbox(parent, captions.show_reflection, setting, TIPS.show_reflection)
		"show_curve":
			var check := _checkbox(parent, captions.show_curve, setting, TIPS.show_curve)
			if prefs.bars_centered():
				var sides := _row(parent)
				sides.visible = prefs.show_curve
				var inner := "show_inner_curve" if prefs.bars_circular() else "show_lower_curve"
				var outer := "show_outer_curve" if prefs.bars_circular() else "show_upper_curve"
				_checkbox(sides, captions.get(inner), "show_inner_curve", TIPS.get(inner)).size_flags_horizontal = EXPAND
				_checkbox(sides, captions.get(outer), "show_outer_curve", TIPS.get(outer)).size_flags_horizontal = EXPAND
				check.toggled.connect(sides.set_visible)
		"curve_color":
			_curve_colors(parent)
		"curve_width":
			_integer_setting(parent, captions.curve_width, setting, 1, SceneSettings.MAX_CURVE_WIDTH, formats.pixels, TIPS.curve_width)
		"curve_samples":
			_integer_setting(parent, captions.curve_samples, setting, SceneSettings.MIN_CURVE_SAMPLES,
				SceneSettings.MAX_CURVE_SAMPLES, formats.curve_samples, TIPS.curve_samples)
		"display_x", "display_y":
			var title: String = captions.get(setting)
			_percent_setting(parent, title, setting, TIPS.display_position)
		"display_width", "display_height":
			var title: String = captions.get(setting)
			_percent_setting(parent, title, setting, TIPS.controls_bars_touch if mobile else TIPS.display_size,
				roundi(SceneSettings.MIN_DISPLAY * 100), roundi(SceneSettings.MAX_DISPLAY * 100))
		"tile_color":
			var row := _setting_row(parent, captions.tile_color)
			_mode_button(row, _tile_modes, prefs.mode, TIPS.mode,
				[TIPS.auto_color, TIPS.single_color, TIPS.track_color], _choose_mode)
			if prefs.mode == SceneSettings.Mode.SINGLE:
				_swatch(row, prefs.single, _palette.bind("single"))
		"fall_speed":
			_fall_speed(parent)
		"tile_width":
			_percent_setting(parent, captions.tile_width, setting, TIPS.tile_width)
		"tile_shape":
			var row := _setting_row(parent, captions.tile_shape)
			_mode_button(row, [captions.rectangle, captions.diamond, captions.drop], prefs.tile_shape,
				TIPS.tile_shape, [TIPS.tile_rectangle, TIPS.tile_diamond, TIPS.drop], _choose_option.bind(setting))
		"tile_roundness":
			if prefs.tile_shape != SceneSettings.TileShape.DROP:
				var key: String = SceneSettings.TILE_ROUNDNESS_KEYS[prefs.tile_shape]
				_percent_setting(parent, captions.tile_roundness, key, TIPS.tile_roundness)
		"tile_tail":
			if prefs.tile_shape == SceneSettings.TileShape.DROP:
				var row := _setting_row(parent, captions.tile_tail)
				_mode_button(row, [captions.basic_tail, captions.smoke, captions.lightning], prefs.tile_tail,
					TIPS.tile_tail, [TIPS.basic_tail, TIPS.smoke, TIPS.lightning_tail], _choose_option.bind(setting))
		"smoke_wavelength", "smoke_period_ms":
			if prefs.tile_shape == SceneSettings.TileShape.DROP and prefs.tile_tail == SceneSettings.TileTail.SMOKE:
				if setting == "smoke_wavelength":
					_integer_setting(parent, captions.smoke_wavelength, setting, SceneSettings.MIN_SMOKE_WAVELENGTH,
						SceneSettings.MAX_SMOKE_WAVELENGTH, formats.pixels, TIPS.smoke_wavelength, 2)
				else:
					_integer_setting(parent, captions.smoke_period_ms, setting, SceneSettings.MIN_SMOKE_PERIOD,
						SceneSettings.MAX_SMOKE_PERIOD, formats.milliseconds, TIPS.smoke_period_ms, 50)
		"tile_transparency":
			_percent_setting(parent, captions.tile_opacity, setting, TIPS.tile_opacity)
		"tracks":
			_track_list(parent)
		"key_color":
			var row := _setting_row(parent, captions.key_mode)
			_mode_button(row, key_modes.values(), key_modes.keys().find(prefs.key_mode), TIPS.key_mode,
				[TIPS.key_tile, TIPS.key_custom, TIPS.key_mono], _choose_key_mode)
			if prefs.key_mode == SceneSettings.KeyMode.CUSTOM:
				_swatch(row, prefs.key_custom, _palette.bind("key"))
		"key_brightness":
			if prefs.key_mode == SceneSettings.KeyMode.TILE:
				_percent_setting(parent, captions.key_brightness, setting, TIPS.key_brightness, -100)
		"monochrome_strength":
			if prefs.key_mode == SceneSettings.KeyMode.MONOCHROME:
				_percent_setting(parent, captions.monochrome_strength, setting, TIPS.monochrome_strength)
		"key_depth":
			_checkbox(parent, captions.key_depth, setting, TIPS.key_depth)
		"show_octaves":
			_checkbox(parent, captions.show_octaves, setting, TIPS.show_octaves)
		"spark_color", "impact_color":
			var key := setting + "_mode"
			var mode: int = prefs.get(key)
			var row := _setting_row(parent, captions.get(setting))
			_mode_button(row, [captions.tile_color, captions.key_custom], mode, TIPS.get(setting),
				[TIPS.effect_tile, TIPS.effect_custom], _choose_option.bind(key))
			if mode == SceneSettings.EffectColorMode.CUSTOM:
				_swatch(row, prefs.get(setting), _palette.bind(setting))
		"spark_transparency":
			_percent_setting(parent, captions.spark_transparency, setting, TIPS.spark_transparency)
		"impact_brightness", "impact_width", "impact_height":
			_percent_setting(parent, captions.get(setting), setting, TIPS.get(setting), 0, 200)
		"spark_count":
			_integer_setting(parent, captions.spark_count, setting, 0, SceneSettings.MAX_SPARK_COUNT,
				formats.spark_count, TIPS.spark_count)
		"spark_size":
			_integer_setting(parent, captions.spark_size, setting, 1, SceneSettings.MAX_SPARK_SIZE, formats.pixels, TIPS.spark_size)
		"spark_height":
			_integer_setting(parent, captions.spark_height, setting, 0, SceneSettings.MAX_SPARK_HEIGHT, formats.pixels, TIPS.spark_height, 4)
		"spark_spread":
			_integer_setting(parent, captions.spark_spread, setting, 0, SceneSettings.MAX_SPARK_SPREAD, formats.pixels, TIPS.spark_spread, 2)
		"spark_lifetime_ms":
			_integer_setting(parent, captions.spark_lifetime_ms, setting, SceneSettings.MIN_SPARK_LIFETIME_MS,
				SceneSettings.MAX_SPARK_LIFETIME_MS, formats.milliseconds, TIPS.spark_lifetime_ms, 50)
		"impact_attack_ms":
			_integer_setting(parent, captions.impact_attack_ms, setting, 0, SceneSettings.MAX_IMPACT_ATTACK_MS,
				formats.milliseconds, TIPS.impact_attack_ms, 5)
		"impact_release_ms":
			_integer_setting(parent, captions.impact_release_ms, setting, 0, SceneSettings.MAX_RELEASE_MS,
				formats.milliseconds, TIPS.impact_release_ms, 10)
		"background":
			_background(parent)
		"show_guides":
			var check := _checkbox(parent, captions.show_guides, setting, TIPS.show_guides)
			var options := _column(parent, 8)
			options.visible = prefs.show_guides
			_guide_settings(options)
			check.toggled.connect(func(enabled: bool):
				options.visible = enabled
				if enabled:
					_settings_scroll.ensure_control_visible.call_deferred(options)
			)
		"background_transparency":
			_percent_setting(parent, captions.background_opacity, setting, TIPS.background_opacity)


func _guide_settings(parent: Control) -> void:
	var row := _setting_row(parent, captions.guide_color)
	var choose := _palette.bind("guide_color")
	var picker := _button(row, captions.auto_color, choose, TIPS.guide_color, "", "Raised") if prefs.guide_auto else _swatch(row, prefs.guide_color, choose)
	picker.tooltip_text = TIPS.guide_color
	picker.size_flags_horizontal = EXPAND
	_button(row, "", _reset_guide_color, TIPS.reset_guide_color, "reset", "Raised")
	_integer_setting(parent, captions.guide_width, "guide_width", 1, SceneSettings.MAX_GUIDE_WIDTH,
		formats.pixels, TIPS.guide_width)
	_percent_setting(parent, captions.guide_transparency, "guide_transparency", TIPS.guide_transparency)


func _reset_guide_color() -> void:
	prefs.guide_auto = true
	_settings()
	updated.emit()


func _bolt_timing(parent: Control) -> void:
	var row := _row(parent)
	var group := ButtonGroup.new()
	for staggered in [false, true]:
		var radio := CheckBox.new()
		radio.button_group = group
		radio.text = captions.bolt_async if staggered else captions.bolt_sync
		radio.tooltip_text = TIPS.bolt_async if staggered else TIPS.bolt_sync
		radio.size_flags_horizontal = EXPAND
		radio.custom_minimum_size.y = 44 if mobile else 36
		radio.focus_mode = Control.FOCUS_NONE
		radio.button_pressed = prefs.bolt_async == staggered
		radio.toggled.connect(func(selected: bool):
			if selected:
				prefs.bolt_async = staggered
				updated.emit()
		)
		row.add_child(radio)


func _checkbox(parent: Control, title: String, setting: String, tip: String) -> CheckBox:
	var check := CheckBox.new()
	parent.add_child(check)
	check.text = title
	check.focus_mode = Control.FOCUS_NONE
	check.custom_minimum_size.y = 44 if mobile else 36
	check.tooltip_text = tip
	check.button_pressed = prefs.get(setting)
	check.toggled.connect(func(value: bool):
		prefs.set(setting, value)
		updated.emit()
	)
	return check


func _mode_button(row: Control, labels: Array, selected: int, tip: String, tips: Array, choose: Callable) -> void:
	var mode := _button(row, labels[selected], Callable(), tip, "", "Raised")
	mode.pressed.connect(_modes.bind(mode, labels, selected, tips, choose))
	mode.size_flags_horizontal = EXPAND
	_chevron(mode)


func _curve_colors(parent: Control) -> void:
	var row := _setting_row(parent, captions.color_mode)
	_mode_button(row, _color_modes, prefs.curve_mode, TIPS.curve_mode,
		[TIPS.curve_color, TIPS.curve_global, TIPS.curve_per_band], _choose_option.bind("curve_mode"))
	if prefs.curve_mode == SceneSettings.BarMode.SINGLE:
		_curve_swatch(parent, "curve_color")
	else:
		_curve_swatch(parent, "curve_low_color")
		_curve_swatch(parent, "curve_high_color")


func _curve_swatch(parent: Control, key: String) -> void:
	var row := _setting_row(parent, captions.get(key))
	var swatch := _swatch(row, prefs.curve_color(key), _palette.bind(key))
	swatch.size_flags_horizontal = EXPAND
	swatch.tooltip_text = TIPS.get(key)
	_button(row, "", _reset_curve_color.bind(key), TIPS.reset_curve_color, "reset", "Raised")


func _reset_curve_color(key: String) -> void:
	prefs.curve_overrides.erase(key)
	_settings()
	updated.emit()


func _flow_colors(parent: Control) -> void:
	var row := _setting_row(parent, captions.color_mode)
	_mode_button(row, [captions.flow_palette, captions.flow_gradient], prefs.flow_color_mode,
		TIPS.flow_color_mode, [TIPS.flow_palette, TIPS.flow_gradient], _choose_option.bind("flow_color_mode"))
	if prefs.flow_color_mode == SceneSettings.FlowColorMode.GRADIENT:
		for key in ["flow_low_color", "flow_high_color"]:
			var line := _setting_row(parent, captions.get(key))
			var color := _swatch(line, prefs.get(key), _palette.bind(key))
			color.size_flags_horizontal = EXPAND
			color.tooltip_text = TIPS.get(key)
		return

	var add := _button(row, "", _add_flow_color, TIPS.flow_add_color, "plus", "Raised")
	add.accessibility_name = TIPS.flow_add_color
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	parent.add_child(grid)
	for i in prefs.flow_palette.size():
		var item := _row(grid)
		item.size_flags_horizontal = EXPAND
		item.add_theme_constant_override("separation", 2)
		var fields := {"number": i + 1}
		var swatch := _swatch(item, prefs.flow_palette[i], _edit_flow_color.bind(i))
		swatch.size_flags_horizontal = EXPAND
		swatch.tooltip_text = TIPS.flow_edit_color.format(fields)
		swatch.accessibility_name = swatch.tooltip_text
		var last := prefs.flow_palette.size() == 1
		var remove := _button(item, "", _remove_flow_color.bind(i),
			TIPS.flow_last_color if last else TIPS.flow_remove_color.format(fields), "trash")
		remove.accessibility_name = TIPS.flow_remove_color.format(fields)
		remove.disabled = last
		if not mobile:
			remove.custom_minimum_size.y = 35
	_percent_setting(parent, captions.flow_color_variation, "flow_color_variation", TIPS.flow_color_variation)


func _add_flow_color() -> void:
	prefs.flow_palette.append(Color.WHITE)
	_edit_flow_color(prefs.flow_palette.size() - 1)
	updated.emit()


func _edit_flow_color(index: int) -> void:
	_flow_slot = index
	_palette("flow_palette")


func _remove_flow_color(index: int) -> void:
	if prefs.flow_palette.size() <= 1:
		return
	prefs.flow_palette.remove_at(index)
	_settings()
	updated.emit()


func _bar_colors(parent: Control) -> void:
	var row := _setting_row(parent, captions.color_mode)
	_mode_button(row, _color_modes, prefs.bar_mode, TIPS.bar_mode,
		[TIPS.bar_color, TIPS.bar_global, TIPS.bar_per_band], _choose_option.bind("bar_mode"))
	if prefs.bar_mode == SceneSettings.BarMode.SINGLE:
		_bar_swatch(parent, "bar_color", "bar_transparency", TIPS.bar_color)
	else:
		_bar_swatch(parent, "bar_low_color", "bar_low_transparency", TIPS.bar_low)
		_bar_swatch(parent, "bar_high_color", "bar_high_transparency", TIPS.bar_high)


func _choose_option(index: int, key: String) -> void:
	prefs.set(key, index)
	_settings()
	updated.emit()


func _bar_swatch(parent: Control, key: String, transparency: String, tip: String) -> void:
	var row := _setting_row(parent, captions.get(key))
	var swatch := _swatch(row, prefs.get(key), _palette.bind(key))
	swatch.size_flags_horizontal = EXPAND
	swatch.tooltip_text = tip
	_percent_setting(parent, captions.bar_opacity, transparency, TIPS.bar_opacity)


func _background(parent: Control) -> void:
	var bg := _setting_row(parent, captions.background)
	_segment(bg, captions.color, not prefs.use_photo, _solid, TIPS.color)
	_segment(bg, captions.photo, prefs.use_photo, _photo, TIPS.photo_touch if mobile else TIPS.photo)
	if prefs.use_photo:
		_image_row(_row(parent), false)
	else:
		_swatch(bg, prefs.background, _palette.bind("background"))
	for scene in _scenes:
		if scene.id != _scene.id and scene.has_setting("background"):
			_button(parent, captions.other_background, _backgrounds, TIPS.other_background, "photo", "Raised")
			break


func _backgrounds() -> void:
	var list := _popup("backgrounds")
	_heading(list, captions.other_background)
	_line(list)
	for scene in _scenes:
		if scene.id != _scene.id and scene.has_setting("background"):
			_background_option(list, scene)


func _background_option(list: Control, scene: SceneType) -> void:
	var values := preferences.background_for(scene.id)
	var preview := BackgroundPreview.new()
	var tip := TIPS.use_background.format({"scene": scene.display_title})
	var button := _button(list, "", _apply_background.bind(preview), tip, "", "Raised")
	button.accessibility_name = scene.display_title
	button.custom_minimum_size.y = 96
	button.disabled = true
	_chevron(button, "right")
	var row := _row(button, 12)
	row.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 10
	row.offset_right = -32
	var frame := Panel.new()
	frame.custom_minimum_size = Vector2(136, 76)
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frame.add_theme_stylebox_override("panel", style.box(Color.WHITE, 8))
	frame.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	row.add_child(frame)
	frame.add_child(preview)
	preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var info := _column(row, 4)
	info.size_flags_horizontal = EXPAND
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_label(info, scene.display_title)
	var detail := _label(info, messages.image_loading, true)
	detail.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var transparency := formats.background_transparency.format({"value": roundi(values.background_transparency * 100)})
	_label(info, transparency, true)
	preview.loaded.connect(func(success: bool):
		button.disabled = not success
		if success:
			detail.text = MediaPath.filename(values.photo_path) if values.use_photo else formats.color_text(values.background)
		else:
			detail.text = messages.photo_failed
			button.tooltip_text = messages.photo_failed
		button.accessibility_description = transparency if success else messages.photo_failed
	)
	preview.start(values)


func _apply_background(preview: BackgroundPreview) -> void:
	preview.apply_to(prefs)
	_settings()
	updated.emit()


func _image_row(row: Control, is_cover: bool) -> void:
	var kind := "cover" if is_cover else "photo"
	var path := prefs.cover_path if is_cover else prefs.photo_path
	var tip := TIPS.cover_art if is_cover else (TIPS.photo_touch if mobile else TIPS.photo)
	if path.is_empty():
		var choose := _button(row, captions.choose_image, open_requested.emit.bind(kind), tip, "photo", "Raised")
		choose.size_flags_horizontal = EXPAND
		return
	var filename := MediaPath.filename(path)
	var edit := _button(row, filename, crop_image.bind(kind, path),
		_file_tip(filename, TIPS.edit_crop), "crop", "Raised")
	edit.size_flags_horizontal = EXPAND
	edit.clip_text = true
	edit.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	edit.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var replace := _button(row, "", open_requested.emit.bind(kind), tip, "folder", "Raised")
	replace.accessibility_name = messages.open_cover if is_cover else messages.open_photo
	if is_cover:
		var remove := _button(row, "", _remove_cover, TIPS.remove_cover, "close", "Raised")
		remove.accessibility_name = TIPS.remove_cover


func _remove_cover() -> void:
	prefs.clear_cover()
	photo_changed()


func is_cropping() -> bool:
	return _crop != null


func crop_image(kind: String, path: String) -> void:
	var circular := kind == "cover"
	if circular and (not _scene.audio_only or not prefs.bars_circular()):
		return
	_return_to_settings = _menu == "settings"
	var list := _popup("crop", 0)
	var header := _row(list, 12)
	_crop_title = _label(header, "")
	_crop_title.add_theme_font_size_override("font_size", 19)
	var filename := _label(header, MediaPath.filename(path), true)
	filename.clip_text = true
	filename.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	filename.size_flags_horizontal = EXPAND
	_crop = ImageCrop.new()
	list.add_child(_crop)
	_crop.size_flags_vertical = EXPAND
	var row := _row(list)
	_crop_hint = _label(row, "", true)
	_crop_hint.size_flags_horizontal = EXPAND
	_cancel_crop = _button(row, "", go_back, TIPS.cancel_crop, "close", "Raised")
	_apply_crop = _button(row, "", apply_crop, TIPS.apply_crop, "check", "Inverted")
	_apply_crop.disabled = true
	_crop.loaded.connect(_image_loaded)
	var previous := Rect2()
	if MediaPath.stored(path) == (prefs.cover_path if circular else prefs.photo_path):
		previous = prefs.cover_crop if circular else prefs.photo_crop
	_fit_crop()
	_crop.start(path, circular, previous)
	if _crop:
		_refresh_crop_text()


func _fit_crop() -> void:
	if _crop:
		_panel.size = (size - Vector2(64, 64)).min(Vector2(860, 704))
		_panel.position = (size - _panel.size) * 0.5


func _refresh_crop_text() -> void:
	_crop_title.text = captions.crop_cover if _crop.circular else captions.crop_photo
	_crop_hint.text = messages.crop_hint_touch if mobile else messages.crop_hint
	if not _crop.source:
		_crop_hint.text = messages.image_loading
	_crop.accessibility_name = _crop_title.text
	_crop.accessibility_description = _crop_hint.text
	_cancel_crop.tooltip_text = TIPS.cancel_crop_touch if mobile else TIPS.cancel_crop
	_cancel_crop.accessibility_name = _cancel_crop.tooltip_text
	_apply_crop.tooltip_text = TIPS.apply_crop_touch if mobile else TIPS.apply_crop
	_apply_crop.accessibility_name = _apply_crop.tooltip_text


func _image_loaded(success: bool) -> void:
	if not success:
		show_error(messages.cover_failed if _crop.circular else messages.photo_failed)
		return
	_apply_crop.disabled = false
	_refresh_crop_text()


func apply_crop() -> void:
	if _crop and _crop.source and prefs.set_image(_crop.circular, _crop.path, _crop.source, _crop.selection):
		MediaPath.set_retained(_crop.path, true)
		go_back()
		updated.emit()


func _set_tab(index: int) -> void:
	_tab = index
	_settings()


func _light(value: bool) -> void:
	preferences.light = value
	_build_bar()
	_settings()
	updated.emit()


func _solid() -> void:
	prefs.use_photo = false
	_settings()
	updated.emit()


func _photo() -> void:
	if not prefs.use_photo and (prefs.photo or prefs.load_photo(prefs.photo_path, prefs.photo_crop)):
		prefs.use_photo = true
		photo_changed()
	else:
		open_requested.emit("photo")


func photo_changed() -> void:
	if _menu == "settings":
		_settings()
	updated.emit()


func _modes(button: Button, labels: Array, selected: int, tips: Array, choose: Callable) -> void:
	_menu = "mode"
	var overlay := Control.new()
	_panel.add_child(overlay)
	overlay.gui_input.connect(func(event: InputEvent):
		if _is_click(event):
			go_back()
	)
	var dropdown := PanelContainer.new()
	overlay.add_child(dropdown)
	dropdown.custom_minimum_size.x = button.size.x
	var list := _column(_margin(dropdown, 6, 6), 2)
	for i in labels.size():
		var icon := "check" if selected == i else ""
		var option := _button(list, labels[i], choose.bind(i), tips[i], icon)
		option.alignment = HORIZONTAL_ALIGNMENT_LEFT
		option.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var height := dropdown.get_combined_minimum_size().y
	var point := get_global_transform().affine_inverse() * button.global_position
	var below := point.y + button.size.y + 4
	var top := below if below + height <= size.y - 20 else point.y - height - 4
	dropdown.position = Vector2(point.x, maxf(top, 4)) - _panel.position


func _choose_mode(index: int) -> void:
	prefs.mode = index
	if index == SceneSettings.Mode.TRACK:
		for category in _scene.categories:
			if "tracks" in category.settings:
				prefs.expanded[category.id] = true
	_settings()
	updated.emit()


func _choose_key_mode(index: int) -> void:
	prefs.key_mode = key_modes.keys()[index]
	_settings()
	updated.emit()


func _update_track_count() -> void:
	_track_count.text = formats.track_count.format({
		"visible": _tracks.size() - prefs.muted.size(), "total": _tracks.size(),
	})


func _track_list(parent: Control) -> void:
	_button(parent, captions.all_tracks, _all_tracks, TIPS.all_tracks, "", "Raised")
	var rows := _column(parent, 5)
	var has_colors := _scene.has_setting("tile_color")
	for index in _tracks.size():
		var row := _row(rows)
		var number := _label(row, formats.track_number.format({"number": str(index + 1).pad_zeros(2)}), true)
		number.custom_minimum_size.x = 29
		var name_label := _label(row, _tracks[index])
		name_label.clip_text = true
		name_label.size_flags_horizontal = EXPAND
		name_label.tooltip_text = TIPS.track_name.format({"name": _tracks[index]})
		name_label.mouse_filter = MOUSE_FILTER_STOP
		if has_colors:
			var swatch := _swatch(row, prefs.tile_color(index), _edit_track.bind(index))
			swatch.tooltip_text = TIPS.track_swatch
		var visible_icon := "hidden" if prefs.muted.has(index) else "eye"
		var eye := _button(row, "", Callable(), TIPS.toggle_track, visible_icon)
		eye.pressed.connect(_mute.bind(index, eye, name_label))
		if prefs.muted.has(index):
			name_label.add_theme_color_override("font_color", style.dim)


func _mute(index: int, eye: Button, caption: Label) -> void:
	if prefs.muted.has(index):
		prefs.muted.erase(index)
	else:
		prefs.muted[index] = true
	var hidden := prefs.muted.has(index)
	eye.icon = style.icon("hidden" if hidden else "eye")
	caption.add_theme_color_override("font_color", style.dim if hidden else style.fg)
	_update_track_count()
	updated.emit()


func _all_tracks() -> void:
	prefs.muted.clear()
	_settings()
	updated.emit()


func _edit_track(index: int) -> void:
	_track_slot = index
	_palette("track")


func _palette(target: String) -> void:
	_color_target = target
	var list := _popup("palette")
	var title := captions.tile_color
	var color := prefs.single
	if target in DIRECT_COLORS:
		title = captions.get(target)
		color = prefs.get(target)
	elif target == "flow_palette":
		title = captions.flow_palette
		color = prefs.flow_palette[_flow_slot]
	elif target == "guide_color":
		title = captions.guide_color
		color = prefs.guide_tint()
	elif target in CURVE_COLORS:
		title = captions.get(target)
		color = prefs.curve_color(target)
	elif target == "background":
		title = captions.background_color
		color = prefs.background
	elif target == "key":
		title = captions.key_color
		color = prefs.key_custom
	elif target == "track":
		title = messages.track_color_title.format({"number": str(_track_slot + 1).pad_zeros(2)})
		color = prefs.tile_color(_track_slot)
	var row := _heading(list, title)
	var hex := _edit(row, formats.color_text(color), TIPS.hex_color, 120)
	var picker := Palette.new()
	if mobile:
		picker.square_height = 134
	list.add_child(picker)
	picker.tooltip_text = TIPS.palette
	picker.set_color(color)
	picker.picked.connect(func(value: Color):
		hex.text = formats.color_text(value)
		_set_color(value)
	)
	hex.text_submitted.connect(func(text: String):
		var digits := text.strip_edges().trim_prefix(formats.hex_prefix).trim_prefix("#")
		if digits.length() == 6 and Color.html_is_valid(digits):
			picker.set_color(Color.html(digits))
			_set_color(picker.color)
		hex.text = formats.color_text(picker.color)
		hex.release_focus()
	)
	var grid := GridContainer.new()
	grid.columns = 8
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	list.add_child(grid)
	var colors := ["ffffff", "ecedf0", "c9cace", "919297", "57595f", "313237", "151619", "000000"]
	for preset in colors + SceneSettings.PALETTE:
		var value := Color(preset)
		_swatch(grid, value, func():
			picker.set_color(value)
			picker.picked.emit(value)
		)


func _set_color(color: Color) -> void:
	match _color_target:
		"flow_palette":
			prefs.flow_palette[_flow_slot] = color
		"guide_color":
			prefs.guide_color = color
			prefs.guide_auto = false
		"curve_color", "curve_low_color", "curve_high_color":
			prefs.curve_overrides[_color_target] = color
		_ when _color_target in DIRECT_COLORS:
			prefs.set(_color_target, color)
		"single":
			prefs.single = color
		"track":
			prefs.set_track_color(_track_slot, color)
			prefs.mode = SceneSettings.Mode.TRACK
		"key":
			prefs.key_custom = color
		"background":
			prefs.background = color
			prefs.use_photo = false
	updated.emit()


# Shared controls keep spacing and hit areas consistent across menus.
func _slider_label(row: Control, text: String) -> Label:
	var label := _label(row, text, true)
	label.custom_minimum_size.x = 52
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return label


func _slider_reset(row: Control, slider: HSlider, value: float, caption: String) -> void:
	var tip := TIPS.reset_setting.format({"value": caption})
	var apply_default := func():
		# A wheel or drag can leave a fractional value that rounds to the default.
		slider.set_value_no_signal(value)
		slider.value_changed.emit(slider.value)
	var reset := _button(row, "", apply_default, tip, "reset", "Raised")
	if not mobile:
		reset.custom_minimum_size.y = 34


func _integer_setting(parent: Control, title: String, key: String, low: int, high: int,
		pattern: String, tip: String, step := 1) -> HSlider:
	var row := _setting_row(parent, title)
	# Give long ranges enough travel to select each step by dragging.
	var wide := high - low > 120 * step
	var slider := _slider(parent if wide else row, low, high, step, prefs.get(key), tip)
	slider.scrollable = false
	var label := _slider_label(row, pattern.format({"value": prefs.get(key)}))
	if wide:
		label.size_flags_horizontal = EXPAND
	_slider_reset(row, slider, _defaults.get(key), pattern.format({"value": _defaults.get(key)}))
	slider.value_changed.connect(func(value: float):
		prefs.set(key, roundi(value))
		label.text = pattern.format({"value": roundi(value)})
		updated.emit()
	)
	return slider


func _fall_speed(parent: Control) -> void:
	var row := _setting_row(parent, captions.fall_speed)
	var slider := _slider(row, SceneSettings.MIN_FALL_SPEED, SceneSettings.MAX_FALL_SPEED,
		0.1, prefs.fall_speed, TIPS.fall_speed)
	slider.scrollable = false
	var label := _slider_label(row, formats.speed_text(prefs.fall_speed))
	_slider_reset(row, slider, _defaults.fall_speed, formats.speed_text(_defaults.fall_speed))
	slider.value_changed.connect(func(value: float):
		prefs.fall_speed = value
		label.text = formats.speed_text(value)
		updated.emit()
	)


func refresh_display_settings() -> void:
	for refresh in _display_updates:
		refresh.call()


func _percent_setting(parent: Control, title: String, key: String, tip: String, minimum := 0, maximum := 100) -> void:
	var row := _setting_row(parent, title)
	var percent: float = prefs.get(key) * 100
	var wide := maximum - minimum > 200
	var slider := _slider(parent if wide else row, minimum, maximum, 1, percent, tip)
	slider.scrollable = false
	var label := _slider_label(row, formats.percent_text(percent, minimum < 0))
	if wide:
		label.size_flags_horizontal = EXPAND
	if key.begins_with("display_"):
		_display_updates.append(func():
			var current: float = prefs.get(key) * 100
			slider.set_value_no_signal(current)
			label.text = formats.percent_text(current, false)
		)
	var default_percent: float = _defaults.get(key) * 100
	_slider_reset(row, slider, default_percent, formats.percent_text(default_percent, minimum < 0))
	slider.value_changed.connect(func(value: float):
		prefs.set(key, value / 100.0)
		label.text = formats.percent_text(value, minimum < 0)
		updated.emit()
	)


func _setting_row(parent: Control, text: String) -> HBoxContainer:
	var row := _row(parent)
	_label(row, text).custom_minimum_size.x = 98
	return row


func _heading(parent: Control, title: String) -> HBoxContainer:
	var row := _row(parent)
	_button(row, "", go_back, TIPS.back_touch if mobile else TIPS.back, "back", "Raised")
	_label(row, title).size_flags_horizontal = EXPAND
	return row


func _margin(parent: Control, x: int, y: int) -> MarginContainer:
	var margin := MarginContainer.new()
	parent.add_child(margin)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, x if side in ["left", "right"] else y)
	return margin


func _column(parent: Control, separation: int) -> VBoxContainer:
	var column := VBoxContainer.new()
	parent.add_child(column)
	column.add_theme_constant_override("separation", separation)
	return column


func _row(parent: Control, separation := 8) -> HBoxContainer:
	var row := HBoxContainer.new()
	parent.add_child(row)
	row.add_theme_constant_override("separation", separation)
	return row


func _label(parent: Control, text: String, subtle := false) -> Label:
	var label := Label.new()
	parent.add_child(label)
	label.text = text
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if subtle:
		label.add_theme_color_override("font_color", style.dim)
		label.add_theme_font_size_override("font_size", 14)
	return label


func _button(parent: Control, text: String, action: Callable, tip: String, icon := "", variant := "Button") -> Button:
	var button := Button.new()
	parent.add_child(button)
	button.theme_type_variation = variant
	button.text = text
	button.tooltip_text = tip
	button.custom_minimum_size = Vector2(44, 44) if mobile else Vector2(40, 40)
	button.focus_mode = Control.FOCUS_NONE
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if icon:
		button.icon = style.icon(icon)
		if not text:
			button.accessibility_name = tip
			button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if action.is_valid():
		button.pressed.connect(action)
	return button


func _segment(parent: Control, text: String, selected: bool, action: Callable, tip: String, icon := "") -> void:
	var button := _button(parent, text, action, tip, icon, "Inverted" if selected else "Raised")
	button.size_flags_horizontal = EXPAND


func _chevron(button: Button, icon := "down") -> TextureRect:
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	# The arrow is a child, so Button's own text measurement omits it.
	# SceneButton already reserves this space in its theme.
	if not button is SceneButton:
		button.custom_minimum_size.x = maxf(button.custom_minimum_size.x, button.get_minimum_size().x + 24)
	var arrow := TextureRect.new()
	button.add_child(arrow)
	arrow.mouse_filter = MOUSE_FILTER_IGNORE
	arrow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	arrow.texture = style.icon(icon)
	arrow.modulate = style.fg
	arrow.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	arrow.offset_right = -10
	arrow.offset_left = -26
	arrow.offset_top = -8
	arrow.offset_bottom = 8
	return arrow


func _swatch(parent: Control, color: Color, action: Callable) -> Button:
	var button := _button(parent, "", action, TIPS.swatch)
	button.custom_minimum_size = Vector2(39, 40 if mobile else 35)
	for state in ["normal", "hover", "pressed"]:
		var box := style.box(color, 9)
		box.border_color = style.fg if state != "normal" else Color(style.dim, 0.45)
		box.set_border_width_all(2 if state != "normal" else 1)
		button.add_theme_stylebox_override(state, box)
	return button


func _edit(parent: Control, text: String, tip: String, width: float) -> LineEdit:
	var field := LineEdit.new()
	if mobile:
		_keyboard_field = field
	parent.add_child(field)
	field.custom_minimum_size = Vector2(width, 38)
	field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	field.text = text
	field.select_all_on_focus = true
	field.tooltip_text = tip
	return field


func _slider(parent: Control, low: float, high: float, step: float, value: float, tip: String) -> HSlider:
	var slider := HSlider.new()
	parent.add_child(slider)
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.value = value
	slider.custom_minimum_size = Vector2(80, 44 if mobile else 34)
	slider.size_flags_horizontal = EXPAND
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.focus_mode = Control.FOCUS_NONE
	slider.tooltip_text = tip
	return slider


func _divider(parent: Control) -> void:
	var line := VSeparator.new()
	_margin(parent, 3, 8).add_child(line)


func _line(parent: Control) -> void:
	parent.add_child(HSeparator.new())
