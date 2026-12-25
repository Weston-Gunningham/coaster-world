// Water that runs along a flume, slide or river, from a seat. UV.x: along it in tiles, UV.y: across, 0 to 1. COLOR.r: how rough, COLOR.g: how fast.
shader_type spatial;
render_mode cull_back, ambient_light_disabled, depth_draw_opaque, fog_disabled;
#define LIT
#include "real.gdshaderinc"
uniform vec3 shallow = vec3(0.25, 0.70, 0.76);
varying vec2 run;
varying vec3 place;
varying vec3 body;

void vertex() { run = COLOR.rg; place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

vec3 struck(vec3 n, vec3 v, vec3 l, vec3 c, float rough) { return (c + 0.05 * min(shine(n, l, v, rough), 40.0)) * clamp(dot(n, l), 0.0, 1.0); }

void fragment() {
	float t = clock * (0.5 + run.y * 2.6);
	vec2 q = vec2(UV.x - t, UV.y * 0.7), z = vec2(UV.x * 0.55 - t * 0.72, UV.y * 0.9 + 0.3);
	vec2 b = texture(bumps, vec3(q * vec2(0.55, 1.0), 39.0)).rg + texture(bumps, vec3(z * vec2(1.3, 1.6), 39.0)).rg - 1.0;
	float fine = texture(noises, q * vec2(0.9, 1.7)).b, wide = texture(noises, z * vec2(0.5, 1.1)).g, side = abs(UV.y * 2.0 - 1.0);
	float foam = smoothstep(0.80 - run.x * 0.36, 1.02 - run.x * 0.30, fine * 0.62 + wide * 0.5 + run.x * 0.12 + smoothstep(0.72, 1.0, side) * 0.22);
	vec3 n = bump(normalize(NORMAL), VERTEX, UV, b * (0.35 + run.x * 0.5) * (1.0 - foam * 0.6)), wn = (INV_VIEW_MATRIX * vec4(n, 0.0)).xyz;
	vec3 to = place - CAMERA_POSITION_WORLD, way = normalize(to), r = reflect(way, wn);
	float f = 0.03 + 0.97 * pow(1.0 - clamp(dot(-way, wn), 0.0, 1.0), 5.0);
	vec3 c = mix(to_lin(shallow) * 0.55, vec3(0.86, 0.92, 0.93), foam);
	float dark;
	vec3 all = fill_in(wn, place, 1.0, dark);
	all += cabin.rgb * cabin.a * dark * exp2(-dot(to, to) * 0.4);
	body = c * (1.0 - f);
	NORMAL = n;
	ROUGHNESS = mix(0.12, 0.7, foam);
	ALPHA = clamp(0.62 + foam * 0.4 + f * 0.6, 0.0, 1.0);
	EYE(body * all + sky_of(normalize(vec3(r.x, abs(r.y), r.z))) * f * (1.0 - foam * 0.8) * (1.0 - dark * 0.92), to, under_clouds(place) * (1.0 - dark))
	if (pupil.y < 0.5) rest += struck(n, VIEW, SUNWARDS, body, ROUGHNESS) * through;
	SHOW
}
void light() {
	if (pupil.y > 0.5) SPECULAR_LIGHT += late(rest, was, struck(NORMAL, VIEW, LIGHT, body, ROUGHNESS) * through * ATTENUATION);
}
