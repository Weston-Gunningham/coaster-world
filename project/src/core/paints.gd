class_name Paints
## Every shader stays once it was used. When nobody holds one any more the graphics chip forgets it, and a browser on Windows needs up to a second and a half to learn it again.
static var _all := {}
static func of(what: String) -> Shader: # "solid", or "real/solid" for the view from a seat
	if not _all.has(what): _all[what] = load("res://shaders/%s.gdshader" % what)
	return _all[what]

static var _page: Variant = JavaScriptBridge.get_interface("window") if OS.has_feature("web") else null
## So many the browser is still learning, see tools/gl.js. What is painted with them is missing until then.
static func missing() -> int: return int(_page.cwLearning()) if _page and _page.cwLearning != null else 0
