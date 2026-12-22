// Same 256 x 16 table as FastRandom.texture(). No state advances during drawing.
uniform sampler2D noise_table : filter_nearest, repeat_disable;

vec4 effect_values(int index) {
	return texelFetch(noise_table, ivec2(index & 255, (index >> 8) & 15), 0);
}
