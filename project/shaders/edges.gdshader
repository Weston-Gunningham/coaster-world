// Drawn over the finished low-resolution picture: dark ink where something stands in front of something far behind it, a light rim on edges that face us.
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform sampler2D screen : hint_screen_texture, filter_nearest, repeat_disable;
uniform sampler2D depths : hint_depth_texture, filter_nearest, repeat_disable;
uniform float ink = 0.62;
uniform float rim = 0.16;
uniform float gap = 0.22;      // world units between two depths before a line is drawn
uniform float span = 200.0;    // far minus near, for the flat camera

void vertex() { POSITION = vec4(VERTEX.xy, 1.0, 1.0); }

float far_of(vec2 uv) { return (1.0 - textureLod(depths, uv, 0.0).r) * span; }

void fragment() {
	vec2 px = 1.0 / VIEWPORT_SIZE;
	vec3 c = textureLod(screen, SCREEN_UV, 0.0).rgb;
	float m = far_of(SCREEN_UV);
	float l = far_of(SCREEN_UV - vec2(px.x, 0.0));
	float r = far_of(SCREEN_UV + vec2(px.x, 0.0));
	float u = far_of(SCREEN_UV - vec2(0.0, px.y));
	float d = far_of(SCREEN_UV + vec2(0.0, px.y));
	// a step away on one side only: we are on the edge of something in front
	float back = max(max(l, r), max(u, d)) - m;
	float line = smoothstep(gap, gap * 2.0, back);
	// bends in the surface: second differences of depth
	float bx = l + r - 2.0 * m;
	float by = u + d - 2.0 * m;
	float bend = clamp((max(bx, by)) * 14.0, 0.0, 1.0) * (1.0 - line) * step(back, gap);
	c = mix(c, c * vec3(0.30, 0.26, 0.42), line * ink);
	c += c * bend * rim;
	ALBEDO = c;
}
