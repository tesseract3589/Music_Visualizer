extends Control

const Song = preload("res://music/song.gd")
const MidiReader = preload("res://music/midi_reader.gd")
const MidiWriter = preload("res://music/midi_writer.gd")
const AutoSync = preload("res://music/auto_sync.gd")
const AudioLoader = preload("res://music/audio_loader.gd")
const Preferences = preload("res://preferences.gd")
const SceneType = preload("res://resources/scene_type.gd")
const ScenePreset = preload("res://scene_preset.gd")
const Artwork = preload("res://artwork.gd")
const MediaPath = preload("res://media_path.gd")
const MIDI_PATTERN := "*.mid, *.midi"

@export var scene_types: Array[SceneType] = []
const Texts = preload("res://resources/localization.gd")
var messages: Texts.Messages:
	get: return Texts.messages
var roll
@onready var playback := $Playback
@onready var toolbar := $Toolbar
var preferences := Preferences.new()
var mobile := OS.has_feature("mobile")
var _dialog: FileDialog
var _save_dialog: FileDialog
var _preset_dialog: FileDialog
var _current_scene: SceneType
var _file_kind := ""
var _original: Song
var _source: MidiReader
var _alignment: AutoSync
var _before_sync := 0.0
var _job: AutoSync
var _worker := Thread.new()
var _save_timer := Timer.new()


func _ready() -> void:
	preferences.load_preferences()
	Texts.select(preferences.language)
	toolbar.mobile = mobile
	if mobile:
		get_viewport().size_changed.connect(_fit_mobile)
		_fit_mobile()
	else:
		get_window().min_size = Vector2i(840, 480)
	_save_timer.one_shot = true
	_save_timer.wait_time = 0.25
	_save_timer.timeout.connect(_save_preferences)
	add_child(_save_timer)
	toolbar.configure(preferences, playback, scene_types)
	toolbar.scene_requested.connect(switch_scene)
	toolbar.language_requested.connect(_change_language)
	toolbar.open_requested.connect(open_dialog)
	toolbar.sync_requested.connect(_toggle_sync)
	toolbar.save_requested.connect(_open_save_dialog)
	toolbar.preset_requested.connect(_open_preset_dialog)
	toolbar.detach_requested.connect(_detach_audio)
	toolbar.detach_midi_requested.connect(_detach_midi)
	toolbar.updated.connect(_settings_changed)
	_dialog = FileDialog.new()
	_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_dialog.use_native_dialog = true
	_dialog.file_selected.connect(_on_file_selected)
	add_child(_dialog)
	_save_dialog = FileDialog.new()
	_save_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_save_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	_save_dialog.use_native_dialog = true
	_save_dialog.file_selected.connect(_on_save_selected)
	add_child(_save_dialog)
	_preset_dialog = FileDialog.new()
	_preset_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_preset_dialog.use_native_dialog = true
	_preset_dialog.file_selected.connect(_on_preset_selected)
	add_child(_preset_dialog)
	if OS.has_feature("ios"):
		# iOS has no native Godot picker. Keep the embedded one in Documents.
		var documents := OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
		if documents.is_empty() or not DirAccess.dir_exists_absolute(documents):
			documents = OS.get_user_data_dir()
		for dialog in [_dialog, _save_dialog, _preset_dialog]:
			dialog.use_native_dialog = false
			dialog.root_subfolder = documents
			dialog.current_dir = documents
	_refresh_window_text()
	get_window().files_dropped.connect(_files_dropped)
	var initial := scene_types[0]
	for scene in scene_types:
		if scene.id == preferences.scene_id:
			initial = scene
			break
	switch_scene(initial)
	_restore_files()


func _fit_mobile() -> void:
	var area := get_viewport_rect()
	var safe := Rect2(DisplayServer.get_display_safe_area())
	var local := get_viewport().get_final_transform().affine_inverse() * safe
	if area.intersects(local):
		area = area.intersection(local)
	toolbar.fit_mobile(area)
	if roll and _current_scene.audio_only:
		roll.preview_top = toolbar.position.y + toolbar.CONTENT_TOP * toolbar.scale.y
		roll.queue_redraw()


func _notification(what: int) -> void:
	if not mobile or not is_node_ready():
		return
	match what:
		NOTIFICATION_APPLICATION_PAUSED:
			toolbar.cancel_gestures()
			playback.pause()
			_save_timer.stop()
			_save_preferences()
		NOTIFICATION_APPLICATION_RESUMED:
			_fit_mobile()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			if not toolbar.visible:
				toolbar.show()
			elif toolbar.has_menu():
				toolbar.go_back()
			else:
				get_tree().quit()


