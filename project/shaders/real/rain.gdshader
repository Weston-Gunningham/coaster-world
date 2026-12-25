// Rain round a seat. Every drop is a thin streak in a room that moves along with us, and leans the more the faster we go.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, skip_vertex_transform, fog_disabled;
#include "real.gdshaderinc"
uniform float much = 0.0;             // 0 to 1
uniform vec3 fallen;                  // how far the drops have come since it began
uniform vec3 go = vec3(0.0, -5.0, 0.0); // how they move, seen from us, in tiles a second
const vec3 ROOM = vec3(8.0, 6.0, 8.0);
varying float seen;

float dice(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

void vertex() {
	float i = float(INSTANCE_ID) + 1.0;
	vec3 p = mod(vec3(dice(i), dice(i + 0.37), dice(i + 0.71)) * ROOM + fallen - CAMERA_POSITION_WORLD, ROOM) - ROOM * 0.5;
	float far = length(p);
	vec3 side = normalize(cross(go, p) + vec3(0.0001)) * (0.0022 + 0.0011 * far);
	vec3 at = CAMERA_POSITION_WORLD + p + side * VERTEX.x + go * (VERTEX.y - 0.5) * 0.045;
	seen = smoothstep(0.30, 0.9, far) * smoothstep(3.9, 2.4, far) * step(fract(i * 0.618034), much);
	VERTEX = seen > 0.0 ? (VIEW_MATRIX * vec4(at, 1.0)).xyz : vec3(0.0, 0.0, 10.0);
}
void fragment() {
	ALBEDO = hand(screen(mix(sky_low, vec3(dot(sky_low, vec3(0.33))), 0.5) * 1.25 + vec3(0.02)));
	ALPHA = seen * 0.42 * (1.0 - abs(UV.x * 2.0 - 1.0) * 0.6) * smoothstep(0.0, 0.25, UV.y) * smoothstep(1.0, 0.75, UV.y);
}
