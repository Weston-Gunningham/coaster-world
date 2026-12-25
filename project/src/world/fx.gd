class_name Fx
extends Node3D
## Short-lived bits and pieces: splashes, dust, confetti, smoke, sparkles, coins. All little cubes in one draw call.

const MOST := 420
signal splashed(where: Vector3, power: float)
var mm := MultiMesh.new()
var _p := PackedVector3Array()
var _v := PackedVector3Array()
var _life := PackedFloat32Array()
var _full := PackedFloat32Array()
var _size := PackedFloat32Array()
var _pull := PackedFloat32Array()
var _col := PackedColorArray()
var _soft := PackedByteArray()     # 1 smoke and dust: from a seat these are clouds that grow and thin out, see shaders/real/puff.gdshader
var _thin := false                 # some of them are see-through now
var _next := 0
var _live := 0
var mi := MultiMeshInstance3D.new()

func _init(solid: Material) -> void:
	var k := Kit.new(); k.paint(Color.WHITE).box(Vector3(0, -0.5, 0), Vector3.ONE, false); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = k.mesh(); mm.instance_count = MOST
	mi.multimesh = mm; mi.visible = false; mi.material_override = solid; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.custom_aabb = AABB(Vector3(-50, -50, -50), Vector3(700, 200, 700)); mm.custom_aabb = mi.custom_aabb; add_child(mi)
	_p.resize(MOST); _v.resize(MOST); _life.resize(MOST); _full.resize(MOST); _size.resize(MOST); _pull.resize(MOST); _col.resize(MOST); _soft.resize(MOST)
	for i in MOST: mm.set_instance_transform(i, RideView.AWAY)

func bit(p: Vector3, v: Vector3, life: float, size: float, col: Color, pull := 5.0, soft := false) -> void:
	var i := _next; _next = (_next + 1) % MOST; _p[i] = p; _v[i] = v; _life[i] = life; _full[i] = life; _size[i] = size; _pull[i] = pull; _col[i] = col; _soft[i] = int(soft); mm.set_instance_color(i, Color(col, 0.0) if soft and Real.on else col); _live = maxi(_live, 1); mi.visible = true
func splash(p: Vector3, power: float, big := false) -> void:
	splashed.emit(p, power)
	if Real.on: return # Drops does that much better
	for i in (46 if big else 22):
		var a := randf() * TAU; var s := randf_range(0.4, 1.5) * power; bit(p + Vector3(cos(a), 0, sin(a)) * 0.2, Vector3(cos(a) * s, randf_range(1.2, 3.2) * (0.7 + power * 0.5), sin(a) * s), randf_range(0.5, 1.1), randf_range(0.05, 0.13), [Color("#eefcff"), Color("#bfeef2"), Color("#7fd4dc")][i % 3])
func dust(p: Vector3, wide: float, n := 10) -> void:
	for i in n: bit(p + Vector3(randf_range(-wide, wide), 0.1, randf_range(-wide, wide)), Vector3(randf_range(-0.4, 0.4), randf_range(0.3, 0.9), randf_range(-0.4, 0.4)), randf_range(0.5, 1.1), randf_range(0.08, 0.18), [Color("#e6d3b3"), Color("#cdb897"), Color("#fff6e2")][i % 3], 0.3, true)
func party(p: Vector3, wide: float) -> void:
	for i in 60: bit(p + Vector3(randf_range(-wide, wide), 0.5, randf_range(-wide, wide)), Vector3(randf_range(-1.2, 1.2), randf_range(2.5, 5.0), randf_range(-1.2, 1.2)), randf_range(1.0, 2.2), 0.09, Color(["#e2574f", "#f2bc52", "#3f86c9", "#6cac4c", "#d1568e", "#fff6e2"][i % 6]), 3.4)
func puff(p: Vector3, col := Color("#f4eee6"), size := 0.14, v := Vector3.ZERO) -> void: bit(p, v + Vector3(randf_range(-0.12, 0.12), randf_range(0.5, 0.8), randf_range(-0.12, 0.12)), randf_range(0.8, 1.5), size, col, -0.2, true)

func frame(dt: float) -> void:
	if _thin and not Real.on: # back above the park
		_thin = false
		for i in MOST: mm.set_instance_color(i, _col[i])
	if _live == 0: return
	var n := 0
	for i in MOST:
		if _life[i] <= 0.0: continue
		_life[i] -= dt
		if _life[i] <= 0.0: mm.set_instance_transform(i, RideView.AWAY); continue
		n += 1; _v[i].y -= _pull[i] * dt; _p[i] += _v[i] * dt; var q := _life[i] / _full[i]; var s := _size[i] * minf(1.0, q * 2.2)
		if Real.on and _soft[i]: s = _size[i] * (3.6 - 2.6 * q); _thin = true; mm.set_instance_color(i, Color(_col[i], 0.85 * q * minf(1.0, (1.0 - q) * 9.0)))
		mm.set_instance_transform(i, Transform3D(Basis(Vector3(1, 1, 0).normalized(), i + _life[i] * 5.0).scaled(Vector3(s, s, s)), _p[i]))
	_live = n; mi.visible = n > 0
