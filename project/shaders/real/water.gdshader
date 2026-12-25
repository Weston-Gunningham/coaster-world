// Lakes from a seat: waves, the sky in them, and the bed where it is shallow.
shader_type spatial;
render_mode cull_back, ambient_light_disabled, depth_draw_opaque, fog_disabled;
#define LIT
#include "real.gdshaderinc"
uniform vec3 shallow;
uniform vec3 deep;
varying float bank;
varying float depth;
varying vec3 place;
varying vec3 water;

void vertex() { bank = COLOR.r; depth = COLOR.g; place = VERTEX + NODE_POSITION_WORLD; }

vec3 struck(vec3 n, vec3 v, vec3 l, vec3 c, float shade) { return (c * mix(0.35, 1.0, shade) + 0.05 * min(shine(n, l, v, 0.09), 60.0) * shade) * clamp(dot(n, l), 0.0, 1.0); }

void fragment() {
	vec2 g = place.xz;
	vec3 to = place - CAMERA_POSITION_WORLD, way = normalize(to);
	vec2 b = texture(bumps, vec3(g * 0.16 + clock * vec2(0.012, 0.008), 39.0)).rg + texture(bumps, vec3(g.yx * 0.29 - clock * vec2(0.017, 0.013), 39.0)).rg + texture(bumps, vec3(g * 0.71 + clock * vec2(-0.03, 0.026), 39.0)).rg - 1.5;
	vec3 n = normalize(vec3(b.x * 0.34, 1.0, b.y * 0.34) * vec3(1.0, 1.0, 1.0));
	vec3 r = reflect(way, n);
	r.y = abs(r.y);
	float f = 0.03 + 0.97 * pow(1.0 - clamp(dot(-way, n), 0.0, 1.0), 5.0);
	// what stands around the lake mirrors as a dark, soft line
	vec3 mirror = mix(vec3(0.05, 0.09, 0.05) * (sky_low + sun_col * 0.3), sky_of(normalize(r)), smoothstep(-0.02, 0.14, r.y + (texture(noises, r.xz * 0.6).g - 0.5) * 0.12));
	vec3 body = mix(to_lin(shallow) * 0.62, to_lin(deep) * 0.42, smoothstep(0.02, 0.55, depth));
	vec3 up = fill(vec3(0.0, 1.0, 0.0), place, 1.0);
	float edge = bank + 0.10 * sin(clock * 1.1 + (g.x + g.y) * 1.7) + (texture(noises, g * 0.4 + clock * 0.01).b - 0.5) * 0.35;
	float foam = smoothstep(0.88, 1.02, edge) * smoothstep(0.35, 0.65, texture(stuff, vec3(g * 0.9 + clock * 0.02, 20.0)).r + 0.15) * 0.85;
	water = mix(body, vec3(0.80, 0.86, 0.86), foam) * (1.0 - f);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALPHA = clamp(0.55 + depth * 1.6 + f + foam - max(bank - 0.7, 0.0) * 0.5, 0.0, 1.0);
	EYE(water * up + mirror * f * (1.0 - foam), to, under_clouds(place))
	if (pupil.y < 0.5) rest += struck(NORMAL, VIEW, SUNWARDS, water, 1.0) * through;
	SHOW
}
void light() {
	if (pupil.y > 0.5) SPECULAR_LIGHT += late(rest, was, struck(NORMAL, VIEW, LIGHT, water, ATTENUATION) * through);
}
