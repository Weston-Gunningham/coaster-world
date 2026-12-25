// Everybody on foot, from a seat: real bodies that walk, sit, sweep and dance. They carry the same numbers as in people.gdshader:
// MODEL_MATRIX[3] where a step starts, [0] how far it goes, [1] when it started, how long it takes, pose + 16 * facing + 64 * facing at the end, [2] clothes, things carried, a seed.
shader_type spatial;
render_mode cull_back, ambient_light_disabled, skip_vertex_transform, fog_disabled;
#include "people.gdshaderinc"
uniform vec3 items[8];
uniform float now;
uniform float rain = 0.0;

void vertex() {
	vec3 start = MODEL_MATRIX[3].xyz, go = MODEL_MATRIX[0].xyz, tm = MODEL_MATRIX[1].xyz, look = MODEL_MATRIX[2].xyz;
	float age = now - tm.x;
	if (age < -2048.0) age += 4096.0;
	float k = clamp(age / max(tm.y, 0.001), 0.0, 1.0), seed = look.z;
	int code = int(tm.z + 0.5), pose = code & 15, things = int(look.y + 0.5), dress = int(look.x + 0.5), id = int(COLOR.r * 20.0 + 0.5), hat = (dress >> 14) & 7;
	bool moving = k < 0.999 && dot(go.xz, go.xz) > 0.0025;
	vec4 w = wear(id, dress, dress >> 3, dress >> 6, dress >> 11);
	paint = w.rgb;
	soft = w.a;
	vec3 p = VERTEX, n = NORMAL;
	bool head = id == 1 || id == 2 || id == 11;
	spot = p - vec3(0.0, head ? 0.545 : 0.320, head ? 0.004 : 0.0);
	self_ = vec3(float(id), seed, pose == 3 || pose == 7 ? 1.0 : 0.0);
	lock = to_lin(hairs[(dress >> 3) & 7]);
	bool gone = start.y < -100.0 || (id == 11 && ((dress >> 18) & 1) == 0) || (id == 12 && hat == 0) || ((id == 13 || id == 14) && (things & 2) == 0) || (id == 15 && ((things >> 5) == 0 || pose != 8)) || (id == 17 && (pose != 5 || moving)) || (id == 18 && (pose != 6 || moving));
	if (rain > 0.0 && (things & 8) != 0 && (id == 0 || (id >= 3 && id <= 6))) paint = to_lin(vec3(1.0, 0.84, 0.30));
	if (id == 12) paint = to_lin(hat >= 4 ? (hat == 5 ? vec3(0.95, 0.72, 0.25) : shirts[(dress >> 6) & 15]) : shirts[(dress >> 7) & 7]);
	else if (id == 13) paint = to_lin(shirts[(dress + 3) & 7]);
	else if (id == 14) paint = vec3(0.6);
	else if (id == 15) paint = to_lin(items[(things >> 5) & 7]);
	else if (id == 17 || id == 18) paint = p.y < 0.05 ? vec3(0.55, 0.40, 0.16) : vec3(0.30, 0.18, 0.09);
	float legs_ = 0.0, knee = 0.0, arms_ = 0.0, elbow = 0.25, lean = 0.0, drop = 0.0, turn = 0.0;
	bool left = id == 3 || id == 5 || id == 7 || id == 9;
	float s = left ? 1.0 : -1.0;
	if (moving) {
		float beat = age * length(go.xz) / max(tm.y, 0.001) * 9.0 + seed * 6.283, a = sin(beat) * s, v = cos(beat) * s;
		legs_ = a * 0.52 + 0.04;
		knee = max(v, 0.0) * 0.85 + 0.08;
		arms_ = -a * 0.42;
		elbow = 0.35;
		lean = 0.05;
		drop = -abs(cos(beat)) * 0.010 + 0.006;
		turn = sin(beat) * 0.05;
		if (pose == 8 && !left) { arms_ = 0.55; elbow = 1.2; }
	} else {
		float t = now + seed * 20.0;
		if (pose == 2) { legs_ = 1.45; knee = 1.45; drop = 0.13; arms_ = 0.45; elbow = 0.7; }
		else if (pose == 3) { arms_ = 2.75 + 0.35 * sin(t * 8.0 + s); elbow = 0.25; drop = -abs(sin(t * 5.5)) * 0.045; }
		else if (pose == 4) { lean = 0.75; arms_ = 0.9; elbow = 0.8; }
		else if (pose == 5) { arms_ = 0.75; elbow = 0.8; lean = 0.16; turn = sin(t * 3.2) * 0.42; }
		else if (pose == 6) { arms_ = left ? 0.5 : 1.15 + 0.55 * sin(t * 8.5); elbow = 0.6; lean = 0.22; }
		else if (pose == 7) { arms_ = 1.6 + 1.1 * sin(t * 5.0 + s * 1.3); elbow = 0.7; legs_ = max(0.0, s * sin(t * 5.0)) * 0.5; knee = legs_ * 1.7; drop = -abs(sin(t * 5.0)) * 0.02; turn = sin(t * 2.5) * 0.6; }
		else if (pose == 8) { arms_ = left ? 0.05 : 1.0 + 0.25 * sin(t * 2.0); elbow = left ? 0.2 : 1.7; }
		else { arms_ = 0.03 * sin(t * 1.3); turn = 0.22 * sin(t * 0.45) * smoothstep(0.30, 0.5, p.y); }
	}
	if (id == 3 || id == 4 || id == 9 || id == 10) {
		float low = smoothstep(0.175, 0.125, p.y);
		p.yz = swing(p.yz, vec2(0.150, 0.004), -knee * low);
		n.yz = swing(n.yz, vec2(0.0), -knee * low);
		p.yz = swing(p.yz, vec2(0.290, 0.0), legs_);
		n.yz = swing(n.yz, vec2(0.0), legs_);
	} else {
		if ((id >= 5 && id <= 8) || id == 15 || id == 18) {
			float low = id == 15 || id == 18 ? 1.0 : smoothstep(0.385, 0.350, p.y);
			p.yz = swing(p.yz, vec2(0.365, -0.004), elbow * low);
			n.yz = swing(n.yz, vec2(0.0), elbow * low);
			p.yz = swing(p.yz, vec2(0.455, 0.0), arms_);
			n.yz = swing(n.yz, vec2(0.0), arms_);
		}
		if (id < 13 || id > 14) { p.yz = swing(p.yz, vec2(0.285, 0.0), -lean); n.yz = swing(n.yz, vec2(0.0), -lean); }
		else p.x += sin(now * 1.6 + seed * 9.0) * 0.03 * smoothstep(0.3, 0.9, p.y);
	}
	p.y -= drop;
	if (((dress >> 17) & 1) == 1) p *= id == 13 || id == 14 ? 0.86 : 0.74; // a child
	int face = (code >> 6) & 3;
	vec2 dir = moving ? normalize(go.xz) : (face == 0 ? vec2(1.0, 0.0) : (face == 1 ? vec2(0.0, 1.0) : (face == 2 ? vec2(-1.0, 0.0) : vec2(0.0, -1.0))));
	float c = cos(turn), e = sin(turn);
	dir = vec2(dir.x * c - dir.y * e, dir.x * e + dir.y * c);
	p = vec3(p.x * dir.y + p.z * dir.x, p.y, -p.x * dir.x + p.z * dir.y);
	n = vec3(n.x * dir.y + n.z * dir.x, n.y, -n.x * dir.x + n.z * dir.y);
	place = gone ? vec3(0.0, -900.0, 0.0) : start + go * k + p;
	VERTEX = (VIEW_MATRIX * vec4(place, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(NORMAL), wn = (INV_VIEW_MATRIX * vec4(n, 0.0)).xyz, to = place - CAMERA_POSITION_WORLD;
	body = dressed(paint, int(self_.x + 0.5), spot, self_.y, self_.z);
	EYE(body * fill(wn, place, 0.92), to, under_clouds(place))
	if (pupil.y < 0.5) rest += struck(n, VIEW, SUNWARDS, body, soft) * through;
	SHOW
}
void light() {
	if (pupil.y > 0.5) SPECULAR_LIGHT += late(rest, was, struck(NORMAL, VIEW, LIGHT, body, soft) * through * ATTENUATION);
}
