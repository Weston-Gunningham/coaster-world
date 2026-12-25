// A thing you are about to build: see-through by leaving out every fourth pixel, washed with green or red. ALPHA is only there so that it is drawn late: after the outlines, which
// would ink around every hole, and over the marked tiles that it stands on.
shader_type spatial;
render_mode cull_back, depth_draw_always, diffuse_lambert, specular_disabled, ambient_light_disabled, shadows_disabled;
#include "common.gdshaderinc"
uniform vec4 wash = vec4(0.4, 0.9, 0.5, 0.25);
uniform float thin = 1.0;

void vertex() {
	paint = to_lin(COLOR.rgb); glow = 1.0 - COLOR.a; pattern = UV2.x;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	ambient = sky_light(normalize(mat3(MODEL_MATRIX) * NORMAL));
}
void fragment() {
	ivec2 p = ivec2(FRAGCOORD.xy);
	if (thin > 0.5 && ((p.x + p.y) & 1) == 1 && (p.x & 1) == 1) discard;
	ALBEDO = mix(paint * detail(UV, pattern), to_lin(wash.rgb), wash.a);
	ALPHA = 1.0;
}
void light() { DIFFUSE_LIGHT += ambient + 0.12 + clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * LIGHT_COLOR; }
