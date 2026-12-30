extends RefCounted

const Artwork = preload("res://artwork.gd")
const MediaPath = preload("res://media_path.gd")

enum Mode { AUTO, SINGLE, TRACK }
enum EffectColorMode { TILE, CUSTOM }
enum FlowColorMode { PALETTE, GRADIENT }
# Values 1 and 2 are reserved for the former darker and lighter presets.
enum KeyMode { TILE = 0, CUSTOM = 3, MONOCHROME = 4 }
enum TileShape { RECTANGLE, DIAMOND, DROP }
enum TileTail { BASIC, SMOKE, LIGHTNING }
const TILE_ROUNDNESS_KEYS := ["tile_rect_roundness", "tile_diamond_roundness"]
const DEFAULT_TILE_ROUNDNESS := 0.70
const MIN_SMOKE_WAVELENGTH := 20
const MAX_SMOKE_WAVELENGTH := 260
const MIN_SMOKE_PERIOD := 200
const MAX_SMOKE_PERIOD := 5000
enum BarMode { SINGLE, GLOBAL, PER_BAR }
enum BarType { LINEAR, CIRCULAR, LINEAR_CENTERED, CIRCULAR_CENTERED }
enum BarShape { RECTANGLE, TRIANGLE, DIAMOND, LIGHTNING }
const ROUNDNESS_KEYS := ["rect_roundness", "triangle_roundness", "diamond_roundness"]
const MIN_FALL_SPEED := 0.5
const MAX_FALL_SPEED := 3.0
const MIN_BARS := 10
const MAX_BARS := 200
const MAX_ROOT := 100
const MIN_BOLT_SPACING := 4
const MAX_BOLT_SPACING := 80
const MIN_BOLT_PERIOD := 40
const MAX_BOLT_PERIOD := 2000
const DEFAULT_RECT_ROUNDNESS := 0.68
const MIN_CURVE_SAMPLES := 2
const MAX_CURVE_SAMPLES := 32
const MAX_CURVE_WIDTH := 10
const MAX_RELEASE_MS := 3000
const MAX_IMPACT_ATTACK_MS := 1000
const MAX_SPARK_COUNT := 64
const MAX_SPARK_SIZE := 20
const MAX_SPARK_HEIGHT := 480
const MAX_SPARK_SPREAD := 240
const MIN_SPARK_LIFETIME_MS := 50
const MAX_SPARK_LIFETIME_MS := 3000
const MIN_FLOW_SPEED := 0.25
const MAX_FLOW_SPEED := 2.0
const MAX_FLOW_TRAIL_MS := 2400
const MAX_FLOW_ATTACK_MS := 1000
const MAX_FLOW_PARTICLES := 100
const DEFAULT_BACKGROUND := Color("151619")
const FLOW_BACKGROUND := Color("060718")
const DEFAULT_LOW_COLOR := Color("99a1ff")
const DEFAULT_HIGH_COLOR := Color("76e1ca")
const DEFAULT_BAR_RELEASE_MS := 130
const MIN_DISPLAY := 0.1
const MAX_DISPLAY := 3.0
# Leave a strip to grab when the rest of the display is outside the viewport.
const MIN_VISIBLE := MIN_DISPLAY * 0.5
const BOLT_KEYS := ["bolt_spacing", "bolt_variation", "bolt_period_ms", "bolt_async"]
const BACKGROUND_KEYS := ["background", "background_transparency", "photo_path", "photo_crop", "use_photo"]
const COMMON_KEYS := BACKGROUND_KEYS + BOLT_KEYS
const TILE_SHAPE_KEYS := ["tile_shape", "tile_tail", "smoke_wavelength", "smoke_period_ms"] + TILE_ROUNDNESS_KEYS
const IMPACT_KEYS := ["impact_attack_ms", "impact_release_ms"]
const IMPACT_SIZE_KEYS := ["impact_width", "impact_height"]
const GUIDE_KEYS := ["guide_auto", "guide_color", "guide_width", "guide_transparency"]
const MAX_GUIDE_WIDTH := 10
const SPARK_KEYS := ["spark_count", "spark_size", "spark_height", "spark_spread", "spark_lifetime_ms"]
const EFFECT_COLOR_KEYS := [
	"spark_color_mode", "spark_color", "spark_transparency",
	"impact_color_mode", "impact_color", "impact_brightness",
]
const MIDI_KEYS := [
	"mode", "single", "colors", "fall_speed", "tile_width", "tile_transparency", "key_mode", "key_brightness",
	"key_custom", "monochrome_strength", "key_depth", "show_octaves", "show_guides", "muted",
] + TILE_SHAPE_KEYS + IMPACT_KEYS + SPARK_KEYS + EFFECT_COLOR_KEYS + IMPACT_SIZE_KEYS + GUIDE_KEYS
const SHAPE_KEYS := ["bar_type", "bar_rotation", "bar_inverted", "bar_width", "bar_shape"] + ROUNDNESS_KEYS
const AUDIO_KEYS := SHAPE_KEYS + [
	"cover_path", "cover_crop", "cover_size",
	"bar_count", "bar_root", "bar_mode", "bar_color", "bar_transparency", "show_frequencies", "show_reflection",
	"bar_low_color", "bar_low_transparency", "bar_high_color", "bar_high_transparency",
	"show_curve", "show_inner_curve", "show_outer_curve", "curve_width", "curve_samples", "curve_mode", "curve_overrides",
	"bar_peak_height", "curve_peak_height", "bar_release_ms", "curve_release_ms",
	"display_x", "display_y", "display_width", "display_height",
]
const FLOW_MOTION_KEYS := ["flow_speed", "flow_noise", "flow_trail_ms", "flow_attack_ms", "flow_release_ms", "flow_sensitivity"]
const FLOW_PARTICLE_KEYS := [
	"flow_min_particles", "flow_max_particles", "flow_color_mode", "flow_palette",
	"flow_color_variation", "flow_low_color", "flow_high_color",
]
const FLOW_KEYS := FLOW_MOTION_KEYS + FLOW_PARTICLE_KEYS
const SAVED_KEYS := COMMON_KEYS + MIDI_KEYS + AUDIO_KEYS + FLOW_KEYS
const PALETTE := [
	"96caff", "ffb69f", "bba6ff", "76e1ca", "ffda8a", "e998c7", "8fe2ff", "d5ea98",
	"99a1ff", "ff949d", "6dcead", "ffc185", "ce91f8", "9bcbe0", "f0a896", "f0f1f6",
]

