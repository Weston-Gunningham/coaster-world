// Everything built, as it looks from a seat. The same corners as solid.gdshader, but the pattern number now says what a thing is made of.
shader_type spatial;
render_mode cull_back, ambient_light_disabled, fog_disabled;
#define LIT
#include "real.gdshaderinc"
// how deep, how much the height shades the paint, how rough, how much of a metal
const vec4 KIND[32] = {
	vec4(0.05, 0.10, 0.34, 0.0), vec4(0.9, 0.80, 0.85, 0.0), vec4(0.7, 0.75, 0.62, 0.0), vec4(0.7, 0.75, 0.62, 0.0), vec4(0.9, 0.75, 0.70, 0.0), vec4(0.3, 0.25, 0.90, 0.0), vec4(0.3, 0.25, 0.90, 0.0), vec4(1.0, 1.15, 0.70, 0.0),
	vec4(1.0, 1.10, 0.75, 0.0), vec4(0.9, 0.85, 0.78, 0.0), vec4(1.0, 0.85, 0.88, 0.0), vec4(0.9, 0.75, 0.85, 0.0), vec4(0.6, 0.45, 0.22, 0.0), vec4(0.1, 0.15, 0.40, 0.0), vec4(0.8, 0.45, 0.36, 0.7), vec4(0.8, 0.45, 0.36, 0.6),
	vec4(0.8, 0.95, 0.55, 0.0), vec4(0.1, 0.15, 0.40, 0.0), vec4(1.0, 1.05, 0.95, 0.0), vec4(0.8, 0.45, 0.70, 0.0), vec4(1.0, 0.85, 0.75, 0.0), vec4(0.10, 0.10, 0.30, 0.85), vec4(1.0, 1.05, 0.90, 0.0), vec4(0.9, 0.80, 0.75, 0.0),
	vec4(0.9, 0.85, 0.85, 0.0), vec4(0.1, 0.15, 0.40, 0.0), vec4(0.1, 0.15, 0.40, 0.0), vec4(0.9, 0.80, 0.70, 0.2), vec4(0.5, 0.35, 0.12, 0.0), vec4(0.9, 0.20, 0.45, 0.0), vec4(0.5, 0.40, 0.92, 0.0), vec4(0.09, 0.04, 0.48, 0.0) };
varying vec3 paint;
varying float glow;
varying flat vec4 kind;
varying flat float which;
varying vec3 place;
varying float thin;
varying flat float inner;       // the wall of a tunnel
varying float deep;             // inside a car: how far below its edge, 0 to 1. Below 0: not inside one
varying vec3 aloft;            // and where its opening looks
varying vec3 gleam;            // the colour the sun has when it mirrors in this
varying vec3 body;             // and the colour it has otherwise

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	bool wire = UV2.y > 1.5;
	if (wire) VERTEX += NORMAL * step(PROJECTION_MATRIX[3][3], 0.5) * max(length(place - CAMERA_POSITION_WORLD) / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y) * 1.15 - (UV2.y - 2.0), 0.0); // thinner than a pixel it would fall to pieces
	else if (UV2.y > 0.0) {
		float s = sin(clock * 1.7 + place.x * 0.9 + place.z * 1.3) * 0.5 + sin(clock * 2.9 + place.x * 2.1) * 0.25;
		VERTEX += vec3(s, 0.0, s * 0.6) * UV2.y * 0.07;
	}
	paint = wire ? vec3(0.42, 0.44, 0.48) : (abs(UV2.x - 31.0) < 0.5 ? skin_of(COLOR.rgb) : to_lin(COLOR.rgb));
	glow = 1.0 - COLOR.a;
	inner = UV2.y < -0.5 ? 1.0 : 0.0;
	deep = UV2.y < -0.1 && UV2.y > -0.5 ? (-UV2.y - 0.15) / 0.30 : -1.0;
	aloft = MODEL_MATRIX[1].xyz;
	which = UV2.x;
	kind = KIND[int(which + 0.5) & 31];
}

