// Shared by everything in the picture from a seat: the sun, the sky, the haze, lamps at night, and what things are made of.
global uniform float clock;
global uniform float night;
global uniform vec3 sun_dir;      // towards the sun, or the moon
global uniform vec3 sun_col;
global uniform vec3 sky_top;
global uniform vec3 sky_low;
global uniform vec4 air;          // how thick the haze is, how wet everything, how cloudy, how much light clouds take away
global uniform vec4 pupil;        // how wide the eye is open, 1: the sun comes in a second pass
global uniform vec4 near_box;     // the piece of land in the two pictures below: x, z, 1 / size, height of the ground
global uniform sampler2D near_light : filter_linear, repeat_disable; // what lamps, stalls and rides throw on the ground
global uniform sampler2D near_dark : filter_linear, repeat_disable;  // r: how open the sky is, g: where grass grows, b: how high the land is, a: 0 where a tunnel runs below
global uniform vec4 cabin;        // in a tunnel: what its lamps throw on us, and whether we are in one
global uniform sampler2DArray stuff : filter_linear_mipmap_anisotropic, repeat_enable; // how high each surface stands
global uniform sampler2DArray bumps : filter_linear_mipmap_anisotropic, repeat_enable; // and which way it leans
global uniform sampler2D noises : filter_linear_mipmap, repeat_enable; // r: clouds, g: patches, b: fine

// ---- from light to what a screen shows
// The engine turns every pass into colours of the screen before it adds them, and it takes what we hand over for such colours already. Light added that way is far too bright, and shade far too dark.
// So we do it here: the first pass shows all light but the sun's, the second one adds only what is then still missing.
vec3 screen(vec3 c) {
	c = max(c, vec3(0.0)) * pupil.x;
	c += (dot(c, vec3(0.25, 0.65, 0.10)) - c) * 0.05; // what is very bright loses some of its colour, as on film
	return c / (c + 0.2) * 1.02;
}
vec3 hand(vec3 v) { return v + 0.027 * exp2(v * -14.7); } // the engine's own way there and back is a little off in the dark
vec3 late(vec3 rest, vec3 was, vec3 sun) { return pow((max(screen(rest + sun) - was, vec3(0.0)) + 0.055) / 1.055, vec3(2.4)); }
#ifdef LIT
varying vec3 rest;             // all light from this place but the sun's
varying vec3 was;              // the same as a colour of the screen
varying vec3 through;          // the sun's light that gets here, as much of it as reaches our eye
#define EYE(light_, to_, sunny_) vec4 z_ = haze(to_); rest = mix(light_, z_.rgb, z_.a); through = sun_col * ((sunny_) * (1.0 - z_.a));
#define SHOW was = screen(rest); ALBEDO = vec3(0.0); SPECULAR = 0.0; EMISSION = hand(was);
#define SUNWARDS (VIEW_MATRIX * vec4(sun_dir, 0.0)).xyz
#endif

// Paint of the toy is brighter than anything outside. No white wall throws back all the light.
vec3 to_lin(vec3 c) { c = pow(c, vec3(2.45)); return c * (0.92 - 0.24 * dot(c, vec3(0.25, 0.65, 0.10))) + 0.005; }
// Dark skin throws back more light than dark paint, and has to show a face in the shade.
vec3 skin_of(vec3 c) { float l = dot(c, vec3(0.25, 0.65, 0.10)); return pow(c, vec3(mix(1.75, 2.30, smoothstep(0.25, 0.70, l)))) * (0.92 - 0.24 * l); }
// Grass and leaves have less green in them than one thinks.
vec3 turf(vec3 c) { return mix(dot(c, vec3(0.25, 0.65, 0.10)) * vec3(1.06, 1.0, 0.62), c, 0.66); }