var mode := Mode.SINGLE
var single := Color("ecedf0")
var colors := PackedColorArray()
var fall_speed := 1.0:
	set(value):
		fall_speed = clampf(value, MIN_FALL_SPEED, MAX_FALL_SPEED)
var tile_width := 0.90:
	set(value):
		tile_width = clampf(value, 0.0, 1.0)
var tile_shape := TileShape.RECTANGLE
var tile_rect_roundness := DEFAULT_TILE_ROUNDNESS:
	set(value):
		tile_rect_roundness = clampf(value, 0.0, 1.0)
var tile_diamond_roundness := 0.0:
	set(value):
		tile_diamond_roundness = clampf(value, 0.0, 1.0)
var tile_tail := TileTail.BASIC
var smoke_wavelength := 96:
	set(value):
		smoke_wavelength = clampi(value, MIN_SMOKE_WAVELENGTH, MAX_SMOKE_WAVELENGTH)
var smoke_period_ms := 1500:
	set(value):
		smoke_period_ms = clampi(value, MIN_SMOKE_PERIOD, MAX_SMOKE_PERIOD)
var tile_transparency := 0.0
var key_mode := KeyMode.TILE
var key_brightness := 0.0:
	set(value):
		key_brightness = clampf(value, -1.0, 1.0)
