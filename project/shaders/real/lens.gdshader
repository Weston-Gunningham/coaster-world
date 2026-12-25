// The finished picture from a seat: edges smoothed, a pull towards the middle at speed, the glare of the sun, drops on the glass, darker corners.
shader_type canvas_item;
render_mode unshaded;
uniform bool smooth_edges = true;
uniform float rush = 0.0;        // 0 standing, 1 as fast as it gets
uniform vec2 goal = vec2(0.5);   // where we are going, in the picture
uniform vec3 glare = vec3(0.0);  // the colour of the sun when it shines into the lens
uniform vec2 sun_at = vec2(0.5);
uniform float wet = 0.0;         // drops on the glass
uniform float shut = 0.0;        // 1: dark, while something is being changed behind it
uniform float wide = 1.78;
uniform float deep = 0.0;        // 1: under the water of a lake
global uniform float clock;
global uniform sampler2D noises : filter_linear_mipmap, repeat_enable;

#define see(t_, uv_) textureLod(t_, clamp(uv_, vec2(0.001), vec2(0.999)), 0.0).rgb
float lum(vec3 c) { return dot(c, vec3(0.30, 0.59, 0.11)); }

void fragment() {
	vec2 uv = UV, px = TEXTURE_PIXEL_SIZE;
	vec3 c;
	if (deep > 0.5) uv += vec2(sin(uv.y * 23.0 + clock * 2.6) + sin(uv.x * 9.0 - clock * 1.7), cos(uv.x * 19.0 + clock * 2.1)) * 0.0028; // the water sways
	if (wet > 0.01) { // drops run down and bend what lies behind them
		for (int i = 0; i < 2; i++) {
			float s = 7.0 + float(i) * 6.0;
			vec2 q = vec2(uv.x * wide, uv.y) * s, k = floor(q);
			q.y += clock * (0.25 + 0.3 * fract(sin(k.x * 91.7 + float(i)) * 437.5));
			k = floor(q);
			vec2 r = fract(sin(vec2(dot(k, vec2(127.1, 311.7)), dot(k, vec2(269.5, 183.3)))) * 43758.5453), o = fract(q) - 0.25 - r * 0.5;
			float d = length(o * vec2(1.0, 0.75)), size = 0.05 + 0.17 * fract(r.x * 17.0);
			if (fract(r.y * 7.3) < wet * 0.55 && d < size) uv -= o / s * (1.0 - d / size) * 3.2;
		}
	}
	if (smooth_edges) {
		vec3 m = see(TEXTURE, uv);
		float a = lum(see(TEXTURE, uv + px * vec2(-0.5, -0.5))), b = lum(see(TEXTURE, uv + px * vec2(0.5, -0.5))), d = lum(see(TEXTURE, uv + px * vec2(-0.5, 0.5))), e = lum(see(TEXTURE, uv + px * vec2(0.5, 0.5))), n = lum(m);
		float lo = min(n, min(min(a, b), min(d, e))), hi = max(n, max(max(a, b), max(d, e)));
		vec2 dir = vec2(-((a + b) - (d + e)), (a + d) - (b + e));
		float k = 1.0 / (min(abs(dir.x), abs(dir.y)) + max((a + b + d + e) * 0.03125, 0.0078125));
		dir = clamp(dir * k, vec2(-6.0), vec2(6.0)) * px;
		vec3 p = 0.5 * (see(TEXTURE, uv - dir / 6.0) + see(TEXTURE, uv + dir / 6.0)), q = p * 0.5 + 0.25 * (see(TEXTURE, uv - dir * 0.5) + see(TEXTURE, uv + dir * 0.5));
		float l = lum(q);
		c = l < lo || l > hi ? p : q;
		if (hi - lo < max(0.04, hi * 0.10)) c = m;
	} else c = see(TEXTURE, uv);
	vec2 off = (uv - goal) * vec2(wide, 1.0);
	float far = length(off);
	if (rush > 0.02) {
		float w = rush * smoothstep(0.22, 0.95, far);
		if (w > 0.01) {
			vec2 go = (goal - uv) * w * 0.055;
			float j = fract(sin(dot(uv, vec2(12.9898, 78.233)) * 100.0) * 43758.5453) * 0.25;
			vec3 s = see(TEXTURE, uv + go * (0.25 + j)) + see(TEXTURE, uv + go * (0.5 + j)) + see(TEXTURE, uv + go * (0.75 + j)) + see(TEXTURE, uv + go * (1.0 + j));
			c = mix(c, s * 0.25, min(w * 4.0, 0.85));
		}
	}
	vec2 g = (UV - sun_at) * vec2(wide, 1.0);
	float r = length(g);
	c += glare * (0.30 * exp(-r * 3.2) + 0.55 * exp(-r * 13.0));
	c = mix(c, c * c * (3.0 - 2.0 * c), 0.22); // a little more contrast
	vec2 v = UV - 0.5;
	c *= 1.0 - dot(v, v) * (0.42 + rush * 0.35);
	c += (fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233)) + clock) * 43758.5453) - 0.5) / 200.0; // no stripes in the sky
	COLOR = vec4(mix(c, vec3(0.055, 0.05, 0.10), shut), 1.0);
}
