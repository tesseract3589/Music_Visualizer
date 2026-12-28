extends RefCounted

const EXTENSIONS := ["png", "jpg", "jpeg", "webp", "bmp", "gif", "avif"]
const WINDOWS_DECODER := "res://tools/windows/DecodeImage.exe"
const FULL := Rect2(0, 0, 1, 1)
const MAX_SIDE := 4096


static func read(path: String) -> Image:
	var ext := path.get_extension().to_lower()
	if ext not in EXTENSIONS or not FileAccess.file_exists(path):
		return null
	var image := _first_frame(path) if ext in ["gif", "avif"] else Image.load_from_file(path)
	if not image or image.is_empty():
		return null
	var longest := maxi(image.get_width(), image.get_height())
	if longest > MAX_SIDE:
		var size := (Vector2(image.get_size()) * (float(MAX_SIDE) / longest)).round().max(Vector2.ONE)
		image.resize(int(size.x), int(size.y), Image.INTERPOLATE_BILINEAR)
	return image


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
