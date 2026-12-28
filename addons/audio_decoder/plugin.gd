@tool
extends EditorPlugin

class DecoderExport extends EditorExportPlugin:
	const AudioLoader = preload("res://music/audio_loader.gd")
	const Artwork = preload("res://artwork.gd")

	func _get_name() -> String:
		return "WindowsAudioDecoder"

	func _export_begin(features: PackedStringArray, _debug: bool, _path: String, _flags: int) -> void:
		if "windows" in features:
			add_shared_object(AudioLoader.WINDOWS_DECODER, PackedStringArray(), "")
			add_shared_object(AudioLoader.WINDOWS_OPUS_DECODER, PackedStringArray(), "")
			add_shared_object(Artwork.WINDOWS_DECODER, PackedStringArray(), "")
			add_shared_object("res://tools/windows/Opus-LICENSE.txt", PackedStringArray(), "")


var _exporter := DecoderExport.new()


func _enter_tree() -> void:
	add_export_plugin(_exporter)


func _exit_tree() -> void:
	remove_export_plugin(_exporter)