var key_custom := Color("96caff")
var monochrome_strength := 0.18:
	set(value):
		monochrome_strength = clampf(value, 0.0, 1.0)
var key_depth := true
var show_octaves := true
var show_guides := true
var guide_auto := true
var guide_color := Color.WHITE
var guide_width := 1:
	set(value):
		guide_width = clampi(value, 1, MAX_GUIDE_WIDTH)
var guide_transparency := 0.94:
	set(value):
		guide_transparency = clampf(value, 0.0, 1.0)
var spark_color_mode := EffectColorMode.TILE
var spark_color := Color.WHITE
var spark_transparency := 0.0:
	set(value):
		spark_transparency = clampf(value, 0.0, 1.0)
var spark_count := 10:
	set(value):
		spark_count = clampi(value, 0, MAX_SPARK_COUNT)
var spark_size := 4:
	set(value):
		spark_size = clampi(value, 1, MAX_SPARK_SIZE)
var spark_height := 84:
	set(value):
		spark_height = clampi(value, 0, MAX_SPARK_HEIGHT)
var spark_spread := 48:
	set(value):
		spark_spread = clampi(value, 0, MAX_SPARK_SPREAD)
var spark_lifetime_ms := 650:
	set(value):
		spark_lifetime_ms = clampi(value, MIN_SPARK_LIFETIME_MS, MAX_SPARK_LIFETIME_MS)
var spark_lifetime: float:
	get:
		return spark_lifetime_ms * 0.001 if spark_count > 0 and spark_transparency < 1.0 else 0.0
var impact_color_mode := EffectColorMode.TILE
var impact_color := Color.WHITE
var impact_brightness := 1.0:
	set(value):
		impact_brightness = clampf(value, 0.0, 2.0)
var impact_width := 1.0:
	set(value):
		impact_width = clampf(value, 0.0, 2.0)
var impact_height := 1.0:
	set(value):
		impact_height = clampf(value, 0.0, 2.0)
var impact_attack_ms := 20:
	set(value):
		impact_attack_ms = clampi(value, 0, MAX_IMPACT_ATTACK_MS)
var impact_release_ms := 420:
	set(value):
		impact_release_ms = clampi(value, 0, MAX_RELEASE_MS)
var flow_speed := 1.0:
	set(value):
		flow_speed = clampf(value, MIN_FLOW_SPEED, MAX_FLOW_SPEED)
var flow_noise := 0.65:
	set(value):
		flow_noise = clampf(value, 0.0, 1.0)
var flow_trail_ms := 1500:
	set(value):
		flow_trail_ms = clampi(value, 0, MAX_FLOW_TRAIL_MS)
var flow_attack_ms := 20:
	set(value):
		flow_attack_ms = clampi(value, 0, MAX_FLOW_ATTACK_MS)
var flow_release_ms := 200:
	set(value):
		flow_release_ms = clampi(value, 0, MAX_RELEASE_MS)
var flow_sensitivity := 0.5:
	set(value):
		flow_sensitivity = clampf(value, 0.0, 1.0)
var flow_min_particles := 24:
	set(value):
		flow_min_particles = clampi(value, 1, MAX_FLOW_PARTICLES)
		if flow_max_particles < flow_min_particles:
			flow_max_particles = flow_min_particles
var flow_max_particles := 96:
	set(value):
		flow_max_particles = clampi(value, 1, MAX_FLOW_PARTICLES)
		if flow_min_particles > flow_max_particles:
			flow_min_particles = flow_max_particles
var flow_color_mode := FlowColorMode.PALETTE
# The three notes in icon.svg.
var flow_palette := PackedColorArray([Color("96caff"), DEFAULT_LOW_COLOR, DEFAULT_HIGH_COLOR])
var flow_color_variation := 0.08:
	set(value):
		flow_color_variation = clampf(value, 0.0, 1.0)
