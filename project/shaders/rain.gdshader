// Slanting rain drawn over the picture, one small pixel wide.
shader_type canvas_item;
render_mode unshaded;
uniform vec2 small = vec2(640.0, 360.0);
uniform float amount = 0.0;
uniform float t = 0.0;
float dice(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec2 p = floor(UV * small); float hit = 0.0;
	for (int i = 0; i < 2; i++) {
		float s = 1.0 + float(i) * 0.6; vec2 q = vec2(p.x + p.y * 0.25, p.y) / s; float col = floor(q.x);
		float r = dice(vec2(col, 7.0 + float(i))); float y = q.y - t * (260.0 + r * 120.0) + r * 400.0;
		float len = 7.0 + r * 6.0; float every = 90.0 + dice(vec2(col, 3.0)) * 160.0;
		if (dice(vec2(col, floor(y / every))) < amount * 0.55 && mod(y, every) < len) hit = max(hit, 0.55 - float(i) * 0.2);
	}
	COLOR = vec4(0.80, 0.88, 1.0, hit);
}