func _input(event: InputEvent) -> void:
	if toolbar.visible:
		return
	if event is InputEventScreenTouch and event.pressed:
		toolbar.show()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if event.device != InputEvent.DEVICE_ID_EMULATION:
			toolbar.show()
	else:
		return
	get_viewport().set_input_as_handled()


func _refresh_window_text() -> void:
	get_window().title = Texts.labels.window_title
	_save_dialog.title = messages.save_midi
	_save_dialog.clear_filters()
	_save_dialog.add_filter(MIDI_PATTERN, messages.midi_name)
	_preset_dialog.clear_filters()
	_preset_dialog.add_filter("*.json", messages.preset_filter)


func _change_language(code: String) -> void:
	if code == preferences.language:
		return
	preferences.language = code
	Texts.select(preferences.language)
	_refresh_window_text()
	toolbar.refresh_language(roll.song.tracks)
	_save_preferences()


func switch_scene(scene: SceneType) -> void:
	toolbar.close_menu()
	if roll and preferences.scene_id == scene.id:
		return
	var song: Song
	if roll:
		playback.pause()
		song = roll.song
		remove_child(roll)
		roll.queue_free()
	preferences.select_scene(scene.id)
	_current_scene = scene
	_update_playback_mode()
	roll = scene.renderer.instantiate()
	roll.prefs = preferences.scene
	if scene.audio_only:
		roll.preview_top = toolbar.position.y + toolbar.CONTENT_TOP * toolbar.scale.y
		roll.mobile = mobile
		roll.layout_changed.connect(_settings_changed)
		roll.layout_changed.connect(toolbar.refresh_display_settings)
		toolbar.display_wheel.connect(roll.layout.zoom_with_wheel)
		toolbar.display_pinch.connect(roll.layout.zoom)
	add_child(roll)
	move_child(roll, 0)
	if song:
		roll.set_song(song)
		roll.time = playback.audio_time if playback.audio_only else playback.midi_time
		_save_timer.start()
	toolbar.set_scene_type(scene)


func _update_playback_mode() -> void:
	# A hybrid scene follows the recording only while it has no real score.
	var beats: bool = _current_scene.detect_beats and _original == null and playback.stream != null
	playback.set_audio_only(_current_scene.audio_only or beats)


func _restore_files() -> void:
	var midi := preferences.midi_path
	var audio := preferences.audio_path
	var missing := PackedStringArray()
	if midi.is_empty() or not load_path("midi", midi):
		if not midi.is_empty():
			missing.append(messages.midi_name)
		_show_preview()
	if not audio.is_empty():
		if load_path("audio", audio):
			if missing.is_empty():
				playback.set_offset(preferences.audio_offset)
		else:
			missing.append(messages.audio_name)
	if not missing.is_empty():
		var files := missing[0]
		if missing.size() == 2:
			files = messages.restore_pair.format({"midi": messages.midi_name, "audio": messages.audio_name})
		toolbar.show_error(messages.restore_failed.format({"files": files}))


func _show_preview() -> void:
	var preview := Song.new()
	preview.make_preview()
	_set_song(preview, "")


func _settings_changed() -> void:
	roll.queue_redraw()
	_save_timer.start()


func _save_preferences() -> void:
	preferences.audio_path = playback.audio_path
	# On restart the original MIDI is loaded without the temporary sync map.
	preferences.audio_offset = _before_sync if _alignment else playback.offset
	preferences.save_preferences()


func _process(delta: float) -> void:
	if _job:
		_poll_sync()
	playback.advance(delta)
	if _current_scene.audio_only:
		roll.update_audio(playback, toolbar.visible, delta)
	else:
		var position: float = playback.audio_time if playback.audio_only else playback.midi_time
		if roll.time != position:
			roll.time = position
			roll.queue_redraw()
		elif playback.time >= playback.duration and roll.has_method("finish_effects"):
			roll.finish_effects(delta)
		if roll.has_method("update_audio_level"):
			roll.update_audio_level(playback.stream, playback.audio_time, playback.audio_only)
	if toolbar.visible:
		toolbar.refresh_playback()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	if toolbar.is_cropping() and event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		toolbar.apply_crop()
		get_viewport().set_input_as_handled()
		return
	match event.keycode:
		KEY_F1:
			toolbar.close_menu()
			toolbar.visible = not toolbar.visible
		KEY_ESCAPE:
			toolbar.go_back()
		KEY_SPACE:
			playback.toggle()
		KEY_HOME:
			playback.seek_to(0.0)
		_:
			return
	get_viewport().set_input_as_handled()