var flow_low_color := DEFAULT_LOW_COLOR
var flow_high_color := DEFAULT_HIGH_COLOR
var bar_type := BarType.LINEAR
var bar_rotation := 0:
	set(value):
		bar_rotation = clampi(value, 0, 360)
var bar_inverted := false
var bar_width := 0.78:
	set(value):
		bar_width = clampf(value, 0.0, 1.0)
var bar_shape := BarShape.RECTANGLE
var rect_roundness := DEFAULT_RECT_ROUNDNESS:
	set(value):
		rect_roundness = clampf(value, 0.0, 1.0)
var triangle_roundness := 0.0:
	set(value):
		triangle_roundness = clampf(value, 0.0, 1.0)
var diamond_roundness := 0.0:
	set(value):
		diamond_roundness = clampf(value, 0.0, 1.0)
var bolt_spacing := 16:
	set(value):
		bolt_spacing = clampi(value, MIN_BOLT_SPACING, MAX_BOLT_SPACING)
var bolt_variation := 0.45:
	set(value):
		bolt_variation = clampf(value, 0.0, 1.0)
var bolt_period_ms := 140:
	set(value):
		bolt_period_ms = clampi(value, MIN_BOLT_PERIOD, MAX_BOLT_PERIOD)
var bolt_async := false
var bar_count := 64:
	set(value):
		bar_count = clampi(value, MIN_BARS, MAX_BARS)
var bar_root := 6:
	set(value):
		bar_root = clampi(value, 0, MAX_ROOT)
var bar_peak_height := 1.0:
	set(value):
		bar_peak_height = clampf(value, 0.0, 1.0)
var bar_release_ms := DEFAULT_BAR_RELEASE_MS:
	set(value):
		bar_release_ms = clampi(value, 0, MAX_RELEASE_MS)
var bar_mode := BarMode.SINGLE
var bar_color := Color("76e1ca")
var bar_transparency := 0.0
var bar_low_color := DEFAULT_LOW_COLOR
var bar_low_transparency := 0.3
var bar_high_color := DEFAULT_HIGH_COLOR
var bar_high_transparency := 0.0
var show_frequencies := true
var show_reflection := true
var show_curve := false
var show_inner_curve := true
var show_outer_curve := true
var curve_width := 2:
	set(value):
		curve_width = clampi(value, 1, MAX_CURVE_WIDTH)
var curve_mode := BarMode.SINGLE
var curve_peak_height := 1.0:
	set(value):
		curve_peak_height = clampf(value, 0.0, 1.0)
var curve_release_ms := 1000:
	set(value):
		curve_release_ms = clampi(value, 0, MAX_RELEASE_MS)
var curve_samples := 12:
	set(value):
		curve_samples = clampi(value, MIN_CURVE_SAMPLES, MAX_CURVE_SAMPLES)
# Missing entries follow the matching bar swatch, even after it changes.
var curve_overrides := {}
# Position spans the full panning range. 50% always centers, even at 100% size.
var display_x := 0.5
var display_y := 0.5
var display_width := 0.86:
	set(value):
		display_width = clampf(value, MIN_DISPLAY, MAX_DISPLAY)
var display_height := 0.68:
	set(value):
		display_height = clampf(value, MIN_DISPLAY, MAX_DISPLAY)
var background := DEFAULT_BACKGROUND
var background_transparency := 0.0
var photo_path := ""
var photo_crop := Artwork.FULL
var cover_path := ""
var cover_crop := Artwork.FULL
var cover_size := 0.95:
	set(value):
		cover_size = clampf(value, 0.0, 1.0)
var cover: ImageTexture
var use_photo := false
var photo: ImageTexture
var photo_luminance := 0.0
var muted := {}
var expanded := {}


func _init(scene_id := "") -> void:
	if scene_id == "noise_flow":
		background = FLOW_BACKGROUND
	for color in PALETTE:
		colors.append(Color(color))


func bars_circular() -> bool:
	return bar_type == BarType.CIRCULAR or bar_type == BarType.CIRCULAR_CENTERED


