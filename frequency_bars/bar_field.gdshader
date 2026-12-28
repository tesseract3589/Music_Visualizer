shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

#include "res://effects/lightning.gdshaderinc"

uniform sampler2D bands : filter_nearest, repeat_disable;
uniform vec2 extent;
uniform vec2 origin;
uniform float radius;
uniform float direction;
uniform bool centered;
uniform int count;
uniform float thickness;
uniform int shape;
uniform bool reflection;
uniform float reflection_gap = 12.0;
uniform float default_roundness;
uniform float roundness;

const int RECTANGLE = 0;
const int TRIANGLE = 1;
const int LIGHTNING = 3;

float bolt_distance(int band, vec2 p, float height, float half_width) {
	float stroke = min(half_width, clamp(half_width * 0.115, 0.65, 1.6));
	float swing = max(0.0, half_width - stroke);
	return bolt_axis_distance(p, band, swing, height) - stroke;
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

float profile(int band, vec2 p, float height, float half_width, bool reflected, float growth) {
	if (shape == LIGHTNING) {
		return bolt_distance(band, p, height, half_width);
	}
	float half_height = height * 0.5;
	vec2 q = abs(p - vec2(0.0, half_height));
	if (shape == RECTANGLE) {
		// The two halves share a flat join. Only exposed ends get rounded.
		float length_limit = centered ? height : half_height;
		if (radius > 0.0 && !reflected) {
			float angle = PI * thickness / float(count);
			vec2 side = vec2(cos(angle), sin(angle));
			float tip = radial_end(vec2(p.x, p.y - height), radius + growth * height, growth, 2.0 * length_limit, side);
			if (centered) {
				return tip;
			}
			float root = radial_end(vec2(p.x, -p.y), radius, -growth, height, side);
			return max(root, tip);
		}
		if (centered) {
			q.y = p.y - half_height;
		}
		float r = corner_radius(min(half_width, length_limit), half_width);
		vec2 d = q - vec2(half_width, half_height) + r;
		return length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0) - r;
	}
	// The triangle uses the upper half of the diamond's profile.
	float u = clamp(shape == TRIANGLE ? p.y / height : q.y / half_height, 0.0, 1.0);
	float oval_width = half_width;
	if (radius > 0.0 && !reflected) {
		// The ellipse touches its angular cell along a tangent. Using the
		// local arc length at every pixel would turn it into a teardrop.
		float center = radius + (shape == TRIANGLE ? 0.0 : growth * half_height);
		float reach = shape == TRIANGLE ? (growth < 0.0 ? height : 0.0) : half_height;
		float scale = tan(PI * thickness / float(count));
		half_width = center * scale;
		oval_width = sqrt(max(0.0, center * center - reach * reach)) * scale;
	}
	float span = mix(half_width * (1.0 - u), oval_width * sqrt(max(0.0, 1.0 - u * u)), roundness);
	float end_distance = centered && shape == TRIANGLE ? p.y - height : q.y - half_height;
	return max(end_distance, q.x - span);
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
	// Fold the signed distance after projection so radial halves share a straight base.
	float growth = direction;
	if (centered && p.y < 0.0) {
		growth = -direction;
		p.y = -p.y;
	}
	bool reflected = p.y < -pixel;
	if (height <= 0.0 || p.y > height + pixel) {
		return vec4(0.0);
	}
	float opacity = 1.0;
	if (reflected) {
		if (!reflection || data.y <= 0.0 || p.y > -reflection_gap) {
			return vec4(0.0);
		}
		p.y = (-p.y - reflection_gap) * 5.0;
		opacity = 0.2 * data.y * max(0.0, 1.0 - p.y / height);
		if (opacity <= 0.0) {
			return vec4(0.0);
		}
	}
	float width = pitch * thickness;
	float distance_to_edge = profile(index, p, height, width * 0.5, reflected, growth);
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
