extends Resource

## Keep the ID stable when changing the label or order in the Inspector.
@export var id: String
@export var title: String
@export var expanded_by_default := false
@export_enum("tile_color", "fall_speed", "tile_transparency", "tracks", "key_color",
	"key_brightness", "monochrome_strength", "key_depth", "show_octaves", "background", "background_transparency",
	"bar_count", "bar_root", "bar_color", "show_frequencies", "show_reflection",
	"bar_type", "bar_rotation", "bar_inverted", "bar_width", "bar_shape", "bar_roundness",
	"bolt_spacing", "bolt_variation", "bolt_period_ms",
	"show_curve", "curve_color", "curve_samples", "bar_release_ms", "curve_release_ms",
	"bar_peak_height", "curve_peak_height",
	"display_x", "display_y", "display_width", "display_height")
var settings: Array[String] = []
