// One person standing still, for menus. The same sheet and the same rules as people.gdshader.
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D sheet : filter_nearest, repeat_disable;
uniform vec4 body; uniform vec4 hats; uniform vec3 head_at;
uniform vec3 skins[8]; uniform vec3 hairs[8]; uniform vec3 shirts[16]; uniform vec3 legs[8];
uniform float ppu = 45.0; uniform int dress = 0; uniform int frame = 0; uniform int side = 0;
varying vec2 place;
void vertex() { place = VERTEX; }
void fragment() {
	int w = int(body.x), t = int(body.y), foot = int(body.z), hw = int(hats.x), hh = int(hats.y), hf = int(hats.z), d = side;
	int fx = int(floor(place.x)) - (max(w, hw) + 2) / 2, cy = int(floor(place.y)) - int(float(hh) * 0.6);
	bool child = ((dress >> 17) & 1) == 1;
	float a = 0.785398 + float(d) * 1.570796;
	int dx = int(round((head_at.x * cos(a) + head_at.z * sin(a)) * ppu)), dy = int(round((head_at.y * 0.866 - (-head_at.x * sin(a) + head_at.z * cos(a)) * 0.5) * ppu));
	vec4 c = vec4(0.0);
	int hx = fx - dx + (hw >> 1), hy = cy - (t - foot - dy - (hh - hf)), hat = (dress >> 14) & 7;
	if (hx >= 0 && hy >= 0 && hx < hw && hy < hh) {
		int n = (hat == 0 ? ((dress >> 18) & 1) : hat + 1) * 4 + d, per = 1024 / hw;
		c = texelFetch(sheet, ivec2((n % per) * hw + hx, int(hats.w) + (n / per) * hh + hy), 0);
	}
	int bx = fx + w / 2;
	if (c.a < 0.5 && bx >= 0 && cy >= 0 && bx < w && cy < t) {
		int n = (child ? 100 : 0) + frame * 4 + d, per = 1024 / w;
		c = texelFetch(sheet, ivec2((n % per) * w + bx, int(body.w) + (n / per) * t + cy), 0);
	}
	if (c.a < 0.5) discard;
	int id = int(c.r * 255.0 / 16.0 + 0.5), s = int(c.g * 255.0 / 48.0 + 0.5);
	float shade = s == 4 ? 1.10 : (s == 3 ? 1.0 : (s == 2 ? 0.80 : 0.58));
	vec3 shirt = shirts[(dress >> 6) & 15], leg = legs[(dress >> 11) & 7], p;
	if (id == 1) p = skins[dress & 7]; else if (id == 2) p = hairs[(dress >> 3) & 7]; else if (id == 3) p = shirt; else if (id == 4) p = leg; else if (id == 5) p = vec3(0.25, 0.22, 0.30);
	else if (id == 6) p = hat >= 4 ? (hat == 5 ? vec3(0.95, 0.72, 0.25) : shirt) : shirts[(dress >> 7) & 7]; else if (id == 8) p = vec3(0.13, 0.12, 0.22); else if (id == 9) p = vec3(1.0, 0.97, 0.90); else p = vec3(0.55, 0.38, 0.28);
	COLOR = vec4(min(p * shade, vec3(1.0)), 1.0);
}
