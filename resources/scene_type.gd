extends Resource

const Category = preload("res://resources/settings_category.gd")

@export var id: String
@export var title: String
@export var icon: Texture2D
@export var audio_only := false
@export var renderer: PackedScene
@export var categories: Array[Category] = []
