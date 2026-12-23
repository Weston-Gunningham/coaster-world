// Somebody sitting on a ride: a small solid doll. Vertex colour red says which part, the instance says what they wear.
shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled, ambient_light_disabled;
#include "common.gdshaderinc"
uniform vec3 skins[8];
uniform vec3 hairs[8];
uniform vec3 shirts[16];

void vertex() {
	int part = int(COLOR.r * 10.0 + 0.5); vec4 k = INSTANCE_CUSTOM;
	if (part == 4) { VERTEX.y += k.a * 0.20; VERTEX.x *= 1.0 + 0.0 * k.a; } // arms go up
	vec3 c = part == 1 ? skins[int(k.r + 0.5) & 7] : (part == 2 ? hairs[int(k.g + 0.5) & 7] : (part == 4 ? skins[int(k.r + 0.5) & 7] : shirts[int(k.b + 0.5) & 15]));
	paint = to_lin(c);
	ambient = sky_light(normalize(mat3(MODEL_MATRIX) * NORMAL));
	world_pos = vec3(0.0); glow = 0.0; pattern = 0.0;
}
void fragment() { ALBEDO = paint; }
void light() { DIFFUSE_LIGHT += ambient + clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * LIGHT_COLOR; }
