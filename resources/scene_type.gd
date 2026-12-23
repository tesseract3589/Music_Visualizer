extends "res://resources/titled_resource.gd"

const Category = preload("res://resources/settings_category.gd")

@export var icon: Texture2D
@export var audio_only := false
@export var renderer: PackedScene
@export var categories: Array[Category] = []
