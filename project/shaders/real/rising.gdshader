// A building site from a seat: what the crew has not reached yet is left out.
shader_type spatial;
render_mode cull_back, ambient_light_disabled, fog_disabled;
#define LIT
#include "real.gdshaderinc"
uniform float cut = 1000.0;
varying vec3 paint;
varying vec3 place;

void vertex() { place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; paint = to_lin(COLOR.rgb); }
void fragment() {
	if (place.y > cut) discard;
	vec3 n = normalize(NORMAL), wn = (INV_VIEW_MATRIX * vec4(n, 0.0)).xyz;
	EYE(paint * fill(wn, place, 0.9), place - CAMERA_POSITION_WORLD, under_clouds(place))
	if (pupil.y < 0.5) rest += paint * clamp(dot(n, SUNWARDS), 0.0, 1.0) * through;
	SHOW
}
void light() { if (pupil.y > 0.5) SPECULAR_LIGHT += late(rest, was, paint * clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * through * ATTENUATION); }
