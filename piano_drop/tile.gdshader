shader_type canvas_item;
render_mode unshaded;

#include "res://effects/lightning.gdshaderinc"

uniform float pixels_per_second;
uniform float elapsed;
uniform int shape;
uniform float roundness;
uniform float default_roundness;
uniform int tail;
uniform float wavelength;
uniform float phase;

const int RECTANGLE = 0;
const int DROP = 2;
const int SMOKE = 1;
const int LIGHTNING = 2;
varying vec2 point;
varying flat vec3 note;
varying flat vec3 smoke;

void vertex() {
	// Each instance stores width, duration, stable note index and relative start.
	float width = INSTANCE_CUSTOM.x;
	float height = INSTANCE_CUSTOM.y * pixels_per_second;
	height = shape == DROP ? max(5.0, height) : max(5.0, height - 2.0);
	float age = elapsed - INSTANCE_CUSTOM.w;
	float travel = age * pixels_per_second;
	float pad = clamp(width, 1.0, 8.0);
	float bottom = max(-pad, travel);
	float top = age >= INSTANCE_CUSTOM.y ? bottom : max(bottom, height + pad);
	point = vec2(VERTEX.x * (width + 2.0 * pad), mix(bottom, top, 0.5 - VERTEX.y));
	// Clip passed notes to the strike line before rasterizing.
	VERTEX = vec2(point.x, travel - point.y);
	note = vec3(0.5 * width, height, INSTANCE_CUSTOM.z);
	if (shape == DROP && tail == SMOKE) {
		vec3 values = effect_values(int(note.z)).rgb;
		// Vary the phase, curl and amplitude without altering the user's period.
		smoke = vec3(TAU * (values.r - phase), TAU * values.g, 0.32 + 0.16 * values.b);
	} else if (shape == DROP && tail == LIGHTNING) {
		note.z = float(bolt_base(int(note.z)));
	}
}

float rectangle_distance(vec2 q, vec2 half_size) {
	float limit = min(half_size.x, half_size.y);
	// Preserve the original six-pixel cap at the default setting.
	float base = min(6.0, limit * default_roundness);
	float r = roundness <= default_roundness
		? base * roundness / default_roundness
		: mix(base, limit, (roundness - default_roundness) / (1.0 - default_roundness));
	vec2 d = q - half_size + r;
	return length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0) - r;
}

// Continue the sloping edges past both tips. At 0% this is x + y - 1,
// at 100% it is a unit circle in the tile's normalized coordinates.
float diamond_field(vec2 p) {
	if (roundness == 0.0) {
		return p.x + p.y - 1.0;
	}
	float x = p.x - (1.0 - roundness) * (1.0 - p.y);
	return length(vec2(max(x, 0.0), roundness * p.y)) + min(x, 0.0) - roundness;
}

float coverage(float d, float pixel) {
	return clamp(0.5 - d / pixel, 0.0, 1.0);
}

// Maintain the horizontal cross-section of a wide trail even on steep bends.
// A thin centre line connects nearly horizontal segments at high variation.
float bolt_trail(vec2 p, float reach, float width, float pixel) {
	int base = int(note.z);
	float i = round(p.y / float(spacing));
	vec2 a = bolt_knot(base, i, reach, -1.0);
	vec2 b = bolt_knot(base, i + (p.y < a.y ? -1.0 : 1.0), reach, -1.0);
	vec2 edge = b - a;
	float t = clamp(abs(p.y - a.y) / max(abs(edge.y), 0.0001), 0.0, 1.0);
	float across = abs(p.x - (a.x + t * edge.x));
	float along = clamp(dot(p - a, edge) / max(dot(edge, edge), 0.0001), 0.0, 1.0);
	float core = length(p - a - edge * along) - min(width, 0.65 * pixel);
	return min(across - width, core);
}

float droplet(vec2 p, float pixel) {
	// Start the entire trail at the head's equator. Taper over the full
	// remaining note length, without a separate narrow stem.
	float r = min(note.x, note.y * 0.40);
	p.y -= r;
	float span = note.y - r;
	float t = clamp(p.y / span, 0.0, 1.0);
	float taper = 1.0 - t;
	float width = r * taper;
	float edge = abs(p.x) - width;
	float softness = pixel;
	float opacity = 1.0 - t * t;
	if (p.y > 0.0 && tail == SMOKE) {
		float drift = smoothstep(0.0, 0.35, t);
		float angle = TAU * p.y / wavelength + smoke.x;
		float wave = sin(angle) + 0.18 * sin(angle * 2.0 + smoke.y);
		edge = abs(p.x - wave * r * smoke.z * drift) - width;
		softness += r * 0.55 * drift;
		opacity *= 1.0 - 0.55 * t;
	} else if (p.y > 0.0 && tail == LIGHTNING) {
		width *= taper;
		float reach = min(r - width, r * 3.0 * t * taper);
		edge = bolt_trail(p, reach, width, pixel);
	}
	float d = p.y < 0.0 ? length(p) - r : max(edge, p.y - span);
	float glow = 0.11 * max(0.0, 1.0 - max(0.0, d) / min(7.0, r + 1.0));
	float fill = coverage(d, softness) * min(1.0, 2.0 * width / softness);
	return max(fill, glow) * opacity;
}

void fragment() {
	float pixel = max(0.001, fwidth(point.x));
	vec4 tint = COLOR;
	vec4 result;
	if (shape == DROP) {
		result = vec4(tint.rgb, droplet(point, pixel));
	} else {
		vec2 half_size = vec2(max(note.x, 0.001), note.y * 0.5);
		vec2 q = abs(point - vec2(0.0, half_size.y));
		float pad = clamp(2.0 * note.x, 1.0, 8.0);
		float d;
		float glow;
		if (shape == RECTANGLE) {
			d = rectangle_distance(q, half_size);
			glow = clamp(1.0 - d / pad, 0.0, 1.0);
		} else {
			// Fade between two concentric diamonds, including beyond the note's tips.
			float inner = diamond_field(q / half_size);
			float outer = diamond_field(q / (half_size + pad));
			glow = clamp(-outer / max(inner - outer, 0.00001), 0.0, 1.0);
			// At a sharp tip adjacent pixels can straddle the axis and cancel
			// the screen derivative. Use the constant slope of the sides there.
			float slope = roundness == 0.0 ? 1.0 / half_size.x + 1.0 / half_size.y : fwidth(inner) / pixel;
			d = inner / max(slope, 0.00001);
		}
		float rim = 0.3 * smoothstep(-1.5, -0.5, d);
		result = vec4(mix(tint.rgb, vec3(1.0), rim), max(coverage(d, pixel), 0.095 * glow));
	}
	result.a *= tint.a * min(1.0, 2.0 * note.x / pixel);
	COLOR = result;
}
