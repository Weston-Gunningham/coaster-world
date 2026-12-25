// The land. UV: this tile's soil and the one creeping in from next door, UV2.y: how far it has crept. UV2.x: 1 for a cut side, then COLOR.r is the depth below the turf.
// COLOR.a: 1 on land the park owns.
shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled, ambient_light_disabled;
#include "common.gdshaderinc"
global uniform sampler2D grounds : filter_nearest, repeat_enable;
global uniform float grid;
global uniform float xray;
uniform vec3 layer[4];
uniform vec3 lip;
uniform vec3 soils[8];
const float LOOK[8] = { 0.0, 1.0, 2.0, 2.0, 3.0, 0.0, 2.0, 2.0 };
varying float mine;
varying flat float cut;
varying flat vec2 soil;
varying float creep;
varying float under;

void vertex() {
	under = COLOR.r * 40.0;
	mine = COLOR.a;
	cut = UV2.x;
	soil = UV;
	creep = UV2.y;
	world_pos = VERTEX + NODE_POSITION_WORLD;
	ambient = sky_light(NORMAL);
}

float ground_tex(vec2 p, float id) {
	ivec2 o = ivec2(int(id) % 2, int(id) / 2) * 128;
	ivec2 q = ivec2(floor(p * 32.0));
	return texelFetch(grounds, o + ivec2(q.x & 127, q.y & 127), 0).r * 2.0;
}

float dice(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	vec3 c;
	vec2 g = world_pos.xz;
	if (xray > 0.5) {
		ivec2 q = ivec2(FRAGCOORD.xy);
		vec2 e = abs(fract(g + 0.5) - 0.5);
		if (((q.x + q.y) & 1) == 0 || (min(e.x, e.y) > 0.04 && ((q.x & 3) != 0 || (q.y & 3) != 1))) discard;
	}
	if (cut < 0.5) {
		float far = clamp(max(fwidth(g.x), fwidth(g.y)) * 32.0 - 1.5, 0.0, 1.0);
		vec2 cg = g * 2.6, ci = floor(cg), cf = fract(cg); cf = cf * cf * (3.0 - 2.0 * cf);
		float soft = mix(mix(dice(ci), dice(ci + vec2(1.0, 0.0)), cf.x), mix(dice(ci + vec2(0.0, 1.0)), dice(ci + 1.0), cf.x), cf.y);
		float pick = soft * 0.62 + dice(floor(g * 20.0)) * 0.30 + 0.04 < creep ? soil.y : soil.x;
		float t = ground_tex(g, LOOK[int(pick + 0.5)]);
		c = to_lin(soils[int(pick + 0.5)]) * mix(t * t, 1.0, far * 0.85);
		float broad = ground_tex(g * 0.043 + 0.31, 0.0);
		c *= 0.86 + 0.14 * broad * broad;
		vec2 d = abs(fract(g + 0.5) - 0.5);
		vec2 w = fwidth(g) * 0.75;
		float line = max(1.0 - smoothstep(0.0, w.x, d.x), 1.0 - smoothstep(0.0, w.y, d.y));
		float odd = mod(floor(g.x) + floor(g.y), 2.0);
		c *= 1.0 - odd * mine * (0.035 + grid * 0.05);
		c = mix(c, c * 1.55 + 0.03, line * grid * mine * 0.55);
	} else if (soil.x > 0.5) {
		// bare rock: big blocks, one course shifted against the next, cracked, and snow or a pale rim on top
		float along = g.x + g.y;
		float row = floor(world_pos.y * 1.25 + sin(along * 0.9) * 0.3);
		float shift = along * 0.95 + dice(vec2(row, 7.0)) * 3.0;
		float one = dice(vec2(floor(shift), row));
		vec2 f = vec2(fract(shift), fract(world_pos.y * 1.25 + sin(along * 0.9) * 0.3));
		c = to_lin(soils[3]) * mix(0.72, 1.12, one);
		c *= f.y < 0.10 || f.x < 0.07 ? 0.58 : (f.y > 0.86 ? 1.18 : 1.0);
		float s = dice(floor(vec2(along * 9.0, world_pos.y * 13.0)));
		c *= s > 0.92 ? 1.2 : (s < 0.08 ? 0.78 : 1.0);
		c = mix(c, soil.y > 0.5 ? to_lin(soils[4]) : c * 1.35, step(under, (soil.y > 0.5 ? 0.16 : 0.07) + 0.09 * dice(vec2(floor(along * 6.0), 3.0))));
		c *= mix(0.72, 1.0, mine);
	} else {
		// layers of earth, a little wavy, each course ruled off with a dark joint
		float along = g.x + g.y;
		float y = world_pos.y * 2.0 + sin(along * 1.3) * 0.12 + sin(along * 3.1 + 1.0) * 0.05;
		float n = floor(y);
		float f = y - n;
		c = to_lin(layer[int(mod(n, 4.0))]);
		c *= f < 0.12 ? 0.62 : (f > 0.86 ? 1.14 : 1.0);
		float s = fract(sin(floor(along * 8.0) * 12.99 + floor(world_pos.y * 12.0) * 78.23) * 43758.5);
		c *= s > 0.93 ? 1.22 : (s < 0.06 ? 0.78 : 1.0);
		c = mix(c, to_lin(lip), step(under, 0.09 + 0.05 * step(0.5, fract(along * 4.0))));
		c *= mix(0.72, 1.0, mine);
	}
	// land that is still for sale sits under a cool haze
	float grey = dot(c, vec3(0.3, 0.55, 0.15));
	c = mix(mix(vec3(grey), c, 0.80) * vec3(0.93, 0.94, 1.0), c, mine);
	ALBEDO = c;
}

void light() { DIFFUSE_LIGHT += ambient + clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * LIGHT_COLOR; }
