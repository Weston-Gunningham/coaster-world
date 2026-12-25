// Blades of grass and flowers round us. Nobody places them: the graphics chip works out from the number of each tuft where it stands, and near_dark knows where grass grows.
shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, skip_vertex_transform, fog_disabled;
#define LIT
#include "real.gdshaderinc"
uniform sampler2D leaves : filter_linear_mipmap, repeat_disable;
uniform vec3 eye;
uniform float gap = 0.3;       // from tuft to tuft
uniform int wide = 80;         // so many in a row
uniform float edge = 12.0;     // how far one sees them
uniform vec3 grass;
uniform vec3 lush;
varying vec3 paint;
varying vec3 place;
varying vec3 body;
varying float up;
varying flat float flower;

float dice(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	vec2 c = floor(eye.xz / gap) + vec2(float(INSTANCE_ID % wide), float(INSTANCE_ID / wide)) - float(wide / 2);
	float r = dice(c), s = dice(c + 17.0), t = dice(c + 41.0);
	vec2 at = (c + 0.1 + 0.8 * vec2(r, s)) * gap;
	ivec2 q = ivec2(floor(at - near_box.xy));
	vec4 m = q.x >= 0 && q.y >= 0 && q.x < 128 && q.y < 128 ? texelFetch(near_dark, q, 0) : vec4(1.0, 0.0, 0.0, 0.0);
	float far = distance(at, eye.xz), wild = smoothstep(0.7, 0.9, m.g), sort = m.g * 255.0;
	bool fat = abs(sort - 160.0) < 3.0 || abs(sort - 245.0) < 3.0; // on the lush ground
	flower = t > 0.975 - wild * 0.03 ? 1.0 : 0.0;
	float over = eye.y - m.b * 127.5, down = over / max(length(vec2(over, far)), 0.01); // from right above one would see crosses
	float size = m.g > 0.3 ? smoothstep(edge, edge * 0.5, far) * (0.70 + 0.6 * t) * (1.0 - smoothstep(0.62, 0.88, down)) : 0.0;
	vec3 most = mix(vec3(0.052, 0.036, 0.052), vec3(0.120, 0.085, 0.120), wild * smoothstep(0.35, 0.7, texture(noises, at * 0.09).g)); // a lawn, or a meadow
	float a = r * 6.2831853, h = VERTEX.y;
	vec3 p = vec3(VERTEX.x * cos(a) - VERTEX.z * sin(a), h, VERTEX.x * sin(a) + VERTEX.z * cos(a)) * (most + vec3(0.0, 0.035 * flower, 0.0)) * size;
	float gust = sin(clock * 1.6 + at.x * 0.5 + at.y * 0.3) * 0.5 + sin(clock * 3.7 + at.x * 2.3) * 0.3;
	p.xz += vec2(1.0, 0.6) * gust * h * h * 0.30 * most.y * size;
	place = size > 0.02 ? vec3(at.x, m.b * 127.5 - 0.008, at.y) + p : vec3(0.0, -900.0, 0.0);
	VERTEX = (VIEW_MATRIX * vec4(place, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	UV.x += flower * 0.25;
	up = h;
	vec3 petal = s > 0.66 ? vec3(0.92, 0.88, 0.80) : (s > 0.33 ? vec3(0.95, 0.66, 0.10) : vec3(0.72, 0.25, 0.55));
	vec3 below = turf(fat ? mix(to_lin(lush), to_lin(grass), 0.35) : to_lin(grass)); // the lawn it stands in, as ground.gdshader paints it
	below = mix(below, below * vec3(1.22, 1.02, 0.66), smoothstep(0.4, 0.8, texture(noises, at * 0.11 + 0.2).g) * 0.6) * 0.82;
	below *= (1.0 + (smoothstep(-0.35, 0.35, sin((at.x + at.y) * 1.48)) - 0.5) * 0.15 * (1.0 - wild)) * (0.84 + 0.30 * texture(noises, at * 0.045).g);
	paint = below * mix(vec3(0.94, 0.98, 0.94), vec3(1.20, 1.10, 0.86), t);
	paint = mix(paint, petal, flower * step(0.5, h) * 0.85);
}

vec3 struck(vec3 n, vec3 v, vec3 l, vec3 c, float high) { return c * ((0.25 + 0.75 * clamp(dot(n, l), 0.0, 1.0)) * mix(0.75, 1.0, high) + vec3(1.1, 1.15, 0.45) * pow(clamp(dot(-l, v), 0.0, 1.0), 3.0) * 0.5 * high); }

void fragment() {
	vec4 t = texture(leaves, UV);
	if (t.a < 0.42) discard;
	vec3 c = paint * mix(0.88, 1.28, up) * mix(0.75, 1.15, t.r), to = place - CAMERA_POSITION_WORLD;
	body = c;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz); // the engine turns it round for the backs
	EYE(c * fill(vec3(0.0, 1.0, 0.0), place, mix(0.70, 1.0, up)), to, under_clouds(place))
	if (pupil.y < 0.5) rest += struck(NORMAL, VIEW, SUNWARDS, body, up) * through;
	SHOW
}
void light() {
	if (pupil.y > 0.5) SPECULAR_LIGHT += late(rest, was, struck(NORMAL, VIEW, LIGHT, body, up) * through * ATTENUATION);
}
