// The building material while a crew is at work: everything above the finished height is pressed flat, so the thing grows out of the ground.
shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled, ambient_light_disabled;
#include "common.gdshaderinc"
uniform float cut = 1000.0;

void vertex() {
	vec4 w = MODEL_MATRIX * vec4(VERTEX, 1.0);
	float over = max(w.y - cut, 0.0);
	w.y = min(w.y, cut + min(over * 0.02, 0.03));
	VERTEX = (inverse(MODEL_MATRIX) * w).xyz;
	paint = to_lin(COLOR.rgb) * (over > 0.0 ? 0.62 : 1.0);
	glow = 0.0;
	pattern = UV2.x;
	world_pos = w.xyz;
	ambient = sky_light(normalize(mat3(MODEL_MATRIX) * NORMAL));
}
void fragment() { ALBEDO = paint * detail(UV, pattern); }
void light() { DIFFUSE_LIGHT += ambient + clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * LIGHT_COLOR; }
