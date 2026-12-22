shader_type canvas_item;
render_mode unshaded;

#include "res://effects/fast_random.gdshaderinc"

uniform float elapsed;
uniform float lifetime;
uniform float diameter;
uniform float max_height;
uniform float spread;
uniform bool use_custom_color;
uniform vec4 custom_color : source_color;
uniform float opacity = 1.0;
varying vec2 point;
varying float radius;

void vertex() {
	float age = (elapsed - INSTANCE_CUSTOM.w) / lifetime;
	vec2 corner = VERTEX;
	VERTEX = vec2(0.0);
	if (age >= 0.0 && age < 1.0) {
		// One RGBA sample per particle trajectory. All four corners use the same slot.
		vec4 values = effect_values(int(INSTANCE_CUSTOM.z) * 131 + VERTEX_ID / 4 + 23);
		float t = age * (1.0 + values.w * 0.6);
		if (t < 1.0) {
			float drift = (values.x * 2.0 - 1.0) * spread * mix(0.104167, 1.0, age);
			float rise = max_height * age * (values.y + 0.714286 * (1.0 - age));
			radius = diameter * (0.2 + 0.3 * values.z) * (1.0 - 0.65 * t);
			point = corner * (radius + 0.75);
			VERTEX = vec2(drift, -2.0 - rise) + point;
			if (use_custom_color) {
				COLOR.rgb = custom_color.rgb;
			}
			COLOR.a *= opacity * (1.0 - t);
		}
	}
}

void fragment() {
	float pixel = max(0.001, fwidth(point.x));
	COLOR.a *= clamp(0.5 + (radius - length(point)) / pixel, 0.0, 1.0);
}
