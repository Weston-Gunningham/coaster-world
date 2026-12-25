// All that is far away, with real mountains at the edge of the world. One of them may burn. See sky.gdshaderinc.
// Two paints instead of one, because a browser on Windows learns a large one for more than a second, and most parks have no mountains.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#define PEAKS
#include "real.gdshaderinc"
#include "sky.gdshaderinc"
