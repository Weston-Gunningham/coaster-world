// Smoke, steam and dust from a seat: soft clouds that grow and thin out, see Fx. Confetti and crumbs stay small flat pieces: their COLOR.a is 1.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, skip_vertex_transform, fog_disabled;
#include "real.gdshaderinc"
varying vec4 tint;
varying vec3 light_;
varying flat float lot;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[0].xyz);
	lot = fract(float(INSTANCE_ID) * 0.618034) * 7.0;
	tint = vec4(to_lin(COLOR.rgb), COLOR.a);
	light_ = fill(vec3(0.0, 1.0, 0.0), at, 1.0) * 1.3 + sun_col * 0.85;
	if (COLOR.a > 0.995) VERTEX = (VIEW_MATRIX * MODEL_MATRIX * vec4(VERTEX * vec3(1.0, 0.7, 1.0), 1.0)).xyz;
	else {
		vec3 p = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
		tint.a *= smoothstep(0.15, 0.8, -p.z); // not right in our eyes
		VERTEX = tint.a > 0.003 ? p + vec3(VERTEX.xy * size * 2.4, 0.0) : vec3(0.0, 0.0, 10.0);
	}
}
void fragment() {
	float soft = 1.0, light = 1.0;
	if (tint.a < 0.995) {
		float d = length(UV * 2.0 - 1.0), n = texture(noises, UV * 0.27 + lot).b;
		soft = smoothstep(1.0, 0.25, d + (n - 0.5) * 1.3) * smoothstep(1.0, 0.72, d);
		light = mix(0.72, 1.12, clamp(n * 1.3 - UV.y * 0.45, 0.0, 1.0));
	}
	ALBEDO = hand(screen(tint.rgb * light_ * light));
	ALPHA = tint.a * soft;
}
