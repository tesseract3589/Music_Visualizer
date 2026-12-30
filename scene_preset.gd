extends RefCounted

const SceneSettings = preload("res://scene_settings.gd")
const SceneType = preload("res://resources/scene_type.gd")
const MediaPath = preload("res://media_path.gd")
const FORMAT := "music_visualizer.scene_preset"
const VERSION := 22
const MAX_BYTES := 1024 * 1024

const Texts = preload("res://resources/localization.gd")
var messages: Texts.Messages:
	get: return Texts.messages
var message := ""


static func _keys(scene: SceneType) -> Array:
	if scene.id == "noise_flow":
		return SceneSettings.BACKGROUND_KEYS + ["muted"] + SceneSettings.FLOW_KEYS
	return SceneSettings.COMMON_KEYS + (SceneSettings.AUDIO_KEYS if scene.audio_only else SceneSettings.MIDI_KEYS)


func save_file(path: String, scene: SceneType, settings: SceneSettings) -> bool:
	# Keep the required v22 field empty for older readers.
	var values := {"expanded": {}}
	for key in _keys(scene):
		values[key] = _encode(key, settings.get(key))
	if values.has("photo_path") and not settings.use_photo:
		values.photo_path = ""
		values.photo_crop = _encode("photo_crop", SceneSettings.Artwork.FULL)
	var data := {
		"format": FORMAT, "version": VERSION,
		"scene_id": scene.id, "scene_title": scene.display_title,
		"settings": values,
	}
	var bytes := JSON.stringify(data, "\t", true, true).to_utf8_buffer()
	message = messages.preset_write_failed
	if not MediaPath.is_document(path) and path.get_extension().to_lower() != "json":
		path += ".json"
		# A name changed after the save dialog has no overwrite confirmation.
		if FileAccess.file_exists(path):
			return false
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not file:
		return false
	file.store_buffer(bytes)
	file.flush()
	var ok := file.get_error() == OK and file.get_length() == bytes.size()
	file.close()
	if ok:
		message = messages.preset_saved.format({"scene": scene.display_title})
	return ok


func load_file(path: String, scene: SceneType, track_count: int) -> SceneSettings:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file:
		message = messages.preset_read_failed
		return null
	message = messages.preset_invalid
	var json := JSON.new()
	if file.get_length() > MAX_BYTES or json.parse(file.get_as_text()) != OK or not json.data is Dictionary:
		return null
	var data: Dictionary = json.data
	if not data.get("format") is String or data.format != FORMAT:
		return null
	if not _number(data.get("version")) or data.version != floor(data.version) or data.version < 1 or data.version > VERSION:
		message = messages.preset_version
		return null
	var legacy: bool = data.version < VERSION
	if legacy and not data.get("scene_title") is String:
		data.scene_title = ""
	if not data.get("scene_id") is String or data.scene_id.is_empty() or not data.get("scene_title") is String:
		return null
	# Titles can change in the editor. Only the stable ID decides compatibility.
	if data.scene_id != scene.id:
		var source: String = data.scene_title if data.scene_title else data.scene_id
		message = messages.preset_mismatch.format({"scene": scene.display_title, "source": source.left(48)})
		return null
	message = messages.preset_settings_invalid
	if not data.get("settings") is Dictionary:
		if legacy:
			message = messages.preset_loaded.format({"scene": scene.display_title})
			return SceneSettings.new(scene.id)
		return null
	var values: Dictionary = data.settings
	var keys := _keys(scene)
	if values.has("expanded"):
		if not legacy and _decode("expanded", values.expanded, {}, track_count) == null:
			return null
		values.erase("expanded")
	# Version 1 predates the bar layout and shape controls.
	if data.version == 1 and scene.audio_only:
		for key in SceneSettings.SHAPE_KEYS:
			keys.erase(key)
	# Lightning controls first appeared on bars in v2 and on drop tails in v6.
	if data.version < (2 if scene.audio_only else 6):
		for key in SceneSettings.BOLT_KEYS:
			keys.erase(key)
	if data.version < 4 and not scene.audio_only:
		keys.erase("tile_width")
	if data.version < 5 and not scene.audio_only:
		for key in SceneSettings.TILE_SHAPE_KEYS:
			keys.erase(key)
	if data.version < 7 and not scene.audio_only:
		for key in SceneSettings.IMPACT_KEYS:
			keys.erase(key)
	if data.version < 8 and not scene.audio_only:
		for key in SceneSettings.SPARK_KEYS:
			keys.erase(key)
	if data.version < 9 and not scene.audio_only:
		for key in SceneSettings.EFFECT_COLOR_KEYS:
			keys.erase(key)
	if data.version < 10 and not scene.audio_only:
		for key in SceneSettings.IMPACT_SIZE_KEYS:
			keys.erase(key)
	if data.version < 11:
		keys.erase("bolt_async")
	if data.version < 12 and not scene.audio_only:
		keys.erase("show_guides")
	if data.version < 13 and not scene.audio_only:
		for key in SceneSettings.GUIDE_KEYS:
			keys.erase(key)
	if data.version < 14:
		for key in ["photo_crop", "cover_path", "cover_crop"]:
			keys.erase(key)
	if data.version < 15 and scene.audio_only:
		keys.erase("cover_size")
	if data.version < 16 and scene.audio_only:
		keys.erase("show_inner_curve")
		keys.erase("show_outer_curve")
	if data.version < 17 and scene.audio_only:
		keys.erase("curve_width")
	if data.version < 19:
		keys.erase("flow_attack_ms")
		keys.erase("flow_release_ms")
		keys.erase("flow_sensitivity")
	if data.version < 20:
		for key in SceneSettings.FLOW_PARTICLE_KEYS:
			keys.erase(key)
	if data.version < 22 and scene.id == "noise_flow":
		for key in SceneSettings.BACKGROUND_KEYS:
			keys.erase(key)
	if not legacy and values.size() != keys.size():
		return null

	# Reuse the profile's limits on a separate object before touching the live scene.
	var candidate := SceneSettings.new(scene.id)
	var defaults := SceneSettings.new(scene.id)
	var config := ConfigFile.new()
	for key in keys:
		var value = _decode(key, values.get(key), candidate.get(key), track_count)
		if data.version == 20 and key in ["flow_min_particles", "flow_max_particles"] and value is int:
			value = mini(value, SceneSettings.MAX_FLOW_PARTICLES)
		if value == null:
			if not legacy:
				return null
			value = defaults.get(key)
		config.set_value("preset", key, value)
	candidate.load_values(config, "preset")
	for key in keys:
		if candidate.get(key) != config.get_value("preset", key):
			if not legacy:
				return null
			candidate.set(key, defaults.get(key))
	if data.version < 16 and scene.audio_only and candidate.bars_centered():
		candidate.bar_type = defaults.bar_type
	if data.version < 3 and scene.audio_only:
		if candidate.display_width > 1.0:
			candidate.display_width = defaults.display_width
		if candidate.display_height > 1.0:
			candidate.display_height = defaults.display_height
		candidate.upgrade_display_position()
	message = messages.preset_loaded.format({"scene": scene.display_title})
	var missing_photo := false
	if candidate.use_photo:
		var photo := candidate.photo_path.replace("\\", "/")
		if not _local_image(photo) or not candidate.load_photo(photo, candidate.photo_crop):
			candidate.use_photo = false
			candidate.photo_path = ""
			candidate.photo_crop = defaults.photo_crop
			missing_photo = true
			message = messages.preset_photo_missing
	else:
		candidate.photo_path = ""
	if candidate.cover_path:
		var cover := candidate.cover_path.replace("\\", "/")
		if not _local_image(cover) or not candidate.load_cover(cover, candidate.cover_crop):
			candidate.clear_cover()
			message = messages.preset_images_missing if missing_photo else messages.preset_cover_missing
	return candidate


