extends "res://resources/titled_resource.gd"

const Category = preload("res://resources/settings_category.gd")

@export var icon: Texture2D
@export var audio_only := false
@export var detect_beats := false
@export var renderer: PackedScene
@export var categories: Array[Category] = []


func has_setting(key: String) -> bool:
	for category in categories:
		if key in category.settings:
			return true
	return false
