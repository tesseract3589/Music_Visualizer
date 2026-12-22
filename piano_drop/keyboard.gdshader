shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

uniform vec2 white_size;
uniform vec2 black_size;
varying vec2 p;
varying flat vec4 press;

void vertex() {
	press = INSTANCE_CUSTOM;
	vec2 size = press.a > 0.5 ? black_size : white_size;
	p = (VERTEX + 0.5) * (size + vec2(5.0, 4.0)) - vec2(2.0, 0.0);
	VERTEX = p;
}

// The rear edge is fixed. Only the two corners of the front lip are rounded.
float face(vec2 point, vec2 size, float radius, float pixel) {
	vec2 d = vec2(abs(point.x - 0.5 * size.x) - 0.5 * size.x, point.y - size.y) + radius;
	float dist = length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0) - radius;
	return clamp(0.5 - dist / pixel, 0.0, 1.0);
}

vec4 white_key(float pixel, vec3 tint) {
	float depth = press.r;
	vec2 size = white_size - vec2(1.4, 1.0);
	vec2 q = p - vec2(0.7, 0.0);
	vec4 base = vec4(tint * 0.67, 1.0) * face(q, size, 3.0, pixel);
	size.y -= 4.0 - 3.2 * depth;
	float y = q.y / size.y;
	float shade = 1.0 - 0.09 * max(0.0, 1.0 - 1.25 * y);
	// Neighbour shadows taper to zero at the hinge, even in chords.
	vec2 edges = vec2(q.x, size.x - q.x) / min(4.0, size.x * 0.22);
	shade *= 1.0 - depth * 0.08 * y;
	shade *= 1.0 - dot(press.gb, max(vec2(0.0), y - edges)) * 0.32;
	return mix(base, vec4(tint * shade, 1.0), face(q, size, 3.0, pixel));
}

vec4 black_key(float pixel, vec3 tint) {
	float depth = press.r;
	vec2 shadow = black_size + vec2(3.0 - 1.6 * depth, 3.0 - 2.0 * depth);
	float occlusion = face(p + vec2(1.0 - 0.6 * depth, 0.0), shadow, 4.0, pixel);
	vec4 base = vec4(0.0, 0.0, 0.0, occlusion * (0.17 - depth * 0.08));
	base = mix(base, vec4(0.0353, 0.0392, 0.0431, 1.0), face(p, black_size, 3.0, pixel));
	vec2 q = p - vec2(1.5, 0.0);
	vec2 size = black_size - vec2(3.0, 5.0 - 3.2 * depth);
	vec3 rim = mix(tint, vec3(1.0), 0.11 - 0.05 * depth);
	base = mix(base, vec4(rim, 1.0), face(q, size, 2.0, pixel));
	size.y -= 2.0 - 0.8 * depth;
	return mix(base, vec4(tint, 1.0), face(q, size, 2.0, pixel));
}

void fragment() {
	float pixel = max(fwidth(p.x), 0.001);
	COLOR = press.a > 0.5 ? black_key(pixel, COLOR.rgb) : white_key(pixel, COLOR.rgb);
}
