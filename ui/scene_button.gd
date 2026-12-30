extends Button

var _slide: Tween
var _open_width: float
var always_show_title := false


func _ready() -> void:
	theme_type_variation = "SceneButton"
	focus_mode = Control.FOCUS_NONE
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	custom_minimum_size.y = 44
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	alignment = HORIZONTAL_ALIGNMENT_LEFT
	icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	if always_show_title:
		return
	if text.is_empty():
		# Keep the toolbar chevron aligned with the check in a collapsed menu row.
		custom_minimum_size.x = get_minimum_size().x + get_theme_constant("h_separation")
		return
	# Measure the unabridged title before allowing the row to shrink to its icon.
	_open_width = get_combined_minimum_size().x
	clip_text = true
	text_overrun_behavior = TextServer.OVERRUN_TRIM_CHAR
	mouse_entered.connect(_reveal.bind(true))
	mouse_exited.connect(_reveal.bind(false))


func _reveal(show_title: bool) -> void:
	if _slide:
		_slide.kill()
	var target := _open_width if show_title else get_minimum_size().x
	# Let the next row open before the previous one narrows the dropdown.
	_slide = create_tween().set_trans(Tween.TRANS_CUBIC)
	_slide.set_ease(Tween.EASE_OUT if show_title else Tween.EASE_IN)
	_slide.tween_property(self, "custom_minimum_size:x", target, 0.16).from(size.x)
