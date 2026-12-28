shader_type canvas_item;
render_mode unshaded;

// The strip is reused for every frame. Only two texels per band are uploaded,
// shared with the bar shader. The blue channel on row 1 is the curve level.
uniform sampler2D bands : filter_nearest, repeat_disable;
uniform int count;
uniform vec2 origin;
uniform float radius;
uniform float direction;
uniform float pitch;
uniform vec2 heights;
uniform vec4 low_color;
uniform vec4 high_color;
uniform vec4 edge_color;
uniform float half_stroke;
uniform float half_step;

varying float offset;
varying float pixel;

float level(int index) {
	int i = radius > 0.0 ? (index + count) % count : clamp(index, 0, count - 1);
	return texelFetch(bands, ivec2(i, 1), 0).b;
}

// A horizontal tangent at a peak or trough prevents overshoot.
float slope(float left, float right) {
	return left * right > 0.0 ? 2.0 * left * right / (left + right) : 0.0;
}

void vertex() {
	// Negative segment IDs trace the other tips using the same spectrum.
	bool opposite = VERTEX.x < 0.0;
	int i = int(opposite ? -VERTEX.x - 1.0 : VERTEX.x);
	float growth = opposite ? -direction : direction;
	float t = abs(VERTEX.y) - 1.0;
	float sample_x = float(i) + t;
	float a = level(i);
	float b = level(i + 1);
	float m = slope(a - level(i - 1), b - a);
	float n = slope(b - a, level(i + 2) - b);
	// Power basis of a cubic Bezier with handles at 1/3 and 2/3.
	float c = 3.0 * (b - a) - 2.0 * m - n;
	float d = m + n - 2.0 * (b - a);
	float value = a + t * (m + t * (c + t * d));
	float height = mix(heights.x, heights.y, value);
	float tangent_t = clamp(t, half_step, 1.0 - half_step);
	float gradient = (m + tangent_t * (2.0 * c + tangent_t * 3.0 * d)) * (heights.y - heights.x);
	COLOR = mix(low_color, high_color, value);

	// Offset the two sides along the normal to keep a constant line width.
	pixel = 1.0 / length(CANVAS_MATRIX[0].xy);
	offset = sign(VERTEX.y) * (half_stroke + 1.0 + pixel);
	vec2 point;
	vec2 normal;
	if (radius > 0.0) {
		float step_angle = TAU / float(count);
		float angle = (mod(sample_x, float(count)) + 0.5) * step_angle;
		vec2 radial = vec2(sin(angle), -cos(angle));
		float r = radius + growth * height;
		point = radial * r;
		normal = radial * (r * step_angle) - vec2(-radial.y, radial.x) * (growth * gradient);
	} else {
		point = vec2((sample_x + 0.5) * pitch, -growth * height);
		normal = vec2(growth * gradient, pitch);
	}
	VERTEX = origin + point + normalize(normal) * offset;
}

void fragment() {
	float coverage = (half_stroke - abs(offset)) / pixel + 0.5;
	float outline = clamp(coverage + 1.0 / pixel, 0.0, 1.0);
	COLOR = mix(vec4(edge_color.rgb, edge_color.a * outline), COLOR, clamp(coverage, 0.0, 1.0));
}
