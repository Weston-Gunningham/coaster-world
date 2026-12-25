// Plants from a seat. UV2.x below 16: a picture with see-through places from art/leaves.pic, above: a surface as in solid.gdshader. UV2.y: how much it sways. COLOR.a: how much light gets there.
shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, fog_disabled;
#define LIT
#include "real.gdshaderinc"
uniform sampler2D leaves : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 eye;
uniform float edge = 22.0;     // here the ones with leaves give way to the simple ones
uniform float side = 1.0;      // 1 this is one with leaves, -1 a simple one
varying vec3 paint;
varying float shade;
varying flat float which;
varying vec3 way;
varying vec3 place;
varying vec3 body;
varying float thin;
varying flat float shown;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float far = distance(root, eye), odd = fract(sin(dot(root.xz, vec2(12.9898, 78.233))) * 43758.5453);
	shown = side > 0.0 ? smoothstep(edge, edge - 1.6, far) : smoothstep(edge - 1.6, edge, far);
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float gust = sin(clock * 1.3 + root.x * 0.35 + root.z * 0.22) * 0.5 + sin(clock * 2.7 + root.x * 1.9) * 0.25, flutter = sin(clock * 6.0 + place.x * 9.0 + place.z * 7.0) * 0.12;
	place += vec3(gust + flutter, flutter * 0.4, gust * 0.6) * UV2.y * 0.045;
	VERTEX = shown > 0.001 ? (inverse(MODEL_MATRIX) * vec4(place, 1.0)).xyz : vec3(0.0);
	way = normalize((VIEW_MATRIX * vec4(mat3(MODEL_MATRIX) * NORMAL, 0.0)).xyz);
	which = UV2.x;
	paint = mix(to_lin(COLOR.rgb), turf(to_lin(COLOR.rgb)), step(COLOR.r, COLOR.g) * step(COLOR.b, COLOR.g) * 0.7) * mix(vec3(0.80, 0.86, 0.80), vec3(1.22, 1.10, 0.90), odd) * (which < 15.5 ? 0.92 : (side > 0.0 ? 1.0 : 0.56));
	shade = COLOR.a;
}

vec3 struck(vec3 n, vec3 v, vec3 l, vec3 c, float thin_) {
	float d = dot(n, l);
	return c * (mix(clamp(d, 0.0, 1.0), clamp(d * 0.62 + 0.38, 0.0, 1.0), thin_) + vec3(1.1, 1.15, 0.45) * thin_ * pow(clamp(dot(-l, v), 0.0, 1.0), 3.0) * 0.6) + 0.03 * shine(n, l, v, 0.62) * clamp(d, 0.0, 1.0); // the sun shines through leaves
}

void fragment() {
	if (shown < 0.999 && fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715)))) > shown) discard;
	vec3 n = normalize(way), c = paint;
	float h, open;
	if (which < 15.5) {
		vec4 t = texture(leaves, UV);
		vec2 q = UV * vec2(textureSize(leaves, 0)), x = dFdx(q), y = dFdy(q);
		float blur = max(0.5 * log2(max(dot(x, x), dot(y, y))), 0.0); // far away half see-through is all there
		if (t.a * (1.0 + blur * 0.30) < 0.5) discard;
		h = t.r;
		c *= mix(0.35, 1.35, h);
		thin = 1.0;
		open = shade * mix(0.6, 1.0, h);
		n = normalize(n + vec3(h - 0.5, 0.0, 0.0) * 0.5);
	} else {
		vec3 u = vec3(UV, which - 16.0);
		h = texture(stuff, u).r;
		if (FRONT_FACING) n = bump(n, VERTEX, UV, lean(u));
		c *= mix(1.0, h * 1.9, 0.85);
		thin = which < 24.5 && which > 22.5 ? 0.8 : 0.0;
		open = shade * clamp(h * 1.7, 0.35, 1.0);
	}
	vec3 wn = (INV_VIEW_MATRIX * vec4(n, 0.0)).xyz, to = place - CAMERA_POSITION_WORLD;
	c *= 1.0 - air.y * 0.15;
	body = c;
	NORMAL = n;
	vec3 all = c * (thin > 0.5 ? fill(normalize(wn + vec3(0.0, 0.85, 0.0)), place, max(open, 0.42)) * vec3(1.08, 1.16, 0.92) : fill(wn, place, open)) * 1.05; // light comes through from above
	EYE(all, to, under_clouds(place) * mix(0.45, 1.0, shade))
	if (pupil.y < 0.5) rest += struck(n, VIEW, SUNWARDS, body, thin) * through;
	SHOW
}

void light() {
	if (pupil.y > 0.5) SPECULAR_LIGHT += late(rest, was, struck(NORMAL, VIEW, LIGHT, body, thin) * through * mix(ATTENUATION, 1.0, thin * 0.16));
}
