extends "res://resources/titled_resource.gd"

@export_enum("tile_color", "fall_speed", "tile_width", "tile_transparency", "tracks", "key_color",
	"tile_shape", "tile_roundness", "tile_tail", "smoke_wavelength", "smoke_period_ms",
	"key_brightness", "monochrome_strength", "key_depth", "show_octaves", "background", "background_transparency", "show_guides",
	"spark_color", "spark_transparency", "spark_count", "spark_size", "spark_height", "spark_spread", "spark_lifetime_ms",
	"impact_color", "impact_brightness", "impact_width", "impact_height", "impact_attack_ms", "impact_release_ms",
	"bar_count", "bar_root", "bar_color", "show_frequencies", "show_reflection",
	"bar_type", "cover_art", "cover_size", "bar_rotation", "bar_inverted", "bar_width", "bar_shape", "bar_roundness",
	"bolt_spacing", "bolt_variation", "bolt_period_ms", "bolt_async",
	"show_curve", "curve_width", "curve_color", "curve_samples", "bar_release_ms", "curve_release_ms",
	"bar_peak_height", "curve_peak_height", "flow_speed", "flow_noise", "flow_trail_ms", "flow_attack_ms", "flow_release_ms", "flow_sensitivity",
	"flow_particles", "flow_color_mode",
	"display_x", "display_y", "display_width", "display_height")
var settings: Array[String] = []
