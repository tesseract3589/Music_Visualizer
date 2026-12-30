extends RefCounted

const EXTENSIONS := ["mp3", "wav", "m4a", "aac", "flac", "ogg", "opus"]
const MOBILE_EXTENSIONS := ["mp3", "wav", "ogg"]
const MediaPath = preload("res://media_path.gd")
const WINDOWS_DECODER := "res://tools/windows/DecodeAudio.exe"
const WINDOWS_OPUS_DECODER := "res://tools/windows/DecodeOpus.exe"


static func load_file(path: String, mobile := OS.has_feature("mobile")) -> AudioStream:
	var document := MediaPath.is_document(path)
	var extension := MediaPath.document_format(path) if document else path.get_extension().to_lower()
	if extension not in (MOBILE_EXTENSIONS if mobile else EXTENSIONS):
		return null
	if not document and not FileAccess.file_exists(path):
		return null
	match extension:
		"mp3":
			var mp3 := AudioStreamMP3.load_from_file(path)
			if mp3:
				mp3.loop = false
			return mp3
		"ogg", "opus":
			if extension == "opus" or _is_ogg_opus(path):
				if mobile or document:
					return null
				return _decode(ProjectSettings.globalize_path(path), true)
			var ogg := AudioStreamOggVorbis.load_from_file(path)
			if ogg:
				ogg.loop = false
			return ogg
		"wav":
			return _load_wav(path)
		_:
			return _decode(ProjectSettings.globalize_path(path))


static func _is_ogg_opus(path: String) -> bool:
	# The first packet follows the Ogg page's variable-length segment table.
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() < 36 or file.get_buffer(4).get_string_from_ascii() != "OggS":
		return false
	file.seek(26)
	var segments := file.get_8()
	if segments == 0 or file.get_length() < 27 + segments + 8 or file.get_8() < 8:
		return false
	file.seek(27 + segments)
	return file.get_buffer(8).get_string_from_ascii() == "OpusHead"


static func _load_wav(path: String) -> AudioStreamWAV:
	var wav := AudioStreamWAV.load_from_file(path)
	if wav:
		wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	return wav


static func _decode(source: String, opus := false) -> AudioStreamWAV:
	# Keep the FileAccess alive until Godot has read the WAV. It removes the
	# temporary file on return, including when decoding fails.
	var temp := FileAccess.create_temp(FileAccess.WRITE, "music-visualizer", "wav")
	if not temp:
		return null
	var target := temp.get_path_absolute()
	temp.close()
	var status: int
	if OS.has_feature("windows"):
		var helper := WINDOWS_OPUS_DECODER if opus else WINDOWS_DECODER
		var decoder := ProjectSettings.globalize_path(helper)
		if not OS.has_feature("editor"):
			decoder = OS.get_executable_path().get_base_dir().path_join(helper.get_file())
		if not FileAccess.file_exists(decoder):
			return null
		status = OS.execute(decoder, [source, target])
	else:
		status = OS.execute("ffmpeg", [
			"-nostdin", "-v", "error", "-protocol_whitelist", "file", "-i", source,
			"-map", "0:a:0", "-ac", "2", "-ar", "48000" if opus else "44100",
			"-c:a", "pcm_s16le", "-y", target,
		])
	return _load_wav(target) if status == 0 else null
