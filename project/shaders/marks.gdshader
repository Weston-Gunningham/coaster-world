// Flat coloured tiles that show where something will go. Seen through everything, as a fine check. UV: place inside the tile.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;
varying vec3 tint;
void vertex() { tint = pow(COLOR.rgb, vec3(2.2)); }
void fragment() {
	ivec2 p = ivec2(FRAGCOORD.xy);
	float e = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
	bool line = e < max(fwidth(UV.x), fwidth(UV.y)) * 1.1;
	if (!line && ((p.x + p.y) & 1) == 1) discard;
	ALBEDO = line ? mix(tint, vec3(1.0), 0.45) : tint;
}
