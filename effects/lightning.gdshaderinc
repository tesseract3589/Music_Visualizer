#include "res://effects/fast_random.gdshaderinc"

uniform int spacing;
uniform float variation;
uniform int pattern_tick;

int bolt_base(int source) {
	// Interleave neighbouring sources across eight phases. A multiple of
	// eight advances all sources together, regardless of the offset.
	int offset = (source * 5) & 7;
	int pattern = (pattern_tick + offset) >> 3;
	return source * 131 + pattern * 997;
}

vec2 bolt_knot(int base, float i, float reach, float height) {
	if (i <= 0.0) {
		return vec2(0.0);
	}
	int address = base + int(i);
	vec2 values = effect_values(address).rg;
	// Moving each endpoint by half the range keeps gaps within +/- variation.
	float y = (i + (values.x - 0.5) * variation) * float(spacing);
	if (height >= 0.0 && y >= height) {
		return vec2(0.0, height);
	}
	float side = float(address & 1) * 2.0 - 1.0;
	return vec2(side * reach * mix(0.18, 1.0, values.y), y);
}

// A bar ends at its tip. A drop tapers on its own and uses height = -1.
float bolt_axis_distance(vec2 p, int source, float reach, float height) {
	int base = bolt_base(source);
	float level = height < 0.0 ? p.y : clamp(p.y, 0.0, height);
	float i = round(level / float(spacing));
	vec2 a = bolt_knot(base, i, reach, height);
	vec2 b = bolt_knot(base, i + (p.y < a.y ? -1.0 : 1.0), reach, height);
	vec2 edge = b - a;
	float t = clamp(dot(p - a, edge) / max(dot(edge, edge), 0.0001), 0.0, 1.0);
	return length(p - a - edge * t);
}
