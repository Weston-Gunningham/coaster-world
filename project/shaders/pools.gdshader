// Light on the ground under a lamp at night.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
global uniform float night;
global uniform float clock;
uniform vec3 warm = vec3(1.0, 0.72, 0.36);
void fragment() {
	float d = length(UV * 2.0 - 1.0);
	float k = clamp(1.0 - d, 0.0, 1.0); k = floor(k * k * 7.0 + 0.4) / 7.0;
	ALBEDO = warm * k * night * 0.55;
}
