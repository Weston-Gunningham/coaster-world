// Clouds, the sun, stars, hills or mountains at the edge of the world, and the land that nobody has built yet.
uniform vec3 grass = vec3(0.2, 0.4, 0.1);
uniform vec3 lush = vec3(0.1, 0.3, 0.1);
uniform vec3 stone = vec3(0.4, 0.4, 0.45);
uniform vec3 plain = vec3(0.2, 0.4, 0.1);    // the land beyond what is built, and patches of another kind in it
uniform vec3 patches = vec3(0.1, 0.3, 0.1);
uniform vec3 patch_edge = vec3(0.34, 0.68, 0.6);
uniform float woods = 1.0;
uniform float mist = 1.0;        // how pale the hills are
uniform float fire = 0.0;        // 1 one of the mountains burns
uniform float peaks = 0.10;      // how high the hills are
uniform float sharp = 0.0;       // 0 soft hills, 1 bare mountains
uniform float flat_top = 0.0;    // 1 table mountains
uniform float snow = 2.0;        // from this part of their height on they are white
uniform float last = 300.0;      // how far away it is drawn
uniform float sea = 0.0;         // 1 water as far as one can see
varying vec3 way;

void vertex() {
	vec4 end = PROJECTION_MATRIX * vec4(0.0, 0.0, -last, 1.0);
	POSITION = vec4(VERTEX.xy, end.z / end.w, 1.0);
	way = (INV_VIEW_MATRIX * vec4(VERTEX.x / PROJECTION_MATRIX[0][0], VERTEX.y / PROJECTION_MATRIX[1][1], -1.0, 0.0)).xyz;
}

