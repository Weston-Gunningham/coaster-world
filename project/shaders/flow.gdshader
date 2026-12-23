// Water running along a flume, slide or river. UV.x: distance along it in tiles, UV.y: across, 0 to 1. COLOR.r: how rough it is, COLOR.g: how fast.
shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled, ambient_light_disabled;
#include "common.gdshaderinc"
uniform vec3 shallow = vec3(0.25, 0.70, 0.76);
uniform vec3 foam = vec3(0.90, 0.98, 0.97);
varying vec2 run;

float dice(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	run = COLOR.rg;
	paint = to_lin(shallow); glow = 0.0; pattern = 0.0;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	ambient = sky_light(vec3(0.0, 1.0, 0.0));
}
void fragment() {
	float t = clock * (0.6 + run.y * 3.0);
	vec2 q = vec2(floor((UV.x - t) * 9.0) / 9.0, floor(UV.y * 12.0));
	float streak = dice(vec2(floor((UV.x - t * (0.8 + dice(vec2(q.y, 3.0)) * 0.5)) * 3.0), q.y));
	float spot = dice(vec2(q.x * 9.0, q.y));
	float f = step(0.90 - run.x * 0.30, streak) + step(0.97 - run.x * 0.35, spot);
	float side = step(0.86, abs(UV.y * 2.0 - 1.0));
	vec3 c = paint * (0.86 + 0.20 * step(0.5, fract((UV.x - t) * 1.5 + sin(UV.y * 6.0) * 0.2)));
	ALBEDO = mix(c, to_lin(foam), clamp(f * (0.55 + run.x * 0.4) + side * 0.35, 0.0, 1.0));
}
void light() { DIFFUSE_LIGHT += ambient * 1.1 + clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * LIGHT_COLOR; }
