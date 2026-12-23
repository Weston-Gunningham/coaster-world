// The one material for everything built in the world. Vertex colour is the paint.
// COLOR.a: 1 = lights up at night. UV: pattern position. UV2.x: pattern number. UV2.y: how much it sways.
shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled, ambient_light_disabled;
#include "common.gdshaderinc"

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (UV2.y > 0.0) {
		float s = sin(clock * 1.7 + wp.x * 0.9 + wp.z * 1.3) * 0.5 + sin(clock * 2.9 + wp.x * 2.1) * 0.25;
		VERTEX += vec3(s, 0.0, s * 0.6) * UV2.y * 0.10;
	}
	paint = to_lin(COLOR.rgb);
	glow = 1.0 - COLOR.a;
	pattern = UV2.x;
	world_pos = wp;
	ambient = sky_light(normalize(mat3(MODEL_MATRIX) * NORMAL));
}

void fragment() {
	vec3 c = paint * detail(UV, pattern);
	ALBEDO = c;
	}

void light() {
	DIFFUSE_LIGHT += ambient + glow * (0.15 + night * 1.6) + clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * LIGHT_COLOR;
}