float dice(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float roll(float i, float k) { return fract(sin(i * 127.1 + k * 311.7) * 43758.5453); }

// One row of hills in front of what is there already. a: once round is 1, often: how many there are, trees: with the tops of a wood on them
vec3 hills(vec3 c, vec3 d, float a, float row, float often, float size, float pale, bool trees, vec3 far) {
	float r = textureLod(noises, vec2(a * often, row), 0.0).g * 0.62 + textureLod(noises, vec2(a * often * 3.0, row + 0.4), 0.0).g * 0.26 + textureLod(noises, vec2(a * often * 9.0, row + 0.7), 0.0).b * 0.12 * (0.4 + sharp);
	float h = mix(smoothstep(0.30, 0.75, r), smoothstep(0.42, 0.50, r) * (0.72 + 0.25 * step(0.58, r)), flat_top) * peaks * size + 0.004;
	if (trees) { float x = a * 1500.0; h += (0.35 + 0.65 * roll(floor(x), 3.0)) * (1.0 - abs(fract(x) - 0.5) * 2.0) * 0.0080 * min(woods, 1.0) * smoothstep(0.36, 0.50, textureLod(noises, vec2(a * 13.0, 0.6), 0.0).g); }
	if (d.y >= h) return c;
	float up = d.y / max(peaks, 0.001), rough = textureLod(noises, vec2(a * (26.0 + row * 33.0), d.y * 14.0 + row), 0.0).g;
	vec3 b = mix(mix(grass, lush, 0.65) * 0.55, stone, clamp(sharp + flat_top, 0.0, 1.0) * smoothstep(0.05, 0.35, up + rough * 0.3 - 0.1)) * (0.62 + 0.76 * rough);
	vec3 sunlit = sun_col * (0.35 + 0.45 * max(dot(normalize(vec3(-d.x, 1.1, -d.z)), sun_dir), 0.0)) + mix(sky_low, sky_top, 0.4) * 0.5;
	return mix(b * sunlit, far, pale * mist);
}

#ifdef PEAKS
// One mountain out of n that stand all round. x: how high its edge is here, y: how far this is to the side of its summit, z: a number of its own, w: how far in front it stands
vec4 peak(float x, float i, float n, float row) {
	float me = mod(i, n), r = roll(me, row), q = roll(me, row + 5.0), t = x - i - 0.5 - (r - 0.5) * 0.55;
	return vec4(max((0.40 + 0.60 * q) * (1.0 - pow(abs(t) / (0.85 + 0.50 * q), 0.88)), 0.0), t, q, (r - 0.5) * 2.6);
}
const float FIRE = 0.955; // where the burning one stands: behind the park, seen from the gate
// A row of mountains with a lit side and one in the shade. big: the row at the back, where one may burn
vec3 mountains(vec3 c, vec3 d, float a, float row, float n, float size, float pale, bool big, vec3 far) {
	float x = a * n, i = floor(x), v = fract(a - FIRE + 0.5) - 0.5;
	vec4 p = peak(x, i - 1.0, n, row), q = peak(x, i, n, row), r = peak(x, i + 1.0, n, row), m = q;
	if (p.x > m.x) m = p;
	if (r.x > m.x) m = r;
	bool burns = false;
	if (big && fire > 0.5) { float cone = min(1.42 * (1.0 - pow(abs(v) / 0.105, 0.60)), 0.80); burns = cone > m.x; if (burns) m = vec4(cone, v * 13.0, 0.37, 0.0); }
	float ragged = (textureLod(noises, vec2(a * 23.0, row), 0.0).g - 0.5) * 0.19 + (textureLod(noises, vec2(a * 61.0, row), 0.0).g - 0.5) * 0.050;
	float h = (m.x + ragged * (burns ? 0.25 : 0.9 - 0.5 * m.x)) * peaks * size + 0.004;
	if (d.y >= h) return c;
	float low = (h - d.y) / peaks, up = d.y / peaks; // below the edge the mountain in front spreads out over its neighbours
	if (!burns) { m = q; if (p.x + low * p.w > m.x + low * m.w) m = p; if (r.x + low * r.w > m.x + low * m.w) m = r; }
	float turned = m.y - (textureLod(noises, vec2(m.z * 7.0 + row, up * 0.9), 0.0).g - 0.5) * 2.4 * low; // the ridge winds down towards us
	float ribs = textureLod(noises, vec2(a * 42.0 + low * sign(turned) * 1.2, low * 1.9 + m.z), 0.0).g;
	vec3 there = normalize(vec3(d.x, 0.0, d.z)), aside = vec3(there.z, 0.0, -there.x); // the way we look, and to the side where a grows
	vec3 n_ = normalize(aside * (clamp(turned * 9.0, -1.0, 1.0) * 0.8 + (ribs - 0.5) * 1.7) - there * 0.55 + vec3(0.0, 0.75, 0.0));
	vec3 b = stone * (0.40 + 0.95 * ribs);
	b = mix(b, lush * (0.22 + 0.25 * ribs), smoothstep(0.24, 0.15, up + (ribs - 0.5) * 0.22) * min(woods, 1.0));
	b = mix(b, vec3(0.84, 0.89, 0.97), smoothstep(snow - 0.05, snow + 0.05, up + (ribs - 0.5) * 0.62));
	b *= sun_col * max(dot(n_, sun_dir), 0.0) * 0.95 + mix(sky_low, sky_top, 0.45) * 0.55;
	if (burns) { // lava runs down from the crater
		vec3 at = (vec3(-1.0, 0.0, 1.0) * 0.011) * (1.0 + low * 3.4) + (vec3(textureLod(noises, vec2(low * 1.7, 0.10), 0.0).g, textureLod(noises, vec2(low * 1.7, 0.47), 0.0).g, textureLod(noises, vec2(low * 1.7, 0.84), 0.0).g) - 0.5) * 0.050 * low;
		vec3 run = smoothstep(vec3(0.0032 - 0.0024 * low), vec3(0.0), abs(v - at)) * smoothstep(vec3(0.30, 0.46, 0.62), vec3(0.0), vec3(low));
		float hot = smoothstep(0.045, 0.0, low) * smoothstep(0.024, 0.012, abs(v)) * 0.8 + run.x + run.y + run.z;
		b += vec3(1.9, 0.42, 0.05) * min(hot, 1.3) * (0.7 + 0.5 * night);
	}
	return mix(b, far, clamp(pale + 0.38 * smoothstep(0.30, 0.0, up), 0.0, 1.0));
}
#endif

void fragment() {
	vec3 d = normalize(way);
	float s = max(dot(d, sun_dir), 0.0);
	vec3 c = sky_of(d);
	if (d.y > -0.01) {
		// stars, and the disc of the sun or the moon
		if (night > 0.05) { vec3 q = floor(d * 170.0); float on = dice(q); vec3 f = fract(d * 170.0) - 0.5; c += vec3(0.85, 0.9, 1.0) * step(0.9965, on) * smoothstep(0.42, 0.05, length(f)) * night * (0.6 + 0.4 * sin(clock * 2.0 + on * 900.0)) * smoothstep(0.0, 0.2, d.y); }
		float disc = smoothstep(0.99935, 0.99965, s);
		c += mix(sun_col * 14.0, vec3(0.95, 0.96, 0.88) * (0.75 + 0.35 * textureLod(noises, d.xy * 5.0, 0.0).g), night) * disc;
		// clouds: a sheet over the land, lit from where the sun is
		vec2 p = d.xz / (max(d.y, 0.0) + 0.16);
		vec2 w = clock * vec2(0.0016, 0.0007) * 6.0;
		float a = texture(noises, p * 0.10 + w).r * 0.62 + texture(noises, p * 0.27 + w * 1.4).r * 0.26 + texture(noises, p * 0.95 + w * 2.0).b * 0.12;
		float e = texture(noises, (p + sun_dir.xz * 0.34) * 0.10 + w).r * 0.70 + texture(noises, (p + sun_dir.xz * 0.16) * 0.27 + w * 1.4).r * 0.30;
		float edge = 0.66 - air.z * 0.34, thick = smoothstep(edge, edge + 0.17, a);
		float bright = clamp(0.62 + (a - e) * 3.2 - thick * 0.10, 0.16, 1.15);
		vec3 white = mix(mix(sky_top, sky_low, 0.6) * 0.72, (sun_col * 0.36 + sky_low * 0.42), bright);
		white += sun_col * pow(s, 14.0) * 0.30 * (1.0 - thick * 0.7);
		c = mix(c, white, thick * smoothstep(0.0, 0.14, d.y) * 0.96);
	}
	float a = atan(d.x, d.z) / 6.2831853 + 0.5;
	vec3 far = sky_of(normalize(vec3(d.x, 0.02, d.z)));
	// what stands at the edge, row by row, each a little paler than the one in front
#ifdef PEAKS
	if (fire > 0.5 && d.y > peaks * 0.7) { // smoke over the burning mountain
		float v = fract(a - FIRE + 0.5) - 0.5, y = max(d.y / peaks - 0.80, 0.0);
		if (y < 1.7 && abs(v) < 0.16) {
			float drift = y * y * 0.034 + (textureLod(noises, vec2(y * 0.9 - clock * 0.012, 0.3), 0.0).g - 0.5) * 0.030 * y;
			float puffs = textureLod(noises, vec2((v - drift) * 9.0, y * 1.1 - clock * 0.020), 0.0).r * 0.62 + textureLod(noises, vec2((v - drift) * 24.0, y * 2.7 - clock * 0.034), 0.0).g * 0.42;
			float thick = smoothstep(1.05, 0.35, abs(v - drift) / (0.011 + 0.046 * pow(y, 0.8)) + (0.55 - puffs) * 1.3) * smoothstep(1.7, 0.3, y);
			vec3 grey = mix(sky_low, sky_top, 0.4) * 0.34 + sun_col * 0.13 * (0.5 + 1.1 * puffs) + vec3(1.5, 0.33, 0.05) * smoothstep(0.34, 0.0, y) * (0.20 + 0.80 * night);
			c = mix(c, grey, thick * 0.88);
		}
	}
	if (d.y < peaks * 1.3) {
		c = mountains(c, d, a, 0.67, 13.0, 1.0, 0.40, true, far);
		c = mountains(c, d, a, 0.40, 19.0, 0.60, 0.30, false, far);
		c = hills(c, d, a, 0.13, 3.0, 0.20, 0.56, true, far);
	}
#else
	if (d.y < peaks * 1.3 && sea < 0.5) {
		c = hills(c, d, a, 0.67, 3.0, 1.10, 0.80, false, far);
		c = hills(c, d, a, 0.40, 5.0, 0.76, 0.68, false, far);
		c = hills(c, d, a, 0.13, 3.0, 0.42, 0.56, true, far);
	}
#endif
	if (d.y < 0.0) { // the land, or the sea
		float t = (CAMERA_POSITION_WORLD.y - near_box.w) / max(-d.y, 0.0004);
		vec3 p = CAMERA_POSITION_WORLD + d * t;
		vec3 b;
		if (sea > 0.5) { vec2 q = texture(bumps, vec3(p.xz * 0.05 + clock * 0.02, 39.0)).rg * 2.0 - 1.0; float f = 0.04 + 0.96 * pow(1.0 - clamp(-d.y, 0.0, 1.0), 5.0); b = mix(vec3(0.02, 0.17, 0.24), sky_of(normalize(vec3(d.x + q.x * 0.1, -d.y + 0.03, d.z))), f); }
		else {
			float wood = smoothstep(0.52, 0.60, texture(noises, p.xz * 0.0125).g);
			b = mix(fields(p.xz, plain, patches, patch_edge), lush * (0.24 + 0.5 * texture(noises, p.xz * 0.11).g), wood * 0.8 * min(woods, 1.0));
			b *= sun_col * max(sun_dir.y, 0.0) * 0.8 * under_clouds(p) + mix(sky_low, sky_top, 0.45) * 0.75;
		}
		vec4 z = haze(d * t);
		c = mix(b, z.rgb, min(z.a, 0.70 + sea * 0.25));
		c = mix(c, far, smoothstep(-0.050, 0.0, d.y) * 0.80 * (1.0 - sea));
	}
	if (air.x > 0.2) c = sky_of(d); // from under the water of a lake
	ALBEDO = hand(screen(c));
	ALPHA = 1.0;
}