vec3 sky_of(vec3 d) {
	float up = clamp(d.y, 0.0, 1.0), s = max(dot(d, sun_dir), 0.0);
	vec3 c = mix(sky_low, sky_top, 1.0 - exp2(-up * 4.2));
	return c + sun_col * (0.030 * pow(s, 5.0) + 0.09 * pow(s, 40.0)) * (1.0 - night * 0.8);
}
// Light from everywhere: blue from above, warm from the ground, and the lamps.
// dark: 1 for a place in a tunnel, where neither sun nor sky come.
vec3 fill_in(vec3 n, vec3 p, float open, out float dark) {
	vec3 above = mix(sky_low, sky_top, 0.42) * 0.74, below = (sky_low * 0.20 + sun_col * max(sun_dir.y, 0.0) * 0.13) * vec3(1.0, 0.98, 0.78);
	vec2 q = (p.xz - near_box.xy) * near_box.z;
	float high = max(p.y - near_box.w, 0.0);
	vec4 here = texture(near_dark, q);
	float shut = mix(here.r, 1.0, clamp(high * 0.55, 0.0, 1.0));
	dark = (1.0 - here.a) * smoothstep(0.05, 0.5, here.b * 127.5 - p.y);
	vec3 lamp = texture(near_light, q).rgb;
	lamp *= mix(vec3(max(lamp.r, max(lamp.g, lamp.b))), lamp, 0.5);
	lamp *= night * 2.0 / (1.0 + max(lamp.r, max(lamp.g, lamp.b))) * exp2(-high * 0.55) * (0.68 - 0.34 * n.y);
	return (mix(below, above, n.y * 0.5 + 0.5) * open * shut + lamp) * (1.0 - dark * 0.95);
}
vec3 fill(vec3 n, vec3 p, float open) { float dark; return fill_in(n, p, open, dark); }
// Clouds take some of the sun away, and wander.
float under_clouds(vec3 p) {
	vec2 q = (p.xz + sun_dir.xz / max(sun_dir.y, 0.2) * 40.0) * 0.0052 + clock * vec2(0.0016, 0.0007);
	return 1.0 - air.w * smoothstep(0.62 - air.z * 0.4, 0.86 - air.z * 0.3, texture(noises, q).r);
}
vec4 haze(vec3 to) { // to: from the eye to the place
	float d = length(to);
	vec3 way = to / max(d, 0.001);
	way.y = max(way.y, 0.0) * 0.6 + 0.015;
	return vec4(sky_of(normalize(way)), 1.0 - exp2(-max(d - 5.0, 0.0) * air.x));
}
// How a surface leans at this place, from the stored picture.
vec2 lean(vec3 at) { return (texture(bumps, at).rg * 2.0 - 1.0) * vec2(1.0, -1.0); }
// Tilts a normal by what lean says. Works out by itself how the picture lies on the surface.
vec3 bump(vec3 n, vec3 v, vec2 uv, vec2 b) {
	vec3 px = dFdx(v), py = dFdy(v);
	vec2 ux = dFdx(uv), uy = dFdy(uv);
	if (dot(ux, ux) + dot(uy, uy) < 1e-14) return n;
	vec3 a = cross(py, n), c = cross(n, px);
	vec3 t = a * ux.x + c * uy.x, k = a * ux.y + c * uy.y;
	float s = inversesqrt(max(max(dot(t, t), dot(k, k)), 1e-20)) * sign(dot(px, a));
	return normalize(n + (t * b.x + k * b.y) * s);
}
float shine(vec3 n, vec3 l, vec3 v, float rough) {
	vec3 h = normalize(l + v);
	float a = max(rough * rough, 0.004), q = clamp(dot(n, h), 0.0, 1.0), d = q * q * (a * a - 1.0) + 1.0, k = clamp(dot(l, h), 0.0, 1.0);
	return a * a / (3.14159 * d * d) * 0.25 / max(k * k * (rough + 0.5), 0.05);
}
// The colour of open land from far away: fields and woods. Under the real ground near us, and all there is behind it.
vec3 fields(vec2 p, vec3 one, vec3 two, vec3 edge) { // one kind of ground, and patches of another. edge: from, to, how much of it
	float a = texture(noises, p * 0.0061 + 0.31).g, b = texture(noises, p * 0.031).g, c = texture(noises, p * 0.17).b;
	return mix(one, two, smoothstep(edge.x, edge.y, a + (c - 0.5) * 0.05) * edge.z) * (0.80 + 0.28 * b + 0.18 * c);
}