float band(float x) { float w = fwidth(x) * 1.5; return smoothstep(0.5 - w, 0.5 + w, abs(fract(x) * 2.0 - 1.0)); }

// What the sun does here. thin_: it comes through.
vec3 struck(vec3 n, vec3 v, vec3 l, vec3 c, vec3 f0, float rough, float thin_) {
	float d = dot(n, l);
	return c * (mix(clamp(d, 0.0, 1.0), clamp(d * 0.6 + 0.4, 0.0, 1.0), thin_) + thin_ * thin_ * pow(clamp(dot(-l, v), 0.0, 1.0), 3.0) * 0.55) + f0 * shine(n, l, v, max(rough, 0.08)) * clamp(d, 0.0, 1.0);
}

void fragment() {
	int id = int(which + 0.5);
	float h = texture(stuff, vec3(UV, which)).r;
	vec2 b = lean(vec3(UV, which));
	vec3 n = bump(normalize(NORMAL), VERTEX, UV, b * kind.x);
	vec3 c = paint * mix(1.0, h * 1.9, kind.y);
	float rough = kind.z, metal = kind.w, wide = texture(noises, place.xz * 0.21 + place.y * 0.17).g;
	c *= 0.90 + 0.20 * wide;
	if (id == 5) c = mix(c, vec3(0.90, 0.86, 0.76), band(UV.x * 4.0 + 0.25));
	else if (id == 6) c = mix(c, vec3(0.90, 0.86, 0.76), band(UV.x * 2.0 + 0.25));
	else if (id == 13) c = mix(c, vec3(0.88, 0.84, 0.76), abs(band(UV.x * 2.0) - band(UV.y * 2.0)));
	else if (id == 17) { vec2 q = fract(UV * 2.0) - 0.5, r = fract(UV * 2.0 + 0.5) - 0.5; float d = min(length(q), length(r)), w = fwidth(UV.x) * 2.0; c = mix(c, vec3(0.90, 0.86, 0.78), smoothstep(0.21 + w, 0.21 - w, d)); }
	else if (id == 25) { vec2 q = abs(fract(UV * 2.0) - 0.5); float w = fwidth(UV.x) * 2.0; c = mix(c, vec3(0.90, 0.86, 0.78), smoothstep(0.44 - w, 0.44 + w, q.x + q.y)); }
	else if (id == 26) c = mix(c, vec3(0.022, 0.020, 0.030), band((UV.x + UV.y) * 2.0));
	else if (id == 24) { // water in a basin: it moves, and light plays in it
		float up = (INV_VIEW_MATRIX * vec4(normalize(NORMAL), 0.0)).y;
		vec2 q = abs(up) > 0.5 ? place.xz : vec2(UV.x, UV.y + clock * 1.2);
		vec2 w = lean(vec3(q * 0.50 + clock * vec2(0.045, 0.028), 39.0)) + lean(vec3(q.yx * 0.83 - clock * vec2(0.031, 0.052), 39.0));
		if (abs(up) > 0.5) n = normalize((VIEW_MATRIX * vec4(-w.x * 0.16, sign(up), -w.y * 0.16, 0.0)).xyz);
		q += w * 0.05;
		float net = 1.0 - abs(texture(noises, q * 0.62 + clock * vec2(0.022, 0.015)).g - texture(noises, q * 0.62 - clock * vec2(0.017, 0.024) + 0.4).g) * 5.5;
		c = min(paint, vec3(0.30, 0.62, 0.70)) * (0.80 + 0.70 * pow(clamp(net, 0.0, 1.0), 4.0));
		float foam = smoothstep(0.10, 0.75, paint.r) * step(0.3, paint.b); // where a wave is painted white it breaks
		foam = smoothstep(1.02 - foam, 1.22 - foam, texture(noises, q * 1.9 + w * 0.12).b * 0.55 + texture(noises, q * 5.3 - clock * 0.03).r * 0.55);
		c = mix(c * vec3(0.55, 0.92, 1.0), vec3(0.86, 0.92, 0.93), foam);
		rough = mix(0.07, 0.8, foam);
		h = 0.6;
	}
	vec3 lit = vec3(0.0);
	if (id == 19 && h < 0.2) { // a window: dark glass by day, a warm room by night
		c = vec3(0.02, 0.03, 0.045);
		rough = 0.05;
		lit = vec3(1.0, 0.62, 0.26) * (night * 1.6) * (0.6 + 0.8 * fract(sin(dot(floor(UV * 2.0), vec2(12.9, 78.2))) * 43758.5));
	}
	thin = id == 7 || id == 8 || id == 22 || id == 23 ? 1.0 : (id == 5 || id == 6 || id == 31 ? 0.5 : 0.0); // leaves, awnings, skin
	vec3 wn = (INV_VIEW_MATRIX * vec4(n, 0.0)).xyz, to = place - CAMERA_POSITION_WORLD, way = normalize(to);
	rough = mix(rough, rough * 0.45, air.y * clamp(wn.y + 0.3, 0.0, 1.0));
	vec3 wx = dFdx(NORMAL), wy = dFdy(NORMAL); // small round things far away do not glitter
	rough = sqrt(min(rough * rough + min((dot(wx, wx) + dot(wy, wy)) * 0.6, 0.35), 1.0));
	c *= 1.0 - air.y * 0.22 * (1.0 - metal);
	float open = mix(1.0, clamp(h * 1.7, 0.35, 1.0), clamp(kind.x, 0.0, 1.0) * 0.8);
	vec3 r = reflect(way, wn), f0 = mix(vec3(0.045), c, metal);
	vec3 mirror = mix(vec3(0.20, 0.22, 0.14) * (sky_low + sun_col * 0.35), sky_of(normalize(vec3(r.x, max(r.y, 0.0), r.z))), smoothstep(-0.15, 0.20, r.y));
	vec3 f = f0 + (max(vec3(1.0 - rough), f0) - f0) * pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 5.0);
	float dark;
	vec3 all = fill_in(wn, place, open, dark);
	float ours = cabin.a * (1.0 - inner) * smoothstep(0.55, 0.38, length(to)); // our hands are in the dark when we are
	if (ours > dark) {
		all *= (1.0 - ours * 0.95) / (1.0 - dark * 0.95);
		dark = ours;
	}
	if (inner > 0.5 && dark < 1.0) { all *= (1.0 - dark) * 0.12; dark = 1.0; }
	all += cabin.rgb * dark * cabin.a * exp2(-dot(to, to) * 0.9) * (1.0 - inner) * (0.75 + 0.25 * wn.y);
	body = c * (1.0 - metal);
	gleam = f0;
	NORMAL = n;
	ROUGHNESS = rough;
	float sunny = under_clouds(place) * (1.0 - dark);
	if (deep > -0.5) { // its walls are too thin for the shadows: what sun there is, comes in from above
		lit += body * sun_col * (sunny * clamp(dot(wn, sun_dir) + 0.15, 0.0, 1.0) * smoothstep(0.0, 0.7, dot(sun_dir, normalize(aloft))) * mix(0.75, 0.12, clamp(deep, 0.0, 1.0)));
		all *= mix(1.0, 0.55, clamp(deep, 0.0, 1.0));
		sunny = 0.0;
	}
	EYE(body * all + mirror * f * open * (1.0 - rough * 0.75) * (1.0 - dark * 0.92) + c * glow * mix(0.25 + night * 2.6, 1.25, dark) + lit, to, sunny)
	if (pupil.y < 0.5) rest += struck(n, VIEW, SUNWARDS, body, gleam, rough, thin) * through;
	SHOW
}

void light() {
	if (pupil.y > 0.5) SPECULAR_LIGHT += late(rest, was, struck(NORMAL, VIEW, LIGHT, body, gleam, ROUGHNESS, thin) * through * ATTENUATION);
}
