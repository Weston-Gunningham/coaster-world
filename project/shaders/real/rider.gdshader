// Everybody else on the ride, from our seat. INSTANCE_CUSTOM: skin + 8 * trousers, hair + 8 * long hair, shirt, arms up.
shader_type spatial;
render_mode cull_back, ambient_light_disabled, fog_disabled;
#include "people.gdshaderinc"

void vertex() {
	int id = int(COLOR.r * 20.0 + 0.5), a = int(INSTANCE_CUSTOM.r + 0.5), b = int(INSTANCE_CUSTOM.g + 0.5);
	vec4 w = wear(id, a, b, int(INSTANCE_CUSTOM.b + 0.5), a >> 3);
	paint = w.rgb;
	soft = w.a;
	float lift = abs(UV2.y); // somebody on their feet
	if (id == 11 && b < 8) VERTEX = vec3(0.0, 0.2 + lift, 0.0);
	float seed = fract(sin(float(INSTANCE_ID) * 12.9898) * 43758.5);
	spot = VERTEX - vec3(0.0, id == 1 || id == 2 || id == 11 ? 0.225 + lift : 0.0, id == 1 || id == 2 || id == 11 ? 0.004 : 0.0);
	self_ = vec3(float(id), fract(sin(float(a * 7 + b * 31) + INSTANCE_CUSTOM.b * 3.7) * 4375.85), clamp(INSTANCE_CUSTOM.a, 0.0, 1.0));
	lock = to_lin(hairs[b & 7]);
	if (id >= 5 && id <= 8 && INSTANCE_CUSTOM.a > 0.01) {
		float free = smoothstep(0.17, 0.25, distance((MODEL_MATRIX * vec4(VERTEX.x < 0.0 ? -0.06 : 0.06, 0.145 + lift, 0.0, 1.0)).xyz, CAMERA_POSITION_WORLD)); // not right before our eyes
		float up = free * (INSTANCE_CUSTOM.a * (1.75 + 0.35 * seed) + 0.12 * sin(clock * 7.0 + seed * 40.0 + float(id & 1) * 2.0));
		if (lift > 0.0) up *= 1.55; // from hanging down all the way up
		VERTEX.yz = swing(VERTEX.yz, vec2(0.140 + lift, 0.0), up);
		VERTEX.y = 0.140 + lift + (VERTEX.y - 0.140 - lift) * (1.0 + (lift > 0.0 ? 0.0 : 0.32 * free));
		VERTEX.x *= 1.0 + 0.5 * smoothstep(0.16 + lift, 0.30 + lift, VERTEX.y);
		NORMAL.yz = swing(NORMAL.yz, vec2(0.0), up);
	} else if (id == 1 || id == 2 || id == 11 || id == 16) { // heads look about
		float q = sin(clock * (0.4 + seed * 0.5) + seed * 50.0) * 0.45;
		VERTEX.xz = mat2(vec2(cos(q), -sin(q)), vec2(sin(q), cos(q))) * VERTEX.xz;
		NORMAL.xz = mat2(vec2(cos(q), -sin(q)), vec2(sin(q), cos(q))) * NORMAL.xz;
	}
	if (UV2.y < 0.0 && (id == 3 || id == 4 || id == 9 || id == 10)) { // legs that walk
		float q = sin(clock * 6.5 + seed * 40.0 + (id == 3 || id == 9 ? 3.14 : 0.0)) * 0.50;
		VERTEX.yz = swing(VERTEX.yz, vec2(lift - 0.016, 0.0), q);
		NORMAL.yz = swing(NORMAL.yz, vec2(0.0), q);
	}
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float dark_of_us(vec3 to) { return cabin.a * exp2(-dot(to, to) * 0.5); }

void fragment() {
	vec3 n = normalize(NORMAL), wn = (INV_VIEW_MATRIX * vec4(n, 0.0)).xyz, to = place - CAMERA_POSITION_WORLD;
	float dark;
	vec3 all = fill_in(wn, place, 0.92, dark) + cabin.rgb * dark_of_us(to);
	body = dressed(paint, int(self_.x + 0.5), spot, self_.y, self_.z);
	EYE(body * (all + sky_low * 0.10 * pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 3.0) * (1.0 - dark)), to, under_clouds(place) * (1.0 - dark))
	if (pupil.y < 0.5) rest += struck(n, VIEW, SUNWARDS, body, soft) * through;
	SHOW
}
void light() {
	if (pupil.y > 0.5) SPECULAR_LIGHT += late(rest, was, struck(NORMAL, VIEW, LIGHT, body, soft) * through * ATTENUATION);
}
