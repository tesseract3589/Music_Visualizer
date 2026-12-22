shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

uniform sampler2D bands : filter_nearest, repeat_disable;
uniform sampler2D noise_table : filter_nearest, repeat_disable;
uniform vec2 extent;
uniform vec2 origin;
uniform float radius;
uniform float direction;
uniform int count;
uniform float thickness;
uniform int shape;
uniform bool reflection;
uniform float default_roundness;
uniform float roundness;
uniform int spacing;
uniform float variation;
uniform int pattern;

const int RECTANGLE = 0;
const int TRIANGLE = 1;
const int LIGHTNING = 3;

vec2 corner(int band, float knot, float height, float half_width) {
	if (knot <= 0.0) {
		return vec2(0.0);
	}
	// Offset each band's lookup only when the pattern changes. Each end varies
	// by half the range, so adjacent gaps vary by at most the full range.
	int address = (band * 131 + int(knot) + pattern * 997) & 4095;
	vec2 noise = texelFetch(noise_table, ivec2(address & 255, address >> 8), 0).rg;
	float y = (knot + (noise.x - 0.5) * variation) * float(spacing);
	if (y >= height) {
		return vec2(0.0, height);
	}
	float side = float((int(knot) + band + pattern) & 1) * 2.0 - 1.0;
	return vec2(side * half_width * mix(0.18, 1.0, noise.y), y);
}

float bolt_distance(int band, vec2 p, float height, float half_width) {
	float stroke = min(half_width, clamp(half_width * 0.115, 0.65, 1.6));
	float swing = max(0.0, half_width - stroke);
	float knot = round(clamp(p.y, 0.0, height) / float(spacing));
	vec2 a = corner(band, knot, height, swing);
	vec2 b = corner(band, knot + (p.y < a.y ? -1.0 : 1.0), height, swing);
	vec2 edge = b - a;
	float t = clamp(dot(p - a, edge) / max(0.0001, dot(edge, edge)), 0.0, 1.0);
	return length(p - a - edge * t) - stroke;
}

float corner_radius(float limit, float half_width) {
	// Keep the old 34% of width and 7px cap at the default slider position.
	float old_radius = min(limit, min(7.0, half_width * default_roundness));
	return roundness <= default_roundness
		? old_radius * roundness / default_roundness
		: mix(old_radius, limit, (roundness - default_roundness) / (1.0 - default_roundness));
}

// Round a radial bar's straight end against the two angled sides. At full
// roundness the two corner centres coincide on the bar's centreline.
float radial_end(vec2 p, float end_radius, float slope, float height, vec2 side) {
	float limit = min(height * 0.5, end_radius * side.y / (1.0 + slope * side.y));
	float r = corner_radius(limit, end_radius * side.y);
	float center_x = ((end_radius - slope * r) * side.y - r) / side.x;
	vec2 q = vec2(abs(p.x) - center_x, p.y + r);
	if (q.x > 0.0 && q.y * side.x + slope * q.x * side.y > 0.0) {
		return length(q) - r;
	}
	return max(p.y, abs(p.x) * side.x - (end_radius + slope * p.y) * side.y);
}

float profile(int band, vec2 p, float height, float half_width, bool reflected) {
	if (shape == LIGHTNING) {
		return bolt_distance(band, p, height, half_width);
	}
	float half_height = height * 0.5;
	vec2 q = abs(p - vec2(0.0, half_height));
	if (shape == RECTANGLE) {
		if (radius > 0.0 && !reflected) {
			float angle = PI * thickness / float(count);
			vec2 side = vec2(cos(angle), sin(angle));
			float root = radial_end(vec2(p.x, -p.y), radius, -direction, height, side);
			float tip = radial_end(vec2(p.x, p.y - height), radius + direction * height, direction, height, side);
			return max(root, tip);
		}
		float r = corner_radius(min(half_width, half_height), half_width);
		vec2 d = q - vec2(half_width, half_height) + r;
		return length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0) - r;
	}
	// The triangle uses the upper half of the diamond's profile.
	float u = clamp(shape == TRIANGLE ? p.y / height : q.y / half_height, 0.0, 1.0);
	float oval_width = half_width;
	if (radius > 0.0 && !reflected) {
		// The ellipse touches its angular cell along a tangent. Using the
		// local arc length at every pixel would turn it into a teardrop.
		float center = radius + (shape == TRIANGLE ? 0.0 : direction * half_height);
		float reach = shape == TRIANGLE ? (direction < 0.0 ? height : 0.0) : half_height;
		float scale = tan(PI * thickness / float(count));
		half_width = center * scale;
		oval_width = sqrt(max(0.0, center * center - reach * reach)) * scale;
	}
	float span = mix(half_width * (1.0 - u), oval_width * sqrt(max(0.0, 1.0 - u * u)), roundness);
	return max(q.y - half_height, q.x - span);
}

vec4 sample_band(int index, vec2 p, float pitch, float pixel) {
	if (radius > 0.0) {
		index = (index + count) % count;
	} else if (index < 0 || index >= count) {
		return vec4(0.0);
	}
	vec2 data = texelFetch(bands, ivec2(index, 1), 0).rg;
	float height = data.x;
	if (radius > 0.0 && shape != LIGHTNING) {
		float r = max(0.001, radius + p.y * direction);
		float angle = p.x / r;
		p = vec2(r * sin(angle), (r * cos(angle) - radius) * direction);
	}
	bool reflected = p.y < -pixel;
	if (height <= 0.0 || p.y > height + pixel) {
		return vec4(0.0);
	}
	float opacity = 1.0;
	if (reflected) {
		if (!reflection || data.y <= 0.0 || p.y > -12.0) {
			return vec4(0.0);
		}
		p.y = (-p.y - 12.0) * 5.0;
		opacity = 0.2 * data.y * max(0.0, 1.0 - p.y / height);
		if (opacity <= 0.0) {
			return vec4(0.0);
		}
	}
	float width = pitch * thickness;
	float distance_to_edge = profile(index, p, height, width * 0.5, reflected);
	float mask = clamp(0.5 - distance_to_edge / pixel, 0.0, 1.0);
	vec4 tint = texelFetch(bands, ivec2(index, 0), 0);
	tint.a *= opacity * min(mask, min(width, height) / pixel);
	return vec4(tint.rgb * tint.a, tint.a);
}

void fragment() {
	vec2 p = UV * extent - origin;
	float pixel = max(0.001, length(dFdx(p)));
	float pitch = extent.x / float(count);
	float band = p.x / pitch;
	float y = -p.y * direction;
	if (radius > 0.0) {
		// Unwrap the ring. Each band occupies an equal angle at every radius.
		float r = length(p);
		pitch = max(0.001, TAU * r / float(count));
		band = r > 0.001 ? fract(atan(p.x, -p.y) / TAU) * float(count) : 0.0;
		y = (r - radius) * direction;
	}
	int index = int(floor(band));
	float x = (fract(band) - 0.5) * pitch;
	vec4 result = sample_band(index, vec2(x, y), pitch, pixel);
	// Blend adjacent edge coverage so 100% width has no hairline gaps.
	if (0.5 * pitch - abs(x) < pixel) {
		int side = x < 0.0 ? -1 : 1;
		result += sample_band(index + side, vec2(x - float(side) * pitch, y), pitch, pixel);
	}
	COLOR = result;
}
