// The glow in the air round a lamp at night.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, skip_vertex_transform, fog_disabled;
#include "real.gdshaderinc"
varying float much;

void vertex() {
	vec3 p = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	float far = length(p);
	much = night * smoothstep(0.3, 1.5, far) * exp2(-max(far - 5.0, 0.0) * air.x * 1.3);
	p += normalize(-p) * 0.14; // in front of its own globe
	VERTEX = much > 0.01 ? p + vec3(VERTEX.x, VERTEX.y - 0.5, 0.0) * (0.75 + far * 0.022) * (1.0 + air.y * 0.8) : vec3(0.0, 0.0, 10.0);
}
void fragment() {
	float d = length(UV * 2.0 - 1.0), k = max(1.0 - d, 0.0);
	ALBEDO = vec3(1.0, 0.70, 0.40) * (k * k * 0.34 + pow(k, 8.0) * 1.4);
	ALPHA = much;
}