static func _local_image(path: String) -> bool:
	if MediaPath.is_document(path):
		return OS.has_feature("android")
	return path.is_absolute_path() and not path.begins_with("//") \
		and path.get_extension().to_lower() in SceneSettings.Artwork.EXTENSIONS


# Keep the file plain JSON. No serialized objects or scripts are loaded.
static func _encode(key: String, value):
	if value is Rect2:
		return [value.position.x, value.position.y, value.size.x, value.size.y]
	if value is Color:
		return [value.r, value.g, value.b, value.a]
	if value is PackedColorArray:
		var colors := []
		for color in value:
			colors.append(_encode("", color))
		return colors
	if key == "curve_overrides":
		var overrides := {}
		for slot in value:
			overrides[slot] = _encode("", value[slot])
		return overrides
	if key == "muted":
		return value.keys()
	return value


static func _number(value) -> bool:
	return (value is float or value is int) and is_finite(value)


static func _color(value):
	if not value is Array or value.size() != 4:
		return null
	for channel in value:
		if not _number(channel) or channel < 0 or channel > 1:
			return null
	return Color(value[0], value[1], value[2], value[3])


static func _decode(key: String, value, default_value, track_count: int):
	if default_value is Rect2:
		if not value is Array or value.size() != 4:
			return null
		for component in value:
			if not _number(component) or component < 0 or component > 1:
				return null
		var crop := Rect2(value[0], value[1], value[2], value[3])
		return crop if SceneSettings.Artwork.valid(crop) else null
	if default_value is int:
		return int(value) if _number(value) and value == floor(value) and abs(value) < 2147483648 else null
	if default_value is float:
		return float(value) if _number(value) else null
	if default_value is Color:
		return _color(value)
	if default_value is PackedColorArray:
		if not value is Array or (key == "flow_palette" and value.is_empty()):
			return null
		var colors := PackedColorArray()
		for entry in value:
			var color = _color(entry)
			if color == null:
				return null
			colors.append(color)
		return colors
	if key == "muted":
		if not value is Array:
			return null
		var muted := {}
		for index in value:
			if not _number(index) or index != floor(index) or index < 0:
				return null
			if index < track_count:
				muted[int(index)] = true
		return muted
	if typeof(value) != typeof(default_value):
		return null
	if key == "expanded":
		for flag in value.values():
			if not flag is bool:
				return null
	if key == "curve_overrides":
		var overrides := {}
		for slot in value:
			if slot not in ["curve_color", "curve_low_color", "curve_high_color"]:
				return null
			var color = _color(value[slot])
			if color == null:
				return null
			overrides[slot] = color
		return overrides
	return value
