extends RefCounted

const EXTENSIONS := ["png", "jpg", "jpeg", "webp", "bmp", "gif", "avif"]
const MOBILE_EXTENSIONS := ["png", "jpg", "jpeg", "webp", "bmp"]
const MediaPath = preload("res://media_path.gd")
const WINDOWS_DECODER := "res://tools/windows/DecodeImage.exe"
const FULL := Rect2(0, 0, 1, 1)
const MAX_SIDE := 4096
const MOBILE_MAX_SIDE := 2048


static func read(path: String, mobile := OS.has_feature("mobile")) -> Image:
	var document := MediaPath.is_document(path)
	var ext := MediaPath.document_format(path) if document else path.get_extension().to_lower()
	if ext not in (MOBILE_EXTENSIONS if mobile else EXTENSIONS):
		return null
	if not document and not FileAccess.file_exists(path):
		return null
	var image: Image
	if document:
		image = _read_document(path, ext)
	else:
		image = _first_frame(path) if ext in ["gif", "avif"] else Image.load_from_file(path)
	if not image or image.is_empty():
		return null
	var longest := maxi(image.get_width(), image.get_height())
	var limit := MOBILE_MAX_SIDE if mobile else MAX_SIDE
	if longest > limit:
		var size := (Vector2(image.get_size()) * (float(limit) / longest)).round().max(Vector2.ONE)
		image.resize(int(size.x), int(size.y), Image.INTERPOLATE_BILINEAR)
	return image


static func _read_document(path: String, ext: String) -> Image:
	var bytes := FileAccess.get_file_as_bytes(path)
	var image := Image.new()
	var result := ERR_FILE_UNRECOGNIZED
	match ext:
		"png": result = image.load_png_from_buffer(bytes)
		"jpg": result = image.load_jpg_from_buffer(bytes)
		"webp": result = image.load_webp_from_buffer(bytes)
		"bmp": result = image.load_bmp_from_buffer(bytes)
	return image if result == OK else null


static func _first_frame(path: String) -> Image:
	var temp := FileAccess.create_temp(FileAccess.WRITE, "visualizer-image", "png")
	if not temp:
		return null
	var target := temp.get_path_absolute()
	temp.close()
	var source := ProjectSettings.globalize_path(path)
	var status: int
	if OS.has_feature("windows"):
		var helper := ProjectSettings.globalize_path(WINDOWS_DECODER)
		if not OS.has_feature("editor"):
			helper = OS.get_executable_path().get_base_dir().path_join(WINDOWS_DECODER.get_file())
		if not FileAccess.file_exists(helper):
			return null
		status = OS.execute(helper, [source, target])
	else:
		status = OS.execute("ffmpeg", ["-nostdin", "-v", "error", "-protocol_whitelist", "file",
			"-i", source, "-frames:v", "1", "-y", target])
	return Image.load_from_file(target) if status == 0 else null


static func valid(crop: Rect2) -> bool:
	return crop.is_finite() and crop.has_area() and crop.position.x >= 0 and crop.position.y >= 0 \
		and crop.end.x <= 1.000001 and crop.end.y <= 1.000001


static func fit(source: Vector2, aspect: float) -> Vector2:
	var height := minf(source.y, source.x / aspect)
	return Vector2(height * aspect, height)


static func region(image: Image, crop: Rect2, square: bool) -> Image:
	var size := Vector2(image.get_size())
	var extent := crop.size * size
	if square:
		extent = fit(extent, 1.0)
	extent = extent.round().clamp(Vector2.ONE, size)
	var start := (crop.get_center() * size - extent * 0.5).round().clamp(Vector2.ZERO, size - extent)
	var result := image.get_region(Rect2i(Vector2i(start), Vector2i(extent)))
	if square:
		result.generate_mipmaps()
	return result
