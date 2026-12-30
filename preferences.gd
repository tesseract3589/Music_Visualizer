extends RefCounted

const SceneSettings = preload("res://scene_settings.gd")
const FILE := "user://preferences.cfg"
const SESSION_KEYS := ["language", "light", "scene_id", "midi_path", "audio_path", "audio_offset"]
const SCENE_PREFIX := "scene."

const Texts = preload("res://resources/localization.gd")
var messages: Texts.Messages:
	get: return Texts.messages
var language := Texts.DEFAULT:
	set(value):
		language = value if value in Texts.PACKS else Texts.DEFAULT
var light := false
var scene_id := ""
var scene: SceneSettings
var midi_path := ""
var audio_path := ""
var audio_offset := 0.0
var _expanded_by_scene: Dictionary[String, Dictionary] = {}
var _config := ConfigFile.new()
var _path: String


func _init(path := FILE) -> void:
	_path = path


func load_preferences() -> void:
	if _config.load(_path) != OK:
		return
	# Before scene profiles, the single visualizer section belonged to Piano Drop.
	if _config.has_section("visualizer"):
		for key in _config.get_section_keys("visualizer"):
			var section := "session" if key == "light" else SCENE_PREFIX + "piano_drop"
			_config.set_value(section, key, _config.get_value("visualizer", key))
		_config.erase_section("visualizer")
	for section in _config.get_sections():
		if section.begins_with(SCENE_PREFIX) and _config.has_section_key(section, "expanded"):
			_config.erase_section_key(section, "expanded")
	for key in SESSION_KEYS:
		var value = _config.get_value("session", key, get(key))
		if typeof(value) == typeof(get(key)):
			set(key, value)


func select_scene(id: String) -> void:
	if scene:
		scene.save_to(_config, SCENE_PREFIX + scene_id)
	scene_id = id
	scene = _read_scene(id)
	scene.expanded = _expanded_by_scene.get_or_add(id, {})
	if id == "noise_flow":
		_config.set_value(SCENE_PREFIX + id, "flow_background", true)


func background_for(id: String) -> SceneSettings:
	# A preview must not switch scenes, open the cover or change the saved profile.
	return _read_scene(id, true)


func _read_scene(id: String, background_only := false) -> SceneSettings:
	var result := SceneSettings.new(id)
	var section := SCENE_PREFIX + id
	if background_only:
		result.load_values(_config, section, SceneSettings.BACKGROUND_KEYS)
	else:
		result.load_from(_config, section)
	# Old Noise Flow profiles saved an unused common color behind a fixed navy background.
	if id == "noise_flow" and not _config.has_section_key(section, "flow_background") \
			and result.background.is_equal_approx(SceneSettings.DEFAULT_BACKGROUND):
		result.background = SceneSettings.FLOW_BACKGROUND
	return result


func apply_scene_settings(settings: SceneSettings) -> void:
	# The toolbar, renderer and layout share the same live settings instance.
	for key in SceneSettings.SAVED_KEYS:
		scene.set(key, settings.get(key))
	scene.photo = settings.photo
	scene.photo_luminance = settings.photo_luminance
	scene.cover = settings.cover


func set_midi(path: String) -> void:
	if midi_path == path:
		return
	midi_path = path
	# Track indices only have meaning within the current MIDI.
	scene.muted.clear()
	for section in _config.get_sections():
		if section.begins_with(SCENE_PREFIX) and _config.has_section_key(section, "muted"):
			_config.erase_section_key(section, "muted")


func save_preferences() -> void:
	for key in SESSION_KEYS:
		_config.set_value("session", key, get(key))
	scene.save_to(_config, SCENE_PREFIX + scene_id)
	if _config.save(_path) != OK:
		push_warning(messages.preferences_failed.format({"path": _path}))