func bars_centered() -> bool:
	return bar_type == BarType.LINEAR_CENTERED or bar_type == BarType.CIRCULAR_CENTERED


func curve_color(key: String) -> Color:
	var custom = curve_overrides.get(key)
	if custom is Color:
		return custom
	match key:
		"curve_low_color":
			return bar_low_color
		"curve_high_color":
			return bar_high_color
		_:
			return bar_color if bar_mode == BarMode.SINGLE else bar_high_color


func curve_tint(band: float, overall: float) -> Color:
	if curve_mode == BarMode.SINGLE:
		return curve_color("curve_color")
	var level := overall if curve_mode == BarMode.GLOBAL else band
	return curve_color("curve_low_color").lerp(curve_color("curve_high_color"), clampf(level, 0.0, 1.0))


func bar_tint(band: float, overall: float) -> Color:
	if bar_mode == BarMode.SINGLE:
		return Color(bar_color, 1.0 - bar_transparency)
	var level := overall if bar_mode == BarMode.GLOBAL else band
	var low := Color(bar_low_color, 1.0 - bar_low_transparency)
	var high := Color(bar_high_color, 1.0 - bar_high_transparency)
	return low.lerp(high, clampf(level, 0.0, 1.0))


func _auto_color(track: int) -> Color:
	if track < PALETTE.size():
		return Color(PALETTE[track])
	# Keep the original palette, then step around the hue wheel by the golden angle.
	return Color.from_hsv(fposmod((track - PALETTE.size()) * 0.618034 + 0.36, 1.0), 0.44, 0.96)


func set_track_color(track: int, color: Color) -> void:
	# Grow on demand so a smaller song never discards previously edited colours.
	while colors.size() <= track:
		colors.append(_auto_color(colors.size()))
	colors[track] = color


func tile_color(track: int) -> Color:
	if mode == Mode.SINGLE:
		return single
	if mode == Mode.TRACK and track < colors.size():
		return colors[track]
	return _auto_color(track)


func key_color(black: bool, track := -1) -> Color:
	var base := Color("18191b") if black else Color("eeeff0")
	if track < 0:
		return base
	if key_mode == KeyMode.MONOCHROME:
		return base.lightened(monochrome_strength) if black else base.darkened(monochrome_strength)
	var pressed := key_custom
	if key_mode == KeyMode.TILE:
		var tile := tile_color(track)
		pressed = tile.darkened(-key_brightness) if key_brightness < 0 else tile.lightened(key_brightness)
	return base.lerp(pressed, 1.0 - tile_transparency)


func background_luminance() -> float:
	var light := photo_luminance if use_photo and photo else background.get_luminance()
	return light * (1.0 - background_transparency)


func guide_tint() -> Color:
	if not guide_auto:
		return guide_color
	return Color.BLACK if background_luminance() > 0.5 else Color.WHITE


func load_photo(path: String, crop := Artwork.FULL) -> bool:
	return set_image(false, path, Artwork.read(path), crop)


func load_cover(path: String, crop := Artwork.FULL) -> bool:
	return set_image(true, path, Artwork.read(path), crop)


func clear_cover() -> void:
	cover = null
	cover_path = ""
	cover_crop = Artwork.FULL


func set_image(is_cover: bool, path: String, source: Image, crop: Rect2) -> bool:
	if not source or not Artwork.valid(crop):
		return false
	var image := Artwork.region(source, crop, is_cover)
	if is_cover:
		cover = ImageTexture.create_from_image(image)
		cover_path = MediaPath.stored(path)
		cover_crop = crop
		return true
	photo = ImageTexture.create_from_image(image)
	photo_crop = crop
	# Estimate the background once on import without a GPU readback during playback.
	photo_luminance = 0.0
	for y in 8:
		for x in 8:
			var sample := image.get_pixel(floori((x + 0.5) * image.get_width() / 8.0),
				floori((y + 0.5) * image.get_height() / 8.0))
			photo_luminance += sample.get_luminance() * sample.a / 64.0
	photo_path = MediaPath.stored(path)
	use_photo = true
	return true


