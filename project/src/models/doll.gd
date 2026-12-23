class_name Doll
extends RefCounted
## Somebody sitting on a ride. One small solid figure; the shader dresses each copy. Red says which part it is.

static var _mesh: ArrayMesh = null
static func mesh() -> ArrayMesh:
	if _mesh: return _mesh
	var k := Kit.new()
	k.paint(Color(0.0, 0, 0)).box(Vector3(0, 0.0, 0), Vector3(0.135, 0.15, 0.105))
	k.box(Vector3(0, 0.0, 0.085), Vector3(0.125, 0.055, 0.09))
	k.paint(Color(0.1, 0, 0)).ball(Vector3(0, 0.215, 0.005), 0.070, 4, 7)
	k.paint(Color(0.2, 0, 0)).ball(Vector3(0, 0.232, -0.012), 0.076, 3, 7, 1.0, 0.0, 0.62)
	k.paint(Color(0.4, 0, 0))
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(s * 0.088, 0.05, 0.015), Vector3(0.036, 0.085, 0.04))
	_mesh = k.mesh(); return _mesh

static func material() -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/rider.gdshader")
	m.set_shader_parameter("skins", PeopleView.v3(Guest.SKINS)); m.set_shader_parameter("hairs", PeopleView.v3(Guest.HAIRS)); m.set_shader_parameter("shirts", PeopleView.v3(Guest.SHIRTS))
	return m
## What the shader wants to know about one person.
static func dress(look: int, up: float) -> Color:
	return Color(look & 7, (look >> 3) & 7, (look >> 6) & 15, up)
