extends RefCounted

## Android's Storage Access Framework returns document URIs, sometimes with
## just an opaque ID. Keep them intact for FileAccess and decode only for UI.
static func is_document(path: String) -> bool:
	return path.begins_with("content://")


static func filename(path: String) -> String:
	if is_document(path):
		return path.get_slice("?", 0).uri_decode().get_file()
	return path.get_file()


static func stored(path: String) -> String:
	if is_document(path):
		return path
	if OS.has_feature("ios"):
		# The absolute path of the app container can change between launches.
		return ProjectSettings.localize_path(path)
	return ProjectSettings.globalize_path(path)


static func set_retained(path: String, enabled: bool) -> void:
	if is_document(path) and Engine.has_singleton("AndroidRuntime"):
		Engine.get_singleton("AndroidRuntime").updatePersistableUriPermission(path, enabled)


static func document_format(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file:
		return ""
	var header := file.get_buffer(12)
	if header.size() < 12:
		return ""
	match header.slice(0, 4).get_string_from_ascii():
		"RIFF":
			match header.slice(8, 12).get_string_from_ascii():
				"WAVE": return "wav"
				"WEBP": return "webp"
		"OggS": return "ogg"
	if header[0] == 0x89 and header.slice(1, 4).get_string_from_ascii() == "PNG":
		return "png"
	if header[0] == 0xff and header[1] == 0xd8 and header[2] == 0xff:
		return "jpg"
	if header[0] == 0x42 and header[1] == 0x4d:
		return "bmp"
	# MP3 with an ID3 tag or a raw MPEG Layer III frame.
	if header.slice(0, 3).get_string_from_ascii() == "ID3" or (header[0] == 0xff and (header[1] & 0xe6) == 0xe2):
		return "mp3"
	return ""
