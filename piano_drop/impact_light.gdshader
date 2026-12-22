shader_type canvas_item;
render_mode unshaded;

uniform sampler2D lights : filter_nearest, repeat_disable;
uniform float key_step;
uniform float strike;
uniform vec2 radii = vec2(1.0);
uniform float brightness = 1.0;
varying vec2 point;
varying flat vec4 region;

void vertex() {
	region = INSTANCE_CUSTOM;
	float span = (region.y - region.x) * key_step;
	// The opaque keyboard covers the lower half of every light.
	vec2 local = VERTEX * vec2(span + 2.0 * radii.x, radii.y) + vec2(span * 0.5, -0.5 * radii.y);
	VERTEX = vec2(region.x * key_step, strike) + local;
	point = local / radii;
}

// The radius contracts with the envelope. Both the weight and its slope
// vanish at the boundary, so an entering colour cannot cause a hard seam.
float intensity(float distance_sq, float power) {
	float edge = max(0.0, 1.0 - distance_sq / power);
	return power * edge * edge / (1.0 + 7.0 * distance_sq);
}

void fragment() {
	vec3 tint = COLOR.rgb;
	float peak = 0.0;
	if (region.x == region.y) {
		peak = intensity(dot(point, point), region.w);
	} else {
		// Only nearby slots can reach this pixel, even in a full-keyboard chord.
		float slots = radii.x / key_step;
		float x = region.x + point.x * slots;
		int start = int(max(region.x, ceil(x - slots)));
		int end = int(min(region.y, floor(x + slots)));
		float total = 0.0;
		for (int i = start; i <= end; i++) {
			vec4 light = texelFetch(lights, ivec2(i, 0), 0);
			if (light.a <= 0.0) { continue; }
			float dx = (x - float(i)) / slots;
			float weight = intensity(dx * dx + point.y * point.y, light.a);
			peak = max(peak, weight);
			if (region.z > 0.5 && weight > 0.0) {
				total += weight;
				if (any(notEqual(tint, light.rgb))) {
					tint = mix(tint, light.rgb, weight / total);
				}
			}
		}
	}
	COLOR = vec4(tint, COLOR.a * min(1.0, peak * brightness));
}