func _set_song(song: Song, path: String, source: MidiReader = null) -> void:
	_cancel_sync()
	_alignment = null
	_source = source
	preferences.set_midi(MediaPath.stored(path) if source else "")
	_original = song if not path.is_empty() else null
	toolbar.set_sync_status(false)
	playback.set_duration(song.duration)
	_update_playback_mode()
	roll.set_song(song)
	toolbar.set_song(song.tracks, MediaPath.filename(path))


func _toggle_sync() -> void:
	if _job:
		_cancel_sync()
		return
	if not _original or not playback.stream:
		return
	if roll.song != _original:
		_apply_timing(_original, _before_sync)
		return
	_job = AutoSync.new()
	if _worker.start(_job.run.bind(_original, playback.stream)) != OK:
		_job = null
		toolbar.show_error(messages.sync_start_failed)
		return
	toolbar.set_sync_status(false, 0)


func _poll_sync() -> void:
	if _worker.is_alive():
		toolbar.set_sync_status(false, _job.percent())
		return
	var result: Song = _worker.wait_to_finish()
	var reason := _job.error
	_alignment = _job if result else null
	_job = null
	if not result:
		toolbar.set_sync_status(false)
		toolbar.show_file_message(reason if reason else messages.sync_failed)
		return
	_before_sync = playback.offset
	_apply_timing(result, 0.0)


func _apply_timing(song: Song, offset: float) -> void:
	if song == _original:
		_alignment = null
	playback.update_timing(song.duration, offset)
	roll.set_song(song)
	roll.time = playback.audio_time if playback.audio_only else playback.midi_time
	toolbar.set_sync_status(song != _original)


func _cancel_sync() -> void:
	if not _job:
		return
	_job.cancel()
	_worker.wait_to_finish()
	_job = null
	toolbar.set_sync_status(false)


func _reset_sync() -> void:
	_cancel_sync()
	if _original and roll.song != _original:
		_apply_timing(_original, 0.0)
	toolbar.set_sync_status(false)


func _detach_audio() -> void:
	_reset_sync()
	MediaPath.set_retained(playback.audio_path, false)
	playback.detach()
	_update_playback_mode()
	toolbar.refresh_file_label()
	_save_timer.start()


func _detach_midi() -> void:
	var position: float = playback.audio_time
	MediaPath.set_retained(preferences.midi_path, false)
	_show_preview()
	if playback.stream:
		playback.seek_to(position)
	_save_timer.start()


func _exit_tree() -> void:
	if _job:
		_job.cancel()
		_worker.wait_to_finish()
	if preferences.scene:
		_save_preferences()


func _choose_file(dialog: FileDialog, mime: String) -> void:
	if not OS.has_feature("android"):
		dialog.popup_centered_ratio(0.9 if mobile else 0.75)
		return
	# FileDialog can append an extension to an opaque save URI. Use the
	# native result verbatim for both reads and writes.
	var saving := dialog.file_mode == FileDialog.FILE_MODE_SAVE_FILE
	var mode := DisplayServer.FILE_DIALOG_MODE_SAVE_FILE if saving else DisplayServer.FILE_DIALOG_MODE_OPEN_FILE
	var filter := dialog.filters[0]
	var filters := PackedStringArray([filter.get_slice(";", 0) + ";" + filter.get_slice(";", 1) + ";" + mime])
	var selected := func(ok: bool, paths: PackedStringArray, _filter: int):
		if ok and not paths.is_empty():
			dialog.file_selected.emit(paths[0])
	var error := DisplayServer.file_dialog_show(dialog.title, "", dialog.current_file, false, mode, filters, selected)
	if error != OK:
		toolbar.show_error(messages.dialog_failed)


func open_dialog(kind: String) -> void:
	_file_kind = kind
	_dialog.title = messages.get("open_" + kind)
	_dialog.clear_filters()
	var mime := ""
	match kind:
		"photo", "cover":
			var extensions := Artwork.MOBILE_EXTENSIONS if mobile else Artwork.EXTENSIONS
			_dialog.add_filter("*." + ", *.".join(extensions), messages.image_filter)
			mime = "image/png,image/jpeg,image/webp,image/bmp"
		"audio":
			var extensions := AudioLoader.MOBILE_EXTENSIONS if mobile else AudioLoader.EXTENSIONS
			var formats := messages.audio_formats_mobile if mobile else messages.audio_formats
			_dialog.add_filter("*." + ", *.".join(extensions), formats)
			mime = "audio/mpeg,audio/wav,audio/x-wav,audio/ogg,application/ogg"
		"midi":
			_dialog.add_filter(MIDI_PATTERN, messages.midi_name)
			mime = "audio/midi,audio/x-midi,application/octet-stream"
	_dialog.current_file = ""
	_choose_file(_dialog, mime)


