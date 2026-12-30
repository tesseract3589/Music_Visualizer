shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;

#include "res://effects/fast_random.gdshaderinc"

uniform sampler2D field : repeat_enable, filter_linear;
uniform vec2 area;
uniform int segments;
uniform int strip_segments;
uniform int seed_offset;
uniform int group_size;
uniform float life;
uniform float stagger;
uniform float clock;
uniform float speed;
uniform float strength;
uniform float trail;
uniform float glow = 1.0;
uniform bool audio_glow = false;
uniform float color_variation;
uniform float background_light;
varying vec2 local;
varying flat float head;

void vertex() {
	int stride = strip_segments > 0 ? 2 * (strip_segments + 1) + 4 : 4;
	int particle = VERTEX_ID / stride;
	int pulse = int(INSTANCE_CUSTOM.w) + seed_offset;
	int last = int(INSTANCE_CUSTOM.x) - 1;
	int strand = (last / group_size) * group_size + particle;
	int index = pulse + strand;
	vec4 rnd = effect_values(index);
	vec3 tint = COLOR.rgb;
	float velocity = INSTANCE_CUSTOM.y;
	float delay = strand % 8 == 0 ? 0.0 : stagger * rnd.w;
	float age = INSTANCE_CUSTOM.z - delay;
	vec2 corner = VERTEX;
	head = float(corner.x < 0.0);
	VERTEX = vec2(0.0);
	COLOR = vec4(0.0);
	local = vec2(0.0);
	if (strand <= last && age >= 0.0 && age < life && (head > 0.0 || trail > 0.0)) {
		// Integrate on a fixed time grid, with a fractional final step at the head.
		// Neither frame rate nor the current trail length changes the trajectory.
		float dt = life / float(segments);
		// Slide the shorter strip along the same grid. Earlier segments
		// would be fully transparent, but their integration cost is high.
		float first = max(0.0, floor(age / dt) + 1.0 - float(strip_segments));
		float t = head > 0.0 ? age : min(age, (first + corner.x) * dt);
		// Share one random origin across the burst. Pull intermediate values
		// inward without clipping the range or piling particles up on the edges.
		vec2 pos = effect_values(pulse + 739).xy * 2.0 - 1.0;
		pos *= 0.84 + 0.16 * pos * pos;
		vec2 origin = (0.5 + 0.46 * pos) * area;
		float angle = rnd.x * TAU;
		vec2 scatter = vec2(cos(angle), sin(angle)) * sqrt(rnd.y);
		vec2 p = origin / area.y + scatter * 0.055;
		vec2 drift = vec2(0.065, -0.04) + scatter * 0.065;
		vec2 v = drift + scatter * 0.25;
		float rate = speed * (0.64 + 0.64 * velocity) * (0.7 + 0.6 * rnd.z);
		for (int i = 0; i < segments; i++) {
			float start = float(i) * dt;
			if (start >= t) { break; }
			vec2 uv = p * 0.48 + vec2(0.038, -0.023) * (clock - age + start);
			// Godot encodes (-dx, +dy) in the normal map's red and green channels.
			vec2 slope = textureLod(field, uv, 0.0).rg * 2.0 - 1.0;
			vec2 flow = slope.yx;
			v = mix(v, drift + flow * (0.82 * strength), 0.27);
			p += v * (min(dt, t - start) * rate);
		}
		float fade = 1.0 - smoothstep(0.38, 1.0, age / life);
		float light = fade * (0.35 + 0.65 * rnd.z);
		if (color_variation > 0.0) {
			// One stable RGB offset for the entire strand, independent of its motion.
			vec3 offset = effect_values(index + 1747).rgb * 2.0 - 1.0;
			tint = clamp(tint + offset * color_variation, vec3(0.0), vec3(1.0));
		}
		// Defocus a few strands for a diffuse glow without a full-screen blur pass.
		float blur = smoothstep(0.64, 1.0, fract(rnd.x * 13.0));
		VERTEX = p * area.y;
		if (head > 0.0) {
			local = vec2(corner.x * 2.0 + 3.0, corner.y);
			VERTEX += local * (4.0 + rnd.z * 7.0 + 115.0 * blur);
			float gain = audio_glow ? 1.0 : 0.5 + velocity;
			COLOR = vec4(tint, glow * light * gain / (1.0 + 24.0 * blur));
		} else {
			vec2 normal = vec2(-v.y, v.x) / max(0.0001, length(v));
			VERTEX += normal * corner.y * (1.8 + 2.8 * rnd.y + 10.0 * blur);
			local = vec2((age - t) / trail, corner.y);
			COLOR = vec4(tint, light * (0.5 + velocity) * smoothstep(0.0, 0.08, t) / (1.0 + 2.5 * blur));
		}
	}
}

void fragment() {
	if (head > 0.0) {
		float r2 = dot(local, local);
		COLOR.a *= 0.98 * exp(-65.0 * r2) + 0.14 * exp(-4.0 * r2);
	} else {
		float d2 = local.y * local.y;
		float tail = 1.0 - smoothstep(0.0, 1.0, local.x);
		COLOR.a *= (0.38 * exp(-32.0 * d2) + 0.08 * exp(-3.0 * d2)) * tail;
	}
	// Zero destination attenuation preserves additive light on dark backgrounds.
	// Tint bright backgrounds progressively so the strands stay visible on white.
	float opacity = min(COLOR.a, 1.0);
	COLOR.rgb *= mix(COLOR.a, opacity, background_light);
	COLOR.a = opacity * background_light;
}
