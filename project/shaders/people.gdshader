// Little people. Each instance carries one step of a walk instead of a place: MODEL_MATRIX[3] where it starts, [0] how far it goes,
// [1] when it started, how long it takes, and pose + 16 * facing + 64 * facing at the end, [2] clothes, things carried, and a seed.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_always, shadows_disabled, fog_disabled;
global uniform vec3 sky_tint;
global uniform vec3 ground_tint;
uniform sampler2D sheet : filter_nearest, repeat_disable;
uniform vec4 body[7];          // cell width, height, feet, top row
uniform vec4 hats[7];          // the same for heads
uniform vec3 head_at[50];
uniform vec3 skins[8];
uniform vec3 hairs[8];
uniform vec3 shirts[16];
uniform vec3 legs[8];
uniform vec3 items[8];
uniform int row = 3;
uniform float now;
uniform float ppu = 22.6;      // small pixels in one world unit
uniform vec3 sunlight = vec3(0.9, 0.85, 0.75);
uniform float rain = 0.0;
uniform bool ride_view = false;
uniform vec2 screen_px;
varying vec2 at;
varying flat ivec4 what;       // frame, facing, clothes, things
varying flat float seed;

vec3 lin(vec3 c) { return pow(c, vec3(2.2)); }

void vertex() {
	vec3 start = MODEL_MATRIX[3].xyz, go = MODEL_MATRIX[0].xyz, tm = MODEL_MATRIX[1].xyz, look = MODEL_MATRIX[2].xyz;
	float age = now - tm.x; if (age < -2048.0) age += 4096.0;
	float k = clamp(age / max(tm.y, 0.001), 0.0, 1.0);
	int code = int(tm.z + 0.5), pose = code & 15, face = (code >> 4) & 3;
	bool moving = k < 0.999 && dot(go.xz, go.xz) > 0.0025;
	float beat = age * (dot(go.xz, go.xz) > 0.0001 ? length(go.xz) / max(tm.y, 0.001) : 1.0);
	seed = look.z;
	int f = 0;
	if (moving) f = (pose == 8 ? 19 : 1) + int(mod(beat * 9.0 + seed * 6.0, 6.0));
	else {
		face = (code >> 6) & 3;
		if (pose == 2) f = 7;
		else if (pose == 3) f = 8 + int(mod(age * 5.0, 2.0));
		else if (pose == 4) f = 10;
		else if (pose == 5) f = 11 + int(mod(age * 3.2, 2.0));
		else if (pose == 6) f = 13 + int(mod(age * 4.0, 2.0));
		else if (pose == 7) f = 15 + int(mod(age * 4.5, 4.0));
		else if (pose == 8) f = 19;
	}
	int things = int(look.y + 0.5), dress = int(look.x + 0.5);
	vec3 dir = face == 0 ? vec3(1.0, 0.0, 0.0) : (face == 1 ? vec3(0.0, 0.0, 1.0) : (face == 2 ? vec3(-1.0, 0.0, 0.0) : vec3(0.0, 0.0, -1.0)));
	vec3 right = INV_VIEW_MATRIX[0].xyz, back = normalize(vec3(INV_VIEW_MATRIX[2].x, 0.0001, INV_VIEW_MATRIX[2].z));
	float a = atan(dot(dir, right), dot(dir, back));
	what = ivec4(f, int(mod(floor((a - 0.785398) / 1.570796 + 0.5), 4.0)), dress, things);
	vec4 b = body[row], h = hats[row];
	bool balloon = (things & 2) != 0;
	vec2 lo = vec2(-floor(max(b.x, h.x) * 0.5) - 2.0, -b.z - 1.0), hi = vec2(-lo.x, b.y - b.z + h.y * 0.6 + (balloon ? ppu * 0.62 : 0.0) + 1.0);
	if (row == 0) { lo.x -= 1.0; hi.x += 1.0; }
	at = mix(lo, hi, VERTEX.xy);
	vec3 p = start + go * k;
	if (ride_view) {
		vec4 v = VIEW_MATRIX * vec4(p, 1.0);
		v.xy += vec2(at.x, max(at.y, -1.0)) / ppu;
		POSITION = PROJECTION_MATRIX * v;
	} else {
		vec4 feet = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(p, 1.0));
		vec2 s = floor((feet.xy * 0.5 + 0.5) * screen_px + 0.5) + at * vec2(1.0, sign(PROJECTION_MATRIX[1][1])); // some renderers keep the picture upside down
		vec4 deep = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(p + vec3(0.0, max(at.y, 0.0) / ppu * 1.1547, 0.0) + back * 0.13, 1.0));
		POSITION = vec4(s / screen_px * 2.0 - 1.0, deep.z, 1.0);
	}
}

