extends RefCounted

const Settings = preload("res://scene_settings.gd")


## Draw over black and report whether a photo replaced the solid background.
static func draw(canvas: Control, prefs: Settings) -> bool:
	var area := Rect2(Vector2.ZERO, canvas.size)
	var alpha := 1.0 - prefs.background_transparency
	canvas.draw_rect(area, Color.BLACK)
	if prefs.use_photo and prefs.photo:
		var source := prefs.photo.get_size()
		var cover := source * maxf(area.size.x / source.x, area.size.y / source.y)
		var target := Rect2((area.size - cover) * 0.5, cover)
		canvas.draw_texture_rect(prefs.photo, target, false, Color(1, 1, 1, alpha))
		return true
	canvas.draw_rect(area, Color(prefs.background, alpha))
	return false
