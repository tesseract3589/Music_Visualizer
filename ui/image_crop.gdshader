shader_type canvas_item;

uniform bool preview = false;
uniform bool circular = true;
uniform vec4 selection = vec4(0.0, 0.0, 1.0, 1.0);

void fragment() {
	// Signed distance in screen pixels, including when the view is scaled.
	vec2 pixel = max(fwidth(UV), vec2(0.000001));
	vec2 half_size = 0.5 * selection.zw / pixel;
	vec2 delta = (UV - selection.xy) / pixel - half_size;
	vec2 edge = abs(delta) - half_size;
	float d = circular ? length(delta) - min(half_size.x, half_size.y) : max(edge.x, edge.y);
	if (preview) {
		vec3 image = mix(vec3(0.085), COLOR.rgb, COLOR.a);
		image *= mix(1.0, 0.34, smoothstep(0.0, 2.0, d));
		image *= mix(0.55, 1.0, smoothstep(1.0, 2.5, abs(d)));
		COLOR = vec4(mix(image, vec3(1.0), 1.0 - smoothstep(0.5, 1.5, abs(d))), 1.0);
	} else {
		COLOR.a *= clamp(0.5 - d, 0.0, 1.0);
	}
}
