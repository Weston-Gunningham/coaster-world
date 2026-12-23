// Shared by every world shader.
global uniform float clock;
global uniform float night;
global uniform vec3 sky_tint;
global uniform vec3 ground_tint;
global uniform sampler2D patterns : filter_nearest, repeat_disable;

varying vec3 paint;
varying float glow;
varying flat float pattern;
varying vec3 world_pos;
varying vec3 ambient;

vec3 to_lin(vec3 c) { return pow(c, vec3(2.2)); }

vec3 sky_light(vec3 world_normal) { return mix(ground_tint, sky_tint, world_normal.y * 0.5 + 0.5); }

// Pattern cells are 32 x 32 texels on an 8 x 8 sheet, and one world unit is one cell.
// Far away a pattern fades to its average so it never sparkles.
float detail(vec2 uv, float id) {
	if (id < 0.5) return 1.0;
	float i = floor(id + 0.5);
	vec2 cell = vec2(mod(i, 8.0), floor(i / 8.0));
	vec2 fw = fwidth(uv) * 32.0;
	ivec2 px = ivec2(cell * 32.0 + floor(fract(uv) * 32.0));
	float t = texelFetch(patterns, px, 0).r * 2.0;
	return mix(t * t, 1.0, clamp(max(fw.x, fw.y) - 1.3, 0.0, 1.0) * 0.8);
}
