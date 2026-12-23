// Water. COLOR.r: how near the bank (1 = touching), COLOR.g: depth.
shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled, ambient_light_disabled;
#include "common.gdshaderinc"
uniform vec3 shallow;
uniform vec3 deep;
varying float bank;
varying float depth;

void vertex() {
	bank = COLOR.r; depth = COLOR.g;
	world_pos = VERTEX + NODE_POSITION_WORLD;
	ambient = sky_light(vec3(0.0, 1.0, 0.0));
}

float cells(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	float m = 1.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 o = vec2(float(x), float(y)), h = fract(sin(vec2(dot(i + o, vec2(127.1, 311.7)), dot(i + o, vec2(269.5, 183.3)))) * 43758.5453);
		h = 0.5 + 0.4 * sin(clock * 0.8 + 6.2831 * h);
		m = min(m, length(o + h - f));
	}
	return m;
}

void fragment() {
	vec2 g = floor(world_pos.xz * 24.0) / 24.0;
	vec3 c = mix(to_lin(shallow), to_lin(deep), smoothstep(0.1, 0.9, depth));
	float w = cells(g * 1.15 + vec2(clock * 0.05, 0.0));
	c *= 0.92 + 0.12 * smoothstep(0.2, 0.7, w);
	c += vec3(0.55, 0.72, 0.68) * smoothstep(0.73, 0.80, w) * 0.42;
	float wave = bank + 0.10 * sin(clock * 1.3 + (g.x + g.y) * 2.2) + 0.05 * sin(clock * 2.1 + (g.x - g.y) * 5.0);
	c = mix(c, vec3(0.80, 0.93, 0.88), step(0.90, wave));
	c = mix(c, c * 1.18 + 0.02, step(0.66, wave) * (1.0 - step(0.90, wave)) * step(fract(wave * 5.0 - clock * 0.25), 0.42));
	ALBEDO = c;
}

void light() { DIFFUSE_LIGHT += ambient * 1.15 + clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * mix(0.55, 1.0, ATTENUATION) * LIGHT_COLOR; }