func _open_preset_dialog(saving: bool) -> void:
	var fields := {"scene": _current_scene.display_title}
	_preset_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE if saving else FileDialog.FILE_MODE_OPEN_FILE
	_preset_dialog.title = (messages.preset_save_title if saving else messages.preset_load_title).format(fields)
	_preset_dialog.current_file = messages.preset_name.format(fields).validate_filename() + ".json" if saving else ""
	_choose_file(_preset_dialog, "application/json")


func _on_preset_selected(path: String) -> void:
	var preset := ScenePreset.new()
	if _preset_dialog.file_mode == FileDialog.FILE_MODE_SAVE_FILE:
		preset.save_file(path, _current_scene, preferences.scene)
		toolbar.show_preset_result(preset.message)
		return
	var settings := preset.load_file(path, _current_scene, roll.song.tracks.size())
	if settings:
		preferences.apply_scene_settings(settings)
		_settings_changed()
	toolbar.show_preset_result(preset.message, settings != null)


func _suggested_midi_path() -> String:
	var folder := preferences.midi_path.get_base_dir()
	var original := MediaPath.filename(preferences.midi_path).get_basename()
	var stem := messages.synced_midi_name.format({"filename": original}).validate_filename()
	if MediaPath.is_document(preferences.midi_path):
		return stem + ".mid"
	var path := folder.path_join(stem + ".mid")
	var pattern := messages.numbered_midi_name
	# A translation without the counter must still advance past existing files.
	if "{number}" not in pattern:
		pattern += "{number}"
	var index := 2
	while FileAccess.file_exists(path):
		var filename := pattern.format({"number": index, "filename": stem}).validate_filename()
		path = folder.path_join(filename + ".mid")
		index += 1
	return path


func _open_save_dialog() -> void:
	if not _alignment or not _source:
		return
	if mobile:
		_save_dialog.current_file = _suggested_midi_path().get_file()
	else:
		_save_dialog.current_path = _suggested_midi_path()
	_choose_file(_save_dialog, "audio/midi")


func _on_save_selected(path: String) -> void:
	if not _alignment or not _source:
		return
	var writer := MidiWriter.new()
	if writer.save_new(path, _source, _alignment, playback.offset):
		toolbar.show_file_message(messages.midi_saved)
	else:
		toolbar.show_file_message(writer.error)


func _on_file_selected(path: String) -> void:
	if _file_kind in ["photo", "cover"]:
		toolbar.crop_image(_file_kind, path)
		return
	var previous: String = preferences.midi_path if _file_kind == "midi" else playback.audio_path
	if load_path(_file_kind, path):
		MediaPath.set_retained(path, true)
		if previous != path:
			MediaPath.set_retained(previous, false)
		if not playback.audio_only and _original and playback.stream:
			toolbar.show_files()


func load_path(kind: String, path: String) -> bool:
	match kind:
		"midi":
			var reader := MidiReader.new()
			var song := reader.read_file(path)
			if not song:
				toolbar.show_error(reader.error)
				return false
			_set_song(song, path, reader)
		"audio":
			if not playback.attach(path):
				toolbar.show_error(messages.audio_failed)
				return false
			_reset_sync()
			_update_playback_mode()
			if _current_scene.detect_beats and playback.audio_only:
				playback.seek_to(0.0)
			toolbar.close_menu()
			toolbar.refresh_file_label()
		"photo":
			if not preferences.scene.load_photo(path):
				toolbar.show_error(messages.photo_failed)
				return false
			toolbar.photo_changed()
		_:
			return false
	_save_timer.start()
	return true


func _files_dropped(paths: PackedStringArray) -> void:
	if toolbar.is_cropping():
		return
	var photo := ""
	for path in paths:
		var extension := path.get_extension().to_lower()
		match extension:
			"mid", "midi":
				if not _current_scene.audio_only:
					load_path("midi", path)
			_ when extension in AudioLoader.EXTENSIONS:
				load_path("audio", path)
			_ when extension in Artwork.EXTENSIONS:
				photo = path
	if photo and _current_scene.has_setting("background"):
		toolbar.show()
		toolbar.crop_image("photo", photo)
