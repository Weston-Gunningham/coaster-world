// What a boat throws up when it hits the water: two walls of spray and single drops. Nothing is told about them but when and where it happened.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, skip_vertex_transform, fog_disabled;
#include "real.gdshaderinc"
uniform float age = 99.0;             // seconds since
uniform vec3 at;
uniform vec3 ahead = vec3(1.0, 0.0, 0.0); // which way the boat goes, and how fast
uniform float power = 1.0;
uniform float bow = 0.45;              // how far its nose is ahead
varying float seen;
varying vec3 light_;
varying flat float drop;
varying flat float lot;

float dice(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

void vertex() {
	float i = float(INSTANCE_ID) + 1.0, a = dice(i), b = dice(i + 0.31), c = dice(i + 0.57), born = dice(i + 0.83) * 0.85, t = age - born;
	drop = step(0.62, fract(i * 0.618034));
	lot = a * 7.0;
	float life = 0.75 + c * 0.95, u = clamp(t / life, 0.0, 1.0);
	vec3 way = normalize(vec3(ahead.x, 0.0, ahead.z) + vec3(0.0001)), side = vec3(way.z, 0.0, -way.x) * (a > 0.5 ? 1.0 : -1.0);
	vec3 v = side * (0.45 + 1.9 * b) + way * (length(ahead) * (0.66 + 0.42 * c)) + vec3(0.0, 1.2 + 2.9 * fract(a * 9.7), 0.0);
	v *= power * mix(0.8, 1.15, drop);
	vec3 p = at + ahead * born * 0.92 + way * (bow + 0.12 * b) + side * 0.24 + v * t * (1.0 - 0.22 * u) - vec3(0.0, 2.7, 0.0) * t * t;
	float size = drop > 0.5 ? 0.014 + 0.024 * b : mix(0.16, 0.62, sqrt(u)) * power;
	vec3 w = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	seen = t > 0.0 && t < life ? smoothstep(0.0, 0.05, t) * (1.0 - u * u) * smoothstep(0.12, 0.40, -w.z) : 0.0;
	light_ = fill(vec3(0.0, 1.0, 0.0), p, 1.0) + sun_col * 0.34;
	VERTEX = seen > 0.0 ? w + vec3(VERTEX.x, (VERTEX.y - 0.5) * mix(1.0, 1.8, drop), 0.0) * size : vec3(0.0, 0.0, 10.0);
}
void fragment() {
	float d = length(UV * 2.0 - 1.0), n = texture(noises, UV * 0.31 + lot).b;
	float soft = drop > 0.5 ? smoothstep(1.0, 0.55, d) * 0.9 : smoothstep(1.0, 0.10, d + (n - 0.5) * 1.3) * 0.80;
	ALBEDO = hand(screen(vec3(0.88, 0.94, 0.97) * light_));
	ALPHA = seen * soft;
}
