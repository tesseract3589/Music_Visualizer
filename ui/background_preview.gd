extends Control

## Read just the active background. Keep the original for applying the crop
## at full resolution, but upload only a thumbnail while browsing.
const Artwork = preload("res://artwork.gd")
const Background = preload("res://effects/background.gd")
const Settings = preload("res://scene_settings.gd")
signal loaded(success: bool)

var settings: Settings
var _reader := Thread.new()
var _source: Image


func start(values: Settings) -> void:
	settings = values
	set_process(false)
	if not settings.use_photo:
		loaded.emit(true)
	elif _reader.start(_read.bind(settings.photo_path, settings.photo_crop)) == OK:
		set_process(true)
	else:
		loaded.emit(false)


static func _read(path: String, crop: Rect2) -> Array:
	var image := Artwork.read(path)
	if not image:
		return []
	var thumb := Artwork.region(image, crop, false)
	var scale := 384.0 / maxi(thumb.get_width(), thumb.get_height())
	if scale < 1.0:
		var extent := (Vector2(thumb.get_size()) * scale).round().max(Vector2.ONE)
		thumb.resize(int(extent.x), int(extent.y), Image.INTERPOLATE_BILINEAR)
	return [image, thumb]


func _process(_delta: float) -> void:
	if _reader.is_alive():
		return
	set_process(false)
	var images: Array = _reader.wait_to_finish()
	if not images.is_empty():
		_source = images[0]
		settings.photo = ImageTexture.create_from_image(images[1])
		queue_redraw()
	loaded.emit(_source != null)


func _exit_tree() -> void:
	if _reader.is_started():
		_reader.wait_to_finish()


func _draw() -> void:
	if settings.use_photo and not settings.photo:
		draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
	else:
		Background.draw(self, settings)


func apply_to(target: Settings) -> void:
	if settings.use_photo:
		if not target.set_image(false, settings.photo_path, _source, settings.photo_crop):
			return
	else:
		target.background = settings.background
		target.use_photo = false
	target.background_transparency = settings.background_transparency