func save_to(config: ConfigFile, section: String) -> void:
	config.set_value(section, "display_pan", true)
	for key in SAVED_KEYS:
		config.set_value(section, key, get(key))


func load_from(config: ConfigFile, section: String) -> void:
	load_values(config, section)
	if not config.has_section_key(section, "display_pan") and (
			config.has_section_key(section, "display_x") or config.has_section_key(section, "display_y")):
		upgrade_display_position()
	if use_photo and not load_photo(photo_path, photo_crop):
		use_photo = false
	if cover_path and not load_cover(cover_path, cover_crop):
		clear_cover()


func upgrade_display_position() -> void:
	# Old positions were fractions of the unused space, which vanished at 100%.
	var extent := Vector2(display_width, display_height)
	var offset := (Vector2.ONE - extent) * Vector2(display_x, display_y)
	set_display_origin(offset)


func display_origin() -> Vector2:
	var extent := Vector2(display_width, display_height)
	var travel := extent + Vector2.ONE * (1.0 - 2.0 * MIN_VISIBLE)
	return (Vector2.ONE - extent) * 0.5 + (Vector2(display_x, display_y) - Vector2.ONE * 0.5) * travel


func set_display_origin(offset: Vector2) -> void:
	var extent := Vector2(display_width, display_height)
	var travel := extent + Vector2.ONE * (1.0 - 2.0 * MIN_VISIBLE)
	var pan := (offset - (Vector2.ONE - extent) * 0.5) / travel + Vector2.ONE * 0.5
	display_x = clampf(pan.x, 0.0, 1.0)
	display_y = clampf(pan.y, 0.0, 1.0)


func load_values(config: ConfigFile, section: String, keys := SAVED_KEYS) -> void:
	for key in keys:
		var value = config.get_value(section, key, get(key))
		if typeof(value) != typeof(get(key)):
			continue
		if key in ["photo_crop", "cover_crop"] and not Artwork.valid(value):
			continue
		if key == "mode" and not value in Mode.values():
			continue
		if key == "tile_shape" and not value in TileShape.values():
			continue
		if key == "tile_tail" and not value in TileTail.values():
			continue
		if key in ["spark_color_mode", "impact_color_mode"] and not value in EffectColorMode.values():
			continue
		if key == "flow_color_mode" and not value in FlowColorMode.values():
			continue
		if key == "flow_palette" and value.is_empty():
			continue
		if key in ["bar_mode", "curve_mode"] and not value in BarMode.values():
			continue
		if key == "bar_type" and not value in BarType.values():
			continue
		if key == "bar_shape" and not value in BarShape.values():
			continue
		# Older profiles automatically saved the old default, even if untouched.
		if key == "curve_release_ms" and value == 390 and not config.has_section_key(section, "curve_peak_height"):
			continue
		if key == "key_mode" and not value in KeyMode.values():
			if value in [1, 2]:
				key_mode = KeyMode.TILE
				key_brightness = -0.35 if value == 1 else 0.35
			continue
		set(key, value)
	tile_transparency = clampf(tile_transparency, 0.0, 1.0)
	# Before independent effect controls, both followed tile opacity.
	if config.has_section_key(section, "tile_transparency"):
		if not config.has_section_key(section, "spark_transparency"):
			spark_transparency = tile_transparency
		if not config.has_section_key(section, "impact_brightness"):
			impact_brightness = 1.0 - tile_transparency
	bar_transparency = clampf(bar_transparency, 0.0, 1.0)
	bar_low_transparency = clampf(bar_low_transparency, 0.0, 1.0)
	bar_high_transparency = clampf(bar_high_transparency, 0.0, 1.0)
	background_transparency = clampf(background_transparency, 0.0, 1.0)
	display_x = clampf(display_x, 0.0, 1.0)
	display_y = clampf(display_y, 0.0, 1.0)
