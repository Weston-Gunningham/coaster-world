// The land from a seat: blades of grass, sand, earth, rock and snow that grow into each other. The same corners as ground.gdshader.
shader_type spatial;
render_mode cull_back, ambient_light_disabled, fog_disabled;
#define LIT
#include "real.gdshaderinc"
uniform vec3 layer[4];
uniform vec3 lip;
uniform vec3 soils[8];
const float LOOK[8] = { 32.0, 33.0, 34.0, 35.0, 36.0, 37.0, 11.0, 12.0 };
const float SIZE[8] = { 1.90, 0.55, 0.50, 0.36, 0.30, 1.55, 1.0, 1.0 };
const float DEEP[8] = { 1.0, 0.8, 1.0, 1.0, 0.7, 1.0, 0.8, 0.5 };
varying float mine;
varying flat float cut;
varying flat vec2 soil;
varying float creep;
varying float under;
varying vec3 place;
varying vec3 gleam;
varying vec3 body;

void vertex() {
	under = COLOR.r * 40.0;
	mine = COLOR.a;
	cut = UV2.x;
	soil = UV;
	creep = UV2.y;
	place = VERTEX + NODE_POSITION_WORLD;
}

float dice(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

vec3 struck(vec3 n, vec3 v, vec3 l, vec3 c, vec3 f0, float rough) { return (c + f0 * min(shine(n, l, v, rough), 9.0)) * clamp(dot(n, l), 0.0, 1.0); }

void fragment() {
	vec2 g = place.xz, slope;
	vec3 c, to = place - CAMERA_POSITION_WORLD;
	float open = 1.0, rough = 0.92, h;
	if (cut < 0.5) {
		int a = int(soil.x + 0.5), b = int(soil.y + 0.5);
		vec2 x = dFdx(g), y = dFdy(g);
		float fine = texture(noises, g * 0.31).b, wide = texture(noises, g * 0.045).g;
		vec3 ua = vec3(g * SIZE[a], LOOK[a]);
		h = textureGrad(stuff, ua, x * SIZE[a], y * SIZE[a]).r;
		slope = (textureGrad(bumps, ua, x * SIZE[a], y * SIZE[a]).rg * 2.0 - 1.0) * vec2(1.0, -1.0) * DEEP[a];
		vec3 other = vec3(vec2(g.y, -g.x) * SIZE[a] * 0.37 + 0.4, LOOK[a]); // the same again, bigger and turned, so that nobody sees it repeat
		h = mix(h, textureGrad(stuff, other, x * SIZE[a] * 0.37, y * SIZE[a] * 0.37).r, 0.22);
		c = to_lin(soils[a]);
		int top = a;
		if (creep > 0.003 && b != a) {
			vec3 ub = vec3(g * SIZE[b], LOOK[b]);
			float hb = textureGrad(stuff, ub, x * SIZE[b], y * SIZE[b]).r;
			bool both = (a == 0 || a == 5) && (b == 0 || b == 5); // from one lawn to the next there is no edge
			float k = smoothstep(both ? 0.10 : 0.42, both ? 0.90 : 0.58, creep * 1.25 + (hb - h) * 0.35 + (fine - 0.5) * 0.9 + (wide - 0.5) * 0.5 - 0.08);
			slope = mix(slope, (textureGrad(bumps, ub, x * SIZE[b], y * SIZE[b]).rg * 2.0 - 1.0) * vec2(1.0, -1.0) * DEEP[b], k);
			h = mix(h, hb, k);
			c = mix(c, to_lin(soils[b]), k);
			if (k > 0.5) top = b;
		}
		bool green = top == 0 || top == 5;
		if (green) {
			c = turf(mix(c, to_lin(soils[0]), 0.35));
			c = mix(c, c * vec3(1.22, 1.02, 0.66), smoothstep(0.4, 0.8, texture(noises, g * 0.11 + 0.2).g) * 0.6) * 0.82; // drier here and there
			float mown = smoothstep(-0.35, 0.35, sin((g.x + g.y) * 1.48)); // the gardeners go up and down
			c *= 1.0 + (mown - 0.5) * 0.15 * mine;
			c *= mix(mix(0.42, 1.42, h), 0.92, smoothstep(10.0, 50.0, length(to)));
			vec2 q = g * 7.0, i = floor(q); float r = dice(i); // small flowers
			if (r > (mine > 0.5 ? 0.985 : 0.955) && wide > 0.42) { vec2 o = fract(q) - 0.5 - (vec2(dice(i + 3.0), dice(i + 7.0)) - 0.5) * 0.5; float d = length(o) / max(fwidth(q.x) * 0.7, 0.10); vec3 petal = fract(r * 977.0) > 0.6 ? vec3(0.95, 0.72, 0.12) : vec3(0.92, 0.90, 0.88); c = mix(c, petal, smoothstep(1.0, 0.55, d) * clamp(0.13 / max(fwidth(q.x), 0.001), 0.0, 1.0)); }
			open = mix(0.55, 1.0, h);
		} else {
			c *= mix(0.60, 1.25, h) * 0.92;
			open = mix(0.7, 1.0, h);
			if (top >= 6) rough = 0.6;
			if (top == 4) rough = 0.55;
		}
		c *= 0.84 + 0.30 * wide;
		c = mix(dot(c, vec3(0.3, 0.55, 0.15)) * vec3(0.92, 1.0, 0.9), c, mix(0.90, 1.0, mine));
	} else {
		// bare rock, or layers of earth
		vec2 q = vec2(g.x + g.y, -place.y);
		vec3 u = vec3(q * 0.42, soil.x > 0.5 ? 35.0 : 34.0);
		h = texture(stuff, u).r;
		slope = lean(u) * 1.2;
		if (soil.x > 0.5) c = to_lin(soils[3]) * mix(0.45, 1.35, h);
		else { float y = place.y * 1.6 + sin(q.x * 1.3) * 0.12 + (texture(noises, q * 0.2).g - 0.5) * 0.7, n = floor(y), f = y - n; c = mix(to_lin(layer[int(mod(n, 4.0))]), to_lin(layer[int(mod(n + 1.0, 4.0))]), smoothstep(0.75, 1.0, f)) * mix(0.55, 1.25, h); }
		float rim = (soil.y > 0.5 ? 0.20 : 0.09) + 0.10 * texture(noises, vec2(q.x * 0.6, 0.3)).b;
		c = mix(c, soil.y > 0.5 ? to_lin(soils[4]) : (soil.x > 0.5 ? c * 1.3 : to_lin(lip) * 0.75), smoothstep(rim + 0.03, rim - 0.03, under));
		open = mix(0.55, 1.0, h);
	}
	vec3 n = bump(normalize(NORMAL), VERTEX, cut < 0.5 ? g : vec2(g.x + g.y, -place.y), slope * clamp(9.0 / length(to), 0.15, 1.0));
	vec3 wn = (INV_VIEW_MATRIX * vec4(n, 0.0)).xyz;
	rough = mix(rough, 0.35, air.y * 0.8);
	c *= 1.0 - air.y * 0.25;
	body = c;
	gleam = vec3(cut < 0.5 ? mix(0.012, 0.04, step(0.5, 1.0 - step(0.8, rough))) : 0.03) * clamp(14.0 / length(to), 0.25, 1.0) * (1.0 - night * 0.7);
	NORMAL = n;
	ROUGHNESS = rough;
	EYE(c * fill(wn, place, open) + sky_of(reflect(normalize(to), wn)) * air.y * 0.05, to, under_clouds(place))
	if (pupil.y < 0.5) rest += struck(n, VIEW, SUNWARDS, body, gleam, rough) * through;
	SHOW
}

void light() {
	if (pupil.y > 0.5) SPECULAR_LIGHT += late(rest, was, struck(NORMAL, VIEW, LIGHT, body, gleam, ROUGHNESS) * through * ATTENUATION);
}