void fragment() {
	int f = what.x, d = what.y, dress = what.z, things = what.w;
	vec4 b = body[row], h = hats[row];
	int fx = int(floor(at.x)), fy = int(floor(at.y)), w = int(b.x), t = int(b.y), foot = int(b.z), hw = int(h.x), hh = int(h.y), hf = int(h.z);
	bool child = ((dress >> 17) & 1) == 1;
	int cy = t - foot - 1 - fy;
	vec3 q = head_at[f + (child ? 25 : 0)]; float a = 0.785398 + float(d) * 1.570796;
	int dx = int(round((q.x * cos(a) + q.z * sin(a)) * ppu)), dy = int(round((q.y * 0.866 - (-q.x * sin(a) + q.z * cos(a)) * 0.5) * ppu));
	vec4 c = vec4(0.0);
	int hx = fx - dx + (hw >> 1), hy = cy - (t - foot - dy - (hh - hf));
	int hat = (dress >> 14) & 7;
	if (hx >= 0 && hy >= 0 && hx < hw && hy < hh) {
		int n = (hat == 0 ? ((dress >> 18) & 1) : hat + 1) * 4 + d, per = 1024 / hw;
		c = texelFetch(sheet, ivec2((n % per) * hw + hx, int(h.w) + (n / per) * hh + hy), 0);
	}
	int bx = fx + w / 2;
	if (c.a < 0.5 && bx >= 0 && cy >= 0 && bx < w && cy < t) {
		int n = (child ? 100 : 0) + f * 4 + d, per = 1024 / w;
		c = texelFetch(sheet, ivec2((n % per) * w + bx, int(b.w) + (n / per) * t + cy), 0);
	}
	vec3 paint = vec3(0.0); float shade = 1.0;
	if ((things & 2) != 0) { // a balloon on a string
		float r = max(1.6, ppu * 0.135); vec2 o = vec2(at.x - 0.5, at.y - (float(t - foot) + ppu * 0.44 + 0.5)); float side = float((dress >> 3) & 1) * 2.0 - 1.0; o.x -= side * ppu * 0.12 + sin(now * 1.6 + seed * 9.0) * ppu * 0.04;
		if (length(o * vec2(1.0, 0.88)) < r) { c = vec4(1.0, 0.0, 0.0, 1.0); paint = lin(shirts[(dress + 3) & 7]); shade = length(o - vec2(-r * 0.35, r * 0.35)) < r * 0.36 ? 1.9 : (o.x - o.y > r * 0.7 ? 0.68 : 1.0); }
		else if (c.a < 0.5 && ppu > 15.0 && abs(o.x) < 0.51 && o.y < 0.0 && o.y > -ppu * 0.62) { c = vec4(1.0, 0.0, 0.0, 1.0); paint = vec3(0.75); }
	}
	if (c.a < 0.5) {
		vec2 g = vec2(at.x - ppu * 0.07, at.y - 0.4) / vec2(ppu * 0.20, ppu * 0.10);
		if (dot(g, g) > 1.0 || ride_view) discard;
		ALBEDO = vec3(0.012, 0.018, 0.045);
		ALPHA = 0.46;
	} else {
		if (c.r < 0.95) {
			int id = int(c.r * 255.0 / 16.0 + 0.5); int s = int(c.g * 255.0 / 48.0 + 0.5);
			shade = s == 4 ? 1.36 : (s == 3 ? 1.12 : (s == 2 ? 0.86 : 0.58));
			vec3 shirt = shirts[(dress >> 6) & 15], leg = legs[(dress >> 11) & 7];
			if (rain > 0.0 && (things & 8) != 0) { shirt = vec3(1.0, 0.86, 0.36); leg = shirt * 0.9; }
			if (id == 1) paint = skins[dress & 7];
			else if (id == 2) paint = hairs[(dress >> 3) & 7];
			else if (id == 3) paint = shirt;
			else if (id == 4) paint = leg;
			else if (id == 5) paint = vec3(0.25, 0.22, 0.30);
			else if (id == 6) paint = hat >= 4 ? (hat == 5 ? vec3(0.95, 0.72, 0.25) : shirt) : shirts[(dress >> 7) & 7];
			else if (id == 7) paint = items[(things >> 5) & 7];
			else if (id == 8) paint = vec3(0.13, 0.12, 0.22);
			else if (id == 9) paint = vec3(1.0, 0.97, 0.90);
			else paint = vec3(0.55, 0.38, 0.28);
			paint = lin(paint);
		}
		ALBEDO = paint * shade * (sunlight + sky_tint * 0.95);
		ALPHA = 1.0;
	}
}
