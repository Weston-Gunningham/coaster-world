// What people wear, for those on rides and those on foot. COLOR.r * 20 says which part it is, see Figure.
#define LIT
#include "real.gdshaderinc"
uniform vec3 skins[8];
uniform vec3 hairs[8];
uniform vec3 shirts[16];
uniform vec3 legs[8];
varying vec3 paint;
varying vec3 body;
varying vec3 place;
varying float soft;            // skin lets some light through
varying vec3 spot;             // where on the body, before it moves; on heads seen from their middle
varying flat vec3 self_;       // which part this is, who they are (0 to 1), how glad they are
varying flat vec3 lock;        // the colour of their hair

// The colour of a part, and 1 where it is skin.
vec4 wear(int id, int skin, int hair, int shirt, int leg) {
	bool bare = id == 1 || id == 7 || id == 8;
	vec3 c = bare ? skins[skin & 7] : (id == 2 || id == 11 ? hairs[hair & 7] : (id == 3 || id == 4 ? legs[leg & 7] : (id == 9 || id == 10 ? vec3(0.93, 0.92, 0.90) : (id == 16 ? vec3(0.10, 0.08, 0.09) : shirts[shirt & 15]))));
	return vec4(bare ? skin_of(c) : to_lin(c) * (id == 2 || id == 11 ? 0.80 : 1.0), bare ? 1.0 : 0.0);
}
// What the sun does on skin and clothes.
vec3 struck(vec3 n, vec3 v, vec3 l, vec3 c, float soft_) {
	float d = dot(n, l);
	return c * mix(vec3(clamp(d, 0.0, 1.0)), clamp(vec3(d) * vec3(0.80, 0.90, 0.95) + vec3(0.20, 0.10, 0.05), vec3(0.0), vec3(1.0)), soft_) + 0.035 * shine(n, l, v, mix(0.8, 0.48, soft_)) * clamp(d, 0.0, 1.0);
}
float inside(float d) { return smoothstep(0.75, -0.75, d / max(fwidth(d), 0.00001)); }
float bell(vec2 v) { return exp(-dot(v, v)); }
// Eyes, brows, cheeks and a mouth. f: where on the front of the head, from -1 to 1. glad: 0 calm, 1 shouting with joy.
vec3 face(vec3 c, vec3 hair, vec2 f, float seed, float glad) {
	float near = clamp(0.22 / max(fwidth(f.y), 0.0001), 0.0, 1.0);
	vec3 skin = c;
	vec2 q = vec2(abs(f.x), f.y);
	c *= mix(vec3(1.0), vec3(1.0, 0.74, 0.68), 0.28 * bell((q - vec2(0.55, -0.22)) * 4.0));
	c *= 1.0 - 0.22 * bell((q - vec2(0.36, 0.17)) * vec2(4.4, 5.5)); // eyes lie a little deeper
	float shut = smoothstep(0.986, 0.994, sin(clock * (0.7 + seed * 0.5) + seed * 40.0)), tall = mix(0.128 + 0.025 * glad, 0.010, shut);
	vec2 e = q - vec2(0.365, 0.115);
	float white = length(e / vec2(0.160, tall)) - 1.0;
	c = mix(c, hair * 0.22, inside(white - 0.20) * smoothstep(-0.02, 0.05, e.y) * 0.9 * near); // lashes
	c = mix(c, skin * vec3(0.72, 0.60, 0.56), inside(white - 0.13) * (1.0 - smoothstep(-0.02, 0.05, e.y)) * 0.6 * near);
	float d = length(vec2(f.x - sign(f.x) * 0.365 - 0.018 * sin(clock * 0.31 + seed * 9.0), e.y));
	vec3 tone = seed < 0.45 ? vec3(0.095, 0.042, 0.016) : (seed < 0.72 ? vec3(0.055, 0.150, 0.310) : vec3(0.060, 0.150, 0.070)), ball = vec3(0.78, 0.78, 0.76);
	ball = mix(ball, tone * (0.6 + 0.8 * smoothstep(0.03, -0.08, e.y)), inside(d - 0.092));
	ball = mix(ball, vec3(0.006), inside(d - 0.047));
	ball *= 0.72 + 0.28 * smoothstep(0.13, 0.02, e.y);
	ball += 0.9 * inside(length(f - vec2(sign(f.x) * 0.365 - 0.040, 0.165)) - 0.024);
	c = mix(c, ball, inside(white) * near);
	float brow = abs(q.y - (0.375 + 0.07 * glad - 1.0 * (q.x - 0.34) * (q.x - 0.34))) - 0.030 * smoothstep(0.66, 0.34, q.x) - 0.004;
	c = mix(c, hair * 0.5, inside(max(brow, abs(q.x - 0.375) - 0.215)) * 0.8 * near);
	float wide = 0.27 + 0.05 * glad, x = f.x / wide, top = -0.485 + 0.13 * x * x + 0.05 * glad, under = top - mix(0.040, 0.26, glad) * sqrt(max(1.0 - x * x, 0.0));
	float gap = max(max(f.y - top, under - f.y), abs(f.x) - wide);
	c = mix(c, skin * vec3(0.80, 0.46, 0.42), inside(gap - 0.026) * near);
	c = mix(c, mix(skin * vec3(0.40, 0.16, 0.14), f.y > top - 0.085 ? vec3(0.80, 0.79, 0.75) : (f.y < top - 0.19 ? vec3(0.42, 0.09, 0.09) : vec3(0.05, 0.006, 0.008)), smoothstep(0.25, 0.5, glad)), inside(gap) * near);
	return c;
}
// Hair has strands, and some shirts have stripes or a print.
vec3 dressed(vec3 c, int part, vec3 at, float seed, float glad) {
	if (part == 1 && at.z > 0.012) return face(c, lock, at.xy / vec2(0.0385, 0.049), seed, glad);
	if (part == 2 || part == 11) return c * (0.62 + 0.76 * texture(noises, vec2(atan(at.x, at.z) * 0.9, at.y * 1.6)).b);
	if (part == 0 || part == 5 || part == 6) {
		if (seed > 0.74) { float w = max(fwidth(at.y) * 42.0, 0.02), b = abs(fract(at.y * 42.0) - 0.5); return mix(c, c * 0.25 + vec3(0.52, 0.51, 0.47), smoothstep(0.29 - w, 0.29 + w, b)); }
		if (seed > 0.60 && part == 0 && at.z > 0.0) return mix(c, vec3(0.70, 0.55, 0.16), inside(length(at.xy - vec2(0.0, self_.x < 0.5 ? 0.112 : 0.0)) - 0.017));
	}
	return c;
}
// Turns what is below a joint forwards. p: y and z.
vec2 swing(vec2 p, vec2 joint, float a) { vec2 d = p - joint; float c = cos(a), s = sin(a); return joint + vec2(d.x * c + d.y * s, d.y * c - d.x * s); }
