// Turns the low-resolution picture into the game's own set of colours, with a fine cross-hatch between neighbours.
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D lut : filter_nearest, repeat_disable;  // 32 slices of 32 x 32
uniform float grain = 0.045;
uniform float strength = 1.0;

const float B[16] = { 0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0 };

void fragment() {
	vec3 c = textureLod(TEXTURE, UV, 0.0).rgb;
	ivec2 p = ivec2(floor(UV / TEXTURE_PIXEL_SIZE));
	float b = B[(p.y & 3) * 4 + (p.x & 3)] / 16.0 - 0.47;
	vec3 q = clamp(c + b * grain, 0.0, 1.0) * 31.0 + 0.5;
	ivec3 i = ivec3(q);
	vec3 s = texelFetch(lut, ivec2(i.b * 32 + i.r, i.g), 0).rgb;
	COLOR = vec4(mix(c, s, strength), 1.0);
}
